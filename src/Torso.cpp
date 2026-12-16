#include "Model.hpp"
namespace sea {
// 胸甲以反应堆轴心为局部原点。上胸外壳从中线向两翼收薄，下面露出层叠肋板。
void Model::chest(){
    bone=Chest;
    ball(at(Y*1.4f-Z*.44f),V{10.11,6.65,5.74},Dark,52);
    ball(at(Y*2.9f),V{11.84,4.91,5.56},Blue,56);
    cyl(at(Y*4.6f)*rx(-pi*.5),4.69,5.16,Dark,64);
    M deck=at(V{0,7.28,0})*rx(-pi*.5);
    lathe(deck,{{6.61,-1.61},{5.64,-.52},{4.72,.02},{4.51,.168},{4.12,.225},{4.02,.1},{4,-.73}},Blue,96);
    ring(deck*at(Z*.16f),4.47,4.09,.19,Slate,96);
    bolts(deck*at(Z*.266f),4.25,52,.053);
    ring(deck*at(Z*.21f),3.91,3.56,.26,Dark,80);
    ring(deck*at(Z*.11f),3.47,2.76,.12,Steel,64);
    auto hull=[](float a,float v,float depth){
        // 两侧的蓝色防浪钢板沿肋弓上收，露出一排窄的镀铬包条。
        float y0=-2.512f+4.396f*powf(sinf(a),2.702f)+1.967f*ease(.176f,.446f,a)*(1-ease(.941f,1.443f,a));
        float y1=7.4f-1.57f*sinf(a)*sinf(a);
        float y=mix(y0,y1,v);
        float x=(12.74f-1.83f*v+1.22f*sinf(v*pi))*sinf(a);
        float z=.09f+(7.79f-.068f*(y-1.19f)*(y-1.19f))*cosf(a);
        // 中间大板在龙骨两侧缓慢拱起，让红色嵌条平贴铸件，减小根部的暗槽。
        z+=(.311f+.153f*(1.f-v))*(1.f-ease(.817f,3.161f,abs(x)))*ease(2.631f,3.417f,y);
        // 炉膛嵌进前胸，近轴一圈的面板向内折弯，避让涡轮和热交换器。
        float recess=1.f-ease(3.38f,4.137f,hypotf(x,y+.614f));
        return V{x+depth*sinf(a),y,z+depth*cosf(a)-1.397f*recess};
    };
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        // 分缝跟随板材曲率，不在裁片上铺平面方格。
        // 前胸两块钢板共同的斜缝向下外撇，接近炉盖时沿着圆环收口。
        auto split=[](float a,float v){
            float u=std::max(0.f,1.f-fabsf(a/.247f-1.f));
            float w=std::max(0.f,1.f-fabsf(a/.247f-2.f));
            float slip=ease(.011f,.277f,v)*(1.f-ease(.692f,1.18f,v));
            float shaft=ease(.001f,.79f,v)*(1.f-ease(.661f,1.14f,v));
            return a-.133f*u*slip-.176f*w*shaft;
        };
        auto folded=[&](float a,float v,float d){
            float belt=(1.f-ease(.234f,.494f,a))*ease(.042f,.224f,a);
            float t=v+.069f*belt*ease(.193f,.496f,v)*(1.f-ease(.534f,.804f,v));
            t-=.121f*ease(.247f,.496f,a)*(1.f-ease(.51f,.78f,a))*ease(.03f,.51f,v)*(1.f-ease(.52f,.846f,v));
            float q=split(a,t);
            return hull(q,t,d);
        };
        for(int k=0;k<6;k++){
            float a0=k*.247f+.00077f,a1=a0+.24546f;
            for(int j=0;j<3;j++){
                float lo=j==0?0:j==1?.52f:.819f,hi=j==0?.5171f:j==1?.8161f:1.f;
                skin(m,23,j==0?37:23,[&](float u,float v,float w){return folded(mix(a0,a1,u),mix(lo,hi,v),w);},BluePlate,.192);
            }
            for(int j=0;j<15;j++){
                float u=(j+.5f)/15.f,a=mix(a0,a1,u);
                V p=hull(a,.021f,.015f);
                cyl(m*at(p)*ry(a),.036,.056,Steel,6,0);
            }
        }
        // 斜向检修缝放置两枚圆形闭锁片，薄的示位黄线只位于下缘扣手。
        for(int n=0;n<2;n++){
            float v=n?.611f:.359f;
            V p=folded(.478,v,.001f);
            M part=m*aim(p,norm(V{.256f,.136f+.137f*n,.951f}));
            ring(part,.077,.071,.018,Black,24,.002);
            cyl(part,.069,.019,Slate,18,.006);
            for(float x:{-.047f,.047f})cyl(part*at(V{x,0,.01}),.006,.006,Dark,8);
        }
        skin(m,6,15,[&](float u,float v,float w){return folded(.496f+u*.0081f,.394f+v*.084f,w+.021f);},Slate,.037);
        skin(m,4,9,[&](float u,float v,float w){return folded(.4981f+u*.0027f,.411f+v*.042f,w+.029f);},ChromeYellow,.016);
        for(int k=0;k<2;k++){
            skin(m,77,4,[&](float u,float v,float d){
                float a=.273f+u*.951f;
                return hull(a,.0062f+(.022f+.002f*k)*v+.036f*k,d+.041f-.011f*k+.041f*sinf(pi*v));
            },k?BluePlate:Steel,.091);
        }
        // 肩前外飘的护唇沿拱面向上收，内端削扁。夹层中的短灯条只照亮外板下缘。
        auto mantle=[&](float u,float v,float w){
            float a=.304f+u*.941f+(.049f-.143f*u)*v;
            float y=.578f-.371f*u+v*(.226f+.257f*u)-.034f*u*u+.061f*ease(.817,1.f,u)-.011f*ease(0.,.418f,u)-.023f*u;
            if(elevated&&s<0){
                // 右胸裙板向中缝收拢，遮挡下侧钢带的部分边缘。
                a-=.079f*(1.f-ease(.141f,.524f,u));
                y+=.029f*(1.f-ease(.137f,.421f,u));
            }
            float lip=.219f+.216f*u+.043f*sinf(v*pi);
            return hull(a,y,w+lip);
        };
        skin(m,57,8,[&](float u,float v,float w){return mantle(u,v,w-.094f);},Black,.271);
        for(int k=0;k<4;k++){
            size_t start=verts.size();
            skin(m,24,13,[&](float u,float v,float w){return mantle((k+.003f+.994f*u)/4,v,w);},Blue,.101);
            // 直接在外层钢板上丝印，避免独立透明片在二次光线上投下方形阴影。
            if(s<0)for(int j=0;j<=13;j++)for(int i=0;i<=24;i++){
                float u=(k+.003f+.994f*i/24.f)/4.f,v=j/13.f;
                auto& vertex=verts[start+j*25+i];
                vertex.pos.w=bone*64+Graphic;
                vertex.uv={(u-.246f)/.177f,1.f-(v-.249f-.089f*(u-.294f))/.621f};
                if(elevated)vertex.uv={(u-.141f)/.154f,1.f-(v-.201f-.061f*(u-.211f))/.694f};
            }
        }
        for(int j=0;j<3;j++){
            float h=.026f+.063f*j;
            skin(m,57,4,[&](float u,float v,float w){return mantle(u,h+v*.056f,w+.032f+.012f*sinf(pi*v));},j==0?Slate:BluePlate,.044);
            for(int l=0;l<4;l++){
                float u0=.067f+l*.211f;
                skin(m,2,3,[&](float u,float v,float w){return mantle(u0+.00087f*u,h+.056f*v,w+.048f);},Dark,.023);
            }
        }
        // 胸甲外沿的三联定位灯，灯罩朝着下巴下方掠过的水汽。
        // 迎风面下沿的工作灯。偏转后灯罩下缘能遮住一部分灯芯。
        M low=m*at(elevated?V{10.716,3.078,5.747}:V{10.103,3.366,5.746})*ry(.667)*rx(.121);
        box(low,V{1.361,.441,.776},Dark,.071,.143);
        if(elevated){
            lamp(low*at(Z*.416f),3,.153);
            if(s<0){
                // 下层短灯被上方的压盖遮住一半，留出两个狭窄检修孔。
                M stop=low*at(V{0,-.787,-.327})*rx(.269);
                box(stop,V{.856,.321,.793},Dark,.061,.079);
                box(stop*at(Z*.396f),V{.691,.257,.127},Slate,.039,.091);
                for(float x:{-.117f,.117f}){
                    ring(stop*at(V{x,0,.461}),.123,.081,.056,Oxide,19,.006);
                    cyl(stop*at(V{x,0,.479}),.076,.033,Light,19,.017);
                }
                box(stop*at(V{0,.096,.453}),V{.627,.061,.193},Dark,.017,.037);
            }
            box(low*at(V{0,.131,.43}),V{.981,.082,.27},Slate,.021,.036);
            box(low*at(V{0,-.154,.41}),V{.991,.054,.19},Steel,.014,.037);
        }else lamp(low*at(Z*.416f),3,.204);
        // 两盏嵌在胸甲下沿的水面工作灯，独立于上方的横排灯条，压盖投出窄阴影。
        M deck=m*at(elevated?V{11.161,1.109,5.331}:V{11.464,1.06,3.692})*ry(.418)*rx(1.017);
        box(deck*at(-Z*.397f),V{1.284,.813,.97},Black,.097,.139);
        box(deck*at(Z*.091f),V{.93,.44,.24},Oxide,.041,.107);
        lamp(deck*at(Z*.251f),2,.209);
        for(float x:{-.527f,.527f})bolt(deck*at(V{x,-.143,.14}),.065,Steel);
        for(int j=0;j<2;j++)for(int k=0;k<54;k++){
            float u=(k+.5f)/54;
            float v=j?.954f:.117f;
            V p=mantle(u,v,j?.044f:.058f);
            V n=norm(mantle(u,v,.16f)-p);
            M fastener=m*aim(p,n);
            cyl(fastener,.0187,.021,Oxide,9,.003);
            if(k%4==j)cyl(fastener*at(Z*.01f),.007,.005,Black,6,0);
        }
        for(int k=0;k<16;k++){
            float u=(k+.5f)/16;
            float v=.284f+.171f*(k%3==0);
            if(s<0&&u>.207f&&u<.478f)continue;
            V p=mantle(u,v,.011f);
            M fastener=m*aim(p,norm(mantle(u,v,.16f)-p));
            ring(fastener,.041,.035,.011,Dark,18,.002);
            cyl(fastener,.034,.011,Slate,12,.002);
        }
        if(s>0){
            M plaque=m*at(mantle(.309f,.534f,.059f))*ry(.48f)*rx(-.25f)*rz(.096f);
            box(plaque,V{2.89,1.31,.049},Letters,.011,.04);
        }
        if(latched||elevated){
            // 弧形颈圈向下折回前胸，顶面有磨掉蓝漆的钢边，垫片躲在较厚一侧。
            auto bridge=[](float u,float v,float d){
                float flex=sinf(pi*u);
                float w=.186f+.236f*flex+.23f*u;
                return V{.086f+u*2.296f+.091f*v,
                        7.711f-.919f*u+.041f*flex+w*v,
                        6.193f-.263f*u+.137f*flex-v*(.178f+.214f*u)-.087f*v*v+d};
            };
            skin(m,34,7,bridge,BluePlate,.187);
            skin(m,34,6,[&](float u,float v,float d){return bridge(u,.19f+.794f*v,.018f+d);},Steel,.044);
            skin(m,34,2,[&](float u,float v,float d){return bridge(u,.129f+.039f*v,.022f+d);},Dark,.028);
            for(float u:{.121f,.287f,.717f,.889f}){
                V c=bridge(u,.29f,.031f);
                bolt(m*at(c)*ry(.34f)*rx(-.667f),.021f,Dark);
            }
        }
        if(elevated&&s<0){
            // 右胸锁孔嵌在肩座的弧形加强板内。外唇朝上，芯轴与外唇之间留出排水槽。
            M seat=aim(V{-9.131,5.219,4.568},V{-.443,.344,.854})*rz(.031f);
            auto shell=[](float u,float v,float d){
                float a=u*tau, radius=.734f+.52f*v;
                return V{1.347f*radius*cosf(a),.867f*radius*sinf(a),.269f+.061f*sinf(pi*v)-.457f*v*v-.091f*cosf(a)+d};
            };
            skin(seat,63,8,shell,BluePlate,.331,-1);
            skin(seat,63,3,[&](float u,float v,float d){return shell(u,.047f+.046f*v,d+.016f);},Slate,.041,-1);
            M disc=seat*at(V{-.071,-.076,.027})*rx(-.093f);
            cyl(disc,.911,.314,Black,64);
            M shadow=seat*at(V{0,.041,.163})*axes(X*1.388f,Y,Z);
            ring(shadow,.76,.541,.174,Black,72,.021);
            ring(disc*at(Z*.183f),.563,.437,.097,Dark,57,.014);
            ring(disc*at(Z*.213f),.507,.493,.021,Steel,57,.004);
            ball(disc*at(Z*.099f),V{.436,.461,.183},Slate,29);
            for(int k=0;k<6;k++){
                float a=tau*k/6.f+.371f;
                bolt(seat*at(shell(a/tau,.426f,.016f)),.037,Slate);
            }
        }
        if((palmDetail||heatDetail)&&s<0){
            // 左画面的三眼检修灯装在肩窝前壁，抬臂时被前臂依次遮住。
            M port=at(V{-8.713f,3.372f,6.021f})*ry(-.431f)*rx(-.376f)*rz(-.047f);
            box(port,V{1.046,.391,.334},Dark,.051,.081);
            box(port*at(Z*.171f),V{.94,.313,.093},Steel,.041,.051);
            lamp(port*at(Z*.214f),3,.14);
        }
        M trim=m*at(elevated?V{1.741,5.391,7.161}:(palmDetail||heatDetail)?V{1.957,5.706,6.731}:V{2.074,5.716,6.627})*ry(.109f)*rx(-.478f)*rz(.23f);
        if(elevated){
            // 护盖上方的六块玻璃砖由独立厚框隔开，护边反射斜上方的冷光。
            box(trim*at(Z*.036f),V{1.957,.463,.29},Black,.044,.106);
            // 相邻灯杯之间的隔片沿抛光面露出一线，反射受湿度和法线控制。
            for(int k=0;k<6;k++){
                M bezel=trim*at(V{(k-2.5f)*.281f,.013,.217});
                box(bezel,V{.277,.374,.119},Slate,.022,.059);
                box(bezel*at(Z*.041f),V{.246,.319,.073},Brass,.023,.072);
                box(bezel*at(Z*.081f),V{.231,.271,.063},Light,.029,.049);
                box(bezel*at(V{-.131,.0,.073}),V{.021,.311,.077},Steel,.009,.024);
            }
        }else if(palmDetail||heatDetail){
            // 低机位能正视六个陶瓷灯杯，各自的钢隔片在水膜下留出一条暗缝。
            box(trim*at(Z*.056f),V{1.88,.393,.271},Dark,.037,.063);
            for(int k=0;k<6;k++){
                M seat=trim*at(V{(k-2.5f)*.311f,-.013f,.177f});
                box(seat,V{.297,.339,.115},Slate,.037,.051);
                box(seat*at(Z*.019f),V{.269,.312,.081},Oxide,.029,.041);
                box(seat*at(Z*.079f),V{.246,.271,.062},Light,.024,.044);
                for(float sign:{-1.f,1.f})box(seat*at(V{.132f*sign,0,.084f}),V{.017,.243,.063},Steel,.004,.008);
            }
        }else lamp(trim,6,.241);
        // 厚棱镜包住单个灯杯，折射后的灯丝连成一条高光。两端留出镀铬压盖。
        if(!elevated&&!palmDetail&&!heatDetail)box(trim*at(Z*.164f),V{1.824,.257,.087},Light,.021,.031);
        for(float x:{-.956f,.956f}){
            M cap=trim*at(V{x,0,.136});
            box(cap,V{.091,.296,.158},Steel,.015,.021);
            for(float h:{-.081f,.081f})bolt(cap*at(V{0,h,.083}),.029,Dark);
        }
        for(int k=0;k<5;k++)box(trim*at(V{(k-2)*.312f,.019,.061}),V{.019,.243,.317},Oxide,.005);
        // 外压盖斜切进胸甲凹槽，两枚紧固件避开玻璃。
        box(trim*at(V{0,.188,.081}),V{2.04,.17,.336},Dark,.046,.067);
        box(trim*at(V{0,.143,.21}),V{1.863,.037,.08},Steel,.012,.016);
        polygon(trim*at(V{-1.079,-.038,.094}),{{-.293,-.239},{.1,-.116},{.077,.187},{-.119,.061}},.214,Slate,.018,.031);
        for(float x:{-1.229f,-1.112f})bolt(trim*at(V{x,-.083,.199}),.038,Steel);
        M corner=m*at(mantle(.006,.273,.059))*ry(.35f)*rx(-.321f)*rz(.39f);
        box(corner,V{.241,.614,.185},Slate,.031,.051);
        box(corner*at(Z*.087f),V{.182,.543,.091},Steel,.017,.034);
        for(int k=0;k<3;k++)box(corner*at(V{0,k*.129f-.129f,.142}),V{.116,.134,.029},Light,.012);
        lamp(m*at(mantle(.834f,.207f,.093f))*ry(1.076f)*rz(.066f),3,.196);
        // 三只检修盖有独立的深槽、铣削平面与铸造三角支撑，侧向扫光时逐只显形。
        for(int n=0;n<3;n++){
            float a=.493f+.096f*n;
            if(latched||elevated){
                // 在船台和迎面风浪下，护盖向前扣紧。两侧是承载铰座，夹层内侧设有避水槽。
                M seat=m*at(hull(a+.008f,.763f,elevated?-.254f:.156f))*ry(a-.493f)*rx(-.279f)*rz(-.193f);
                polygon(seat,{{-.43,-.29},{.38,-.31},{.452,-.141},{.387,.074},{.146,.343},{-.167,.374},{-.397,.164}},.431,Dark,.027,.03);
                M core=seat*at(V{0,-.021,.311});
                polygon(core*rx(-.193f),{{-.271,-.31},{.236,-.316},{.377,-.141},{.303,.158},{.169,.276},{-.176,.324},{-.327,.113}},
                        .369,BluePlate,.029,.049);
                // 盖面有平缓变曲率，窄包边在下方收拢为一道弯折的亮线。
                auto hood=[](float u,float v,float d){
                    float x=(u-.5f)*2.f;
                    float t=1.f-x*x;
                    float y=mix(.031f-.167f*t,.203f+.136f*t,v);
                    return V{x*(.21f+.033f*(1.f-v)),y,.216f+.069f*t+.163f*y-.627f*y*y+d};
                };
                M lid=core*at(V{0,.041,.019})*ry(.037f)*rx(.123f);
                skin(lid,25,16,hood,Oxide,.119);
                skin(lid,31,2,[&](float u,float v,float d){return hood(u,.001f+.046f*v,d+.012f);},Black,.034);
                skin(lid,31,2,[&](float u,float v,float d){return hood(u,.049f+.016f*v,d+.016f);},Steel,.049);
                // 沿压盖切出两道随铸件弧度收窄的侧槽，斜向刨削痕在边缘汇入滚边。
                for(float s:{0.f,1.f}){
                    auto flute=[&](float u,float v,float d){
                        float x=.061f+.019f*u+.067f*(1.f-v);
                        return hood(s>.5f?1.f-x:x,.059f+.817f*v,d);
                    };
                    skin(lid,3,15,[&](float u,float v,float d){return flute(u,v,d+.003f);},Dark,.014,s>.5f?-1.f:1.f);
                    skin(lid,2,11,[&](float u,float v,float d){return flute(.701f+.277f*u,v,d+.004f);},Oxide,.017,s>.5f?-1.f:1.f);
                }
                polygon(core*at(V{0,-.217,.247})*rx(-.721f),
                        {{-.146,-.063},{.142,-.072},{.084,.055},{-.079,.061}},.057,Silver,.014,.037);
                for(float e:{-1.f,1.f}){
                    M support=core*axes(e*X,Y,Z);
                    auto rail=support*at(V{.284,-.039,.011})*ry(.892f)*rx(-.28f);
                    polygon(rail,{{-.229,-.161},{.141,-.214},{.277,-.083},{.199,.084},{-.023,.313},{-.146,.204}},
                            .121,BluePlate,.027,.011);
                    line(rail,V{-.119,.184,.076},V{.177,-.069,.074},.019,.017,Slate);
                    line(rail,V{-.122,.19,.084},V{-.039,.114,.084},.009,.009,Brass);
                    for(int k=-1;k<=1;k++)box(support*at(V{.296,-.221,.054f+k*.091f})*rz(-.349f),V{.101,.116,.027},Slate,.012);
                    bolt(rail*at(V{.13,-.106,.069}),.022,Oxide);
                }
                continue;
            }
            M seat=m*at(hull(a,.743f,.178f))*ry(a)*rx(-.447f);
            polygon(seat,{{-.393,-.465},{.386,-.455},{.473,-.272},{.412,.103},{.181,.376},{-.311,.267},{-.459,-.057}},.579,Dark,.031,.076,true);
            M exhaust=seat*at(Z*.193f)*rx(-.073f)*ry(-.089f);
            // 多折面消光侧壁、双侧铣削斜坡和上翻的检修盖。最前端只有窄窄一道封水槽。
            lathe(exhaust,{{.412,-.154},{.391,.113},{.361,.215},{.293,.363},{.261,.393},{0,.393}},Dark,8);
            for(float d:{-1.f,1.f}){
                M ear=exhaust*axes(d*X,Y,Z);
                polygon(ear*at(V{.284,-.112,.267})*ry(.471f)*rx(.31f),{{-.127,-.211},{.107,-.227},{.156,.152},{-.033,.348},{-.123,.146}},.204,Oxide,.029,.039);
                line(ear,V{.128,-.219,.416},V{.184,.087,.501},.018,.026,Slate);
                line(ear,V{.339,-.296,.321},V{.29,-.041,.427},.037,.036,Oxide);
            }
            // 前部带圆角的铸造扁盖向下内扣，夹住下方的蓝漆楔块。上半圈有单独滚边。
            M latch=exhaust*at(V{0,.107,.411})*rx(.486f);
            auto lid=[&](float u,float v,float d){
                float a=u*tau;
                float squeeze=1.f-.21f*ease(.57f,-.93f,sinf(a));
                float radius=v*(.293f+.046f*ease(-.174f,.617f,sinf(a)));
                float x=cosf(a)*radius*squeeze;
                float y=sinf(a)*radius;
                float z=.199f-.071f*v*v-.043f*v*v*v*v+.171f*y;
                return V{x,y,z+d};
            };
            skin(latch,41,12,[&](float u,float v,float d){return lid(u,1.f-v,d);},Oxide,.172f);
            skin(latch,37,4,[&](float u,float v,float d){return lid(u,.89f-.043f*v,d+.003f);},Dark,.023f);
            skin(latch,31,4,[&](float u,float v,float d){return lid(.017f+.477f*u,.97f-.054f*v,d+.015f);},Steel,.041f);
            M wedge=exhaust*at(V{-.014,-.234,.462})*rx(.367f);
            polygon(wedge,{{-.194,-.157},{.178,-.157},{.237,-.017},{.182,.146},{.132,.204},{-.136,.204},{-.239,-.019}},.197,BluePlate,.023,.012);
            polygon(wedge*at(Z*.101f),{{-.137,-.077},{.137,-.077},{.167,-.021},{.028,.077},{-.041,.081},{-.149,-.009}},.031,Steel,.009,.007);
            for(float s:{-1.f,1.f}){
                M ear=exhaust*axes(s*X,Y,Z);
                polygon(ear*at(V{.336,-.013,.35})*ry(.897f)*rx(.13f),{{-.142,-.209},{.111,-.251},{.217,.116},{-.117,.337}},.144,Dark,.017,.021);
                line(ear,V{.226,-.09,.521},V{.289,.267,.482},.014,.016,Oxide);
                bolt(ear*at(V{.315,-.17,.476})*ry(.57f),.032,Dark);
            }
            for(int j=-2;j<=2;j++)box(seat*at(V{j*.119f,-.306,.269}),V{.036,.246,.198},Dark,.007);
        }
        if(latched){
            // 挡水板随胸甲弧度延伸到近侧压盖，长边用不等间距的沉头螺钉压紧。
            auto strip=[&](float u,float v,float d){
                float a=.374f+.491f*u;
                return hull(a,.693f-.013f*u+.049f*v,.341f+.071f*u+.057f*v+d);
            };
            skin(m,61,10,strip,BluePlate,.186f);
            skin(m,61,3,[&](float u,float v,float d){return strip(u,.76f+.146f*v,d+.019f);},Slate,.051f);
            skin(m,61,2,[&](float u,float v,float d){return strip(u,.927f+.041f*v,d+.012f);},Steel,.073f);
            for(float u:{.021f,.056f,.274f,.511f,.719f,.938f,.971f})
                bolt(m*at(strip(u,.417f,.01f))*ry(.374f+.491f*u)*rx(-.531f),.029,Dark);
        }
        for(int k=0;k<2;k++){
            float y=.19f+k*.148f;
            for(int j=0;j<7;j++){
                float a=.276f+.054f*j;
                V p=hull(a,y,.029);
                M screw=m*at(p)*ry(a)*rx(.086f);
                ring(screw,.037,.032,.013,Black,12,.003);
                cyl(screw,.032,.011,Blue,8);
            }
        }
        for(int n=0;n<7;n++){
            float y=-.8f+n*.171f;
            box(m*at(V{4.29f,y,7.269f+.044f*n})*ry(.23f)*rz(.215f),V{.61,.033,.021},Slate,.004);
        }
        // 弓形腹肋用销轴连接外铰座。刮过止挡的表面磨出两道弧形亮边。
        for(int k=0;k<3;k++){
            M rib=m*at(V{7.951f-k*1.017f,-.944f-1.559f*k,2.89f-k*.174f})*ry(.681f)*rz(-.246f);
            polygon(rib,{{-3.457,-.32},{-1.74,-.741},{1.491,-.571},{2.764,.094},{2.619,.84},{2.18,1.21},{-.126,1.38},{-2.43,1.121}},3.416,Dark,.118,.056,true);
            M pipe=rib*at(V{1.978,-.274,1.779});
            cyl(pipe,.547,.653,Dark,24);ring(pipe*at(Z*.311f),.523,.417,.196,Oxide,28);
            cyl(pipe*at(Z*.33f),.414,.109,Black,24);
            for(int j=0;j<3;j++)box(pipe*at(V{0,(j-1)*.19f,.414}),V{.68,.071,.045},Slate,.009);
            M bolt0=m*at(V{9.303f-1.165f*k,-.405f-1.51f*k,.246})*ry(1.333);
            joint(bolt0,.784,Dark);
        }
        for(int k=0;k<3;k++){
            auto stay=[&](float u,float v,float d){
                float arc=k==0?u:sinf(.5f*pi*u),bow=sinf(pi*u);
                float r=k==2?.881f:k?.703f:.41f;
                float x=mix(9.81f-.501f*k,6.813f-1.854f*k,u)+r*(v-.5f)-.136f*bow;
                float y=mix(-2.624f-1.294f*k,1.281f-1.27f*k,arc)+(k==2?1.621f:1.399f)*(v-.5f)+.141f*bow;
                float z=mix(4.723f-.051f*k,(k==0?5.126f:k==1?6.661f:7.271f),u)+(.133f+.417f*r)*bow-.231f*(v-.5f);
                return V{x,y,z+d};
            };
            skin(m,21,6,[&](float u,float v,float d){return stay(u,v,d-.211f);},Black,.416,-1);
            for(int n=0;n<3;n++){
                float u0=n==0?0:n==1?.333f:.759f;
                float u1=n==0?.328f:n==1?.754f:1.f;
                skin(m,11,7,[&](float u,float v,float d){return stay(mix(u0,u1,u),.076f+.833f*v,d-.055f+.066f*sinf(v*pi));},n==2&&k==2?Slate:Dark,.241,-1);
            }
            for(float v:{.079f,.891f}){
                skin(m,29,3,[&](float u,float b,float d){return stay(u,v+.031f*b,d-.007f);},k==2?Dark:Oxide,.078,-1);
                for(int n=0;n<11;n++){
                    float u=(.49f+n)*.09f;
                    M boltPlate=m*at(stay(u,v==.079f?.178f:.814f,.002f))*ry(.41f);
                    bolt(boltPlate,.038,Steel);
                }
            }
            M end=m*at(stay(.978,.54,.011))*ry(.163)*rz(.143);
            box(end,V{.267,1.36,.249},Steel,.041,.109);
            ring(m*at(stay(.092,.471,-.106))*ry(.567f),.341,.238,.336,Dark,24,.039);
        }
        // 肋板下缘的接缝靠斜向导光窗定位，外侧由双层防浪裙保护。
        M throat=m*at(V{6.093,-2.776,5.55})*ry(.811f)*rz(-.263f);
        polygon(throat,{{-1.31,-.362},{-1.067,-1.181},{-.672,-1.211},{.552,-.293},{1.314,.71},{1.211,1.013},{-.881,.618}},1.03,Black,.163);
        M throatLight=throat*at(V{-.83,-.531,.466})*ry(-.499)*rz(.39);
        ring(throatLight,.691,.494,.311,Steel,32);
        cyl(throatLight,.498,.26,Dark,36,.061);
        for(int n=-2;n<=2;n++)box(throatLight*at(V{0,n*.164f,.14}),V{.682f-.072f*abs(n),.129,.017},n==2||n== -2?Brass:s>0?Light:Oxide,.009);
        // 厚合金包边沿着迎浪面收腰，朝外的一面镀镍，里面是给检修肋板让位的止口。
        if(s>0){
            auto lip=[&](float u,float v,float d){
                float x=3.891f+5.736f*u-.628f*v;
                float y=-1.346f+.923f*u+.391f*u*u+(.381f+.217f*u)*v;
                float z=7.571f-.396f*u-1.477f*u*u-.677f*v+.311f*sinf(pi*v);
                return V{x+.311f*d,y+d*(-.89f+.33f*v),z+d*.681f};
            };
            skin(m,27,7,lip,Steel,.32);
            for(int j=0;j<2;j++)skin(m,27,3,[&](float u,float v,float d){return lip(u,.33f*j+.063f+.146f*v,.052f+d);},j?Black:Oxide,.069);
            for(int j=0;j<21;j++)bolt(m*at(lip((j+.491f)/21,.286f,.036f))*rx(.944f),.034f,Dark);
        }
        M side=m*at(V{10.62,3.94,.34})*ry(pi/2);
        cyl(side,3.2,2.84,Black,36);
        ring(side*at(Z*1.19f),3.24,2.39,.59,Steel,56);
        ring(side*at(Z*1.5f),3.06,2.71,.4,Dark,50);
        for(int n=0;n<6;n++){
            float h=.26f*n;
            hose(m,V{5.5f+h,3,-4.51},V{8.6f+h,5.1f,-6},V{11.9f,6.f,0},V{13.9f,2.5f-h,0},.124,n%2?Steel:Rubber);
        }
    }
    // 中缝沿两侧板的弧长递减，根部嵌进涡轮外圈，肩端由两道铣槽贴合喉甲下边缘。
    for(float side:{-1.f,1.f}){
        M mirror=axes(X*side,Y,Z);
        auto breast=[&](float u,float v,float d){
            float arc=v*(1.f-v);
            float x=.014f+u*(.793f+.084f*arc+.137f*v);
            float y=mix(3.081f-.081f*u*u,6.946f-.476f*u,v);
            float lift=.528f-.084f*v+.033f*ease(.255f,.056f,v)+.043f*(1.f-u*u);
            float z=(7.88f-.068f*(y-1.19f)*(y-1.19f))-.036f*x*x+lift;
            z-=.052f*ease(.966f,1.f,u);
            return V{x,y,z+d};
        };
        skin(mirror,21,43,breast,BluePlate,.181f);
        skin(mirror,2,39,[&](float u,float v,float d){return breast(.009f+.013f*u,v,d+.005f);},Dark,.031f);
        skin(mirror,6,42,[&](float u,float v,float d){return breast( .839f+.093f*u,.061f+.89f*v,d+.027f);},Red,.056f);
        skin(mirror,2,37,[&](float u,float v,float d){return breast(.907f+.017f*u,.061f+.889f*v,d+.025f);},Slate,.051f);
        skin(mirror,11,3,[&](float u,float v,float d){return breast(.81f*u,.126f-.053f*u*u+.0041f*v,d+.014f);},Dark,.043f);
        skin(mirror,6,3,[&](float u,float v,float d){return breast(.514f+.384f*u,.391f-.083f*u+.004f*v,d+.016f);},Dark,.029f);
        for(int i=0;i<14;i++){
            float v=.097f+.0582f*i;
            V a=breast(.957f,v,.036f);
            V axis=norm(V{.727f,.33f+.31f*v,1});
            M lock=mirror*aim(a,axis);
            cyl(lock,.034,.024,Dark,12,.005);
            bolt(lock*at(Z*.017f),.021,Oxide);
        }
    }
    // 弧形护罩贴合外圈，内缘遮住安装螺丝，外缘与左右大板相切。
    for(float s:{-1.f,1.f}){
        M side=axes(X*s,Y,Z);
        auto shroud=[&](float u,float v,float w){
            float a=u*1.937f;
            float fall=sinf(pi*.971f*u);
            float r=3.621f+v*(.366f+.478f*fall);
            V p={r*sinf(a),r*cosf(a)-.667f,0};
            float zBase=.091f+(7.803f-.067f*(p.y-1.19f)*(p.y-1.19f))*sqrtf(1.f-p.x*p.x/165.f);
            float zIn=8.112f+.379f*cosf(a);
            p.z=mix(zIn,zBase+.073f,v*v*(2.16f-1.16f*v))+.077f*fall;
            return p+V{.411f*sinf(a),.411f*cosf(a),.912f}*w;
        };
        // 护罩弧顶的钢质折边在刮光下形成一条连续的细线，暗侧能透出风扇轮廓。
        skin(side,81,5,[&](float u,float v,float w){
            return shroud(.827f*u,.007f+.031f*v,.053f+w+.017f*sinf(v*pi));
        },Steel,.077);
        for(int k=0;k<4;k++){
            float a=k*.25f;
            skin(side,17,16,[&](float u,float v,float w){return shroud(a+.249f*u,v,w);},k==2?Blue:BluePlate,.127);
            skin(side,17,2,[&](float u,float v,float w){return shroud(a+.249f*u,.043f+.051f*v,w+.028f);},k==3?Steel:Slate,.049);
            for(int j=0;j<11;j++){
                float param=a+(j+.5f)*.02267f;
                V p=shroud(param,.149f,.019f);
                M anchor=side*aim(p,shroud(param,.149f,.178f)-p);
                cyl(anchor,.017,.016,Oxide,8,.002);
            }
        }
    }
    // 高于前胸的喉甲有横折棱，铸面朝向前上方，两侧收为拱形。
    // 两侧弧形领甲从颈圈向前收拢；中央折线贯穿排气格栅，是相邻两块铸钢的对接面。
    for(float side:{-1.f,1.f}){
        M mirror=axes(X*side,Y,Z);
        auto throat=[&](float u,float v,float d){
            float x=(3.9f+.37f*(1.f-v))*u;
            float bottom=6.159f+.307f*(1.f-ease(.021f,.533f,u))+.223f*ease(.713f,1.f,u);
            float top=8.023f-.609f*ramp(.004f,.376f,u)-.163f*u+.151f*ease(.771f,1.f,u);
            float y=mix(bottom,top,v);
            float shell=(7.88f-.068f*(y-1.19f)*(y-1.19f))*sqrtf(1.f-.00711f*x*x);
            float root=shell+.569f-.057f*x-.316f*ease(.416f,2.547f,x);
            float z=mix(root,5.941f-.144f*x+.081f*sinf(5.861f*u),v*v)+.033f*sinf(pi*v);
            return V{x+.277f*d,y+.31f*d,z+d};
        };
        skin(mirror,39,14,throat,BluePlate,.179f);
        for(float u0:{.327f,.519f,.812f}){
            auto groove=[&](float u,float v,float d){
                float track=u0+.072f*sinf(pi*v)+.071f*(v-.5f);
                return throat(track+.0073f*u,v,d);
            };
            skin(mirror,3,22,[&](float u,float v,float d){return groove(u,v,d+.009f);},Black,.035f);
            skin(mirror,2,22,[&](float u,float v,float d){return groove(1.01f+.386f*u,v,d+.012f);},Oxide,.044f);
        }
        for(int j=0;j<23;j++){
            float u=(.5f+j)/23.f;
            V point=throat(u,.083f,.017f);
            M shoe=mirror*aim(point,norm(V{.33,.66,1}));
            cyl(shoe,.018,.023,Dark,8,.003);
            cyl(shoe*at(Z*.013f),.008,.005,Oxide,6,.001);
        }
        // 格栅的外边与热端有错台，隔热夹层下保留细窄的银边。
        auto grille=[&](float u,float v,float d){
            float x=.051f+u*mix(.227f,.117f,v);
            float y=.491f+.123f*u+.369f*v-.096f*u*v;
            return throat(x,y,d);
        };
        skin(mirror,13,7,[&](float u,float v,float d){return grille(u,v,d+.021f);},Slate,.091f);
        for(int j=0;j<4;j++){
            float t=.074f+.241f*j;
            skin(mirror,5,11,[&](float u,float v,float d){
                return grille(t+.149f*u,.114f+.791f*v,d+.027f+.041f*u);
            },Black,.033f);
            skin(mirror,2,11,[&](float u,float v,float d){
                return grille(t+.146f+.027f*u,.104f+.801f*v,d+.067f);
            },Oxide,.064f);
        }
        for(float y:{.024f,.963f})
            skin(mirror,17,3,[&](float u,float v,float d){return grille(u,y+.027f*v,.036f+d);},Steel,.027f);
        for(float x:{.414f,.454f})skin(mirror,4,4,[&](float u,float v,float d){
            return throat(x+.023f*u,.61f+.046f*v,.012f+d);
        },Red,.024f);
        M cheek=axes(X*side,Y,Z);
        for(int j=0;j<2;j++){
            skin(cheek,46,3,[&](float u,float v,float w){
                float a=.209f+u*1.338f;
                float h=6.857f+.834f*j-.411f*u+.269f*sinf(u*3.556f)+v*(.631f-.227f*j);
                float r=4.393f-.464f*j-.97f*v+1.467f*u+1.218f*powf(1-u,3);
                return V{(r+w)*sinf(a),h,(r+w)*cosf(a)+.47f};
            },j?Slate:BluePlate,.183);
        }
    }
}
void Model::core(){
    bone=Chest;
    M m=at(V{0,-.614,7.071})*rx(.102);
    cyl(m*at(-Z*1.587f),4.469,2.838,Dark,96,.226);
    lathe(m,{{4.72,-1.04},{4.67,-.12},{4.386,1.01},{4.29,1.108},{3.76,1.108},{3.64,.996},{3.42,.228},{3.4,-.04}},Blue,112);
    ring(m*at(Z*1.115f),4.31,4.205,.116,Dark,112,.018);
    ring(m*at(Z*1.131f),3.824,3.666,.116,Dark,112,.017);
    ring(m*at(Z*1.158f),3.681,3.63,.071,Brass,112,.012);
    bolts(m*at(Z*1.124f),4.082,64,.054,Slate);
    for(int j=0;j<32;j++){
        M r=m*rz(j*tau/32);
        lathe(r,{{4.682,-.2},{4.68,-.044},{4.41,1.023},{4.28,1.114},{3.99,1.114},{3.976,1.07}},j%4?Blue:Dark,5,.005,.19);
        lathe(r,{{4.57,.53},{4.543,.64}},Red,5,.005,.19);
        box(r*at(V{.34,3.625,.726})*rx(.23),V{.132,.138,.792},Steel,.019);
        cyl(r*at(V{.575,3.87,1.12}),.081,.055,j%8==0?Steel:Dark,10,0);
    }
    cyl(m*at(Z*.018f),3.55,.1,Hot,112);
    for(int i=0;i<36;i++){
        M ringPart=m*rz(tau*i/36);
        lathe(ringPart,{{3.389,.244},{3.44,.936},{3.411,.984},{3.302,.977},{3.121,.731},{3.083,.284}},i%4?Oxide:Steel,5,.001,.163);
        for(int j=0;j<3;j++)box(ringPart*rz(.027f+j*.049f)*at(V{3.258,0,.939})*ry(-.721),V{.171,.069,.021},Black,.006);
        bolt(ringPart*rz(.087f)*at(V{3.649,0,1.227}),.029,Dark);
    }
    for(float r:{1.7f,2.22f,2.76f,3.25f})ring(m*at(Z*.13f),r,r-.036,.077,Fire,96,.008);
    ring(m*at(Z*.246f),3.486,3.268,.182,Fire,96);
    if(heatDetail){
        // 从正面近看，辐条和耐热衬片有自己的厚度。把固定架向后压，让叶片能在衬片前方通过。
        for(int j=0;j<36;j++){
            M seat=m*rz(tau*j/36);
            lathe(seat,{{3.19,.108},{3.113,.164},{3.031,.162},{2.976,.103}},Oxide,8,.003f,.169f);
            for(int k=0;k<3;k++){
                float a=.018f+k*.054f;
                M tab=seat*rz(a)*at(V{3.097,0,.167});
                box(tab,V{.141,.044,.017},Dark,.004,.014);
                bolt(tab*at(V{.011,0,.014}),.019,Steel);
            }
        }
        // 静止的热面压在涡轮后方。细小的折边只遮住自身背向炉口的一侧。
        for(float d:{1.661f,2.134f,2.483f,2.953f}){
            ring(m*at(Z*.106f),d,d-.013f,.041,Oxide,164,.004f);
        }
    }
    // 伸缩隔热套筒与叶片同轴。过闸前缩进固定外壳，升温后沿炉壁的滑轨推出一道被雨浇暗的护唇。
    bone=Cowl;
    size_t frontCollar=verts.size();
    lathe(m,{{3.575,.376},{3.537,1.761},{3.659,1.99},{3.743,2.21},{3.607,2.313},{3.317,2.313},{3.479,2.257},{3.487,.379}},Dark,120);
    ring(m*at(Z*2.339f),3.598,3.39,.079,Slate,120,.019);
    ring(m*at(Z*2.319f),3.382,3.266,.048,Brass,120,.014);
    for(int j=0;j<32;j++){
        M frame=m*rz(tau*j/32);
        // 外层有独立保持板，内壁的耐热条窄于支承片，隔断连成整圈的光带。
        lathe(frame,{{3.469,1.12},{3.561,1.244},{3.791,1.39},{3.783,2.067},{3.651,2.347},{3.513,2.364}},j%4==0?Dark:Blue,7,.005,.188);
        lathe(frame,{{3.491,1.677},{3.344,1.813},{3.301,2.077},{3.273,2.261}},j%8==0?Steel:Oxide,6,.026,.151);
        bolt(frame*rz(.1f)*at(V{3.47,0,2.383}),.049f,Dark);
        for(int l=0;l<3;l++)box(frame*rz(.05f+.046f*l)*at(V{3.319,0,2.049}),V{.061,.079,.277},Black,.012);
    }
    if(elevated){
        // 仰视时炉前的隔水罩遮去内圈。外套沿轴向分成三十二块，暗缝和磨亮的上边保持同心。
        lathe(m,{{3.54,2.186},{3.613,2.414},{3.434,3.103},{3.347,3.21},{3.181,3.21},
                 {3.074,3.162},{3.014,3.01},{3.096,2.774},{3.246,2.311},{3.219,2.09}},Dark,128);
        ring(m*at(Z*3.21f),3.303,3.181,.065,Slate,128,.016);
        ring(m*at(Z*3.216f),3.18,3.127,.058,Oxide,128,.019);
        ring(m*at(Z*3.163f),3.377,3.336,.061,Steel,128,.009);
        for(int j=0;j<32;j++){
            M casing=m*rz(float(j)*tau/32);
            lathe(casing,{{3.691,2.121},{3.711,2.349},{3.541,2.974},{3.462,3.107},{3.399,3.159}},j%4?Blue:Slate,6,.007,.181);
            lathe(casing,{{3.495,3.067},{3.451,3.139},{3.415,3.173}},Steel,5,.011,.164);
            lathe(casing,{{3.297,2.184},{3.191,2.419},{3.061,2.681},{3.011,2.944}},j%3?Oxide:Black,5,.019,.167);
            M lug=casing*rz(.094f);
            box(lug*at(V{3.613,0,2.681})*ry(-.283),V{.071,.071,.517},Dark,.017);
            bolt(lug*at(V{3.271,0,3.241}),.041f,Dark);
        }
    }
    if(latched){
        // 离开机库前，导流罩的前唇还没有完全回缩。细薄的磨亮钢圈遮住炉底的一部分，斜侧面可见厚度。
        lathe(m,{{3.631,2.014},{3.562,2.197},{3.494,3.274},{3.447,3.407},{3.373,3.477},
                 {3.297,3.477},{3.244,3.401},{3.261,2.761},{3.256,2.039}},Dark,128);
        ring(m*at(Z*3.447f),3.406,3.331,.089,Steel,128,.018);
        ring(m*at(Z*3.46f),3.316,3.267,.061,Oxide,128,.008);
        for(int j=0;j<24;j++){
            M latch=m*rz(float(j)*tau/24);
            lathe(latch,{{3.711,2.326},{3.76,2.413},{3.584,3.186},{3.536,3.224}},BluePlate,9,.009,.254);
            box(latch*rz(.016f)*at(V{3.657,0,2.913})*ry(-.233),V{.062,.121,.713},Black,.011,.11);
        }
        for(int j=0;j<48;j++){
            M rib=m*rz(float(j)*tau/48);
            lathe(rib,{{3.773,2.094},{3.732,2.251},{3.572,2.831},{3.496,3.323},{3.415,3.391}},j%4?Blue:Slate,4,.003,.126);
            box(rib*rz(.063f)*at(V{3.691,0,2.544})*ry(-.261),V{.057,.227,.476},Dark,.011);
            bolt(rib*rz(.063f)*at(V{3.604,0,2.876})*ry(1.37f),.036,Steel);
        }
    }
    if(palmDetail){
        // 隔热套内的分段耐热砖沿轴向插入。托条压在侧缘，砖片的内端压低以避过转子外缘。
        for(int k=0;k<17;k++){
            M slot=m*rz((k+.21f)*tau/17.f);
            auto shoe=[](float u,float v,float d){
                float a=(u-.5f)*.274f+.063f*v-.053f*sinf(pi*v);
                float r=3.406f-.093f*v-.037f*sinf(pi*v)-d;
                float z=1.031f+.887f*v+.123f*sinf(pi*u)*(.37f+v*.63f);
                return V{r*cosf(a),r*sinf(a),z};
            };
            skin(slot,13,9,shoe,Enamel,.052f,-1);
            skin(slot,3,9,[&](float u,float v,float d){return shoe(.891f+.066f*u,v,d+.017f);},Oxide,.037f,-1);
            lathe(slot*rz(.151f),{{3.334f,1.237f},{3.261f,1.373f},{3.267f,1.971f},{3.396f,2.137f}},Black,5,.017,.046);
        }
        // 贴近机体时能看见隔热套迎风一侧的斜切口。套筒根部仍包在同轴的固定止口中。
        // 沿炉轴连续加深开口，法线用该变形雅可比的逆转置处理，防止斜切处的湿边失真。
        M inv=simd_inverse(m);
        for(size_t k=frontCollar;k<verts.size();++k){
            auto& vertex=verts[k];
            V p=pt(inv,v(vertex.pos)),n=dir(inv,v(vertex.normal));
            float u=sat((p.z-.51f)/1.749f);
            float blend=u*u*(3.f-2.f*u);
            float slope=.109f*p.x+.493f;
            float ds=6.f*u*(1.f-u)/1.749f;
            p.z+=slope*blend;
            n.z/=1.f+slope*ds;
            n.x-=.109f*blend*n.z;
            vertex.pos=q(pt(m,p),vertex.pos.w);
            vertex.normal=q(norm(dir(m,n)),vertex.normal.w);
        }
    }
    // 十三片曲面叶片嵌套在静止轮圈中，叶尖保留弧形的余热间隙。
    bone=Fan;
    for(int j=0;j<13;j++){
        M r=rz(j*tau/13);
        skin(r,5,26,[&](float u,float v,float w){
            // 收窄叶根，中段卷曲后挡住外环的一小段高温面。
            float a=.042f*v+.093f*v*v-.087f*sinf(v*pi)+u*(.084f+.019f*v);
            float l=1.04f+v*2.33f;
            return V{l*sinf(a),l*cosf(a),.55f-.208f*v+.113f*u+w};
        },Dark,.113);
        patch(r,2,24,[&](float u,float v){
            float a=.042f*v+.093f*v*v-.087f*sinf(v*pi)+u*.011f;
            float l=1.04f+v*2.31f;return V{l*sinf(a),l*cosf(a),.561f-.208f*v};
        },Fire);
        M f=r*at(Y*.871f+Z*1.109f)*rz(-.476f);
        box(f,V{.081,.413,.197},Oxide,.017);
        bolt(f*at(Z*.102f+Y*.096f),.039,Steel);
    }
    cyl(at(Z*.586f),1.34,.776,Dark,64,.083);
    ring(at(Z*1.027f),1.23,1.047,.198,Brass,64);
    ring(at(Z*1.026f),1.046,.926,.205,Red,64);
    cyl(at(Z*1.026f),.935,.119,Hot,64);
    lathe(I,{{.781,1.038},{.761,1.164},{.719,1.183},{.676,1.033}},Oxide,68);
    for(int i=0;i<22;i++){
        M ringPart=rz(tau*i/22);
        lathe(ringPart,{{.744,1.11},{.696,1.196},{.519,1.236},{.465,1.123},{.461,.988}},i%3?Dark:Oxide,5,.013,.254);
        bolt(ringPart*rz(.132f)*at(V{.629,0,1.222}),.017,Steel);
        if(i%2==0)box(ringPart*at(V{.43,.047,1.173})*rz(.161f),V{.219,.027,.066},Oxide,.006);
    }
    ring(at(Z*1.151f),.458,.413,.166,Brass,64,.013);
    ball(at(Z*1.037f),V{.406,.406,.119},Hot,40);
    ring(at(Z*1.155f),.276,.264,.031,Fire,54,.004);
    if(heatDetail){
        // 窥视孔沿周向有独立的小型压环和隔热片，明暗变化随叶毂转动。
        lathe(I,{{.451,1.16},{.436,1.234},{.396,1.246},{.381,1.219},{.38,1.128}},Oxide,104);
        ring(at(Z*1.203f),.377,.351,.073,Dark,104,.012f);
        ring(at(Z*1.181f),.349,.341,.037,Brass,104,.003f);
        ring(at(Z*1.159f),.294,.278,.017,Oxide,92,.004f);
        for(int j=0;j<22;j++){
            M pad=rz(tau*j/22.f);
            lathe(pad,{{.961,1.153},{.913,1.217},{.868,1.21},{.846,1.143}},Slate,9,.041f,.241f);
            M cleat=pad*rz(.146f)*at(V{.896,0.,1.218f});
            ring(cleat,.041f,.021f,.037f,Black,10,.004f);
            bolt(cleat,.029f,Oxide);
            if(j%2==0){
                M seat=pad*rz(.127f)*at(V{.411,0.,1.238});
                bolt(seat,.021,Steel);
            }
        }
    }
    bolts(at(Z*1.13f),1.156,28,.047);
}
void Model::back(){
    bone=Chest;
    // 颈后垂直尾板与两侧展开的散热翼形成远景中最主要的剪影。
    M fin=at(V{0,6.93,-4.169})*rx(-.083);
    // 海面横风转向后调高背部导流板，航灯随上缘移动。
    if(elevated)fin=at(V{0,8.337,-4.143})*rx(.057)*axes(X*1.134f,Y,Z);
    // 海上正视保持尾板上沿与面镜平行，安装孔、排气齿和航灯保持原装配相对位置。
    if(headwind)fin=at(V{2.17,6.951,-4.127})*rx(.016)*rz(.133f)*axes(X*1.064f,Y,Z);
    polygon(fin,{{-1.26,-6.1},{1.26,-6.1},{2.663,1.42},{3.011,8.46},{.31,8.012},{-3.011,8.46},{-2.663,1.42}},1.088,Blue,.123,0,true);
    polygon(fin*at(-Z*.668f)*ry(pi),{{-.59,-6},{.59,-6},{1.89,4.12},{1.36,8.04},{-1.36,8.04},{-1.89,4.12}},.91,Slate,.076,.08,true);
    box(fin*at(V{0,.64,-1.16}),V{.289,11.93,.12},Red,.02);
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        M flap=headwind?fin*m:m*fin;
        cyl(flap*at(V{2.722,8.161,.584}),.096,.15,s<0?NavG:NavR,14);
        M upright=flap*at(V{2.875,4.421,.592})*rz(-.051f);
        box(upright,V{.157,7.928,.242},Oxide,.051);
        box(upright*at(V{.067,-.074,.078}),V{.032,7.762,.137},Brass,.014);
        box(upright*at(V{-.163,-.07,.081}),V{.041,7.41,.067},Dark,.012);
        for(int j=0;j<31;j++)bolt(upright*at(V{0,j*.236f-3.68f,.122}),.027,Steel);
        polygon(flap*at(V{2.431,1.771,.551}),{{-.731,-1.559},{.696,-1.439},{.724,.313},{.449,1.541},{.129,1.707},{-.361,.937}},.461,Dark,.037,.041,true);
        for(int j=0;j<7;j++)box(flap*at(V{2.727,1.861f+j*.157f,.814})*rz(-.286f),V{.466,.069,.081},Steel,.019);
        // 脊鳍根部的三角加强件夹着一座内凹的排热口，铜色边缘接住背后的检修灯。
        M spur=flap*at(V{2.361,3.747,.667})*ry(.331f)*rz(-.148f);
        polygon(spur,{{-.876,-1.921},{.813,-1.06},{.611,1.26},{-.279,.904},{-.583,.361}},.581,Oxide,.043,.08,true);
        polygon(spur*at(Z*.337f),{{-.61,-1.413},{.691,-.877},{.527,1.115},{-.181,.784},{-.53,.331}},.094,Black,.041);
        for(int j=0;j<10;j++){
            M vane=spur*at(V{.116,-.779f+j*.146f,.407})*rz(.287f)*rx(.477f);
            box(vane,V{.913,.087,.136},j%3==0?Steel:Brass,.017);
            for(int end:{-1,1})cyl(vane*at(V{end*.341f,0,.069}),.026,.012,Dark,6,.002);
        }
        if(elevated&&s<0){
            M port=flap*at(V{2.024,4.599,.93})*ry(.41f);
            box(port,V{.37,.213,.261},Dark,.041,.04);
            for(float x:{-.081f,.083f})cyl(port*at(V{x,0,.136}),.051,.049,NavR,11,.011);
        }
        M support=flap*at(V{1.246,4.413,.659})*ry(.613f)*rz(.037f);
        box(support,V{1.59,.611,.633},BluePlate,.041,.039);
        box(support*at(Z*.328f),V{1.251,.461,.051},Brass,.019);
        for(float x:{-.47f,.47f})bolt(support*at(V{x,0,.379}),.064,Dark);
        M panel=m*at(V{3.871,1.08,-5.691})*ry(pi-.26f)*rz(.101);
        size_t vent=verts.size();
        polygon(panel,{{-2.81,-4.93},{1.83,-6.1},{2.678,3.79},{1.69,6.21},{-1.74,5.22},{-2.95,3.45}},2.94,Blue,.17,.06,true);
        // 原片后背散热口具有圆头铜边和叶片深槽，内外壁分别做曲面。
        auto ventShell=[&](float r,float z,float d,int mat){
            for(float side:{-1.f,1.f}){
                M cap=panel*at(V{0,side*2.838f,z})*rz(side>0?0:pi);
                lathe(cap,{{0,-d},{r-.164f,-d},{r,-d+.119f},{r,-.126f},{r-.077f,-.018f},{r-.151f,0},{0,0}},mat,38,0,pi);
            }
            box(panel*at(Z*(z-d*.5f)),V{2*r,5.692f,d},mat,.096);
        };
        ventShell(1.918,2.236,1.328,Dark);
        ventShell(1.678,2.568,.636,Brass);
        ventShell(1.546,2.597,.633,Black);
        for(int j=0;j<14;j++){
            float h=(j-6.5f)*.594f;
            float w=2*sqrtf(1.41f*1.41f-powf(max(0.f,fabsf(h)-2.764f),2));
            M blade=panel*at(V{0,h,2.672})*rx(-.426f);
            box(blade,V{w,.191,.513},Dark,.041,.077);
            box(blade*at(V{0,.038,.238}),V{w-.071f,.094,.053},j%4==0?Brass:Steel,.015);
            for(int n=-2;n<=2;n++)box(blade*at(V{w*n*.151f,.123,-.18}),V{.043,.441,.053},Black,.01);
        }
        for(float u:{-1.f,1.f}){
            rod(panel,V{1.445f*u,-2.764,2.771},V{1.445f*u,2.764,2.771},.061,Steel);
            for(int n=0;n<10;n++)bolt(panel*at(V{1.598f*u,-2.63f+.581f*n,2.597}),.06,Steel);
        }
        lamp(panel*at(V{0,-4.61,1.67}),4,.166);
        fit(vent,headwind?V{.684,.884,1}:V{.73,.913,1},pt(panel));
        for(int j=0;j<4;j++){
            float x=1.32f+j*.41f;
            hose(m,V{x,6,-4.55},V{x,1.55,-10.4},V{.75,-1.71,-7.27},V{1.25,-6,-3.8},.176,j==2?Brass:Rubber,26);
        }
    }
    for(int j=0;j<8;j++)box(at(V{0,1.05f-j*.86f,-6.17}),V{2.31,.62,1.01},Slate,.127,.27);
}
void Model::waist(){
    bone=Spine;
    cyl(rx(-pi/2),4.32,11.02,Dark,36);
    for(int j=0;j<7;j++){
        float k=j/6.f;
        ring(at(Y*(4.26f-1.346f*j))*rx(-pi/2),5.986f-.891f*k,4.25,1.18,j%2?Slate:Black,36);
        M m=at(V{0,4.24f-1.346f*j,-5.13f+k})*ry(pi);
        box(m,V{2.67,1.13,.82},Steel,.087,.329);
        box(m*at(Z*.455f),V{1.86,.46,.15},Black,.02);
    }
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        for(int k=0;k<3;k++){
            M ab=m*at(V{2.68f-.24f*k,3.33f-k*2.87f,5.23f-.31f*k})*ry(.41)*rz(.116);
            polygon(ab,{{-2.04,-2.12},{.41,-1.92},{2.46,-.49},{2.84,1.57},{-1.87,2.22}},1.571,k==0?Slate:Blue,.098,.084,true);
            box(ab*at(V{1.386,.419,.811}),V{.76,.17,.106},Warning,.009);
            // 正面照明很低，在腹甲的外侧留出悬挂裙片的销轴、推杆和排水槽。
            polygon(ab*at(Z*.818f),{{-.948,-1.713},{.117,-1.644},{2.348,-.212},{2.564,1.314},{1.586,1.391},{1.014,-.041},{-.924,-1.101}},.193,Dark,.044,.011);
            M seat=ab*at(V{1.906,.411,.951})*ry(.19f);
            ring(seat,.491,.366,.191,Oxide,24);
            cyl(seat*at(Z*.048f),.343,.25,Steel,10);
            cyl(seat*at(Z*.177f),.212,.06,Black,6);
            line(ab,V{-.893,-1.437,.981},V{1.628,.142,.981},.27,.22,Steel);
            line(ab,V{.22,-1.56,.89},V{1.951,-.471,.89},.123,.163,Oxide);
            for(int t=0;t<4;t++){
                M slot=ab*at(V{-.731f+.314f*t,.022f+.163f*t,.791f})*rz(.437f);
                box(slot,V{.166,.836,.081},Black,.027,.034);
                rod(slot,V{.079,-.319,.057},V{.079,.35,.057},.029,Steel,7);
            }
            M side=m*at(V{5.226f-.28f*k,3.93f-k*2.93f,1.87})*ry(1.12)*rz(-.281);
            box(side,V{4.65,2.86,1.25},Blue,.098,.55);
        }
        // 侧腹随腰节一起运动，每片腹甲下沿都有防止海水倒灌的沉边。
        for(int k=0;k<4;k++){
            M flank=m*at(V{4.493f-.173f*k,2.76f-1.801f*k,4.576f-.169f*k})*ry(.752f)*rz(-.126f+.051f*k);
            auto scute=[&](float u,float v,float d){
                float x=u*3.321f-1.523f-.141f*v;
                float y=-.791f+1.921f*v+.263f*sinf(pi*u)-.346f*u;
                float z=.176f+.661f*sinf(u*2.126f+.461f)-.164f*v+d;
                return V{x,y,z};
            };
            skin(flank,15,8,scute,k==0?Dark:Slate,.517);
            skin(flank,15,5,[&](float u,float v,float d){return scute(.023f+.957f*u,.049f+.146f*v,.051f+d);},Black,.093);
            skin(flank,11,5,[&](float u,float v,float d){return scute(.129f+.71f*u,.23f+.681f*v,.071f+d);},k?Blue:Dark,.091);
            for(int n=0;n<19;n++)bolt(flank*at(scute(.049f+.05f*n,.17,.083)),.033,Steel);
            for(int h=0;h<5;h++){
                float u=.176f+h*.074f;
                V left=scute(u,.683f,.084f),right=scute(u+.048f,.678f,.084f);
                line(flank,left,right,.096,.044,h%2?Oxide:Steel);
            }
            M pivot=flank*at(scute(.661,.53,.059))*ry(.331f);
            ring(pivot,.116,.071,.237,Dark,12);
            cyl(pivot*at(Z*.116f),.064,.067,k<2?Light:Brass,12,.017);
        }
        for(int j=0;j<4;j++){
            V a=V{3.49f+j*.515f,3.79f,-3.3f},b=V{2.11f+j*.587f,-5.6f,-3.04f};
            rod(m,a,b,.216,Silver);rod(m,a,mix(a,b,.53f),.327,Black);
        }
    }
    // 前屈时让中梁的上端沿腰甲内侧缩回，避免从下缘穿进炉底发光面。
    size_t beamStart=verts.size();
    polygon(at(Z*6.022f)*rx(.125),{{-.33,-3.147},{.33,-3.147},{1.12,3.46},{1.15,5.71},{-1.15,5.71},{-1.12,3.46}},1.56,Blue,.109);
    // 海上仰视时可见一条抛光的腹部中梁。三段盖板在腰部俯仰时各自带出镜面高光。
    M keel=at(Z*6.022f)*rx(.125f);
    polygon(keel*at(Z*.801f),{{-.246,-2.971},{.246,-2.971},{.899,3.471},{.887,5.251},{-.887,5.251},{-.899,3.471}},.151,Black,.043);
    for(int k=0;k<3;k++){
        float w=.79f-.169f*k;
        M guard=keel*at(V{0,3.726f-k*2.431f,.923})*rx(.071f*k-.073f);
        polygon(guard,{{-w+.192f,-1.257},{w-.192f,-1.257},{w,1.167},{w-.115f,1.279},{-w+.115f,1.279},{-w,1.167}},.319,Steel,.071,.02);
        box(guard*at(Z*.152f),V{.158,2.307,.058},Red,.015);
        for(float s:{-1.f,1.f}){
            bolt(guard*at(V{s*(w-.153f),.933,.174}),.089,Slate);
            line(guard,V{s*(w-.26f),-1.031,.163},V{s*(w-.129f),.571,.163},.089,.061,Oxide);
        }
    }
    if(heatDetail)fit(beamStart,V{1,.721f,.917f},V{0,-.537,4.41});
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        // 露在壳外的两组球铰连接中央护梁和侧向滑轨，旁边的软管保留弯曲余量。
        V a={1.09,-3.746,6.161},b={1.846,3.686,6.577};
        M ram=m*aim(a,b-a,Z);
        cyl(ram*at(Z*3.737f),.191,7.419,Piston,18);
        cyl(ram*at(Z*1.676f),.307,3.591,Dark,20);
        for(float h:{.173f,.531f,2.83f,3.261f,3.479f,6.984f})
            ring(ram*at(Z*h),.336,.17,.107,Oxide,20);
        for(V p:{a,b}){
            M socket=m*at(p)*ry(.33f);
            box(socket,V{.941,1.178,.667},Slate,.107,.254);
            ring(socket*at(Z*.333f),.443,.338,.218,Steel,20);
            cyl(socket*at(Z*.369f),.313,.202,Oxide,8);
        }
        for(int k=0;k<3;k++){
            float x=4.222f+.274f*k;
            hose(m,V{x+.865f,4.934,2.41},V{x+1.546f,.871,4.86},V{x,-3.233,5.01},V{x-1.316f,-4.33,3.417},.128,k==0?Steel:Rubber,21);
        }
    }
    bone=Hips;
    ball(I,V{6.75,3.64,4.85},Dark,36);
    // 环绕仰角能看到腰盘的接缝。铰座后方由六片搭接护板挡住，留出左右髋轴转动间隙。
    for(float s:{-1.f,1.f}){
        M side=axes(X*s,Y,Z);
        for(int k=0;k<3;k++){
            auto lip=[&](float u,float v,float d){
                float a=.573f+u*1.477f;
                float radius=6.551f+.213f*k+.34f*cosf(2.62f*v)+d;
                return V{radius*sinf(a),1.343f*k+1.64f*v+1.141f*sinf(a),radius*.853f*cosf(a)};
            };
            skin(side,24,6,lip,k?Dark:Slate,.433);
            skin(side,24,3,[&](float u,float v,float d){return lip(u,.013f+.124f*v,d+.026f);},Steel,.086);
            for(int j=0;j<7;j++){
                float u=.057f+.141f*j;
                bolt(side*at(lip(u,.431,.051))*ry(.573f+u*1.477f),.097f,Oxide);
            }
        }
        M skirt=side*at(V{4.67,1.661,4.17})*ry(.396)*rz(.381);
        polygon(skirt,{{-3.033,-1.629},{.951,-2.101},{3.799,.371},{3.917,1.161},{-3.07,1.131}},2.471,BluePlate,.119,.058,true);
        line(skirt,V{-2.419,-1.551,1.267},V{.691,-1.861,1.267},.144,.172,Steel);
    }
    cyl(ry(pi/2),2.59,14.55,Steel,36);
    polygon(at(Z*4.617f)*rx(-.114),{{-1.174,-4.67},{1.174,-4.67},{2.61,1.43},{-2.61,1.43}},2.491,Blue,.141,.222,true);
    polygon(at(-Z*4.55f)*ry(pi),{{-3.1,-3.91},{3.1,-3.91},{6.2,.216},{5.14,3.85},{-5.14,3.85},{-6.2,.216}},1.41,Slate,.16,.111,true);
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        M belt=m*at(V{3.611,2.73,4.621})*ry(.36)*rz(.508);
        polygon(belt,{{-3.77,-1.24},{3.79,-.71},{4.781,.79},{1.54,1.25},{-3.92,.71}},2.41,Blue,.135,.08,true);
        box(belt*at(V{1,-.05,1.22}),V{1.53,.41,.117},Warning,.023);
        polygon(belt*at(V{-.1,.081,1.231}),{{-3.339,-.886},{-1.119,-.751},{1.76,.574},{2.113,.981},{-.276,.747},{-3.309,.44}},.151,Slate,.039);
        line(belt,V{-3.359,.634,1.26},V{2.611,.991,1.26},.138,.191,Steel);
        for(int t=0;t<6;t++)bolt(belt*at(V{-2.576f+.561f*t,.359f+.061f*t,1.335f}),.074f,Oxide);
        lamp(belt*at(V{3.03,-.06,1.34}),3,.119,Backlight);
    }
}
}
