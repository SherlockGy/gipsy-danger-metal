// 各向异性 GGX。所有向量从表面朝外，两个斜率尺度对应顺纹和横纹的微面分布。
struct Microfacet {
    float3 n,t,b;
    float2 a;
};
struct Finish {
    Microfacet under,water;
    float3 pigment,f0;
    float cover;
};
float3 fresnel(float3 f0,float c){
    return f0+(1.-f0)*pow(1.-saturate(c),5.);
}
float waterF(float c){
    // 空气到海水的非偏振菲涅尔反射率，折射率取 1.333。
    c=saturate(c);
    float k=sqrt(1.-.56278*(1.-c*c));
    float s=(c-1.333*k)/(c+1.333*k);
    float p=(1.333*c-k)/(1.333*c+k);
    return .5*(s*s+p*p);
}
Microfacet sheet(float3 n,float3 grain,float rough){
    float3 t=grain-n*dot(n,grain);
    if(dot(t,t)<.000001)t=cross(n,abs(n.y)<.93?float3(0,1,0):float3(1,0,0));
    t=normalize(t);
    float elongate=sqrt(max(.216,1.-.879*length(grain)));
    float2 a=clamp(rough*rough*float2(elongate,1./elongate),.0036,.842);
    return {n,t,cross(n,t),a};
}
float3 toFrame(Microfacet q,float3 v){return float3(dot(v,q.t),dot(v,q.b),dot(v,q.n));}
float3 fromFrame(Microfacet q,float3 v){return v.x*q.t+v.y*q.b+v.z*q.n;}
float lambdaTerm(float3 v,float2 a){
    return sqrt(dot(v.xy*a,v.xy*a)+v.z*v.z);
}
// 对面光源做锥角展宽，同时用高度相关的 Smith 可见度追踪微面的自遮挡。
float specular(Microfacet q,float3 v,float3 l,float3 h,float radius){
    float3 light=toFrame(q,l),eye=toFrame(q,v);
    if(min(light.z,eye.z)<=0.)return 0.;
    float3 m=toFrame(q,h);
    float2 a=sqrt(q.a*q.a+.214*radius*radius);
    m.xy/=a;
    float D=1./(pi*a.x*a.y*sq(dot(m,m)));
    float gv=light.z*lambdaTerm(eye,a);
    float gl=eye.z*lambdaTerm(light,a);
    return .5*D*light.z/max(.000001,gv+gl);
}
float3 conductor(float3 n,float3 v,float3 l,float3 f0,float rough,float radius){
    float3 h=normalize(l+v);
    return fresnel(f0,dot(v,h))*specular(sheet(n,float3(0),rough),v,l,h,radius);
}
float3 layered(Finish s,float3 v,float3 l,float radius){
    float3 h=normalize(v+l);
    float vh=saturate(dot(v,h));
    float nv=saturate(dot(s.under.n,v)),nl=saturate(dot(s.under.n,l));
    float3 rho=fresnel(s.f0,vh);
    float3 gloss=rho*specular(s.under,v,l,h,radius);
    // 粗糙面上多次反射补偿金属在大角度的能量损失。油漆底层只接收穿过界面的部分。
    gloss*=1.+s.f0*(s.under.a.x+s.under.a.y)*(.237+.194*(1.-nv));
    float scatter=.442+2.*vh*vh*sqrt(s.under.a.x*s.under.a.y);
    float returnLight=(1.+(scatter-1.)*pow(1.-nl,5.))*(1.+(scatter-1.)*pow(1.-nv,5.));
    float3 matte=s.pigment*(nl*returnLight/pi)*(1.-rho);
    float ta=1.-waterF(dot(s.water.n,v)),tb=1.-waterF(dot(s.water.n,l));
    float film=waterF(vh)*specular(s.water,v,l,h,radius);
    return (gloss+matte)*mix(1.,ta*tb,s.cover)+film*s.cover;
}
// 在由视角决定的可见微面分布里抽样。反射线在切线空间中沿打磨方向自然展宽。
float3 visibleSample(Microfacet q,float3 v,float2 xi,thread float &atten){
    float3 wo=toFrame(q,v);
    wo.z=max(wo.z,.001);
    float3 e=normalize(float3(q.a*wo.xy,wo.z));
    float r2=dot(e.xy,e.xy);
    float3 x=r2>1e-8?float3(-e.y,e.x,0)*rsqrt(r2):float3(1,0,0);
    float3 y=cross(e,x);
    float2 p=sqrt(xi.y)*float2(cos(xi.x*tau),sin(xi.x*tau));
    p.y=mix(sqrt(max(0.,1.-p.x*p.x)),p.y,.5+.5*e.z);
    float3 h=p.x*x+p.y*y+sqrt(max(0.,1.-dot(p,p)))*e;
    float3 m=normalize(float3(h.xy*q.a,max(h.z,.001)));
    float3 wi=reflect(-wo,m);
    float s=lambdaTerm(wo,q.a);
    atten=wi.z>0.?saturate((wo.z+s)*wi.z/max(.000001,wi.z*s+wo.z*lambdaTerm(wi,q.a))):0.;
    return normalize(fromFrame(q,wi));
}
