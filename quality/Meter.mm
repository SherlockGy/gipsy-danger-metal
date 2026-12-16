#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#include <cstdio>
#include <array>
#include <vector>
#include <cmath>
#include <algorithm>

// 在未压缩输出上核对夜景曝光。不改变图像，按 Rec.709 亮度系数计算 8 位显示域的分位数。
struct Meter {
    std::array<long,256> freq{};
    int count=0;
    double sum=0;
    void feed(const uint8_t *q){
        int v=(q[0]*2126+q[1]*7152+q[2]*722+5000)/10000;
        freq[v]++;
        count++;
        sum+=v;
    }
    double average()const{return sum/count;}
    int p(double frac)const{
        long total=0,want=std::lround(frac*count);
        for(int k=0;k<256;k++)if((total+=freq[k])>=want)return k;
        return 255;
    }
    double fraction(int low,int high)const{
        double n=0;
        for(int i=low;i<=high;i++)n+=freq[i];
        return n*100./count;
    }
};
int main(int argc,char **argv){
    for(int i=1;i<argc;i++)@autoreleasepool{
        NSString *file=[NSString stringWithUTF8String:argv[i]];
        NSURL *url=[NSURL fileURLWithPath:file];
        CGImageSourceRef source=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
        if(!source)return 2;
        CGImageRef image=CGImageSourceCreateImageAtIndex(source,0,nullptr);
        if(!image)return 3;
        int w=CGImageGetWidth(image),h=CGImageGetHeight(image);
        std::vector<uint8_t> buffer(w*h*4);
        auto rgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        auto context=CGBitmapContextCreate(buffer.data(),w,h,8,4*w,rgb,uint32_t(kCGBitmapByteOrder32Big)|uint32_t(kCGImageAlphaNoneSkipLast));
        if(!context)return 4;
        CGContextDrawImage(context,CGRectMake(0,0,w,h),image);
        Meter full,center;
        for(int y=0;y<h;y++)for(int x=0;x<w;x++){
            auto p=buffer.data()+4*(y*w+x);
            full.feed(p);
            // 中心区域用于核对正面机位上的主体，不能替代每一帧的精确机甲遮罩。
            if(x>=w*3/10&&x<w*7/10&&y>=h/6&&y<h*5/6)center.feed(p);
        }
        NSString *prefix=[NSString stringWithFormat:@"[meter 明暗检验][file=%@]",file];
        printf("%s 位深 %zu 全幅均值 %.2f 中区均值 %.2f 明度分位 5%% %d 50%% %d 95%% %d 99.8%% %d 近黑 %.4f%% 近白 %.4f%%\n",
            prefix.UTF8String,CGImageGetBitsPerComponent(image),full.average(),center.average(),full.p(.05),full.p(.5),full.p(.95),full.p(.998),full.fraction(0,3),full.fraction(251,255));
        CGContextRelease(context);CGColorSpaceRelease(rgb);
        CGImageRelease(image);CFRelease(source);
    }
}
