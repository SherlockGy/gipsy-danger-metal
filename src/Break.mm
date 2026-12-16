#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <map>
#include "Model.hpp"
#include "Flow.hpp"
#include <zlib.h>
using namespace sea;
using Tex=id<MTLTexture>;
namespace fs=std::filesystem;
constexpr int sx=256,sy=128,sz=256;
constexpr auto prefix="[breakWave 碎浪输运]";
struct Force{
    Q time,origin,hit,axis,front,wind,sun;
    std::array<Q,28> body,prior;
};
static void halt(NSString* error){
    fprintf(stderr,"%s %s\n",prefix,error.UTF8String);
    exit(2);
}
// 船舯、船台、机甲各用独立运动边界。采样前后两次位置，计算表面推动水气的局部速度。
std::array<Q,28> obstacles(float t,int kind){
    std::array<Q,28> data={};
    int n=0;
    auto add=[&](V a,float ra,V c,float rc){
        data[n++]=q(a,ra);data[n++]=q(c,rc);
    };
    Pose p=perform(t);
    if(kind==1){
        M b=vessel(t);
        add(pt(b,V{0,-.72,-6.73}),3.13,pt(b,V{0,0,7.35}),2.131);
        add(pt(b,V{0,2.794,-1.416}),2.29,pt(b,V{0,4.237,2.371}),2.22);
        add(pt(b,V{0,4,1.73}),.42,pt(b,V{0,10.8,1.66}),.19);
    }else if(kind==2||kind==6){
        V c=launch(t);
        for(int j=-2;j<=2;j++)add(c+V{j*6.31f,-5.21,-13.61},4.63,c+V{j*6.31f,-5.21,15.41},4.71);
        if(kind==6){
            // 船台鼻端与下垂的扶梯占据不同高度。浪不会穿过踏板向甲板后方发射。
            for(int j=-2;j<=2;j++)add(c+V{j*6.31f,-4.91,14.41},3.77,c+V{j*6.31f,-6.11,32.41},2.791);
            add(c+V{-13.37,-3.17,26.66},1.611,c+V{-13.37,-2.94,36.41},1.613);
        }
    }else{
        add(pt(p.body,V{-6.81,2,0}),6.66,pt(p.body,V{6.81,2,0}),6.66);
        add(pt(p.root),5.861,pt(p.body),7.81);
        add(pt(p.head),3.41,pt(p.body,V{0,4.362,-3.315}),4.96);
        add(pt(p.root,V{-5,0,0}),4.687,pt(p.root,V{5,0,0}),4.687);
        Skeleton joints;
        if(kind==3)joints=animate(p);
        for(int j=0;j<2;j++){
            add(p.shoulder[j],4.817,p.elbow[j],2.374);
            add(p.elbow[j],3.12,p.wrist[j],1.967);
            add(p.wrist[j],1.494,pt(p.hand[j],Z*3.751f),1.754);
            // 抱拳时网格不覆盖腿部，腾出的四个碰撞体追踪上胸外侧的浮动肩甲和肘部护板。
            if(kind==3){
                M cap=joints[Cap0+j];
                float s=j?1.f:-1.f;
                add(pt(cap,V{2.141f*s,.267,3.291}),2.227,pt(cap,V{-.697f*s,2.131,3.176}),1.887);
                add(pt(p.fore[j],V{1.526f*s,-1.617,1.26}),2.163,pt(p.fore[j],V{1.433f*s,-8.116,1.04}),1.553);
                continue;
            }
            add(pt(p.thigh[j]),4.251,p.knee[j],3.752);
            add(p.knee[j],3.736,p.foot[j],3.021);
        }
    }
    return data;
}
Force boundary(float t,int step,const FlowRegion& bank){
    Force f={};
    float dt=1.f/(24*bank.sub);
    f.time={t,dt,float(step),float(bank.kind)};
    f.origin=bank.origin;
    M hand=perform(impact).hand[0];
    f.hit=q(pt(hand,V{1.24,.29,2.24}),impact);
    f.axis=q(dir(hand,X));
    f.front=q(pt(perform(t).hand[0],Z*3.166f));
    f.wind=bank.kind==3?Q{3.761,-.816,1.946,0}:Q{7.21,-1.487,-2.546,0};
    f.sun=q(norm(bank.kind==3?V{.81,.362,-.668}:V{-.58,.49,-.78}));
    if(bank.kind==5){
        // 近摄时只跟踪迎镜一侧的膝盖。绿色示位灯中心在大腿前甲的下沿。
        Pose leg=perform(t);
        f.front=q(mix(leg.knee[1],pt(leg.thigh[1]),.247f));
        f.sun=q(norm(V{-.746,.943,.319}));
        f.wind={3.697,-1.83,1.679,0};
    }
    if(bank.kind==6){
        f.wind={-4.717,-.386,6.613,0};
        f.sun=q(norm(V{.33,.694,-.479}));
    }
    f.body=obstacles(t,bank.kind);
    f.prior=obstacles(t-dt,bank.kind);
    return f;
}
int main(int argc,char** argv){
    @autoreleasepool{
        fs::path path=argc>1?argv[1]:"build/flow";
        fs::create_directories(path);
        auto dev=MTLCreateSystemDefaultDevice();
        auto que=[dev newCommandQueue];
        std::ostringstream stream;
        for(std::string key:{"Common","Breaker","Ocean","Aerosol"}){
            std::string file="src/"+key+".metal";
            std::ifstream in(file);
            if(!in)halt(@"缺少着色器");
            stream<<"\n#line 1 \""<<file<<"\"\n"<<in.rdbuf();
        }
        NSError *err=nil;
        auto lib=[dev newLibraryWithSource:[NSString stringWithUTF8String:stream.str().c_str()] options:nil error:&err];
        if(!lib)halt(err.localizedDescription);
        std::map<std::string,id<MTLComputePipelineState>> pipelines;
        for(std::string key:{"stir","divergence3D","pressureStep","projectFlow","freezeFlow"}){
            auto f=[lib newFunctionWithName:[NSString stringWithUTF8String:key.c_str()]];
            auto pipe=[dev newComputePipelineStateWithFunction:f error:&err];
            if(!pipe)halt(err.localizedDescription);
            pipelines[key]=pipe;
        }
        auto volume=[&](MTLPixelFormat fmt){
            MTLTextureDescriptor* d=[MTLTextureDescriptor new];
            d.textureType=MTLTextureType3D;
            d.pixelFormat=fmt;
            d.storageMode=fmt==MTLPixelFormatRG8Unorm?MTLStorageModeShared:MTLStorageModePrivate;
            d.width=sx;d.height=sy;d.depth=sz;
            d.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite;
            return [dev newTextureWithDescriptor:d];
        };
        auto state=volume(MTLPixelFormatRGBA16Float),pred=volume(MTLPixelFormatRGBA16Float);
        auto solid=volume(MTLPixelFormatR16Float),div=volume(MTLPixelFormatR16Float);
        Tex p[]={volume(MTLPixelFormatR16Float),volume(MTLPixelFormatR16Float)};
        auto packed=volume(MTLPixelFormatRG8Unorm);
        vector<uint8_t> buf(2*sx*sy*sz);
        fprintf(stderr,"%s 体素 %dx%dx%d，缓存 %s\n",prefix,sx,sy,sz,path.c_str());
        // 可单独烘焙某一区域，快门跨越切点的两帧也会写入相应缓存。
        int subset=argc>2?atoi(argv[2]):0;
        vector<uint8_t> compressed(compressBound(buf.size()));
        for(int sector=1;sector<int(std::size(banks));sector++){
        if(subset&&subset!=sector)continue;
        auto bank=banks[sector];
        fprintf(stderr,"%s 区域 %d，格距 %.3f 米，每秒 %d 步\n",prefix,sector,bank.origin.w,bank.sub*fps);
        for(int frame=bank.first-bank.warm;frame<=bank.last;frame++)@autoreleasepool{
            auto cmd=[que commandBuffer];
            for(int sub=0;sub<bank.sub;sub++){
                int step=bank.sub*(frame-bank.first+bank.warm)+sub;
                auto g=boundary(frame/24.f+(sub+1-bank.sub)/(24.f*bank.sub),step,bank);
                auto c=[cmd computeCommandEncoder];
                auto launch=[&](std::string name,std::initializer_list<Tex> textures){
                    [c setComputePipelineState:pipelines.at(name)];
                    int k=0;for(Tex tex:textures)[c setTexture:tex atIndex:k++];
                    [c setBytes:&g length:sizeof(g) atIndex:0];
                    [c dispatchThreads:MTLSizeMake(sx,sy,sz) threadsPerThreadgroup:MTLSizeMake(8,8,2)];
                };
                launch("stir",{state,pred,solid});
                launch("divergence3D",{pred,div,p[0]});
                for(int j=0;j<16;j++)launch("pressureStep",{p[j%2],div,solid,p[(j+1)%2]});
                launch("projectFlow",{p[0],solid,pred,state});
                if(sub==bank.sub-1&&frame>=bank.first)launch("freezeFlow",{state,packed});
                [c endEncoding];
            }
            [cmd commit];[cmd waitUntilCompleted];
            if(cmd.error)halt(cmd.error.localizedDescription);
            if(frame<bank.first)continue;
            [packed getBytes:buf.data() bytesPerRow:sx*2 bytesPerImage:sx*sy*2 fromRegion:MTLRegionMake3D(0,0,0,sx,sy,sz) mipmapLevel:0 slice:0];
            auto file=path/bank.cacheName(frame);
            uLongf bytes=compressed.size();
            if(compress2(compressed.data(),&bytes,buf.data(),buf.size(),1)!=Z_OK)halt(@"雾场压缩失败");
            std::ofstream out(file,std::ios::binary);
            out.write(reinterpret_cast<char*>(compressed.data()),bytes);
            if(!out)halt(@"缓存写入失败");
            if(frame%12==0||frame==bank.last){
                int active=0;uint8_t top=0;
                for(size_t k=0;k<buf.size();k+=2){
                    if(buf[k]>4)active++;
                    top=std::max(top,buf[k]);
                }
                fprintf(stderr,"%s 帧 %d，雾沫体素 %d，峰值 %d，GPU %.3fs\n",prefix,frame,active,int(top),cmd.GPUEndTime-cmd.GPUStartTime);
            }
        }
        }
    }
}
