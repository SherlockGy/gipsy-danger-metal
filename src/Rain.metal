// 每滴雨由入射轨迹、接触时刻、向外迸射和重力回落四部分组成。
struct RainSeed {float4 local,normal;};
struct RainDrop {float4 position,motion,color;};
float3 localRainLight(float3 p,float3 v,constant U& g,constant float4x4* bones,float gloss){
    float3 sun=g.sun.xyz;
    float3 key=g.key.xyz;
    float3 c=float3(.078,.133,.168);
    float flash=g.sun.w;
    float scattering=.33+2.14*pow(saturate(dot(-v,sun)),3.);
    c+=float3(.27,.521,.743)*(1.+3.74*flash)*scattering;
    c+=float3(.261,.319,.348)*(.36+1.131*pow(saturate(dot(-v,key)),6.));
    c+=coreLight(p,g)*.462;
    float3 diff=p-g.mask.xyz;
    float3 axis=g.search.xyz;
    c+=float3(1.,.843,.472)*coneFactor(normalize(diff),axis,.268)*39./(1.+.17*len2(diff));
    for(int k=0;k<2;k++){
        float s=float(k*2-1);
        float3 helicopter=shipLamp(p,bones,k,g.eye.w);
        c+=float3(.38,.79,1.341)*coneFactor(-normalize(helicopter),shipAxis(k,g.eye.w),.164)*(.852+flash);
        float3 chest=marker(bones,k,0),arm=marker(bones,k,2),leg=marker(bones,k,1);
        c+=float3(.96,.883,.583)*(6./(1.+len2(chest-p))+8./(1.+len2(arm-p))+19./(1.+len2(leg-p)));
    }
    return c*(.537+8.271*pow(gloss,5.837));
}

kernel void contactRain(constant U& g[[buffer(0)]],constant float4x4* bones[[buffer(1)]],World world[[buffer(2)]],device const float4x4 *poses[[buffer(6)]],device const RainSeed *seeds[[buffer(7)]],device RainDrop *drops[[buffer(8)]],uint id[[thread_position_in_grid]]){
    drops[id].position=float4(0.);
    RainSeed seed=seeds[id];
    uint bone=uint(seed.local.w),count=uint(g.extra.w);
    float4 loc=float4(seed.local.xyz,1.);
    float3 current=(bones[bone]*loc).xyz;
    float4 vis=project(current,g);
    if(vis.w<.3||any(abs(vis.xy)>vis.w*1.63+6.)||current.y<-.47)return;
    float t=g.eye.w;
    uint k=id*32147u+5261u;
    float life=.217+.213*hash(k);
    float cycle=t/life+seed.normal.w;
    float dt=life*(fract(cycle)-.255);
    uint key=uint(int(floor(cycle)))*49393u+k;
    float a=hash(key+715u),b=hash(key+274u),c=hash(key+3871u);
    float3 normal=normalize((bones[bone]*float4(seed.normal.xyz,0.)).xyz);
    float gust=.51+.319*sin(.847*t+.041*current.z)+.17*sin(2.03*t+current.y*.08);
    float3 entry=float3(6.76+4.41*gust,-15.74-5.8*a,2.11+2.43*b);
    bool close=g.cue.x==10.;
    if(close){
        // 机体前方的乱流卷向胸口，夹带迎面飞沫。向外反弹前由当前护圈和叶根几何判断遮挡。
        float wake=sin(3.61*t+current.x*.477);
        entry=float3(5.791+3.717*gust,-14.97-6.31*a,-3.57-3.717*b+1.49*wake);
    }
    float3 upwind=-normalize(entry);
    float face=dot(upwind,normal);
    if(face<=.023||face<.87*hash(key+1441u)||blocked(world,current+normal*.007,upwind,64.))return;
    float q=dt*24.+4.;
    uint i=uint(q);
    float4x4 first=poses[count*i+bone],second=poses[count*(i+1)+bone];
    float3 p=(first*loc).xyz,l=(second*loc).xyz;
    float3 motion=(p-l)*24.;
    float3 start=mix(p,l,fract(q));
    float3 position=start,velocity=entry;
    float width=.0016+.0073*c*c,stretch=width;
    float alpha=.201+.622*b;
    float z=dt/life;
    if(dt<0.){
        position+=velocity*dt;
        alpha*=smoothstep(-.255,-.14,z);
    }else{
        float3 rel=entry-motion;
        float e=max(0.,dot(-rel,normal));
        float angle=tau*hash(key+53u);
        float3 x=ortho(normal),y=cross(normal,x);
        float3 splash=x*cos(angle)+y*sin(angle);
        velocity=motion+(.074+.172*a)*(rel+e*normal)+splash*(.065+.194*b)*e+normal*e*(.054+.194*c);
        float drag=.14+.237*b;
        float factor=drag*(1.-exp(-dt/drag));
        float3 wind=float3(3.74,0,.91);
        position+=factor*(velocity-wind)+wind*dt+normal*.007;
        position.y-=4.905*dt*dt;
        velocity=mix(wind,velocity,exp(-dt/drag))-float3(0,9.81*dt,0);
        alpha*=.781*(1.-smoothstep(.076,.735,z));
        if(a>.82){
            width=.038+.229*dt+.049*hash(key+25u);
            stretch=-width*.74;
            alpha*=.061;
        }
    }
    float3 view=normalize(g.eye.xyz-position);
    float3 color=localRainLight(position,view,g,bones,hash(key+181u));
    if(close){
        // 暖光只从炉口方向穿过水珠，薄雾和承重环的冷反光各自保留不同的扩散宽度。
        float3 axis=normalize(bones[4][2].xyz);
        float3 rel=position-g.core.xyz;
        float depth=dot(rel,axis);
        float radius=length(rel-depth*axis);
        float warm=gauss((radius-2.707)*1.241)*smoothstep(-.311,.743,depth);
        float spark=pow(hash(key+718u),6.);
        bool puff=stretch<0.;
        color*=.071+.641*spark;
        color+=float3(2.78,.39,.061)*(.117+.814*spark)*warm;
        color+=float3(.316,.476,.637)*(.171+1.271*spark)*max(.11,normal.y);
        float scale=puff?.414:.293;
        width*=scale;
        stretch*=scale;
        alpha*=(puff?.44:.736)*(dt<0.?.39:.391+1.11*spark);
        if(bone==4u)alpha*=.117;
    }
    drops[id]={float4(position,width),float4(velocity,stretch),float4(color,alpha)};
}
