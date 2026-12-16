#include "Scene.hpp"
#include "Flow.hpp"
namespace sea {
// 最后一镜在柱坐标里连续推轨，掠过左侧时贴近手臂，转到背后逐步让出整个海面。
struct Track{float frame,angle,radius,y,look,offset,fov,roll;};
static Track orbit(float f){
    constexpr Track path[]={
        {1033,-10.5695,102.2334,3.7708,22.3953,4.4979,58.8227,0.0136},
        {1056,-10.7313,89.6398,3.2248,24.0843,2.6781,61.0571,-0.0310},
        {1071,-12.1171,81.2487,2.9429,25.8388,0.2295,62.5777,-0.0310},
        {1081,-13.6966,75.3845,2.8652,26.5073,-1.0226,63.5120,-0.0160},
        {1096,-16.3118,68.5746,2.2952,28.4909,-3.5497,65.8510,0.0201},
        {1115,-17.5264,60.4993,1.7700,30.2094,-3.3638,68.8585,0.0372},
        {1120,-17.5645,58.4196,1.7700,30.6570,-3.0920,69.4455,0.0336},
        {1139,-18.0493,50.6955,1.9066,32.2172,-1.4489,70.7804,-0.0083},
        {1155,-19.4010,43.9474,2.1140,32.3375,-0.6642,71.6228,-0.0730},
        {1161,-20.0157,41.4306,2.2261,32.0728,0.1983,71.9372,-0.1013},
        {1168,-39.91,36.77,9.21,29.73,-.721,78.7,-.094},
        {1180,-97.4,33.7,18.47,24.29,-1.164,82.1,-.012},
        {1187,-131.37000,43.77000,17.16600,20.51700,6.96700,71.61800,-0.10100},
        {1194,-150.21693,54.88332,15.38780,20.10927,12.63003,62.87746,-0.12767},
        {1209,-157.94879,73.93199,15.11049,22.89357,8.69486,61.45476,-0.05101},
        {1220,-163.67017,87.29903,14.56647,23.80429,7.35197,60.04129,-0.01328},
        {1242,-175.13580,113.98675,14.90951,25.69884,4.06410,57.29397,0.00513},
        {1253,-179.27677,127.22238,15.19482,27.36587,1.94433,55.77385,0.00578},
        {1269,-182.54730,146.54247,14.49613,29.67271,0.02601,53.51268,-0.00040},
        {1292,-184.53741,174.87802,12.79441,31.86237,-0.18399,50.67280,0.00301},
        {1313,-185.89905,200.80217,12.50768,34.06996,-2.43190,47.88768,0.00892},
        {1344,-181.46000,242.37000,12.46000,36.71100,-1.75000,47.37000,-0.01100}
    };
    int k=0,last=int(std::size(path))-1;
    while(k<last-1&&f>path[k+1].frame)k++;
    auto a=path[max(0,k-1)],b=path[k],c=path[k+1],d=path[min(last,k+2)];
    float u=ramp(b.frame,c.frame,f),step=c.frame-b.frame;
    auto cubic=[&](float Track::*p){
        float m=step*(c.*p-a.*p)/(c.frame-a.frame);
        float n=step*(d.*p-b.*p)/(d.frame-b.frame);
        return mix(b.*p,c.*p,u*u*(3-2*u))+u*(1-u)*((1-u)*m-u*n);
    };
    return {f,cubic(&Track::angle),cubic(&Track::radius),cubic(&Track::y),cubic(&Track::look),cubic(&Track::offset),cubic(&Track::fov),cubic(&Track::roll)};
}
// 跟踪测量点求轴线方向。广角仰拍时直接线性插值目标坐标会在画面两侧产生弧形误差。
static V sight(V eye,V mark,float fov,float roll,V2 pixel){
    float width=tanf(fov*pi/360.f),x=(pixel.x-640.f)*width/640.f,y=(360.f-pixel.y)*width/640.f;
    V straight=norm(mark-eye);
    V axis=straight;
    for(int k=0;k<5;k++){
        V r=norm(cross(axis,Y)),u=cross(r,axis);
        axis=norm(straight*sqrtf(1.f+x*x+y*y)-r*(cosf(roll)*x-sinf(roll)*y)-u*(cosf(roll)*y+sinf(roll)*x));
    }
    return eye+axis*simd_distance(eye,mark);
}
Lens camera(const Pose& p,int shot){
    float t=p.t,f=t*24;
    int i=shot<0?take(t):std::clamp(shot,0,int(Count)-1);
    float u=progress(i,t),a=mix(u,ease(0,1,u),.31f);
    V c=pt(p.body),h=pt(p.head),base=V{0,0,p.step*11.6f};
    V core=pt(p.body,V{0,-.614,8.111}),cart=launch(t);
    M ship=vessel(t);
    V boat=pt(ship),cockpit=pt(ship,V{0,5.39,1.52});
    V sos=pt(ship,V{0,10.471,1.34});
    V xaxis=dir(ship,X);
    Lens l={};
    switch(i){
        case Distress:{
            V eye=V{-25.63,0,93.66}+mix(V{-11.24,9.77,3.62},V{-28.274,4.711,-5.913},a);
            V aim=mix(sos-X*.93f,cockpit+X*2.7f-Y*.66f,ease(.084,.9,u));
            float roll=-.064f+.131f*a+.072f*sinf(1.926f*t);
            l={eye,aim,mix(39.f,53.f,a),roll,.986f,simd_distance(eye,aim)-a*1.541f,.087f};break;
        }
        case Foundering:{
            V eye=V{-25.31,0,93.664}+mix(V{-29.41,6.893,-34.712},V{-17.928,5.758,-29.354},a);
            V target=mix(cockpit+V{-2.461,-.374,0},V{-18.267,7.48,117},ease(.071,.877,a));
            l={eye,target,mix(44.f,54.f,a),.033f+.168f*xaxis.y-.113f*u,1.086f,0,.118};break;
        }
        case Deckwash:{
            V eye=pt(ship,mix(V{1.05,3.49,-7.16},V{-1.08,3.04,-7.73},a));
            V target=mix(cockpit+X*1.48f,V{-20,9.31,114},ease(.03,.883,u));
            l={eye,target,mix(84.f,95.f,u),-.492f*xaxis.y-.147f*a,1.106f,mix(9.f,29.f,ease(.157,.642,u)),.077};break;
        }
        case Carrier:{
            // 从履带和船台栏杆开始，镜头贴着平台同向移动，随脚踝轴心缓慢上摇。
            float k=.431f*a+.569f*a*a;
            // 用踝轴、履带和塔吊基准的共同视差调整摄影轨。在上摇期间相机保持连续，身体和灯位仍在世界坐标系中运动。
            auto pull=[&](float a,float b,float c,float d){
                float h=1.f-u;
                return h*h*h*a+3*u*h*h*b+3*h*u*u*c+u*u*u*d;
            };
            V eye=cart+V{-35.136f-1.579f*u,-.516f+1.36f*u,-3.403f-2.874f*u};
            eye+=V{pull(-1.3543620f,-1.8485304f,-1.5224561f,-0.5185487f),pull(-1.3790775f,-1.2590553f,-0.8001284f,-1.0445643f),pull(-0.3600000f,-1.3000000f,-1.2700000f,0.7570000f)};
            float fov=66.72f-5.821f*k,roll=.037f-.031f*u;
            V axle=p.foot[0]+dir(ry(-.131f),-X*4.128f);
            float y=-6.2f+827.1f*powf(.563f*u+.437f*a,1.658f)+9.2f*bell(u-.68f,.29f);
            V2 pixel={482.5f+213.74f*u-18.63f*u*u,y};
            fov+=pull(-2.3396546f,-4.1600547f,-2.7114149f,4.9523506f);
            roll+=pull(-0.0073000f,0.0029000f,-0.0184100f,-0.0295000f);
            pixel.x+=pull(-0.1710000f,5.1710000f,6.8400000f,5.7600000f);
            pixel.y+=pull(15.2080142f,13.6231461f,6.8264587f,-8.4483357f);
            V aim=sight(eye,axle,fov,roll,pixel);
            l={eye,aim,fov,roll,1.04f,simd_distance(eye,p.foot[0])-3.041f,.051f};break;
        }
        case Shutter:{
            // 联合解算门缝两沿和吊顶灯，使用二次曲线保留机身起伏引起的细微视差。
            float v=ramp(355.f,394.f,f);
            float pulse=v*(1.f-v);
            V eye=c+mix(V{-31.5424,-14.1456,40.1229},V{-34.848,-14.5018,46.6066},v)+V{-.823,-.227,-.991}*pulse;
            V aim=c+mix(V{-.0879,3.8663,5},V{-1.0174,3.6067,5},v)+V{-3.242,3.764,0}*pulse;
            float angle=49.9241f-4.1932f*v-1.592f*pulse;
            float tilt=.0356f+.0093f*v;
            l={eye,aim,angle,tilt,1.158f,simd_distance(eye,h)-1.3f,.108};break;
        }
        case Conning:{
            // 从胸前检修盖滑向面镜，变焦幅度很小，主要依靠轨道位移产生视差。
            float v=ramp(395.f,475.f,f);
            float arc=4*v*(1-v);
            V eye=c+mix(V{-14.78211,.10363,18.93724},V{-11.58659,.68528,19.09343},v)+V{-.04665,.15515,.15431}*arc;
            V aim=c+mix(V{2.21329,8.24546,5},V{-1.05904,6.38749,5},v)+V{-.36753,-.07043,0}*arc;
            float angle=49.38268f-1.37686f*v-.24255f*arc;
            float roll=.03563f+.02792f*v+.0142f*arc;
            l={eye,aim,angle,roll,1.226f,simd_distance(eye,h)-4.97f,.0189};break;
        }
        case Threshold:{
            // 摄影机随船台向前约七米，同时沿升降臂抬升。近处直升机的横移和远闸视差单独求解。
            float v=ramp(476,533,f),arc=4.f*v*(1.f-v);
            V eye=c+V{-54.4442,-35.38748,53.22204}+V{-.15214,5.94672,.41564}*v+V{-.38936,1.45735,.08564}*arc;
            V aim=c+V{19.22054,-12.93718,4}+V{-13.21035,-.8685,0}*v+V{-1.90194,1.42163,0}*arc;
            l={eye,aim,72.64112f-.06031f*v+.83729f*arc,.02904f+.05858f*v-.00297f*arc,.931f,simd_distance(eye,c)-6.37f,.089};break;
        }
        case Harbour:{
            // 以胸腔热源为视轴参考，保留摄影机在近海中随涌浪抬升、再下沉的幅度。
            float v=ramp(534.f,572.f,f),bow=4*v*(1-v);
            V eye=c+V{-97.35336,-55.04277,148.24936}+V{2.64237,2.22176,-.14672}*v+V{-.81872,-.49276,-.86892}*bow;
            float fov=58.34175f-.55298f*v-.01878f*bow,roll=.02433f+.02117f*v-.00322f*bow;
            constexpr V latch[]={
                {0.000f,741.920f,108.970f},{3.319f,730.763f,109.468f},{5.809f,725.962f,116.111f},{9.128f,720.457f,126.833f},
                {11.617f,713.888f,130.774f},{14.936f,704.024f,129.922f},{18.255f,698.505f,124.929f},{20.745f,697.840f,121.844f},
                {24.064f,702.376f,119.224f},{27.383f,703.894f,118.220f},{29.872f,700.225f,122.649f},{33.191f,697.917f,122.643f},
                {35.681f,697.095f,118.226f},{39.000f,696.320f,118.770f}
            };
            float slide=f-534.f;
            int k=0,last=int(std::size(latch))-1;
            while(k<last-1&&slide>latch[k+1].x)k++;
            V x=latch[max(0,k-1)],y=latch[k],z=latch[k+1],w=latch[min(last,k+2)];
            float r=ramp(y.x,z.x,slide);
            V track=mix(y,z,r*r*(3-2*r))+r*(1-r)*(z.x-y.x)*((1-r)*(z-x)/(z.x-x.x)-r*(w-y)/(w.x-y.x));
            V aim=sight(eye,pt(p.body,V{0,-.614,8.429}),fov,roll,V2{track.y,track.z+1.517f});
            l={eye,aim,fov,roll,1.254f,simd_distance(eye,c)-13.016f,.193};break;
        }
        case Slip:{
            // 波头吞没视轴。视点穿过水面后继续前冲，以蓝色导引灯维持方向。
            float sub=ease(594.011f,612.791f,f);
            float step=ramp(573.f,592.f,f),arc=4.f*step*(1.f-step);
            V eye=cart+V{-39.74366,-10.417,49.74949}+V{.50758,2.303,-2.25454}*step+V{-.699,-.096,-.461}*arc;
            float lift=3.987f-1.174f*ease(573.f,583.61f,f)-1.11f*ease(585.f,593.f,f)-6.011f*ease(591.f,601.f,f);
            // 近浪把支架抬起，视线最后从两道浪脊之间穿过，随后被拍入水下。
            float floatUp=ease(579.3f,586.061f,f)*(1.f-ease(592.3f,596.341f,f));
            lift+=.893f*floatUp+.817f*bell(f-592.97f,2.691f);
            float up=lift-eye.y;
            eye.y=lift;
            V aim=cart+V{3.13009,5.04697,8}+V{-3.24759,-1.23252,0}*step+V{-.061,-.737,0}*arc+Y*(.094f*up);
            float roll=-.13871f-.05073f*step+.02631f*arc+.149f*sub;
            // 水面前冲时焦点先留在护胫，水帘接近镜片时转到浪腰。光圈收缩后才轮到近处的细泡。
            float surface=ease(578.31f,586.41f,f);
            float bubble=ease(591.83f,598.19f,f);
            float focus=43.93f-17.63f*surface-17.11f*bubble;
            float blink=ease(586.71f,590.11f,f)*(1.f-ease(593.91f,596.491f,f));
            float pupil=(.0571f-.0161f*surface-.0167f*bubble)*(1.f-.821f*blink);
            focus=mix(focus,4.811f,blink);
            l={eye,aim,59.05464f+.78934f*step-.31f*arc,roll,1.196f,focus,pupil};break;
        }
        case Dive:{
            // 沿托架外侧下潜，灯的仰角随相机沉速增加。用解析方位避免跨越正下方时翻转视轴。
            V eye=cart+mix(V{-24.61,0,36.23},V{-25.31,0,39.631},a);
            eye.y=-4.841f-24.69f*(.211f*a+.789f*u);
            V marker=cart+V{-12.214,-.721,30.09};
            // 通过水下车灯的光心定出横摇和俯仰轨迹。灯心尚在画外时，模糊光晕先进入画幅。
            constexpr V track[]={
                {612,1328,938},{615,1259,833},{618,1231,811},{622,1203,758},{626,1186,731},
                {628,1181,706},{631,1184,643},{635,1193,564},{638,1202,488},{643,1227,399},
                {646,1247,357},{650,1276,297},{655,1294,237}
            };
            int k=0,last=int(std::size(track))-1;
            while(k<last-1&&track[k+1].x<f)k++;
            V k0=track[max(0,k-1)],k1=track[k],k2=track[k+1],k3=track[min(last,k+2)];
            float s=ramp(k1.x,k2.x,f);
            V line=mix(k1,k2,s*s*(3-2*s))+s*(1-s)*(k2.x-k1.x)*((1-s)*(k2-k0)/(k2.x-k0.x)-s*(k3-k1)/(k3.x-k1.x));
            float x=line.y/640.f-1.f;
            float y=(360.f-line.z)/640.f;
            float roll=.027f-.147f*a;
            float fx=tanf(76.38f*pi/360);
            float dx=(x*cosf(roll)-y*sinf(roll))*fx;
            float dy=(x*sinf(roll)+y*cosf(roll))*fx;
            V axis=norm(marker-eye);
            float sy=axis.y*sqrtf(1.f+dx*dx+dy*dy)/sqrtf(1.f+dy*dy);
            float pitch=asinf(std::clamp(sy,-.981f,.981f))-atanf(dy);
            float az=atan2f(axis.x,axis.z)+atan2f(dx,cosf(pitch)-dy*sinf(pitch));
            V aim=eye+V{sinf(az)*cosf(pitch),sinf(pitch),cosf(az)*cosf(pitch)}*14.f;
            l={eye,aim,76.38,roll,1.071f,3.671f+8.317f*ease(618.f,633.f,f),.023};break;
        }
        case Charge:{
            // 蓝色水下灯切至橘红反应堆。先看旋转的里圈，再退开为抬手让位。
            V eye=c+mix(V{5.49,-1.76,14.626},V{-7.76,2.01,27.1},a);
            l={eye,core+mix(V{1.326,-.711,0},V{-1.771,2.44,0},a),mix(42.f,54.f,a),-.123f+.162f*a,1.047f,simd_distance(eye,core)-.181f,.057f};break;
        }
        case Salute:{
            float punch=ease(717,744,f),rest=ease(749,806,f),depart=ease(806,847,f);
            // 样片中的相机位于机体右前方，肩膀和近臂占左下角。接触后只作机械回震。
            V pivot=c-Y*(.74f*p.catching);
            V eye=pivot+mix(V{-25.161,-6.98,34.018},V{-20.668,-5.614,30.201},punch)+V{.844f,.419f,1.032f}*rest+V{2.139f,-4.387f,4.468f}*depart;
            V aim=pivot+mix(V{-4.367,2.704,6},V{-3.996,1.571,6},punch)+V{.471f,-.11f,0}*rest+V{1.126f,.146f,0}*depart;
            // 横摇先接住掌缘，撞击时越过肘轴。回震结束后保持低机位，让前臂与肩甲分出前后层次。
            float reach=bell(f-738.94f,7.76f);
            float catchUp=bell(f-747.66f,7.814f);
            float finish=ease(808.19f,821.36f,f)*(1.f-ease(824.06f,834.56f,f));
            float clear=ease(823.91f,839.27f,f);
            eye+=V{-.164,.691,.716}*reach+V{1.333,.632,-.589}*catchUp;
            aim+=V{-.351,-.137,0}*reach+V{-.361,-.067,0}*catchUp;
            // 卸力时跟着肩胛下沉，让炉光先从两腕下面透出，随后拉开看清拳峰分离。
            eye+=V{.52,-1.54,.714}*finish+V{-.896,.331,1.616}*clear;
            aim+=V{-.231,.271,0}*finish+V{.21,-.045,0}*clear;
            float bank=.0017f*reach+.0191f*catchUp-.0134f*finish-.0142f*clear;
            float width=-1.173f*reach+1.467f*catchUp+.531f*finish+1.417f*clear;
            V grip=pt(p.hand[0],Z*3.144f);
            float focus=mix(simd_distance(eye,h)-2.91f,simd_distance(eye,grip)+3.314f,ease(726,744,f)-ease(808,839,f));
            l={eye,aim,54.339f+15.268f*punch+1.143f*rest-10.33f*depart+width,-.017f+.072f*punch-.048f*depart+bank,1.161f,focus,.0493};break;
        }
        case Stride:{
            // 保持膝甲的银边在左侧三分线附近，随抬腿先压低镜位，再向右推过翻起的水墙。
            V leg=mix(p.knee[1],pt(p.thigh[1]),.247f);leg.y=0;
            V eye=leg+mix(V{2.614,6.317,32.712},V{-4.169,6.11,30.46},a);
            eye.y+=.337f*sinf(1.671f*t);
            float roll=-.207f+.054f*a;
            float aperture=mix(35.173f,29.141f,a)-1.697f*bell(f-896.43f,20.361f);
            V rail=pt(p.thigh[1],V{-3.54,-8.411,3.317});
            float x=331.61f-36.17f*bell(f-863.7f,18.73f)+19.13f*a;
            float y=123.11f+127.73f*ease(855.17f,888.91f,f)+26.61f*ease(904.73f,951.71f,f)+41.07f*bell(f-870.61f,9.46f);
            V target=sight(eye,rail,aperture,roll,V2{x,y});
            // 裂浪靠近镜头时将景深落点从被雨水扫亮的铠甲移到浪峰，后景仅保留刚好可辨的轮廓。
            float distance=20.617f-3.171f*ease(883.f,902.f,f)+1.337f*ease(933.f,953.f,f);
            l={eye,target,aperture,roll,1.281f,distance,.0217};break;
        }
        case Lift:{
            // 贴近右肩横移，镜头的抬头与机体俯仰分开，保留抬腿承重带来的高度变化。
            float swing=sin(pi*u);
            V eye=c+V{-16.001f-11.96f*swing,-5.116f-1.411f*swing-3.911f*a,21.796f+1.87f*a-8.689f*swing*swing};
            float roll=.016f+.137f*swing+.048f*u;
            float fov=50.33f-6.173f*swing+.314f*u-2.331f*bell(f-973.13f,11.061f);
            V2 mark={721.131f+147.413f*ease(957.f,987.43f,f)-21.71f*ease(995.f,1032.f,f),418.61f+43.611f*bell(f-981.17f,14.817f)-66.713f*ease(996.f,1032.f,f)+24.636f*bell(f-994.f,12.614f)};
            V chest=pt(p.body,V{-2.1052,5.7472,6.684});
            V target=sight(eye,chest,fov,roll,mark);
            l={eye,target,fov,roll,1.153f,simd_distance(eye,h)-1.63f,.084f};break;
        }
        default:{
            auto tr=orbit(f);
            float angle=tr.angle*pi/180.f;
            // 长浪抬升前，摄影艇已随水下的前缘平稳起伏，避免贴着小波峰跳动。
            tr.y+=.63f*bell(f-1046.f,48.6f)+3.412f*bell(f-1161.9f,14.79f);
            // 绕过肘部后缓慢升起，露出被闸口逆光照亮的远浪。保持推进中的躯干在取景中心。
            tr.y+=3.917f*ease(1186.f,1236.f,f)+3.614f*ease(1247.f,1306.f,f);
            // 机背露出以后，镜位和取景点一起缓慢上升，保持水平线稳定。给最后一组低云回光留出高度。
            float away=ease(1244.71f,1307.317f,f);
            float pass=ease(1196.f,1225.7f,f)*(1.f-ease(1231.7f,1264.17f,f));
            tr.y+=2.901f*away;
            tr.look+=2.731f*away-.416f*pass;
            tr.offset-=.891f*away+1.031f*pass;
            // 贴近背甲时，水上摄影机先向右绕过肘甲，在背灯之间短暂稳住，随后把视野交还给远海。
            float focus=ease(1181.67f,1206.84f,f)*(1.f-ease(1210.31f,1241.71f,f));
            tr.look+=1.673f*focus;
            tr.fov+=4.617f*focus;
            tr.offset+=1.171f*focus;
            tr.roll-=.041f*focus;
            angle+=.0931f*focus;
            V eye=base+V{sinf(angle)*tr.radius,tr.y,cosf(angle)*tr.radius};
            V aim=base+V{cosf(angle)*tr.offset,tr.look,-sinf(angle)*tr.offset};
            l={eye,aim,tr.fov,tr.roll,1.204f,simd_distance(eye,aim)-4.317f,.071f+.077f*ease(1094.f,1156.f,f)};break;
        }
    }
    float dt=t-impact;
    float jolt=ease(0.f,.041f,dt)*expf(-4.61f*max(dt,0.f));
    float j=.000691f+.007196f*jolt+.00367f*p.load+.00587f*bell(f-587,9.44f)+.00311f*bell(f-188,8.04f);
    float length=simd_distance(l.eye,l.target);
    l.target+=length*j*(X*(sinf(6.47f*t)+.53f*sinf(24.2f*t))+Y*(cosf(8.67f*t)+.58f*sinf(21.f*t)));
    l.roll+=j*1.41f*sinf(t*8.39f)+.0027f*sinf(t*2.71f);
    if(i==Salute){
        // 依据面镜、指尖、导轨和炉轴的相对位置微调摄影机。肘部回弹期间以机体为支点，近侧掌缘保留视差。
        struct Drift{float frame;float p[7];};
        static constexpr Drift rail[]={
            {707,{0.00067f,0.07017f,0.35669f,0.19806f,-0.16443f,1.38122f,-0.00350f}},
            {729,{-1.16611f,0.04880f,0.31350f,0.29437f,0.04676f,0.76613f,0.00473f}},
            {738,{-0.52247f,-0.41851f,-0.38261f,0.13052f,0.21483f,-0.82162f,0.01166f}},
            {749,{-0.50506f,0.15002f,-0.22637f,-0.13817f,0.16518f,-1.80508f,0.01734f}},
            {767,{-0.00652f,0.00817f,-0.13882f,0.19778f,0.22664f,-1.90506f,0.02609f}},
            {807,{0.02006f,-0.55077f,0.18187f,0.06036f,-0.00202f,-2.02471f,0.02283f}},
            {821,{-0.82509f,-0.24859f,0.50258f,0.06059f,-0.05235f,-2.04934f,0.02513f}},
            {831,{-0.89993f,-0.20326f,0.04532f,0.14018f,0.02530f,-1.18064f,0.01248f}},
            {846,{0.15416f,-0.06995f,-0.11132f,0.30681f,-0.10552f,-0.41914f,0.00330f}}
        };
        int lo=0;
        while(lo<int(std::size(rail))-2&&f>rail[lo+1].frame)++lo;
        const auto& a=rail[lo];
        const auto& b=rail[lo+1];
        float w=ease(a.frame,b.frame,f);
        auto track=[&](int k){return mix(a.p[k],b.p[k],w);};
        V z=norm(l.target-l.eye),x=norm(cross(z,Y)),y=cross(x,z);
        V r=x*cosf(l.roll)+y*sinf(l.roll),u=y*cosf(l.roll)-x*sinf(l.roll);
        V seek=norm(z+(r*(track(3)-track(0))+u*(track(4)-track(1)))/28.f);
        V grip=pt(p.hand[0],Z*3.144f);
        auto focusAt=[&](V eye){
            float settle=ease(726,744,f)-ease(808,839,f);
            return mix(simd_distance(eye,h)-2.91f,simd_distance(eye,grip)+3.314f,settle);
        };
        l.eye+=r*track(0)+u*track(1)+z*track(2);
        l.target=l.eye+seek*length;
        l.roll+=track(6);
        l.hfov+=track(5);
        l.focus=focusAt(l.eye);
    }
    if(i==Lift){
        // 仰拍时以面镜、肩灯、胸灯和炉轴共同定位。低角度跟随机甲迈步，焦平面落在面镜前框。
        struct Drift{float frame;float p[7];};
        static constexpr Drift rail[]={
            {957,{1.318249f,-0.303032f,-0.108507f,-0.279525f,0.049003f,-0.297998f,-0.062570f}},
            {969,{0.287757f,0.474058f,-0.413267f,0.165674f,0.484288f,0.100823f,-0.067000f}},
            {982,{-0.852990f,0.792372f,-0.782212f,0.027325f,0.387801f,0.462262f,-0.067000f}},
            {991,{-0.567434f,0.550583f,-0.844825f,-0.196735f,-0.164865f,1.001743f,-0.067000f}},
            {1003,{0.398449f,-0.602953f,-1.117745f,0.086263f,0.175448f,2.287246f,-0.067000f}},
            {1019,{2.038893f,-0.903988f,-0.501916f,0.244186f,0.558868f,2.096463f,-0.067000f}},
            {1032,{2.490000f,-0.344737f,0.283849f,-0.022262f,0.644628f,0.695989f,-0.048356f}}
        };
        int lo=0;
        while(lo<int(std::size(rail))-2&&f>rail[lo+1].frame)++lo;
        const auto& a=rail[lo];
        const auto& b=rail[lo+1];
        float w=ease(a.frame,b.frame,f);
        auto track=[&](int k){return mix(a.p[k],b.p[k],w);};
        V z=norm(l.target-l.eye),x=norm(cross(z,Y)),y=cross(x,z);
        V r=x*cosf(l.roll)+y*sinf(l.roll),u=y*cosf(l.roll)-x*sinf(l.roll);
        V seek=norm(z+(r*(track(3)-track(0))+u*(track(4)-track(1)))/28.f);
        l.eye+=r*track(0)+u*track(1)+z*track(2);
        l.target=l.eye+seek*length;
        l.roll+=track(6);
        l.hfov+=track(5);
        // 适度收光圈并把实焦面放在颧甲前缘。横移到肩前时仍能看清迎风侧的冲压槽。
        l.focus=simd_distance(l.eye,h)-3.271f;
        l.aperture=.027f+.008f*(1.f-ease(972.f,987.f,f));
    }
    if(i==Foundering||i==Distress||i>=Stride)l.eye.y=max(l.eye.y,swell(l.eye.x,l.eye.z,t).y+1.67f);
    return l;
}
void stageLights(Uniforms& g,const Pose& p,int i);
Uniforms scene(const Pose& p,float aspect,int shot){
    float t=p.t,l=flash(t);Lens c=camera(p,shot);
    int i=shot<0?take(t):std::clamp(shot,0,int(Count)-1);
    V f=norm(c.target-c.eye),r=norm(cross(f,Y)),u=cross(r,f);
    float x=tanf(c.hfov*pi/360),y=x/aspect;
    Uniforms g={};
    g.eye=q(c.eye,t);g.fwd=q(f,.16);
    g.right=q(r*cosf(c.roll)+u*sinf(c.roll),x);
    g.up=q(u*cosf(c.roll)-r*sinf(c.roll),y);
    if(i==Lift){
        // 低云挡住远端主闪，先看到透过肩窝的近支，再看到远端的回光。
        float frame=t*24.f;
        float near=1.784f*bell(frame-981.511f,.906f)+1.076f*bell(frame-983.761f,.826f);
        float echo=1.237f*bell(frame-986.647f,.816f);
        // 云隙遮断照明的两个间歇中，额灯先于天光恢复暖色。
        near*=1.f-.684f*bell(frame-985.107f,.467f);
        echo*=ease(985.157f,985.936f,frame)*(1.f-ease(987.336f,987.921f,frame));
        l=.0051f*l+near+echo;
    }
    if(i==Round){
        // 迎面时先亮山脊上方的云，再由伴随机右侧折回。绕过右臂后，回光沿着海面跑远。
        // 电光相邻的帧按一次主放电和较慢的余辉编排，避免把样片的重复帧或混合帧做成二次闪烁。
        float frame=t*24.f;
        auto hit=[frame](float peak,float width){return bell(frame-peak,width);};
        // 第二击穿过低云前有清楚的一帧暗隙，回闪上升比余辉的衰减更快。
        float ridge=1.313f*hit(1047.671f,frame<1047.671f?2.467f:1.477f);
        ridge+=.282f*hit(1049.071f,.467f)+.149f*hit(1045.77f,.877f)-.236f*hit(1047.049f,.542f);
        ridge+=1.41f*hit(1052.177f,frame<1052.177f?.637f:.817f)+.374f*hit(1054.047f,.591f);
        float blade=.693f*hit(1079.967f,1.974f)+.107f*hit(1088.71f,7.31f);
        blade+=.329f*hit(1082.079f,.777f)-.064f*hit(1081.036f,.461f);
        float reach=1.048f*hit(1096.947f,1.557f)+.223f*hit(1094.23f,4.197f);
        reach+=.183f*hit(1091.627f,1.714f)+.144f*hit(1095.043f,.671f)+.064f*hit(1097.14f,.714f);
        float fork=.093f*hit(1107.131f,6.773f)+.067f*hit(1108.043f,2.718f);
        fork+=.534f*hit(1118.119f,frame<1118.119f?.507f:.681f)+.189f*hit(1120.083f,1.012f)+.037f*hit(1122.283f,.717f);
        float pier=.013f*hit(1163.71f,6.191f)+.069f*hit(1128.061f,6.347f)+.56f*hit(1187.917f,2.639f);
        float wind=.591f*hit(1240.482f,.852f)+.694f*hit(1242.824f,.887f);
        wind+=1.214f*hit(1264.213f,1.349f)+.297f*hit(1266.931f,.793f);
        float run=1.541f*hit(1300.497f,1.991f)-.073f*hit(1300.011f,.581f)+.08f*hit(1301.054f,.617f)+.25f*hit(1307.831f,.783f);
        run*=ease(1296.881f,1297.893f,frame)*(1.f-ease(1302.41f,1304.46f,frame)+ease(1305.71f,1306.67f,frame));
        run+=.083f*hit(1298.061f,.58f)+.623f*hit(1321.109f,1.041f)+.117f*hit(1322.991f,.584f);
        // 暗隙之间的短闪。雷声基准时刻保持，按两个回闪各自的上升沿调节能量。
        ridge+=.181f*hit(1048.314f,.716f)+.097f*hit(1051.984f,.594f)+.117f*hit(1046.09f,.641f)-.081f*hit(1047.013f,.617f);
        blade+=.017f*hit(1071.17f,2.73f);
        run+=.097f*hit(1301.036f,.614f);
        run=max(0.f,run);
        l=.014f*l+ridge+blade+reach+fork+pier+wind+run;
    }
    g.sun=q(norm(V{-0.58f,.49f,-.78f}),l);
    g.key=q(norm(V{.93f,.73f,.26f}),1);
    g.sky={.25,.49,.7,0};
    g.grade={c.exposure*.482f,.024f+.976f*ease(-.08f,.636f,t)*(1.f-ease(55.036f,55.96f,t)),0,0};
    g.cue={float(i),progress(i,t),reference(i,t),float(environment(sector(i)))};
    g.cart=q(launch(t),gate(t));
    // 收到冷凝水的装甲已经潮湿，厂房内的摄影机与机体之间没有雨幕。
    g.weather={i==Conning?0.f:rainCover(t),p.moving,float(impact),0};
    g.anchor=q(pt(p.body),95);
    g.core=q(pt(p.body,V{0,-.614,8.429}),1);
    g.mask=q(pt(p.head,V{0,1.572,3.223}),1);
    float wave=sin(pi*p.step);
    g.legA=q(mix(p.knee[0],pt(p.thigh[0]),.247f),.087f+p.moving*std::max(0.f,wave));
    g.legB=q(mix(p.knee[1],pt(p.thigh[1]),.247f),.087f+p.moving*std::max(0.f,-wave));
    g.handA=q(p.wrist[0],0);g.handB=q(p.wrist[1],0);
    M boat=vessel(t);
    g.craft=q(pt(boat),0);
    g.alarm=q(pt(boat,V{0,10.471,1.34}),alarmAt(t));
    g.cabin=q(pt(boat,V{0,5.49,1.593}),cabinAt(t));
    if(i<Carrier)g.anchor=q(pt(boat),57);
    g.search=q(norm(dir(p.head,V{0,.353,1})),1);
    if(i==Salute){
        // 俯身抱拳时眉灯向上收，松手后回扫到雨幕。水面、雾、雨粒与实体共用发射方向。
        float carry=ease(719.f,762.f,t*24.f);
        float exit=ease(810.f,841.f,t*24.f);
        g.search=q(norm(dir(p.head,V{-.427f-.141f*carry-.119f*exit,.487f+.094f*carry+.107f*exit,1.f})),1.14f);
    }
    float under=i==Slip?ease(593.03,595.377,t*24):i==Dive?1:0;
    int which=bankFor(i);
    g.weather.w=which;
    g.flow=banks[which].origin;
    g.storm={stormLine(0,t),stormPeak(t),under,volumetric(which,t)};
    g.focus={c.focus>0?c.focus:simd_length(c.target-c.eye),c.aperture,0,0};
    stageLights(g,p,i);
    return g;
}
}
