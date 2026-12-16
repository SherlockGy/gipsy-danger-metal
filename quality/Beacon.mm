#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#include <cstdio>
#include <array>
#include <vector>
#include <cmath>
#include <algorithm>


// 在原始像素上测光，先定位炉心与四盏车灯，再按中心矩求摄影机起伏。
struct Center {
    double x=0,y=0,energy=0;
    void feed(double col,double row,double a){
        x+=col*a;y+=row*a;energy+=a;
    }
    void write()const{
        double d=std::max(.00001,energy);
        printf(" %.2f %.2f",x/d,y/d);
    }
};
int main(int argc,char **argv){
    bool water=argc>1&&!strcmp(argv[1],"--water");
    for(int i=water?2:1;i<argc;i++)@autoreleasepool{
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

        std::array<Center,5> c;
        for(int y=0;y<h;y++)for(int x=0;x<w;x++){
            auto p=buffer.data()+4*(y*w+x);
            double u=(x+.5)*1280/w,v=(y+.5)*720/h;
            if(water){
                // 蓝灯经泡沫折射后出现重影。窄核追踪最亮的灯口，宽核追踪雾沫的尺度。
                if(u>783&&p[2]>164&&p[2]>p[0]&&p[1]>138){
                    double k=std::max(0.,p[0]+p[1]*.616+p[2]*.384-228.);
                    double l=std::max(0.,p[1]*.749+p[2]*.251-169.);
                    c[0].feed(u,v,k*k);
                    c[1].feed(u,v,l*l);
                    c[2].feed(u*u,v*v,l*l);
                    c[3].feed(u,v,1);
                }
                continue;
            }
            if(u>633&&u<781&&v>76&&v<168){
                double a=std::max(0.,p[0]-.536*p[1]-.464*p[2]-26.);
                c[0].feed(u,v,a*a);
            }
            if(u>621&&u<1002&&v>466&&v<636){
                double a=std::max(0.,.24*p[0]+.64*p[1]+.12*p[2]-177.);
                if(p[2]>p[1]*.93&&p[1]>p[0]*.96&&p[2]>237)
                    c[1+(v>550)*2+(u>804)].feed(u,v,a*a);
            }
        }
        if(water){
            c[0].write();
            c[1].write();
            double d=std::max(.0001,c[1].energy);
            auto width=[&](double v,double v2){return sqrt(std::max(0.,v2/d-v*v/(d*d)));};
            printf(" %.1f %.1f %.1f",width(c[1].x,c[2].x),width(c[1].y,c[2].y),c[3].energy*100./w/h);
        }else for(auto& a:c)a.write();
        printf("\n");
        CGContextRelease(context);CGColorSpaceRelease(rgb);
        CGImageRelease(image);CFRelease(source);
    }
}
