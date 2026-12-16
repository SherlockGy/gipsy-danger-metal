#include "Model.hpp"
namespace sea {
// 以参考图中的折角眉线、双侧颞部转轴和内凹下颌为基准，沿弧面分层建模。
void Model::head(){
    bone=Head;
    ball(at(V{0,.05,-.32}),V{2.62,2.76,2.93},Dark,52);
    auto surface=[](float a,float h,float offset){
        float v=sat((h-.74f)/2.31f);
        float taper=sqrtf(max(.00001f,1-v*v));
        float x=(2.81f+.328f*ease(0,2.34f,-h))*taper;
        float z=mix(3.52f,2.91f,ease(-2.4f,1.4f,h))*taper;
        float f=powf(max(0.f,cosf(a)),2);
        return V{(x+offset)*sinf(a),h+(1-f)*.367f*(1-v),(.18f-.48f*v)+(z+offset)*cosf(a)+.273f*f*f+.155f*f*f*ease(.72f,2.44f,-h)};
    };
    for(float side:{-1.f,1.f}){
        M m=axes(X*side,Y,Z);
        // 眉骨与下框由折线挤出，折角留出焊接圆角。海上镜头中的金色面镜中间收窄。
        auto top=[](float a){return .123f+.351f*ramp(.122f,.287f,a)+.129f*a-.163f*ramp(1.196f,1.339f,a);};
        auto low=[&](float a){
            float h=-.463f-.528f*ramp(.041f,.334f,a)+.349f*ramp(.334f,.439f,a)+.326f*ramp(.439f,1.239f,a)+.269f*ramp(1.141f,1.315f,a);
            // 从低机位看到的前窗下缘有一道较深的折角，嵌在下颌斜甲后面。
            if(elevated){
                h-=.183f+.062f*ease(.019f,.334f,a)*(1.f-ease(.346f,.933f,a));
                h+=.121f*ramp(.041f,.334f,a)-.211f*ramp(.334f,.463f,a);
                if(side>0)h+=.241f*ease(.011f,.296f,a);
                else h+=.063f*ease(.41f,.913f,a)+.279f*ease(.927f,1.241f,a)-.069f*ease(.01f,.277f,a)*(1.f-ease(.341f,.51f,a));
            }
            if(palmDetail){
                // 降低下缘折角的落差，近侧下颌的铸钢面压住黄铜底框。
                h-=.173f+.064f*ease(.014f,.343f,a)*(1.f-ease(.361f,.697f,a));
                h+=.136f*ramp(.041f,.334f,a)-.179f*ramp(.334f,.468f,a);
            }
            return h;
        };
        auto chin=[](float a){return -2.47f+.178f*ease(.1f,.72f,a)+.42f*ease(.44f,1.57f,a);};
        auto band=[&](float start,float end,auto bottom,auto above,float off,int mat,float thick,int nx=91,int ny=5){
            skin(m,nx,ny,[&](float u,float v,float w){
                float a=mix(start,end,u);
                return surface(a,mix(bottom(a),above(a),v),off+w);
            },mat,thick);
        };
        auto flat=[](float v){return [=](float){return v;};};
        band(0,pi,flat(.63f),flat(3.049f),.012,Blue, .14,72,36);
        band(0,1.36,[&](float a){return low(a)-.19f;},[&](float a){return top(a)+.14f;},.065,Black,.22);
        band(0,1.29,low,top,.119,Glass,.04);
        // 三角耳窗外沿的铸造夹框，迎风面比后缘厚。上片嵌进眉梁下方。
        // 三角侧窗的前后柱都斜置。底缘嵌进颧甲，眉梁下则压上一圈双段胶条。
        auto truss=[&](float a0,float a1,float pad,float depth,int mat,float thick){
            skin(m,5,19,[&](float u,float v,float d){
                float a=mix(a0,a1,v)+pad*(u-.5f);
                if(elevated)a+=.027f*(1.f-v);
                return surface(a,mix(low(a)-.066f,top(a)-.027f,v),depth+d);
            },mat,thick);
        };
        truss(.998f,.873f,.057f,.244f,Black,.134f);
        truss(.963f,.838f,.008f,.252f,Slate,.041f);
        truss(1.023f,.898f,.007f,.267f,Dark,.041f);
        // 外耳框沿玻璃折返，三段压条和薄铜圈在面镜外沿留出两道细高光。
        auto frame=[&](float u,float v,float d){
            float a=1.244f+.084f*(1.f-v)+.034f*ease(.14f,.54f,v)-.025f*ease(.61f,1.f,v)-.082f*u;
            float h=mix(low(a)-.121f,top(a)+.121f,v);
            return surface(a,h,.264f+d);
        };
        skin(m,8,22,frame,Blue,.164,-1);
        skin(m,5,18,[&](float u,float v,float d){return frame(.57f+.412f*u,v,.031f+d);},Black,.103,-1);
        skin(m,2,18,[&](float u,float v,float d){return frame(.671f+.049f*u,v,.039f+d);},Oxide,.047,-1);
        auto sill=[&](float u,float v,float d){
            float a=1.001f+.271f*u;
            return surface(a,low(a)-.073f+v*(.123f+.387f*u),.252f+d);
        };
        skin(m,17,7,sill,Black,.139);
        skin(m,19,3,[&](float u,float v,float d){return sill(u,.49f+.239f*v,.011f+d);},Slate,.031);
        skin(m,19,3,[&](float u,float v,float d){return sill(u,.91f+.084f*v,.012f+d);},Brass,.039);
        band(1.273,1.351,[&](float a){return low(a)-.109f;},[&](float a){return top(a)+.076f;},.229,Slate,.128,7);
        band(.894,1.24,[&](float a){return top(a)-.156f;},[&](float a){return top(a)-.091f;},.249,Black,.104,28);
        band(.913,1.247,[&](float a){return top(a)-.167f;},[&](float a){return top(a)-.146f;},.257,Brass,.044,31);
        band(1.28,pi,chin,flat(1.15f),.04,Blue,.15);
        band(0,1.45,chin,[&](float a){return low(a)-.075f;},.204,Blue,.275);
        band(0,1.36,[&](float a){return low(a)-.135f;},[&](float a){return low(a)-.01f;},.26,Black,.145);
        band(0,1.36,[&](float a){return low(a)-.152f;},[&](float a){return low(a)-.119f;},.274,Steel,.064);
        band(0,1.36,[&](float a){return low(a)-.186f;},[&](float a){return low(a)-.152f;},.255,Slate,.052);
        band(0,1.29,[&](float a){return low(a)-.01f;},[&](float a){return low(a)+.019f;},.165,Brass,.039);
        band(0,1.52,[&](float a){return chin(a)-.24f;},chin,.11,Dark,.24);
        band(0,1.49,top,[&](float a){return top(a)+.476f-.182f*a;},.391,Blue,.391);
        band(0,1.29,[&](float a){return top(a)-.071f;},top,.382,Black,.253);
        band(0,1.39,[&](float a){return top(a)+.45f-.182f*a;},flat(1.74f),.158,Blue,.21);
        // 额灯两侧是窄的朱红色压框，和顶脊的深色钢梁分开，仅在灯口受暖光反照。
        band(0,.073,flat(.61f),flat(3.046f),.272,Red,.113,7,32);
        if(elevated){
            band(.013f,.078f,flat(1.476f),flat(2.877f),.311f,Red,.051f,6,27);
            band(.077f,.098f,flat(1.544f),flat(2.927f),.297f,Oxide,.046f,3,24);
        }
        band(0,1.39,[&](float a){return top(a)+.391f-.154f*a;},[&](float a){return top(a)+.428f-.157f*a;},.409,Slate,.122);
        // 加厚眉梁与额顶的导流罩。上缘靠近鼻梁处有一处明显的阶差。
        if(elevated){
            // 金属眉梁伸出玻璃，鼻梁上方切出小平面。水从下侧的斜槽分流到颧甲。
            auto visorBead=[&](float u,float v,float d){
                float a=u*1.283f;
                float reach=1.f-ease(.031f,.861f,a);
                float h=top(a)+v*(.519f-.141f*a)-.013f-.057f*reach-.109f*ease(.391f,1.107f,a);
                float lip=.419f+.163f*reach+.037f*sinf(pi*v);
                return surface(a,h,lip+d);
            };
            skin(m,71,8,visorBead,Dark,.269);
            skin(m,71,3,[&](float u,float v,float d){return visorBead(u,.916f+.034f*v,.013f+d);},Oxide,.047);
            // 嘴部斜甲在长焦仰拍中露出三道分流槽。每道在上沿覆有短舌，反光只落在下唇。
            for(int k=0;k<3;k++){
                auto slot=[&](float a){return -1.138f-.189f*k-.793f*(a-.059f);};
                float start=.044f+.019f*k,end=.268f+.024f*k;
                band(start,end,slot,[&](float a){return slot(a)+.072f;},.244,Black,.037,22,3);
                band(start,end,[&](float a){return slot(a)+.067f;},[&](float a){return slot(a)+.083f;},.274,Slate,.061,22,2);
                band(start,end,[&](float a){return slot(a)-.019f;},slot,.263,Oxide,.019,22,2);
            }
        }
        band(0,.26,[&](float a){return top(a)+.042f;},[&](float a){return top(a)+.386f;},.429,Blue,.18,12);
        band(.012,.078,flat(1.495f),flat(3.044f),.154,Dark,.11,5,26);
        M crown=m*at(V{.221,2.624,.136})*ry(pi/2);
        polygon(crown,{{-2.125,-.67},{-1.549,.082},{-.281,.698},{.38,.68},{2.013,-.201},{2.46,-.87}},.192,Slate,.036);
        band(.596,.669,[&](float a){return low(a)-.338f;},[&](float a){return low(a)+.119f;},.336,Dark,.171,6);
        M latch=m*at(surface(.632f,low(.632f)-.094f,.354f))*ry(.602f)*rz(-.086f);
        box(latch,V{.134,.416,.093},Oxide,.022,.042);
        for(float h:{-.153f,.153f})bolt(latch*at(V{0,h,.067}),.033f,Steel);
        // 反光窄唇和两段夹框在掠射时划出细金线。
        band(.018,1.302,[&](float a){return top(a)-.097f;},[&](float a){return top(a)-.071f;},.367,Brass,.087,79);
        band(.926,1.272,[&](float a){return low(a)-.39f;},[&](float a){return low(a)-.351f;},.283,Black,.069,21);
        band(1.263,1.297,flat(-1.982f),flat(-.128f),.265,Dark,.073,4);
        for(int j=0;j<9;j++){
            float a=.668f+j*.067f;
            M p=m*at(surface(a,low(a)-.272,.268f))*ry(a);
            cyl(p,.028,.019,Dark,8,.003);
            cyl(p*at(Z*.01f),.015,.01,Steel,5,.002);
        }
        band(.021,.912,[&](float a){return low(a)-.229f;},[&](float a){return low(a)-.207f;},.242,Dark,.059,63);
        band(.916,1.336,[&](float a){return low(a)-.194f;},[&](float a){return low(a)-.154f;},.293,Slate,.081,21);
        for(float a:{.634f,.687f})bolt(m*at(surface(a,low(a)-.226f,.329f))*ry(a),.031f);
        band(1.055,1.391,flat(-1.963f),[&](float a){return low(a)-.19f;},.241,BluePlate,.097,13);
        band(.463,1.201,[&](float a){return -1.271f+.574f*(a-.559f)-.683f*(1-ramp(.488f,.553f,a));},[&](float a){return -1.105f+.559f*(a-.559f)-.659f*(1-ramp(.488f,.553f,a));},.264,Red,.054,71);
        band(.388,.398,flat(-2.271f),flat(-1.266f),.233,Dark,.034,3);
        // 额侧进气口有悬出的顶盖和位于暗处的分流片。
        auto hood=[](float a){return 1.884f-.176f*ramp(.624f,1.243f,a);};
        band(.568,1.228,[](float a){return 1.067f+.207f*ramp(.568f,.766f,a);},hood,.217,Rubber,.081,41);
        band(.569,.607,flat(1.063f),hood,.296,Dark,.101,4);
        band(1.194,1.242,flat(1.244f),hood,.303,Dark,.161,4);
        for(int j=0;j<10;j++){
            float a=.607f+.059f*j;
            band(a,a+.004f,flat(1.261f),hood,.234,Black,.031,2);
        }
        // 舱灯缩回到滑盖后侧，避免与滑盖顶面相交。
        M tell=m*at(surface(1.191f,1.513f,latched?.167f:.366f))*ry(1.217f)*rz(.176f);
        if(elevated)tell=m*at(surface(1.191f,1.421f,.316f))*ry(1.217f)*rz(-.496f)*axes(X*.817f,Y,Z);
        box(tell,V{.49,.148,.128},Rubber,.017,.061);
        for(int j=-1;j<=1;j++){
            box(tell*at(V{.124f*j,0,.073}),V{.079,.064,.067},side<0?NavG:NavR,.017);
        }
        band(.612,1.226,flat(1.246f),flat(1.279f),.302,Slate,.08,38);
        band(.567,1.247,hood,[&](float a){return hood(a)+.067f;},.286,Blue,.206,51);
        band(.571,.916,[](float a){return 1.256f+.207f*ramp(.579f,.884f,a);},flat(1.904f),.271,Black,.098,19);
        // 顶盖接缝的小铆钉压在热斑外侧，弧形唇口的背面保持阴影。
        band(.554,1.17,[](float a){return 1.001f+.059f*a;},[](float a){return 1.053f+.059f*a;},.189,Slate,.062,41);
        for(int k=0;k<18;k++){
            float a=.583f+.031f*k;
            M pin=m*at(surface(a,1.029f+.059f*a,.196f))*ry(a)*rx(-.23);
            cyl(pin,.022,.019,Dark,10,.004);
            cyl(pin*at(Z*.014f),.007,.01,Oxide,7,.001);
        }
        // 眉梁上方沿着盔壳切入的进风口，入口被铸钢唇边压出深影。
        auto brow=[](float a){return 1.916f+.074f*cosf(a*2.43f);};
        band(.483,1.086,brow,[&](float a){return brow(a)+.379f+.106f*ramp(.484f,1.082f,a);},.184,Black,.116,41,9);
        band(.486,1.077,[&](float a){return brow(a)+.391f;},[&](float a){return brow(a)+.489f;},.193,Blue,.114);
        band(.489,.518,brow,[&](float a){return brow(a)+.48f;},.21,Oxide,.156,5,8);
        band(.506,1.037,[&](float a){return 1.907f+.041f*abs(cosf(a*2.43f));},[&](float a){return 1.932f+.043f*abs(cosf(a*2.43f));},.222,Steel,.086);
        band(.498,.515,flat(1.067f),flat(2.78f),.187,Slate,.089,3,30);
        band(.463,.475,flat(1.131f),flat(2.81f),.184,Black,.081,3,28);
        for(int j=0;j<15;j++){
            float h=1.174f+.094f*j;
            V p=surface(.44f,h,.173f);
            bolt(m*at(p)*ry(.44f)*rx(-.051f*j),.019f,Dark);
        }
        for(int j=0;j<12;j++){
            float a=.616f+.06f*j;
            bolt(m*at(surface(a,1.175f,.192f))*ry(a),.023f,Dark);
        }
        for(int j=0;j<22;j++){
            float a=(j+.5f)*.06f;
            for(float h:{top(a)+.094f,top(a)+.21f-.061f*a,chin(a)+.071f}){
                V p=surface(a,h,h>0?.391f:.212f);
                cyl(m*at(p)*ry(a),.018,.023,Dark,7,0);
            }
        }
        if(latched){
            // 在合闸状态下，舱顶金属滑盖遮住侧面叶片。前唇和后沿之间留出一条通风缝。
            auto crownLip=[&](float u,float v,float d){
                float a=.889f+.662f*u+.078f*ease(.16f,1.f,v);
                float y=mix(.981f+.099f*u,2.476f+.091f*u,v);
                float depth=.391f+.041f*v-.079f*u;
                return surface(a,y,depth+d);
            };
            skin(m,38,21,crownLip,Blue,.196);
            skin(m,3,21,[&](float u,float v,float d){return crownLip(.021f+.026f*u,v,d+.017f);},Slate,.049);
            for(int j=0;j<5;j++){
                float h=.103f+.162f*j;
                bolt(m*at(crownLip(.077f,h,.007f))*ry(.994f)*rx(-h*.716f),.019f,Dark);
            }
            auto curved=[&](float u,float v,float d){
                float a=.583f+.269f*u+.022f*v;
                float y=1.187f+.181f*u+.773f*v;
                return surface(a,y,.367f+.01f*v+d);
            };
            skin(m,16,18,curved,Black,.114f);
            skin(m,16,4,[&](float u,float v,float d){return curved(u,.019f+.044f*v,d+.008f);},Oxide,.041f);
            // 额灯的包边与两侧黑漆片分开，窄边在灯柱根部被掩住。
            band(.074,.101,flat(1.841f),flat(2.917f),.283,Brass,.136,4,22);
            band(.103,.116,flat(1.746f),flat(2.937f),.264,Black,.121,3,26);
            M flank=m*at(V{2.772,-.111,-.337})*ry(1.386f)*rz(-.161f);
            polygon(flank,{{-.369,-.594},{-.457,.217},{-.181,.707},{.107,.571},{.123,-.491}},
                    .238,BluePlate,.024,.114);
            polygon(flank*at(Z*.137f),{{-.293,-.419},{-.347,.223},{-.171,.626},{.016,.513},{.031,-.417}},
                    .087,Oxide,.019,.093);
            line(flank,V{-.303,-.357,.211},V{-.298,.16,.198},.029,.024,Brass);
        }
        // 颌部四层导风槽和斜向检修压条。
        for(int k=0;k<3;k++){
            float y=-1.251f-.186f*k;
            band(.154f,.339f+.027f*k,[&](float a){return y+.15f*a;},[&](float a){return y+.15f*a+.086f;},.271,Black,.071,11);
            band(.175f,.321f+.026f*k,[&](float a){return y+.15f*a-.027f;},[&](float a){return y+.15f*a;},.291,Slate,.047,11);
        }
        auto ear=m*at(V{2.531,-.722,-1.071})*ry(pi*.5);
        joint(ear,.753,Dark);
        ring(ear*at(Z*.473f),.371,.329,.046,Red,48,.01);
        cyl(ear*at(Z*.53f),.202,.044,Black,24,.012);
        cyl(ear*at(Z*.555f),.084,.012,Black,16,0);
        polygon(ear*at(Z*.454f),{{-.746,-.067},{-.586,-.627},{.421,-.636},{.762,-.131},{.714,.66},{.439,.793},{-.387,.726}},.139,Dark,.044,.03,true);
        // 铰座正前方露出的耳轴夹板。检修孔周围有薄镀层，朝压盖一侧投下实影。
        auto cheek=m*at(V{2.738,-.187,-.556})*ry(1.371f)*rz(.019f);
        polygon(cheek,{{-.567,-.977},{-.619,.371},{-.223,.818},{.114,.711},{.233,.481},{.169,-.681},{-.08,-.961}},.277,Dark,.049,.02);
        polygon(cheek*at(Z*.143f),{{-.43,-.817},{-.419,.378},{-.19,.611},{.035,.557},{.1,.349},{.027,-.664}},.073,Oxide,.021);
        for(float x:{-.217f,.068f})for(float y:{-.57f,-.017f,.411f}){
            M b=cheek*at(V{x,y,.181});
            cyl(b,.048,.021,Black,13,.004);
            bolt(b*at(Z*.011f),.033,Steel);
        }
        for(int k=0;k<3;k++)box(ear*at(V{.256f*k-.254f,.29,.551}),V{.148,.31,.061},Black,.012,.031);
        for(int k=0;k<8;k++){
            float a=1.73f+.14f*k;
            box(m*at(surface(a,.07f,.16))*ry(a)*rx(.14),V{.216,.91,.255},k%2?Slate:Dark,.04);
        }
        V a=surface(.837f,-.927f,.271f),b=surface(1.273f,-.406f,.271f);
        line(m,a,b,.114,.081,Dark);
        for(V p:{a,b})bolt(m*at(p)*ry(.99f),.07);
        cyl(m*at(surface(1.39f,.922f,.27))*ry(1.39f),.036,.048,Dark,16);
        // 驾驶舱与颈圈之间留有独立的液压支撑，不把头盔固定在胸板上。
        for(int j=0;j<4;j++){
            float a=.46f+.79f*j;
            V u=V{sinf(a),0,cosf(a)};
            rod(m,u*1.91f-Y*4.7f,u*1.72f-Y*1.21f,.147,Silver);
            rod(m,u*1.91f-Y*4.7f,u*1.82f-Y*3.2f,.264,Dark);
        }
        hose(m,V{2,-.6,-1.9},V{3.1,-1.7,-3.4},V{2.7,-4.45,-3.51},V{1,-5,-1.7},.132,Rubber);
    }
    cyl(at(V{0,-3.27,0})*rx(-pi*.5),2.51,1.82,Dark,48);
    for(int j=0;j<5;j++)ring(at(V{0,-2.27f-.36f*j,.05})*rx(-pi*.5),2.43,2.04,.172,j==0?Steel:Black,56);
    M jaw=at(V{0,-1.761,4.179})*rx(.24f);
    polygon(jaw,{{-.42,-.742},{.42,-.742},{.389,-.496},{.128,-.267},{.11,.562},{-.11,.562},{-.128,-.267},{-.389,-.496}},.067,Blue,.016);
    box(jaw*at(Z*.038f),V{.023,1.28,.018},Dark,.003);
    for(int j=0;j<4;j++)bolt(jaw*at(V{j%2?.079f:-.079f,j/2?.462f:-.396f,.043f}),.021,Dark);
    M lamp0=at(V{0,1.524,3.304})*rx(-.411);
    cyl(lamp0,.213,.26,Dark,40);ring(lamp0*at(Z*.132f),.188,.131,.074,Silver,36);
    cyl(lamp0*at(Z*.176f),.133,.052,Light,36);
}
}
