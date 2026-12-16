#pragma once
#import <CoreText/CoreText.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include "Insignia.hpp"

namespace sea::finish {
// 动作文件不依赖专用着色器。把附着在关节局部的旧漆、雨痕和识别标识写成标准材质贴图。
constexpr int tileSize=1024;
enum Painting { Luster, Micro, Vessel, Badge, Signature, Serial, Shoulder, Count };
struct Pixel {uint8_t r,g,b,a;};
static_assert(sizeof(Pixel)==4,"图集采用每通道八位的四通道像素");

inline uint8_t encode(float x){return uint8_t(std::lround(255*sat(x)));}
inline float srgb(float x){
    return x<=.0031308f?12.92f*x:1.055f*powf(x,.41666667f)-.055f;
}
inline Pixel color(V rgb){
    return {encode(srgb(rgb.x)),encode(srgb(rgb.y)),encode(srgb(rgb.z)),255};
}
inline float tile(float u,float v,int nx,int ny,int seed){
    // 周期格点保证跨边界的值与斜率连续。横向应力、纵向水痕和密集砂眼采用不同格距。
    float x=frac(u)*nx,y=frac(v)*ny;
    int ix=int(x),iy=int(y);
    auto corner=[&](int i,int j){
        return rnd(((ix+i)%nx)*7919U+((iy+j)%ny)*6841U+seed*6323U);
    };
    float a=ease(0,1,frac(x)),b=ease(0,1,frac(y));
    return mix(mix(corner(0,0),corner(1,0),a),mix(corner(0,1),corner(1,1),a),b);
}

inline bool plate(int m){
    switch(m){
        case Blue:case BluePlate:case Slate:case Dark:case Black:case BlackPlate:case Red:
        case CastIron:case Brass:case Steel:case Piston:case Chrome:case Silver:case Oxide:
        case White:case Warning:case Emblem:case Jet:return true;
        default:return false;
    }
}
inline int paintFor(int m){
    if(m==Graphic)return Badge;
    if(m==Mark34)return Shoulder;
    if(m==Letters)return Signature;
    if(m==Code)return Serial;
    return -1;
}
inline V2 paintUV(const Vertex& a,int m,int j){
    V p=v(a.pos);
    if(m==Graphic)return {1-a.uv.x,a.uv.y};
    if(m==Letters)return a.uv;
    if(m==Code)return {j==Head||j==Fore0?1.f-a.uv.x:a.uv.x,.267f+.733f*a.uv.y};
    float x=j==Cap0?(p.x+2.386f)*1.163f:(p.x-4.386f)*1.161f;
    float y=j==Cap0?(p.y-.794f)*.936f-.23f*x:(p.y+.791f)*.804f+.229f*x;
    return {.5f+x*.25f,.5f-y*.25f};
}
inline V2 panelUV(V p,int plane,int j){
    // 同一面内使用同一方向的正投影。在圆弧转向处复制边界顶点，三角形内不会拉长材质。
    float s=.11273f;
    float u=plane==0?p.z:p.x;
    float v=plane==1?p.z:p.y;
    return {u*s+frac(.713f*j),-v*s+frac(.331f*j)};
}
inline float box(float x,float y,float a,float b,float chamfer=0){
    float dx=fabsf(x)-a,dy=fabsf(y)-b;
    return max(max(dx,dy),dx+dy+chamfer);
}
inline float stencil(float x,float y,int k){
    float f;
    if(k==3){
        float a=box(x,fabsf(y)-.513f,.646f,.475f,.218f);
        float hole=box(x+.176f,fabsf(y)-.508f,.461f,.191f);
        f=max(min(max(a,-hole),box(x-.077f,y,.376f,.151f)),-box(x+.55f,fabsf(y)-.47f,.276f,.136f));
    }else{
        f=min(box(x-.259f,y,.162f,.985f),box(x,y+.217f,.657f,.164f));
        f=min(f,box(x-.427f*y+.504f,y-.424f,.171f,.552f));
    }
    return 1.f-ease(-.004f,.004f,max(f,.024f-fabsf(x+.079f)));
}

inline NSData *png(const vector<Pixel>& data,int w,int h){
    auto colors=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    auto provider=CGDataProviderCreateWithData(nullptr,data.data(),4*w*h,nullptr);
    auto img=CGImageCreate(w,h,8,32,w*4,colors,kCGImageAlphaNoneSkipLast,provider,nullptr,true,kCGRenderingIntentDefault);
    NSMutableData *bytes=[NSMutableData data];
    auto dest=CGImageDestinationCreateWithData((__bridge CFMutableDataRef)bytes,CFSTR("public.png"),1,nullptr);
    CGImageDestinationAddImage(dest,img,nullptr);
    bool ok=CGImageDestinationFinalize(dest);
    CFRelease(dest);CGImageRelease(img);CGDataProviderRelease(provider);CGColorSpaceRelease(colors);
    if(!ok)throw std::runtime_error("材质打包失败");
    return bytes;
}

inline vector<Pixel> original(){
    // 胸甲彩绘沿用正片的矢量路径，字样从本机字形直接栅格化，未引入电影截帧。
    vector<Pixel> a(tileSize*tileSize,{0,0,0,0});
    auto space=CGColorSpaceCreateDeviceRGB();
    auto ctx=CGBitmapContextCreate(a.data(),tileSize,tileSize,8,tileSize*4,space,kCGImageAlphaPremultipliedLast);
    CGContextSetRGBFillColor(ctx,1,1,1,1);
    auto label=[&](NSString *s,CFStringRef fontName,float size,float y){
        CTFontRef font=CTFontCreateWithName(fontName,size,nullptr);
        auto attrs=@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font,
            (__bridge NSString*)kCTForegroundColorFromContextAttributeName:@YES};
        auto str=[[NSAttributedString alloc]initWithString:s attributes:attrs];
        auto line=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)str);
        double len=CTLineGetTypographicBounds(line,nullptr,nullptr,nullptr);
        CGContextSetTextPosition(ctx,(tileSize-len)*.5,y);CTLineDraw(line,ctx);
        CFRelease(line);CFRelease(font);
    };
    label(@"GD - 34   //   PPDC",CFSTR("Menlo-Bold"),82,862);
    label(@"Gipsy Danger",CFSTR("SnellRoundhand-Bold"),161,594);
    paintInsignia(ctx);
    CGContextRelease(ctx);CGColorSpaceRelease(space);
    return a;
}

