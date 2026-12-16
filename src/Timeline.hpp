#pragma once
#include <algorithm>
#include <array>
#include <cmath>
namespace sea {
// 帧号从零开始。负片按 24 帧制作，样片 30 帧的取景位置在连续时间内插值。
// 收录托架入画的整条镜头和松拳的余势，前后各留一小段，避免从动作中间切断。
enum Shot { Distress, Foundering, Deckwash, Carrier, Shutter, Conning, Threshold, Harbour, Slip, Dive, Charge, Salute, Stride, Lift, Round, Count };
constexpr int cut[Count+1]={0,72,139,206,355,395,476,534,573,613,655,707,847,957,1033,1344};
constexpr int sampleIn[Count]={-1,-1,-1,4016,4202,4252,4353,4426,4475,4524,-1,6403,-1,-1,-1};
constexpr int sampleOut[Count]={-1,-1,-1,4202,4252,4353,4426,4474,4524,4577,-1,6578,-1,-1,-1};
constexpr int frames=cut[Count], fps=24, clap=744;
constexpr float duration=frames/float(fps), impact=clap/float(fps);
inline int take(float t){
    int f=int(floorf(t*fps+.5f));
    return std::clamp(int(std::upper_bound(cut,cut+Count,f)-cut)-1,0,int(Count)-1);
}
inline float progress(int i,float t){
    return std::clamp((t*fps-cut[i])/(cut[i+1]-cut[i]),0.f,1.f);
}
inline float reference(int i,float t){
    return sampleIn[i]+progress(i,t)*(sampleOut[i]-sampleIn[i]);
}
// 片场按镜头装载，避免渔船和悬崖对远处海面、机库的反射产生串扰。
enum Sector { FullRig=0, Fleet, Workshop, Portal, Inlet, Ocean, March, Channel, GateView, PierView, WadeView, FurnaceView, ShoulderView, SlipView };
// 从机库仰望需加载崖顶和门翼远端吊耳，海上机位只保留近岸地形。两者共享风雨与光源组。
inline int environment(int set){return set==GateView||set==PierView||set==SlipView?Inlet:(set==WadeView||set==ShoulderView)?Ocean:set==FurnaceView?Channel:set;}
inline int sector(int i){
    if(i<Carrier)return Fleet;
    if(i==Carrier)return Workshop;
    if(i<=Conning)return Portal;
    if(i==Threshold)return GateView;
    if(i==Harbour)return PierView;
    // 贴水机位单独加载护胫和托架内衬，深水镜头仍然只需求解被海水遮住的基座。
    if(i==Slip)return SlipView;
    if(i<=Dive)return Inlet;
    if(i==Round)return March;
    if(i==Stride)return WadeView;
    if(i==Lift)return ShoulderView;
    if(i==Charge)return FurnaceView;
    if(i==Salute)return Channel;
    return Ocean;
}
}
