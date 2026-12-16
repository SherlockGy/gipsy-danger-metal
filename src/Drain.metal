// 表面水膜在随装甲运动的网格上演进。厚度用毫米，切向距离用米。
struct WetFrame{
    float4 timing;
    float4x4 gravity[25];
    float4x4 wind[25];
    float4 water[25];
};
float3 safeTangent(float4 a,float4 pos,float4 b,float3 fallback){
    float3 u=pos.xyz-a.xyz,v=b.xyz-pos.xyz;
    bool lo=a.w==pos.w&&len2(u)<.0049&&len2(u)>.00000036;
    bool hi=b.w==pos.w&&len2(v)<.0049&&len2(v)>.00000036;
    if(lo&&hi&&dot(u,v)>0.)return .5*(u+v);
    return lo?u:hi?v:fallback;
}
kernel void wetPrepare(texture2d<float,access::read> shell[[texture(0)]],texture2d<float,access::write> tangentU[[texture(1)]],texture2d<float,access::write> tangentV[[texture(2)]],texture2d<float,access::write> initial[[texture(3)]],uint2 k[[thread_position_in_grid]]){
    float4 p=shell.read(k);
    if(p.w<=0.){
        initial.write(float4(0.),k);
        tangentU.write(float4(0.),k);tangentV.write(float4(0.),k);
        return;
    }
    float side=(uint(p.w)&1u)==0u?1.:-1.;
    float3 bx=float3(.021,0,0),by=float3(0,.021,0);
    if(p.w>8.5){
        // 后向甲片的横向投影反号，保持重力沿正下方，曲面法线始终朝外。
        int tag=int(p.w);
        bool front=tag==18||tag==19||tag==22||tag==23;
        bx=float3((front?1.:-1.)*(tag>=18?.0243:.0319),0.,0.);
        by.y=tag>=18?.0485:tag==16||tag==17?.0219:.0327;
    }else if(p.w<2.5){
        float3 h=float3(p.z,0,-p.x);
        bx=normalize(h+float3(.00001,0,0))*(p.w<1.5?.00486:.0227);
        by.y=p.w<1.5?.0062:.021;
    }else if(p.w>6.5)bx=float3(0.,0.,-.01597*side);
    else if(p.w>4.5){bx=float3(0.,side*.01081,0.);by=float3(0.,0.,.01153);}
    float3 u=safeTangent(shell.read(k-uint2(1,0)),p,shell.read(k+uint2(1,0)),bx);
    float3 v=safeTangent(shell.read(k-uint2(0,1)),p,shell.read(k+uint2(0,1)),by);
    if(dot(cross(u,v),cross(bx,by))<=0.){u=bx;v=by;}
    tangentU.write(float4(normalize(u),clamp(length(u),.0024,.054)),k);
    tangentV.write(float4(normalize(v),clamp(length(v),.0024,.054)),k);
    float pin=hash2(k+2713u);
    initial.write(float4(.007+.104*pin*pin,0.,0.,0.),k);
}
kernel void filmStep(texture2d<float,access::read> shell[[texture(0)]],texture2d<float,access::read> tangentU[[texture(1)]],texture2d<float,access::read> tangentV[[texture(2)]],texture2d<float,access::read> last[[texture(3)]],texture2d<float,access::write> next[[texture(4)]],constant WetFrame& f[[buffer(0)]],uint2 k[[thread_position_in_grid]]){
    float4 point=shell.read(k);
    if(point.w<.5){next.write(float4(0),k);return;}
    int bone=int(point.w)-1;
    float dt=f.timing.y,t=f.timing.x;
    float4 u=tangentU.read(k),v=tangentV.read(k);
    float3 normal=normalize(cross(u.xyz,v.xyz));
    float2 pitch=float2(u.w,v.w);
    float4 local=float4(point.xyz,1.);
    float3 a=clamp((f.gravity[bone]*local).xyz,-31.,31.);
    float3 incoming=(f.wind[bone]*local).xyz;
    float incidence=saturate(-dot(incoming,normal)*.057);
    float3 wind=incoming*min(1.,22./max(.001,length(incoming)));
    float3 force=a+wind*(.014+.032*incidence);
    float2 acceleration=float2(dot(force,u.xyz),dot(force,v.xyz));
    // 从四条公共边收集邻格流出的水量和对应动量，同一步内流出总量不超过现有水量。
    float4 old=last.read(k),l=last.read(k-uint2(1,0)),r=last.read(k+uint2(1,0));
    float4 b=last.read(k-uint2(0,1)),h=last.read(k+uint2(0,1));
    float4 influx=max(float4(l.y,-r.y,b.z,-h.z),0.)*float4(l.x,r.x,b.x,h.x);
    float keep=old.x*max(0.,1.-abs(old.y)-abs(old.z));
    float mass=keep+dot(influx,float4(1.));
    float2 flux=(old.yz*keep+influx.x*l.yz+influx.y*r.yz+influx.z*b.yz+influx.w*h.yz)/max(.0001,mass);
    float2 velocity=flux*pitch/dt;
    float friction=hash2(k+92311u);
    float channel=noise(float2(k)*float2(.319,.039)+7.259);
    float threshold=.028+.094*friction+.081*channel;
    uint seed=hash2(k*uint2(7,29))*16777216.+.5;
    uint step=uint(f.timing.z);
    float random=hash(seed+step*27917u);
    float exposure=.039+.94*incidence;
    float source=dt*.042*exposure;
    if(random<dt*1.04*exposure){
        // 大雨滴零散地打湿甲片。眉缘和肩部边角可短暂蓄积来自上游的水。
        float size=hash(seed+step*4289u);
        source+=.057+.594*pow(size,3.);
    }
    float collect=0.;
    if(bone==0){
        float phi=abs(atan2(1.176*point.x,point.z-.116));
        float brow=.123+.351*saturate((phi-.122)/.165)+.129*phi-.163*saturate((phi-1.196)/.143)+.367*sq(sin(phi));
        float strip=gauss((point.y-brow-.039)*47.)*(1.-smoothstep(1.16,1.29,phi));
        float tap=pow(noise(float2(float(k.x)*.1146,t*1.167)),5.);
        collect=.97*strip*(.087+37.*tap);
        if(point.y<brow&&point.y>-.86)threshold*=.733;
    }
    if(bone==2||bone==3){
        collect=gauss((point.y-3.34)*1.19)*.197*sq(channel);
    }
    float wall=.6*gauss((t-22.434)/.632)+.91*gauss((t-25.93)/.417)+.643*gauss((t-36.61)/.613);
    source+=dt*(collect+wall*1.13*(.27+incidence));
    mass=clamp(mass+source*f.timing.w,0.,4.8);
    if(bone>=8){
        // 干舷以下不断更新水层，刚离开水面时通量随重力排出，沿着凹缝分股流下。
        float height=dot(f.water[bone],local);
        float immersion=1.-smoothstep(-.381,.817,height);
        float entrained=(.574+1.464*channel+.843*random)*immersion;
        mass=max(mass,entrained);
        float upwash=gauss((height-.671)*.466)*smoothstep(22.97,25.41,t);
        mass=min(4.8,mass+upwash*dt*(2.031+4.317*channel));
        velocity*=1.-.114*immersion;
    }
    // 用局部湿润程度近似接触线的滞后。较厚的水线吸引邻格的薄膜，流过铆钉时被分流。
    float wet=old.w;
    float mobile=smoothstep(threshold*.72,threshold*1.69,mass+.026*wet);
    float2 gather=clamp(float2(r.x-l.x,h.x-b.x),-.61,.61);
    float2 pinning=float2(r.w-l.w,h.w-b.w);
    float2 drive=acceleration+gather*7.37+pinning*2.147;
    velocity+=dt*drive;
    float viscous=5.18+7.14/(1.+26.4*mass)+51.*(1.-mobile);
    velocity*=exp(-viscous*dt)*(.246+.754*mobile);
    // 朝外的惯性使附着膜破裂，余水从板缘脱离。
    float detached=max(0.,dot(a,normal)-2.74);
    mass*=exp(-dt*(.021+.057*detached*mobile+.744*max(0.,mass-2.14)));
    float2 move=velocity*dt/pitch;
    move*=min(1.,.894/max(.0001,abs(move.x)+abs(move.y)));
    wet=max(wet*exp(-dt*1.971),smoothstep(.091,.614,mass));
    next.write(float4(mass,move,wet),k);
}
kernel void saveFilm(texture2d<float,access::read> src[[texture(0)]],texture2d<float,access::write> dst[[texture(1)]],uint2 k[[thread_position_in_grid]]){
    float4 value=src.read(k);
    float h=(value.x+.037*value.w);
    dst.write(float4(sqrt(saturate(h/4.841))),k);
}
