#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#include <algorithm>
#include <vector>
#include <cstdio>
#include <cmath>
#include <string>
#include <stdexcept>

namespace {
// 对比编码前后的同一帧。按原始 RGB 数值读回，避免显示设备的 ICC 变换影响矩阵和量程检查。
const char* logPrefix="[delta 压片色偏与保真校验]";
struct RGB {
    size_t w=0,h=0;
    std::vector<uint8_t> data;
    explicit RGB(const char *path){
        auto url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
        auto src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nil);
        if(!src)throw std::runtime_error(std::string("无法打开 ")+path);
        auto image=CGImageSourceCreateImageAtIndex(src,0,nil);
        if(!image)throw std::runtime_error(std::string("无法解码 ")+path);
        w=CGImageGetWidth(image); h=CGImageGetHeight(image);
        data.resize(w*h*4);
        auto space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        auto raw=CGImageCreateCopyWithColorSpace(image,space);
        auto ctx=CGBitmapContextCreate(data.data(),w,h,8,4*w,space,
            uint32_t(kCGBitmapByteOrder32Big)|uint32_t(kCGImageAlphaNoneSkipLast));
        if(!raw||!ctx)throw std::runtime_error("无法读取显示色值");
        CGContextDrawImage(ctx,CGRectMake(0,0,w,h),raw);
        CGImageRelease(raw);CGContextRelease(ctx);CGColorSpaceRelease(space);
        CGImageRelease(image);CFRelease(src);
    }
    const uint8_t* p(int x,int y) const{return data.data()+4*(x+w*y);}
};
double luma(const uint8_t* x){return (2126*x[0]+7152*x[1]+722*x[2])*.0001;}

void check(const char* a,const char* b){
    RGB src(a),dst(b);
    if(src.w!=dst.w||src.h!=dst.h)throw std::runtime_error("帧尺寸不一致");
    double n=double(src.w*src.h),dark=0,crush=0,mae=0,bright=0,hot=0,mse=0,color=0,drift[3]{},ssim=0;
    // 每个八像素方格得到亮度、对比度与结构的一致性。比较的是编码损耗，不能用来判断与影视原作的相似程度。
    for(int y=0;y<src.h;y+=8)for(int x=0;x<src.w;x+=8){
        double A=0,B=0,A2=0,B2=0,AB=0,N=0;
        for(int j=y;j<std::min<int>(y+8,src.h);++j)for(int i=x;i<std::min<int>(x+8,src.w);++i){
            auto s=src.p(i,j),d=dst.p(i,j);
            double p=luma(s),q=luma(d),z=q-p;
            A+=p;B+=q;A2+=p*p;B2+=q*q;AB+=p*q;N+=1;
            for(int k=0;k<3;k++){
                double ch=double(d[k])-double(s[k]);
                drift[k]+=ch;
                color+=std::abs(ch);
            }
            mse+=z*z;mae+=std::abs(z);
            if(p<32&&p>4){dark++;crush+=q<1.5;}
            if(p>200&&p<251){bright++;hot+=q>=254;}
        }
        A/=N;B/=N;
        const double c1=6.5025,c2=58.5225;
        ssim+=N*(2*A*B+c1)*(2*(AB/N-A*B)+c2)/((A*A+B*B+c1)*(A2/N+B2/N-A*A-B*B+c2));
    }
    auto label=[NSString stringWithUTF8String:b].lastPathComponent.UTF8String;
    printf("%s %s %.4f %.4f %.4f %.4f %.4f %.4f %.6f %.6f %.6f\n",logPrefix,label,
       drift[0]/n,drift[1]/n,drift[2]/n,color/(3*n),mae/n,10*std::log10(n*255.*255./std::max(1.e-18,mse)),
       ssim/n,crush/std::max(dark,1.),hot/std::max(bright,1.));
}
}
int main(int argc,char** argv){
    if(!(argc%2)||argc<3){
        fprintf(stderr,"%s 需要成对输入原图与回读帧。\n",logPrefix);
        return 2;
    }
    try{
        for(int i=1;i<argc;i+=2)@autoreleasepool{check(argv[i],argv[i+1]);}
    }catch(const std::exception& e){fprintf(stderr,"%s %s\n",logPrefix,e.what());return 3;}
}
