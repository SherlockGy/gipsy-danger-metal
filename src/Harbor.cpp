#include "Model.hpp"
namespace sea {
// 绝对尺寸以米为单位。侧栏、桥架及梯段可固定于地基或随托架行进。
void Model::fence(M m,float width,float height,int mat,int count){
    int n=count?count:max(1,int(width/1.36f+.49f));
    float r=.026f*height;
    for(int k=0;k<=n;k++){
        V p=X*(width*(k/(float)n-.5f));
        box(m*at(p+Y*height*.5f),V{2.3f*r,height,2.32f*r},mat,0);
        box(m*at(p+Y*.055f),V{.129,.108,.162},mat,0);
    }
    for(float c:{.33f,.67f,1.f})
        box(m*at(Y*(height*c)),V{width+.032f,c==1?2.3f*r:1.24f*r,2.33f*r},mat,0);
}
void Model::girder(M m,float width,float h,float d,int n,int mat){
    float r=std::clamp(.088f*h,.064f,.393f);
    for(int s:{-1,1}){
        M face=m*at(Z*s*d*.5f);
        for(int i=0;i<2;i++)box(face*at(Y*((i-.5f)*h)),V{width+r,r,1.27f*r},mat,r*.091f);
        for(int k=0;k<=n;k++){
            V a=V{width*(k/float(n)-.5f),h*(k%2-.5f),0};
            if(k!=n)line(face,a,a+V{width/n,h*(1-(k%2)*2),0},r*.937f,r*.859f,mat);
            if(s>0)box(m*at(a),V{r,r,d},mat,0);
        }
    }
}
void Model::stairFlight(M m,float width,float height,float depth,int n,int mat){
    float dx=width/n,dy=height/n;
    for(int k=0;k<n;k++){
        V mid={dx*(k+.5f),dy*(k+.5f),0};
        box(m*at(mid),V{fabsf(dx)*1.131f,.038,depth},mat,.004);
        line(m,mid+V{dx*.42f,.021f,-depth*.5f},mid+V{dx*.42f,.021f,depth*.5f},.027,.018,Red);
    }
    for(int sign:{-1,1}){
        M outside=m*at(Z*(depth*.5f*sign));
        V b=V{width,height,0};
        line(outside,-Y*.08f,b-Y*.08f,.153,.073,mat);
        for(int k=0;k<=3;k++){
            V a=b*(k/3.f);
            line(outside,a,a+Y*.84f,.028,.028,mat);
            if(k)line(outside,Y*(k*.276f),b+Y*(k*.276f),.027,.027,mat);
        }
    }
}
void Model::label(M m,float width,float height,int mat,float z){
    // 贴花顶点有独立的纹理坐标，保证镜头越过车体时贴花不滑动。
    int base=verts.size();
    for(int k=0;k<4;k++){
        float u=k%2,v=k/2;
        int i=add(m,V{width*(u-.5f),height*(.5f-v),z},Z,mat);
        verts[i].uv={u,v};
    }
    quad(base,base+1,base+3,base+2);
}
void Model::harbor(int set){
    if(set!=Portal)crawler(set);
    factory(set);
    if(set==Inlet)cliffs();
}
}
