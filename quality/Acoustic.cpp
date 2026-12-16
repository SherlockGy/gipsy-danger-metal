#include "Model.hpp"
#include <iostream>
#include <iomanip>
#include <stdexcept>

using namespace sea;

// 沿用渲染时的镜头矩阵。每四分之一帧测距，供离线拟音计算声像、齿距、卸载和水下听感。
int main() {
    const std::string logPrefix = "[acoustic 声源跟踪][frame=" + std::to_string(clap) + "]";
    std::cout << "t,take,stroke,contact,opening,grip,shock,load,step,phase,gate,rain,water,lightning,signal,cabin,tipR,tipL";
    for(auto label:{"boat","fore","aft","core","helmet","right","left","kneeR","kneeL","footR","footL","helicR","helicL"})
        std::cout << "," << label << "Az," << label << "Dist";
    std::cout << "\n" << std::fixed << std::setprecision(7);
    int joins=0;
    for(int i=0;i<=frames*4;++i){
        float t=i/float(4*fps);
        Pose p=perform(t);
        Skeleton s=animate(p);
        Uniforms g=scene(p,16.f/9.f);
        V eye=v(g.eye),r=v(g.right),sled=launch(t);
        // 以履带下行段的链节为相位基准。两排滚轮同期受力，船架和机库各有自己的延迟。
        auto emit=[](float a){std::cout << "," << a;};
        std::cout << t;
        for(float a:{g.cue.x,p.act,p.contact,p.open,p.grip[0],p.shock,p.load,p.step,(sled.z+5.716f)/linkStep,g.cart.w,g.weather.x,g.storm.z,flash(t),g.alarm.w,g.cabin.w})
            emit(a);
        for(int j:{0,1}){
            V axis=p.knee[j]-p.foot[j];
            V near=p.foot[j]+axis*std::clamp(-p.foot[j].y/std::max(axis.y,.01f),0.f,1.f);
            emit(swell(near.x,near.z,t).y-near.y);
        }
        auto point=[&](V src){
            V delta=src-eye;
            float distance=simd_length(delta);
            if(!std::isfinite(distance))throw std::runtime_error(logPrefix+" 声源坐标无效");
            emit(simd_dot(delta,r)/std::max(.01f,distance));
            emit(distance);
        };
        point(v(g.alarm));
        point(sled+V{-11.7,-7.5,16.607});point(sled+V{-11.7,-7.5,-11.424});
        point(v(g.core));point(v(g.mask));
        for(int j:{0,1})point(pt(p.hand[j],Z*3.141f));
        for(int j:{0,1})point(p.knee[j]);
        for(int j:{0,1})point(p.foot[j]);
        for(int j:{0,1})point(pt(s[Rotor0+j]));
        std::cout << "\n";
        if(p.contact>.995f)joins++;
    }
    std::cerr << logPrefix << " 采样 " << frames*4+1 << " 组，握持 " << joins << " 组\n";
    return joins>0 ? 0 : 1;
}
