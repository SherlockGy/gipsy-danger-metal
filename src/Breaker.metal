// 船台下水产生的斜向波包，供 C++ 机位、Metal 海面和雾沫模拟共用。米制坐标，+q 为沿浪脊右向。
struct Wake {
    float head,span,across,crest,foam,reach,horizontal,weight;
};
inline float wakeBell(float u){return exp(-u*u);}
inline float wetStep(float a,float b,float x){
    float v=(x-a)/(b-a);
    v=v<0.f?0.f:v>1.f?1.f:v;
    return v*v*(3.f-2.f*v);
}
inline Wake wakeSample(float x,float z,float t){
    float f=24.f*t-573.f;
    float a=.743f*(z-80.61f)-.6693f*(x+28.13f);
    float q=.743f*(x+28.13f)+.6693f*(z-80.61f);
    float weight=wetStep(-8.7f,-.57f,f)*(1.f-wetStep(24.f,39.7f,f));
    weight*=1.f-wetStep(19.f,38.f,fabs(q));
    if(weight<.00001f)return {0,0,q,0,0,0,0,0};
    // 浅水底坡使侧向速度随纵深变化，浪脊逐渐前倾。背风一边先碎，前缘在惯性下仍继续升高。
    float yaw=.112f*q-.0091f*q*q;
    float path=.523f*f+.00626f*f*f+yaw;
    float s=sin(q*1.63f+.237f*f);
    float phase=1.43f*q+.071f*f;
    float ruffle=.184f*s+.097f*sin(3.97f*q-.311f*f)+.051f*sin(q*9.319f+.29f*f);
    float d=a-path-ruffle;
    float shoulder=wetStep(-.663f,1.217f,q);
    float climb=wetStep(5.2f,8.191f,f);
    float shoulderPeak=wakeBell((q-.216f)*1.17f)*wakeBell((f-8.176f)*.347f);
    float heave=1.107f*climb*shoulder+.719f*shoulderPeak;
    float windward=q+4.961f-.159f*f;
    heave+=(1.11f*wakeBell(windward*.986f)+.367f*wakeBell(windward*.533f))*wakeBell((f-4.27f)*.136f);
    // 左舷排水先打出一股短促的反射浪，主波通过时风沿右后方切开波头。
    float gust=wakeBell((f-1.37f)/3.83f);
    heave+=.917f*wakeBell((q+5.896f-.116f*f)/.914f)*gust;
    heave-=.963f*wakeBell((q+3.617f)/1.156f)*wakeBell((f-7.66f)/2.097f);
    heave+=.536f*wakeBell((q-1.77f)/1.517f)*wetStep(9.717f,14.31f,f);
    heave-=.381f*wetStep(2.691f,4.281f,q)*wakeBell((f-7.76f)/3.747f);
    // 浪头在灯前折回。迎风侧从右向左洒落，分叉后露出水色较深的浪背。
    float fan=wakeBell((f-11.39f)/3.17f);
    float crown=wakeBell((q-1.967f)/.893f);
    float fanHeight=.726f*crown+.417f*wakeBell((q-1.16f)/1.137f);
    heave+=fan*(fanHeight-.171f*wetStep(2.663f,4.1f,q));
    float split=wakeBell((f-12.41f)/3.067f);
    heave+=split*(.521f+.311f*cos(q*3.117f-.133f*f))*wakeBell((q+3.886f)/2.213f);
    float comb=.157f*sin(q*4.371f+.611f*f)+.117f*sin(q*7.731f-.253f*f)
              +.064f*sin(q*14.517f+.151f*f);
    heave+=comb*(.573f+.636f*wakeBell(windward/2.731f))*(1.f-wetStep(12.f,21.f,f));
    float height=5.013f+.143f*sin(.716f*q-.048f*f)+.087f*s+.071f*sin(3.81f*q+.474f*f);
    height+=heave-.733f*wetStep(6.71f,14.41f,f)-1.116f*wetStep(12.31f,21.167f,f);
    float front=wetStep(-.817f,.911f,d);
    float curl=.599f+.146f*sin(phase)+.169f*sin(3.43f*q-.1397f*f);
    float cap=wakeBell(d/(4.27f-front*2.397f+.43f*curl));
    float wedge=1.f-.59f*wetStep(10.f,22.f,fabs(q));
    float level=height*cap*wedge;
    float lip=wakeBell((d-.07f)/1.047f)*(.58f+.314f*curl);
    float late=wetStep(11.3f,17.61f,f);
    // 第一股卷水贴近镜面时被挤到左下，形成第二道更低、含气量更高的浪尖。
    float offset=d-3.39f-.261f*sin(phase*.816f);
    float second=1.f-wetStep(.437f,2.381f,q+.457f);
    // 前缘的涌升沿波峰移动。富含空气的水向右卷过镜头，唇缘前倾，撞击后迅速塌回水面。
    float shear=(q+2.67f-.816f*(f-14.f));
    float slap=wakeBell((f-15.842f-.337f*shear)/2.011f)*wakeBell(shear/3.317f);
    float breaker=wakeBell(offset/(1.014f+.317f*slap))*late*second*(.796f+.109f*sin(1.641f*q+.347f*f));
    level+=breaker*(3.041f+2.516f*slap-.746f*wetStep(16.9f,21.1f,f));
    float roll=lip*(.811f+.169f*curl+.673f*fan*crown)*wetStep(-1.1f,6.31f,f)+breaker*(.426f+.257f*slap);
    float body=level-.347f*wakeBell((d-4.97f)/2.66f)-.361f*wakeBell((d+6.61f)/4.173f);
    return {height,d,q,body,lip+.873f*breaker,breaker,roll,weight};
}

// 浪谷中前一脚留下的回水从膝后向摄影机传播。下一个脚跟落底前，风把它削成两股。
// 海面、带水边界、泡沫粒子的出发点用同一条波脊，避免水花从浪底往上穿。
struct ReturnWave{float height,slip,head,foam;};
inline float crossLine(float x,float t){
    return 125.97f-10.41f*(t-49.84f)-.247f*x+1.496f*sin(x*.226f+1.243f*t)+.73f*sin(.587f*x-.714f*t);
}
inline ReturnWave kickWave(float x,float z,float t){
    if(t<48.84f||t>52.937f)return {0,0,0,0};
    float age=t-50.357f;
    float life=wetStep(48.84f,49.987f,t)*(1.f-wetStep(50.69f,52.937f,t));
    float west=wakeBell((x+11.74f+2.64f*age)/10.214f);
    float east=wakeBell((x-6.417f-2.463f*age)/13.854f);
    float force=(west+.819f*east)*life;
    float width=.617f+1.817f*west+.577f*east;
    float d=z-crossLine(x,t);
    float height=force*(7.113f+.814f*sin(.871f*x-.476f*t)+.867f*sin(.417f*x+.933f*t));
    float face=wakeBell(d/(d<0.f?4.387f+width:12.617f));
    float lip=wakeBell((d+1.073f)/(1.931f+width));
    float edge=wakeBell((d+1.416f)/(1.97f+width*.761f));
    float rear=wakeBell((d-10.76f-.831f*x)/3.987f);
    return {height*(face+.073f*lip+.137f*rear),height*(.274f*lip+.177f*face),d,force*(edge+.117f*rear)};
}
