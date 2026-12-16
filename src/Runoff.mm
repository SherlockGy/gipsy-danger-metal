#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "FilmAtlas.hpp"
#include <filesystem>
#include <fstream>
#include <sstream>
#include <map>
#include <future>
#include <zlib.h>
using namespace sea;
namespace fs=std::filesystem;
using Tex=id<MTLTexture>;
constexpr auto logPrefix="[runoff 装甲雨膜]";
constexpr int substeps=5;
struct WetFrame{Q timing;M gravity[wetShells],wind[wetShells];Q water[wetShells];};
static_assert(sizeof(WetFrame)<4096&&wetShells==25,"雨膜参数必须放入单次上传的缓冲区");
static void stopFilm(NSString *msg){
    fprintf(stderr,"%s %s\n",logPrefix,msg.UTF8String);
    exit(2);
}
// 用前后姿态的二阶差分计算非惯性参考系中的加速度。每处曲面都保留转动带来的位置差。
WetFrame forces(float t,int index){
    constexpr float h=.0625f;
    auto current=animate(perform(t)),prev=animate(perform(t-h)),next=animate(perform(t+h));
    WetFrame f={};f.timing={t,1.f/(48*substeps),float(index),rainCover(t)};
    V breeze={8.917f+1.92f*sinf(.63f*t),-18.934f,3.16f};
    for(int i=0;i<wetShells;i++){
        int j=shells[i];
        auto inv=simd_inverse(current[j]);
        // 为每片甲记录它所在海面处的水线。局部质点重新没入水中时，冲掉旧水线，带起新的一层水。
        V center=pt(current[j]);
        float sea=swell(center.x,center.z,t).y;
        f.water[i]=q(dir(inv,Y),t>22.91f?center.y-sea:99.f);
        for(int k=0;k<4;k++){
            V a=v(prev[j].columns[k]),b=v(current[j].columns[k]),c=v(next[j].columns[k]);
            V force=(k==3?-Y*9.81f:O)-(a+c-b*2.f)/(h*h);
            V wind=(k==3?breeze:O)-(c-a)*(.5f/h);
            f.gravity[i].columns[k]=q(dir(inv,force));
            f.wind[i].columns[k]=q(dir(inv,wind));
        }
    }
    return f;
}
int main(int argc,char** argv){
    @autoreleasepool{
        fs::path path=argc>1?argv[1]:"build/wet";
        int end=argc>2?atoi(argv[2]):frames*2-1;
        if(end<0||end>frames*2-1)stopFilm(@"水膜终点超出时间线");
        fs::create_directories(path);
        auto dev=MTLCreateSystemDefaultDevice();
        if(!dev)stopFilm(@"无可用 Metal 设备");
        auto queue=[dev newCommandQueue];
        std::ostringstream shaders;
        for(auto file:{"src/Common.metal","src/Drain.metal"}){
            std::ifstream in(file);
            if(!in)stopFilm(@"无法读取雨膜着色器");
            shaders<<"\n#line 1 \""<<file<<"\"\n"<<in.rdbuf();
        }
        NSError *err=nil;
        auto lib=[dev newLibraryWithSource:[NSString stringWithUTF8String:shaders.str().c_str()] options:nil error:&err];
        if(!lib)stopFilm(err.localizedDescription);
        std::map<std::string,id<MTLComputePipelineState>> pipelines;
        for(std::string key:{"wetPrepare","filmStep","saveFilm"}){
            auto fn=[lib newFunctionWithName:[NSString stringWithUTF8String:key.c_str()]];
            auto pipeline=[dev newComputePipelineStateWithFunction:fn error:&err];
            if(!pipeline)stopFilm(err.localizedDescription);
            pipelines[key]=pipeline;
        }
        auto grid=[&](MTLPixelFormat fmt=MTLPixelFormatRGBA16Float,bool shared=false){
            auto desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:atlasSize height:atlasHeight mipmapped:NO];
            desc.storageMode=shared?MTLStorageModeShared:MTLStorageModePrivate;
            desc.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite;
            return [dev newTextureWithDescriptor:desc];
        };
        auto shell=grid(MTLPixelFormatRGBA32Float,true),right=grid(),up=grid();
        Tex state[]={grid(),grid()};
        auto packed=grid(MTLPixelFormatR8Unorm,true);
        auto area=MTLRegionMake2D(0,0,atlasSize,atlasHeight);
        {
            Model mesh;mesh.create();
            auto chart=bakeSheet(mesh);
            [shell replaceRegion:area mipmapLevel:0 withBytes:chart.data() bytesPerRow:sizeof(Q)*atlasSize];
            int count[wetShells+1]={};
            for(auto p:chart)count[int(p.w)]++;
            for(int k=1;k<=wetShells;k++)fprintf(stderr,"%s 关节 %2d，网格点 %d\n",logPrefix,shells[k-1],count[k]);
        }
        // 在独立缓冲区上无损压缩。查验时除了文件长度还会检查 zlib 校验和。
        struct Save {vector<uint8_t> data;std::future<bool> write;};
        std::array<Save,6> disk;
        for(auto& slot:disk)slot.data.resize(atlasSize*atlasHeight);
        // 先预热两秒，使第一帧有连续的汇流状态。缓存帧率是影片的两倍。
        int pass=0;
        constexpr int first=cut[Conning]*2;
        for(int frame=first-96;frame<=end;frame++)@autoreleasepool{
            auto cmd=[queue commandBuffer];
            auto c=[cmd computeCommandEncoder];
            auto launch=[&](std::string key,std::initializer_list<Tex> textures){
                [c setComputePipelineState:pipelines.at(key)];
                int s=0;for(Tex tex:textures)[c setTexture:tex atIndex:s++];
                [c dispatchThreads:MTLSizeMake(atlasSize,atlasHeight,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];
            };
            if(!pass)launch("wetPrepare",{shell,right,up,state[0]});
            for(int j=0;j<substeps;j++){
                WetFrame f=forces((frame-1+(j+1.f)/substeps)/48.f,pass);
                [c setBytes:&f length:sizeof(f) atIndex:0];
                launch("filmStep",{shell,right,up,state[pass%2],state[1-pass%2]});
                pass++;
            }
            if(frame>=first)launch("saveFilm",{state[pass%2],packed});
            [c endEncoding];
            [cmd commit];[cmd waitUntilCompleted];
            if(cmd.error)stopFilm(cmd.error.localizedDescription);
            if(frame<first)continue;
            auto& slot=disk[frame%disk.size()];
            if(slot.write.valid()&&!slot.write.get())stopFilm(@"雨膜缓存写入失败");
            auto& buf=slot.data;
            [packed getBytes:buf.data() bytesPerRow:atlasSize fromRegion:area mipmapLevel:0];
            slot.write=std::async(std::launch::async,[&buf,path,frame](){
                uLongf length=compressBound(buf.size());
                vector<uint8_t> compressed(length);
                if(compress2(compressed.data(),&length,buf.data(),buf.size(),Z_BEST_SPEED)!=Z_OK)return false;
                std::ofstream out(path/(std::to_string(frame)+".wet"),std::ios::binary);
                out.write(reinterpret_cast<const char*>(compressed.data()),length);
                out.close();
                return bool(out);
            });
            if(frame%96==0||frame==end){
                int moving=0,peak=0;
                double mass=0;
                for(auto q:buf){
                    if(q>62)moving++;
                    mass+=q*q*(4.841/65025.);
                    peak=max(int(q),peak);
                }
                fprintf(stderr,"%s 采样点 %d，汇流网格 %d，峰值 %d，全图平均厚度 %.4f 毫米，GPU %.4f 秒\n",logPrefix,frame,moving,peak,mass/buf.size(),cmd.GPUEndTime-cmd.GPUStartTime);
            }
        }
        for(auto& slot:disk)if(slot.write.valid()&&!slot.write.get())stopFilm(@"末帧雨膜缓存写入失败");
    }
}
