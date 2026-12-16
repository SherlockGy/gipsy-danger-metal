#include "Model.hpp"
namespace sea {
// 从两条手臂之间能看到外港的闸肩和防波堤。支撑杆、检修灯和护墙共用同一透视。
void Model::breakwater(){
    bone=Dock;
    // 海堤尽头的引导灯在近臂抬起时从左下方露出，水面与钢架接到同一盏灯的反射。
    // 前臂下缘短暂露出引航塔。门架、楼梯和灯杯都在海堤的纵深中，抬镜后会再次被胸前肋板遮住。
    M tower=at(V{-4.714f,16.637f,-21.14f})*ry(-.419f);
    girder(tower*at(V{.37f,-1.271f,.37f})*rz(.013f),8.673f,.611f,1.137f,13,Steel);
    for(float side:{-1.f,1.f}){
        M base=tower*at(V{side*3.273f,-4.411f,0.f});
        box(base,V{.417,9.1,.516},Steel,.117f,.081f);
        rod(tower,V{side*3.214f,-.89f,.111f},V{-.13f,-3.471f,.111f},.117f,Slate);
        for(int k=0;k<4;k++)box(base*at(V{0,1.171f*k,.261f}),V{.427,.374,.051},k%2?ChromeYellow:Oxide,.027f,.041f);
    }
    M gantry=tower*at(V{-.183f,-1.017f,1.47f});
    fence(gantry,7.881f,1.137f,Steel,11);
    for(int j=0;j<8;j++){
        M foot=tower*at(V{-.467f*j+1.571f,-.341f*j+.297f,1.417f});
        box(foot,V{.637,.093,.811},Steel,.026f,.014f);
        box(foot*at(Z*.427f),V{.434,.097,.047},j%3?ChromeYellow:Light,.016f);
    }
    for(int j=0;j<5;j++){
        M cup=tower*at(V{-2.231f+1.177f*j,.561f+.037f*j,.417f})*rx(-.113f);
        box(cup,V{.871,.511,.37},Enamel,.043f,.067f);
        lamp(cup*at(Z*.177f),4,.191f,j!=2?Fluorescent:Light);
        box(cup*at(V{0,.324,.111}),V{.961,.057,.514},Steel,.027f,.021f);
    }
    M mast=at(V{-15.371,4.491,-23.91})*ry(-.557f);
    for(float s:{-1.f,1.f}){
        M post=mast*at(X*(s*3.391f));
        cyl(post*at(-Y*7.611f)*rx(pi/2),.736,15.441,CastIron,16,.061);
        for(int j=0;j<7;j++)cyl(post*at(-Y*(j*.831f+.714f))*rx(pi/2),.781,.151,j==1?ChromeYellow:Steel,24,.023);
        rod(mast,V{s*3.391f,0,0},V{-s*3.391f,-4.217,0},.116,Steel);
        box(post*at(Y*.916f),V{.191,2.231,.213},Enamel,.017);
        lamp(post*at(V{0,1.973,.16})*rx(-.291),3,.136,Fluorescent);
    }
    girder(mast*at(-Y*.527f),8.611,.931,2.047,12,Steel);
    box(mast,V{8.94,.237,2.431},CastIron,.052,.061);
    fence(mast*at(V{0,.131,1.141}),8.83,1.173,Steel,12);
    for(int k=0;k<7;k++){
        float x=k*1.104f-3.337f;
        box(mast*at(V{x,.033,1.231}),V{.831,.091,.091},k%2==0?Light:ChromeYellow,.009);
        if(k%2==0)lamp(mast*at(V{x,.551,-.449})*rx(-.41),3,.269);
    }
    M lens=mast*at(V{-1.419,1.621,.057})*rx(-.071);
    cyl(lens,.861,.711,Dark,28,.061);
    cyl(lens*at(Z*.371f),.691,.124,Fluorescent,28,.031);
    ring(lens*at(Z*.459f),.82,.704,.244,ChromeYellow,28,.019);
    for(int j=-3;j<=3;j++)box(lens*at(V{0,j*.187f,.476}),V{1.37,.041,.137},Oxide,.009);
    M channel=at(V{4.83,15.489,-65.14})*ry(-.13);
    M frame=channel*at(Y*9.719f);
    // 远臂后方是落潮的岬岸。轮廓随坡面和植被起伏，将远处的海天分开。
    for(int n=0;n<2;n++){
        patch(I,383,14,[&](float u,float v){
            float x=72.31f+429.7f*u;
            float peak=23.7f+44.1f*bell(x-267.f,91.3f)+37.7f*bell(x-362.f,61.4f)
                +18.31f*bell(x-153.f,57.f)-n*9.7f;
            float r=2.357f*sinf(x*.149f+1.742f*v)+1.716f*sinf(x*.2147f+v)+1.16f*cos(x*.618f+v*3);
            float z=-71.337f-.5f*x*.083f+35.71f*n-26.f*v+r*2.419f;
            return V{x+.37f*r,mix(-31.f,peak+r,v),z};
        },n?Granite:Asphalt);
    }
    // 拱肋的前缘带齿，空隙露出被水汽遮蔽的第二层灯组和腹杆。
    for(int k=0;k<32;k++){
        float a=(k+.5f)*pi/32;
        M b=frame*rz(a)*at(X*27.6f);
        box(b,V{2.61,2.652,4.68},CastIron,.111);
        box(b*at(Z*2.617f),V{1.346,2.534,.581},Dark,.093);
        box(b*at(V{-.758,.016,2.451}),V{.319,2.423,.873},Steel,.041);
        if(k%6==0)lamp(b*at(V{-1.41,0,2.952})*ry(-.651),3,.257);
        line(b,V{-6.1,-1.311,-12.78},V{-2.221,1.371,-12.78},.44,.46,Steel);
        line(b,V{-6.1,1.376,-12.78},V{-2.221,-1.294,-12.78},.229,.251,Enamel);
        box(b*at(V{-4.29,0,-13.61}),V{5.02,2.873,1.198},k%3==0?Fluorescent:Enamel,.018);
    }
    for(int k=0;k<17;k++){
        M m=channel*at(V{0,k*2.056f-13.36f,-22.017});
        float len=49.1f-max(0,k-14)*4.1;
        box(m,V{len,1.891,1.62},k%5==1?Fluorescent:Concrete,.069);
        for(int j=0;j<5;j++){
            float s=j-2.f;
            M panel=m*at(V{9.511f*s,.18,1.674});
            box(panel,V{.61,2.114,.846},Steel,.117);
            box(panel*at(V{1.491,.577,.149}),V{3.601,.19,.46},Dark,.071);
            if((k+j)%3==2)box(panel*at(V{.69,.059,.219}),V{1.843,.361,.511},Light,.013);
        }
    }
    for(float s:{-1.f,1.f}){
        M side=channel*axes(X*s,Y,Z);
        for(int k=0;k<7;k++){
            M block=side*at(V{31.61f+4.74f*k,-4.196,1.617f*k})*ry(-.188f);
            float high=44.1f+10.931f*bell(k-1.341f,2.611f)+19.51f*bell(k-4.116f,2.376f);
            box(block*at(Y*(.5f*high-21.)),V{4.916,high,13.613},Concrete,.326,.06);
            for(int n=0;n<6;n++){
                M balcony=block*at(V{0,-7.31f+7.71f*n,7.11f});
                box(balcony,V{4.841,.726,1.43},Dark,.086);
                for(float h:{.31f,1.411f})line(balcony,V{-2.34,h,.61},V{2.34,h,.61},.087,.097,Steel);
                for(int j=0;j<5;j++)rod(balcony,V{-2.27f+j,0,.61},V{-2.27f+j,1.433,.61},.054,Steel,8);
                if(n<5&&(k+n)%3==1)lamp(balcony*at(V{0,-.419,1.123}),4,.277,Fluorescent);
            }
        }
        box(side*at(V{49,-2.67,-9.91}),V{104,33,24},Asphalt,.611);
        for(int n=0;n<18;n++){
            M lampBar=side*at(V{15.41f+n*4.316f,8.784f,.861f});
            box(lampBar,V{.141,5.94,.281},Black,.023);
            lamp(lampBar*at(Y*2.96f),3,.314);
        }
    }
}
// 从外海望向基地。房顶透光、塔吊和闸内桁架按透视缩到画面中的几十像素。
void Model::headland(){
    bone=Dock;
    M h=at(V{-80.11,0,-711.});
    auto silhouette=[](float x){
        return 48.f+149.f*bell(x+229.f,162.f)+85.f*bell(x-141.f,179.f)+46.37f*bell(x-383.61f,157.3f)
            +35.f*bell(x-517.f,143.f)+29.f*bell(x+493.f,124.f)+6.6f*sinf(x*.043f)+2.9f*sinf(x*.071f);
    };
    // 前后两道山脊相互遮挡，底部没入海面，洞口位置向内退让。
    for(int j=0;j<2;j++){
        patch(h,531,19,[&](float u,float v){
            float x=(u-.46f)*1550.f+212.f*ease(.863f,1.f,u);
            float r=7.76f*sinf(.017f*x+v*1.3f)+1.76f*sinf(x*.117f-3.1f*v)+.89f*cosf(.4292f*x+v*7.79f);
            float cut=ease(31.f,103.f,fabsf(x));
            float tall=j==1?(.694f+.073f*cosf(.0141f*x))*silhouette(x):silhouette(x+19.f);
            // 海岬右侧一直伸到风暴云下方，近岸的两层断崖在透视中错开。
            float shelf=ease(326.f,598.f,x);
            float ledge=55.617f*bell(x-587.f,214.f)+58.77f*bell(x-797.f,236.f);
            tall+=shelf*(ledge+7.67f*sinf(.019f*x)+3.773f*cosf(.047f*x))*(j?.87f:1.f);
            float y=-27.f+(27.f+tall+r)*v;
            float z=(j?27.f:-82.f)+cut*(41.f-51.f*v)-95.f*(1.f-cut)+r*1.26f;
            z+=211.f*ease(461.f,981.f,x);
            return V{x+.197f*r,y,z};
        },j?Granite:Concrete);
    }
    M front=h*at(Y*15.46f);
    // 拱肩只在远景保留外轮廓。门内留一条可透过铁路井看到的检修通道。
    box(front*at(V{0,-11,1}),V{107.f,22.f,41.f},Black,0);
    box(front*at(V{0,41,-33}),V{59,85,1},Silver,0);
    for(int k=0;k<18;k++){
        float y=2.14f+4.581f*k;
        M m=front*at(V{0,y,-26+4.137f*sinf(k)});
        box(m,V{59,1.417f+.74f*rnd(k+83),4.3},k==1||k==4||k==15?Light:Steel,0);
        // 闸后是两列错开的检修层，热灯透过横梁和吊车的遮挡，不能形成等距点阵。
        float side=k<7?1.f:-1.f;
        if(k%3!=0)box(m*at(V{(rnd(k+614)-.47f)*15,-.93,.913}),V{7.71f+rnd(k+97)*16.9f,.617f+1.72f*rnd(k+11),2.73},k%4?Fluorescent:Light,0);
        if(k%2)girder(m*at(V{side*4.1f,.19,4.11})*rz(side*.027),41.f,2.31,1.41,8,Dark);
        for(int s:{-1,1}){
            float x=s*(12.f+rnd(k+39*s)*11.45f);
            box(m*at(V{x,-.794,2.671}),V{2.19f+rnd(k+9*s)*10.f,.9f+1.36f*rnd(k-18*s),1},k%3==0?Amber:Light,0);
            if(k%2==1)box(m*at(V{3.416f*s,1.823,2.91}),V{2.261,1.291,1.073},Fluorescent,0);
        }
    }
    M crane=front*at(V{-4.91,0,-4.71});
    for(int j=0;j<14;j++){
        M stage=crane*at(V{0,6.117f*j,0});
        line(stage,V{-11,0,3},V{9,4.617,2.91},.997f,.911f,j==3||j==11?Light:Slate);
        line(stage,V{10,0,1},V{-9,6,1},1.113f,1.167f,Steel);
        if(j<11&&j!=4)box(stage*at(V{9.131,1.1,2.41}),V{3.14,5.731,1.391},j%3==2?Black:Dark,.01);
    }
    for(int k=0;k<9;k++){
        float x=(k-4)*5.73f+.661f*sinf(k*11.4f);
        box(front*at(V{x,41.3,-17.8}),V{1.37f+1.67f*rnd(k),82.6f,2.113f},k%3==0?Dark:Steel,0);
    }
    for(int k=0;k<5;k++)girder(front*at(V{0,8.637f+14.971f*k,-11.117f}),54.f,3.27f,2.14f,12,k==4?Black:Steel);
    for(int s:{-1,1}){
        M side=front*axes(s*X,Y,Z);
        polygon(side,{{11,0},{32,0},{32,82.1},{18,82.1},{26,68},{26,21}},18,Steel,.18);
        box(side*at(V{33,52,1}),V{11.647,104,21},Black,.41);
        box(side*at(V{39.37,49,2}),V{4.22,111.61,19.61},Dark,.24);
        girder(side*at(V{35.4,54,13.97})*rz(pi*.5f),108,5.81,3.73,19,Dark);
        box(side*at(V{25.17,44,4.6}),V{s>0?4.91f:1.941f,52,4.71},s>0?Light:Silver,0);
        for(int j=0;j<5;j++)box(side*at(V{19.f+1.91f*j,32.f+j*6.f,7.31}),V{.741,34.641,1.211},s>0?Fluorescent:Dark,0);
        line(side,V{4.17,73.1,8.91},V{22.61,69.13,9.31},2.16,1.14,Fluorescent);
        line(side,V{33.17,82.1,16.91},V{40.61,109.13,16.91},1.16,1.14,s>0?Steel:Fluorescent);
        line(side,V{41.f,106.16f,16.91f},V{77.41f,91.77f,20.13f},.817,.911,Steel);
        line(side,V{23,19,8},V{14.69,2.11,8},2.041,2.311,Amber);
        line(side,V{27,15,12},V{22.69,2.11,12},1.131,2.311,Silver);
        line(side,V{31.9,113.76,10},V{34.171,92.71,10},1.867,1.1,Light);
        line(side,V{17.717,116,10},V{19.847,106.113,10},1.114,1.1,Fluorescent);
        box(side*at(V{32.8,102,13}),V{5.343,2.11,3.211},Light,0);
        for(int k=0;k<9;k++){
            M f=side*at(V{30.13f,3.131f+11.796f*k,14.61});
            box(f,V{6.11,1.37,3.61},k%4==1?Silver:Dark,0);
            if(k%2)box(f*at(V{3.1,1.67,1.9}),V{.82,.63,.91},Fluorescent,0);
        }
    }
    polygon(front*at(V{0,0,4.6}),{{-33,64},{-24,74},{-12,79.5},{0,81.4},{12,79.5},{24,74},{33,64},{31,109},{-31,109}},18,Black,0);
    for(int k=0;k<17;k++){
        M arch=front*at(V{0,50.71,13.86})*rz((k-8)*.144f);
        box(arch*at(Y*30.53f),V{4.23f,2.13f,1.6f},k%7==1?Light:k%3==0?Amber:Steel,0);
    }
    girder(front*at(V{0,91.7,16}),68.f,6.61,4.01,9,Dark);
    girder(front*at(V{0,46.7,-4.4}),58.f,2.913,4.01,14,Dark);
    // 入口下缘的泊位、混凝土护岸和岸边几组引导灯。
    for(int k=0;k<18;k++){
        M m=h*at(V{(k-9)*12.17f,4.26f,17.52f+rnd(k+733)*6.17f});
        box(m,V{13.31f,10.1f+rnd(k+174)*3.231f,18.69f},Dark,0);
        if(k%3==1)box(m*at(Y*6.76f+Z*8.f),V{1.63,.819,.517},Fluorescent,0);
    }
}
}
