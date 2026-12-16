// 低机位和背向镜头还会看见背面、腰侧以及腿甲。图集下半部在刚体的同一局部空间寻址。
// 片元、几何投影和水膜引擎共享这里的参数，避免跨三角形插值到另一块装甲。
struct DrainTile{int id;float depth,u,v;};
inline DrainTile waterTile(int id,float d,float u,float v,int left,int top,int width,int height){
    u=u<0.f?0.f:(u>1.f?1.f:u);
    v=v<0.f?0.f:(v>1.f?1.f:v);
    return {id,d,(left+3+u*(width-6))/2048.f,(top+3+v*(height-6))/4096.f};
}
inline DrainTile drainTile(int bone,float x,float y,float z){
    int j=bone&1;
    if(bone==0&&z<-.557f)return waterTile(9,-z,.5f-x/32.41f,(y+3.98f)/20.43f,0,2048,1024,608);
    if(bone==2&&z<0.f)return waterTile(10,-z,.5f-x/15.27f,(y+7.98f)/14.83f,0,2656,512,416);
    if(bone==3&&z<0.f)return waterTile(11,-z,.5f-x/17.16f,(y+5.63f)/11.467f,512,2656,512,416);
    if((bone==16||bone==17)&&z<-.419f)return waterTile(12+j,-z,.5f-x/12.146f,(y+5.19f)/11.37f,1024+j*512,2048,512,368);
    if((bone==6||bone==7)&&z<0.f)return waterTile(14+j,-z,.5f-x/8.37f,(y+14.97f)/18.63f,1024+j*256,2416,256,656);
    if((bone==8||bone==9)&&z<-.317f&&z<-(j?x:-x))return waterTile(16+j,-z,.5f-x/8.297f,(y+12.84f)/14.11f,1536+j*256,2416,256,656);
    if(bone>=12&&bone<=15){
        int rear=z<0.f?1:0;
        int row=bone>13?1:0;
        int col=j+rear*2;
        return waterTile(18+row*4+col,rear?-z:z,.5f+(rear?-x:x)/12.27f,(y+22.14f)/25.37f,col*512,3072+row*512,512,512);
    }
    return {0,0.f,-1.f,-1.f};
}
