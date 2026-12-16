#include "Model.hpp"
namespace sea {
void Model::armor(){
    bone=Chest;
    // 舱颈埋入带有锥度的环形座，前护板高于下颌根部。
    M base=at(Y*7.214f)*rx(-pi*.5f);
    lathe(base,{{5.53,-.51},{4.96,-.039},{4.61,.301},{4.02,.781},{3.758,1.047},{3.51,1.047},{3.38,.93},{3.38,-.159}},Blue,120);
    ring(base*at(Z*1.038f),3.76,3.54,.084,Steel,112,.011);
    ring(base*at(Z*.918f),3.844,3.46,.074,Black,112,.017);
    for(int k=0;k<52;k++){
        M m=base*rz(tau*k/52);
        lathe(m,{{4.828,.139},{4.593,.376},{4.08,.761},{3.894,.932}},k%13==0?Slate:BluePlate,5,.001,.118);
        bolt(m*rz(.058f)*at(V{4.542,0,.424})*ry(.681f),.032,Steel);
    }
    // 自胸腔下缘内收的三道肋板，以暗色内槽区分胸、腹两个运动单元。
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        // 颈圈从耳侧升高，与下巴之间留出转头空间。相邻钢片共享曲率，每块留一条排水缝。
        auto collar=[](float u,float v,float d){
            float a=1.427f-1.178f*u;
            float y=8.98f-1.919f*u+.167f*u*u-.614f*(1.f-v);
            float r=4.758f+.91f*u+.21f*u*u+.317f*(1.f-v)+d;
            return V{r*sinf(a),y+.197f*d,r*cosf(a)+.287f};
        };
        skin(m,72,7,[&](float u,float v,float d){return collar(u,v,d-.173f);},Black,.269,-1);
        for(int j=0;j<7;j++){
            float lo=(j+.018f)/7.f;
            skin(m,14,8,[&](float u,float v,float d){
                return collar(lo+u*.138f,v,.043f*sinf(pi*v)+d);
            },j%4?Slate:Blue,.213,-1);
            for(int k=0;k<3;k++){
                float u=lo+.021f+k*.048f;
                M face=m*at(collar(u,.147,.031))*ry(1.427f-u*1.178f);
                bolt(face,.041,Oxide);
            }
        }
        skin(m,78,4,[&](float u,float v,float d){return collar(u,.919f+v*.083f,.041f+d);},Dark,.231,-1);
        auto slope=[&](float u,float v,float d){
            V p=collar(u,0,0);
            float a=1.427f-1.178f*u;
            p.y-=1.413f*v;
            V n={sinf(a),0,cosf(a)};
            p+=n*(v*(1.236f-.961f*u)+.213f*sinf(pi*v)+d-.091f);
            return p+Y*d*.517f;
        };
        for(int j=0;j<9;j++){
            float u0=(j+.005f)/9.f;
            skin(m,13,8,[&](float u,float v,float d){return slope(u0+.1098f*u,v,d);},BluePlate,.166);
        }
        skin(m,71,3,[&](float u,float v,float d){return slope(u,.13f+.047f*v,.054f+d);},Oxide,.117);
        for(int j=0;j<3;j++){
            M sub=m*at(V{6.51f-1.011f*j,-1.49f-1.351f*j,4.057f-.316f*j})*ry(.526)*rz(.405);
            polygon(sub,{{-2.74,-.76},{1.127,-.37},{3.317,.427},{3.79,1.292},{-3.554,.796}},1.498,Dark,.085,.049,true);
            M slot=sub*at(V{-.049,-.029,.835});
            box(slot*rz(.181),V{4.86,.163,.151},Steel,.042,.066);
            for(int k=0;k<5;k++)box(slot*at(V{.337f+k*.349f,.36f+.038f*k,.043})*rz(.176),V{.144,.328,.102},Black,.029);
        }
        // 颈后两侧的鳍板向上倾斜，外端带工作灯，侧边有分流筋。
        // 右肩收拢时散热栅顺着甲背向后掠，左肩的外角延伸到搜索灯。
        bone=s<0?Fin0:Fin1;
        M blade=m*at(s<0?V{9.079,6.014,-3.471}:V{9.57,9.336,-.52})*ry(s<0?.746:-.113)*rx(.033);
        polygon(blade,{{-6.81,-2.368},{-3.69,-3.77},{1.793,-3.361},{6.377,-1.794},{6.516,-.833},{6.299,-.364},{2.577,5.293},{2.11,5.404},{-2.088,2.112}},2.067,Dark,.131,.021,true);
        polygon(blade*at(Z*1.081f),{{-6.43,-2.379},{-3.46,-3.207},{1.876,-3.083},{6.084,-1.697},{6.367,-.737},{2.439,5.157},{2.122,5.196},{-2.093,1.943}},.196,BluePlate,.067,.027,true);
        M edge=blade*at(V{-.026,3.756,1.136})*rz(.666);
        box(edge,V{5.433,.19,.264},Silver,.029,.038);
        box(edge*at(V{-.148,.094,.126}),V{5.246,.103,.081},Brass,.016,.037);
        box(edge*at(V{-1.49,0,.129}),V{1.661,.147,.037},Red,.007);
        for(int j=0;j<5;j++)box(edge*at(V{2.218f-j*.281f,.081,.197}),V{.147,.123,.083},Black,.009);
        if(latched&&s>0){
            // 集水槽的外唇沿翼尖逐渐卷回。用同一条曲线放样底板、亮面及三只排水口。
            auto rim=[](float x,float v,float d){
                float q=std::max(x-2.16f,0.f),end=std::max(x-2.876f,0.f);
                float h=.047f*x-.311f*q*q-1.931f*end*end;
                return V{x,h-.282f+.467f*v,.281f+.049f*sinf(pi*v)-.084f*q*q+d};
            };
            skin(edge,52,8,[&](float u,float v,float d){return rim(.011f+3.47f*u,v,d);},BluePlate,.279);
            skin(edge,48,9,[&](float u,float v,float d){return rim(-.031f+2.901f*u,.057f+v*.754f,.013f+d);},Silver,.093);
            skin(edge,39,2,[&](float u,float v,float d){return rim(.226f+2.931f*u,.802f+v*.189f,.012f+d);},Steel,.056);
            skin(edge,24,2,[&](float u,float v,float d){return rim(.316f+1.109f*u,.658f+v*.151f,.019f+d);},Red,.038);
            for(int j=0;j<3;j++){
                float x=1.615f+j*.429f;
                M port=edge*at(rim(x,.369f,.033f))*rz(-.5f*std::max(0.f,x-2.16f));
                box(port,V{.231,.142,.063},Black,.018,.059);
                box(port*at(-.047f*Y+.014f*Z),V{.174,.027,.046},Oxide,.007);
                bolt(port*at(V{-.071,.007,.032}),.023,Slate);
            }
            for(int j=0;j<3;j++){
                M slot=edge*at(rim(-1.217f+.328f*j,.431f,-.132f));
                box(slot,V{.144,.293,.086},Black,.017,.023);
                bolt(slot*at(Z*.036f),.031,Silver);
            }
        }
        for(int k=0;k<6;k++)line(blade,V{2.43f-.178f*k,5.333f-.11f*k,1.09},V{6.377f-.191f*k,-.447f-.113f*k,1.084},.061,.171,k==0?Steel:Slate);
        if(elevated&&s>0){
            // 翼尖排水槽正对掠过的闪电。浅银压边随长边向下折，六区滴水口留出不连续的亮线。
            auto rail=[](float u,float v,float d){
                float dial=1.f-ease(.004f,.077f,u);
                float bend=ease(.791f,.979f,u);
                return V{2.501f+3.773f*u+.036f*v,5.21f-5.631f*u-.067f*dial-.044f*bend+.123f*v,
                    1.133f+.089f*sinf(pi*v)-.044f*bend+d};
            };
            skin(blade,67,9,rail,Silver,.166f);
            skin(blade,63,3,[&](float u,float v,float d){return rail(u,.681f+.091f*v,d+.013f);},Steel,.021f);
            for(int h=0;h<7;h++){
                float p=.039f+.137f*h;
                skin(blade,6,5,[&](float u,float v,float d){return rail(p+.009f*u,.111f+.816f*v,d+.016f);},Oxide,.031f);
            }
            for(int k=0;k<3;k++){
                M post=blade*at(rail(.016f+.043f*k,.61f,.037f));
                bolt(post,.044,Silver);
            }
        }
        lamp(blade*at(V{6.39,-1.109,1.134})*ry(.943)*rx(-.291),3,.171);
        bone=Chest;
        auto shoulderBlade=[](float u,float v,float d){
            float a=1.424f*u;
            float x=1.121f+2.133f*v+(8.13f+1.38f*v)*sinf(a);
            float y=5.38f+5.172f*u+v*(5.62f-3.741f*u);
            float z=-8.543f+4.941f*u*u-1.531f*v*(1.-u)-.94f*sinf(pi*u);
            return V{x+d*.537f,y+.356f*d,z-d};
        };
        for(int k=0;k<3;k++){
            skin(m,28,6,[&](float u,float v,float d){return shoulderBlade(u,.3333f*k+v*.326f,d);},BluePlate,.463,-1);
        }
        for(int k=0;k<49;k++)bolt(m*at(shoulderBlade((k+.5f)/49,.071,.041))*ry(pi-.39),.053,Steel);
        for(int k=0;k<4;k++){
            float x=.829f+.132f*k;
            M hinge=m*at(V{x,6.477f+.765f*k,-8.977f-.108f*k})*ry(pi)*rz(.19f);
            box(hinge,V{1.49,.504,.652},Steel,.063,.171);
            box(hinge*at(Z*.328f),V{1.157,.151,.096},Dark,.031,.064);
        }
        // 正面肩关节与背甲之间的液压回路，过肩反打时能看到铰点和编织护套。
        joint(m*at(V{9.373,3.184,-4.195})*ry(pi-.41),1.46,Dark);
        for(int k=0;k<6;k++){
            float dx=k*.254f;
            hose(m,V{6.32f+dx,4.821,-4.299},V{7.47f+dx,7.801,-7.6},V{11.84f+dx,3.82,-5.732},V{12.462,1.014f+dx,-2.084},.102,k==2?Brass:Rubber,22);
        }
    }
    // 腰背两侧的弧形护板与中段回流管。
    bone=Spine;
    for(float s:{-1.f,1.f}){
        M m=axes(X*s,Y,Z);
        for(int j=0;j<3;j++){
            M waist=m*at(V{3.77f-.264f*j,2.76f-2.731f*j,-3.769f+.271f*j})*ry(pi-.632f)*rz(-.17);
            polygon(waist,{{-2.619,-.343},{2.071,-1.666},{2.653,.913},{-1.298,1.879}},2.731,Blue,.156,.019,true);
            box(waist*at(V{.353,-.245,1.448})*rz(-.181),V{2.725,.215,.213},Slate,.027);
        }
        for(int j=0;j<3;j++){
            float x=.347f+j*.492f;
            hose(m,V{x,4.723,-5.71},V{x+.417f,1.061,-6.142},V{x,-5.761,-6.83},V{.15,-6.41,-3.174},.235,j==2?Dark:Rubber,27);
        }
        bone=Hips;
        skin(m,15,13,[](float u,float v,float d){
            float a=u*1.436f;
            return V{(6.737f+d)*sinf(a),-4.91f+v*(5.674f+2.347f*u),-(6.612f+d-1.04f*(1.f-v)*(1.f-v))*cosf(a)};
        },BluePlate,.551,-1);
        bone=Spine;
    }
    // 通过连续曲率剪出两翼的根部，使冷却板自然过渡到脊梁。
    bone=Chest;
    for(float s:{-1.f,1.f}){
        M m=axes(s*X,Y,Z);
        auto spar=[](float u,float v,float d){
            float arc=sin(pi*u);
            return V{1.58f+7.39f*u+(.529f+1.672f*u)*v+d*.51f,
                     5.835f+5.748f*u+2.056f*v-.816f*arc+.41f*d,
                     -9.214f+2.341f*u*u-1.566f*arc-.941f*v-d};
        };
        skin(m,42,6,spar,BluePlate,.521,-1);
        for(int k=0;k<4;k++){
            float f=.113f+k*.229f;
            skin(m,32,2,[&](float u,float v,float d){return spar(.011f+.977f*u,f+.021f*v,.048f+d);},k?Slate:Steel,.066,-1);
        }
        for(int k=0;k<28;k++)
            bolt(m*at(spar((k+.5f)/28,.83f,.069f))*ry(pi-.219f),.054,Steel);
        M lug=m*at(V{2.23,8.646,-10.075})*ry(pi-.37)*rz(.16);
        for(int k=0;k<3;k++){
            M link=lug*at(V{-.219f*k,-.869f*k,.071f*k});
            box(link,V{1.387,.511,.689},Dark,.055,.16);
            cyl(link*rx(pi/2),.297,.566,Steel,18,.043);
            for(float u:{-.52f,.52f})bolt(link*at(V{u,0,.347}),.109,Slate);
        }
    }
}
}
