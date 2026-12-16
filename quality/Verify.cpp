#include "Contact.hpp"
namespace sea {
// 动画每秒 24 帧。以 96 赫兹检查运动，避免恰好落在相邻输出帧之间的穿插。
int verify(){
    const char *logPrefix="[verify 骨架与拳掌检查][frame=744]";
    Model hands;
    hands.hands(-1);hands.hands(1);
    Hands mesh(hands);
    // 抱拳特写另装弧形指套。全片通用手模和实拍机位用的额外护片分别检查，避免细节层穿过掌垫。
    Model close;
    close.palmDetail=true;
    close.hands(-1);close.hands(1);
    Hands nearHands(close);
    int closeTests=0,closeHits=0,closeLoose=0;
    int localTests=0,loose=0;
    Skeleton last=animate(perform(0));
    float boneError=0,delta=0,handTravel=0,minSpan=100,maxSpan=0,maxSlide=0,contactError=0;
    int faults=0,tests=0,peakFrame=0,peakJoint=0;
    float backUp=1.f,railSlide=0,railHeight=0;
    int treadTests=0,rotationTests=0;
    float rotorError=0;
    int maxLamps=0,lampTests=0;
    // 每个快门两端都核对灯具和相机参数，捕获转场处短暂越界或零向量。
    for(int i=0;i<frames;i++)for(int s=-8;s<=8;s++){
        float t=i/24.f+.011f*s/8;
        Uniforms shot=scene(perform(t),16.f/9.f,take(i/24.f));
        int n=int(shot.lightRig.x);
        maxLamps=std::max(maxLamps,n);
        if(n<0||n>int(std::size(shot.lampP))||!std::isfinite(simd_reduce_add(shot.eye+shot.fwd+shot.up+shot.right)))faults++;
        for(int k=0;k<n;k++){
            if(!std::isfinite(simd_reduce_add(shot.lampP[k]+shot.lampD[k]+shot.lampC[k])))faults++;
            lampTests++;
        }
    }
    for(int tick=0;tick<frames*4;tick++){
        Pose pose=perform(tick/96.f);auto b=animate(pose);
        int frame=tick/4;
        if(frame>=cut[Carrier]&&frame<cut[Shutter]){
            // 在直线接地段比较同一节板鞋面中心的世界坐标，另测接触面的绝对标高。
            auto a=movingTrain(last,(tick-1)/96.f),c=movingTrain(b,pose.t);
            for(int j=shoeBase;j<wheelBase;j++){
                if(simd_length(dir(a[j],X)-Z)>.0001f||simd_length(dir(c[j],X)-Z)>.0001f)continue;
                V point{0,-.1415f,12.};
                railSlide=max(railSlide,simd_distance(pt(a[j],point),pt(c[j],point)));
                railHeight=max(railHeight,fabsf(pt(c[j],point).y-6.405f));
                treadTests++;
            }
        }
        for(int j=0;j<Num;j++){
            for(int a=0;a<4;a++)if(!std::isfinite(simd_reduce_add(b[j].columns[a]))){faults++;break;}
            // 旋翼的转速远高于承重关节。先扣除机体本身的俯仰与横滚，再逐步核对实际角增量。
            if(j==Rotor0||j==Rotor1||j==Tail0||j==Tail1){
                int aircraft=j>=Tail0?j-Tail0:j-Rotor0;
                if(tick){
                    auto near=[&](int i){return !aircraft&&i*.25f>475.5f&&i*.25f<654.5f;};
                    if(near(tick)==near(tick-1)){
                        M a=simd_inverse(last[Ship0+aircraft])*last[j];
                        M c=simd_inverse(b[Ship0+aircraft])*b[j];
                        M expected=j>=Tail0?rz(-(near(tick)?154.19f:181.61f)/96.f):ry(31.411f/96.f);
                        rotorError=max(rotorError,simd_distance(dir(c,X),dir(a*expected,X)));
                        rotationTests++;
                    }
                }
                continue;
            }
            if(j==Fan||j==Ship0||j==Ship1||j==Boat)continue;
            for(int a=0;a<3;a++){
                float jump=simd_distance(v(b[j].columns[a]),v(last[j].columns[a]));
                if(jump>delta){delta=jump;peakFrame=frame;peakJoint=j;}
                if(jump>.125f)faults++;
            }
        }
        for(int j=0;j<2;j++){
            float pole=simd_distance(pt(b[Barrel0+j]),pt(b[Shaft0+j]));
            minSpan=min(minSpan,pole);maxSpan=max(maxSpan,pole);
            V hip=pt(b[Thigh0+j]);
            boneError=max(boneError,fabsf(simd_distance(hip,pose.knee[j])-19.81f));
            boneError=max(boneError,fabsf(simd_distance(pose.knee[j],pose.foot[j])-20.94f));
            boneError=max(boneError,fabsf(simd_distance(pose.shoulder[j],pose.elbow[j])-12.32f));
            boneError=max(boneError,fabsf(simd_distance(pose.wrist[j],pose.elbow[j])-12.18f));
            V prev=pt(last[Foot0+j]);
            if(prev.y-shoal(prev.z)< -26.39999f&&pose.foot[j].y-shoal(pose.foot[j].z)< -26.39999f)
                maxSlide=max(maxSlide,simd_distance(prev,pose.foot[j]));
        }
        if(frame>=clap&&frame<=807){
            // 左拳的背甲外法线在手掌局部坐标里沿正 X 方向。
            backUp=min(backUp,simd_dot(dir(b[Hand1],X),Y));
            M inv=simd_inverse(b[Hand0]);
            V h=pt(inv*b[Hand1]);
            static V first=h;
            handTravel=max(handTravel,simd_distance(first,h));
            // 在掌垫的承力范围内，取四指关节相对于掌面的位置，单位为米。
            float nearest=100.f;
            for(auto &vertex:hands.verts){
                int part=int(vertex.pos.w)>>6;
                if(part<Digits+16||part>Digits+27)continue;
                V q=pt(inv*b[part],v(vertex.pos));
                if(q.z>.84f&&q.z<2.68f&&fabsf(q.y)<2.21f)nearest=min(nearest,q.x);
            }
            contactError=max(contactError,fabsf(nearest-1.24f));
        }
        if(simd_distance(pose.wrist[0],pose.wrist[1])<14.67f){
            tests++;
            faults+=mesh.inspect(b,tick,logPrefix,true);
        }
        // 出闸时放松手指，压拳时再逐节锁紧。两段运动期都检查手指相互穿插。
        if(!tick||(frame>=431&&frame<=911)||frame==frames-1){
            faults+=mesh.inspect(b,tick,logPrefix,false);
            localTests++;
        }
        if(tick>=764*4&&tick<801*4)loose+=mesh.pressure(b);
        if(frame>=cut[Salute]&&frame<cut[Stride]){
            closeHits+=nearHands.inspect(b,tick,logPrefix,false);
            if(simd_distance(pose.wrist[0],pose.wrist[1])<14.67f)closeHits+=nearHands.inspect(b,tick,logPrefix,true);
            if(tick>=764*4&&tick<801*4)closeLoose+=nearHands.pressure(b);
            closeTests++;
        }
        last=b;
    }
    printf("%s 覆盖 %d 次近距网格检查，骨长误差 %.6f 米，支撑足滑移 %.6f 米\n",logPrefix,tests,boneError,maxSlide);
    printf("%s 拳掌相对漂移 %.6f 米，接触面偏差 %.6f 米，缸轴间距 %.3f 至 %.3f 米\n",logPrefix,handTravel,contactError,minSpan,maxSpan);
    printf("%s 关节单位轴最大变化 %.5f，位于第 %d 帧、关节 %d，异常计数 %d\n",logPrefix,delta,peakFrame,peakJoint,faults);
    printf("%s 左拳背甲法线与世界正上方最大偏角 %.2f 度\n",logPrefix,acosf(backUp)*180.f/pi);
    printf("%s 覆盖 %d 次手内检查，握持期承力面脱开计数 %d\n",logPrefix,localTests,loose);
    printf("%s 接地履带检查 %d 次，最大滑移 %.6f 米，标高偏差 %.6f 米\n",logPrefix,treadTests,railSlide,railHeight);
    printf("%s 主桨和尾桨转速检查 %d 次，局部单位轴误差 %.7f\n",logPrefix,rotationTests,rotorError);
    printf("%s 逐灯检查 %d 次，峰值 %d 盏\n",logPrefix,lampTests,maxLamps);
    printf("%s 近景指套检查 %d 次，异常相交 %d 次，脱开 %d 次\n",logPrefix,closeTests,closeHits,closeLoose);
    return closeHits||closeLoose||closeTests!=(cut[Stride]-cut[Salute])*4||rotorError>.0021f||rotationTests<21480||faults||loose||railSlide>.0001f||railHeight>.001f||treadTests<16000||backUp<.992f||boneError>.001||maxSlide>.001||handTravel>.001||contactError>.005||minSpan<6.42f||maxSpan>12.25f;
}
}
int main(){return sea::verify();}
