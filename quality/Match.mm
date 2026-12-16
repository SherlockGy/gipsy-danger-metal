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
    double primary[3]{};
    int count=0;
    double sum=0;
    void feed(const uint8_t *q){
        int v=(q[0]*2126+q[1]*7152+q[2]*722+5000)/10000;
        for(int i=0;i<3;i++)primary[i]+=q[i];
        freq[v]++;
        count++;
        sum+=v;
    }
    int channel(int i)const{return int(std::round(primary[i]/count));}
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
        Meter full,tiles[5][8],bands[5];
        int bounds[]={0,15,31,62,126,256};
        for(int y=0;y<h;y++)for(int x=0;x<w;x++){
            auto p=buffer.data()+4*(y*w+x);
            full.feed(p);tiles[5*y/h][8*x/w].feed(p);
            int value=(p[0]*2126+p[1]*7152+p[2]*722+5000)/10000;
            for(int k=0;k<5;k++)if(value>=bounds[k]&&value<bounds[k+1])bands[k].feed(p);
        }
        const char* logPrefix="[match 测光]";
        printf("%s %s 均值 %.1f 中值 %d 上沿 %d 最高 %d",logPrefix,file.lastPathComponent.UTF8String,full.average(),full.p(.5),full.p(.95),full.p(.999));
        for(auto& m:bands){
            if(m.count)printf(" %d%%[%d,%d,%d]",int(round(100.*m.count/full.count)),m.channel(0),m.channel(1),m.channel(2));
            else printf(" 空");
        }
        printf("\n");
        if(getenv("TILES"))for(auto &row:tiles){
            for(auto &m:row)printf(" %02d,%02d,%02d",m.channel(0),m.channel(1),m.channel(2));
            printf("\n");
        }
        CGContextRelease(context);CGColorSpaceRelease(rgb);
        CGImageRelease(image);CFRelease(source);
    }
}
