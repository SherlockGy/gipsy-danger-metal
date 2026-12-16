// 水雾在世界坐标中自平流。抱拳附近缩小网格，按帧分区以避免无效算力和前后场窜雾。
constant float3 fluidDim=float3(256,128,256);
struct Forcing { float4 time,origin,hit,axis,front,wind,sun; float4 body[28],prior[28]; };
// 求离当前网格最近的甲板或肢体，返回距离、表面速度与局部法线。
float obstacle(float3 p,constant Forcing& g,thread float3 &motion,thread float3 &normal){
    float d=60.;
    int region=int(g.time.w);
    if(region==1&&(p.x>5.||p.y>17.||p.z<62.||p.z>131.))return d;
    if((region==2||region==6)&&(abs(p.x)>31.||p.y>18.||p.z<13.||p.z>99.))return d;
    if(region>2&&abs(p.x)>35.)return d;
    int count=region==1?3:region==2?5:region==6?11:14;
    for(int j=0;j<count;j++){
        float4 a=g.body[2*j],b=g.body[2*j+1];
        float3 q=p-a.xyz,v=b.xyz-a.xyz;
        float f=saturate(dot(q,v)/max(.00001,dot(v,v)));
        float3 delta=q-v*f;
        float gap=length(delta)-mix(a.w,b.w,f);
        if(gap<d){
            d=gap;
            normal=delta/(length(delta)+.0001);
            float3 now=mix(a.xyz,b.xyz,f);
            float3 prior=mix(g.prior[2*j].xyz,g.prior[2*j+1].xyz,f);
            motion=clamp((now-prior)/g.time.y,-35.,35.);
        }
    }
    return d;
}
// 不同尺度的旋度场向浪峰和撞击源注入涡量。
float3 swirl(float3 p,float t){
    float3 v=p*float3(.351,.517,.404)+float3(2.15,-.76,2.77)*t;
    return float3(sin(v.y)+.681*cos(v.z),sin(v.z)+.631*cos(v.x),sin(v.x)+.814*cos(v.y));
}
kernel void stir(texture3d<float> src[[texture(0)]],texture3d<float,access::write> dst[[texture(1)]],texture3d<float,access::write> solid[[texture(2)]],constant Forcing& g[[buffer(0)]],uint3 i[[thread_position_in_grid]]){
    float t=g.time.x,dt=g.time.y;
    int section=int(g.time.w);
    float voxel=g.origin.w;
    float3 fluidSize=fluidDim*voxel;
    float3 uv=(float3(i)+.5)/fluidDim,p=g.origin.xyz+uv*fluidSize;
    float3 face=0.,motion=0.;
    float d=obstacle(p,g,motion,face);
    solid.write(float4(d),i);
    if(d<0.){
        dst.write(float4(0.),i);
        return;
    }
    float3 q=uv-.5*dt*src.sample(linearEdge,uv,level(0)).xyz/fluidSize;
    float3 old=uv-dt*src.sample(linearEdge,q,level(0)).xyz/fluidSize;
    float4 a=src.sample(linearEdge,old,level(0));
    float3 wind=g.wind.xyz;
    if(g.time.z<.1)a=float4(wind,0.);
    float3 vel=a.xyz;
    float rho=a.w;
    float moving=max(0.,dot(face,motion));
    float edge=1.-smoothstep(.013,2.537*voxel,d);
    if(section==6){
        // 破碎的浪唇卷起细沫。第一股飞水顺着浪身向外，第二股薄浪被第一股托起后砸到前景。
        Wake w=wakeSample(p.x,p.z,t);
        float height=p.y-w.crest;
        float age=t*24.-573.;
        float2 n=float2(-.6693,.743);
        float3 eddy=swirl(p*1.621,t*2.147)+.716*swirl(p*3.671,t*3.921)+.347*swirl(p*7.41,t*8.1);
        float2 rel=p.xz-n*w.horizontal;
        Wake v=wakeSample(rel.x,rel.y,t);
        float inflow=gauss((p.y-v.crest-.161)/.491)*w.weight;
        float spill=gauss((w.span-1.247)/.69)*gauss((p.y-w.head+.316)/.617);
        float white=(v.foam*inflow+.413*spill)*smoothstep(-3.,2.716,age);
        float wake=gauss((w.span-3.147)/1.124)*gauss((p.y-2.567)/.731)*smoothstep(11.,17.,age);
        float squeeze=smoothstep(9.,17.,age)*smoothstep(-.741,1.117,-w.across);
        float strength=saturate(white+.714*wake);
        float velocity=12.551+.28*age+1.61*eddy.x;
        float3 jet=float3(n.x*velocity,1.217+.847*eddy.y-1.781*wake,n.y*velocity)+eddy*2.137;
        vel+=dt*((wind-vel)*(.891-1.74*min(.413,rho))+eddy*(.941+5.837*saturate(rho)));
        vel=mix(vel,jet,saturate(dt*(7.144*w.weight*gauss((height+.21)/1.336)+41.627*strength)));
        vel.y-=dt*6.731*min(1.,rho);
        vel+=face*(moving-min(moving,dot(vel,face)))*edge*.816;
        float source=white*(11.677+6.431*squeeze)+wake*(3.677+3.871*squeeze);
        rho=rho*exp(-dt*(2.77+smoothstep(.93,2.641,rho)))+source*dt*max(.117,.69+.491*eddy.y-.194*eddy.z);
        rho*=smoothstep(-2.131,-.716,height);
        float3 bound=min(uv,1.-uv)*fluidSize;
        rho*=smoothstep(0.,2.,min(bound.x,bound.z));
        dst.write(float4(vel,min(rho,3.471)),i);
        return;
    }
    if(section==3){
        // 两掌间的薄层积水受到挤压，沿接触平面喷出。一部分碰到指节回卷，另一部分被风吹散。
        float age=t-g.hit.w;
        float3 diff=p-g.hit.xyz;
        float across=dot(diff,g.axis.xyz);
        float3 radial=diff-across*g.axis.xyz;
        float radius=length(radial);
        float3 direction=radial/(radius+.0001);
        float3 turbulence=swirl(p*2.81,t)+.456*swirl(p*6.841,t*1.136)+.283*swirl(p*14.37,t*1.94);
        float hit=gauss((age-.081)/.109);
        float sheet=gauss((radius-2.581)/.626)*gauss(across/1.174);
        float splash=sheet*hit*smoothstep(-.84,.694,direction.z+.38*direction.y-.391*direction.x);
        float thin=1.-smoothstep(.046,.684,d);
        float side=thin*min(1.51,moving*.0613)*smoothstep(12.7,22.4,p.y);
        float shed=side*gauss((age+.147)/.633);
        float free=gauss((age-.316)/.523)*gauss((radius-3.471)/1.014)*gauss(across/1.461);
        float wet=gauss((age-1.547)/1.57)*thin*gauss(length(p-g.front.xyz)/4.67);
        float3 wave=direction*(11.84+4.771*turbulence.y)+turbulence*3.921+float3(.687,1.22,2.107);
        vel+=dt*(wind-vel)*(.957+.617*sqrt(max(.0,rho)));
        vel+=dt*turbulence*(.677+11.416*min(.617,rho)+3.63*free);
        vel=mix(vel,wave,saturate(dt*(31.1*splash+3.7*free)));
        vel+=face*(moving-min(moving,dot(vel,face)))*thin*.734;
        vel+=motion*(.041*edge);
        vel.y-=dt*3.91*saturate(rho);
        float dose=(18.147*splash+1.481*shed+.506*free+.268*wet)*max(.03,.391+.57*turbulence.x-.11*turbulence.z);
        // 肘甲在止动时把残留的水层甩到前方。水片掠过钢边后卷进肩部气流，
        // 对应于拳掌止动后的两股水雾，先经过镜头近侧，再从肩甲上缘散开。
        float3 upper=.53*g.body[14].xyz+.47*g.body[15].xyz;
        float3 elbow=.71*g.body[16].xyz+.29*g.body[17].xyz;
        float3 upperOffset=p-upper-float3(-.641,1.966,1.383);
        float3 elbowOffset=p-elbow-float3(-.117,2.036,1.671);
        float loft=gauss(length(upperOffset*float3(.297,.844,.517)));
        float arm=gauss(length(elbowOffset*float3(.313,.714,.67)));
        float gush=gauss((age-.321)/.196)+.19*gauss((age-.654)/.344);
        float release=gauss((age-3.136)/.397);
        float force=loft*(.038+gush+.213*release)+arm*(.016+1.64*hit+.647*gush+.17*release);
        float shred=smoothstep(-.911,.969,turbulence.x*.616+turbulence.z*.417-turbulence.y*.34);
        float3 fan=float3(3.986,1.371,5.04)+float3(2.671,3.12,2.741)*turbulence;
        vel=mix(vel,fan,saturate(dt*force*(23.6+11.36*shred)));
        dose+=force*(.197+2.384*shred)*(.412+.814*thin);
        rho=rho*exp(-dt*(.634+.572*rho))+dose*dt;
        float3 box=min(uv,1.-uv)*fluidSize;
        rho*=smoothstep(.002,.412,min(box.x,min(box.y,box.z)));
        dst.write(float4(vel,min(rho,3.46)),i);
        return;
    }
    float line=stormLine(p.x,t);
    float3 shape=stormProfile(float2(p.x,line),t);
    float lipY=shape.x+1.36*sin(t*2.57+p.x*.221)+.77*sin(t*1.714-p.x*.641);
    float lipZ=line-shape.x*.269;
    float2 toLip=p.yz-float2(lipY,lipZ);
    float crest=exp(-len2(toLip*float2(.406,.247)))*smoothstep(7.,26.,lipY);
    float zone=smoothstep(2.71,8.817,lipY);
    float water=swells(p.xz,t).y;
    float impactBand=gauss((p.y-water-1.63)/2.117);
    float wall=gauss((p.z-lipZ)/6.67);
    float impactTime=section==1?gauss((t-8.43)/.813):section==2?gauss((t-24.283)/.573):gauss((t-51.491)/.766);
    float approach=section==1?.573:section==2?.817:.461;
    float nearby=1.-smoothstep(.831,4.619,d);
    float contact=nearby*impactBand*(.341+.061*moving+approach*impactTime+1.131*wall);
    float3 vorticity=swirl(p,t)+.516*swirl(p*2.214,t*1.69)+.231*swirl(p*4.194,t*2.681);
    float jet=gauss((p.z-lipZ)/10.)*smoothstep(2.,12.,p.y)*(1.-smoothstep(12.,31.,p.y-lipY));
    float3 wave=float3(4.436,2.148,-14.81);
    vel+=(wind-vel)*dt*(.218+.331*smoothstep(7.,26.,p.y-lipY));
    vel+=(wave-vel)*dt*jet*2.47;
    vel+=vorticity*dt*(.77+6.91*crest+8.67*contact+3.771*saturate(rho));
    vel.y-=dt*6.359*saturate(rho);
    vel=mix(vel,float3(3.36,4.216,-16.19)+vorticity*3.553,dt*crest*12.);
    // 运动船体、托架和步入涌浪的双腿都对邻近空气施加速度边界。
    float3 strike=normalize(float3(face.x,.307+max(face.y,0.),face.z-.617*wall));
    float3 spray=(4.67+moving*.647+3.117*wall)*strike+vorticity*2.91+float3(1.526,4.271,-1.247);
    vel=mix(vel,spray,saturate(dt*contact*17.461));
    vel+=face*(moving-min(moving,dot(vel,face)))*edge*.83;
    float wake=nearby*gauss((p.y-water-1.33)/3.8)*(.191+.451*wall+.61*impactTime);
    float foam=gauss((p.y-3.7)/3.3)*gauss((p.z-lipZ)/17.61)*smoothstep(6.,18.,shape.x);
    float source=crest*1.837+contact*2.413+wake*.195+foam*.347;
    if(section==2){
        float splash=smoothstep(.871,3.766,bowWave(p.xz,t))*impactBand;
        source+=1.87*splash;
        vel.y+=splash*dt*21.;
    }
    if(section==5){
        // 冲过膝前的浪唇把积水扔向侧方。卷浪背后的水气继续承接甲板上刮落的滴流。
        float2 uv=p.xz-g.front.xz;
        float4 front=stepWave(p.xz,g.front.xz,t);
        // 浪尖速度与同相位的几何波顶同步，水膜在前缘脱离后才受旋涡和重力驱动。
        float height=.117*water+.791*front.x+.13;
        float pulse=gauss((t-35.713)/.841);
        float mouth=stepLip(uv.x,front.w,t);
        float surface=front.w*.791+.21+.31*sin(1.847*uv.x-.93*t);
        float outward=front.z-mouth-.071;
        float inside=gauss((front.z-.216)/1.19)*gauss((p.y-height-.147)/1.046);
        float overturn=gauss((outward-.47*(surface-p.y))/.774)*gauss((p.y-surface+.317)/1.319);
        float ridge=(.37*inside+1.964*overturn)*smoothstep(.144,2.317,front.w);
        float follow=gauss((length(uv)-5.713)/1.446)*gauss((p.y-max(height,1.61)-.47)/1.871);
        float slide=smoothstep(.671,6.,uv.y)*gauss((uv.x-.64)/8.64);
        float wing=gauss((uv.x+5.173)/1.192)*gauss((uv.y-3.637)/3.151);
        float streak=wing*gauss((p.y-3.531)/2.941);
        float3 small=swirl(1.79*p,t*1.72)+.56*swirl(4.816*p,t*3.98);
        float3 breakage=float3(1.137+2.872*pulse,2.841+pulse*3.91,2.643+1.617*pulse)+vorticity*2.416+small*1.673;
        vel=mix(vel,breakage,saturate(dt*(21.71*ridge+8.14*follow*slide)));
        vel+=dt*(vorticity*3.736+small*5.471)*saturate(rho);
        vel+=dt*streak*float3(1.67,46.17,-3.18);
        // 涨水推在膝甲迎浪侧，局部反压形成一缕边浪。肩浪在横风中破碎，流速随高度和破裂位置变化。
        float f=t*24.;
        float pressure=smoothstep(858.,883.,f)*(.631+.917*gauss((f-900.)/15.913)+.447*gauss((f-939.)/12.17));
        float sweep=gauss((uv.x+5.41+.29*small.x)/1.771)*gauss((uv.y-4.71-.423*small.z)/2.191);
        float shelf=gauss((p.y-4.531-.491*vorticity.y)/2.77)*sweep*pressure;
        vel=mix(vel,float3(-.429,8.413,4.317)+vorticity*5.211+small*2.87,saturate(dt*shelf*22.17));
        source=source*.147+13.537*ridge+.917*follow*slide+2.473*streak+14.137*shelf;
        source*=max(.117,.733+.396*small.x+.217*vorticity.z);
        rho*=exp(-dt*(1.81+3.137*smoothstep(4.17,9.661,p.y)));
        // 饱含空气的前缘在逆浪处二次破碎，横向泄流，补入更近处的水雾。
        float4 wall=stepReturn(uv,t);
        float shore=gauss((p.y-wall.x-.197)/.537)*wall.y*gauss((uv.x+1.17)/6.213);
        float3 jet=float3(2.347,3.417,4.127)+vorticity*2.731+small*4.317;
        vel=mix(vel,jet,saturate(23.71*dt*shore));
        float gaps=smoothstep(-.651,.693,.871*small.x+.651*vorticity.y);
        source+=20.437*shore*(.317+1.314*gaps);
        rho*=exp(-dt*.43*max(0.,p.z-g.front.z-7.173)*(1.-.67*wall.y));
    }
    if(section==4){
        // 浪唇撞到左右腿甲时分别分流，迎浪侧竖直抬升并受横风扯向机后。
        // 装甲运动取上一时刻与当前碰撞体的差分，沿边界法向投影，避免穿过躯干。
        float stream=gauss((p.z-lipZ)/8.63);
        float cut=stream*nearby*zone*gauss((p.y-water-1.916)/3.17);
        float uphill=smoothstep(-.688,.42,face.z+.37*abs(face.x));
        float flank=p.x<0.?-1.:1.;
        float slit=gauss((abs(p.x)-9.71)/5.83);
        float tear=.763+.237*vorticity.x;
        float dose=cut*uphill*slit;
        float3 plume=float3(flank*9.261,16.119,-9.71)+vorticity*4.34;
        vel=mix(vel,plume,saturate(dt*19.71*dose*tear));
        source*=mix(.337,.873,smoothstep(0.,11.,p.y));
        source+=dose*11.31*max(.217,tear);
        rho*=exp(-dt*.463*(1.-slit));
        if(t>48.84){
            // 由跟后的回水沿风向注入湿空气，再由两道破碎的浪头分别卷起右侧和左侧的夹气水帘。
            ReturnWave aft=kickWave(p.x,p.z,t);
            float spilling=aft.foam*gauss((p.y-water-.537)/1.914);
            vel=mix(vel,float3(3.037,5.363,-13.671)+vorticity*4.69,saturate(dt*31.91*spilling));
            source+=spilling*6.19;
            if(t>50.71&&p.y>1.07&&abs(p.x)<39.&&p.z>87.&&p.z<175.){
                float4 rebound=backwash(p.xz,t);
                float a0=rebound.w*gauss((p.y-water-rebound.y-.311)/2.271);
                float3 gust=float3(3.73+3.74*flank,3.126+3.576*slit,-13.41)+vorticity*5.431;
                vel=mix(vel,gust,saturate(dt*27.76*a0));
                source+=a0*(5.731+2.71*max(0.,tear));
            }
        }
    }
    float breakup=.818+.396*vorticity.y;
    rho=rho*exp(-dt*(.592+.54*smoothstep(1.,2.61,rho)))+source*dt*max(.241,breakup);
    rho*=smoothstep(-1.81,1.13,p.y-min(water,lipY));
    float3 bound=min(uv,1.-uv)*fluidSize;
    rho*=smoothstep(0.,2.,min(bound.x,bound.z));
    dst.write(float4(vel,min(rho,3.826)),i);
}
constexpr sampler gridEdge(coord::pixel,address::clamp_to_edge,filter::nearest);
kernel void divergence3D(texture3d<float> src[[texture(0)]],texture3d<float,access::write> div[[texture(1)]],texture3d<float,access::write> pressure[[texture(2)]],uint3 i[[thread_position_in_grid]]){
    float3 x=float3(i)+.5;
    float d=0.;
    for(int a=0;a<3;a++){
        float3 n=0.;n[a]=1.;
        d+=src.sample(gridEdge,x+n,level(0))[a]-src.sample(gridEdge,x-n,level(0))[a];
    }
    div.write(.5*d,i);
    pressure.write(0.,i);
}
kernel void pressureStep(texture3d<float> p[[texture(0)]],texture3d<float,access::read> div[[texture(1)]],texture3d<float> solid[[texture(2)]],texture3d<float,access::write> dst[[texture(3)]],uint3 i[[thread_position_in_grid]]){
    float3 x=float3(i)+.5;
    float mid=p.sample(gridEdge,x,level(0)).x;
    float sum=0.;
    for(int j=0;j<6;j++){
        float3 n=x;n[j/2]+=j%2==0?1.:-1.;
        sum+=solid.sample(gridEdge,n,level(0)).x<0.?mid:p.sample(gridEdge,n,level(0)).x;
    }
    dst.write((sum-div.read(i).x)/6.,i);
}
kernel void projectFlow(texture3d<float> pressure[[texture(0)]],texture3d<float> solid[[texture(1)]],texture3d<float,access::read> src[[texture(2)]],texture3d<float,access::write> dst[[texture(3)]],uint3 i[[thread_position_in_grid]]){
    float3 x=float3(i)+.5;
    float4 state=src.read(i);
    float3 n=0.;
    for(int j=0;j<3;j++){
        float3 step=0.;step[j]=1.;
        state[j]-=.5*(pressure.sample(gridEdge,x+step,level(0)).x-pressure.sample(gridEdge,x-step,level(0)).x);
        n[j]=solid.sample(gridEdge,x+step,level(0)).x-solid.sample(gridEdge,x-step,level(0)).x;
    }
    float d=solid.sample(gridEdge,x,level(0)).x;
    if(d<1.41&&dot(n,n)>.00001){
        n=normalize(n);
        state.xyz-=n*min(0.,dot(state.xyz,n))*(1.-smoothstep(0.,1.41,d));
    }
    state.xyz=clamp(state.xyz,-39.,39.);
    dst.write(d<0.?float4(0.):state,i);
}
// 将消光密度和朝向天光的透射率保存成双通道体素缓存。
kernel void freezeFlow(texture3d<float> state[[texture(0)]],texture3d<float,access::write> dst[[texture(1)]],constant Forcing& g[[buffer(0)]],uint3 i[[thread_position_in_grid]]){
    float3 uv=(float3(i)+.5)/fluidDim;
    float3 fluidSize=fluidDim*g.origin.w;
    float rho=state.sample(linearEdge,uv,level(0)).w;
    float shadow=0.;
    if(rho<.000017)rho=0.;
    if(rho>.00001){
        float3 normal=g.sun.xyz;
        for(int j=0;j<16;j++){
            float l=float(j)+.51;
            float scale=g.origin.w/.625;
            shadow+=state.sample(linearEdge,uv+normal*scale*(.71*l+.056*l*l)/fluidSize,level(0)).w*(.71+.112*l)*scale;
        }
    }
    dst.write(float4(sqrt(min(.286*rho,1.)),exp(-shadow*.336),0.,1.),i);
}
