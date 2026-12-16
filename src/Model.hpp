#pragma once
#include "Scene.hpp"
#include <initializer_list>
namespace sea {
// 每个刚性部件有独立的局部坐标，所有外壳、螺栓和贴花跟随同一骨骼。
enum Joint {Chest,Head,Spine,Hips,Fan,Buoy,Arm0,Arm1,Fore0,Fore1,Hand0,Hand1,Thigh0,Thigh1,Leg0,Leg1,Cap0,Cap1,Foot0,Foot1,Ship0,Ship1,Rotor0,Rotor1,Digits,Boat=Digits+32,Barrel0,Barrel1,Shaft0,Shaft1,NeckRack,LumbarRack,Dock,Fin0,Fin1,Tail0,Tail1,Sluice,Arcade,Headrock,Runway,ShoulderRack,Cowl,ShoulderSleeve,ShoulderRam,Num};
// 两只手各占十六个槽位，其中最后一格未被手指使用，分别留给左右闸门。
constexpr int GateA=Digits+15, GateB=Digits+31, Dolly=Buoy;
enum Mat {Blue,Slate,Dark,Black,Rubber,Steel,Silver,Brass,Red,White,Warning,Glass,Hot,Fire,Light,NavR,NavG,Vent,BluePlate,BlackPlate,Backlight,Beacon,Emblem,Mark5,Mark34,Stripe,Letters,Chrome,Jet,Sensor,Code,Hull,Cabin,Orange,Porthole,Signal,Hatch,Tire,Deck,Brine,Oxide,Piston,CastIron,Enamel,Granite,Asphalt,Concrete,ChromeYellow,Tread,Guide,Amber,Bay,Flag,Seal,Squadron,Fluorescent,Flood,Ochre,WarningBand,Chevron,PortalWall,Graphic};
struct Vertex{Q pos,normal;V2 uv;V2 rainUV={-1,-1};};
static_assert(sizeof(Vertex)==48,"顶点布局必须与着色器一致");
// 升降车进入斜坡前，上灯架向左抬高，下灯架向两侧伸出。金属灯壳和照到海面的锥光共用伸缩量。
inline V guideSlide(int row,int side){
    if(row)return side>0?V{.623,-.46,.637}:V{-.841,-.477,-.047};
    return side>0?V{-.864,.439,-.391}:V{-1.463,1.018,-.311};
}
struct Model{
    vector<Vertex> verts;
    vector<uint32_t> indices;
    int bone=0;
    // 出闸前，三只快锁压在接近齐平的闭合位。外海状态上抬，露出下排排水齿。
    bool latched=false, highGate=false, pierLights=false, wadeDetail=false, heatDetail=false, heelDetail=false, palmDetail=false, elevated=false, headwind=false, slipDetail=false;
    // 边缘权重用于表现倒角抛光、露底和金属磨损。
    uint32_t add(M m,V p,V n,int mat,float edge=0){
        verts.push_back({q(pt(m,p),float(bone*64+mat)),q(norm(dir(m,n)),edge)});
        return uint32_t(verts.size()-1);
    }
    void tri(int i,int j,int k){indices.insert(indices.end(),{uint32_t(i),uint32_t(j),uint32_t(k)});}
    void quad(int i,int j,int k,int l){tri(i,j,k);tri(k,l,i);}
    void face(M m,V a,V b,V c,V d,V n,int mat,float wear=0){
        uint32_t j=add(m,a,n,mat,wear);
        add(m,b,n,mat,wear);add(m,c,n,mat,wear);add(m,d,n,mat,wear);
        quad(j,j+1,j+2,j+3);
    }
    // 沿轴车削，剖面点采用半径、轴向位置两列数。
    void lathe(M m,std::initializer_list<V2> profile,int mat,int steps=48,float start=0,float stop=tau){
        V2 a=*profile.begin();
        for(auto it=profile.begin()+1;it!=profile.end();++it){
            V2 b=*it,d=b-a;
            if(d.x*d.x+d.y*d.y<1e-10f)continue;
            uint32_t base=verts.size();
            for(int j=0;j<=steps;j++){
                float th=mix(start,stop,float(j)/steps);
                V r=X*cosf(th)+Y*sinf(th),n=norm(r*d.y-Z*d.x);
                float wear=(fabsf(n.z)>.2f&&fabsf(n.z)<.95f)?.73f:0.f;
                add(m,r*a.x+Z*a.y,n,mat,wear);
                add(m,r*b.x+Z*b.y,n,mat,wear);
                int i=base+2*j;
                if(j)quad(i-2,i,i+1,i-1);
            }
            a=b;
        }
    }
    void cyl(M m,float r,float h,int mat,int steps=24,float bevel=.05){
        float z=h*.5f,e=min(bevel,min(r*.36f,h*.42f));
        lathe(m,{{0,-z},{r-e,-z},{r,-z+e},{r,z-e},{r-e,z},{0,z}},mat,steps);
    }
    void ring(M m,float r,float ri,float h,int mat,int steps=48,float bevel=.042){
        float z=h*.5f,e=min(bevel,min((r-ri)*.42f,h*.41f));
        lathe(m,{{ri+e,-z},{r-e,-z},{r,-z+e},{r,z-e},{r-e,z},{ri+e,z},{ri,z-e},{ri,-z+e},{ri+e,-z}},mat,steps);
    }
    void rod(M m,V a,V b,float r,int mat,int steps=10){
        cyl(m*aim((a+b)*.5f,b-a),r,simd_distance(a,b),mat,steps,r*.09f);
    }
    void line(M m,V a,V b,float w,float d,int mat){
        box(m*aim((a+b)*.5f,b-a,Z),V{w,d,simd_distance(a,b)+.008f},mat,min(w,d)*.23f);
    }
    void hose(M m,V a,V b,V c,V d,float r,int mat,int steps=12);
    void bolt(M m,float r=.07f,int mat=Steel){
        cyl(m,r,r*.56f,mat,6,.008);cyl(m*at(Z*(r*.29f)),r*.45f,r*.07f,Dark,6,0);
    }
    void bolts(M m,float rad,int count,float size=.065,int mat=Steel){
        for(int i=0;i<count;i++)bolt(m*rz(tau*i/count)*at(Y*rad),size,mat);
    }
    void polygon(M m,const vector<V2>& shape,float depth,int mat,float bevel=.055,float taper=0,bool rivets=false);
    void box(M m,V size,int mat,float bevel=.055,float chamfer=0){
        float x=size.x*.5f,y=size.y*.5f,c=min(chamfer,min(x,y)*.94f);
        if(c<.001f)polygon(m,{{-x,-y},{x,-y},{x,y},{-x,y}},size.z,mat,bevel);
        else polygon(m,{{-x+c,-y},{x-c,-y},{x,-y+c},{x,y-c},{x-c,y},{-x+c,y},{-x,y-c},{-x,-y+c}},size.z,mat,bevel);
    }
    // 参数曲面用于弯曲的头盔、胸壳、肩甲和流线型外板。
    template<typename F> void patch(M m,int nx,int ny,F fn,int mat,float flip=1,float wear=0){
        int base=verts.size();
        for(int j=0;j<=ny;j++)for(int i=0;i<=nx;i++){
            float u=float(i)/nx,v=float(j)/ny,eps=.0001f;
            V pu=fn(min(1.f,u+eps),v)-fn(max(0.f,u-eps),v);
            V pv=fn(u,min(1.f,v+eps))-fn(u,max(0.f,v-eps));
            V n=cross(pu,pv)*flip;
            if(simd_length_squared(n)<1e-20f)n=Z;
            int k=add(m,fn(u,v),n,mat,wear);
            if(i&&j)quad(k-nx-2,k-nx-1,k,k-1);
        }
    }
    template<typename F> void skin(M m,int nx,int ny,F fn,int mat,float thick,float flip=1){
        patch(m,nx,ny,[&](float u,float v){return fn(u,v,0.f);},mat,flip);
        patch(m,nx,ny,[&](float u,float v){return fn(u,v,-thick);},Dark,-flip);
        for(int i=0;i<2;i++){
            patch(m,nx,1,[&](float u,float v){return fn(u,float(i),-v*thick);},Slate,(2*i-1)*flip,.76);
            patch(m,ny,1,[&](float u,float v){return fn(float(i),u,-v*thick);},Slate,(1-2*i)*flip,.76);
        }
    }
    void ball(M m,V size,int mat,int res=24){
        patch(m,res,res/2,[&](float u,float v){
            float a=u*tau,b=(v-.5f)*(pi-.0002f);
            return V{sinf(a)*cosf(b),sinf(b),cosf(a)*cosf(b)}*size;
        },mat);
    }
    void lamp(M m,int count,float size,int mat=Light);
    void joint(M m,float r,int mat=Slate);
    void head();void chest();void core();void back();void waist();void arms(int s);void hands(int s);void legs(int s);void buoy();void aircraft(int j,bool bay);
    // 角色比例按原片的海上正视和机库仰视分别校准，非均匀缩放用逆转置修正法线。
    void fit(size_t start,V scale,V center=O){
        for(size_t i=start;i<verts.size();++i){
            Vertex &vtx=verts[i];
            V c=(int(vtx.pos.w)>>6)==Fan?O:center;
            vtx.pos=q(c+(v(vtx.pos)-c)*scale,vtx.pos.w);
            vtx.normal=q(norm(v(vtx.normal)/scale),vtx.normal.w);
        }
    }
    void create();void loadSector(int set);void harbor(int set);void crawler(int set);void factory(int set);void cliffs();void headland();void breakwater();
    void fence(M m,float width,float height=1.f,int mat=Dark,int n=0);
    void girder(M m,float width,float height,float depth,int n,int mat);
    void stairFlight(M m,float width,float height,float depth,int n,int mat);
    void label(M m,float width,float height,int mat,float z=.018f);
    void boot(int s);void details();void armor();void trawler();void machinery();void fairings();
};
using Skeleton=std::array<M,Num>;
static_assert(Fin0==64&&Fin1==65,"鳍片附灯采用关节表第 64、65 项");
Skeleton animate(const Pose& p);
// 只有带履带的布景需要这些刚体。雨滴历史和机甲导出继续使用原来的关节编号。
constexpr int shoes=52,wheels=11;
constexpr int shoeBase=Num,wheelBase=shoeBase+shoes*2,trainEnd=wheelBase+wheels*2;
constexpr float halfRail=3.587f,returnRadius=1.827f;
constexpr float chainLength=4*halfRail+tau*returnRadius,linkStep=chainLength/shoes;
using Train=std::array<M,trainEnd>;
Train movingTrain(const Skeleton& joints,float t);
}
