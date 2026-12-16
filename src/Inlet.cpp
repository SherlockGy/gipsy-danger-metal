#include "Model.hpp"
namespace sea {
namespace {
// 裂隙岩壁采用固定的三维断面。大尺度上以倾斜层理为主，小尺度上叠加柱状剥落。
float stone(float x,float y,float seed){
    int ix=floorf(x),iy=floorf(y);
    float u=ease(0,1,frac(x)),v=ease(0,1,frac(y));
    auto sample=[&](int a,int b){return rnd(uint32_t(ix+a)*392841u+uint32_t(iy+b)*859u+uint32_t(seed));};
    return mix(mix(sample(0,0),sample(1,0),u),mix(sample(0,1),sample(1,1),u),v);
}
float fault(float x,float y,float seed){
    float z=0,scale=1;
    for(int j=0;j<6;j++){
        float k=stone(x,y,seed+313*j);
        float a=x*1.881f-y*.411f,b=x*.461f+y*2.037f;
        z+=scale*(fabsf(k-.501f)-.208f);
        x=a+.391f*k;y=b+.27f*k;
        scale*=.541f;
    }
    return z;
}
}
void Model::cliffs(){
    bone=Dock;
    // 长焦镜头中，近端海堤在左，后方绝壁向海面回包，留出机库和飞行甲板的缺口。
    auto cliff=[&](M m,float width,float h,float tilt,float seed,int nx,int ny){
        auto terrain=[&](float u,float v){
            float x=width*(u-.5f),y=h*v-23.48f;
            float a=x+tilt*y;
            float b=.27f*stone(.061f*x,.047f*y,seed+11);
            float bed=fault((a+7.31f*b)*.0631f,y*.0186f,seed);
            float crag=fault(a*.113f+b,y*.0706f,seed+222);
            float top=fault(x*.0213f,.07f,seed+491);
            float stratum=fault(.033f*a+.18f*b,y*.118f,seed+803);
            float lip=.53f+.47f*ease(.793f,1.f,v);
            float z=(32.41f*bed+6.54f*crag+9.617f*stratum)*lip+5.74f*cosf(x*.078f-1.61f*v);
            z+=(.137f+.07f*sinf(x*.037f))*max(0.f,h-y);
            z-=13.78f*ease(.949f,1.f,v);
            if(seed==581.f){
                float pinch=1.176f-.387f*ease(11.f,87.f,y);
                x=x*pinch+3.17f*bed+1.641f*crag;
                z=z*.561f+1.17f-5.61f*ease(24.f,103.f,y);
            }
            if(seed==317.f)z-=6.7f+15.61f*(1.-ease(64.f,105.f,y));
            float shelf=3.17f*ease(.47f,.49f,v)-4.68f*ease(.491f,.539f,v);
            V layer={x+1.651f*bed,y+(21.74f*top+6.47f*bed+2.79f*crag)*v,z+shelf};
            if(pierLights&&seed==581.f&&v>.541f){
                float drop=ease(-5.f,14.f,x);
                layer.y+=ease(.541f,.973f,v)*(4.77f+6.411f*crag-15.116f*drop);
                layer.z+=2.394f*ease(.531f,.979f,v);
            }
            if(highGate&&seed==277.f&&v>.641f){
                // 从闸外四个斜仰机位反推坡顶。把陡峭碎石压在主台面以下，保留崖沿的小尺度崩口。
                V pos=pt(m,layer);
                float lip=ease(.641f,.993f,v)*(1.f-ease(94.f,137.f,pos.z));
                pos.z-=7.881f*lip*(1.f-ease(43.f,67.f,pos.z));
                float bend=std::max(0.f,pos.z-42.4f);
                float ledge=140.71f+.597f*(pos.x-113.f)-.00691f*bend*bend;
                float broken=3.239f*top+1.914f*bed+1.443f*crag+1.12f*fault(x*.2771f,x*.193f,910.f);
                ledge+=1.437f+.173f*std::max(0.f,50.01f-pos.z)-.16f*std::max(0.f,pos.z-81.3f);
                pos.y=mix(pos.y,ledge+broken-149.81f*(1.f-v),lip);
                layer=pt(simd_inverse(m),pos);
            }
            return layer;
        };
        for(int j=0;j<=ny;j++)for(int i=0;i<=nx;i++){
            float u=(i+.337f*(rnd(i*1845+j*781)-.5f))/nx,v=(j+.29f*(rnd(i*77+j*9284)-.5f))/ny;
            float dx=.389f/nx,dy=.419f/ny;
            V p=terrain(u,v);
            V normal=cross(terrain(u+dx,v)-terrain(u-dx,v),terrain(u,v+dy)-terrain(u,v-dy));
            int k=add(m,p,normal,Granite);
            if(i&&j){
                if((i+j*7)%3)quad(k-nx-2,k-nx-1,k,k-1);
                else quad(k-1,k-nx-2,k-nx-1,k);
            }
        }
        // 从层理剥落的石柱有各自的棱线，底端沉进岩壁，顶部不形成整齐的台阶。
        for(int j=0;j<int(width*1.6f);j++){
            auto random=[&](int q){return rnd(j*1277+int(seed)+q*27);};
            float u=.047f+.907f*random(3),v=.06f+.861f*random(7);
            V loc=terrain(u,v);
            float length=3.76f+random(1)*random(5)*39.f,r=.511f+random(2)*3.87f;
            loc.z-=r*.62f;
            M shard=m*at(loc)*rz(tilt+.16f*(random(6)-.5f))*ry(.799f*(random(4)-.5f))*rx(-.177f*random(9));
            polygon(shard,{{-.56f*r,-.61f*length},{.73f*r,-.41f*length},{.921f*r,.073f*length},{.29f*r,.452f*length},{-.416f*r,.316f*length},{-.783f*r,.143f*length}},r*2.137f,Granite,.167f*r,.29f);
        }
    };
    cliff(at(V{-124,0,-5})*ry(.131),133.71,149.8,.179,527,192,196);
    cliff(at(V{-101,0,22})*ry(.091),63.713,128.79,.307,448,103,137);
    cliff(at(V{144,0,4.47})*ry(-.121),224.33,155.21,-.241,791,277,207);
    cliff(at(V{249,0,-76.2})*ry(-.421),339.17,128.7,.141,213,147,93);
    // 向海面回包的玄武岩绝壁挡住半座机场。能够从吊架与主闸之间看见被闪电扫过的崖顶。
    bone=Headrock;
    cliff(at(V{109.74,0,93.1})*ry(-1.571f)*rz(-.198f),157.31,151.46,-.107f,277,217,204);
    // 机场位于花岗岩突出部。一对弓形支座托起圆端，栏杆外沿可见雨中的白色引导灯。
    bone=Runway;
    M pad=at(V{121.37,120.831,29.611})*ry(.627f)*rx(-.179f)*rz(-.079f)*axes(X*1.087f,Y*1.447f,Z*1.071f);
    if(pierLights){
        // 海侧机位看到的跑道根部更高。缩短弧梁的竖直跨度，使起飞后的机尾从支架下方飞过。
        pad=at(V{126.517,118.613,35.042})*ry(.641f)*rx(-.193f)*rz(-.077f)*axes(X*1.041f,Y*.683f,Z*.916f);
        for(int side:{-1,1}){
            M hanger=pad*at(V{9.231f*side,-3.211,28.173});
            rod(hanger,O,V{.153,-10.137,.216},.033,CastIron,9);
            rod(hanger,V{.153,-9.3,.216},V{.153,-10.238,.216},.119,Steel,9);
            // 收口处从桥底到弧梁有短的检修隔板，湿边在雷电下闪出一圈反光。
            M flange=pad*at(V{side*10.981f,-2.971,1.017});
            box(flange,V{.317,.317,51.061},Steel,.037);
            box(flange*at(Y*.473f),V{.341,.731,51.147},CastIron,.067);
            box(flange*at(Y*1.911f),V{.347,.337,51.31},Concrete,.041);
            for(int k=0;k<4;k++){
                float z=-13.11f+9.321f*k;
                box(pad*at(V{11.007f*side,-1.81,z}),V{.713,3.341,.41},Steel,.069);
            }
        }
    }
    // 岩脊包住跑道根部。只在外海全景里从斜下方看见伸出的圆形端板。
    bone=Arcade;
    cliff(at(V{150.14,0,5.63})*ry(-.571f)*rz(.091f),88.33,126.117,-.091f,119,131,143);
    cliff(at(V{132.417,0,16.334})*ry(-.314)*rz(.137),54.331,131.19,-.181,317,131,159);
    // 弧梁自岩岸伸向外海。根部埋进完整落地的玄武岩柱，浪花遮住底部的基岩。
    if(pierLights){
        // 沿弧梁根部接出一条整岩。山脊朝机场逐渐降低，桥拱背后的玄武岩保持在阴影里。
        cliff(at(V{124.871,0,27.391})*ry(-.271f)*rz(.124),42.173,136.731,-.073f,581,112,165);
    }else cliff(at(V{127.81,0,25.113})*ry(-.271f)*rz(.127),42.47,118.33,-.073f,581,112,147);
    bone=Runway;
    for(int s:{-1,1}){
        M side=pad*at(X*(s*8.81f));
        patch(side,32,2,[](float u,float v){
            float a=u*1.464f;
            return V{0,-28.411f+(24.621f+v*2.012f)*sinf(a),28.41f-(35.51f-v*2.18f)*cosf(a)};
        },Concrete);
        for(int j=0;j<3;j++){
            float h=24.374f+j*.987f;
            hose(side,V{0,-28.14,-5.47},V{0,-9.89,-4.66},V{0,-27.71f+h,16.37},V{0,-27.81f+h,28.11},.833,Concrete,23);
        }
        M rail=side*at(V{1.83f*s,0,4.84f})*ry(pi/2);
        fence(rail,54.71,.937,Steel,29);
        for(int n=0;n<9;n++)box(rail*at(V{n*6.39f-24.68f,.636,.047}),V{.113,.149,.091},Fluorescent,.017);
    }
    for(int k=0;k<3;k++){
        float y=-.42f-k*1.21f,w=22.4f-.271f*k;
        box(pad*at(V{0,y,5.48}),V{w,1.014,53.671},k==0?Concrete:Slate,.131);
        cyl(pad*at(V{0,y,32.25})*rx(pi*.5f),w*.5f,.997,k==2?Steel:Concrete,43,.127);
    }
    // 坞道是沉到海平面以下的斜坡，先以混凝土箱梁承托履带，再收成水下导轨。
    bone=Dock;
    box(at(V{0,-4.14,-47.43}),V{121,24.67,93.14},PortalWall,.39);
    for(int j=0;j<13;j++){
        float z=5.71f*j-30.19f;
        float y=6.411f-max(0.f,z-18.46f)*.0132f;
        box(at(V{0,y-7.476f,z}),V{31.189,14.946,5.68},Asphalt,.073);
        for(int s:{-1,1}){
            box(at(V{13.12f*s,y-.087f,z}),V{.244,.29,5.66},Oxide,.041);
            box(at(V{13.913f*s,y-.019f,z}),V{.354,.131,5.69},ChromeYellow,.032);
        }
    }
    for(int s:{-1,1})for(int j=0;j<9;j++)
        box(at(V{10.2f*s,3.114f-5.46f*j,44.4f+j*5.39f})*rx(.791),V{4.812,2.421,7.882},CastIron,.214,.441);
    if(highGate){
        // 仰角能看到东侧消波室后方的二道背板。向海的一侧有竖向施工缝，塔顶高于拍摄边界。
        // 上拱内缘的斜撑在手臂内侧露出。两层腹板和下缘横梁共同连接到后方的门架。
        M jack=at(V{13.571,80.237,-1.863})*rz(.327f);
        box(jack,V{3.231,32.816,2.173},Enamel,.117);
        box(jack*at(Z*1.221f),V{3.367,32.871,.367},Steel,.073);
        box(jack*at(V{1.34,0,1.43}),V{.316,32.76,.09},CastIron,.027);
        for(int j=0;j<2;j++){
            M side=jack*at(V{(j-.5f)*3.29f,0,.571});
            box(side,V{.24,32.914,2.577},CastIron,.044);
            for(int i=0;i<12;i++)bolt(side*at(V{0,-15.11f+i*2.741f,1.314}),.073,Steel);
        }
        M socket=jack*at(-Y*16.111f);
        box(socket,V{3.81,1.17,3.471},Oxide,.133);
        box(socket*at(Z*1.716f),V{3.42,.679,.114},Steel,.031);
        rod(I,pt(socket),V{34.83,52.71,-7.44},.771,Dark,24);
        rod(I,pt(socket),V{31.611,45.62,-12.44},.346,Piston,24);
        M lining=at(V{50.19,87.43,14.171})*ry(-.064);
        box(lining,V{87.174,176.19,4.762},CastIron,.111);
        for(int j=0;j<8;j++){
            M column=lining*at(V{(j-3.5f)*7.49f,0,2.372});
            box(column,V{7.461,154.46,.616},j%3==1?Dark:CastIron,.067);
            box(column*at(V{-3.713,0,.316}),V{.217,154.27,.217},Slate,.061);
        }
    }
    // 右侧主闸门。厚门翼最外端有越过铰点的包边，方形卡钳沿竖井布置。
    bone=GateB;
    // 主门是一整面折板，背海面嵌进墙体，外侧的迎雨面有深的弧形包边。
    auto frame=[](float u,float v,float w){
        float y=v*117.31f-5.381f;
        float ramp=ease(38.f,51.f,y);
        float x=-6.51f-.192f*y-.000387f*y*y;
        float z=2.927f+2.773f*ramp-.636f*ease(81.f,111.f,y);
        return V{x+21.077f*(u-1.f)+.141f*w,y,z+1.911f*(u-1.f)+w};
    };
    skin(I,17,79,frame,PortalWall,6.174);
    for(int n=0;n<3;n++){
        float u=.97f-.0241f*n;
        skin(I,3,67,[&](float x,float v,float d){return frame(u+.006f*x,v,.019f+d);},Dark,.041);
    }
    // 闸翼右侧受光宽度随折角改变，最后一段钢箍向上抬起，和检修孔形成不同的剪影。
    auto prow=[&](float u,float v,float d){
        V p=frame(1,v,0);
        float ledge=1.f-ease(.378f,.532f,v);
        float r=highGate?2.139f+1.47f*ledge+.137f*ease(.771f,1.f,v):1.776f+1.316f*ledge+.641f*ease(.771f,1.f,v);
        p+=V{.827f,-.337f,.759f}*(u*r);
        p+=V{-.691f,0,.744f}*(d+.271f*sinf(2.691f*u));
        return p;
    };
    skin(I,16,97,prow,Concrete,1.846);
    for(int j=0;j<(highGate?6:5);j++){
        // 门顶的第一道吊耳逆着灯光显影，靠近镜头的两道拉耳稍宽。
        float reach=j==5?.787f:j>=3?.817f:1.039f;
        float y=13.956f+j*18.917f+(j==5?2.43f:0.f);
        float v0=(y+5.381f)/117.31f;
        auto flange=[&](float u,float v,float w){
            V p=prow(.817,v0+v*.0291f,0);
            if(highGate)p+=V{u*8.081f,-2.113f*u-1.414f*u*u,2.313f*u-.577f*u*u}*reach;
            else p+=V{u*7.921f,-2.133f*u-1.684f*u*u,2.113f*u-.441f*u*u};
            return p+V{-.773f*w,.179f*w,w};
        };
        skin(I,32,5,flange,Concrete,4.143);
        skin(I,32,2,[&](float u,float v,float d){return flange(u,v*.042f,.011f+d);},Enamel,.061);
        skin(I,32,2,[&](float u,float v,float d){return flange(u,.947f+.051f*v,.024f+d);},Steel,.072);
    }
    if(highGate){
        // 下方插销座有一层沿门轴回包的护面，直升机的光斑越过凸面时向两侧拉开。
        auto latch=[&](float u,float v,float w){
            V p=frame(.786f+u*.209f,.376f+v*.131f,0);
            float arch=.59f+.917f*sinf(pi*u);
            return p+V{.12f,-.27f+.771f*u,w+arch*(.776f+.371f*sinf(pi*v))};
        };
        skin(I,18,12,latch,Concrete,.389);
        skin(I,3,11,[&](float u,float v,float w){return latch(.931f+.064f*u,v,w+.077f);},CastIron,.161);
        for(int k=0;k<3;k++)skin(I,14,3,[&](float u,float v,float w){return latch(u,.061f*k+.031f*v,.079f+w);},Enamel,.073);
    }
    M mast=at(V{-32.58,111.37,5.979})*ry(-.98f);
    box(mast*at(-Z*1.316f),V{2.47,2.61,3.517},Dark,.13,.316);
    cyl(mast,.821,.941,Flood,24,.18);
    // 检修孔藏在主门下部，远端灯塔扫过时短暂显露凹槽。
    for(int k=0;k<4;k++){
        V p=frame(.254f,.278f+.066f*k,.146f);
        M well=at(p)*ry(-.112f);
        box(well*at(Z*.021f),V{3.826,6.091,.113},Enamel,.049,.081);
        box(well,V{3.317,5.71,.327},CastIron,.161,.291);
        box(well*at(Z*.171f),V{2.996,5.23,.126},Black,.046);
        for(int l=0;l<21;l++)box(well*at(V{0,-2.161f+.221f*l,.23})*rx(.243),V{2.87,.051,.076},Dark,.019);
    }
    // 多跨开口随门翼沿轨道错动。内侧拱肋嵌在门厅中，深处还有一排暗拱。
    bone=GateA;
    box(at(V{-38.477,68.91,-12.29}),V{38.114,124.77,27.299},CastIron,.31);
    box(at(V{-11.081,58.81,-8.417}),V{22.036,129.42,16.271},PortalWall,.211);
    box(at(V{50.821,56.786,-5.54}),V{29.261,120.793,10.996},CastIron,.379);
    box(at(V{18.4,102.711,-21.986}),V{42.57,30.36,46.82},CastIron,.334);
    for(int side:{0,1}){
        M edge=axes(X*(side?1.f:-1.f),Y,Z,V{side?35.691f:0,0,0});
        polygon(edge*at(V{1.941,0,-.636}),{{-2.636,-3.911},{15.339,-3.91},{15.342,119.626},{-1.262,119.626},{-1.617,42.911},{-3.627,38.107}},1.718,CastIron,.261);
        for(int n=0;n<3;n++)box(edge*at(V{1.121f+n*.449f,58,1.011}),V{.116,111.42,.247},n?Dark:Steel,.041);
        for(int k=0;k<11;k++){
            M panel=edge*at(V{5.877,k*10.81f+5.417f,.344});
            box(panel,V{7.371,10.797,.197},Enamel,.036);
            box(panel*at(Y*3.241f),V{7.363,.218,.247},Oxide,.044);
            for(int l=0;l<6;l++)box(panel*at(V{l*1.141f-2.79f,1.931,.167}),V{.187,2.181,.351},Dark,.071);
            if(k>=9)continue;
            M knob=panel*at(V{-5.512,.163,-2.481});
            box(knob,V{3.178,4.859,4.701},Dark,.193,.413);
            cyl(knob*ry(pi/2),1.573,4.17,Oxide,16,.093);
            box(knob*at(V{-.867,.07,1.991}),V{.544,3.61,.31},Steel,.048);
            if(k==2||k==8)box(knob*at(V{-.917,-.447,2.32}),V{.117,.161,.271},Light,.019);
        }
        // 人行吊桥、拉索和换向梯井由岩壁向坞道伸出。
        for(int k=0;k<7;k++){
            float h=19.43f+8.57f*k;
            M bracket=edge*at(V{-2.86f,h,-16.741});
            box(bracket,V{9.447,.361,2.441},CastIron,.066);
            box(bracket*at(V{2.531,-.462,0}),V{3.61,.592,2.389},Enamel,.063);
            fence(bracket*at(Z*1.256f),9.46,.97,Steel,7);
            for(int r=0;r<5;r++){
                float u=(r-4)*1.637f;
                rod(bracket,V{u+.821f,.084,1.17},V{4.51f,5.89f+.286f*r,1.197},.037,Dark,6);
            }
        }
    }
    // 深门洞的侧墙盖住远处部分骨架，墙角的层叠间隙以不规则氧化痕区分。
    polygon(at(V{.832,0,2.409}),{{-12.17,16.11},{-3.774,16.12},{-3.774,35.1},{-1.771,36.9},{-1.77,39.1},{.814,41.21},{1.17,93.11},{-12.17,113.34}},3.216,PortalWall,.097);
    for(int j=0;j<24;j++){
        M sluice=at(V{.236,41.661f+j*2.171f,4.137});
        box(sluice,V{2.683,2.143,.44},j%2?PortalWall:CastIron,.061);
        if(j%6==2)box(sluice*at(V{-.944,0,.357}),V{.351,.091,.141},Fluorescent,.021);
    }
    // 主井边上的钢缆、铆板与四段竖向服务带。
    for(int lane=0;lane<3;lane++){
        M tube=at(V{-8.713f+lane*2.742f,66.831,4.319});
        box(tube,V{2.727,47.411,.243},lane==1?Enamel:Concrete,.019);
        for(int j=-15;j<=15;j++){
            M rail=tube*at(V{.4f,1.477f*j,.179});
            box(rail,V{1.931,.019,.057},Dark,.004);
            if(j%3==0)cyl(rail*at(X*.541f),.049,.129,Steel,7,.009);
        }
        for(int k=0;k<4;k++)rod(tube,V{.16f*k-1.316f,-23.61,.199},V{.16f*k-1.316f,23.411,.199},.038,CastIron,7);
    }
    // 站台的侧窗接住后方漫射光，厚涂层和压条保留接缝阴影。
    bone=Sluice;
    M sideWall=at(V{22.962,42.71,-25.671})*ry(-.447f);
    box(sideWall,V{30.811,63.71,5.44},Concrete,.17);
    for(int j=0;j<7;j++){
        for(int k=0;k<6;k++){
            M block=sideWall*at(V{(k-2.5f)*5.44f,9.63f*(j-3),2.571});
            box(block,V{5.411,9.571,.476},Concrete,.041);
            if(j==1&&k%3==0)box(block*at(V{0,.12,.514}),V{1.08,.46,.716},Light,.037,.081);
        }
        M land=sideWall*at(V{-2.643,9.361f*(j-3),6.713});
        box(land,V{8.315,.35,6.478},CastIron,.041);
        fence(land*at(Z*3.41f),8.319,.613,Dark,8);
        for(int k=0;k<4;k++)rod(land,V{-4.11f+2.673f*k,.1,3.191},V{-4.11f+2.673f*k,6.74,-3.934},.019,Steel,7);
    }
    bone=GateA;
    box(at(V{-8.917,39.57,1.961}),V{9.346,12.516,15.42},PortalWall,.237);
    // 室内侧的两层窄栈桥在低角度下压住亮墙。斜拉索实际伸入墙面。
    bone=Sluice;
    for(int k=0;k<2;k++){
        M platform=at(V{2.771,42.317f+6.911f*k,14.319})*ry(.046);
        box(platform,V{9.517,.233,3.411},CastIron,.047);
        box(platform*at(V{1.671,-.311,.281}),V{6.137,.463,2.731},Dark,.041);
        for(int l=0;l<7;l++){
            float x=-4.31f+1.437f*l;
            rod(platform,V{x,.03,1.581},V{x,.697,1.581},.029,Steel,7);
            rod(platform,V{x,.179,1.581},V{4.716,2.724f+.791f*l,-1.873},.026,CastIron,6);
        }
        rod(platform,V{-4.681,.69,1.581},V{4.681,.69,1.581},.034,Steel,7);
    }
    bone=GateA;
    M tower=at(V{-26.69,48.814,11.937})*ry(.39f)*rz(-.177f);
    box(tower,V{28.211,12.667,4.117},Concrete,.273);
    // 悬挑钢制走道上方的加劲腹板保留铆钉、排水管和抽空的桁架。
    M dockway=at(V{-24.79,50.711,16.193})*ry(.239f)*rz(-.163f);
    box(dockway,V{23.911,9.917,1.029},Concrete,.094,.106);
    for(int i=0;i<13;i++){
        M brace=dockway*at(V{-11.911f+1.976f*i,.074,.528});
        box(brace,V{.187,9.336,.12},CastIron,.021);
        for(int k=0;k<9;k++)bolt(brace*at(V{.021,1.086f*k-4.274f,.061}),.047,Oxide);
        if(i<12)rod(brace,V{.06,-3.642,.024},V{1.934,-4.973,.631},.051,Steel,6);
    }
    for(int v=0;v<4;v++)rod(dockway,V{-11.921,-4.94f+v*.253f,.647},V{11.931,-4.94f+v*.253f,.647},.073,v==2?Steel:Dark,8);
    fence(dockway*at(V{0,-4.836,.783}),23.971,1.139,Steel,17);
    for(int n=0;n<11;n++)box(tower*at(V{n*2.773f-13.89f,-.66,2.113}),V{.22,10.1,.331},CastIron,.014);
    for(int n=0;n<5;n++)box(tower*at(V{.41,2.981f-1.661f*n,2.271}),V{26.871,.133,.111},Steel,.021);
    fence(tower*at(V{0,-5.81,2.471}),27.91,1.33,CastIron,21);
    if(highGate){
        // 侧桥在钢缆外另有下挂的检修平台，朝向通道的末端逐层收窄，能从斜面下看到内墙灯光。
        polygon(at(Z*15.327f),{{-34.73,33.61},{-16.314,33.61},{-14.817,35.77},{-9.31,35.84},{-9.31,47.681},{-34.73,48.711}},2.476,Concrete,.211);
        polygon(at(Z*12.731f),{{-41.81,12.113},{-18.711,12.113},{-10.013,34.379},{-35.413,38.691}},5.617,CastIron,.19);
        M brace=at(V{-23.14,41.424,16.92});
        for(int v=0;v<13;v++)box(brace*at(V{2.23f*v-14.77f,.731,.073}),V{.139,9.83,.247},Enamel,.023);
        rod(brace,V{-7.691,-4.397,.419},V{9.616,4.44,.311},.116,Steel,8);
        rod(brace,V{-12.611,3.461,.371},V{4.631,-4.473,.391},.113,CastIron,8);
    }else box(at(V{-19.881,41.717,15.327}),V{22.1,13.889,2.476},Concrete,.21);
    for(int k=0;k<11;k++)box(at(V{-20.1,36.74f+.216f*k,16.73}),V{22.47,.125,.314},Steel,.047);
    // 海侧拱架沿纵深收分，背后是第二道错开的机库门。
    bone=Arcade;
    // 水闸下部斜向的抗推力支座与上方梯井相连。海面仰拍时，桁架侧面接住门内灯光。
    M buttress=at(V{36.73,26.13,5.337});
    for(int i=0;i<4;i++){
        M post=buttress*at(X*(2.103f+i*5.261f));
        box(post*at(V{0,19.714,-1.617}),V{5.417,40.416,3.39},i%2?Enamel:CastIron,.112);
        box(post*at(V{.161,19.676,.471}),V{3.961,40.136,.937},i%2?PortalWall:Enamel,.163);
        line(post,V{-1.64,0,.963},V{-1.64,39.68,.963},.19,.16,Steel);
        for(int j=0;j<3;j++){
            M part=post*at(X*(j*1.613f-1.643f));
            line(part,V{0,.19,.431},V{0,-8.971,8.931},.711,.941,j==0?Concrete:CastIron);
            line(part,V{0,.19,.48},V{0,-9.1,9.171},.519,1.139,j==0?Enamel:Oxide);
        }
    }
    M towerFace=buttress*at(V{-.931,0,1.667})*rz(-.063f);
    for(int j=0;j<6;j++){
        M panel=towerFace*at(Y*(j*6.367f));
        box(panel*at(V{-1.927,3.117,-.531}),V{4.719,6.216,.891},Concrete,.1);
        line(panel,V{-3.846,-.07,.167},V{-.184,5.917,.171},.773,.611,Steel);
        for(int i=0;i<2;i++){
            M guide=panel*at(V{i?-4.131f:-.077f,3.166,.137});
            box(guide,V{.494,6.366,1.017},Silver,.049);
            for(int k=0;k<3;k++){
                box(guide*at(V{.523,k*2.13f-2.137f,-.221}),V{1.136,1.246,1.284},Dark,.146);
                bolt(guide*at(V{.52,k*2.13f-2.137f,.467}),.233,Oxide);
            }
        }
        line(panel,V{-4.11,5.814,.617},V{.137,5.814,.637},.293,.361,Silver);
    }
    for(int i=0;i<2;i++){
        V a=V{-2.643f+.856f*i,-4.71,2.401};
        rod(towerFace,a,a+Y*37.417f,.061,Oxide,7);
        rod(towerFace,a+X*1.627f,a+Y*39.46f+X*1.627f,.041,Black,7);
        for(int j=0;j<11;j++){
            V p=a+Y*(j*3.797f);
            rod(towerFace,p,p-Z*2.131f,.051,Steel,7);
        }
    }
    for(int j=0;j<83;j++){
        V p={-2.643f,j*.394f-1.971f,2.39};
        rod(towerFace,p,p+X*.87f,.038,Steel,6);
    }
    auto rib=[&](M frame,int num,float width,float radius,float floor,float rise,float span){
        auto pos=[&](float arc,float r,float z){
            float a=arc*pi;
            return V{(width+r)*cosf(a),floor+(rise+r)*sinf(a),z};
        };
        int count=num?29:43;
        for(int k=0;k<count;k++){
            float u0=(k+.023f)/count,u1=(k+.987f)/count;
            skin(frame,3,3,[&](float u,float v,float d){
                return pos(mix(u0,u1,u),v*radius,span*.5f+d);
            },k%5==3?Enamel:Concrete,span);
        }
        for(float r:{.13f,radius-.13f}){
            skin(frame,count*3,2,[&](float u,float v,float d){
                return pos(u,r+v*.18f,span*.5f+.156f+d);
            },Steel,.186);
            for(int n=1;n<45;n++)bolt(frame*at(pos(n/45.f,r+.07f,span*.5f+.16f)),.086,Dark);
        }
        for(int k=0;k<5;k++){
            skin(frame,count*2,2,[&](float u,float v,float d){
                return pos(u,-.131f-d,span*(.216f*k+.116f*v-.46f));
            },CastIron,.229);
        }
        for(int side:{-1,1}){
            M foot=frame*axes(X*side,Y,Z)*at(V{width+radius*.5f,0,0});
            polygon(foot,{{-3.431,8.31},{4.181,8.31},{1.331,floor},{-1.477,floor},{-1.197,24.931}},span,Concrete,.103);
            for(int j=0;j<6;j++){
                float h=j*7.381f+13.666f;
                M ledge=foot*at(V{-3.316f,h,1.011f});
                if(pierLights&&side==1)ledge=ledge*rz(.214f);
                box(ledge,V{6.916,.311,4.601},CastIron,.061);
                fence(ledge*at(Z*2.307f),6.93,.891,Steel,6);
                for(int n=0;n<4;n++){
                    rod(ledge,V{-3.351f+1.381f*n,.04,2.099},V{2.43f,4.886f+.116f*n,.927},.051,CastIron,6);
                    rod(ledge,V{.881,0,-.86f+n*.633f},V{1.13,-1.361,.114f+n*.484f},.077,Steel,6);
                }
                box(ledge*at(V{-1.751,-.371,1.714}),V{1.076,.341,.631},Fluorescent,.084);
            }
        }
    };
    for(int n=0;n<5;n++){
        M frame=at(V{13.113,0,-10.331f-n*17.911f});
        rib(frame,n,12.37,3.163,56.619,19.386,3.741);
        if(pierLights&&n==0){
            // 旧闸口的向海侧有叠合护壁。三道窄窗向内退让，显出隐藏在上层钢板下的弧光。
            M shield=frame*at(V{14.11,55.01,3.61})*ry(-.283f);
            polygon(shield,{{-3.014,-14.817},{1.137,-12.413},{4.913,-3.517},{5.77,9.991},{1.731,7.41},{-1.316,5.317}},1.273,Concrete,.127);
            for(int j=0;j<3;j++){
                M rail=shield*at(V{1.747,-9.47f+4.176f*j,.811})*rz(.389f);
                box(rail,V{7.14,.297,.531},CastIron,.054);
                box(rail*at(-Y*.241f),V{6.847,.071,.297},Steel,.026);
                box(rail*at(V{-.417,-.437,.174}),V{.847,.234,.316},Fluorescent,.047);
                rod(rail,-X*1.213f,V{1.991,2.171,-.316},.069,CastIron,8);
            }
            M tie=frame*at(V{13.291,68.13,7.814})*rz(.491f);
            box(tie,V{2.831,18.337,3.041},CastIron,.166);
            // 压杆顶端接进灯架，上口有一对耳板，另一端沉进护壁。斜向的横梁分出明暗两侧。
            M cover=frame*at(V{9.617,75.437,5.113})*rz(-.391f);
            box(cover,V{6.341,3.317,6.661},Dark,.177,.273);
            rod(cover,V{1.941,-1.731,-.471},V{4.937,6.317,-.491},.491,Enamel,13);
            rod(cover,V{-2.317,-.471,1.417},V{3.176,6.317,.471},.273,Slate,13);
            polygon(frame*at(Z*6.361f),{{12.381,65.213},{16.123,57.316},{20.411,59.904},{20.417,76.101},{9.141,77.216}},3.891,CastIron,.171);
            box(frame*at(V{16.39,57.611,5.39})*rz(.434f),V{3.771,6.413,5.741},Dark,.171);
            for(int j=0;j<3;j++){
                M bank=frame*at(V{9.417,37.811f-7.381f*j,2.419});
                line(bank,V{-.241,.113,0},V{3.749,.421,-.091},.293,.347,Steel);
                rod(bank,V{.031,.117,.133},V{3.876,4.31,-.419},.061,CastIron,9);
                box(bank,V{.491,.27,.941},Enamel,.097);
                box(bank*at(V{-.057,-.164,.184}),V{.413,.147,.431},Fluorescent,.061);
            }
            box(tie*at(X*1.249f+Z*1.211f),V{.413,16.737,.437},Enamel,.017);
            for(int j=-2;j<3;j++)bolt(tie*at(V{1.313,j*3.191f,1.414}),.157,Steel);
        }
        for(int s:{-1,1}){
            M beam=frame*axes(X*s,Y,Z)*at(V{12.837,60.373,2.071});
            line(beam,V{1.53,-2.71,0},V{-3.971,13.277,0},1.091,.771,Concrete);
            line(beam,V{1.53,3.417,.1},V{-8.663,17.441,.1},.711,.761,Enamel);
            for(int k=0;k<4;k++)rod(beam,V{.47f*k-1.337f,.614,.557},V{-.171f*k-6.26f,14.347,.557},.049,Steel,6);
        }
    }
    M lip=pierLights?at(V{11.137,74.019,-8.731})*rz(-.039f):at(V{12.03,75.197,-8.737})*rz(-.021f);
    box(lip,V{23.921,5.787,3.112},Oxide,.177,.427);
    for(int k=0;k<11;k++){
        M col=lip*at(V{1.951f*(k-5),0,1.773});
        box(col,V{1.841,4.831,.83},CastIron,.091,.19);
        for(int row=0;row<2;row++){
            float y=pierLights?1.317f*(row-.5f):1.921f*row-.947f;
            if(pierLights){
                float tide=1.01f+.197f*sinf(k*1.421f);
                box(col*at(V{0,y+.113f*cosf(.831f*k+row),.427}),V{1.667,1.074f*tide,.197},Flood,.067,.061);
            }else box(col*at(V{0,y,.427}),V{1.631,.941,.197},Flood,.067,.061);
            if(pierLights){
                for(int l=0;l<2;l++)box(col*at(V{(l-.41f)*1.165f,y,.681})*rz(.431f),V{.119,1.371,.141},CastIron,.021);
                box(col*at(V{-.841,y+.171f,.541}),V{.193,1.491,.311},Black,.023);
            }
            for(int j=0;j<4;j++)rod(col,V{j*.413f-.62f,y-.48f,.517f},V{j*.413f-.62f,y+.48f,.517f},.029,Steel,6);
        }
    }
    if(pierLights){
        // 海向止水闸的闭锁齿和顶拱的支承梁。雨水从突出的止挡边往下冲刷。
        for(int k=0;k<8;k++){
            M tooth=at(V{2.183,29.491f+6.441f*k,3.413});
            box(tooth,V{1.341,2.347,2.381},CastIron,.093,.317);
            box(tooth*at(V{-.911,.316,.947}),V{.874,.736,1.771},Dark,.093);
            rod(tooth,V{.171,.043,.841},V{.171,.043,1.261},.273,Oxide,16);
        }
        M well=at(V{49.631,62.497,6.814});
        polygon(well,{{3.911,-51.11},{9.141,-51.114},{8.441,4.41},{5.711,22.01},{3.911,22.011}},3.13,PortalWall,.133);
        box(well*at(V{6.416,-15.711,.537}),V{3.171,67.713,2.136},CastIron,.247);
        for(int k=0;k<11;k++){
            M groove=well*at(V{5.421,18.13f-6.176f*k,1.731});
            box(groove,V{3.613,.316,.661},Dark,.043);
            bolt(groove*at(X*.811f+Z*.339f),.079,Steel);
        }
        M fascia=at(V{26.741,91.377,5.621})*rz(-.061);
        box(fascia,V{64.477,3.441,8.919},PortalWall,.344);
        box(fascia*at(V{-.174,-2.117,2.567}),V{63.717,1.771,3.711},CastIron,.134);
        for(int k=0;k<15;k++){
            M lintel=fascia*at(V{3.791f*(k-7),-3.471,1.911});
            box(lintel,V{.349,5.677,3.417},Slate,.067);
            rod(lintel,V{0,-2.841,-1.413},V{0,1.116,2.331},.13,Steel,9);
        }
    }
    M upright=at(V{31.471,43.64,4.113});
    box(upright,V{5.016,62.915,4.112},CastIron,.241,.316);
    for(int i=0;i<13;i++){
        M plate=upright*at(V{-1.316,4.693f*(i-6),1.064});
        box(plate,V{2.737,3.541,3.91},Enamel,.091,.343);
        for(int j=0;j<4;j++)box(plate*at(V{1.671,.713f*j-.994f,2.133}),V{3.011,.227,.17},Steel,.047);
        box(plate*at(V{1.394,.17,2.307}),V{.36,3.396,.39},i%3?Fluorescent:Steel,.071);
    }
    M cornice=at(V{-11.713,64.631,8.391});
    box(cornice,V{8.47,69.47,2.039},PortalWall,.071,.467);
    box(cornice*at(V{3.113,.711,1.07}),V{.417,63.717,.161},Steel,.039);
    box(cornice*at(V{3.035,24.63,1.19}),V{.191,31.117,.111},Flood,.031);
    for(int k=0;k<6;k++){
        M bar=cornice*at(V{-5.41f+.217f*k,.496,1.09});
        cyl(bar*rx(pi*.5f),.091,62.11,k%3?CastIron:Steel,10);
    }
    // 海堤前缘保护齿轨和检修线，依次布置平顶块和倾斜的护板。
    box(at(V{5.831,5.861,12.94}),V{49.361,19.24,24.791},PortalWall,.237,.727);
    for(int j=0;j<16;j++)box(at(V{-16.717f+3.021f*j,11.74,25.618})*rx(-.474),V{2.987,8.737,.54},j<13?PortalWall:CastIron,.141);
    M nose=at(V{30.214,10.39,21.17})*ry(.281f);
    for(int k=0;k<6;k++){
        M plate=nose*at(V{1.426f*k,.094f*k,-.041f*k})*rx(-.311f)*rz(.026f);
        box(plate,V{1.411,10.169,1.84},CastIron,.061);
        for(int j=0;j<5;j++)bolt(plate*at(V{.521,1.937f*(j-2),.94}),.061,Oxide);
        box(plate*at(V{0,1.669,.945}),V{1.293,5.864,.173},Enamel,.08);
        rod(plate,V{.471,-4.71,.967},V{.471,1.901,.967},.066,Steel);
    }
    fence(nose*at(V{3.47,-4.311,3.067}),11.4,1.53,Steel,12);
    // 扶壁截面随高度向内收，露出冷光下的拉索与人行平台。
    bone=GateA;
    for(int j=0;j<6;j++){
        M arch=at(V{17.84,-4.443,-14.74f-20.83f*j});
        for(int s:{-1,1}){
            M pier=arch*axes(X*s,Y,Z);
            polygon(pier,{{12.091,6.496},{21.187,6.496},{21.187,89.687},{17.173,89.687},{13.574,65.24}},4.314,Concrete,.17);
            box(pier*at(V{19.174,49.761,-7.716}),V{1.647,82.971,18.714},PortalWall,.117);
            M lintel=pier*at(V{12.179,81.926,1.21});
            line(lintel,V{2.31,-14.12,0},V{-8.51,5.619,0},2.391,2.097,Concrete);
            line(lintel,V{.143,-7.84,.127},V{5.32,5.316,.139},1.991,2.133,Concrete);
            for(int k=0;k<3;k++){
                M brace=pier*at(V{14.817,22.861f+15.641f*k,2.791});
                box(brace,V{1.99,.621,1.581},Dark,.061);
                box(brace*at(V{-.661,-.317,.66}),V{.872,.324,.356},Fluorescent,.056);
            }
        }
        box(arch*at(V{0,87.172,0}),V{35.762,4.763,4.316},Concrete,.327);
        box(arch*at(V{0,83.911,2.546}),V{34.437,1.831,1.271},CastIron,.136);
        if(j==0)bone=Sluice;
        if(j==0)for(int i=0;i<12;i++)
            box(arch*at(V{(i-5.5f)*2.764f,83.96,3.237}),V{2.59,1.211,.171},j==0?Flood:Enamel,.076);
        bone=GateA;
    }
    box(at(V{17.351,9.767,-16.233}),V{41.41,12.417,38.747},PortalWall,.217);
    box(at(V{17.84,56.48,-109.12}),V{41.41,106.12,3.47},CastIron,.217);
    for(int j=0;j<5;j++){
        M wing=at(V{31.84,19.11f+11.82f*j,-26.431});
        box(wing,V{5.774,.36,12.147},Enamel,.063);
        for(int k=0;k<6;k++){
            float z=-5.15f+k*1.997f;
            rod(wing,V{1.59,6.16,z+1},V{-2.716,.201,z},.047,Steel,7);
        }
        box(wing*at(V{-2.221,-.319,3.622}),V{1.46,.539,.84},Fluorescent,.064);
    }
    for(int x:{-1,1}){
        M rail=axes(X*x,Y,Z,V{17.191,15.96,-33.47});
        for(int j=0;j<6;j++){
            M strut=rail*at(V{17.13,0,-j*12.79f});
            box(strut,V{1.931,1.1,12.77},Steel,.164);
            box(strut*at(V{0,.81,-4.614}),V{.881,.561,1.361},Amber,.06);
        }
    }
}
}
