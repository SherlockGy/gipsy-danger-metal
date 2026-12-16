#include "Model.hpp"
namespace sea {
// 机库墙身从卸力梁开始逐层搭建，轨道、大门、运输基座保持独立。海侧使用另一组外景几何。
void Model::factory(int set){
    if(set==Inlet)return;
    bool low=set==Workshop;
    bone=Dock;
    M far=axes(Z,Y,-X,V{low?32.f:69.f,0,low?1.f:-15.f});
    box(far*at(V{-11,55,-3.93}),V{76,114,7.74},PortalWall,.397);
    box(at(V{0,54,-70}),V{138,122,3.74},PortalWall,.48);
    box(at(V{-58,54,-21}),V{8,117,144},PortalWall,.43);
    // 地面使用湿水泥修补块，反射在浇缝上中断。尽头的台阶越过跟车通道。
    if(low){
        for(int k=0;k<14;k++){
            float z=-42.6f+6.236f*k;
            for(int l=0;l<11;l++){
                float x=-53.14f+l*8.229f;
                box(at(V{x,6.179,z}),V{8.196,.442,6.197},Asphalt,.015);
            }
            for(float x:{-15.5f,-6.7f,6.7f,15.5f}){
                box(at(V{x,6.39,z}),V{.088,.049,6.214},Steel,.013);
                box(at(V{x-.25f,6.4,z}),V{.131,.026,5.06},ChromeYellow,.005);
            }
        }
        for(int k=0;k<3;k++){
            M path=at(V{-24.2,6.416,-12.269f+15.5f*k});
            box(path,V{22.57,.027,k?3.461f:4.711f},Deck,.006);
            for(float z:{-1.f,1.f})box(path*at(V{0,.017,z*(k?1.743f:2.351f)}),V{22.57,.027,.106},Steel,.003);
        }
        for(int j=0;j<15;j++)box(at(V{-30.14,6.407,(j-7)*2.664f})*ry(.293f),V{5.44,.02,1.328},j%2?ChromeYellow:Deck,.003);
        M pit=axes(Z,Y,-X,V{-18.14,6.216,-2.314});
        box(pit*at(V{.244,.051,1.923}),V{4.136,2.977,8.14},CastIron,.107,.138);
        box(pit*at(V{.241,1.537,1.924}),V{4.186,.118,8.364},Oxide,.021);
        fence(pit*at(V{-1.753,1.586,1.926})*ry(pi/2),8.311,.967,Dark,5);
        fence(pit*at(V{2.302,1.586,1.926})*ry(pi/2),8.311,.967,Dark,5);
        stairFlight(pit*at(V{2.312,1.597,3.371}),2.364,-1.597,1.621,12,Dark);
        for(int k=0;k<5;k++){
            box(pit*at(V{.2,1.59,k*1.38f-1.15f}),V{3.721,.031,1.33},Dark,.01);
            for(int j=0;j<6;j++)box(pit*at(V{.2,1.612,k*1.381f-1.762f+j*.239f}),V{3.549,.06,.029},Steel,0);
        }
        // 轨道井朝镜头的一面有压花钢板和另一段更低的扶手。地坪引导线在井口两侧中断。
        for(int side:{-1,1}){
            M rail=at(V{-17.273,7.571f,side<0?-4.486f:-.171f});
            for(int j=0;j<4;j++){
                M upright=rail*at(X*(-1.91f*j));
                rod(upright,V{0,-1.04,0},V{0,.578,0},.049,Oxide,10);
                box(upright*at(-Y*1.039f),V{.274,.143,.227},Dark,.021);
            }
            for(float v:{-.371f,.081f,.579f})rod(rail,V{0,v,0},V{-6.113,v,0},.041,Steel,11);
            line(rail,V{0,.571,0},V{1.144,-1.11,0},.061,.074,CastIron);
            M path=at(V{-20.661,6.436,side>0?7.291f:-11.612f})*ry(.031);
            for(int n=-3;n<=3;n++){
                M strip=path*at(Z*(n*1.71f));
                box(strip,V{.714,.037,1.681},n%3==2?ChromeYellow:Deck,.006);
                box(strip*at(V{-.416f,.026,0}),V{.106,.031,1.68},Steel,.004);
            }
        }
        // 临近镜头的两个折叠桁架随船台移动。悬垂电缆保留弧形余长。
        bone=Dolly;
        for(int h:{-1,1}){
            M brace=axes(Z*h,Y,-X,V{-18.16f,h<0?2.29f:2.381f,h<0?-6.521f:9.826f});
            girder(brace*at(X*4.701f),9.413,1.094,.846,7,Dark);
            box(brace*at(V{h<0?5.563f:10.141f,-4.06,.126}),V{.248,9.346,1.215},CastIron,.026);
            for(float z:{-.534f,.534f}){
                line(brace,V{h<0?5.56f:10.073f,-3.51,z},V{h<0?4.71f:8.503f,.477,z},.077,.126,Oxide);
                for(int k=0;k<3;k++)hose(brace,V{.661f+2.42f*k,-.562,z},V{1.132f+2.43f*k,-1.76,z},V{2.1f+2.43f*k,-1.638,z},V{2.633f+2.43f*k,-.471,z},.034f+.011f*k,Black,8);
            }
            for(int k=0;k<4;k++)box(brace*at(V{.171f+2.141f*k,-.551,.481}),V{.074,.056,.063},NavR,.01);
        }
        bone=Dock;
    }
    // 六号湾起重井。直升梯以半层错位布置，远景剪影保留细护栏和钢索。
    for(int k=0;k<12;k++){
        M column=far*at(V{-44.31f+6.34f*k,54,.963});
        box(column,V{.473,103,1.917},CastIron,.069);
        for(int i=0;i<9;i++){
            M level=column*at(Y*(i*10.84f-44.18f));
            box(level,V{6.313,1.096,1.351},Enamel,.034);
            if((k+i)%3==1){
                box(level*at(V{-.792,.372,1.071}),V{.874,.374,.896},Oxide,.047);
                box(level*at(V{-.792,.331,1.493}),V{.616,.197,.113},(i+2*k)%5?Light:Amber,.019);
            }
        }
    }
    for(float z:{low?-9.758f:-25.249f,low?27.16f:7.16f}){
        M crane=axes(Z,Y,-X,V{low?28.f:64.864f,0,z+(low&&z<0?.283f:0.f)});
        box(crane*at(Y*53.46f),V{5.96,99.817,3.073},CastIron,.224,.381);
        for(int s:{-1,1}){
            box(crane*at(V{2.746f*s,52.4,1.88}),V{.351,101.201,.861},Steel,.023);
            girder(crane*at(V{4.28f*s,53,1.49})*rz(pi/2),97.9,1.617,1.17,73,Oxide);
            rod(crane,V{s*3.116f,6,2.542},V{s*3.116f,102,2.542},.119,Steel,8);
            for(int k=0;k<9;k++){
                M base=crane*at(V{s*4.411f,9.51f+k*10.391f,2.771});
                box(base,V{4.121,.626,3.84},Dark,.069);
                fence(base*at(V{0,.29,1.853}),4.16,1.021,Oxide,5);
                fence(base*at(V{s*1.942f,.29,0})*ry(1.571),3.72,.939,Dark,4);
                for(int h=-1;h<=1;h++){
                    M housing=base*at(V{h*1.451f,-.724,1.59});
                    box(housing,V{.93,.947,.84},CastIron,.107,.117);
                    box(housing*at(Z*.46f),V{.392,.113,.13},h==0?Amber:k%2==s?Light:Dark,.029);
                }
                if(k<8&&s==1){
                    M deck=base*at(V{2.011,5.177,.961});
                    box(deck,V{1.91,.149,1.687},Dark,.034);
                    if(low&&k<6){
                        stairFlight(base*at(V{-.624,.297,.66}),3.594,4.88,1.098,28,Ochre);
                        stairFlight(deck*at(V{.96,0,-.31}),-3.531,5.467,1.098,31,Ochre);
                    }
                }
            }
        }
    }
    M tower=axes(Z,Y,-X,V{low?25.091f:63.29f,low?36.431f:35.569f,low?-9.026f:-25.345f});
    label(tower,6.171,7.191,Bay);
    box(tower*at(V{0,4.03,.433}),V{2.464,.267,1.064},Oxide,.036);
    box(tower*at(V{0,3.82,.663}),V{1.991,.176,.462},Flood,.019);
    box(tower*at(V{0,-4.136,.456}),V{2.374,.276,.919},CastIron,.063);
    box(tower*at(V{0,-4.323,.629}),V{1.634,.153,.223},Fluorescent,.011);
    label(far*at(V{-19.381,45.81,.523}),7.239,6.488,Seal);
    for(int k=0;k<5;k++){
        M bridge=far*at(V{-12.43,52.321f+9.291f*k,7.593});
        box(bridge,V{58.194,.937,4.47},CastIron,.091,.111);
        fence(bridge*at(V{0,.47,2.184}),58.116,.921,Oxide,36);
        for(int n=0;n<16;n++){
            M light=bridge*at(V{n*3.75f-27.923f,1.44,2.191});
            cyl(light*rx(1.571),.083,.548,Steel,8);
            box(light*at(Y*.353f),V{low?.113f:.154f,low?.139f:.261f,.113},n%4==0?Light:Amber,.013);
        }
    }
    // 进入头盔特写后，上方是吊装轨、检修灯和排烟格栅。
    if(!low){
        box(at(V{9,100.7,-12}),V{141,4.77,144},Concrete,.12);
        for(int k=0;k<11;k++){
            float z=k*9.147f-60.21f;
            M ceiling=at(V{0,98.379,z});
            if(k<5)girder(ceiling*at(-Y*2.413f),138.211,2.84,1.76,58,Enamel);
            else{
                for(int i=0;i<3;i++){
                    float h=-.297f-.233f*i;
                    rod(ceiling,V{-52.6f,h,2.449f+.139f*i},V{68,h,2.449f+.139f*i},.114f-i*.013f,Dark,12);
                }
                for(float x=-48.f;x<68.f;x+=7.81f)
                    box(ceiling*at(V{x,-.519,2.589}),V{.083,.796,.677},Steel,.014);
            }
            for(int j=-5;j<=6;j++){
                M deck=ceiling*at(V{j*10.f,-.261,3.71});
                box(deck,V{9.984,.491,5.806},j%3?PortalWall:Enamel,.072,.219);
                if(k>=5&&k<=10&&j>=0&&j<=5)continue;
                if((j+k)%3==0&&!(k>=6&&k<=10&&j<=2)){
                    for(int i=-6;i<=6;i++)box(deck*at(V{0,-.424,i*.311f}),V{6.898,.281,.191},Oxide,.043);
                    box(deck*at(V{0,-.21,0}),V{7.431,.239,4.661},Black,.044);
                }
                if((k+2*j)%3)continue;
                M overhead=deck*at(V{0,-2.214,0});
                for(float x:{-2.52f,2.52f})rod(overhead,V{x,0,0},V{x,2.42,0},.036,Steel,7);
                box(overhead,V{5.133,.493,1.431},Dark,.112,.211);
                for(int i=0;i<3;i++)
                    box(overhead*at(V{0,-.246,(i-1)*.373f}),V{4.874,.096,.169},i==1?Steel:Fluorescent,.043);
            }
        }
        for(int k=0;k<3;k++){
            M rack=at(V{24.574f+k*1.741f,96.099f-1.646f*k,10.664})*ry(-.779f);
            box(rack,V{2.171,1.991,1.164},Black,.154,.171);
            cyl(rack*at(Z*.583f),.664,.471,Steel,20);
            cyl(rack*at(Z*.875f),.307,.147,Guide,18);
        }
        // 从轨道两端分别反投影检修灯的悬点、背梁和两处百叶。这里的原点是厂房地面。
        for(int k=0;k<3;k++){
            M rack=at(V{23.987f-11.491f*k,97.671f,21.236f+.489f*k})*ry(-1.681f);
            for(float x:{-3.891f,3.891f}){
                rod(rack,V{x,.279,0},V{x,-3.176,0},.027,Black);
                box(rack*at(V{x,-.061,0}),V{.684,.203,.391},CastIron,.041);
                box(rack*at(V{x,-3.151,0}),V{.141,.211,.268},Steel,.027);
            }
            M rail=rack*at(-Y*3.166f);
            box(rail,V{8.137,.213,1.26},CastIron,.037,.027);
            for(float edge:{-.591f,.591f}){
                box(rail*at(V{0,-.164,edge}),V{8.171,.161,.036},Oxide,.009);
                for(float x:{-3.85f,-.07f,3.83f})bolt(rail*at(V{x,-.171,edge+.026f}),.039,Dark);
            }
            for(int j=-1;j<=1;j++){
                float z=j*.347f;
                box(rail*at(V{0,-.135,z}),V{7.813,.099,.257},Black,.024);
                box(rail*at(V{0,-.191,z}),V{7.526,.053,.073},j?Steel:Oxide,.009);
            }
        }
        for(int bay=0;bay<5;bay++){
            M duct=at(V{37.57f-8.424f*bay,96.583f,14.266f+1.83f*(bay%2)})*ry(-1.794f);
            box(duct,V{8.351,.741,3.911},Black,.071);
            for(int j=0;j<21;j++){
                M fin=duct*at(V{(j-10)*.381f,-.416,0})*rz(.431f);
                box(fin,V{.134,.427,3.587},Oxide,.016);
            }
            for(float z:{-1.881f,1.881f}){
                M side=duct*at(V{0,-.513,z});
                box(side,V{8.571,.59,.139},CastIron,.026);
                box(side*at(V{0,-.317,0}),V{8.317,.046,.169},Steel,.009);
                if(bay%2==0)for(int j=0;j<3;j++){
                    float x=1.77f*j-2.511f;
                    box(side*at(V{x,-.331,z*.096f}),V{1.231f+.591f*j,.037,.046},Amber,.009);
                }
            }
            box(duct*at(V{0,-.716,0}),V{8.347,.116,.186},Steel,.014);
            if(bay%2==0)for(int j=0;j<4;j++){
                M ductSide=duct*at(V{j*1.48f-2.276f,-.419,3.14});
                box(ductSide,V{.861,.326,2.29},Dark,.031);
                box(ductSide*at(V{.519,.01,0}),V{.143,.351,1.87},Oxide,.021);
                box(ductSide*at(V{.071,-.177,.197}),V{.771,.039,.087},Amber,.009);
            }
            for(int j=0;j<7;j++){
                float x=j*1.367f-3.956f;
                float y=-.773f-.066f*(j%3);
                rod(duct,V{x,y,-2.411},V{x,-.263,2.54},.031,j%3?Steel:Black,8);
            }
            for(int j=-2;j<=2;j++){
                float z=-6.124f+.186f*j;
                rod(duct,V{-10,.413,z},V{11,.37,z+.741f},.069f-j*.016f,Dark,10);
            }
        }
        // 托架左侧的三联工灯。接近门框时，横梁先遮住上半排灯管。
        bone=Dolly;
        for(int k=0;k<3;k++){
            M rack=at(V{-4.876f-.622f*k,68.261f+.219f*k,-1.612f-.571f*k})*ry(-.446f)*rx(.739f);
            box(rack*at(Z*-.27f),V{.781,.997,.661},CastIron,.083,.141);
            for(int j=-1;j<=1;j++){
                M frame=rack*at(V{0,.257f*j,.061});
                box(frame,V{.716,.167,.131},Flood,.037);
                box(frame*at(V{0,.074,.064}),V{.696,.037,.101},Slate,.012);
            }
            for(float side:{-1.f,1.f})rod(rack,V{.42f*side,-2.796,-.41},V{.42f*side,.49,-.41},.033,CastIron);
        }
        // 托架上方的随行检修桥。吊杆、卡箍、反光侧片和隔热格栅在转弯时保持相同视差。
        bone=Runway;
        M truck=at(V{16.329,77.893,1.396})*ry(-1.834f);
        box(truck*at(V{1.423,.467,-1.917}),V{18.291,.637,11.137},Dark,.094,.039);
        for(int k=0;k<9;k++)for(int j=0;j<9;j++){
            M tile=truck*at(V{(j-3.37f)*2.031f,.072f,-1.939f+1.23f*(k-4)});
            box(tile,V{2.017,.143,1.21},Enamel,.008);
            if(j%2==0)for(float s:{-1.f,1.f}){
                cyl(tile*at(V{.919,-.079,.51f*s})*rx(pi*.5f),.018,.031,Oxide,6);
            }
        }
        for(float x:{-6.71f,-2.86f,2.197f,7.816f}){
            M path=truck*at(V{x,1.443,-2.729});
            box(path,V{.161,1.957,8.63},Dark,.038);
            box(path*at(Y*.893f),V{.467,.193,9.71},CastIron,.013);
        }
        for(float x:{0.f,6.561f}){
            M cleat=truck*at(X*x);
            box(cleat*at(-.047f*Y),V{.736,.113,.214},CastIron,.011);
            for(float s:{-1.f,1.f})bolt(cleat*at(V{.291f*s,-.104,0})*rx(pi*.5f),.029,Steel);
            rod(cleat,V{0,-.069,0},V{0,-3.91,0},.039,Black,10);
            box(cleat*at(-3.941f*Y),V{.131,.167,.577},Steel,.012);
        }
        M lampBox=truck*at(V{3.211,-3.876,-.093});
        box(lampBox,V{6.877,.13,.936},CastIron,.044,.061);
        for(float z:{-.456f,.456f}){
            box(lampBox*at(V{0,-.09,z}),V{6.774,.173,.047},Steel,.011,.074);
            for(int j=0;j<4;j++)box(lampBox*at(V{-2.391f+j*1.573f,-.13,z}),V{1.506,.049,.06},Oxide,.011);
        }
        for(float z:{-.163f,.163f}){
            rod(lampBox,V{-2.679,-.137,z},V{2.647,-.137,z},.046,Steel,12);
            box(lampBox*at(V{-.016,-.176,z}),V{5.049,.044,.041},Fluorescent,.009);
        }
        for(float x:{-2.667f,2.683f})box(lampBox*at(V{x,-.104,0}),V{.059,.181,.847},Oxide,.01);
        // 检修桥下沿连接两格百叶，内凹的钨丝灯遮在散热片后方。
        for(int k=0;k<2;k++){
            M box0=truck*at(V{1.617f+3.871f*k,-3.263,-4.41f+1.316f*k});
            for(float x:{-1.723f,1.723f})rod(box0,V{x,0,0},V{x,3.467,0},.029,Dark,9);
            box(box0,V{3.64,.373,1.914},Black,.038);
            for(int j=-8;j<=8;j++)
                box(box0*at(V{j*.19f,-.287,0})*rz(-.257f),V{.083,.356,1.793},Steel,.009);
            for(float z:{-.871f,.871f}){
                M b=box0*at(V{0,-.347,z});
                box(b,V{3.731,.317,.113},Slate,.023);
                box(b*at(V{.294,-.14,0}),V{1.979,.096,.107},Amber,.008);
                box(b*at(V{-.961,-.168,0}),V{.586,.037,.067},Amber,.006);
            }
        }
        bone=Dock;
        // 俯视托架的桥架有两排横向灯管，在门缝中只露出几段很细的白线。
        for(float x:{-3.11f,2.13f,7.39f})for(int k=0;k<5;k++){
            if((x>3||x<0)&&k!=2)continue;
            M frame=at(V{x,94.417f,-2.111f+k*4.417f})*ry(1.571f);
            box(frame*at(Y*.106f),V{1.241,.197,.411},Dark,.062);
            for(float z:{-.112f,.112f}){
                rod(frame,V{-.593f,.07,z},V{-.593f,3.11,z},.026,Steel,8);
                box(frame*at(V{0,-.018,z}),V{.724,.057,.041},Light,.014);
            }
        }
        // 开门的滑轮组和两条厚钢板夹着中缝，红色位置灯指示门翼仍在移动。
        for(int s:{-1,1}){
            bone=s<0?GateA:GateB;
            M door=axes(X*s,Y,Z,V{s<0?-.879f:.441f,0,24.754});
            box(door*at(V{18.298,54.14,-2.084}),V{36.596,104,4.016},PortalWall,.392,.846);
            // 门翼用相互搭接的耐压板。竖向排水槽收在接缝里，承力唇单独突出。
            box(door*at(V{s<0?1.144f:.864f,54.83,.161}),V{s<0?2.371f:1.771f,105.5,.613},CastIron,.116,.101);
            for(int n=0;n<24;n++){
                M flange=door*at(V{s<0?1.144f:.864f,8.716f+4.21f*n,.446});
                box(flange,V{s<0?2.317f:1.764f,4.157,.063},CastIron,.023);
                box(flange*at(V{-.63,1.949,.036}),V{.236,.071,.014},Black,.003);
                for(float x:{-.741f,.741f})for(float y:{-1.747f,1.817f})bolt(flange*at(V{x,y,.047}),.051,Oxide);
            }
            for(int n=0;n<13;n++){
                M lip=door*at(V{4.74,11.19f+n*7.291f,-.077});
                box(lip,V{6.641,.053,.012},Black,.004);
                box(lip*at(V{0,.046,.002}),V{6.641,.041,.008},CastIron,.003);
                for(int k=0;k<12;k++)bolt(lip*at(V{(k-5.5f)*.544f,.124,.011}),.031,Dark);
            }
            for(int n=0;n<10;n++){
                M base=door*at(V{0,(s<0?12.68f:6.361f)+n*10.87f,-1.377});
                box(base,V{1.891,3.411,3.046},Black,.143,.632);
                for(int k=0;k<2;k++)cyl(base*at(V{-.61f,k?1.018f:-1.018f,1.546}),.041,.123,NavR,10);
                for(float y:{-4.18f,4.18f})box(base*at(V{4.77,y+.541f,1.31}),V{9.49,.079,.012},Black,.005);
            }
            if(s<0){
                // 甲板齐平检修盖。下部有两个沉入式扳手座及竖向排水缺口。
                M cover=door*at(V{4.367,68.548,-.029});
                box(cover,V{1.647,.511,.114},Black,.033,.041);
                box(cover*at(.059f*Z),V{1.611,.477,.071},CastIron,.019,.031);
                for(float x:{-.617f,.617f}){
                    M plug=cover*at(V{x,.028,.101});
                    cyl(plug,.119,.046,Oxide,10,.014);
                    cyl(plug*at(.024f*Z),.079,.037,Black,6,.009);
                }
                for(int n=0;n<3;n++)
                    box(cover*at(V{.137f*(n-1),-.029,.097}),V{.061,.214,.011},Dark,.003);
            }
            if(s==1){
                M lamp=door*at(V{-1.036,76.123,-2.801});
                box(lamp*at(V{.793,-1.297,.261}),V{1.571,3.226,1.287},CastIron,.217,.277);
                box(lamp*at(-Y*.017f+Z*.594f),V{.527,.33,.884},Black,.061,.116);
                box(lamp*at(Z*1.061f),V{.386,.247,.227},Guide,.058,.11);
                for(int k=0;k<2;k++)cyl(lamp*at(V{.079,-.549f-k*1.457f,.667}),.068,.181,NavR,12);
            }
        }
        bone=Dock;
    }else{
        // 近侧的轨道井。每层灯架由两只斜撑托住，交叉钢索和伸缩管保持独立的轮廓。
        M shaft=axes(Z,Y,-X,V{15.614,23.43,-2.411});
        for(int n=0;n<10;n++){
            M rack=shaft*at(Y*(n*4.326f));
            box(rack*at(V{0,0,-.613}),V{4.237,.311,3.061},CastIron,.041);
            fence(rack*at(V{0,.144,.841}),4.221,.891,Dark,5);
            for(int k=-1;k<=1;k++){
                M bay=rack*at(X*(k*1.197f));
                box(bay*at(V{0,-.281,.711}),V{.924,.481,.884},Oxide,.021);
                box(bay*at(V{0,-.316,1.169}),V{.26,.117,.061},k==0?Amber:n<4?NavG:Light,.013);
                if(k!=0)line(bay,V{0,-1.91,-1.881},V{0,-.316,.946},.141,.144,Oxide);
            }
            box(rack*at(V{.527,-2.316,-2.17}),V{1.473,4.171,1.31},Dark,.092);
            if(n%2==1){
                M conduit=rack*at(V{-1.827,.621,.047});
                cyl(conduit*rx(1.571f),.284,9.,Oxide,12);
                for(int k=0;k<=9;k++)ring(conduit*at(Y*(.864f*k-4.013f))*rx(1.571),.346,.287,.171,Steel,10);
                hose(conduit,V{.11,1,0},V{.341,-2.641,.121},V{3.241,.641,.237},V{3.76,.391,.117},.079,Black);
            }
        }
        for(int k=0;k<5;k++){
            M pylon=far*at(V{-27.032f+3.221f*k,32.674,.716});
            for(int i=0;i<13;i++){
                M slab=pylon*at(Y*(2.457f*i-12.614f));
                box(slab,V{3.154,2.421,.214},i%7?PortalWall:Concrete,.011);
                if(k==1||k==4)box(slab*at(Z*.186f),V{.151,2.549,.231},Oxide,.021);
            }
        }
        for(int k=0;k<2;k++){
            M rail=far*at(V{-19.781f-4.041f*k,36,1.94});
            box(rail,V{.136,51,.247},Oxide,.019);
            for(int n=0;n<19;n++){
                M step=rail*at(Y*(n*.374f-7.1f));
                box(step*at(V{.39,0,.211}),V{.816,.053,.229},Steel,.008);
            }
        }
        // 数字漆在一组竖向护板上。梯笼、吊索和灯架位于两侧，留下可见的六号湾标识。
        for(int s:{-1,1}){
            M flank=tower*at(V{s*3.297f,1.036,.46});
            box(flank,V{.217,19.1,.673},Black,.039);
            for(int n=0;n<6;n++){
                M seat=flank*at(V{.271f*s,n*2.981f-6.817f,0});
                box(seat,V{.871,.101,1.729},Oxide,.026);
                box(seat*at(Z*.759f),V{.36,.106,.344},n%2==0?Fluorescent:Black,.012);
            }
        }
        for(int i=0;i<8;i++){
            M link=shaft*at(V{.447,-1.317f+i*4.323f,1.453});
            box(link,V{3.831,.784,.671},CastIron,.043,.079);
            line(link,V{-1.91,-.616,.023},V{1.91,.643,.023},.121,.13,Oxide);
            for(int k=-2;k<=2;k++)cyl(link*at(V{.871f*k,-.144,.367}),.049,.186,k==0?Light:k%2?NavR:Black,8,.011);
            for(int s:{-1,1}){
                V pt=V{1.771f*s,-2.101,.114};
                rod(link,pt-Y*2.113f,pt+Y*2.471f,.157,Steel,12);
                ring(link*at(pt)*rx(pi/2),.229,.157,.44,Black,12,.021);
            }
        }
        M support=tower*at(V{0,-.213,-.571});
        box(support,V{6.651,21.713,1.101},Slate,.074);
        for(int k=-3;k<=3;k++)box(support*at(V{.866f*k,-.321,.557}),V{.051,16.467,.049},CastIron,.011);
        M vent=tower*at(V{-8.331,9.717,-2.111});
        box(vent,V{12.661,13.53,.691},Concrete,.047);
        for(float x:{-5.91f,-4.817f,4.061f,4.947f})rod(vent,V{x,-6,.418},V{x,7,.418},.157,Steel,9);
        label(vent,5.937,4.171,Seal,.366);
        for(int j=0;j<5;j++){
            M rib=tower*at(V{-7.871f+j*.321f,33.41f,-1.f});
            hose(rib,V{-19.01f,1.931,.746},V{-7.981f,-10.f,1.34},V{0,-7.77,1.346},V{7.131,3.115,.841},.071,Black,21);
        }
        for(int k=0;k<3;k++){
            M bay=shaft*at(V{-.33f,39.96f+1.471f*k,2.37});
            box(bay,V{.89,1.11,.627},Black,.031);
            box(bay*at(Z*.36f),V{.486,.746,.293},Guide,.024,.061);
        }
        // 升降机竖轨夹在航空灯和冷凝管之间。钢索从梁的背侧下垂，灯槽正面朝向机甲。
        M guide=axes(Z,Y,-X,V{23.76,36.021,-7.433})*rz(.041f);
        for(int s:{-1,1}){
            M side=guide*at(V{s*2.017f,22.631,-.211});
            box(side,V{.261,32.817,1.031},Dark,.043);
            rod(side,V{.481f*s,-16.317,.814},V{.481f*s,16.551,.814},.103,Steel,11);
            for(int k=0;k<12;k++){
                M cable=side*at(V{0,11.671f-2.417f*k,.881});
                box(cable,V{.777,.269,.286},Oxide,.067);
                if(k%3==1){
                    box(cable*at(V{.13,-.071,.151}),V{.211,.084,.093},Fluorescent,.014);
                    hose(cable,V{-.171,0,-.111},V{1.133f*s,-1.1,1.16},V{.846f*s,-3.471,.747},V{0,-3.631,.117},.037,Dark,13);
                }
            }
        }
        for(int k=0;k<9;k++){
            M pane=guide*at(V{0,7.776f+3.491f*k,-.211});
            box(pane,V{3.641,3.379,.846},k%2?CastIron:Oxide,.046);
            for(int n=-2;n<=2;n++){
                box(pane*at(V{.743f*n,.111,.461}),V{.683,3.031,.189},n%2?Steel:Dark,.036);
            }
        }
        for(int k=0;k<7;k++){
            M walk=guide*at(V{4.715f,-16.311f+4.737f*k,1.137});
            box(walk,V{5.17,.171,2.441},Dark,.023);
            fence(walk*at(V{0,.074,1.191}),5.133,1.071,Dark,6);
            line(walk,V{-2.471,-2.087,-.814},V{1.44,-.141,.941},.133,.216,Steel);
            rod(walk,V{-.881,-3.714,.841},V{-.881,2.37,.841},.086,Oxide,9);
            M hood=walk*at(V{.481,-.296,1.071})*rx(-.311);
            box(hood,V{1.41,.391,.391},Ochre,.056);
            box(hood*at(V{.06,-.161,.216}),V{.681,.143,.149},k<5?NavG:Amber,.027);
            for(int j=0;j<6;j++)box(walk*at(V{1.651f+j*.126f,.194,1.311}),V{.041,.074,.076},k%2?NavR:Amber,.014);
        }
        // 从侧方能看到闸门背面的包铁、警示带和六号湾的白色翼徽。
        M buttress=axes(Z,Y,-X,V{25.271,5.91,41.337})*ry(.327f)*rz(.026f);
        box(buttress*at(V{0,53.431,-1.853}),V{15.482,104.62,3.687},CastIron,.281,.487);
        for(int k=0;k<11;k++){
            M panel=buttress*at(Y*(k*9.771f+4.8f));
            box(panel,V{15.421,9.679,.746},k==2||k==6?Enamel:Concrete,.058,.17);
            box(panel*at(V{0,3.451,.491}),V{15.417,.536,.716},Oxide,.067);
            for(float x:{-7.f,7.f})box(panel*at(V{x,0,.487}),V{.574,9.756,.817},Steel,.058);
            if(k!=3&&k!=4)for(int i=0;i<20;i++)box(panel*at(V{-.349f*i+.157f,1.14,.463}),V{.193,3.764,.131},i%4==1?Steel:Dark,.021);
            M drum=panel*at(V{8.302,0,-1.95})*rx(1.571f);
            cyl(drum,2.378,4.933,CastIron,14,.151);
            ring(drum,2.421,2.271,1.473,Oxide,14);
            cyl(drum*at(V{2.39,0,-.21})*ry(pi*.5f),.14,.128,NavR,10);
        }
        M plate=buttress*at(V{1.261,50.983,.889});
        polygon(plate,{{-6.691,-6.42},{0,-8.741},{6.639,-6.459},{6.682,6.511},{0,8.391},{-6.771,6.401}},.816,Concrete,.14,.061);
        label(plate*ry(.157f)*rz(.066f),9.311,11.4,Seal,1.377);
        for(int s:{-1,1}){
            M underline=plate*at(V{s*3.37f,-6.971,.544})*rz(.337f*s);
            box(underline,V{6.817,.941,.142},Black,.06);
            for(int i=0;i<13;i++){
                M stamp=underline*at(V{i*.462f-2.861f,0,.097});
                box(stamp,V{.271,.621,.047},Steel,.031,.077);
                box(stamp*at(V{-.036,.132,.031}),V{.132,.18,.013},Black,.005);
            }
            for(int j=0;j<10;j++){
                M pillar=buttress*at(V{6.18f*s,9.21f+j*8.071f,1.136});
                box(pillar,V{.461,7.951,.409},Dark,.051);
                for(int i=0;i<7;i++)bolt(pillar*at(V{0,-3.17f+1.059f*i,.226}),.106,Oxide);
            }
        }
        M bracket=far*at(V{26.61,34.781,6.763});
        girder(bracket*rz(pi*.5f),53.416,2.07,2.794,34,Steel);
        for(int i=0;i<7;i++){
            M stage=bracket*at(Y*(i*7.371f-21.91f));
            box(stage,V{4.271,.387,5.891},CastIron,.058);
            fence(stage*at(V{0,.239,2.946}),4.331,1.021,Steel,4);
            if(i!=6)stairFlight(stage*at(V{1.819,.137,2.419}),-4.379,7.371,.947,33,Oxide);
            box(stage*at(V{-1.153,-.749,2.439}),V{.462,.341,.491},Light,.061);
        }
        for(int i=0;i<3;i++){
            M bar=buttress*at(V{0,29.187f-i*.71f,1.016});
            box(bar,V{13.302,.569,.411},i==1?WarningBand:Oxide,.041);
        }
        box(buttress*at(V{5.819,33.94,.931}),V{2.03,8.769,.638},WarningBand,.056);
        for(int k=-2;k<=2;k++){
            M light=buttress*at(V{.637f*k,34.194,1.583});
            rod(light,O,Z*3.14f,.108,Steel,8);
            box(light*at(V{0,-.351,3.112}),V{.663,.209,.553},Amber,.036);
        }
        // 从筒壁上伸出来的检修围栏、警示带、裸露的导管和墙板断缝。
        for(int k=0;k<10;k++){
            M bay=buttress*at(V{0,13.671f+5.92f*k,1.011});
            bool shell=k==5||k==6||k==7;
            if(!shell){
                for(int side:{-1,1}){
                    M arm=bay*at(X*(5.971f*side));
                    line(arm,V{0,.67,.231},V{0,0,2.114},.149,.17,Oxide);
                    box(arm*at(V{0,0,1.229}),V{.163,.166,2.08},Slate,.039);
                    rod(arm,V{0,-1.31,0},V{0,0,1.913},.071,Steel,8);
                }
                M run=bay*at(Z*1.41f);
                box(run,V{12.76,.126,2.067},Dark,.009);
                box(run*at(V{0,0,1.039}),V{12.81,.21,.093},k%4?Steel:WarningBand,.026);
                fence(run*at(V{0,.079,1.02}),12.67,.927,CastIron,13);
                if(k%3==1)for(float x:{-3.71f,0.f,3.71f})box(run*at(V{x,-.136,.791}),V{.941,.103,.113},Fluorescent,.008);
                for(int j=0;j<4;j++){
                    V o{(j%2-.5f)*6.197f,1.5f+(j/2)*2.47f,-.571};
                    box(bay*at(o),V{6.116,2.374,.294},k<2?CastIron:Concrete,.031);
                    if((k+j)%3==1)box(bay*at(o+V{.311,0,.197}),V{2.811,.432,.166},White,.019);
                }
            }
            for(int n=0;n<3;n++){
                M pipe=bay*at(V{-6.761f-n*.39f,2.929,1.544});
                float r=n==1?.261f:.113f;
                cyl(pipe*rx(pi*.5f),r,5.945,Steel,12,.011);
                for(float y:{-1.987f,1.147f})ring(pipe*at(Y*y)*rx(pi*.5f),r+.079,r-.021,.269,Oxide,14);
            }
        }
        // 斜背板压住钢框，在重型门翼两侧形成深浅错落的回字形加强筋。
        for(int s:{-1,1}){
            M stile=buttress*at(V{s*7.849f,42.711f,.119f});
            for(int k=0;k<6;k++){
                M lug=stile*at(V{0,(k-2)*8.374f,0});
                box(lug,V{1.914,8.311,1.744},CastIron,.166,.257);
                M line=lug*at(V{1.37f*s,-1.87,-.811f});
                box(line,V{1.784,4.633,4.159},Oxide,.253,.684);
                for(int j=0;j<6;j++)box(line*at(V{.541f*s,(j-2.5f)*.516f,.817}),V{.841,.217,.716},Black,.037);
                for(int j:{-1,1})cyl(line*at(V{.91f*s,j*1.62f,1.337f}),.087,.197,NavR,10,.014);
            }
        }
        // 受力最大的门楣由内外两层格构支撑，中段保留一道狭长梯架与斜拉杆。
        for(int k=0;k<2;k++){
            M hatch=buttress*at(V{0,32.917f+34.67f*k,1.91});
            box(hatch,V{13.753,12.61,.467},Concrete,.071,.113);
            for(int j=-2;j<=2;j++)box(hatch*at(V{0,2.976f*j,.251}),V{13.747,.186,.349},CastIron,.027);
            for(int j:{-1,1}){
                box(hatch*at(V{5.716f*j,0,.348}),V{.577,12.551,.539},j>0?WarningBand:Slate,.039);
                box(hatch*at(V{2.81f*j,0,.317}),V{.137,12.441,.271},Oxide,.024);
                line(hatch,V{-6.311,-3.446f*j,1.279},V{4.641,1.527f*j,.587},j>0?.226f:.073f,.189,j>0?Steel:Oxide);
                for(int i=-7;i<=7;i++)bolt(hatch*at(V{5.716f*j,i*.781f,.609}),.074,Black);
            }
            box(hatch*at(V{0,-6.216,.497}),V{13.567,.673,.511},WarningBand,.054);
            for(int n=0;n<25;n++)box(hatch*at(V{-6.53f+n*.537f,-7.926,.044}),V{.486,2.791,.263},n%4?CastIron:Oxide,.036,.103);
        }
        // 门背加强筋随棱角逐渐收拢，上方斜拉绳在高角度形成第二条轮廓。
        for(int h=0;h<2;h++){
            M truss=buttress*at(V{-.37,34.47f+33.176f*h,2.641})*rz(.436f);
            for(int j=-3;j<=3;j++){
                float width=13.116f-1.134f*abs(j);
                M bar=truss*at(V{.16f*j,1.16f*j,.013f*j});
                box(bar,V{width,.136,.173},j==3?Steel:Slate,.027);
                for(int s:{-1,1}){
                    M knuckle=bar*at(X*(s*width*.437f));
                    box(knuckle,V{.334,.274,.316},Oxide,.041);
                    bolt(knuckle*at(Z*.173f),.086,Steel);
                }
            }
            M guide=truss*at(V{-.041,-4.071,.173});
            box(guide,V{11.789,.711,.246},WarningBand,.056,.041);
            fence(guide*at(V{0,.391,.27}),11.617,1.016,Steel,15);
            for(int k=0;k<27;k++){
                M tooth=guide*at(V{.393f*k-5.116f,-1.171,-.146});
                box(tooth,V{.297,1.65,.611},k%5?Dark:Concrete,.034,.078);
            }
        }
        // 中部照明桁架被挡在立柱内侧，只在靠臂膀的缝里露出一小截。
        M hoist=axes(Z,Y,-X,V{20.739,35.411,27.611})*ry(.276);
        for(int k=0;k<6;k++){
            M pier=hoist*at(Y*(6.548f*k-6.117f));
            box(pier,V{4.712,.271,1.769},Dark,.039);
            fence(pier*at(V{0,.131,.819}),4.553,.897,Oxide,8);
            for(float x:{-1.779f,1.719f}){
                M line=pier*at(V{x,.041,.879});
                box(line,V{.373,.841,.337},CastIron,.061,.049);
                box(line*at(Z*.181f),V{.279,.451,.103},Light,.019);
            }
            if(k<5)stairFlight(pier*at(V{2.044,.149,.417}),-4.071,6.54,.826,27,Ochre);
        }
        // 机库另一侧的对称灯架只在镜头摇高后进入视野。
        M hood=axes(Z,Y,-X,V{20.413,72.081,-28.433});
        for(int j=-1;j<=1;j++){
            M head=hood*at(Y*(1.431f*j));
            box(head,V{1.631,1.311,1.469},Dark,.159,.266);
            box(head*at(Z*.716f),V{1.027,.811,.341},Guide,.076,.141);
        }
        // 斜置的对开门内翼只在上摇的最后一段露出一角。
        M rightPanel=axes(Z,Y,-X,V{2.147,68.371,46.617})*ry(-.617)*rz(.523);
        box(rightPanel,V{14.76,28.811,3.73},CastIron,.234,.451);
        label(rightPanel*at(V{0,-8,2.04}),13.57,12.37,Seal);
        for(int k=0;k<13;k++)box(rightPanel*at(V{-6.1f+k*.926f,-13.673f,2.17f}),V{.641,1.323,.616},Oxide,.11);
        for(int j=0;j<3;j++)for(int k=0;k<3;k++){
            if(j==0||j==1)continue;
            M lamp=tower*at(V{1.713f,25.416f+j*14.161f+1.462f*k,3.741});
            box(lamp,V{1.366,1.406,.976},Black,.117,.23);
            box(lamp*at(Z*.533f),V{.824,1.063,.19},Guide,.079,.134);
        }
        // 上层顶光排。每组下面垂着检修绳，防眩罩从下方看挡住一部分灯丝。
        M gantry=axes(Z,Y,-X,V{22.671,90.671,-23.117});
        girder(gantry*at(V{2,5.17,-1.87}),34.07,3.11,4.17,16,Dark);
        for(int k=-6;k<=6;k++){
            M hood=gantry*at(X*(k*1.96f))*rx(.41f);
            box(hood,V{1.893,2.717,2.16},CastIron,.087,.141);
            for(int j=-1;j<=1;j++){
                box(hood*at(V{0,.724f*j,1.163}),V{1.441,.561,.373},Flood,.047,.144);
                box(hood*at(V{0,.724f*j+.317f,1.417}),V{1.694,.131,.727},Steel,.041);
            }
            line(hood,V{0,1.279,-.211},V{0,4.611,-2.34},.147,.201,Oxide);
            if(k%3==1)hose(hood,V{-1,2.76,-1.481},V{-1.31,-4.31,-1.41},V{4.37,-3.481,-1.17},V{5.71,2.71,-.94},.053,Black);
        }
        for(int k=0;k<13;k++){
            M cable=at(V{14.63f+k*.251f,85.261,-5.14f});
            hose(cable,V{0,0,-21},V{1.26,-13,-12},V{1.12,-17,11},V{0,1,21},.049,Black,14);
        }
    }
}
}