struct Bake{
    vector<float> relief;
    vector<Pixel> plateMap,roughMap,slopeMap;
    vector<Pixel> base;
    Bake():relief(tileSize*tileSize),plateMap(relief.size()),roughMap(relief.size()),
           slopeMap(relief.size()),base(original()){
        // 细小的表面凹蚀和不规则的干湿边界以同一高度样本驱动，法线与粗糙度互相对应。
        constexpr int n=tileSize;
        for(int i=0;i<n*n;++i){
            float u=(i%n+.5f)/n,v=(i/n+.5f)/n;
            float iron=.443f*tile(u,v,7,8,1)+.314f*tile(u,v,19,23,2)
                      +.171f*tile(u,v,53,49,3)+.072f*tile(u,v,137,121,4);
            float wobble=.021f*tile(u,v,16,11,13)+.002f*tile(u,v,74,26,12);
            float trail=tile(u+wobble,v,179,6,5);
            float grain=tile(u,v,681,576,9);
            float stroke=tile(u+wobble,v,472,14,8);
            float wet=ease(.331f,.777f,.493f*iron+.31f*trail+.197f*stroke);
            float pits=ease(.793f,.95f,grain*.781f+.219f*trail)*ease(.43f,.71f,iron);
            float salt=ease(.56f,.83f,.61f*trail+.39f*grain);
            float edge=tile(u,v+.096f*sinf(u*tau),19,617,17);
            float scuff=ease(.873f,.993f,edge)*ease(.46f,.79f,stroke);
            float nick=tile(u,v,216,271,23);
            float bead=ease(.833f,.994f,nick)*(.314f+.69f*wet);
            float rough=sat(.921f-.429f*wet+.168f*(grain-.37f)+.097f*salt+.111f*pits-.11f*bead);
            float metal=sat(.617f+.611f*scuff+.36f*grain-.19f*salt+.49f*pits);
            float gain=sat(.76f+.37f*(iron-.47f)+.106f*scuff-.19f*pits+.09f*salt+.047f*(grain-.53f)-.086f*wet);
            plateMap[i]=color(V{gain+.026f*salt,gain,gain-.041f*salt});
            roughMap[i]={255,encode(rough),encode(metal),255};
            relief[i]=.147f*iron+.053f*trail+.047f*stroke+.06f*grain-.207f*pits-.062f*scuff+.271f*bead;
        }
        auto h=[&](int x,int y){return relief[((y+n)%n)*n+(x+n)%n];};
        for(int i=0;i<n*n;++i){
            int x=i%n,y=i/n;
            V p=norm(V{h(x-1,y)-h(x+1,y),h(x,y+1)-h(x,y-1),.981f});
            slopeMap[i]={encode(.5f+.5f*p.x),encode(.5f+.5f*p.y),encode(.5f+.5f*p.z),255};
        }
    }
    NSData *image(int which){
        constexpr int n=tileSize;
        if(which==Luster)return png(roughMap,n,n);
        if(which==Micro)return png(slopeMap,n,n);
        if(which==Vessel)return png(plateMap,n,n);
        int rows=which==Shoulder?n:which==Badge?n/2:n/4;
        vector<Pixel> output(rows*n);
        for(int i=0;i<rows*n;++i){
            int x=i%n,y=i/n;
            float u=(x+.5f)/n,v=(y+.5f)/rows;
            float h=relief[i];
            V paint=which==Serial?V{.021f,.029f,.036f}:V{.036f,.069f,.091f};
            V ink{.633f,.557f,.409f};
            float alpha=0;
            if(which==Shoulder){
                float px=(u-.5f)*4,py=(.5f-v)*4;
                alpha=max(stencil((px+.894f)/1.163f,(py+.16f)/1.016f,3),
                          stencil((px-.891f)/1.163f,(py-.16f)/1.016f,4));
                float a=.5f+px*.28f,b=.75f-(py-1.516f)*.73f;
                if(a>0&&a<1&&b>.51f&&b<1)
                    alpha=max(alpha,base[int(b*n*.5f)*n+int(a*n)].r/255.f);
            }else{
                int start=which==Badge?n/2:which==Signature?n/4:0;
                auto c=base[i+start*n];
                alpha=c.a/255.f;
                if(which==Badge){
                    V r=V{float(c.r),float(c.g),float(c.b)}/255.f;
                    ink=r*r*V{.617f,.394f,.322f};
                }
            }
            float age=.73f+.167f*sin(26.1f*h);
            alpha*=age*(1.f-.741f*ease(.232f,.344f,h));
            float blend=ease(0,.007f,min(min(u,1-u),min(v,1-v)));
            output[i]=color(mix(paint,ink,blend*alpha)*(.697f+.56f*h));
        }
        return png(output,n,rows);
    }
};
}
