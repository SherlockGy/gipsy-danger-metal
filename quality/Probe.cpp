#include "Model.hpp"
using namespace sea;
// 由画面特定的擦亮位置沿镜面方向反投布光坐标。只读取自建网格，不读取样片色值。
int main(int argc,char** argv){
    const char* logPrefix="[probe 镜面标定]";
    int frame,x,y;
    float arm;
    Model m;
    int last=-1;
    while(scanf("%d %d %d %f",&frame,&x,&y,&arm)==4){
        auto pose=perform(frame/24.f);
        auto s=movingTrain(animate(pose),pose.t);
        auto g=scene(pose,16.f/9);
        int set=sector(take(pose.t));
        if(last!=set){m=Model();m.loadSector(set);last=set;}
        V e=v(g.eye),n=v(g.fwd),r=v(g.right),u=v(g.up);
        V z=norm(n+(x/640.f-1)*r*g.right.w+(1-y/360.f)*u*g.up.w);
        V o[trainEnd],a[trainEnd];
        for(int i=0;i<trainEnd;i++){
            M inv=simd_inverse(s[i]);
            o[i]=pt(inv,e);a[i]=dir(inv,z);
        }
        float near=5000;
        V normal=O;
        int joint=-1,part=-1;
        for(int i=0;i<int(m.indices.size());i+=3){
            auto &p=m.verts[m.indices[i]],&b=m.verts[m.indices[i+1]],&c=m.verts[m.indices[i+2]];
            int k=int(p.pos.w)>>6;
            V d=v(b.pos)-v(p.pos),f=v(c.pos)-v(p.pos),t=cross(a[k],f);
            float det=simd_dot(d,t);
            if(abs(det)<1.e-8f)continue;
            float h=1.f/det;
            V w=o[k]-v(p.pos);
            float beta=simd_dot(w,t)*h;
            if(beta<0||beta>1.f)continue;
            V q=cross(w,d);
            float gamma=simd_dot(a[k],q)*h;
            if(gamma<0||gamma+beta>1)continue;
            float depth=simd_dot(q,f)*h;
            if(depth<=0||depth>near)continue;
            joint=k;part=int(p.pos.w)&63;near=depth;
            normal=norm(dir(s[k],v(p.normal)*(1.f-beta-gamma)+v(b.normal)*beta+v(c.normal)*gamma));
        }
        if(joint<0){printf("%s %d %d %d 天空\n",logPrefix,frame,x,y);continue;}
        // 机库地标以世界坐标标定，船台上缘的追光则固定在车架上。
        V origin=argc<2?pt(pose.body):std::string(argv[1])=="cart"?launch(pose.t):O;
        V p=e+z*near-origin;
        V ref=z-2.f*simd_dot(normal,z)*normal;
        if(arm<0){
            auto inv=simd_inverse(s[joint]);
            V loc=pt(inv,e+z*near),axis=dir(inv,normal);
            printf("%s %d %d %d %d/%d 局部 %.3f %.3f %.3f 法线 %.2f %.2f %.2f\n",logPrefix,frame,x,y,joint,part,loc.x,loc.y,loc.z,axis.x,axis.y,axis.z);
            continue;
        }
        V l=p+ref*arm;
        printf("%s %d %d %d %d/%d 光斑 %.2f %.2f %.2f 镜向 %.2f %.2f %.2f 灯位 %.2f %.2f %.2f\n",logPrefix,frame,x,y,joint,part,p.x,p.y,p.z,ref.x,ref.y,ref.z,l.x,l.y,l.z);
    }
}
