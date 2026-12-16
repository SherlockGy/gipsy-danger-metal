#pragma once
#include "Scene.hpp"
namespace sea {
// 不同镜头采用不同物理格距。三维网格在每段预热开始时重新初始化，不跟随摄影机漂移。
struct FlowRegion{
    int kind,first,last,warm,sub;
    Q origin;
    std::string cacheName(int frame) const{
        return std::to_string(kind)+"_"+std::to_string(frame)+".rgz";
    }
};
constexpr FlowRegion banks[]={
    {0,0,0,0,0,{0,0,0,0}},
    {1,-1,206,24,2,{-116,-4,48,.672}},
    {2,532,598,21,2,{-77,-5,-8,.614}},
    {3,706,847,8,4,{-30.65,17.394,55.18,.158}},
    {4,956,1344,32,2,{-96,-6,26,.75}},
    // 涉水特写另开一块细网格，覆盖前脚踏入、翻卷和后脚抬起的整个区间。
    {5,846,957,35,4,{-14.93,-3.67,68.731,.177}},
    // 以离机位最近的卷浪为中心，重建托架斜切入水时在浪头下方挤出的泡沫。
    {6,572,599,14,4,{-56,-4,58,.1837}}
};
inline int bankFor(int shot){
    return shot<Carrier?1:shot==Harbour?2:shot==Slip?6:shot==Salute?3:shot==Stride?5:shot>Stride?4:0;
}
inline float volumetric(int region,float t){
    float f=t*24;
    switch(region){
        case 1:return .85f;
        case 2:return .73f*(1-ease(585,596,f));
        case 3:return .94f*ease(711,737,f)*(1-ease(834,846,f));
        case 4:return .886f;
        case 5:return .967f;
        case 6:return .994f*(1-ease(593,597,f));
        default:return 0;
    }
}
}
