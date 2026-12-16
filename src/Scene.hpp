#pragma once
#include <simd/simd.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#include <random>
#include "Timeline.hpp"

namespace sea {
using V=simd_float3;
using Q=simd_float4;
using M=simd_float4x4;
struct V2{float x,y; V2 operator-(V2 p)const{return {x-p.x,y-p.y};}};
using std::vector;
using std::min;
using std::max;
constexpr float pi=3.14159265359f;
constexpr float tau=2*pi;
constexpr V X={1,0,0},Y={0,1,0},Z={0,0,1},O={0,0,0};
inline const M I=matrix_identity_float4x4;
inline Q q(V p,float w=0){return {p.x,p.y,p.z,w};}
inline V v(Q p){return {p.x,p.y,p.z};}
inline V norm(V p){return simd_normalize(p);}
inline V cross(V a,V b){return simd_cross(a,b);}
inline V pt(M m,V p=O){return v(simd_mul(m,q(p,1)));}
inline V dir(M m,V p){return v(simd_mul(m,q(p)));}
inline M operator*(M a,M b){return simd_mul(a,b);}
inline M axes(V x,V y,V z,V c=O){return M{q(x),q(y),q(z),q(c,1)};}
inline M at(V c){return axes(X,Y,Z,c);}
inline M rx(float a){float c=cosf(a),s=sinf(a);return axes(X,Y*c+Z*s,Z*c-Y*s);}
inline M ry(float a){float c=cosf(a),s=sinf(a);return axes(X*c-Z*s,Y,Z*c+X*s);}
inline M rz(float a){float c=cosf(a),s=sinf(a);return axes(X*c+Y*s,Y*c-X*s,Z);}
inline M aim(V o,V z,V up=Y){z=norm(z);if(fabsf(simd_dot(z,up))>.9999f)up=X;V x=norm(cross(up,z));return axes(x,cross(z,x),z,o);}
inline float sat(float a){return std::clamp(a,0.f,1.f);}
inline float ramp(float a,float b,float t){return sat((t-a)/(b-a));}
inline float ease(float a,float b,float t){float u=ramp(a,b,t);return u*u*(3-2*u);}
template<class T> inline T mix(T a,T b,float t){return a+(b-a)*t;}
inline float bell(float t,float w){return expf(-t*t/(w*w));}
// 海床向外海隆起的缓坡。脚踝和骨盆共用同一高度基准，防止上坡时脚底相对地面滑动。
inline float shoal(float z){return 7.98f*ease(86.997f,99.3f,z)*(1.f-ease(122.1f,142.9f,z));}
inline float frac(float x){return x-floorf(x);}
inline float rnd(uint32_t n){n^=n>>16;n*=0x7feb352d;n^=n>>15;n*=0x846ca68b;n^=n>>16;return float(n&0xffffff)/16777216.f;}

// 光栅化与着色都使用以米为单位的世界坐标。镜头前向指向正深度。
struct Uniforms{
    Q eye,right,up,fwd;         // 横纵视锥、近裁面和时间
    Q sun,key,sky,grade;        // 主光与闪电
    Q anchor,core,mask;
    Q legA,legB,handA,handB;
    Q buoy,extra,focus;
    Q film,fx;
    Q craft,alarm,cabin,search,storm;
    Q cue,cart,weather,lightRig; // 镜头、托架、防雨区和摄影灯位置
    Q flow; // 局部雾场的世界坐标下界与各向同性格距
    Q lampP[72],lampC[72],lampD[72]; // 局部灯的位置半径、辐亮度、方向与光锥
};
static_assert(sizeof(Uniforms)<=4096,"镜头常量不能超过四千零九十六字节");
struct Lens{
    V eye,target;
    float hfov,roll=0,exposure=1,focus=0,aperture=0;
};
struct Pose{
    M root=I,body=I,head=I;
    M upper[2],fore[2],hand[2],thigh[2],shin[2];
    V shoulder[2],elbow[2],wrist[2],knee[2],foot[2];
    float grip[2],open=0,contact=0,step=0;
    // 向下的承重脉冲与向后传导的震动独立，分别驱动镜头和甲片。
    float load=0,shock=0,catching=0;
    float t=0,act=0,moving=0;
};
// 风暴中的各次云内闪光有独立的起振、回闪和余晖。
inline float flash(float t){
    // 光照的起落按样片中探照灯和闪电各自的帧位编排，不随摄影机旋转。
    float f=t*24;
    float l=0;
    struct Pulse{float frame,amount,width;};
    constexpr Pulse lightning[]={
        {31,.22,4.1},{72,.82,2.1},{77.2,.36,1.68},{82,.134,4.1},{157,.399,4.2},{188,.32,3.2},
        {381.931,.271,.971},{476.413,.566,3.061},{479.833,.996,.962},{481.073,1.163,.657},{483.183,.673,.83},
        {506.37,.891,.631},{508.037,1.113,1.211},{509.193,.504,.603},{514.461,.801,.893},{516.09,.791,.497},{541.97,.124,.661},{543.811,1.02,1.101},{546.697,.573,1.146},{548.117,.227,.527},{550.56,1.173,.926},{552.067,.287,.614},{573.136,.421,1.07},
        {585.06,.673,1.273},{587.39,.367,1.122},{589.34,.967,.631},{592.911,.734,1.446},
        {598.77,.574,1.987},{605.11,.153,1.014},{613.87,1.133,3.583},{637.01,.797,6.164},
        // 雷云内的短回击。以快门中心为时标，保留从挡住光源的前臂到云缝的亮度差。
        {682,.19,5.1},{708.01,.127,.617},{724.17,.107,.817},{726.23,.147,.881},{727.641,.063,.781},
        {731.13,.131,.684},{732.719,.086,.916},{735.29,.133,.857},
        {754.11,.231,.733},{756.33,.186,1.181},{758.,.047,1.394},
        {767.53,1.44,1.029},{769.71,1.706,1.418},{771.939,1.09,1.216},{779.91,.351,5.14},
        {786.11,.162,.651},{788.723,.291,.936},{792.997,.196,.713},{799.14,.04,.711},{800.961,.123,1.361},
        {806.07,.486,.591},{808.01,.758,1.013},{810.731,1.164,1.607},
        {866,.53,4.7},{889,.19,6.3},{980,.367,3.81},{985,.716,2.71},{988,1.121,3.261},{991,.43,1.976},{1082,.523,6.71},{1096,.88,5.31},
        {1119,.731,5.48},{1124,.371,4.2},{1162,.13,3.7},{1240,.61,3.7},{1244,.291,4.18}
    };
    for(auto a:lightning)l+=a.amount*bell(f-a.frame,a.width);
    return l;
}
inline float rainCover(float t){
    return 1.f-ease(8.41,8.51,t)+ease(18.96,19.95,t);
}
V launch(float t);
float gate(float t);
struct Swell{float amp,len,x,z,phase,steep;};
constexpr Swell waves[]={
    {1.85f,105,.82f,.57f,2.8f,.27f},{1.08f,66,-.29f,.96f,1.25f,.24f},
    {1.15f,44,.63f,.777f,4.9f,.34f},{.53f,29,.962f,-.273f,0,.22f},
    {.42f,17,-.64f,.77f,1.1f,.22f},{.34f,12,.371f,.929f,5.1f,.14f},
    {.17f,8,.86f,.51f,2.1f,.13f},{.13f,5,-.44f,.9f,4.0f,.14f}
};
// 开场的横浪扑向渔船。入水时船台推起第二道短浪，远行时第三道浪从膝前滚过。
inline float stormLine(float x,float t){
    float r=t<13.f?93.4f+10.91f*(8.714f-t)+.224f*(x+25):t<29.f?72.4f+11.81f*(24.57f-t)+.171f*x:139.51f+11.94f*(51.86f-t)-.183f*x;
    return r+1.882f*sinf(x*.071f+t*.531f)+.663f*sinf(x*.19f-t*.84f);
}
inline float stormPeak(float t){
    return t<13?13.93f*(1-ease(9,12,t)):t<29?5.94f*ease(22.17,24.77,t)*(1-ease(25.38,28,t)):10.73f*ease(44.83,51.11,t)*(1.f-.64f*ease(52.37,55.03,t));
}
inline float stormHeight(float x,float z,float t){
    float d=z-stormLine(x,t);
    float rough=1.f+.057f*sinf(.19f*x+t*1.44f)+.022f*sinf(.471f*x-t*1.78f);
    return stormPeak(t)*rough*(bell(d,d<0?9.22f:29.3f)-bell(d+23,14)*.093f);
}
#include "Breaker.metal"
// 托架前梁先压入水中，弧形排水波在迎面涌浪上继续向外传播。
inline float bowWave(float x,float z,float t){
    if(t<23.036f||t>26.264f)return 0.f;
    float span=ease(23.036f,23.893f,t)*(1.f-ease(24.417f,26.264f,t));
    float q=fabsf(x)-12.241f;
    float r=hypotf(q,(z-71.46f)*1.14f);
    float d=r-11.46f-(t-23.916f)*11.287f-.478f*sinf(z*.96f+x*.421f-t*5.76f)-.347f*sinf(z*.461f-x*.69f+t*2.74f);
    float height=bell(d,d>0?1.563f:3.139f)-.127f*bell(d+6.237f,2.291f);
    return height*span*(3.719f+.717f*sinf(z*.537f+t*1.636f)+.76f*ease(7.3f,13.6f,q))*ease(-2,5,q);
}
inline V swell(float x,float z,float t){
    V p={x,0,z};
    for(auto s:waves){
        float k=tau/s.len,a=k*(s.x*x+s.z*z)-sqrtf(9.81f*k)*t+s.phase;
        p+=V{s.x*s.steep*cosf(a),sinf(a),s.z*s.steep*cosf(a)}*s.amp*1.246f;
    }
    p.y+=stormHeight(x,z,t)+bowWave(x,z,t);
    if(t>48.84f){
        auto rear=kickWave(x,z,t);
        p.y+=rear.height;
        p.z-=rear.slip;
    }
    if(t>23.51f&&t<25.56f){
        Wake w=wakeSample(x,z,t);
        p.y=mix(p.y,w.crest+.061f*p.y-.043f,w.weight);
        p.x-=.6693f*w.horizontal*w.weight;
        p.z+=.743f*w.horizontal*w.weight;
    }
    return p;
}
inline V beacon(float t){return swell(-53,73,t)+V{0,.25,0};}
M vessel(float t);
float alarmAt(float t);
float cabinAt(float t);
Pose perform(float t);
Lens camera(const Pose& p,int shot=-1);
Uniforms scene(const Pose& p,float aspect,int shot=-1);
}
