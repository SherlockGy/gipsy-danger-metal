#include "Model.hpp"
namespace sea {
void Model::buoy(){
    bone=Buoy;
    M base=rx(-pi/2);
    lathe(base,{{0,-2.611},{.816,-2.611},{1.82,-.474},{1.87,.481},{1.59,.764},{0,.764}},Red);
    ring(base*at(Z*.614f),1.866,1.626,.23,Black);
    cyl(base*at(Z*.82f),1.429,.184,Steel,32);
    cyl(base*at(Z*1.66f),.631,1.73,Red,28);
    cyl(base*at(Z*1.811f),.652,.41,White,28);
    for(int j=0;j<4;j++){
        M m=ry(j*pi*.5);
        rod(m,V{1.16,.79,0},V{.393,4.831,0},.084,Red);
        rod(m,V{1.16,.79,0},V{0,2.943,.724},.059,Slate);
        rod(m,V{0,2.943,.724},V{.393,4.831,0},.059,Slate);
        rod(m,V{.66,4.61,0},V{.66,5.707,0},.047,Steel);
    }
    for(int j=0;j<7;j++)rod(I,V{-.38,1.46f+j*.439f,.921f-.062f*j},V{.381,1.46f+j*.439f,.921f-.062f*j},.037,White);
    cyl(base*at(Z*4.623f),.938,.218,Black);
    cyl(base*at(Z*4.859f),.412,.313,Steel);
    cyl(base*at(Z*5.322f),.322,.629,Beacon);
    for(int k=0;k<6;k++)ring(base*at(Z*(5.034f+.108f*k)),.336,.307,.018,Red,32);
    cyl(base*at(Z*5.701f),.718,.131,Dark);
    rod(I,V{.104,5.71,0},V{.125,7.613,0},.043,Steel);
}
void Model::aircraft(int j,bool bay){
    bool transport=bay&&j==0;
    bone=Ship0+j;
    // 救援直升机的上、下罩壳和夹在中间的耐盐水舷窗分开建造，保留腹部的逆光轮廓。
    ball(I,V{1.946,1.62,4.783},Dark,26);
    ball(at(V{0,.41,2.375}),V{1.791,1.239,2.62},Jet,26);
    ball(at(V{0,-.406,3.678}),V{1.492,.758,1.397},Slate,20);
    box(at(V{0,.036,-.774}),V{3.876,2.931,4.118},Dark,.177,.716);
    box(at(V{0,1.236,-.812}),V{2.76,1.283,4.954},Slate,.232,.601);
    box(at(V{0,-1.293,-.52}),V{2.411,.469,4.359},Black,.103,.127);
    rod(I,V{0,-.271,5.042},V{0,.478,4.98},.053,Slate);
    rod(I,V{0,.478,4.98},V{0,1.431,3.92},.063,Dark);
    rod(I,V{0,1.431,3.92},V{0,1.723,2.211},.068,Slate);
    ball(at(V{0,-1.046,3.981}),V{.376,.382,.381},Black,14);
    cyl(at(V{0,-1.107,4.273})*rx(.421),.207,.181,Jet,16);
    // 近处伴飞机采用扁平底舱，飞过两道逆光之间时靠下部机轮和上面旋翼的层次读出速度。
    if(transport){
        M cabin=at(V{0,-.251,2.013});
        ball(cabin*at(V{0,.091,.717}),V{1.893,1.462,3.147},Jet,44);
        ball(cabin*at(V{0,-.474,.941}),V{1.833,.939,2.919},Dark,40);
        box(cabin*at(V{0,-1.14,.077}),V{2.716,.494,4.172},Black,.167,.174);
        for(float s:{-1.f,1.f}){
            M shell=axes(s*X,Y,Z);
            rod(shell,V{.313,-.047,5.861},V{.274,.981,4.338},.052,Slate);
            rod(shell,V{1.577,-.036,4.454},V{1.097,1.019,3.571},.058,Slate);
            rod(shell,V{.28,.978,4.331},V{1.147,1.032,3.467},.061,Dark);
            rod(shell,V{.201,-.152,5.867},V{1.591,-.376,4.504},.053,Dark);
            for(int k=0;k<5;k++)box(shell*at(V{1.871,.441,-3.269f+.223f*k})*ry(.613),V{.196,.396,.041},Oxide,.016);
        }
        M mast=at(V{0,.297,-5.917})*ry(pi/2);
        polygon(mast,{{-4.21,-1.777},{3.746,-.059},{4.162,.296},{3.944,.683},{-2.169,1.437}},.74,Dark,.081,.067);
        polygon(mast,{{3.617,.357},{4.325,.137},{5.806,2.044},{6.161,2.101},{5.081,2.149},{4.569,1.921}},.271,Dark,.061,.062);
        for(float s:{-1.f,1.f}){
            M elevator=axes(s*X,Y,Z,V{0,.573,-9.461})*rx(pi/2);
            polygon(elevator,{{0,-.354},{2.031,-.763},{2.233,-.512},{1.973,.074},{0,.536}},.087,Dark,.029);
        }
        rod(I,V{0,.013,-9.359},V{0,-.68,-10.163},.051,Dark);
        rod(I,V{0,2.007,-11.309},V{-.681,2.051,-11.437},.136,Slate);
    }else{
    // 远端机有涵道尾桨，壳体和旋翼分别建模，曝光期间由独立关节驱动。
    M tail=at(V{0,.574,-6.75})*ry(pi/2);
    polygon(tail,{{-4.24,-1.134},{4.416,-.074},{4.471,.806},{-3.441,1.064}},.793,Dark,.081);
    M fenestron=tail*at(V{4.471,1.353,0});
    ring(fenestron,1.191,.969,.509,Slate,24,.098);
    cyl(fenestron,.234,.584,Black,16);
    polygon(tail,{{3.89,2.223},{4.919,3.232},{5.843,3.244},{5.341,2.145},{4.472,1.936}},.32,Dark,.044);
    box(tail*at(V{5.344,3.246,0}),V{.391,.066,.111},NavR,.014);
    for(int k=0;k<2;k++)box(tail*at(V{2.89f-k*.389f,.392,0})*rz(.319),V{.169,.977,.852},k?Orange:White,.038);
    }
    // 尾桨以机身坐标中的轴承为原点。桨叶运动模糊由真实的快门子帧产生。
    bone=Tail0+j;
    int blades=transport?4:10;
    float length=transport?1.37f:.833f;
    cyl(I,.173,.281,Dark,14);
    for(int k=0;k<blades;k++){
        M grip=rz(k*tau/blades);
        rod(grip,X*.101f,X*.34f,.046,Slate);
        box(grip*at(X*(.126f+.5f*length))*rx(.296f),V{length,.157,.031},Dark,.007);
    }
    bone=Ship0+j;
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        // 两侧进气唇、排气管、门框、撬杆和可转动搜索灯。
        M engine=m*at(V{1.136,1.347,-.684});
        lathe(engine,{{0,-2.519},{.666,-2.48},{.719,-2.23},{.668,1.53},{.562,2.15},{.448,2.167},{.437,1.731},{0,1.731}},Dark,18);
        ring(engine*at(Z*2.116f),.556,.437,.119,Steel,18);
        ring(engine*at(-Z*2.82f),.57,.513,1.173,Oxide,18);
        cyl(engine*at(-Z*2.867f),.516,.111,Black,18);
        for(float h:{-.28f,-.14f,0.f,.14f,.28f})box(engine*at(V{0,h,1.982}),V{.872,.048,.043},Steel,.008);
        M panel=m*at(X*1.953f)*ry(pi/2);
        box(panel*at(V{.689,0,0}),V{2.355,2.284,.082},Slate,.033,.211);
        box(panel*at(V{.691,.312,.067}),V{2.151,1.314,.087},Black,.031,.17);
        for(int z=0;z<2;z++)box(panel*at(V{.189f+.99f*z,.329,.123}),V{.882,1.19,.057},Jet,.019,.157);
        rod(m,V{1.261,1.169,3.451},V{1.609,.114,3.634},.048,Slate);
        rod(m,V{1.609,.114,3.634},V{.069,.119,5.027},.038,Slate);
        rod(m,V{1.935,1.031,1.368},V{1.887,-.431,1.812},.089,Slate);
        box(m*at(V{2.125,-.674,0}),V{1.23,1.261,5.721},Dark,.185,.314);
        box(m*at(V{2.746,-.48,.059}),V{.046,.244,4.047},Orange,.014);
        if(bay&&j){
            // 远机的双探照灯伸出舷外，雾和雨滴均引用灯头中心。
            V stem={3.411,-.891,1.841};
            rod(m,V{1.761,-.231,.641},stem,.096,Steel);
            rod(m,V{1.713,-.611,2.136},stem,.127,Dark);
            rod(m,V{1.897,.271,1.498},stem,.061,Oxide);
            ball(m*at(stem),V{.497,.471,.447},Dark,18);
            M cone=m*at(stem)*rx(s>0?.73:.133);
            ring(cone*at(Z*.389f),.396,.31,.263,Oxide,22);
            cyl(cone*at(Z*.49f),.316,.084,Sensor,21,.014);
        }else if(transport){
            M cone=m*at(V{1.164,-1.497,-1.087})*rx(1.31f);
            cyl(cone,.171,.237,Dark,16);
            cyl(cone*at(Z*.147f),.145,.071,Sensor,16);
            cyl(m*at(V{.537,-1.49,4.47})*rx(1.049),.089,.169,Sensor,14);
        }else{
            rod(m,V{1.671,-.678,2.441},V{1.615,-.503,3.374},.218,Slate);
            lamp(m*at(V{1.61,-.619,3.314})*rx(.578),2,.243,Sensor);
        }
        cyl(m*at(V{2.752,-.321,1.991})*ry(pi*.5),.101,.12,s>0?NavR:NavG,10);
        for(float z:{transport?-2.181f:-2.391f,transport?3.883f:2.36f}){
            float axle=transport?(z<0?1.349f:.933f):1.964f;
            M hub=m*at(V{axle,-1.855,z})*ry(pi*.5);
            rod(m,V{axle-.113f,-1.854,z},V{axle*.767f,-.821,z+.041f},.086,Piston);
            rod(m,V{axle-.097f,-1.854,z},V{axle*.82f,-1.013,z-.562f},.06,Steel);
            ring(hub,transport?.274:.391,.212,transport?.201:.306,Rubber,20,.034);
            cyl(hub,.217,.333,Slate,12);
            cyl(hub*at(Z*.18f),.119,.043,Steel,10);
        }
        if(!transport)polygon(m*at(V{0,.903,-9.017})*rx(pi/2),{{.215,-.441},{2.213,-.845},{2.181,-.322},{.21,.729}},.136,Slate,.048);
        rod(m,V{1.52,-.84,-2.56},V{1.217,-1.19,-3.921},.05,Black);
    }
    cyl(at(Y*2.07f)*rx(pi/2),.336,.781,Steel,12);
    cyl(at(Y*2.129f)*rx(pi/2),.604,.178,Dark,16);
    bone=Rotor0+j;
    cyl(rx(pi/2),.456,.368,Dark,12);
    for(int k=0;k<5;k++){
        M blade=ry(k*tau/5);
        rod(blade,V{.17,0,0},V{1.217,.126,0},.088,Steel);
        if(highGate&&transport){
            // 近机桨片外端较薄，升力下呈上反角。沿桨根到叶尖保留连续变化的弦长。
            skin(blade,14,3,[&](float u,float v,float w){
                float x=.9701f+7.462f*u;
                float y=.126f+.071f*u+.137f*u*u;
                float pitch=.183f-.116f*u;
                float cord=(v-.5f)*(.337f-.097f*u);
                return V{x,y+cord*sinf(pitch)+w,cord*cosf(pitch)};
            },Black,.036f);
        }else box(blade*at(V{4.696,.231,0})*rz(.028)*rx(.127),V{7.452,.061,.398},Black,.012);
        box(blade*at(V{8.474,.335,0})*rx(.141),V{.156,.045,.391},Brass,.011);
    }
}
}
