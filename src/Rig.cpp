#include "Model.hpp"
namespace sea {
// 右掌放开时沿腕根、远节转轴和指腹拟合投影。坐标单位为米，转角为弧度。
// 每个时刻依次保存腕根三向行程、腕轴三向角、四个掌指轴、四个近指轴、两组远指轴与四指外展角。
using PalmStroke=std::array<float,20>;
static PalmStroke palmStroke(float frame){
    PalmStroke value{};
    if(frame<=820.71f||frame>=855.5f)return value;
    struct Mark {float t;PalmStroke curve;};
    static constexpr Mark keys[]={
        {820.71f,{}},
        {824.f,{-0.23861f,-0.11125f,-0.07953f,-0.01681f,0.10510f,-0.07331f,0.03284f,0.08199f,0.01547f,-0.03973f,-0.06513f,-0.08228f,-0.01696f,-0.03286f,-0.20648f,-0.08551f,0.00830f,0.00667f,0.00511f,0.00285f}},
        {828.f,{-0.43572f,0.13770f,0.06608f,-0.01755f,0.18516f,-0.08458f,0.09425f,0.12439f,0.02393f,-0.02894f,-0.14680f,-0.17252f,-0.01064f,-0.03766f,-0.41806f,-0.13974f,0.01755f,0.01268f,0.00888f,0.00281f}},
        {831.f,{-0.65854f,0.75071f,0.20718f,-0.03882f,0.18381f,-0.01804f,0.15106f,0.20178f,0.02613f,0.02440f,-0.21687f,-0.21721f,0.01860f,0.01737f,-0.56461f,-0.11983f,0.02204f,0.01477f,0.00531f,-0.00278f}},
        {834.f,{-0.72419f,0.97713f,0.17160f,-0.09954f,0.20248f,0.00704f,0.21135f,0.29113f,0.02760f,0.06325f,-0.21709f,-0.19759f,0.06420f,0.09171f,-0.56398f,-0.02405f,0.01524f,0.00935f,0.00028f,-0.00643f}},
        {837.f,{-0.71609f,1.10478f,0.39386f,-0.16114f,0.21250f,-0.01055f,0.23008f,0.30965f,0.00032f,0.07329f,-0.17526f,-0.15284f,0.12507f,0.15193f,-0.41121f,0.08774f,0.00712f,0.00387f,-0.00068f,-0.00476f}},
        {840.f,{-0.56635f,0.67834f,0.61321f,-0.21600f,0.17967f,-0.14245f,0.19829f,0.25009f,-0.06623f,0.02176f,-0.15417f,-0.14217f,0.09012f,0.11755f,-0.31981f,0.10680f,0.00182f,0.00153f,0.00272f,0.00140f}},
        {843.f,{-0.40649f,0.03746f,0.30745f,-0.21030f,0.13321f,-0.14015f,0.11792f,0.10698f,-0.07059f,-0.03203f,-0.11764f,-0.13294f,0.03379f,0.03749f,-0.24322f,0.03942f,-0.00015f,0.00081f,0.00173f,0.00252f}},
        {846.f,{-0.09984f,-0.19058f,0.19140f,-0.11201f,0.11592f,-0.08163f,0.06356f,0.03691f,-0.03201f,-0.03149f,-0.04951f,-0.06979f,0.01118f,0.00191f,-0.11549f,0.00550f,0.00020f,0.00050f,0.00098f,0.00128f}},
        {855.5f,{}}
    };
    int i=0;
    constexpr int last=std::size(keys)-1;
    while(i+1<last&&keys[i+1].t<frame)++i;
    const auto &a=keys[max(0,i-1)],&b=keys[i],&c=keys[i+1],&d=keys[min(last,i+2)];
    float h=c.t-b.t,w=ramp(b.t,c.t,frame);
    for(int k=0;k<20;k++){
        float left=i==0?0.f:(c.curve[k]-a.curve[k])*h/(c.t-a.t);
        float right=i+1==last?0.f:(d.curve[k]-b.curve[k])*h/(d.t-b.t);
        value[k]=mix(b.curve[k],c.curve[k],w*w*(3-2*w))+w*(1-w)*((1-w)*left-w*right);
    }
    return value;
}

// 扳动右腕前，肘部先托起护圈。指节投影经过肩甲弧面后，手掌才开始翻转。
// 三个局部转角由腕心和右手轮廓一起拟合，后三项是机架坐标中的托腕位移。
static std::array<float,6> wristRise(float frame){
    std::array<float,6> value{};
    if(frame<=687.31f||frame>=738.21f)return value;
    struct Key{float t;std::array<float,6> curve;};
    constexpr Key keys[]={
        {687.31f,{}},
        {707.f,{-0.237571f,0.004671f,0.922848f,0.767356f,0.936934f,0.307039f}},
        {710.f,{-0.256153f,0.005678f,0.893899f,0.807023f,1.020082f,0.303150f}},
        {713.f,{-0.282686f,0.003943f,0.835227f,0.858476f,1.059053f,0.252591f}},
        {716.f,{-0.316438f,-0.006348f,0.739472f,0.815686f,0.998116f,0.117432f}},
        {718.f,{-0.338039f,-0.016110f,0.645691f,0.707407f,0.928158f,-0.013187f}},
        {720.f,{-0.353945f,-0.024216f,0.526381f,0.538372f,0.849463f,-0.160405f}},
        {722.f,{-0.352286f,-0.022896f,0.391405f,0.360048f,0.753998f,-0.284726f}},
        {724.f,{-0.327757f,-0.007970f,0.251615f,0.177769f,0.637032f,-0.360199f}},
        {726.f,{-0.264819f,0.020860f,0.133614f,0.117856f,0.448894f,-0.355824f}},
        {728.f,{-0.194097f,0.040609f,0.049165f,0.131054f,0.261404f,-0.280823f}},
        {730.f,{-0.113799f,0.050085f,0.006861f,0.233325f,0.059362f,-0.147202f}},
        {732.f,{-0.057905f,0.042904f,-0.011778f,0.265542f,-0.038439f,-0.035655f}},
        {738.21f,{}}
    };
    constexpr int last=std::size(keys)-1;
    int i=0;
    while(i+1<last&&keys[i+1].t<frame)++i;
    const auto &a=keys[max(0,i-1)],&b=keys[i],&c=keys[i+1],&d=keys[min(last,i+2)];
    float h=c.t-b.t,w=ramp(b.t,c.t,frame);
    for(int k=0;k<6;k++){
        float left=i==0?0.f:(c.curve[k]-a.curve[k])*h/(c.t-a.t);
        float right=i+1==last?0.f:(d.curve[k]-b.curve[k])*h/(d.t-b.t);
        value[k]=mix(b.curve[k],c.curve[k],w*w*(3-2*w))+w*(1-w)*((1-w)*left-w*right);
    }
    return value;
}

// 低机位横移时，肩轴补偿上臂的抬升。把七处角点联合拟合为滑座行程，首尾速度归零。
static std::array<float,6> capTravel(float frame){
    std::array<float,6> value{};
    if(frame<=937.f||frame>=1054.f)return value;
    struct Key{float t;std::array<float,6> curve;};
    static constexpr Key keys[]={
        {937.f,{}},
        {957.f,{0.08805f,0.44119f,0.28724f,0.02442f,0.15642f,0.00437f}},
        {970.f,{0.22268f,0.27036f,0.27456f,-0.07819f,0.19531f,-0.00146f}},
        {982.f,{0.34792f,-0.09310f,0.13969f,-0.07755f,0.12808f,-0.01302f}},
        {996.f,{0.10194f,-0.59171f,-0.20934f,-0.12733f,0.07700f,0.06138f}},
        {1007.f,{-0.03073f,-0.51901f,-0.15407f,-0.11240f,0.04745f,0.04793f}},
        {1020.f,{0.22906f,-0.10325f,0.37714f,-0.16471f,0.03903f,0.08467f}},
        {1032.f,{0.93100f,0.45601f,1.14100f,-0.16128f,-0.18737f,0.05785f}},
        {1054.f,{}}
    };
    constexpr int last=std::size(keys)-1;
    int i=0;
    while(i+1<last&&keys[i+1].t<frame)++i;
    const auto &a=keys[max(0,i-1)],&b=keys[i],&c=keys[i+1],&d=keys[min(last,i+2)];
    float h=c.t-b.t,w=ramp(b.t,c.t,frame);
    for(int k=0;k<6;k++){
        float left=i==0?0.f:(c.curve[k]-a.curve[k])*h/(c.t-a.t);
        float right=i+1==last?0.f:(d.curve[k]-b.curve[k])*h/(d.t-b.t);
        value[k]=mix(b.curve[k],c.curve[k],w*w*(3-2*w))+w*(1-w)*((1-w)*left-w*right);
    }
    return value;
}

// 足底在承重期间锁定在海床，每个步态周期只有一只脚前移。
static V footAt(float step,int j){
    float phase=(step-j)*.5f;
    float swing=ramp(.034f,.492f,frac(phase));
    float z=2.f*floorf(phase)+j-.5f+2*ease(0,1,swing);
    return V{j?6.7f:-6.7f,-26.4f+shoal(z*11.6f)+6.19f*powf(max(0.f,sinf(pi*swing)),1.31f),z*11.6f};
}
static M downAxis(V a,V b,V side){
    V y=norm(a-b),z=norm(cross(side,y)),x=cross(y,z);
    return axes(x,y,z,a);
}
static V jointAt(V a,V b,V pole,float A,float B){
    V n=norm(b-a);
    float d=simd_distance(a,b),h=(d*d+A*A-B*B)/(2*d);
    return a+n*h+norm(pole-n*simd_dot(n,pole))*sqrtf(max(0.f,A*A-h*h));
}
// 船台基准在脚底。两只脚随同一平台通过深槽，直至看不见履带的位置才下沉。
V launch(float t){
    float drive=std::clamp(t-cut[Carrier]/24.f,0.f,21.f);
    float plunge=ease(23.446f,28.282f,t);
    float forward=2.91f*drive+.39f*ease(11.8,19.7,t)+5.19f*plunge;
    float z=-5.716f+forward;
    z=mix(z,58.f,ease(23.3,28.01,t));
    float chassis=.021f*sinf(16.71f*drive)+.012f*cosf(32.73f*drive);
    return V{0,mix(15.46f+chassis,-30.86f,plunge),z};
}
float gate(float t){
    return 15.966f+4.017f*ramp(355.f,394.f,t*24)+11.31f*ease(16.43f,19.73f,t);
}
// 以着力时刻为中心，让膝、胸和手臂依次承重。
static constexpr float landings[]={36.50042f,39.17742f,41.39263f,43.61512f,46.30436f,49.09036f,51.87636f,54.66236f};
static float impulse(float dt,float frequency,float loss){
    return dt>0?sinf(frequency*dt)*expf(-loss*dt):0;
}
// 鞋底、髋部油缸和手腕壳体会在有限行程内承载。用缓动函数的积分连接冲击前后的速度。
// 离开接触区后，函数完全回到原位移曲线，保证下一步的节奏和落脚点都不产生累计偏移。
static float pressureTravel(float x,float span){
    if(x<=-span)return 0;
    if(x>=span)return x;
    float w=(x+span)/(2.f*span);
    return span*w*w*w*(2.f-w);
}
static float transfer(float t){
    float r=0;
    for(float landing:landings){
        float dt=t-landing;
        if(dt>=-.61f&&dt<2.01f){
            float amount=landing==landings[0]?1.17f:1.f;
            r+=amount*(.35f*ease(-.61f,.057f,dt)*(1-ease(.091f,.933f,dt))+.912f*impulse(landing>=43.61f?pressureTravel(dt,.0817f):dt,7.28f,4.47f));
        }
    }
    // 托架锁销打开和入水的两次不同传力，头盔比躯干慢半拍回正。
    return r+.19f*impulse(t-12.17f,9.342f,3.64f)+.29f*impulse(t-23.517f,6.92f,2.74f)+.73f*impulse(t-27.83f,6.927f,2.67f);
}
static M blendRotation(M a,M b,float f){
    simd_quatf q=simd_slerp(simd_quaternion(a),simd_quaternion(b),f);
    return simd_matrix4x4(q);
}
// 按样片的动作节拍重排机械手。时间曲线单调，重击前保留足够速度，止动后慢速卸压。
static float acting(float t){
    constexpr V2 k[]={{-5,15.11},{617,16.37},{654,17.57},{687,20.18},{707,21.66},{719,23.11},{729,23.85},{744,24.833333f},{757,25.29},{785,26.718},{807,27.53},{817,28.33},{833,29.55},{847,30.57},{878,32.47},{1344,33.7}};
    float f=t*24;
    auto s=[&](int i){return (k[i+1].y-k[i].y)/(k[i+1].x-k[i].x);};
    if(f<=k[0].x)return k[0].y;
    for(int i=0;i<int(std::size(k))-1;i++){
        if(f>k[i+1].x)continue;
        float u=ramp(k[i].x,k[i+1].x,f),u2=u*u,dx=k[i+1].x-k[i].x;
        float a=!i?0:2*s(i-1)*s(i)/(s(i-1)+s(i));
        float b=i+2==std::size(k)?0:2*s(i+1)*s(i)/(s(i+1)+s(i));
        return mix(k[i].y,k[i+1].y,u2*(3-2*u))+dx*u*(1-u)*(a*(1-u)-b*u);
    }
    return k[std::size(k)-1].y;
}
// 环绕视角在右侧护臂附近加速。按机体的局部坐标修正关节轨迹，肘绕肩腕连线滚动。
struct ArmTrack{V seat,knuckle;float axis;};
static ArmTrack swingTrack(float f,int arm){
    if(f<=1009.f||f>=1297.f)return {O,O,0.f};
    struct Stop {float f;ArmTrack limb[2];};
    static constexpr Stop stops[]={
        {1009,{{O,O,0},{O,O,0}}},
        {1033,{{{-0.00086,0.23212,0.07427},{0.56161,0.32275,-0.06592},-0.00200},{{0.15538,0.24592,0.22834},{0.48439,-0.21896,0.31049},0.59278}}},
        {1056,{{{-0.05057,0.00101,0.04535},{0.87165,1.36670,0.08920},0.03961},{{0.05560,0.55248,0.11414},{0.23746,-0.18341,0.51412},0.61789}}},
        {1071,{{{-0.15949,-0.08318,0.04947},{0.21915,1.34354,-0.08866},0.01429},{{-0.08673,0.65358,-0.00986},{0.57201,0.13538,1.22805},0.42946}}},
        {1081,{{{-0.19142,-0.01295,0.08087},{0.26490,1.60343,-0.04799},-0.00246},{{-0.21058,0.61171,-0.08181},{0.28160,0.36032,0.90203},0.27300}}},
        {1096,{{{-0.22657,0.11047,0.18669},{1.44803,1.85085,0.00049},-0.09667},{{-0.41319,0.50471,-0.13035},{0.00824,-0.20582,0.33186},0.12001}}},
        {1115,{{{-0.21827,0.18965,0.29969},{-0.43166,0.43603,-0.16325},-0.22808},{{-0.51097,0.44930,0.06844},{0.18792,-0.19319,-0.21666},0.03334}}},
        {1120,{{{-0.17948,0.26296,0.29907},{-0.67001,0.30022,0.00998},-0.25156},{{-0.44663,0.38708,0.11201},{0.28280,-0.19995,-0.18617},0.05183}}},
        {1139,{{{0.11367,0.61969,0.31350},{-0.38167,-0.04167,0.56739},-0.20954},{{0.19852,-0.12101,0.20757},{0.08076,0.97654,0.33102},0.31409}}},
        {1155,{{{0.43728,0.93356,0.45283},{0.62189,-0.02098,0.40606},-0.17697},{{0.44665,0.03724,0.64498},{-0.22721,0.99290,-0.61087},0.62456}}},
        {1161,{{{0.47949,0.92839,0.46588},{0.68319,-0.17926,0.23191},-0.14971},{{0.41463,0.15099,0.65881},{0.10558,0.64987,-0.62355},0.62568}}},
        {1194,{{{0.14505,0.23853,0.19503},{0.37586,-2.88377,-1.01290},0.01273},{{-0.13518,0.56750,-0.23518},{3.54759,-3.16076,-1.27529},0.10641}}},
        {1209,{{{-0.10997,0.02468,0.10738},{-1.09583,-1.63958,-0.64459},-0.13009},{{-0.12000,0.32202,-0.24683},{3.58170,-1.01039,-2.04901},0.00640}}},
        {1220,{{{-0.13746,0.00085,0.06200},{-1.83383,0.53498,-0.68474},-0.15816},{{0.01962,0.02584,-0.21279},{3.58249,0.22388,-2.51283},0.00650}}},
        {1242,{{{0.02076,0.12371,-0.02452},{-1.54649,2.85733,-1.15737},-0.09510},{{0.09101,-0.15182,-0.15396},{2.92881,-0.81989,-1.19596},-0.01201}}},
        {1253,{{{0.06995,0.16391,-0.06246},{-1.81636,2.52931,-0.79316},-0.08594},{{0.02733,-0.13858,-0.08351},{2.09279,-1.48843,-0.11535},-0.06957}}},
        {1297,{{O,O,0},{O,O,0}}}
    };
    int k=0,last=int(std::size(stops))-1;
    while(k<last-1&&f>stops[k+1].f)++k;
    auto a=stops[max(0,k-1)],b=stops[k],c=stops[k+1],d=stops[min(last,k+2)];
    float u=ramp(b.f,c.f,f),step=c.f-b.f;
    auto cubic=[&](auto p){
        auto m=step*(b.f>1009.f?1.f:0.f)*(c.limb[arm].*p-a.limb[arm].*p)/(c.f-a.f);
        auto n=step*(c.f<1297.f?1.f:0.f)*(d.limb[arm].*p-b.limb[arm].*p)/(d.f-b.f);
        return mix(b.limb[arm].*p,c.limb[arm].*p,u*u*(3-2*u))+u*(1-u)*((1-u)*m-u*n);
    };
    return {cubic(&ArmTrack::seat),cubic(&ArmTrack::knuckle),cubic(&ArmTrack::axis)};
}
// 出闸后机位越过右肘，拳心、腕轴和肘枢的深度不同，分开校准三个透视中心。
// 用肩架的滑移和弯曲平面的偏转吸收偏差，连杆长度由随后的两段逆运动学约束。
static ArmTrack followThrough(float f,int arm){
    if(f<=1033.f||f>=1301.f)return {O,O,0.f};
    struct Mark {float f;ArmTrack limb[2];};
    static constexpr Mark marks[]={
        {1033,{{O,O,0},{O,O,0}}},
        {1040,{{{0.14526f,0.38554f,0.18992f},{-1.74313f,-0.04126f,-2.07790f},0.02858f},{{-0.66173f,1.04345f,-0.39716f},{0.52383f,1.08661f,-1.42965f},0.15203f}}},
        {1048,{{{0.13120f,0.25660f,0.13558f},{-1.67103f,0.26225f,-1.70999f},0.08050f},{{-0.55592f,0.97622f,-0.37737f},{0.62665f,1.14252f,0.43646f},0.28991f}}},
        {1056,{{{0.09534f,0.11500f,0.07507f},{-0.92707f,0.22692f,-0.84624f},0.09755f},{{-0.45014f,0.87457f,-0.32538f},{0.34819f,1.45913f,1.20398f},0.34090f}}},
        {1063,{{{0.04556f,0.01024f,0.02635f},{-0.93211f,-0.03553f,-0.38509f},0.06266f},{{-0.41472f,0.85348f,-0.32148f},{-0.20979f,1.28148f,1.13577f},0.30986f}}},
        {1071,{{{-0.00539f,-0.02417f,-0.00357f},{-1.18679f,-0.05911f,-0.08815f},-0.01330f},{{-0.40997f,0.84551f,-0.29742f},{-0.36783f,1.32759f,1.17967f},0.25916f}}},
        {1081,{{{-0.00166f,0.10484f,-0.03759f},{-1.00781f,0.40677f,1.11242f},-0.07525f},{{-0.41182f,0.76253f,-0.11907f},{-0.54890f,1.31246f,-0.09903f},0.08086f}}},
        {1089,{{{0.01422f,0.29239f,-0.05413f},{-0.24370f,0.46757f,2.54495f},-0.13820f},{{-0.40362f,0.77131f,0.12069f},{-0.16058f,1.84343f,-0.81458f},-0.02994f}}},
        {1096,{{{0.01174f,0.25470f,-0.02933f},{1.91859f,0.87904f,2.40663f},-0.12104f},{{-0.36116f,0.63064f,0.25838f},{-2.47860f,1.55096f,-2.42674f},-0.14488f}}},
        {1104,{{{0.01844f,0.15866f,-0.03022f},{0.67032f,-0.14531f,1.85257f},-0.04386f},{{-0.31189f,0.53831f,0.44537f},{-4.24890f,1.64873f,-4.13422f},-0.19706f}}},
        {1115,{{{0.05623f,0.14766f,-0.09667f},{-0.83319f,-0.49628f,2.82117f},0.04179f},{{-0.27679f,0.46341f,0.67405f},{-5.16988f,2.37938f,-5.77907f},-0.24709f}}},
        {1120,{{{0.07844f,0.18938f,-0.11092f},{-0.71237f,0.00355f,3.45069f},0.04596f},{{-0.25573f,0.41730f,0.70181f},{-5.22363f,2.45153f,-5.93652f},-0.25322f}}},
        {1129,{{{0.13128f,0.31411f,-0.07984f},{-0.54683f,-0.53439f,2.87555f},0.01865f},{{-0.19224f,0.26266f,0.58899f},{-3.86670f,1.15144f,-4.91405f},-0.25054f}}},
        {1134,{{{0.16178f,0.36238f,-0.00131f},{-0.72006f,-0.69501f,1.60291f},0.00482f},{{-0.12490f,0.10590f,0.45176f},{-3.04672f,-0.04404f,-3.53463f},-0.21695f}}},
        {1139,{{{0.21360f,0.48149f,0.10332f},{-1.18095f,-0.56930f,0.55977f},-0.03504f},{{-0.03676f,-0.09065f,0.29592f},{-1.28469f,-1.63969f,-1.50572f},-0.15644f}}},
        {1146,{{{0.33607f,0.72957f,0.24519f},{-1.82538f,-0.28083f,-0.77272f},-0.06098f},{{0.14545f,-0.38206f,0.11303f},{-0.45205f,-2.56044f,0.29533f},0.02636f}}},
        {1150,{{{0.38723f,0.80000f,0.29571f},{-1.47771f,0.48927f,-1.65922f},-0.04065f},{{0.22237f,-0.46833f,0.05185f},{0.08209f,-1.62726f,1.30177f},0.12683f}}},
        {1155,{{{0.40573f,0.80249f,0.30446f},{-0.76091f,1.03719f,-2.85332f},-0.02262f},{{0.27852f,-0.53453f,-0.02832f},{-0.10638f,0.25985f,0.87890f},0.23037f}}},
        {1161,{{{0.32180f,0.58552f,0.21853f},{-0.55543f,0.63683f,-3.90722f},-0.02849f},{{0.08666f,-0.22627f,-0.03869f},{0.19248f,1.88458f,0.46828f},0.21775f}}},
        {1189,{{{-0.38550f,-1.20967f,-0.83971f},{0.69822f,-1.30376f,-5.98702f},-0.01672f},{{-1.04481f,1.30892f,-0.36273f},{1.42400f,1.39779f,-1.32733f},-0.30576f}}},
        {1194,{{{-0.51788f,-1.41620f,-0.93508f},{-0.15647f,-2.46842f,-5.11724f},-0.10616f},{{-1.13488f,1.41607f,-0.38713f},{0.19930f,2.10429f,0.02810f},-0.37297f}}},
        {1199,{{{-0.55676f,-1.41599f,-0.88543f},{-0.66463f,-2.32659f,-4.79545f},-0.17822f},{{-1.09070f,1.40164f,-0.43401f},{-0.40667f,2.46448f,0.99440f},-0.37585f}}},
        {1209,{{{-0.39034f,-0.91464f,-0.52404f},{-0.83444f,-0.81053f,-5.12840f},-0.22534f},{{-0.74588f,1.04478f,-0.51950f},{0.97753f,1.78877f,1.01757f},-0.28870f}}},
        {1220,{{{-0.12801f,-0.30585f,-0.12136f},{-1.38975f,0.95511f,-4.74742f},-0.24355f},{{-0.17795f,0.12511f,-0.55285f},{2.63584f,1.99776f,-0.96372f},-0.14399f}}},
        {1231,{{{0.16609f,0.19591f,0.18555f},{-0.57214f,2.64874f,-6.06117f},-0.19610f},{{0.14328f,-0.32637f,-0.49203f},{3.24740f,1.75924f,-2.68086f},-0.04085f}}},
        {1242,{{{0.38998f,0.51027f,0.35148f},{-0.71670f,3.28136f,-6.07220f},-0.13032f},{{0.24888f,-0.45199f,-0.39860f},{3.10762f,1.24902f,-2.40806f},-0.01224f}}},
        {1253,{{{0.48136f,0.61076f,0.37396f},{-2.40944f,3.79638f,-6.07220f},-0.04636f},{{0.17693f,-0.37772f,-0.25068f},{2.80959f,1.07749f,-1.52078f},-0.08055f}}},
        {1269,{{{0.34937f,0.44230f,0.26668f},{-3.70734f,4.09340f,-6.07220f},0.00119f},{{0.13586f,-0.23955f,-0.13671f},{3.19021f,1.36346f,-1.17427f},0.00186f}}},
        {1283,{{{0.16985f,0.20238f,0.12247f},{-3.70734f,4.09340f,-6.07220f},0.02891f},{{0.03832f,-0.04610f,-0.01653f},{3.36307f,2.68317f,-2.44842f},0.00972f}}},

        {1301,{{O,O,0},{O,O,0}}}
    };
    int k=0,last=int(std::size(marks))-1;
    while(k<last-1&&f>marks[k+1].f)++k;
    auto a=marks[max(0,k-1)],b=marks[k],c=marks[k+1],d=marks[min(last,k+2)];
    float u=ramp(b.f,c.f,f),step=c.f-b.f;
    auto interpolate=[&](auto p){
        auto m=step*(b.f>marks[0].f?1.f:0.f)*(c.limb[arm].*p-a.limb[arm].*p)/(c.f-a.f);
        auto n=step*(c.f<marks[last].f?1.f:0.f)*(d.limb[arm].*p-b.limb[arm].*p)/(d.f-b.f);
        return mix(b.limb[arm].*p,c.limb[arm].*p,u*u*(3-2*u))+u*(1-u)*((1-u)*m-u*n);
    };
    return {interpolate(&ArmTrack::seat),interpolate(&ArmTrack::knuckle),interpolate(&ArmTrack::axis)};
}
Pose perform(float clock){
    Pose p={};p.t=clock;p.act=acting(clock);
    float t=p.act;
    V cart=launch(clock);
    // 每一步正好推进一条腿，摆动腿落地时水平速度为零。
    float walk=5.f+max(0.f,(clock-33.759f)/2.786f)*ease(33.759,35.81,clock);
    // 离开闸口后步幅保持不变，第二步到第四步之间逐渐提速，进入外洋后恢复稳态。
    walk+=.481f*ease(38.f,44.72f,clock);
    float afloat=ease(21.87,28.0,clock);
    float w=ease(34.017,36.19,clock);
    p.moving=w;
    p.step=walk;
    float phase=pi*walk;
    float lift=ease(17.42,22.57,t)-ease(28.34,31.96,t);
    float reach=ease(19.37,23.41,t)-ease(28.52,31.44,t);
    float brace=ease(22.26,23.87,t)-ease(24.12,24.78,t);
    float hit=24.833333f;
    // 右掌先定向，左拳以有限速度撞入。两只手接触后共同退让，直到解锁才分离。
    float stroke=ramp(23.671f,hit,t);
    float drive=stroke*stroke*(1.072f-.072f*stroke);
    float receive=ease(23.398f,24.784f,t);
    float release=ease(28.253f,30.726f,t);
    float joined=ease(23.804f,hit,t)*(1-release);
    float jolt=impulse(clock-impact,15.71f,6.57f);
    float catchBody=impulse(clock-impact-.077f,8.69f,3.781f);
    float compress=ease(hit,hit+.246f,t)-ease(hit+.489f,hit+1.763f,t);
    float catchHead=impulse(clock-impact-.137f,8.34f,3.641f);
    p.catching=jolt;
    float heel=transfer(clock),chestLoad=transfer(clock-.116f),armLoad=transfer(clock-.21f);
    // 巨浪先推髋部，随后冲量沿腰缸传到肩胛。腰部让开，再由髋和脊梁分两次回正。
    float push=ease(50.241f,51.794f,clock)*(1.f-ease(52.198f,54.676f,clock));
    float bow=ease(50.347f,51.976f,clock)*(1.f-ease(52.537f,54.986f,clock));
    float crest=impulse(pressureTravel(clock-51.648f,.117f),5.081f,2.651f);
    float stomp=powf(abs(cosf(phase+.054f)),5);
    p.load=heel;
    p.shock=chestLoad-armLoad+.72f*catchBody;
    float sway=sinf(phase+.174f)*w,sp=cosf(phase-.046f)*w;
    float yaw=-.263f*sp+.097f*brace+.047f*joined+.017f*sinf(.71f*clock);
    yaw+=-.084f*catchBody-.051f*compress-.038f*chestLoad*sp;
    float heave=-.795f*stomp*w-1.217f*heel+.028f*sinf(clock*1.317f)-.781f*brace-.416f*joined-.314f*compress;
    // 站立时膝轴接近伸直。出闸后双膝吸收下潜冲量，再恢复海底行走所需的屈膝余量。
    float upright=1.626f*(1.f-ease(22.96f,26.12f,clock));
    heave+=upright-2.011f*push-.614f*crest;
    V travel=cart+V{0,30.86f,-58};
    V root=V{1.838f*sway-.34f*compress,12.62f+heave,walk*11.6f-.41f*heel}+travel;
    // 迎风侧落脚之前先向另一侧送髋。身体惯性由腰缸吃掉，肩的位置比髋平稳。
    float cadence=clock*24.f;
    float front=bell(cadence-1039.f,23.47f),apart=bell(cadence-1113.7f,19.27f),veer=bell(cadence-1159.f,16.91f);
    V slideHip={1.11f*front-2.547f*apart+1.137f*veer,-.477f*front+.781f*veer,.091f*apart};
    root+=slideHip;
    M hipRotation=ry(.127f*sp-.041f*apart+.114f*veer)*rz(-.047f*sway+.017f*veer);
    if(clock>39.01f){
        // 海床抬升时先屈膝承重。计算两条腿在当前步幅下能支撑的最大高度，平滑过渡到较低的一侧。
        float wanted=shoal(root.z);
        for(int k=0;k<2;k++){
            V h=root+dir(hipRotation,X*(k?5.36f:-5.36f));
            V foot=footAt(walk,k);
            V flat=h-foot;flat.y=0;
            float bound=foot.y+sqrtf(40.631f*40.631f-simd_dot(flat,flat))-h.y;
            float pad=max(0.f,1.21f-fabsf(wanted-bound));
            wanted=min(wanted,bound)-pad*pad/(4.f*1.21f);
        }
        root.y+=wanted;
    }
    p.root=at(root)*hipRotation;
    float lean=.013f+.081f*afloat+.123f*w+.022f*joined-.031f*brace-.043f*catchBody+.007f*sinf(clock*1.34f);
    lean+=.048f*chestLoad-.019f*heel+.176f*bow+.054f*crest;
    float roll=.064f*sinf(phase-.227f)*w+.003f*sinf(clock*1.4f)+.018f*catchBody+.037f*joined;
    roll+=.047f*bell(clock-51.18f,.671f)-.036f*bell(clock-52.411f,.871f);
    p.body=at(root-.919f*slideHip)*ry(yaw)*rz(roll)*rx(lean)*at(V{0,14.671f-.59f*upright+.66f*(heel-chestLoad)-.227f*catchBody,0});
    // 顶住一股横浪时右肩抬起，腰盘先转，头灯仍朝海平线搜索。
    float braced=bell(24.f*clock-1115.f,31.7f);
    float turnOut=bell(24.f*clock-1158.3f,17.3f);
    p.body=p.body*ry(.139f*braced-.099f*turnOut)*rz(-.147f*braced+.071f*turnOut)*rx(-.044f*braced);
    float scan=.067f*(ease(12,14.6,clock)-ease(16.4,18.6,clock))+.036f*sinf(clock*.671f)-yaw*.54f-.049f*ease(16.6,18.77,clock)+.077f*ease(19.6,22.18,clock);
    float nod=.13f+.122f*reach-.089f*ease(24.96,26.73,t)-.065f*w+.012f*sinf(clock*1.6f)+.089f*catchHead+.062f*transfer(clock-.216f)-.038f*chestLoad;
    nod+=.034f*ease(19.26,21.97,t)+.033f*ease(14.06,17.02,clock)-.03f*ease(18.66,19.81,clock);
    nod-=.086f*bow;
    nod+=.095f*ease(37.11f,39.6f,clock)-.164f*ease(40.002f,41.867f,clock);
    float lockHead=ease(17.42,22.24,t)-ease(30.38,32.37,t);
    scan-=.151f*lockHead;
    nod-=.087f*lift;
    // 涉水中段朝迎风侧观察。颈部轴承在肩膀摆回前开始反转，额灯先于躯干扫过云层。
    float liftFrame=clock*24.f;
    float glance=ease(925.f,955.f,liftFrame)*(1.f-ease(1032.f,1069.f,liftFrame));
    float farLook=bell(liftFrame-974.46f,21.916f);
    scan=mix(scan,-.191f-.117f*farLook+.106f*ease(1004.f,1034.f,liftFrame),glance);
    nod=mix(nod,.094f+.054f*bell(liftFrame-1018.f,14.44f)-.021f*bell(liftFrame-985.f,13.83f),glance);
    // 视线随脖颈的缓冲轴上抬，密封窗前端向迎风面转动。
    scan+=.163f*glance;
    nod-=.129f*glance;
    float transit=ease(1002.f,1043.f,liftFrame)*(1.f-ease(1174.f,1213.f,liftFrame));
    scan+=.176f*transit-.123f*braced;
    nod+=.021f*transit;
    scan-=.233f*braced;
    float reveal=ease(333.1f,354.4f,liftFrame)*(1-ease(394.3f,411.1f,liftFrame));
    scan+=.077f*reveal;
    nod+=.086f*reveal;
    // 过门时头盔在滑动颈座上轻微左转，跟随镜头升降时抬眼看海。
    float focus=ease(382.f,398.f,liftFrame)*(1.f-ease(473.f,503.f,liftFrame));
    float line=ramp(395,475,liftFrame),arc=4.f*line*(1.f-line);
    scan=mix(scan,-.16998f+.02098f*line+.00367f*arc,focus);
    nod=mix(nod,.16883f-.02358f*line+.00397f*arc,focus);
    V seat={-.291f*lockHead-.716f*reveal,7.728f-.311f*lift-.416f*reveal,-1.531f*lockHead+.532+.461f*reveal};
    seat=mix(seat,V{-.98961f+.20071f*line+.00974f*arc,6.83,1.31635},focus);
    // 右掌抬到眼部以前先向外海转头，碰拳前视线停在正前方。
    float horizon=ease(675.f,706.f,liftFrame)*(1.f-ease(845.f,869.f,liftFrame));
    float sightline=1.f-ease(723.4f,740.f,liftFrame);
    scan+=horizon*(.062f+.131f*sightline);
    nod+=horizon*(.024f-.046f*sightline);
    seat+=horizon*V{.217,.291,.081}*sightline;
    seat+=V{-.056,-.271,.089}*glance;
    p.head=p.body*at(seat)*ry(scan)*rx(nod)*rz(.131f*glance)*at(V{0,2.831,.833});
    p.open=reach;p.contact=joined;
    for(int j=0;j<2;j++){
        float s=j?1:-1;
        V hip=pt(p.root,X*s*5.36f);
        V carrierFoot={s*6.7f,-26.4f,58.f+s*.411f};
        p.foot[j]=travel+mix(carrierFoot,footAt(walk,j),ease(24.197f,28.08f,clock));
        p.knee[j]=jointAt(hip,p.foot[j],V{.167f*s,0,1},19.81f,20.94f);
        p.thigh[j]=downAxis(hip,p.knee[j],X-Z*s*.088f);
        p.shin[j]=downAxis(p.knee[j],p.foot[j],X-Z*s*.101f);
        float passage=ease(18.25f,20.46f,clock)*(1-ease(23.47f,25.78f,clock));
        V a=V{s*(13.916f-.49f*joined+.371f*passage),3.567f+.933f*lift+.273f*joined,1.099f*joined};
        a.y+=.416f*(heel-armLoad)-.19f*catchBody;
        if(j){
            a.y-=1.073f*reach;
            // 过闸前先收起肘部，把外露的关节纳入左肩罩的阴影。
            a.z-=1.91f*reveal;
        }
        a.z-=.29f*chestLoad;
        float advance=ease(21.541f,24.312f,t)*(1-ease(27.73f,30.424f,t));
        a.z+=(j?5.847f:3.844f)*advance;
        if(!j)a+=V{-1.916f,-.706f,.167f}*advance;
        // 承重和摆臂之间留出轴承吃力的时间。右手抬到腹前迎风，再让重力拉回体侧。
        float f=clock*24;
        float cover=j?0.f:ease(1064.f,1112.f,f)*(1-ease(1123.f,1154.f,f));
        float swing=cosf(phase-.346f-.08f*heel)*w*s;
        // 肘座越过身体一侧时，油缸的负载连续换向，避免交替承力时的速度尖峰。
        float play=.159f*ease(1033.f,1040.f,f)*(1.f-ease(1294.f,1301.f,f));
        float driveArm=play>0.f?pressureTravel(-swing,play):max(0.f,-swing);
        float spreadSpan=play>0.f?swing+2*driveArm:abs(swing);
        a.z-=2.334f*swing+1.417f*cover;
        a.y+=.442f*driveArm-.537f*cover;
        V dockWrist={s*(16.213f+1.316f*passage),-20.046f+.781f*chestLoad,.664f+.073f*sinf(clock*1.29f)+1.136f*passage};
        // 平台进入风口，肩座先迎风，重手沿前臂滞后半拍。掌背与外侧腕甲在同一平面。
        float gust=ease(465.f,476.f,f)*(1.f-ease(532.f,549.f,f));
        float entering=ramp(475.f,534.f,f);
        float gap=bell(f-506.5f,8.371f)-.76f*bell(f-519.31f,5.2f);
        if(!j){
            dockWrist+=V{-1.214f+.419f*entering,-.219f+.163f*entering,-.634f+1.213f*entering}*passage;
            dockWrist+=V{-.097,.117,.189}*(gap*gust);
            a+=V{-.689,.411,.071}*passage;
        }else{
            dockWrist+=V{.173,-.236,-1.61}*passage;
        }
        V walkWrist=V{s*(17.23f+1.27f*spreadSpan),-17.71f+3.67f*swing*swing+1.02f*(chestLoad-armLoad),6.33f-8.47f*swing+.684f*armLoad};
        walkWrist+=V{-s*3.61f,2.613f,1.53f}*(driveArm*driveArm);
        walkWrist=mix(walkWrist,V{-10.216f,-6.97f,15.156f},cover);
        walkWrist+=V{1.624f*s,.291f,1.447f}*push+V{.212f*s,-1.043f,-1.58f}*crest;
        if(f>=1007&&f<1199){
            // 向前摆臂时肘部先抬，腕部比肘晚到。在回摆段控制拳头和胸甲、腿甲之间的间隙。
            struct Knot{float frame;V right,left;};
            constexpr Knot path[]={
                {1033,{-21.77,-16.27,2.27},{16.17,-13.108,9.387}},
                {1052,{-19.87,-18.96,.27},{12.631,-8.893,16.161}},
                {1061,{-19.37,-19.23,-.07},{13.14,-9.29,16.77}},
                {1078,{-20.48,-19.271,5.611},{19.66,-15.03,10.417}},
                {1092,{-17.611,-17.331,11.141},{19.26,-17.471,5.411}},
                {1101,{-13.317,-13.241,14.697},{18.44,-16.181,2.661}},
                {1115,{-8.47,-8.447,15.911},{17.18,-13.217,.57}},
                {1120,{-8.716,-8.679,15.911},{17.056,-13.16,.17}},
                {1139,{-15.381,-11.879,13.144},{16.27,-15.91,2.411}},
                {1155,{-20.11,-14.291,5.71},{19.836,-15.691,9.617}},
                {1162,{-20.13,-14.399,3.01},{20.236,-14.09,12.714}},
                {1178,{-18.71,-16.377,-.921},{18.71,-12.49,15.771}}
            };
            int k=0,end=int(std::size(path))-1;
            while(k<end-1&&f>path[k+1].frame)k++;
            auto h=path[max(k-1,0)],l=path[k],r=path[k+1],d=path[min(end,k+2)];
            auto coord=j?&Knot::left:&Knot::right;
            // 肩后过渡仍保留最后一段摆臂的切线，再逐渐回到自然摆动。
            float arrive=f<=1173.75f?f:1178.f-pressureTravel(1178.f-f,4.25f);
            float u=ramp(l.frame,r.frame,arrive),span=r.frame-l.frame;
            V out=(r.*coord-h.*coord)*(span/(r.frame-h.frame));
            V in=(d.*coord-l.*coord)*(span/(d.frame-l.frame));
            V desired=mix(l.*coord,r.*coord,u*u*(3-2*u))+u*(1-u)*((1-u)*out-u*in);
            float control=ease(1007,1033,f)*(1-ease(1178,1199,f));
            walkWrist=mix(walkWrist,desired,control);
            if(!j)a+=V{-.74,1.317,1.77}*braced;
            if(j){
                a+=V{-.47,.93,1.831}*turnOut+V{-.471,1.473,1.741}*braced;
                walkWrist+=V{1.991,.441,-.361}*braced-V{2.146,.116,.176}*turnOut;
                walkWrist+=V{-2.24,.113,.416}*bell(f-1057.31f,13.311f);
            }else{
                walkWrist+=V{2.641f,-.431f,-.381f}*bell(f-1076.11f,12.47f);
                walkWrist+=V{.373f,1.314f,.317f}*bell(f-1104.83f,12.53f);
            }
        }
        walkWrist=mix(dockWrist,walkWrist,afloat);
        float localLift=ease(17.42f+.636f*j,22.57f-.243f*j,t)-ease(28.34f+.386f*j,31.96f-.23f*j,t);
        V ready=V{s*(15.41f+3.17f*brace),-3.476f+5.91f*reach-s*2.17f,13.82f+1.171f*reach-.814f*brace};
        // 大幅横扫前双臂先向外展。近端掌根从图像左侧入画，远臂抬高后顺势下压。
        float spread=ease(17.7,21.42,t)*(1-ease(22.894,24.49,t));
        ready+=j?V{2.327f,12.096f,-.531f}*ease(17.7,21.34,t)*(1-ease(22.91,24.722,t)):V{-10.91f,.369f,-2.53f}*spread;
        if(j)ready+=V{1.067f,-2.61f,-.381f}*bell(t-23.04f,.752f)+V{3.66f,3.813f,1.37f}*bell(t-24.31f,.364f);
        V target=mix(walkWrist,ready,localLift);
        // 左拳击入右掌，掌根略低，掌指随后收拢。接触后两手共享余震位移。
        // 以机体自身的左右为准，左手的背甲法线是局部正 X。拳背朝上，前四个指根沿掌面宽度排开。
        V openDir=norm(dir(simd_inverse(p.body),V{.086f,.994f,.066f}));
        M receiver=aim(O,openDir,dir(ry(.031f),-Z));
        M striking=receiver*ry(-pi*.5f);
        // 右掌沿手背法线外旋，左拳姿态独立。对应指节角度根据六个接触点拟合。
        receiver=receiver*rx(0.416f);
        // 掌指共同绕竖直轴转向，使远拳的手背朝上，近手虎口将要碰到拳峰时稍作退让。
        V base=V{-7.117f,-1.051f,17.571f}-Y*(.211f*bell(clock*24-745.1f,4.866f));
        V meet=j?base+dir(receiver,V{6.033f,.215f,2.971f}):base;
        meet+=V{-.397f*jolt+.177f*compress,-.293f*jolt+.11f*compress,-.091f*jolt+.121f*compress};
        float transit=(j?drive:receive)*(1-release);
        target=mix(target,meet,transit);
        target.y+=.817f*sinf(pi*transit)*(j?.354f:1.f);
        target.z+=.839f*sinf(pi*transit);
        if(!j){
            // 从电影的肩灯、掌根和前臂上缘反算扫臂弧线。止动段只受共同的碰撞冲量驱动。
            float f=clock*24;
            // 掌根沿圆弧横扫，肘部提供十二米支撑半径。离开相接点后再借重力下坠。
            struct Key {float f;V center;};
            const Key arc[]={
                {695,{-22.91,-.633,10.81}},{707,{-22.723,-.287,11.611}},
                {713,{-22.617,-.111,12.337}},{718,{-22.45,.067,13.391}},
                {723,{-21.801,-.29,14.298}},{728,{-20.07,-.669,15.546}},
                {733,{-17.841,-1.037,16.133}},{737,{-13.193,-.691,16.317}},
                {741,{-7.996,-.993,17.116}},{744,base},{816,base},
                {819,{-7.596,-.901,17.495}},{824,{-8.594,-.531,16.347}},
                {829,{-10.138,.28,15.842}},{833,{-10.956,-.17,15.042}},
                {836,{-11.217,-.89,14.913}},{838,{-11.34,-1.661,14.341}},
                {841,{-11.686,-3.571,13.633}},{843,{-11.971,-5.527,12.954}},
                {845,{-12.389,-7.861,12.411}},{850,{-13.944,-13.516,11.12}},{856,{-16.12,-16.313,8.65}}
            };
            int k=0,end=(int)std::size(arc)-1;
            while(k<end-1&&f>arc[k+1].f)++k;
            auto h=arc[max(k-1,0)],l=arc[k],r=arc[k+1],d=arc[min(end,k+2)];
            float u=ramp(l.f,r.f,f),span=r.f-l.f;
            V out=(r.center-h.center)*(span/(r.f-h.f));
            // 收臂末端的速率由正常行走姿态接管。最后一个采样点的切线归零，腕根不会突然止动。
            V in=k==end-1?O:(d.center-l.center)*(span/(d.f-l.f));
            V aim=mix(l.center,r.center,u*u*(3-2*u))+u*(1-u)*((1-u)*out-u*in);
            float seek=ease(676,707,f)*(1-ease(743,744,f));
            float leave=ease(815.9f,823.6f,f)*(1-ease(849,862,f));
            target=mix(target,aim,seek+leave);
            // 捕捉掌根在透视画面中的弧线。接拳前留一点让位行程，手背承力后完全交给共同支点。
            float approach=ease(693.f,706.f,f)*(1.f-ease(716.f,726.f,f));
            V start=V{-.866,.463,-.044}*approach;
            V press=V{.553,-.081,.279}*ease(718.f,730.f,f);
            press+=V{.447,-.131,.498}*ease(729.f,737.f,f);
            target+=start+press*(1.f-ease(737.f,742.49f,f));
            // 掌根略早于臂甲到位，四指顺着惯性继续向前上方伸出。
            float present=ease(729.17f,736.61f,f)*(1.f-ease(737.31f,743.92f,f));
            target+=V{1.263,.411,-.193}*present;
            target+=V{.156,.413,.11}*bell(f-741.f,2.717f)*(1.f-ease(741.5f,743.81f,f));
        }else{
            float f=clock*24.f;
            target+=V{-2.681,-2.691,-.176}*bell(f-712.36f,9.97f)*(1-ease(735,742,f));
            target+=V{-2.276,4.981,1.017}*bell(f-839.31f,8.596f)*ease(819,828,f);
            target+=V{-2.236,.491,-2.691}*bell(f-833.641f,9.746f)*ease(822,829,f);
            // 蓄势时远肘向后撤，先收紧左拳，再从肘关节带动前臂入镜。
            V coil=mix(V{2.976,-.641,-4.234},V{-.437,-.31,-2.914},ease(710,722,f));
            coil=mix(coil,V{-1.726,-2.13,-2.613},ease(724,733,f));
            coil=mix(coil,V{1.23,-2.881,-2.77},ease(733,737,f));
            target+=coil*ease(682,705,f)*(1-ease(737,742,f));
            // 远拳在起势时抬到颈圈上缘，再沿收肘的方向压向掌心。落掌之前补偿归零。
            V reachOut=mix(V{.391,1.699,1.311},V{.531,.913,1.559},ease(706.f,716.f,f));
            reachOut=mix(reachOut,V{.967,.966,2.739},ease(716.f,726.f,f));
            reachOut=mix(reachOut,V{.69,.746,1.834},ease(726.f,731.f,f));
            reachOut=mix(reachOut,V{-.227,.611,-.171},ease(731.f,737.f,f));
            target+=reachOut*ease(679.f,706.f,f)*(1.f-ease(736.f,741.41f,f));
            target+=V{.553,-1.536,-.614}*bell(f-831.141f,3.374f);
            target+=V{-1.364,2.163,.217}*bell(f-845.236f,4.671f);
        }
        // 双手在同一惯性系横移。碰撞时肘部形成略微向下的受力线，定势后再把腕部移回胸前。
        float track=clock*24;
        float pushOut=ease(729.17f,743.719f,track)*(1.f-ease(827.f,841.71f,track));
        V traction=mix(V{.37,-.037,.116},V{.811,.116,.233},ease(743.413f,751.41f,track));
        target+=traction*pushOut;
        if(j){
            // 掌指卸力后，左腕仍停在炉膛右上方，肘轴下落先于拳峰。
            float hang=ease(821.913f,827.116f,track)*(1.f-ease(834.f,843.7f,track));
            V above=mix(V{-.564,1.316,-2.423},V{-1.731,3.114,-3.139},ease(824.f,830.941f,track));
            target+=above*hang;
        }else{
            target+=V{.514,-.181,.857}*bell(track-831.f,7.34f)*ease(818.f,827.f,track);
            // 迎拳时肩腕之间的有效半径缩短，镜头从前臂下缘越到掌根。标定点取指尖、掌根和肘轴。
            float travelIn=ease(728.41f,736.317f,track)*(1.f-ease(738.11f,743.967f,track));
            float breakAway=ease(819.117f,829.14f,track)*(1.f-ease(839.54f,846.13f,track));
            target+=V{-2.463,-.046,.149}*travelIn;
            target+=mix(V{-1.451,-.221,.314},V{-.446,.026,1.971},ease(831.f,839.47f,track))*breakAway;
            // 右腕在上臂收回前托住掌根，靠近镜头的小指侧先翻向灯光，再由肘轴带动向下。
            float span=ease(823.87f,831.973f,track)*(1.f-ease(834.11f,841.57f,track));
            float near=ease(836.61f,844.83f,track)*(1.f-ease(844.83f,855.63f,track));
            target+=V{.697f,.631f,.511f}*span+V{1.634f,2.49f,.471f}*near;
            const auto dPalm=palmStroke(f);
            target+=V{dPalm[0],dPalm[1],dPalm[2]};
            if(f>687.f&&f<739.f){
                const auto arm=wristRise(f);
                target+=V{arm[3],arm[4],arm[5]};
            }
            // 手松开后，厚重的肘架先落下，腕轴继续向上托着掌根和指尖，直到手背退出探照灯。
            float sink=ease(822.317f,832.471f,f)*(1.f-ease(836.171f,846.13f,f));
            float palmDip=ease(824.73f,832.37f,f)*(1.f-ease(836.63f,846.11f,f));
            float load=ease(820.819f,825.311f,f)*(1.f-ease(825.711f,831.737f,f));
            target+=V{-.624f,-1.916f,1.223f}*sink+V{-.871f,-.717f,.347f}*palmDip;
            target+=V{.231f,.216f,.417f}*load;
        }
        auto arc=swingTrack(f,j);
        a+=arc.seat;
        target+=arc.knuckle;
        auto stop=[&](V point){
            float reach=simd_distance(a,point);
            if(f>1033.f&&f<1301.f){
                // 接近肘轴止挡时由承力环提前消掉一部分速度，避免运动中的肘轴突然反向。
                float share=ease(1033.f,1038.f,f)*(1.f-ease(1294.f,1301.f,f));
                float rest=reach-pressureTravel(reach-24.19f,.376f*share);
                if(rest<reach)return a+norm(point-a)*rest;
            }
            if(reach>24.19f)return a+norm(point-a)*24.19f;
            return point;
        };
        target=stop(target);
        if(f>1033.f&&f<1301.f){
            auto lead=followThrough(f,j);
            a+=lead.seat;
            target+=lead.knuckle;
            if(!j){
                // 手臂划过取景器后肩架向后滑到止挡，腕甲靠重力低垂，下一步才回收。
                float trail=ease(1173.f,1193.f,f)*(1.f-ease(1203.f,1228.f,f));
                a+=V{-.236,-.717,-1.831}*trail;
                target+=V{.219,-1.261,-1.947}*trail;
            }
            // 回到背面时，左肩先压住水，肘下折后肩架沿滑槽向外展开。
            float recover=ease(1203.f,1228.f,f)*(1.f-ease(1268.f,1301.f,f));
            a+=(j?V{1.566,1.641,-.844}:V{-.361,1.17,-.497})*recover;
            target+=(j?V{-.134,-.681,.061}:V{.247,-1.191,-.344})*recover;
            // 右臂向内收时肩关节先紧一下，肘轴在腕部到达最低点前开始朝外转。
            float draw=bell(f-1132.71f,9.137f)*ease(1103.f,1124.f,f)*(1.f-ease(1147.f,1162.f,f));
            float press=ease(1136.f,1154.f,f)*(1.f-ease(1154.f,1169.f,f));
            // 浪推到背侧时，两臂从向外的摆动转为顺重力下沉。肩架的复位晚于手腕。
            float wet=ease(1204.f,1228.f,f)*(1.f-ease(1253.f,1290.f,f));
            float lag=ease(1231.f,1259.f,f)*(1.f-ease(1274.f,1299.f,f));
            float beat=bell(f-1096.37f,6.317f)*ease(1077.f,1087.f,f)*(1.f-ease(1103.f,1117.f,f));
            a+=(j?V{2.901,1.611,-2.703}:V{-2.906,2.84,-1.715})*wet;
            a+=(j?V{.027,-1.393,-2.358}:V{2.422,-.127,-1.209})*lag;
            target+=(j?V{2.415,2.181,-.668}:V{-.095,2.181,.749})*wet;
            target+=(j?V{2.101,-.989,2.641}:V{-.553,-.841,-.705})*lag;
            if(j){
                // 收拳后掌面略向下垂，肩架先行，腕部经过最低点后才带动护腕转向。
                target+=V{-.117,-1.671,-.417}*press;
                a+=V{.137,-.397,.371}*press;
            }else{
                target+=V{1.13,.247,.217}*draw+V{.119,.641,.371}*beat;
                a+=V{.716,.147,-.316}*draw;
            }
            arc.axis+=lead.axis+(j?-.137f*press-.6f*wet+.029f*lag:.061f*beat-.093f*draw+.235f*wet+.025f*lag);
            target=stop(target);
        }
        V pole=mix(V{s*.288f,-.207f,-1.f},V{s*1.312f,-1.45f,-.426f},lift);
        if(!j)pole=mix(pole,V{-1,-.661f-.343f*bell(clock*24-736.31f,5.684f),.571},ease(22.31f,24.217f,t)*(1-ease(28.577f,30.84f,t)));
        if(j){
            float f=clock*24;
            pole=mix(pole,V{1.546f,-.41f,.669f},joined);
            V rear=mix(V{.84,-.414,-.37},V{.81,-.27,-.531},ease(707,718,f));
            rear=mix(rear,V{.86,-.193,-.47},ease(721,731,f));
            rear=mix(rear,V{.967,-.147,-.163},ease(731,737,f));
            rear=mix(rear,V{.534,-.771,.661},ease(737,744,f));
            pole=mix(pole,rear,ease(682,706,f)*(1-ease(819,829,f)));
        }
        pole=mix(pole,V{-1.052f,-.869f,-.136f},cover);
        // 接力时肘轴略微抬升，与迎击的拳峰保持一致，腕部不单独变速。
        if(!j){
            pole.y+=.083f*joined-.273f*bell(clock*24.f-731.61f,7.92f)-.241f*bell(clock*24.f-829.61f,9.717f);
            float f=clock*24.f;
            V poleIn=mix(V{.043,-.881,-.319},V{-.109,-.865,-.418},ease(706,718,f));
            poleIn=mix(poleIn,V{-.539,-.702,-.468},ease(717,730,f));
            pole=mix(pole,poleIn,ease(688,706,f)*(1-ease(727,736,f)));
            pole+=V{.27,.016,-.111}*bell(f-847.f,4.267f);
            // 腕根在视野前方横扫时，肘轴绕肩腕连线抬起。这样前臂会先趋于水平，再迎上掌根。
            float throwAxis=-.073f*bell(f-729.317f,4.13f)-.246f*bell(f-736.691f,4.647f);
            throwAxis+=.061f*ease(743.1f,752.1f,f)*(1.f-ease(817.f,823.f,f));
            throwAxis-=.118f*bell(f-831.11f,5.74f);
            pole=simd_act(simd_quaternion(throwAxis,norm(target-a)),pole);
        }
        // 两腕锁住后，左肘仍在上抬卸力，右肘略早制动。保持两条上臂和前臂的物理长度。
        float arrest=ease(734.7f,746.4f,f)*(1.f-ease(817.7f,831.61f,f));
        float coast=ease(741.73f,751.43f,f)*(1.f-ease(812.f,825.66f,f));
        pole=simd_act(simd_quaternion(j?.346f*arrest+.097f*coast:-.103f*arrest+.014f*coast,norm(target-a)),pole);
        // 左手已抽离后再把肘架带向外侧，露出胸部承力杆。
        if(j&&f>822.513f&&f<846.371f){
            float outward=ease(822.513f,830.31f,f)*(1.f-ease(836.13f,846.371f,f));
            pole=simd_act(simd_quaternion(.253f*outward,norm(target-a)),pole);
        }
        if(f>1009.f&&f<1301.f)pole=simd_act(simd_quaternion(arc.axis,norm(target-a)),pole);
        V e=jointAt(a,target,pole,12.32,12.18);
        p.shoulder[j]=pt(p.body,a);p.elbow[j]=pt(p.body,e);p.wrist[j]=pt(p.body,target);
        // 按肘内侧的弯曲平面定义有向轴。手臂转到侧面时世界横轴投影可以过零，
        // 不在过零点交换两端，避免肘部转轴和腕甲跳转半圈。
        V elbowAxis=norm(cross(target-e,e-a));
        p.upper[j]=p.body*downAxis(a,e,elbowAxis);
        float rollIn=ease(22.813f,24.737f,t)*(1-ease(27.842f,30.613f,t));
        p.fore[j]=p.body*downAxis(e,target,elbowAxis)*ry(s*(.23f+.39f*lift-.66f*passage)-(j?.539f*rollIn:.313f*rollIn)+(!j?.085f*joined:0.f));
        if(f>1033.f&&f<1301.f){
            // 旋转分摊在前臂套筒与掌部球轴上。蓝色腕甲在经过胸灯时把红色侧沿转向上方。
            float across=ease(1033,1087,f)*(1-ease(1152,1179,f));
            float returnArm=ease(1163,1188,f)*(1-ease(1243,1301,f));
            float wind=ease(1083,1117,f)*(1-ease(1128,1154,f));
            float slip=ease(1121.f,1149.f,f)*(1.f-ease(1159.f,1187.f,f));
            float catchWind=bell(f-1096.f,11.317f)*ease(1061.f,1074.f,f)*(1.f-ease(1103.f,1119.f,f));
            p.fore[j]=p.fore[j]*ry(j?-.279f*across+.219f*slip:-.131f*across-.384f*returnArm-.334f*wind-.391f*catchWind);
        }
        V rest=norm(target-e);
        V readyDir=norm(V{-s*.38f,.91f,.176f});
        V handZ=norm(mix(rest,readyDir,lift)+Z*(.86f*sinf(pi*lift)));
        handZ=norm(mix(handZ,V{.871f,-.413f,.256f},cover*.69f));
        if(!j&&f>1108.f&&f<1232.f){
            // 收臂时指端比腕根晚半拍，弯曲量由掌轴给出，手腕球头始终共心。
            float drop=.441f*ease(1108,1136,f)*(1.f-ease(1149,1167,f));
            drop+=.217f*ease(1181,1193,f)*(1.f-ease(1207,1232,f));
            handZ=norm(mix(handZ,V{-.067,-.971,-.119},drop));
        }
        if(j&&f>1127.f&&f<1181.f){
            float hang=.311f*ease(1127.f,1153.f,f)*(1.f-ease(1156.f,1181.f,f));
            handZ=norm(mix(handZ,V{-.137,-.947,.111},hang));
        }
        if(j)handZ=norm(handZ+V{.831f,.227f,.133f}*spread);
        if(!j)handZ=norm(mix(handZ,norm(V{.151,-1,.179}),.897f*passage));
        else handZ=norm(mix(handZ,norm(V{-.036,-1,.053}),.49f*passage));
        M carry=aim(O,handZ,cross(handZ,X))*rz(passage*(j?.316f:-.641f+.068f*entering));
        // 远拳外旋后沿受力轴收紧，近掌从掌缘转到手背。
        if(j)carry=carry*rz(.711f*ease(663,701,clock*24)*(1-ease(716,730,clock*24)));
        M lock=j?striking:receiver;
        // 右掌在迎拳前稍向外展，掌根先靠近拳峰，再由掌指关节完成闭合。
        if(!j)lock=lock*ry(.179f*(1-ease(24.337f,24.754f,t))+.813f*ease(28.781f,29.671f,t));
        float turn=ease(j?22.869f:22.31f,j?24.682f:24.439f,t)*(1-ease(28.943f,30.327f,t));
        p.hand[j]=p.body*at(target)*blendRotation(carry,lock,turn);
        // 解锁后前臂旋前，镜头沿掌的窄边看向刚松开的四指。
        if(!j)p.hand[j]=p.hand[j]*rz(-.327f*bell(clock*24-734.37f,5.716f)*(1-ease(740.f,743.7f,clock*24))-.521f*(ease(822.1f,837.6f,clock*24)-ease(839.1f,855.6f,clock*24)));
        if(!j){
            // 离开后维持手掌向下压的趋势，指尖比手腕晚落，手背沿肩部灯光划过。
            float f=clock*24;
            float faceOn=ease(728.416f,734.41f,f)*(1.f-ease(738.31f,743.916f,f));
            p.hand[j]=p.hand[j]*ry(.112f*faceOn)*rx(.146f*faceOn)*rz(-.101f*faceOn);
            float yawOut=ease(826,838,f)*(1-ease(845,862,f));
            V axis=mix(V{.787,.631,.411},V{.816,.217,.51},ease(837,846,f));
            M releasePalm=aim(O,axis,V{.14,.307,-1})*rz(-.243f);
            M relative=simd_inverse(p.body*at(target))*p.hand[j];
            p.hand[j]=p.body*at(target)*blendRotation(relative,releasePalm,yawOut*.856f);
            // 离掌时以腕为轴，掌背抬起。指尖在第二节回扣，形成由手背到指尖连贯的弧线。
            float arcBack=ease(827.11f,833.84f,f)*(1.f-ease(836.1f,843.16f,f));
            float hook=ease(823.37f,828.11f,f)*(1.f-ease(833.61f,839.14f,f));
            p.hand[j]=p.hand[j]*ry(-.115f*arcBack-.051f*hook-.198f*ease(839.61f,845.47f,f)*(1-ease(845.47f,854.91f,f)))*rz(-.202f*arcBack+.041f*hook);
            if(f>687.f&&f<739.f){
                const auto arm=wristRise(f);
                p.hand[j]=p.hand[j]*ry(arm[0])*rx(arm[1])*rz(arm[2]);
            }
            const auto dPalm=palmStroke(f);
            p.hand[j]=p.hand[j]*rx(dPalm[3])*ry(dPalm[4])*rz(dPalm[5]);
            // 手松开后，厚重的肘架先落下，腕轴继续向上托着掌根和指尖，直到手背退出探照灯。
            float sink=ease(822.317f,832.471f,f)*(1.f-ease(836.171f,846.13f,f));
            float palmDip=ease(824.73f,832.37f,f)*(1.f-ease(836.63f,846.11f,f));
            float tip=ease(821.31f,824.71f,f)*(1.f-ease(827.17f,832.617f,f));
            p.hand[j]=p.hand[j]*ry(-.111f*sink-.167f*palmDip-.016f*tip)*rz(.031f*sink);
        }
        // 环绕时腕轴跟着肘部转动，拇指向食指面收进，握拳背甲向机外。
        if(clock*24>964.f){
            float orbit=clock*24;
            float roll=ease(964.f,1033.f,orbit)*(1.f-ease(1162.f,1213.f,orbit));
            float swing=ease(1081.f,1115.f,orbit)*(1.f-ease(1137.f,1157.f,orbit));
            float twist=j?-.47f+.341f*swing:-1.263f+.651f*swing-.54f*ease(1137.f,1156.f,orbit);
            p.hand[j]=p.hand[j]*rz(twist*roll);
            if(j&&orbit>1034.f&&orbit<1207.f){
                float outward=ease(1034.f,1081.f,orbit)*(1.f-ease(1161.f,1207.f,orbit));
                float fall=ease(1127.f,1153.f,orbit)*(1.f-ease(1156.f,1196.f,orbit));
                p.hand[j]=p.hand[j]*rz(2.261f*outward-1.147f*fall);
            }
            if(!j&&orbit>1071.f){
                // 机体右侧迎风时前臂先内旋，收回肘部才反向旋后。腕心和掌指的受力轴不平移。
                float forward=ease(1071.f,1096.f,orbit)*(1.f-ease(1141.f,1161.f,orbit));
                float back=ease(1156.f,1192.f,orbit)*(1.f-ease(1257.f,1299.f,orbit));
                float edge=ease(1112.f,1137.f,orbit)*(1.f-ease(1156.f,1176.f,orbit));
                p.hand[j]=p.hand[j]*rz(-.341f*forward+.471f*edge+1.146f*back);
            }
        }
        p.grip[j]=j?.978f-.57f*passage+.022f*ease(17.68,21.27,t):.988f-.587f*passage-.988f*ease(17.84,21.14,t)+.391f*ease(24.832,25.284,t)-.138f*ease(28.017,28.659,t)+.718f*ease(29.74,31.8,t);
        if(!j)p.grip[j]=mix(p.grip[j],.347f+.041f*entering+.013f*gap,passage);
    }
    return p;
}
Skeleton animate(const Pose& p){
    Skeleton b;
    b.fill(I);
    b[Chest]=p.body;b[Head]=p.head;b[Hips]=p.root;
    b[Spine]=at(mix(pt(p.body),pt(p.root),.579f))*blendRotation(p.root,p.body,.418f);
    // 腰背各节有独立随动比例，活塞由两端球铰的位置确定伸缩量。
    for(int i=0;i<2;i++){
        float k=i?.328f:.595f;
        b[NeckRack+i]=at(mix(pt(p.root),pt(p.body),k))*blendRotation(p.root,p.body,k);
    }
    b[Fan]=p.body*at(V{0,-.614,7.071})*rx(.102)*rz(-.632f*p.t-1.373f*ease(9.16,14,p.t)-1.982f*ease(24.76,29,p.t));
    // 入水后撑开隔热套，抱拳时略微后挫，离开近景时随泄压过程复位。
    float shield=(ease(25.91f,27.53f,p.t)-ease(34.61f,38.713f,p.t))*(1.f-.047f*p.shock);
    b[Cowl]=p.body*at(dir(rx(.102f),Z*(-1.067f*(1.f-shield))));
    b[Dock]=I;
    b[Dolly]=at(launch(p.t));
    // 切至门内的机位，近侧活动闸翼让出摄影通道，头盔特写可以完整看见后方吊顶。
    float clear=p.t*24.f>394.5f?56.f:0.f;
    // 活动门叶沿上方斜槽滑开，框边在仰拍中趋于竖直。
    b[GateA]=at(-X*(14.513f-.602f*ramp(355.f,394.f,24.f*p.t)+clear))*at(Y*78.49f)*rz(.063f)*at(-Y*78.49f);
    b[GateB]=at(X*(gate(p.t)+clear));
    if(p.t*24.f>475.5f&&p.t*24.f<654.5f){
        // 海侧门外的另一座坞口与托架在纵深上错开。切至长焦全景时可以看见它的整面内壁。
        float f=p.t*24;
        b[GateA]=at(V{f<533.5f?-5.29f-.649f*ease(476,534,f):-51.83f+2.17f*ease(534,571,f),0,3});
        float u=ramp(476,533,f);
        b[GateB]=f<533.5f?at(V{63.44222,-7.703,45.84225}+V{2.50697,0,2.6034}*u+V{.3433,0,1.75385}*(4*u*(1-u))):at(V{276.93,0,30.4});
    }
    // 坞道有两列并行的通道。镜头贴闸时拍带侧壁的内闸，拉远看的是沿海一排有肋拱的外闸。
    bool outer=p.t*24.f>533.5f&&p.t*24.f<654.5f;
    b[Sluice]=b[GateA]*at(outer?V{0,0,-89.11}:O);
    b[Arcade]=b[GateA]*at(outer?O:V{0,0,-135.61});
    b[Headrock]=at(outer?V{11.16,-47.6,0}:O);
    b[Runway]=at(outer?V{-36.14,-11.941,-1.966}:O);
    // 机库与外港分开装载。室内用同一空闲槽位驱动检修桥，外门仰拍看见后方停靠的桥架，
    // 胸前轨道仰拍看见随行的前桥。位置由悬杆上端四个取景时刻反投影求出。
    float tick=24.f*p.t;
    if(tick>354.5f&&tick<394.5f)b[Runway]=at(V{12.67,15.47,-52.44});
    if(tick>394.5f&&tick<475.5f){
        float s=(tick-405.f)/64.f;
        V travel=V{-1.281,15.47,19.723}+V{2.631,0,5.743}*s-V{.474,0,.096}*(s*(1-s));
        b[Runway]=at(travel);
    }
    b[Boat]=vessel(p.t);
    for(int j=0;j<2;j++){
        float s=j?1:-1;
        V lug=pt(p.root,V{2.234f*s,1.712f,-5.746f});
        V boss=pt(p.body,V{3.217f*s,-4.32f,-5.946f});
        V dorsal=dir(b[Spine],-Z);
        b[Barrel0+j]=aim(lug,boss-lug,dorsal);
        b[Shaft0+j]=aim(boss,lug-boss,dorsal);
        b[Arm0+j]=p.upper[j];b[Fore0+j]=p.fore[j];b[Hand0+j]=p.hand[j];
        b[Thigh0+j]=p.thigh[j];b[Leg0+j]=p.shin[j];b[Foot0+j]=at(p.foot[j])*ry(.131f*s);
        float slide=ease(21.61f,24.741f,p.act)*(1.f-ease(27.89f,30.44f,p.act));
        float folded=1.f-ease(20.1f,26.f,p.t);
        // 散热翼根部的铰链藏在肩甲后。进入开阔水面后抬升，浪头撞上前回收，前灯同轴。
        float spread=ease(905.f,962.f,p.t*24)*(1.f-ease(1152.f,1209.f,p.t*24));
        float crosswind=bell(p.t*24-994.7f,25.7f);
        float wing=spread*(j?1.f-.731f*crosswind:.091f);
        V rootWing=V{4.737f*s,7.913,-2.417};
        b[Fin0+j]=p.body*at(rootWing)*ry(-s*(.467f-.614f*crosswind)*wing+s*spread*.437f*crosswind)*rz(s*.216f*wing)*rx(-.071f*wing)*at(-rootWing);
        float feather=ease(1003.f,1041.f,p.t*24.f)*(1.f-ease(1172.f,1211.f,p.t*24.f));
        // 鳍片上缘迎风后向脊背收拢，避免镜头绕到身前时掩住肩部。
        float tuckWing=feather*(j?.893f+.43f*bell(24.f*p.t-1158.3f,17.3f):.37f);
        // 远肩翼端在镜头越过胸侧时向外倾开，给头灯让出通道。
        float spreadFront=ease(914.f,953.f,p.t*24)*(1.f-ease(968.f,994.f,p.t*24));
        if(j)tuckWing+=.516f*spreadFront+.171f*bell(p.t*24-1032.f,14.33f);
        if(j){
            // 拖架通过狭窄门翼时沿根部导轨回收散热片。随托架离坞再向海面转回。
            float f=24*p.t;
            float latch=ease(314,353,f)*(1-ease(475,525,f));
            float clear=ease(383,408,f);
            V socket=mix(V{1.17564,-1.11605,-.66421},V{1.61444,-1.10785,-.50884},clear);
            b[Fin1]=b[Fin1]*at(rootWing+socket*latch)*ry((-.25929f-.49051f*clear)*latch)
                *rz((-.06092f+.01267f*clear)*latch)*rx((-.55473f+.01083f*clear)*latch)*at(-rootWing);
        }
        if(j){
            // 合掌时远肩下压。散热翼向后翻，尖端落在远侧拳缘和眉灯之间。
            float f=24*p.t;
            float lower=ease(556,684,f)*(1-ease(852,913,f));
            float rise=ease(706,740,f),release=ease(813,844,f);
            V shift=mix(mix(V{-.43752,-1.49539,-.11424},V{-.34959,-1.36675,-.00918},rise),V{-.49474,-1.24495,-.12052},release);
            V turn=mix(mix(V{.1184,-.10331,-.93192},V{-.41005,.15235,-.67917},rise),V{.10236,.21562,-.85042},release);
            b[Fin1]=b[Fin1]*at(rootWing+shift*lower)
                *ry(turn.x*lower)*rz(turn.y*lower)*rx(turn.z*lower)*at(-rootWing);
        }
        b[Fin0+j]=b[Fin0+j]*at(rootWing)*rx(-.706f*tuckWing)*rz(-s*.347f*tuckWing)*at(-rootWing);
        // 仰拍时先起远侧鳍尖，风压最大时压低收拢，最后随肩轴复位。
        if(j){
            float f=24.f*p.t;
            float front=ease(921.f,951.f,f)*(1.f-ease(964.f,990.f,f));
            float emerge=ease(1001.f,1031.f,f)*(1.f-ease(1032.f,1059.f,f));
            b[Fin1]=b[Fin1]*at(rootWing+V{.413,.297,.179}*front+V{.766,.667,.327}*emerge)
                *rz(.213f*front+.162f*emerge)*at(-rootWing);
            if(f>1117.f&&f<1187.f){
                // 回摆时迎风侧鳍尖降低，灯杯、金属护条和滴水点跟着同一铰链运动。
                float close=ease(1117.f,1146.f,f)*(1.f-ease(1163.f,1187.f,f));
                b[Fin1]=b[Fin1]*at(rootWing)*rz(-.327f*close)*ry(.137f*close)*at(-rootWing);
            }
        }
        float tuck=j?0.f:(.694f+.163f*bell(p.t*24-964.f,11.71f))*ease(918.f,956.f,p.t*24)*(1.f-ease(1031.f,1068.f,p.t*24));
        float shoulderLock=ease(331.f,354.f,p.t*24.f)*(1.f-ease(394.f,463.f,p.t*24.f));
        b[Cap0+j]=p.body*at(V{-.241,-.781,.493}*tuck)*at(V{-.562f*s,-1.926f,-2.113f}*folded)*at(pt(simd_inverse(p.body),p.shoulder[j])+V{(j?-.264f:1.979f)*slide,-.311f*slide,(j?-.041f:-1.497f)*slide+(j?1.91f:0.f)*ease(333.1f,354.4f,p.t*24)*(1-ease(394.3f,411.1f,p.t*24))})*ry(-.456f*s*folded+.131f*s-.051f*cosf(pi*p.step)-(!j?.341f*slide:.0f))*rz(-.861f*tuck+s*(-.217f+.384f*p.open+.623f*p.contact-.057f*p.shock))*rx(.251f*tuck-.026f-.232f*slide+.016f*s*cosf(p.t)-.047f*p.shock+.041f*p.catching);
        if(!j){
            // 护肩绕自身支点反向少转一段，保持上缘和肩灯的视线。根部滑座先下沉，松拳后再回弹。
            float f=p.t*24.f;
            float follow=ease(676.f,706.f,f)*(1.f-ease(848.f,896.f,f));
            float load=ease(716.f,731.f,f);
            float back=ease(818.f,844.61f,f);
            float touch=p.contact;
            V translation=mix(V{1.117,-2.571,2.674},V{-.913,-2.873,1.131},load);
            V angles=mix(V{-.233,.164,-.363},V{-.153,.227,-.318},load);
            translation=mix(translation,V{-.681,-1.17,2.516},touch);
            angles=mix(angles,V{-.127,.677,-.295},touch);
            translation=mix(translation,V{.249,-.891,.913},back);
            angles=mix(angles,V{-.217,.147,.317},back)*follow;
            b[Cap0]=at(dir(p.body,translation*follow))*b[Cap0]*ry(angles.x)*rz(angles.y)*rx(angles.z);
            // 承力时独立肩轴略作内旋，让耗能行程带着装甲上沿一起下沉。
            float settle=touch*follow;
            b[Cap0]=at(dir(p.body,V{-.273,-.414,.51}*settle))*b[Cap0]*ry(.182f*settle)*rz(.081f*settle)*rx(.093f*settle);
            // 越过滑门时肩罩从胸甲后抬起，顺着内侧的承力滑轨向前伸出。
            float slideDoor=ease(334.f,354.5f,f)*(1.f-ease(410.1f,465.f,f));
            b[Cap0]=at(dir(p.body,V{.893,1.899,2.019}*slideDoor))*b[Cap0]*rz(.147f*slideDoor)*rx(.06f*slideDoor);
            // 涉水仰拍的滑座沿弧槽回收，转轴抬起胸侧切角，露出主梁和肩灯。
            float lift=ease(917.f,956.f,f)*(1.f-ease(1032.f,1066.f,f));
            float reach=ease(957.f,989.f,f),draw=ease(993.f,1032.f,f);
            V shoulderShift=mix(mix(V{1.35693,-.09966,.61711},V{.04408,-.99156,-1.0932},reach),V{.79666,-.57185,-.79106},draw);
            V shoulderTilt=mix(mix(V{.04543,.51039,-.46188},V{.03848,.48927,-.31989},reach),V{.0809,.52812,-.22694},draw)*lift;
            b[Cap0]=at(dir(p.body,shoulderShift*lift))*b[Cap0]*ry(shoulderTilt.x)*rz(shoulderTilt.y)*rx(shoulderTilt.z);
            // 镜头切到远处时肘根下沉，肩盖与外侧检修灯沿各自导轨归位。
            float arc=ease(1029.f,1048.f,f)*(1.f-ease(1163.f,1195.f,f));
            float early=ease(1017.f,1035.f,f)*(1.f-ease(1051.f,1081.f,f));
            float side=ease(1131.f,1151.f,f)*(1.f-ease(1169.f,1187.f,f));
            float raise=ease(1067.f,1084.f,f)*(1.f-ease(1121.f,1147.f,f));
            V seatArc=V{1.073,-.879,.167}*arc+V{.563,-.836,.116}*early+V{1.107,-2.971,.817}*side;
            seatArc+=V{.131,1.213,-.374}*raise;
            b[Cap0]=at(dir(p.body,seatArc))*b[Cap0]*ry(.19f*arc)*rz(-.092f*arc+.337f*early+.137f*side+.167f*raise);
            if(f>937.f&&f<1054.f){
                // 锁紧环、导风罩和灯座都随这个铰轴运动。手臂和手指仍由各自关节约束。
                auto stroke=capTravel(f);
                V pivot={1.447,1.317,.414};
                V shift={stroke[0],stroke[1],stroke[2]};
                b[Cap0]=b[Cap0]*at(pivot+shift)*ry(stroke[3])*rz(stroke[4])*rx(stroke[5])*at(-pivot);
            }
            // 船台上的肩灯升起，出水时灯座沿斜槽缩回顶甲，给转动的护肩留出间隙。
            V hub=V{-3.19,3.11,3.24};
            float retract=ease(568.f,663.f,f)*(1.f-ease(854.f,921.f,f));
            V shift=mix(V{.497,-1.014,-2.137},V{.731,-.513,-2.239},touch);
            // 随抬肩转动外侧压盖。扭矩轴在灯架根部，转角由灯杯、滚轮两端和肩盖尖角联合校准。
            V pin={-4.91,4.01,4.14};
            V t0=mix(V{.141,1.146,.971},V{.223,1.004,.479},load);
            V r0=mix(V{.016,.416,.17},V{-.519,.357,.174},load);
            t0=mix(mix(t0,V{.613,.671,.763},touch),V{.477,-1.566,-.476},back)*follow;
            r0=mix(mix(r0,V{-.191,.572,.311},touch),V{.107,.346,-.431},back)*follow;
            t0+=V{1.367,-1.046,-2.641}*arc+V{1.112,-.147,-.713}*early;
            r0+=V{-.391,.316,-.113}*arc;
            b[ShoulderRack]=b[Cap0]*at(hub+shift*retract+t0)*rx(-.264f*retract)*ry(.316f*retract)*at(pin-hub)
                *ry(r0.x)*rz(r0.y)*rx(r0.z)*at(-pin);
        }
        if(j)b[Cap1]=b[Cap1]*at(V{.212,-.835,1.854}*shoulderLock)*ry(.0147f*shoulderLock)*rz(.0771f*shoulderLock)*rx(.0273f*shoulderLock);
        if(j){
            // 靠门的一侧先扣进挡板，门叶完全让开后翻出。先完成侧移，随后抬起肩峰。
            float f=p.t*24.f;
            float hold=ease(322.f,355.3f,f)*(1.f-ease(453.f,486.f,f));
            float clear=ease(384.f,410.f,f);
            V extension=mix(V{-1.137,1.256,-1.131},V{1.931,1.417,2.114},clear);
            b[Cap1]=at(dir(p.body,extension*hold))*b[Cap1]
                *ry((.083f-.182f*clear)*hold)*rz(-.163f*(1.f-clear)*hold)*rx(-.021f*hold);
        }
        for(int k=0;k<5;k++){
            float g=p.grip[j];
            if(!j){
                float lag=.032f*k;
                if(k<4)g-=.067f*bell(p.t*24-841.1f,7.316f);
                // 迎拳时末两指先弯出弧度，避免四根长指在侧逆光下连成一块平板。
                if(k<4)g+=.119f*(ease(28.017,28.659,p.act)-ease(28.72,29.496,p.act-lag));
                if(k<4)g-=(.149f-.008f*k)*(ease(28.743f,29.561f,p.act-lag)-ease(29.693f,30.544f,p.act-lag));
                // 食指先伸，小指在撞击时才收紧。掌根的压缩行程结束后由六个实际接触面限位。
                if(k<4){
                    float open=ease(21.27f,23.61f,p.act)-ease(24.79f,25.16f,p.act-lag);
                    float straight=ease(729.3f,736.41f,p.t*24)*(1-ease(743.36f,751.47f,p.t*24));
                    g+=mix(.073f+.017f*k,.028f+.004f*k,straight)*open;
                }
                g+=.988f*(ease(17.84,21.14,p.act)-ease(17.84,21.14,p.act-lag*2));
                g+=.391f*(ease(24.832,25.284,p.act-lag)-ease(24.832,25.284,p.act));
                // 撞击的反冲先让外层指套短促弯曲。掌垫承重后，近节缓收，再由指尖完成闭锁。
                if(k<4&&p.t*24.f>743.f&&p.t*24.f<765.f){
                    float frame=p.t*24.f;
                    float end=763.23f+.249f*k;
                    float first=.249f-.029f*k;
                    float second=.431f-.021f*k;
                    float curl=first*ease(744.07f+.294f*k,748.36f+.391f*k,frame);
                    curl+=(second-first)*ease(746.91f+.377f*k,754.51f+.224f*k,frame);
                    curl+=(1.f-second)*ease(753.71f+.314f*k,end,frame);
                    g+=.391f*(curl-ease(24.832,25.284,p.act-lag));
                }
            }
            float grip=sat(g*(1.f+.036f*k));
            if(k==4){
                // 拇指在四指握紧之后才内收。两条轨迹分别对应握拳和竖掌，末节横扣在食指外侧。
                float hold=j?0:ease(23.11f,24.673f,p.act)*(1-ease(28.321f,29.524f,p.act));
                float sweep=ease(.31f,.71f,grip)*(1.f-hold);
                float fold=ease(.79f,.994f,g)*(1.f-hold);
                V origin=V{-.56f*s,1.968f+.21f*hold,1.122f}+V{-.637f*s,.607f,.02f}*sweep;
                // 按更新后的指套外廓校准拇指的闭锁角，留出约四毫米热胀余隙。
                float carry=j?0.f:ease(824.f,832.f,p.t*24)-ease(839.f,852.f,p.t*24);
                origin.y+=.157f*carry;
                M free=rz(0.26156f*hold+.317f*carry)*rx(-.48f+grip*.918f-.411f*hold-.427f*carry)*ry(-s*(.76f-.46f*carry));
                V flex[3]={{-1.36f*s,.612f,.427f},{-1.19f*s,-.361f,.571f},{-.29f*s,-1.12f,.431f}};
                V extend[3]={{-1.43f*s,.971f,.297f},{-1.17f*s,.497f,.433f},{-1.027f*s,.289f,.696f}};
                for(int n=0;n<3;n++){
                    free=free*ry(-s*(.196f+grip*(n?.657f:.098f)));
                    V line=norm(mix(extend[n],flex[n],fold));
                    M ang=blendRotation(free,aim(O,line,Z),sweep);
                    if(p.t*24.f>1033.f&&p.t*24.f<1301.f){
                        // 迎浪后虎口收紧。绕掌内侧向指腹合拢，指骨在原铰点旋转，不挪动拇指根。
                        float press=ease(1033.f,1051.f,p.t*24.f)*(1.f-ease(1277.f,1301.f,p.t*24.f));
                        V stroke=j?V{.440298,-.237497,.093614}:V{.535884,-.130907,.060394};
                        ang=rz(s*press*(stroke.x+stroke.z*n))*ry(s*press*stroke.y*(1.f-.221f*n))*ang;
                    }
                    if(!j&&p.t*24.f>821.f&&p.t*24.f<854.f){
                        // 拇指沿手掌内侧收回，末节稍晚绕到护轨背面，避免在炉心前方横向伸出。
                        float back=ease(821.17f,830.31f,p.t*24.f)*(1.f-ease(840.41f,853.63f,p.t*24.f));
                        ang=rz((.393f+.061f*n)*back)*ry(.154f*back)*rx(-.071f*back)*ang;
                    }
                    b[Digits+j*16+12+n]=p.hand[j]*at(origin)*ang;
                    origin+=dir(ang,Z)*(n?1.36f:1.51f);
                }
                continue;
            }
            float l=k==3?.921f:1.f;
            M m=p.hand[j]*at(V{0,1.703f-k*1.12f,3.632f-.139f*abs(k-1)+(k==3?.173f:0.f)})*rx(.033f*(k-1)*(1-grip));
            for(int n=0;n<3;n++){
                float a=.038f+grip*(n==0?1.133f:n==1?1.165f:.91f);
                if(!j){
                    // 掌面到各指端的距离不同，逐指计算触及左拳护轨时的屈曲量。
                    constexpr float wrap[]={0.52104f,0.39429f,0.19143f,0.27333f};
                    float squeeze=grip/(.391f*(1.f+.036f*k));
                    float grasp=.017f+squeeze*(n==0?wrap[k]:n==1?.993f:.978f);
                    a=mix(a,grasp,ease(.43f,.98f,p.contact));
                    // 两指先松开，另外两指借惯性下压，接近胸灯后四指再一同回收。
                    float frame=p.t*24.f;
                    float light=ease(820.71f,828.41f,frame)*(1.f-ease(831.71f,837.21f,frame));
                    float lift=ease(827.61f,833.61f,frame)*(1.f-ease(838.83f,846.73f,frame));
                    float part=ease(836.51f,841.87f,frame)*(1.f-ease(842.17f,849.61f,frame));
                    constexpr float lead[]={-.071f,-.043f,.024f,.019f};
                    constexpr float openMore[]={-.221f,-.143f,.253f,.294f};
                    constexpr float draw[]={.099f,.073f,.037f,.078f};
                    float fall=lead[k]*light+openMore[k]*lift+draw[k]*part;
                    if(!n)m=m*rx((.144f+.014f*k)*lift);
                    a-=fall*(n==0?.781f:n==1?.314f:.041f);
                    a+=(n==0?-.172f:n==1?.366f:.519f)*(lift+.589f*light);
                    // 掌根还没碰到拳面时，指尖已经顺着来拳的圆弧扣下。中节和指根分摊随后几帧的负荷。
                    float anticip=ease(733.731f+.131f*k,742.41f+.147f*k,frame);
                    anticip*=1.f-ease(743.917f+.191f*k,750.237f+.19f*k,frame);
                    constexpr float curl[] = {.271f,.237f,.284f,.356f};
                    a+=anticip*curl[k]*(n==2?1.f:n==1?.467f:.087f);
                    // 外侧两节先向食指侧收，随后贴着受力面回到各自的护轨。
                    float together=ease(729.31f,739.27f,frame)*(1.f-ease(745.717f,755.47f,frame));
                    if(!n)m=m*rx((-.063f-.044f*k)*together);
                    // 指端朝下的同时，指根先向上撑住。护甲分节在迎拳时仍能保持拱形。
                    float brace=ease(734.51f,742.17f,frame)*(1.f-ease(748.17f,758.261f,frame));
                    a+=brace*(n==0?-.093f:n==1?.061f:.136f);
                    const auto dPalm=palmStroke(frame);
                    a+=n==0?dPalm[6+k]:n==1?dPalm[10+k]:dPalm[14+(k>=2)];
                    if(!n)m=m*rx(dPalm[16+k]);
                    // 指根的扭簧回位快于中节。指腹滑出左拳护轨时，先放开末节，再让两侧末节分开。
                    float slip=ease(821.43f,827.73f,frame)*(1.f-ease(830.71f,835.83f,frame));
                    float drift=ease(827.31f,833.83f,frame)*(1.f-ease(836.37f,844.11f,frame));
                    float edge=k>=2?1.f:0.f;
                    float unhook=n==0?-.036f:n==1?.091f:mix(.064f,-.031f,edge);
                    float trail=n==0?mix(-.017f,.106f,edge):n==1?mix(-.071f,.073f,edge):mix(-.163f,-.448f,edge);
                    a+=slip*unhook+drift*trail;
                    // 在出画的前臂上保持掌弓。右手先半扣，提到面镜前方时由食指带动其余三指依次展平。
                    float braceRise=ease(684.73f,704.43f,frame);
                    float extend=ease(715.72f+0.2870f*k,726.71f+0.4330f*k,frame);
                    float round=braceRise*(1.f-extend);
                    constexpr float preFlex[3][4]={
                        {0.2100f,0.6300f,0.8140f,0.9210f},
                        {0.6240f,0.9120f,0.9840f,1.0560f},
                        {0.8130f,0.9300f,1.0140f,0.9520f}
                    };
                    a+=round*preFlex[n][k];
                    if(frame>820.f&&frame<846.f){
                        // 指节滑离拳面时仍有一小段滞后。外侧两指沿拳背释放，另外两指在下落前保留曲率。
                        constexpr float accent[15][16]={
                            {0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f},
                            {0.02292f,0.03439f,0.04630f,0.03981f,-0.06167f,-0.05384f,-0.04357f,-0.05612f,-0.07714f,-0.07859f,-0.07991f,-0.09008f,0.03164f,0.03606f,0.04169f,0.04370f},
                            {0.06468f,0.07949f,0.11454f,0.10843f,-0.15655f,-0.15434f,-0.12480f,-0.14362f,-0.19182f,-0.20522f,-0.20255f,-0.21937f,0.08781f,0.09772f,0.11065f,0.11726f},
                            {0.06938f,0.06547f,0.08463f,0.06440f,-0.13417f,-0.13053f,-0.09921f,-0.09655f,-0.14176f,-0.13751f,-0.11762f,-0.09709f,0.08312f,0.08136f,0.08552f,0.07901f},
                            {0.05630f,0.03921f,0.00980f,-0.03220f,-0.07379f,-0.06628f,-0.05224f,-0.03492f,-0.05189f,-0.03314f,0.00188f,0.05680f,0.05155f,0.04157f,0.03157f,0.02151f},
                            {0.04187f,0.02206f,-0.05112f,-0.11619f,-0.07884f,-0.07090f,-0.06440f,-0.04807f,-0.03293f,-0.01255f,0.03689f,0.10442f,0.05185f,0.04032f,0.02853f,0.01682f},
                            {-0.00460f,-0.01275f,-0.03657f,-0.06716f,-0.11558f,-0.11061f,-0.06337f,-0.05633f,-0.04996f,-0.03934f,0.02334f,0.05366f,0.06898f,0.05853f,0.04704f,0.03563f},
                            {-0.01202f,-0.01492f,-0.01861f,-0.03700f,-0.09282f,-0.08529f,-0.04165f,-0.03620f,-0.00974f,-0.00499f,0.03487f,0.04923f,0.06254f,0.05225f,0.04117f,0.03014f},
                            {-0.00787f,-0.01061f,-0.01038f,-0.02633f,-0.04982f,-0.04319f,-0.02339f,-0.02455f,0.03335f,0.03169f,0.04068f,0.04325f,0.03607f,0.02850f,0.02064f,0.01193f},
                            {-0.01523f,-0.01096f,-0.01820f,-0.02647f,-0.05174f,-0.04010f,-0.04411f,-0.05234f,0.04089f,0.04492f,0.02969f,0.01842f,0.02415f,0.01918f,0.01686f,0.01480f},
                            {-0.05494f,-0.05674f,-0.05087f,-0.05558f,-0.08086f,-0.07646f,-0.06522f,-0.07125f,0.02185f,0.02456f,0.02440f,0.01580f,0.00815f,0.00495f,0.00453f,0.00510f},
                            {-0.04209f,-0.04472f,-0.04131f,-0.04464f,-0.05040f,-0.04714f,-0.03349f,-0.03172f,0.01996f,0.02583f,0.03671f,0.04136f,-0.00335f,-0.00566f,-0.00565f,-0.00606f},
                            {-0.02226f,-0.02816f,-0.02101f,-0.02425f,-0.02378f,-0.02694f,-0.00959f,-0.00601f,0.00793f,0.00873f,0.02761f,0.03665f,-0.00305f,-0.00429f,-0.00508f,-0.00616f},
                            {0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f},
                            {0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f,0.00000f}
                        };
                        float position=(frame-820.f)*.5f;
                        int index=min(12,int(position));
                        float u=position-index;
                        // 两帧之间保留转速连续，首尾回到主运动曲线的原速度。
                        auto rate=[&](int slot){
                            float p0=accent[index][slot],p1=accent[index+1][slot];
                            float s0=index>0?.416f*(p1-accent[index-1][slot]):0.f;
                            float s1=index<12?.416f*(accent[index+2][slot]-p0):0.f;
                            return mix(p0,p1,u*u*(3.f-2.f*u))+u*(1-u)*((1-u)*s0-u*s1);
                        };
                        if(!n)m=m*rx(rate(12+k));
                        a+=rate(k+n*4);
                    }
                }
                m=m*ry(-s*a);
                if(!j&&p.t*24.f>732.893f&&p.t*24.f<758.96f){
                    // 指腹在拳面上方减速后才扣下。四个指根的外展量单独求解，避开两侧转轴。
                    constexpr float poised[]={-0.08400f,-0.10600f,-0.13200f,-0.15700f,-0.06300f,-0.11100f,-0.12600f,-0.19000f,-0.08100f,-0.09700f,-0.11500f,-0.08900f,0.18750f,0.17850f,0.16950f,0.16050f};
                    constexpr float settling[]={-0.05900f,-0.06800f,-0.04900f,-0.05100f,-0.07100f,-0.08600f,-0.07700f,-0.10100f,-0.08900f,-0.12100f,-0.11000f,-0.10400f,0.22000f,0.21200f,0.20400f,0.19600f};
                    float frame=p.t*24.f;
                    float press=ease(732.893f,743.711f,frame)*(1.f-ease(753.821f,758.96f,frame));
                    float turn=ease(745.051f,751.74f,frame);
                    auto angle=[&](int i){return press*mix(poised[i],settling[i],turn);};
                    m=m*ry(angle(4*n+k));
                    if(!n)m=m*rx(angle(12+k));
                }
                b[Digits+j*16+k*3+n]=m;
                m=m*at(Z*((n==0?1.49f:1.225f)*l));
            }
        }
        // 出闸时近机掠过下腹，远机打出交叉光柱。抱拳时留出头盔与天际线。
        float time=p.t,f=p.t*24;
        float a=time*.175f+j*pi;
        V loc=V{s*(56.f+sin(a)*12.f),37.f+9.f*cosf(a*.871f),p.step*11.6f-38.f+34.f*sinf(a*.8f)};
        V facing={-s*.43f+.067f*sinf(1.644f*time+s),-.141f+.048f*sinf(.942f*time+s),.82f};
        float bank=.129f+.086f*sinf(1.13f*time+s*2.7f);
        if(f<475.51f)loc={-853.f+s*240,450,-1044};
        else if(f<533.51f){
            float u=(f-476)/57,arc=4.f*u*(1.f-u);
            // 以四个时刻的尾鳍、前后轮和机鼻测量航线。近机微微抬头，远机作小角度滚转。
            loc=j?mix(V{58.73882,80.18629,71.99279},V{52.86727,79.65647,74.57157},u)+V{.16178,-.21131,-.13765}*arc
                 :mix(V{-30.66233,43.39371,54.27634},V{-20.29018,42.15429,69.76157},u)+V{-1.33496,.69601,.41563}*arc;
            V tilt=j?mix(V{-.81213,.03094,-.19669},V{-.73123,.04713,-.18215},u)
                    :mix(V{.43255,-.01729,.1459},V{.48841,-.12818,.07406},u);
            facing=dir(ry(tilt.x)*rx(tilt.y),Z);
            bank=s*tilt.z;
        }else if(f<654.51f){
            float u=(f-534)/38;
            float v=u/(1.f+max(0.f,u-1.f)*.793f);
            loc=j?mix(V{59.143,70.467,61.173},V{56.46,73.11,67.31},v)+V{1.976,-.411,-.31}*(4.f*v*(1-v))
                 :mix(V{-47.336,45.24,17},V{-40.32,48.66,24.1},v)+V{.411,-1.581,-1.014}*(4.f*v*(1-v));
            facing=j?V{.109f,.117f,.911f}:V{-.523f,-.011f,1};
            bank=j?-.067f-.073f*v:.063f+.143f*sinf(3.3f*v);
        }else if(f<846.51f){
            float u=(f-707)/140;
            loc=V{38.449f,67.116f,30.866f}+V{10.706f*u,-2.637f*u,9.443f*u};
            loc.y+=3.348f*sinf(3.64f*u)+7.327f*ease(801.f,842.f,f);
            facing=V{-.446,-.127,.91};
            if(!j)loc=V{-87,33,37};
            if(j&&f>=706.5f){
                // 从摄影机中两盏灯的间距、斜率和中心位置反求航线。半秒一个控制点，曲线跨段保持加速度连续。
                constexpr Q control[]={
                    {37.142411f,64.379379f,30.061643f,-0.036235f},
                    {38.504625f,64.507869f,31.857776f,0.027891f},
                    {39.728892f,64.752298f,33.575762f,0.089653f},
                    {40.525140f,65.286827f,34.999669f,0.160039f},
                    {39.734448f,66.393408f,34.954184f,0.221550f},
                    {38.559473f,67.732019f,34.461215f,0.276747f},
                    {38.964361f,68.758843f,35.411651f,0.333971f},
                    {40.681961f,68.919577f,37.097935f,0.381110f},
                    {42.485026f,68.716689f,38.589670f,0.421022f},
                    {43.489911f,68.924304f,39.544463f,0.457016f},
                    {44.047985f,69.946297f,40.719667f,0.485711f},
                    {44.590072f,71.229479f,41.938740f,0.496746f},
                    {46.404140f,70.646231f,42.669459f,0.493942f},
                    {48.865807f,69.744699f,43.735934f,0.489412f},
                    {51.244638f,69.499694f,45.283319f,0.486289f},
                    {57.155660f,64.197809f,45.842521f,0.461725f}
                };
                float t=(f-701.f)/12.f;
                int k=std::clamp(int(t),0,12);
                float a=t-k,b=1.f-a;
                Q flight=(control[k]*(b*b*b)+control[k+1]*(4.f-6.f*a*a+3.f*a*a*a)
                          +control[k+2]*(1.f+3.f*a+3.f*a*a-3.f*a*a*a)+control[k+3]*(a*a*a))/6.f;
                loc=v(flight);
                bank=flight.w;
            }
        }else{
            // 伴随机在两翼平飞。近机向外侧滚转，灯束从正面掠过镜头，留出摄影机绕行的通道。
            V base=V{0,0,p.step*11.6f};
            float s2=ease(1153,1269,f);
            float early=1.f-ease(932,1033,f);
            // 反投影机腹两个灯口的中点，飞行路径以机甲在海床上的推进量为参照。
            struct Fly{float frame;V near,far;};
            constexpr Fly path[]={
                {1033,{36.42,34.73,20.44},{-57.371,56.44,-71.14}},
                {1056,{38.31,35.41,10.597},{-51.16,54.61,-73.67}},
                {1071,{35.44,38.46,5.92},{-49.87,53.17,-77.33}},
                {1081,{32.26,39.23,4.31},{-48.376,53.15,-78.82}},
                {1096,{29.74,41.73,1.07},{-48.381,51.87,-81.44}},
                {1115,{30.12,44.91,-1.94},{-47.616,50.171,-85.55}},
                {1120,{30.417,45.86,-2.01},{-45.28,49.117,-86.76}},
                {1139,{36.171,49.61,-.93},{-34.717,45.79,-94.86}},
                {1155,{37.33,51.14,.06},{-22.39,46.19,-99.41}},
                {1161,{39.114,50.33,.197},{-17.96,45.66,-102.31}},
                {1187,{47.911,43.211,7.611},{-7.491,39.167,-108.14}}
            };
            int k=0,end=int(std::size(path))-1;
            while(k<end-1&&f>path[k+1].frame)k++;
            auto a=path[max(k-1,0)],b=path[k],c=path[k+1],d=path[min(k+2,end)];
            auto cruise=[&](V Fly::*q){
                float u=ramp(b.frame,c.frame,f),span=c.frame-b.frame;
                V l=(c.*q-a.*q)*(span/(c.frame-a.frame)),r=(d.*q-b.*q)*(span/(d.frame-b.frame));
                return mix(b.*q,c.*q,u*u*(3-2*u))+u*(1-u)*((1-u)*l-u*r);
            };
            V near=cruise(&Fly::near)+V{39.615f,8.127f,83.771f}*s2;
            V far=cruise(&Fly::far)-V{29.71f,-19.127f,-97.154f}*s2;
            // 绕到机后时两机分向外海，背影上方只留低云和风暴边缘的亮带。
            float part=max(0.f,(f-1157.f)/24.f);
            float bankOut=part-1.14f*(1.f-expf(-part/1.14f));
            near+=V{51.37f,11.24f,1.19f}*bankOut;
            far+=V{-43.74f,15.37f,1.7f}*bankOut;
            near+=V{12.613f,19.837f,-46.11f}*early;
            far+=V{-17.36f,4.717f,-12.18f}*early;
            loc=base+(j?near:far)+Y*(.269f*sinf(time*1.28f+s));
            facing=V{s*(-.173f+1.936f*ease(1154,1213,f)),-.069f+.057f*cosf(1.771f*time),1};
            bank=.038f+.073f*sinf(.95f*time)+.411f*bell(f-1172.f,24.f);
        }
        b[Ship0+j]=aim(loc,facing)*rz(s*bank);
        b[Rotor0+j]=b[Ship0+j]*at(Y*2.341f)*ry(31.411f*time);
        bool bay=!j&&f>475.5f&&f<654.5f;
        V shaft=bay?V{-.681,2.051,-11.437}:V{0,1.927,-11.221};
        b[Tail0+j]=b[Ship0+j]*at(shaft)*ry(pi*.5f)*rz(-time*(bay?154.19f:181.61f));
    }
    // 后肩滑座固定在胸架内部，另一端随球座移出。两段套筒只转向和套合，保留各自的刚性长度。
    V rootBearing=pt(b[Chest],V{5.219,4.813,1.687});
    V outerBearing=pt(b[Cap1],V{-1.271,.391,.754});
    V bearingUp=dir(p.body,Y);
    b[ShoulderSleeve]=aim(rootBearing,outerBearing-rootBearing,bearingUp);
    b[ShoulderRam]=aim(outerBearing,rootBearing-outerBearing,bearingUp);
    return b;
}
}
