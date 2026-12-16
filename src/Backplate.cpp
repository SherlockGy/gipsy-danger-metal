#include "Model.hpp"
namespace sea {
// 环绕镜头看见的腰后导流护板、脊梁末端灯座和肘后罩。保留缸杆通过的中间空腔。
void Model::fairings(){
    bone=Hips;
    M tail=at(V{0,-.713,-7.296})*ry(pi)*rx(.044);
    polygon(tail,{{-2.72,.644},{-.457,-1.296},{.457,-1.296},{2.72,.644},{2.212,.939},{-2.212,.939}},.471,Dark,.129,.067,true);
    polygon(tail*at(Z*.255f),{{-2.047,.51},{-.248,-.893},{.248,-.893},{2.047,.51},{1.867,.667},{-1.867,.667}},.117,Oxide,.036,.017);
    // 玻璃后的防水发光条逐排缩短，翻越湿腰甲时才能看见发光面。
    for(int r=0;r<11;r++){
        float w=.319f+.286f*r;
        M row=tail*at(V{0,-.699f+.113f*r,.327});
        box(row,V{w,.094,.041},Backlight,.014,.021);
        for(int j=0;j<7;j++)box(row*at(V{w*(j-3)*.141f,0,.025}),V{.019,.087,.021},Oxide,.005);
    }
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        bone=Hips;
        // 铸造下缘贴住骨盆侧面，外端挑起保护与大腿交接的轴承。
        auto fork=[](float u,float v,float d){
            float x=.141f+7.046f*u;
            float h=-4.182f+2.169f*u+v*(2.109f+4.13f*u)+.677f*ease(.536f,.832f,u);
            return V{x,h,-(7.55f-.687f*(1.f-v)*(1.f-v)-3.642f*u*u-.968f*powf(u,7.f)+d)};
        };
        for(int j=0;j<4;j++)skin(m,17,14,[&](float u,float v,float d){
            return fork(.001f+j*.25f+.247f*u,v,d);
        },j==3?Dark:BluePlate,.344,-1);
        for(float b:{.017f,.943f})skin(m,47,3,[&](float u,float v,float d){
            return fork(.011f+.976f*u,b+.031f*v,.036f+d);
        },b>.5?Slate:Dark,.083,-1);
        for(int k=0;k<18;k++){
            float u=(k+.61f)/18.3f;
            bolt(m*at(fork(u,.879f,.039f))*ry(pi-u*1.017f),.051,Oxide);
        }
        M latch=m*at(V{4.796,.418,-5.31})*ry(pi-.66f)*rz(-.73f);
        box(latch,V{2.977,.679,.537},Dark,.101,.243);
        for(int k=-3;k<=3;k++)box(latch*at(V{k*.327f,0,.267}),V{.093,.437,.091},Slate,.021);
        M pelvis=m*at(V{6.567,-1.966,-2.097})*ry(pi-.99f)*rz(-.114f);
        polygon(pelvis,{{-2.043,4.348},{-.716,4.373},{1.096,.921},{.146,-2.319},{-1.356,-3.19},{-2.039,-1.877}},1.581,Blue,.131,.041,true);
        for(int k=0;k<3;k++)box(pelvis*at(V{-.991,.373f+.27f*k,.846})*rz(-.343f),V{1.14,.144,.163},Dark,.031);
        bone=Spine;
        // 三层叠瓦之间留出贯通的阴缝。横截面沿轴向连续变化，压低顶端、在中段留足活塞净空。
        for(int k=0;k<3;k++){
            auto side=[&](float u,float v,float d){
                float theta=.421f+.927f*u+.064f*(1.f-v);
                float mid=1.f-fabsf(k-1.f);
                float a=6.93f-.441f*mid+.177f*v+.076f*sinf(pi*v);
                float b=7.055f-.319f*mid-.391f*k+.137f*sinf(pi*v);
                float y=1.351f-2.482f*k-.32f*u+.341f*sinf(pi*u)+v*(2.413f+.141f*u);
                if(k==0)y+=1.079f*v*(1.f-u);
                if(k==2)y-=.339f*(1.f-v);
                return V{(a+d)*sinf(theta),y,-(b+d)*cosf(theta)};
            };
            skin(m,36,16,side,BluePlate,.451,-1);
            for(float y:{.039f,.89f,.924f}){
                skin(m,32,2,[&](float u,float v,float d){
                    return side(.011f+.971f*u,y+.022f*v,d+.029f);
                },y<.8?Oxide:Dark,.072,-1);
            }
            if(k!=1){
                for(int n=0;n<3;n++){
                    float h=n*.064f;
                    skin(m,15,2,[&](float u,float v,float d){
                        return side(.573f+u*.296f,.27f+h+.031f*v-.067f*u,d+.021f);
                    },Vent,.061,-1);
                }
            }
            for(float u:{.069f,.949f})for(int j=0;j<7;j++){
                float v=(j+.683f)/7.761f;
                bolt(m*at(side(u,v,.009f))*ry(pi-.431f-u*.912f),.054f,Steel);
            }
            M rail=m*at(side(.16f,.51f,.017f))*ry(pi-.591f)*rz(.059f);
            box(rail,V{.142,1.62,.116},Slate,.033);
            box(rail*at(V{.092,0,.009}),V{.061,1.019,.074},k==2?Red:Oxide,.023);
        }
        bone=Chest;
        // 从颈后的竖鳍延伸到肩外缘的两道弧形翼面。最外端下弯，工作灯装在翼尖下面。
        M spine=m;
        // 肩甲后侧的弧形外翼随迎风面锁入低位，根部沿折线旋转。翼尖的灯、拉杆和支座保持同轴。
        if(headwind){
            V pin={2.03,6.164,-9.717};
            // 远侧翼绕顶铰轴抬起，灯下的窄缝在逼近横风时逐渐可见。
            M opening=s<0?rz(-.169f)*rx(-.103f):rz(.14f)*rx(.114f)*axes(X*1.173f,Y,Z);
            m=m*at(pin)*opening*at(-pin);
        }
        auto vane=[](float u,float v,float d){
            float center=1.77f+13.426f*u;
            float x=center+v*(3.161f-2.74f*u)-.466f*u*u*u;
            float y=4.573f+7.676f*sinf(u*1.842f)+v*(5.316f-4.672f*u)-.673f*ease(.73f,1.f,u);
            float z=-9.62f-1.141f*sinf(u*4.39f)+1.948f*u*u-1.39f*v+2.731f*u*v;
            return V{x+.413f*d,7.41f+(y-7.41f)*1.074f+(.239f+.637f*u)*d,z-d};
        };
        for(int band=0;band<4;band++){
            float left=.25f*band;
            skin(m,24,8,[&](float u,float v,float d){
                return vane(left+u*.248f,v,d);
            },band==3?Blue:BluePlate,.526,-1);
            for(float slot:{.054f,.636f,.886f}){
                skin(m,19,3,[&](float u,float v,float d){
                    return vane(.003f+left+.241f*u,slot+v*.041f,.028f+d);
                },slot<.1f?Oxide:Slate,.067,-1);
            }
            for(int k=0;k<2;k++){
                float t=left+.011f+.223f*k;
                for(int y=0;y<4;y++){
                    float w=.136f+y*.212f;
                    bolt(m*at(vane(t,w,.036f))*ry(pi-.17f)*rx(.356f+.291f*t),.061,Steel);
                }
            }
        }
        for(int k=0;k<4;k++){
            float u=.117f+.041f*k;
            skin(m,4,7,[&](float x,float y,float d){
                return vane(u+.023f*x,.227f+.33f*y,d+.046f);
            },Vent,.063,-1);
        }
        // 靠镜头的一侧有向后倾的肩胛整流壳。靠胸端口接到上背，沿曲线向外收至灯架。
        if(headwind&&s<0){
            auto shoulder=[&](float u,float v,float d){
                V base=vane(.129f+.854f*u,.37f+.563f*v,d);
                float crown=sinf(pi*u);
                float wide=ease(.04f,.747f,u);
                float curl=ease(.596f,1.f,u);
                base.y+=.191f+1.517f*crown+.857f*wide+(v-1.f)*(3.131f*crown+.813f);
                base.z+=2.113f*(v-1.f)+.273f*sinf(pi*v)-.51f*crown;
                base.x+=1.231f*wide+.919f*curl+.461f*sinf(pi*v);
                return base;
            };
            skin(m,31,17,shoulder,Oxide,.671f,-1);
            for(int n=0;n<3;n++){
                skin(m,17,13,[&](float u,float v,float d){
                    float x=.021f+.324f*n+.316f*u;
                    return shoulder(x,.066f+.911f*v,d+.216f+.191f*sinf(pi*v));
                },n==1?BluePlate:Blue,.387f,-1);
            }
            for(int k=0;k<2;k++)skin(m,37,3,[&](float u,float v,float d){
                return shoulder(.076f+.883f*u,.717f+.136f*k+.039f*v,d+.397f);
            },k?BluePlate:Dark,.191f,-1);
            M rear=m*at(V{16.167,11.62,-7.11})*ry(pi-.391f)*rx(.813f);
            polygon(rear,{{-2.127,-.919},{-.974,-1.373},{1.812,-1.311},{1.649,1.292},{-1.144,1.491}},2.471,Blue,.214,.139,true);
            box(rear*at(Z*1.236f),V{2.37,1.664,.671},Dark,.171,.161);
            box(rear*at(Z*1.531f),V{2.174,1.316,.471},Oxide,.137,.181);
            lamp(rear*at(Z*1.826f),3,.519);
            for(int k=0;k<3;k++){
                M hinge=m*at(V{16.911f+k*.046f,10.374f-.714f*k,-6.491})*ry(pi*.614f);
                cyl(hinge,.643,1.617,Oxide,23);
                ring(hinge*at(Z*.737f),.619,.489,.316,Steel,24);
                cyl(hinge*at(Z*.753f),.354,.214,k==2?Amber:Dark,23);
            }
            rod(m,V{17.147,9.631,-5.711},V{13.917,4.714,-3.17},.397f,Oxide,19);
            hose(m,V{16.47,10.614,-6.61},V{18.617,9.387,-6.761},V{17.416,5.717,-6.371},V{15.476,4.127,-3.171},.193f,Red);
        }
        // 支撑翼面下方的空隙让后肩灯照见雨幕。两层光口分别留出暖色灯芯和冷色航行灯。
        M tower=m*at(V{14.166,11.159,-6.782})*ry(pi-.251f)*rx(.783f);
        box(tower,V{1.812,.859,1.051},Blue,.146,.296);
        box(tower*at(Z*.509f),V{1.524,.761,.373},Oxide,.08,.147);
        if(!headwind||s>0)lamp(tower*at(Z*.711f),3,.371);
        cyl(tower*at(V{-.741,.109,.691}),.117,.082,s>0?NavR:NavG,10);
        for(int k=0;k<2;k++){
            float x=12.121f+k*.411f;
            rod(m,V{x,11.443,-6.471},V{x-2.071f,8.719,-5.17},.172,Steel);
            rod(m,V{x-1.23f,9.821,-5.691},V{x-2.071f,8.719,-5.17},.311,Dark);
        }
        // 外露的肩胛铸件和内部细管分层。盖板的脊线沿着散热口上缘折向肩轴。
        m=spine;
        M housing=m*at(V{7.097,3.468,-6.29})*ry(pi-.427f)*rz(-.171f);
        polygon(housing,{{-3.472,1.639},{-1.896,-1.442},{.956,-1.639},{1.076,.577},{.157,2.614},{-2.422,3.141}},1.547,Dark,.161,.026,true);
        polygon(housing*at(Z*.773f),{{-3.39,1.582},{-1.774,-1.153},{.539,-1.217},{.667,.626},{-.239,2.568},{-2.276,2.87}},.317,Blue,.081,.041,true);
        for(int h=0;h<4;h++){
            M brace=housing*at(V{-1.819,.289f+.332f*h,.957f})*rz(-.19f);
            box(brace,V{1.547,.193,.137},Dark,.041,.072);
            box(brace*at(Z*.053f),V{1.361,.059,.069},Slate,.011);
        }
        M pump=m*at(V{6.239,3.71,-6.528})*ry(pi-.113f)*rz(-.314f);
        cyl(pump,1.042,2.21,Oxide,32,.114);
        joint(pump*at(Z*1.043f),.857,Slate);
        bolts(pump*at(Z*1.158f),.92,13,.066,Steel);
        for(int k=0;k<3;k++){
            M gland=m*at(V{5.86f,1.41f-k*.274f,-6.734})*ry(pi-.27f)*rz(.227f);
            box(gland,V{.961,.116,.181},k==1?Red:Dark,.042);
        }
        // 肘部的外壳沿真实转轴成形，上臂法向随铰链转动，斜下方留弧形检修缝。
        bone=Arm0+(s>0);
        auto elbow=[](float u,float v,float d){
            float angle=-.169f+2.068f*v;
            float a=2.f*u-1.f;
            float r=2.559f+.244f*(1.f-a*a)+d;
            return V{a*(2.27f-.231f*v),-12.32f-r*sinf(angle),-r*cosf(angle)};
        };
        skin(m,23,28,elbow,Dark,.231,-1);
        skin(m,21,19,[&](float u,float v,float d){
            return elbow(.051f+.893f*u,.031f+.61f*v,d+.127f+.137f*sinf(pi*u));
        },Blue,.183,-1);
        for(float x:{.114f,.881f}){
            skin(m,3,26,[&](float u,float v,float d){
                return elbow(x+u*.027f,.063f+.711f*v,.251f+d);
            },Oxide,.126,-1);
        }
        for(int n=0;n<4;n++){
            skin(m,11,2,[&](float u,float v,float d){
                return elbow(.236f+.528f*u,.136f+.075f*n+.03f*v,.273f+d);
            },n?Dark:Red,.061,-1);
        }
        // 从肘沿到手腕的背板在两端收束。凹槽和两道斜向红漆落在曲面上。
        bone=Fore0+(s>0);
        auto rear=[](float u,float v,float d){
            float a=-.934f+u*1.871f;
            float span=.776f+.353f*v+.127f*sinf(pi*v);
            float y=-11.441f+.747f*sinf(a)+v*(10.236f+.884f*sinf(2.27f*a+.06f));
            float r=(2.664f+.371f*sinf(pi*v))*span+d;
            return V{r*sinf(a),y,-r*cosf(a)};
        };
        for(int j=0;j<3;j++)skin(m,13,22,[&](float u,float v,float d){
            return rear(j/3.f+u*.331f,v,d);
        },j==1?BluePlate:Blue,.217,-1);
        for(float a:{.069f,.426f,.694f,.921f}){
            skin(m,4,23,[&](float u,float v,float d){
                return rear(a+.023f*u,.039f+v*.923f,d+.053f);
            },a>.878f?Red:Slate,.11,-1);
            for(int k=0;k<13;k++)
                bolt(m*at(rear(a+.014f,(k+.81f)/14,.081f))*ry(pi+.941f-1.861f*a),.043f,Oxide);
        }
        for(int k=0;k<2;k++)skin(m,22,4,[&](float u,float v,float d){
            return rear(.126f+.756f*u,.401f+u*.197f+k*.051f+.033f*v,d+.016f);
        },k==1?Red:Oxide,.061,-1);
    }
    // 主脊背后的厚壁护板收拢成梯形。装甲下方两条导流槽夹着一只下照灯，向外只露出一个短光口。
    bone=Chest;
    M fair=at(V{0,11.426,-6.047})*ry(pi)*rx(.081);
    polygon(fair,{{-1.943,3.471},{-1.431,-2.711},{-.844,-4.337},{.844,-4.337},{1.431,-2.711},{1.943,3.471},{.416,3.914},{-.416,3.914}},1.714,Blue,.141,.03,true);
    polygon(fair*at(Z*.911f),{{-1.621,3.387},{-1.191,-2.331},{-.636,-3.61},{.636,-3.61},{1.191,-2.331},{1.621,3.387}},.316,Slate,.066,.031,true);
    M ridgeLight=fair*at(V{0,-1.377,1.12})*rx(.719);
    box(ridgeLight,V{1.427,.984,.516},Black,.114,.153);
    lamp(ridgeLight*at(Z*.294f),3,.282,Backlight);
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        // 每一侧从胸架重新绑定，上一侧的腿套已切到髋部骨架。
        bone=Chest;
        M inset=fair*m*at(V{.819,.716,1.131})*rz(-.054);
        box(inset,V{.941,3.867,.183},BluePlate,.044,.056);
        box(inset*at(V{.191,.196,.095}),V{.074,3.459,.117},Oxide,.016);
        for(int n=0;n<13;n++)bolt(inset*at(V{-.311,.246f*n-1.489f,.089}),.032,Steel);
        // 斜撑与外层弧形鳍分开，用窄倒角在闪电反打时勾勒板缝。
        auto ridge=[](float u,float v,float d){
            float x=1.417f+5.163f*v+u*(2.179f-.317f*v)+.371f*sinf(v*pi);
            float y=5.361f+9.26f*v+.857f*u-.911f*u*v;
            float z=-10.14f-2.116f*sinf(v*pi)+1.87f*v*v-.31f*sinf(u*pi);
            return V{x,y+d*.351f,z-d};
        };
        for(int j=0;j<4;j++){
            float k=j*.25f;
            skin(m,13,17,[&](float u,float v,float d){return ridge(u,k+v*.247f,d);},BluePlate,.821,-1);
            for(float u:{.067f,.909f})for(int k1=0;k1<4;k1++){
                M pin=m*at(ridge(u,k+.041f+.054f*k1,.031f))*ry(pi-.41f);
                bolt(pin,.069,Steel);
            }
        }
        for(float u:{.141f,.777f})skin(m,4,43,[&](float a,float v,float d){
            return ridge(u+.057f*a,.069f+.884f*v,d+.051f);
        },Oxide,.089,-1);
        if(!headwind||s<0){
            // 后肩接缝外还有一层铸件，盖住承力轴的一部分。接合处留出随上臂摆动的净空。
            bone=Cap0+(s>0);
            auto cowl=[&](float u,float v,float d){
                float a=-1.121f+u*2.311f;
                float r=5.261f+.486f*sinf(v*pi)-1.41f*v*v+d;
                float y=-1.373f+5.357f*v-1.346f*sinf(a)+.713f*cosf(a);
                if(palmDetail&&s<0){
                    // 肩甲后片向上收，侧翻时让出肘部抬升的扇形空间。上下扣带按同一套铸面放样。
                    float trim=1.f-v;
                    y+=trim*(2.517f+.317f*cosf(a));
                    r-=trim*(.491f+.137f*sinf(a));
                }
                return V{r*sinf(a),y,-r*cosf(a)};
            };
            for(int n=0;n<4;n++)skin(m,17,21,[&](float u,float v,float d){
                return cowl(n*.25f+u*.246f,v,d);
            },n==0?Slate:Blue,.412,-1);
            for(float v:{.04f,.326f,.934f})skin(m,43,5,[&](float u,float t,float d){
                return cowl(u,v+t*.036f,d+.041f);
            },v>.81f?Steel:Oxide,.197,-1);
            for(int n=0;n<24;n++)bolt(m*at(cowl((n+.5f)/24,.119,.037))*ry(pi+1.13f-2.312f*n/24.f),.046,Oxide);
            // 后肩舱盖与收起的铸件共用锚点，手臂上举时不会在盖底暴露一个悬空的通风口。
            V lid=palmDetail&&s<0?cowl(.493f,.647f,.031f):V{.081,1.819,-5.713};
            M hatch=m*at(lid)*ry(pi)*rz(.287f);
            box(hatch,V{1.849,.898,.161},Slate,.057,.121);
            for(int r=0;r<6;r++)box(hatch*at(V{-.611f+.231f*r,0,.111}),V{.116,.705,.14},r==3?Steel:Black,.021);
        }
        // 边侧螺栓与活塞连在髋轴上，随膝弯曲，避免长直面贯穿到水线。
        bone=Thigh0+(s>0);
        auto legRear=[](float u,float v,float d){
            float a=-1.016f+u*2.171f;
            float bulb=.931f*sinf(pi*powf(v,1.779f));
            float r=3.58f+.52f*v+.48f*sinf(pi*u)+bulb+d;
            return V{r*sinf(a),-16.113f+14.237f*v-.613f*sinf(a),-.37f-r*cosf(a)};
        };
        for(int j=0;j<3;j++)for(int k=0;k<3;k++){
            float lo=k==0?0.f:k==1?.211f:.623f;
            float hi=k==0?.203f:k==1?.617f:1.f;
            skin(m,16,13,[&](float u,float v,float d){
                return legRear(j/3.f+.331f*u,mix(lo,hi,v),d+(k==0?.074f:0.f));
            },k==1?Dark:BluePlate,.353,-1);
        }
        for(float a:{.023f,.087f,.908f,.971f}){
            skin(m,2,27,[&](float u,float v,float d){
                return legRear(a+.012f*u,.157f+.613f*v,.143f+d);
            },a<.05f?Silver:Slate,.231,-1);
        }
        for(int k=0;k<11;k++)skin(m,13,3,[&](float u,float v,float d){
            return legRear(.414f+.134f*u,.351f+.019f*k+.013f*v,.061f+d);
        },k==3?Oxide:Vent,.137,-1);
        M trunnion=m*at(V{1.27,-4.271,-4.857})*ry(pi-.347f)*rz(.331f);
        polygon(trunnion,{{-1.07,-1.8},{.77,-1.971},{1.87,-1.216},{2.23,1.987},{.486,2.379},{-.916,1.081}},1.493,BluePlate,.116,.047,true);
        for(int n=0;n<6;n++)box(trunnion*at(V{.19f+n*.231f,-.52,.751})*rz(-.067),V{.091,.47,.019},n==1?ChromeYellow:Oxide,.006);
    }
}
}
