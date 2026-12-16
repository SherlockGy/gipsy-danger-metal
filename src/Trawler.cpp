#include "Model.hpp"
namespace sea {
// 求救灯采用三短三长三短的信号。在切入船台之前，驾驶室照明先于桅杆失去电力。
float alarmAt(float t){
    float u=frac((t+.063f)/5.082f)*5.082f;
    float signal=0;
    for(float a:{.061f,.309f,.557f,3.116f,3.364f,3.612f})
        signal+=ease(a-.038f,a+.017f,u)-ease(a+.117f,a+.19f,u);
    for(float a:{.997f,1.62f,2.24f})
        signal+=ease(a-.048f,a+.026f,u)-ease(a+.365f,a+.432f,u);
    return sat(signal)*(1-ease(8.15f,8.34f,t));
}
float cabinAt(float t){
    float before=.801f+.131f*sinf(3.971f*t)-.59f*bell(t-1.27f,.067f)-.59f*bell(t-1.481f,.092f)-.39f*bell(t-16.74f,.12f);
    return sat(before-.556f*bell(t-5.03f,.089f)-.63f*bell(t-5.246f,.111f))*(1-ease(7.42f,7.586f,t));
}
// 采样龙骨、两舷与艏艉的海面。宽、长两个方向分别求倾斜角，保留横摇惯性。
M vessel(float t){
    if(t>=8.568f)return at(V{440,-1711,-992});
    V loc={-25.33f+1.26f*sinf(t*.396f),0,93.642f+1.96f*cosf(t*.529f)};
    float yaw=-.714f+.104f*sinf(t*.39f)+.189f*ease(4.14,8.36,t);
    V x=dir(ry(yaw),X),z=dir(ry(yaw),Z);
    auto seaLevel=[&](V d){
        V p=loc+d;
        return swell(p.x,p.z,t-.192f).y;
    };
    float a=seaLevel(x*3.016f),b=seaLevel(-x*3.016f);
    float c=seaLevel(z*8.642f),d=seaLevel(-z*8.642f);
    float wake=.691f*bell(t-3.11f,.527f)+1.24f*bell(t-7.838f,.682f);
    float roll=atan2f(a-b,6.031f)*.671f-.083f+.148f*sinf(t*1.633f)+(.056f+.196f*wake)*sinf(2.14f*t);
    float pitch=atan2f(d-c,17.284f)*.884f+.074f*sinf(.966f*t)-.137f*wake;
    loc.y=.327f*seaLevel(O)+.156f*(a+b)+.181f*(c+d)+.154f+.676f*wake;
    return at(loc)*ry(yaw)*rz(roll)*rx(pitch);
}
void Model::trawler(){
    bone=Boat;
    // 双折线船壳。前甲板上翘，围板边缘与艏柱共用同一个曲面。
    auto hull=[](float u,float v,float d){
        float z=-9.284f+19.011f*u;
        float bow=ease(.551f,1.125f,u);
        float beam=3.383f*(1-.19f*(1-ease(0,.29,u))-.558f*bow-.534f*powf(u,8.3f));
        float r=.437f+.399f*ease(0,.39,v)+.236f*v;
        float height=-2.3f+v*(4.146f+.19f*powf(1-u,3)+1.011f*bow);
        return V{max(.011f,beam*r)+d,height,z+1.449f*v*bow};
    };
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        skin(m,53,18,[&](float u,float v,float w){return hull(u,v,w);},Hull,.152,-1);
        skin(m,53,3,[&](float u,float v,float w){return hull(u,.771f+.069f*v,w+.018f);},Cabin,.033,-1);
        skin(m,53,3,[&](float u,float v,float w){return hull(u,.931f+.065f*v,w+.086f);},Rubber,.19,-1);
        skin(m,53,3,[&](float u,float v,float w){return hull(u,.858f+.065f*v,w+.028f);},Orange,.09,-1);
        skin(m,53,5,[&](float u,float v,float w){
            V p=hull(u,.89f,.0f);p.x*=v;p.y+=w;return p;
        },Deck,.21);
        skin(m,53,4,[&](float u,float v,float w){
            V p=hull(u,.001f,0);p.x*=v;p.y+=w;return p;
        },Hull,.13,-1);
        // 两侧的栏杆、系船柱、排水舷口与轮胎护舷。
        V last=O,mid=O;
        for(int k=0;k<=23;k++){
            float u=.995f*k/23;
            V a=hull(u,1,.0f),b=a+Y*.817f;
            rod(m,a,b,.038,Cabin,8);
            if(k){
                rod(m,b,last,.047,Steel,8);
                rod(m,a+Y*.374f,mid,.03,Cabin,8);
            }
            last=b;mid=a+Y*.374f;
            if(k>0&&k%5==0&&k<21){
                M tire=m*at(a+X*.241f-Y*.631f)*ry(pi*.5)*rx(.177);
                ring(tire,.525,.264,.315,Tire,27,.098);
                rod(m,a+Y*.489f,a+X*.28f-Y*.361f,.034,Brass);
                bolt(tire*at(Y*.42f+Z*.156f),.056,Brass);
            }
            if(k%4==1)box(m*at(hull(u,.721f,.047f))*ry(pi*.5f+.35f*powf(u,5.f)),V{.431,.145,.093},Dark,.023,.051);
        }
        // 船尾绞盘和吊架。
        for(int k=0;k<2;k++){
            V post=V{2.644f,1.65f,-6.633f+3.781f*k};
            rod(m,post,post+Y*3.94f,.092,Orange);
            rod(m,post,post+V{-.56,4.896,1.811},.087,Cabin);
            rod(m,post+Y*3.94f,post+V{-.56,4.896,1.811},.067,Steel);
            rod(m,post+Y*3.94f,post+Y*3.94f-X*2.68f,.078,Cabin);
            cyl(m*at(post+Y*.64f)*ry(pi*.5f),.461,.61,Steel,24);
            for(int j=0;j<6;j++)ring(m*at(post+Y*.64f+X*((j-3)*.092f))*ry(pi*.5f),.524,.451,.051,Tire,24);
        }
        // 橙色救生圈和船舷两端的定位灯。
        for(float z:{-3.251f,3.618f}){
            M lifering=m*at(V{3.482,2.194,z})*ry(pi*.5f);
            ring(lifering,.351,.223,.143,Orange,34,.056);
            for(int j=0;j<4;j++)lathe(lifering*rz(j*pi*.5f),{{.351,.034},{.315,.081},{.265,.081},{.223,.034}},Cabin,5,-.128,.128);
        }
        box(m*at(V{2.16,5.863,2.417}),V{.216,.31,.348},Dark,.046);
        cyl(m*at(V{2.284,5.849,2.421})*ry(pi*.5),.112,.071,s<0?NavR:NavG,18);
        // 上层舷窗内侧保留暗色竖档，舱室只有灯光，不出现人物。
        for(int k=0;k<5;k++){
            M window=m*at(V{1.969,5.119f,-.351f+.891f*k})*ry(pi*.5);
            box(window,V{.879,1.243,.072},Black,.017,.101);
            box(window*at(Z*.041f),V{.684,1.037,.038},Porthole,.009,.079);
            box(window*at(Y*.47f+Z*.063f),V{.673,.033,.063},Steel,.006);
            for(int j=0;j<2;j++)box(window*at(V{-.238f+j*.491f,.017,.067}),V{.021,1.021,.031},Dark,.005);
        }
        // 侧门和防滑扶手。
        M door=m*at(V{1.89,2.918,-1.381})*ry(pi*.5f);
        box(door,V{1.139,2.146,.16},Dark,.032,.123);
        box(door*at(Z*.096f),V{1.021,2.013,.123},Hatch,.021,.14);
        ring(door*at(Y*.436f+Z*.182f),.241,.198,.083,Steel,24);
        cyl(door*at(Y*.436f+Z*.19f),.191,.041,Porthole,22);
        box(door*at(V{.383,-.098,.206}),V{.13,.047,.048},Brass,.008);
        for(int j=0;j<6;j++)ring(m*at(V{2.413,1.784f+.084f*j,4.896})*rx(pi*.5f),.517f,.361f,.091f,Brass,24,.021);
        V top=V{0,9.71,1.346};
        for(float z:{-7.159f,7.682f})hose(m,top,V{s*.632f,7.19,1.65f+z*.34f},V{s*1.176f,5.404,1.65f+z*.63f},V{2,2.671,z},.021,Steel,22);
        for(int j=0;j<10;j++)rod(m,V{1.652f,1.872f+.231f*j,-2.171f},V{1.023f,1.872f+.231f*j,-2.171f},.022,Steel);
        rod(m,V{2.49,5.091,-6.611},V{1.66,8.312,-5.71},.073,Orange);
        rod(m,V{1.661,8.312,-5.71},V{0,8.312,-5.71},.071,Steel);
        rod(m,V{1.661,8.312,-5.71},V{1.541,2.117,-7.418},.017,Steel);
    }
    box(at(V{0,.074,-9.318}),V{4.963,3.818,.222},Hull,.117,.44);
    box(at(V{0,1.917,-9.354}),V{5.472,.378,.272},Black,.052,.113);
    box(at(V{0,2.946,1.08}),V{3.743,2.886,6.303},Cabin,.139,.442);
    box(at(V{0,4.256,1.413}),V{4.477,.269,5.957},Orange,.043,.13);
    box(at(V{0,5.11,1.414}),V{3.901,1.616,4.477},Cabin,.091,.124);
    box(at(V{0,6.012,1.413}),V{4.591,.29,5.176},Orange,.05,.116);
    for(float s:{-1.f,1.f}){
        for(int k=-2;k<=2;k++){
            M front=at(V{k*.711f,5.116f,1.414f+s*2.231f})*ry(s>0?0:pi)*rx(-.088);
            box(front,V{.712,1.181,.203},Dark,.044,.071);
            box(front*at(Z*.116f),V{.598,1.037,.043},Porthole,.014,.041);
            rod(front,V{-.15,-.461,.17},V{.193,.396,.176},.013,Tire,6);
        }
    }
    for(int j=0;j<5;j++)box(at(V{0,1.734f+j*.259f,-5.137}),V{2.233,.257,2.141},j%2?Hatch:Blue,.041,.177);
    M stack=at(V{-.813,4.641,-1.531})*rx(-pi*.5f);
    cyl(stack,.423,3.586,Hull,24);
    cyl(stack*at(Z*1.464f),.431,.508,Tire,24);
    ring(stack*at(Z*1.817f),.45,.294,.121,Brass,32);
    cyl(at(V{0,8.203,1.34})*rx(pi*.5),.076,4.397,Cabin,12);
    for(int j=0;j<3;j++)rod(I,V{-1.437f+.226f*j,7.13f+.981f*j,1.34},V{1.437f-.226f*j,7.13f+.981f*j,1.34},.049,Cabin);
    rod(I,V{-1.415,7.163,1.34},V{-1.415,11.819,1.34},.019,Steel,8);
    cyl(at(V{0,10.266,1.34})*rx(pi*.5),.317,.117,Dark,24);
    cyl(at(V{0,10.471,1.34})*rx(pi*.5),.17,.298,Signal,24);
    cyl(at(V{0,10.661,1.34})*rx(pi*.5),.202,.091,Dark,20);
    for(float s:{-1.f,1.f})lamp(at(V{1.271f*s,6.318,3.61})*rx(.31),2,.148,Light);
    // 甲板货舱、前端观测支架以及旧缆绳。
    box(at(V{0,2.012,6.142}),V{2.796,.602,2.971},Hatch,.132,.153);
    for(int j=0;j<9;j++)box(at(V{0,2.316,4.986f+.291f*j}),V{2.607,.064,.092},Steel,.011);
    cyl(at(V{0,2.743,8.769})*rx(pi*.5),.133,2.32,Dark,16);
    box(at(V{0,3.93,8.769}),V{1.409,.136,.161},Cabin,.019);
    hose(I,V{0,3.931,8.769},V{.493,3.763,6.491},V{-.061,4.766,5.134},V{.921,6.121,3.916},.021,Brass,19);
    // 屋面有维护天窗、调谐器、通风筒和固定电缆。落在这里的雨水也参与遮挡测试。
    M roof=at(V{0,6.167,1.412});
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        V a=V{1.971,6.239,-.948};
        V b=V{1.971,6.239,3.811};
        rod(m,a,b,.031,Steel);
        for(int k=0;k<9;k++){
            float r=k/8.f;
            V base=mix(a,b,r);
            rod(m,base-Y*.131f,base+Y*.135f,.016,Brass,6);
            if(k){
                V prev=mix(a,b,(k-1)/8.f);
                rod(m,base+Y*.135f,prev+Y*.135f,.021,Tire,7);
            }
        }
        M hatch=roof*m*at(V{1.116,.103,.781})*rx(-pi*.5f);
        box(hatch,V{.889,1.217,.219},Dark,.063,.167);
        box(hatch*at(Z*.116f),V{.838,1.159,.101},Hatch,.041,.151);
        for(int k=0;k<7;k++)box(hatch*at(V{0,.371f-.117f*k,.178})*rx(.49),V{.588,.071,.119},Brine,.017);
        for(float i:{-.321f,.321f})for(float j:{-.434f,.434f})bolt(hatch*at(V{i,j,.161f}),.043);
        V exhaust=V{1.477,6.11,-.377};
        M pipe=m*at(exhaust)*rx(-pi*.5);
        cyl(pipe*at(Z*.171f),.212,.409,Hatch,26);
        ring(pipe*at(Z*.363f),.241,.161,.087,Steel,28);
        cyl(pipe*at(Z*.463f),.194,.158,Tire,24);
        lathe(pipe,{{.314,.541},{.274,.597},{.19,.674},{0,.691}},Cabin,32);
        hose(m,V{.092,6.181,1.389},V{1.831,6.103,1.976},V{.064,6.341,3.416},V{1.279,6.221,3.613},.038,Rubber,23);
        hose(m,V{.023,9.591,1.358},V{.516,9.052,1.639},V{.081,6.587,1.453},V{.631,6.204,1.411},.021,Rubber,30);
        // 舷侧的一层是未通电的轮机舱，舷窗带有暗玻璃、压圈、螺栓和雨檐。
        for(int k=0;k<3;k++){
            M port=m*at(V{1.899,3.203,.311f+k*1.389f})*ry(pi*.5);
            cyl(port,.364,.079,Hatch,30);
            ring(port*at(Z*.066f),.351,.218,.138,Oxide,30);
            ring(port*at(Z*.128f),.284,.22,.047,Steel,28,.016);
            cyl(port*at(Z*.061f),.216,.031,k==2?Jet:Black,22);
            lathe(port,{{.381,.141},{.364,.161},{.351,.151},{.346,.066}},Cabin,14,.174,pi-.174);
            bolts(port*at(Z*.133f),.317,10,.023,Brass);
        }
        for(int k=0;k<2;k++){
            float y=2.331f+1.291f*k;
            rod(m,V{1.931,y,-.589},V{1.931,y,3.744},.035,Hatch);
            for(int n=0;n<7;n++)
                cyl(m*at(V{1.939,y,-.53f+n*.687f}),.059,.081,Brass,10,.013);
        }
        for(float z:{-.579f,1.061f,2.41f,3.689f}){
            rod(m,V{1.916,1.674,z},V{1.916,4.217,z},.061,Steel);
            rod(m,V{1.973,1.666,z+.102f},V{1.973,4.218,z+.102f},.03,Rubber);
        }
        // 侧窗外有反向擦过的雨刮、压条、排水槽和老式遮雨沿。
        for(int j=0;j<5;j++){
            M port=m*at(V{2.072,5.119,-.351f+.891f*j})*ry(pi*.5f);
            box(port*at(V{0,.623,.041})*rx(.154),V{.921,.051,.401},Oxide,.017);
            box(port*at(V{0,-.581,.027})*rx(.178),V{.739,.042,.118},Hatch,.012);
            float k=j%2?.131f:-.183f;
            rod(port,V{k,.481,.049},V{-k*.83f,-.279,.042},.013,Tire,6);
            rod(port,V{-.194,-.24,.043},V{.171,-.236,.047},.019,Rubber,6);
            bolt(port*at(V{k,.53,.045}),.041,Brass);
        }
        // 船尾吊具悬挂着缆线和滑轮。湿绳用反照率较低的纤维材料。
        for(int k=0;k<2;k++){
            V post=V{2.644f,1.65f,-6.633f+3.781f*k};
            V block=post+V{-.56,4.896,1.811};
            cyl(m*at(block)*ry(pi*.5),.161,.169,Oxide,16);
            ring(m*at(block+X*.068f)*ry(pi*.5),.177,.122,.077,Brass,18);
            hose(m,post+Y*.793f,post+Y*2.364f+Z*.294f,block-Y*1.28f,block,.019,Rubber,26);
            rod(m,block,block-X*2.126f,.069,Hatch);
            hose(m,block,block-X*.398f-Y*1.927f,block-X*1.524f-Y*.863f,block-X*2.097f,.017,Rubber,16);
        }
        for(int k=0;k<5;k++){
            V deck=V{1.221f+.289f*k,1.788f,-7.946f+.089f*k};
            ball(m*at(deck),V{.173,.173,.178},k%3?Orange:Brine,10);
        }
        for(float z:{-8.619f,-1.826f,2.491f,7.339f}){
            M cleat=m*at(V{z>7?2.031f:2.62f,1.87f+(z>7?.461f:0),z})*rx(-pi/2);
            cyl(cleat,.133,.567,Oxide,14);
            cyl(cleat*at(Z*.281f),.186,.082,Rubber,18);
            for(int k=0;k<3;k++)ring(cleat*at(Z*(.067f*k+.012f)),.192,.109,.077,Deck,18,.026);
        }
    }
    // 防水灯笼采用分层透镜和钢丝护罩，灯熄灭时仍可读出灯座与接线端。
    M signal=at(V{0,10.467,1.34})*rx(-pi/2);
    for(int k=0;k<7;k++){
        ring(signal*at(Z*((k-3)*.038f)),.182,.163,.016,k%2==0?Red:Signal,36,.005);
    }
    for(int k=0;k<10;k++){
        M stand=signal*rz(k*tau/10);
        rod(stand,V{0,.204,-.186},V{0,.204,.198},.012,Dark,6);
        bolt(stand*at(V{0,.247,-.133}),.027);
    }
    for(int k=0;k<13;k++){
        M mount=at(V{0,6.213f+k*.309f,1.34})*rx(-pi/2);
        cyl(mount,.101,.046,Oxide,12);
        if(k%3==0)ring(mount*at(Z*.06f),.107,.074,.079,Hatch,14,.008);
    }
    rod(I,V{.104,6.163,1.389},V{.104,10.331,1.389},.02,Tire);
    M radio=at(V{-.814,7.34,1.34})*rx(-pi/2);
    cyl(radio,.093,.464,Oxide,16);
    lathe(radio,{{0,.181},{.174,.202},{.159,.42},{.056,.536},{0,.549}},Cabin,24);
    rod(I,V{.817,8.112,1.332},V{.817,10.836,1.332},.018,Steel,7);
    // 带压边的小型测向天线。
    M radome=at(V{.613,6.194,-.477})*rx(-pi*.5);
    lathe(radome,{{0,-.144},{.363,-.139},{.361,.338},{.316,.461},{.244,.529},{0,.569}},Brine,30);
    ring(radome*at(Z*.299f),.368,.31,.071,Dark,28);
    // 两侧助航灯的支架和接线座。
    for(float s:{-1.f,1.f}){
        M lampbase=at(V{1.271f*s,6.318,3.61})*rx(.31);
        cyl(lampbase*at(V{0,-.111,-.038})*rx(pi/2),.133,.277,Dark,16);
        box(lampbase*at(V{0,.16,.073}),V{.568,.035,.284},Slate,.008);
    }
}
}
