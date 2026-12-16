#import <Foundation/Foundation.h>
#import <CoreText/CoreText.h>
#import <Metal/Metal.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <map>
#include <chrono>
#include <future>
#include <memory>
#include "Model.hpp"
#include "FilmAtlas.hpp"
#include "Flow.hpp"
#include "Exposure.hpp"
#include <zlib.h>
using namespace sea;
namespace fs=std::filesystem;
using Tex=id<MTLTexture>;
using Buf=id<MTLBuffer>;
using CS=id<MTLComputePipelineState>;
using PS=id<MTLRenderPipelineState>;
using CB=id<MTLCommandBuffer>;
using Enc=id<MTLRenderCommandEncoder>;
using Compute=id<MTLComputeCommandEncoder>;
constexpr auto HDR=MTLPixelFormatRGBA16Float;
constexpr auto D32=MTLPixelFormatDepth32Float;
void fail(const std::string& s){fprintf(stderr,"[render 影片渲染] %s\n",s.c_str());exit(2);}
#include "Tracing.hpp"
#include "Insignia.hpp"
#ifdef SEA_LIGHTMETER
#include "../quality/Bench.hpp"
#endif
struct Renderer{
#ifdef SEA_LIGHTMETER
    LightBench bench;
#endif
    RayScene trace;
    // 双倍帧率插值雨膜。每次曝光只读中心时刻之前、之后的两张图及中心本身。
    Tex filmMap[3];
    int wetFrame[3]={-1,-1,-1};
    Tex coating(int tick){
        tick=std::clamp(tick,cut[Conning]*2,frames*2-1);
        int slot=tick%3;
        if(wetFrame[slot]==tick)return filmMap[slot];
        if(!filmMap[slot]){
            auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:atlasSize height:atlasHeight mipmapped:NO];
            d.storageMode=MTLStorageModeShared;d.usage=MTLTextureUsageShaderRead;
            filmMap[slot]=[dev newTextureWithDescriptor:d];
        }
        vector<uint8_t> buf(atlasSize*atlasHeight);
        std::string path="build/wet/"+std::to_string(tick)+".wet";
        std::ifstream in(path,std::ios::binary|std::ios::ate);
        auto bytes=in.tellg();
        if(bytes<=0||bytes>compressBound(buf.size()))fail("请先运行 build/wetfilm 生成雨膜缓存。缺少 "+path);
        vector<uint8_t> data(size_t(bytes),0);
        in.seekg(0);
        uLongf count=buf.size();
        if(!in.read(reinterpret_cast<char*>(data.data()),bytes)||uncompress(buf.data(),&count,data.data(),data.size())!=Z_OK||count!=buf.size())
            fail("雨膜缓存尺寸或校验码不符，请重新运行 build/wetfilm。"+path);
        [filmMap[slot] replaceRegion:MTLRegionMake2D(0,0,atlasSize,atlasHeight) mipmapLevel:0 withBytes:buf.data() bytesPerRow:atlasSize];
        wetFrame[slot]=tick;
        return filmMap[slot];
    }
    Tex fluid[3];
    int fluidFrame[3]={-1,-1,-1};
    Tex cachedFlow(int frame){
        if(g.storm.w<.0001)return noiseVol;
        const auto& bank=banks[int(g.weather.w)];
        frame=std::clamp(frame,bank.first,bank.last);
        int id=frame+2000*bank.kind;
        int slot=id%3;
        if(fluidFrame[slot]==id)return fluid[slot];
        // 每个输出帧最多需要前一帧、当前帧、后一帧。三格环形缓存跨快门复用。
        if(!fluid[slot]){
            auto d=[MTLTextureDescriptor new];
            d.textureType=MTLTextureType3D;d.pixelFormat=MTLPixelFormatRG8Unorm;
            d.width=256;d.height=128;d.depth=256;d.storageMode=MTLStorageModeShared;
            d.usage=MTLTextureUsageShaderRead;
            fluid[slot]=[dev newTextureWithDescriptor:d];
        }
        std::string file="build/flow/"+bank.cacheName(frame);
        vector<uint8_t> buf(256*128*256*2);
        std::ifstream source(file,std::ios::binary|std::ios::ate);
        if(!source)fail("缺少水雾缓存，请运行 build/surge。目标 "+file);
        vector<uint8_t> zip(size_t(source.tellg()));
        source.seekg(0);
        uLongf bytes=buf.size();
        if(!source.read(reinterpret_cast<char*>(zip.data()),zip.size())||
           uncompress(buf.data(),&bytes,zip.data(),zip.size())!=Z_OK||bytes!=buf.size())
            fail("水雾缓存解压失败 "+file);
        [fluid[slot] replaceRegion:MTLRegionMake3D(0,0,0,256,128,256) mipmapLevel:0 slice:0 withBytes:buf.data() bytesPerRow:512 bytesPerImage:65536];
        fluidFrame[slot]=id;
        return fluid[slot];
    }
    Tex normalMap,albedo,wetLayer,brushField,litImage;
    id<MTLDevice> dev;
    id<MTLCommandQueue> queue;
    id<MTLLibrary> library;
    id<MTLDepthStencilState> depthState,readState;
    std::map<std::string,CS> filters;
    PS horizon,water,model,cast,particles,sheets;
    Buf vertices,faces,rainSeeds,rainCloud,lipSeeds=nil;uint32_t num;
    static constexpr uint32_t rainCount=262144;
    // 各三角形按真实面积分配迎雨样本。局部坐标附在运动关节上，不使用屏幕坐标生成撞击。
    Buf seedRain(const Model& mesh,bool macro){
        struct Seed{Q point,normal;};
        vector<double> area;
        double sum=0;
        const auto& idx=mesh.indices;
        auto xyz=[&](int k){return v(mesh.verts[idx[k]].pos);};
        for(int i=0;i<idx.size();i+=3){
            V a=xyz(i),b=xyz(i+1),c=xyz(i+2);
            int id=int(mesh.verts[idx[i]].pos.w)>>6;
            float size=.5f*simd_length(cross(b-a,c-a));
            if(macro){
                // 炉芯特写优先跟踪外护唇和前胸的真实表面。被上层甲板挡住的采样由光线查询剔除。
                V middle=(a+b+c)/3.f;
                V delta=middle-V{0,-.614,8.367};
                float radius=simd_length(delta);
                float face=1.f-ease(4.185,9.611,radius);
                float weight=id==Cowl?6.31f:id==Chest?.184f+face:id==Fan?.061f:0.f;
                sum+=weight*size;
            }else if(id<Sluice&&id!=Foot0&&id!=Foot1&&id!=Leg0&&id!=Leg1&&id!=Dock&&id!=Dolly&&id!=GateA&&id!=GateB){
                float amount=(id==Head?2.8f:id==Hand0||id==Hand1||(id>=Digits&&id<Boat)?1.71f:1.f);
                sum+=amount*size;
            }
            area.push_back(sum);
        }
        vector<Seed> seeds(rainCount);
        for(uint32_t j=0;j<rainCount;j++){
            uint32_t k=j*137029u+42583u;
            double pick=rnd(k)*sum;
            int offset=3*int(std::upper_bound(area.begin(),area.end(),pick)-area.begin());
            const auto &a=mesh.verts[idx[offset]],&b=mesh.verts[idx[offset+1]],&c=mesh.verts[idx[offset+2]];
            float u=sqrtf(rnd(k+173u)),r=rnd(k+1147u);
            Q pos=a.pos*(1-u)+b.pos*(u*r)+c.pos*(u*(1-r));
            V normal=v(a.normal)*(1-u)+v(b.normal)*(u*r)+v(c.normal)*(u*(1-r));
            if(simd_length_squared(normal)<1.e-9f)normal=v(a.normal);
            seeds[j]={q(v(pos),int(a.pos.w)>>6),q(norm(normal),rnd(k+31))};
        }
        return buffer(seeds);
    }
    Buf rainPass(float t){
        // 缓存撞击前后的姿势，以相邻两个时间点估计装甲表面速度。
        std::array<Skeleton,15> poses;
        for(int k=0;k<15;k++)poses[k]=animate(perform(t-(k-4)/24.f));
        Buf history=[dev newBufferWithBytes:poses.data() length:sizeof(poses) options:MTLResourceStorageModeShared];
        auto e=[cmd computeCommandEncoder];
        [e setComputePipelineState:pipeline("contactRain")];
        [e setBytes:&g length:sizeof g atIndex:0];
        [e setBuffer:transforms offset:0 atIndex:1];
        trace.bind(e,vertices);
        [e setBuffer:history offset:0 atIndex:6];
        Buf rain=g.cue.x==float(Charge)&&lipSeeds?lipSeeds:rainSeeds;
        [e setBuffer:rain offset:0 atIndex:7];
        [e setBuffer:rainCloud offset:0 atIndex:8];
        [e dispatchThreads:MTLSizeMake(rainCount,1,1) threadsPerThreadgroup:MTLSizeMake(128,1,1)];
        [e endEncoding];
        return history;
    }
    Skeleton joints;
    // 关节表大于四千字节。每个快门子帧只上传一次，光栅、追踪、雨滴、雾层共用同一个只读缓冲。
    Buf transforms;
    Tex decals,composite,mediaDepth,noiseVol,sky,depth,color,accum,output,shadow,shadow2,fft,displace[2],slope[2];
    Tex mip[4],tmp[4],blur[4],flare;
    Buf grid,sheetMesh;
    uint32_t sheetCount;
    int width,height,nx,ny;
    // 只保留一张等待编码的影像，写盘和下一帧的光追可以重叠。
    std::future<void> pending;
    uint32_t count;
    CB cmd;
    Uniforms g;
    Tex texture(int w,int h,MTLPixelFormat fmt=HDR,bool rt=false,bool rw=false,bool mm=false){
        auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:w height:h mipmapped:mm];
        d.storageMode=(fmt==MTLPixelFormatRGBA8Unorm||fmt==MTLPixelFormatRGBA16Unorm)?MTLStorageModeShared:MTLStorageModePrivate;
        d.usage=MTLTextureUsageShaderRead|(rt?MTLTextureUsageRenderTarget:MTLTextureUsageShaderWrite);
        if(rw)d.usage|=MTLTextureUsageShaderWrite;
        auto tex=[dev newTextureWithDescriptor:d];if(!tex)fail("无法分配纹理");
        return tex;
    }
    template<class A> Buf buffer(const vector<A>& src){
        return [dev newBufferWithBytes:src.data() length:src.size()*sizeof(A) options:MTLResourceStorageModeShared];
    }
    PS renderPipe(NSString *v,NSString *f,bool alpha=false){
        MTLRenderPipelineDescriptor *d=[MTLRenderPipelineDescriptor new];
        d.vertexFunction=[library newFunctionWithName:v];
        if(f){
            d.fragmentFunction=[library newFunctionWithName:f];
            d.colorAttachments[0].pixelFormat=HDR;
            if(!alpha){
                for(int j=1;j<=3;j++)d.colorAttachments[j].pixelFormat=HDR;
                d.colorAttachments[4].pixelFormat=MTLPixelFormatRGBA8Snorm;
            }
            if(alpha){
                auto a=d.colorAttachments[0];a.blendingEnabled=true;
                a.rgbBlendOperation=MTLBlendOperationAdd;
                a.sourceRGBBlendFactor=MTLBlendFactorOne;
                a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;
            }
        }
        d.depthAttachmentPixelFormat=D32;
        NSError *e=nil;
        PS p=[dev newRenderPipelineStateWithDescriptor:d error:&e];
        if(!p)fail(e.localizedDescription.UTF8String);
        return p;
    }
    CS pipeline(std::string name){
        if(filters.count(name))return filters[name];
        auto fn=[library newFunctionWithName:[NSString stringWithUTF8String:name.c_str()]];
        if(!fn)fail("缺少计算着色器 "+name);
        NSError *err=nil;
        auto p=[dev newComputePipelineStateWithFunction:fn error:&err];
        if(!p)fail(err.localizedDescription.UTF8String);
        return filters[name]=p;
    }
    void run(std::string name,Tex target,std::initializer_list<Tex> tex,const void *u=nullptr,int bytes=0){
        Compute c=[cmd computeCommandEncoder];
        [c setComputePipelineState:pipeline(name)];
        int i=0;for(Tex x:tex)[c setTexture:x atIndex:i++];
        if(u)[c setBytes:u length:bytes atIndex:0];
        if(name=="oceanFFT")[c dispatchThreadgroups:MTLSizeMake(512,1,1) threadsPerThreadgroup:MTLSizeMake(256,1,1)];
        else [c dispatchThreads:MTLSizeMake(target.width,target.height,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];
        [c endEncoding];
    }
    Enc pass(Tex c,Tex d,bool load=false){
        MTLRenderPassDescriptor *desc=[MTLRenderPassDescriptor renderPassDescriptor];
        if(c){
            desc.colorAttachments[0].texture=c;
            desc.colorAttachments[0].loadAction=load?MTLLoadActionLoad:MTLLoadActionClear;
            desc.colorAttachments[0].storeAction=MTLStoreActionStore;
        }
        if(c==color && c){
            Tex aux[]={normalMap,albedo,wetLayer,brushField};
            for(int j=1;j<=4;j++){
                desc.colorAttachments[j].texture=aux[j-1];
                desc.colorAttachments[j].loadAction=MTLLoadActionClear;
                desc.colorAttachments[j].storeAction=MTLStoreActionStore;
            }
        }
        desc.depthAttachment.texture=d;
        desc.depthAttachment.loadAction=load?MTLLoadActionLoad:MTLLoadActionClear;
        desc.depthAttachment.storeAction=MTLStoreActionStore;
        desc.depthAttachment.clearDepth=1.;
        Enc e=[cmd renderCommandEncoderWithDescriptor:desc];
        [e setDepthStencilState:depthState];
        [e setVertexBytes:&g length:sizeof(g) atIndex:0];
        [e setFragmentBytes:&g length:sizeof(g) atIndex:0];
        return e;
    }
    void lettering(){
        // 文字在启动时以矢量字形绘入图集，不依赖工程目录外的贴图。
        constexpr int W=1024,H=1024;
        vector<uint8_t> atlas(W*H*4);
        auto cs=CGColorSpaceCreateDeviceRGB();
        auto ctx=CGBitmapContextCreate(atlas.data(),W,H,8,W*4,cs,kCGImageAlphaPremultipliedLast);
        CGContextSetRGBFillColor(ctx,1,1,1,1);
        auto label=[&](NSString *s,CFStringRef fontName,float size,float y){
            CTFontRef font=CTFontCreateWithName(fontName,size,nullptr);
            auto attr=@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font,(__bridge NSString*)kCTForegroundColorFromContextAttributeName:@YES};
            NSAttributedString* str=[[NSAttributedString alloc]initWithString:s attributes:attr];
            auto line=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)str);
            double len=CTLineGetTypographicBounds(line,nullptr,nullptr,nullptr);
            CGContextSetTextPosition(ctx,(W-len)*.5,y);CTLineDraw(line,ctx);
            CFRelease(line);CFRelease(font);
        };
        label(@"GD - 34   //   PPDC",CFSTR("Menlo-Bold"),96,862);
        label(@"Gipsy Danger",CFSTR("SnellRoundhand-Bold"),161,594);
        // 借用字形行上方的空白，印在炉圈的排气检修板上。白色遮罩在着色时按底漆着色。
        label(@"CAUTION",CFSTR("HelveticaNeue-CondensedBlack"),32,996);
        label(@"JET BLAST",CFSTR("HelveticaNeue-CondensedBlack"),32,966);
        paintInsignia(ctx);
        CGContextRelease(ctx);CGColorSpaceRelease(cs);
        auto desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:W height:H mipmapped:YES];
        desc.storageMode=MTLStorageModeShared;desc.usage=MTLTextureUsageShaderRead;
        decals=[dev newTextureWithDescriptor:desc];
        [decals replaceRegion:MTLRegionMake2D(0,0,W,H) mipmapLevel:0 withBytes:atlas.data() bytesPerRow:W*4];
        auto ready=[queue commandBuffer];auto blit=[ready blitCommandEncoder];[blit generateMipmapsForTexture:decals];[blit endEncoding];
        [ready commit];[ready waitUntilCompleted];
    }
    int set;
    Renderer(int w,int h,int set):width(w),height(h),set(set){
        dev=MTLCreateSystemDefaultDevice();
        if(!dev)fail("无法获取 Metal 设备");
        fprintf(stderr,"[render 影片渲染] %s %d×%d\n",dev.name.UTF8String,w,h);
        queue=[dev newCommandQueue];lettering();
        std::ostringstream ss;
#ifdef SEA_LIGHTMETER
        ss<<"#define SEA_LIGHTMETER 1\n";
#endif
        for(auto f:{"Common","LightSockets","Sky","Breaker","Ocean","RunoffTile","Alloy","Microfacet","Trace","Rain","Spray","Whitewater","WaterVolume","Atmosphere","Finish"}){
            std::string path=std::string("src/")+f+".metal";
            std::ifstream in(path);if(!in)fail("未读取 "+path);
            ss<<"\n#line 1 \""<<path<<"\"\n"<<in.rdbuf();
        }
        NSError *err=nil;
        library=[dev newLibraryWithSource:[NSString stringWithUTF8String:ss.str().c_str()] options:nil error:&err];
        if(!library)fail(err.localizedDescription.UTF8String);
        auto ds=[MTLDepthStencilDescriptor new];
        ds.depthWriteEnabled=YES;ds.depthCompareFunction=MTLCompareFunctionLessEqual;
        depthState=[dev newDepthStencilStateWithDescriptor:ds];
        ds.depthWriteEnabled=NO;readState=[dev newDepthStencilStateWithDescriptor:ds];
        particles=renderPipe(@"mediaVertex",@"mediaFragment",true);
        sheets=renderPipe(@"sheetVertex",@"sheetFragment",true);
        vector<uint16_t> sheetIndices;
        for(int j=0;j<36;j++){
            for(int i=0;i<=56;i++){sheetIndices.push_back(j*57+i);sheetIndices.push_back((j+1)*57+i);}
            sheetIndices.push_back(0xffff);
        }
        sheetMesh=buffer(sheetIndices);sheetCount=sheetIndices.size();
        model=renderPipe(@"modelVertex",@"metalFragment");
        cast=renderPipe(@"shadowVertex",nil);
        Model mesh;mesh.loadSector(set);
        for(auto &vtx:mesh.verts)vtx.rainUV=patchAt(vtx).uv;
        vertices=buffer(mesh.verts);faces=buffer(mesh.indices);num=mesh.indices.size();
        trace.prepare(dev,queue,vertices,mesh);
        rainSeeds=seedRain(mesh,false);
        if(environment(set)==Channel)lipSeeds=seedRain(mesh,true);
        rainCloud=[dev newBufferWithLength:rainCount*sizeof(Q)*3 options:MTLResourceStorageModePrivate];
        normalMap=texture(w,h,HDR,true);
        albedo=texture(w,h,HDR,true);
        wetLayer=texture(w,h,HDR,true);
        brushField=texture(w,h,MTLPixelFormatRGBA8Snorm,true);
        litImage=texture(w,h);
        fprintf(stderr,"[render 影片渲染] %u 个三角形，%zu 个顶点\n",num/3,mesh.verts.size());
        horizon=renderPipe(@"triangle",@"horizon");
        water=renderPipe(@"seaVertex",@"seaFragment");
        MTLTextureDescriptor *nt=[MTLTextureDescriptor new];
        nt.textureType=MTLTextureType3D;nt.width=128;nt.height=128;nt.depth=128;
        nt.pixelFormat=MTLPixelFormatR8Unorm;nt.storageMode=MTLStorageModeShared;
        nt.usage=MTLTextureUsageShaderRead;
        noiseVol=[dev newTextureWithDescriptor:nt];
        vector<uint8_t> noise(128*128*128);
        for(size_t i=0;i<noise.size();i++)noise[i]=uint8_t(rnd(i)*256);
        [noiseVol replaceRegion:MTLRegionMake3D(0,0,0,128,128,128) mipmapLevel:0 slice:0 withBytes:noise.data() bytesPerRow:128 bytesPerImage:128*128];
        sky=texture(w/2,h/2);composite=texture(w,h,HDR,true,true);mediaDepth=texture(w,h,D32,true);
        depth=texture(w,h,D32,true);color=texture(w,h,HDR,true);
        // 4K 路径先在全精度线性缓冲上积分，映射曲线之后才量化到每通道 16 位。
        accum=texture(w,h,w>=3000?MTLPixelFormatRGBA32Float:HDR);
        output=texture(w,h,w>=3000?MTLPixelFormatRGBA16Unorm:MTLPixelFormatRGBA8Unorm);
        int mapSize=w<1600?2048:4096;
        shadow=texture(mapSize,mapSize,D32,true);
        shadow2=texture(mapSize,mapSize,D32,true);
        fft=texture(512,512,MTLPixelFormatRGBA32Float);
        for(int k=0;k<2;k++){displace[k]=texture(512,512);slope[k]=texture(512,512,HDR,false,true,true);}
        for(int k=0;k<4;k++){mip[k]=texture(w>>(k+1),h>>(k+1));tmp[k]=texture(w>>(k+1),h>>(k+1));blur[k]=texture(w>>(k+1),h>>(k+1));}
        flare=texture(w/2,h/2);
        nx=w<1600?800:1536;ny=w<1600?544:984;
        vector<uint32_t> idx;
        for(int y=0;y<ny;y++){
            for(int x=0;x<=nx;x++){idx.push_back(y*(nx+1)+x);idx.push_back((y+1)*(nx+1)+x);}
            idx.push_back(0xffffffffu);
        }
        grid=buffer(idx);count=idx.size();
    }
    void ocean(){
        for(int k=0;k<2;k++){
            Q u={g.eye.w,k?9.f:64.f,k?.057f:.069f,0};
            run("oceanFFT",fft,{displace[k],fft},&u,sizeof u);
            u.w=1;
            run("oceanFFT",displace[k],{fft,displace[k]},&u,sizeof u);
            run("slopeMap",slope[k],{displace[k],slope[k]},&u,sizeof u);
            auto blit=[cmd blitCommandEncoder];[blit generateMipmapsForTexture:slope[k]];[blit endEncoding];
        }
    }
    void geometry(Enc e){
        [e setVertexBuffer:vertices offset:0 atIndex:1];[e setVertexBuffer:transforms offset:0 atIndex:2];
        [e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:num indexType:MTLIndexTypeUInt32 indexBuffer:faces indexBufferOffset:0];
    }
    void spray(float t){
        // 反溅粒子与承雨表面读取完全相同的关节历史，减少近景的接缝漂移。
        Buf rainHistory=g.weather.x>=.001f?rainPass(t):nil;
        auto copy=[cmd blitCommandEncoder];
        [copy copyFromTexture:depth toTexture:mediaDepth];[copy endEncoding];
        // 以四秒的历史覆盖每颗水珠从出生到落水的轨迹。
        struct Burst{Q l,r,hit,back;};
        std::array<Burst,96> hist;
        auto impact=perform(sea::impact);
        // 从拳峰与掌心的实际接触点抛出积水，机体位姿变化时保持对齐。
        V hit=pt(impact.hand[0],V{1.24f,.424f,2.24f});
        for(int j=0;j<96;j++){
            float time=t-j/24.f;
            Pose p=perform(time);
            float moving=p.moving;
            float f=sinf(sea::pi*p.step);
            auto track=[&](int k)->Q{
                V b=mix(p.knee[k],pt(p.thigh[k]),.247f);
                // 后段大浪抬高自由液面，取水线与腿甲的交截点，保持泡沫的出生高度连续。
                float rise=ease(49.74f,51.71f,time);
                b.y=min(6.341f+rise*9.66f,swell(b.x,b.z,time).y+.82f);
                return q(b,.065f+moving*max(0.f,k?-f:f));
            };
            M hull=vessel(time);
            V heading=dir(hull,Z);
            hist[j]={track(0),track(1),q(hit),q(pt(hull),atan2f(heading.x,heading.z))};
        }
        // 每侧按固定编号分配肩板、肋骨、护腕和指尖的排水口。
        std::array<Q,40*32> outlets;
        for(int k=0;k<40;k++){
            auto p=perform(t-k/24.f);auto b=animate(p);
            for(int j=0;j<2;j++){
                float s=j?1:-1;
                auto set=[&](int a,int bone,V loc){outlets[k*32+j*16+a]=q(pt(b[bone],loc));};
                set(0,Cap0+j,V{4.55f*s,-3.082,3.73});
                set(1,Cap0+j,V{3.606f*s,-2.223,4.493});
                set(2,Cap0+j,V{-2.573f*s,.963,4.266});
                set(3,Cap0+j,V{3.044f*s,-.411f,-2.966});
                set(4,Chest,V{10.27f*s,-.26f,4.11});
                set(5,Chest,V{8.18f*s,-3.24f,3.57});
                set(6,Chest,V{3.091f*s,-3.147f,8.383});
                set(7,Fore0+j,V{2.657f*s,-10.913,1.217});
                set(8,Fore0+j,V{1.42f*s,-11.837,1.948});
                set(9,Fore0+j,V{2.971f*s,-9.55,-.48});
                set(10,Fore0+j,V{-2.466f*s,-9.56,1.37});
                set(11,Hand0+j,V{0,-2.41,2.89});
                for(int n=0;n<4;n++)set(12+n,Digits+16*j+3*n+1,V{.52f*s,0,.631});
            }
        }
        Buf drain=[dev newBufferWithBytes:outlets.data() length:sizeof outlets options:MTLResourceStorageModeShared];
        Buf tracks=[dev newBufferWithBytes:hist.data() length:sizeof hist options:MTLResourceStorageModeShared];
        Compute c=[cmd computeCommandEncoder];
        [c setComputePipelineState:pipeline("volumePass")];
        trace.bind(c,vertices);
        [c setTexture:litImage atIndex:0];[c setTexture:depth atIndex:1];[c setTexture:noiseVol atIndex:2];[c setTexture:composite atIndex:3];
        [c setTexture:cachedFlow(int(floorf(t*24))) atIndex:4];
        [c setTexture:cachedFlow(int(floorf(t*24))+1) atIndex:5];
        [c setBytes:&g length:sizeof g atIndex:0];[c setBuffer:transforms offset:0 atIndex:1];
        [c dispatchThreads:MTLSizeMake(width,height,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];[c endEncoding];
        if(g.weather.x<.001)return;
        auto e=pass(composite,depth,true);
        [e setRenderPipelineState:sheets];[e setDepthStencilState:readState];
        [e setVertexBuffer:tracks offset:0 atIndex:1];
        [e setVertexBuffer:transforms offset:0 atIndex:2];
        // 迎面的甩水读取手臂和指尖的排水口。横过手肘后只需要腿甲交点和大浪的历史位置。
        [e setVertexBuffer:drain offset:0 atIndex:3];
        [e setFragmentTexture:noiseVol atIndex:0];
        [e setFragmentTexture:mediaDepth atIndex:1];
        // 托架入海分三批产生薄片，迎镜喷射不占用侧面泼水的实例，避免两股水交汇时突然换形。
        int sheetsVisible=g.cue.x==float(Slip)?492:g.cue.x!=float(Round)?266:t<48.491f?883:t<49.3f?631:t>50.16f?558:266;
        [e drawIndexedPrimitives:MTLPrimitiveTypeTriangleStrip indexCount:sheetCount indexType:MTLIndexTypeUInt16 indexBuffer:sheetMesh indexBufferOffset:0 instanceCount:sheetsVisible];
        [e setRenderPipelineState:particles];
        [e setVertexBuffer:rainCloud offset:0 atIndex:3];
        [e setVertexBuffer:rainHistory offset:0 atIndex:5];
        [e setVertexBuffer:transforms offset:0 atIndex:4];
        [e setVertexBuffer:tracks offset:0 atIndex:1];[e setVertexBuffer:drain offset:0 atIndex:2];
        [e setVertexTexture:displace[0] atIndex:0];
        [e setFragmentTexture:noiseVol atIndex:0];
        [e setFragmentTexture:mediaDepth atIndex:1];
        int seaSpray=g.cue.x==float(Dive)?245713:g.cue.x==float(Slip)?(g.storm.z>.0001f?212110:185710):g.cue.x==float(Stride)?511370:g.storm.z>.0001f?212110:t>50.16f&&g.cue.x==float(Round)?185710:g.storm.y>1.f?138520:19760;
        // 迎风时分配腿甲和两腕的分流雨珠。越过前臂后由下一段海浪接管这块缓冲区。
        if(g.cue.x==float(Round)&&t<48.79f&&g.weather.x>=.001f)seaSpray=171217;
        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:311480+rainCount+seaSpray];
        [e endEncoding];
    }
    void draw(const Pose& p){
        joints=animate(p);
        if(set==Workshop||environment(set)==Inlet){
            // 履带的光栅投影、镜面反射和阴影读取同一套逐节运动矩阵。
            auto train=movingTrain(joints,p.t);
            transforms=[dev newBufferWithBytes:train.data() length:sizeof(train) options:MTLResourceStorageModeShared];
            trace.update(cmd,train);
        }else{
            transforms=[dev newBufferWithBytes:joints.data() length:sizeof(joints) options:MTLResourceStorageModeShared];
            trace.update(cmd,joints);
        }
        run("skyPass",sky,{sky,noiseVol},&g,sizeof g);
        bool visibleSea=set!=Workshop&&set!=Portal;
        if(visibleSea)ocean();
        for(int j=0;j<2;j++){
            auto a=pass(nil,j?shadow2:shadow);
            [a setRenderPipelineState:cast];
            Q l=j?g.key:g.sun;
            [a setVertexBytes:&l length:sizeof l atIndex:3];
            geometry(a);[a endEncoding];
        }
        auto e=pass(color,depth);
        [e setRenderPipelineState:horizon];
        [e setFragmentTexture:sky atIndex:0];
        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e setRenderPipelineState:model];
        [e setFragmentBuffer:transforms offset:0 atIndex:1];
        [e setFragmentTexture:shadow atIndex:0];[e setFragmentTexture:shadow2 atIndex:1];[e setFragmentTexture:noiseVol atIndex:2];[e setFragmentTexture:decals atIndex:3];
        int wetTick=int(floorf(48.f*p.t));
        [e setFragmentTexture:coating(wetTick) atIndex:4];
        [e setFragmentTexture:coating(wetTick+1) atIndex:5];
        geometry(e);
        if(visibleSea){
        [e setRenderPipelineState:water];
        for(int k=0;k<2;k++){[e setVertexTexture:displace[k] atIndex:k];[e setFragmentTexture:slope[k] atIndex:k];}
        [e setFragmentTexture:shadow atIndex:2];
        [e setFragmentTexture:sky atIndex:3];
        [e drawIndexedPrimitives:MTLPrimitiveTypeTriangleStrip indexCount:count indexType:MTLIndexTypeUInt32 indexBuffer:grid indexBufferOffset:0];
        }
        [e endEncoding];
        Compute lighting=[cmd computeCommandEncoder];
        [lighting setComputePipelineState:pipeline("traceSurface")];
        Tex texs[]={color,depth,normalMap,albedo,wetLayer,noiseVol,litImage,shadow,shadow2,brushField};
        for(int j=0;j<10;j++)[lighting setTexture:texs[j] atIndex:j];
        [lighting setBytes:&g length:sizeof g atIndex:0];
        [lighting setBuffer:transforms offset:0 atIndex:1];
        trace.bind(lighting,vertices);
