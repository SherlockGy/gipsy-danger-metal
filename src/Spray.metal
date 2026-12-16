// 水粒子的出生点从动作历史缓存中读取。离开表面后只受重力、惯性和侧风作用。
struct Burst {float4 left,right,hit,back;};
struct Particle {float4 pos[[position]];float2 uv;float4 tint;float3 seed;float kind;float depth;};
float4 getWake(device const Burst *track,float age,uint side){
    float f=clamp(age*24.,0.,93.99);
    int k=int(f);
    return mix(side==0?track[k].left:track[k].right,side==0?track[k+1].left:track[k+1].right,fract(f));
}
float3 jitter3(uint u){return float3(hash(u),hash(u+535u),hash(u+13471u));}
constant float2 corners[6]={float2(-1,-1),float2(1,-1),float2(-1,1),float2(-1,1),float2(1,-1),float2(1,1)};
vertex Particle mediaVertex(uint id[[vertex_id]],uint num[[instance_id]],constant U &g[[buffer(0)]],device const Burst* tr[[buffer(1)]],device const float4 *anchors[[buffer(2)]],device const RainDrop *clouds[[buffer(3)]],constant float4x4 *bones[[buffer(4)]],device const float4x4 *history[[buffer(5)]],texture2d<float> disp[[texture(0)]]){
    float t=g.eye.w;
    float2 uv=corners[id];
    uint key=num*83471u+37u;
    float3 a=jitter3(key),b=jitter3(key+763u),c=jitter3(key+271u);
    float3 center=0.,vel=0.;
    float w=.1,h=.1,alpha=0.,kind=0.;
    float3 rgb=float3(.42,.601,.71);
    float3 rt=g.right.xyz,up=g.up.xyz;
    float life=1.,f=0.;
    if(num<34000u&&g.cue.x==10.){
        // 雨膜沿隔热套的分段接缝滑到前唇。脱离护圈时继承该点的三维速度，由侧风和重力带离炉口。
        bool steam=num<1840u;
        bool sheet=num<6240u;
        float life=.091+.247*b.y;
        float cycle=t/life+a.z;
        f=fract(cycle);
        float age=f*life;
        float when=t-age;
        float nozzle=floor(32.*a.x);
        float seed=nozzle+.514+.163*(c.z-.491);
        float angle=seed*(tau/32.)+.127*(a.x*32.-nozzle-.511);
        float rad=3.413+.217*(c.y-.5);
        float lip=2.421+.033*b.x;
        float2 shell=float2(cos(angle),sin(angle));
        float2 arc=rad*shell;
        float4 point=float4(arc.x*.833,-.614+.833*(.9948*arc.y-.10182*lip),
                            7.071+.919*(.10182*arc.y+.9948*lip),1.);
        float tick=4.+age*24.;
        uint i=uint(tick),stride=uint(g.extra.w);
        float3 p0=(history[i*stride+73u]*point).xyz;
        float3 p1=(history[(i+1u)*stride+73u]*point).xyz;
        float3 recoil=(p0-p1)*24.;
        float3 start=mix(p0,p1,fract(tick));
        float gust=fb(float2(7.419*angle,4.367*when));
        float splash=gauss((24.*when-659.17)/7.73)+.576*gauss((24.*when-676.7)/5.93);
        float crown=gauss((shell.y-.97)/.813);
        float drain=gauss((shell.y+.811)/.531);
        float pressure=.113+.797*crown+.493*drain+.441*splash;
        float channel=smoothstep(.347,.826,gust+.127*hash(uint(nozzle)+117u));
        float gash=2.431*(a.y-.5)+.337*sin(35.*angle-.73*t);
        float wind=1.67*(c.x-.5)+.693*shell.x+.743*gust;
        float3 flow=float3(wind,-1.51-1.31*drain+gash+.394*splash,.491+.911*b.z+.711*splash);
        if(steam)flow=float3(.93+2.21*c.x,.731+1.831*a.y,.47+.791*b.z);
        vel=recoil+flow;
        float3 acc=steam?float3(2.671,1.43,.41):float3(4.197,-9.81,-1.971);
        center=start+vel*age+.5*acc*age*age;
        vel+=acc*age;
        float3 axis=normalize(bones[4][2].xyz);
        float hit=dot(axis,center-g.core.xyz);
        float near=gauss((length(center-g.core.xyz)-3.041)/.947);
        float sparkle=pow(b.x,5.81);
        float direct=smoothstep(-.717,.89,shell.y+.27*shell.x);
        float warmth=.143+1.141*direct+.31*splash;
        float3 hot=float3(2.317,.141,.003)*warmth*near;
        float3 sky=float3(.147,.374,.761)*(.671+1.537*splash+.461*drain);
        // 薄水珠前向散射天空光，靠炉腔的背面才会映出橙色的反射。
        float facing=dot(normalize(g.eye.xyz-center),axis);
        float flank=smoothstep(.126,.317,dot(normalize(center-g.core.xyz),axis)-.193+.307*shell.x);
        float red=mix(.341,.013,flank)*(.737+.416*facing);
        float cold=mix(.327,1.071,flank);
        rgb=(.261+2.917*sparkle+.137*gust)*(hot*red+sky*cold);
        float alpha0=pressure*(.031+.871*channel)*(.321+.573*splash);
        if(steam){
            kind=1.;w=.031+.027*b.z+.184*age;h=w*(.517+.476*b.x);
            rgb=(.081+.329*gust)*(hot*.211+sky*.581);
            alpha=.077*alpha0;
        }else if(sheet){
            kind=1.;w=.009+.037*b.z+.053*age;h=w*(.337+.591*b.x);
            alpha=.271*alpha0;
        }else{
            w=.0014+.0057*pow(b.z,2.41);h=w*.713;
            alpha=(.394+.617*c.z)*alpha0;
        }
        alpha*=smoothstep(-.141,.47,hit);
    }else if(num<34000u){
        // 海浪迎风面碎裂，小颗粒顺风抛出，大粒子用体噪声表现雾沫。
        uint j=num;
        bool cloud=j<2800u;
        life=cloud?1.1+a.z:.52+.81*a.z;
        float epoch=floor(t/life+b.z);
        f=fract(t/life+b.z);
        float dt=f*life;
        float2 wind=float2(1.,.28);
        float2 seed=(fract(a.xy+float2(.676,.346)*epoch)-.5);
        float2 xz=seed*184.;
        xz+=round((g.eye.xz+g.fwd.xz*60.-xz)/184.)*184.;
        float4 base=swells(xz,t-dt);
        float4 off=disp.sample(wrap,xz/64.,level(0));
        float active=smoothstep(.191,.52,base.w+.92*off.x)*smoothstep(-1.,2.,base.y);
        center=base.xyz+off.yxz;
        vel=float3(6.+b.x*7.,1.64+4.*b.y,2.3+c.x*3.);
        center+=vel*dt;center.y-=(cloud?2.17:4.91)*dt*dt;
        if(cloud){
            w=1.+c.y*3.7+dt*2.;h=w*.422;
            alpha=.19*active;kind=1.;
        }else{
            w=.014+c.y*.046;h=.044+dt*.076;
            alpha=.63*active;
        }
    }else if(num<127000u){
        // 两条腿各自驱动一组弧形水墙、破碎的浪花和前景水珠。
        uint j=num-34000u,side=j&1u;
        bool cloud=j<4240u,sheet=j<12680u;
        life=cloud?1.7+a.z*1.58:1.05+1.83*a.z;
        float phase=t/life+b.z;
        float epoch=floor(phase);
        f=fract(phase);
        float dt=f*life;
        float4 foot=getWake(tr,dt,side);
        float hit=foot.w;
        float angle=tau*fract(a.x+.381966*epoch);
        float3 normal=float3(cos(angle),0,sin(angle));
        float front=.27+.73*smoothstep(-.92,.84,normal.z);
        float rad=3.31+.99*a.y+1.14*smoothstep(.4,1.,normal.z);
        center=foot.xyz+rad*normal;
        float impulse=1.19+hit*front*7.91;
        float turbulent=.46+.54*noise(float2(3.68*angle,(t-dt)*3.7));
        float speed=(3.1+impulse*1.59)*turbulent;
        vel=normal*(2.1+b.x*6.4+hit*1.66)+float3(1.,speed*(.33+.775*b.y),2.+5.8*hit);
        if(!sheet)vel+=float3(2.33*c.z,5.*c.x-1.33,c.y*2.81);
        center+=vel*dt;
        center.x+=1.043*dt*dt;center.y-=(cloud?4.29:4.905)*dt*dt;
        vel.y-=9.81*dt;
        float bias=pow(max(.0,dot(normal,g.sun.xyz)),2.);
        rgb*=.191+bias*.417+c.z*.276;
        if(cloud){
            w=.49+1.271*c.y+dt*1.221;h=w*(.621+.337*c.z);
            alpha=(.041+.112*hit)*(.42+c.x*.7);
            kind=1.;
        }else if(sheet){
            w=.224+c.y*.485;h=.231+b.x*.532+dt*.061;
            alpha=.714;kind=1.;
        }else{
            w=.007+pow(c.y,2.)*.068;h=w*1.14;
            alpha=.435+c.z*.473;
            rgb*=1.+3.1*pow(a.y,7.);
        }
        alpha*=smoothstep(-2.,.471,center.y);
    }else if(num<130000u){
        // 抱拳一瞬，掌沿附着的水向四周飞散，慢速的雾留在手指间。
        bool cloud=num<127610u;
        float dt=t-g.weather.z+.019-.151*a.y;
        // 在贴水仰拍的机位，雾滴随风偏航，离开被挤压的水膜后先消散，小水珠继续作抛物运动。
        float windward=g.cue.x==11.?smoothstep(.03,.43,dt):0.;
        life=cloud?(g.cue.x==11.?.947+.671*b.y:1.36+.86*b.y):.56+1.03*b.y;
        f=saturate(dt/life);
        float angle=tau*a.x;
        float3 dir=normalize(float3(1.84*(b.z-.5),cos(angle)+.31,sin(angle)));
        float speed=(cloud?3.42:7.96)*(1.+1.6*c.x);
        vel=dir*speed+float3(.8,2.18,0);
        center=tr[0].hit.xyz+dir*(1.37+c.y*.83)+vel*(dt*(1.-.25*dt));
        center.y-=4.91*dt*dt;
        vel.y-=9.81*dt;
        if(cloud){
            w=.27+.41*a.z+dt*.631;h=w*.641;
            kind=1.;alpha=.052*(1.-f);
        }else{
            w=.006+.022*pow(b.x,2.);h=w*1.161;
            alpha=.52*(1.-f);rgb*=.72+c.y*1.1;
        }
        if(g.cue.x==11.){
            center+=windward*dt*float3(1.716,-.819,.347);
            vel+=windward*float3(1.716,-.819,.347);
            w*=cloud?.817:.79;
            h*=cloud?.923:.847;
            alpha*=cloud?.299-.119*windward:.651-.237*windward;
            rgb*=float3(.681,.871,1.079);
        }
        if(dt<0.||dt>life)alpha=0.;
    }else if(num>=573624u){
        uint j=num-573624u;
        if(g.cue.x==9.){
            // 浑水中的大泡先被船台带进水下，再因浮力从不同深度升起。速度相对快速下潜的相机计算。
            float frame=t*24.;
            float first=gauss((frame-618.712)/3.731);
            float mid=gauss((frame-638.416)/6.536);
            float rear=gauss((frame-647.17)/4.711);
            float shine=first+.617*mid+.27*rear;
            bool chunks=j<13378u,near=j<76717u;
            float side=chunks?8.41:near?7.117:15.633;
            float3 observer=g.eye.xyz+g.fwd.xyz*(.36*side);
            float clock=t-25.74;
            float3 velocity=float3(3.771,1.417+2.91*c.x,-1.716);
            float3 drift=velocity*clock;
            // 上浮的大泡被浪底斜向扫出。涡核走过后，相机附近只剩较薄的一层细泡。
            drift+=float3(.494,-.56,.431)*sin(7.941*clock+.841);
            drift+=float3(-.166,.141,.396)*sin(3.514*clock+5.177*b.x);
            float radial=gauss((frame-621.771)/5.63);
            float dip=smoothstep(637.,653.,frame);
            float3 warp=float3(.416*sin(7.71*clock+tau*b.x),.617*sin(5.661*clock+tau*c.z),.637*cos(clock*6.819+tau*c.x));
            float3 q=fract(a+(drift+warp-observer)/side)-.5;
            center=observer+q*side;
            float dist=length(center-g.eye.xyz);
            float far=1.-smoothstep(.277,.487,max(abs(q.x),max(abs(q.y),abs(q.z))));
            float4 pos=project(center,g);
            if(pos.w<.71||abs(pos.x)>pos.w*1.19||abs(pos.y)>pos.w*1.19||far<.017)
                return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            float2 uv=pos.xy/pos.w;
            float stream=noise(center.xz*.691+float2(.78,-.381)*center.y-float2(t*.161,t*.416));
            float cusp=noise(center.yz*.416+float2(.33,.19)*center.x-float2(.461*t,-.371*t));
            float gate=smoothstep(.347,.714,.711*stream+.289*cusp);
            float wall=gauss((uv.x-.337)/.507)*smoothstep(-.461,1.237,uv.y);
            // 激流从高处沿灯箱两侧卷过。焦点落在灯杯时，只能辨认聚集的气泡束。
            float shoal=smoothstep(-.612,.317,uv.y)-.281*uv.x;
            float jet=first*(.33+1.116*gate)*(.316+1.019*shoal)+1.256*gauss((frame-626.217)/3.614)*(.174+.743*gate)+mid*(.126+3.121*wall)*(.14+1.173*gate);
            float burst=(jet+.16*rear+.081*gate)*(.861+.139*smoothstep(613.,616.,frame));
            float ring=pow(b.y,3.771);
            float radius=chunks?.0046+.047*ring:near?.0019+.0141*ring:.00143+.00973*ring;
            w=radius*(.83+.611*stream);
            h=w*(.721+1.03*b.z);
            float3 ray=normalize(center-g.eye.xyz);
            float3 vector=normalize(g.lampP[0].xyz-g.eye.xyz);
            float beam=gauss((dot(ray,vector)-1.)/.0716);
            float bounce=pow(max(.0,dot(-ray,normalize(float3(c.x-.517,.374,c.z-.913)))),2.);
            float light=.217+.39*beam+.471*bounce+.81*pow(c.y,5.714)+.117*g.sun.w;
            rgb=float3(.273,.936,1.617)*light*float3(.617+.89*b.x,.973,1.);
            rgb*=.817+.677*first+.43*mid+1.437*beam;
            alpha=far*burst*smoothstep(.689,1.739,dist)*(1.-smoothstep(5.731,12.47,dist));
            alpha*=chunks?1.32*smoothstep(.819,.921,hash(key+213479u))*(1.-.261*first):near?.057:.029;
            rgb*=float3(.883,1.114,.982)*(.813+.391*c.x);
            vel=velocity;
            kind=4.;f=.276;
        }else if(g.cue.x==12.&&j>=261370u&&t-fract(t/(.361+.817*c.z)+b.z)*(.361+.817*c.z)>36.31){
            // 膝甲撞浪后，近侧浪缘再抛出一层离散的白水。出生在后缘的水滴跨过峰顶时才暴露在镜头里。
            float period=.361+.817*c.z;
            float cycle=t/period+b.z;
            f=fract(cycle);
            float age=f*period;
            float born=t-age;
            float enter=smoothstep(36.31,36.747,born);
            float frame=24.*t;
            float4 leg=getWake(tr,age,1);
            float u=born-37.37;
            float x=13.73*(fract(a.x+.641*floor(cycle))-.581)-.781*u;
            float front=17.47+.971*u-.067*x+.431*sin(2.17*u-.364*x);
            float z=front+.437+.77*(b.y-.53)+.27*(a.y-.5);
            float4 rise=stepReturn(float2(x,z),born);
            float2 flow=float2(1.719*x-2.417*u,3.614*u+.174*x);
            float scale=fb(flow);
            float strand=fb(flow*2.713+.883*scale);
            float holes=fb(flow*5.631+float2(strand,scale));
            float curl=(scale-.41)*1.641+(strand-.447)*.813+.461*(holes-.46);
            float collision=gauss((born-36.977)/.714)*gauss((x-1.053)/3.21);
            float peak=gauss((x+1.383+1.731*u)/3.716);
            float beat=gauss((born-37.971)/.731);
            float follow=smoothstep(38.114,39.53,born);
            float shortArm=gauss((x-1.173-.91*sin(u*3.411))/1.143);
            float tower=gauss((x+2.917+.563*u)/1.417);
            float horn=gauss((x-3.041-.831*sin(u*3.113))/1.381);
            float kick=gauss((born-36.807)/.417)*shortArm+.817*gauss((born-37.493)/.431)*tower+.717*gauss((born-38.031)/.543)*horn;
            float3 lip=float3(leg.x+x,rise.w-.367+curl*.391+.313*(a.z-.47)-.417*follow+.317*kick,leg.z+z+.466);
            float speed=1.496+1.416*collision+.831*beat+.619*peak+1.317*kick;
            float3 dir=float3(.319+.641*a.y+.863*curl,.316+.618*curl+.546*c.x,.971+1.361*b.x);
            float3 eddy=float3(a.y-.42,c.y-.49,b.y-.47);
            vel=dir*float3(1.137,speed,2.413)+eddy*2.911;
            vel.x+=.793*shortArm-.867*tower-.871*follow;
            center=lip+vel*age+float3(1.377,-4.905,.261)*age*age;
            vel+=float3(2.754,-9.81,.522)*age;
            float pulse=gauss((frame-907.117)/2.23)+.571*gauss((frame-915.741)/1.47)+.317*gauss((frame-891.37)/2.416);
            float foam=smoothstep(.16,.711,.47*scale+.347*strand+.27*holes);
            float arc=gauss((x+.31+.617*u)/4.317);
            float turn=gauss((center.y-5.639)/1.381);
            float coat=smoothstep(2.71,5.31,center.y);
            float tuft=gauss((x-1.719-.87*sin(u*3.141))/1.748)+.941*gauss((x+2.417+.93*u)/1.446);
            float near=enter*(.033+.716*foam)*(.111+.791*arc)*(.173+.731*coat+.097*follow)*(.156+.773*tuft+.317*holes);
            float back=(.111+.657*turn+.346*coat)*(.291+.911*foam)*(.567+.677*kick+.297*arc+.377*holes);
            float speck=step(.721,holes+.111*b.x);
            rgb=float3(.061,.291,.547)*(.141+.616*collision+.513*peak+.237*follow)*back;
            rgb+=float3(.231,.677,1.117)*(.231+.671*arc)*pulse*back;
            rgb+=float3(.174,.243,.413)*(.117+1.417*speck)*(.117+.911*turn)*pow(b.x,2.13);
            // 越过浪尖的雾滴分为两群。近景的细粒由坡顶迎风面剥落，远处的水舌则在上升过程中继续解体。
            float plume=gauss((x+.913+u)/1.146)+.831*gauss((x-1.71+1.17*u)/1.073);
            float peakJet=gauss((born-37.24)/.323)+.71*gauss((born-38.637)/.453)+.737*follow;
            float torque=(.341+.913*plume)*(.171+.719*foam+.419*pow(holes,2.17));
            float chop=saturate(.147+.947*scale-.671*strand+.347*holes);
            float curlLift=.316+.617*torque*.641+.219*chop;
            float flip=gauss((born-37.464)/.251);
            float late=fmax(.0,follow-.17*flip);
            float force=gauss((born-38.827)/.491)+.917*late;
            float sprayHeight=rise.w-.211-.17*(1.-torque)+.127*chop+.213*(a.z-.5)-.13*force;
            float source=sprayHeight+.181*curlLift*curl-.124+.104*follow;
            float jet=gauss((x+.447+.391*u)/.917)*chop+.431*gauss((x-1.719+.614*u)/1.871);
            float hold=gauss((born-36.946)/.373);
            float toss=gauss((born-37.741)/.257);
            float waveWind=.217+.771*chop+.576*jet;
            float speedY=(1.531+.614*peakJet+.941*torque+.533*toss+.713*hold)*(.341+.71*c.x+.31*waveWind);
            float diffuse=pow(b.y,1.83);
            float3 lateral=float3(1.31*(b.x-.5)+.93*curl+.483+.861*waveWind, speedY+1.117*(a.y-.5), 2.447+2.931*b.x+.841*waveWind);
            float phase=gauss((born-37.317)/.331);
            float sourceT=gauss((x+2.417+.617*u)/1.737);
            lateral.x+=.711*phase-1.131*sourceT-1.417*follow-.747;
            // 从薄膜中分裂出来的水滴沿连续轨迹弹出，不在波峰上直接生成完整的发光轮廓。
            center.y=source+(lateral.y-.047)*age-4.905*age*age;
            center.x+=age*(lateral.x-vel.x+2.754*age);
            center.z+=age*(lateral.z-vel.z+.522*age)+.347;
            vel=lateral+float3(2.754,-9.81,.522)*age;
            float tint=gauss((center.x-g.legB.x+1.617+.917*u)/2.171);
            float burst=gauss((frame-901.711)/5.361)+.461*gauss((frame-892.71)/4.161);
            float fall=gauss((frame-937.117)/13.711);
            float splash=gauss((frame-907.213)/2.971)+.711*gauss((frame-915.417)/1.137);
            float ring=gauss((age-.357)/.347);
            float airy=(.191+.793*torque)*(.284+.917*foam)*(.347+1.113*chop);
            float intense=pow(a.x,4.137)*(.276+.771*torque);
            rgb*=.391+.571*plume;
            rgb+=float3(.077,.439,.721)*tint*(.287+1.03*follow+.913*phase+.571*splash)*(.133+.617*chop+.436*diffuse);
            rgb+=float3(.221,.61,.83)*intense*(.174+.317*tint+.714*splash);
            float bright=(.071+.783*ring)*enter*(.116+.971*arc)*(.107+.793*airy+.637*jet);
            float fade=.173+.661*follow+.429*fall+.217*burst;
            if(j<275370u){
                kind=1.;w=.043+.113*c.y+.067*age;h=w*(.446+.364*a.z);
                alpha=.109*bright*(.493+.211*fade);
            }else if(j<318370u){
                kind=1.;w=.017+.049*b.y;h=w*(.481+.313*a.y);
                alpha=.123*bright*(.491+.636*fade);
            }else{
                w=.0027+.011*pow(c.y,2.41);h=w*.391;
                alpha=.221*bright*(.591+1.141*speck+.841*diffuse)*(.571+1.16*fade);
            }
        }else if(g.cue.x==12.&&j<511370u){
            // 迎镜一侧浪唇的破碎轨迹。每颗水滴在出生时采样当时的膝盖位置、浪尖方向和波峰高度。
            bool mist=j<18660u,clump=j<46870u;
            float period=.361+.817*c.z;
            float cycle=t/period+b.z;
            f=fract(cycle);
            float dt=f*period,when=t-dt;
            float4 leg=getWake(tr,dt,1);
            float x=18.94*(fract(a.x+.71*floor(cycle))-.5);
            float pulse=gauss((when-35.469)/.641);
            float charge=gauss((when-34.911)/.46);
            float2 loc=leg.xz+float2(x,6.341);
            float4 jet=stepWave(loc,leg.xz,when);
            loc.y+=.16-jet.z+(c.x-.5)*1.611;
            jet=stepWave(loc,leg.xz,when);
            float4 top=swells(loc,when);
            float3 chop=disp.sample(wrap,loc/64.,level(0)).yxz;
            float trail=smoothstep(37.216,38.813,when);
            float3 spot=float3(loc.x,.104*top.y+jet.x*.791+.041,loc.y+stepLip(x,jet.w,when)*1.057+jet.z*.229);
            float silk=fb(float2(1.491*x,when*4.131));
            float fine=noise(float2(4.183*x,when*8.137));
            float roll=smoothstep(.367,.84,.71*silk+.43*fine);
            float edge=gauss((x-1.77)/6.473);
            float force=.47+.817*edge;
            float lift=(3.411+2.017*pulse*edge+1.861*charge*edge)*(.641+.621*roll);
            if(x<0.)lift+=2.431*gauss((x+4.717)/1.647);
            float2 lifeDrift=float2(4.147*x,when*6.741);
            float spin=noise(lifeDrift)-.51;
            float pull=noise(lifeDrift*2.47+spin)-.47;
            lift*=1.-.149*trail;
            vel=float3(.914+(a.z-.5)*3.631+pulse*1.797+1.316*spin,lift*(.441+.624*c.y+.172*pull),1.461+3.433*a.y+.413*pulse);
            // 从水舌外缘拉下的水珠延续母体的侧向速度，在逆风里与较慢的薄雾分层。
            float escape=gauss((when-35.432)/.826)*gauss((x-.39)/2.94);
            vel+=float3(4.461,1.861,.961)*escape*(.61+.79*b.y);
            center=spot+chop*1.417+vel*dt+float3(1.47,-4.905,0.)*dt*dt;
            center+=float3(0.,.27*(a.z-.5),.517*(b.y-.5));
            vel.y-=9.81*dt;
            float lip=smoothstep(.36,4.82,center.y);
            float shine=smoothstep(.426,.871,silk+.341*roll+.123*c.x);
            float key=.136+.761*roll+shine*.671;
            float3 beam=float3(.221,.659,1.198)*key*(.023+.683*lip)*(.647+.913*gauss((t-37.44)/1.243)+.617*trail);
            float teal=gauss((x+.143)/.741)*gauss((center.y-2.17)/.547)*(1.-.93*gauss((t-36.519)/.341));
            beam+=float3(.013,.799,.339)*teal;
            beam+=float3(.131,.911,1.317)*charge*edge*(.711+1.141*shine);
            float cover=smoothstep(.173,1.14,center.y)*force*(.386-.011*smoothstep(37.47,39.073,t));
            rgb=beam*(.34+1.267*pow(b.x,2.13));
            if(mist){
                kind=1.;w=.046+.149*dt+.111*b.y;h=w*(.396+.368*c.x);
                alpha=(.043+.111*b.y)*cover;
            }else if(clump){
                kind=1.;w=.031+.069*b.y;h=w*(.473+.316*c.x);
                alpha=.331*cover;
            }else{
                w=.0037+.0157*pow(b.y,2.77);h=w*.691;
                alpha=(.391+.61*c.x)*cover;
            }
            // 后脚迈出时上一股水落回膝下，离水的颗粒密度随抛射时刻降低。
            float recede=smoothstep(37.147,38.317,when);
            alpha*=1.-.907*recede;
            float clear=gauss((t-39.144)/.464)*gauss((center.x-g.legB.x+.131)/4.66);
            alpha*=1.-.811*clear;
            // 水体抛出的细滴会蒸散、减速。朝向天光的水珠露出微小的白芯，侧光保留水蓝色。
            float frost=pow(saturate(b.x),6.71);
            rgb*=.481+.211*b.x+.314*roll;
            rgb+=float3(.613,1.,1.217)*frost*(.077+.391*shine);
            float takeoff=gauss((when-35.51)/.916);
            float jetEdge=gauss((x-1.341)/4.31)*takeoff;
            float foamFace=gauss((center.y-5.73)/2.413);
            float aerosol=jetEdge*foamFace;
            float chargeDrop=gauss((t-35.31)/.166)*gauss((center.x-g.legB.x-.611)/1.039)*foamFace;
            rgb*=float3(.47,.573,.837)+float3(.737,.643,.691)*aerosol;
            rgb+=float3(1.327,3.714,4.216)*chargeDrop*(.413+.873*roll);
            if(mist||clump){
                w*=1.1+.739*aerosol;
                h*=1.11+.719*aerosol;
            }
            alpha*=.117+.411*smoothstep(35.613,36.311,t)+.67*aerosol;
            if(mist||clump)alpha*=.43;
            else alpha*=.771;
            // 风从迎浪面剥落细小水滴，近浪先挡住后浪，脱离浪尖后受重力作用。
            if(j>=148600u&&j<233600u){
                // 横浪被筋条剖开后，受压的一面向上泄水。上沿细束离开外壳再被横风折回。
                float fwd=24.*when;
                float offset=-4.337-.691*smoothstep(906.,947.,fwd);
                float slot=fract(a.x+.573*floor(cycle));
                float lane=(slot-.507)*2.747;
                float x=offset+lane+.161*spin;
                float z=3.841+2.131*(c.x-.411)+.214*pull;
                float4 wave=stepWave(leg.xz+float2(x,z),leg.xz,when);
                float nozzle=fb(float2(3.147*x+.731*z,5.417*when));
                float sheets=smoothstep(.349,.767,.731*nozzle+.371*roll+.117*pull);
                float hit=gauss((lane+.134)/.937);
                float gust=gauss((fwd-891.)/8.137)+1.41*gauss((fwd-930.)/11.94);
                float speed=(6.417+1.571*gust+2.41*hit)*(.683+.651*sheets);
                float3 start=float3(leg.x+x,.767*wave.w+.539*spin+.311*pull,leg.z+z);
                vel=float3(-2.319+1.443*slot+3.117*spin,speed*(.511+.771*a.z),1.311+2.317*a.y+2.136*pull);
                center=start+vel*dt+float3(1.317,-4.905,.843)*dt*dt;
                vel+=float3(2.634,-9.81,1.686)*dt;
                float cull=smoothstep(36.017,36.893,when);
                float mask=gauss((lane-.217)/1.714)*(.171+1.41*sheets)*cull;
                float line=gauss((center.x-g.legB.x+4.117)/1.817);
                float high=smoothstep(3.337,6.617,center.y);
                float catchLight=pow(b.y,4.17)*(.19+.717*high);
                rgb=float3(.087,.347,.817)*(.617+.861*high+.461*gust)*(.41+.91*sheets);
                rgb+=float3(.233,.749,1.141)*catchLight*(.191+.914*line);
                if(j<151200u){
                    kind=1.;w=.061+.111*b.y+.059*dt;h=w*(.394+.511*c.z);
                    alpha=.081*mask;
                }else if(j<163170u){
                    kind=1.;w=.019+.051*b.y+.011*dt;h=w*(.49+.473*c.z);
                    alpha=.196*mask;
                }else{
                    w=.0021+.0131*pow(b.y,3.317);h=w*.71;
                    alpha=.297*mask;
                }
            }else if(j>=233600u&&j<336800u){
                // 迎水侧外筋使沿腿排下的水改变方向。速度先向上和两侧分流，再受重力及同向横风作用。
                float drift=fract(a.x+.471*floor(cycle));
                float slope=-5.771+.317*sin(when*3.117);
                float offset=slope+4.131*(drift-.51)+.247*spin;
                float z=4.111+1.971*(c.x-.517)+.437*pull;
                float4 pulse=stepWave(leg.xz+float2(offset,z),leg.xz,when);
                float rim=gauss((offset+5.047)/1.537);
                float cap=gauss((24.*when-890.11)/6.474)+.886*gauss((24.*when-911.31)/5.17);
                float lobe=fb(float2(2.64*offset,when*4.117-.317*z));
                float tear=smoothstep(.347,.781,.717*lobe+.31*roll+.161*pull);
                float thrust=(6.411+1.416*cap+1.617*rim)*(.591+.617*tear);
                float3 start=float3(leg.x+offset,.861*pulse.w+.741*spin+.313*pull,leg.z+z);
                vel=float3(-1.171+1.21*drift+2.671*spin,thrust*(.491+.713*a.z),1.673+2.731*a.y+1.731*pull);
                center=start+vel*dt+float3(1.517,-4.905,.271)*dt*dt;
                vel+=float3(3.034,-9.81,.542)*dt;
                float loft=smoothstep(3.37,5.641,center.y);
                float bright=pow(b.y,5.417);
                rgb=float3(.166,.581,1.131)*(.31+.461*loft+.711*cap)*(.617+1.071*tear);
                rgb+=float3(.43,.617,1.171)*bright*(.71+.647*loft);
                float scatter=smoothstep(36.337,36.641,when)*(.277+.723*rim)*(.241+1.417*tear);
                if(j<237100u){
                    kind=1.;w=.027+.074*b.y+.036*dt;h=w*(.31+.491*c.z);
                    alpha=.048*scatter;
                }else{
                    w=.0021+.0091*pow(b.y,3.131);h=w*.67;
                    alpha=.137*scatter;
                }
            }else if(j>=336800u){
                float time=when-37.37;
                float side=15.11*(fract(a.x+.37*floor(cycle))-.553);
                float water=17.47+.971*time-.067*side+.431*sin(2.17*time-.364*side);
                float width=water+1.473*(c.x-.497);
                float4 coat=stepReturn(float2(side,width),when);
                float seed=fb(float2(1.4*side,3.97*when));
                float streak=smoothstep(.276,.69,seed+.171*spin);
                float kick=saturate(1.341*gauss((side+.811)/3.917)+.611*gauss((side+4.731)/1.17));
                float hurl=(.311+kick*.941)*streak;
                // 前方的水脊在横风下分裂成长度不一的细束，亮点只沿着靠近相机的外唇移动。
                float outside=smoothstep(904.,943.,24.*when);
                float fast=gauss((side+1.17+1.71*outside)/2.79);
                float speed=(1.491+1.217*hurl+.413*outside*fast);
                float3 start=float3(leg.x+side,coat.x-.083+.11*pull,leg.z+width+.817*coat.y);
                vel=float3(.71+1.316*a.z+2.317*spin,speed*(.481+.791*c.y+.19*roll),1.871+1.671*a.y+1.847*pull);
                center=start+vel*dt+float3(1.617,-4.905,.31)*dt*dt;
                vel.y-=9.81*dt;
                vel.x+=3.234*dt;
                float hot=gauss((center.x-g.legB.x+1.471)/1.937);
                float sun=gauss((t-37.1)/.614);
                rgb=float3(.197,.636,1.131)*(.243+1.116*hot+.719*sun)*(.179+shine+.893*roll);
                rgb+=float3(.196,.491,.616)*hot*pow(c.x,3.93)*1.41;
                rgb*=.641+1.537*pow(b.y,2.67);
                float fall=1.-smoothstep(37.711,39.417,t);
                float peak=gauss((side+.861)/2.913);
                float crop=smoothstep(877.,890.,24.*when)*(.217+.034*fall)*(.41+.634*fast);
                float dose=coat.y*crop*(.063+1.173*streak)*(.217+.457*kick+.379*peak);
                rgb*=.247+.471*hot+.191*fall+.267*fast;
                if(j<342300u){
                    kind=1.;w=.031+.071*dt+.049*b.y;h=w*(.416+.261*c.x);
                    alpha=.031*dose;
                }else if(j<359600u){
                    kind=1.;w=.007+.024*b.y;h=w*(.417+.221*a.z);
                    alpha=.079*dose;
                }else{
                    w=.00177+.0051*pow(b.y,2.771);h=w*.681;
                    alpha=(.617+.339*c.x)*dose;
                }
            }
        }else if(g.cue.x==8.&&j<163720u){
            // 尖浪与次浪分开发射。先在破碎瞬间求出海面与表层速度，再沿阻尼抛物线送出大小不同的飞沫。
            bool cloud=j<6160u;
            bool flake=j<23721u;
            bool close=b.z<.291;
            float period=(.186+.419*a.z)*(cloud?1.31:1.);
            float epoch=t/period+c.x;
            f=fract(epoch);
            float dt=f*period,when=t-dt;
            float frame=when*24.-573.;
            float q=(fract(a.x+.761*floor(epoch))-.563)*(close?6.271:15.377);
            float path=.523*frame+.00626*frame*frame+.112*q-.0091*q*q;
            float x=path+(a.y-.51)*.937+(close?3.39:.47);
            float2 tangent=float2(.743,.6693);
            float2 flow=float2(-.6693,.743);
            float2 uv=float2(-28.13,80.61)+tangent*q+flow*x;
            Wake u=wakeSample(uv.x,uv.y,when);
            float4 start=swells(uv,when);
            float rip=.611*sin(q*3.137+t*.34)+.333*sin(q*8.717-when*3.43)+.216*sin(q*23.11+9.71*when);
            float breakage=1.347*max(.01,.416+.76*rip);
            float lip=close?u.reach:u.foam;
            float load=smoothstep(.217,.663,lip)*u.weight;
            float3 particle=leewardSheet(start.xyz,u,when)+float3(0,.196*rip,.0);
            float axial=12.551+.291*frame+6.68*(c.z-.376);
            float strip=smoothstep(580.,585.41,t*24.);
            float sheared=1.-smoothstep(-.517,.791,q);
            float lateral=5.119*(b.y-.683)+1.73*cos(q*3.17+when*3.19);
            // 风从迎风坡挑起细粒，破碎的水舌带着惯性横越浪脊。
            lateral-=(2.811+3.891*strip)*sheared+1.13*breakage;
            lateral+=(1.-sheared)*1.927*(1.-strip);
            float2 hVel=flow*axial+tangent*lateral;
            vel=float3(hVel.x,-.027+1.191*b.x+1.171*breakage*c.y-.67*strip*sheared,hVel.y);
            // 小部分破裂的迎风水舌沿法向抬升，飞出浪顶才逐步散开。
            float sideWind=smoothstep(.717,3.,q);
            float spit=smoothstep(.417,.819,rip+.417*c.z);
            vel.y+=sideWind*spit*(2.19+2.17*a.y)+sheared*spit*(.437+.713*b.x);
            float drag=cloud?.19+.31*c.z:.611+.771*b.x;
            center=particle+vel*drag*(1.-exp(-dt/drag))+float3(-1.134,-4.905,1.417)*dt*dt;
            vel=vel*exp(-dt/drag)+float3(-2.268,-9.81,2.834)*dt;
            float reach=gauss((q-1.713)/1.837);
            float charge=gauss((t*24.-584.617)/4.214);
            float sunset=smoothstep(582.,585.,t*24.);
            float3 tint=float3(.137,.396,.573)*(.453+.653*sunset);
            tint+=float3(.013,.614,1.417)*reach*(1.+charge)*(.497+.771*b.z);
            rgb=tint*(.461+1.073*b.y+.531*c.y);
            if(cloud){
                kind=1.;w=.134+.276*dt+.257*c.y;h=w*(.436+.317*b.y);
                alpha=.021*load*(.139+breakage);
            }else if(flake){
                kind=1.;w=.019+.071*pow(c.y,1.33);h=w*(.271+.313*b.x);
                alpha=.113*load*(.131+breakage);
            }else{
                w=.0026+.011*pow(b.x,2.736);h=w;
                alpha=(.227+.267*b.x)*load*(.316+.809*breakage);
            }
            alpha*=(.721-.286*sunset)*(1.-smoothstep(589.616,592.311,24.*t));
            alpha*=1.-.871*gauss((q+.916)/2.127)*gauss((t*24.-586.74)/4.917);
            alpha*=1.-.83*gauss((t*24.-589.714)/2.411);
        }else if(g.cue.x==8.&&j<185710u){
            // 导引灯分成两束，越过浪尖的细水滴在海风中减速后沿重力回落。
            float frame=24.*t-573.;
            if(frame>18.171)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            bool mist=j<165941u;
            bool plume=j<172936u;
            float life=.166+.321*a.y;
            float phase=t/life+b.z;
            f=fract(phase);
            float dt=life*f;
            float age=frame-24.*dt;
            float2 right=float2(.743,.6693),forward=float2(-.6693,.743);
            float seed=fract(c.x+.619*floor(phase));
            float q=(plume?-.53+2.781*seed:-4.331+4.713*seed)+.036*age;
            float rimDrift=.18*sin(q*2.347+.216*age)+.17*sin(q*5.174-.131*age);
            float l=.523*age+.00626*age*age+.112*q-.0091*q*q+rimDrift+.471*a.z;
            float2 base=float2(-28.13,80.61)+q*right+l*forward;
            Wake peakWave=wakeSample(base.x,base.y,t-dt);
            float tail=gauss((q+.211)/.981);
            float ramp=gauss((frame-10.317)/3.837);
            float kick=gauss((frame-8.34)/4.311);
            float notch=sin(2.74*q+.43*age)+.617*sin(7.716*q-.163*age);
            float3 lip=leewardSheet(float3(base.x,peakWave.crest-.241,base.y),peakWave,t-dt);
            float drift=plume?-1.771+4.371*a.x:-(3.917+8.31*b.x+1.67*notch);
            float2 speed=forward*(12.551+.291*age+2.171*c.y)+right*drift;
            float height=plume?6.417+3.916*b.x+2.071*notch:3.417+4.671*b.y+1.771*notch;
            float drag=.31+.911*b.y;
            vel=float3(speed.x,height,speed.y);
            float3 wind=float3(-4.716,-9.81*drag,6.613);
            center=lip+wind*dt+(vel-wind)*(drag*(1.-exp(-dt/drag)));
            vel=mix(wind,vel,exp(-dt/drag));
            float load=(plume?ramp:kick)*(.411+.69*tail)*smoothstep(.03,.841,peakWave.foam);
            float sheared=smoothstep(.511,1.611,q);
            load*=plume?(.911+1.871*sheared):(.43+.317*tail);
            load*=.471+.91*smoothstep(-.93,.916,notch);
            rgb=(plume?float3(.09,.717,1.61):float3(.171,.617,1.136))*(.437+.973*a.z+.713*kick);
            if(mist){
                kind=1.;w=.086+.214*dt+.077*b.y;h=w*(.437+.313*a.z);
                alpha=.013*load;
            }else if(plume||a.x<.31){
                kind=1.;w=.011+.03*b.y;h=w*(.341+.211*c.y);
                alpha=.137*load;
            }else{
                w=.00193+.0071*pow(b.y,1.91);h=w;
                alpha=.531*load;
            }
        }else if(g.cue.x==14.&&t<48.79&&g.weather.x>=.001){
            // 灯罩下沿和两道腰线截下的雨，沿护腿前坡滑动，过接缝后离开湿表面。
            // 按水珠离开时刻插值肩至膝的变换，余速和空气阻力参与同一次曝光。
            bool knee=j<86916u;
            bool low=j<13116u;
            bool mist=j>=13116u&&j<16836u;
            float frame=t*24.;
            float bow=gauss((frame-1049.113)/7.713)+.141*gauss((frame-1067.31)/8.741);
            float stride=gauss((frame-1097.713)/14.813)+.314*gauss((frame-1117.81)/7.861);
            float hand=gauss((frame-1097.813)/7.973)+.436*gauss((frame-1118.41)/4.637);
            float late=gauss((frame-1155.91)/7.177);
            float load=0.;
            if(knee){
                uint leg=low?12u:13u;
                life=.139+.214*b.x;
                float cycle=t/life+a.x;
                f=fract(cycle);
                float age=f*life;
                float stamp=age*24.+4.;
                // 注入点由灯座下方的接缝延伸到大腿护板下缘。
                uint lo=uint(stamp),count=uint(g.extra.w);
                float mixStamp=fract(stamp);
                float3 loc=low?float3(-.141,-6.017,5.871):float3(.067,-6.117,5.879);
                float vein=floor(b.z*7.);
                float u=c.y;
                float offset=.339*sin(.619*vein+.337*u+1.391*(t-age));
                float rise=smoothstep(.341,.711,noise(float2(.871*vein,1.796*(t-age))));
                float curve=(.517+.791*rise)*(.714+.427*a.y);
                float roll=smoothstep(.131,.731,c.z);
                loc.y-=u*(low?6.37:12.781);
                loc.x+=.171*(vein-3.)+.761*(b.y-.39)+offset+.579*u;
                loc.z+=.536-.516*u+.217*(a.z-.471);
                float4 origin=float4(loc,1.);
                float3 x0=(history[lo*count+leg]*origin).xyz;
                float3 x1=(history[(lo+1u)*count+leg]*origin).xyz;
                float3 x2=(history[(lo+2u)*count+leg]*origin).xyz;
                float3 start=mix(x0,x1,mixStamp);
                float3 body=(start-mix(x1,x2,mixStamp))*24.;
                float scale=.614+1.113*roll;
                float3 axis=float3(.397+.611*(b.y-.491),-2.071,.643+.41*offset);
                float3 d=(history[lo*count+leg]*float4(axis,0.)).xyz;
                vel=body+scale*d*3.47+float3((a.z-.47)*5.716,(c.z-.417)*2.377,(a.y-.471)*5.117);
                float drag=mist?.291:.797;
                float3 wind=float3(-7.17,-9.81*drag,-4.11);
                float friction=drag*(1.-exp(-age/drag));
                center=start+wind*age+(vel-wind)*friction;
                vel=mix(vel,wind,friction/drag);
                float tail=gauss((vein-2.27)/2.314);
                float peak=.277+.814*gauss((u-.637)/.491);
                float sweep=.563+.811*smoothstep(.041,.79,u);
                load=low?(.127*bow+.153*stride):(.081+.936*stride+.163*late);
                load*=peak*(.341+.76*tail)*curve*sweep;
                w=.0037+.023*pow(c.x,2.471);
                h=.0041+.012*b.y;
                alpha=.747*load;
                kind=3.;
                if(mist){
                    kind=1.;w=.136+.397*pow(c.x,1.691);h=w*.619;
                    alpha=.061*load;
                }
                rgb=float3(.489,.613,.671);
            }else{
                // 水沿指缝甩出后上缘仍接住伴飞机光，余下的透明水珠在暗崖前落回海面。
                uint side=(j%5u==0u)?0u:1u;
                uint tap=16u*side+8u+((j/5u)%8u);
                life=.561+.893*b.z;
                f=fract(t/life+a.x);
                float age=life*f;
                float stamp=age*24.;
                uint lo=uint(stamp);
                float3 point=mix(anchors[32u*lo+tap].xyz,anchors[32u*(lo+1u)+tap].xyz,fract(stamp));
                float3 prior=mix(anchors[32u*(lo+1u)+tap].xyz,anchors[32u*(lo+2u)+tap].xyz,fract(stamp));
                float3 body=(point-prior)*24.;
                float n1=noise(float2(float(tap)*.614,(t-age)*2.171));
                float cut=smoothstep(.361,.713,n1);
                float sideSign=side==0u?-1.:1.;
                float fan=3.713*float(j%19u)+c.z*.14;
                float3 fling=float3(sideSign*(5.341+6.317*cut+3.613*a.y),-1.471+2.631*sin(fan),.534+3.313*cos(fan));
                vel=body*.917+fling+float3(4.116,3.316,3.637)*(c-.47);
                float drag=1.497+1.731*b.y;
                float3 breeze=float3(-6.61,-9.81*drag,-3.71);
                float friction=drag*(1.-exp(-age/drag));
                center=point+breeze*age+(vel-breeze)*friction+float3(.237,.117,.417)*(b-.5);
                vel=mix(vel,breeze,friction/drag);
                float light=side==0u?.397*bow+.691*hand:bow+.377*hand+.436*late;
                load=(.217+.861*cut)*(.616+.819*pow(c.y,2.71))*(.016+light);
                w=.0081+.037*pow(c.x,1.97);
                h=.011+.019*b.y;
                alpha=.51*load;
                kind=3.;
                if(j%11u==1u){kind=1.;w=.077+.29*a.y;h=w*.447;alpha=.109*load;}
                rgb=float3(.317,.717,.931);
            }
            alpha*=smoothstep(.4,3.3,center.y)*(1.-smoothstep(48.057,48.766,t));
        }else if(j<19760u&&g.cue.x==14.){
            // 远退时，斜向二次碎浪把一层雾沫甩出主浪。粒子跟随出生时的浪顶，之后受风与重力。
            life=.49+1.161*b.z;
            float cycle=t/life+c.x;
            f=fract(cycle);
            float age=f*life,then=t-age;
            if(then<48.84)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            // 上一脚的回水较低，按出生时间交叉发射，避免粒子跨两条浪线跳变。
            bool lower=then<51.187+.947*a.z;
            float x=(a.x-.5)*(lower?49.84:67.14);
            float z=lower?crossLine(x,then)-.931+6.771*(a.y-.5):132.7-10.216*(then-53.753)+13.53*(a.y-.5);
            float2 coord=float2(x,z);
            float3 chop=disp.sample(wrap,coord/64.,level(0)).yxz;
            float4 reflux=backwash(coord+2.761*chop.xz,then);
            if(lower)reflux=float4(float3(0.),kickWave(x,z,then).foam);
            center=swells(coord,then).xyz+reflux.xyz+chop*(1.+(lower?1.736:3.471)*reflux.w);
            vel=float3(.991+9.811*b.y,1.437+6.112*c.z,-7.771-6.277*a.z);
            if(!lower)vel+=float3(sign(x)*3.731,.573,-.776);
            center+=vel*age-float3(-1.173,4.905,0.)*age*age;
            vel.y-=9.81*age;
            rgb=float3(.213,.477,.619)*(.276+1.281*b.x);
            if(j<6170u){
                kind=1.;w=.293+1.017*a.z;h=w*(.57+.296*b.x);
                alpha=(lower?.151:.237)*reflux.w;
            }else{
                w=.017+.091*pow(c.y,2.36);h=w;
                alpha=(lower?.647:.877)*reflux.w;
            }
        }else if(j<19760u){
            if(g.cue.w!=1.)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            // 龙骨前端推开海水，下压的一舷溅起浪花。粒子取出生时刻的船位。
            bool spindrift=j<1280u;
            float cycle=t/(.589+.61*b.y)+a.z;
            life=.589+.61*b.y;f=fract(cycle);
            float dt=f*life,when=t-dt;
            float q=dt*24.;uint slot=uint(q);
            float4 hull=mix(tr[slot].back,tr[slot+1u].back,fract(q));
            float2 tangent=float2(sin(hull.w),cos(hull.w));
            float2 crosswind=float2(tangent.y,-tangent.x);
            float along=fract(a.x+.61775*floor(cycle))*18.8-9.07;
            float bow=smoothstep(1.,9.9,along);
            float side=b.z<.5?-1.:1.;
            float2 keel=hull.xz+tangent*along+crosswind*side*(3.16-2.64*bow);
            float4 base=swells(keel,when);
            float3 sea=disp.sample(wrap,keel/64.,level(0)).yxz;
            float level=base.y+sea.y;
            float submerged=level-hull.y;
            float power=smoothstep(-1.26,1.34,submerged+base.w*.92)*(.62+.36*bow);
            float2 drift=(1.39+3.27*power)*(.526+.614*c.x)*normalize(crosswind*side+bow*tangent);
            vel=float3(drift.x+1.362*c.y,1.39+(1.17+5.6*power)*a.y,drift.y);
            center=float3(keel.x,level+.131,keel.y)+vel*dt+float3(1.76,-4.905,0.)*dt*dt;
            vel.y-=9.81*dt;
            if(spindrift){
                w=.249+.763*b.x+dt*.977;h=w*.657;kind=1.;
                alpha=.044+.312*power;
            }else{
                w=.005+.039*pow(c.z,3.);h=w*1.173;
                alpha=.23+.69*power;
            }
            rgb=float3(.294,.474,.567)*(.434+1.224*pow(b.x,3.));
            rgb+=float3(.931,.486,.216)*g.cabin.w*exp(-.29*distance(center,g.cabin.xyz));
            rgb+=float3(1.32,.021,.001)*g.alarm.w*exp(-.217*distance(center,g.alarm.xyz));
            alpha*=1.-smoothstep(81.,143.,distance(g.eye.xyz,hull.xyz));
        }else if(j<138520u){
            // 沿主浪的移动波峰计算出生点。泡沫分成下坠的碎块和上卷的轻雾。
            bool cloud=j<25760u,flock=j<43760u;
            life=cloud?1.428+.996*a.z:1.14+1.279*a.z;
            float cycle=t/life+c.x;
            f=fract(cycle);
            float dt=f*life,when=t-dt;
            float weight=smoothstep(2.,9.,stormProfile(float2(0.,stormLine(0.,when)),when).z);
            if(weight<=0.)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            float x=(fract(a.x+.437316*floor(cycle))-.5)*274.;
            float z=stormLine(x,when)-.98+4.17*(b.z-.5);
            float2 q=float2(x,z);
            float4 water=swells(q,when);
            float3 chop=disp.sample(wrap,q/64.,level(0)).yxz;
            float3 peak=stormProfile(q,when);
            float power=smoothstep(6.,34.,water.y);
            float eddy=.73*noise(float2(x*.219,when*1.13))+.27*noise(float2(x*.736,when*2.742));
            float3 origin=water.xyz+chop*(1.+power*3.27);
            origin.y+=1.77*(eddy-.51);
            origin.z-=.72*power;
            vel=float3(3.297+5.371*b.x,1.96+7.31*eddy+3.781*(a.y-.5),-15.49-4.948*b.y+3.147*(c.z-.5));
            if(!cloud){
                vel.x+=6.42*(c.y-.5);
                vel.y-=flock?6.437:4.673;
            }
            float3 accel=float3(1.916,cloud?-3.476:-4.905,cloud?1.91:.561);
            center=origin+vel*dt+accel*dt*dt;
            vel+=accel*2.*dt;
            float shade=.186+.613*eddy+.278*b.z;
            rgb=float3(.44,.716,.81)*shade;
            if(cloud){
                w=(1.16+2.639*c.z+dt*2.417);h=w*.717;
                alpha=(.027+.14*power)*smoothstep(.29,.671,eddy);kind=1.;
            }else if(flock){
                w=.171+.973*c.z+.187*dt;h=w*(.71+.46*c.y);kind=1.;
                alpha=(.413+.483*c.x)*smoothstep(.17,.76,eddy);
                rgb*=.631+.67*pow(a.y,2.);
            }else{
                w=.011+.104*pow(c.y,2.44);h=w;
                alpha=.47+.44*c.z;rgb*=.49+1.73*pow(a.y,4.);
            }
            alpha*=weight*power*smoothstep(.75,3.24,center.y);
        }else if(j<185710u){
            // 取每个出生时刻的腿甲交点，并使用局部波峰压强调整水沫脱离速度。
            if(g.cue.x!=14.)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            bool cloud=j<141210u,clot=j<152420u;
            float launch=50.17+2.496*a.y;
            float dt=t-launch;
            life=1.849+1.844*c.y;
            if(dt<=0.||dt>=life)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
            f=dt/life;
            uint leg=j%2u;
            float side=leg==0?-1.:1.;
            float4 hip=getWake(tr,dt,leg);
            float a0=-.743+2.261*a.x;
            float2 radial=float2(side*cos(a0),sin(a0));
            float2 pos=hip.xz+radial*(4.147+1.334*(a.z-.42));
            float3 crest=stormProfile(pos,launch);
            float power=gauss((pos.y-stormLine(pos.x,launch)+.47)/9.716)*smoothstep(1.94,7.66,crest.x);
            float3 start=swells(pos,launch).xyz;
            float tear=noise(float2(5.477*a0+launch*3.661,launch*3.316))-.44;
            float speed=(.473+.527*b.y)*(.591+.564*power)+.587*tear;
            speed*=leg==0u?1.09:.896;
            float burst=smoothstep(.136,.679,noise(float2(a0*3.761+launch*2.173,launch*4.711)));
            speed*=.77+.39*burst;
            vel=float3(side*(4.61+9.42*c.x),8.83+11.53*c.z,-14.11+radial.y*5.137-5.71*b.x)*speed;
            float drag=cloud?2.16:4.49;
            center=start+vel*drag*(1.-exp(-dt/drag))+float3(1.293*dt*dt,-4.905*dt*dt,-.713*dt);
            vel=vel*exp(-dt/drag)+float3(2.586*dt,-9.81*dt,-.713);
            rgb=float3(.186,.347,.408)*(.516+.936*c.y+.43*tear);
            if(cloud){
                w=.643+1.086*b.y+.731*dt;h=w*.726;alpha=.019;kind=1.;
            }else if(clot){
                w=.061+.268*c.x;h=.084+.216*a.z;alpha=.332;kind=1.;
            }else{
                w=.008+.044*pow(c.y,3.417);h=w;
                alpha=.484+.412*a.z;
            }
            alpha*=power*smoothstep(.81,4.19,center.y)*(.23+.94*smoothstep(-.21,.24,tear))*(.119+.49*burst);
        }else{
            // 海水夹带的微气泡随上浮和横向涡流运动，反射弧朝向较亮的水面。
            float size=j<189891u?6.81:14.13;
            float3 offset=g.eye.xyz+g.fwd.xyz*(size*.32);
            float3 upflow=float3(.863,.84+2.671*c.y,-1.39);
            float3 q=fract(a+(upflow*t-offset)/size);
            center=(q-.5)*size+offset;
            float3 warp=float3(.38*sin(.94*center.y+t*2.189),.84*cos(.612*center.z+1.877*t),.35*sin(t*2.74+center.x));
            center+=warp;
            float len=distance(center,g.eye.xyz);
            float beam=.17+1.121*pow(saturate(dot(normalize(center-g.eye.xyz),normalize(float3(.168,.904,.411)))),2.);
            float stream=noise(center.xz*.569-float2(t*.147,-.186*t)+center.y*.249);
            w=(.0027+.047*pow(c.x,6.))*(.39+.74*stream);h=w*(.637+.413*b.x);
            vel=upflow;
            rgb=float3(.268,.67,.901)*beam*(.291+2.217*b.y);
            if(g.cue.w==4.){
                float source=exp(-.177*distance(center,g.lampP[0].xyz));
                float crash=gauss((t-24.79)*1.21);
                rgb+=float3(.064,.711,1.717)*source*(1.17+4.78*b.z);
                rgb+=float3(.072,.211,.317)*(crash+.337);
                float fold=.61+.21*sin(6.76*center.y+a.x*6.39)+.31*pow(b.y,3.71);
                w*=.871*fold;
                h*=.67+.27*fold;
                rgb*=.319+3.729*pow(b.x,3.71);
                float beamGate=gauss(length(normalize(center-g.eye.xyz)-normalize(g.lampP[0].xyz-g.eye.xyz))*2.136);
                rgb+=float3(.213,1.137,1.716)*beamGate*(.34+1.846*b.z);
            }
            kind=4.;f=.291;
            alpha=g.storm.z*smoothstep(.156,.693,len)*(1.-smoothstep(size*.46,size*.71,len))*(.143+.868*stream)*smoothstep(.131,.713,stream);
        }
    }else if(num>=311480u){
        RainDrop hit=clouds[num-311480u];
        if(hit.position.w<=0.)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
        center=hit.position.xyz;w=hit.position.w;
        vel=hit.motion.xyz;h=abs(hit.motion.w);
        alpha=hit.color.a;rgb=hit.color.rgb;kind=hit.motion.w<0.?1.:3.;
        f=.317;
    }else if(num>=295000u){
        // 先采样肩甲、护腕和手指的历史位置，再从排水口沿抛物线下落。
        uint n=num-295000u;
        uint tap=n%32;
        life=.58+.88*b.z;
        f=fract(t/life+b.x);float dt=f*life;
        float tick=dt*24.;
        uint lo=uint(tick);
        float3 start=mix(anchors[lo*32+tap].xyz,anchors[(lo+1)*32+tap].xyz,fract(tick));
        float3 drift=mix(anchors[(lo+1)*32+tap].xyz,anchors[(lo+2)*32+tap].xyz,fract(tick));
        float load=.18+.82*noise(float2(float(tap),1.16*(t-dt)));
        float3 momentum=(start-drift)*24.;
        float speed=length(momentum);
        vel=momentum*.71+float3(1.53+(.5-c.x)*1.71,-2.-a.y*1.47,c.z-.5);
        center=start+vel*dt*(1.-.24*dt)+float3(2.14,-4.905,0)*dt*dt+float3(.067*(a.x-.5),0,.149*(c.y-.5));
        vel.y-=9.81*dt;
        w=.0041+.017*b.y;
        h=w+.051;
        alpha=(.106+.224*load)*(.65+smoothstep(5.,17.,speed)*.134)*(1.-.73*gauss((t-g.weather.z-.116)*2.46));
        rgb=float3(.46,.694,.864)*(.329+1.477*pow(a.x,5.));
        if(tap%16<7u)alpha*=.781;
        if(center.y<-.4)alpha=0.;
    }else{
        // 相机附近以真实世界坐标布雨。不同距离的尺寸、速度和曝光分别积分。
        float area=num<170000u?23.:92.;
        vel=float3(7.+c.y*3.61,-17.4-a.x*8.6,1.21+2.07*b.z);
        if(g.cue.x==6.)vel=float3(-8.31-c.y*5.714,-16.7-a.x*9.1,-5.311-4.71*b.z);
        if(g.cue.x==13.){
            // 较小的飞沫更易被侧风带起。每个种子的速度保持连续，减轻同长同向的雨线。
            float carry=pow(a.y,2.13);
            vel=float3(-3.173-c.y*3.616,-7.219-11.17*a.x,-4.139-5.747*b.z);
            vel+=carry*float3(1.631-2.137*b.y,3.116,-1.341);
        }
        if(g.cue.x==14.)vel=float3(-5.814-c.y*4.131,-14.16-a.x*6.316,-3.313-2.37*b.z);
        float3 anchor=g.eye.xyz+g.fwd.xyz*(area*.39);
        center=(fract(b+(vel*t-anchor)/area)-.5)*area+anchor;
        float l=length(center-g.eye.xyz);
        w=mix(.0048,.021,saturate(l/48.))*(.429+1.271*a.y);
        h=.018;
        alpha=(.054+.278*pow(a.z,3.))*smoothstep(.86,4.1,l)*(1.-smoothstep(area*.67,area*.91,l));
        rgb=mix(float3(.131,.263,.389),float3(.658,.844,.944),pow(c.z,2.1));
        kind=2.;f=.31;
    }
    if(kind<3.9)alpha*=(1.-g.storm.z)*g.weather.x;
    if(g.cue.x<10.&&((num>=34000u&&num<127000u)||(num>=295000u&&num<311480u)))alpha=0.;
    if(g.cue.x==7.&&num<34000u){
        // 大浪破碎处只在迎光面出现蓝绿的薄雾。海水下的短波光不使飞沫变成一团白色蒸汽。
        float3 station=center-g.cart.xyz;
        float span=gauss((station.z-59.1)*.021);
        float port=gauss((station.x-9.21)/23.71)*span;
        float fall=smoothstep(1.71,6.87,center.y);
        float blue=.21+.791*port;
        if(kind==1.){
            rgb*=float3(.114,.419,.751)*(.49+.737*blue);
            alpha*=.231+.137*fall;
        }else{
            rgb*=float3(.141,.796,1.241)*(.431+.777*blue);
            alpha*=.61+.71*fall;
        }
    }
    if(g.cue.w==4.&&num>=130000u&&num<295000u){
        float whiteout=gauss((t-20.59)*2.79);
        if(g.cue.x==6.&&kind==2.){
            // 被近灯照到的雨滴反差高，未穿过光柱的水滴只保留一条深色长迹。
            float3 v=normalize(center-g.eye.xyz);
            float3 l=socket(bones,55,float3(-33.473,111.37,6.733));
            float3 q=normalize(l-g.eye.xyz);
            float sun=pow(max(0.,dot(v,q)),14.);
            float spray=noise((center.xz-float2(-9.1,-6.31)*t)*float2(.321,.193)+center.y*.073);
            float burst=gauss((t*24.-500.9)*.162);
            float mist=.72+1.17*spray;
            float flare=.487+.967*whiteout+.113*g.sun.w+2.231*burst;
            w*=.537+.743*pow(a.x,4.3);
            alpha*=mist*(.211+1.034*pow(b.y,3.7))*flare;
            rgb*=.273+.444*sun+.67*whiteout+.227*g.sun.w;
            rgb+=float3(.193,.322,.412)*pow(c.y,7.)*(6.717+7.91*whiteout+1.87*g.sun.w);
            alpha*=.197+2.314*pow(c.x,3.41);
            rgb+=float3(.111,.517,.971)*sun*burst*1.49;
        }
        alpha*=g.cue.x==6.?1.:g.cue.x==7.?.033+.393*g.sun.w:.42;
    }
    if(g.cue.x==11.&&num>=130000u&&num<295000u){
        // 风带着近雨穿过顶灯，背雨一侧的雨丝保留低亮度。近大远小的雨滴按距镜头远近分层。
        float3 q=center-g.anchor.xyz;
        float lit=gauss(length((q-float3(-4.41,8.913,10.24))*float3(.186,.141,.086)));
        float edge=gauss(length((q-float3(-12.16,1.49,18.41))*float3(.21,.217,.156)));
        float d=length(center-g.eye.xyz);
        w*=.681+.297*a.z;
        alpha*=(.049+.247*lit+.119*edge+.043*g.sun.w)*(.229+.931*smoothstep(5.14,21.71,d));
        rgb*=float3(.971,1.047,1.081)*(.946+.391*edge+.631*lit);
    }
    if(g.cue.x==13.&&kind==2.){
        float fog=noise((center.xz+float2(2.71,4.19)*t)*.178);
        alpha*=(.116+.229*g.sun.w)*(.194+1.097*fog)*(.466+1.073*c.x);
        w*=.69;
        rgb*=float3(.517,.911,1.089);
    }
    if(g.cue.x==12.){
        if(kind==2.)alpha*=.086;
        if(num<34000u||(num>=34000u&&num<127000u)){
            float side=gauss((center.x-6.8)/11.716);
            float wave=smoothstep(1.73,6.313,center.y);
            w*=kind==1.?.673:.241;h*=kind==1.?.667:.31;
            alpha*=kind==1.?.026:.183;
            rgb*=float3(.371,1.631,2.94)*(.106+1.116*wave)*side;
        }
    }
    if(g.cue.x==14.){
        // 远退时近场雨滴离焦，只有扫过灯柱的部分留下清晰的雨线。
        if(kind==2.){
            float squall=smoothstep(1251.,1296.,24.*t);
            float brace=gauss((24.*t-1097.31)/3.77);
            alpha*=.316+.071*squall+(.747*squall+.481*brace)*g.sun.w;
            w*=.813+.341*brace+.136*squall;
        }
        if(num>=34000u&&num<127000u)alpha*=.876;
        if(num>=573624u)alpha*=.917;
        if(num>=295000u&&num<311480u&&(num-295000u)%16u>=7u&&24.*t<1169.){
            float cycle=gauss((t*24.-1048.)/11.61)+gauss((t*24.-1097.)/7.611)+gauss((t*24.-1155.)/12.34);
            float beat=gauss((center.x-13.13)/7.37)*gauss((t*24.-1049.)/11.61);
            alpha*=.913+.391*cycle+.931*beat;
            w*=.89+.316*cycle+.44*beat;
            h*=.881+.367*beat;
            alpha*=.831+1.171*beat;
            rgb*=float3(.63,.71,.76)*(.61+.913*cycle+.731*g.sun.w+1.97*beat);
        }
    }
    if(kind>3.9&&g.cue.w==4.){
        float curtain=gauss((t-24.773)*2.61);
        alpha*=g.cue.x==8.?.133+.36*curtain:1.173;
    }
    float4 proj=project(center,g);
    if(alpha<.003||proj.w<.48||any(abs(proj.xy)>proj.w*1.42)||f>=1.||f<=0.)return {float4(-3,-3,-3,1),0.,0.,0.,0.,0.};
    if(kind!=2.)alpha*=smoothstep(0.,.126,f)*(1.-smoothstep(.41,1.,f));
    float3 pos=center;
    if(kind>3.9){
        float defocus=.0097*max(0.,1.-proj.w*.438);
        if(g.cue.x==9.){
            // 由物距和入瞳估计离焦斑。紊流把大泡拉扁，遵循视场各自的投影方向。
            float soft=1.-smoothstep(615.,625.,t*24.);
            defocus=.0096*(1.+2.019*soft)*saturate(1.-proj.w/g.focus.x)+.0057;
            alpha*=saturate(1.116*w*h/((w+defocus)*(h+defocus)));
            float2 axis=normalize(proj.xy/proj.w+float2(.814*(b.x-.5),.516+.617*c.y));
            float2 corner=float2(axis.y,-axis.x)*uv.x*(w+defocus)+axis*uv.y*(h+defocus+soft*1.841*h);
            pos+=rt*corner.x+up*corner.y;
        }else{
            alpha*=saturate(1.14*w/(w+defocus));
            pos+=rt*uv.x*(w+defocus)+up*uv.y*(h+defocus);
        }
    }else if(kind==1.){
        float angle=.52*(c.z-.5);
        if(num>=34000u)angle=6.28*c.x;
        float2 side=float2(cos(angle),sin(angle));
        float2 corner=side*uv.x*w+float2(-side.y,side.x)*uv.y*h;
        pos+=rt*corner.x+up*corner.y;
    }else{
        float2 motion=float2(dot(vel,rt),dot(vel,up));
        float2 v=normalize(motion+float2(.001,0));
        float z=proj.w;
        float defocus=min(.081,abs(z/g.focus.x-1.)*g.focus.y*.18);
        float radius=max(w,z*g.right.w*.000351)+defocus*(kind==2.?1.:.197);
        alpha*=min(1.,1.31*w/radius);
        float trail=length(motion)*(kind==2.?.004:kind==3.?.00131:.003);
        float2 corner=float2(v.y,-v.x)*uv.x*radius+v*uv.y*(h+trail+radius);
        pos+=rt*corner.x+up*corner.y;
    }
    if(num<311480u||num>=573624u){
        float3 delta=center-g.mask.xyz;
        float3 headAxis=g.search.xyz;
        float headSpot=coneFactor(normalize(delta),headAxis,.221);
        float gleam=pow(c.x,5.61);
        float glow=.62+5.14*gleam;
        if(kind==2.){
            float3 dir=normalize(center-g.eye.xyz);
            float back=saturate(dot(dir,g.sun.xyz));
            rgb*=.738+1.716*pow(back,3.)+g.sun.w*.674;
            // 远处落雨穿入伴航机的两条光束时才出现一闪而过的青色高光。
            for(int j=0;j<2;j++){
                float3 arm=marker(bones,j,2)-center;
                float3 thigh=marker(bones,j,1)-center;
                rgb+=float3(.893,.826,.611)*gleam*(2.91/(1.+len2(arm))+7.44/(1.+len2(thigh)));
                for(float s=-1.;s<1.5;s+=2.){
                    float3 down=center-projector(bones,j,s,t);
                    float3 delta=normalize(down);
                    float key=coneFactor(delta,beamAxis(j,s,t),.121);
                    float forward=pow(saturate(dot(delta,-dir)),4.531);
                    rgb+=float3(.164,.476,.814)*key*(.34+1.47*forward)*glow/(1.+len2(down)*.0019);
                }
            }
            float shiplight=g.cabin.w*exp(-.119*distance(g.cabin.xyz,center));
            rgb+=float3(1.69,.721,.286)*shiplight*gleam;
            rgb+=float3(3.41,.084,.014)*g.alarm.w*exp(-.141*distance(g.alarm.xyz,center))*gleam;
            rgb+=float3(1.,.89,.54)*headSpot*(.39+3.1*gleam)*exp(-.1*length(delta));
            float gust=.43+1.6*noise(center.xz*.041+center.y*.013-float2(.43*t,.01*t));
            alpha*=gust*(1.-.267*gauss((t-25.747)*.326));
        }
        rgb=mix(rgb,float3(.071,.168,.242),smoothstep(30.,214.,proj.w)*.741)*(1.+g.sun.w*1.65);
    }
    if(g.cue.x==14.){
        // 白水被暗崖遮住，只有向前喷出的水珠接住蓝色回闪。离开岸边切回海面高反光。
        float f=t*24.;
        float front=1.-smoothstep(1157.,1197.,f);
        float night=1.-smoothstep(1067.,1097.,f);
        float flash=smoothstep(.094,.931,g.sun.w);
        float low=1.-smoothstep(10.73,29.17,center.y);
        if(kind!=2.){
            float3 frost=float3(.143,.239,.291)*(.299+.713*(1.-night));
            frost+=float3(.167,.841,1.641)*flash;
            rgb*=mix(float3(1.),frost,front*(.367+.633*low));
            alpha*=1.-front*low*(.467-.26*flash);
            float back=1.-front;
            float edge=smoothstep(7.736,22.1,center.y);
            rgb*=1.-.481*back*(1.-edge);
            rgb+=float3(.716,1.067,.986)*g.sun.w*back*(.196+.741*edge)*(.27+1.046*a.z);
        }else{
            alpha*=1.-front*(.57-.373*flash);
            rgb*=mix(float3(1.),float3(.539,.736,.886),front);
        }
    }
    if(g.cue.x==14.&&num>=573624u&&t<48.79){
        // 偏离灯束中心的雨珠渐暗，只在轮廓外的分叉被逆光照亮。光强随距离和入射角衰减。
        uint slot=num-573624u;
        bool knee=slot<86916u;
        float3 axis=center-marker(bones,slot<13116u?0:1,1);
        float span=length(axis);
        float3 down=normalize((bones[slot<13116u?12:13]*float4(.077,-1.,.161,0.)).xyz);
        float cone=pow(saturate(dot(normalize(axis),down)),16.);
        float key=cone*(.426+2.714/(1.+.023*span*span));
        float shoulder=gauss((center.x-17.317)/7.76)*gauss((center.y-17.647)/6.37);
        float glow=pow(c.z,2.817);
        float back=.173+.719*g.sun.w;
        float3 warm=float3(.791,.891,.631)*(.176+.917*glow);
        float3 silver=float3(.619,.967,1.176)*(.463+1.736*glow);
        rgb=warm*key*(knee?1.611:.236)+silver*(knee?.713+key*1.316:.716+1.771*shoulder)*back;
        alpha*=knee?1.141:2.717;
    }
    float d=distance(center,g.core.xyz);
    rgb+=float3(.8,.13,.033)*exp(-d*.205);
    return {project(pos,g),uv,float4(rgb,alpha),a*127.+f*1.127,kind,proj.w};
}
fragment float4 mediaFragment(Particle p[[stage_in]],texture3d<float> tex[[texture(0)]],depth2d<float> depth[[texture(1)]],constant U& g[[buffer(0)]]){
    float2 uv=p.uv;
    float alpha=p.tint.a;
    float3 c=p.tint.rgb;
    if(p.kind>3.9){
        float d=sin(p.seed.y+6.17*uv.x+.719*g.eye.w);
        float q=length(uv+float2(.108*uv.y*d,.073*d+.171*uv.x*uv.x));
        float arc=gauss((q-.759)*7.91)*(.031+.863*saturate(.43*uv.x+uv.y));
        float sheen=gauss(length(uv-float2(.16,.492))*5.71);
        if(g.cue.x==9.){
            // 球冠周围的窄亮边与迎光面同时形成。不透明度随角度变化，泡心能够透出很暗的背景。
            float2 a=float2(.68,.46);
            float edge=gauss((q-.669)*4.41)*smoothstep(-.317,.746,dot(uv,a));
            float blur=saturate(1.021-p.depth/(g.focus.x*(.603+.397*gauss((g.eye.w*24.-617.)/2.031))));
            arc=mix(arc+.717*edge,.391*gauss(q*1.741),blur);
            sheen=mix(sheen+.31*gauss(length(uv-float2(-.417,-.121))*4.31)+.144*gauss(q*1.61),.536*gauss(length(uv-float2(.03,.107))*2.13),blur);
        }
        alpha*=saturate(.131+arc+sheen)*(1.-smoothstep(.727,1.,q));
        c*=.186+.89*arc+2.21*sheen;
    }else if(p.kind>.5&&p.kind<1.5){
        float3 a=p.seed+float3(uv*2.871,0);
        float n=.51*skyNoise(a,tex)+.281*skyNoise(a*2.11,tex)+.14*skyNoise(a*4.72,tex)+.068*skyNoise(a*9.87,tex);
        float r=len2(uv)+.96*(.482-n);
        alpha*=saturate(1.-r)*smoothstep(.18,.76,n);
        float z=viewZ(depth.read(uint2(p.pos.xy)),g);
        alpha*=smoothstep(0.,1.42,z-p.depth);
        c*=.701+.583*n;
    }else{
        alpha*=saturate(1.-abs(uv.x))*(1.-smoothstep(.41,1.,abs(uv.y)));
    }
    return float4(c*alpha,alpha);
}
