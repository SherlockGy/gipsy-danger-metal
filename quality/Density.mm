#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#include <array>
#include <vector>
#include <string>
#include <cstdio>
#include <cmath>

// 逐帧读回导出的图像。只记录直方图、相邻帧色差和高频能量，不参与成片合成。
int main(int argc,char **argv){
    const char *logPrefix="[density 胶片密度与连续性复核]";
    std::vector<uint8_t> prev;
    for(int j=1;j<argc;j++)@autoreleasepool{
        NSURL *url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[j]]];
        auto src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
        if(!src){fprintf(stderr,"%s 读取失败 %s\n",logPrefix,argv[j]);return 2;}
        CGImageRef image=CGImageSourceCreateImageAtIndex(src,0,nullptr);
        if(!image){fprintf(stderr,"%s 解码失败 %s\n",logPrefix,argv[j]);return 3;}
        int w=CGImageGetWidth(image),h=CGImageGetHeight(image);
        auto space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        std::vector<uint8_t> rgb(w*h*4),luma(w*h);
        auto ctx=CGBitmapContextCreate(rgb.data(),w,h,8,w*4,space,uint32_t(kCGBitmapByteOrder32Big)|uint32_t(kCGImageAlphaNoneSkipLast));
        if(!ctx){fprintf(stderr,"%s 创建图像缓冲区失败\n",logPrefix);return 4;}
        CGContextDrawImage(ctx,CGRectMake(0,0,w,h),image);
        CGContextRelease(ctx);CGColorSpaceRelease(space);
        CGImageRelease(image);CFRelease(src);

        // 全幅统计在显示域中进行，Rec.709 明度、百分位和相邻帧差值都用 8 位灰阶表示。
        std::array<int,256> count{};
        double delta=0,edge=0,r=0,g=0,b=0;
        int valid=prev.size()==luma.size();
        for(int y=0;y<h;y++)for(int x=0;x<w;x++){
            int i=y*w+x;
            auto p=&rgb[i*4];
            int v=(2126*p[0]+7152*p[1]+722*p[2]+5000)/10000;
            r+=p[0];g+=p[1];b+=p[2];count[v]++;luma[i]=v;
            if(valid)delta+=abs(v-prev[i]);
            if(x>1&&y>1)edge+=abs(v+luma[i-2]-2*luma[i-1])+abs(v+luma[i-2*w]-2*luma[i-w]);
        }
        double n=double(w)*h;
        printf("%s %s %d %d %.5f %.5f %.6f %.6f %.6f",logPrefix,argv[j],w,h,delta/n,edge/(2*n),r/n,g/n,b/n);
        for(auto k:count)printf(" %d",k);
        putchar('\n');
        prev.swap(luma);
    }
    return 0;
}
