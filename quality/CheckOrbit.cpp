#include "Contact.hpp"
#include <map>
using namespace sea;

namespace {
// 只检查完整环绕段。采样间隔与骨架主检验一致，关节和水膜都使用输出前的局部坐标。
constexpr int subframes=4;
constexpr int beginTick=cut[Round]*subframes;
constexpr int endTick=cut[Round+1]*subframes;
constexpr float frequency=float(fps*subframes);

// 整个长镜头以输出帧率的四倍测关节。两层手甲独立检查，不让细节版的背板交叉到指套。
int inspectHands(const char* logPrefix){
    Model ship;ship.hands(-1);ship.hands(1);Hands standard(ship);
    Model near;near.headwind=true;near.hands(-1);near.hands(1);Hands rear(near);

    int tests=0,faults=0,n=0;
    float minArc=1,maxSpeed=0,closest=100;
    auto last=animate(perform((beginTick-1)/frequency));
    for(int k=beginTick;k<endTick;k++){
        auto p=perform(k/frequency); auto b=animate(p);
        faults+=standard.inspect(b,k,logPrefix,false);
        faults+=rear.inspect(b,k,logPrefix,false);
        for(int j=0;j<2;j++){
            minArc=min(minArc,simd_dot(norm(p.wrist[j]-p.elbow[j]),dir(p.hand[j],Z)));
            V joint=pt(p.hand[j],Z*3.3f);
            maxSpeed=max(maxSpeed,frequency*simd_distance(joint,pt(last[Hand0+j],Z*3.3f)));
            for(int i=0;i<2;i++){
                auto a=pt(p.thigh[i]),v=p.knee[i]-a;
                float u=sat(simd_dot(joint-a,v)/simd_dot(v,v));
                float d=simd_distance(joint,a+v*u);
                if(d<closest){closest=d;n=k;}
            }
        }
        tests+=2;
        last=b;
    }

    printf("%s 近远手模检查 %d 次，交叉 %d 次，最大腕角 %.3f 度，最大拳速 %.3f 米每秒，拳心与腿轴距离最小值 %.3f 米，时间 %.2f 帧\n",logPrefix,tests,faults,acosf(std::clamp(minArc,-1.f,1.f))*180/pi,maxSpeed,closest,n*.25f);
    return faults>0;
}

// 检查机身和手甲之间的间隙。只比较没有共轴关系的部件。每一片装甲先从实际镜头的网格读入。
int inspectSurfaces(const char* logPrefix){
    Model rig;rig.loadSector(March);
    std::array<Shape,Num> links;
    auto inArm=[](int id){
        return id==Fore0||id==Fore1||id==Hand0||id==Hand1||(id>=Digits&&id<Digits+32);
    };

    // 左右手分别检查前臂、手掌和十五段指骨。第十六个指骨槽是空槽，手掌有独立编号。
    const std::array<int,13> other={Thigh0,Thigh1,Spine,Hips,Chest,Head,Fin0,Fin1,Leg0,Leg1,NeckRack,LumbarRack,ShoulderRack};
    auto wanted=[&](int id){
        return inArm(id)||std::find(other.begin(),other.end(),id)!=other.end();
    };
    for(int i=0;i<rig.indices.size();i+=3){
        int id=int(rig.verts[rig.indices[i]].pos.w)>>6;
        if(!wanted(id))continue;
        auto pos=[&](int k){return v(rig.verts[rig.indices[i+k]].pos);};
        V a=pos(0),b=pos(1),c=pos(2);
        V lo=simd_min(simd_min(a,b),c),hi=simd_max(simd_max(a,b),c);
        links[id].mesh.push_back({a,b-a,c-a,lo,hi});
    }

    auto right=[](int id){return id==Fore0||id==Hand0||(id>=Digits&&id<Digits+16);};
    std::vector<int> arm,opposite;
    std::vector<std::pair<int,int>> pairs;
    for(int i=0;i<Num;i++){
        auto& l=links[i];if(l.mesh.empty())continue;
        l.build(0,int(l.mesh.size()));
        if(inArm(i))(right(i)?arm:opposite).push_back(i);
    }
    // 缺件必须报错，避免因检查集合为空而误判通过。
    if(arm.size()!=17||opposite.size()!=17){
        printf("%s 双臂检查所需网格数量不符，右 %zu 左 %zu\n",logPrefix,arm.size(),opposite.size());
        return 1;
    }
    for(int j:other){
        if(links[j].mesh.empty()){
            printf("%s 机身部件 %d 缺少网格\n",logPrefix,j);
            return 1;
        }
        for(int i:arm)pairs.emplace_back(i,j);
        for(int i:opposite)pairs.emplace_back(i,j);
    }
    for(int i:arm)for(int j:opposite)pairs.emplace_back(i,j);

    // 将两侧包围盒互相投影，再做三角形边面求交。共用关节的部件不进入候选集。
    auto absM=[](M r){return axes(simd_abs(v(r.columns[0])),simd_abs(v(r.columns[1])),simd_abs(v(r.columns[2])));};
    int count=0,collisions=0;
    std::map<std::pair<int,int>,std::vector<int>> checks;
    for(int tick=beginTick;tick<endTick;tick++){
        auto b=animate(perform(tick/frequency));
        for(auto [i,j]:pairs){
            M m=simd_inverse(b[i])*b[j],r=simd_inverse(b[j])*b[i];
            count++;
            if(penetrate(links[i],0,links[j],0,m,absM(m),r,absM(r))){
                collisions++;
                checks[{i,j}].push_back(tick);
            }
        }
    }

    printf("%s 共检查 %d 次，穿插 %d 次，组合 %d 种\n",logPrefix,count,collisions,int(checks.size()));
    for(auto&[pair,frames]:checks){
        printf("%s 手臂部件 %d，候选部件 %d，命中 %d 次，首次 %.2f 末次 %.2f\n",logPrefix,pair.first,pair.second,int(frames.size()),frames.front()*.25f,frames.back()*.25f);
    }
    return collisions!=0||count!=pairs.size()*(endTick-beginTick);
}
}

int main(){
    const char* logPrefix="[checkOrbit 环绕净空复核][take=15]";
    int defects=inspectHands(logPrefix);
    defects+=inspectSurfaces(logPrefix);
    return defects?1:0;
}