#ifdef SEA_LIGHTMETER
        [lighting setBuffer:bench.direct offset:0 atIndex:6];
#endif
        [lighting dispatchThreads:MTLSizeMake(width,height,1) threadsPerThreadgroup:MTLSizeMake(8,8,1)];
        [lighting endEncoding];
        spray(p.t);
    }
    void finish(){
        for(int j=0;j<4;j++){
            run("reduceImage",mip[j],{j?mip[j-1]:accum,mip[j]});
            Q h={1,0,0,0},v={0,1,0,0};
            run("convolve",tmp[j],{mip[j],tmp[j]},&h,sizeof h);
            run("convolve",blur[j],{tmp[j],blur[j]},&v,sizeof v);
        }
        Q h={7,0,0,0};
        run("convolve",flare,{tmp[0],flare},&h,sizeof h);
        run("printFilm",output,{accum,output,blur[0],blur[2],blur[3],flare},&g,sizeof g);
    }
    ~Renderer(){if(pending.valid())pending.get();}
    void render(float t,int ns,int shot,const std::string &file){
        auto wall=std::chrono::steady_clock::now();
        cmd=[queue commandBuffer];
#ifdef SEA_LIGHTMETER
        bench.begin(dev,cmd,width,height);
#endif
        const Exposure sequence(ns);
        double elapsedGPU=0.;
        for(int k=0;k<ns;k++){
            const auto &sample=sequence[k];
            float u=sample.shutter;
            // 水下近距离气泡和迎面破浪用短快门，露出水面的长焦跟拍保留运动拖尾。
            int lens=shot<0?take(t):shot;
            float shutter=lens==Dive?.00713f:lens==Slip?.01111f+.00379f*ease(24.637f,24.824f,t):lens==Stride?.0136f:.022f;
            auto pose=perform(t+u*shutter);
            g=scene(pose,width/float(height),shot);
            g.film={sample.x*2/width,sample.y*2/height,float(nx),float(ny)};
            g.extra.w=float(Num);
            g.fx={float(k),float(ns),sample.lightU,sample.lightV};
            // 薄透镜的焦平面在每一次曝光中保持固定。
            float dx=g.focus.y*sample.apertureX,dy=g.focus.y*sample.apertureY;
            g.eye+=q(v(g.right)*dx+v(g.up)*dy);
            g.film.x+=dx/(g.focus.x*g.right.w);g.film.y+=dy/(g.focus.x*g.up.w);
            draw(pose);
            Q par={float(k),1.f/ns,0,0};
            run("integrate",accum,{composite,accum},&par,sizeof par);
            // 拆出独立的命令批次，保留同一块 32 位线性光累积纹理，限制单次 GPU 任务时间。
            if((k+1)%24==0&&k+1<ns){
                [cmd commit];[cmd waitUntilCompleted];if(cmd.error)fail(cmd.error.localizedDescription.UTF8String);
                elapsedGPU+=cmd.GPUEndTime-cmd.GPUStartTime;
                cmd=[queue commandBuffer];
            }
        }
        // 胶片、镜片残水和闪光时刻均使用曝光中心。
        g=scene(perform(t),width/float(height),shot);
        finish();
#ifdef SEA_LIGHTMETER
        bench.capture(cmd,accum);
#endif
        [cmd commit];[cmd waitUntilCompleted];if(cmd.error)fail(cmd.error.localizedDescription.UTF8String);
        auto wall2=std::chrono::steady_clock::now();
        int bits=width>=3000?16:8,stride=width*bits/2;
        vector<uint8_t> pixels(stride*height);
        [output getBytes:pixels.data() bytesPerRow:stride fromRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0];
#ifdef SEA_LIGHTMETER
        bench.write(file,pixels,g);
#endif
        if(pending.valid())pending.get();
        pending=std::async(std::launch::async,[file,bits,stride,w=width,h=height,pixels=std::move(pixels)](){
            @autoreleasepool{
                auto cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
                auto provider=CGDataProviderCreateWithData(nullptr,pixels.data(),pixels.size(),nullptr);
                auto byteOrder=bits==16?kCGBitmapByteOrder16Little:kCGBitmapByteOrder32Big;
                auto im=CGImageCreate(w,h,bits,bits*4,stride,cs,uint32_t(kCGImageAlphaNoneSkipLast)|uint32_t(byteOrder),provider,nullptr,false,kCGRenderingIntentDefault);
                if(!im)fail("无法创建序列帧 "+file);
                // 必须等写入成功才将临时文件置为正式编号，支持中断后无损续渲。
                std::string tmp=file+".part";
                NSURL* url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:tmp.c_str()]];
                auto dst=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("public.png"),1,nullptr);
                if(!dst)fail("无法写入 "+file);
                CGImageDestinationAddImage(dst,im,nil);
                if(!CGImageDestinationFinalize(dst))fail("无法保存 "+file);
                CFRelease(dst);CGImageRelease(im);CGDataProviderRelease(provider);CGColorSpaceRelease(cs);
                fs::rename(tmp,file);
            }
        });
        fprintf(stderr,"[render 影片渲染][time=%.3f] %s 渲染 %.3fs GPU %.3fs\n",t,file.c_str(),std::chrono::duration<float>(wall2-wall).count(),elapsedGPU+cmd.GPUEndTime-cmd.GPUStartTime);
    }
};
int main(int argc,char** argv){
    @autoreleasepool{
        if(argc<6)fail("用法：输出目录 宽 高 子帧数 起始帧 [结束帧 步长 镜头]");
        fs::create_directories(argv[1]);
        int w=atoi(argv[2]),h=atoi(argv[3]),ns=atoi(argv[4]),a=atoi(argv[5]),b=argc>6?atoi(argv[6]):a,stride=argc>7?atoi(argv[7]):1,shot=argc>8?atoi(argv[8]):-1;
        if(w<64||h<64||ns<1||stride<1)fail("渲染参数无效");
        std::unique_ptr<Renderer> renderer;
        vector<int> list;
        // 离散帧列表用于同一机位多次校对。最终渲染仍按单调帧号顺序进行。
        if(std::string(argv[5]).find(',')!=std::string::npos){
            std::stringstream framesIn(argv[5]);std::string item;
            while(std::getline(framesIn,item,','))list.push_back(std::stoi(item));
        }else for(int i=a;i<=b;i+=stride)list.push_back(i);
        for(int i:list)@autoreleasepool{
            if(i<0||i>=frames)fail("请求帧超出成片范围");
            char path[4096];snprintf(path,sizeof path,"%s/%05d.png",argv[1],i);
            if(fs::exists(path))continue;
            int set=sector(shot<0?take(i/24.f):shot);
            if(!renderer||renderer->set!=set){
                renderer.reset();
                renderer=std::make_unique<Renderer>(w,h,set);
            }
            renderer->render(i/24.f,ns,shot,path);
        }
    }
}
