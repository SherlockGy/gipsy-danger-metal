#include <metal_raytracing>
namespace rt=metal::raytracing;
using World=rt::instance_acceleration_structure;

float3 ortho(float3 v){
    return normalize(cross(v,abs(v.y)<.96?float3(0,1,0):float3(1,0,0)));
}
// 圆盘样本用于软阴影、粗糙面反射与漫反射半球采样。
float2 disk(float2 u){
    float angle=tau*u.x;
    return sqrt(u.y)*float2(cos(angle),sin(angle));
}
float3 spread(float3 n,float2 u,float k){
    float3 x=ortho(n),y=cross(n,x);
    return normalize(n+k*(x*u.x+y*u.y));
}
bool blocked(World world,float3 from,float3 dir,float length){
    if(length<.004)return false;
    rt::ray r(from,dir,.0032,length);
    rt::intersector<rt::triangle_data,rt::instancing> scan;
    scan.assume_geometry_type(rt::geometry_type::triangle);
    scan.accept_any_intersection(true);
    return scan.intersect(r,world).type!=rt::intersection_type::none;
}
// 海天反射的照度与风暴共用闪电和光源，飞行器移动时灯带在甲板上偏移。
float3 surroundings(float3 p,float3 r,float rough,constant U& g,texture3d<float> tex){
    float3 sun=g.sun.xyz,key=g.key.xyz;
    float t=g.eye.w;
    float3 q=r*float3(6.,12.,6.)+p*.011+float3(-t*.088,11.,.01*t);
    float ceiling=.61*skyNoise(q,tex)+.26*skyNoise(q*2.63,tex)+.13*skyNoise(q*6.12,tex);
    float br=.41+1.427*smoothstep(.32,.69,ceiling);
    float3 low=float3(.002,.004,.006),high=float3(.018,.039,.061)*br;
    float3 env=mix(low,high,smoothstep(-.14,.49,r.y));
    float3 white=float3(.79,.928,1.);
    env+=white*.031*gauss((r.y-.024)*7.)*br;
    env+=ice*(.076+g.sun.w*.97)*pow(saturate(dot(r,sun)),4.)*br;
    // 乌云的亮口在纵向上较窄，防止整片黑色钢板发灰。
    float flash=g.sun.w;
    float3 ledge=normalize(float3(-.61,.26,-.81));
    float3 edge=normalize(float3(.79,.16,-.39));
    float3 key2=normalize(float3(-.51,.306,.74));
    float3 front=normalize(float3(.189+.21*sin(t*.568),.49+.083*sin(t*.93),.861));
    float haze=1.+rough*rough*18.;
    float k=gauss((r.y-ledge.y)*15./haze)*pow(saturate(dot(r,ledge)),17.);
    float b=gauss((r.y-edge.y)*19./haze)*pow(saturate(dot(r,edge)),31.);
    float a=gauss((r.x-key2.x)*13./haze)*pow(saturate(dot(r,key2)),34.);
    float f=gauss((r.y-front.y)*25./haze)*pow(saturate(dot(r,front)),54.);
    env+=(float3(.514,.872,1.)*(k*5.231+b*3.873)+white*(a*1.412+f*1.311))*br*(1.+flash*1.87)/haze;
    return env*(1.+flash*1.077)*(g.cue.x==11.?.31:g.cue.x==13.?.336:g.cue.x==14.?mix(.411,1.,smoothstep(1162.,1191.,g.eye.w*24.)):1.);
}

