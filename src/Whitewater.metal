// 水片与飞沫共享重力和接触时间。水片是连续曲面，细沫由风从边缘剥离。
struct SplashVertex {
    float4 pos[[position]];
    float3 world;
    float3 flow;
    float4 tint;
    float depth;
    float group;
};
vertex SplashVertex sheetVertex(uint vid[[vertex_id]],uint inst[[instance_id]],constant U& g[[buffer(0)]],device const Burst* tr[[buffer(1)]],device const float4x4* bones[[buffer(2)]],device const float4* outlets[[buffer(3)]]){
    float2 uv=float2(float(vid%57u)/56.,float(vid/57u)/36.);
    float t=g.eye.w;
    uint key=inst*43519u+2137u;
    float3 a=jitter3(key),b=jitter3(key+27471u),c=jitter3(key+1631u);
    float time=.741+1.244*b.z;
    float tick=t/time+b.x;
    float f=fract(tick),dt=time*f;
    float3 center=0.;
    float2 flow=uv;
    float group=0.,alpha=1.;
    float3 color=float3(.252,.461,.553);
    float edge=smoothstep(0.,.173,uv.x)*(1.-smoothstep(.81,1.,uv.x));
    if(g.cue.x==8.&&inst>=351u){
        // 后涌碰到第一道回水，挤出两束方向相反的水舌。水片离开波峰时有前倾速度，顶端弯折后逐步碎成雾。
        float frame=t*24.-581.;
        if(frame< -6.41||frame>11.741)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=6.;
        bool inner=inst<414u;
        float u=uv.x-.5,v=uv.y;
        float life=.147+.116*b.y;
        float dt=life*v;
        float when=t-dt;
        float k=when*24.-573.;
        float toss=noise(float2(6.413*a.y+.173*k,v*3.17+11.31*c.z))-.43;
        float wavelet=sin(2.163*a.z+3.416*when);
        float q=(inner?-2.441+.43*(k-8.)+1.861*c.x:-.351+1.741*c.y+.119*(k-8.))+.191*toss+u*(.173+.214*b.x);
        float centerLine=.523*k+.00626*k*k+.112*q-.0091*q*q;
        float ridge=.184*sin(q*1.63+.237*k)+.097*sin(3.97*q-.311*k)+.051*sin(q*9.319+.29*k);
        float distance=centerLine+ridge+.167+.311*b.z;
        float2 side=float2(.743,.6693),ahead=float2(-.6693,.743);
        float2 uv0=float2(-28.13,80.61)+side*q+ahead*distance;
        Wake wave=wakeSample(uv0.x,uv0.y,when);
        float3 src=leewardSheet(float3(uv0.x,wave.crest-.241,uv0.y),wave,when);
        float rip=noise(float2(u*3.91+7.67*a.y,v*2.37+5.97*when))-.416;
        float angle=inner?-(4.716+5.317*a.x):-.341+3.31*wavelet;
        float push=inner?1.416+2.731*c.y:3.137+4.137*a.x;
        float gravity=4.905*dt*dt;
        float lip=gauss((q+.217)/1.733);
        float roll=.31*toss+.161*rip+.071*u;
        float damp=1.-.917*dt;
        float split=gauss((frame-3.17)/4.613);
        float jump=smoothstep(-6.41,-2.741,frame)*(1.-smoothstep(5.717,11.741,frame));
        center.xz=src.xz+side*(angle*dt*damp+.347*v*roll)+ahead*((12.47+.31*k+2.31*c.x)*dt+.131*v*roll);
        center.y=src.y+push*dt*damp-gravity+.17*lip+roll+.31*v*toss-.213*gauss(v/.231);
        float opening=gauss((q-1.71)/.717);
        float shred=smoothstep(.217,.691,.396+roll+.381*b.z+.227*b.x);
        alpha=(inner?.137:.154)*(.473+.871*shred)*jump*(.261+.843*split)*(.519+.961*v)*(1.-.471*opening);
        color=(inner?float3(.063,.417,.796):float3(.041,.713,1.514))*(.479+.83*lip+.437*b.y+.341*v);
        flow=float2(u*2.071+.31*roll,v*1.236+.47*toss-.237*frame);
        f=.47+.111*wavelet;
    }else if(g.cue.x==8.&&inst>=266u){
        if(t*24.>584.716)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        // 最初的碎浪沿托架向外滑动，越过浪口时从同一处压力峰抛出，逆风折回形成第二层斜沫。
        group=6.;
        float frame=t*24.-573.;
        float u=uv.x-.5,v=uv.y;
        float age=(.096+.171*b.y)*v;
        float when=t-age;
        float k=24.*when-573.;
        float q=-4.683+.161*k+.764*(a.x-.441)+.347*u;
        float fold=.187*sin(2.641*q-.391*k);
        float path=.523*k+.00626*k*k+.112*q-.0091*q*q+fold+.617*c.x;
        float2 lateral=float2(.743,.6693),forward=float2(-.6693,.743);
        float2 seed=float2(-28.13,80.61)+q*lateral+path*forward;
        Wake wave=wakeSample(seed.x,seed.y,when);
        float3 source=leewardSheet(float3(seed.x,wave.crest-.231,seed.y),wave,when);
        float pull=gauss((frame-8.614)/2.831);
        float cap=6.444-.113*k-.0043*k*k-.381*abs(q+4.841-.116*k);
        source.y=mix(cap,clamp(source.y,cap-.791,cap+.327),.29)-.116-.241*pull;
        float drag=1.-exp(-2.71*age);
        float slip=noise(float2(v*5.311+7.71*a.y,u*2.677+4.71*when))-.463;
        float jetAngle=.317*sin(c.z*21.14+5.311*t)+.917*(b.x-.33)+.547*slip;
        float speed=-(3.117+10.261*c.y+2.61*pull+1.317*slip);
        center.xz=source.xz+forward*age*(12.561+.34*k+3.51*c.z)+lateral*(drag*speed/2.71+v*slip*.537);
        center.y=source.y+(jetAngle*3.614+4.417*pull-.413)*age-4.905*age*age+.217*slip-.193*gauss(v/.293);
        float thin=smoothstep(.073,.891,.57*v+.73*b.z+slip*.647);
        float contrast=1.-smoothstep(8.311,11.711,frame);
        f=.14+.027*frame;
        alpha=(.041+.114*thin+.107*pull)*contrast*(.631+.576*c.z+.419*slip);
        color=float3(.127,.433,.614)*(.491+.613*a.z+.341*pull);
        flow=float2(u*1.731+.517*slip,v*1.941-.316*frame);
    }else if(g.cue.x==8.&&inst>=216u){
        // 被结构棱角截开的浪花以不同仰角出射。先见到逆光的白线，随后才是迎面的大团回水。
        float frame=t*24.-584.;
        if(frame< -6.171||frame>6.41)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=6.371;
        float when=t-uv.y*(.096+.179*b.y);
        float tick=24.*when-584.;
        float age=t-when;
        float phase=tick+11.;
        float u=uv.x-.5,v=uv.y;
        float run=frame*.0416667;
        float2 tangent=float2(.743,.6693),axis=float2(-.6693,.743);
        float sourceQ=-2.917+.371*tick+.871*(a.y-.5);
        float arc=gauss((frame-1.137)/3.617);
        f=.417+.071*sin(7.31*run+3.137*b.z);
        float d=2.331+.631*a.x;
        float longWay=.523*phase+.00626*phase*phase+.112*sourceQ-.0091*sourceQ*sourceQ;
        float pressure=noise(float2(5.61*age+1.73*b.y,frame*.211+56.11*a.x));
        float bent=sin(7.14*c.y+6.71*run);
        // 越靠近左壁，流速损失越大。水丝出现扭褶，部分在靠近末梢的地方断开。
        float drag=age*(1.-1.117*age);
        float kink=noise(float2(4.133*v+.141*frame,6.311*c.y+.937*run))-.479;
        float q=sourceQ+(.094+.163*b.z)*u-drag*(8.29+8.61*c.x+.891*bent)+.371*kink;
        float fwd=longWay+d+age*(12.51+.299*phase+1.214*b.y)+.191*pressure;
        float h=4.591-.081*tick-.0157*tick*tick+.241*gauss((frame-2.131)/1.317);
        h+=.386*bent+.977*(c.y-.531)+age*(8.31*(b.z-.617)+1.41*bent)-4.905*age*age;
        h+=(.437+.341*v)*(pressure-.5)+u*(.033+.071*a.y)-.117*gauss(v/.119);
        h+=.311*sin(3.171*v+7.461*b.z+1.417*run)+.291*sin(1.311*frame+1.711*q)*v;
        h-=.573*v*v;
        h+=(.161+.243*v)*kink+.064*sin(21.31*v+7.736*c.x+run*3.61);
        center.xz=float2(-28.13,80.61)+tangent*q+axis*fwd;
        center.y=h;
        flow=float2(u*.731+pressure*.417,v*2.617-.371*frame);
        float amount=smoothstep(-6.171,-2.9,frame)*(1.-smoothstep(2.4,6.41,frame));
        float split=gauss((frame-2.171)/1.267);
        float rain=smoothstep(-.017,.411,v)*(.431+.419*sin(9.71*b.y+v*4.67+run*5.13));
        alpha=(.217+.671*a.x)*amount*(.231+.913*pressure)*(.147+.461*rain+.471*split)*(.216+1.216*v);
        float hole=smoothstep(.116,.537,pressure+.713*kink-.031*v);
        alpha*=.237+.691*hole;
        color=float3(.497,1.051,1.331)*(.173+.771*arc)*(.341+.711*a.z)*(.616+.613*hole);
    }else if(g.cue.x==8.&&inst>=96u){
        // 拍到托架的第一股回水。泄流沿舷侧传播，形成扇形薄片和断续的条状白沫。
        float frame=t*24.-584.;
        if(frame< -6.61||frame>8.73)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=5.;
        float period=.259+.163*b.y;
        float cycle=(t-24.111)/period+c.y;
        f=fract(cycle);
        float u=uv.x-.5,v=uv.y;
        float strand=fract(a.z+.713*floor(cycle));
        float puff=noise(float2(v*3.617+13.21*a.x,uv.x*3.731+11.71*a.z))-.471;
        float tear=noise(float2(v*7.731-2.31*f+31.61*b.y,uv.x*7.417+17.21*b.x))-.471;
        float age=(.111+.146*b.z)*(.63+.719*f)*v;
        float when=t-age;
        float k=when*24.-584.;
        float run=k+11.;
        float slide=.318*k+.013*k*k;
        float hit=gauss((frame-4.17)/1.427);
        float q=-3.81+slide+1.219*(strand-.598)+u*(.241+.473*a.y)+.367*hit;
        float drift=.19*sin(2.267*q-.171*k)+.106*sin(5.411*q+.461*k);
        float d=3.141-.043*k+.476*(c.x-.317)+.093*sin(2.641*q-.391*k)+.12*drift;
        float path=.523*run+.00626*run*run+.112*q-.0091*q*q;
        float ripple=.184*sin(q*1.63+.237*run)+.097*sin(3.97*q-.311*run)+.051*sin(q*9.319+.29*run);
        float2 lateral=float2(.743,.6693),forward=float2(-.6693,.743);
        float2 origin=float2(-28.13,80.61)+q*lateral+(path+ripple+d)*forward;
        float peak=4.347-.103*k-.0113*k*k+.974*(b.x-.489)-.041*(q+3.901-slide);
        float press=gauss((frame-3.17)/3.916);
        float flex=noise(float2(q*1.716,1.619*age+when*3.11))-.47;
        float speed=12.55+.301*run+.731+3.674*c.z;
        float wind=-(3.97+6.97*c.y+3.29*a.y+1.83*flex);
        float lift=-.119+5.317*(a.x-.441)+2.511*flex;
        float2 travel=origin+age*(forward*speed+lateral*wind);
        travel+=v*(lateral*(.281*puff+.133*tear)+forward*(.316*flex+.17*puff));
        center.xz=travel;
        center.y=peak+age*lift-4.905*age*age+.311*flex+.163*puff+.119*tear;
        center.y+=u*(.326+.449*b.z)-.731*gauss(v/.29)-.511*hit*(.431+.571*a.y);
        float lip=smoothstep(-6.61,-2.317,frame)*(1.-smoothstep(5.21,8.73,frame));
        alpha=(.116+.167*c.x)*(.071+.139*press+.633*hit)*lip*(.819+.416*puff);
        float glint=smoothstep(.337,.73,b.x-.241*puff);
        color=float3(.133,.397,.636)*(.197+.439*b.z+.417*glint);
        color+=float3(.246,.441,.516)*press*(.241+.839*a.x+.49*glint);
        flow=float2(u*2.311+1.14*flex+.237*tear,v*1.619-.841*f);
    }else if(g.cue.x==8.){
        // 贴水机位下，斜浪在不同位置被撕成弧形水片。根部跟随波头，前端在重力和逆风作用下折回。
        if(inst>=96u||t*24.>595.1)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=4.;
        float frame=t*24.-573.;
        float period=.377+.391*b.y;
        float epoch=(t-23.69)/period+c.z;
        f=fract(epoch);
        float life=smoothstep(.03,.41,f)*(1.-smoothstep(.69,1.,f));
        float u=uv.x-.5;
        float v=uv.y;
        float age=(.113+.216*b.z)*v*(.471+.743*f);
        float when=t-age;
        float k=when*24.-573.;
        float strand=fract(a.x+.381*floor(epoch));
        bool skirt=(inst%3u)!=0u;
        float q=(skirt?mix(-6.19,-2.327,strand)+.081*(frame-9.):mix(-.51,3.41,strand))+u*(.171+.661*a.y);
        float pressure=gauss((q+3.217-.079*k)/3.261)+.417*gauss((q-.971)/2.43);
        float shift=.523*k+.00626*k*k+.112*q-.0091*q*q;
        float ridge=.184*sin(q*1.63+.237*k)+.097*sin(3.97*q-.311*k)+.051*sin(q*9.319+.29*k);
        float tongue=noise(float2(q*2.131,k*.214))-.47;
        float flutter=noise(float2(uv.x*4.71+b.x*51.31,v*2.471-when*2.31))-.43;
        float across=shift+ridge+.041+.436*(c.x-.35)+.233*tongue;
        float2 lateral=float2(.743,.6693),forward=float2(-.6693,.743);
        float2 start=float2(-28.13,80.61)+q*lateral+across*forward;
        Wake wave=wakeSample(start.x,start.y,when);
        float3 seed=float3(start.x,wave.crest-.061,start.y);
        seed.xz+=forward*wave.horizontal*wave.weight;
        center=leewardSheet(seed,wave,when);
        float capture=gauss((frame-12.47)/6.631);
        float forwardRate=12.55+.301*k;
        float lateralRate=(skirt?-5.41:-.61)-4.36*c.y-1.13*capture+2.374*tongue;
        float lift=(1.041+2.861*a.z+.391*capture+2.94*tongue+1.647*flutter);
        float curl=age*(1.617+1.847*b.x)+.413*age*age;
        center.xz+=forward*(forwardRate*age+curl);
        center.xz+=lateral*(age*lateralRate+v*v*(.461*flutter+.173*tongue));
        center.y+=lift*age-4.905*age*age+.173*flutter-.617*gauss(v/.277);
        float power=gauss((frame-11.)/9.741)+.631*gauss((frame-2.)/3.447);
        alpha=(.197+.317*b.y)*wave.weight*power*pressure;
        alpha*=life*(1.-smoothstep(15.3,21.1,frame))*(.593+.67*flutter);
        float nearLamp=gauss((q-.614)/2.41);
        color=float3(.087,.291,.417)*(.619+.634*a.x+.311*v);
        color+=float3(.017,.39,.81)*nearLamp*(.417+.948*capture);
        flow=float2(uv.x*2.487+.184*tongue,uv.y*.93+.317*f);
    }else if(g.cue.x==12.&&inst>=88u){
        // 一股浪沿着受压面撕成薄片。所有薄片从同一条浪脊抛出，运动包含惯性、逆风与落水加速。
        bool near=inst>=171u;
        group=near?8.:7.;
        float u=uv.x-.5,v=uv.y;
        float cycle=(near?.571:.811)+.63*a.z;
        float q=t/cycle+b.z;
        f=fract(q);
        float life=(near?.243:.317)+.417*f;
        float w=(.517+.511*b.y)*u;
        float x=(near?13.14:18.76)*(fract(a.x+.927*floor(q))-(near?.607:.461))+w;
        float age=(.033+life*v)*(.641+.331*c.x);
        float born=t-age;
        float4 leg=getWake(tr,age,1);
        float2 adv=float2(x*1.813+.184*v,born*3.477)+b.xy*1.431;
        float thick=fb(adv);
        float rough=fb(adv*2.31+float2(.617*thick+.449*v,.41*thick));
        float torn=fb(adv*4.731+rough+.761*v);
        float curl=.407*(rough-.481)+.17*(torn-.43);
        float wind=1.193+3.671*c.y+1.932*curl;
        float wave=gauss((born-35.791)/.873);
        float roll=gauss((x-.717)/4.877);
        float energy=1.736+2.143*thick+1.911*curl;
        float speed=3.9*(.513+.814*b.x);
        float spill=smoothstep(.239,.741,.571*thick+.491*rough-.119*curl);
        if(!near){
            float4 ridge=stepWave(leg.xz+float2(x,6.34),leg.xz,born);
            float front=6.34-ridge.z;
            float phase=.214*(c.z-.437)+.137*curl;
            float z=front+stepLip(x,ridge.w,born)+phase;
            ridge=stepWave(leg.xz+float2(x,front+phase),leg.xz,born);
            float variation=.291*(b.z-.43)+.417*(torn-.49)+.471*(rough-.511);
            center=float3(x,ridge.x*.791+.21+variation,z);
            float dive=gauss((x-3.131)/3.413);
            center+=float3(wind+.716*dive,(energy-1.71)*(.667+.716*wave)-.917*dive,speed)*age;
            center.y-=4.905*age*age;
            // 膝甲右侧的泄流比左侧快，长水舌沿抛物线越过灯口，最先脱落的膜片先回落。
            float spout=gauss((born-35.432)/.826)*gauss((x-.39)/2.94);
            float flare=spout*(.671+.711*b.y);
            center.x+=(4.127+.947*rough)*flare*age+.856*age*age;
            center.y+=flare*(1.417-1.971*curl)*age-2.713*age*age*spout;
            center.z+=flare*.811*age;
            center.y+=.481*curl-.347*gauss(v/.264);
            center.z+=.416*curl;
            float lum=gauss((x-1.17)/4.131);
            float light=(.21+.979*wave+.479*roll)*(.517+.631*lum);
            float runoff=1.-smoothstep(36.553,37.861,born);
            alpha=(.213+.091*c.y)*(.151+.91*spill)*runoff;
            color=float3(.141,.459,.761)*light*(.113+.644*thick+.417*spill);
            color+=float3(.073,.171,.28)*dive;
            color*=.887+.467*spout;
            alpha*=.617+.311*spout;
        }else{
            float time=born-37.37;
            float z=17.47+.971*time-.067*x+.431*sin(2.17*time-.364*x);
            float4 ridge=stepReturn(float2(x,z),born);
            center=float3(x,ridge.x+.23+.37*curl,z+.361+.713*c.z);
            center+=float3(wind+.837,energy-.991+1.691*curl,speed*1.131)*age;
            center.y-=4.905*age*age;
            float reverse=gauss((born-38.369)/1.48)*gauss((x-1.67)/5.1);
            center.x+=1.113*age*age+reverse*age*1.919;
            center.y+=reverse*age*(1.71+1.37*torn);
            center.y+=.34*(torn-.493)-.297*gauss(v/.19);
            center.z+=.361*curl;
            float light=gauss((x+1.21)/2.314);
            float lip=gauss((t-37.211)/.941);
            float settle=smoothstep(911.,951.,24.*t);
            alpha=ridge.y*(.071+.041*c.x)*(.263+.971*spill);
            color=float3(.081,.291,.416)*(.31+.661*light+.217*lip)*(.713+.417*torn+.691*settle);
        }
        center.xz+=leg.xz;
        flow=float2(uv.x*3.117+.743*curl+rough,v*2.74+.616*torn+.483*f);
    }else if(inst<88u){
        if(g.cue.x<10.)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        // 腿的前缘推出弧面，后部保持薄的低浪。每片水体由同一出生时刻向上拉伸。
        uint side=inst%2u;
        float q=t-dt;
        float4 leg=getWake(tr,dt,side);
        float angle=mix(-.316,3.69,fract(a.x+floor(tick)*.413))+(uv.x-.5)*(.31+.976*b.y);
        float3 radial=float3(cos(angle),0,sin(angle));
        float load=leg.w;
        float broad=saturate(radial.z*.57+.63);
        float speed=(1.576+load*(6.576+7.871*a.y))*broad;
        float w=noise(float2(angle*6.141,q*3.17))-.46;
        float rough=noise(float2(18.61*angle,q*7.61+uv.y*1.81))-.38;
        float waterHeight=(1.09+.42*w+.31*rough)*speed*dt-4.905*dt*dt;
        float v=uv.y;
        float x=3.71+1.22*b.z+(2.79+2.41*a.x+3.493*load)*dt+v*(2.41*a.z+.47*rough+.962*w);
        center=leg.xyz+radial*x+float3(1.34*dt*dt,0,3.18*load*dt);
        center.y+=mix(-3.18,waterHeight,v)+.391*rough;
        center+=radial*(v*v*.94*dt);
        alpha=saturate(waterHeight*.421+.159)*(.17+.32*load)*(g.cue.x==12.?.023:1.);
        color*=.46+.51*b.y;
        flow=float2(uv.x*3.36,uv.y*2.91-dt*.17);
    }else if(inst<130u){
        if(g.cue.w!=1.)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        // 船舷破浪。对过峰时的横摇做局部遮挡，涌水紧贴舷板。
        float s=inst%2u>0u?1.:-1.;
        float a0=(a.x-.49)*17.6+(uv.x-.5)*4.1;
        float z=clamp(a0,-9.,9.4);
        float x=s*(3.26-1.34*smoothstep(2.,8.91,z)+uv.y*(.426+.714*b.z)+dt*1.37);
        center=(bones[56]*float4(x,0.,z,1.)).xyz;
        float4 sea=swells(center.xz,t);
        float h=saturate(.39+(sea.y-center.y)*.576+.479*sea.w);
        float rim=1.13+1.1*noise(float2(z*1.281,t-dt))+.83*b.y;
        center.y=sea.y-.397+uv.y*(.316+rim*h)*sin(f*pi);
        center.x+=.83*dt*dt;
        alpha=h*.91;
        flow=float2(uv.x*3.19,uv.y*1.72);
        group=1.;
    }else if(inst<266u){
        // 翻卷的浪唇。水质点从主峰处获得平移速度，再在重力作用下折回海面。
        if(g.storm.y<5.||g.storm.x>484.)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        float x=mix(-178.,178.,a.x)+(uv.x-.5)*(7.+b.y*17.);
        float age=.213+uv.y*(.731+1.253*c.z)*(.32+.68*f);
        float along=t-age;
        float z=stormLine(x,along)-1.341;
        float3 peak=stormProfile(float2(x,z),along);
        float3 start=swells(float2(x,z),along).xyz;
        float r=noise(float2(.416*x,along*.791));
        float rough=noise(float2(x*1.671,age*2.77))-.42;
        float vx=2.63*(r-.112)+2.14*rough;
        float vy=(2.784+5.741*b.y)*(r-.432)+1.44*rough;
        float vz=-15.413-2.72*c.y-2.021*r;
        center=start+float3(vx,vy,vz)*age;
        center.y-=4.905*age*age;
        center.z-=age*.973*rough;
        center.y+=rough*1.48-.871*(1.-uv.y);
        alpha=smoothstep(4.1,21.,peak.x)*.847;
        alpha*=smoothstep(2.,12.,peak.z);
        flow=float2(uv.x*5.3,age*2.871);
        group=2.;
        color*=1.031+.361*b.z;
    }else if(inst>=412u&&inst<558u){
        // 浪顶正面破裂后，泄到两膝之间的水分两股喷起。记录每一片水最早接触腿甲的位置。
        // 从初速积分重力和空气阻力，纵向 37 个点从刚脱离表面的根部延伸到腾空的浪唇。
        group=9.;
        uint leg=inst%2u;
        float side=leg==0u?-1.:1.;
        float first=leg==0u?51.201:52.113;
        float birth=first+1.147*a.x;
        float elapsed=t-birth;
        float life=leg==0u?1.873+.613*a.z:2.616+.963*a.z;
        if(elapsed<.001||elapsed>life)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        f=elapsed/life;
        float span=uv.x-.5;
        float angle=-.777+1.671*a.y+span*(.891+2.14*b.z);
        float ridge=noise(float2(1.341*angle+3.163*birth,1.673*birth-.513*uv.y));
        float curl=noise(float2(6.731*angle+.51*elapsed,8.361*birth-2.371*uv.y)+1.713*ridge);
        float tear=noise(float2(15.37*angle,7.93*uv.y-1.891*elapsed)+3.47*curl);
        float t0=(.077+.923*uv.y)*elapsed+.117*(ridge-.49);
        float age=clamp(t0,.001,elapsed+.039);
        float4 knee=getWake(tr,age,leg);
        float2 origin=knee.xz+float2(side*cos(angle),sin(angle))*(3.411+1.373*c.y);
        float3 base=swells(origin,t-age).xyz;
        float waterline=base.y*.519+.481*knee.y;
        float speed=gauss((a.x-.431)/.413)*(.831+.29*ridge);
        float spread=6.347*(ridge-.49)+3.416*(curl-.473)+1.873*(tear-.5);
        float aim=angle+spread*.079;
        float vx=side*(.571+5.133*b.x+3.711*curl)*cos(aim);
        float rag=gauss((angle-.317)/.716);
        float vy=(leg==0u?19.891:21.553)*(1.-1.41*span*span)+.883*spread+6.931*(a.z-.45)+rag*(leg==0u?2.713:4.617);
        float vz=-8.119+4.13*sin(aim)+4.673*(a.z-.481);
        float drag=5.611+.974*b.z;
        float friction=drag*(1.-exp(-age/drag));
        float3 breeze=float3(-7.3,-9.81*drag,-4.117);
        center=float3(base.x,waterline,base.z)+breeze*age+(float3(vx,vy,vz)-breeze)*friction;
        // 越过峰值后水片沿风向破裂成分叉的水筋，根部仍接着主浪的高低变化。
        center+=float3(1.141*(curl-.491)+.713*spread,.497*spread+.476*(tear-.463),.493*spread);
        float sweep=gauss((uv.y-.617)/.311);
        float drift=(1.657+3.441*a.z)*sweep;
        center.x+=side*(1.761*uv.y*uv.y+4.341*angle+1.117*sin(6.137*angle-1.76*age)+drift);
        center.x+=leg==0u?3.177*sweep:2.467*age;
        center.y-=side*2.314*(curl-.476)+1.731*angle*angle;
        center.z-=3.317*sweep+2.471*(curl-.371);
        center.z-=1.791*smoothstep(.77,1.,uv.y)*(.413+curl)*speed;
        float breakup=smoothstep(.291,.681,.499*curl+.313*tear+.188*ridge);
        float fresh=gauss((uv.y-.771)/.491);
        alpha=(.317+.397*c.z)*(.144+.916*breakup)*(.913+.177*fresh)*(.277+.917*speed)*(1.031-.397*smoothstep(20.37,39.,center.y));
        alpha*=smoothstep(.211,4.671,center.y)*smoothstep(.021,.417,elapsed);
        if(leg==0u)alpha*=1.-smoothstep(53.376,54.87,t);
        float hue=.346+.51*curl+.344*ridge;
        color=float3(.114,.247,.316)*hue;
        color+=float3(.071,.317,.319)*smoothstep(19.71,33.,center.y)*hue;
        flow=float2(uv.x*5.147+1.317*ridge+1.173*curl,uv.y*7.316+.718*spread+.267*age);
    }else if(inst>=631u){
        // 正向浪峰分成两支，较低的一支沿小腿切开，另一路被摆动的指甲打散。
        // 快门内的每个顶点都取该处水片实际脱离时刻的关节位姿，不把水拖回当下的手腕。
        if(t>=48.491)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=11.;
        uint m=inst-631u;
        bool front=m<102u;
        uint k=front?(m/51u):((m-102u)%2u);
        float side=k==0u?-1.:1.;
        float u=uv.x-.5;
        float y=uv.y;
        float birth=front?(k==0u?42.096:44.571)+1.167*b.x:(k==0u?42.767:42.947)+1.407*b.x;
        if(m>=192u)birth=44.521+1.71*b.x;
        float life=front?1.611+.861*a.z:1.313+.616*a.z;
        float dt=t-birth;
        if(dt<=0.||dt>=life)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        f=dt/life;
        float strand=noise(float2(uv.x*1.148+birth*.217,1.211*birth-.267*y));
        float thin=noise(float2(uv.x*4.133+strand*.711,birth*7.713+.377*y));
        float breakage=noise(float2(uv.x*12.977+thin*2.231,6.131*birth-1.941*y));
        float shift=1.117*(strand-.47)+.543*(thin-.5)+.146*(breakage-.4);
        float age=dt*(.136+.863*y)+min(.127,.319*dt)*shift;
        age=clamp(age,.001,front?2.713:1.537);
        float drag=4.171+2.837*b.z;
        float3 wind=float3(-5.17,-9.81*drag,-3.87);
        float impulse=drag*(1.-exp(-age/drag));
        float3 origin,velocity;
        // 近腿在先，推出狭窄的前缘。远腿抬起时，一道弧形水幕擦过裙甲外缘。
        if(front){
            float4 knee=getWake(tr,age,k);
            float arc=(u*(.837+.871*a.y)+.671*(c.x-.317)+.117*shift);
            float2 look=float2(side*sin(arc),cos(arc));
            float2 at=knee.xz+look*(2.631+2.161*c.y);
            float3 surface=swells(at,t-age).xyz;
            origin=float3(surface.x,mix(surface.y,knee.y,.63),surface.z);
            float surge=smoothstep(.166,.919,.48*strand+.31*thin+.19*breakage);
            float height=(k==0u?9.711:15.917)+6.127*(b.y-.386)+4.733*shift-13.171*u*u;
            float fan=6.371+3.117*c.z;
            velocity=float3(look.x*fan+(k==0u?4.736:-1.437),height,look.y*fan+1.337*shift);
            center=origin+wind*age+(velocity-wind)*impulse;
            center+=float3(.536,.914,.183)*shift;
            alpha=(.314+.476*surge)*(.551+.617*b.z)*smoothstep(-.517,2.431,center.y);
            alpha*=.467+1.164*gauss((b.x-.41)/.366);
        }else{
            uint tap=16u*k+8u+(m/2u)%8u;
            float stamp=age*24.;
            uint lo=uint(stamp);
            float mixStamp=fract(stamp);
            origin=mix(outlets[lo*32u+tap].xyz,outlets[(lo+1u)*32u+tap].xyz,mixStamp);
            float3 prev=mix(outlets[(lo+1u)*32u+tap].xyz,outlets[(lo+2u)*32u+tap].xyz,mixStamp);
            float3 arm=(origin-prev)*24.;
            float speed=length(arm);
            float sweep=(.463+1.217*c.z)*u+.099*shift;
            float theta=sweep+.617*(c.x-.377);
            float3 eject=float3(side*cos(theta),.831*shift-.627-.916*theta,sin(theta)+.313);
            float jet=(k==1u?7.173:2.337)+3.879*c.y+1.167*shift;
            velocity=.957*arm+eject*jet;
            center=origin+wind*age+(velocity-wind)*impulse;
            float3 run=normalize(cross(velocity-wind,float3(side,.273,.017)));
            center+=run*(u*(.714+3.211*b.z)+.446*shift)+float3(-.279,.417,.331)*shift;
            center.y+=u*(2.611+1.737*age);
            alpha=(.431+.436*b.y)*(.216+.856*smoothstep(.191,.833,.671*thin+.341*breakage));
            alpha*=.533+.611*smoothstep(2.117,11.441,speed);
        }
        alpha*=1.-smoothstep(47.792,48.491,t);
        color=float3(.147,.413,.467);
        flow=float2(uv.x*3.117+.416*shift,y*5.739-1.071*f+.511*shift);
    }else if(inst>=558u){
        // 肘弯与指甲的积水跟随前臂离开机身。每个点由同一排水口的历史速度起算，离开时开始自由落体。
        if(t>49.293)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        group=10.;
        uint k=(inst-558u)%2u;
        uint tap=16u*k+7u+(inst/2u)%9u;
        float age=.016+uv.y*(.641+.711*a.z)*(.537+.463*f);
        float tick=age*24.;
        uint lo=uint(tick);
        float3 from=mix(outlets[lo*32+tap].xyz,outlets[(lo+1u)*32+tap].xyz,fract(tick));
        float3 prev=mix(outlets[(lo+1u)*32+tap].xyz,outlets[(lo+2u)*32+tap].xyz,fract(tick));
        float3 speed=(from-prev)*24.;
        float stream=noise(float2(float(tap)+.116*uv.x,1.419*(t-age)));
        float split=noise(float2(uv.x*3.217,age*6.717+inst*.971));
        float edgeWind=noise(float2(uv.x*7.71+split*4.93,age*8.137));
        float gust=(stream-.117)*(.317+.919*a.x);
        float3 splash=float3(k==1u?1.417:-1.471,-1.561,1.93)*(1.313-.851*split);
        float3 throwDir=normalize(cross(speed+float3(-.159,-3.786,1.031),float3(.77,0.,.637)));
        float3 crossWind=float3(-2.171,-4.905,-1.137);
        center=from+(speed*(.93-.216*age)+splash)*age+crossWind*age*age;
        center+=throwDir*(uv.x-.5)*(.27+1.417*b.x+1.016*age);
        center+=float3(.137,.173,.336)*(split-.571)*(.391+age);
        center.z+=.791*(edgeWind-.411)*age;
        center.y+=.353*(split-.471);
        float shed=smoothstep(2.341,14.11,length(speed));
        alpha=.231*gust*(.611+.977*split)*(.391+.816*shed)*(.771+.614*edgeWind);
        alpha*=1.-smoothstep(48.547,49.293,t);
        color=float3(.172,.317,.493)*(.717+.669*split);
        flow=float2(uv.x*1.737+1.311*split,uv.y*4.311-1.664*f);
    }else{
        // 双腿前后相差半步，先向前迈出的左腿先撞到浪唇。水片在迎浪处折弯，沿两翼拉成长卷。
        group=3.;
        uint j=inst%2u;
        float side=j==0?-1.:1.;
        float start=50.17+2.496*a.x;
        dt=t-start;
        time=1.68+2.11*b.x;
        f=dt/time;
        if(f<=0.||f>=1.)return {float4(-4,-4,-4,1),0.,0.,0.,0.,0.};
        float4 leg=getWake(tr,dt,j);
        float angle=mix(-.341,1.332,a.y)+(uv.x-.5)*(.711+.677*b.z);
        float2 radial=float2(side*cos(angle),sin(angle));
        float2 site=leg.xz+radial*(4.37+.74*a.z);
        float3 peak=stormProfile(site,start);
        float3 base=swells(site,start).xyz;
        float pulse=smoothstep(1.36,7.861,peak.x)*gauss((site.y-stormLine(site.x,start)+.34)/8.93);
        float t0=start*3.061;
        float ridge=noise(float2(angle*4.63+t0,1.611*t0))-.45;
        float wave=noise(float2(angle*15.81,uv.y*4.13+t0))-.5;
        float speed=9.37+8.97*pulse+6.31*ridge+(j==0u?1.791:-1.33);
        float flowAge=.121+.876*uv.y;
        float age=dt*flowAge;
        // 剪切破坏连续水片，只有靠近碰撞点的根部保留完整厚度。
        float curl=noise(float2(3.974*angle+dt+side,1.62*age+t0*1.117));
        float torn=noise(float2(19.14*angle+3.37*curl,5.713*age+side+1.06*t0));
        age+=.441*(curl-.474)*(1.-f);
        float drag=3.976*(1.-exp(-age/3.976));
        float crest=gauss((angle-.67)/1.13);
        float s=4.81+4.49*c.x+ridge*3.472;
        float3 kick=float3(side*s,speed*(.577+.286*crest+.269*c.z),-10.81+radial.y*4.36-3.104*ridge);
        center=base+kick*drag;
        center.y+=.216-4.905*age*age+wave*2.161+ridge*1.631;
        center.y-=1.833*gauss(uv.y/.26);
        center.x+=1.476*age*age+.667*wave;
        center.z+=3.081*wave+1.963*ridge;
        center.x+=3.17*(curl-.5)+2.816*(torn-.51);
        center.y+=2.37*(torn-.571)+1.621*(curl-.614);
        alpha=.491*pulse*exp(-.676*age)*(.716+.31*ridge+.13*torn);
        alpha*=smoothstep(.29,.64,.54*curl+.46*torn)*(1.-smoothstep(.21,.74,f));
        flow=float2(uv.x*3.371+1.367*ridge,uv.y*4.861-.713*t);
        color*=.49+.39*b.y+.28*crest;
    }
    float4 projected=project(center,g);
    alpha*=smoothstep(0.,.126,f)*(1.-smoothstep(.59,1.,f))*edge;
    alpha*=smoothstep(-.14,.228,uv.y)*(1.-smoothstep(.82,1.,uv.y));
    color*=1.+g.sun.w*2.67;
    return {projected,center,float3(flow,float(inst)*1.29+f*.582),float4(color,alpha),projected.w,group};
}
fragment float4 sheetFragment(SplashVertex s[[stage_in]],constant U& g[[buffer(0)]],texture3d<float> tex[[texture(0)]],depth2d<float> depth[[texture(1)]]){
    float3 p=s.world;
    float3 v=normalize(g.eye.xyz-p);
    float3 ng=normalize(cross(dfdx(p),dfdy(p)));
    if(dot(v,ng)<0.)ng=-ng;
    float3 q=s.flow+float3(p.xz*.19,p.y*.37);
    float t=g.eye.w;
    float large=skyNoise(q*1.687,tex);
    float medium=skyNoise(q*4.281+large*.72,tex);
    float fine=skyNoise(q*11.48+medium,tex);
    float dust=skyNoise(q*29.748+fine,tex);
    float bubbles=skyNoise(q*57.664+medium*2.,tex);
    float cloud=.365*large+.27*medium+.188*fine+.114*dust+.063*bubbles;
    cloud+=.064*(noise(p.xz*2.11+p.y*.63)-.47);
    float mass=smoothstep(.326,.68,cloud);
    float3 n=normalize(ng+float3(fine-.48,bubbles-.52,medium-.55)*.71);
    float fres=.047+.953*pow(1.-abs(dot(v,n)),4.);
    float z=viewZ(depth.read(uint2(s.pos.xy)),g);
    float alpha=s.tint.w*smoothstep(.0,.78,z-s.depth)*smoothstep(.361,.607,cloud);
    float3 sky=reflect(-v,n);
    float back=pow(saturate(dot(-v,g.sun.xyz)),4.);
    float rim=pow(saturate(dot(sky,g.sun.xyz)),83.)+pow(saturate(dot(sky,g.key.xyz)),179.);
    float light=.29+.48*mass+.183*saturate(dot(n,g.sun.xyz))+.492*back;
    float3 water=float3(.006,.091,.133)*(1.+g.sun.w*2.)+fres*float3(.183,.354,.422);
    float3 c=mix(water,s.tint.xyz*light,mass);
    c+=rim*float3(.94,1.61,1.96);
    c+=float3(.28,.071,.011)*g.cabin.w*exp(-.226*distance(p,g.cabin.xyz));
    if(s.group>3.5){
        // 薄片边缘以掠射高光为主，中部含气量决定透射率。带孔的水膜不遮住后面的甲板与深水。
        float stretch=1.-smoothstep(.123,.873,abs(s.flow.y-.881));
        float strands=smoothstep(.274,.687,.427*large+.283*medium+.173*fine+.117*bubbles);
        float scatter=.179+.697*strands+1.731*fres+.939*rim;
        float3 transmitted=float3(.003,.079,.147)*(.514+.631*strands);
        c=mix(transmitted,s.tint.xyz*scatter,.319+.681*mass);
        alpha=s.tint.w*smoothstep(.013,.396,z-s.depth)*smoothstep(.257,.593,cloud)*(.851+.317*stretch);
        if(s.group>4.5){
            float lobe=pow(saturate(dot(sky,normalize(float3(-.43,.743,.417)))),17.);
            c+=float3(.319,.689,.971)*lobe*(.113+.674*mass);
            alpha=saturate(alpha*(.616+.76*mass));
            if(g.cue.x==8.&&s.group>6.301&&s.group<6.47){
                // 离开托架的薄水片不断开孔。较远的剪切层只在交叠处呈白色，单层保留下面的暗流。
                float tear=skyNoise(shear(p*float3(3.93,7.67,4.16)-float3(-6.1,-1.41,7.37)*(t-24.34)),tex);
                float field=.467*tear+.273*fine+.161*medium+.099*bubbles;
                float massLeft=smoothstep(.419,.617,field);
                alpha*=.116+.796*massLeft;
                c*=.371+.517*massLeft+.357*rim;
            }
        }
    }
    if(s.group>6.5){
        float sparkle=smoothstep(.417,.937,.237*fine+.31*dust+.347*bubbles+.247*cloud);
        float stretch=smoothstep(.237,.677,.317*large+.37*medium+.214*dust+.173*fine);
        float scatter=.31+.671*stretch+.281*fres+.371*rim;
        float silvery=pow(saturate(dot(sky,normalize(float3(-.571,.717,-.41)))),27.);
        float3 silver=float3(.191,.531,.811)*(.089+.491*silvery+.79*rim);
        c=s.tint.rgb*scatter+silver*(.183+1.871*sparkle);
        float film=smoothstep(.31,.716,cloud+.143*(dust-.47));
        alpha=saturate(s.tint.a*film*smoothstep(.012,.47,z-s.depth)*(.577+.671*stretch));
    }
    c=mist(c,p,g);
    if(g.cue.x==14.){
        // 迎浪与背浪两侧的薄层颜色取决于可见天空的占比。
        float front=1.-smoothstep(1157.,1194.,24.*t);
        float frost=smoothstep(1071.,1094.,24.*t);
        float3 through=float3(.166,.296,.461)*(.241+.759*frost)+float3(.096,.691,1.121)*g.sun.w;
        c*=mix(float3(1.),through,front);
        c+=float3(.371,.547,.581)*mass*(.11+rim+fres*1.46)*g.sun.w*(1.-front);
        alpha*=1.-.431*front;
        if(s.group>8.5){
            float rib=smoothstep(.419,.721,cloud+.216*(fine-.376));
            float land=smoothstep(.23,.81,.537*medium+.323*dust+.21*bubbles);
            float2 sw=float2(s.flow.x+1.741*cloud,s.flow.y*.373+.416*large);
            float strand=fb(sw*float2(3.736,.831)+fine);
            float net=smoothstep(.321,.721,.631*strand+.181*large+.271*medium);
            float side=smoothstep(12.937,31.141,p.y);
            float light=pow(saturate(dot(sky,normalize(float3(-.31,.673,.571)))),13.);
            float wall=gauss((p.x+13.477)/9.917);
            float outflow=gauss((p.x-18.131)/13.419);
            float crest=.121+.613*land+.61*net+.413*mass;
            float3 shore=float3(.071,.16,.236)*(.614+1.336*light+.716*fres);
            float3 blue=float3(.191,.427,.459)*(.387+.944*light+1.341*rim+.764*fres);
            float3 white=float3(.527,1.073,1.117)*(.144+.716*land+.527*net);
            float3 wave=shore+(blue*.69+white*.541)*g.sun.w;
            float high=gauss((p.y-26.41)/8.341);
            float cloudBreak=(.841*wall+.527*outflow)*high*land;
            c=wave*crest+blue*(.171+1.113*light)*fres;
            c+=float3(.089,.174,.143)*cloudBreak*(.519+1.661*light+.344*land);
            c+=float3(.167,.293,.341)*mass*(.23+1.176*rim)*(.213+.977*net);
            alpha=saturate(s.tint.w*smoothstep(.09,.961,z-s.depth)*(.193+1.17*net)*(.117+.934*rib)*(.52+.443*side));
            if(s.group>10.5){
                // 光从浪峰背后穿出，保留边缘破裂时细长的银线，中心保持深蓝。
                float phase=gauss((t-43.719)/.471);
                float swing=gauss((t-45.67)/.43);
                float stem=gauss((p.x-12.117)/6.941)*gauss((p.y-9.941)/8.471);
                float impact=gauss((p.x+2.471)/8.419)*gauss((p.y-2.384)/5.117);
                float left=gauss((p.x-18.419)/9.717)*gauss((p.y-18.39)/6.481);
                float edge=gauss((strand-.631)/.079)*(.414+.977*land);
                float3 sea=float3(.014,.056,.133)*(.171+.361*g.sun.w);
                float3 fringe=float3(.173,.679,1.187)*(.141+.761*net+.417*fres);
                float3 sun=float3(.671,1.117,1.216)*(.41+.613*net+.637*light+.431*edge);
                float3 lamp=float3(1.117,1.431,1.127)*stem*(.031+.411*swing);
                c=sea+fringe*(.071+.317*g.sun.w+.996*impact*phase);
                c+=sun*(.044+.461*g.sun.w+.917*left*phase+.717*swing*stem)+lamp;
                c*=.221+.697*land+.391*mass+.733*edge;
                // 薄膜被拉成断裂的竖向水筋，只让最薄的迎光边缘和夹带的气泡亮起。
                float lobe=gauss((medium-.63)/.137)*gauss((dust-.531)/.196);
                float split=smoothstep(.439,.687,.526*strand+.217*fine+.316*dust);
                float lead=gauss((p.y-4.161)/4.367)*gauss((p.x+3.416)/9.431);
                float thigh=gauss((p.y-9.43)/6.217)*gauss((p.x-8.316)/4.937);
                float shoulder=gauss((p.y-15.717)/7.417)*gauss((p.x-21.017)/11.317);
                float shine=saturate(.04+.467*g.sun.w+.411*phase*shoulder+.441*swing*thigh);
                float moving=.037+.27*lead+.27*thigh+.39*shoulder;
                float sheet=saturate(s.tint.w*smoothstep(.023,.731,z-s.depth)*(.031+.467*net+.214*edge)*(.044+.791*land)*(.046+1.671*split)*(.241+1.111*lobe));
                if(p.y<32.)sheet*=.431+.569*smoothstep(.131,2.217,p.y);
                alpha=saturate(sheet*moving*shine);
                c*=float3(.447,.836,1.197)*(.677+.336*split);
                c+=float3(.141,.371,.631)*(.314+.861*lobe)*g.sun.w;
                c+=float3(.611,.717,.617)*(1.317*phase*shoulder+.371*swing*thigh)*(.391+.766*edge);
            }else if(s.group>9.5){
                float palm=gauss((p.x-13.713)/10.441);
                float lightning=g.sun.w*(.856+3.161*palm);
                float3 key=float3(.141,.379,.661)*(.111+.714*land+.177*net);
                c=key*(.157+1.891*lightning)+float3(.341,.597,.761)*light*(.716+2.171*lightning);
                alpha=saturate(alpha*(.967+.416*palm)*(.181+.916*net));
            }
        }

    }
    return float4(c*alpha,alpha);
}
