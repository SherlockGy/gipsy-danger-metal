#pragma once
// 灯光敏感度只供离线测量。正式渲染器不具备样片文件读取接口。
struct LightBench {
    Buf direct,linear;
    int w=0,h=0;
    void begin(id<MTLDevice> dev,CB cmd,int width,int height){
        w=width;h=height;
        if(w%32!=0||w>768)fail("测光宽度应为 32 的倍数，且不超过 768");
        if(!direct){
            direct=[dev newBufferWithLength:w*h*72*8 options:MTLResourceStorageModeShared];
            linear=[dev newBufferWithLength:w*h*8 options:MTLResourceStorageModeShared];
        }
        auto zero=[cmd blitCommandEncoder];
        [zero fillBuffer:direct range:NSMakeRange(0,direct.length) value:0];
        [zero endEncoding];
    }
    void capture(CB cmd,Tex source){
        auto b=[cmd blitCommandEncoder];
        [b copyFromTexture:source sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0)
            sourceSize:MTLSizeMake(w,h,1) toBuffer:linear destinationOffset:0 destinationBytesPerRow:8*w destinationBytesPerImage:8*w*h];
        [b endEncoding];
    }
    // 把样片与渲染映射至同一显示色域。只保留每个实景光源的分区曝光响应，不做纹理投影。
    void write(const std::string& file,const vector<uint8_t>& image,const Uniforms& g){
        auto target=file+".source";
        NSURL* url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:target.c_str()]];
        auto ref=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
        if(!ref)fail("未找到对应的测光样片 "+target);
        CGImageRef original=CGImageSourceCreateImageAtIndex(ref,0,nullptr);
        if(!original)fail("无法解码样片 "+target);
        auto cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        vector<uint8_t> desired(w*h*4);
        auto ctx=CGBitmapContextCreate(desired.data(),w,h,8,w*4,cs,uint32_t(kCGBitmapByteOrder32Big)|uint32_t(kCGImageAlphaNoneSkipLast));
        if(!ctx)fail("无法准备测光用色域");
        CGContextSetInterpolationQuality(ctx,kCGInterpolationHigh);
        CGContextDrawImage(ctx,CGRectMake(0,0,w,h),original);
        CGContextRelease(ctx);CGColorSpaceRelease(cs);CGImageRelease(original);CFRelease(ref);
        std::ofstream f(file+".meter",std::ios::binary);
        int lampCount=int(g.lightRig.x);
        for(int v:{w,h,lampCount})f.write((const char*)&v,4);
        for(int j=0;j<lampCount;j++){
            f.write((const char*)&g.lampP[j],16);
            f.write((const char*)&g.lampC[j],16);
        }
        f.write((const char*)desired.data(),4*w*h);
        f.write((const char*)image.data(),4*w*h);
        auto hdr=static_cast<const __fp16*>(linear.contents);
        auto table=static_cast<const __fp16*>(direct.contents);
        // 根据正片能量限制直射贡献，避免把反射、空气光、灯丝当作可调直射灯。
        vector<uint16_t> influence;
        for(int p=0;p<w*h;p++){
            V total=O;
            auto rgb=[&](int j){
                auto a=table+(p*72+j)*4;
                return V{float(a[0]),float(a[1]),float(a[2])};
            };
            for(int j=0;j<lampCount;j++)total+=rgb(j);
            V energy=V{float(hdr[p*4]),float(hdr[p*4+1]),float(hdr[p*4+2])};
            V capacity=simd_max(simd_max(energy*1.13f,total*1.017f),V{.00051,.00051,.00051});
            for(int j=0;j<lampCount;j++){
                auto a=rgb(j)/capacity;
                if(simd_reduce_max(a)<.0007f)continue;
                for(int c=0;c<3;c++)if(a[c]>.0007f){
                    // 低位记录通道和灯号，高位记录单灯照度占比。
                    auto q=uint32_t(p*3+c);
                    influence.push_back(q&65535);
                    influence.push_back((q>>16)|(j<<8));
                    influence.push_back(uint16_t(std::min(65535.f,65535.f*a[c]+.5f)));
                }
            }
        }
        f.write((const char*)influence.data(),influence.size()*2);
        if(!f)fail("测光数据写入失败 "+file);
    }
};
