#include "Model.hpp"
using namespace sea;
// 用刚体局部边界核对骨架原点和安装方向。蒙皮前后不再二次缩放，也不排除不可见的内层零件。
int main(){
    const char* logPrefix="[envelope 装配校核]";
    Model m;
    m.create();
    V lo[Num],hi[Num];
    int count[Num]={},errors=0;
    std::fill_n(lo,Num,V{1e5,1e5,1e5});
    std::fill_n(hi,Num,V{-1e5,-1e5,-1e5});
    for(auto &p:m.verts){
        int k=int(p.pos.w)>>6;
        V n=v(p.normal),pos=v(p.pos);
        if(k<0||k>=Num||!std::isfinite(simd_reduce_add(pos+n))||fabsf(simd_length(n)-1)>.001f){
            errors++;
            continue;
        }
        lo[k]=simd_min(lo[k],pos);
        hi[k]=simd_max(hi[k],pos);
        count[k]++;
    }
    for(int k=0;k<Num;k++){
        if(!count[k]||(k>=Digits&&k<Boat))continue;
        V a=lo[k],b=hi[k];
        printf("%s %d %d 顶点 [%.2f,%.2f,%.2f] 至 [%.2f,%.2f,%.2f]\n",logPrefix,k,count[k],a.x,a.y,a.z,b.x,b.y,b.z);
    }
    // 胫骨前后护壳须覆盖踝部与膝轴之间的整段。超出膝轴的仅有轴毂和护框。
    for(int k:{Leg0,Leg1}){
        if(hi[k].y>3.1f||lo[k].y<-21.6f||lo[k].y>-19.1f||hi[k].y<1.31f)errors++;
    }
    for(auto p:m.indices)if(p>=m.verts.size())errors++;
    printf("%s 共 %zu 个三角形，%zu 个顶点，异常 %d 处\n",logPrefix,m.indices.size()/3,m.verts.size(),errors);
    return errors>0;
}