float3 coreLight(float3 p,constant U &g){
    float t=g.eye.w;
    return float3(9.731,.831,.117)*(g.cue.x==10.?.367:1.)*(.46+.63*smoothstep(9.2,12.23,t)+.51*gauss((t-g.weather.z-.077)*2.66))/(1.+.19*len2(g.core.xyz-p));
}
// 搜索灯到海面的光路同时受船、机体以及浪峰的遮挡。清水产生镜面高光，泡沫把入射能量向周围散射。
float3 waterLamp(World world,float3 p,float3 n,float3 v,float foam,float t,float3 origin,float3 axis,float opening,float3 energy){
    float3 back=origin-p;
    float d=length(back);
    float3 l=back/max(.001,d);
    float incidence=saturate(dot(l,n));
    float spot=dot(-l,axis);
    if(spot<1.-6.1*opening*opening||incidence<.002||d>122.)return float3(0.);
    float fall=coneFactor(-l,axis,opening)/(d*d+21.);
    if(fall<.000001||blocked(world,p+n*.07,l,d-.491))return float3(0.);
    if(t>38.41&&t<49.71){
        for(int sample=1;sample<=5;sample++){
            float3 site=p+back*(float(sample)/6.);
            fall*=smoothstep(-.92,1.17,site.y-stormProfile(site.xz,t).x);
        }
    }
    float3 mirror=conductor(n,v,l,float3(.02037),.179,.063);
    float3 lit=mix(mirror+float3(.002,.018,.026)*incidence,float3(.167,.196,.209)*incidence,foam);
    return min(4.67,lit*energy*(fall*exp(-d*.0061)));
}
// 反射光线真正击中邻接零件时读取该三角形的材质和插值法线，避免用天空替代关节缝隙。
float3 bounce(float3 from,float3 r,World world,device const Vertex* vertices,device const uint* indices,device const uint* starts,constant float4x4* bones,constant U& g,texture3d<float> tex,float rough,thread float &distanceHit){
    rt::ray path(from,r,.004,164.);
    rt::intersector<rt::triangle_data,rt::instancing> query;
    query.assume_geometry_type(rt::geometry_type::triangle);
    auto hit=query.intersect(path,world);
    distanceHit=200.;
    if(hit.type==rt::intersection_type::none)return surroundings(from,r,rough,g,tex);
    distanceHit=hit.distance;
    uint k=starts[hit.instance_id]+hit.primitive_id*3u;
    Vertex a=vertices[indices[k]],b=vertices[indices[k+1]],c=vertices[indices[k+2]];
    uint key=uint(a.pos.w);
    float2 uv=hit.triangle_barycentric_coord;
    float3 pt=from+r*hit.distance;
    float3 n=normalize((bones[key>>6]*float4(a.n.xyz*(1.-uv.x-uv.y)+b.n.xyz*uv.x+c.n.xyz*uv.y,0.)).xyz);
    if(dot(n,r)>0.)n=-n;
    uint m=key&63;
    if(isLuminaire(m)){
        // 反射的采样点只需三角形重心坐标，完全复用灯壳的局部亮度。
        float3 local=a.pos.xyz*(1.-uv.x-uv.y)+b.pos.xyz*uv.x+c.pos.xyz*uv.y;
        return radianceAt({key>>6,local,pt},m,.5,g);
    }
    if(m==Hot||m==Fire){
        float3 relative=pt-g.core.xyz;
        float rise=dot(relative,bones[0][1].xyz);
        return float3(2.32,.127,.016)*(g.cue.x==10.?.491:1.)*(.024+.97*smoothstep(-.157,1.427,rise)+.856*gauss(length(relative)*.816))*(.24+.76*smoothstep(8.17,12.36,g.eye.w));
    }
    if(m==Porthole)return float3(1.59,.648,.124)*g.cabin.w;
    if(m==Signal)return float3(17.21,.173,.049)*g.alarm.w;
    if(m==Glass)return float3(.351,.23,.064);
    float3 base=pal(m);
    float3 F=mix(float3(.037),base,.52);
    float3 fill=float3(.011,.021,.031)*(.77+.61*n.y);
    // 二次命中点仍然接受几何遮挡，避免没有直达光的装甲夹缝反射出亮蓝色天空。
    float3 origin=pt+n*.012;
    float cosine=saturate(dot(n,g.sun.xyz));
    if(cosine>.01&&!blocked(world,origin,g.sun.xyz,73.))
        fill+=float3(.134,.217,.269)*cosine*(1.+g.sun.w*2.3);
    float3 heat=coreLight(pt,g)*saturate(dot(n,normalize(g.core.xyz-pt)))*.119;
    if(heat.r>.007&&blocked(world,origin,normalize(g.core.xyz-pt),distance(g.core.xyz,pt)-.471))heat=0.;
    float3 ref=reflect(r,n);
    float3 glossy=surroundings(pt,ref,.36,g,tex)*fresnel(F,-dot(n,r));
    // 对真实命中面再做一次灯光估计。以入射强度选出贡献最大的局部光，重复测试遮挡。
    // 只追踪一盏二次照明灯，遮挡处宁可损失微小能量，也不允许灯光穿透钢板。
    float best=.013;
    int selected=-1;
    for(int j=0;j<int(g.lightRig.x);j++){
        float3 delta=g.lampP[j].xyz-pt;
        if(dot(delta,n)<=0.)continue;
        float d2=dot(delta,delta);
        float3 l=delta*rsqrt(max(.0001,d2));
        float cone=coneFactor(-l,g.lampD[j].xyz,g.lampD[j].w);
        float energy=dot(g.lampC[j].xyz,float3(.247,.669,.084))*cone*dot(l,n)/(d2+sq(g.lampP[j].w));
        if(energy>best){best=energy;selected=j;}
    }
    if(selected>=0){
        float3 delta=g.lampP[selected].xyz-pt;
        float d=length(delta),radius=g.lampP[selected].w;
        float3 to=delta/max(.0001,d);
        if(!blocked(world,origin,to,d-radius-.04)){
            float3 energy=g.lampC[selected].xyz;
            float3 tint=energy/max(.001,dot(energy,float3(.247,.669,.084)));
            fill+=tint*(min(best,22.)*.243*exp(-.005*d));
            glossy+=min(1.39,tint*conductor(n,-r,to,float3(.041),.329,radius/d)*best);
        }
    }
    return (fill+heat)*base+.344*glossy;
}
kernel void traceSurface(texture2d<float,access::read> raw[[texture(0)]],depth2d<float> depth[[texture(1)]],texture2d<float,access::read> normals[[texture(2)]],texture2d<float,access::read> bases[[texture(3)]],texture2d<float,access::read> films[[texture(4)]],texture3d<float> noiseTex[[texture(5)]],texture2d<float,access::write> dst[[texture(6)]],depth2d<float> sha[[texture(7)]],depth2d<float> shb[[texture(8)]],texture2d<float,access::read> fibre[[texture(9)]],
  constant U& g[[buffer(0)]],constant float4x4* bones[[buffer(1)]],World world[[buffer(2)]],device const Vertex* vertices[[buffer(3)]],device const uint* indices[[buffer(4)]],device const uint* starts[[buffer(5)]],
#ifdef SEA_LIGHTMETER
 device half4* contribution[[buffer(6)]],
#endif
 uint2 id[[thread_position_in_grid]]){
    float4 src=raw.read(id);
    float4 nr=normals.read(id);
    if(depth.read(id)>.999997||abs(nr.w)<.001){dst.write(float4(src.rgb,1.),id);return;}
    float2 sz=float2(dst.get_width(),dst.get_height()),uv=(float2(id)+.5)/sz;
    float3 p=pointAt(uv,viewZ(depth.read(id),g),g);
    float3 v=normalize(g.eye.xyz-p),n=normalize(nr.xyz);
    float4 base=bases.read(id);
    float k=hash2(id*uint2(9859,17971));
    float2 u=fract(g.fx.zw+float2(k,hash2(id+947u)));
    float2 du=disk(u);
    float2 du2=disk(fract(float2(.23971,.4281)+u.yx));
    float t=g.eye.w;
    if(nr.w<0.){
        // 正面灯光、信号灯和机体倒影随每块波面的方向破碎。
        float3 c=src.rgb;
        if(base.z<202.&&g.storm.z<.97){
            float3 pools=0.;
            for(int j=0;j<2;j++){
                for(float side=-1.;side<1.5;side+=2.){
                    pools+=waterLamp(world,p,n,v,base.y,t,projector(bones,j,side,t),beamAxis(j,side,t),.127,float3(926.,2184.,3371.));
                }
                float3 legAxis=normalize((bones[12+j]*float4((2*j-1)*.25,-.866,.631,0)).xyz);
                pools+=waterLamp(world,p,n,v,base.y,t,marker(bones,j,1),legAxis,.292,float3(119.,124.,82.))*(g.cue.x==12.?.041:1.);
            }
            if(g.cue.w==4.)for(int i=0;i<4;i++){
                float3 source=g.lampP[i].xyz;
                float3 axis=g.lampD[i].xyz;
                float3 power=g.lampC[i].xyz;
                pools+=waterLamp(world,p,n,v,base.y,t,source,axis,g.lampD[i].w,power)*(g.cue.x==7.?1.138:.369);
                if(g.cue.x==7.){
                    // 低角度时灯束穿进含泡的水体，角度较浅的波脊会透出青光。
                    float3 q=p-source;
                    float run=max(.014,dot(q,axis));
                    float spread=2.713+run*.183;
                    float w=gauss(length((q-run*axis)*float3(.919,1.211,1.13))/spread)*gauss(run/49.);
                    float wave=(.479+.521*pow(saturate(n.y*1.39),1.39))*(.81+.479*base.y);
                    // 上方较陡的入射束照亮背浪，水下的光程在前景迅速增长。
                    float extinction=exp(-.077*max(0.,run-24.));
                    float inside=smoothstep(-16.,9.,q.x);
                    float rim=smoothstep(1.071,2.741,p.y);
                    float facet=saturate(.471+.31*n.z+.37*n.y+.21*base.y);
                    pools+=float3(.029,2.361,3.43)*w*wave*extinction*(.296+1.217*inside)*(.241+.871*rim+.181*facet);
                }
            }
            c+=pools*(1.-g.storm.z)*(g.cue.x==7.?(1.-smoothstep(146.,221.,base.z))*(1.-.781*smoothstep(59.,76.,p.z-g.cart.z)):1.-smoothstep(115.,202.,base.z));
        }
        if(base.z<160.&&base.y<.98&&base.x>.038){
            float3 r=reflect(-v,n);
            if(r.y>.01){
                float dist;
                float3 mirror=bounce(p+n*.021,r,world,vertices,indices,starts,bones,g,noiseTex,.23,dist);
                if(dist<164.){
                    // 波面曲率和含气水层拓宽灯影。高亮光源不能以零粗糙度出现在每条微小波纹上。
                    if(g.cue.w==4.)mirror=mirror/(1.+.131*max(mirror.r,max(mirror.g,mirror.b)));
                    // 膝前翻出的乳白水层还会透射光。只用介质的菲涅耳反射率替换反射的那一份。
                    float spec=g.cue.x==12.?.73*base.x:g.cue.w==4.?.637:.87;
                    if(g.cue.x==12.)mirror=mirror/(1.+.937*max(mirror.r,max(mirror.g,mirror.b)));
                    c=mix(c,mirror*(.21+base.x*.58),spec*(1.-base.y));
                }
            }
        }
        if(g.cue.x==7.){
            // 车灯在斜坡末端的浪肩内散射。只在浅水泡沫的下层吸收红光，保留朝向天空的镜面反射。
            float shore=smoothstep(-61.17,1.841,p.x)*smoothstep(48.,81.,p.z);
            float east=smoothstep(-21.,24.,p.x)*smoothstep(43.,68.,p.z);
            float cross=gauss((p.z-g.cart.z-57.114+.191*p.x)/19.11);
            float facet=saturate(.531+.436*n.y-.714*n.z+.236*n.x);
            float ridge=smoothstep(.541,3.117,p.y)*(.161+.776*base.y+.379*facet);
            float shaft=saturate(.811*east+.511*shore);
            float strike=g.sun.w;
            float subsurface=(.131+1.071*strike)*shaft*ridge;
            float cap=saturate(.477*shore+.731*east);
            c*=mix(float3(1.),float3(.041,.759,1.191),cap*(.841+.157*strike));
            c+=float3(.007,.337,.614)*subsurface*(.541+.614*cross);
            c+=float3(.001,.049,.111)*shaft*(.071+strike*1.137)*(.271+.911*facet+.37*base.y);
            float sprayRidge=smoothstep(.93,3.17,p.y)*(.21+.613*facet+.377*base.y);
            float breakLight=smoothstep(4.741,36.17,p.x)*gauss((p.z-97.11)/24.317);
            c+=float3(.027,.319,.476)*breakLight*(.417+1.23*strike)*(.149+sprayRidge);
            // 最前一重浪在蓝灯直射范围外。天光经陡坡反照，脊线背面由落下的白水遮住。
            float outer=gauss((p.x+86.)/21.1)*smoothstep(48.,102.,p.z);
            float nearWater=smoothstep(79.41,121.17,p.z)*smoothstep(-42.11,9.17,p.x);
            float backWave=smoothstep(1.731,6.19,p.x)*smoothstep(81.11,115.91,p.z);
            float intercept=pow(saturate(.61*n.y-.491*n.z-.417*n.x),1.631);
            float roughen=.151+.841*base.y+.776*intercept+.433*abs(n.x);
            float tumble=skyNoise(float3(p.x*.591,p.z*.753,t*1.131)+float3(t,0.,-.53*t),noiseTex);
            float current=(.47+.911*tumble)*roughen;
            float3 bounced=float3(.094,.241,.311)*(.141+1.736*strike);
            float3 shadow=float3(.067,.256,.317)*(.174+1.137*strike);
            c+=bounced*current*nearWater+shadow*current*backWave;
            c*=1.-.716*outer;
        }
        // 水下向上看时，界面外侧遵循折射定律。越过临界角的光只返回水体内部。
        if(g.storm.z>.001){
            float3 through=refract(-v,n,1.333);
            float3 path=reflect(-v,n);
            float3 deep=float3(.0024,.0171,.036)*(.74+.74*saturate(path.y));
            float cosv=saturate(dot(n,v));
            float tir=smoothstep(.641,.696,cosv);
            float3 under=deep;
            if(len2(through)>.42){
                float range;
                float3 beyond=bounce(p-n*.049,through,world,vertices,indices,starts,bones,g,noiseTex,.13,range);
                float rim=pow(saturate(dot(through,normalize(float3(.12,.848,.44)))),6.);
                float bright=.49+1.53*rim+.46*g.sun.w;
                if(range>165.)beyond+=float3(.174,.379,.614)*bright;
                float fres=.021+.979*pow(1.-saturate(-dot(through,n)),5.);
                under=mix(deep,beyond,tir*(1.-fres));
            }
            under+=float3(.128,.321,.41)*base.y*(.618+.741*cosv);
            c=mix(c,under,g.storm.z);
        }
        if(g.cue.x==14.){
            float first=smoothstep(1054.,1096.,24.*t);
            float back=smoothstep(1164.,1193.,t*24.);
            c*=mix(.061+.107*first+(.211+.491*first)*min(g.sun.w,1.),1.,back);
            c*=mix(float3(.297,.664,1.274),float3(1.),back);
            float3 through=normalize(float3(.716,-.23,.886));
            float dusk=.071+.941*g.sun.w;
            float spill=gauss((p.x+3.176)/10.317)*gauss((p.z-g.anchor.z-8.17)/10.317);
            c+=float3(.144,.779,1.481)*dusk*spill*(1.-back)*(.483+.954*base.y+.216*dot(n,through));
        }
        dst.write(float4(c,1.),id);return;
    }
    if(g.cue.w==6.&&p.z< -511.){
        // 远岸受雾的低频遮蔽，保留拱门内部光源及山脊的受光朝向。近景逐个采样的灯不参与几百米外的照明。
        int kind=int(src.w+.5);
        float ridge=saturate(dot(n,normalize(float3(.413,.914,.491))));
        float steep=smoothstep(23.,131.,p.y);
        float3 ink=float3(.0041,.0119,.0224)*(.41+.93*ridge);
        if(kind==Granite||kind==Concrete){
            float s=skyNoise(.024*p,noiseTex)+.63*skyNoise(shear(.072*p),noiseTex);
            ink*=.696+.781*s;
            ink+=float3(.0011,.009,.017)*steep;
            if(kind==Concrete)ink+=float3(.001,.017,.041)*(.49+.421*steep);
            float falloff=1.-smoothstep(1074.,1128.,t*24.);
            float spill=smoothstep(.26,.89,.781*s+.619*ridge-.191);
            ink*=.497+.573*falloff+.641*g.sun.w;
            ink+=float3(.037,.141,.313)*(.267+.737*spill)*steep*g.sun.w;
        }else{
            float brightness=kind==Silver?.481:kind==Steel?.111:kind==Amber?1.319:kind==Fluorescent?2.4:kind==Light?4.73:.004;
            float3 color=kind==Amber?float3(1.017,.749,.361):kind==Fluorescent?float3(.462,.837,1.16):float3(.92,1.,.893);
            ink+=(.941+.731*ridge)*color*brightness*3.671;
        }
        dst.write(float4(ink,1.),id);return;
    }
    float4 layer=films.read(id);
    float3 w=normalize(layer.xyz);
    float3 from=p+n*.0085+v*.003;
    float3 rain=normalize(float3(-.457,.881,-.121));
    float4 field=fibre.read(id);
    float wet=saturate(layer.w);
    float drop=saturate(field.w);
    uint material=uint(src.w);
    if(dot(n,rain)<-.13||blocked(world,from,rain,51.))wet*=.32;
    float rough=clamp(nr.w-.017*wet,.097,.78);
    float metal=base.w;
    float3 alloy=clamp(base.rgb*1.37+.043,.038,.81);
    if(material==Oxide)alloy=base.rgb*1.219+.029;
    float3 binder=mix(float3(.039),float3(.014),wet);
    float3 f0=mix(binder,alloy,metal);
    float3 diff=base.rgb*(1.-metal)*(.97-.31*wet);
    float polish=mix(.154,.069,saturate(.71*wet+.83*drop));
    Finish surface={sheet(n,field.xyz,rough),sheet(w,field.xyz*.112,polish),diff,f0,wet};
    float3 L=g.sun.xyz,B=g.key.xyz;
    float flash=g.sun.w;
    float3 color=0.;
    // 近场灯采用圆盘光源。每个快门样本独立计算遮挡，按锥体和距离平方衰减。
    for(int j=0;j<int(g.lightRig.x);j++){
        float3 delta=g.lampP[j].xyz-p;
        float d2=dot(delta,delta),range=sqrt(d2);
        float3 to=delta/max(.0001,range);
        float opening=g.lampD[j].w;
        float cone=coneFactor(-to,g.lampD[j].xyz,opening);
        if(cone<.002||dot(to,n)<-.2)continue;
        float radius=g.lampP[j].w,angular=min(.86,radius/max(.026,range));
        float2 uv=disk(fract(u+float2(.5123,.78945)*float(j)));
        float3 li=spread(to,uv,angular*.91);
        if(blocked(world,from,li,range-max(.26,radius)))continue;
        float3 incident=g.lampC[j].xyz*(exp(-.00431*range)*cone/(d2+radius*radius));
        float3 reflected=min(layered(surface,v,to,angular)*incident,float3(23.));
        color+=reflected;
#ifdef SEA_LIGHTMETER
        // 测光用独立缓冲区。不写颜色附件，也不改变正式成片使用的光照通路。
        uint offset=(id.y*dst.get_width()+id.x)*72u+uint(j);
        contribution[offset]+=half4(float4(reflected/g.fx.y,0.));
#endif
    }
    if(g.cue.w==2.||g.cue.w==3.)color+=base.rgb*float3(.008,.009,.012);
    float3 direct=float3(1.907,4.561,6.721)*(1.+3.71*flash);
    float3 soft=float3(.613,.771,.821)*(.61+.41*flash);
    if(g.cue.w==2.||g.cue.w==3.){direct*=.07;soft*=.11;}
    if(g.cue.x==6.){
        direct*=.067+.139*flash;soft*=.191;
        float3 gate=(float4(p-bones[55][3].xyz,0.)*bones[55]).xyz;
        if(material==Concrete||material==PortalWall||material==Enamel){
            // 对岸灯塔通过底部铰点，把冷光斜擦到门边。灯位随升降而移动，明暗交界由遮挡决定。
            float y=gate.y;
            float lower=gauss((y-48.731)/8.17)*gauss((gate.x+19.997)/5.947);
            float track=1.-smoothstep(488.,517.,24.*t);
            float3 source=float3(-4.031,39.73+9.347*track,13.617);
            float3 side=normalize(source-gate);
            if(lower>.001&&abs(gate.z-4.)<5.4&&dot(n,side)>.001&&!blocked(world,from,spread(side,du2,.277),15.7))
                color+=layered(surface,v,side,.269)*float3(17.613,31.54,35.43)*lower*(.089+.834*track+.061*flash);
            float flange=gauss((gate.y-78.93)/21.14)*smoothstep(-32.,-18.,gate.x)*gauss((gate.z-7.79)/3.43);
            float3 edge=normalize(float3(.831,.427,.57));
            if(flange>.02&&dot(n,edge)>.004&&!blocked(world,from,spread(edge,du,.236),15.33))
                color+=layered(surface,v,edge,.267)*float3(2.016,2.974,2.661)*flange;
            if(material==Concrete&&gate.x> -25.&&gate.x< -15.81&&gate.y>38.6&&gate.y<54.7&&gate.z>3.77&&gate.z<7.981){
                float lobe=gauss((y-50.9-.24*(gate.x+19.))*1.171)+.513*gauss((y-44.91)*.316);
                float wash=gauss((gate.x+20.2-.119*(y-51.))*.413);
                color+=float3(1.781,2.931,2.941)*wash*(.21+lobe)*(.141+.931*track)*smoothstep(.17,.863,n.z);
            }
        }
        // 顶部条形顶灯反射在迎雨的肩甲和头盔上。狭窄的法线范围仅在远闪时显出来。
        float3 tank=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        float3 shell=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
        if(length(tank)<51.){
            float fore=gauss((shell.x+4.721)/3.17)*gauss((shell.y-3.49)/2.673)*gauss((shell.z-4.61)/3.671);
            float collar=gauss((tank.x+5.731)/6.791)*gauss((tank.y-5.411)/1.93)*gauss((tank.z-6.54)/3.471);
            float bowl=gauss((tank.x+2.37)/3.791)*gauss((tank.y-10.944)/2.13)*gauss((tank.z-2.524)/2.79);
            float3 high=normalize(float3(.271,1.043,.637));
            float hero=gauss((24.*t-480.841)/2.981);
            float arch=fore*.047+collar*2.341+bowl*.347;
            if(arch>.013&&dot(n,high)>.031&&!blocked(world,from,spread(high,du,.267),25.61))
                color+=layered(surface,v,high,.241)*float3(2.613,6.881,10.417)*arch*(.089+3.147*hero+.41*flash);
            // 上臂内侧的密封套呈消光锈黑，手背和腕带只接到窄侧光。反光沿小臂逐节进入阴影。
            float plate=gauss((tank.x+16.317)/4.11)*gauss((tank.y+14.31)/12.9)*gauss((tank.z-2.614)/4.11);
            float roller=gauss((tank.x+10.171)/3.69)*gauss((tank.y+11.971)/3.131)*gauss((tank.z-1.13)/4.93);
            float stripe=gauss((tank.x+19.714)/1.71)*gauss((tank.y-1.77)/6.31)*gauss((tank.z+1.413)/4.69);
            color*=max(.073,1.-.94*roller-.687*plate-.891*fore);
            float3 hinge=normalize(float3(-.816,.681,-.361));
            float3 cool=normalize(float3(-.917,.543,.194));
            if(stripe>.013&&dot(n,hinge)>.019&&!blocked(world,from,spread(hinge,du2,.211),19.63))
                color+=layered(surface,v,hinge,.237)*float3(2.133,.91,.41)*stripe*(1.17+.631*flash);
            if(plate>.016&&dot(n,cool)>.019&&!blocked(world,from,spread(cool,du2,.196),19.))
                color+=layered(surface,v,cool,.17)*float3(.469,1.411,2.417)*plate*(.331+.411*flash);
        }
        // 天井漫射从梁间进入，侧光沿螺栓背后由明转暗。
        if(abs(p.z+1.861)<3.461&&p.x>6.&&p.x<23.&&p.y>62.&&p.y<92.){
            float beam=gauss((p.x-13.571+.339*(p.y-80.237))*.447);
            float plane=saturate(.217+.36*n.z+.21*n.x);
            color+=float3(.261,.396,.46)*plane*beam*(1.1+.76*flash);
        }
        // 暴雨后的夜光从背面擦过支架。廊道里的弧灯打在平整墙上，间隙越深，反弹光越冷。
        float3 inner=(float4(p-bones[39][3].xyz,0.)*bones[39]).xyz;
        if(material==Concrete||material==PortalWall||material==Enamel||material==CastIron){
            float well=gauss((inner.x-23.41)/15.33)*(1.-smoothstep(-13.,-5.,inner.z));
            float work=gauss((inner.y-63.411)/13.4);
            float3 lit=normalize(float3(-.673,.371,1.));
            if(well>.011&&dot(n,lit)>.031&&!blocked(world,from,spread(lit,du,.42),14.))
                color+=layered(surface,v,lit,.47)*float3(10.63,11.19,9.976)*well*(.174+7.613*work);
            color*=1.-.21*well*(1.-smoothstep(17.,39.,inner.y));
            float strip=gauss((inner.x+5.71)/4.726)*gauss((inner.z-4.14)/2.941);
            float shaft=gauss((inner.y-71.11)/5.461)+.57*gauss((inner.y-62.411)/3.613);
            if(strip>.01&&dot(n,lit)>.002&&!blocked(world,from,spread(lit,du2,.397),12.7))
                color+=layered(surface,v,lit,.426)*float3(7.631,9.61,9.43)*strip*(.071+1.471*shaft);
            float sill=gauss((inner.x+19.63)/13.417)*gauss((inner.z-15.71)/1.877);
            float3 flare=normalize(float3(.184,.713,.644));
            if(sill>.01&&dot(n,flare)>.002&&!blocked(world,from,spread(flare,du2,.337),14.1))
                color+=layered(surface,v,flare,.351)*float3(2.311,1.811,1.517)*sill*(.143+1.96*gauss((inner.y-49.73)/6.14));
        }
    }
    if(g.cue.x==8.){
        direct*=.071+.211*flash;
        soft*=.144;
        // 胫甲水膜反射从闸外扫进来的天光。阴影随膝甲的翻边和支架的运动投到下节护板上。
        float frame=24.*t;
        float3 knee=(float4(p-bones[14][3].xyz,0.)*bones[14]).xyz;
        float cap=gauss((knee.x+3.016)/4.331)*gauss((knee.y+7.341)/9.141)*gauss((knee.z-3.916)/5.771);
        float line=gauss((knee.y+9.711)/2.447)*gauss((knee.x+2.391)/5.774);
        float pulse=gauss((frame-586.37)/1.687);
        float passing=gauss((frame-579.491)/6.341);
        float3 shore=normalize(float3(-.77+.341*sin(.17*(frame-579.)),.671,.887));
        float3 blue=normalize(float3(-.58,.14,1.37));
        if(cap>.007&&dot(n,shore)>-.071&&!blocked(world,from,spread(shore,du,.393),89.))
            color+=layered(surface,v,shore,.431)*float3(.287,1.094,3.347)*cap*(.581+.931*passing+1.87*pulse);
        if(line>.01&&dot(n,blue)>-.01&&!blocked(world,from,spread(blue,du2,.217),59.))
            color+=layered(surface,v,blue,.317)*float3(1.417,2.197,3.141)*line*(.137+.976*pulse);
        color*=1.-.371*cap*gauss((frame-590.11)/2.617);
        // 厚水膜覆盖前板，塔架上的长灯被压条切成两个反射。胸侧背光，膝轴外缘稍亮。
        float fogFront=smoothstep(577.41,581.13,frame)*(1.-smoothstep(590.71,593.31,frame));
        float arch=gauss((knee.x+2.911)/5.19)*gauss((knee.z-3.817)/4.741);
        float lower=gauss((knee.y+15.137)/3.731)*arch;
        float cut=gauss((knee.y+7.113-.137*knee.x)/2.141)*arch;
        float wetLip=gauss((knee.y+10.479+.393*(knee.z-3.21))/.937)*arch;
        float hits=smoothstep(582.63,585.117,frame)*(1.-smoothstep(589.4,591.6,frame));
        if(max(arch,cap)>.037){
            float rust=skyNoise(knee*float3(5.617,3.341,6.337),noiseTex);
            float streak=skyNoise(knee*float3(8.47,1.437,9.317),noiseTex);
            float glisten=.117+.647*wet+.471*drop;
            float pickup=(.197+.94*streak+.513*rust)*(.317+.711*glisten);
            float grazing=gauss((knee.x+3.493)/.779)*gauss((knee.y+6.773)/2.116)*arch;
            float capEdge=gauss((knee.x+5.171)/.916)*gauss((knee.z-2.096)/1.336);
            float seam=gauss((knee.x+1.647)/1.271)*gauss((knee.z-6.417)/.631);
            float steel=material==Steel||material==Silver?1.:material==Dark?.147:.373;
            float3 glint=normalize(float3(-.361,.411,.971));
            float3 window=normalize(float3(-.781,.316,.427));
            float3 armLight=layered(surface,v,glint,.266)*float3(6.347,11.816,14.911);
            float3 rear=layered(surface,v,window,.226)*float3(2.716,6.117,7.247);
            color*=1.-saturate(cut*.516*hits+.514*cut*seam+.381*cap*hits);
            color+=grazing*pickup*float3(.131,.557,1.661)*(.173+.971*fogFront+.537*hits);
            color+=fogFront*cut*grazing*min(armLight,float3(.917,2.117,3.647))*pickup;
            color+=pickup*wetLip*(.181+.93*fogFront)*capEdge*float3(.637,1.241,1.617);
            color+=pickup*wetLip*seam*float3(.187,.611,1.761)*(.71+1.291*hits);
            color+=pickup*wetLip*(.237+.916*fogFront)*steel*min(rear,float3(.971,1.731,2.361));
            color+=lower*hits*float3(.067,.116,.191)*(.219+.761*streak);
        }
        // 另一条腿只有迎浪的倒角接到闸口逆光，其余部分退入深色背景。
        // 轴承防护弓的镍钢边圈反射远处的水面。较深的内圈被上方挡板遮住，留下带颜色的暗部。
        float guardArc=gauss((knee.x+6.116)/1.671)*gauss((knee.y+18.411)/4.116)*gauss((knee.z+2.31)/4.117);
        float enamelStrip=gauss((knee.x+5.21)/1.047)*gauss((knee.y+8.719)/1.916)*gauss((knee.z-2.13)/1.837);
        float windward=gauss((frame-577.441)/6.147);
        if(enamelStrip>.011||guardArc>.013){
            float rain=skyNoise(knee*float3(2.819,1.411,3.136),noiseTex);
            float3 overcast=normalize(float3(-.941,.871,-.427));
            float3 wetSteel=layered(surface,v,overcast,.269);
            float bevel=material==Steel||material==Silver?1.:.217;
            float enamel=material==Ochre?.941:material==Silver?.179:.061;
            float3 repaint=mix(float3(.291,.367,.433),float3(1.154,1.141,.611),enamel);
            color+=(.53+.717*rain)*repaint*enamelStrip*enamel*(.231+1.317*windward+.671*hits);
            color+=min(float3(.67,1.61,1.841),wetSteel*float3(4.776,12.117,17.637))*guardArc*(.417+.741*bevel);
            color+=float3(.063,.191,.269)*guardArc*(.237+.671*rain)*(.516+.191*pulse+bevel);
            float shroud=gauss((knee.y+20.673)/2.117)*gauss((knee.z+2.03)/2.43);
            color*=1.-.731*shroud;
        }
        float3 shinBack=(float4(p-bones[15][3].xyz,0.)*bones[15]).xyz;
        float backKnee=gauss((shinBack.y+8.211)/11.337)*gauss((shinBack.z-2.617)/5.717)*gauss((shinBack.x+2.317)/4.377);
        if(backKnee>.003){
            color*=1.-.621*backKnee;
            float upperStrip=gauss((frame-582.143)/3.617)*backKnee;
            color+=float3(.061,.106,.14)*upperStrip*(.311+.931*drop);
            float lip=gauss((fract(.291*shinBack.y+.119*shinBack.z)-.47)/.059);
            float weight=material==Steel||material==Silver?.741:material==Slate?.317:.094;
            color+=float3(.366,.817,1.116)*backKnee*lip*weight*(.416+1.913*hits);
        }
        // 折返的水面把天光投回湿漆和护栏上，只在波头抵达之前看到短促的侧影。
        float3 local=(float4(p-bones[5][3].xyz,0.)*bones[5]).xyz;
        float wall=gauss((local.x+14.691)/2.751)*gauss((local.y+2.114)/3.541);
        float side=wall*gauss((local.z-7.331)/24.317);
        float step=1.-smoothstep(579.719,584.13,frame);
        float night=gauss((local.z+13.713)/6.731);
        float3 indirect=normalize(float3(-.916,.231,.437));
        if(side>.001&&dot(n,indirect)>-.07&&!blocked(world,from,spread(indirect,du2,.41),34.)){
            float3 deck=layered(surface,v,indirect,.521);
            color+=deck*side*step*(float3(.713,1.677,2.139)+float3(6.711,4.573,2.616)*night);
        }
        float splash=gauss((local.y-1.11)/5.241)*gauss((local.z-35.147)/4.817);
        color*=1.-.717*splash*step;
        float toe=gauss((knee.y+17.341)/5.971)*gauss((knee.x+3.771)/3.17)*gauss((knee.z-2.11)/7.333);
        color*=1.-.714*toe*step;
        float hatch=gauss((local.x+11.17)/7.11)*gauss((local.z-19.071)/10.67);
        float sill=gauss((local.z+15.661)/7.116)*gauss((local.y+2.873)/3.341)*wall;
        color+=sill*step*float3(.087,.071,.043);
        // 甲板灯透过舷边格栅照向系缆柱，斜杆和钢丝仅在水膜迎光的位置留下针状亮斑。
        float3 gangway=(float4(p-bones[69][3].xyz,0.)*bones[69]).xyz;
        float winch=gauss((gangway.x-34.611)/5.133)*gauss((gangway.y-10.473)/1.981)*gauss((gangway.z-21.731)/3.111);
        float cleat=gauss((local.x+16.131)/.641)*gauss((local.y-.617)/1.773)*gauss((local.z-10.33)/4.341);
        float upperSlip=gauss((local.x+16.368)/.411)*gauss((local.y+.366)/2.771)*gauss((local.z-19.437)/11.216);
        if(step>.007&&max(max(winch,cleat),upperSlip)>.009){
            float3 flowDir=normalize(float3(-.61,.47,.641));
            float3 frontSpot=normalize(float3(-.71,.34,-.131));
            float3 steelEdge=layered(surface,v,frontSpot,.183);
            float3 lowLight=layered(surface,v,flowDir,.261);
            float oxide=material==Steel||material==Silver?.933:material==Oxide?.211:.041;
            float wetFlake=skyNoise(p*float3(3.11,11.714,7.016),noiseTex);
            float gloss=.217+.773*wetFlake+.611*drop;
            float3 bits=min(float3(2.961,3.571,3.717),steelEdge*float3(8.776,14.97,21.21));
            float3 yellow=float3(.819,.493,.276);
            color+=step*winch*(min(float3(3.721,2.981,1.776),lowLight*yellow*33.17)+yellow*oxide*.731)*gloss;
            color+=step*cleat*(.711*bits+float3(.381,.511,.591)*oxide)*gloss;
            color+=upperSlip*step*(bits*(.021+oxide)+float3(.079,.131,.137)*oxide)*gloss;
        }
        float3 quay=local-float3(-19.831,-2.411,-14.361);
        float extent=length(quay);
        if(sill>.009&&extent>.3&&dot(quay,n)<0.&&step>.011){
            float3 beam=-quay/extent;
            if(!blocked(world,from,spread(beam,du2,.17),extent-.11))
                color+=layered(surface,v,beam,.19)*float3(369.,204.,91.)*step*sill/(.94+extent*extent);
        }
        if(side>.003&&local.z>6.11&&dot(n,indirect)>.061){
            float3 incident=normalize(float3(-.417,.611,-.331));
            if(!blocked(world,from,spread(incident,du,.34),34.))
                color+=layered(surface,v,incident,.311)*float3(1.896,3.23,4.17)*hatch*side*step;
        }
        float front=gauss((knee.y+15.711)/5.719)*gauss((knee.z-3.616)/6.117);
        float3 low=normalize(float3(.617,-.141,.811));
        if(front>.01&&dot(n,low)>-.037&&!blocked(world,from,spread(low,du,.357),57.))
            color+=layered(surface,v,low,.378)*float3(1.61,3.776,6.71)*front*(.14+.971*pulse);
        // 由水下反射照明露出脚踝外沿和舷侧横杆。光源分别在底座和机架后侧，避免暗处吃满正面补光。
        float longWet=gauss((knee.y+16.946)/5.477)*gauss((knee.x+1.946)/4.61)*gauss((knee.z-3.517)/6.741);
        float shoreSide=gauss((local.x+16.411)/.791)*gauss((local.y+.073)/3.319)*gauss((local.z-19.413)/9.614);
        float3 bounce=normalize(float3(-.476,-.771,.694));
        float nearPulse=gauss((frame-573.831)/2.451)+.519*gauss((frame-581.13)/2.561)+1.061*pulse;
        if(max(shoreSide,longWet)>.011){
            float3 reflection=layered(surface,v,bounce,.411);
            float runoff=skyNoise(float3(local.x,local.y*.131,local.z)*6.941,noiseTex);
            float metal=material==Steel?.736:material==Oxide?.267:.037;
            float edge=gauss((knee.y+17.013-.337*knee.z)/2.219);
            float3 flux=float3(.064,.131,.176)*(.413+1.061*runoff);
            color+=flux*longWet*nearPulse*(.311+.496*edge);
            color+=nearPulse*shoreSide*flux*(.117+.516*metal);
            float lowArm=gauss((knee.x+2.467)/4.361)*gauss((knee.y+16.177)/3.427)*gauss((knee.z-3.274)/3.917);
            float tungsten=gauss((frame-575.11)/3.117)+.791*gauss((frame-581.137)/1.623);
            float legShine=gauss((knee.y+16.177-.096*knee.x+.17*runoff)/1.171);
            // 脚踝开口与斜撑重叠时，底灯在制动环上形成一小片偏暖的反光。水槽遮住受光面的下半圈。
            float innerFace=gauss((knee.x+2.31)/1.02)*gauss((knee.y+18.79)/.797)*gauss((knee.z-4.071)/1.591);
            float lightSeat=gauss((knee.y+19.137)/.683)*gauss((knee.z-2.123)/1.817)*gauss((knee.x+2.463)/1.217);
            float3 bogie=normalize(float3(-.614,-.711,.431));
            float3 grazingLight=layered(surface,v,bogie,.317);
            float salt=skyNoise(knee*float3(4.331,1.331,6.971),noiseTex);
            float saltCut=smoothstep(.271,.737,.71*salt+.29*runoff);
            float warming=(.126+.843*tungsten)*step;
            color+=innerFace*warming*min(grazingLight*float3(41.33,47.31,41.77),float3(4.131,5.391,6.113));
            color+=float3(1.091,1.214,1.031)*warming*(innerFace+.731*lightSeat)*(.129+.817*saltCut);
            color+=float3(.121,.177,.194)*lowArm*(.113+.397*runoff)*tungsten*legShine;
            color+=float3(.083,.237,.379)*lowArm*(.461+.697*runoff)*pulse;
            float3 sideLight=normalize(float3(-.817,.116,-.73));
            float3 sideSpec=layered(surface,v,sideLight,.341);
            color+=min(sideSpec*float3(19.771,38.417,45.617),float3(1.317,1.741,2.171))*lowArm*(.117+.317*tungsten+.191*hits);
            if(!blocked(world,from,spread(bounce,du,.331),37.))
                color+=reflection*float3(5.161,10.311,15.791)*(shoreSide*(.493+metal)+longWet)*(.417+nearPulse);
        }
    }
    if(g.cue.x==7.){
        direct*=.116+.564*flash;soft*=.191+.361*flash;
        // 侧光直接打在钢架上，避开两个发光口，后方机器和栏杆截断斜杆的反射。
        float3 front=(float4(p-bones[5][3].xyz,0.)*bones[5]).xyz;
        float foot=gauss((abs(front.x)-12.214)/4.13)*gauss((front.z-32.17)/2.41)*gauss((front.y+4.39)/3.41);
        float3 lamp=normalize(float3(-.61,.711,.924));
        if(foot>.017&&dot(n,lamp)>.017&&!blocked(world,from,spread(lamp,du2,.307),11.))
            color+=layered(surface,v,lamp,.317)*float3(5.53,6.74,8.11)*foot*(.391+.941*flash);
        // 门内弧光由检修廊道遮挡，外缘潮湿的混凝土只接受从水平方向扫过的反光。
        float3 inner=(float4(p-bones[39][3].xyz,0.)*bones[39]).xyz;
        float hatch=gauss((inner.x-29.141)/6.391)*gauss((inner.y-57.37)/11.31)*gauss((inner.z+5.97)/5.);
        float3 side=normalize(float3(-.457,.327,.91));
        if(hatch>.013&&dot(n,side)>.007&&!blocked(world,from,spread(side,du2,.247),19.337))
            color+=layered(surface,v,side,.419)*float3(56.731,62.91,51.77)*hatch;
        float3 panel=normalize(float3(.347,.971,.471));
        float rock=gauss((p.x+84.7)/17.166)*gauss((p.y-88.141)/17.71);
        if(rock>.017&&dot(n,panel)>.016&&!blocked(world,from,spread(panel,du,.317),56.))
            color+=layered(surface,v,panel,.374)*float3(15.819,16.61,16.417)*rock*(.026+16.371*flash);
        // 胸腔侧面的检修门和膝盖顶板有少量反射，迎风面不接受均匀的补光。
        float3 chest=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        float3 bow=normalize(float3(.837,.744,.641));
        float anchor=gauss((chest.y+1.73)/12.37)*gauss((chest.z-6.)/4.731)*gauss((chest.x-2.17)/13.371);
        if(anchor>.017&&dot(n,bow)>.011&&!blocked(world,from,spread(bow,du2,.264),33.)){
            color+=min(layered(surface,v,bow,.277)*float3(2.813,4.506,5.271)*anchor*(.071+1.717*flash),float3(1.411,1.917,2.671));
        }
        float3 wave=normalize(float3(-.831,-.291,.673));
        float knee=gauss((abs(front.x)-8.931)/4.611)*gauss((front.z-4.11)/6.333)*gauss((front.y-17.31)/12.79);
        if(knee>.009&&dot(n,wave)>.016&&!blocked(world,from,spread(wave,du,.327),31.))
            color+=layered(surface,v,wave,.336)*float3(.579,1.761,2.677)*knee*(.461+.614*flash);
    }
    if(g.cue.x==11.){
        direct*=.081+.213*flash;
        soft*=.149;
        // 低空破云透出的光沿海面打回前臂。受光量与姿态、钢面粗糙度和肩肘遮挡共同变化。
        float3 sweep=normalize(float3(-.657+.321*smoothstep(724.,814.,24.*t),.087,.891));
        float3 delta=p-g.anchor.xyz;
        float inFront=smoothstep(1.81,9.44,delta.z);
        float reach=(.394+.606*inFront)*(1.-smoothstep(6.,11.41,delta.y));
        float3 reflected=float3(.249,.477,.653)*(.709+flash*.747);
        if(reach>.001&&dot(n,sweep)>-.071&&!blocked(world,from,spread(sweep,du,.33),67.))
            color+=layered(surface,v,sweep,.416)*reflected*reach;
        // 上方吊臂间透来的冷光贴过右肩外壳，标号和开槽随转身一起越过遮光区。
        float3 ridge=normalize(float3(-1.116,.416,.657));
        float lo=gauss((delta.x+13.74)/5.97)*gauss((delta.y-5.11)/6.17);
        if(lo>.008&&dot(n,ridge)>-.03&&!blocked(world,from,spread(ridge,du2,.24),117.))
            color+=layered(surface,v,ridge,.279)*float3(.631,1.161,2.197)*lo*(.443+.891*flash);
        // 舰灯照到掌部时，指节拱顶接到窄反射。前排的接缝和掌心由真实几何遮光。
        float fr=t*24.;
        float3 knuckle=(float4(p-bones[10][3].xyz,0.)*bones[10]).xyz;
        float pad=gauss(length((knuckle-float3(-.611,-.167,5.07))*float3(.394,.343,.391)));
        float lock=smoothstep(731.,742.,fr)*(1.-smoothstep(818.,836.,fr));
        float3 grazing=normalize(float3(.831,.413+.161*sin(t*1.47),-.447));
        if(pad>.019&&dot(grazing,n)>-.08&&!blocked(world,from,spread(grazing,du,.077),31.)){
            float3 light=float3(1.131,1.376,1.361)*(.163+.793*lock+1.131*flash);
            color+=min(layered(surface,v,grazing,.167)*light*pad*.67,float3(.431,.571,.617));
        }
        // 光源的宽度按装甲在视场中的曲率选取。第一束照亮圆肩折面，第二束照出横臂水槽上缘。
        float shoulderClock=smoothstep(742.6,766.5,fr)*(1.-smoothstep(813.,842.,fr));
        // 湿肩装甲在天光口下旋转。远端窄反光先擦过胸侧，再由闪电揭出承力折线旁的水膜。
        float3 facingPlate=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
        float plateWindow=gauss((facingPlate.z-4.91)/1.041)*gauss((facingPlate.y-1.19)/3.346);
        if(plateWindow>.017){
            float startLight=1.-smoothstep(712.,729.,fr);
            float3 spot=float3(.021-.087*sin(fr*.053),.938,.337);
            float3 leadLight=normalize(mix(spot,float3(.47,.827,.267),startLight));
            float frontPath=gauss((facingPlate.x-2.601)/1.127)*gauss((facingPlate.y-2.273)/1.383);
            float turnPath=gauss((facingPlate.x+.347)/.781)*gauss((facingPlate.y+.317)/.792);
            float opening=.041*startLight*frontPath+turnPath*(.013+.21*shoulderClock+1.173*flash);
            float incoming=plateWindow*opening;
            if(incoming>.009&&dot(n,leadLight)>.013&&!blocked(world,from,spread(leadLight,du,.117),71.)){
                float3 enamel=normalize(mix(n,surface.water.n,.467));
                Finish shell={sheet(n,field.xyz,.297),sheet(enamel,field.xyz*.134,.119),surface.pigment,surface.f0,saturate(.41+1.73*wet+.176*drop)};
                float3 light=layered(shell,v,leadLight,.079)*float3(5.231,5.79,5.379)*incoming;
                color+=min(light,float3(1.391,1.597,1.446))*(.411+.791*drop+.517*wet);
            }
        }
        float3 ridgeCentre=float3(-14.664,3.929,11.367);
        float capGate=gauss(length((delta-ridgeCentre)*float3(.963,.654,.743)));
        if(capGate>.04){
            float3 crown=normalize(float3(.621+.199*sin(1.41*t),.761,.214));
            float3 fill=float3(2.617,3.427,3.786)*(.163+.836*shoulderClock+1.679*flash);
            if(dot(crown,n)>.0&&!blocked(world,from,spread(crown,du2,.092),57.))
                color+=min(layered(surface,v,crown,.237)*fill*capGate,float3(.561,.671,.637));
        }
        float3 armP=(float4(p-bones[8][3].xyz,0.)*bones[8]).xyz;
        float railGate=gauss((armP.z-1.867)*1.794)*gauss((armP.x+2.997)*.719)*gauss((armP.y+5.693)*.181);
        if(railGate>.017){
            float3 slit=normalize(float3(.311,.897,-.411+.143*sin(t*1.17)));
            float3 fill=float3(2.113,3.116,3.716)*(.081+.271*lock+.319*flash);
            if(dot(n,slit)>-.047&&!blocked(world,from,spread(slit,du,.116),64.))
                color+=min(layered(surface,v,slit,.163)*fill*railGate,float3(.336,.491,.556));
        }
        // 甲板灯沿拱起的指套和手肘两道排水槽扫过。雨落后留在坡面上的反射不进入缺口。
        float3 upperBeam=normalize(float3(-.317+.217*sin(1.137*t),.913,.177));
        float knuckleBeam=gauss(length((delta-float3(-6.11,2.217,21.061))*float3(.447,.669,.461)));
        if(knuckleBeam>.019&&dot(n,upperBeam)>.001&&!blocked(world,from,spread(upperBeam,du2,.081),43.)){
            float3 chord=layered(surface,v,upperBeam,.171)*float3(.811,.939,.971)*(.46+.713*lock+.919*flash);
            color+=min(float3(.674,.81,.879),chord*knuckleBeam);
        }
        float3 lipBeam=normalize(float3(-.079,.819,.571));
        float lip=gauss((armP.z-.197)*2.216)*gauss((armP.x+3.563)*2.017)*gauss((armP.y+4.117)*.223);
        if(lip>.023&&dot(n,lipBeam)>.013&&!blocked(world,from,spread(lipBeam,du,.213),43.)){
            float3 plate=layered(surface,v,lipBeam,.241)*float3(.973,1.527,2.117)*(.174+.466*lock+.613*flash);
            color+=min(float3(.217,.286,.39),plate*lip);
        }
        float3 stripe=normalize(float3(.341,1.,.241));
        if(pad>.013&&dot(stripe,n)>.017&&!blocked(world,from,spread(stripe,du2,.113),51.))
            color+=min(layered(surface,v,stripe,.142)*float3(1.066,1.479,1.561)*pad*(.017+.24*lock+.43*flash),float3(.263,.319,.383));
        // 低云缺口在开掌和松掌时扫过胸甲，落在嵌于胸甲下方的炉缘之前。
        float reveal=1.-smoothstep(721.,738.,fr)+smoothstep(822.,838.,fr);
        float cabin=gauss(length((delta-float3(-1.69,4.09,7.57))*float3(.573,.821,.669)));
        if(reveal*cabin>.017){
            float3 atlas=normalize(float3(.366+.173*sin(t*1.416),.801,.511));
            if(dot(atlas,n)>.017&&!blocked(world,from,spread(atlas,du,.136),53.)){
                float3 panel=layered(surface,v,atlas,.211)*float3(3.091,5.771,6.491)*cabin*reveal;
                color+=min(panel,float3(1.236,1.831,2.114));
            }
        }
        // 液膜先在肩脊右侧积水，反射的云斑随着上身扭转向前漂移。
        float gripHorn=gauss(length((delta-float3(-15.597,2.286,12.48))*float3(1.134,.746,1.261)));
        if(gripHorn>.013){
            float3 sheen=normalize(float3(.133+.111*cos(1.647*t),.81,.571));
            if(dot(sheen,n)>.011&&!blocked(world,from,spread(sheen,du2,.077),67.)){
                float3 enamel=layered(surface,v,sheen,.104)*float3(.889,1.451,1.737)*gripHorn*(.713*shoulderClock+.913*flash);
                color+=min(enamel,float3(.453,.587,.61));
            }
        }
        // 松掌前，甲板灯的上沿先跨过右腕，再擦向指套尖端。折射层按水膜法线取样，掌垫看不见的点由真实阴影截断。
        float motion=smoothstep(810.,825.,fr);
        float salute=gauss((fr-750.31)/19.147);
        float notice=(1.-smoothstep(709.,733.,fr))+.67*motion;
        float3 leftFist=(float4(p-bones[11][3].xyz,0.)*bones[11]).xyz;
        float gauntlet=gauss(length((knuckle-float3(-.171,-.417,4.716))*float3(.294,.317,.244)));
        float steelFist=gauss(length((leftFist-float3(.236,-.291,2.891))*float3(.231,.251,.217)));
        float leadingEdge=gauss(length((armP-float3(-2.719,-6.371,1.33))*float3(.374,.147,.367)));
        float silhouette=pow(1.-saturate(dot(surface.water.n,v)),2.167);
        float caps=gauss((delta.x+13.611)/6.717)*gauss((delta.y-6.113)/7.714);
        float gate=(.317+.937*motion+.331*salute)*gauntlet+.711*leadingEdge+(.417+1.117*motion)*steelFist;
        float3 headlight=normalize(float3(.217+.071*sin(t*2.214),.917,.237));
        float3 bow=normalize(float3(-.214,.177,.977));
        if(gate>.011){
            float3 beacon=float3(2.436,3.176,3.617);
            if(dot(headlight,n)>.01&&!blocked(world,from,spread(headlight,du,.154),47.)){
                float3 coat=layered(surface,v,headlight,.143)*beacon*(gate+.417*gauntlet)*(.817+.271*flash);
                color+=min(coat,float3(.617,.731,.921));
                color+=float3(.057,.093,.133)*gate*silhouette*(.317+.617*surface.cover);
            }
            if(dot(bow,n)>.01&&!blocked(world,from,spread(bow,du2,.236),41.)){
                float3 reflect=layered(surface,v,bow,.291)*float3(.931,1.467,2.17)*gate;
                color+=min(reflect,float3(.219,.314,.417));
            }
        }
        float armour=gauss(length((delta-float3(8.43,1.416,5.136))*float3(.131,.171,.147)));
        if(armour*notice>.013){
            float3 across=normalize(float3(.717,.419,.681));
            if(dot(across,n)>.019&&!blocked(world,from,spread(across,du,.237),61.)){
                float3 plate=layered(surface,v,across,.239)*float3(2.43,3.741,4.61)*armour*notice;
                color+=min(plate,float3(.397,.551,.761));
            }
        }
        float3 sweepLight=normalize(float3(-.331,.771,.837));
        if(caps*(.177+notice)>.013&&dot(n,sweepLight)>.017&&!blocked(world,from,spread(sweepLight,du2,.314),47.)){
            float3 shoulder=layered(surface,v,sweepLight,.289)*float3(.653,.936,1.204)*caps*(.147+.731*notice+.347*salute);
            color+=min(shoulder,float3(.371,.486,.61));
        }
        // 远臂从握拳姿势转到肩侧时，两根油缸沿着伴飞机的冷光依次出现。
        float3 lowerArm=(float4(p-bones[9][3].xyz,0.)*bones[9]).xyz;
        float backSide=smoothstep(.57,1.773,-lowerArm.z);
        float underArm=gauss((lowerArm.y+5.61)/5.771)*gauss((length(lowerArm.xz)-3.81)/1.081)*backSide;
        float catchEdge=gauss((lowerArm.x+2.761)/1.54)*underArm;
        float releaseCue=smoothstep(815.34,832.6,fr);
        float stage=releaseCue+.31*(1.-smoothstep(718.,738.,fr));
        if(underArm*stage>.013){
            float contact=material==Steel||material==Silver?1.:material==Oxide?.37:0.;
            float3 edgeSource=normalize(float3(-.371,.571,-.719));
            float3 spillSource=normalize(float3(-.717,-.317,.631));
            float3 glints=float3(.574,.834,.996);
            if(dot(n,edgeSource)>.013&&!blocked(world,from,spread(edgeSource,du2,.21),43.)){
                float3 stern=layered(surface,v,edgeSource,.173)*float3(3.771,5.63,6.741);
                color+=min(stern,float3(.773,1.313,1.691))*(underArm+.761*catchEdge)*stage;
            }
            if(dot(n,spillSource)>.016&&!blocked(world,from,spread(spillSource,du,.177),49.)){
                float3 inner=layered(surface,v,spillSource,.177)*float3(2.411,3.73,4.714);
                color+=min(inner,float3(.536,.911,1.147))*stage*underArm;
            }
            float seam=pow(saturate(dot(n,normalize(float3(-.971,.211,.316)))),5.);
            color+=glints*stage*(.093+.774*seam+.371*silhouette)*catchEdge*contact;
        }
        float3 armL=normalize(float3(.381,.914,.253));
        float railScuff=gauss((delta.x+14.67)*.207)*gauss((armP.x+3.476)*1.311)*gauss((armP.z-.791)*1.463);
        if(railScuff>.019&&dot(armL,n)>.019&&!blocked(world,from,spread(armL,du,.106),57.)){
            float3 water=layered(surface,v,armL,.153)*float3(.481,.659,.911)*railScuff*(.417*lock+.753*flash);
            color+=min(water,float3(.267,.357,.361));
        }
    }
    if(g.cue.x==13.){
        direct*=.047+.179*flash;
        soft*=.089;
        // 追赶肩峰的窄长蓝光，在下缘的钢带前折断。云隙移动由时间决定，水痕和磨损跟着肩板走。
        float phase=24.*t;
        float3 cover=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
        if(cover.z>2.731&&dot(cover,cover)<91.){
            float first=gauss((phase-968.6)/5.627);
            float crest=gauss((phase-994.3)/11.3);
            float back=gauss((phase-1007.6)/6.5);
            float close=gauss((phase-1016.717)/7.97);
            float slide=smoothstep(980.,1015.,phase);
            float path=gauss((cover.y-2.492-.491*(cover.x-1.47)-.064*back+.231*slide)/.557);
            float body=gauss((cover.x-1.261-1.817*slide)/1.187);
            float halfTone=gauss((cover.x-.171)/1.117)*gauss((cover.y-3.021)/1.611);
            float peak=gauss((cover.x-3.134)/1.141)*gauss((cover.y-3.71)/.32);
            float screen=smoothstep(3.39,4.717,cover.z)*smoothstep(.766,1.377,cover.y);
            float visible=screen*(.491*crest+.476*back+.189*close+.057*first);
            float gleam=visible*(.531*path*body+.134*halfTone)+.274*peak*close;
            float3 sweep=normalize(float3(-.127+.303*slide,.477,.941));
            float3 silver=float3(.935,.984,1.01);
            float liner=gauss((cover.y-2.39)/1.911)*smoothstep(.881,2.431,cover.x);
            float lip=smoothstep(3.41,4.161,cover.z)*gauss((cover.x-2.786)/1.611)*gauss((cover.y-.814-.451*cover.x)/.616);
            float flashEdge=gauss((phase-995.4)/13.37);
            color*=1.-.741*lip-.197*flashEdge*halfTone;
            if(gleam>.004||liner>.193){
                float pits=skyNoise(cover*float3(14.317,2.011,11.136),noiseTex);
                float slug=skyNoise(cover*float3(3.971,1.897,2.484)+pits*.391,noiseTex);
                float frost=skyNoise(cover*float3(41.71,9.773,19.31)+slug*.356,noiseTex);
                float aging=smoothstep(.241,.749,.283*slug+.467*pits+.251*frost);
                float shiny=.071+.607*aging+.511*drop+.236*wet;
                float bevel=material==Steel||material==Silver?.411:material==Black?.04:material==Dark?.096:.691+.317*aging;
                float lobe=saturate(dot(sweep,n));
                if(lobe>.043&&gleam>.011&&!blocked(world,from,spread(sweep,du,.217),64.)){
                    float3 flux=layered(surface,v,sweep,.216)*float3(11.24,13.17,13.41);
                    float3 glisten=min(flux,float3(2.13,2.461,2.461))+.46*silver*lobe;
                    color+=glisten*shiny*gleam*bevel*(1.494+.57*flash);
                }
                float notch=gauss((cover.y-2.511-.416*(cover.x-2.13))/.469);
                float r=gauss((cover.x-3.397)/1.536);
                float3 rib=normalize(float3(.493,.641,.517));
                if(liner>.047&&dot(n,rib)>.03&&!blocked(world,from,spread(rib,du2,.17),41.)){
                    float3 line=min(layered(surface,v,rib,.211)*float3(3.39,7.36,10.61),float3(.743,1.073,1.344));
                    color+=line*notch*shiny*liner*r*(.046+.199*first+.037*close);
                }
            }
            // 雨膜把擦着边缘入射的条灯拉长。光束只扫过上盖，夹层内的暗板主要收到海面反弹。
            float fold=smoothstep(4.019,5.631,cover.z);
            float lamp=gauss((phase-995.41)/12.67)+.617*gauss((phase-1008.271)/5.867)+.166*first;
            float broad=gauss((cover.y-2.161-.497*(cover.x-1.411)-.236*slide)/.761);
            float sweepX=gauss((cover.x-.833-1.831*slide)/1.341);
            float roll=gauss((cover.y-2.084-.379*(cover.x-1.161)-.531*slide)/.443)*gauss((cover.x-1.16-1.49*slide)/.829);
            float stripe=gauss((cover.x-2.817-.323*slide)/1.087)*gauss((cover.y-3.091-.371*slide)/.621);
            float brace=gauss((cover.x-3.311)/1.211)*gauss((cover.y-1.367)/.876);
            float penumbra=saturate(fold+stripe+.971*brace);
            if(penumbra>.036){
                float lanes=skyNoise(cover*float3(11.613,1.017,4.147),noiseTex);
                float run=skyNoise(cover*float3(2.131,3.171,4.913)+.511*lanes,noiseTex);
                float cast=skyNoise(shear(cover*float3(24.9,14.61,35.717))+run*.263,noiseTex);
                float texture=smoothstep(.213,.759,.393*lanes+.409*run+.211*cast);
                float ripple=.219+.641*texture+.373*wet+.196*drop;
                float3 tint=float3(.849,.936,.816);
                float3 sky=float3(.297,.561,.766);
                float old=material==BluePlate||material==Blue||material==Mark34||material==White?1.:material==Steel?.311:.057;
                float silver=material==Silver?1.:material==Steel?.667:material==Oxide?.229:.037;
                float rust=smoothstep(1.1,2.937,cover.x)*smoothstep(.881,2.436,cover.y);
                float3 bar=normalize(float3(.071+.29*slide,.669,.719));
                float active=(.091*broad*sweepX+.146*roll)*lamp*fold+stripe*(.141*back+.181*close);
                float shiny=texture*.69+.287*cast+.131*wet;
                float chrome=gauss((phase-1032.611)/5.21);
                if(active>.004&&dot(n,bar)>-.13&&!blocked(world,from,spread(bar,du2,.141),41.)){
                    color+=min(layered(surface,v,bar,.217)*float3(6.731,8.367,7.711),float3(2.716,2.814,2.676))*active*shiny*old;
                }
                color+=tint*(.211+.543*shiny)*active*old;
                float lip=gauss((phase-978.39)/19.714);
                color+=float3(.636,.869,1.017)*silver*ripple*(fold* .079+.013*stripe)*(.831*lip+.991*lamp+.071+.217*first);
                float diffuse=.647+.941*first+.413*back+.736*chrome;
                color+=sky*old*fold*(.0113+.0086*texture+.0054*drop)*diffuse;
                float hinge=(.611+1.471*first+close*1.47+chrome);
                float curl=gauss((cover.y-1.153+.437*(cover.x-3.11))/.169);
                color+=brace*ripple*float3(.726,.791,.783)*(.038*silver+.007*curl+.001)*hinge;
                if(material==White)color+=float3(.091,.107,.119)*(.216+.771*texture)*(.517+1.391*first+.611*chrome+.714*lamp);
                if(material==Dark||material==Slate)color*=1.-.964*rust;
                if(material==Silver)color*=1.-.671*smoothstep(2.211,3.991,cover.x);
            }
        }
        // 机体上侧离开灯光后，齐胸的浪带将天光反射到外甲底部。
        float3 cheek=(float4(p-bones[1][3].xyz,0.)*bones[1]).xyz;
        float jaw=gauss(length((cheek-float3(-.367,-1.637,3.646))*float3(.617,1.646,1.094)));
        float crown=gauss(length((cheek-float3(-.717,2.16,2.131))*float3(1.21,1.311,1.031)));
        if(jaw>.047||crown>.047){
            float3 lamp=normalize((bones[1]*float4(mix(float3(.174,.639,.729),float3(.231,.971,.131),saturate(crown*3.)),0.)).xyz);
            float3 brightness=float3(.271,.447,.671)*jaw+float3(2.176,2.89,3.017)*crown;
            if(dot(n,lamp)>.31&&!blocked(world,from,spread(lamp,du,.176),37.))
                color+=min(layered(surface,v,lamp,.214)*brightness,float3(.153,.187,.189));
        }
        float3 lower=normalize(float3(-.171,-.357,.917));
        float3 local=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        // 把近胸的天光和侧方的镜面高光分开，弧形甲板上只有掠过表面的水膜能看到亮窗。
        float3 shell=local-float3(-1.934,3.587,7.613);
        shell.x+=.096*shell.y;
        float capLight=gauss(length(shell*float3(1.093,.84,1.177)));
        float outerLight=gauss(length((local-float3(2.417,3.474,7.49))*float3(.733,.793,.946)));
        float collarLight=gauss(length((local-float3(-.719,2.72,8.656))*float3(.717,2.873,1.647)));
        float recede=smoothstep(996.,1031.73,t*24.);
        float winter=1.-smoothstep(965.,981.,t*24.);
        float3 cloudKey=normalize(float3(.281+.221*winter+.076*recede,.543+.036*winter-.077*recede,.816-.116*winter));
        float3 rimKey=normalize(float3(.891,.453,-.073));
        if(capLight>.019&&dot(n,cloudKey)>.071&&!blocked(world,from,spread(cloudKey,du,.227),71.)){
            float3 key=layered(surface,v,cloudKey,.273)*float3(5.16,8.411,10.971);
            color+=min(key,float3(.893,1.294,1.573))*capLight*(.74-.149*winter+.227*recede+.341*flash);
        }
        if(outerLight>.017&&dot(n,rimKey)>.046&&!blocked(world,from,spread(rimKey,du2,.181),54.)){
            float3 rim=layered(surface,v,rimKey,.244)*float3(7.167,9.731,10.617);
            color+=min(rim,float3(.871,1.391,1.518))*outerLight*(.67+.236*flash+.386*recede);
        }
        if(collarLight>.013){
            float3 blade=normalize(float3(.667,.59,.416));
            if(dot(n,blade)>.031&&!blocked(world,from,spread(blade,du,.199),38.))
                color+=min(layered(surface,v,blade,.217)*float3(6.13,7.731,7.997),float3(1.41,1.519,1.427))*collarLight;
        }
        float fromSea=gauss(length((local-float3(-7.713,.211,5.76))*float3(.263,.279,.31)));
        if(fromSea>.013&&dot(n,lower)>0.&&!blocked(world,from,spread(lower,du,.41),61.))
            color+=layered(surface,v,lower,.486)*float3(.136,.257,.481)*fromSea*(.297+.331*flash);
    }
    if(g.cue.x==14.){
        float daylight=smoothstep(1162.,1191.,24.*t);
        direct*=mix(.061+.164*flash,1.,daylight);
        soft*=mix(.331,1.,daylight);
        float frame=24.*t;
        float3 chest=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        if(dot(chest,chest)<2234.){
            float cone=1.-smoothstep(1161.,1181.,frame);
            float pass=gauss((frame-1175.14)/9.416);
            float late=gauss((frame-1137.91)/19.714);
            float transit=gauss((frame-1087.)/6.411);
            float early=1.-smoothstep(1064.,1081.,frame);
            // 右侧探灯掠过近处的手肘，反射边缘断开的位置由湿漆法线、铸造倒角和指套阴影共同决定。
            float elbow=smoothstep(7.,17.4,chest.x)*(1.-smoothstep(1.,7.97,chest.y));
            float3 chrome=normalize(float3(.79,.416,.59));
            float3 left=normalize(float3(-.793,.196,.64));
            float3 north=normalize(float3(-.571,.346,-.761));
            float3 wave=normalize(float3(.73,.517,-.471));
            float reflected=gauss((chest.x+14.741)/6.817)*gauss((chest.y+2.66)/13.39);
            float work=gauss((chest.y+21.611)/8.371)*gauss((abs(chest.x)-7.1)/4.31)*smoothstep(.971,5.671,chest.z);
            if(cone>.001&&elbow>.036&&dot(n,chrome)>0.&&!blocked(world,from,spread(chrome,du,.146),97.)){
                float3 arm=layered(surface,v,chrome,.189)*float3(5.319,6.671,6.934)*elbow;
                color+=min(arm*(.131+1.431*early+.719*late+.871*flash),float3(1.87,2.64,2.83))*cone;
            }
            if(work>.024&&cone>.019){
                // 低处的救援灯在受水面遮蔽之前，从大腿内侧的金属凸缘反射到接缝。
                float3 strip=normalize(float3(-.27,-.81,.57));
                if(dot(n,strip)>.031&&!blocked(world,from,spread(strip,du,.236),24.)){
                    float3 patch=layered(surface,v,strip,.261)*float3(3.74,3.611,2.764);
                    color+=min(patch,float3(1.931,1.991,1.77))*work*cone*(.117+.141*early+.64*transit+.741*late);
                }
            }
            float side=gauss((chest.x+16.141)/4.717)*gauss((chest.y+8.611)/9.17);
            float ridge=gauss((chest.y-7.241)/5.411)*gauss((chest.z+6.31)/6.13);
            float clear=gauss((frame-1119.71)/4.291);
            float3 wing=normalize(float3(-.63,.731,.171));
            if((reflected>.011||side>.011)&&cone+pass>.001&&dot(n,left)>.009&&!blocked(world,from,spread(left,du2,.158),73.)){
                float3 outer=layered(surface,v,left,.217)*float3(1.317,2.771,4.061);
                color+=min(outer,float3(1.116,2.417,2.817))*((.131+.397*flash)*reflected+side*clear*.891+side*pass)*min(cone+pass,1.);
            }
            float forward=gauss((chest.y-4.17)/2.617)*gauss((chest.z-6.487)/2.417);
            if(cone>.011&&forward>.01&&dot(n,wing)>.027&&!blocked(world,from,spread(wing,du,.116),53.)){
                color+=min(layered(surface,v,wing,.197)*float3(1.663,3.916,5.317)*forward,float3(.938,2.171,2.714))*cone;
            }
            if(cone>.002){
                float3 sunlight=normalize(float3(-.59,.414,.693));
                float3 gate=normalize(float3(.21,.317,-.97));
                float3 tower=normalize(float3(.866,.171,.646));
                float3 sideLamp=normalize(float3(-.151,.631,.794));
                float turn=gauss((frame-1049.931)/13.39);
                float rise=gauss((frame-1091.391)/11.37);
                float peek=gauss((frame-1114.331)/13.117);
                float slip=gauss((frame-1152.41)/11.471);
                // 低云底下的宽反射用来找头盔和上臂外缘，大腿工作灯的黄光沿着湿铆缝泄下。
                float leftFore=gauss((chest.x-16.447)/6.11)*gauss((chest.y+9.471)/8.717);
                float shin=gauss((chest.y+24.216)/8.311)*gauss((abs(chest.x)-6.87)/3.717);
                float glass=gauss((chest.y-10.79)/2.341)*gauss((chest.x-1.217)/4.11);
                float flow=gauss((chest.y-4.011)/1.641)*gauss((chest.x+.417)/4.317)*smoothstep(4.19,6.643,chest.z);
                float brow=gauss((chest.y-6.131)/3.447)*gauss((chest.x-11.197)/5.161);
                float rim=smoothstep(9.72,14.67,abs(chest.x))*(.17+.71*turn+1.131*rise);
                float barrier=.231+.537*flash+.631*rise;
                if(dot(n,tower)>.019&&(glass+brow+leftFore)>.011&&!blocked(world,from,spread(tower,du2,.124),81.)){
                    float3 bracket=layered(surface,v,tower,.191)*float3(6.716,9.191,9.714);
                    color+=min(bracket,float3(3.41,3.84,4.11))*cone*((.236+1.041*flash+1.691*slip)*leftFore+(.091+1.561*turn+.871*flash)*brow+(1.076+.716*flash)*glass);
                }
                if(dot(n,sunlight)>.016&&(glass+shin+flow)>.031&&!blocked(world,from,spread(sunlight,du,.13),71.)){
                    float3 key=layered(surface,v,sunlight,.146)*float3(2.771,5.47,6.323);
                    color+=min(key,float3(1.117,1.713,2.141))*cone*(.49*glass+1.841*flow+.477*shin)*(.347+barrier);
                }
                if(dot(n,gate)>.016&&(leftFore+shin+rim)>.021&&!blocked(world,from,spread(gate,du,.156),61.)){
                    float3 sheen=layered(surface,v,gate,.167)*float3(6.447,11.415,14.716);
                    color+=min(sheen,float3(1.761,2.734,3.16))*cone*(rim+.966*shin+.441*leftFore)*(.061+.917*flash+.771*slip);
                }
                if((shin+flow)>.021&&dot(n,sideLamp)>.031&&!blocked(world,from,spread(sideLamp,du2,.19),31.)){
                    float3 pale=layered(surface,v,sideLamp,.234)*float3(6.341,6.191,4.77);
                    color+=min(pale,float3(2.11,2.14,1.376))*cone*(.661*flow+.371*shin)*(.161+turn+.67*flash+.414*peek+.613*slip);
                }
            }
            // 摄影机追过腰间的荧蓝信标，背鳍上的白光经肩盖转到两道黄铜百叶窗。
            float rear=smoothstep(1172.,1207.,frame);
            float fin=ridge*(.486+.611*gauss((chest.x-2.517)/8.471));
            float spine=gauss((chest.y-.716)/11.41)*gauss(chest.x/6.416)*gauss((chest.z+7.141)/3.117);
            float cover=gauss((abs(chest.x)-13.73)/5.26)*gauss((chest.y-3.49)/6.67);
            float ship=gauss((frame-1207.21)/16.37);
            if(rear>.001){
                if(dot(n,north)>.016&&!blocked(world,from,spread(north,du,.211),81.)){
                    float3 dusk=layered(surface,v,north,.387)*float3(3.713,4.847,6.331);
                    float3 brass=layered(surface,v,north,.231)*float3(4.416,3.789,2.417)*spine;
                    color+=min(dusk*(.19+fin+.41*cover)+brass,float3(2.663,3.447,3.619))*rear*(.571+.163*flash+.161*ship);
                }
                if((fin+cover)>.019&&dot(n,wave)>.036&&!blocked(world,from,spread(wave,du2,.166),87.)){
                    float3 twilight=layered(surface,v,wave,.237)*float3(1.316,3.776,6.181);
                    color+=min(twilight*(.917*fin+.44*cover),float3(.831,1.717,1.916))*rear;
                }
                // 后退时背甲只接住从近处白水反弹的光。灯条照亮的是百叶板外唇，间隙处有真实遮挡。
                float back=smoothstep(1202.,1247.,frame);
                float green=gauss((frame-1264.13)/9.737)+.911*gauss((frame-1321.)/9.781);
                float3 lower=normalize(float3(-.217,-.339,-.947));
                float3 left=normalize(float3(.661,.171,-.83));
                float centre=gauss((chest.y+1.117)/6.961)*gauss(chest.x/9.171);
                float elbow=gauss((chest.x-16.317)/5.711)*gauss((chest.y+3.417)/11.711);
                if((centre+spine)>.01&&dot(n,lower)>.011&&!blocked(world,from,spread(lower,du2,.27),39.)){
                    float3 face=layered(surface,v,lower,.391)*float3(3.771,5.171,5.613);
                    float3 gilt=layered(surface,v,lower,.217)*float3(6.133,5.741,3.716);
                    float3 rim=face*(.416*centre+.343*fin)+gilt*(.317*spine+.217*centre);
                    color+=min(rim,float3(1.931,2.341,2.417))*rear*(.341+1.717*back+1.73*flash+.471*green);
                }
                if((elbow+fin)>.01&&dot(n,left)>.017&&!blocked(world,from,spread(left,du,.217),71.)){
                    float3 tint=layered(surface,v,left,.371)*float3(4.231,5.417,6.317);
                    color+=min(tint*(.613*elbow+.277*fin),float3(1.191,1.517,1.611))*rear*(.461+.731*back+1.173*flash);
                }
            }
        }
    }
    if(dot(n,L)>-.22&&!blocked(world,from,spread(L,du,.075),138.))
        color+=layered(surface,v,L,.136)*direct;
    if(dot(n,B)>-.22&&!blocked(world,from,spread(B,du2,.116),115.))
        color+=layered(surface,v,B,.218)*soft;
    if(g.cue.x==4.){
        float pulse=gateSky(24.*t);
        float ramp=smoothstep(.0,.04,pulse);
        if(ramp>.002){
            // 迎风面与背面取不同天空方向，独立追踪门翼和机甲对光源的遮挡。
            float3 q=p-g.anchor.xyz;
            float3 key=normalize(float3(.69,.477,.673));
            float3 rim=normalize(float3(-.98,.277,.221));
            float3 soft=normalize(float3(-.29,.53,.919));
            float wash=gauss((q.x-8.921)/7.321)*gauss((q.y-3.611)/9.377);
            float3 lamp=float3(1.734,3.729,7.716)*(pulse*.62+1.111*pulse*wash);
            if(dot(n,key)>-.07&&!blocked(world,from,spread(key,du,.19),97.))
                color+=layered(surface,v,key,.284)*lamp;
            if(dot(n,rim)>-.07&&!blocked(world,from,spread(rim,du2,.14),69.))
                color+=layered(surface,v,rim,.319)*float3(1.139,2.061,4.381)*pulse;
            if(dot(n,soft)>-.11&&!blocked(world,from,spread(soft,-du,.241),119.))
                color+=layered(surface,v,soft,.371)*float3(1.653,2.017,2.1)*pulse;
            // 三角肩罩、炉体外环与海侧进气道接住同一束破云光。
            float cap=gauss(length(q-float3(-10.743,6.57,4.21))/2.677);
            float rimLight=gauss(length(q-float3(4.729,1.513,6.76))/4.461);
            if(cap+rimLight>.002){
                float3 fill=normalize(mix(float3(.669,.71,-.314),float3(.921,.274,.317),smoothstep(-7.,.6,q.x)));
                if(dot(n,fill)>-.12&&!blocked(world,from,spread(fill,du2,.14),5.71))
                    color+=min(layered(surface,v,fill,.31)*float3(1.371,3.819,8.14)*pulse*(cap*1.411+rimLight*1.176),float3(.417,1.29,3.516));
            }
            float jamb=smoothstep(22.91,24.416,p.z)*(1.-smoothstep(26.76,29.69,p.z));
            if(jamb>.001&&dot(n,bones[0][2].xyz)>-.361){
                float3 key=normalize(float3(.466,.291,1.));
                float3 slab=normalize(float3(-.551,.09,.731));
                float3 sky=float3(8.416,10.177,12.037)*jamb*pulse*(material==CastIron?.516:material==Black?.356:1.312);
                if(!blocked(world,from,spread(key,du2,.206),64.))color+=layered(surface,v,key,.246)*sky;
                if(!blocked(world,from,spread(slab,-du2,.157),67.))color+=layered(surface,v,slab,.281)*sky;
            }
        }
    }
    if(g.cue.x==5.){
        float f=t*24.;
        float pulse=canopySky(f);
        // 顶部工灯经过驾驶舱，暖色擦亮背海一侧的脊线。入射光经过通风缝时被格栅投下的阴影切断。
        float3 brow=(float4(p-bones[1][3].xyz,0.)*bones[1]).xyz;
        float crown=gauss((brow.y-2.21)/1.079)*gauss((brow.x+1.913)/1.537)*gauss((brow.z-1.114)/2.731);
        float panel=gauss((brow.y-.941)/1.676)*gauss((brow.x-.336)/.716)*gauss((brow.z-3.17)/.971);
        float cheek=gauss((brow.y+1.016)/.826)*gauss((brow.x+1.837)/1.763)*gauss((brow.z-2.164)/2.17);
        // 竖直高窗在远侧面镜投下细长反光。端面负责反射，折转过来的玻璃留在暗部。
        float3 strip=normalize(float3(.908,.421,.037));
        float stripe=gauss((brow.x-1.032)/.124)*gauss((brow.y+.144)/.771)*gauss((brow.z-3.127)/.492);
        if(stripe>.002&&dot(n,strip)>-.013&&!blocked(world,from,spread(strip,du,.083),17.))
            color+=min(layered(surface,v,strip,.074)*float3(6.87,5.656,2.46)*stripe*(material==Glass?1.:.007),float3(6.13,4.14,2.734));
        if(material!=Glass){
            // 额顶弧板压过发暗的进气格栅。白光只在向海一侧的曲面上反射。
            float3 span=normalize(float3(.686,.663,.331));
            float3 warm=normalize(float3(-.396,.732,-.513));
            float3 railLight=normalize(float3(-.439,.267,-.817));
            float3 lipKey=normalize(float3(-.094,.476,.883));
            float cap=gauss((brow.x-.621)/.31)*gauss((brow.y-1.099)/.279)*gauss((brow.z-3.043)/.389);
            float arc=gauss((brow.x+2.327)/.873)*gauss((brow.y-1.953)/.814)*gauss((brow.z-.686)/.914);
            float bank=gauss((brow.x+.193)/.348)*gauss((brow.y-2.163)/.674)*gauss((brow.z-2.417)/.634);
            float band=gauss((brow.x+.539)/1.584)*gauss((brow.y+1.29)/.84)*gauss((brow.z-3.589)/.851);
            if(cap>.002&&dot(n,span)>-.017&&!blocked(world,from,spread(span,-du,.176),17.))
                color+=min(layered(surface,v,span,.229)*float3(6.14,8.41,15.418)*cap,float3(1.921,2.671,4.39));
            if(arc>.002&&dot(n,warm)>-.017&&!blocked(world,from,spread(warm,du,.173),29.))
                color+=min(layered(surface,v,warm,.196)*float3(62.317,42.611,21.319)*arc,float3(4.781,3.644,1.72));
            if(bank>.007&&dot(n,railLight)>-.017&&!blocked(world,from,spread(railLight,du2,.257),19.))
                color+=min(layered(surface,v,railLight,.283)*float3(6.74,5.766,4.18)*bank,float3(2.31,1.73,1.329));
            if(band>.003&&dot(n,lipKey)>-.017&&!blocked(world,from,spread(lipKey,du,.269),22.))
                color+=min(layered(surface,v,lipKey,.324)*float3(1.17,2.641,4.538)*band*(.004+.854*gauss((f-410.43)/12.611)),float3(.411,.743,1.576));
            // 额灯背后的顶轨靠钢板反射显出棱角。镜框下方保留一道方向相反的蹭光。
            float3 rail=normalize(float3(-.347,.539,-.806));
            float3 floorGlow=normalize(float3(.313,.631,.714));
            float draft=gauss((brow.y-2.77)/.49)*gauss((brow.x+.311)/.571)*gauss((brow.z-1.21)/1.81);
            float lip=gauss((brow.y+1.141)/.719)*gauss((brow.x+.083)/.871)*gauss((brow.z-3.413)/.873);
            float gleam=gauss((f-409.91)/10.91);
            if(draft>.003&&dot(n,rail)>-.017&&!blocked(world,from,spread(rail,du,.084),19.))
                color+=min(layered(surface,v,rail,.113)*float3(2.916,2.741,1.993)*draft,float3(2.617,2.411,1.876));
            if(lip>.002&&dot(n,floorGlow)>-.031&&!blocked(world,from,spread(floorGlow,du2,.171),41.))
                color+=min(layered(surface,v,floorGlow,.211)*float3(.834,1.917,4.117)*lip*(.063+1.172*gleam),float3(.44,.641,1.174));
            float3 high=normalize(float3(-.747,.581,-.453));
            float3 side=normalize(float3(.476,.699,.596));
            float3 front=normalize(float3(-.741,.617,.173));
            if(crown>.003&&dot(n,high)>-.071&&!blocked(world,from,spread(high,du2,.173),47.))
                color+=min(layered(surface,v,high,.191)*float3(7.841,5.311,2.814)*crown,float3(2.371,1.97,1.346));
            if(panel>.003&&dot(n,side)>-.017&&!blocked(world,from,spread(side,du,.176),51.))
                color+=min(layered(surface,v,side,.159)*float3(1.14,1.151,1.414)*panel,float3(1.171,1.041,.946));
            if(cheek>.003&&dot(n,front)>-.047&&!blocked(world,from,spread(front,du2,.277),27.))
                color+=min(layered(surface,v,front,.297)*float3(1.419,1.311,1.097)*cheek,float3(.416,.447,.513));
        }
        // 轨道尽头的冷光从胸甲右舷越过。角度随吊架滑移逐渐升高，落在肩片的反光只持续一瞬。
        float3 chest=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        // 侧梁外有两排条形灯，走到肋间时才看得到。上排掠过肩盖，下排扫到胸前的钢板折线。
        float3 truss=normalize(float3(-.219,.943,.276));
        float3 bar=normalize(float3(.269,.424,.851));
        float3 lee=normalize(float3(-.346,.213,.89));
        float3 edgeBar=normalize(float3(.547,.651,.493));
        float steely=gauss((f-441.117)/11.187);
        float shine=gauss((f-412.674)/9.719);
        float locks=gauss((chest.x+7.087)/1.783)*gauss((chest.y-4.979)/.564)*gauss((chest.z-6.164)/.794);
        float fold=gauss((chest.x+4.907)/1.537)*gauss((chest.y-3.093)/1.169)*gauss((chest.z-7.19)/.896);
        float after=gauss((chest.x+8.041)/1.141)*gauss((chest.y-2.94)/1.916)*gauss((chest.z-5.919)/1.037);
        float fanRim=gauss((chest.x+.736)/1.576)*gauss((chest.y-3.026)/.674)*gauss((chest.z-8.236)/.639);
        if(locks>.003&&dot(n,truss)>-.016&&!blocked(world,from,spread(truss,-du2,.271),11.))
            color+=min(layered(surface,v,truss,.297)*float3(2.717,5.78,8.916)*locks*(.031+.763*shine+.771*steely),float3(.417,.819,1.371));
        if(fold>.002&&steely>.004&&dot(n,bar)>-.016&&!blocked(world,from,spread(bar,du,.347),16.))
            color+=min(layered(surface,v,bar,.394)*float3(1.174,4.773,8.967)*fold*steely,float3(.539,1.117,1.941));
        if(after>.002&&f>436.&&dot(n,lee)>-.016&&!blocked(world,from,spread(lee,du2,.383),9.67))
            color+=min(layered(surface,v,lee,.431)*float3(.514,1.114,1.761)*after*smoothstep(436.,469.,f),float3(.146,.334,.527));
        if(fanRim>.002&&shine>.007&&dot(n,edgeBar)>-.017&&!blocked(world,from,spread(edgeBar,du,.339),17.6))
            color+=min(layered(surface,v,edgeBar,.391)*float3(.967,2.319,3.514)*fanRim*shine,float3(.517,.937,1.451));
        // 海风把微粒推向远肩。反光在钢边上变暖，到膝甲的阴影中转成天空的冷色。
        float3 browLamp=normalize(float3(.69,.71,-.057));
        float3 visorLamp=normalize(float3(.796,.439,-.371));
        float3 seaward=normalize(float3(.846,.289,.43));
        float3 foglamp=normalize(float3(-.176,.269,.94));
        float slope=7.727-.352*chest.x;
        float bladeCap=smoothstep(-.228,.017,chest.x)*(1.-smoothstep(2.18,2.71,chest.x));
        float collarLip=bladeCap*gauss((chest.y-slope-.216)/.374)*gauss((chest.z-5.963+.158*chest.x)/.427);
        float margin=gauss((chest.x-3.061)/1.417)*gauss((chest.y-6.617)/.397)*gauss((chest.z-5.77)/.831);
        float entry=gauss((f-407.531)/18.91);
        float edgeSpot=gauss((chest.x-14.411)/3.014)*gauss((chest.y-4.19)/2.743)*gauss((chest.z-6.71)/2.831);
        float shieldSpot=gauss((chest.x-11.97)/2.063)*gauss((chest.y-4.871)/1.916)*gauss((chest.z-5.836)/1.743);
        if(collarLip>.003&&dot(n,browLamp)>-.014&&!blocked(world,from,spread(browLamp,du,.298),19.))
            color+=min(layered(surface,v,browLamp,.274)*float3(21.73,14.24,9.172)*collarLip,float3(3.931,2.437,1.481));
        if(collarLip>.003&&dot(n,visorLamp)>-.014&&!blocked(world,from,spread(visorLamp,-du,.241),17.))
            color+=min(layered(surface,v,visorLamp,.297)*float3(27.731,18.61,11.462)*collarLip,float3(4.437,2.417,1.676));
        if(margin>.003&&dot(n,browLamp)>-.014&&!blocked(world,from,spread(browLamp,du2,.331),16.))
            color+=min(layered(surface,v,browLamp,.376)*float3(4.641,6.377,7.746)*margin,float3(1.236,1.817,2.146));
        if(edgeSpot>.001&&dot(n,seaward)>-.017&&!blocked(world,from,spread(seaward,du,.294),21.))
            color+=min(layered(surface,v,seaward,.341)*float3(1.776,6.877,14.871)*(.039*entry+.004)*edgeSpot,float3(.511,1.717,2.71));
        if(shieldSpot>.003&&dot(n,foglamp)>-.021&&!blocked(world,from,spread(foglamp,du2,.236),21.))
            color+=min(layered(surface,v,foglamp,.256)*float3(.763,3.371,7.41)*(.086*entry+.013)*shieldSpot,float3(.477,.871,1.613));
        // 镀锌吊桥在两根灯管上方返出狭长的反光，吊杆和插座压在光斑里形成细剪影。
        if(p.y>88.01&&p.x>6.31){
            float3 s=p-bones[71][3].xyz-float3(16.329,77.893,1.396);
            float3 x=normalize(float3(-.26,0,.966));
            float3 z=float3(-x.z,0,x.x);
            float3 chord=float3(dot(s,x),s.y,dot(s,z));
            float panel=gauss((chord.x-2.89)/2.211)*gauss((chord.z+3.423)/1.429)*gauss(chord.y/.616);
            float pipe=gauss((chord.x-3.134)/5.716)*gauss((chord.z+1.169)/3.774)*gauss((chord.y+3.811)/.68);
            float3 glint=normalize(float3(.791,-.464,-.391));
            float3 warmth=normalize(float3(.073,-.973,.241));
            if(panel>.001&&dot(n,glint)>-.019&&!blocked(world,from,spread(glint,du,.224),5.716))
                color+=min(layered(surface,v,glint,.267)*float3(1.064,1.138,1.043)*panel,float3(.211,.239,.216));
            if(pipe>.001&&dot(n,warmth)>-.021&&!blocked(world,from,spread(warmth,du2,.133),9.11))
                color+=min(layered(surface,v,warmth,.193)*float3(6.271,6.641,6.527)*pipe,float3(.264,.281,.313));
        }
        // 近侧一列工灯经侧梁遮挡，先落在耳轴，然后掠过颈座和三片闭合的锁扣。
        float3 sideKey=normalize(float3(-.431,.407,-.819));
        float3 plateKey=normalize(float3(.527,.731,.416));
        float3 rimKey=normalize(float3(.344,.691,.71));
        float3 ceilingKey=normalize(float3(.377,.851,-.367));
        float ear=gauss((brow.x+2.497)/.446)*gauss((brow.y+.11)/.439)*gauss((brow.z+.481)/.443);
        float visorEdge=gauss((brow.x+.371)/.377)*gauss((brow.y-2.37)/.529)*gauss((brow.z-2.14)/.717);
        float strut=gauss((chest.x+2.897)/.22)*gauss((chest.y-12.616)/3.631)*gauss((chest.z+3.89)/.676);
        float collar=gauss((chest.x+4.923)/1.317)*gauss((chest.y-8.216)/1.326)*gauss((chest.z-1.69)/1.716);
        float clip=gauss((chest.x+6.991)/1.781)*gauss((chest.y-5.257)/.359)*gauss((chest.z-6.417)/.551);
        float strength=gauss((f-441.07)/8.147);
        if(ear>.002&&dot(n,sideKey)>-.007&&!blocked(world,from,spread(sideKey,du,.229),13.))
            color+=min(layered(surface,v,sideKey,.277)*float3(3.391,1.781,.614)*ear,float3(2.431,1.439,.553));
        if(visorEdge>.004&&dot(n,ceilingKey)>-.017&&!blocked(world,from,spread(ceilingKey,du,.113),9.))
            color+=min(layered(surface,v,ceilingKey,.121)*float3(.237,.192,.123)*visorEdge,float3(1.461,1.131,.874));
        if(strut>.002&&dot(n,rimKey)>-.01&&!blocked(world,from,spread(rimKey,du2,.271),6.))
            color+=min(layered(surface,v,rimKey,.264)*float3(5.937,3.661,1.793)*strut,float3(1.73,.991,.43));
        if(collar>.003&&dot(n,sideKey)>-.021&&!blocked(world,from,spread(sideKey,du,.321),11.))
            color+=min(layered(surface,v,sideKey,.344)*float3(7.391,6.817,6.377)*collar,float3(1.64,1.12,.667));
        if(clip>.002&&dot(n,plateKey)>-.014&&!blocked(world,from,spread(plateKey,du2,.261),9.))
            color+=min(layered(surface,v,plateKey,.274)*float3(1.991,9.376,18.641)*clip*(.039+.937*strength),float3(1.314,2.341,3.971));
        float hot=gauss((f-414.37)/13.169);
        float reflected=gauss((f-442.71)/8.417);
        float cradle=gauss((chest.x+.197)/3.147)*gauss((chest.y-1.771)/2.677)*gauss((chest.z-7.971)/1.739);
        float bracket=gauss((chest.x+7.014)/2.141)*gauss((chest.y-5.417)/.694)*gauss((chest.z-6.347)/1.141);
        float3 blade=normalize(float3(.364,.631+.047*g.cue.y,.74));
        // 反应堆机壳前的滑轨只照亮上缘。弧形滑车经过时，近侧检修盖可见很短的黄铜反光。
        float3 belt=normalize(float3(.216,.727,.683));
        float3 panelEdge=normalize(float3(.066,.771,.663));
        // 船台上的扁长工灯贴着反应堆外圈掠过，冷色倒影沿着向下倾斜的镀层展开。
        float3 rimCold=normalize(float3(.789,-.119+.163*g.cue.y,.616));
        float3 flank=normalize(float3(.964,.071,.116));
        float3 brace=normalize(float3(-.717,.713,.239));
        float3 slide=normalize(float3(.356,.921,.237));
        float nearRing=gauss((chest.x+.134)/2.91)*gauss((chest.y-2.317)/.823)*gauss((chest.z-8.341)/1.174);
        float farRing=gauss((chest.x-2.774)/2.197)*gauss((chest.y-3.491)/1.043)*gauss((chest.z-7.911)/.811);
        float plate=gauss((chest.x-4.014)/1.719)*gauss((chest.y-3.653)/1.171)*gauss((chest.z-7.137)/1.131);
        float stem=gauss((chest.x+5.64)/3.647)*gauss((chest.y-5.343)/.71)*gauss((chest.z-6.313)/1.46);
        float ray=gauss((f-416.71)/14.93)+.24*gauss((f-399.33)/5.731);
        if(nearRing>.003&&ray>.003&&dot(n,rimCold)>-.019&&!blocked(world,from,spread(rimCold,du2,.266),17.))
            color+=min(layered(surface,v,rimCold,.317)*float3(2.937,6.347,9.816)*nearRing*ray*.391,float3(.491,1.141,1.681));
        if(farRing>.003&&ray>.003&&dot(n,flank)>-.017&&!blocked(world,from,spread(flank,-du,.317),29.))
            color+=min(layered(surface,v,flank,.347)*float3(5.617,11.117,16.417)*farRing*ray,float3(.941,1.417,2.191));
        if(plate>.003&&ray>.003&&dot(n,brace)>-.017&&!blocked(world,from,spread(brace,du,.317),13.))
            color+=min(layered(surface,v,brace,.417)*float3(3.19,6.23,11.63)*plate*ray,float3(.74,1.31,1.831));
        if(stem>.004&&dot(n,slide)>-.013&&!blocked(world,from,spread(slide,du2,.241),19.))
            color+=min(layered(surface,v,slide,.271)*float3(2.641,3.31,3.817)*stem*(.061+.689*hot+.431*reflected),float3(.266,.433,.61));
        float3 turn=normalize(float3(-.531,.817,.016));
        float3 farPlate=normalize(float3(-.114,.996,.261));
        float lip=gauss((chest.x+1.26)/2.736)*gauss((chest.y-3.471)/1.37)*gauss((chest.z-7.986)/1.29);
        float beamGate=gauss((chest.x+7.14)/2.164)*gauss((chest.y-5.413)/.791)*gauss((chest.z-6.521)/1.06);
        float right=gauss((chest.x-9.273)/3.193)*gauss((chest.y-8.617)/2.731)*gauss((chest.z-4.191)/2.84);
        float left=gauss((chest.x+5.87)/3.114)*gauss((chest.y-2.77)/2.177)*gauss((chest.z-6.714)/1.84);
        float leave=smoothstep(447.,466.,f);
        if(lip>.007&&hot>.01&&dot(n,belt)>-.017&&!blocked(world,from,spread(belt,du2,.257),28.))
            color+=min(layered(surface,v,belt,.276)*float3(.776,2.617,4.31)*lip*hot,float3(.341,.781,1.413));
        if(right>.007&&dot(n,farPlate)>-.027&&!blocked(world,from,spread(farPlate,du,.341),34.))
            color+=min(layered(surface,v,farPlate,.347)*float3(2.313,2.711,3.37)*right*(.51+.817*hot+1.62*leave),float3(.437,.717,.927));
        if(beamGate>.007&&dot(n,turn)>-.027&&!blocked(world,from,spread(turn,du2,.217),23.))
            color+=min(layered(surface,v,turn,.211)*float3(5.371,3.176,1.074)*beamGate*(.683+2.671*leave),float3(.717,.479,.276));
        if(left>.007&&dot(n,panelEdge)>-.027&&!blocked(world,from,spread(panelEdge,du,.36),31.))
            color+=min(layered(surface,v,panelEdge,.427)*float3(.316,.641,.991)*left*(.016+.316*reflected+.851*leave),float3(.233,.373,.521));
        float3 beam=normalize(float3(-.871,.611,-.241));
        if(cradle>.006&&hot>.003&&dot(n,blade)>-.014&&!blocked(world,from,spread(blade,du,.271),34.))
            color+=min(layered(surface,v,blade,.331)*float3(1.411,3.614,6.871)*cradle*hot,float3(.931,1.677,2.73));
        if(bracket>.006&&dot(n,beam)>-.024&&!blocked(world,from,spread(beam,du2,.337),17.))
            color+=min(layered(surface,v,beam,.371)*float3(4.291,3.817,3.241)*bracket*(.74+.397*reflected),float3(.817,.746,.641));
        if(pulse>.0002){
            // 肩翼前缘和胸甲曲率不同。舱外回闪沿门缝进入，顶棚只提供一层柔反光。
            float3 q=p-g.anchor.xyz;
            float3 rim=normalize(float3(.931,.39,.173));
            float3 broad=normalize(float3(.287,.571,.824));
            float3 up=normalize(float3(-.038,.907,.369));
            float mass=smoothstep(-4.977,1.871,q.x)*(1.-smoothstep(12.,31.,length(q)));
            float3 key=float3(1.496,2.221,3.017)*pulse*(.094+mass)*.241;
            float cover=1.-smoothstep(12.971,17.312,q.y);
            if(dot(n,rim)>-.19&&!blocked(world,from,spread(rim,du,.131),21.))
                color+=layered(surface,v,rim,.267)*key*(5.717*cover+.071);
            if(dot(n,broad)>-.13&&!blocked(world,from,spread(broad,du2,.113),16.))
                color+=layered(surface,v,broad,.187)*key*(3.267*cover+.091);
            if(dot(n,up)>-.11&&!blocked(world,from,spread(up,-du,.163),7.87))
                color+=layered(surface,v,up,.244)*key*1.134*cover;
        }
    }
    if(drop>.002&&wet>.41){
        // 光源在水滴球冠上呈现窄反射。用入射与视线两次菲涅尔项控制玻璃般的闪点。
        float3 H=normalize(w-n*.038);
        float3 e1=normalize(float3(-.617,.476,.659));
        float3 e2=normalize(float3(.692,.681,-.27));
        float3 f=conductor(H,v,e1,float3(.0204),.054,.11)*float3(.709,.921,1.126);
        f+=conductor(H,v,e2,float3(.0204),.073,.145)*float3(.526,.679,.836);
        color+=min(f,3.661)*drop*(.521+flash);
        color+=float3(.127,.171,.204)*drop*pow(saturate(1.-dot(v,H)),3.);
    }
    float3 core=g.core.xyz-p;
    float di=length(core);
    if(di<19. && dot(n,core)>0.){
        float3 hot=spread(normalize(core),du2,min(.91,2./di));
        if(!blocked(world,from,hot,di-.223)){
            color+=layered(surface,v,normalize(core),min(.97,2.21/di))*coreLight(p,g);
        }
    }
    // 反应炉除了中心热源，还有随涡轮转动的环带。按环面积取样，手指挡住的部分不能出光。
    float3 fanNormal=bones[4][2].xyz;
    float distanceOut=dot(-core,fanNormal);
    if(di<14.8&&distanceOut>.22){
        float2 pair=fract(g.fx.zw+float2(hash2(id+1721u),hash2(id+28277u)));
        float th=pair.x*tau;
        float r=sqrt(mix(1.787,6.711,pair.y));
        float3 ringSite=(bones[4]*float4(r*cos(th),r*sin(th),1.439,1.)).xyz;
        float3 incoming=ringSite-p;
        float range=length(incoming);
        incoming/=range;
        float viewFactor=saturate(-dot(incoming,fanNormal))*(1.-smoothstep(10.3,14.8,di));
        if(dot(n,incoming)>0.&&viewFactor>.01&&!blocked(world,from,incoming,range-.053)){
            float load=.118+.738*smoothstep(8.77,12.33,t)+.339*gauss((t-g.weather.z-.126)*2.013);
            float radiance=load*(.497+.479*smoothstep(-.59,.56,sin(th*2.91+t*.22)));
            float3 iron=float3(5.24,.626,.077)*(15.47*viewFactor*radiance/(2.421+range*range));
            color+=min(iron*layered(surface,v,incoming,.147),float3(1.487,.296,.061));
        }
    }
    // 分别抽样油漆漫反射、打磨钢材和表层积水。把能量预算分配给三条路径，阴影处只留真实可达的反弹光。
    float3 T=ortho(n),S=cross(n,T);
    float3 aoDir=normalize(T*du.x+S*du.y+n*sqrt(1.-u.y));
    float dist=0.;
    if(metal<.933){
        float3 incoming=bounce(from,aoDir,world,vertices,indices,starts,bones,g,noiseTex,.734,dist);
        float hemi=saturate(.46+.524*aoDir.y);
        if(dist>165.)incoming=mix(float3(.003,.008,.011),float3(.041,.079,.119),hemi)*(1.+1.53*flash);
        color+=min(incoming,float3(.643,.449,.384))*diff*(1.-f0)*(.94-.197*wet);
    }
    float weight=1.;
    float2 grainUV=fract(float2(hash2(id+211u),hash2(id+6531u))+g.fx.wz);
    float3 raydir=visibleSample(surface.under,v,grainUV,weight);
    if(weight>.001&&dot(n,raydir)>.0001){
        float3 env=bounce(from,raydir,world,vertices,indices,starts,bones,g,noiseTex,rough,dist);
        float3 F=fresnel(f0,abs(dot(v,normalize(raydir+v))));
        float inside=(1.-waterF(dot(v,w)))*(1.-waterF(dot(raydir,w)));
        color+=min(env,12.)*F*weight*mix(1.,inside,wet);
    }
    if(wet>.059&&dot(w,v)>.001){
        float2 coatUV=fract(float2(hash2(id+3397u),hash2(id+1237u))+g.fx.zw*float2(1.,-1.));
        float3 rayWet=visibleSample(surface.water,v,coatUV,weight);
        if(weight>.001&&dot(n,rayWet)>.001){
            float3 reflected=bounce(from,rayWet,world,vertices,indices,starts,bones,g,noiseTex,polish,dist);
            float F=waterF(abs(dot(v,normalize(v+rayWet))));
            color+=min(reflected,21.)*F*weight*wet;
        }
    }
    for(int j=0;j<2;j++){
        for(float x=-1.;x<1.5;x+=2.){
            float3 l=projector(bones,j,x,t)-p;
            float len=length(l);l/=len;
            float spot=coneFactor(-l,beamAxis(j,x,t),.127);
            if(spot>.002&&dot(n,l)>-.11&&!blocked(world,from,l,len-.61))
                color+=layered(surface,v,l,.063)*float3(926.,2184.,3371.)*(spot*exp(-len*.0061)/(len*len+21.))*(g.cue.x==14.&&j==1?1.71+3.61*gauss((t*24.-1081.)/5.7):1.);
        }
    }
    // 远处的搜索灯扫过雨幕，在湿钢上留下窄而断续的高亮，遮挡处保持深色。
    if(g.cue.w!=2.&&g.cue.w!=3.&&g.cue.w!=4.&&g.cue.x!=11.&&g.cue.x!=13.&&(g.cue.x!=14.||t*24.>1176.)){
    float3 side=normalize(float3(.724+.521*sin(.631*t),.26+.21*sin(.77*t),.861));
    float3 sweep=normalize(float3(-.218+.49*cos(.681*t),.53+.226*sin(.921*t),.89));
    float3 aft=normalize(float3(-.281+.416*sin(.59*t),.07+.317*sin(.973*t),-.94));
    float3 p0=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
    // 风暴中有一道自右向左扫过腹梁的低位散射光。金属活塞在经过亮区时先后闪现。
    float waist=gauss((p0.y+10.891)/6.71)*gauss(p0.x*.133)*smoothstep(.92,5.67,p0.z)*(1.-smoothstep(7.57,11.64,p0.z));
    if(waist>.003){
        float3 low=normalize(float3(.281+.477*sin(.782*t),-.196+.238*sin(.457*t),1.));
        float3 back=normalize(float3(-.571,.081+.162*sin(1.123*t),.913));
        float streak=.058+.411*gauss((p0.x-5.231*cos(t*.932)+.428*(p0.y+10.891))*.547);
        float3 paleSteel=float3(.876,1.612,1.863)*waist*streak*(1.+flash*.773);
        if(dot(n,low)>-.089&&!blocked(world,from,spread(low,du,.173),76.))
            color+=paleSteel*layered(surface,v,low,.308);
        if(dot(n,back)>.004&&!blocked(world,from,spread(back,du2,.132),77.))
            color+=paleSteel*.34*layered(surface,v,back,.236);
    }
    // 云团被回闪照亮时，天光从机体左肩延伸至肘外缘和腿部；保持凹入处的深度。
    float window=1.141*gauss((t-4.834)*.556)+.51*gauss((t-23.381)*.43)+1.217*gauss((t-38.719)*.54);
    if(window>.006&&p0.x>-.07&&p0.y<13.21&&dot(p0,p0)<1721.){
        float3 west=normalize(float3(.896,.263+.178*sin(.831*t),-.451+.217*sin(.693*t)));
        float3 fill=float3(1.631,3.917,5.631)*window*smoothstep(0.,10.,p0.x)*(.73+flash*1.174);
        if(dot(n,west)>-.12&&!blocked(world,from,spread(west,du,.11),116.))
            color+=layered(surface,v,west,.183)*fill;
    }
    float mask=smoothstep(-1.1,5.21,p0.y)*(.4+.6*smoothstep(.17,3.41,p0.z));
    float broad=.581+.293*sin(.91*t)+flash*1.26;
    float across=p0.x+10.13*sin(.706*t)+1.28*p0.y;
    float wash=.036+1.07*gauss(across/6.138);
    float beamFall=.039+1.01*gauss((p0.x-11.17*cos(t*.583)+.627*p0.y)/5.066);
    float sideLight=.034+.96*gauss((p0.y-5.682+6.877*cos(t*.782)+.64*p0.x)/4.317);
    if(dot(n,side)>.031&&!blocked(world,from,spread(side,du,.082),93.)){
        color+=layered(surface,v,side,.158)*float3(2.313,2.699,2.617)*broad*sideLight;
    }
    if(dot(n,sweep)>.017&&!blocked(world,from,spread(sweep,du2,.07),93.)){
        float3 c=layered(surface,v,sweep,.171);
        color+=c*float3(1.993,3.469,5.641)*(.122*wash+1.06*mask*beamFall)*(.824+.35*cos(1.162*t)+flash);
    }
    if(dot(n,aft)>.012&&!blocked(world,from,spread(aft,du,.09),93.)){
        color+=layered(surface,v,aft,.231)*float3(1.13,2.17,3.24)*(.613+.31*sin(.809*t)+flash)*(.311+.561*wash);
    }
    // 伴航机侧光依次擦过前臂、指节和掌根，雨膜的高光与基底分别求值。
    float nearer=min(distance(p,g.handA.xyz),distance(p,g.handB.xyz));
    if(nearer<11.1){
        float overlap=1.-smoothstep(5.867,11.08,nearer);
        float cue=smoothstep(27.93,29.66,t)*(1.-smoothstep(34.096,35.682,t));
        float rim=gauss((t-g.weather.z-.121)/.891);
        float3 lamp=normalize(float3(.561+.44*cos(t*1.318),.571+.311*sin(t*2.131),.816));
        float3 crosskey=normalize(float3(-.781,.091+.39*sin(t*1.391),.776));
        float strip=gauss((p0.y+2.16*cos(t*2.23)-.23*p0.x)/3.674);
        float3 humid=float3(.489,.714,.879);
        // 两臂相合时头顶的破云从拳背掠过。分离后按相对距离和遮挡自然消退。
        float span=distance(g.handA.xyz,g.handB.xyz);
        float press=1.-smoothstep(7.14,14.81,span);
        if(press>.001){
            float3 top=normalize(float3(-.31+.241*sin(1.747*t),.641,-.864));
            float3 across=normalize(float3(.884,.39+.38*cos(2.362*t),.594));
            float3 cold=float3(.674,1.191,1.481)*press*overlap;
            if(dot(n,top)>-.01&&!blocked(world,from,spread(top,du,.14),93.))
                color+=layered(surface,v,top,.211)*cold*1.394;
            if(dot(n,across)>.001&&!blocked(world,from,spread(across,du2,.17),95.))
                color+=layered(surface,v,across,.251)*cold*.471;
        }
        if(dot(n,lamp)>.01&&!blocked(world,from,spread(lamp,du2,.116),92.)){
            float3 glint=layered(surface,v,lamp,.264);
            color+=glint*humid*overlap*(.087+cue*(.91+1.212*strip)+.18*rim);
        }
        if(dot(n,crosskey)>.01&&!blocked(world,from,spread(crosskey,du,.084),90.)){
            float3 glint=layered(surface,v,crosskey,.196);
            color+=glint*float3(.813,.99,1.092)*overlap*(.078+cue*.856+.632*rim);
        }
    }
    }
    if(distance(p,g.buoy.xyz)<9.){
        float3 l=g.buoy.xyz+float3(0,5.3,0)-p;
        color+=float3(1.91,.042,.006)*saturate(dot(n,normalize(l)))*g.buoy.w/(1.+len2(l));
    }
    // 强烈的冷白灯在表面和水膜之间反射，能量按距离衰减。
    for(int j=0;j<2;j++){
        float side=float(j*2-1);
        for(int k=0;k<3;k++){
            float4x4 transform=bones[k==0?0:k==1?12+j:6+j];
            float3 origin=marker(bones,j,k);
            float3 toward=origin-p;
            float len=length(toward);
            float3 axis=normalize((transform*float4(.21*side,-.87,.36,0)).xyz);
            float fac=coneFactor(-toward/len,axis,.78);
            if(len>.06&&len<14.&&dot(toward,n)>0.&&fac>.025){
                float fall=(k==1?4.7:1.84)/(1.+.39*len*len);
                if(!blocked(world,from,toward/len,len-.48))
                    color+=layered(surface,v,toward/len,min(.774,.78/len))*float3(1.,.953,.624)*fall*fac;
            }
        }
    }
    float3 toHead=g.mask.xyz-p;
    float range=length(toHead);
    if(range>1.1&&range<118.){
        float strength=coneFactor(-toHead/range,g.search.xyz,.127)*g.search.w;
        if(strength>.002&&!blocked(world,from,toHead/range,range-.43))
            color+=layered(surface,v,toHead/range,.081)*float3(6.61,6.122,3.861)*strength/(.382+.00133*range*range);
    }
    if(g.cue.w==1.&&distance(p,g.craft.xyz)<21.){
        float3 lamp=g.alarm.xyz-p;
        float3 cabin=g.cabin.xyz-p;
        color+=float3(4.982,.137,.032)*(.19+saturate(dot(n,normalize(lamp))))*g.alarm.w/(1.+.431*len2(lamp));
        float factor=g.cabin.w*(.196+max(0.,dot(n,normalize(cabin))))/(1.+.494*len2(cabin));
        color+=float3(1.32,.596,.186)*factor;
        color+=layered(surface,v,normalize(cabin),.336)*float3(2.16,1.46,.691)*factor;
    }
    if(g.cue.w==1.&&distance(p,g.craft.xyz)<18.1){
        color*=uint(src.w)==Porthole?.073:.38;
    }
    // 深腔内圈只从开口方向进光。挡焰环下部的高光被外圈齿座遮蔽。
    float3 pc=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
    float reactor=(1.-smoothstep(3.11,3.94,length(pc.xy+float2(0,.614))))*smoothstep(6.67,7.14,pc.z)*(1.-smoothstep(8.66,8.91,pc.z));
    color*=mix(1.,.19+.33*smoothstep(-.29,2.1,pc.y),reactor);
    if(g.cue.x==4.){
        // 船坞门表面的旧防锈涂层处在逆光里，只有向外的一侧接受闪电的冷色补光。
        int kind=int(src.w+.5);
        // 檐下的胸腔遮住腹侧雨幕。潮湿罩壳压低正面冷光，露出边缘反射和涡轮的自发光。
        float edge=gauss((pc.y+.59)/4.317)*gauss((pc.x-.43)/3.936)*smoothstep(6.147,7.731,pc.z)*(1.-smoothstep(8.687,9.921,pc.z));
        float lower=gauss((pc.y+6.537)/3.417)*gauss((pc.x+4.01)/3.367)*gauss((pc.z-4.471)/4.917);
        color*=1.-.873*edge;
        float housing=gauss((pc.y+.72)/4.731)*gauss((pc.x+.631)/2.216)*smoothstep(8.411,9.237,pc.z);
        color*=1.-.937*housing;
        // 远侧竖鳍先接到钨丝灯。压梁的遮光盖挡去大部分光，只有面向门缝的接缝处留下反射。
        float spine=gauss((pc.x+2.498)/.716)*gauss((pc.z+3.731)/1.161)*gauss((pc.y-11.41)/3.66);
        if(spine>.009){
            float3 amber=normalize(float3(-.633,.431,.726));
            if(dot(n,amber)>.014&&!blocked(world,from,spread(amber,du,.164),14.316))
                color+=min(layered(surface,v,amber,.227)*float3(11.1,5.13,2.14)*spine,float3(.916,.314,.097));
            color+=float3(.181,.079,.021)*spine*(.311+.716*skyNoise(p*float3(1.771,.349,1.13),noiseTex));
        }
        float flange=gauss((pc.x+8.034)/2.571)*gauss((pc.y-1.816)/1.27)*gauss((pc.z-5.517)/1.04);
        color+=float3(.031,.042,.053)*flange*(.227+.721*skyNoise(p*.719,noiseTex))*min(1.,.33+.747*abs(dot(n,v)));
        float lip=gauss((pc.x+2.667)/.761)*gauss((pc.y+.586)/2.073)*smoothstep(7.393,8.991,pc.z);
        color+=float3(.213,.193,.171)*lip*gauss((dot(n,v)-.404)/.117);
        float cold=gauss((pc.x-3.047)/2.54)*gauss((pc.y-1.561)/3.896)*gauss((pc.z-7.137)/2.119);
        color*=1.+cold*(.831+1.731*smoothstep(373.,390.,24.*t));
        color*=mix(float3(1.),float3(.481,.591,.661),lower);
        if((kind==PortalWall||kind==CastIron||kind==Black)&&p.z>20.3&&p.z<26.1&&abs(p.x)>12.11){
            float scrub=skyNoise(p*float3(1.551,.114,.641),noiseTex);
            float3 bounce=(base.xyz+.011)*(.411+4.61*flash)*(.236+1.431*scrub)*float3(.411,.392,.511);
            color=mix(color*.073,min(color*.717,.091),.17)+bounce;
        }
    }
    if(g.cue.x==6.){
        // 大臂背着顶灯，湿漆接近正视处只留一条很淡的天光。外露钢边和铆接面随视角抬亮。
        float3 pc=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        if(length(pc)<54.){
            float3 arm=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
            float cover=gauss((arm.x+5.37)/4.871)*gauss((arm.z-.141)/4.44)*gauss((arm.y-1.391)/5.191);
            float latch=gauss((pc.x+17.741)/3.116)*gauss((pc.z-2.671)/3.461)*gauss((pc.y+11.71)/5.217);
            float3 wrist=(float4(p-bones[8][3].xyz,0.)*bones[8]).xyz;
            float glove=gauss((wrist.x+3.17)/1.171)*gauss((wrist.y+6.33)/4.971)*gauss((wrist.z-1.28)/1.43);
            float shade=gauss((pc.x+10.37)/2.941)*gauss((pc.y+11.17)/2.471)*gauss((pc.z+.013)/4.717);
            float gain=1.-smoothstep(.043,.59,abs(dot(n,v)));
            color*=max(.079,1.-1.771*cover-1.317*latch-.887*shade)+.067*gain;
            color*=1.-.94*min(1.,1.491*glove);
            // 旋转端盖上弧反射出橙白色工灯，闪电照亮其外侧铣槽时微小锈层会分割亮边。
            float shoulder=gauss((arm.x+6.121)*1.066)*gauss((arm.y-5.741)*2.41)*gauss((arm.z-3.771)*.661);
            float glancing=1.-smoothstep(.27,.79,dot(v,n));
            float cut=skyNoise(arm*float3(3.37,1.17,2.13),noiseTex);
            color+=float3(3.941,2.816,1.43)*shoulder*(.311+.73*glancing)*(.169+1.531*cut);
            float ventGap=gauss((arm.x+5.841)*2.311)*gauss((arm.y+.181)*.676)*gauss((arm.z-.557)*4.171);
            color+=float3(1.49,.491,.136)*ventGap*(.211+1.073*glancing);
            // 颈部和髋部的边缘能看见机库另一侧的检修灯经水膜反射回来。
            float rim=gauss((pc.x+8.761)/2.431)*gauss((pc.y+9.741)/1.467)*gauss((pc.z+.541)/3.31);
            float cowl=gauss((pc.x+7.99)/1.661)*gauss((pc.y-7.61)/2.237)*gauss((pc.z-2.361)/2.031);
            float3 glow=normalize(float3(-.69,.491,-.717));
            if(rim+cowl>.011&&dot(n,glow)>.01&&!blocked(world,from,spread(glow,du,.341),17.11))
                color+=layered(surface,v,glow,.377)*float3(24.241,15.17,9.673)*(rim+1.16*cowl);
            color+=float3(.173,.073,.034)*(rim+.764*cowl)*(.271+.613*gain);
            float spur=gauss((pc.x+1.417)/8.714)*gauss((pc.y+16.617)/9.081)*gauss((pc.z-5.61)/3.841);
            float3 low=normalize(float3(.536,-.351,.743));
            if(spur>.017&&dot(n,low)>.027&&!blocked(world,from,spread(low,du2,.243),29.))
                color+=layered(surface,v,low,.239)*float3(1.163,1.849,1.919)*spur*(1.241+flash);
            // 膝轴和下节护板两侧的折边把海面上的亮光反射进镜头，光束被直升机机身和履带轮流切断。
            float3 knee=(float4(p-bones[15][3].xyz,0.)*bones[15]).xyz;
            float vent=gauss((knee.x+.614)/4.271)*gauss((knee.z-4.711)/2.74)*gauss((knee.y+1.493)/9.81);
            float rail=gauss((knee.x-2.69)/2.761)*gauss((knee.z-3.47)/2.893)*gauss((knee.y+3.76)/10.611);
            float3 strip=normalize(float3(1.21,.617,.397));
            float3 water=normalize(float3(-.716,-.741,.613));
            if(rail>.014&&dot(n,strip)>.007&&!blocked(world,from,spread(strip,du,.177),28.91))
                color+=layered(surface,v,strip,.167)*float3(14.113,24.763,30.447)*rail;
            if(vent>.014&&dot(n,water)>.004&&!blocked(world,from,spread(water,du2,.336),25.14))
                color+=layered(surface,v,water,.349)*float3(4.314,9.771,13.441)*vent*(.49+flash);
            float caution=gauss((knee.y-4.437-.113*knee.x)*3.111)*gauss(knee.x*.313)*smoothstep(1.14,4.36,knee.z);
            color=mix(color,color*float3(1.47,.247,.119)+float3(.573,.044,.011),caution);
            float panel=gauss((pc.x+2.61)/9.491)*gauss((pc.y+5.741)/5.17)*gauss((pc.z-4.811)/3.43);
            color*=1.-.391*panel;
            // 库顶持续发光的细条沿肩盖上缘掠过，主轴下半圈被遮蔽。反光集中在外露钢环、槽口和雨水折射的窄边。
            float wheel=gauss((arm.x+6.141)/1.563)*gauss((arm.y-5.317)/.911)*gauss((arm.z-3.747)/2.197);
            float notch=gauss((pc.x+18.961)/1.437)*gauss((pc.y-.437)/3.117)*gauss((pc.z-.931)/1.797);
            float lip=gauss((pc.x+19.01)/1.111)*gauss((pc.y+4.316)/2.341)*gauss((pc.z+2.14)/1.471);
            float3 skim=normalize(float3(-.653,.854,-.493));
            float3 grit=normalize(float3(-1.,-.471,.144));
            float3 shaft=normalize(float3(-.311,.971,.471));
            if(wheel+lip>.01&&dot(n,skim)>.016&&!blocked(world,from,spread(skim,du,.137),17.)){
                float3 amber=layered(surface,v,skim,.146)*float3(52.181,29.891,19.441);
                color+=min(amber*wheel*1.79,float3(6.13,4.27,2.3))+min(amber*lip*.443,float3(1.63,.73,.274));
            }
            if(notch>.017&&dot(n,grit)>.033&&!blocked(world,from,spread(grit,du2,.129),7.91)){
                float bright=gauss((pc.z-.413-.071*pc.y)*4.17);
                color+=layered(surface,v,grit,.131)*float3(11.41,5.713,2.13)*notch*(.087+3.371*bright);
            }
            float spine=gauss((pc.x+.691)*.537)*gauss((pc.y-12.441)*.313)*gauss((pc.z+4.041)*.841);
            if(spine>.027&&dot(n,shaft)>.013&&!blocked(world,from,spread(shaft,du,.213),17.41))
                color+=layered(surface,v,shaft,.217)*float3(23.111,14.17,7.391)*spine;
            // 薄雾中细小的炽热格栅在炉芯玻璃上形成不均匀的橙光。
            float disk=gauss((pc.x+.757)/1.611)*gauss((pc.y-.14)/1.661)*gauss((pc.z-7.98)/.961);
            if(disk>.003){
                float stripe=skyNoise(pc*float3(1.443,.517,.837),noiseTex);
                color+=float3(4.83,.43,.013)*disk*(.376+1.13*stripe);
            }
            float window=gauss((pc.x+8.337)/1.966)*gauss((pc.y+11.61)/1.176)*gauss((pc.z+1.913)/3.471);
            color+=float3(2.716,1.416,.671)*window*(.317+1.317*gain);
        }
    }
    if(g.cue.x==7.){
        float3 inner=(float4(p-bones[39][3].xyz,0.)*bones[39]).xyz;
        float dark=gauss((inner.x-6.737)/17.713)*gauss((inner.y-54.116)/24.79)*gauss((inner.z+26.743)/21.641);
        float shaft=gauss((inner.x+4.711)/5.213)*gauss((inner.z-3.417)/6.113)*smoothstep(34.,68.,inner.y);
        color*=max(.196,1.-.893*dark-.726*shaft);
    }
    if(g.cue.x==12.){
        // 海水扫过两条凸筋后，面板逐渐重新露出。凹处吸收掉漫射光，湿边保留细长反射。
        float3 leg=(float4(p-bones[13][3].xyz,0.)*bones[13]).xyz;
        float flange=gauss((leg.x+3.491)/.164)+gauss((leg.x+2.926)/.157);
        float edge=gauss((leg.x+3.139)/.221)+gauss((leg.x+2.41)/.173)+.771*flange;
        float rate=gauss((24.*t-865.)/12.714)+.697*gauss((24.*t-892.)/6.413);
        float fill=gauss((24.*t-913.)/6.817);
        float shoulder=gauss((leg.y+6.477)/3.917);
        float sheen=saturate(.714*edge+.473*rate+.261*fill);
        float atten=1.-.573*smoothstep(2.641,3.91,leg.z)*gauss((leg.x+1.017)/3.617);
        float off=smoothstep(874.,913.,24.*t);
        float crease=gauss((leg.x+2.927)/.146)*gauss((leg.y+7.17)/1.977);
        color*=mix(.497,.916,sheen)*(.347+.761*atten);
        color+=min(color,1.71)*float3(.061,.231,.314)*(sheen+off*.271)*shoulder;
        // 灯口被上翻的水片挡住时，只有向前凸起的筋条接到直射光。
        float rail=saturate(edge*1.73)*smoothstep(1.96,2.81,leg.z)*shoulder;
        float fall=gauss((24.*t-892.11)/5.761)+1.111*gauss((24.*t-910.74)/5.461);
        color+=float3(.314,.524,.671)*crease*fill;
        color+=min(color,2.017)*float3(.591,.537,.491)*rail*(.473+1.036*fall+.647*rate);
        color+=float3(.111,.114,.083)*fall*rail*rail;
        float shield=smoothstep(1.517,3.971,leg.z);
        float cold=gauss((leg.x-1.361)/.614)*smoothstep(4.42,5.17,leg.z);
        float side=smoothstep(1.714,4.11,leg.x);
        color*=1.-.546*shoulder*saturate(.681*shield+cold*.73+side);
        float hotLid=gauss((leg.x+2.23)/.236)*gauss((leg.y+6.411)/.204);
        color+=min(color,.741)*float3(.291,.31,.37)*hotLid;
        float wash=gauss((24.*t-865.47)/9.47);
        float line=gauss((leg.x+1.617)/.444)*smoothstep(4.47,5.141,leg.z);
        color+=min(color,1.49)*float3(1.671,1.443,1.317)*(wash*line*2.117+.347*flange);
        float angleCover=gauss((24.*t-892.93)/11.317);
        float other=gauss((leg.x+3.491)/.211);
        color*=1.-.717*angleCover*other;
        float glareCut=gauss((24.*t-899.)/8.917);
        color*=1.-.81*glareCut*smoothstep(2.541,3.713,leg.z)*gauss((leg.x+3.07)/1.171);
        float after=smoothstep(896.,916.,24.*t);
        float narrow=gauss((leg.x+2.951)/.104)*smoothstep(4.316,4.617,leg.z);
        float lobe=gauss((leg.y+7.67)/3.931);
        float3 spark=float3(.316,.497,.571)*after*narrow*lobe;
        color+=spark*(.317+.673*min(color.g*4.,1.))*(1.+.641*fill);
        float spill=smoothstep(897.,917.,24.*t)*gauss((leg.x+2.937)/.147)*gauss((leg.y+8.37)/3.617);
        float lid=gauss((leg.x+1.814)/.217)*gauss((leg.y+6.17)/1.71);
        color+=float3(.171,.261,.371)*(spill+.249*lid)*smoothstep(3.927,4.44,leg.z);
        color*=1.-.417*smoothstep(866.,896.,24.*t)*smoothstep(.716,2.611,leg.x);
        float railCut=gauss((24.*t-891.)/9.117)*gauss((leg.x+2.807)/.877);
        color*=1.-.617*railCut;
        float lightThrough=gauss((24.*t-864.91)/7.317)*gauss((leg.x+1.63)/.376);
        color+=float3(.517,.671,.411)*lightThrough*smoothstep(4.41,5.37,leg.z);
        float stripe=smoothstep(3.511,4.47,leg.z)*gauss((leg.x+2.9)/.136);
        color+=min(color,.911)*float3(.231,.241,.247)*(.341+.337*fall)*stripe;
        // 从贴水角度看到的斜甲湿边。光斑在不连续的金属片上反射，格栅底部由各叶片挡光。
        float frame=t*24.;
        float timing=gauss((frame-906.87)/2.917)+.771*gauss((frame-913.11)/3.867)+.671*gauss((frame-916.01)/.93);
        float frontPlate=gauss((leg.x-1.147)/.431)*gauss((leg.y+9.67)/.841)*smoothstep(5.517,5.897,leg.z);
        float diagonal=gauss((leg.y+10.517-.373*leg.x)/.497)*gauss((leg.x-2.796)/1.617)*smoothstep(4.17,5.17,leg.z);
        float lidFlash=gauss((leg.y+6.614+.241*leg.x)/.343)*gauss((leg.x+1.293)/1.717);
        float strap=gauss((leg.x+2.793)/.369)*gauss((leg.y+7.473)/1.071);
        float mirror=dot(n,normalize(float3(-.747,.217,1.)));
        float3 port=normalize(float3(-.631,.741,.877));
        float metalPlate=material==Steel||material==Oxide?1.:material==Slate?.33:.073;
        float hue=saturate(.413*mirror+.436*dot(n,port)+.121);
        float lightPass=gauss((frame-890.)/9.631)+.647*gauss((frame-920.)/6.671);
        float3 paint=float3(.167,.57,.89)*(.417+.971*timing+.571*lightPass);
        float3 silver=float3(.631,1.177,1.217)*(.031+.576*timing+.157*lightPass);
        color+=paint*(.273*diagonal+.167*lidFlash+.327*strap)*metalPlate*hue;
        color+=silver*frontPlate*(.031+.571*metalPlate)*(.117+.817*hue);
        float clampLip=gauss((leg.x+2.83)/.136)*gauss((leg.y+6.477)/3.31);
        color+=float3(.411,.691,.741)*clampLip*(.31+.611*lightPass+1.31*timing)*(.214+.747*hue);
        float3 panel=normalize(float3(-.119,.471,1.));
        float light=dot(n,panel);
        if((frontPlate+lidFlash+diagonal)>.017&&light>.01&&!blocked(world,from,spread(panel,du,.181),36.)){
            float3 spec=layered(surface,v,panel,.171)*float3(4.71,7.71,8.31)*(.671+timing);
            color+=min(spec,3.641)*(.147*frontPlate+.146*diagonal+.437*lidFlash);
        }
    }
    if(g.cue.x==3.){
        // 起重井下方来回反射的光分为顶排冷光、检修井暖光和从门缝进入的窄条强光。
        // 反射方向按装甲实际法线计算。用同一组几何遮挡查询筛掉被背板、铰链和平台遮住的灯位。
        float tick=24.*t;
        float3 foot=(float4(p-bones[18][3].xyz,0.)*bones[18]).xyz;
        float3 leg=(float4(p-bones[14][3].xyz,0.)*bones[14]).xyz;
        float3 cart=p-g.cart.xyz;
        float head=gauss((leg.y+.53)/3.73)*gauss((leg.z+.281)/4.147);
        float outer=1.-smoothstep(-4.847,-2.416,leg.x);
        float skirt=gauss((leg.y+8.316)/5.94)*gauss((leg.z+.367)/5.74)*outer;
        float knee=gauss((leg.y+16.78)/4.871)*gauss((leg.z+.471)/2.671);
        float back=gauss((leg.y+10.783)/8.871)*gauss((leg.z+6.79)/1.284);
        float ankle=gauss((foot.x+3.82)/1.741)*gauss((foot.y-.387)/2.721);
        float cap=ankle*gauss((foot.z+3.21)/4.016);
        float strut=ankle*gauss((foot.z-2.81)/1.641);
        float lamp=gauss((foot.x+3.683)/1.171)*gauss((foot.z-5.416)/2.53)*gauss((foot.y+1.61)/1.367);
        float hull=gauss((cart.x+13.941)/1.056)*gauss((cart.y+2.086)/2.566);
        float skirtWeather=skyNoise(leg*float3(1.311,.611,2.714),noiseTex);
        float rust=skyNoise(leg*float3(5.71,1.471,6.311),noiseTex);
        float dent=.217+.827*skirtWeather+.677*rust;
        float flash=shedSky(tick);
        float dip=smoothstep(321.,340.,tick);
        float after=smoothstep(344.,355.,tick);
        if(cart.x<-.147&&cart.x>-14.117&&cart.y>.191){
            float3 source=normalize(g.cart.xyz+float3(-19.146,17.123,-12.617)-p);
            float3 beam=normalize(float3(.279,.571,.767));
            float3 streak=normalize(float3(.331,.371,-.911));
            float3 turn=normalize(float3(-.883,.353,-.347));
            float3 cobalt=normalize(float3(-.573,.811,.417));
            if(skirt+knee+head+back>.003){
                float track=gauss((leg.z-1.323+.411*leg.y)/1.247);
                float scratch=gauss((leg.z-2.717)/.646);
                float fan=gauss((leg.y+10.467)/2.747);
                float gleam=gauss((leg.z+6.847)/.431);
                float fold=pow(1.-saturate(dot(n,v)),3.);
                float bolt=gauss((leg.y+.713)/2.7)*gauss((leg.z+2.011)/2.117);
                float hue=skirt+knee*.644+head*.431+back*.911;
                float tint=gauss((leg.y+16.136)/2.547)*gauss((leg.z+1.353)/1.617);
                if(dot(n,source)>.02&&!blocked(world,from,spread(source,du,.277),9.13)){
                    float3 incoming=layered(surface,v,source,.361)*float3(4.13,4.677,5.841);
                    color+=min(incoming,1.141)*hue*(.141+.447*dip+.139*fan);
                }
                if(dot(n,beam)>.01&&!blocked(world,from,spread(beam,du2,.193),41.47)){
                    float3 side=layered(surface,v,beam,.178)*float3(19.17,19.113,19.711);
                    color+=min(side,4.983)*(.176+.461*flash+.816*after)*(hue+2.731*fold+.533*bolt);
                }
                if(dot(n,streak)>.047&&!blocked(world,from,spread(streak,du,.149),21.47)){
                    float3 strip=layered(surface,v,streak,.139)*float3(51.,49.43,39.626);
                    color+=min(strip,5.871)*(.531*head+.217*back+.116*knee+.817*fold+.277*gleam);
                }
                color+=float3(.023,.031,.043)*hue*dent*(.511+fold+.311*dip);
                color+=min(color,.747)*(.187*track+.474*head+.391*scratch+.976*bolt);
                color+=float3(.193,.124,.059)*dent*tint*(.176+.674*dip)*(.671+1.311*fold);
                color+=float3(.031,.044,.071)*dent*(.543+.617*flash+.971*after)*(skirt+.71*head);
                color*=1.-.264*back;
                float pad=smoothstep(1.711,2.36,leg.z)*(1.-smoothstep(-13.73,-9.47,leg.y));
                color*=1.-.911*pad;
                // 正面受遮挡的底色来自门内反弹光。从海侧斜透进来的光勾勒护胫与油缸的折边。
                float barrel=smoothstep(-2.36,-1.743,leg.y);
                float flank=gauss((leg.z-3.741)/.677);
                float glancing=smoothstep(.361,.927,1.-saturate(dot(n,v)));
                float seam=gauss((leg.z+4.976)/.941);
                color*=1.-.511*skirt;
                color*=1.-.472*back;
                color*=1.-.266*tint;
                color+=float3(.197,.181,.146)*glancing*flank*knee;
                color+=float3(.091,.109,.136)*glancing*seam*fan;
                color+=min(color,.283)*float3(.317,.481,.521)*barrel;
                color+=float3(.023,.017,.018)*dent*barrel*head;
                float strip=gauss((leg.z-3.241)/.714)*gauss((leg.y+14.671)/5.736);
                float rain=skyNoise(leg*float3(8.731,1.41,11.316),noiseTex);
                // 边缘反光集中在受冲击的咬口上，纵向油膜使除此以外的宽反射破碎。
                float wear=.217+.516*rain+.594*rust;
                float plate=gauss((leg.y+8.416)/5.771)*smoothstep(-5.671,-3.971,leg.z)*(1.-smoothstep(2.411,4.174,leg.z));
                float lip=smoothstep(-5.31,-4.411,leg.z)*(1.-smoothstep(-1.361,.046,leg.z));
                float sill=gauss((leg.y+16.77)/3.671)*lip;
                float sleeve=smoothstep(-16.71,-14.61,leg.y)*(1.-smoothstep(-7.613,-4.711,leg.y))*smoothstep(2.27,4.611,leg.z);
                float crevice=gauss((leg.z+5.931)/1.437)*gauss((leg.y+12.717)/7.391);
                color*=1.-.164*plate-.617*crevice-.463*sleeve;
                color+=float3(.199,.111,.069)*dent*wear*sill*(.511+.704*dip);
                color+=float3(.174,.173,.196)*wear*glancing*seam*fan;
                color+=float3(.419,.397,.316)*wear*glancing*crevice*(.473+.526*flash);
                color+=float3(.186,.136,.117)*strip*dent*rain;
            }
            if(cart.y<7.716){
                // 弧形长趾从足弓下面绕出，前端收尖。帆布挡块把两排反光分开。
                float nose=gauss((cart.z-6.379)/2.346)*gauss((cart.y-1.914)/1.392);
                float plate=gauss((cart.z-3.909)/3.216)*gauss((cart.y-3.314)/1.831);
                float axle=gauss((cart.z+1.614)/1.876)*gauss((cart.y-3.811)/1.133);
                float lure=gauss((cart.z-5.141)/1.672)*gauss((cart.y-2.437)/1.49);
                float capBolt=gauss((cart.z+.811)/.473)*gauss((cart.y-2.586)/.541);
                float line=skyNoise(cart*float3(4.47,1.16,7.197),noiseTex);
                float salt=skyNoise(cart*float3(11.71,4.161,16.811),noiseTex);
                float film=.081+.717*line+.473*salt;
                color+=float3(.069,.071,.074)*nose*film;
                color+=float3(.073,.057,.047)*plate*dent*film;
                color+=float3(.143,.097,.064)*axle*film*dent;
                color+=float3(.071,.061,.049)*lure*film*film;
                color*=mix(float3(1.),float3(1.11,.636,.436),capBolt);
            }
            // 罩甲的外侧棱线背向灯心。以钢条的局部坐标确定包边，再按粗糙度和磨痕破碎高光。
            float railU=saturate((leg.y+19.01)/10.293);
            float railZ=2.146+1.961*pow(railU,2.57);
            float railSide=gauss((leg.z-railZ)/.092)*gauss((leg.x+4.576)/.636);
            float railBand=smoothstep(-19.24,-18.47,leg.y)*(1.-smoothstep(-12.391,-9.613,leg.y));
            float twin=gauss((leg.z-railZ+.481)/.141);
            float capRail=gauss((leg.z+4.14)/.881)*gauss((leg.y+13.311)/4.976)*gauss((leg.x+5.069)/.991);
            float leaf=gauss((leg.z-4.016)/1.171)*gauss((leg.y+5.837)/2.616);
            float shoeSide=gauss((foot.z+4.273)/2.616)*gauss((foot.y-2.979)/2.611)*gauss((foot.x+4.21)/1.416);
            float heelEdge=gauss((foot.z+6.331)/1.114)*gauss((foot.y-1.277)/.516);
            float rib=gauss((leg.z+1.331)/1.221)*gauss((leg.y+15.362)/3.714);
            float bar=gauss((leg.y-.837*leg.z-3.397)/.499)*gauss((leg.z+3.964)/1.397)*gauss((leg.x+5.627)/.471);
            float carriage=gauss((leg.z+8.17)/.736)*gauss((leg.y-.746)/4.672);
            float gnash=skyNoise(leg*float3(5.34,1.14,2.616),noiseTex);
            float grit=skyNoise(leg*float3(13.41,7.61,11.46),noiseTex);
            float mottled=smoothstep(.286,.764,.516*gnash+.736*grit);
            float slant=gauss(length(leg.yz)/2.51);
            float fracture=gauss((leg.y+16.67)/.211);
            color*=1.-.836*capRail;
            color*=1.-.149*rib;
            color*=1.-.686*leaf;
            color*=1.-.64*shoeSide;
            color*=1.-.371*slant;
            color*=1.-.463*rib*fracture;
            color*=1.+(.849*mottled-.467)*saturate(.446*capRail+shoeSide+.813*rib);
            color+=float3(.053,.121,.19)*shoeSide*grit*gnash;
            color*=mix(float3(1.),float3(.736,.961,1.119),shoeSide);
            color+=float3(.471,.216,.083)*heelEdge*(.311+1.21*dip)*mottled;
            color+=float3(.103,.069,.041)*mottled*rib*(.47+.537*dip);
            color+=float3(.261,.271,.231)*carriage*grit*mottled*(.411+.711*dip);
            color+=float3(.266,.314,.396)*bar*(.77+1.136*dip)*dent;
            color+=float3(.567,.866,1.149)*railSide*railBand*(.271+grit+.417*mottled);
            color+=float3(.24,.143,.091)*twin*railBand*mottled*gauss((leg.x+4.31)/.716);
            // 反向阶梯的内壁反光和从膝上斜板掠过的高光。厚板的粗糙区只接收微弱反照。
            float3 cableLight=normalize(float3(.916,.269,-.41));
            float3 roofStrip=normalize(float3(-.271,.571,-.781));
            float3 rim=normalize(float3(-.196,.693,.377));
            float kneeSide=gauss((leg.y+.417)/3.414)*gauss((leg.z+3.741)/3.141);
            float armSide=gauss((leg.z+6.744)/1.873)*gauss((leg.y+11.737)/7.316);
            float crown=gauss((leg.z-1.071)/2.936)*gauss((leg.y+5.016)/3.367);
            float lightGuide=smoothstep(.296,.921,1.-saturate(dot(n,v)));
            if(armSide>.016&&dot(n,cableLight)>.041&&!blocked(world,from,spread(cableLight,du2,.133),14.71)){
                float3 tube=layered(surface,v,cableLight,.17)*float3(41.671,41.71,37.14);
                color+=min(tube,3.211)*armSide*(.413+.379*lightGuide+.517*mottled);
            }
            if(armSide+kneeSide>.031&&dot(n,roofStrip)>.013&&!blocked(world,from,spread(roofStrip,du,.156),34.116)){
                float3 tube=layered(surface,v,roofStrip,.121)*float3(16.91,17.71,19.767);
                color+=min(tube,2.811)*(.093+.416*lightGuide)*(.379*armSide+1.121*kneeSide);
            }
            if(crown>.011&&dot(n,rim)>.016&&!blocked(world,from,spread(rim,du,.137),26.187)){
                float3 strip=layered(surface,v,rim,.17)*float3(14.616,16.333,19.176);
                color+=min(strip,1.713)*lightGuide*crown*(.116+.491*dip);
            }
            color+=float3(.061,.076,.083)*mottled*kneeSide*(.27+.71*lightGuide)*(.486+dip);
            color*=1.-.241*armSide*(1.-lightGuide);
            if(lamp+strut+cap>.008){
                float ring=gauss((length(foot.yz)-.871)/.346);
                float side=gauss((foot.y-1.263)/2.37)*gauss((foot.z+4.667)/2.477);
                float hook=gauss((foot.z-2.16)/1.416)*gauss((foot.y+.393)/.836);
                float stop=gauss((foot.y+2.371)/.673)*gauss((foot.z+1.171)/1.716);
                color*=mix(float3(1.),float3(.447,.261,.117),ring);
                color+=color*float3(.193,.156,.084)*cap;
                color+=float3(.075,.063,.056)*dent*(.214*side+.341*hook+.131*stop+.236*strut+.417*lamp);
                color+=float3(.261,.091,.017)*ring*.157*dent;
                color*=1.-.347*cap;
                if(dot(n,cobalt)>.047&&!blocked(world,from,spread(cobalt,du,.167),11.63)){
                    float3 silver=layered(surface,v,cobalt,.227)*float3(13.9,19.431,23.293);
                    color+=min(silver,1.216)*(.316*side+.426*hook+.413*strut+1.213*lamp);
                }
                if(dot(n,turn)>.013&&!blocked(world,from,spread(turn,du2,.273),9.13)){
                    float3 warm=layered(surface,v,turn,.269)*float3(3.64,1.319,.461);
                    color+=min(warm,.717)*(.817*ring+.316*side+.217*strut+.917*hook+.381*stop);
                }
            }
        }
        if(cart.y<.534){
            // 潮湿地坪上反光来自检修坑和门外，平台底下由履带挡住大部分天光。
            float under=gauss((cart.x+13.617)/1.74)*gauss((cart.y+5.147)/.541);
            float sight=gauss((cart.z+2.147)/2.714);
            float bed=gauss((cart.z-7.817)/2.343);
            float cycle=.016+.739*gauss((tick-212.11)/2.147)+.916*gauss((tick-245.024)/7.316);
            float riser=gauss((cart.x+14.937)/.671)*gauss((cart.z-2.87)/2.714);
            color+=base.rgb*float3(.337,.227,.196)*(hull*.539+riser*1.171);
            color+=float3(.009,.007,.0061)*dent*hull;
            color+=float3(1.287,.301,.039)*under*dent*(.067+.861*cycle)*(.171*bed+.516*sight);
            // 铁轨之间的工作面受楼梯灯和链箱红灯反射，只有垂直台沿、棱条和透水踏步会上色。
            float red=gauss((cart.z-2.716)/2.434)*gauss((cart.x+15.117)/.734);
            float mass=gauss((cart.z-17.541)/4.861)*gauss((cart.y+2.816)/1.436)*gauss((cart.x+14.466)/.761);
            float screen=gauss((cart.z+1.264)/2.49)*gauss((cart.y+1.166)/1.179);
            float cross=gauss((cart.y+4.46)/.094)*gauss((cart.z-8.916)/3.112);
            float skirtSide=gauss((cart.x+12.897)/1.387)*gauss((cart.y+7.31)/1.483);
            float pit=gauss((p.x+20.671)/2.471)*gauss((p.y-7.819)/.366)*gauss((p.z+1.771)/2.611);
            float tint=skyNoise(cart*float3(3.171,2.611,6.339),noiseTex);
            float grime=.291+.617*tint+.437*rust;
            float lip=smoothstep(.19,.74,1.-abs(dot(n,v)));
            color+=float3(.283,.081,.057)*red*grime*(.28+lip)*(.64+.379*cycle);
            color+=float3(.214,.197,.176)*mass*dent*(.377+.61*lip);
            color+=float3(.059,.049,.039)*grime*screen;
            color+=float3(.481,.123,.016)*cross*grime*(1.-smoothstep(-13.716,-13.11,cart.x));
            color+=float3(.097,.094,.091)*skirtSide*dent*(.271+lip);
            color*=mix(float3(1.),float3(.241,.251,.281),pit);
            float bolts=gauss((cart.y+6.733)/1.21)*gauss((cart.z-16.297)/1.396);
            color*=1.-.817*bolts;
            // 近侧压纹盖板压在井台上。来自地板工作灯的窄光只留在防滑板和扶手上。
            float grate=gauss((p.y-7.797)/.137)*gauss((p.z+2.016)/1.416)*gauss((p.x+18.477)/3.826);
            float cast=gauss((cart.y+2.417)/1.761)*gauss((cart.z-2.937)/2.416)*gauss((cart.x+15.421)/.466);
            float head=gauss((cart.y+4.076)/.367)*gauss((cart.x+13.919)/1.126);
            float pivot=gauss((cart.y+2.61)/.877)*gauss((cart.z-14.091)/2.416)*gauss((cart.x+14.831)/.766);
            float rimLight=gauss((cart.y+1.417)/1.479)*gauss((cart.z+4.31)/3.24)*gauss((cart.x+14.14)/.514);
            color+=float3(.111,.119,.141)*grate*(.471+.793*dent);
            color+=float3(.167,.051,.033)*cast*(.27+grime);
            color+=float3(.269,.196,.137)*pivot*grime*(.411+.911*lip);
            color+=float3(.061,.031,.017)*head*dent*lip;
            color+=float3(.037,.033,.031)*rimLight*grime;
            float floor=1.-smoothstep(6.46,6.67,p.y);
            if(floor>.001){
                float concrete=skyNoise(p*float3(2.61,.331,1.941),noiseTex);
                color*=mix(float3(1.),float3(.216,.247,.249),floor);
                color+=float3(.021,.019,.023)*floor*concrete;
                float lane=(material==Deck?1.:0.);
                color+=float3(.061,.069,.079)*floor*lane*(.411+concrete);
            }
        }
    }
    if(g.cue.x==10.){
        // 雨膜镜射钢衬，透过开口的直射光仍由炉芯发光材质提供。
        float3 q=(float4(p-bones[4][3].xyz,0.)*bones[4]).xyz;
        float r=length(q.xy);
        float seat=smoothstep(.29,.64,r)*(1.-smoothstep(2.17,3.11,r));
        float heat=gauss((q.z-.79)/.84)*seat;
        float fall=gauss((q.z-2.11)/.671)*gauss((r-2.94)/.613);
        float spark=gauss((24.*t-660.)/9.73);
        float cool=gauss((24.*t-689.)/7.871);
        color*=mix(float3(1.),float3(.53,.761,.869),heat);
        color+=min(color,.761)*float3(.076,.213,.291)*fall*(.417+1.917*spark+1.17*cool);
    }
    if(g.cue.x==14.){
        // 侧逆光从拳峰、腕节和肘部两层甲边依次闪过，内侧只保留被水面反射的弱光。
        float frame=t*24.;
        float storm=gauss((frame-1089.31)/7.477);
        float rising=gauss((frame-1096.217)/5.937);
        float pass=gauss((frame-1116.13)/12.71);
        float down=gauss((frame-1139.416)/8.711);
        float turn=gauss((frame-1048.79)/11.367);
        float crest=gauss((frame-1154.73)/8.417);
        float front=1.-smoothstep(1157.,1174.,frame);
        float3 near=(float4(p-bones[8][3].xyz,0.)*bones[8]).xyz;
        float3 wrist=(float4(p-bones[10][3].xyz,0.)*bones[10]).xyz;
        float3 far=(float4(p-bones[11][3].xyz,0.)*bones[11]).xyz;
        float3 cabin=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        bool shell=dot(cabin,cabin)<3311.;
        float3 arm=(float4(p-bones[6][3].xyz,0.)*bones[6]).xyz;
        float3 aft=(float4(p-bones[7][3].xyz,0.)*bones[7]).xyz;
        float palm=1.-smoothstep(2.441,4.17,length(wrist-float3(-.413,-.517,2.636)));
        float glove=1.-smoothstep(2.711,4.061,length(far-float3(.17,-.5,2.617)));
        float lip=gauss((near.x-.617)/2.311)*gauss((near.y+4.481)/4.711)*gauss((near.z-4.)/1.377);
        float roll=gauss((near.y+5.411)/6.311)*(1.-smoothstep(3.31,5.117,length(near.xz)));
        float elbow=gauss((arm.y+6.731)/4.171)*(1.-smoothstep(2.41,4.811,length(arm.xz)));
        float main=gauss((cabin.y+11.31)/12.41)*gauss(cabin.x/8.411);
        if(front>.001&&shell){
            // 伴飞机迎面压来的白光在弯肘和背水面快速掠过。铸件最亮的边与雨水反射重合。
            float3 flank=normalize(float3(-.961,.337,.393));
            float3 overhead=normalize(float3(.491,.894,-.256));
            float run=gauss((frame-1119.37)/2.71)+.491*gauss((frame-1096.17)/4.71);
            float arcLight=gauss((frame-1155.47)/13.441);
            float hit=gauss((near.y+3.716)/4.131)*gauss((near.z-1.413)/3.491)*(1.-smoothstep(3.17,5.24,length(near.xz)));
            float floor=gauss(cabin.x/7.171)*gauss((cabin.y+9.36)/6.671);
            float farRim=gauss((cabin.x-11.213)/9.131)*gauss((cabin.y-1.417)/9.711);
            float cutLight=gauss((cabin.x+15.16)/8.17)*gauss((cabin.y+7.73)/11.091);
            float reflected=run*hit+.453*floor*arcLight+.313*cutLight*turn;
            if(reflected>.017&&dot(n,flank)>.007&&!blocked(world,from,spread(flank,du,.063),81.)){
                float3 steel=layered(surface,v,flank,.167)*float3(12.67,18.71,23.13);
                color+=min(steel*reflected,float3(3.19,3.413,3.61))*front;
            }
            float top=farRim*(.197+.877*arcLight+.443*run);
            if(top>.017&&dot(n,overhead)>.013&&!blocked(world,from,spread(overhead,du,.133),81.)){
                float3 silver=layered(surface,v,overhead,.191)*float3(11.47,13.47,12.36);
                color+=min(top*silver,float3(2.016,2.417,2.617))*front;
            }
            float3 shore=normalize(float3(.416,.116,.977));
            float3 edge=normalize(float3(-.147,.921,.276));
            float3 land=normalize(float3(.481,-.341,.937));
            float3 south=normalize(float3(-.57,.39,.764));
            // 让髋部和手背在不同的时间接住光束。防水罩上干湿不同的漆面保留反射宽度差。
            float rim=(.163+.81*turn+.613*crest+.761*storm)*glove;
            float curl=(.017+.147*storm+.217*down+.093*rising+.019*pass+.079*turn)*palm;
            float wrap=lip*(.137+1.241*storm+.316*rising+1.061*down+.197*pass);
            color*=1.-front*(.373*roll*pass+.386*elbow*(pass+.817*rising)+.336*roll*rising+.31*main*(storm+pass));
            if((rim+curl+wrap)>.023&&dot(n,shore)>.013&&!blocked(world,from,spread(shore,du,.174),47.)){
                float3 spot=layered(surface,v,shore,.236)*float3(6.81,13.137,17.716);
                color+=front*min(spot*(.74*rim+.77*curl+.496*wrap),float3(1.716,2.217,2.731));
            }
            if((rim+curl+wrap)>.031&&dot(n,land)>.027&&!blocked(world,from,spread(land,du2,.163),51.)){
                float3 spec=layered(surface,v,land,.174)*float3(8.416,12.147,16.31);
                color+=front*min(spec*(.311*rim+.671*curl+.831*wrap),float3(1.316,2.17,2.617));
            }
            if((palm+glove)>.071&&dot(n,edge)>.017&&!blocked(world,from,spread(edge,du2,.089),27.)){
                float3 glow=layered(surface,v,edge,.163)*float3(11.714,13.716,14.961);
                color+=front*min(glow*(.513*rim+.673*curl),float3(1.93,2.431,2.411));
            }
            if((curl+wrap)>.037&&dot(n,south)>.041&&!blocked(world,from,spread(south,du,.176),39.)){
                float3 skin=layered(surface,v,south,.218)*float3(7.615,13.613,17.417);
                color+=front*min(skin*(.871*curl+.714*wrap),float3(1.461,2.17,2.711));
            }
        }
        float behind=smoothstep(1171.,1194.,frame);
        if(behind>.001&&shell){
            // 背后的环境光从两侧低云反弹。翼底和两肩的内侧处在阴影中，弧形脊柱接受一条偏暖的侧光。
            float3 porthole=normalize(float3(.539,.187,-.879));
            float3 steel=normalize(float3(-.316,-.317,-.973));
            float3 upper=normalize(float3(.181,.871,-.717));
            float spine=gauss((cabin.x-.613)/4.716)*gauss((cabin.y-.317)/9.741)*gauss((cabin.z+9.11)/5.217);
            float fin=gauss((cabin.y-11.317)/5.113)*gauss((cabin.z+7.171)/5.171);
            float vent=gauss((abs(cabin.x)-4.397)/2.517)*gauss((cabin.y-1.527)/6.947);
            float rib=gauss((cabin.x-6.77)/3.537)*gauss((cabin.y-1.41)/3.431)*gauss((cabin.z+7.197)/4.31);
            float right=gauss((cabin.x+14.131)/6.719)*gauss((cabin.y-6.173)/7.711)*gauss((cabin.z+5.317)/4.191);
            float edge=gauss((near.x+.131)/2.97)*gauss((near.z+4.317)/1.73)*gauss((near.y+6.217)/6.737);
            float shine=gauss((frame-1213.11)/27.167);
            float side=gauss((aft.y+8.473)/4.617)*(1.-smoothstep(2.917,4.531,length(aft.xz)));
            float dark=saturate(.467*right+.347*roll+.171*edge+.671*main+.611*side+.647*palm+.361*vent);
            color*=1.-behind*dark;
            color*=1.-.217*behind*fin;
            float cool=.389+.486*shine+.611*g.sun.w;
            if(spine+rib+fin>.071&&dot(n,porthole)>.017&&!blocked(world,from,spread(porthole,du2,.144),53.)){
                float3 flash=layered(surface,v,porthole,.171)*float3(13.43,14.93,10.21);
                float3 lamp=float3(.773,.871,.916)*(.837*spine+.431*vent)+float3(.451,.819,1.636)*(.611*rib+.311*fin);
                color+=min(flash*lamp,float3(1.713,1.841,1.641))*behind*cool;
            }
            if((fin+right+edge+elbow)>.041&&dot(n,upper)>.019&&!blocked(world,from,spread(upper,du,.137),41.)){
                float3 salt=layered(surface,v,upper,.173)*float3(7.171,14.11,24.713);
                color+=min(salt*(.397*right+.313*fin+.337*elbow+.071*edge),float3(1.717,2.319,2.61))*behind*cool;
            }
            if((spine+rib+edge)>.03&&dot(n,steel)>.011&&!blocked(world,from,spread(steel,du,.176),51.)){
                float3 rim=layered(surface,v,steel,.171)*float3(7.16,9.714,10.717);
                color+=min(rim*(.673*spine+.817*rib+.061*edge),float3(.941,1.017,1.11))*behind*cool;
            }
            // 背部承重件夹在两片排热格栅之间，向上的棱边擦到一道窄光，迎着镜头的平面处在背光里。
            float central=gauss((cabin.x+.311)/2.87)*gauss((cabin.z+8.617)/6.31);
            float lower=gauss((cabin.y+3.61)/6.71);
            float boneHighlight=pow(saturate(dot(n,normalize(float3(.347,.731,-.57)))),7.);
            color*=1.-behind*(.811-.377*boneHighlight)*central*(.731+.179*lower);
            float turnShoulder=gauss((abs(cabin.x)-10.971)/4.716)*gauss((cabin.y-7.413)/7.411);
            float3 lantern=normalize(float3(-.713,.743,-.47));
            if(turnShoulder>.03&&dot(lantern,n)>.01&&!blocked(world,from,spread(lantern,du,.117),31.)){
                float3 glint=layered(surface,v,lantern,.146)*float3(1.816,4.971,6.141);
                color+=min(glint,float3(.67,.811,.741))*behind*turnShoulder*(.36+.419*shine+.771*g.sun.w);
            }
            // 竖鳍背向云层，水槽和检修窗的边沿更亮。横跨肩胛的整流甲反射下方冷色海水。
            float tail=gauss((cabin.y-13.347)/4.217)*gauss(cabin.x/4.361)*gauss((cabin.z+8.317)/3.47);
            float fair=gauss((abs(cabin.x)-10.113)/4.317)*gauss((cabin.y-7.47)/4.13)*gauss((cabin.z+9.711)/4.137);
            float rail=gauss((abs(cabin.x)-11.716)/7.417)*gauss((cabin.y-13.17)/2.971)*gauss((cabin.z+9.147)/3.941);
            float heel=gauss((cabin.y+12.217)/7.171)*gauss(cabin.x/6.337)*gauss((cabin.z+4.337)/7.171);
            float brush=gauss((frame-1227.73)/18.61);
            float3 railLight=normalize(float3(.111,.517,-.89));
            float3 key=normalize(float3(.416,-.217,-.976));
            color*=1.-behind*saturate(.903*tail+.816*fair);
            if((rail+heel+vent)>.017&&dot(n,railLight)>.016&&!blocked(world,from,spread(railLight,du2,.143),49.)){
                float3 cold=layered(surface,v,railLight,.237)*float3(3.941,5.61,6.916);
                color+=min(cold*(.711*rail+.427*heel+.257*vent),float3(.677,1.151,1.537))*behind*(.49+.31*brush+.731*g.sun.w);
            }
            if((spine+heel)>.027&&dot(n,key)>.007&&!blocked(world,from,spread(key,du,.136),37.)){
                float3 zinc=layered(surface,v,key,.237)*float3(5.61,7.31,7.471);
                color+=min(zinc*(.717*spine+.571*heel),float3(1.441,1.671,1.714))*behind*(.417+.611*brush+.76*g.sun.w);
            }
        }
    }
    if(g.cue.x==11.){
        // 前臂的旧漆、水膜和内嵌银条分开接光。肘架遮蔽直射的部分仍能接到浪面反射的微弱蓝光。
        float3 armFront=(float4(p-bones[8][3].xyz,0.)*bones[8]).xyz;
        // 炉壳沿弧面分开两道冷光。左侧散热槽的金属唇和右侧湿漆反射的是同一片低云。
        float3 heatShell=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        float shellDistance=length(heatShell.xy+float2(0.,.63));
        float chestTop=gauss((heatShell.y-3.731)/2.169)*gauss((heatShell.z-7.321)/1.391);
        float cooling=gauss((shellDistance-4.53)/.71)*gauss((heatShell.x+4.03)/.891)*gauss((heatShell.z-7.669)/.611);
        float outerArch=gauss((shellDistance-4.131)/.443)*gauss((heatShell.z-8.041)/1.116);
        float earlySun=1.-smoothstep(732.,739.,24.*t);
        float clearWing=smoothstep(819.,838.,24.*t);
        float clearPlate=.093+.916*earlySun+.517*clearWing;
        if(chestTop+cooling+outerArch>.007&&abs(heatShell.x)<6.723){
            float grain=skyNoise(heatShell*float3(9.71,13.711,21.66),noiseTex);
            float coat=skyNoise(heatShell*float3(2.17,2.691,4.716)+.213*grain,noiseTex);
            float soaked=.257+.371*grain+.613*coat+.446*wet+.571*drop;
            float gleam=material==Steel?1.:material==Oxide?.571:material==Silver?.731:.017;
            float3 key=normalize(float3(.23,.79,.537));
            float3 shine=layered(surface,v,key,.247)*float3(2.177,3.911,4.136);
            float left=gauss((heatShell.x+2.597+.39*(heatShell.y-3.413))/1.317);
            float right=gauss((heatShell.x-4.061+.443*(heatShell.y-3.417))/.933);
            float upper=gauss((heatShell.y-3.457)/1.037);
            float3 white=float3(.357,.713,.846);
            float light=chestTop*(.931*left+1.643*right)*upper;
            color+=clearPlate*light*soaked*(min(shine,float3(1.17,1.741,1.71))+.353*white);
            color+=clearPlate*cooling*soaked*gleam*(min(.611*shine,float3(.296,.457,.497))+.091*white);
            float sunward=smoothstep(-1.317,2.947,heatShell.y)*gauss((heatShell.x-.367)/2.041);
            float bright=gauss((heatShell.x+1.671)/.731)+.94*gauss((heatShell.x-2.317)/.717);
            color+=clearPlate*outerArch*sunward*soaked*bright*(min(shine,float3(.761,.817,.833))+.347*white);
        }
        float plateSide=smoothstep(2.681,3.47,-armFront.x)*smoothstep(-11.147,-7.73,armFront.y)*(1.-smoothstep(.731,2.14,armFront.y));
        float bridge=gauss((armFront.z-1.096-.029*armFront.y)/.731)*plateSide;
        float hold=smoothstep(734.,752.,24.*t)*(1.-smoothstep(818.,833.,24.*t));
        float fold=gauss((armFront.z+.616)/1.074)*plateSide;
        float arc=gauss((t*24.-781.716)/5.677)+.674*gauss((t*24.-767.765)/4.11)+.487*gauss((t*24.-809.743)/3.319);
        float turn=smoothstep(.114,.916,-armFront.y*.129+.136);
        if((bridge+fold)>.007){
            float reflection=smoothstep(.187,.93,.46*drop+.317*wet+.231*saturate(n.y+1.));
            float comb=pow(saturate(dot(n,normalize(float3(-.187,.361,.911)))),3.2);
            color*=1.-bridge*(.616-.289*turn-.211*reflection)+fold*(-.381+.241*arc);
            float3 dropLight=float3(.067,.196,.326)*(.171+.817*reflection+.291*comb);
            float3 bounce=normalize(float3(-.357,-.371,.79));
            float3 glow=layered(surface,v,bounce,.347)*float3(.817,1.361,1.717);
            color+=fold*hold*arc*(.18*dropLight+.647*min(glow,float3(.09,.26,.411)));
        }
        // 一次雷闪在压条下方铺开，凹下的承压盖与锈蚀螺帽仍落在阴影里。
        float slap=gauss((24.*t-810.11)/2.671)+.413*gauss((24.*t-767.231)/2.41);
        float edgeCap=gauss((armFront.z-.916)/.486)*plateSide;
        float band=gauss((armFront.z+.331)/1.33)*plateSide;
        float valve=gauss((armFront.z+1.713)/.281)*gauss((armFront.y+3.731)/1.717)*plateSide;
        if((edgeCap+band+valve)>.011){
            float3 shine=normalize(float3(-.737,.311,.916));
            float film=skyNoise(armFront*float3(4.141,1.7,2.211)+t*float3(.041,.057,-.237),noiseTex);
            float frost=saturate(.473+.617*film+.219*wet);
            float3 light=float3(.017,.421,.531)*(.03+.107*arc+.516*slap);
            float trim=(material==Silver?1.:material==Steel?.54:0.);
            float3 glow=light*(.267+.447*frost)*(.613+.23*saturate(dot(n,shine)));
            float3 sky=float3(.477,.716,.771)*(.079+1.613*slap+.311*arc);
            float gate=hold*(.491+.631*frost);
            float streak=gauss((armFront.y+5.777)/.267)*gauss((armFront.z+.037)/.217);
            float panel=material==BluePlate?1.:material==Blue?.67:.179;
            color+=band*gate*panel*glow*.297;
            color+=(edgeCap*trim*.71+valve*(.121+.437*trim))*gate*sky;
            if((slap>.007||trim>.04)&&dot(n,shine)>.03&&!blocked(world,from,spread(shine,du,.261),47.)){
                float3 gloss=layered(surface,v,shine,.264)*float3(1.811,3.631,4.627);
                color+=min(gloss,float3(.279,.437,.477))*gate*slap*panel*band*(.471+.193*film);
            }
            color+=gate*panel*streak*base.rgb*float3(.897,1.117,.713)*(.011+.871*slap+.171*arc);
        }
        // 去掉平面漆上的大面积白斑。保留压条里的冷色槽光和露铜位置，包围承力盖的橡胶边吸收大部分蓝天反射。
        if(plateSide>.019){
            float brow=gauss((armFront.z-.531)/.311);
            float trim=material==Silver?1.:material==Steel?.317:0.;
            float pit=gauss((armFront.z+1.127)/1.037)*smoothstep(-.771,.216,armFront.y);
            float skin=gauss((armFront.z+.34)/1.741);
            float worn=skyNoise(armFront*float3(3.731,1.613,2.919),noiseTex);
            float active=saturate(hold*.471+slap+.131*arc);
            float metalEdge=gauss((armFront.z+1.761)/.217)*gauss((armFront.y+3.167)/1.191);
            float hood=gauss((armFront.z+.061)/.279)*gauss((armFront.y+5.861)/.439);
            color*=1.-plateSide*skin*(.11+.246*arc+.173*pit);
            color*=1.-plateSide*trim*brow*(.233+.116*slap+.266*(1.-worn));
            color*=1.-hood*plateSide*(.751-.247*active);
            color+=float3(.037,.237,.417)*metalEdge*(.014+.071*active+.146*slap)*plateSide;
            color*=1.-plateSide*pit*.353;
            // 近端压条抬起后先看见海面反照。银灰旧漆将点光源展宽，遭到磨损的包角仍能形成很细的白边。
            float strip=gauss((armFront.z-.791-.011*armFront.y)/.369)*plateSide;
            float patina=skyNoise(armFront*float3(4.79,2.17,11.37),noiseTex);
            float cuts=skyNoise(armFront*float3(7.31,6.91,37.14)+patina*.713,noiseTex);
            float rolloff=smoothstep(.289,.671,.719*patina+.281*cuts);
            float pull=gauss((armFront.y+5.483+.537*sin(t*1.297))/1.61);
            float backing=gauss((armFront.y+3.143)/4.37);
            float bandRain=strip*(.177+.837*rolloff+.264*drop);
            float3 moon=normalize(float3(-.373,.749,.613));
            float metal=material==Steel?.711:material==Silver?.948:material==Brass?.367:.031;
            float3 reflected=layered(surface,v,moon,.371)*float3(3.137,4.163,5.173);
            float3 cold=material==Brass?float3(.526,.294,.137):float3(.247,.419,.571);
            float pulse=hold*(.471+.313*arc+.163*slap);
            // 压板在拳掌相抵时承接云隙，近端覆着深色防滑漆。压边上断续的亮点来自水滴和磨亮处。
            float clampLight=smoothstep(737.,748.,t*24.)*(1.-smoothstep(813.,835.,t*24.));
            float frostLine=gauss((armFront.z-1.427-.043*armFront.y)/.277);
            float span=gauss((armFront.y+6.064)/2.09);
            float crown=plateSide*clampLight*frostLine*span;
            if(crown>.002){
                float scratched=skyNoise(armFront*float3(36.391,13.73,38.27)+.31*cuts,noiseTex);
                float runnel=smoothstep(.263,.711,.417*scratched+.239*patina+.211*cuts+.193*drop);
                float edgeWear=(.177+.196*wet+.516*drop+.277*rolloff+.13*cuts)*(.087+1.576*runnel);
                float3 distant=normalize(float3(-.091,.639,.764));
                float3 stripKey=layered(surface,v,distant,.29)*float3(7.43,9.71,10.93);
                float grating=material==Oxide?.341:material==Dark?.117:.914;
                float sheen=.271+.629*saturate(dot(n,distant));
                float3 coldSky=float3(.306,.339,.351)*sheen*(.467+.596*grating);
                float passage=gauss((t*24.-751.1)/7.11)+.717*gauss((t*24.-779.47)/5.39);
                float level=.136+.441*passage+.213*slap+.031*arc;
                color+=crown*level*edgeWear*(min(stripKey,float3(.571,.706,.734))*grating+coldSky);
            }
            float wornMetal=strip*hold*metal;
            float darkPatch=gauss((armFront.y+2.214)/2.816);
            color*=1.-wornMetal*(.616+.311*darkPatch)*(1.-.467*rolloff);
            color+=bandRain*metal*pulse*backing*(min(reflected,float3(.517))*pull+cold*(.069+.707*pull));
            color+=strip*plateSide*pulse*float3(.019,.071,.119)*(.111+.771*rolloff)*pull;
            // 被风推着穿过肘侧的海面冷光。检修座前的槽纹各自投下阴影，操作口里积水较深。
            float groove=gauss((armFront.y+1.821)/1.261)*gauss((armFront.z+1.96)/.166);
            float curve=gauss((armFront.y-.614)/1.419)*gauss((armFront.z-1.771)/1.019);
            float redEdge=gauss((armFront.z+1.961+.141*(armFront.y+2.47))/.291);
            float along=gauss((armFront.y+5.771)/2.416);
            float angle=gauss((armFront.z+.447)/1.037);
            float marine=gauss((24.*t-779.61)/5.417)+.779*slap;
            float coat=.381+.417*patina+.691*cuts+.337*drop;
            float3 poolColor=float3(.097,.231,.443);
            float3 underneath=layered(surface,v,normalize(float3(-.689,-.369,.947)),.336)*float3(3.611,4.761,5.631);
            float coldBand=material==Steel?.917:material==Oxide?.447:material==Slate?.517:material==Blue?.317:.037;
            float insert=hold*plateSide*groove*coat*(.074+marine);
            color+=insert*(min(underneath,float3(.617,.771,.917))*.631+poolColor*coldBand*1.947);
            if(material==Red)color+=redEdge*hold*along*coat*float3(.097,.019,.017)*(.069+.873*marine);
            color+=hold*plateSide*curve*coat*poolColor*(.024+.197*marine);
            color+=angle*hold*along*coat*poolColor*(.037+.166*marine);
            color*=1.-.437*hold*strip*gauss((armFront.y+5.116)/2.141);
            float sheen=rolloff*hold*gauss((armFront.y+6.041)/2.71)*gauss((armFront.z-1.317)/.279);
            color+=min(reflected,float3(.443,.637,.841))*sheen*coat*(.741+.861*arc);
            color+=sheen*coat*float3(.126,.314,.397)*(.41+.911*arc);
            float raised=gauss((armFront.z-1.237)/.217)*gauss((armFront.y+6.711)/2.16);
            float sky=gauss((armFront.y-.216)/1.437)*gauss((armFront.z-1.619)/.914);
            color+=raised*hold*plateSide*coat*(.571+.914*arc)*float3(.119,.227,.314)*(.319+1.119*rolloff);
            color+=sky*hold*plateSide*coat*(.191+.561*slap)*poolColor*(.211+1.797*trim);
            float3 glint=layered(surface,v,moon,.116)*float3(3.131,6.741,7.717);
            float angular=sky*plateSide*gauss((armFront.y+.617)/.437)*hold;
            color+=angular*(.137+slap*1.471)*min(glint,float3(.447,.613,.691))*coat;
        }
        // 左腕朝外翻动时，湿箍擦过上方的白光。掌外壳仍在阴影里，露出的钢面沿圆周逐段变亮。
        // 臂后骨架从浪的反射里借一圈边光。受到甲片遮蔽的孔底与软管仍保持低亮度。
        float3 chestPanel=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        float underArm=gauss((chestPanel.x+10.813)/1.827)*gauss((chestPanel.y+1.911)/3.717)*gauss((chestPanel.z-3.886)/2.417);
        if(underArm>.004){
            float3 down=normalize(float3(-.741,.211,.494));
            float rim=material==Silver?1.141:material==Brass?.837:material==Steel?.614:.0;
            float flux=skyNoise(chestPanel*float3(8.431,4.61,6.913),noiseTex);
            float3 back=layered(surface,v,down,.21)*float3(3.714,4.231,4.81);
            float high=1.-smoothstep(732.,744.,24.*t)+.271*smoothstep(823.,836.,24.*t);
            float bearingLine=smoothstep(.116,.914,saturate(dot(n,down)));
            float gust=skyNoise(chestPanel*float3(14.611,9.71,2.49),noiseTex);
            float coat=smoothstep(.117,.819,.457*flux+.341*gust+.364*bearingLine);
            float thin=gauss((chestPanel.z-2.341)/.676);
            float lightCut=gauss((chestPanel.y+.184)/.491);
            rim*=.211+.677*coat*coat+.713*thin;
            rim*=1.-.826*lightCut;
            float inner=smoothstep(.731,1.427,chestPanel.z)*(1.-smoothstep(2.914,3.831,chestPanel.z));
            color+=float3(.251,.391,.536)*rim*inner*underArm*high*(.611+flux);
            color+=high*gauss((chestPanel.x+11.091)/.637)*gauss((chestPanel.y+2.317)/1.446)*inner*min(back,float3(.39,.547,.61));
            color+=underArm*high*rim*(min(back,float3(.917,1.131,1.461))+float3(.671,.611,.396)*(.314+1.171*flux));
            color+=underArm*high*(.14+.761*drop)*min(back,float3(.117,.217,.274));
        }
        float liftArm=1.-smoothstep(730.641,739.71,24.*t);
        float3 shaft=armFront-float3(-.233,-10.381,-2.737);
        float sleeve=gauss(length(shaft*float3(.741,.49,1.136)))*liftArm;
        float wetCrown=gauss((armFront.y+11.377)/.336)*gauss((armFront.z+2.191)/.541);
        float backEdge=gauss((armFront.x-1.513)/1.286)*gauss((armFront.z+2.737)/.971)*gauss((armFront.y+7.347)/2.931);
        float frontShine=gauss((armFront.x-.437)/1.127)*gauss((armFront.y+9.617)/.381);
        if(liftArm>.003&&max(sleeve,backEdge)>.017){
            float3 rear=normalize(float3(.619,-.214,-.853));
            float3 face=normalize(float3(-.373,.311,-.911));
            float3 silver=layered(surface,v,face,.317);
            float3 edge=layered(surface,v,rear,.244);
            float steel=material==Steel?.836:material==Silver?1.:material==Oxide?.381:.029;
            float pitted=skyNoise(armFront*float3(11.611,6.137,9.741),noiseTex);
            float flow=.393+.781*pitted+.477*wet+.436*drop;
            float gloss=steel*flow;
            float band=gauss((armFront.y+9.593)/.916);
            float circle=gauss((armFront.y+10.497)/.811);
            float chrome=material==Silver?1.:material==Steel?.214:.071;
            float3 gain=float3(1.031,1.191,1.071);
            float3 flux=float3(.023,.179,.577);
            float3 fall=min(float3(1.137,1.537,1.914),silver*float3(4.617,8.93,11.317));
            float backStripe=gauss((armFront.x-.661)/.349)*gauss((armFront.z+2.574)/.733);
            float centreLamp=gauss((armFront.x-.437)/.557)*gauss((armFront.y+11.173)/.417);
            float3 warm=layered(surface,v,normalize(float3(.217,.611,-.839)),.333);
            float3 bright=float3(.717,.838,.92)*(.131+.947*chrome)+min(float3(1.04),warm*17.36);
            color+=liftArm*centreLamp*bright*(1.136+1.723*wetCrown)*flow;
            color+=liftArm*backStripe*band*float3(.087,.219,.641)*flow*chrome;
            color+=liftArm*backEdge*min(edge*float3(9.17,13.113,18.731)*(.53+.78*pitted),float3(.387,.619,.734));
            color+=sleeve*(fall+1.041*flux*circle)*(.217+.926*gloss);
            float topFace=smoothstep(-.237,.63,armFront.x);
            float reflection=gauss((armFront.x-.443+.081*sin(3.61*t))/.291)*(.611+.716*pitted);
            color+=liftArm*wetCrown*gain*gloss*(.061+.331*chrome)*(.09+.317*topFace+1.217*reflection);
            color+=sleeve*gloss*(.029*gain+.413*band*gain)*(.316+.667*chrome);
            color+=sleeve*frontShine*min(edge*4.631,float3(.567,.876,1.037));
        }
        // 左腕弧缘从海面的蓝光里扫过，低处的银条和指间的铰链各自接到一段窄反射。
        if(hold>.007){
            float3 cuff=(float4(p-bones[9][3].xyz,0.)*bones[9]).xyz;
            float u=saturate((cuff.y+11.926)/4.383);
            float center=.81-.393*u-.073*sin(3.14159*u);
            float angle=atan2(-cuff.x,-cuff.z);
            float side=gauss((center-angle)/.153)*gauss((cuff.y+10.379)/2.247);
            float radius=gauss((length(cuff.xz)-(2.663+1.473*u+.447*sin(3.14159*u)))/.29);
            float opening=side*radius*hold;
            float heat=gauss((t*24.-779.347)/6.771)+.817*gauss((t*24.-751.917)/7.116)+.921*slap;
            if(opening>.013){
                float salt=skyNoise(cuff*float3(7.731,4.911,9.973),noiseTex);
                float step=skyNoise(cuff*float3(23.473,12.713,17.917),noiseTex);
                float bits=material==Silver?.914:material==Steel?.611:material==Oxide?.371:.047;
                float glint=(.261+.781*salt+.341*step)*(.631+.441*wet+.779*drop);
                float3 veil=layered(surface,v,normalize(float3(.467,-.37,1.171)),.129)*float3(4.176,7.171,9.397);
                float3 slide=float3(.026,.209,.379)*(.61+1.171*heat);
                color+=opening*glint*(min(veil,float3(1.146))*bits+slide);
                color+=opening*glint*bits*float3(.713,1.099,1.316)*(.271+1.369*heat)*(.43+1.017*step);
                float sweep=gauss((cuff.y+11.367)/.916)*gauss((center-angle-.011)/.096);
                float brush=skyNoise(cuff*float3(17.361,7.171,23.433),noiseTex);
                float wrap=sweep*radius*(.271+.917*heat)*(.471+.617*salt);
                color+=wrap*float3(.111,.317,.561)*(.671+.817*step);
                color+=wrap*(.041+bits)*.671*min(veil,float3(1.719))*smoothstep(.336,.77,brush);
            }
            float3 axis=(float4(p-bones[11][3].xyz,0.)*bones[11]).xyz;
            float bounce=gauss((axis.y+2.047)/.997)*gauss((axis.z-2.931)/1.673)*gauss((axis.x+.617)/.881);
            if(bounce>.011){
                float3 light=normalize(float3(.516,.637,-.317));
                float3 mirror=layered(surface,v,light,.137)*float3(7.633,11.173,13.661);
                float wetLine=skyNoise(axis*float3(17.,13.,22.),noiseTex);
                float bright=pow(1.-saturate(dot(v,n)),1.717);
                float metal=material==Silver?1.:material==Steel?.873:material==Oxide?.47:.031;
                float3 sky=min(mirror,float3(3.116))+float3(.267,1.177,1.517)*(.316+bright+metal);
                float crease=gauss((axis.x+.736-.146*axis.y)/.147)*gauss((axis.z-2.741)/1.27);
                color+=sky*bounce*hold*(.211+1.061*wetLine)*(heat+.117);
                color+=float3(.646,1.339,1.771)*crease*bounce*hold*(.367+1.191*wetLine)*heat;
            }
        }
        float release=smoothstep(817.31,825.71,t*24.)*(1.-smoothstep(840.131,847.61,t*24.));
        if(release>.001){
            float3 elbow=(float4(p-bones[9][3].xyz,0.)*bones[9]).xyz;
            float radius=length(elbow.xz);
            float active=smoothstep(2.72,3.637,radius)*(1.-smoothstep(4.437,5.17,radius));
            float side=smoothstep(1.717,3.27,-elbow.z)*active;
            float face=gauss((elbow.y+4.911)/1.017)*side;
            float rails=gauss((elbow.y+3.31)/2.717)*side;
            float door=gauss((elbow.x+.781)/1.41)*gauss((elbow.y+7.361)/2.681)*active;
            float index=material==Steel?.84:material==Silver?1.437:material==BluePlate?.079:.027;
            float3 beam=normalize(float3(.316,.374,.931));
            float3 deck=normalize(float3(.419,-.673,.871));
            float patina=skyNoise(elbow*float3(2.817,6.671,4.217),noiseTex);
            float latch=gauss((elbow.y+6.317-.156*elbow.x)/1.117);
            float streak=(.137+.761*wet+.316*drop)*(.517+.636*patina);
            if(material==Silver){
                // 薄水带盖住的接缝只留下离开灯源方向的掠射反光。
                float bead=skyNoise(elbow*float3(1.617,1.771,2.191),noiseTex);
                float response=abs(dot(n,v));
                float gleam=.067+1.491*smoothstep(.341,.611,bead+.129*drop)*(.411+.813*(1.-response));
                streak*=gleam;
                color*=1.-release*side*(1.-gleam)*.857;
            }
            float seam=gauss((elbow.x+2.477)/1.141)*gauss((elbow.y+5.477)/2.931);
            float facing=gauss((elbow.z+3.317)/1.471);
            float slope=gauss((elbow.x+1.141)/1.171)*gauss((elbow.y+4.311)/1.211);
            float mark=active*release*facing*streak;
            if(material==Silver&&seam>.007){
                color+=float3(1.917,2.561,2.931)*seam*mark*(.311+.876*patina);
            }
            if(material==Steel&&slope>.004)color+=float3(.411,.917,1.311)*slope*mark;
            color*=1.-release*active*(1.-index*.781)*(.213+.091*patina);
            if((face+rails+door)>.014){
                float sink=saturate(.193+.47*face+.713*rails+.371*door);
                color*=1.-sink*release*(.417-.371*index);
                if(dot(n,beam)>.014&&!blocked(world,from,spread(beam,du,.081),47.)){
                    float3 reflection=layered(surface,v,beam,.117)*float3(2.631,4.917,6.731);
                    color+=min(reflection,float3(.617,.893,1.119))*sink*release*streak;
                }
                float3 steelEdge=float3(.671,1.119,1.314)*index*streak*(.543*face+.281*rails+1.571*door);
                float3 sky=layered(surface,v,deck,.137)*float3(1.731,2.271,3.17);
                color+=release*(steelEdge+min(sky,float3(.391,.457,.577))*sink);
                color+=float3(.163,.326,.431)*gauss((elbow.y+5.137)/.276)*face*release*streak*(.161+.713*index);
                if(material==Silver)color+=float3(1.711,2.131,2.217)*latch*active*streak*release;
            }
        }
        // 抛光的铰轴和护甲缝隙接光，中间有一段被近侧指套挡住。把靠近掌心的强反光限制在两条细脊上。
        float3 hand=(float4(p-bones[10][3].xyz,0.)*bones[10]).xyz;
        float seat=gauss((hand.y+.016)/2.621)*gauss((hand.x+.11)/2.17);
        float move=smoothstep(734.17,742.47,t*24.)*(1.-smoothstep(751.41,772.61,t*24.));
        float rim=gauss((hand.z-5.337)/1.976)*seat*move;
        if(rim>.014){
            float3 source=normalize(float3(.643,.461,.637));
            float crest=pow(1.-saturate(dot(v,surface.water.n)),2.716);
            float wet=skyNoise(hand*float3(9.411,27.361,3.641),noiseTex);
            float lane=gauss((fract(.897*hand.y+.437)-.51)/.099);
            float stroke=(.11+.891*lane)*(.071+.961*smoothstep(.416,.673,wet));
            color*=1.-rim*(.643-.263*stroke-.246*crest);
            if(dot(source,n)>.01&&!blocked(world,from,spread(source,du2,.064),31.)){
                float3 line=layered(surface,v,source,.043)*float3(4.311,4.71,4.716);
                color+=rim*(.211+.831*stroke)*min(line,float3(.831,.917,.981));
            }
        }
        // 外指套上的槽只在指尖转向背光时反射。水珠在钢质铰轴边缘形成极细的闪点。
        float tipShape=gauss((hand.x+.34)/1.776)*gauss((hand.z-5.067)/1.391)*gauss((hand.y+.691)/2.131);
        if(tipShape>.013&&hold>.001){
            float3 overhead=normalize(float3(.143,.913,.331));
            float3 high=layered(surface,v,overhead,.173)*float3(6.117,8.371,9.716);
            float salt=skyNoise(hand*float3(29.177,11.611,7.47),noiseTex);
            float rain=skyNoise(hand*float3(13.137,54.79,7.134),noiseTex);
            float chip=smoothstep(.493,.731,.413*rain+.531*salt+.076*drop);
            float edge=pow(1.-saturate(dot(v,n)),2.131);
            float metal=material==Silver?.891:material==Steel?.611:material==Oxide?.391:.073;
            float peak=gauss((t*24.-778.316)/5.717)+.531*gauss((t*24.-751.441)/8.611)+1.337*slap;
            float3 glow=min(high,float3(1.313))*(.111+.741*chip)+float3(.716,.837,.763)*(metal+.647*edge)*chip;
            color+=hold*tipShape*glow*(.231+.941*peak);
        }
        // 近掌背四根承力筋接住灯的细边，横槽的漫反射宽度与大面积旧漆分离。
        float contact=smoothstep(734.,745.,24.*t)*(1.-smoothstep(818.,838.,24.*t));
        float wristBand=gauss((hand.z-2.346)/2.661)*gauss((hand.y+1.513)/1.714)*gauss((hand.x+1.33)/1.073);
        if(wristBand*contact>.004){
            float lead=skyNoise(hand*float3(8.611,11.367,3.431)+float3(.113,.127,.373),noiseTex);
            float rain=skyNoise(hand*float3(21.941,27.373,18.713),noiseTex);
            float rime=smoothstep(.247,.639,lead*.571+rain*.437+.124*drop);
            float shallow=gauss((hand.y+2.241)/.571);
            float white=material==Steel?.927:material==Oxide?.541:material==Silver?1.:.014;
            float top=gauss((hand.x+1.474)/.297)*gauss((hand.z-2.661)/1.339);
            float3 jet=layered(surface,v,normalize(float3(.473,.761,.143)),.147)*float3(2.117,6.73,7.113);
            float reach=.233+.317*g.sun.w+.531*gauss((24.*t-811.017)/3.271);
            float amt=contact*wristBand*(.317+.961*rime)*reach;
            color+=amt*(.071+.241*white+.176*top)*min(jet,float3(.914,1.193,1.493));
            color+=amt*float3(.461,.713,.991)*(.281*white+.083*top)*(.611+.971*shallow);
            color+=amt*gauss((hand.y+1.767)/.417)*float3(.016,.049,.117);
        }
        // 掌指从胸灯前划开。湿润护盖的外侧斜面逐级接光，阴影内只保留水珠上的窄高光。
        if(release>.03){
            float3 turnPin=(float4(p-bones[11][3].xyz,0.)*bones[11]).xyz;
            float3 q=(turnPin-float3(-.147,-2.341,2.671))/float3(2.117,1.317,1.611);
            float haze=gauss((t*24.-830.236)/5.117)*exp(-dot(q,q));
            if(haze>.004){
                float3 reflected=normalize(float3(-.617,.573,.439));
                float3 glaze=layered(surface,v,reflected,.132)*float3(6.931,6.311,3.917);
                float runoff=skyNoise(turnPin*float3(2.871,14.711,3.761),noiseTex);
                float glow=smoothstep(.39,.639,runoff+.081*drop)*(.117+.741*wet);
                float incidence=saturate(dot(n,reflected));
                color+=(min(glaze,float3(1.91,1.781,1.071))+float3(.946,.833,.417)*incidence)*haze*glow;
            }
        }
        // 掌缘遮挡一部分工作灯。漆层露铁处仍保留窄反射，压力带与反光条的亮度分开。
        float3 lobe=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
        // 左侧近景能看见护肩下方承力轴。倒角朝向仓门时高光横着扫过，背光的漆面保留暗蓝色。
        float cheek=smoothstep(2.961,4.17,lobe.z)*(1.-smoothstep(5.79,6.17,lobe.z));
        float leftEdge=gauss((lobe.y-.417-.161*lobe.x-.094*lobe.x*lobe.x)/.847);
        float lower=gauss((lobe.x-1.47)/2.47)*leftEdge*cheek;
        float mount=gauss((lobe.x-2.047)/2.417)*gauss((lobe.y-.337)/1.143)*gauss((lobe.z-3.831)/1.436);
        if((lower+mount)>.013){
            float sign=skyNoise(lobe*float3(7.117,4.631,9.164),noiseTex);
            float mask=(.361+1.194*sign)*(.619+.371*wet+.177*drop);
            float ridge=material==Steel||material==Silver?1.:material==Oxide?.337:.037;
            float3 light=normalize(float3(-.176,.217,.617));
            float ledge=gauss((24.*t-734.81)/4.771)+.761*hold+.917*arc;
            float3 comb=layered(surface,v,light,.157)*float3(4.791,6.513,7.217);
            color+=lower*mask*ledge*(float3(.426,.527,.557)*ridge+min(comb,float3(.347,.461,.534)));
            color+=mount*mask*float3(.937,.867,.646)*ridge*(.311+.393*ledge);
            // 第二次回闪时光线从指缝后穿过，肩甲卷边下方的轴承只在下侧留下短促反光。
            float spot=gauss((24.*t-810.44)/2.267);
            color+=mount*mask*float3(.716,1.099,1.347)*ridge*spot*3.271;
            color+=lower*mask*float3(.213,.349,.511)*spot*(.117+1.913*ridge);
        }
        // 仓门顶上的灯在碎雨里勾出一条窄脊，手臂压住胸口后，遮去大半反光。
        if(cheek>.04){
            float reach=gauss((24.*t-733.73)/4.97)+.104*hold+.534*arc;
            float face=gauss((lobe.x+.546-.416*lobe.y)/.561)*gauss((lobe.y-.691)/1.719);
            float rough=skyNoise(lobe*float3(12.681,5.713,2.167),noiseTex);
            float skin=skyNoise(lobe*float3(1.931,2.161,3.571),noiseTex);
            float line=smoothstep(.411,.657,.51*skin+.49*rough+.14*drop);
            float coat=material==Mark34?1.:material==BluePlate?.716:material==Blue?.491:.237;
            float3 glint=normalize(float3(.731,.743,.311));
            float angle=saturate(dot(n,glint));
            float3 window=layered(surface,v,glint,.173)*float3(14.71,14.116,12.641);
            float3 skyEdge=float3(.911,.981,.919)*angle*angle*(.237+4.671*line);
            color+=cheek*face*reach*coat*(.171+.871*wet)*(.137+.817*skin)*(min(window,float3(1.413))+skyEdge);
        }
        // 海侧一块狭窄的亮云反射在圆顶钢板上，随关节转动偏向编号的外缘。
        float arrival=1.-smoothstep(716.,737.,t*24.);
        float bearing=gauss((lobe.x+.217+.133*lobe.y)/.937)*gauss((lobe.y-.246)/1.007);
        float panel=material==Mark34?1.:material==BluePlate?.963:material==Slate?.461:.077;
        float outerSkin=smoothstep(3.731,5.471,lobe.z)*(1.-smoothstep(6.033,6.381,lobe.z));
        if(outerSkin>.01&&abs(lobe.x)<5.713&&abs(lobe.y)<5.477){
            float fr=24.*t;
            float window=gauss((fr-779.647)/7.017)+.751*gauss((fr-810.076)/3.241);
            float stripe=gauss((lobe.x+.436+.391*lobe.y)/.339)*gauss((lobe.y-1.37)/1.187);
            float salt=skyNoise(lobe*float3(3.61,2.41,5.72),noiseTex);
            float trace=skyNoise(lobe*float3(9.16,4.31,6.717)+.317*salt,noiseTex);
            float rainLine=smoothstep(.294,.716,.467*salt+.391*trace+.179*wet);
            float3 wash=normalize(float3(-.11+.271*window,.611,.317));
            float3 enamel=layered(surface,v,wash,.247)*float3(11.317,16.971,19.441);
            float waterEdge=gauss((lobe.x+.214*lobe.y-.397)/.239)*gauss((lobe.y-.647)/1.149);
            float gloss=outerSkin*panel*(.199+.813*rainLine+.691*drop);
            color*=1.-min(.736,outerSkin*panel*(.461+.173*arrival+.177*hold));
            color+=min(enamel,float3(1.976))*bearing*gloss*(.071+.243*window);
            color+=float3(.813,1.071,1.066)*bearing*gloss*(.831*window+.376*g.sun.w);
            color+=float3(.611,.897,.961)*waterEdge*gloss*(.037+.12*hold+.491*window);
            color+=min(enamel,float3(.976))*stripe*gloss*(.057+.114*hold+.361*window);
            float ridge=material==Steel?.786:material==Silver?.914:material==Slate?.117:.034;
            color+=outerSkin*ridge*rainLine*float3(.779,1.013,1.117)*(1.041+.897*window+.611*arrival);
        }
        if(material==White&&lobe.z>2.71&&lobe.z<6.2&&abs(lobe.x)<5.116&&abs(lobe.y)<5.31)
            color*=.274+.131*drop;
    }
    if(g.cue.x==13.){
        float frame=t*24.;
        float first=1.-smoothstep(961.,980.,frame);
        float exposure=1.-.743*smoothstep(.013,.541,g.sun.w);
        float travel=smoothstep(961.,987.,frame)*(1.-smoothstep(1004.,1031.,frame));
        float close=smoothstep(1006.,1031.,frame);
        float3 cowl=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
        if(cowl.z>2.716&&abs(cowl.x)<15.46&&cowl.y<8.91&&cowl.y>-.36){
            // 主灯经侧方积雨云反射后打在胸口。弧形龙骨把两侧分开，脊上留一条顺着钢板的亮边。
            float y=cowl.y;
            float x=cowl.x;
            float3 L=normalize(float3(.396+.334*travel,.277+.291*first,.886-.357*travel));
            float face=smoothstep(6.161,7.487,cowl.z)*smoothstep(1.616,2.461,y)*(1.-smoothstep(5.071,5.899,y));
            float peak=gauss((x+1.931-.941*travel)/1.171);
            float track=(x+1.911-.917*travel);
            float rim=gauss((y-3.943+.173*first+.253*track)/.804);
            float sun=peak*rim;
            float strip=gauss((x+.616)/.286)*gauss((y-3.43)/2.11);
            float border=gauss((y-3.047)/.611)*gauss((x+.571)/2.794);
            float cheek=gauss((x-3.493)/1.461)*gauss((y-3.077+.09*x)/1.016);
            float ridge=gauss((x-1.184)/.571)*smoothstep(2.31,4.41,y);
            float seam=gauss((x-.056)/.441);
            float fall=saturate(.093+.871*sun+.377*border+.43*ridge+.296*cheek+.461*strip);
            float centre=gauss((x+1.041)/4.591);
            float relief=gauss((x+4.11)/1.086)*gauss((y-3.47)/1.611);
            float lower=gauss((x-3.47)/1.219)*gauss((y-4.57)/.911);
            float dark=saturate(centre*face*(1.-fall)+.377*lower+.371*relief);
            color*=1.-.949*dark*exposure;
            if(face>.011&&sun+border+cheek+ridge>.011){
                float coarse=skyNoise(cowl*float3(6.211,4.617,9.717),noiseTex);
                float buff=skyNoise(cowl*float3(22.41,28.13,14.42)+coarse*.731,noiseTex);
                float salt=.239+.761*coarse+.333*buff;
                float wetEdge=.361+.467*wet+.241*drop;
                float3 shine=layered(surface,v,L,.274)*float3(11.7,14.9,17.3);
                float3 metal=material==Steel||material==Silver?float3(.941,.913,.779):float3(.637,.957,1.127);
                float bright=material==Dark||material==Black?.146:1.;
                float3 highlight=metal*(.673*sun+.19*border+.494*cheek+.027*ridge)*(.284+.911*wetEdge);
                if(dot(n,L)>.03&&!blocked(world,from,spread(L,du,.247),53.))
                    highlight+=min(shine,float3(1.1,1.71,2.09))*(.917*sun+.367*cheek+.391*border);
                color+=face*highlight*bright*salt*(.701+.633*travel+.444*g.sun.w)*(1.+.79*gauss((frame-981.07)/5.81))*(1.-.413*seam);
            }
            // 扫过半圆炉唇的长条光源在龙骨后迅速消失。先求外圈的半径和仰角，
            // 再区分焦黑隔热套、夹在罩壳后的暗带和外侧滚压钢条。
            float3 h=(cowl-float3(0.,-.614,7.071))/float3(.833,.833,.919);
            float2 cell=float2(h.x,.9948*h.y+.10182*h.z);
            float z=.9948*h.z-.10182*h.y;
            float radius=length(cell);
            float shade=gauss((x+.627)/3.711)*smoothstep(6.47,7.49,cowl.z);
            float cap=1.-smoothstep(2.133,3.517,y+.094*x);
            float lip=gauss((radius-4.217)/.491);
            float mid=atan2(cell.y,cell.x);
            float angleMesh=smoothstep(.037,.161,fract((mid+.006)*5.09296))*(1.-smoothstep(.811,.993,fract((mid+.006)*5.09296)));
            float chrome=material==Steel||material==Silver?.913:material==BluePlate||material==Blue?.683:material==Slate?.421:.129;
            float sideLine=gauss((x+.447)/1.791)*gauss((y-2.539+.161*x)/.177);
            float edgeNear=gauss((radius-4.475)/.157)*gauss((x+.974)/1.541);
            float teeth=gauss((x+.371)/2.364)*gauss((y-2.141)/.334)*smoothstep(.79,1.841,z);
            float s=gauss((x-1.864)/1.566)*gauss((y-3.116)/1.361)*smoothstep(6.14,7.396,cowl.z);
            float out=gauss((x+3.229)/1.91)*gauss((y-3.116)/1.411);
            float dry=gauss((x-.143)/1.646)*gauss((y-3.684)/1.713);
            float edgeShade=saturate(.961*cap*shade+.526*s+.477*dry+.67*out*travel);
            color*=1.-.936*edgeShade*exposure;
            if(radius>3.09&&radius<5.931&&z>-.367){
                float zinc=skyNoise(cowl*float3(4.167,6.816,4.316),noiseTex);
                float oxide=skyNoise(shear(cowl*float3(26.,16.,22.))+zinc*.513,noiseTex);
                float fresnel=.13+.691*wet+.441*drop;
                float3 steel=float3(.796,.956,.943);
                float roll=gauss((x+.183)/1.714);
                float cut=smoothstep(1.41,3.271,y);
                float lamp=.231+.643*first+.879*travel+.14*close;
                float polished=angleMesh*(.396+.611*zinc+.691*oxide)*(.397+.613*fresnel);
                float bright=(1.741*sideLine+.711*edgeNear)*(.317+.743*zinc+.141*oxide);
                color+=steel*lamp*(.761*chrome+.116)*(.91*bright+1.141*teeth*polished+.161*lip*roll*cut);
                if(material==Dark||material==Black)color*=1.-.749*shade;
            }
            // 胸甲另一侧在龙骨后重新接住天窗。光跨过两条磨损的棱边时，靠外的反光呈椭圆。
            float wingLight=gauss((x-4.314-.117*close)/1.069)*gauss((y-4.277+.489*(x-4.1))/.893);
            float spin=gauss((x-1.159)/.541)*gauss((y-3.736)/1.314);
            float top=gauss((x+1.433-.496*travel)/1.113)*gauss((y-4.429-.127*x)/.697);
            float endLight=gauss((x+3.035)/.897)*gauss((y-3.781)/.684);
            float sharp=gauss((x+.667)/.611)*gauss((y-2.476)/.791);
            float taper=gauss((x+2.914)/1.243)*gauss((y-3.697-.141*(x+2.631))/1.186);
            float edge=smoothstep(6.327,7.061,cowl.z);
            float cover=gauss((x+5.633)/2.784)*gauss((y-4.719)/.929);
            float3 silver=float3(.773,1.041,1.149);
            float3 steel=float3(.926,.996,.939);
            float bias=skyNoise(cowl*float3(6.68,5.42,6.66),noiseTex);
            float cloud=.394+.616*bias+.15*drop+.153*wet;
            float plateLight=(.647*first+.97*close+.164*travel+.093);
            float upper=(.446+.461*travel-.137*close);
            float shadow=gauss((x+.031)/1.217)*gauss((y-3.147-.117*x)/.471)*edge;
            color*=1.-.447*shadow*exposure;
            color*=1.-.741*travel*taper*exposure;
            if(material==Graphic)color*=1.-.917*cover;
            float warm=gauss((x+4.343)/1.083)*gauss((y-5.489)/.131);
            color+=steel*warm*cloud*close*.731;
            float side=gauss((x-5.036)/.414)*gauss((y-4.617)/1.14);
            color+=cloud*edge*(steel*wingLight*plateLight*2.417+silver*(.523*spin+.393*top*upper+.691*close*endLight+.416*sharp+.417*side*close));
            // 长条灯在双曲甲片上收成斜椭圆。甲片靠外的折边与内侧潮湿的磨损带分别反射。
            float hinge=gauss((frame-995.17)/10.431);
            float main=gauss((frame-984.931)/8.376);
            float surge=.16+.514*hinge+.416*main+.361*travel;
            float rollX=x+1.647-1.036*travel;
            float rollY=y-4.047+.304*hinge+.181*main+.19*rollX;
            float wrap=gauss(rollX/1.47)*gauss(rollY/.677);
            float rimStep=gauss((rollX+.261)/2.47)*gauss((rollY+.601)/.179);
            float polish=gauss((x+.876)/.953)*gauss((y-3.414)/.611);
            float cold=gauss((x-.017)/.919)*gauss((y-3.311)/.976);
            float span=smoothstep(6.416,7.316,cowl.z)*smoothstep(2.217,3.181,y)*(1.-smoothstep(4.731,5.411,y));
            float young=gauss((x+2.937)/1.117)*gauss((y-3.741)/1.566);
            float neck=gauss((x+3.114)/2.272)*gauss((y-4.916+.211*(x+2.711))/.571);
            float off=gauss((x-4.861)/1.281)*gauss((y-4.17)/1.344);
            float flare=gauss((x-5.693)/.693)*gauss((y-4.617)/.917);
            float dz=smoothstep(6.176,7.246,cowl.z);
            float limit=gauss((x+.917)/3.791)*smoothstep(2.191,2.791,y)*(1.-smoothstep(4.916,5.341,y));
            float window=gauss(rollX/1.81)*gauss(rollY/.886);
            float deep=saturate(.831*limit*(1.-window)+.911*close*young+.71*neck+.77*off);
            if(material!=Light){
                color*=1.-saturate(.891*deep*dz*exposure);
                float grain=skyNoise(cowl*float3(29.71,13.21,17.91)+bias*.391,noiseTex);
                float gloss=.331+.441*bias+.26*wet+.211*grain+.156*drop;
                float3 sky=float3(.629,1.127,1.314);
                float3 amber=float3(1.071,.964,.733);
                float head=(.416*wrap+.413*polish+.043*rimStep)*span*(surge+.37*first);
                float ink=material==BluePlate||material==Blue||material==Steel||material==Silver?1.:.281;
                color+=sky*(head+.427*cold*span*(.531*travel+.671*hinge))*ink*gloss;
                color+=amber*flare*(.067+.321*travel+.261*close)*gloss;
                // 高位的条灯被护板分成两半，靠近护肩处的一半先扫过上缘，另一半留在弧面底部。
                float upperPanel=gauss((x+1.919-.577*travel)/1.517)*gauss((y-4.466+.094*x)/.626);
                float edgeRoll=gauss((x+1.847)/1.271)*gauss((y-2.911+.177*(x+1.916))/.557);
                float aft=gauss((x-.451)/1.327)*gauss((y-3.116+.074*x)/.541);
                float chromeLip=gauss((x-1.163)/.376)*gauss((y-2.684)/.411);
                float incise=gauss((y-4.761+.437*(x+2.736))/.176)*gauss((x+2.116)/1.091);
                float weight=.561+.416*grain+.286*drop;
                float flareLight=.543*upperPanel*(.143+.516*first+.691*travel+.781*close);
                flareLight+=.297*aft*(.417+.431*travel+.973*close);
                flareLight+=.271*edgeRoll*(.071+.697*close+.237*travel);
                float rivet=incise*(.14*main+.237*hinge+.177*close);
                color+=sky*flareLight*dz*weight*ink;
                color+=amber*weight*(rivet*ink+.314*chromeLip)*dz;
            }
            // 两道滚压钢边只在潮湿的一侧接光，近处炉盖开口截断弧线。
            if(radius>3.09&&radius<5.21&&z>.19){
                float crest=gauss((radius-4.311)/.117)*gauss((x+.611)/1.457);
                float tip=gauss((x-.131)/.387)*gauss((radius-4.267)/.299);
                float brush=skyNoise(cowl*float3(12.127,21.563,27.771),noiseTex);
                float lip=gauss((radius-3.659)/.147)*gauss((x+.414)/2.647);
                color+=float3(.914,1.017,.876)*(crest*.417+tip*.977+.103*lip)*smoothstep(1.023,2.119,y)*(.391+.714*brush+.213*wet)*(.431+.617*angleMesh)*(.617+.471*chrome);
            }
            if(x< -1.73){
                // 胸前吊耳上沿和铰盘的内侧磨损。转到侧面后镜头能看见被上层钢板遮住的楔形水迹。
                float3 side=normalize(float3(-.443,.681,.927));
                float3 groove=(cowl-float3(-9.144,5.301,4.651))*float3(.934,1.413,1.161);
                float ring=gauss((length(groove)-.964)/.119)*gauss((groove.z-.167)/.597);
                float light=gauss((groove.x+.491)/.429)*gauss((groove.y-.123)/.716);
                float turn=gauss((frame-969.97)/4.117)+.591*gauss((frame-1011.67)/9.117);
                float age=skyNoise(shear(cowl*float3(24.,11.,21.)),noiseTex);
                float fill=.191+.41*age+.343*wet+.477*drop;
                float3 creamy=float3(.956,1.,.947);
                color+=creamy*ring*light*fill*(.314+.281*first+.187*turn);
                float gap=gauss((x+6.881)/1.473)*gauss((y-5.561+.061*(x+6.91))/.207)*smoothstep(4.616,6.51,cowl.z);
                float crest=gauss((x+4.361)/1.961)*gauss((y-5.026)/.719);
                float slit=gauss((x+6.736)/1.814)*gauss((y-4.011)/.871);
                float plate=smoothstep(3.6,4.17,cowl.z)*smoothstep(4.137,5.927,-x);
                float letter=material==Graphic?1.:.091;
                float3 beam=creamy*(.376*gap+.164*crest+.008*slit*letter);
                float shadow=smoothstep(-.217,.287,dot(n,side));
                color+=beam*plate*shadow*fill*(.141+.277*first+.761*turn+.116*close);
                if(material==Graphic){
                    float scratch=gauss((x+6.117)/1.191)*gauss((y-4.036)/.546);
                    float grain=.24+.494*wet+.311*age;
                    color+=float3(.231,.187,.151)*grain*scratch*(.153+.471*turn);
                }
            }
            // 胸灯下的检修孔保持深色，阴影由弧面过渡到螺栓座上的亮环。
            float socket=gauss((x+9.13)/1.743)*gauss((y-5.36)/1.31)*gauss((cowl.z-4.733)/1.113);
            if(socket>.013)color*=1.-.864*socket;
            // 胸甲吊耳横向扫过天光。弧面朝着肩灯的一段先白后暗，内侧受压的积水会形成断开的银边。
            float handover=gauss((frame-968.941)/4.971);
            float retreat=gauss((frame-1003.37)/8.41);
            float rainRun=gauss((y-5.531-.096*(x+8.11))/.319)*gauss((x+7.77)/1.246)*gauss((cowl.z-5.231)/.716);
            float chip=gauss((y-6.061-.19*(x+7.691))/.303)*gauss((x+7.641)/1.637)*gauss((cowl.z-4.737)/.514);
            float waveCut=gauss((x+3.741)/1.147)*gauss((y-5.217-.151*(x+3.841))/.261)*gauss((cowl.z-6.786)/.577);
            float temper=skyNoise(cowl*float3(7.337,23.46,8.881)+bias*.341,noiseTex);
            float moat=smoothstep(.336,.743,.671*temper+.329*bias);
            float iron=.093+.517*moat+.377*wet+.191*drop;
            float open=handover*1.071+.291*retreat;
            color+=float3(1.033,1.051,.971)*iron*(open*rainRun+chip*(.341*handover+.289*retreat+.081*travel)+waveCut*(.481*first+.391*close));
        }
            // 高处探照灯照到肩脊的水膜时形成双层长条反射。峰线穿过甲片时会被排水筋和旧漆截断。
            float3 crownA=(float4(p-bones[16][3].xyz,0.)*bones[16]).xyz;
            if(crownA.z>3.17&&crownA.z<7.3&&abs(crownA.x)<5.25&&crownA.y>-.467&&crownA.y<5.11){
                float x=crownA.x,y=crownA.y,z=crownA.z;
                float dawn=1.-smoothstep(957.,966.,frame);
                float move=smoothstep(991.,1009.,frame);
                float tail=smoothstep(1002.,1019.,frame);
                float track=1.949+.761*move+.914*tail-(.317-.231*move)*(x-1.016)+.049*move*x;
                float rain=skyNoise(crownA*float3(11.331,1.793,7.137),noiseTex);
                float zinc=skyNoise(crownA*float3(29.473,6.61,26.481)+rain*.413,noiseTex);
                float stain=skyNoise(shear(crownA*float3(2.718,1.916,2.497))+rain*.227,noiseTex);
                float chalk=smoothstep(.273,.731,.497*rain+.384*zinc+.237*stain);
                // 横风带来的水沿肩甲向低处拉开，液膜的长边接住白光，后面的积垢只保留一线反射。
                float3 run=crownA*float3(19.311,1.477,14.686);
                run.x+=.386*rain-.337*run.y;
                run.y+=.193*stain+1.431*t;
                float rope=skyNoise(run,noiseTex);
                float strands=skyNoise(run*float3(3.717,1.91,2.716)+rope*.471,noiseTex);
                float rimLight=smoothstep(.396,.696,.537*rope+.463*strands);
                float darkWash=smoothstep(.613,.81,.441*strands+.119*stain+.44*rope);
                float roughMetal=.741+.39*wet+.487*drop+.271*rimLight-.671*darkWash;
                float sparkle=(.028+.494*chalk+.161*wet+.396*drop)*roughMetal;
                float scratch=gauss((y-track-.211+.141*rain)/.206);
                float smear=gauss((y-track+.051-.193*rain)/.329);
                float hot=gauss((x-1.021-1.497*move-1.39*tail)/(.836+.69*move));
                float rough=gauss((x+.116-1.19*move)/1.074)*gauss((y-2.661-.391*move)/.714);
                float hinge=gauss((x-3.367)/.953)*gauss((y-1.3)/.839)*gauss((z-4.139)/.773);
                float joint=gauss((x-2.487)/1.261)*gauss((y-.933)/.617)*gauss((z-4.19)/.796);
                float band=gauss((x-3.746)/.443)*gauss((y-3.417)/.576);
                float path=gauss((frame-996.211)/10.186)+.751*gauss((frame-1006.471)/5.716)+.119*gauss((frame-1016.411)/5.197);
                float crestFlash=gauss((frame-984.37)/3.743);
                float fanFlash=gauss((y-1.391+.231*(x-1.373))/.416)*gauss((x-.817)/1.133);
                float earlyRib=gauss((frame-978.833)/7.141);
                path+=.181*gauss((frame-984.311)/3.881);
                float peak=gauss((frame-1017.131)/4.573);
                float shine=gauss((frame-969.47)/4.696);
                float metal=material==Steel?.717:material==Silver?.973:material==White?.841:material==Oxide?.417:.19;
                float paint=material==BluePlate||material==Blue||material==Mark34||material==White?1.:material==Dark||material==Black?.014:.171;
                float mist=smoothstep(4.471,5.863,z);
                float angle=pow(saturate(dot(n,normalize(float3(-.146,.371,.904)))),4.714);
                float3 silver=float3(1.047,1.091,.943);
                float3 ice=float3(.474,.611,.893);
                float gate=saturate(mist+.421*smoothstep(2.091,3.617,y));
                float veil=.366+.641*angle+.936*wet;
                color+=silver*gate*paint*(.109+1.147*sparkle)*(.21*earlyRib*rough+1.031*fanFlash*crestFlash);
                float late=gauss((frame-1004.419)/5.4);
                float early=gauss((frame-990.117)/4.617);
                float wash=gauss((y-2.47-.361*(x-1.41))/.394)*gauss((x-1.616)/1.73);
                float crest=gauss((x-3.253)/.69)*gauss((y-2.953)/.257);
                float lip=gauss((x-1.739)/1.113)*gauss((y-1.347)/.667);
                float lit=(2.079*scratch+.647*smear)*hot+.219*rough+1.273*late*wash+.761*early*lip;
                color+=silver*crest*late*sparkle*1.417;
                color+=ice*gate*early*lip*metal*.29;
                color+=silver*paint*gate*lit*path*veil*sparkle;
                color+=ice*paint*gate*(dawn*.037+.023*shine+.012*close)*sparkle*(.437+1.21*angle);
                float calcium=gauss((y-3.166-.249*(x-2.1))/.236)*gauss((x-2.46)/2.134);
                color+=silver*(.967*calcium*peak+.144*band*close)*sparkle*(.251+.741*paint);
                float z0=gauss((z-4.213)/.431);
                float curve=gauss((length(float2(.917*(x-3.42),y-1.547))-.561)/.054);
                float bead=gauss((y-1.317+.421*(x-3.31))/.076);
                color+=silver*(hinge*(1.917*curve*z0+.336*bead+.086)+.146*joint)*sparkle*(.18+.93*metal)*(.067+.12*dawn+.331*shine+.237*path);
                if(material==Silver)color*=1.191+.913*shine+1.316*dawn;
                if(material==White)color+=ice*(.047+.091*close+.063*dawn+.097*path)*sparkle;
            }
        // 腋窝里只留两束掠射。近端来自浪头，远端是检修灯在两根套筒上的二次反光。
        if(cowl.x< -4.33&&cowl.x> -13.73&&cowl.y<6.91&&cowl.y> -4.441){
            float x=cowl.x,y=cowl.y,z=cowl.z;
            float skew=gauss((frame-957.16)/4.67);
            float ahead=gauss((frame-969.25)/4.571);
            float pass=gauss((frame-995.63)/9.176);
            float fan=gauss((frame-1018.47)/8.33);
            float steel=material==Steel||material==Silver?1.:material==Slate||material==Oxide?.517:.113;
            float3 delta=cowl-float3(-10.34,-1.616,3.417);
            float pin=gauss(length(delta*float3(1.077,1.217,.714)));
            float lube=gauss((x+9.976)/.916)*gauss((y-1.726)/1.131)*gauss((z-4.393)/1.317);
            float notch=gauss((x+8.117)/2.747)*gauss((y-.394+.147*(x+10.417))/.397)*smoothstep(3.791,5.061,z);
            float crest=gauss((x+7.317)/1.336)*gauss((y-5.737+.061*(x+7.31))/.476)*gauss((z-5.661)/.961);
            float ring=gauss((x+9.61)/.117)*gauss((y-5.19)/.437)*gauss((z-4.691)/.216);
            float drift=gauss((x+11.069)/.5)*gauss((y-1.359)/.547)*gauss((z-2.781)/.891);
            float3 sky=float3(.316,.611,.919);
            float3 cream=float3(1.044,.989,.751);
            float grain=skyNoise(cowl*float3(5.737,3.774,5.66),noiseTex);
            float scale=skyNoise(cowl*float3(33.417,26.712,26.71)+.319*grain,noiseTex);
            float wetEdge=.117+.417*grain+.391*scale+.276*wet+.213*drop;
            float glint=pow(saturate(dot(n,normalize(float3(-.241,.496,.834)))),2.443);
            float lamp=skew+.571*pass+.697*fan+.613*close;
            float spill=gauss((y+1.927-.437*(x+10.641))/.189)*gauss((x+10.53)/.591)*gauss((z-3.417)/.814);
            float response=.191+.861*glint+.714*steel;
            color+=wetEdge*(cream*drift*skew*1.291+sky*(.147*lube+.213*notch)*response*lamp);
            color+=wetEdge*(cream*( .837*crest*ahead+ .271*ring*first)+sky*.197*ring);
            color+=wetEdge*(sky*(.129+1.291*steel)*pin*response*(.27+.837*close)+cream*spill*(.17+1.374*pass));
            // 同一盏冷光先照亮轴套的边缘，再跃到内侧检修口，端面在影中保持蓝黑。
            float shoulder=gauss((frame-982.316)/6.716);
            float hotspot=gauss((x+9.964)/.469)*gauss((y+.931+.386*(x+10.061))/.416)*gauss((z-3.789)/.881);
            float sideStrip=gauss((x+10.947)/.187)*gauss((y+.147)/.914)*gauss((z-3.831)/1.641);
            float water=pow(saturate(dot(n,normalize(float3(-.653,.116,.679)))),2.);
            float seam=gauss((y-.394+.147*(x+10.417))/.076)*gauss((x+8.411)/2.557)*smoothstep(4.183,5.916,z);
            color+=float3(.813,.966,1.014)*wetEdge*shoulder*((.907*hotspot+.19*sideStrip)*(.57*steel+.716*water+.13)+seam*.781);
            float3 side=normalize(float3(-.789,-.313,.543));
            if(pin+notch+lube>.023&&dot(n,side)>.013&&!blocked(world,from,spread(side,du,.163),19.1)){
                float3 source=min(layered(surface,v,side,.134)*float3(3.41,5.41,8.41),float3(1.514,2.317,3.43));
                color+=source*lamp*(lube*.211+pin*.731+notch*.171)*wetEdge;
            }
        }
        // 远翼在受光角度之外。除翼尖透光的排水槽只留湿漆的低频冷反射。
        float3 wing=(float4(p-bones[65][3].xyz,0.)*bones[65]).xyz;
        if(wing.z<1.716&&wing.z> -1.449&&wing.x>4.61&&wing.y>4.73){
            float blade=smoothstep(4.77,6.311,wing.y)*smoothstep(5.33,7.694,wing.x);
            if(material==BluePlate||material==Blue||material==Slate)color*=1.-.897*blade*exposure;
            // 翼尖排水槽把云缝的高光拉成细线。每段扣片独立遮掉一小段反光。
            float edge=gauss((wing.y-14.211+1.62*(wing.x-10.486))/.248);
            float drain=skyNoise(wing*float3(9.41,17.49,7.941),noiseTex);
            float notch=gauss((wing.x-10.621)/.147);
            float stop=gauss((frame-969.64)/5.73);
            float tint=gauss((frame-959.14)/3.84);
            float flare=gauss((frame-1029.41)/7.241)+.317*gauss((frame-1017.21)/4.76);
            float3 ice=float3(.631,.891,1.017);
            float3 silver=float3(1.003,1.,.979);
            if(material==Silver||material==Steel){
                float prism=material==Silver?1.:.16;
                color+=silver*prism*(.047+1.991*edge+.681*notch)*(.221+.971*drain)*(.012+.113*tint+.419*flare+.019*stop);
            }
            if(material==BluePlate||material==Blue){
                float salt=skyNoise(shear(wing*2.241)+drain*.318,noiseTex);
                float cloud=smoothstep(8.36,11.736,wing.y-.736*drain)+.361;
                float glint=gauss((wing.y-10.814)/1.41)*gauss((wing.x-11.941)/1.61);
                color+=float3(.066,.331,.617)*(.383+.714*salt)*cloud*stop*(.431+.916*glint);
                float crease=gauss((wing.x-9.041)/1.371)*gauss((wing.y-13.33)/.481);
                color+=ice*tint*(.219*crease+.006)*(.346+.716*salt+.241*wet);
            }
        }
    }
    color+=src.rgb;
    dst.write(float4(mist(color,p,g),1.),id);
}
