#include "Model.hpp"
namespace sea {
// 近距离才能看见的检修层，包含防滑条、通气孔、沉头紧固件与检修编号。
void Model::details(){
    bone=Head;
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        for(int k=0;k<8;k++){
            M slat=m*at(V{2.929,.237,-1.298})*ry(1.865)*rz(.116)*at(V{(k-4)*.109f,0,0});
            box(slat*ry(-.399),V{.069,.661,.098},Slate,.013);
        }
        M side=m*at(V{2.572,-.443,1.981})*ry(.973)*rz(.491);
        box(side,V{1.08,.283,.085},Dark,.019,.056);
        box(side*at(Z*.047f),V{.784,.157,.018},Code,.004);
        M ear=m*at(V{2.893,-.671,-.921})*ry(pi/2);
        for(int j=0;j<16;j++)box(ear*rz(j*tau/16)*at(V{0,.831,-.18}),V{.091,.086,.271},Slate,.011);
    }
    bone=Chest;
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        M neck=m*at(V{0,7.432,0})*rx(-pi*.5f);
        for(int j=0;j<12;j++){
            M a=neck*rz(-j*pi/12);
            lathe(a,{{3.4,.105},{3.64,.171},{3.78,.473},{3.991,.375},{4.02,.081}},Slate,4,.015,.241);
            for(int k=0;k<3;k++)box(a*rz(.041f+.0642f*k)*at(V{3.826,0,.47}),V{.231,.121,.083},Dark,.012);
        }
        for(int k=0;k<5;k++){
            float a=.291f+.285f*k;
            M stud=m*at(V{3.33f*sinf(a),7.761f,3.33f*cosf(a)})*ry(a);
            box(stud*rx(-.365),V{.369,.618,.417},Dark,.044,.052);
            bolt(stud*at(V{0,.157,.201}),.075);
        }
        M steel=m*at(V{7.872,-.62,4.89})*ry(.665)*rz(.226);
        for(int j=0;j<14;j++){
            float f=(j-6)*.11f;
            box(steel*at(V{f,0,0}),V{.041,.42,.086},Slate,.009);
        }
    }
    // 涡轮内圈有两排横向支承，进气口与发光层之间留出可辨识的纵深。
    size_t turbine=verts.size();
    M front=at(V{0,-.614,7.071})*rx(.102);
    for(int k=0;k<48;k++){
        M r=front*rz(k*tau/48);
        lathe(r,{{3.526,.186},{3.601,.813},{3.591,.954},{3.464,.946},{3.382,.176}},k%3==0?Brass:Dark,3,.004,.117);
        box(r*at(V{.203,3.799,1.154}),V{.146,.097,.073},Dark,.016);
        if(k%3==0)box(r*at(V{0,3.985,1.146}),V{.094,.206,.067},Silver,.011);
    }
    for(float radius:{1.58f,2.98f})ring(front*at(Z*.831f),radius,radius-.049f,.095,Dark,112,.009);
    for(int k=0;k<16;k++){
        M r=front*rz(k*tau/16+.14f);
        for(float radius:{1.554f,2.955f})box(r*at(Y*radius+Z*.899f),V{.064,.096,.062},Brass,.008);
    }
    bone=Fan;
    for(int k=0;k<13;k++){
        M rim=rz(k*tau/13);
        for(int l=0;l<3;l++)patch(rim,2,15,[&](float u,float v){
            float r=v*.903f+2.29f;
            float q=(r-1.04f)/2.33f;
            float a=.127f*q+.059f*q*q+(.441f+.153f*l+.047f*u)*(.139f-q*.086f);
            return V{r*sinf(a),r*cosf(a),.55f-.208f*q+.113f*(.441f+.153f*l+.047f*u)+.004f};
        },Steel);
        box(rim*at(V{.035,1.317,.907})*rz(-.14f),V{.126,.265,.222},Slate,.02);
    }
    fit(turbine,V{.833,.833,.919},V{0,-.614,7.071});
    bone=Hips;
    M back=at(V{0,.22,-5.39})*ry(pi);
    polygon(back,{{-2.64,-2.933},{2.64,-2.933},{3.91,-.877},{3.562,2.776},{-3.562,2.776},{-3.91,-.877}},.525,Dark,.079,.05,true);
    polygon(back*at(Z*.281f),{{-2.41,-2.65},{2.41,-2.65},{3.658,-.779},{3.206,2.52},{-3.206,2.52},{-3.658,-.779}},.29,Blue,.061,.014,true);
    box(back*at(V{0,1.26,.449}),V{3.12,.537,.088},Code,.008);
    for(int j=0;j<7;j++)box(back*at(V{0,.545f-.294f*j,.431})*rx(-.56f),V{3.789f-.132f*j,.158,.221},Slate,.027);
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        for(int j=0;j<3;j++){
            M f=m*at(V{2.676,.151f-.702f*j,-5.884})*ry(pi);
            bolt(f,.149);
        }
        box(m*at(V{4.287,.648,-5.299})*ry(pi-.22f),V{.258,2.137,.196},Red,.039);
        bone=Spine;
        for(int k=0;k<5;k++){
            M spine=m*at(V{2.484f,3.42f-k*1.347f,-4.413f+.161f*k})*ry(pi-.336f);
            box(spine,V{1.41,1.08,.89},Dark,.087,.181);
            box(spine*at(Z*.47f),V{.89,.748,.32},Slate,.071,.092);
            for(float x:{-.31f,.31f})bolt(spine*at(V{x,0,.633}),.101);
        }
        for(int k=0;k<3;k++){
            float x=1.61f+k*.384f;
            hose(m,V{x,4.711,-5.96},V{x+.86f,-.841,-6.312},V{x+1.477f,-1.43,-5.651},V{x+.812f,-5.67,-4.012},.121,k==0?Brass:Rubber,24);
        }
        bone=Arm0+(s>0);
        M casing=m*at(V{0,-11.51,-1.84})*ry(pi);
        polygon(casing,{{-1.63,-1.14},{1.63,-1.14},{1.97,1.571},{.959,2.961},{-1.55,2.26}},1.117,Slate,.101,.026,true);
        for(int k=0;k<4;k++)box(casing*at(V{(k-1.5f)*.645f,.246,.606}),V{.241,1.872,.146},Dark,.051,.11);
        bone=Cap0+(s>0);
        // 外侧轴承在上臂回收时仍包在肩罩内，锁止块与缩径轴环同心。
        bool compact=headwind&&s>0;
        M side=m*at(compact?V{3.89,2.29,-.64}:V{4.091,1.316,-.64})*ry(pi/2);
        for(int k=0;k<14;k++)box(side*rz(k*tau/14)*at(Y*(compact?1.194f:1.769f)+Z*.18f),V{.274,.287,.19},Dark,.038);
        for(int k=0;k<3;k++){
            float x=1.187f+.41f*k;
            hose(m,V{x-2,2.47,-2.259},V{x-4.5f,1.19,-3.649},V{x-2.151f,3.337f,1.78},V{x,2.531,3.1},.162,k?Rubber:Steel,24);
        }
        bone=Hips;
    }
}
}
