#include "Exposure.hpp"
#include <cstdio>
#include <limits>
#include <set>
using namespace sea;

// 检验快门、胶片、发光面三个区域的分层和交叉相关，并检查光圈盘上的偏心。
int main(){
    const char* logPrefix="[sampling 曝光分层]";
    int faults=0;
    for(int n:{1,16,24,32,64,96,128,192,256,320,384,448,512,768}){
        Exposure seq(n);
        std::array<std::set<float>,7> strata;
        double sum[7]={},m[7][7]={},cross=0,skew=0;
        for(int j=0;j<n;j++){
            auto a=seq[j];
            const float x[]={a.shutter,a.x,a.y,a.lightU-.5f,a.lightV-.5f,a.apertureX,a.apertureY};
            if(a.apertureX*a.apertureX+a.apertureY*a.apertureY>=1.00001f)++faults;
            if(fabs(x[0]-(j+.5)/n+.5)>.00001)++faults;
            for(int k=0;k<7;k++){
                sum[k]+=x[k];
                if(k<5)strata[k].insert(floor((x[k]+.5f)*n));
                for(int u=0;u<=k;u++)m[k][u]+=x[k]*x[u];
            }
        }
        for(int k=0;k<7;k++){
            if(k<5&&strata[k].size()!=n)++faults;
            skew=std::max(skew,fabs(sum[k]/n));
            for(int u=0;u<k;u++){
                double corr=(m[k][u]-sum[k]*sum[u]/n)/sqrt(std::max(1.e-12,(m[k][k]-sum[k]*sum[k]/n)*(m[u][u]-sum[u]*sum[u]/n)));
                cross=std::max(cross,fabs(corr));
            }
        }
        if(n>=128&&(skew>.013||cross>.09))++faults;
        printf("%s[samples=%d] 最大偏心 %.6f，最大相关系数绝对值 %.6f，光圈平均半径平方 %.6f\n",logPrefix,n,skew,cross,(m[5][5]+m[6][6])/n);
    }
    printf("%s 异常 %d\n",logPrefix,faults);
    return faults!=0;
}
