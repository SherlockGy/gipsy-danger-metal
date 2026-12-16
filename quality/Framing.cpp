#include "Model.hpp"
#include <iostream>
using namespace sea;
// 在样片的 1280 × 720 坐标系中测量投影。逆投影按深度或指定竖直平面给出布景锚点。
int main(){
    float f,x,y,z;
    int k;
    char op;
    while(std::cin>>f>>k>>op>>x>>y>>z){
        auto p=perform(f/24.f);
        Uniforms g=scene(p,16.f/9);
        auto s=movingTrain(animate(p),p.t);
        M m=k==-1?at(launch(p.t)):k==-2?at(pt(p.body)):k==-3?at(Z*(p.step*11.6f)):k==-4?at(V{g.legB.x,0,g.legB.z}):s[k];
        V e=v(g.eye),r=v(g.right),u=v(g.up),n=v(g.fwd),pos=V{x,y,z};
        V o=pt(m);
        if(op=='m'){
            // 在刚体局部坐标中返回原点、基底、摄影机和投影视野，供连贯运动拟合使用。
            M view=simd_inverse(p.body);
            auto emit=[](V a){printf("%.7f %.7f %.7f ",a.x,a.y,a.z);};
            emit(pt(view,o));
            for(V a:{X,Y,Z})emit(dir(view,dir(m,a)));
            emit(pt(view,e));
            for(V a:{r,u,n})emit(dir(view,a));
            printf("%.8f %.8f\n",g.right.w,g.up.w);
        }else if(op=='u'){
            V a=pt(m,pos);
            printf("%.1f %d 世界位置 %.2f %.2f %.2f\n",f,k,a.x,a.y,a.z);
        }else if(op=='i'){
            // 取立足与推进两侧在水面的真实交截高度，反推浪唇拍到腿甲的时间。
            printf("%.1f %.3f",f,p.t);
            for(auto gLeg:{g.legA,g.legB}){
                V knee=v(gLeg);
                V w=swell(knee.x,knee.z,p.t);
                printf(" %+.1f %+.1f %+.1f 浪差%+.1f",knee.x,w.y,knee.z,knee.z-stormLine(knee.x,p.t));
            }
            printf("\n");
        }else if(op=='l'||op=='L'){
            // 标定时从图像坐标和光轴距离回算胸坐标系中的手腕位置。
            V right=pt(simd_inverse(m),p.wrist[op=='L']),elbow=pt(simd_inverse(m),p.elbow[op=='L']);
            V d=e+n*z+r*((x/640-1)*g.right.w*z)+u*((1-y/360)*g.up.w*z);
            V a=pt(simd_inverse(m),d);
            printf("%5.1f  肘 %.2f %.2f %.2f  腕 %.2f %.2f %.2f  原深度 %.2f  目标 %.2f %.2f %.2f\n",f,elbow.x,elbow.y,elbow.z,right.x,right.y,right.z,simd_dot(p.wrist[op=='L']-e,n),a.x,a.y,a.z);
        }else if(op=='b'){
            // 从每个画面分区反推最靠上的实际浪尖，输出横向位置、浪脊相位、高度与距离。
            constexpr int count=16;
            std::array<float,count> top,phase,qs,sy,depth;
            top.fill(2000);phase.fill(0);qs.fill(0);sy.fill(0);depth.fill(0);
            for(float q=-18.f;q<=18.f;q+=.079f)for(float a=-5.f;a<21.f;a+=.057f){
                float ax=-28.13f+.743f*q-.6693f*a,az=80.61f+.6693f*q+.743f*a;
                V p0=swell(ax,az,p.t),d=p0-e;
                float z0=simd_dot(d,n);
                if(z0<std::max(.1f,y))continue;
                int bin=int((1.f+simd_dot(d,r)/(g.right.w*z0))*count*.5f);
                if(bin<0||bin>=count)continue;
                float h=360*(1.f-simd_dot(d,u)/(g.up.w*z0));
                Wake wave=wakeSample(ax,az,p.t);
                if(x>0&&wave.span<x)continue;
                if(x<0&&wave.span>-x)continue;
                if(h>=top[bin])continue;
                top[bin]=h;qs[bin]=q;phase[bin]=wave.span;sy[bin]=p0.y;depth[bin]=z0;
            }
            printf("%.1f",f);
            for(int i=0;i<count;i++)printf(" %.1f %.2f %.2f %.2f %.2f",top[i],qs[i],phase[i],sy[i],depth[i]);
            printf("\n");
        }else if(op=='w'){
            V a=e+n*x+r*y;
            V sea=swell(a.x,a.z,p.t);
            printf("%.1f  镜位 %.2f %.2f %.2f  水面 %.2f %.2f %.2f  浪头 %.2f  高差 %.2f\n",f,e.x,e.y,e.z,sea.x,sea.y,sea.z,stormLine(sea.x,p.t),a.y-sea.y);
        }else if(op=='p'){
            V d=pt(m,pos)-e;
            float depth=simd_dot(d,n);
            printf("%.1f %d    %.2f %.2f %.2f  →  %.1f %.1f    深度 %.1f\n",f,k,x,y,z,640*(1+simd_dot(d,r)/(depth*g.right.w)),360*(1-simd_dot(d,u)/(depth*g.up.w)),depth);
        }else{
            V d=n+r*((x/640-1)*g.right.w)+u*((1-y/360)*g.up.w);
            float depth=op=='x'?(o.x+z-e.x)/d.x:op=='y'?(o.y+z-e.y)/d.y:op=='z'?(o.z+z-e.z)/d.z:z;
            V a=e+d*depth-o;
            printf("%.1f %d    %.0f %.0f  →  %.2f %.2f %.2f   深度 %.1f\n",f,k,x,y,a.x,a.y,a.z,depth);
        }
    }
}
