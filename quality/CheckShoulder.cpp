#include "Contact.hpp"
#include "Exposure.hpp"
#include <map>
#include <set>
#include <cstdio>
#include <cstdlib>
#include <string>
using namespace sea;

static std::map<size_t,int> tags;
void auditMark(size_t i,int key){ tags[i]=key; }

struct Part {
    Shape body;
    int id=0,source=0;
};
struct Probe {
    Part *left,*right;
    int calls=0,contacts=0;
    std::set<int> frames;
};
static M span(M r){
    return axes(simd_abs(v(r.columns[0])),simd_abs(v(r.columns[1])),simd_abs(v(r.columns[2])));
}

int main(int argc,char**argv){
    const char *logPrefix="[checkExposure 逐曝光肩肘检查][take=15]";
    Model mesh;
    mesh.loadSector(March);
    // 记录网格顶点所属建模步骤。测量时只操作独立的审查副本。
    std::map<int,Part> parts;
    std::vector<int> steps(mesh.verts.size());
    auto it=tags.begin();
    int current=-1,bad=0;
    for(size_t i=0;i<steps.size();i++){
        while(it!=tags.end()&&it->first<=i){current=it->second;++it;}
        steps[i]=current;
        auto vtx=mesh.verts[i];
        int bone=int(vtx.pos.w)>>6;
        if(bone==Arm1||bone==Cap1||bone>=ShoulderSleeve){
            for(int axis=0;axis<3;axis++)if(!std::isfinite(vtx.pos[axis])||!std::isfinite(vtx.normal[axis]))bad++;
        }
    }
    if(bad){printf("%s 非有限顶点或法线 %d\n",logPrefix,bad);return 2;}

    // 旧件与新件均直接从三角形索引中挑选，球关节内部的嵌合面不属于护筒外表面。
    for(size_t t=0;t<mesh.indices.size();t+=3){
        auto i=mesh.indices[t];
        int bone=int(mesh.verts[i].pos.w)>>6;
        int tag=steps[i];
        if(bone!=Cap1&&bone!=Arm1&&bone!=ShoulderSleeve&&bone!=ShoulderRam&&bone!=Chest)continue;
        if(bone==Arm1&&tag!=9&&tag!=10&&tag!=11)continue;
        if(bone==Chest&&tag!=23)continue;
        if(bone==ShoulderSleeve||bone==ShoulderRam)tag=0;
        Part&part=parts[bone*100+tag];
        part.id=bone;part.source=tag;
        auto p=[&](int n){return v(mesh.verts[mesh.indices[t+n]].pos);};
        V a=p(0),b=p(1),c=p(2);
        part.body.mesh.push_back({a,b-a,c-a,simd_min(a,simd_min(b,c)),simd_max(a,simd_max(b,c))});
    }
    for(auto&[key,item]:parts)item.body.build(0,item.body.mesh.size());
    std::vector<Probe> probes;
    for(auto&[i,x]:parts)if(x.id==Cap1||x.id==ShoulderSleeve||x.id==ShoulderRam){
        for(auto&[j,y]:parts){
            if(y.id==Arm1||(x.id>=ShoulderSleeve&&j==23))probes.push_back({&x,&y});
        }
    }
    for(int tag:{709,710,711,1754,1755})if(!parts.count(tag)){printf("%s 缺少测量面 %d\n",logPrefix,tag);return 3;}

    for(int tag:{23,7400,7500,1760})if(!parts.count(tag)){printf("%s 缺少新增轴承或胸侧检测面 %d\n",logPrefix,tag);return 3;}

    const int start=1181,end=1343,samples=64;
    Exposure seq(samples);
    float shortLen=100.f,longLen=0.f,maxJointError=0.f,maxElbowError=0.f;
    int tests=0,penetrations=0;
    std::set<int> affected;
    for(int frame=start;frame<=end;frame++){
        for(int k=0;k<samples;k++){
            // 与正式渲染相同的曝光表、快门和浮点运算顺序。
            auto p=perform(frame/24.f+seq[k].shutter*.022f);
            auto bones=animate(p);
            maxJointError=max(maxJointError,simd_distance(pt(bones[Cap1]),pt(bones[Arm1])));
            maxElbowError=max(maxElbowError,simd_distance(pt(bones[Fore1]),p.elbow[1]));

            float d=simd_distance(pt(bones[ShoulderRam]),pt(bones[ShoulderSleeve]));
            shortLen=min(shortLen,d);
            longLen=max(longLen,d);

            for(Probe&probe:probes){
                auto& x=*probe.left;
                auto& y=*probe.right;
                M m=simd_inverse(bones[x.id])*bones[y.id],r=simd_inverse(m);
                ++tests;
                ++probe.calls;
                if(penetrate(x.body,0,y.body,0,m,span(m),r,span(r))){
                    ++penetrations;
                    affected.insert(frame);
                    ++probe.contacts;
                    probe.frames.insert(frame);
                }
            }
        }
    }
    for(auto &probe:probes){
        int i=probe.left->id*100+probe.left->source,j=probe.right->id*100+probe.right->source;
        printf("%s 检测面 %d 和 %d，检查 %d 次，相交 %d 次，帧数 %zu",logPrefix,i,j,probe.calls,probe.contacts,probe.frames.size());
        if(!probe.frames.empty())printf("，首次 %d 末次 %d，第1287帧 %s",*probe.frames.begin(),*probe.frames.rbegin(),probe.frames.count(1287)?"有相交":"无相交");
        printf("\n");
    }
    printf("%s 共 %d 帧，曝光 %d 次，组合 %zu，交叉测试 %d 次，相交 %d 次，涉及 %zu 帧。肩轴偏差 %.6f 米，肘轴偏差 %.6f 米\n",logPrefix,end-start+1,(end-start+1)*samples,probes.size(),tests,penetrations,affected.size(),maxJointError,maxElbowError);

    float overlap=.867f+6.947f+4.023f+9.683f*.5f-longLen;
    printf("%s 套筒长度 %.4f 至 %.4f 米，伸出最大时余量 %.4f 米\n",logPrefix,shortLen,longLen,overlap);
    if(probes.size()!=29||overlap<0.f||penetrations>0||maxJointError>.001f||maxElbowError>.001f)return 4;

    return 0;
}
