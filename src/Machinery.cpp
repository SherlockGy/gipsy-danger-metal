#include "Model.hpp"
namespace sea {
void Model::machinery(){
    // 主梁由球窝连接的分节锻件组成。波形前缘兜住下一节的上端，避免排成直板。
    auto spine=[&](M m,float size,float depth,int part){
        bone=part;
        M hub=m*rx(pi/2);
        cyl(hub,.714f*size,depth*1.31f,Dark,32);
        ring(hub*at(Z*.46f*depth),.768f*size,.65f*size,.184f*size,Steel,36);
        for(float side:{-1.f,1.f}){
            M frame=m*axes(side*X,Y,Z);
            auto casting=[&](float u,float v,float d){
                float arch=sinf(u*pi);
                float x=(.019f+1.741f*u)*size;
                float y=(-.719f+u*.881f+.424f*arch+.813f*v+.295f*v*arch)*depth;
                float z=(1.176f-.868f*u*u+.12f*arch-.471f*v*v+d)*size;
                return V{x,y,z};
            };
            skin(frame,24,8,casting,Oxide,.572);
            skin(frame,24,3,[&](float u,float v,float d){return casting(.015f+.976f*u,.017f+.119f*v,d+.029f);},Steel,.071);
            skin(frame,21,4,[&](float u,float v,float d){return casting(.321f+.66f*u,.541f+.162f*v,d+.037f);},Dark,.078);
            M boltAt=frame*at(casting(.75f,.361f,.041f))*ry(.574f);
            ring(boltAt,.162f*size,.114f*size,.089f,Dark,18);
            bolt(boltAt*at(Z*.043f),.112f*size,Slate);
            M hinge=frame*at(V{1.421f*size,-.046f*depth,-.248f*size})*ry(pi/2);
            cyl(hinge,.543f*size,.849f*size,Dark,24);
            ring(hinge*at(Z*.439f*size),.517f*size,.372f*size,.228f,Oxide,24);
            bolt(hinge*at(Z*.548f*size),.32f*size,Slate);
        }
    };
    for(int j=0;j<6;j++){
        float f=j/5.f;
        spine(at(V{0,5.714f-1.801f*j,-8.517f+1.49f*f*f})*ry(pi)*rx(.147f*f-.132f),
              1.071f-.314f*powf(f,2),1.206f-.108f*f,Chest);
    }
    for(int j=0;j<4;j++){
        spine(at(V{0,1.41f-j%2*1.751f,-6.523f+.117f*j})*ry(pi)*rx(.091f),
              .757f-.074f*j,.941f, j<2 ? NeckRack:LumbarRack);
    }
    for(int j=0;j<2;j++){
        float s=j?1:-1;
        M m=axes(X*s,Y,Z);
        // 下端为带径向加强筋的液压缸。缸体、密封圈和镀铬杆各自占有真实空间。
        bone=Barrel0+j;
        ball(I,V{.929,.816,.967},Dark);
        cyl(ry(pi/2),.483,2.31,Oxide,32);
        lathe(I,{{.283,.018},{.786,.596},{.779,.775},{.697,1.021},{.627,1.23},{.627,5.236},{.789,5.412},{.762,6.17},{.669,6.32},{.416,6.32},{.393,6.19},{.393,.731}},Blue,36);
        for(int k=0;k<12;k++){
            M rail=rz(k*tau/12)*at(V{0,.614,3.254});
            box(rail,V{.264,.146,4.663},k%3?Dark:Slate,.048);
            if(k%3==0)cyl(rail*at(Y*.117f),.069,4.781,Oxide,12);
        }
        for(float h:{.729f,1.28f,4.511f,5.445f,5.763f,6.18f}){
            ring(at(Z*h),.837,.593,.169,Oxide,32);
        }
        ring(at(Z*6.319f),.686,.381,.077,Black,32);
        ring(at(Z*6.376f),.478,.378,.082,Brass,32,.009);
        bolts(at(Z*6.373f),.603,15,.052,Steel);
        for(int k=0;k<2;k++){
            float dx=k?.446f:-.446f;
            hose(I,V{dx,.519,1.149},V{dx*1.818f,1.08,1.292},V{dx*1.738f,.98,4.854},V{dx,.648,5.689},.109,Rubber,19);
            for(float h:{1.734f,4.527f}){
                M pin=at(V{dx*1.511f,.878f,h});
                cyl(pin,.167,.211,Steel,12);
                ring(pin,.172,.141,.079,Oxide,14);
            }
        }
        bone=Shaft0+j;
        ball(I,V{.766,.742,.744},Slate,20);
        cyl(ry(pi/2),.499,1.944,Oxide,24);
        lathe(I,{{0,.17},{.659,.56},{.659,.872},{.517,1.369},{.383,1.467},{.383,6.217},{0,6.217}},Piston,40);
        ring(at(Z*.999f),.669,.49,.19,Oxide,32);
        for(int n=0;n<5;n++)ring(at(Z*(1.19f+.094f*n)),.581f-.028f*n,.33,.067,Rubber,32,.012);
        // 两列主缸之间是承重铰座，旁边的导管进入髋部护壳。
        bone=Hips;
        M rear=m*at(V{1.46,1.608,-6.139})*ry(pi-.247);
        polygon(rear,{{-2.814,-.342},{-1.466,-1.881},{.391,-1.889},{1.461,-1.119},{1.161,.941},{-.959,1.491},{-2.26,.95}},1.171,Dark,.146,.058,true);
        for(int k=0;k<3;k++){
            float x=.288f+.431f*k;
            hose(m,V{x,3.931,-6.41},V{x*.568f,2.14,-7.862},V{x,.113,-7.13},V{1.418,-.81,-5.43},.151,k==0?Steel:Oxide,24);
        }
        // 骨盆背部弧面延续腰段，外沿朝髋轴方向抬高。
        auto pelvis=[](float u,float v,float d){
            float a=1.33f*u;
            float y=-3.711f+u*1.419f+v*(3.791f+2.536f*u);
            return V{(.114f+7.426f*sinf(a))+d*sinf(a),y,-(7.263f+d-.698f*powf(1-v,2))*cosf(a)};
        };
        for(int k=0;k<4;k++){
            skin(m,16,10,[&](float u,float v,float d){return pelvis(k*.25f+u*.247f,v,d);},BluePlate,.417,-1);
        }
        for(float v:{.038f,.902f,.942f})
            skin(m,44,2,[&](float u,float w,float d){return pelvis(.006f+u*.981f,v+w*.016f,d+.031f);},v>.92?Oxide:Slate,.066,-1);
        for(int k=0;k<27;k++){
            float u=(k+.5f)/27;
            bolt(m*at(pelvis(u,.856f,.011f))*ry(pi-1.33f*u),.049,Steel);
        }
        // 肩胛下部的蓄压筒与铰接盖，在背部斜侧的光带里能看出壁厚。
        bone=Chest;
        M pod=m*at(V{7.183,.91,-5.131})*ry(pi-.49f)*rz(-.249f);
        cyl(pod*rx(pi/2),1.422,5.164,Dark,32);
        lathe(pod*rx(pi/2),{{1.574,-2.613},{1.681,-1.84},{1.649,.779},{1.466,1.017},{1.281,1.093},{1.231,.521}},Blue,36,.083,pi-.083);
        for(float a:{-1.524f,.34f,.68f})ring(pod*rx(pi/2)*at(Z*a),1.741,1.39,.139,Slate,38);
        M stub=pod*at(V{0,-1.684,1.1})*rx(.314f);
        joint(stub,.871,Oxide);
        for(int k=0;k<5;k++){
            float x=5.893f+.272f*k;
            hose(m,V{x,3.866,-6.112},V{x+.651f,2.554,-7.41},V{x+.98f,-3.491,-6.386},V{x-.841f,-4.48,-3.017},.109,k%3?Rubber:Oxide,22);
        }
    }
}
}
