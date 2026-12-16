#pragma once
#include "Model.hpp"
namespace sea {
// 将求解区域绑定到运动部件的局部坐标。额头至下颌采用圆柱投影，平直甲片按外侧方向展开。
constexpr int atlasSize=2048,atlasHeight=4096;
constexpr int shells[]={Head,Chest,Cap0,Cap1,Hand0,Hand1,Fore0,Fore1,
                        Chest,Spine,Hips,Cap0,Cap1,Arm0,Arm1,Fore0,Fore1,
                        Thigh0,Thigh1,Thigh0,Thigh1,Leg0,Leg1,Leg0,Leg1};
constexpr int wetShells=std::size(shells);
#include "RunoffTile.metal"
struct FilmPatch{
    int kind;
    float depth;
    V2 uv;
};
inline FilmPatch patchAt(const Vertex &vertex,bool extra=false){
    int bone=int(vertex.pos.w)>>6;
    V p=v(vertex.pos);
    if(extra){
        auto s=drainTile(bone,p.x,p.y,p.z);
        return {s.id,s.depth,{s.u,s.v}};
    }
    float u;
    int side=bone%2;
    float s=side?1.f:-1.f;
    auto map=[](int id,float d,float u,float v,int x,int y,int width,int height)->FilmPatch{
        return {id,d,{(x+3+sat(u)*(width-6))/atlasSize,(y+3+sat(v)*(height-6))/atlasHeight}};
    };
    switch(bone){
        case Head:
            u=.5f+atan2f(1.186f*p.x,p.z-.116f)/3.361f;
            return map(1,simd_length(V{p.x,0,p.z-.116f}),u,(p.y+2.87f)/6.27f,0,0,2048,1024);
        case Chest:
            u=.5f+atan2f(.667f*p.x,p.z)/3.256f;
            return map(2,simd_length(V{p.x,0,p.z}),u,(p.y+3.19f)/10.946f,0,1024,1280,512);
        case Cap0:case Cap1:
            return map(3+side,p.z,.5f+p.x/10.36f,(p.y+3.926f)/9.14f,1280+384*side,1024,384,512);
        case Hand0:case Hand1:
            return map(5+side,s*p.x,.5f+s*p.y/5.48f,(p.z+1.6f)/5.906f,512*side,1536,512,512);
        case Fore0:case Fore1:
            return map(7+side,s*p.x,.5f-s*p.z/8.18f,(p.y+12.47f)/13.18f,1024+512*side,1536,512,512);
        default:return {0,0,{-1,-1}};
    }
}
// 将有倒角和凸起的真实三角形光栅化到图集。每个网格点保留最外层装甲的局部坐标。
inline vector<Q> bakeSheet(const Model& model){
    vector<Q> local(atlasSize*atlasHeight,Q{0,0,0,0});
    vector<float> depth(local.size(),-1e6f);
    auto& mesh=model.verts;
    auto& ix=model.indices;
    for(bool rear:{false,true})for(size_t i=0;i<ix.size();i+=3){
        auto& a=mesh[ix[i]];auto& b=mesh[ix[i+1]];auto& c=mesh[ix[i+2]];
        auto first=patchAt(a,rear);
        if(!first.kind)continue;
        auto second=patchAt(b,rear),third=patchAt(c,rear);
        if(first.kind!=second.kind||first.kind!=third.kind)continue;
        if(first.depth<=0.f&&second.depth<=0.f&&third.depth<=0.f)continue;
        V pa=v(a.pos),pb=v(b.pos),pc=v(c.pos);
        if(first.kind<=2&&max(pa.z,max(pb.z,pc.z))<-.42f)continue;
        auto flat=[](V2 uv){return V{uv.x*atlasSize,uv.y*atlasHeight,0};};
        V s=flat(first.uv),t=flat(second.uv),r=flat(third.uv);
        V lo=simd_min(s,simd_min(t,r)),hi=simd_max(s,simd_max(t,r));
        if(hi.x-lo.x>atlasSize*.49f)continue;
        V u=t-s,w=r-s;
        float det=u.x*w.y-u.y*w.x;
        if(fabsf(det)<1e-7f)continue;
        for(int y=int(lo.y);y<=int(hi.y);++y)for(int x=int(lo.x);x<=int(hi.x);++x){
            V p=V{x+.5f,y+.5f,0}-s;
            float m=(w.y*p.x-w.x*p.y)/det,n=(u.x*p.y-u.y*p.x)/det;
            if(m<0||n<0||m+n>1.f)continue;
            int j=y*atlasSize+x;
            float d=first.depth*(1.f-m-n)+second.depth*m+third.depth*n;
            if(d<=depth[j])continue;
            depth[j]=d;
            local[j]=q(pa+(pb-pa)*m+(pc-pa)*n,first.kind);
        }
    }
    return local;
}
}
