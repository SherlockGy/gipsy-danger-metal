#pragma once
#include "Model.hpp"
#include <limits>
namespace sea {
namespace {
// 用世界空间包围盒剔除远离对侧手掌的零件，再进行三角形边与面的相交测试。
struct Triangle{V p,e,f,lo,hi;};
static bool intersects(V o,V edge,const Triangle& t){
    V p=cross(edge,t.f);
    float a=simd_dot(t.e,p);
    if(fabsf(a)<1e-7f)return false;
    float div=1/a;
    V q=o-t.p;
    float u=simd_dot(q,p)*div;
    if(u<0||u>1)return false;
    V s=cross(q,t.e);
    float v=simd_dot(edge,s)*div;
    if(v<0||u+v>1)return false;
    float w=simd_dot(t.f,s)*div;
    return w>.0001f&&w<.9999f;
}
static bool edges(const Triangle& a,const Triangle& b){
    return intersects(a.p,a.e,b)||intersects(a.p,a.f,b)||intersects(a.p+a.e,a.f-a.e,b);
}
// 每个指节有一棵局部包围盒树。动画播放时只需要变换树节点，避免反复构建三角网格。
struct Branch{
    V center,extent;
    int start,count,left=-1,right=-1;
};
struct Shape{
    vector<Triangle> mesh;
    vector<Branch> tree;
    int build(int start,int end){
        V lo=mesh[start].lo,hi=mesh[start].hi;
        for(int k=start+1;k<end;k++){
            lo=simd_min(lo,mesh[k].lo);
            hi=simd_max(hi,mesh[k].hi);
        }
        int id=tree.size();
        V span=hi-lo;
        tree.push_back({(hi+lo)*.5f,span*.5f,start,end-start});
        if(end-start>6){
            int mid=(start+end)/2;
            int axis=span.x>=max(span.y,span.z)?0:span.y>span.z?1:2;
            std::nth_element(mesh.begin()+start,mesh.begin()+mid,mesh.begin()+end,[axis](auto& a,auto& b){
                return a.lo[axis]+a.hi[axis]<b.lo[axis]+b.hi[axis];
            });
            int left=build(start,mid);
            int right=build(mid,end);
            tree[id].left=left;tree[id].right=right;
        }
        return id;
    }
};
static bool overlap(const Branch& a,const Branch& b,M relative,M radius){
    auto center=pt(relative,b.center);
    V delta=simd_abs(center-a.center);
    V gap=delta-a.extent-dir(radius,b.extent);
    return simd_reduce_max(gap)<.00001f;
}
static bool penetrate(const Shape& a,int ia,const Shape& b,int ib,M m,M spans,M rev,M inverse){
    auto& x=a.tree[ia];auto& y=b.tree[ib];
    if(!overlap(x,y,m,spans)||!overlap(y,x,rev,inverse))return false;
    if(y.left>=0&&(y.count>x.count||x.left<0)){
        return penetrate(a,ia,b,y.left,m,spans,rev,inverse)||penetrate(a,ia,b,y.right,m,spans,rev,inverse);
    }
    if(x.left>=0){
        return penetrate(a,x.left,b,ib,m,spans,rev,inverse)||penetrate(a,x.right,b,ib,m,spans,rev,inverse);
    }
    for(int j=y.start;j<y.start+y.count;j++){
        auto& src=b.mesh[j];
        Triangle r={pt(m,src.p),dir(m,src.e),dir(m,src.f)};
        V l=r.p+r.e,h=r.p+r.f;
        r.lo=simd_min(r.p,simd_min(l,h));r.hi=simd_max(r.p,simd_max(l,h));
        for(int i=x.start;i<x.start+x.count;i++){
            auto& q=a.mesh[i];
            if(simd_reduce_min(simd_min(q.hi,r.hi)-simd_max(q.lo,r.lo))>=0&&(edges(q,r)||edges(r,q)))return true;
        }
    }
    return false;
}
struct Hands{
    Shape shapes[32];
    explicit Hands(const Model& model){
        for(int i=0;i<model.indices.size();i+=3){
            int joint=int(model.verts[model.indices[i]].pos.w)>>6;
            int tag=joint<Digits?16*(joint-Hand0)+15:joint-Digits;
            auto pos=[&](int k){return v(model.verts[model.indices[i+k]].pos);};
            V a=pos(0),b=pos(1),c=pos(2);
            V lo=simd_min(simd_min(a,b),c),hi=simd_max(simd_max(a,b),c);
            shapes[tag].mesh.push_back({a,b-a,c-a,lo,hi});
        }
        for(auto& part:shapes)part.build(0,part.mesh.size());
    }
    bool hit(const Skeleton& bones,int i,int j,V offset=O)const{
        auto joint=[](int k){return k%16==15?Hand0+k/16:Digits+k;};
        M a=at(offset)*bones[joint(i)],b=bones[joint(j)];
        M m=simd_inverse(a)*b,rev=simd_inverse(b)*a;
        auto absolute=[](M r){return axes(simd_abs(v(r.columns[0])),simd_abs(v(r.columns[1])),simd_abs(v(r.columns[2])));};
        return penetrate(shapes[i],0,shapes[j],0,m,absolute(m),rev,absolute(rev));
    }
    int inspect(const Skeleton& bones,int tick,const char* prefix,bool pair)const{
        int count=0;
        for(int i=0;i<(pair?16:32);i++)for(int j=pair?16:i+1;j<(pair?32:16*(1+i/16));j++){
            // 指根与掌轴、相邻两段指骨在机械铰链处本来就共轴。
            if(!pair){
                int l=i%16,r=j%16;
                if((r==15&&l%3==0)||(l/3==r/3&&r==l+1))continue;
            }
            if(hit(bones,i,j)){
                printf("%s 第 %.2f 帧，部件 %d 与 %d 有相交\n",prefix,tick/4.f,i,j);
                ++count;
            }
        }
        return count;
    }
    int pressure(const Skeleton& b)const{
        // 用小幅试探位移判断承力面附近是否真有金属或防滑垫。测试位移只存在于校验代码里。
        auto axis=[&](V dir0){return dir(b[Hand0],dir0);};
        int misses=hit(b,15,19,axis(X*.001f))?0:1;
        for(int j=0;j<4;j++)misses+=!hit(b,j*3+2,31,axis(-Z*.005f));
        // 外旋后拇指贴在左手背侧的护甲上，受力方向沿掌宽。
        misses+=!hit(b,14,31,axis(-Y*.005f));
        return misses;
    }
};
}

}
