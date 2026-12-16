#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <vector>
#include <cstdint>
namespace sea {
// 时间、像素平面、光圈和光源各占不同的采样维度。按时间排序后仍保留子像素分层，
// 避免同一侧的镜片只记录快门末段，或让移动中的铆钉沿着像素偏移的方向变形。
struct FilmSample{
    float shutter,x,y,apertureX,apertureY,lightU,lightV;
};
class Exposure{
    using Code=std::array<uint32_t,7>;
    using Direction=std::array<uint32_t,32>;
    std::vector<FilmSample> samples;
    static uint32_t mixBits(uint32_t x){
        x^=x>>16;
        x*=0x7feb352du;
        x^=x>>15;
        x*=0x846ca68bu;
        return x^(x>>16);
    }
    // 每一级二进制分区按上一级的路径独立交换子区间。固定种子可避免静止区域逐帧爬动。
    static uint32_t scramble(uint32_t value,uint32_t seed){
        uint32_t prefix=seed, result=0;
        for(int k=31;k>=0;--k){
            uint32_t b=(value>>k)&1;
            result=(result<<1)|(b^(mixBits(prefix)&1));
            prefix=prefix*1664525u+b+1013904223u;
        }
        return result;
    }
    static std::array<Direction,7> makeDirections(){
        std::array<Direction,7> table={};
        for(int k=0;k<32;k++)table[0][k]=1u<<(31-k);
        // 依次用一至四阶的本原多项式生成另外六维的方向数。
        struct Seed{int degree;uint32_t coefficient;uint32_t first[4];};
        constexpr Seed seeds[]={{1,0,{1}},{2,1,{1,3}},{3,1,{1,3,1}},{3,2,{1,1,1}},{4,1,{1,1,3,3}},{4,4,{1,3,5,13}}};
        for(int j=0;j<6;j++){
            auto [n,c,initial]=seeds[j];
            auto& d=table[1+j];
            for(int k=0;k<n;k++)d[k]=initial[k]<<(31-k);
            for(int k=n;k<32;k++){
                uint32_t next=d[k-n]^(d[k-n]>>n);
                for(int b=1;b<n;b++)if(c&(1u<<(n-1-b)))next^=d[k-b];
                d[k]=next;
            }
        }
        return table;
    }
public:
    const FilmSample& operator[](size_t k)const{return samples[k];}
    explicit Exposure(int n){
        auto code=makeDirections();
        std::vector<Code> raw(n),ranks(n);
        std::vector<int> order(n);
        for(int k=0;k<n;k++){
            order[k]=k;
            uint32_t index=uint32_t(k)^(uint32_t(k)>>1);
            for(int j=0;j<7;j++){
                uint32_t base=0;
                for(int i=0;index>>i;i++)if((index>>i)&1)base^=code[j][i];
                raw[k][j]=scramble(base,mixBits(0x326d1171u+uint32_t(j)*0x9e3779b9u));
            }
        }
        for(int j=0;j<7;j++){
            // 对非二次幂采样数同样按秩分层，每个曝光区间只落入一个样本。
            std::sort(order.begin(),order.end(),[&](int a,int b){return raw[a][j]<raw[b][j];});
            for(int k=0;k<n;k++)ranks[order[k]][j]=k;
        }
        samples.resize(n);
        for(const Code& rank:ranks){
            auto centered=[&](int i){return (rank[i]+.5f)/float(n)-.5f;};
            float a=2*centered(3),b=2*centered(4),r=0,theta=0;
            if(std::abs(a)>std::abs(b)){
                r=a;theta=.7853981634f*b/a;
            }else if(b!=0){
                r=b;theta=1.570796327f-.7853981634f*a/b;
            }
            samples[rank[0]]={centered(0),centered(1),centered(2),r*std::cos(theta),r*std::sin(theta),centered(5)+.5f,centered(6)+.5f};
        }
    }
};
}
