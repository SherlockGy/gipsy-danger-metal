#include <metal_stdlib>
using namespace metal;
constant float pi=3.14159265359f;
constant float tau=6.28318530718f;
constant float3 ice=float3(.53,.82,1),gold=float3(1,.35,.089);
struct U{
    float4 eye,right,up,fwd,sun,key,sky,grade,anchor,core,mask,legA,legB,handA,handB,buoy,extra,focus,film,fx,craft,alarm,cabin,search,storm;
    float4 cue,cart,weather,lightRig,flow;
    float4 lampP[72],lampC[72],lampD[72];
};
constexpr sampler wrap(address::repeat,filter::linear,mip_filter::linear);
constexpr sampler linearEdge(address::clamp_to_edge,filter::linear);
constexpr sampler pointEdge(address::clamp_to_edge,filter::nearest);
float sq(float x){return x*x;}
float3 sq(float3 x){return x*x;}
float len2(float2 v){return dot(v,v);}
float len2(float3 v){return dot(v,v);}
float gauss(float x){return exp(-x*x);}
// 三次回击照亮发射井。先见门外的蓝光，近景的眩光只持续几个快门。
float gateSky(float f){
    float early=.386*gauss((f-369.071)/.544)+.746*gauss((f-371.099)/.657);
    float bolt=.564*gauss((f-377.184)/.534)+1.433*gauss((f-379.926)/.507)+1.106*gauss((f-378.976)/.566);
    float echo=1.373*gauss((f-384.38)/.593);
    return early+bolt+echo;
}
float canopySky(float f){
    float first=.193*gauss((f-407.93)/2.341)+.967*gauss((f-410.343)/.854)+.281*gauss((f-411.97)/1.134);
    float second=.267*gauss((f-420.94)/1.027)+.396*gauss((f-422.183)/.931)+.317*gauss((f-424.61)/1.14);
    return first+second;
}
float shedSky(float f){
    float first=smoothstep(333.27,334.44,f)*(1.-smoothstep(339.073,340.383,f));
    float second=smoothstep(345.3,346.773,f)*(1.-smoothstep(349.48,350.727,f));
    return first*(.461+.503*smoothstep(335.46,337.799,f))+second*(.238+.171*smoothstep(347.,349.,f));
}
float hash(uint x){
    x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;x^=x>>16;
    return float(x&0xffffffu)/16777216.f;
}
float hash2(uint2 p){return hash(p.x+123781*p.y);}
float noise(float2 p){
    float2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
    uint2 n=uint2(int2(i));
    return mix(mix(hash2(n),hash2(n+uint2(1,0)),f.x),mix(hash2(n+uint2(0,1)),hash2(n+1),f.x),f.y);
}
float fb(float2 p){
    float s=0.,a=.52;
    for(int j=0;j<5;j++){s+=a*noise(p);p=float2(1.78*p.x+1.08*p.y,1.78*p.y-1.08*p.x);a*=.5;}
    return s;
}
float3 ray(float2 uv,constant U &g){
    float2 p=uv*float2(2,-2)+float2(-1,1)-g.film.xy;
    return normalize(g.fwd.xyz+g.right.xyz*(p.x*g.right.w)+g.up.xyz*(p.y*g.up.w));
}
float4 project(float3 p,constant U &g){
    float3 d=p-g.eye.xyz;
    float z=dot(d,g.fwd.xyz);
    return float4(dot(d,g.right.xyz)/g.right.w+z*g.film.x,dot(d,g.up.xyz)/g.up.w+z*g.film.y,z-g.fwd.w,z);
}
float2 toUV(float4 p){return p.xy/p.w*float2(.5,-.5)+.5;}
float3 pointAt(float2 uv,float z,constant U &g){float3 d=ray(uv,g);return g.eye.xyz+d*(z/dot(d,g.fwd.xyz));}
float viewZ(float depth,constant U &g){return g.fwd.w/max(.000001,1.-depth);}
float3 mist(float3 c,float3 p,constant U& g){
    float3 d=p-g.eye.xyz;float l=length(d);d/=max(.001,l);
    float back=pow(saturate(dot(d,normalize(g.sun.xyz*float3(1,.3,1)))),6.);
    float hot=pow(saturate(dot(d,normalize(g.key.xyz*float3(1,.26,1)))),12.);
    float3 fog=float3(.079,.159,.209)*(.481+back*1.14)+hot*float3(.131,.116,.084)+g.sun.w*ice*(.426+back*.72);
    float a=1.-exp(-max(l-12.,0.)*(.000536+.00276*exp(-max(0.,p.y)*.162))*(.49+.69*smoothstep(42.,210.,l)));
    return mix(c,fog*(.412+.164*back),a);
}
// 用离屏正交投影采集机甲的遮挡，两个方向分别为逆光和侧光。
float4 lightSpace(float3 p,float3 L,constant U &g){
    float3 z=normalize(L),x=normalize(cross(float3(0,1,0),z)),y=cross(z,x);
    p-=g.anchor.xyz;
    return float4(dot(p,x)/g.anchor.w,dot(p,y)/g.anchor.w,.5-dot(p,z)/180.,1.);
}
float visibility(float3 p,float3 L,depth2d<float> map,constant U& g,float bias){
    float3 d=lightSpace(p,L,g).xyz;
    float2 uv=d.xy*float2(.5,-.5)+.5;
    if(any(abs(d.xy)>.997))return 1.;
    constexpr sampler pc(address::clamp_to_edge,filter::linear,compare_func::less_equal);
    float m=0.;
    float w=1./float(map.get_width());
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)
        m+=map.sample_compare(pc,uv+float2(x,y)*w,d.z-bias/180.);
    return m/9.;
}
struct Quad{float4 p[[position]];float2 uv;};
vertex Quad triangle(uint i[[vertex_id]]){
    float2 st=float2((i<<1)&2,i&2);
    return {float4(st*float2(2,-2)+float2(-1,1),.999999,1),st};
}

// 第一张记录表面自发光或背景，水膜和基底分别保留独立的法线与光泽。
struct Surface {
    float4 light [[color(0)]];
    float4 normal [[color(1)]];
    float4 substrate [[color(2)]];
    float4 skin [[color(3)]];
    // 经过关节变换的金属磨纹方向，长度记录各向异性。第四路单独保留珠滴覆盖率。
    float4 fibre [[color(4)]];
};
