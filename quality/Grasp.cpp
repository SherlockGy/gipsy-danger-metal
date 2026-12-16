#include "Contact.hpp"
using namespace sea;
// 单独拟合每一节指甲与左拳背甲的接触，求解时使用成片的三角网格和实际铰链，不简化为球体。
int main(){
    Model m;m.hands(-1);m.hands(1);Hands mesh(m);
    auto b0=animate(perform(790.f/24));
    for(int j=0;j<2;j++){
        M inv=simd_inverse(b0[Hand0+j]);
        for(int i=0;i<15;i++)b0[Digits+j*16+i]=inv*b0[Digits+j*16+i];
        b0[Hand0+j]=I;
    }
    float roll,x,y,z;
    const char* logPrefix="[grasp 接拳标定]";
    while(scanf("%f %f %f %f",&roll,&x,&y,&z)==4){
        auto b=b0;
        M left=at(V{x,y,z})*rx(-roll)*ry(-pi*.5f);
        b[Hand1]=left;
        for(int i=0;i<15;i++)b[Digits+16+i]=left*b0[Digits+16+i];
        auto attempt=[&](int k,float a){
            float g=.391f*(1.f+.036f*k),l=k==3?.921f:1.f;
            M m=at(V{0,1.703f-k*1.12f,3.632f-.139f*abs(k-1)+(k==3?.173f:0.f)})*rx(.033f*(k-1)*(1-g));
            for(int n=0;n<3;n++){
                m=m*ry(.017f+(n==0?a:n==1?.993f:.978f));
                b[Digits+k*3+n]=m;
                m=m*at(Z*((n==0?1.49f:1.225f)*l));
            }
        };
        auto thumb=[&](float a){
            M basis=at(V{.56,2.178,1.122})*rz(a)*rx(-.48f+.391f*1.144f*.918f-.411f)*ry(.76f);
            for(int n=0;n<3;n++){
                basis=basis*ry(.196f+.391f*1.144f*(n?.657f:.098f));
                b[Digits+12+n]=basis;
                basis=basis*at(Z*(n?1.36f:1.51f));
            }
        };
        auto touch=[&](int k,V off=O){
            for(int j=16;j<32;j++)for(int n=k==5?15:k*3;n<(k==5?16:k*3+3);n++){
                if(mesh.hit(b,n,j,off))return n*100+j;
            }
            return -1;
        };
        int under=touch(5),loaded=touch(5,X*.001f);
        printf("%s %.3f %.4f %.3f %.3f 掌垫 %d/%d",logPrefix,roll,x,y,z,under,loaded);
        for(int k=0;k<5;k++){
            auto curve=[&](float a){ if(k==4)thumb(a);else attempt(k,a);};
            float lo=-.246f,hi=.889f;
            if(k==4){lo=1.1f;hi=-1.24f;}
            int last=-1;
            for(int it=0;it<17;it++){
                float a=(lo+hi)*.5f;curve(a);
                int q=touch(k);
                if(q>=0){hi=a;last=q;}
                else lo=a;
            }
            float trial=lo+(k==4?.00036f:-.00032f);
            curve(trial);
            printf(" %.5f@%d",trial,last);
        }
        printf("\n");
    }
}
