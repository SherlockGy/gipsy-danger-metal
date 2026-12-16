// 在可见表面之前积分探照灯的散射，利用不透明物体深度裁断体积光。
float shaft(float3 eye,float3 ray,float depth,float3 origin,float3 axis,float divergence,float span,float radius){
    float3 q=eye-origin;
    float b=dot(axis,ray);
    float d=max(.0004,1.-b*b);
    float u=(dot(q,axis)*b-dot(q,ray))/d;
    float t=clamp(u,.001,depth);
    float3 delta=q+t*ray;
    float z=clamp(dot(delta,axis),0.,span);
    t=clamp(dot(z*axis-q,ray),0.,depth);
    delta=q+t*ray;
    z=dot(delta,axis);
    if(z<0.||z>span*1.31)return 0.;
    float r=radius+divergence*z;
    float x=length(delta-axis*z)/r;
    float occ=saturate((depth-t)/r+.23);
    float angular=(.69+.76*pow(saturate(-b),4.))/sqrt(d+.034);
    return exp(-x*x*1.48)*angular*occ*pow(radius/r,.849)*exp(-z/span*2.)*(1.-smoothstep(.77,1.24,z/span));
}
// 在环绕的大视角中，灯束会由正对镜头转向侧逆光。把强度沿视线积分到遮挡面为止。
// 用最近点估计重要区间，离灯较近时也能连续穿过灯口所在平面。
float3 seaBeam(World world,texture3d<float> tex,float2 phase,float3 eye,float3 ray,float depth,float3 o,float3 axis,float3 c,float divergence,float span,float r0){
    float3 q=eye-o;
    float b=dot(axis,ray);
    float sqSin=max(.001,1.-b*b);
    float z0=clamp((dot(q,axis)-dot(q,ray)*b)/sqSin,0.,span);
    float pivot=clamp(dot(z0*axis-q,ray),0.,depth);
    float distanceSq=len2(q+pivot*ray-z0*axis);
    float width=r0+divergence*z0;
    float aperture=1.-smoothstep(2.81*width+1.67,5.18*width+4.31,sqrt(distanceSq));
    if(aperture<.0001)return float3(0.);
    float along=width*rsqrt(sqSin+.326*sq(divergence));
    float near=max(.091,pivot-3.16*along-1.41);
    float far=min(depth,pivot+3.16*along+1.41);
    if(far<=near)return float3(0.);
    float step=(far-near)/11.;
    float transmittance=0.;
    float weight=0.;
    float3 air=0.;
    for(int k=0;k<11;k++){
        float reach=near+(float(k)+phase.y)*step;
        float3 sample=q+reach*ray;
        float z=dot(sample,axis);
        if(z<0.||z>span*1.12)continue;
        float spread=r0+z*divergence;
        float radial=len2(sample-z*axis)/sq(spread);
        if(radial>6.91)continue;
        float amount=exp(-radial*1.49)+.321*exp(-radial*8.27);
        float falloff=pow(r0/spread,1.79)/r0;
        float power=amount*falloff*exp(-z*1.77/span-.0024*reach)*smoothstep(0.,r0,z)*(1.-smoothstep(.711,1.12,z/span));
        if(phase.x*24.>1032.5&&span==93.&&r0==.526){
            float coneEdge=1.-smoothstep(.847,1.514,radial);
            float flux=(.461+.416*coneEdge)*(.74+.731*smoothstep(1.,19.,z));
            power*=flux*(.791+.779*smoothstep(.674,1.17,radial));
        }
        float3 point=o+sample;
        if(point.y<13.81)power*=smoothstep(-1.2,1.21,point.y-swells(point.xz,phase.x).y);
        float3 flow=point*float3(.237,.351,.213)-phase.x*float3(1.381,-.327,.23);
        float mixin=.669*skyNoise(flow,tex)+.331*skyNoise(shear(flow)*2.78,tex);
        // 透过旋翼外侧的稀雾仍能看到灯束边缘，低空水沫团中的散射变化更大。
        bool airSearch=phase.x*24.>1032.5&&span==93.&&r0==.526;
        float clumps=smoothstep(.283,.741,mixin);
        power*=airSearch?.676+.483*clumps:.216+1.174*clumps;
        // 按贡献大小抽取一个雾点投射遮挡射线，随后在子帧间收敛。
        weight+=power;
        if(power>weight*fract(phase.y*17.31+float(k)*.618))air=sample;
    }
    if(weight<.00002)return float3(0.);
    float l=length(air);
    float start=max(.379,r0*1.321);
    transmittance=l>start+.011&&blocked(world,o+air*(start/l),air/l,l-start-.007)?.021:1.;
    float forward=pow(saturate(-b),6.);
    return c*weight*step*(.631+1.47*forward)*transmittance*aperture;
}
// 把取样集中在视线穿越灯束时最亮的区段。灯与雾点间实际投射遮挡射线，浪墙的光学厚度单独计算。
float3 beam(World world,texture3d<float> tex,float2 phase,float3 eye,float3 ray,float depth,float3 o,float3 axis,float3 c,float divergence,float span,float radius){
    if(phase.x>35.27)return seaBeam(world,tex,phase,eye,ray,depth,o,axis,c,divergence,span,radius);
    float broad=shaft(eye,ray,depth,o,axis,divergence,span,radius);
    if(broad<.00006)return float3(0.);
    float core=shaft(eye,ray,depth,o,axis,divergence*.38,span*.81,radius*.71);
    float3 q=eye-o;
    float b=dot(axis,ray);
    float d=max(.00009,1.-b*b);
    float near=clamp((dot(q,axis)*b-dot(q,ray))/d,0.,depth);
    float along=clamp(dot(q+near*ray,axis),0.,span);
    float lengthEye=clamp(dot(along*axis-q,ray),0.,depth);
    float width=(radius+along*divergence)*rsqrt(d+.039);
    float z=clamp(lengthEye+(phase.y-.5)*width*1.653,0.,depth);
    float3 site=eye+z*ray;
    float3 path=site-o;
    float len=max(.001,length(path));
    float3 direction=path/len;
    float t=phase.x;
    float visibility=1.;
    float visor=max(.247,radius*1.34);
    if(len>visor+.11&&blocked(world,o+direction*visor,direction,len-visor-.046))visibility=.025;
    if(site.y<6.||t>44.87&&t<55.41){
        float floor=swells(site.xz,t).y;
        visibility*=smoothstep(-.601,1.412,site.y-floor);
        if(t>45.19&&t<55.27){
            for(int k=1;k<5;k++){
                float3 sample=o+path*(float(k)*.2);
                visibility*=smoothstep(-1.62,1.71,sample.y-stormProfile(sample.xz,t).x);
            }
        }
    }
    // 大水滴偏向前向散射，细雾的相函数较宽，风向与可见雨滴一致。
    float3 w=site*float3(.226,.318,.239)-t*float3(1.563,-.214,.387);
    float density=.644*skyNoise(w,tex)+.257*skyNoise(shear(w)*2.43,tex)+.099*skyNoise(w*6.27,tex);
    float mu=dot(direction,-ray);
    float hg=.739/(pow(max(.001,1.261-1.022*mu),1.5));
    float inScatter=(.403+.746*smoothstep(.191,.743,density))*(.819+.184*hg);
    return c*(broad+.269*core)*visibility*inScatter*exp(-z*.00177);
}
float3 haze(float3 eye,float3 d,float depth,float3 light,float radius,float3 color){
    float3 l=light-eye;float t=dot(l,d);
    float h=length(l-t*d)/radius;
    float v=smoothstep(-radius*2.,-.05,depth-t);
    return color*(v*exp(-h*2.19)*smoothstep(0.,2.,t));
}
float3 mulPoint(float4x4 m,float3 v){return (m*float4(v,1.)).xyz;}
float3 mulAxis(float4x4 m,float3 v){return normalize((m*float4(v,0.)).xyz);}
float ao(float2 uv,float3 p,float dist,constant U& g,depth2d<float> tex,float2 sz,float jitter){
    if(dist>182.||dist<.01)return 1.;
    float2 h=1./sz;
    float3 a=pointAt(uv+h*float2(1,0),viewZ(tex.sample(pointEdge,uv+h*float2(1,0)),g),g)-p;
    float3 b=p-pointAt(uv-h*float2(1,0),viewZ(tex.sample(pointEdge,uv-h*float2(1,0)),g),g);
    float3 c=pointAt(uv+h*float2(0,1),viewZ(tex.sample(pointEdge,uv+h*float2(0,1)),g),g)-p;
    float3 d=p-pointAt(uv-h*float2(0,1),viewZ(tex.sample(pointEdge,uv-h*float2(0,1)),g),g);
    float3 n=normalize(cross(len2(c)<len2(d)?c:d,len2(a)<len2(b)?a:b));
    if(dot(n,p-g.eye.xyz)>0.)n=-n;
    float radius=min(.115,2.5/(2.*g.right.w*dist));
    float occlusion=0.;
    for(int j=0;j<24;j++){
        float l=(float(j)+.67)/24.,angle=j*2.399963+jitter*tau;
        float2 offset=round(float2(cos(angle),sin(angle))*(1.+l*l*radius*sz.x))*h;
        float2 xy=uv+offset;
        float3 r=pointAt(xy,viewZ(tex.sample(pointEdge,xy),g),g)-p;
        float len=length(r)+.0001;
        occlusion+=max(0.,(dot(n,r)-.012)/len-.062)*(1.-smoothstep(.4,3.7,len));
    }
    return max(.224,exp(-3.74*occlusion/24.));
}
// 排汽口位于鞋跟与足尖旁。沿射线采样膨胀中的三维涡，积分消光并从底部工灯取色。
float4 steam(float3 eye,float3 d,float depth,float3 center,float3 light,float radius,float t,float offset,texture3d<float> tex){
    float3 diff=eye-center;
    float dist=-dot(diff,d);
    float halfSpan=4.38*radius;
    float start=max(.1,dist-halfSpan),end=min(depth,dist+halfSpan);
    if(end<=start||abs((diff+dist*d).z)>halfSpan)return float4(0,0,0,1);
    float3 scatter=0.;
    float trans=1.;
    for(int k=0;k<21;k++){
        float b=(k+offset)/21.,delta=(end-start)/21.;
        float3 a=(diff+d*mix(start,end,b))/radius;
        if(a.y<-.12||a.y>7.)continue;
        float height=a.y;
        float spread=.31+.347*height;
        a.z+=.37*height+.211*sin(height*1.83+t*1.841);
        a.x-=height*.182+.171*sin(height*1.71-t*2.71);
        if(dot(a.xz,a.xz)>sq(2.76*spread))continue;
        float3 q=a*float3(.94,.698,.934)+float3(.141*t,-1.766*t,.473*t);
        q.xz+=.469*(float2(skyNoise(q*.53,tex),skyNoise(q*.61+4.,tex))-.5);
        float rho=skyNoise(q,tex)*.496+.262*skyNoise(shear(q)*2.31,tex)+.161*skyNoise(q*5.83,tex)+.081*skyNoise(q*11.2,tex);
        // 小口径蒸汽排放的边缘涡流比开放水面更密，损失的核心密度由卷回的热气补偿。
        float plume=skyNoise(q*4.71+.436*shear(q)+rho*.577,tex);
        float shred=skyNoise(shear(q)*12.64+plume*.81,tex);
        float ridge=.714*rho+.191*plume+.139*shred;
        float density=exp(-1.416*len2(a.xz)/sq(spread))*smoothstep(.463,.571,ridge);
        density*=smoothstep(-.12,.46,height)*(1.-smoothstep(1.67,5.96,height));
        float opacity=1.-exp(-density*delta*2.86);
        scatter+=light*trans*opacity/(.461+.46*height*height);
        trans*=1.-opacity;
    }
    return float4(scatter,trans);
}
// 额灯周围的细雾有两个尺度。背景风场沿吊装口横向流动，近灯处的热空气沿高温罩抬升。
// 每一次曝光在有限的光锥里独立采样，自遮挡来自同一盏灯的几何可见性。
// 开闸时的斜雨由不同距离的雨带组成，风速、落速决定雨线长度和倾角。
// 在世界坐标内追踪每个水滴的局部轨道，按孔径、物距和遮挡深度计算可见面积。
float bayCurtain(float3 eye,float3 ray,float len,float t,float3 center,float focus,float aperture,texture3d<float> tex){
    float3 lateral=normalize(float3(.693,0,.721));
    float3 front=float3(lateral.z,0,-lateral.x);
    float gain=0.;
    float tail=focus*.91;
    float advance=max(.19,dot(ray,front));
    float3 base=eye+ray*min(len,21.);
    float gust=skyNoise(base*float3(.371,.147,.291)+t*float3(1.139,1.741,.231),tex);
    for(int i=0;i<9;i++){
        uint key=uint(i)*301997u+877u;
        float portion=.161+.103*i+.044*hash(key);
        float plane=dot(front,center)-tail*(1.-portion);
        float dist=(plane-dot(front,eye))/advance;
        if(dist<.73||dist>len)continue;
        float speed=12.41+7.21*hash(key+343u);
        float wind=speed*(.273+.337*hash(key+661u)+.077*sin(t*.873+float(i)));
        float2 fall=normalize(float2(-wind,-speed));
        float2 axis=float2(-fall.y,fall.x);
        float3 world=eye+dist*ray;
        float2 pos=float2(dot(world,lateral),world.y)+float2(wind,speed)*t;
        float2 spacing=float2(.173+.312*hash(key+317u),.37+.336*hash(key+8141u));
        float2 grid=float2(dot(pos,axis),dot(pos,fall))/spacing+float2(.617,-.331)*float(i);
        uint2 id=uint2(floor(grid)+8192.);
        float2 spot=(fract(grid)-.211-.578*float2(hash2(id+key),hash2(id+key+416u)))*spacing;
        float diameter=.00203+.0056*hash2(id+key+727u);
        float blur=abs(1.-dist/max(1.,focus))*aperture;
        float major=diameter*1.371+.006*hash(key+351u);
        float width=sqrt(major*major+blur*blur*.46);
        float alignment=spot.x+(gust-.5)*.12*spot.y;
        float shine=hash2(id+key+5749u);
        float cross=gauss(alignment/width)*gauss(spot.y/(.033+.044*shine+blur));
        float3 q=world*float3(.407,.534,.264)+float3(1.691,2.876,.631)*t;
        float spray=smoothstep(.37,.72,.381*gust+.619*skyNoise(q,tex));
        gain+=cross*(major/width)*shine*shine*(.142+2.177*spray);
    }
    return gain;
}
// 掠过肘下后回望低空雨带。用世界深度分层，每滴雨受同一斜风加速。
// 以快门内的真实时间采样入瞳偏移与落差，在机体之前截止，避免把水线画在被钢面遮住的位置。
float2 galeRain(float3 eye,float3 d,float len,float t,float turbulence,float jitter){
    float az=abs(d.z);
    if(az<.153)return 0.;
    float heading=d.z>0.?1.:-1.;
    float time=t-45.71;
    float rainZ=eye.z+4.37*time;
    int first=int(floor(rainZ/3.647));
    float sum=0.,silver=0.;
    for(int j=0;j<15;++j){
        int index=first+(heading>0.?j:-j);
        uint k=8197u*uint(index+1021)+711u;
        float z=3.647*(float(index)+.134+.739*hash(k));
        float along=(z-rainZ)/d.z;
        if(along<2.07||along>=len)continue;
        float fall=14.16+6.316*hash(k+31u);
        float2 vel=-float2(fall*(.367+.191*hash(k+581u)),fall);
        float2 axis=normalize(vel),crosswind=float2(-axis.y,axis.x);
        float2 uv=eye.xy+along*d.xy-vel*time;
        float2 period=float2(.137+.221*hash(k+71u),.417+.49*hash(k+551u));
        float2 tile=float2(dot(uv,crosswind),dot(uv,axis))/period;
        uint2 id=uint2(floor(tile)+32768.);
        float2 st=(fract(tile)-.17-.66*float2(hash2(id+k),hash2(id+k+97u)))*period;
        float spec=hash2(id+371u+k);
        float radius=.00366+.00616*hash2(id+19u+k);
        float spread=.00231+(.000339+.000169*jitter)*along;
        float width=length(float2(radius,spread));
        float span=.041+.039*spec;
        float edge=smoothstep(2.31,6.17,along)*(1.-smoothstep(31.,47.,along));
        float intensity=gauss((st.x+.074*st.y*(turbulence-.497))/width)*gauss(st.y/span)*edge;
        float glint=spec*spec*spec;
        // 高速风带卷出的几颗大滴仍沿相同速度场下坠。临近镜头的水滴反光会被拉成长线。
        if(t>50.7&&spec>.979){
            float flying=smoothstep(50.7,52.9,t)*smoothstep(.979,.999,spec);
            float trail=gauss((st.x+.077*st.y*(turbulence-.47))/(width*1.471))*gauss(st.y/.134);
            silver+=trail*flying*edge*radius/width*4.517;
        }
        sum+=intensity*(.184+1.136*glint)*radius/width;
        silver+=intensity*glint*glint*smoothstep(.17,.92,spec)*radius/width;
    }
    return float2(sum,silver)*smoothstep(.17,.39,az);
}
// 肩后电光穿过的雨带。沿风场设置不同深度的雨层，曝光期间同一滴水只沿自己的轨迹移动。
// 每个镜头样本都已经通过入瞳和快门积分，此处只保留水滴受剪切的瞬时长度。
float shoulderRain(float3 eye,float3 d,float len,float t,float modulation){
    float3 across=normalize(float3(.523,0.,.852));
    float3 front=float3(across.z,0.,-across.x);
    float heading=max(.237,dot(d,front));
    float base=dot(front,eye);
    float energy=0.;
    for(int j=0;j<13;++j){
        uint k=174917u*uint(j)+7133u;
        float offset=-74.311+1.931*float(j)+1.771*hash(k+615u);
        float u=(offset-base)/heading;
        if(u<2.4||u>=len)continue;
        float3 p=eye+u*d;
        float fall=5.71+11.3*hash(k+1771u);
        float wind=fall*(.141+.931*hash(k+887u));
        float2 vel=float2(-wind,-fall);
        float2 axis=normalize(vel),crossing=float2(-axis.y,axis.x);
        float2 uv=float2(dot(p,across),p.y)-vel*(t-40.);
        float2 period=float2(.083+.136*hash(k+91u),.319+.317*hash(k+137u));
        float2 grid=float2(dot(uv,crossing),dot(uv,axis))/period+float2(.437,-.292)*float(j);
        uint2 id=uint2(floor(grid)+8192.);
        float2 st=(fract(grid)-.193-.614*float2(hash2(id+k),hash2(id+k+71u)))*period;
        float spec=hash2(id+k+419u);
        float width=.0013+.00641*hash2(id+k+149u);
        float span=.011+.024*spec;
        float streak=gauss((st.x+.076*st.y*(modulation-.5))/width)*gauss(st.y/span);
        energy+=streak*(.113+2.291*pow(spec,4.31))*smoothstep(4.,13.,u);
    }
    return energy;
}
float3 illuminatedMist(float3 eye,float3 d,float depth,float3 light,float3 axis,float t,float offset,texture3d<float> tex){
    float3 q=light-eye;
    float projected=dot(q,d);
    float start=max(.01,projected-7.41),stop=min(depth,projected+6.21);
    if(stop<=start||length(q-d*projected)>8.13)return float3(0.);
    float shine=0.,lengthStep=(stop-start)/17.;
    for(int k=0;k<17;k++){
        float z=start+lengthStep*(k+offset);
        float3 pos=d*z-q;
        float h=dot(pos,axis);
        if(h<.04||h>10.81)continue;
        float r2=len2(pos-h*axis);
        float width=.184+.29*h;
        float relative=r2/sq(width);
        if(relative>8.11)continue;
        float3 wind=pos*float3(1.824,3.647,3.159)-t*float3(-3.715,1.638,2.046);
        float broad=skyNoise(shear(wind)*.401,tex);
        float bend=skyNoise(wind*1.117+broad*.716,tex);
        float detail=skyNoise(wind*3.839+shear(wind)*.916+bend*.497,tex);
        float curl=skyNoise(shear(wind)*9.31+bend*.817,tex);
        float density=.29*broad+.326*bend+.261*detail+.123*curl;
        float ripple=smoothstep(.367,.641,density);
        float beam=exp(-1.63*relative)*(1.+.417*exp(-7.41*relative));
        shine+=beam*lengthStep*(.079+1.831*ripple)*exp(-h*.371)/(width+.13);
    }
    return float3(.726,.536,.239)*shine;
}
kernel void volumePass(texture2d<float,access::read> img[[texture(0)]],depth2d<float> depth[[texture(1)]],texture3d<float> tex[[texture(2)]],texture2d<float,access::write> dst[[texture(3)]],texture3d<float> earlier[[texture(4)]],texture3d<float> later[[texture(5)]],constant U& g[[buffer(0)]],constant float4x4 *bones[[buffer(1)]],World world[[buffer(2)]],uint2 id[[thread_position_in_grid]]){
    float2 sz=float2(img.get_width(),img.get_height());
    float2 uv=(float2(id)+.5)/sz;
    float z=viewZ(depth.read(id),g),t=g.eye.w;
    float3 eye=g.eye.xyz,d=ray(uv,g);
    float len=min(1100.,z/dot(g.fwd.xyz,d));
    float3 p=eye+len*d;
    float3 c=img.read(id).xyz;
    // 掠水镜头先求视线穿过的水体厚度，再积分细泡和水下散射光。
    float3 water=0.;
    if(g.storm.z>.0001){
        float dist=min(42.,len);
        float3 absorb=float3(.51,.173,.136);
        float3 atten=exp(-dist*absorb);
        float3 sun=normalize(float3(.168,.904,.411));
        float phase=.124+1.8*pow(saturate(dot(d,sun)),3.291);
        float through=0.;
        float total=0.;
        float jitter=fract(hash2(id)+g.fx.z);
        for(int k=0;k<18;k++){
            float x=(k+jitter)*dist/18.;
            float3 pos=eye+d*x;
            float2 surface=pos.xz-pos.y*sun.xz/sun.y;
            float3 q=float3(surface*.651-.437*t,t*.413);
            float variation=.524*skyNoise(q,tex)+.272*skyNoise(q*2.137,tex)+.204*skyNoise(q*6.172,tex);
            float shadow=smoothstep(.391,.681,variation);
            float3 co=pos*float3(.714,.591,.764)-float3(t*.33,t*.864,-t*.687);
            float particles=skyNoise(co,tex)*.616+.384*skyNoise(co*4.21,tex);
            float kx=exp(-x*.29);
            through+=shadow*particles*kx;
            total+=kx;
        }
        float rays=through/max(.01,total);
        float3 blue=float3(.0054,.089,.156)*(.31+phase*(.29+4.71*rays));
        water=c*atten+blue*(1.-atten);
        water+=float3(.006,.048,.074)*rays*phase;
        if(g.cue.w==4.){
            // 空气卷入海水后，一部分被浪头拖到镜头前。浓度在卷破区短时增大，随浮力回到水面。
            float f=t*24.;
            float churn=gauss((f-592.)/6.41)+.28*gauss((f-614.)/5.71);
            float descent=smoothstep(606.,642.,f);
            float over=g.cue.x==9.?1.:0.;
            float shadow=smoothstep(592.,609.,f)*(1.-over);
            float layers=0.,inLight=0.,slurry=0.;
            float3 caustic=float3(0.);
            float3 beamLamp=g.lampP[0].xyz;
            float ahead=dot(beamLamp-eye,d);
            float delay=length(beamLamp-eye);
            float diff=length(beamLamp-eye-ahead*d);
            float reached=smoothstep(-11.37,-.08,len-ahead)*smoothstep(.41,4.1,ahead);
            float visible=1.-smoothstep(1.27,2.94,diff);
            float dl=min(25.61,len+.919)/28.;
            for(int j=0;j<28;j++){
                float x=(j+jitter)*dl;
                float3 pos=eye+d*x;
                float3 column=pos*float3(.616,1.06,.631)-float3(1.761*t,1.27*t,.711*t);
                column+=.673*skyNoise(shear(column)*.137,tex);
                float eddy=skyNoise(column*.716,tex);
                float twist=skyNoise(shear(column*1.79+eddy*.337),tex);
                float streak=skyNoise((column+.719*twist)*4.171,tex);
                float flake=skyNoise(shear(column)*12.171+1.027*streak,tex);
                float foam=.389*eddy+.264*twist+.206*streak+.141*flake;
                float skin=exp(-max(.0,-pos.y)*.392);
                float scud=smoothstep(.437,.68,foam)*(.127+.483*skin+.891*churn);
                float gossamer=gauss((foam-.689)/.024)*1.77;
                float rho=.024+.476*scud+gossamer+1.773*churn*scud;
                float tr=exp(-layers);
                float att=1.-exp(-rho*dl);
                float3 to=pos-beamLamp;
                float w=exp(-length(to)*.093);
                float spill=.026+1.243*coneFactor(normalize(to),g.lampD[0].xyz,.461);
                float3 caustics=float3(.001,.069,.181)*spill*(.23+1.231*flake)*w*11.036;
                float3 white=float3(.061,.192,.261)*(1.23*churn+.056+.563*skin)*(.073+.927*foam+1.137*gossamer);
                slurry+=tr*att*gossamer;
                float shaft=smoothstep(.201,.831,twist+.16*streak-.107*eddy);
                caustic+=(caustics+white*(.08+1.73*shaft))*(tr*att);
                inLight+=tr*att*(.561*eddy+.291*twist+.149*streak);
                layers+=dl*rho;
            }
            float3 tint=float3(.082,.629,1.496);
            float lit=smoothstep(613.,627.,f);
            float spread=1.146+.039*delay;
            float flare=gauss(diff/spread)*2.23+1.43*exp(-diff*.534)+.291*exp(-diff*.217);
            float depthFade=exp(-.073*delay);
            float grad=smoothstep(.07,.881,d.y+.121);
            float tunnel=(.309+.591*grad)*(1.-.316*descent)*(1.-.692*shadow);
            water=water*tunnel+caustic*(.538+.311*churn)*(.915-.777*shadow);
            // 菱形光斑由水面折射形成，镜头下潜越深，其对比度越低。
            float3 ribbon=eye+d*8.93-float3(1.31*t,.91*t,1.07*t);
            float gash=skyNoise(shear(ribbon)*.51,tex);
            float folded=skyNoise(ribbon*float3(.814,2.47,1.181)+.76*gash,tex);
            float edge=smoothstep(.52,.813,folded);
            float shell=skyNoise(shear(ribbon*2.39+float3(.48,.117,.47)*folded),tex);
            float broken=skyNoise(shear(ribbon*11.916)+.671*shell,tex);
            float froth=smoothstep(.456,.813,broken*.37+shell*.44+folded*.26);
            float light=(.411+1.213*edge)*(.561+froth*1.231)*(.511+gash);
            water*=.537+.517*light;
            water+=float3(.041,.111,.173)*gauss((f-588.)/5.76)*(.411+.717*light);
            water*=float3(.974,1.,.911)*(.793+.19*grad);
            water+=float3(.019,.168,.281)*grad*over*(1.-.714*descent)*(.74+1.317*rays);
            water+=float3(.023,.09,.143)*slurry*slurry*(.211+1.179*edge)*(.196+.504*lit);
            flare*=1.+.637*light+slurry*.53;
            flare+=.281*gauss(diff*.179)*max(0.,edge+froth-.56);
            water+=flare*(.41+.817*inLight)*tint*(.079+7.671*lit)*depthFade*reached;
            water+=tint*lit*reached*visible*(.137+.783*inLight);
            water*=.91+.241*rays;
            if(g.cue.x==9.){
                // 以含气水体的光程估计车灯透射。近处涡流扰动表层折射，灯口的影像沿浑水被拉散。
                float first=gauss((f-614.01)/3.024);
                float middle=gauss((f-636.62)/6.754);
                float late=smoothstep(640.,652.,f);
                float rise=smoothstep(613.27,618.41,f);
                float churn=.39+1.371*first+middle;
                float2 axes=float2(dot(d,g.right.xyz),dot(d,g.up.xyz))/dot(d,g.fwd.xyz);
                float2 across=axes/float2(g.right.w,g.up.w);
                float3 path=beamLamp-eye;
                float3 sight=path/max(.41,dot(path,g.fwd.xyz));
                float2 spot=float2(dot(sight,g.right.xyz),dot(sight,g.up.xyz));
                float2 rel=(axes-spot)*640./g.right.w;
                float field=saturate(.493+.547*across.y+.097*across.x);
                float3 volume=eye+7.37*d;
                float3 plume=volume*float3(.421,.761,.539)-float3(.311,1.741,-.91)*t;
                float roll=skyNoise(shear(plume)*.437,tex);
                plume+=.756*float3(.721,.671,-1.913)*(roll-.5);
                float curl=skyNoise(shear(plume)*.811,tex);
                float rib=skyNoise(shear(plume*1.771+curl*.817),tex);
                float fractal=skyNoise(shear(plume*5.131+1.177*rib),tex);
                float sheet=skyNoise(plume*float3(8.31,19.67,12.33)+.967*fractal,tex);
                float spindrift=skyNoise(plume*43.17+sheet,tex);
                float striation=.361*curl+.261*rib+.173*fractal+.113*sheet+.092*spindrift;
                float flicker=smoothstep(.277,.707,striation);
                float veil=.277+1.237*inLight;
                float canopy=.024+1.241*pow(field,1.641);
                float shadowTrace=gauss((f-624.47)/4.761)+.617*gauss((f-647.571)/5.46);
                float back=smoothstep(-.467,.391,across.y+.367*curl-.137);
                // 机位刚没入水面时，浪顶的漫射光覆盖镜头上半部，随后扫向机位右侧。
                float crest=gauss((f-617.21)/2.374);
                float canopyFlash=gauss((f-626.316)/5.136);
                float shiver=gauss((f-632.017)/4.037);
                float3 charge=float3(.076,.393,.687)*first+float3(.019,.237,.346)*middle;
                float strip=gauss((across.x-.089*(f-615.54))/.611);
                float loft=smoothstep(.093,1.021,across.y+.177*(curl-.5));
                float slant=gauss((across.x-.214-.427*(curl-.5))/.467);
                charge+=float3(.01,.154,.289)*crest*(1.21-.607*across.x)*(.114+.986*loft);
                charge+=float3(.011,.171,.287)*loft*(2.821*canopyFlash*strip+2.116*shiver*(.126+.874*slant));
                float3 dye=mix(float3(.007,.036,.047),float3(.017,.131,.221),canopy);
                dye*=1.-.477*late;
                float3 seep=float3(.007,.043,.061)*(.19+.931*field)*flicker;
                float3 sky=dye+charge*(.164+.931*canopy)*(.651+.229*back+1.17*rays);
                sky+=float3(.017,.041,.067)*first*(.216+.966*field);
                float foam=.397+.461*flicker+.421*froth+.266*slurry;
                foam=mix(foam,1.097,.791*first+.41*middle);
                veil=mix(veil,.874,.813*first+.436*middle);
                water=sky*foam*veil+seep*(.19+.377*churn);
                water*=1.-.264*shadowTrace-.134*middle;
                float hazy=saturate(first+middle);
                water+=float3(.011,.036,.056)*(.46+.81*rays)*hazy;
                // 只保留穿过浑水的那一部分直射，浪面有少量双像。横向透射被水幕周期性切断。
                float2 offset=rel+float2(folded-.5,rib-.5)*34.61+float2(fractal-.5,broken-.5)*17.461;
                float span=.851+.007*middle+.153*rise+.237*first-.224*late;
                float nearBulb=gauss((f-622.3)/5.747);
                span+=.093*nearBulb;
                offset.y*=1.-.091*nearBulb-.331*late;
                float shimmer=gauss((f-627.47)/2.637);
                float hammer=gauss((f-646.347)/2.717);
                span*=1.+.147*shimmer-.019*hammer;
                float lamp=gauss(length(offset/float2(105.,77.))/span);
                float collar=gauss(length(offset/float2(159.,141.))/span);
                float raysOut=gauss(length(rel/float2(267.,207.)));
                float through=smoothstep(-6.17,-1.161,len-ahead);
                float single=(.237+.774*through)*(.431+.663*veil)*(.497+.716*flicker);
                float core=(.273+.833*rise)*(.811+.671*middle+.451*late);
                float3 bulb=float3(3.368,10.221,14.117)*lamp*core;
                bulb+=float3(.021,1.617,4.111)*collar;
                bulb+=float3(.003,.134,.746)*raysOut;
                float wedge=gauss((rel.x+99.)/219.)*gauss((rel.y-.014*rel.x)/29.13);
                bulb+=float3(.006,.187,.986)*wedge;
                bulb*=float3(.819,1.037,1.071)*(1.071+nearBulb*.441);
                float cork=gauss((f-621.116)/6.141);
                float occlusion=smoothstep(53.,161.,rel.y+.24*rel.x);
                bulb*=1.-.191*cork*smoothstep(68.,241.,length(rel));
                bulb*=1.-.471*cork*occlusion;
                bulb+=float3(2.36,6.117,6.931)*gauss(length(offset/float2(67.417,81.261)))*cork;
                float2 band=offset*.01;
                float waterAir=skyNoise(float3(band.x,band.y+f*.081,f*.071),tex);
                bulb*=.616+.811*waterAir;
                // 层流光圈被含气横涡偏折，同一块涡团同时偏转镜像和侧向光束。
                float3 eddies=(eye+d*6.37-float3(1.871,.719,-2.114)*t)*float3(.411,.717,.471);
                float slope=skyNoise(shear(eddies),tex);
                float ridge=skyNoise(shear(eddies*1.813)+.71*slope,tex);
                float cut=skyNoise(eddies*float3(6.231,9.313,4.09)+1.113*ridge,tex);
                float2 churnAxis=float2(slope-.5,ridge-.5);
                float2 ghost=offset-float2(12.,376.)+churnAxis*187.+float2(0,73.*(cut-.5));
                float trace=gauss(length(ghost/float2(117.,113.)));
                float reflected=gauss((f-640.61)/5.167);
                float3 secondary=float3(.021,.686,1.817)*trace*(.931+2.876*reflected);
                float bail=smoothstep(.131,.847,.469*edge+.531*flicker+.213*slurry);
                water+=bulb*single*(1.071+.314*crest+.229*late);
                water+=secondary*(.031+1.17*bail)*smoothstep(624.,639.,f);
                // 折返的灯光在水膜背后经过第二次散射，纹理被泡沫拉成断裂的光带。
                float folds=skyNoise(shear(volume*float3(.511,3.477,.914))+.433*rib+float3(-.611*t,.593*t,-.771*t),tex);
                float stream=skyNoise(shear(volume*float3(1.317,6.371,1.413))+.63*folds+float3(-1.836*t,1.473*t,.771*t),tex);
                float ribs=smoothstep(.397,.73,.21*folds+.197*stream+.096*sheet+.211*ridge+.286*slope);
                float glow=gauss((rel.x+17.+churnAxis.x*109.)/137.)*gauss((rel.y-273.+churnAxis.y*143.)/181.);
                water+=float3(.004,.783,2.114)*glow*(.011+1.779*ribs)*(.031+.339*middle+.493*nearBulb);
                float streaks=skyNoise(shear(sight+float3(13.73*plume.x,1.367*plume.y,11.671*plume.z)),tex);
                float streak=smoothstep(.406,.776,.766*streaks+.134*sheet+.1*curl);
                float peal=smoothstep(-.131,1.117,across.y-.416+.647*field);
                float pulse=.611*first+.513*middle+.226*nearBulb;
                water+=float3(.011,.137,.211)*peal*pulse*(.173+1.173*streak);
                water+=float3(.021,.067,.083)*pow(max(.0,slurry),1.41)*(.763+flicker);
                water+=float3(.014,.123,.257)*rays*(.441+1.41*trace)*flicker;
                water+=min(c,float3(.291,.731,1.049))*exp(-dist*.376)*(.041+.637*late);
                float stroke=gauss((f-624.37)/5.417);
                water+=float3(.003,.271,.717)*stroke*gauss((rel.x+14.)/131.)*gauss((rel.y-153.)/59.)*(.092+.731*flicker);
                water*=float3(1.044,.984,.996);
                water*=.863+.241*rise-.141*middle;
                float end=smoothstep(647.,653.,f);
                float blue=smoothstep(617.,621.,f)*(1.-smoothstep(642.,649.,f));
                water+=float3(.003,.037,.057)*(.37+.531*field)*blue;
                float shadow=smoothstep(.114,.914,across.x+.26);
                float3 glints=float3(.016,.076,.084)*end*gauss((across.x+.11)/.194)*gauss((across.y+.061)/.593);
                water+=glints*(.417+1.131*ribs);
                water*=float3(.931,.986,.951)*(.773+.29*field+.066*shadow);
                float heavy=smoothstep(616.,622.71,f)*(1.-smoothstep(647.,654.,f));
                float drive=1.-.147*heavy-.113*gauss((f-628.51)/1.729)-.081*gauss((f-635.3)/1.213)-.119*gauss((f-651.34)/1.911);
                water*=drive;
                float gleam=gauss((f-642.86)/3.937);
                float cold=smoothstep(-.14,.789,across.x);
                water*=1.-.234*gleam*cold*(.34+flicker)*gauss((across.y-.031)/.647);
                float occluder=gauss((across.x-.83)/.337)*gauss((across.y+.113)/.581);
                water*=1.-.284*occluder*cork*(1.-smoothstep(.14,1.136,water.g));
                water=mix(water,water*float3(1.021,1.673,1.436),smoothstep(652.73,654.12,f)*.51);
                float navy=gauss((f-639.)/4.43);
                float film=smoothstep(.117,.897,field)*(.19+.713*middle);
                water+=float3(.003,.024,.037)*film*navy;
                // 车体沉入浪下后，背光气膜与密度差的折射在暗部产生弯曲、断续的边缘。
                float3 boil=eye+d*5.87-float3(1.741,1.13,-1.571)*t;
                float grain=skyNoise(boil*float3(1.61,3.41,1.17)+1.37*slope+.967*ridge,tex);
                float vapor=skyNoise(boil*float3(4.13,13.71,3.11)+1.31*grain+.747*cut,tex);
                float mist=skyNoise(boil*float3(11.91,23.41,9.61)+1.427*cut+.723*vapor,tex);
                float shell=.419*grain+.214*ridge+.163*vapor+.114*slope+.09*mist;
                float creases=gauss((shell-.646)/.046)*smoothstep(.281,.716,cut)+.391*gauss((shell-.717)/.017);
                float foldedAir=.311*grain+.427*slope+.262*ridge;
                float outcrop=smoothstep(.27,.83,foldedAir);
                float growth=rise*(.263+.813*late+.441*canopyFlash+.114*middle);
                float flareBlock=smoothstep(.073,.576,dot(water,float3(.21,.71,.08)));
                float polar=1.-smoothstep(.39,.77,across.x-.103*slope);
                water*=1.+(.914*growth+.174*middle)*(outcrop-.519)*(.919-.717*flareBlock);
                water+=float3(.004,.131,.196)*creases*growth*(.14+1.713*light)*(.3+.716*polar);
                water+=float3(.014,.331,.516)*pow(max(.0001,shell),8.731)*growth*(.113+1.217*inLight);
                float bloom=gauss((f-614.021)/1.241);
                water+=float3(.017,.153,.222)*bloom*(.161+loft)*(.761+.411*across.x);
                water*=1.-.197*shimmer*polar*(.717+.283*loft);
                water*=float3(.857+.121*flareBlock,1.031,1.027);
                water+=float3(.003,.11,.168)*hammer*ribs*loft*polar*(.416+.717*field);
                // 卷起的泡束沿梁的外缘向上冲，光剪在狭小的间隙处短暂显影。
                float stem=gauss((across.x-.511-.173*churnAxis.x-.091*across.y)/.213);
                float keel=gauss((across.x+.241-.511*churnAxis.x-.21*across.y)/.316);
                float fringe=gauss((f-631.116)/4.937);
                float crossing=gauss((f-624.717)/3.371);
                float layer=(.314+.841*grain)*(.391+1.016*slurry);
                float nearSurface=smoothstep(-.474,1.21,across.y+.461-.731*churnAxis.y);
                float resin=smoothstep(.351,.714,.418*rib+.229*grain+.353*slope);
                float pathAlpha=.317+.811*resin;
                water+=float3(.009,.257,.741)*glow*crossing*pathAlpha;
                water+=float3(.011,.119,.273)*glow*stem*pow(shell+.216,3.44)*middle;
                water+=float3(.007,.091,.171)*stem*(.316+.679*nearSurface)*late*pathAlpha;
                water+=float3(.014,.143,.251)*gauss((across.x-.36)/.437)*nearSurface*fringe*layer*pathAlpha;
                water+=float3(.011,.094,.161)*keel*(.133+.811*resin)*late*(.241+.813*nearSurface);
                water*=1.-.213*fringe*polar*(1.-loft)-.106*crest;
                water*=1.-(.183*middle+.131*late)*(1.-nearSurface)*(.261+resin);
                float top=smoothstep(.117,1.17,across.y+.54*churnAxis.x);
                water+=float3(.011,.073,.159)*top*middle*(.33+1.139*gauss((across.x-.247)/.414))*(.596+.743*rib);
                // 还原灯杯背后的检修平台。钢梁遮住近岸散射光，侧栏琥珀灯在厚水中只留下折返的亮点。
                float transmission=smoothstep(636.,651.,f)*(1.-smoothstep(35.,61.,len));
                float beamHull=1.-smoothstep(.381,1.171,abs(across.x-.017));
                float height=smoothstep(.211,.941,field);
                float flareGate=smoothstep(.091,.49,dot(water,float3(.21,.71,.08)));
                float body=late*beamHull*(1.-height)*(1.-flareGate);
                water*=1.-.441*body-.186*late*(1.-flareGate)*(.531-.814*across.x);
                float root=gauss((f-617.712)/4.811);
                float sheeting=gauss((f-634.46)/6.771);
                float deep=smoothstep(637.37,647.81,f);
                float distant=smoothstep(.026,1.114,across.x+.216*(ridge-.5));
                float flecks=(.223+.917*pow(max(.0,grain),2.6)+.416*ribs);
                water+=float3(.007,.026,.047)*root*(.817+.716*grain)*(1.-distant)*(.776-.793*loft);
                water+=float3(.011,.131,.319)*saturate(shimmer+.617*fringe+.614*crossing)*gauss((across.x+.851)/.233)*(1.-field)*(.314+.713*ribs);
                water+=float3(.026,.113,.234)*sheeting*gauss((across.x-.217)/.416)*gauss((across.y+.286)/.494)*flecks*(.433+.614*flicker);
                water+=float3(.007,.037,.056)*deep*distant*(1.-nearSurface)*(.411+.711*streak+.914*outcrop);
                water*=1.-.214*deep*(.296+.679*top)*(1.-distant);
                float seam=gauss((across.x-.189)/.379);
                water*=1.-(.133+.223*top)*seam*top*(.411*rise+.713*middle+.161*late)*(1.-flareGate);
                water*=1.-.216*(1.-rise)*seam*(.517+grain);
                float entry=gauss((f-617.717)/3.116);
                float pump=gauss((f-625.671)/3.127);
                float wash=gauss((f-641.417)/4.341);
                float rearClear=smoothstep(644.,652.,f);
                // 左上方透过侧壁的漫光和正前方的车灯分别被浪底的高含气层吸收。
                float tuft=gauss((across.x-.66-.119*churnAxis.x)/.321);
                float rightLoft=smoothstep(.04,1.136,across.y+.214*ridge+.217);
                float surgeLight=gauss((across.x-.861)/.277)*gauss((across.y-.717)/.467);
                water+=float3(.021,.217,.397)*tuft*rightLoft*pump*(.414+.693*pathAlpha);
                water+=float3(.011,.481,1.114)*surgeLight*(.311*wash+.684*rearClear)*(.157+.914*resin+.267*creases);
                water+=float3(.004,.079,.123)*wash*gauss((across.y-.016)/.374)*(.926-.821*distant)*(.373+.736*ridge+.531*slurry);
                water+=float3(.011,.071,.157)*deep*polar*(.357+.677*ribs)*gauss((across.x-.178)/.219)*(.336+.737*nearSurface);
                float slopeFlash=gauss((across.x+.713)/.369)*gauss((across.y+.736)/.307);
                water+=float3(.023,.084,.119)*late*slopeFlash*(.347+.816*grain);
                water*=1.-.151*entry*(1.-loft)*(1.-flareGate)*(.837+.417*seam);
                water*=1.-.22*(wash+.331*late)*distant*gauss((across.y+.306)/.493);
                water*=1.+.14*gauss((f-630.)/2.14)*(.311+.487*resin);
                water*=1.-.147*pump*(1.-distant)*(.614+.611*resin);
                // 侧梁导流，表层大量小泡贴着板缝排出。深处镜像在波面斜入射时碎成短促光带。
                float3 sheetPos=eye+d*9.471-float3(.743*t,1.27*t,-2.147*t);
                float drift=skyNoise(shear(sheetPos*.614)+.517*grain,tex);
                float lateral=skyNoise(sheetPos*float3(1.411,6.437,1.213)+1.073*drift+.747*slope,tex);
                float wake=skyNoise(shear(sheetPos*float3(3.17,9.611,3.441))+.671*lateral+.171*vapor,tex);
                float wet=skyNoise(sheetPos*float3(6.611,23.41,8.74)+.717*wake,tex);
                float fiber=.441*lateral+.341*wake+.218*wet;
                float cusp=gauss((fiber-.745)/.069)*saturate(1.91*drift-.713);
                float kink=.58*(drift-.5)+.131*(lateral-.5);
                float current=gauss((across.y+.874-.076*(f-624.)+kink)/.301);
                float loop=gauss((across.x+.311-.174*across.y+kink)/.291);
                float under=gauss((across.x+.756)/.446);
                float cutLight=smoothstep(.46,.89,lateral+.21*drift);
                float silver=pow(max(.0,.814*fiber+.286*wet),12.11)*(.16+.617*resin);
                float foil=(.21+.86*current+.619*loop+.876*rearClear*nearSurface)*(.291+.813*polar);
                water+=float3(.049,.17,.277)*cusp*foil*(.047+1.043*rise);
                water+=float3(.197,.461,.816)*silver*foil*rise;
                water+=float3(.017,.071,.106)*rise*current*polar*cutLight*(.274+.471*creases);
                float3 accent=float3(.024,.161,.211)*entry*top*(.317+.516*outcrop);
                water+=accent*(.611+.317*polar);
                float flood=gauss((f-644.91)/5.33);
                float lastRay=gauss((across.x-.734)/.221);
                water*=1.-.117*flood*(1.-top)*(.76+.314*grain)*(1.-flareGate);
                water*=1.-.106*sheeting*polar*(.571+.642*resin)*(1.-loft);
                water*=1.-.111*seam*(flood+.293*rise)*(.713+.567*streak);
                water*=float3(1.-.076*deep,1.-.021*flood,1.-.097*deep);
                water+=float3(.004,.118,.219)*lastRay*gauss((f-642.416)/4.27)*rightLoft*loft*(.041+1.737*cutLight);
                float line=gauss((f-648.71)/3.064);
                // 拖带的含气水舌逐渐脱开灯箱。上层遇光，下层仍受横梁遮挡。
                float fan=gauss((f-632.631)/5.61);
                float ribbonLight=gauss((f-639.516)/6.713);
                float bottom=smoothstep(.271,1.18,-across.y-.214*(ridge-.5));
                float deepSky=gauss((across.x+.476)/.514)*top;
                float depthCloud=.417+.591*cutLight+.217*drift;
                water+=float3(.017,.127,.196)*deepSky*depthCloud*(fan+.717*ribbonLight);
                water+=float3(.011,.066,.096)*tuft*crossing*depthCloud*gauss((across.y+.093)/.567);
                water+=float3(.009,.063,.141)*fan*gauss((across.x-.513)/.391)*depthCloud*(.13+.61*cutLight);
                water+=float3(.009,.096,.173)*ribbonLight*bottom*distant*(.21+.863*resin);
                water*=1.-.134*rearClear*(1.-flareGate)*(.343+.817*bottom);
                water*=1.-.081*fan*(.714+.611*bottom)-.067*gauss((f-649.)/1.917)*(.317+loft);
                water*=1.+.061*gauss((f-614.17)/.743)-.041*gauss((f-620.1)/1.841);
                water*=1.-.084*gauss((f-615.781)/1.431)*(.771-.693*loft);
                water*=1.+(-.041*gauss((f-626.67)/5.41)-.013*wash-.017*entry);
                water+=float3(.011,.056,.081)*line*under*(.217+.673*drift)*gauss((across.y+.717)/.314);
                float3 relit=min(c,float3(1.71,.743,.617));
                water+=float3(.029,.171,.243)*transmission*relit;
                float peak=gauss((f-637.937)/3.734);
                water+=float3(.013,.067,.121)*peak*flicker*(.693-.467*across.x)*(1.-flareGate)*(1.13-.839*field);
                water*=1.-.19*canopyFlash*(1.-loft)*(.756+.317*across.x);
                float pour=gauss((f-643.217)/4.83);
                float glancing=smoothstep(.52,1.086,across.x+.217*rib-.111);
                water+=float3(.019,1.12,1.714)*glancing*loft*pour*(.093+2.374*resin+.436*outcrop);
                float caul=gauss((across.x+.861)/.276);
                water+=float3(.011,.037,.053)*caul*(.351+1.516*flicker)*(.347+.516*late)*(1.-first);
                water+=float3(.014,.053,.081)*late*smoothstep(.241,.93,across.x)*(1.-flareGate)*(.411+.77*flicker);
                // 投影检修步道灯。水压使光斑纵向拉开，浪面涡流间歇折回灯芯。
                for(int m=0;m<3;m++){
                    int n=m==0?2:m==1?7:11;
                    float3 source=path+float3(-3.689,-.572,-23.985+1.321*n);
                    float3 ref=source/max(.76,dot(source,g.fwd.xyz));
                    float2 lamp=axes-float2(dot(ref,g.right.xyz),dot(ref,g.up.xyz));
                    float2 delta=float2(curl-.5,stream-.5)*53.116+float2(folded-.5,streaks-.5)*17.31;
                    float2 spot=lamp*640./g.right.w+float2(43.,-69.)*smoothstep(638.,653.,f)+delta;
                    float edge=gauss(length(spot/float2(8.31,25.773)))+.18*gauss(length(spot/float2(29.77,66.31)));
                    float ray=gauss(length(spot/float2(4.14,12.336)));
                    float window=(m==0?1.861:m==1?.061:.047)*(.914+1.36*smoothstep(.453,.691,flicker));
                    water+=float3(.189,.517,.664)*late*(1.276*ray+.133*edge)*window;
                }
            }
            if(g.cue.x==8.){
                // 灯沿被破碎浪遮断，近焦面满是空气和水的混合物。漫射天光从上方偏右透入。
                float vertical=dot(d,g.up.xyz)/g.up.w;
                float horizontal=dot(d,g.right.xyz)/g.right.w;
                float spread=saturate(.391+.527*vertical+.376*horizontal);
                float shadow=1.-smoothstep(598.7,602.61,f)+.473*smoothstep(607.33,612.77,f);
                float pressure=1.237-.131*shadow+.876*g.sun.w;
                float3 hv=eye+4.731*d-float3(-3.79*t,2.761*t,4.13*t);
                float billow=skyNoise(shear(hv)*.771+shell*.247,tex);
                float eddy=skyNoise(hv*2.719+billow*.821,tex);
                float spray=skyNoise(shear(hv*8.916)+.731*eddy,tex);
                float bubbles=.43*billow+.317*eddy+.146*spray+.107*broken;
                float peak=1.-smoothstep(592.61,595.376,f);
                float film=(.751+.441*inLight)*(.811+.39*bubbles+peak*(2.731*bubbles-1.34));
                float3 sky=mix(float3(.013,.047,.064),float3(.083,.207,.27),spread);
                float3 dark=mix(float3(.0051,.019,.031),float3(.024,.084,.123),spread);
                float3 cloud=mix(dark,sky,min(1.,shadow));
                float3 adjacent=peak*(.517*caustic+.146*float3(.076,.185,.273)*slurry);
                water=cloud*pressure*film*(1.176+.116*peak)+adjacent;
                water+=float3(.097,.273,.341)*gauss((f-594.14)/.876)*(.314+1.376*spread)*(.117+.783*film);
                // 水下的气泡以不同尺度的涡团成片下沉。水平剪切保留从水面卷入的侧向运动。
                float3 advect=hv*float3(.81,1.391,.611);
                float churn=skyNoise(advect*1.217+.731*eddy,tex);
                float stream=skyNoise(shear(2.47*advect)+churn,tex);
                float vapor=skyNoise(5.71*advect+.717*stream,tex);
                float gauze=.517*churn+.314*stream+.169*vapor;
                float brokenLip=gauss((f-594.31)/.947);
                float pass=smoothstep(593.116,595.13,f)*(1.-smoothstep(604.41,611.171,f));
                float drape=smoothstep(.213,.754,gauze);
                water*=1.+(.147+.162*pass+.749*brokenLip)*(1.71*drape-.841);
                water+=float3(.003,.004,.004)*pass*(.391+.874*churn)*(1.-spread);
                water+=float3(.013,.087,.147)*brokenLip*pow(saturate(.427*stream+.813*spray),6.13);
                float cut=gauss((f-594.171)/.683);
                water*=1.-.376*cut;
                water+=float3(.183,.519,.673)*cut*(.476+1.181*gauze)*smoothstep(.116,.79,.379*horizontal+1.217*vertical);
                water*=1.-.074*pass;
                float2 bubbleXY=hv.xy*float2(3.113,4.611)+float2(.777*hv.z,.417*hv.x);
                float haze=fb(bubbleXY+eddy*.719);
                float swirl=fb(2.743*bubbleXY+.673*haze);
                float push=.569*haze+.431*swirl;
                water*=1.+(.877*brokenLip+.047*pass)*(push-.497);
                water*=1.-.173*gauss((f-595.194)/.76);
                float frontLight=gauss((f-598.041)/.914);
                water*=1.+.197*frontLight-.067*gauss((f-595.931)/1.197);
                // 水下相机逐渐离开卷浪。近处的细泡随流上升，扩散的天光穿过第一层水膜后失去高反差。
                float soaked=smoothstep(594.51,596.31,f);
                float beaming=gauss((f-603.271)/4.713);
                float turn=gauss((f-598.131)/2.471);
                float3 deepColor=mix(float3(.049,.163,.213),float3(.013,.077,.101),beaming);
                float3 shade=water*float3(1.317,.983,.931);
                shade=mix(shade,(.39+.549*spread)*deepColor,.231);
                water=mix(water,shade,soaked);
                water*=1.07+.021*beaming+.066*turn;
                water*=mix(float3(1.),float3(.814,.997,1.071),soaked);
                water*=1.-.101*gauss((f-609.661)/1.971)-.069*gauss((f-594.116)/.671);
                // 从临界角附近进入水下。向上看的水层较薄，较深侧逐渐只剩散射冷光。
                float angle=smoothstep(-.617,.461,horizontal+.61*vertical);
                float lightGap=gauss((f-596.411)/2.571);
                water*=1.-.123*lightGap*angle;
                water+=float3(.011,.031,.037)*(1.-angle)*lightGap;
                float current=smoothstep(602.11,609.77,f);
                water+=float3(.011,.051,.079)*current*pow(saturate(horizontal*.641+vertical*.527+.061),4.);
                float band=gauss((f-594.181)/.746);
                float surfaceRipple=fb(bubbleXY*.327+float2(1.746*swirl,.965*eddy));
                water*=1.+band*(surfaceRipple*.873-.437);
                water+=float3(.017,.041,.071)*band*(.137+swirl*.711)*smoothstep(-.111,.817,-vertical);
                water*=1.-.144*band+.076*gauss((f-596.017)/1.127);
            }
        }
        if(g.storm.z>.999){
            dst.write(float4(water,1.),id);
            return;
        }
    }
    float n=ao(uv,p,z,g,depth,sz,hash2(id));
    c*=mix(1.,n,1.-smoothstep(.56,2.,max(c.r,max(c.b,c.g))));
    float3 scatter=0.;
    float2 phase=float2(t,fract(hash2(id+743u)+g.fx.w));
    float3 head=g.mask.xyz;
    float3 axis=g.search.xyz;
    float3 warm=float3(.83,.706,.417);
    for(int j=0;j<int(g.lightRig.x);j++){
        float fog=g.lampC[j].w;
        if(fog<=.0001||g.cue.x==8.)continue;
        float3 loc=g.lampP[j].xyz,dir=g.lampD[j].xyz;
        float3 energy=g.lampC[j].xyz;
        float3 tint=energy*(fog/max(.01,max(energy.x,max(energy.y,energy.z))));
        float radius=g.lampP[j].w;
        float reach=clamp(sqrt(length(energy))*.41,2.611,84.);
        scatter+=beam(world,tex,phase,eye,d,len,loc,dir,tint,g.lampD[j].w,reach,radius);
        scatter+=haze(eye,d,len,loc,radius*4.1,tint*(.216+.921*saturate(dot(dir,-d))));
    }
    if(g.cue.x>2.5){
    if(g.cue.x==11.){
        // 出灯口后抬高窄束。水颗粒从高处横穿，玻璃附近的暖色浓度较高。
        warm=float3(1.114,.983,.557);
        axis=normalize(axis+float3(-.027,.536,.043));
    }
    if(g.cue.x==14.)warm=float3(.81,.931,.864);
    if(g.cue.x==6.)warm=float3(1.017,1.112,.854);
    if(g.cue.x==5.)warm=float3(1.061,.792,.436);
    if(g.cue.x==4.){
        warm=float3(.877,.813,.743);
        axis=normalize(axis+float3(0,-.113,.211));
        // 迎风口的反射雾与雨沫在高亮瞬间漂入门内，远离缝隙后密度迅速衰减。
        float3 q=eye+min(35.,len*.71)*d;
        float cloud=skyNoise(q*float3(.233,.296,.179)-t*float3(1.912,-.26,.174),tex);
        float pass=gauss((24.*t-381.77)*.93)+.386*gauss((24.*t-354.1)*.341);
        scatter+=float3(.041,.071,.104)*pass*(.217+.674*cloud)*smoothstep(14.,68.,len);
    }
    float3 headBeam=beam(world,tex,phase,eye,d,len,head,axis,warm*(g.cue.w==3.?1.014:g.cue.x==6.?.861:g.cue.x==13.?.291:.423)*sqrt(g.search.w),g.cue.x==4.?.354:g.cue.x==5.?.394:g.cue.w==3.?.347:g.cue.x==13.?.236:g.cue.x==6.?.294:g.cue.x==11.?.209:.125,86.,.269);
    float passing=g.cue.x==5.?.611:g.cue.x==4.?.933:g.cue.x==11.?.751:0.;
    if(passing>0.&&dot(headBeam,headBeam)>.0000001){
        float3 suspended=illuminatedMist(eye,d,len,head,axis,t,phase.y,tex);
        headBeam=mix(headBeam,headBeam*(.281+.351*suspended)+min(.436*suspended,1.317*headBeam),passing);
    }
    if(g.cue.x==11.){
        // 雨束在眉灯外端收窄，低云截断照向上方的散射。保留射到胸前的反光。
        float rise=smoothstep(1.17,6.16,(eye+d*dot(head-eye,d)-head).y);
        headBeam*=.347-.174*rise;
    }
    scatter+=headBeam;
    scatter+=haze(eye,d,len,head,g.cue.x==11.?.966:g.cue.x==4.?1.149:.939,warm*(g.cue.x==11.?1.071:g.cue.x==13.?.968:.619))*smoothstep(-.15,.91,dot(axis,-d));
    scatter+=haze(eye,d,len,g.core.xyz,5.26,float3(.027,.003,.0006))*(g.cue.x==5.?.061:1.);
    // 透过稀薄水汽看见的发光腔只存在于无遮挡的视线里。
    float3 toCore=g.core.xyz-eye;
    float zc=dot(d,toCore);
    float radial=length(toCore-zc*d);
    float aperture=smoothstep(-.98,.16,len-zc);
    float3 plane=eye+zc*d-g.core.xyz;
    float arc=.107+.93*smoothstep(-.693,1.716,plane.y);
    if(g.cue.x==14.){
        float ember=.26+.629*smoothstep(1059.,1133.,24.*t);
        scatter+=float3(.347,.073,.009)*gauss(radial/1.417)*aperture;
        scatter+=float3(.131,.022,.001)*gauss(radial/2.5)*aperture*arc*ember;
    }else scatter+=float3(.597,.064,.0014)*gauss(radial/2.23)*aperture*arc*(g.cue.x==4.?.309:g.cue.x==5.?.014:g.cue.x==11.?.131:g.cue.x==13.?.057:1.);
    for(int j=0;j<2;j++){
        float side=float(2*j-1);
        float3 chopper=float3(.169,.41,.764);
        if(g.cue.x==13.&&j==1)chopper=0.;
        if(g.cue.x==14.)chopper*=float3(1.834,2.296,2.936);
        if(g.cue.x==11.)chopper*=float3(1.47,1.344,1.297);
        if(g.cue.w==4.)chopper*=g.cue.x==6.?(j==0?2.013:2.69):g.cue.x==7.?(j?1.131:.551):1.421;
        for(int k=0;k<2;k++){
            float x=k==0?-1.:1.;
            float3 base=projector(bones,j,x,t);
            float3 aimed=beamAxis(j,x,t);
            float3 intensity=chopper;
            float cone=g.cue.x==6.?(j?(k?.067:.085):.067):g.cue.x==7.?(j?.093:.137):g.cue.w==4.?.109:g.cue.x==11.?.086:.122;
            if(g.cue.x==14.){
                float passing=gauss((24.*t-1096.)/11.76);
                float swing=gauss((24.*t-1081.)/5.71);
                float out=gauss((24.*t-1115.31)/9.411);
                float wide=gauss((24.*t-1115.41)/4.537);
                bool sweep=j==1&&k==0;
                float turn=gauss((24.*t-1137.)/13.391);
                float front=gauss((24.*t-1048.3)/17.113);
                cone=sweep?.19-.112*swing-.043*out:(j?.144-.067*turn+.057*out+.071*wide+.043*front:.19);
                if(j&&!sweep)intensity*=1.+4.11*out+1.073*front+2.417*wide;
                if(!j)intensity*=.611+.119*turn;
                intensity*=sweep?.913+.171*swing-.23*passing-.136*out+.47*turn:(j?1.619-.917*out-.631*turn:1.217);
                // 开场低云把近机双灯的一束光压在后方，雨丝和下洗气流穿过另一束。
                float lowWind=1.-smoothstep(1061.,1081.,24.*t);
                float scud=skyNoise(d*float3(36.,57.,63.)+t*float3(.716,-1.74,-.39),tex);
                float rotorMist=skyNoise(d*float3(126.,46.,37.)+t*float3(.89,-1.517,.74),tex);
                float raked=gauss((d.y-.011-.19*d.x)/.176);
                cone*=1.+lowWind*(j?(k?.396:.209):.139)*(.427+.89*scud);
                float soft=(j?(k?1.309:.788):(k?.876:.916));
                float shattered=.216+.819*scud+.617*rotorMist;
                intensity*=mix(1.,soft*shattered*(.917+.137*raked),lowWind);
                if(lowWind>.001){
                    float3 blue=float3(.164,.394,.741);
                    float3 fall=base+aimed*31.;
                    scatter+=haze(eye,d,len,fall,12.117,blue*lowWind*(.037+.071*shattered));
                }
                float speck=skyNoise(d*float3(83.,63.,36.)+t*float3(.57,-1.77,.517),tex);
                intensity*=(.674+.448*speck)*(1.014+.164*smoothstep(1064.,1082.,t*24.));
                if(sweep){
                    intensity*=1.+.641*out;
                    float source=dot(normalize(base-eye),-aimed);
                    float ring=gauss((1.-source)/.018);
                    float rad=distance(base-eye,d*dot(d,base-eye));
                    float3 beamColor=float3(.194,.457,1.113);
                    float wet=skyNoise(d*float3(46.,69.,41.)+t*float3(.42,-1.13,.37),tex);
                    float fog=gauss(rad/34.17)+.269*gauss(rad/14.23);
                    scatter+=beamColor*ring*(.69+.44*wet)*fog*.79;
                    scatter+=beamColor*out*gauss(rad/23.113)*(.141+.213*wet);
                    scatter+=beamColor*gauss((24.*t-1081.)/5.63)*gauss(rad/16.)*(.11+.137*wet);
                }
            }
            if(g.cue.x==6.){
                // 从侧下方看两组探照灯，近机灯柱被旋翼打散，远机双灯的束腰在湿空气中才逐渐分开。
                float rotorWake=skyNoise(d*float3(77.,29.,57.)+t*float3(.533,.316,-.623),tex);
                intensity*=float3(.781,.976,.969)*(.417+1.396*rotorWake)*(j==1&&k==1?.617:.961);
                float reach=j?(k==1?37.:34.):41.;
                float emit=j?.297:.414;
                scatter+=beam(world,tex,phase,eye,d,len,base,aimed,intensity,cone,reach,emit);
                if(j==1){
                    float3 axis=base+aimed*.43;
                    float3 spill=beam(world,tex,phase,eye,d,len,axis,aimed,intensity*.763,.117,21.,.269);
                    scatter+=spill*(.241+.919*rotorWake);
                }
                scatter+=haze(eye,d,len,base+aimed*.81,1.33,intensity*(j?1.617:.81));
            }else scatter+=beam(world,tex,phase,eye,d,len,base,aimed,intensity,cone,93.,g.cue.x==11.?.326:.526);
            scatter+=haze(eye,d,len,base,g.cue.x==6.?(j?1.813:1.539):g.cue.x==14.?1.43:4.21,chopper*(g.cue.x==6.?.541:g.cue.x==14.?.136:.39));
        }
        float3 chest=marker(bones,j,0);
        float3 brow=marker(bones,j,6);
        scatter+=haze(eye,d,len,brow,1.569,warm*(g.cue.x==11.?.139:.063));
        float3 down=mulAxis(bones[0],float3(side*.22,-.92,.404));
        scatter+=beam(world,tex,phase,eye,d,len,chest,down,float3(.53,.816,1.)*.41,.41,8.01,.647);
        scatter+=haze(eye,d,len,chest,1.74,warm*(g.cue.x==6.?.009:.193));
        float3 thigh=marker(bones,j,1);
        if(g.cue.x>9.5&&g.cue.x!=12.){
        if(g.cue.x==14.){
            float f=24.*t;
            float flood=smoothstep(1086.,1117.,f);
            float lamp=j==1?.547+.711*flood:.701+.763*flood;
            float3 foggy=float3(1.064,1.012,.541);
            float3 directed=normalize(float3(.123*side,-1.,.527));
            scatter+=beam(world,tex,phase,eye,d,len,thigh,directed,foggy*float3(.496,.713,.673)*(.591+.716*gauss((f-1087.671)/8.371)),.216,27.,.39);
            scatter+=haze(eye,d,len,thigh,1.741+.716*flood,foggy*lamp*(.697+.516*gauss((f-1090.36)/13.41)));
            scatter+=haze(eye,d,len,thigh,1.013,foggy*(1.161+.37*flood));
            // 灯后窄缝透出的黄光接住贴近甲面的细雾，朝远处迅速散开。
            float sleeve=gauss((f-1041.817)/11.731)+.71*gauss((f-1080.31)/9.441);
            float shoulder=smoothstep(1094.,1113.,f)*(1.-smoothstep(1153.,1165.,f));
            float3 oil=mulPoint(bones[12+j],float3(.051,-6.21,6.514));
            float3 spill=mulPoint(bones[6+j],float3(side*1.361,-4.817,4.117));
            scatter+=haze(eye,d,len,oil,1.381,float3(1.113,.817,.171))*(j?.147:.743)*sleeve;
            scatter+=haze(eye,d,len,spill,1.041,float3(1.136,1.316,.997))*(.173+.417*sleeve+.677*shoulder);
            float reflect=gauss((f-1154.6)/10.716)+.671*gauss((f-1135.69)/7.477);
            scatter+=haze(eye,d,len,thigh,3.271,float3(1.029,.956,.497))*reflect*(.316+.267*flood);
        }else{
            scatter+=beam(world,tex,phase,eye,d,len,thigh,mulAxis(bones[12+j],float3(side*.25,-.866,.631)),warm*.86,.327,28.,.526);
            scatter+=haze(eye,d,len,thigh,2.72,float3(.812,.908,.641)*.771);
        }
        }
        float3 upper=marker(bones,j,2);
        scatter+=haze(eye,d,len,upper,1.871,warm*(g.cue.x==11.||g.cue.x==13.||g.cue.x==4.||g.cue.x==5.||g.cue.x==6.?.026:g.cue.x==14.?.294:.588));
        float3 crest=marker(bones,j,3);
        if(g.cue.x==13.&&j==1)crest=mulPoint(bones[65],float3(13.922,8.246,.831));
        float3 crestDir=mulAxis(bones[64+j],float3(side*.721,.538,.361));
        if(g.cue.x==14.){
            crestDir=normalize(float3(.191+side*.11,.564,.369));
            crest=j==0?mulPoint(bones[64],float3(-14.605,4.893,-7.012)):mulPoint(bones[65],float3(16.477,5.69,.561));
        }
        scatter+=beam(world,tex,phase,eye,d,len,crest,crestDir,g.cue.x==14.?float3(1.916,2.07,1.361)*(1.-.996*smoothstep(1176.,1209.,t*24.)):warm*(g.cue.x==13.?.091:.49),.114,34.,.256);
        scatter+=haze(eye,d,len,crest,g.cue.x==13.?.557:1.23,(g.cue.x==13.?float3(.573,.714,.626):warm*.51));
        float3 rear=marker(bones,j,4);
        float3 rearDir=mulAxis(bones[16+j],float3(side*.466,-.357,-.884));
        float rearPower=g.cue.x==14.?smoothstep(-.29,1.01,dot(-d,rearDir)):0.;
        float3 workLight=mix(warm*.62,float3(.91,.927,.683),rearPower)*(g.cue.x==14.?.018:1.);
        if(g.cue.w!=4.)scatter+=beam(world,tex,phase,eye,d,len,rear,rearDir,workLight,.214,41.1,.314);
        scatter+=haze(eye,d,len,rear,2.73+1.461*rearPower,warm*(.36+.417*rearPower)*(g.cue.x==14.?.009:1.));
    }
    }
    if(g.cue.x==13.){
        // 只有穿过肩后的狭窄云隙才把大面积蓝光散入镜头，避免常亮的雾遮平黑位。
        float3 brow=mulPoint(bones[0],float3(-3.087,16.451,-3.092));
        float3 palm=marker(bones,0,6);
        float3 cone=mulAxis(bones[0],float3(-.086,-1.,.651));
        float3 lamp=marker(bones,0,0);
        float pulse=g.sun.w*.961;
        float3 wind=eye+d*min(len,23.17);
        float cloud=.63*skyNoise(wind*.427-float3(t,.326*t,0),tex)+.37*skyNoise(wind*1.07+float3(-2.121*t,1.1*t,0.),tex);
        float flare=smoothstep(.17,.81,cloud);
        float angle=gauss((uv.x-.717)/.467);
        float arc=gauss((uv.y-.116)/.412);
        scatter+=float3(.0039,.093,.244)*pulse*(.376+1.231*flare)*(.183+.631*angle+.417*arc);
        // 近支从鳍板后跳出，透过水平切过肩部的雾带。保留背光侧头盔和胸甲的暗边。
        float early=gauss((t*24.-981.53)/.823);
        float tail=gauss((t*24.-983.67)/.737)+.481*gauss((t*24.-986.471)/.811);
        float3 back=normalize(float3(.68,.599,-.456));
        float3 burst=float3(.134,.517,1.331)*(.314+.814*flare)*(early+.347*tail);
        scatter+=burst*pow(saturate(dot(d,back)),11.)*(.067+.72*smoothstep(35.,67.,len));
        // 厚雨幕由不同速度的风驱动。回闪的白芯和蓝色前散射之间，保留被横风撕开的纹理。
        float3 cloudBand=(eye+min(len,11.11)*d)*float3(1.268,1.716,1.013)+float3(-2.17*t,2.713*t,.624*t);
        float graupel=skyNoise(cloudBand,tex);
        float tears=skyNoise(shear(cloudBand)*3.671+graupel*.631,tex);
        float saltFog=smoothstep(.291,.677,.491*graupel+.316*tears+.193*cloud);
        float stray=pow(saturate(dot(d,back)),6.331);
        float watt=early+.417*tail;
        scatter+=float3(.026,.244,.579)*watt*saltFog*(.331+.781*stray)*(.21+.931*saltFog);
        scatter+=haze(eye,d,len,mulPoint(bones[0],float3(-6.711,11.434,-1.417)),3.71,float3(1.817,2.411,1.913))*watt*stray;
        float fill=smoothstep(35.,69.,len);
        scatter+=fill*float3(.089,.441,1.031)*(early+.113*tail)*(.287+.81*flare);
        float3 saltair=eye+min(13.984,len)*d;
        float drift=skyNoise(saltair*float3(.547,.771,.337)+float3(-2.11*t,3.4*t,.071),tex);
        float torn=smoothstep(.271,.736,.47*cloud+.53*drift);
        scatter+=float3(.0031,.021,.047)*torn*(early+.514*tail);
        scatter+=float3(.001,.0021,.0041)*(.517+.713*torn);
        // 主闪从肩鳍透过，雨丝在镜面、头盔轮廓和胸甲边缘分离。背光一侧仅有低亮散射。
        float stratum=pow(saturate(dot(d,normalize(g.mask.xyz-eye))),16.31);
        float shine=smoothstep(.096,.57,pulse);
        if(shine>.001){
            float veil=shoulderRain(eye,d,len,t,drift);
            float beamWeight=.18+.751*stratum+.374*arc;
            scatter+=float3(.113,.76,1.311)*veil*beamWeight*shine*(.671+.499*pulse)*(.029+1.041*torn);
            float3 blue=mulPoint(bones[0],float3(-4.631,12.17,-1.991));
            scatter+=haze(eye,d,len,blue,5.736,float3(.03,.211,.666))*shine*(.536+.796*torn);
            float rip=skyNoise(shear(wind*3.726)+t,tex);
            scatter+=smoothstep(27.,51.,len)*float3(.084,.861,1.946)*pulse*pow(saturate(dot(d,back)),96.)*(.173+1.217*rip);
            // 两次回闪从肩内侧的凹口穿出，掠过肩甲上缘时才出现硬边。
            float3 gap=mulPoint(bones[0],float3(-6.13,13.73,-2.716));
            float3 spark=normalize(gap-eye);
            float shaft=pow(saturate(dot(d,spark)),93.);
            float graze=smoothstep(33.13,37.79,len);
            scatter+=float3(.096,.729,1.471)*shaft*graze*shine*(.313+.711*flare);
            scatter+=float3(.016,.094,.291)*smoothstep(35.,43.,len)*shine*stratum*(.316+1.671*rip);
            // 窄云隙夹在鳍和肩罩之间，远天的第二道亮边向侧下方铺开。
            float pin=pow(saturate(dot(d,normalize(float3(.683,.591,-.461)))),216.);
            float slip=pow(saturate(dot(d,normalize(float3(.934,.481,-.119)))),77.);
            float windbreak=pow(saturate(dot(d,normalize(float3(.746,.539,-.286)))),87.);
            float drySide=gauss((len-31.)/5.9);
            scatter*=1.-shine*(.437*windbreak*drySide+.337*stratum*smoothstep(41.,103.,len));
            float bluing=smoothstep(32.,55.,len);
            float tide=skyNoise((eye+49.*d)*1.48+t*float3(.731,2.113,1.13),tex);
            float hazeBand=.291+.659*flare+.461*rip+.317*tide;
            scatter+=bluing*shine*float3(1.142,3.11,3.26)*(pin*1.866+slip*1.073)*hazeBand;
            scatter+=bluing*shine*float3(.033,.127,.391)*(.391+1.667*flare)*smoothstep(.241,.697,d.y);
            scatter+=float3(.024,.071,.151)*gauss((len-23.81)/6.3)*early*(.381+.711*torn)*pulse;
            float spine=skyNoise(shear(wind*4.716+t*.841),tex);
            scatter+=float3(.018,.034,.071)*early*(.691+1.311*spine)*smoothstep(13.,23.,len);
        }
        // 头灯被横雨切断。胸灯只在外侧镜片拖出暖晕，护盖挡住内侧的漏光。
        // 双肩之间的天光由近侧流动的水雾调制，海水先在胸甲掠过再照到炉口翻边。
        float fr=24.*t;
        float3 opening=mulPoint(bones[0],float3(-7.371,12.713,-2.1));
        float3 gapLight=normalize(opening-eye);
        float salt=pow(saturate(dot(gapLight,d)),27.)*(.414+.771*torn);
        float windward=smoothstep(13.,35.,len)*(.27+.73*fill);
        scatter+=float3(.021,.117,.186)*salt*windward*(.571+.419*early+.613*pulse)*smoothstep(28.,41.,len);
        float skyView=smoothstep(27.36,39.936,len);
        scatter+=haze(eye,d,len,opening,7.031,float3(.073,.207,.269))*(.681+.431*torn)*(.051+.551*skyView);
        float3 flank=mulPoint(bones[0],float3(-3.987,11.61,-3.439));
        scatter+=haze(eye,d,len,flank,3.271,float3(.016,.043,.051))*(.441+.861*torn);
        float earlyRim=1.-smoothstep(968.,986.,fr);
        float3 rightSide=mulPoint(bones[0],float3(5.347,6.43,-9.71));
        scatter+=haze(eye,d,len,rightSide,7.831,float3(.067,.193,.217))*(.14+.547*earlyRim)*(.179+.936*torn);
        float stone=(.617+.367*drift+.391*flare);
        float3 lampFront=mulPoint(bones[0],float3(-1.814,3.713,8.084));
        scatter+=haze(eye,d,len,lampFront,1.561,float3(.043,.261,.393))*stone*(.104+.591*earlyRim);
        float3 lantern=mulPoint(bones[0],float3(-1.587,5.671,7.11));
        scatter+=haze(eye,d,len,lantern,.957,float3(.319,.296,.191))*(.138+.173*flare);
        float3 maskBeam=mulPoint(bones[1],float3(0.,1.631,3.314));
        scatter+=haze(eye,d,len,maskBeam,.441,float3(1.47,1.031,.426));
        scatter+=haze(eye,d,len,maskBeam+g.search.xyz*1.071,.953,float3(.741,.713,.397))*(.691+.481*flare);
        float3 voidLight=normalize(g.anchor.xyz+float3(-14.1,1.67,5.17)-eye);
        float glow=pow(saturate(dot(d,voidLight)),4.)*smoothstep(6.,17.,len);
        scatter+=glow*float3(.018,.027,.041)*(.117+.511*flare)*(.179+.131*g.sun.w);
        scatter+=haze(eye,d,len,brow,.249,float3(.24,1.41,.289));
        scatter+=haze(eye,d,len,lamp,.96,float3(.871,.934,.731))*.092;
        // 嵌在外胸甲下的两级灯罩，靠下的一组透过向侧方吹散的雨沫。
        float3 edge=mulPoint(bones[0],float3(-10.991,3.092,6.021));
        float3 socket=mulPoint(bones[0],float3(-11.575,.816,3.878));
        float3 cloudy=float3(1.143,1.157,.741);
        scatter+=haze(eye,d,len,edge,.431,cloudy*.47);
        scatter+=haze(eye,d,len,socket,.317,cloudy*.29);
        float3 starboard=mulPoint(bones[0],float3(5.441,4.537,7.314));
        scatter+=haze(eye,d,len,starboard,.541,float3(.913,.974,.667))*(.121+.217*torn);
        float3 fogBelt=mulPoint(bones[0],float3(12.711,4.871,3.133));
        float3 hazeBlue=haze(eye,d,len,fogBelt,7.944,float3(.053,.084,.141));
        scatter+=hazeBlue*(.091+.311*flare);
        float3 splash=mulPoint(bones[0],float3(4.973,5.311,6.78));
        scatter+=haze(eye,d,len,splash,.613,float3(.394,.466,.517))*(.416+.113*torn);
        float3 wash=mulPoint(bones[0],float3(-9.663,7.046,2.148));
        float sleeveTime=gauss((fr-968.94)/6.113)+.614*gauss((fr-1013.946)/9.77);
        scatter+=haze(eye,d,len,wash,1.613,float3(.26,.29,.281))*sleeveTime*(.576+.436*flare);
        float3 port=mulPoint(bones[0],float3(-13.97,-3.017,-2.416));
        scatter+=haze(eye,d,len,port,6.117,float3(.089,.243,.437))*(.41+.391*flare)*smoothstep(999.,1021.,fr);
        float3 baseLamp=mulPoint(bones[16],float3(1.107,-2.614,4.261));
        float3 capLamp=mulPoint(bones[6],float3(-.139,-6.573,3.907));
        float capTime=gauss((fr-984.63)/3.49);
        scatter+=haze(eye,d,len,capLamp,.471,float3(.086,1.036,.139))*capTime;
        scatter+=haze(eye,d,len,baseLamp,.331,cloudy*.416)*gauss((fr-984.77)/6.871);
        float3 rim=mulPoint(bones[6],float3(-.741,-5.509,3.437));
        scatter+=haze(eye,d,len,rim,.353,cloudy*(.001+.671*gauss((fr-992.34)/5.237)));
        float3 lower=mulPoint(bones[0],float3(-11.295,.81,5.516));
        float3 rayDir=mulAxis(bones[0],float3(.361,-1.,.613));
        float flicker=smoothstep(955.,972.,fr)*(1.-smoothstep(993.,1009.,fr))*(1.-.987*smoothstep(971.,978.,fr)*(1.-smoothstep(988.,995.,fr)));
        scatter+=beam(world,tex,phase,eye,d,len,lower,rayDir,float3(1.17,1.09,.851)*(.067+.786*flicker),.093,3.271,.197);
        scatter+=haze(eye,d,len,lower,.511,float3(.726,.691,.541)*(.061+.976*flicker));
        scatter+=beam(world,tex,phase,eye,d,len,palm,cone,float3(1.,.9,.61)*.077,.106,2.911,.136);
        scatter+=haze(eye,d,len,lower,.387,cloudy*.761*flicker);
        float lampPulse=smoothstep(972.6,978.1,fr)*(1.-smoothstep(988.1,994.47,fr));
        float3 floorLight=mulPoint(bones[0],float3(-9.221,2.273,5.851));
        float3 lowerRay=mulAxis(bones[0],float3(.483,-1.,.491));
        scatter+=haze(eye,d,len,floorLight,.469,float3(1.173,1.119,.81))*lampPulse;
        scatter+=beam(world,tex,phase,eye,d,len,floorLight,lowerRay,float3(1.541,1.481,1.141)*lampPulse,.067,3.93,.09);
        // 洪水卷起的细沫沿着轴套擦过，蓝色反射短暂延伸到近处的肋板上。
        float3 brace=mulPoint(bones[0],float3(-10.373,-1.14,3.83));
        scatter+=haze(eye,d,len,brace,1.437,float3(.073,.141,.227))*lampPulse*(.074+.419*drift);
        // 侧逆光从肩鳍和头盔间穿出，厚云遮住更远的枝杈。云量来自风场中的世界坐标。
        float lead=gauss((fr-980.043)/.417);
        float darkGap=gauss((fr-985.04)/.377);
        float full=gauss((fr-981.527)/1.017);
        float rear=gauss((fr-983.469)/.991)+gauss((fr-986.61)/.961);
        float shore=gauss((fr-969.147)/10.47)+.617*gauss((fr-978.314)/3.371);
        float far=pow(saturate(dot(d,normalize(float3(.816,.601,-.069)))),131.);
        float pale=pow(saturate(dot(d,normalize(float3(.767,.611,-.249)))),221.);
        float gap=pow(saturate(dot(d,normalize(float3(.671,.611,-.414)))),183.);
        float cap=pow(saturate(dot(d,normalize(float3(.524,.606,-.616)))),213.);
        float mask=pow(saturate(dot(d,normalize(float3(.744,.587,-.317)))),77.);
        float sea=pow(saturate(dot(d,normalize(float3(.893,.401,-.181)))),123.);
        float3 rainFlow=eye+d*min(len,17.31)-float3(-8.11,-14.321,-6.381)*(t-41.);
        float coverage=skyNoise(shear(rainFlow*.938+drift*1.131),tex);
        float flake=skyNoise(rainFlow*2.316+coverage,tex);
        float shred=.243+.431*coverage+.317*flare+.483*flake;
        float flow=.331+.619*shred+.341*torn;
        float maskDepth=smoothstep(38.,67.,len);
        float darkCloud=far*smoothstep(.473,.594,d.y)*(.774*full+1.091*rear)*smoothstep(37.,69.,len);
        float under=gauss((len-29.91)/4.316);
        float cut=saturate(.866*darkCloud+gap*(.919*lead+.707*rear*under)+.369*rear*mask*under);
        c*=1.-.796*cut;
        scatter*=1.-.771*cut;
        float3 charge=float3(.314,.821,1.513)*(.61+.416*shred);
        float3 core=float3(1.161,1.149,.913)*(.477+.573*flow);
        float3 steel=float3(.146,.427,.771)*(.581+.533*shred);
        // 近处大雨被蓝光切开，前方肩罩与面镜接住少量漫反射。
        scatter+=cap*charge*(.463*full+.163*rear+.017*shore+.014*lead+.033*darkGap);
        scatter+=maskDepth*(pale+.074*sea)*core*(.437*full+.217*rear+.081*lead+.033*shore);
        scatter+=steel*sea*(.071*lead+.041*shore)*maskDepth;
        float guard=smoothstep(13.,24.,len)*(1.-smoothstep(28.,38.,len));
        scatter+=steel*(.017+.341*full+.137*rear)*cap*guard;
        float crown=pow(saturate(dot(d,normalize(float3(.571,.599,-.547)))),613.);
        float crest=pow(saturate(dot(d,normalize(float3(.564,.637,-.524)))),93.);
        float sunset=pow(saturate(dot(d,normalize(float3(.753,.593,-.249)))),141.);
        float edgeLight=pow(saturate(dot(d,normalize(float3(.891,.47,-.143)))),211.);
        scatter+=steel*crown*(.387*full+.111*rear+.073*shore)*(.211+shred);
        scatter+=steel*crest*(.007+.046*darkGap)*guard;
        scatter+=maskDepth*(core*sunset+charge*.69*edgeLight)*.171*lead;
        scatter+=maskDepth*steel*.071*shore*sea*(1.-smoothstep(.117,.691,pulse));
        // 喷沫先被海面吹到近景再卷过胸口。回闪从较低的角度进入，水团外圈有冷光，中心的甲板仍能读清。
        float flashA=gauss((fr-981.461)/1.193);
        float flashB=gauss((fr-983.811)/.841);
        float flashC=gauss((fr-986.849)/1.097);
        float pulseHigh=flashA+.647*flashB+.761*flashC;
        float3 sprayField=rainFlow*float3(3.971,2.661,4.316);
        float rill=skyNoise(shear(sprayField*2.113+torn*.561),tex);
        float froth=skyNoise(shear(sprayField*5.931+rill*.613),tex);
        float turbulence=smoothstep(.287,.741,.391*coverage+.181*shred+.231*flake+.291*rill+.213*froth-.194);
        float fineFoam=.093+.564*turbulence+.446*rill+.286*froth;
        float saltMass=smoothstep(.231,.814,.491*rill+.316*froth+.471*coverage-.119);
        float3 sideWind=normalize(float3(.658,.387,-.648));
        float offshore=pow(saturate(dot(d,sideWind)),87.)*gauss((len-19.831)/7.331);
        float throat=pow(saturate(dot(d,normalize(float3(.879,.361,-.314)))),116.)*gauss((len-26.714)/5.61);
        float crossFog=offshore*(.016*lead+.001*darkGap+.002*shore+.006*flashA+.094*flashB+.201*flashC);
        float3 electricBlue=float3(.083,.411,.843);
        scatter+=electricBlue*(.219+.491*saltMass+.461*turbulence)*crossFog;
        scatter+=electricBlue*(.029+.111*saltMass)*throat*(.714*lead+1.01*flashA+.919*flashB+.991*flashC+.151*darkGap);
        float browFill=pow(saturate(dot(d,normalize(float3(.736,.571,-.349)))),167.)*gauss((len-32.671)/6.71);
        float halo=pow(saturate(dot(d,normalize(float3(.753,.611,-.246)))),219.);
        float rearPulse=flashB+.741*flashC;
        scatter*=1.-rearPulse*.297*windward*stratum*gauss((len-32.71)/5.61);
        scatter+=browFill*electricBlue*(.016*lead+.471*flashA+.067*flashB)*fineFoam;
        scatter+=maskDepth*halo*core*(.311*lead+.317*flashA+.997*flashB+.31*flashC)*(.236+.796*turbulence);
        // 闪电背后的云层挡住一部分直射，隔着雨帘可见更深的积雨云暗带。
        float farField=pow(saturate(dot(d,normalize(float3(.806,.586,-.079)))),92.);
        float windFront=pow(saturate(dot(d,normalize(float3(.673,.599,-.428)))),119.);
        float mistTop=pow(saturate(dot(d,normalize(float3(.564,.589,-.571)))),86.);
        float holes=smoothstep(32.,63.,len);
        float fade=holes*farField*(.614*flashA+.631*flashB+.177*flashC+.293*lead)+.387*lead*holes*(1.-halo);
        fade+=(.829*flashC+.27*flashB)*windFront*gauss((len-38.)/13.77)+.276*mistTop*pulseHigh*guard;
        float stormCut=saturate(fade)*(.641+.371*saltMass);
        scatter*=1.-.874*stormCut;
        c*=1.-.596*stormCut;
        scatter*=1.+(.263*saltMass-.136)*pulseHigh;
        // 快门闭合前，双峰留下的短促镜面回光。颗粒分布来自近处倾斜的喷雾。
        float desert=smoothstep(.473,.861,.467*flake+.411*coverage+.534*saltMass-.201);
        scatter+=float3(.036,.096,.21)*pulseHigh*desert*(.247+.914*rill)*guard;
        float approachGap=gauss((fr-957.87)/6.013)+.571*gauss((fr-978.371)/6.213)+1.311*darkGap+.574*gauss((fr-1031.731)/6.827);
        scatter+=steel*cap*holes*(.281+.499*flow)*.161*approachGap;
        // 闪电消退后，额灯逐步照亮散热翼外侧的暖雾。雨带的密度扰动沿真实光轴采样。
        float3 front=normalize(g.search.xyz);
        float3 headPos=mulPoint(bones[1],float3(0.,1.587,3.257));
        float3 view=headPos-eye;
        float approach=dot(d,front);
        float along=(dot(d,view)*approach-dot(front,view))/max(.021,1.-approach*approach);
        float reach=dot(view+front*along,d);
        float spread=length(view+front*along-d*reach);
        float width=.133+.217*max(0.,along);
        float beam=gauss(spread/width)*smoothstep(.34,2.71,along)*(1.-smoothstep(6.911,21.,along));
        float strength=beam*(.127+.193*shred)*smoothstep(-.041,1.091,len-reach)*(1.-.611*shine);
        scatter+=float3(1.271,1.061,.563)*strength*(.227+.551*shore+.441*smoothstep(1011.,1032.,fr));

    }
    if(g.cue.x==12.){
        float pulse=1.-smoothstep(35.387,36.61,t);
        float3 beacon=g.lampP[0].xyz;
        scatter+=haze(eye,d,len,beacon,.723+.593*pulse,float3(.014,.943,.341)*(.217+.193*pulse));
        scatter+=beam(world,tex,phase,eye,d,len,beacon,g.lampD[0].xyz,float3(.016,.273,.117),.27,5.31,.276);
        // 只有视锥未被近处浪峰截断时，舷侧冷光才透过上方的雾柱。
        float pass=gauss((t*24.-888.41)/5.93)+1.243*gauss((t*24.-910.93)/4.714);
        float3 knuckle=mulPoint(bones[13],float3(-3.13,-7.677,3.411));
        scatter+=haze(eye,d,len,knuckle,1.67,float3(.391,.447,.541)*pass);
        float3 knee=float3(g.legB.x,0.,g.legB.z);
        scatter+=haze(eye,d,len,knee+float3(6.917,6.631,-.71),6.411,float3(.047,.193,.471)*pass);
        scatter+=haze(eye,d,len,knee+float3(-8.717,7.37,.217),5.14,float3(.061,.241,.573)*pass);
        // 贴近膝部的薄浪。用视线截取卷浪表面到近侧水膜的一段距离，按透过率累积有方向的风沫。
        float f=24.*t;
        float escape=1.-smoothstep(879.,890.,f);
        if(escape>.0001){
            float wetStep=t-35.681;
            float lift=gauss((f-867.41)/14.831);
            float initial=gauss((f-847.17)/5.517);
            float pulse=gauss((f-857.27)/7.164);
            float3 origin=eye-float3(g.legB.x,0.,g.legB.z);
            float3 wet=p-float3(g.legB.x,0.,g.legB.z);
            float shelf=smoothstep(2.397,3.567,wet.y)*(1.-smoothstep(12.037,15.91,wet.z))*smoothstep(4.17,6.311,wet.z);
            float greenFront=smoothstep(.011,.331,c.g-.903*c.b);
            float3 fog=0.;
            float transmit=1.;
            float edge=8.447+.731*wetStep;
            float lo=max(0.,(edge+6.14-origin.z)/d.z);
            float hi=min(len,(edge-1.831-origin.z)/d.z);
            float stepLength=max(0.,hi-lo)/13.;
            float jitter=fract(hash2(id)+g.fx.z);
            if(stepLength>0.)for(int i=0;i<13;++i){
                float3 q=origin+d*(lo+(float(i)+jitter)*stepLength);
                float dx=q.x-2.271-2.781*wetStep;
                float zz=q.z-edge+.094*dx;
                float h=q.y-6.319+.173*initial+.331*wetStep+.024*zz*zz;
                float3 drift=q-float3(3.671,-1.239,1.537)*wetStep;
                float3 shearFlow=drift*float3(.943,1.47,.637)+float3(0.,.193*dx*dx,.117*dx);
                float swell=skyNoise(shear(shearFlow),tex);
                float twist=skyNoise(2.917*shearFlow+1.617*swell,tex);
                float hairs=skyNoise(shear(7.16*shearFlow+.716*twist)+float3(-1.07,2.161,.173)*wetStep,tex);
                float grit=skyNoise(shearFlow*16.47+.917*hairs,tex);
                float foam=.81*(swell-.473)+.491*(twist-.463)+.337*(hairs-.49)+.214*(grit-.531);
                float high=h+.354*max(0.,dx)*max(0.,dx)+.073*min(0.,dx)*min(0.,dx);
                float ochre=smoothstep(.148,.677,.391+.731*foam+.193*(grit-.467));
                float fall=high+.173*zz+1.213*foam+.29*select(-.36,1.,dx>0.)*(swell-.41);
                float roll=gauss(fall/(.596+.417*lift))*gauss((dx+.137)/5.193);
                float cap=gauss((zz-1.637-.736*foam)/.917)*roll;
                float returnWave=h+1.717+.237*sin(.971*dx+1.417*t)+.071*dx+.137*zz-.367*foam;
                float face=gauss(returnWave/.561)*gauss((zz-2.131)/.941)*gauss((q.x-1.317)/7.571);
                float vapour=smoothstep(.024,.747,.444+.91*foam);
                float puff=gauss((fall-.281)/1.813)*gauss((zz-1.441)/2.591)*gauss((dx+.537)/5.216);
                float veil=gauss((q.y-3.661+.11*dx+.413*zz+.731*foam-.411*twist)/.231)*gauss((zz-1.713)/1.436)*gauss((dx+1.61)/6.41);
                float windward=smoothstep(.071,2.641,dx);
                float density=(.013+3.741*ochre*vapour)*(1.591*cap+.273*face+.039*puff+.437*veil);
                density*=.723+2.917*windward;
                float phase=gauss((q.x-1.761-1.713*wetStep)/3.613);
                float rim=gauss((fall-.313)/.716)*(.471+.711*(hairs+grit-.436));
                float daylight=(.317+.691*lift+.16*pulse)*(.096+.483*phase+.491*windward)*(.23+1.117*rim);
                float3 light=float3(.007,.031,.072)*(.217+.961*twist)+float3(.23,.677,1.216)*daylight*(.377+.681*ochre+.79*grit);
                light+=float3(2.631,8.136,10.141)*initial*gauss((q.x-.153)/1.217)*gauss((q.y-6.136)/1.113)*(.097+rim)*(.103+1.891*grit*grit);
                light=mix(light,float3(.006,.029,.064)*(.391+twist),saturate(.917*face));
                light+=float3(.101,.271,.437)*veil*(.217+1.137*hairs)*(.31+.717*lift);
                float opacity=1.-exp(-stepLength*density*escape);
                fog+=transmit*opacity*light;
                transmit*=1.-opacity;
            }
            float wall=gauss((wet.y-4.611)/2.17)*gauss((wet.z-8.93)/5.81);
            c*=1.-.584*escape*wall;
            c*=1.-.889*greenFront*shelf*escape;
            // 浪背的气泡把灯在表面下方的亮斑分割成几个互相追逐的小分支。
            float2 follow=float2(wet.x-3.337-2.941*wetStep,wet.y-1.667+.196*(wet.x-3.41)-.066*(wet.z-11.37));
            float3 under=wet*float3(1.137,3.137,.891)+float3(-2.417,1.437,.473)*wetStep;
            float lace=skyNoise(under,tex);
            float pocket=skyNoise(shear(under*2.417)+1.311*lace,tex);
            float shred=skyNoise(7.361*under+pocket,tex);
            float split=smoothstep(.09,.84,.371*lace+.443*pocket+.243*shred);
            float breakage=smoothstep(.197,.761,.17*lace+.591*pocket+.431*shred-.231*smoothstep(3.416,4.241,wet.y));
            float halo=gauss((follow.x+.391*(pocket-.436))/1.361)*gauss((follow.y+.413*(pocket-.481))/.511)*gauss((wet.z-10.79)/3.26)*gauss((f-850.11)/9.673);
            float source=gauss((follow.x+.317)/.791)*gauss((follow.y-.116)/.343)*gauss((wet.z-10.73)/2.317);
            c+=float3(.091,2.617,.441)*halo*(.117+1.617*breakage*split)+float3(.541,2.731,1.313)*source*(.107+3.413*breakage)*initial;
            float farther=smoothstep(9.371,14.217,wet.z)*gauss((f-855.11)/14.117);
            c*=1.-greenFront*farther*(.937-.491*split);
            float current=gauss((f-853.131)/12.773)*greenFront;
            float stripe=gauss((wet.z-12.11+.287*wet.x+1.173*(lace-.471))/1.437);
            float dipped=gauss((wet.x-2.691-2.317*wetStep)/2.476)*stripe;
            c*=1.-current*(.41+.523*smoothstep(10.73,15.131,wet.z))*(1.-.719*breakage*breakage);
            c+=float3(.131,.811,.231)*current*dipped*(.117+1.776*breakage);
            float side=gauss((wet.z-10.681)/4.937)*gauss((wet.y-3.844-.083*wet.x)/1.917);
            float flume=gauss((wet.y-3.671-.113*wet.x+.041*(wet.z-10.147)+.173*(pocket-.49))/.479)*gauss((wet.x+1.19)/5.341)*gauss((wet.z-8.147)/5.471);
            float3 crossingGlow=float3(.111,.279,.457)*flume*(.171+.617*breakage*breakage);
            c+=crossingGlow*escape;
            float fleck=smoothstep(.37,.841,.51*pocket+.23*shred+.47*lace);
            c+=float3(.019,.087,.131)*side*fleck*(.321+.791*shred)*escape;
            c=c*transmit+fog;
            scatter*=transmit;
        }
        float aftermath=smoothstep(879.,891.,f);
        if(aftermath>.0001){
            // 回落的浪肩。密集细沫在顶端压成一段阻光的白水，下面保留绿色折光与第二层回涌。
            float u=t-37.37;
            float ebb=smoothstep(918.,947.,f);
            float pulse=.96*gauss((f-907.131)/2.193)+.744*gauss((f-913.971)/1.431)+1.121*gauss((f-915.93)/.696);
            float crack=.887*gauss((f-907.313)/2.261)+.031*gauss((f-913.67)/1.316)+.614*gauss((f-915.969)/.609);
            float large=gauss((f-890.77)/6.176);
            float3 origin=eye-float3(g.legB.x,0.,g.legB.z);
            float3 wet=origin+d*len;
            float bed=17.47+.971*u+.431*sin(2.17*u);
            float lo=max(0.,(bed+4.317-origin.z)/d.z);
            float hi=min(len,(bed-4.173-origin.z)/d.z);
            float stepLength=max(0.,hi-lo)/12.;
            float jitter=fract(hash2(id)+g.fx.z);
            float3 foamLight=0.;
            float transmit=1.;
            if(stepLength>0.)for(int i=0;i<12;++i){
                float3 q=origin+d*(lo+(float(i)+jitter)*stepLength);
                float dx=q.x+.217+1.211*u;
                float zz=q.z-bed+.143*dx;
                float h=q.y-4.913+.17*dx+.614*ebb+.073*zz;
                float3 drift=float3(.789*dx-2.974*u,1.341*h+.31*dx+.93*u,.83*zz-1.417*u);
                float crest=skyNoise(shear(drift),tex);
                float mist=skyNoise(shear(drift*2.793)+.847*crest,tex);
                float salt=skyNoise(drift*6.13+.71*mist,tex);
                float tip=skyNoise(drift*15.13+1.37*salt,tex);
                float rough=.841*(crest-.51)+.511*(mist-.531)+.314*(salt-.517)+.171*(tip-.481);
                float tilt=.481*sin(2.913*u-.917*dx)+.167*sin(4.771*u+1.713*dx);
                float rim=h+.576*tilt-.397*large+.137*zz+.846*rough;
                float layer=gauss(rim/.814)*gauss((zz-1.417-.371*tilt)/1.917);
                float back=gauss((h+.59+.619*rough)/.631)*gauss((zz-1.17)/1.371);
                float dense=smoothstep(.21,.791,.488+rough);
                float vapor=gauss((h+.437*zz+.617*tilt)/1.417)*gauss((zz+.17)/3.917);
                float foam=(.021+.87*dense*dense)*(.819*layer+.291*back+.113*vapor);
                float veil=gauss((dx-.716)/3.481)*(.477+.413*dense)*(.36+.691*tip+.37*salt);
                float light=(.231+.771*large+.716*ebb+1.477*pulse)*(.396+.691*veil);
                float3 colour=float3(.011,.071,.143)*(.171+.617*salt)+float3(.114,.517,.737)*light*(.331+.847*mist);
                colour+=float3(.391,1.171,1.617)*crack*(.71+.511*crest)*gauss((dx+1.414)/3.137);
                colour+=float3(.041,.217,.374)*smoothstep(918.,931.,f)*gauss((dx+.461)/1.37)*(.341+.917*tip);
                colour=mix(colour,float3(.013,.061,.126)*(.317+.931*salt),saturate(.713*back)*(1.-.617*pulse));
                float opacity=1.-exp(-stepLength*foam*aftermath);
                foamLight+=transmit*opacity*colour;
                transmit*=1.-opacity;
            }
            float water=smoothstep(12.13,16.817,wet.z)*(1.-smoothstep(5.316,7.131,wet.y));
            float greenFront=smoothstep(.011,.311,c.g-.893*c.b);
            float opening=gauss((wet.x+.11+1.311*u)/1.713)*gauss((wet.y-4.173+.736*ebb)/.861);
            float shimmer=(.816*large+.551*gauss((f-899.)/5.17)+.417*gauss((f-948.)/10.13));
            c*=1.-aftermath*water*float3(.267,.28,.321)*(1.-.716*greenFront);
            c+=float3(.011,.417,.137)*opening*water*shimmer*(.263+.471*greenFront);
            float exposure=gauss((wet.x+3.473)/3.177)*gauss((wet.z-3.631)/6.431);
            float3 key=float3(.173,.317,.576)*pulse*(.017+.471*exposure);
            float rise=gauss((wet.y-5.731-.076*wet.x)/3.63);
            float thin=smoothstep(4.343,5.341,wet.y)*rise;
            float rim=gauss((wet.x+3.737)/1.437)*gauss((wet.z-4.037)/3.716);
            c+=key*aftermath*thin;
            float3 body=wet*float3(.917,3.813,.491)+float3(-3.66,-1.731,1.317)*u;
            float wetFold=skyNoise(shear(body),tex);
            float rip=skyNoise(shear(body*2.817)+1.417*wetFold,tex);
            float lump=skyNoise(9.174*body+1.117*rip,tex);
            float detail=smoothstep(.231,.811,.413*wetFold+.417*rip+.316*lump);
            float left=gauss((wet.x+1.941)/3.71);
            float dab=gauss((wet.y-4.777-.69*wetFold+.717*ebb+.11*wet.x)/1.037);
            float offAxis=gauss((wet.z-bed)/4.713);
            float3 amber=float3(.716,.741,.377)*crack*rim*thin;
            float3 daylight=float3(.111,.411,.736)*(1.131*large+.471+.137*ebb+.67*pulse);
            float edge=offAxis*dab*(.217+1.136*detail)*(.176+.791*left);
            float3 underLight=daylight*edge*(.071+.619*detail)+float3(.017,.067,.142)*water*detail*(1.-.719*large);
            c+=amber+(1.-.831*greenFront)*underLight*aftermath;
            float haze=gauss((wet.y-5.41-.114*wet.x)/.711)*gauss((wet.z-bed-1.091)/5.137)*(.317+.819*detail);
            c+=float3(.327,.791,1.17)*haze*(.317+1.31*left)*(pulse*.713+crack*.467);
            // 主闪沿水气和胫甲银边飞快扫过，后方背光雾柱的衰减慢于面前的散沫。
            float behind=smoothstep(2.17,5.53,wet.y)*smoothstep(9.14,19.631,len);
            float broad=gauss((wet.y-6.337)/4.737)*gauss((wet.x+1.17)/6.341);
            float3 legSpace=(float4(p-bones[13][3].xyz,0.)*bones[13]).xyz;
            float hull=(1.-smoothstep(7.619,9.73,length(legSpace.xz)))*smoothstep(-.31,4.431,wet.y);
            float spill=behind*crack*(.373+1.231*broad)*(1.-.913*hull);
            // 银边外侧的风雨被逆光照穿，背后的检修盖仍处在宽大的遮光区内。
            float air=smoothstep(19.313,30.417,len)*gauss((wet.y-6.19)/4.131);
            float stormEdge=gauss((wet.x+4.617)/2.176)*(.281+.917*detail)*air;
            c+=float3(.083,.437,.831)*stormEdge*(.217+1.617*pulse)*aftermath;
            float silver=gauss((wet.x+3.77)/.47)*gauss((wet.z-4.13)/2.17);
            c+=float3(.711,2.241,3.117)*spill*(.313+.617*detail);
            c+=float3(.311,.461,.543)*silver*(.717+.513*detail)*aftermath;
            float backWall=gauss((wet.z-3.441)/6.71)*gauss((wet.y-7.107)/4.731);
            c*=1.-aftermath*.444*backWall*(1.-silver)*(1.-.517*pulse);
            float rearLift=gauss((wet.x-4.47)/4.117)*gauss((wet.z-5.117)/3.537)*gauss((wet.y-5.171)/2.167);
            c+=float3(.023,.171,.439)*rearLift*aftermath*detail*(.371+1.131*ebb);
            c=c*transmit+foamLight;
            c+=float3(.034,.231,.059)*greenFront*shimmer*aftermath;
            // 浪脚下的绿光经过近浪二次散射，水幕掠过时只剩短促的碎光。
            float2 beam=float2(-.183-1.036*smoothstep(886.,912.,f)-1.461*ebb,3.53-.49*smoothstep(886.,912.,f)-.331*ebb);
            float2 target=origin.xy+d.xy*(9.137-origin.z)/d.z-beam;
            float2 screen=target+float2(rip-.417,wetFold-.476)*.217;
            float expose=gauss((length(screen)-.336)/(.076+.071*large))*(.017+1.13*(1.-smoothstep(-.277,.013,screen.x+.3*screen.y)));
            float passing=gauss((f-899.61)/5.341)+.431*large+.27*gauss((f-952.)/7.317);
            float3 reveal=float3(.019,1.413,.317)*expose*passing*(.261+1.131*detail);
            float waver=gauss((f-897.417)/5.841)+.47*gauss((f-890.171)/5.861);
            c+=reveal*water*aftermath*(.491+.514*waver);
            // 横向照进浪脊的电光，随浓雾与破碎的水面绕射。在下层的清水中迅速衰减。
            float line=gauss((wet.y-5.011+.277*wet.x-.417*rip)/.899)*offAxis;
            float scour=gauss((wet.x+2.714)/3.43)*(.771+.617*detail);
            c+=float3(.14,.316,.571)*line*crack*(.317+1.361*scour);
            c*=1.-.347*large*water*(1.-.894*greenFront);
            float emerald=gauss(screen.x/1.431)*gauss(screen.y/.711)*water*(.231+.647*detail);
            c+=float3(.011,.211,.139)*emerald*aftermath*(.317+.717*ebb);
            float veil=gauss((wet.y-5.417-.68*wetFold+.636*ebb+.121*wet.x)/1.117)*offAxis;
            float headwind=gauss((wet.x+1.314)/3.114)*(.297+.717*detail);
            c+=float3(.036,.261,.339)*veil*(.197+1.413*headwind)*aftermath*(.719+.611*ebb-.417*large);
            float lowFog=gauss((wet.y-4.671-.171*wetFold+.631*ebb+.161*wet.x)/.54)*offAxis;
            c+=float3(.111,.447,.679)*lowFog*(1.-.841*greenFront)*(.197+.741*headwind)*(.647*pulse+.271*large+.19*ebb);
            // 光带所在的浪肩先挡住近处的回流，低处气泡透出绿光。风压把发亮的部分推向相机前方。
            float3 crestP=origin+d*(bed-origin.z)/d.z;
            float2 pr=crestP.xy;
            float mid=pr.y+.141*pr.x+.017*detail;
            float wash=gauss((mid-5.171-.39*(rip-.376))/1.043);
            float thick=smoothstep(.31,.911,.434*wetFold+.497*rip+.197*lump);
            float front=(1.-smoothstep(3.637,4.913,mid+.513*(rip-.57)))*smoothstep(5.67,14.71,wet.z);
            float flutter=gauss((f-891.71)/1.173);
            float highWind=gauss((pr.x+1.637)/4.313);
            float3 seaIce=float3(.847,1.294,1.667)*wash*(.619+.591*thick);
            float3 polar=float3(.017,.179,.317)*wash*(.273+.919*detail);
            float3 dusk=float3(.007,.047,.114)*(.317+.617*rip+.261*wetFold);
            float facing=gauss((pr.x+1.17)/6.471)*(.411+.671*highWind);
            float scatterKey=(.097+1.047*crack+.461*pulse);
            c*=1.-.73*front*saturate(.111+1.14*crack+.719*large+.291*pulse);
            c+=front*dusk*(.717+.347*greenFront)*(.391+.917*large);
            c+=(.19*large+.917*crack+.213*flutter+.311*pulse)*seaIce*facing;
            c+=polar*scatterKey*(.317+1.711*highWind);
            c+=float3(.221,.619,1.031)*flutter*(.471+.341*detail)*(.117+1.313*wash);
            c+=float3(.011,.171,.137)*emerald*(.337+crack);
            c+=float3(.083,.147,.171)*crack*wash*gauss((pr.x+1.617)/2.731);
            // 雷光穿过两层烟雨，滞留在膝甲上沿与卷回的白沫之间。体积散射随实际波峰与相机距离偏转。
            float discharge=crack*(.733+.271*smoothstep(905.,909.,f))+.119*gauss((f-903.47)/.86);
            float abeam=gauss((mid-5.213-.113*rip)/.761)*gauss((pr.x+.817)/3.019);
            float wrap=gauss((mid-5.147+.266*(wetFold-.471))/1.311)*gauss((pr.x+1.747)/4.917);
            float eclipse=smoothstep(5.687,6.364,mid)*hull;
            float lower=(1.-smoothstep(3.817,5.147,mid+.17*wetFold))*smoothstep(11.,17.031,wet.z);
            float roof=gauss((mid-5.731)/1.437)*(.817+.341*wetFold);
            float shield=1.-.796*eclipse;
            c*=mix(1.,shield,clamp(1.76*discharge,0.,1.));
            c*=1.-.663*lower*min(1.,discharge*2.141)*(.843+.211*rip);
            c+=float3(.051,.716,.871)*roof*wrap*discharge;
            float3 hazeWhite=float3(.741,2.147,2.031)*abeam*discharge*(.671+.413*detail);
            c+=hazeWhite+float3(.231,.661,.871)*wrap*discharge;
            c+=float3(.091,1.716,.491)*emerald*discharge*(.171+.671*expose);
            // 电光在含气量最高的浪沫内部多次散射，离开浪峰的碎水保持半透明。
            float squall=saturate(pulse+.771*crack);
            float airborne=gauss((mid-4.87+.241*(rip-.411))/.846)*gauss((pr.x+1.131)/3.643);
            float3 leftKey=float3(1.416,2.919,2.617)*squall*airborne*(.341+.917*detail);
            float patch=gauss((wet.x+1.477)/2.431)*gauss((wet.y-4.617+.411*ebb)/.776);
            float3 frontKey=float3(.084,.471,.617)*water*patch*(.317+.891*rip)*(.417+1.133*ebb);
            c+=leftKey+frontKey;
            float farSide=gauss((wet.x-6.417)/4.373)*gauss((wet.z-4.113)/6.113);
            c*=1.-.317*farSide*(.271+.761*detail)*(1.-.511*squall);
            float clearDoor=gauss((mid-4.477)/.441)*gauss((pr.x+.31)/2.13);
            c+=float3(.012,.637,.39)*clearDoor*(.17+1.377*greenFront)*(.217+.763*detail)*(.241+.763*squall);
            c*=1.-.231*front*squall;
            c+=float3(.071,1.57,.29)*expose*(.337+.863*discharge)*water;
            c+=float3(.174,1.16,.341)*gauss((screen.x+.171)/.479)*gauss((screen.y+.073)/.231)*large*water*(.217+1.114*detail);
            c+=float3(.017,.217,.083)*gauss(length(screen)/.647)*water*(.291+.771*detail)*(.71*large+.89*passing);
            c*=1.-.091*gauss((f-913.17)/1.917);
            scatter*=transmit;
        }
        // 沿胫甲外侧的长筋求摄影光线的最近点。近处翻起的水壁截断光路，银边越过浪尖才会重新亮起。
        {
            float f=24.*t;
            float3 upper=mulPoint(bones[13],float3(-3.617,-4.137,3.36));
            float3 lower=mulPoint(bones[13],float3(-3.549,-14.461,3.261));
            float3 rail=lower-upper;
            float3 proj=rail-dot(d,rail)*d;
            float a=saturate(dot(eye-upper,proj)/max(.01,dot(proj,proj)));
            float3 loc=mix(upper,lower,a)-eye;
            float nearest=dot(d,loc);
            float dist=length(loc-nearest*d);
            float blink=gauss((f-906.636)/2.671)+.56*gauss((f-913.39)/3.797)+.73*gauss((f-915.91)/1.19);
            float key=gauss((f-861.73)/11.47)+.413*gauss((f-890.17)/5.191);
            float thin=gauss((dist-.094)/.138);
            float metal=smoothstep(nearest-1.917,nearest-.146,len);
            float spray=skyNoise(float3(a*7.991,d.x*13.63+.417*t,.146*t),tex);
            float3 silver=float3(1.313,1.61,1.431)*(.111+.417*key+1.217*blink+.419*smoothstep(914.,932.,f));
            float3 tungsten=float3(1.517,1.379,.367)*(.317*key+1.713*blink);
            float3 light=thin*silver+gauss(dist/.267)*tungsten+.117*gauss(dist/.817)*silver;
            scatter+=light*metal*(.617+.97*spray);
        }
    }
    if(g.cue.x==14.){
        float back=smoothstep(1167.,1193.,24.*t);
        {
            // 穿云的光源保持世界方位。先扫到山脊和海面，近处的钢板和雨幕按物距遮挡。
            float pulse=g.sun.w*(1.-.331*gauss((24.*t-1081.)/6.717));
            float f=24.*t;
            float heading=1.-smoothstep(1163.,1186.,f);
            float stormEdge=gauss((f-1048.33)/8.24);
            float thunder=gauss((f-1081.)/5.813);
            float deep=gauss((f-1096.67)/7.613);
            float side=gauss((f-1118.39)/4.176);
            float cross=gauss((f-1187.413)/4.11);
            float camera=distance(eye,g.anchor.xyz);
            float3 layer=(eye+d*min(len,67.776))*float3(.137,.277,.083)+t*float3(.511,1.926,.061);
            float rainLift=skyNoise(shear(layer),tex);
            float graupel=skyNoise(layer*3.414+float3(.491,.67,0.)*t,tex);
            float shell=skyNoise(layer*8.731+graupel*.167,tex);
            float sheet=smoothstep(.331,.766,.594*rainLift+.239*graupel+.167*shell);
            float altitude=smoothstep(1.31,16.71,eye.y+min(camera,len)*d.y);
            float cloudGap=smoothstep(.967*camera,1.693*camera,len);
            // 岩崖截住最远一层蓝光。山前雨丝仍会被照亮，站在近处的机身只受前方雨层的影响。
            float top=smoothstep(1098.1,1099.99,len);
            float cliff=step(p.z,-511.)*(1.-top);
            float portCloud=skyNoise(d*float3(7.1,9.13,3.76)+t*float3(-.057,.183,-.141),tex);
            float contrast=smoothstep(.276,.781,.63*portCloud+.37*graupel);
            float banks=1.-.889*cliff;
            float westward=1.-smoothstep(1084.,1096.,f);
            float early=1.-smoothstep(1057.,1078.,f);
            float flank=smoothstep(.817*camera,1.113*camera,len);
            float3 bias=normalize(float3(-.36,.279,-1.));
            float3 upper=normalize(float3(.716,.574,-1.));
            float cold=pow(saturate(dot(d,bias)),9.);
            float high=pow(saturate(dot(d,upper)),7.);
            float near=pow(saturate(dot(d,normalize(g.mask.xyz-eye))),7.);
            float through=1.-smoothstep(.783,1.09,d.y);
            float diffuse=(.186+.814*altitude)*(.457+.481*rainLift+.341*sheet);
            float lift=pulse*heading*diffuse*(.808+.347*westward)*(.59+.693*contrast)*(.789+.216*banks)*(1.-.167*early*near);
            float beam=stormEdge*(.131+.969*cold)+thunder*(.341+.517*high)+deep*(.633+.634*high)+side*(.131+.741*high);
            scatter+=float3(.047,.196,.597)*lift*(.131+.976*sheet+.177*graupel)*(.176+.143*near+.097*beam);
            scatter+=float3(.131,.489,1.317)*lift*cloudGap*(.481+beam)*through*banks;
            scatter+=float3(.097,.241,.511)*lift*beam*flank*(.147+.971*sheet)*(.411+.589*banks);
            scatter+=float3(.107,.311,.716)*lift*cloudGap*top*stormEdge*(.337+.88*cold+.49*contrast);
            float toward=(1.-smoothstep(1036.,1052.,f))+.691*gauss((f-1066.7)/11.61)+gauss((f-1072.7)/5.61);
            scatter+=float3(.006,.034,.071)*heading*cloudGap*top*toward*(.179+1.16*contrast)*(.589+.914*high);
            scatter+=float3(.013,.038,.076)*heading*gauss((f-1105.47)/20.137)*diffuse*flank*(.197+1.137*sheet)*banks;
            // 远处暴雨在伴飞机前后形成两层明暗交替的水幕。远层被肩膀和海崖遮挡，近层只在雷光下显形。
            float gustLight=gauss((f-1114.971)/8.411);
            float roll=gauss((f-1118.139)/5.211);
            float passing=smoothstep(.31,.681,.491*rainLift+.277*shell+.436*portCloud);
            float rim=gauss((d.y-.14+.116*(portCloud-.49))/.317);
            float ray=pow(saturate(dot(d,normalize(float3(.469,.337,-.884)))),13.);
            float spot=pow(saturate(dot(d,normalize(float3(-.333,.039,-1.)))),31.);
            float tide=smoothstep(.961*camera,1.21*camera,len)*(.337+1.231*passing);
            scatter+=float3(.063,.183,.291)*gustLight*tide*rim*(.093+.531*ray+.327*spot);
            scatter+=float3(.043,.113,.216)*roll*tide*(.126+1.171*spot+.24*ray)*(.131+1.537*pulse);
            scatter+=float3(.141,.364,.571)*stormEdge*flank*(.041+.416*cliff+.471*spot)*(.11+1.311*pulse)*(.141+.746*passing);
            float front=gauss((f-1088.39)/7.977)+.617*gauss((f-1068.16)/17.61)+.691*gauss((f-1134.3)/14.739);
            float liftLamp=gauss((f-1048.41)/7.361);
            float highCloud=smoothstep(.37,.79,.31*sheet+.47*portCloud+.216*graupel);
            float slat=(.117+1.837*highCloud)*(.513+.617*rainLift);
            scatter+=float3(.011,.037,.061)*heading*slat*front*flank;
            scatter+=float3(.214,.596,1.611)*pulse*liftLamp*top*(.071+1.157*cold)*(.373+.731*contrast);
            // 港口上方两层相叠的薄云。第一击在峭壁后照亮右侧的雨帘，回闪抬高到伴飞机上方。
            if(heading>.01&&f<1111.){
                float starboard=pow(saturate(dot(d,normalize(float3(.598,.294,-.756)))),11.);
                float ceiling=pow(saturate(dot(d,normalize(float3(.371,.631,-.737)))),10.);
                float crown=pow(saturate(dot(d,normalize(float3(-.144,.443,-.889)))),10.);
                float gapWind=gauss((f-1048.81)/5.717)+.244*gauss((f-1052.3)/1.661);
                float boltWind=gauss((f-1080.67)/5.511);
                float downpour=gauss((f-1096.51)/6.116);
                float rimLight=(.327+.933*contrast+.217*graupel);
                float pitch=.397+.718*rainLift+.447*sheet;
                float waterPath=flank*(.197+.533*cliff+.331*cloudGap);
                float scud=pow(saturate(dot(d,normalize(float3(.16,-.037,-.986)))),47.);
                float stormWave=(.437+.613*passing)*smoothstep(3.1,27.,len)*scud;
                float3 cloudLight=float3(.157,.578,1.297);
                float strike=gapWind*pulse*(.031+.469*smoothstep(.67,1.361,pulse));
                scatter+=cloudLight*strike*starboard*rimLight*(.71*waterPath+.757*top+.173*flank);
                scatter+=float3(.031,.137,.311)*strike*stormWave*pitch;
                scatter+=cloudLight*pulse*boltWind*flank*(.064*starboard+.173*ceiling+.089*crown)*pitch;
                scatter+=float3(.038,.104,.137)*pulse*downpour*flank*(.931*ceiling+.717*crown)*rimLight;
                scatter+=float3(.004,.023,.051)*pulse*boltWind*pitch*near*altitude;
            }
            scatter+=float3(.014,.033,.043)*heading*flank*front*(.17+.61*shell);
            // 从手指和前臂甩出的水接住右侧伴飞机的光。由姿态求波源，邻近的拳面只接收亮边。
            if(heading>.001){
                float turn=gauss((f-1048.61)/7.13)+.613*gauss((f-1066.91)/11.41);
                float blink=gauss((f-1097.13)/4.576);
                float sideCut=gauss((f-1117.43)/4.611);
                float dark=1.-smoothstep(1071.,1091.,f);
                float3 curtainSite=eye+d*min(len,camera*.814);
                float3 skyPos=curtainSite*float3(.177,.117,.113)+float3(1.13,1.76,.17)*t;
                float gauze=skyNoise(shear(skyPos)+rainLift*.31,tex);
                float speck=skyNoise(skyPos*5.377+gauze*.611,tex);
                float cell=smoothstep(.357,.723,.591*gauze+.266*speck+.143*rainLift);
                float dust=.317+1.17*cell+.271*shell;
                float3 starboard=mulPoint(bones[9],float3(2.711,-9.417,1.771));
                float3 spark=mulPoint(bones[11],float3(-1.674,1.371,2.947));
                float3 port=mulPoint(bones[6],float3(-1.79,-4.67,3.883));
                float3 flare=mulPoint(bones[8],float3(-1.716,-2.941,3.671));
                float wavelet=gauss((f-1120.21)/3.119)+.614*gauss((f-1096.13)/4.241);
                scatter+=haze(eye,d,len,flare,4.31,float3(.417,.981,1.531))*wavelet*dust*.993;
                float3 brow=mulPoint(bones[0],float3(-1.577,4.014,7.941));
                float3 beamRise=mulPoint(bones[16],float3(-2.101,4.426,5.917));
                float3 sweep=normalize(float3(-.111,.791,.27));
                float spine=gauss((f-1137.13)/15.741);
                float fall=gauss((f-1155.36)/11.771);
                float right=gauss((f-1077.36)/5.71);
                float3 glint=float3(.377,.614,.697)*(.079+.921*turn+.731*fall);
                scatter+=haze(eye,d,len,starboard,4.317,glint)*dust*(.11+.716*pulse+.39*fall);
                scatter+=haze(eye,d,len,spark,2.317,glint)*dust*(.031+.571*pulse+.317*fall);
                scatter+=haze(eye,d,len,port,5.716,float3(.63,.821,.711))*(.046+.471*turn+.327*blink+.054*fall)*dust;
                scatter+=haze(eye,d,len,brow,2.741,float3(.116,.43,.947))*(.177+.216*turn+.071*liftLamp+.031*fall);
                scatter+=haze(eye,d,len,brow+float3(1.931,0.,0.),2.131,float3(.171,.441,.966))*(.146+.231*turn+.067*dark);
                float reach=smoothstep(1079.,1098.,f)*(1.-smoothstep(1155.,1168.,f));
                float3 white=float3(1.251,1.527,1.169)*reach*(.613+blink+.396*sideCut);
                if(reach>.001){
                    scatter+=seaBeam(world,tex,phase,eye,d,len,beamRise,sweep,white*1.241,.13,31.117,.41);
                    scatter+=haze(eye,d,len,beamRise,1.721,white*.551);
                }
                float3 gateLight=float3(-77.24,57.513,-682.);
                float3 gateFocus=gateLight+float3(12.,-9.,5.);
                float3 cream=float3(.839,.987,.817)*(.411+.747*turn+.411*blink);
                scatter+=haze(eye,d,len,gateFocus,47.13,cream)*dust;
                scatter+=haze(eye,d,len,gateLight,83.7,cream*.116)*dust;
                float3 warmMist=float3(.087,.311,.646)*(.116+1.513*pulse)*(.373+1.231*cell);
                float3 moon=float3(.441,.714,1.071)*pulse*(.314+1.41*cell);
                float3 rim=normalize(float3(-.217,.147,-.966));
                float fog=pow(saturate(dot(d,rim)),15.)*smoothstep(.841*camera,.986*camera,len);
                float alt=eye.y+d.y*camera;
                float stormBank=gauss((alt-11.47)/8.416);
                float wave=gauss((alt-2.41)/4.414);
                float mount=gauss((alt-14.116)/9.171);
                float fine=gauss((d.y-.117)/.131);
                float oncoming=pow(saturate(dot(d,normalize(float3(.379,.143,-.916)))),31.);
                scatter+=warmMist*fog*(.071+.773*mount)*(turn+.783*right)*(.137+.41*cloudGap);
                scatter+=moon*(1.417*turn+.416*blink)*(.059+.431*fog)*flank*(.211+.71*cliff);
                scatter+=warmMist*oncoming*flank*fine*(turn+.417*right)*(.311+.173*sheet);
                scatter+=float3(.091,.521,1.531)*wave*(.617+.771*sheet)*(.146+.817*pulse)*turn*near;
                scatter+=float3(.114,.391,.741)*stormBank*near*right*(.17+.887*cell)*(.217+1.317*pulse);
                scatter+=float3(.003,.004,.004)*(.116+.711*spine+.416*fall)*flank*(.316+1.171*cell);
                float3 upper=normalize(float3(.367,.427,-.887));
                float rise=pow(saturate(dot(d,upper)),19.);
                float3 edging=float3(.033,.051,.063)*rise*flank*(.216+sideCut+.339*fall);
                scatter+=edging*(.371+.771*sheet);
                float3 amber=mulPoint(bones[12],float3(.041,-7.381,6.15));
                scatter+=haze(eye,d,len,amber,2.376,float3(.581,.231,.013))*(.411+.311*liftLamp+.381*pulse)*dust;
            }
            // 转到背面以后，亮口沿着层云和破浪一侧快速后退。让驾驶舱与水下的两盏灯保留各自的色温。
            float retreat=1.-heading;
            float crest=gauss((f-1241.47)/4.471);
            float breakOver=gauss((f-1264.36)/4.631);
            float squall=gauss((f-1300.67)/5.313)+.47*gauss((f-1321.59)/4.63);
            float3 west=normalize(float3(1.,.373,1.17));
            float3 northwest=normalize(float3(-.521,.217,1.));
            float inland=pow(saturate(dot(d,west)),8.);
            float hail=pow(saturate(dot(d,northwest)),7.);
            float pocket=.317+.83*crest*hail+.834*inland*breakOver+.691*high*cross+.496*squall;
            float seaPower=pulse*retreat*(.412+.46*sheet+.517*rainLift);
            // 强光从屏幕左侧越过水线，云团自身遮住西侧天空。云间冰晶只在上缘形成一圈亮边。
            float leftGap=pow(saturate(dot(d,normalize(float3(.411,.217,.914)))),13.);
            float above=smoothstep(.106,.277,d.y);
            float chink=retreat*top*breakOver*(1.-leftGap)*(.377+.623*above);
            seaPower*=1.-.927*chink;
            c*=1.-.867*chink;
            scatter+=float3(.021,.076,.091)*seaPower*(.091+.141*squall)*(.271+.946*sheet);
            scatter+=float3(.079,.191,.207)*seaPower*cloudGap*pocket*(.144+1.016*graupel);
            scatter+=float3(.027,.113,.151)*seaPower*near*(.137+.611*sheet)*(.021+.211*flank);
            scatter+=float3(.014,.031,.043)*retreat*cloudGap*(.271+.297*sheet)*gauss((d.y-.091)/.244);
            // 闪光的边缘穿过迎风侧的碎云，落在第一列浪的背后。暗部与亮部用同一阵横风推进。
            float plate=gauss((d.y-.074+.031*(rainLift-.49)-.021*d.x)/.04);
            float narrow=gauss((d.y-.031+.021*(shell-.47))/ .017);
            float silver=gauss((d.y-.161+.047*(portCloud-.461))/.062);
            float curtain=smoothstep(1214.,1264.,f);
            float moonRay=gauss((d.x-.341)/.12)*gauss((d.y-.243)/.13);
            float fine=pow(saturate(dot(d,normalize(float3(-.214,.163,1.)))),14.);
            float horizon=plate*(.167+.937*sheet)+narrow*(.311+.887*shell);
            scatter+=float3(.241,.437,.531)*moonRay*breakOver*top*(.331+1.971*pulse);
            scatter+=float3(.097,.247,.341)*cloudGap*horizon*curtain*(.077+.316*pulse+.611*squall);
            scatter+=float3(.161,.291,.364)*cloudGap*fine*silver*(.081+.731*sheet)*curtain*(.037+.431*pulse);
            // 原段在肘后跳切。连续旋过时，海雾接过腿灯的照度，之后水线只余一圈柔软的反光。
            float pass=gauss((f-1176.93)/8.144);
            float brush=gauss((f-1193.917)/18.74);
            float over=gauss((f-1308.11)/3.21)+gauss((f-1321.24)/3.714);
            float3 damp=normalize(float3(-.071,.031,1.));
            float streak=pow(saturate(dot(d,damp)),11.);
            scatter+=float3(.031,.057,.081)*pass*(.167+1.031*sheet)*(.321+.743*flank);
            scatter+=float3(.021,.033,.046)*streak*brush*(.077+.861*sheet)*flank;
            scatter+=float3(.057,.147,.217)*pulse*over*top*(.191+.513*sheet);
            // 空气中较近的晶亮切面来自少量直径较大的水滴。曝光过程中沿同一阵风下落。
            if(retreat>.003){
                float swell=gauss((f-1300.13)/4.473)+.917*gauss((f-1321.47)/3.711)+.473*gauss((f-1308.54)/3.17);
                float leg=smoothstep(1229.,1251.,f);
                float bright=(.036+pulse)*(.111*leg+.951*swell+.296*breakOver);
                float bands=skyNoise(layer*.717+float3(1.113,-2.714,.31),tex);
                float whorl=smoothstep(.561,.761,.471*rainLift+.369*graupel+.141*sheet+.149*bands);
                float2 ice=galeRain(eye+float3(14.071,9.331,1.071),d,len,t+.617,bands,phase.y);
                scatter+=float3(.861,1.341,1.731)*ice.y*bright*(.074+1.391*whorl);
                scatter+=float3(.079,.241,.311)*ice.x*bright*whorl;
            }
            // 回闪时雨线的银白亮边来自低空云涡，弱光面保留透明度。远处高层的雨带受风压收束。
            float storm=gauss((f-1097.21)/3.461);
            float gust=gauss((f-1264.49)/6.731)+gauss((f-1300.67)/6.171)+gauss((f-1321.31)/6.17);
            float rest=smoothstep(1229.,1291.,f);
            float power=.016+.531*storm+.21*pass+.173*gust+.239*rest;
            if(power>.024||pulse>.041){
                float2 beads=galeRain(eye,d,len,t,graupel,phase.y);
                float arch=smoothstep(.261,.716,.31*sheet+.489*rainLift+.239*graupel);
                float3 diffuseRain=mix(float3(.076,.27,.493),float3(.111,.236,.247),retreat);
                float3 rimLight=mix(float3(.411,.817,1.326),float3(.583,.966,.979),retreat);
                float gain=power*(.016+.899*arch)*(.061+.941*pulse)*(1.-.387*retreat);
                float3 illumination=diffuseRain*(.371+flank)+rimLight*(.311+.972*graupel)*pulse;
                scatter+=beads.x*illumination*gain;
                scatter+=beads.y*rimLight*gain*(.379+1.316*pulse);
                scatter+=beads.x*diffuseRain*.147*pass;
                float3 border=mulPoint(bones[9],float3(2.17,-5.108,3.13));
                scatter+=haze(eye,d,len,border,4.166,float3(.981,1.231,1.219))*(.091*early+liftLamp*pulse*2.216)*heading;
                float3 lobe=mulPoint(bones[8],float3(-1.071,-7.619,3.16));
                scatter+=haze(eye,d,len,lobe,5.441,float3(.164,.397,.734))*(1.271*storm+.431*side+.411*pass)*heading;
            }
            if(heading>.001){
                float probe=gauss((f-1089.11)/7.261);
                float chest=gauss((f-1100.61)/9.736);
                float3 ridge=mulPoint(bones[12],float3(-4.716,-9.,-.913));
                float3 wind=mulPoint(bones[13],float3(3.716,-10.,.516));
                scatter+=haze(eye,d,len,ridge,5.113,float3(.134,.611,1.171))*(.921*probe+liftLamp*pulse+.711*storm)*heading;
                scatter+=haze(eye,d,len,wind,5.643,float3(.216,.413,.916))*(.831*probe+.33*chest+liftLamp*pulse)*heading;
            }
        }
        for(int j=0;j<2;j++){
            float s=j==0?-1.:1.;
            float3 lantern=mulPoint(bones[0],s<0.?float3(-17.188,7.662,-8.859):float3(15.746,12.021,-6.928));
            float3 lightAim=mulAxis(bones[0],float3(-.466*s,-.917,-.817));
            float far=s>0.?.016+(.173+.419*gauss((24.*t-1232.41)/14.173))*smoothstep(1201.,1227.,24.*t):.64-.37*smoothstep(1208.,1237.,24.*t);
            float3 amber=float3(1.193,1.239,.941)*(.831-.133*smoothstep(1221.,1274.,24.*t))*far;
            scatter+=haze(eye,d,len,lantern,2.816,amber)*back;
            scatter+=beam(world,tex,phase,eye,d,len,lantern,lightAim,amber*(s>0.?1.116:.531),.191,22.317,.421)*back;
            // 靠肩灯的射线从防浪罩外侧离开，经过反卷的盐雾落到海上。雾带方位由肩架和风向决定。
            if(s<0.&&back>.0001){
                float3 pivot=mulPoint(bones[0],float3(-17.188,7.662,-8.859));
                float3 plume=mulAxis(bones[0],float3(-.546,-.541,-.727));
                float3 drop=mulAxis(bones[0],float3(-.427,-.791,-.337));
                float3 dock=mulPoint(bones[0],float3(3.873,-2.975,-7.511));
                float arrival=smoothstep(1173.,1196.,24.*t)*(1.-smoothstep(1216.,1248.,24.*t));
                float close=gauss((t*24.-1201.46)/27.13);
                float3 site=eye+d*clamp(dot(pivot-eye,d),.011,len);
                float3 salt=site*float3(.387,.451,.231)+t*float3(3.166,1.017,.294);
                float curl=skyNoise(shear(salt),tex);
                float spume=skyNoise(salt*3.66+.714*curl,tex);
                float veil=.173+.481*smoothstep(.357,.66,.7*curl+.3*spume);
                float3 oil=float3(1.086,.939,.586)*(.047+.941*arrival)*back;
                scatter+=haze(eye,d,len,pivot,4.311,oil)*(.317+.473*veil);
                scatter+=beam(world,tex,phase,eye,d,len,pivot,plume,oil*.187,.166,29.39,.547)*veil;
                scatter+=beam(world,tex,phase,eye,d,len,pivot,drop,oil*.369,.096,31.71,.431)*(.236+veil);
                scatter+=haze(eye,d,len,pivot+plume*7.491,8.671,oil*.097)*veil;
                scatter+=haze(eye,d,len,dock,2.311,float3(.571,.511,.311)*close);
                scatter+=haze(eye,d,len,pivot+drop*14.669,10.711,oil*.043)*veil;
            }

        }
        float3 pelvis=mulPoint(bones[3],float3(0,-.714,-7.67));
        float3 direction=mulAxis(bones[3],float3(.0,-.486,-1.));
        float3 blue=float3(.081,.691,1.713);
        float3 shroud=mulPoint(bones[0],float3(0.,8.964,-9.317));
        float3 down=mulAxis(bones[0],float3(.0,-.989,-.441));
        float3 icy=float3(.163,.527,1.136)*(.146+1.176*smoothstep(1206.,1249.,24.*t))*back;
        scatter+=haze(eye,d,len,shroud,2.816,icy*.587);
        // 肩顶射灯落在甩起的水沫上，第二片水帘遮住手臂之前有一个向下移动的亮口。
        float pulseBack=smoothstep(1216.,1251.,24.*t);
        float3 chip=mulPoint(bones[0],float3(-15.416,3.917,-9.617));
        float3 tip=mulPoint(bones[0],float3(13.337,8.771,-9.417));
        float3 edge=mulAxis(bones[0],float3(-.331,-.977,-.471));
        float3 shadow=mulAxis(bones[0],float3(.361,-.831,-.691));
        float3 green=float3(.391,.794,.716)*pulseBack;
        float3 zinc=float3(.711,.741,.637)*pulseBack;
        scatter+=haze(eye,d,len,chip,3.791,green*1.447);
        scatter+=haze(eye,d,len,tip,3.514,zinc*.991);
        scatter+=beam(world,tex,phase,eye,d,len,chip,edge,green*.776,.261,21.41,.531);
        scatter+=beam(world,tex,phase,eye,d,len,tip,shadow,zinc*.677,.217,16.17,.511);
        scatter+=beam(world,tex,phase,eye,d,len,shroud,down,icy,.311,12.3,.527);
        scatter+=haze(eye,d,len,pelvis,2.717,blue*1.171);
        scatter+=beam(world,tex,phase,eye,d,len,pelvis,direction,blue*.217,.311,10.3,.713);

    }
    if(g.cue.w==1.){
    scatter+=haze(eye,d,len,g.alarm.xyz,1.656,float3(.918,.034,.004)*g.alarm.w);
    for(int j=0;j<2;j++){
        float s=float(j*2-1);
        float3 lamp=marker(bones,j,5);
        scatter+=haze(eye,d,len,lamp,1.42,float3(.614,.53,.349)*g.cabin.w);
        scatter+=beam(world,tex,phase,eye,d,len,lamp,mulAxis(bones[56],float3(.31*s,-.42,1)),float3(.72,.663,.466)*g.cabin.w,.226,26.,.18);
    }
    scatter+=haze(eye,d,len,g.cabin.xyz,4.62,float3(.266,.093,.011)*g.cabin.w);
    float3 buoy=mulPoint(bones[5],float3(0,5.31,0));
    scatter+=haze(eye,d,len,buoy,2.74,float3(2.91,.046,.009)*g.buoy.w);
    }
    float3 air=d*min(len,103.)*.071+eye*.04-float3(.37*t,-.078*t,0);
    float irregular=.51*skyNoise(air,tex)+.31*skyNoise(air*2.03,tex)+.18*skyNoise(air*6.73,tex);
    // 层状雨脚随风切过光柱，改变沿程的散射浓度，避免出现均匀的实心光锥。
    float3 band=(eye+d*min(len,69.)*.712)*float3(.23,.169,.249)-float3(t*1.813,-t*.331,t*.43);
    float weather=skyNoise(band,tex)*.636+skyNoise(shear(band)*2.873,tex)*.364;
    scatter*=.316+.904*irregular+.451*weather;
    if(g.cue.x==10.||g.cue.x==11.){
        // 热机表面的雨接触高温金属后汽化，向机体左侧和上方吹走。
        // 在机体空间积分，隔着前臂时只保留掌缘之前的水汽。
        bool macro=g.cue.x==10.;
        float3 fan=mulPoint(bones[4],float3(0,0,1.281));
        float3 path=fan-eye;
        float zf=dot(d,path);
        float3 rel=zf*d-path;
        float phaseX=dot(rel,g.right.xyz);
        float phaseY=dot(rel,g.up.xyz);
        float rad=length(rel);
        float fr=t*24.;
        float open=macro?.247+.61*smoothstep(673.,699.,fr):1.-smoothstep(732.,744.,fr)+smoothstep(815.,834.,fr);
        if(rad<14.&&len>zf-10.&&zf>1.){
            float burst=macro?gauss((fr-661.)/12.416):gauss((fr-828.)/11.996);
            float3x3 local=transpose(float3x3(bones[0][0].xyz,bones[0][1].xyz,bones[0][2].xyz));
            float start=max(.08,zf-8.46),end=max(start,min(len,zf+3.62));
            float3 origin=local*(eye-fan),view=local*d;
            float3 veil=0.;
            float trans=1.;
            float2 refractSlope=0.;
            float delta=(end-start)/26.;
            for(int k=0;k<26;k++){
                float3 q=origin+view*(start+delta*(float(k)+phase.y));
                if(q.z<-.61||q.z>5.93)continue;
                float h=q.y-.121*q.x;
                float rise=smoothstep(-4.11,2.41,h);
                float taper=gauss((q.z-.612-.74*rise)/(1.37+1.417*rise));
                float3 advect=q*float3(.739,1.03,.867)-t*float3(2.764,1.231,1.417);
                float whirl=skyNoise(advect*.723,tex);
                float strip=skyNoise(shear(advect)*1.964+whirl*1.431,tex);
                float billow=skyNoise(advect*4.729+strip*1.671,tex);
                float fine=skyNoise(advect*10.73+whirl,tex);
                float fold=whirl*.413+strip*.297+billow*.196+fine*.094;
                float film=smoothstep(.386,.723,fold);
                float wind=1.56*(strip-.5)+.789*(whirl-.5);
                float rim=gauss((length(q.xy)-3.141+wind*.47)/1.434);
                float jet=gauss((h-3.387+wind)/1.37)+.586*gauss((h+.872+wind)/.91);
                jet*=smoothstep(-3.771,1.91,q.x)*(1.-smoothstep(4.,11.,q.x));
                float rho=taper*film*((.47+1.17*burst)*jet+(.197+.31*burst)*rim+.131*gauss(length(q.xy)/3.206));
                float opacity=1.-exp(-rho*delta*(macro?.041:.122));
                if(macro){
                    // 以机体坐标采样热气柱。温度横向变化使视线偏折，离被摄物越远，偏折投到像面时越显著。
                    float edge=length(q.xy);
                    float chimney=gauss((edge-1.534)/1.69)*gauss((q.z-.283-.46*rise)/.794);
                    float crown=smoothstep(-2.614,1.801,h+.429*wind);
                    float hot=chimney*(.166+.883*crown)*(.493+.696*smoothstep(656.,677.,fr));
                    float3 plume=q*float3(6.431,4.273,5.671)-t*float3(3.792,6.291,1.691)+whirl*.831;
                    float3 side=local*g.right.xyz*.233;
                    float3 lift=local*g.up.xyz*.233;
                    float dx=skyNoise(plume+side,tex)-skyNoise(plume-side,tex);
                    float dy=skyNoise(plume+lift,tex)-skyNoise(plume-lift,tex);
                    float travel=max(.0,len-start-delta*(float(k)+phase.y));
                    refractSlope+=float2(-dx,dy)*(delta*hot*min(travel,2.74));
                    // 流过热壁的积水在分段挡片处汽化，蒸汽向上卷起，经过内壁时染成琥珀色。
                    float seam=edge-2.91-.269*wind-.097*rise;
                    float front=gauss((q.z-1.113-.63*rise-.417*wind)/.586);
                    float flow=skyNoise(shear(plume*.83)+.753*strip,tex);
                    float screen=smoothstep(.493,.731,.293*strip+.343*billow+.25*flow+.114*fine);
                    float region=gauss(seam/(.267+.46*rise))*front;
                    float source=.113+1.071*burst+.841*gauss((fr-681.)/5.71);
                    float cotton=region*source*screen*(.431+1.736*crown);
                    float cool=smoothstep(2.39,3.269,edge+wind*.143);
                    float3 silver=mix(float3(.991,.276,.049),float3(.211,.371,.571),cool);
                    float damp=1.-exp(-.947*cotton*delta);
                    veil+=trans*damp*silver*(.114+.476*billow+.217*flow);
                    trans*=1.-damp;
                }
                // 炉膛为暖色主光，两侧散热鳍和上沿接受舰载冷光与舷灯的照明。
                float coreFall=1./(.61+.177*dot(q,q));
                float skyFall=gauss((h-3.672)/2.931);
                float3 glow=float3(2.311,.168,.004)*coreFall*(macro?.517:.461+.517*smoothstep(821.,841.,fr));
                float3 sideLight=mix(float3(.219,.467,.611),float3(1.031,.886,.433),smoothstep(-1.36,2.413,q.x));
                glow+=sideLight*skyFall*(.221+.677*burst+.291*rise);
                glow+=float3( .059,.129,.24)*skyFall*(.897+.711*g.sun.w);
                veil+=trans*opacity*glow*(.61+.836*strip);
                trans*=1.-opacity;
            }
            if(macro){
                // 只折射穿过热柱的内壁与叶片。像素偏移量取决于焦距和视距，前景护唇遮挡住的区域保持清楚。
                float2 offset=clamp(.049*fabs(refractSlope)*sz/(2.*g.right.w*max(1.,len)),0.,.00143*sz.x)*sign(refractSlope);
                float2 pixel=clamp(float2(id)+offset,float2(0.),sz-1.001);
                uint2 uv0=uint2(pixel);
                float2 blend=fract(pixel);
                float3 ca=mix(img.read(uv0).rgb,img.read(uv0+uint2(1,0)).rgb,blend.x);
                float3 cb=mix(img.read(uv0+uint2(0,1)).rgb,img.read(uv0+uint2(1,1)).rgb,blend.x);
                float z2=viewZ(depth.read(uint2(pixel+.5)),g);
                float visible=1.-smoothstep(.451,1.141,abs(z-z2));
                c=mix(c,mix(ca,cb,blend.y),visible);
                // 从炉壁斜穿过来的红光落在旋转叶片的内侧。只在较深的开口看到这层热辉。
                float3 axis=normalize(local*bones[4][2].xyz);
                float plane=-dot(origin,axis)/min(-.046,dot(view,axis));
                float3 inner=origin+view*plane;
                float rInner=length(inner);
                float center=gauss((rInner-.473)/.374);
                float wall=gauss((rInner-1.714)/.824);
                float inside=smoothstep(-.369,.071,len-plane);
                float sector=smoothstep(-.986,1.171,inner.y+.236*inner.x);
                float feed=.597+.461*smoothstep(659.,674.,fr)+.361*gauss((fr-681.)/4.617);
                float eddy=skyNoise(inner*4.736+float3(.787,-1.81,1.131)*t,tex);
                float mask=.493+.837*eddy;
                veil+=float3(1.767,.067,.001)*feed*inside*mask*(.064*center+wall*(.017+.149*sector));
                veil+=float3(.216,.029,.009)*wall*(1.-sector)*inside*(.191+.176*eddy);
            }
            c*=trans;
            scatter=scatter*trans+veil;
            float visible=smoothstep(-1.126,-.019,len-zf);
            if(!macro){
                // 环状热雾局限在转子前的玻璃和叶片之间。按相交弦长控制暗边和折射高光。
                float3 axis=normalize((local*bones[4][2].xyz));
                float q=dot(view,axis);
                float through=max(.161,-q);
                float limit=-dot(origin,axis)/min(-.04,q);
                float3 pos=origin+view*limit;
                float r=length(pos);
                float deep=smoothstep(-.37,.18,len-limit);
                float edge=1.-smoothstep(2.261,2.866,r);
                float throat=.071+.436*gauss((r-1.131)/.937)+.141*gauss((r-2.393)/.87);
                float pulse=.56+.211*skyNoise(pos*3.316+float3(t*1.7,0,3.),tex)+.434*smoothstep(818.,837.,fr);
                float band=.139+.817*smoothstep(-.874,1.561,pos.y+.231*pos.x);
                float glow=edge*deep*throat*pulse/through;
                // 热雾聚在叶根，叶尖的黑缝和炉壁边缘要透出来。卸压的蒸汽从右上方被风带走。
                float engine=smoothstep(816.,835.,fr);
                float outflow=.079+.413*engine;
                // 发光腔的厚雾在叶根和导流壁间折返，只有穿过前唇的视线会看到，避免辐射溢到胸甲上。
                float central=gauss((r-.413)/.436);
                float chamber=gauss((r-1.696)/.813);
                float path=deep*edge*(.567+.513*pulse);
                float heat=skyNoise(pos*float3(6.17,6.131,3.711)+float3(.561,-1.421,.447)*t,tex);
                float facing=smoothstep(-.331,1.343,pos.y+.573*pos.x);
                float bed=chamber*facing*(.347+heat*.847);
                scatter+=float3(2.791,.156,.0004)*path*(.317*bed+.316*central);
                scatter+=float3(.476,.037,.0006)*gauss((r-2.317)/.849)*deep*(.296+.893*band)*edge;
                scatter*=1.-.427*gauss((r-1.181)/.169)*deep;
                // 热气沿转子下方聚集，穿过中心的散射层较薄。汽化形成的波纹由轴向视距衰减。
                float depthGate=smoothstep(-.231,.096,len-limit);
                float fall=gauss((r-1.916)/1.173)*depthGate;
                float thermal=skyNoise(pos*5.183+float3(.614,-.271,.696)*t,tex);
                scatter+=float3(.079,.011,.002)*fall*(.413+.517*thermal);
                float weight=saturate(.41*fall)*(.57+.29*thermal);
                c=mix(c,float3(c.r*.831+.233,c.g*.657+.031,c.b*.561),weight);
                float clear=smoothstep(1.31,2.737,r);
                scatter+=float3(2.191,.224,.001)*glow*(.069+.69*band)*outflow*(1.-.717*clear);
                scatter+=float3(.237,.016,.001)*edge*deep*engine*(.11+.297*band);
            }
            float spread=macro?0.:smoothstep(816.,839.,fr);
            float streak=gauss(phaseY/(.119+.096*spread))*gauss((phaseX-.491)/(.871+.461*spread))*(.163+1.36*smoothstep(-.64,.23,phaseX));
            float hot=gauss(rad/.58);
            float breath=.936+.211*noise(float2(t*2.722,phaseX*1.31));
            scatter+=float3(5.341,1.071,.049)*visible*open*(.417*hot+streak)*breath*(macro?.021:.004+.426*smoothstep(811.,832.,fr));
            scatter+=haze(eye,d,len,fan,1.691,float3(.311,.029,.002))*open*(macro?.196:.083);
        }
    }
    if(g.cue.x==11.){
        // 雨幕分成近场飞沫、探照灯照亮的云隙、远端回闪三层。所有密度都在三维空间采样。
        float fr=t*24.,flash=g.sun.w;
        float sink=smoothstep(721.,751.,fr),pressure=sink*(1.-smoothstep(814.,842.,fr));
        float lead=1.-smoothstep(711.,744.,fr);
        float blowout=gauss((fr-769.333)/2.067)+.123*gauss((fr-771.817)/1.473);
        blowout*=1.-.413*gauss((fr-769.036)/.577)-.193*gauss((fr-770.986)/.533);
        blowout+=.269*gauss((fr-767.41)/.799)+.119*gauss((fr-772.113)/.657);
        float cloudburst=gauss((fr-779.911)/4.1)+.591*gauss((fr-810.)/2.667);
        float pulse=smoothstep(744.,752.,fr)*(1.-smoothstep(765.,824.,fr));
        float3 pivot=g.anchor.xyz;
        float3 rightKey=pivot+mix(float3(-5.42,-3.22,28.173),float3(-2.079,-.182,24.648),sink);
        float3 fan=g.core.xyz;
        float3 fwd=normalize(g.mask.xyz+g.search.xyz*1.134-eye);
        float3 lampDir=normalize(rightKey-eye);
        float nearLimit=min(len,43.);
        float3 spray=0.;
        float opacity=1.;
        float3 whiteout=0.;
        float dt=t-g.weather.z;
        float age=clamp(dt,0.,2.87);
        float3 blow=pivot+float3(-8.611,-1.731,22.949)+float3(3.246,1.216,1.39)*age;
        blow.y-=.997*age*age;
        float flare=pow(saturate(dot(lampDir,d)),7.);
        float3 faceGlow=float3(.374,.317,.173);
        float halo=pow(saturate(dot(fwd,d)),131.);
        float3 nearColor=float3(.039,.057,.076)*(.223+.407*pressure+.096*flash);
        float3 light=nearColor+float3(.007,.049,.071)*flare*(1.23*lead+.053+.251*flash);
        float glancing=smoothstep(26.,91.,len);
        for(int j=0;j<18;j++){
            float r=(float(j)+phase.y)*nearLimit/18.;
            float3 waterPoint=eye+r*d;
            float3 movement=waterPoint*float3(.166,.291,.197)-float3(t*1.07,-t*.619,t*.214);
            float field=skyNoise(movement,tex);
            float wave=skyNoise(shear(movement)*2.786+field*.471,tex);
            float tear=skyNoise(movement*7.917+wave*.691,tex);
            float mixin=smoothstep(.238,.789,.55*field+.298*wave+.152*tear);
            float marine=gauss((r-11.174)/9.31);
            float haloDist=gauss((r-31.516)/11.39);
            float cloud=gauss(length((waterPoint-blow)*float3(1.,1.06,.917))/(1.876+age*3.487));
            float shell=gauss((length(waterPoint-blow)-1.31-age*6.08)/(1.087+age*1.074));
            float splash=pulse*(.047*cloud+.0089*shell)*smoothstep(.387,.661,.33*field+.487*wave+.183*tear);
            float sprayLoad=.0113*marine*(.162+.986*mixin)+splash;
            float haze=.00781*haloDist*(.183+1.066*mixin);
            // 电光穿过近臂前的风剪层，水雾随风压裂开。积分到本条视线的金属表面即止。
            float3 closePoint=(float4(waterPoint-bones[8][3].xyz,0.)*bones[8]).xyz;
            float thinWind=gauss((closePoint.x+4.991)/1.771)*gauss((closePoint.y+4.137)/5.36)*gauss((closePoint.z+.47)/2.138);
            float sprayWall=smoothstep(.277,.759,.191*field+.421*wave+.388*tear);
            float sweepWind=thinWind*(.231+.761*mixin+.341*sprayWall)*(.073+.516*pressure+.263*flash);
            float leak=gauss((waterPoint.x+20.911)/2.344)*gauss((waterPoint.y-19.516)/1.287)*gauss((waterPoint.z-80.14)/2.117);
            float freeMist=leak*(.279+.946*sprayWall)*smoothstep(733.,743.,fr)*(1.-smoothstep(814.,827.,fr));
            float absorb=sprayLoad+haze+.047*sweepWind+.061*freeMist;
            float beta=1.-exp(-absorb*nearLimit/18.);
            float3 scattering=light+faceGlow*halo*haloDist*.211;
            scattering+=sweepWind*(.29+1.761*sprayWall)*float3(.268,.571,.921)*(.127+.411*flash+.871*cloudburst)*(1.-.673*gauss((fr-810.133)/2.571));
            scattering+=float3(.537,.691,.416)*freeMist*(.641+.793*wave);
            scattering+=pressure*float3(.037,.044,.049)*pow(saturate(dot(lampDir,d)),12.);
            scattering+=float3(.023,.057,.094)*splash*(1.53+flash*2.71);
            float k=gauss((r-15.)/7.91)*smoothstep(.27,.89,.47*field+.319*wave+.211*tear);
            float glow=pow(saturate(dot(normalize(pivot+float3(-16,17,11)-eye),d)),5.);
            float rain=marine*(.173+.553*mixin+.137*wave);
            float3 reflection=float3(.143,.649,1.317)*(.127+glow)*(.141+1.91*k);
            whiteout+=opacity*(k+rain)*nearLimit*.00567*reflection;
            spray+=beta*opacity*scattering;
            opacity*=1.-beta;
        }
        c=c*opacity+spray;
        scatter+=whiteout*((.847-.271*smoothstep(769.,771.62,fr))*blowout+.054*cloudburst);
        float cutoff=1.-smoothstep(812.11,813.494,fr);
        float second=gauss((fr-810.17)/3.03)*cutoff*(1.-.241*gauss((fr-809.017)/.56))+.137*gauss((fr-806.193)/.716);
        float3 pool=pivot+float3(.149,-1.41,22.517);
        // 远臂后的探照灯穿过浪雾。只有透过双腕空隙直视水珠时才形成青色热斑。
        float reveal=smoothstep(746.,765.,fr)*(1.-smoothstep(783.,791.,fr));
        float3 highPool=pivot+float3(.663,-.571,21.347);
        float3 shone=float3(.086,.749,2.136);
        float volumetric=gauss((fr-773.631)/6.49)+.29*reveal;
        scatter+=haze(eye,d,len,highPool,3.316,shone*volumetric)*(.817+1.19*irregular);
        scatter+=haze(eye,d,len,highPool,1.84,float3(.819,.911,.676))*volumetric;
        float veil=gauss((fr-774.91)/6.416)+.371*reveal;
        scatter+=haze(eye,d,len,pivot+float3(-3.491,-1.246,22.171),8.139,float3(.016,.081,.136))*veil;
        float3 cleft=pivot+float3(-1.2,-.53,21.32);
        scatter+=haze(eye,d,len,cleft,1.921,float3(2.741,3.171,2.209))*second;
        scatter+=haze(eye,d,len,highPool,2.913,float3(.49,.62,.41))*second;
        scatter+=haze(eye,d,len,pivot+float3(-2.239,2.104,11.171),3.217,float3(.137,.168,.179))*pressure;
        float signal=.367*gauss((fr-776.31)/4.91);
        float3 reverse=normalize(float3(.696,.286,-.593));
        float3 forwardFill=eye+max(6.,min(len,16.543))*d;
        float3 wisps=forwardFill*float3(.871,.737,.297)-float3(2.78,-2.111,.737)*t;
        float billow=skyNoise(wisps*.617,tex);
        float strikes=skyNoise(shear(wisps)*2.431+billow*1.13,tex);
        float fogBank=smoothstep(.29,.726,.617*billow+.383*strikes);
        scatter+=float3(.014,.171,.477)*(.081+.667*fogBank)*signal*pow(saturate(dot(d,reverse)),12.);
        // 舷侧泛光灯的白芯藏在小臂后面。开始放手再从臂下短暂漏出。
        float3 lantern=pivot+float3(-18.61,-10.939,-12.43);
        scatter+=haze(eye,d,len,lantern,6.219,float3(1.613,1.946,1.03))*(.016+.316*pressure);
        scatter+=haze(eye,d,len,lantern,2.416,float3(3.113,2.914,2.25))*.31*pressure;
        float3 capLens=mulPoint(bones[16],float3(2.976,.69,.331));
        scatter+=haze(eye,d,len,capLens,.441,float3(1.174,1.123,.614))*pressure*.139;
        scatter+=haze(eye,d,len,capLens,1.224,float3(.033,.034,.013)*pressure);
        // 舷灯从肘下照过来，增加近侧小臂和后方海面的分离。
        float3 rearDock=float3(-12.41,8.431,-39.174);
        float farLamp=smoothstep(53.,94.,len);
        scatter+=haze(eye,d,len,rearDock,23.161,float3(.89,1.164,.817))*(.026+.108*pressure);
        scatter+=float3(.006,.011,.013)*farLamp*(.733+.61*weather)*gauss((p.y-23.72)/23.43)*smoothstep(72.,152.,len);
        scatter+=haze(eye,d,len,float3(8.76,35.69,-65.81),21.611,float3(.216,.247,.207))*smoothstep(818.,844.,fr);
        float3 lower=pivot+float3(-21.646,-8.171,-6.917);
        // 第一次闪电在摄影机左侧，远处雷光被机体挡住大半，亮处只透过肩甲溅起的水带。
        float3 rimLight=normalize(pivot+float3(-16,11,17)-eye);
        float overhang=pow(saturate(dot(rimLight,d)),12.);
        float hazeFlash=gauss((fr-768.11)/2.316)+.33*gauss((fr-772.647)/2.336);
        float3 glowRay=normalize(pivot+float3(-23.11,6.91,14.37)-eye);
        float cloudArc=pow(saturate(dot(glowRay,d)),13.);
        float dropGlow=gauss((fr-768.711)/2.911);
        float3 cloudOrigin=eye+min(len,9.137)*d;
        float3 layer=cloudOrigin*float3(1.167,.964,.773)-float3(6.317,-3.37,2.11)*t;
        float breaker=skyNoise(layer,tex);
        float sheet=skyNoise(shear(layer*2.973)+1.137*breaker,tex);
        float rainStrands=skyNoise(layer*9.21+sheet,tex);
        float torn=smoothstep(.361,.713,.413*breaker+.437*sheet+.15*rainStrands);
        scatter+=float3(.179,.498,.943)*(torn*.971+.036)*cloudArc*hazeFlash;
        // 覆在肩顶与潮湿镜组之间的冷雨只在第一道主闪时亮起。遮光侧保留落雨的空隙。
        float3 rimAxis=normalize(mulPoint(bones[16],float3(-4.7,3.3,1.4))+float3(-.917,7.11,1.43)-eye);
        float seeRim=pow(saturate(dot(d,rimAxis)),31.7)*smoothstep(2.,19.,len);
        float blast=gauss((fr-769.3)/1.871);
        scatter+=float3(1.316,2.117,2.277)*seeRim*blast*(.176+1.017*rainStrands+1.146*torn);
        scatter+=float3(.176,.731,1.216)*pow(overhang,1.711)*torn*dropGlow;
        // 第二道侧光沿蓝漆近臂漫反射，暗部只接受水面反射的冷色。
        float3 foreLight=normalize(pivot+float3(-17.61,-6.716,19.611)-eye);
        float wetting=pow(saturate(dot(foreLight,d)),7.61)*smoothstep(7.,16.,len);
        scatter+=float3(.019,.091,.143)*wetting*second*(.211+.681*torn);
        scatter+=haze(eye,d,len,lower,6.14,float3(.673,.91,.763))*(.032+.267*pressure);
        scatter+=haze(eye,d,len,pool,3.91,float3(.211,.813,1.911))*(.767*cloudburst+.21*blowout);
        scatter+=float3(.115,.39,.684)*overhang*(.343+1.641*irregular)*blowout;
        // 第二次电光从远腕上方穿过喷溅。蓝色散射束只覆盖到两只手之间的雨幕。
        float3 wristLight=pivot+float3(5.71,.917,17.41);
        scatter+=haze(eye,d,len,wristLight,3.719,float3(1.817,2.461,2.137))*second*(.29+.976*irregular);
        scatter+=haze(eye,d,len,wristLight,9.616,float3(.039,.194,.247))*second;
        scatter+=float3(.0026,.019,.034)*second*(.761+.311*weather)*smoothstep(4.,17.,len)*(1.-smoothstep(32.,66.,len));
        // 第一次回闪在上方云内。跨过拳峰后进入被防波堤遮住的海雾，底部仍然深蓝。
        float3 bankRay=eye+40.*d-pivot;
        float horizon=smoothstep(-4.981,7.691,bankRay.y);
        float veilWidth=.531*billow+.344*strikes+.125*rainStrands;
        float veilFog=smoothstep(.361,.679,veilWidth);
        float weatherBeam=gauss((fr-767.811)/1.374)+.897*gauss((fr-770.316)/1.761)+.293*gauss((fr-772.321)/.961);
        float afterGlow=gauss((fr-809.841)/2.436)*cutoff*(1.-.287*gauss((fr-808.937)/.611))+.183*gauss((fr-806.11)/.73);
        float lightWindow=.091+.917*horizon;
        scatter+=float3(2.117,2.367,1.379)*smoothstep(45.,93.,len)*(blowout+.019*cloudburst)*lightWindow;
        float baseMist=gauss((bankRay.y-10.691)/12.61);
        float wildLight=.46+.613*veilFog+.364*torn;
        scatter+=float3(.079,.186,.351)*baseMist*weatherBeam*wildLight*glancing*horizon;
        scatter+=float3(.044,.133,.244)*baseMist*afterGlow*glancing*wildLight;
        // 海面反射把下方薄雾染成蓝青色，暴风卷起的水帘打在近侧肩罩和臂甲上。
        float3 sheetPt=eye+min(len,13.14)*d;
        float3 dirField=float3(.614,-.914,.214);
        float3 drive=sheetPt*float3(.91,1.14,.77)-t*dirField*4.37;
        float wav=skyNoise(drive,tex);
        float cell=skyNoise(shear(drive*3.471)+wav*.911,tex);
        float striae=skyNoise(drive*8.74+cell*.911,tex);
        float smoke=smoothstep(.371,.711,.417*wav+.381*cell+.202*striae);
        float plume=gauss((bankRay.x+15.41)/11.691)*gauss((bankRay.y-7.137)/8.76);
        float jet=(.339*pow(1.-smoke,2.)+1.611*smoke)*plume;
        scatter+=float3(.061,.217,.579)*(weatherBeam+.43*blowout)*jet;
        // 肩外侧的迎风面被浪花扫过。两次闪电分别照亮涌起、回落的水带。
        float3 waveDir=normalize(float3(.039,.289,-.974));
        float sideWall=pow(saturate(dot(d,waveDir)),13.931)*smoothstep(6.,14.,len);
        float wind=pow(max(.011,smoke),1.611)*(.161+.493*torn+.871*veilFog);
        scatter+=float3(.124,.437,.893)*sideWall*(.097+.761*wind)*blast;
        scatter+=float3(.027,.111,.143)*sideWall*(.314+.913*wind)*second;
        float3 lowerGap=normalize(float3(.649,-.116,-.741));
        float spillDrift=pow(saturate(dot(d,lowerGap)),64.)*smoothstep(13.,23.,len);
        scatter+=float3(.097,.171,.236)*spillDrift*(.441+.881*smoke)*second;
        // 从远天进入的短光只照透悬浮微滴，清楚保留近端的拳背。
        float glintWave=(1.-smoothstep(765.,766.,fr)+smoothstep(783.623,784.537,fr))*(1.-smoothstep(803.,805.,fr));
        float ripple=glintWave*flash*(.373+.673*smoke+.27*veilFog)*(.241+.713*horizon);
        scatter+=float3(.036,.171,.281)*ripple*smoothstep(6.41,41.16,len);
        scatter+=float3(.017,.061,.104)*ripple*glancing;
        float crown=smoothstep(4.31,11.716,bankRay.y)*smoothstep(-21.,-2.433,bankRay.x);
        float ward=gauss((bankRay.y-2.431)/17.611);
        float shaftTint=(.773+.231*weather+.297*torn)*afterGlow;
        scatter+=float3(.109,.069,.029)*crown*ward*shaftTint;
        float3 sideRay=g.anchor.xyz+float3(-9.83,-.296,20.18)-eye;
        float palmMist=gauss(length(sideRay-d*dot(sideRay,d))/4.421);
        float quick=gauss((fr-754.86)/2.616)+.137*gauss((fr-789.61)/2.217);
        scatter+=float3(.021,.041,.063)*palmMist*smoke*(.371+1.416*afterGlow+.331*quick)*pressure;
        // 两个机械腕之间的水滴在冲击后受风下坠。侧光随液幕破开而变窄，亮度受前景深度限制。
        float3 joint=mulPoint(bones[11],float3(.063,-.371,2.116))-eye;
        float slit=gauss(length(joint-dot(joint,d)*d)/4.914)*smoothstep(6.,21.,len);
        float fine=pow(saturate(.481*torn+.367*smoke+.386*strikes),2.);
        scatter+=float3(.026,.061,.091)*slit*fine*pressure*(.414+.371*second+.471*quick);
        // 亮带照到离摄影机更近的一侧钢板，保留湿铆接边上的小亮点。
        float turn=smoothstep(4.,17.,len)*(1.-smoothstep(25.,43.,len));
        scatter+=float3(.046,.079,.096)*turn*(.276+.827*smoke)*shaftTint*pressure;
        float3 shoulderMist=normalize(g.anchor.xyz+float3(-11.54,2.24,9.17)-eye);
        float nearSide=pow(saturate(dot(shoulderMist,d)),7.311);
        scatter+=float3(.073,.11,.124)*nearSide*(.113+1.103*smoke)*shaftTint;
        // 开场的搜救灯打到反应炉外圈，薄雾从侧面切过。闪电落地的短促间隔里，远处的蓝光沿云底返回。
        float3 maskTop=g.mask.xyz+axis*1.791;
        float visorPeak=.229+.389*lead+.461*pressure;
        scatter+=haze(eye,d,len,maskTop,3.591,float3(.597,.527,.331))*visorPeak;
        // 正前方的积雨云挡住顶光，低垂的云隙沿远臂向下裂开。
        float3 gapLight=normalize(pivot+float3(11.437,7.341,21.331)-eye);
        float bank=pow(saturate(dot(gapLight,d)),8.73)*smoothstep(28.,67.,len);
        float storm=gauss((fr-751.917)/8.127)+.927*gauss((fr-781.931)/6.13)+.937*second+.171*lead;
        scatter+=float3(.029,.136,.169)*bank*(.067+.417*smoke+.171*torn)*storm;
        float3 plasma=fan+float3(-.246,.291,.623);
        float spill=.091*lead+.037*pressure+.437*smoothstep(818.,836.,fr);
        scatter+=haze(eye,d,len,plasma,1.516,float3(.941,.076,.001))*spill;
        // 松拳反应炉重新出现在两腕间，露出的一段热瓣在喷雾底部留下一小圈赭色散射。
        float part=gauss((fr-823.74)/6.714);
        // 右胸侧工作灯随装甲运动，在海雾中散开。遮挡由机体深度控制。
        float3 capLight=mulPoint(bones[0],float3(-8.904,3.431,6.336));
        scatter+=haze(eye,d,len,capLight,1.676,float3(.239,.229,.147))*(.011+.056*smoke+.516*pressure);
        scatter+=haze(eye,d,len,capLight,.567,float3(2.54,2.54,1.117))*(.011+.419*pressure);
        float3 rib=mulPoint(bones[0],float3(-7.03,3.417,7.142));
        scatter+=haze(eye,d,len,rib,1.176,float3(.377,.341,.174))*(.017+.179*pressure)*(.441+.813*smoke);
        float3 coal=mulPoint(bones[0],float3(-.314,-1.87,9.617));
        float3 liquid=mulPoint(bones[0],float3(.374,-1.317,8.817));
        scatter+=haze(eye,d,len,coal,2.774,float3(1.51,.163,.001))*part*(.331+.717*smoke);
        scatter+=haze(eye,d,len,liquid,1.941,float3(1.363,.21,.003))*part;
        float3 afterJet=pivot+float3(2.11,2.197,11.197);
        float vapour=smoothstep(818.,828.,fr)*(1.-smoothstep(837.,846.,fr));
        scatter+=haze(eye,d,len,afterJet,3.496,float3(.891,.671,.263))*vapour*(.017+.379*smoke);
        float silverArc=gauss((fr-726.67)/4.636)+.417*gauss((fr-735.741)/3.979);
        float3 armCloud=float3(.039,.109,.176)*silverArc;
        scatter+=armCloud*glancing*(.086+.76*veilFog)*horizon;
        float3 upperEdge=normalize(g.anchor.xyz+float3(-9.31,6.74,.373)-eye);
        float3 backLight=float3(.061,.184,.357)*(.377+silverArc+.33*lead)*pow(saturate(dot(d,upperEdge)),9.371);
        scatter+=backLight*glancing*horizon*(.217+.413*veilFog);
        float3 tip=mulPoint(bones[32],float3(0.,0.,.677));
        scatter+=haze(eye,d,len,tip,2.131,float3(.137,.217,.144))*(.103+1.914*afterGlow)*pressure*(.217+smoke);

        // 拳头挡住远侧泛光灯时，溅起的两组水珠仍越过手背。
        float3 behindGrip=pivot+float3(-4.291,2.631,17.149);
        float braking=smoothstep(747.,757.,fr)*(1.-smoothstep(776.,796.,fr));
        float sidePow=(.481+.717*smoke+.611*wind)*braking;
        scatter+=haze(eye,d,len,behindGrip,1.364,float3(.537,.771,.696))*sidePow;
        scatter+=haze(eye,d,len,behindGrip,2.797,float3(.064,.114,.071))*sidePow;
        float3 backsweep=normalize(pivot+float3(-17.591,-2.931,20.147)-eye);
        float whorl=pow(saturate(dot(backsweep,d)),6.734)*smoothstep(6.,17.,len);
        float seaWind=smoothstep(.363,.711,.373*smoke+.627*veilFog);
        float slip=.086+1.17*smoothstep(750.,768.,fr)*(1.-smoothstep(794.,821.,fr))+.57*blast;
        scatter+=float3(.016,.031,.056)*whorl*seaWind*slip*(.13+.486*pressure+.191*second);
        float3 skyMist=float3(.089,.129,.149)*(.451+.736*weather+.511*flash);
        float3 rim=float3(.014,.036,.079)*(.637+.51*irregular)*flare;
        c=mix(c,skyMist+rim,glancing*.219);
        c+=glancing*faceGlow*(.191+.227*weather)*halo;
        scatter+=haze(eye,d,len,head,3.471,float3(.134,.111,.064))*(.664+irregular*1.113);
        float3 waterLamp=head+axis*2.474;
        scatter+=haze(eye,d,len,waterLamp,5.167,float3(.161,.126,.073))*(.334+irregular*.413)*smoothstep(-.41,.67,dot(-d,axis));
        scatter+=haze(eye,d,len,head,.704,float3(3.677,3.21,1.717));
        float present=1.-smoothstep(737.,744.,fr)+smoothstep(815.,832.,fr);
        scatter+=haze(eye,d,len,fan,2.97,float3(.005,.00017,.00003));
        float3 turbine=mulPoint(bones[0],float3(-.514,1.363,8.403));
        scatter+=haze(eye,d,len,turbine,2.29,float3(.154,.0171,.00046))*present;
        // 金属内壁烘热的蒸汽被吹过炉膛，外层保持遮挡，红光主要聚在上半片与转轴。
        float3 crucible=mulPoint(bones[0],float3(-.314,.849,8.137));
        float3 underCore=mulPoint(bones[0],float3(.019,-.744,8.461));
        float gas=(.537+1.073*smoke+.171*irregular)*present;
        scatter+=haze(eye,d,len,crucible,1.437,float3(.196,.016,.0004))*gas;
        scatter+=haze(eye,d,len,underCore,1.161,float3(.411,.027,.0003))*gas;
        // 导流口内侧夹在前环与叶尖之间的细水汽，橙光沿叶背衰减，炉檐外侧保持冷色。
        float3 flue=mulPoint(bones[0],float3(.271,.576,8.853));
        float3 origin=mulPoint(bones[0],float3(-.141,-.747,8.471));
        float firstFire=1.-smoothstep(732.137,742.413,fr);
        scatter+=haze(eye,d,len,flue,2.041,float3(1.174,.049,.001))*gas*(.061+.284*firstFire);
        scatter+=haze(eye,d,len,origin,.947,float3(2.147,.073,.002))*gas*(.091+.354*firstFire);
        // 近肩翼尖的工作灯掠过甲面。外圈透过湿雾，硬边由胸架、肩盖与手掌的深度截断。
        float3 wingLamp=mulPoint(bones[0],float3(-15.37,9.981,-5.356));
        float blink=(.83+.617*smoke)*(1.-.431*pressure);
        float3 warmRim=float3(1.051,1.133,.773);
        scatter+=haze(eye,d,len,wingLamp,.267,warmRim)*blink*.714;
        scatter+=haze(eye,d,len,wingLamp,.981,warmRim)*blink*.173;
        float3 wingAxis=normalize(mulAxis(bones[0],float3(-.341,.647,.736)));
        scatter+=beam(world,tex,phase,eye,d,len,wingLamp,wingAxis,warmRim*.334,.094,22.,.217);
        // 热气从炉口向上冲出。压缩蒸汽随横风撕开，在背光中显出覆着水的远肩。
        float loosen=smoothstep(813.,828.,fr);
        float leaveWind=gauss((fr-833.571)/9.071);
        float3 remoteShell=mulPoint(bones[0],float3(5.338,4.633,6.94));
        float3 bayKey=mulPoint(bones[0],float3(2.491,4.196,7.11));
        scatter+=haze(eye,d,len,remoteShell,1.913,float3(.517,.423,.253))*(.247+2.117*smoke)*leaveWind;
        scatter+=haze(eye,d,len,bayKey,1.971,float3(.061,.217,.331))*(.141+.917*smoke)*loosen;
        float3 nearSlot=mulPoint(bones[0],float3(-8.297,3.59,5.11));
        scatter+=haze(eye,d,len,nearSlot,.719,warmRim)*.073*(.314+.76*smoke)*loosen;
        // 第一束舰载搜索灯仅掠过右下角，随合掌收回。探照灯反射限制在空气柱内。
        float3 bow=normalize(float3(-.837,-.418,-.591));
        float3 blue=float3(.213,1.431,2.261);
        scatter+=beam(world,tex,phase,eye,d,len,rightKey,bow,blue,.016,28.,.063)*lead;
        scatter+=haze(eye,d,len,rightKey,6.697,blue*.079)*(.751*lead+.012+.043*flash);
        // 上臂打开后，下沿三眼检修灯本身和灯口前方的湿雾共用同一个局部锚点。
        float unlatched=smoothstep(812.,823.,fr);
        float3 glassLight=mulPoint(bones[0],float3(5.804,-3.056,6.684));
        float3 lampTangent=normalize(mulAxis(bones[0],float3(.27,-.13,.918)));
        float3 lampBody=float3(1.043,.834,.394)*(.471+.781*smoke);
        float scintillation=gauss((fr-823.37)/2.113)+.627*gauss((fr-834.73)/4.71);
        float coneLight=(.311+.873*unlatched+.47*scintillation);
        scatter+=haze(eye,d,len,glassLight,.617,lampBody*1.861)*coneLight;
        scatter+=haze(eye,d,len,glassLight+lampTangent*.317,1.316,lampBody*.346)*coneLight;
        scatter+=haze(eye,d,len,glassLight,.314,float3(3.741,3.916,1.646))*(unlatched+.217*scintillation);
        // 飞溅的水花扫过另一侧的窄舷灯，镜头沿左臂滑开时露出湿甲面。
        float3 workLamp=mulPoint(bones[0],float3(4.168,4.228,7.322));
        float openness=unlatched*gauss((fr-841.1)/11.271);
        float diffuseWater=openness*(.213+.931*smoke+.376*torn);
        scatter+=haze(eye,d,len,workLamp+lampTangent*.39,2.176,float3(.976,.84,.381))*diffuseWater;
        scatter+=haze(eye,d,len,workLamp,.416,float3(2.796,2.691,1.131))*openness;
        scatter+=haze(eye,d,len,workLamp+lampTangent*.173,.876,float3(1.971,1.94,1.617))*diffuseWater;
        float3 emitter=mulPoint(bones[0],float3(3.816,-4.317,9.711));
        scatter+=haze(eye,d,len,emitter,1.546,float3(2.637,1.929,.416))*(.007+.431*pressure*smoothstep(758.,772.,fr)*(1.-.931*unlatched));
        float3 arcLamp=pivot+float3(-7.193,-5.081,19.669);
        float yellow=pressure*smoothstep(767.93,775.137,fr)*(.331+.417*smoke)*(1.-.986*smoothstep(814.,822.,fr));
        // 会合点下方的暖色工作灯透过厚水帘，风把光雾向肘下拉出不规则的斑块。
        float3 shaft=arcLamp-eye;
        float radius=length(shaft-d*dot(shaft,d));
        float mistFalloff=(1.-smoothstep(1.371,4.171,dot(shaft,d)-len))*gauss(radius/1.337);
        scatter+=float3(.194,.117,.031)*mistFalloff*yellow*(.137+1.33*smoke);
        scatter+=float3(.093,.036,.001)*mistFalloff*yellow*gauss((radius-1.061)/1.471)*(.317+smoke);
        float3 seam=mulPoint(bones[0],float3(.517,1.453,9.83));
        scatter+=haze(eye,d,len,seam,2.716,float3(.241,.781,1.117))*pressure*(.637+1.117*smoke);
        scatter+=haze(eye,d,len,arcLamp,.479,float3(2.873,2.091,.559))*yellow;
        scatter+=haze(eye,d,len,arcLamp,.173,float3(9.116,7.443,1.523))*yellow;
        scatter+=haze(eye,d,len,emitter,.279,float3(8.173,6.14,2.161))*pressure*smoothstep(761.,774.,fr)*(1.-smoothstep(810.,820.,fr));
        // 靠海面一侧的两段工作灯藏在起重桥后。近臂遮住灯芯时，镜头只能接到贴近水面的一层散射。
        float3 launchYard=float3(-10.719,7.181,-24.417);
        float3 channelYard=float3(-4.714,15.414,-21.14);
        float3 quayLamp=float3(-20.997,19.109,80.147);
        float openingPier=smoothstep(732.,744.,fr)*(1.-smoothstep(818.,835.,fr));
        float workPier=.073+.661*pressure+.376*unlatched;
        scatter+=haze(eye,d,len,launchYard,10.147,float3(.317,.431,.217))*(.377+smoke)*workPier;
        scatter+=haze(eye,d,len,launchYard,3.426,float3(3.134,4.313,2.137))*workPier;
        scatter+=haze(eye,d,len,quayLamp,1.271,float3(.337,.471,.247))*openingPier*(.397+1.193*smoke);
        scatter+=haze(eye,d,len,channelYard,8.167,float3(.137,.231,.177))*unlatched;
        scatter+=haze(eye,d,len,channelYard,1.781,float3(.473,.661,.517))*unlatched;
        float3 rear=float3(-16.817,6.146,-24.29);
        scatter+=haze(eye,d,len,rear,4.476,float3(2.716,3.671,2.981))*(.191+.531*pressure);
        scatter+=haze(eye,d,len,rear,1.267,float3(4.317,5.381,3.913))*(.316+.617*pressure);
        // 肘盖与腕底的雨水被左侧的工作灯照亮，松手时会有一段反光掠过肋板。
        float falling=smoothstep(816.,834.,fr);
        // 温热水汽从肘根上方脱离，背灯沿水雾边缘短暂映到上臂，空气间隙重新打开后快速减弱。
        float offHold=gauss((fr-829.17)/6.117)*unlatched;
        float3 relief=mulPoint(bones[9],float3(.117,-10.77,-2.971));
        float3 cover=mulPoint(bones[9],float3(-1.241,-6.173,-3.77));
        float3 mistCoord=sheetPt*float3(1.46,1.77,.931)+float3(1.47,-1.937,1.137)*t;
        float dewing=skyNoise(mistCoord,tex);
        float wispPalm=skyNoise(shear(mistCoord*2.716)+dewing*1.143,tex);
        float peelSteam=smoothstep(.337,.667,.67*dewing+.33*wispPalm);
        scatter+=haze(eye,d,len,relief+float3(-.971,.817,.731),1.961,float3(1.361,1.141,.637))*offHold*(.021+.271*peelSteam);
        // 两手之间的薄雾留在指根前，胸灯稍慢于压力缝露出。雾带朝外扩散，贴近水线的部分迅速衰减。
        float3 pinch=mulPoint(bones[11],float3(-.177,-2.371,2.711));
        float3 spreadMist=mulPoint(bones[10],float3(1.147,-2.517,3.471));
        float cuffOpening=offHold*smoothstep(824.41,828.61,fr);
        float3 neck=pinch+float3(-1.739,-.147,1.337);
        float3 softEdge=float3(1.317,1.093, .611)*cuffOpening;
        float3 rayMist=eye+d*clamp(dot(neck-eye,d),.131,len);
        float3 cloudEdge=(rayMist-neck)*float3(1.177,3.317,1.217)+float3(.717,-.417,.117)*t;
        float wispy=skyNoise(shear(cloudEdge)+.411*dewing,tex);
        float vaporLine=smoothstep(.317,.691,wispy+.126*(wispPalm-.4));
        float thru=(.133+.711*peelSteam+.337*smoke)*(.073+1.641*vaporLine);
        scatter+=haze(eye,d,len,neck,1.47,softEdge)*thru;
        scatter+=haze(eye,d,len,neck+float3(.414,.177,.917),.731,softEdge)*(.163+1.577*peelSteam)*(.037+1.631*vaporLine);
        scatter+=haze(eye,d,len,spreadMist+float3(-.314,-.113,.369),.647,softEdge)*thru*.317;
        scatter+=haze(eye,d,len,cover,2.717,float3(.119,.201,.319))*offHold*(.031+.161*peelSteam);
        float3 breast=mulPoint(bones[0],float3(3.171,4.261,7.913));
        float3 inlet=mulPoint(bones[0],float3(-.911,4.247,8.317));
        float3 armShade=mulPoint(bones[9],float3(1.311,-10.874,1.337));
        float broad=.861+1.317*irregular;
        scatter+=haze(eye,d,len,breast,2.167,float3(.391,.431,.369))*(.127+.437*falling)*broad;
        scatter+=haze(eye,d,len,inlet,2.717,float3(.237,.369,.426))*(.097+.437*falling)*broad;
        scatter+=haze(eye,d,len,armShade+float3(-.981,1.416,2.613),6.31,float3(.031,.181,.277))*(.073+.57*lead+.11*pressure+.316*flash);
        // 远肩后侧透光，近臂靠向胸口时太阳穴和胸灯之间留出一条浅蓝反射。
        float gate=smoothstep(735.,745.,fr)*(1.-smoothstep(807.,819.,fr));
        float flareEdge=gauss((fr-751.36)/8.019)+.467*gauss((fr-765.716)/8.661);
        float trim=smoothstep(712.,723.,fr)*(1.-smoothstep(737.,744.,fr));
        // 海风将炽热蒸汽带到进气道背面，在炉圈前方露出清澈空气。
        float3 centre=mulPoint(bones[0],float3(.647,-.336,8.267));
        float3 toSource=centre-eye;
        float rr=length(toSource-dot(d,toSource)*d);
        float screen=gauss(rr/4.66)*smoothstep(-2.641,.677,len-dot(d,toSource));
        scatter*=1.-.691*screen*trim;
        // 腕轴转出遮挡后，海面反照透过两侧板之间的缝隙，检修灯在雾中短暂露出。
        float overDeck=1.-smoothstep(728.641,740.93,fr);
        float3 axle=mulPoint(bones[8],float3(.014,-11.416,-2.341));
        float3 spool=mulPoint(bones[8],float3(1.213,-8.661,-3.716));
        float3 lampFog=haze(eye,d,len,axle,.714,float3(.247,.317,.211));
        scatter+=lampFog*(.391+.714*weather)*overDeck;
        scatter+=haze(eye,d,len,spool,1.376,float3(.039,.071,.077))*overDeck;
        float deck=smoothstep(51.,119.,len)*overDeck;
        float behindArm=gauss((dot(d,g.up.xyz)/g.up.w+.619)/.694)*gauss((dot(d,g.right.xyz)/g.right.w+.554)/.394);
        scatter+=deck*behindArm*float3(.067,.087,.077)*(.471+.679*weather);
        float3 seat=mulPoint(bones[0],float3(-.11,2.171,10.711));
        float3 gap=mulPoint(bones[0],float3(-.511,3.016,12.021));
        float3 glimmer=float3(.238,.591,.737)*(.513+1.934*smoke+.767*strikes)*(.671+.941*flareEdge);
        scatter+=haze(eye,d,len,seat,2.416,glimmer)*gate;
        scatter+=haze(eye,d,len,gap,1.367,float3(.827,.947,.661))*(.541+1.291*smoke)*gate*(.791+1.117*flareEdge);
        float3 stormLine=normalize(float3(.067,.412,-.891));
        float shine=pow(saturate(dot(stormLine,d)),11.471)*smoothstep(33.,74.,len);
        scatter+=float3(.047,.216,.361)*shine*(.431+1.077*weather)*(.341+.367*silverArc);
        float3 remote=pivot+float3(15.749,2.743,21.758);
        scatter+=haze(eye,d,len,remote,16.611,float3(.017,.117,.221))*(.661+.867*pressure+1.063*flash);
        scatter+=glancing*float3(.026,.057,.093)*pow(saturate(dot(normalize(remote-eye),d)),31.)*(.21+.41*weather+flash*.614);
        // 拳缝外的碎浪受两盏远侧灯照射，水滴与焦点之间的距离决定光晕的厚度。
        float3 slitLamp=pivot+float3(-3.613,-1.853,20.176);
        float3 deepLamp=pivot+float3(-1.691,-3.173,21.329);
        float3 slipstream=eye+d*clamp(dot(deepLamp-eye,d),.16,len);
        float jetSpray=skyNoise(slipstream*float3(2.017,1.073,1.573)-float3(3.817,-1.61,1.079)*t,tex);
        float joinLight=smoothstep(766.,776.,fr)*(1.-smoothstep(793.,816.,fr));
        float strongFlash=gauss((fr-778.917)/6.413)+.509*second;
        float flicker=.269+.493*smoke+1.036*jetSpray+1.34*torn;
        float3 gleam=float3(.163,.591,1.116)*joinLight+float3(.441,.71,.631)*second;
        scatter+=haze(eye,d,len,slitLamp,.867,gleam)*(.541+.413*strongFlash)*flicker;
        scatter+=haze(eye,d,len,slitLamp,.314,gleam)*1.61*flicker;
        scatter+=haze(eye,d,len,deepLamp,4.614,float3(.026,.091,.221))*strongFlash*flicker;
        scatter+=haze(eye,d,len,deepLamp+float3(1.191,.713,.71),1.043,float3(1.713,2.691,2.711))*strongFlash*flicker;
        scatter+=haze(eye,d,len,deepLamp+float3(2.17,-2.016,1.33),5.613,float3(.049,.264,.611))*(.061*strongFlash+.123*second)*flicker;
        // 大臂在灯下形成横向遮光区，挡住落水后尚未四散的第一层水烟。
        float3 screenAxis=normalize(slitLamp+float3(1.617,.471,1.431)-eye);
        float passArm=pow(saturate(dot(d,screenAxis)),17.47)*smoothstep(12.91,18.37,len);
        float brake=smoothstep(739.,748.,fr)*(1.-smoothstep(759.,771.,fr));
        float attenuation=1.-.241*passArm*brake;
        scatter*=attenuation;
        c*=attenuation;
        // 肩背后的云在前半程遮住远端天光，接近工作灯时受暖色斜光贯穿。
        float3 overcast=normalize(head+float3(-.791,4.741,-.117)-eye);
        float behind=smoothstep(47.,97.,len);
        float shade=pow(saturate(dot(d,overcast)),23.)*behind;
        float cloudDoor=1.-.676*shade*(.634+.27*lead-.329*blast-.393*second);
        c*=cloudDoor;
        scatter*=1.-.466*shade;
        float firstLift=.087*gauss((fr-731.061)/3.39)+.081*lead;
        float3 washLight=pivot+float3(3.119,1.917,19.63);
        scatter+=haze(eye,d,len,washLight,9.413,float3(.117,.326,.541))*firstLift*( .516+.81*weather);
        scatter+=haze(eye,d,len,head+axis*5.713,4.931,float3(.123,.109,.071))*(.439+1.211*weather);
        scatter+=haze(eye,d,len,head+axis*2.391,1.634,float3(.317,.293,.146))*(.299+1.711*smoke);
        // 扇叶卷起海雾，光穿过旋翼时略有干涉。仅在机体之后的低云中还原电光的蓝色。
        float3 overWing=normalize(pivot+float3(-.016,5.136,21.116)-eye);
        float drift=smoothstep(739.,754.,fr)*(1.-smoothstep(763.,771.,fr))+.913*gauss((fr-791.741)/9.33);
        float shiver=gauss((fr-755.13)/4.417)+gauss((fr-764.63)/3.33);
        float glint=pow(saturate(dot(d,overWing)),13.)*glancing;
        scatter+=float3(.049,.171,.374)*drift*glint*(.041+.146*weather+.131*smoke);
        float3 farQuay=pivot+float3(11.416,2.473,12.116);
        float reflect=shiver*pow(saturate(dot(d,normalize(farQuay-eye))),21.17);
        scatter+=float3(.061,.161,.263)*reflect*(.317+.746*weather)*smoothstep(13.14,38.11,len);
        float3 chopperKey=projector(bones,0,1.,t);
        float3 rotorLight=projector(bones,1,1.,t);
        float rotorMist=(.117+1.273*veilFog+.61*smoke)*(.261+.243*drift+.186*strongFlash);
        scatter+=haze(eye,d,len,rotorLight,13.317,float3(.136,.279,.411))*rotorMist;
        scatter+=haze(eye,d,len,chopperKey,13.317,float3(.136,.279,.411))*rotorMist;
        // 低云挡住机身右侧的天光，两股照明从左前沿以及后翼闸口穿出。
        float3 cloudLight=normalize(head+float3(6.396,2.731,5.116)-eye);
        float3 slotLine=normalize(pivot+float3(7.319,1.483,18.417)-eye);
        float firstShine=gauss((fr-732.13)/5.717)+.461*lead;
        float secondShine=gauss((fr-800.439)/4.71)+.519*gauss((fr-764.)/3.39);
        float illum=pow(saturate(dot(d,cloudLight)),31.)*glancing*(.513+.817*weather+.34*smoke);
        scatter+=float3(.167,.261,.31)*illum*(.283*firstShine+.363*secondShine);
        float distantGlow=pow(saturate(dot(d,slotLine)),7.47)*glancing;
        scatter+=float3(.071,.337,.674)*distantGlow*(.276*secondShine+.514*second)*(.414+.819*weather);
        // 机体背向电光的一侧仍保留雨层的遮蔽。第二次回闪时水雾从腕下往上翻。
        float3 shelter=normalize(pivot+float3(-.017,.447,22.941)-eye);
        float shadeWrist=pow(saturate(dot(d,shelter)),18.)*(1.-smoothstep(27.,42.,len));
        float sleeveDim=gauss((fr-778.31)/5.417)+.497*gauss((fr-791.711)/3.61);
        float leave=smoothstep(747.,755.,fr)*(1.-smoothstep(761.,769.,fr));
        float hazeCover=1.-shadeWrist*(.461*sleeveDim+.233*leave);
        c*=hazeCover;scatter*=hazeCover;
        float3 splashCentre=pivot+float3(-9.436,-4.691,17.69);
        float3 seaRise=normalize(splashCentre-eye);
        float underLight=pow(saturate(dot(seaRise,d)),9.641);
        float edgeBend=gauss((fr-779.413)/4.716)+.457*gauss((fr-767.73)/2.441);
        float falloff=skyNoise(sheetPt*float3(.731,1.371,1.)-t*float3(3.253,-1.637,.329),tex);
        float swash=smoothstep(.241,.737,.191*smoke+.417*falloff+.391*jetSpray);
        scatter+=float3(.039,.153,.341)*underLight*edgeBend*(.126+.613*swash*swash);
        float3 sideNear=normalize(pivot+float3(-6.831,1.011,16.837)-eye);
        float streak=pow(saturate(dot(d,sideNear)),21.114);
        scatter+=float3(.116,.201,.263)*streak*(.659*shiver+.291*drift)*smoothstep(16.,32.,len)*(.371+.761*weather);
        // 闸灯映在腰侧向外掠动的水珠上。落在侧前方的光斑被前臂自然切断。
        float3 throat=pivot+float3(-5.761,-6.441,17.917);
        scatter+=haze(eye,d,len,throat,1.313,float3(.919,1.411,1.37))*second*(.613+.781*smoke);
        scatter+=haze(eye,d,len,throat,.746,float3(1.347,1.713,1.413))*second;
        scatter+=haze(eye,d,len,throat+float3(.373,.036,.211),.371,float3(3.417,3.673,2.377))*second;
        // 低于腕骨的浪雾从光斑下方掠过。近景仍保留分层，远海在肩影里收暗。
        float3 lowSea=normalize(pivot+float3(-2.337,-6.314,20.771)-eye);
        float shadowSea=pow(saturate(dot(d,lowSea)),29.27)*smoothstep(18.,47.,len);
        float beyond=1.-shadowSea*min(.891,.227+.563*leave+.143*sleeveDim+.591*secondShine+.44*blast);
        scatter*=beyond;
        c*=beyond;
        float3 sprayLight=pivot+float3(6.717,4.217,13.661);
        float unveil=gauss((fr-746.17)/5.11)+.737*gauss((fr-763.11)/3.117)+.336*gauss((fr-779.219)/4.917);
        float3 wakeSpot=normalize(sprayLight-eye);
        float sideMist=pow(saturate(dot(d,wakeSpot)),59.713)*smoothstep(19.,31.,len);
        scatter+=float3(.151,.236,.183)*sideMist*unveil*(.37+.967*weather);
        // 远处的两道灯光从拳峰背侧越过，去程只在高处雨丝里显形，回闪照亮腕口。
        float3 crownBeam=mulPoint(bones[10],float3(-.314,-.731,5.931));
        float sweepCrown=gauss((fr-778.17)/6.117)+.611*gauss((fr-755.831)/7.717);
        float crestMist=(.191+1.177*smoke+.837*wind)*sweepCrown;
        scatter+=haze(eye,d,len,crownBeam,.691,float3(.861,1.031,.751))*crestMist;
        scatter+=haze(eye,d,len,crownBeam,1.776,float3(.186,.241,.163))*crestMist;
        float3 returnBeam=mulPoint(bones[9],float3(-1.676,-11.491,-1.917));
        float rightCuff=gauss((fr-779.337)/6.741)+.421*gauss((fr-750.47)/4.773);
        scatter+=haze(eye,d,len,returnBeam,.746,float3(.421,.611,.76))*rightCuff*(.416+weather);
        // 第一轮闪电从机体左后方的云内开始，海面反射稍晚扫过护板下侧。
        float3 leftDeck=normalize(pivot+float3(-18.713,-1.351,9.863)-eye);
        float3 shoulderCloud=normalize(pivot+float3(-19.861,5.317,10.73)-eye);
        float3 strikeDeck=normalize(pivot+float3(-8.367,-5.749,18.533)-eye);
        float3 aftLight=normalize(pivot+float3(-3.177,-3.814,21.677)-eye);
        float windFlash=gauss((fr-769.617)/2.371);
        float rollPulse=gauss((fr-773.17)/1.187);
        float rainVolume=.091+.491*swash+.716*smoke+.676*veilFog;
        float lobeNear=pow(saturate(dot(d,leftDeck)),11.621);
        float lobeFar=pow(saturate(dot(d,strikeDeck)),17.417);
        float lobeSea=pow(saturate(dot(d,aftLight)),14.381);
        float upper=pow(saturate(dot(d,shoulderCloud)),16.371);
        float3 flashFill=float3(.039,.123,.257)*(.784*lobeNear+.56*lobeFar+.479*lobeSea);
        scatter+=flashFill*windFlash*rainVolume;
        scatter+=float3(.607,.827,.787)*upper*rollPulse*(.476+1.313*weather)*glancing;
        float rainBlue=gauss((fr-779.731)/4.716);
        scatter+=float3(.039,.164,.316)*rainBlue*(lobeSea*1.197+lobeFar*.297)*rainVolume;
        float3 leftTop=normalize(pivot+float3(-14.331,4.317,9.011)-eye);
        float3 rightTop=normalize(pivot+float3(.613,2.776,22.23)-eye);
        float rightFog=pow(saturate(dot(d,rightTop)),18.617);
        float highFog=pow(saturate(dot(d,leftTop)),9.316);
        float shadeAbove=1.-rightFog*(.217*rollPulse+.176*rainBlue+.111*firstLift+.046*pressure);
        shadeAbove*=1.-highFog*(.213*rainBlue+.093*second);
        scatter*=shadeAbove;
        c*=shadeAbove;
        // 松开抱拳，炉舱口照亮腕骨的下表面。随前臂抬起，橙光回落到原来的炉唇。
        float3 lowerCore=mulPoint(bones[0],float3(.417,-2.376,9.731));
        float heating=gauss((fr-821.671)/3.491);
        scatter+=haze(eye,d,len,lowerCore,1.961,float3(1.631,.153,.0011))*heating*(.487+.731*smoke);
        float3 recessLight=mulPoint(bones[0],float3(.741,-.776,10.083));
        float shifted=gauss((fr-833.213)/5.611);
        scatter+=haze(eye,d,len,recessLight,2.173,float3(.71,.091,.0007))*shifted*(.231+.717*smoke);
        float3 underside=normalize(pivot+float3(-17.817,-7.466,8.937)-eye);
        float ledge=pow(saturate(dot(underside,d)),11.316);
        scatter+=float3(.031,.054,.067)*ledge*(.387+.997*smoke)*unlatched*smoothstep(6.,14.,len);
        float away=1.-.436*ledge*unlatched*glancing;
        c*=away;scatter*=away;
    }
    if(g.cue.w==4.){
        float frame=t*24.;
        float bridge=g.cue.x==6.?1.:0.,wide=g.cue.x==7.?1.:0.;
        float sweep=gauss((frame-501.13)*.162);
        float rim=.51+1.31*irregular;
        float3 high=mix(wide>.5?g.lampP[27].xyz:float3(-.211,102.619,22.131),socket(bones,55,float3(-35.036,111.37,7.663)),bridge);
        float3 halo=haze(eye,d,len,high,5.311+17.*sweep+3.87*wide+3.117*bridge,float3(.841,2.231,4.111));
        scatter+=halo*rim*(.671+.576*sweep+.977*g.sun.w)*(bridge>.1?float3(.237,.697,.749):float3(1.));
        float3 bank=bridge>.1?float3(.053,.123,.147):wide>.5?float3(.031,.101,.146):float3(.037,.117,.213);
        // 水汽背光只在靠门的远端积聚，黑色前景直升机和过门的甲片负责遮断光路。
        float humid=smoothstep(bridge>.5?31.:51.,bridge>.5?107.:213.,len);
        float fog=humid*(.201+.231*weather)*(.44+.91*irregular)*(bridge>.5?.464:1.);
        float sea=g.cue.x==8.?.27:wide>.5?.619:1.;
        float3 hazeColor=bank*(.343+.39*wide+.571*sweep+1.516*g.sun.w);
        float distant=smoothstep(148.,231.,len);
        float3 lowMist=float3(.019,.097,.156)*(.716+.981*irregular);
        c=mix(c,lowMist,(wide>.5?.143:.31)*distant);
        if(wide>.5){
            // 闸口直射主光、逆光水汽与后方破云处的短闪按各自的距离衰减。
            float lightning=g.sun.w;
            float3 opening=mulPoint(bones[39],float3(11.137,74.019,-6.4));
            float3 path=opening-eye;
            float3 rel=path-d*dot(path,d);
            float dx=dot(g.right.xyz,rel);
            float dy=dot(g.up.xyz,rel)+.163*dx;
            float tunnel=smoothstep(171.,196.,len);
            float theatre=gauss(dx/8.471)*gauss(dy/2.11);
            float block=tunnel*smoothstep(142.,191.,len);
            float3 brow=float3(1.047,1.216,1.267);
            scatter+=brow*theatre*block*(.334+.481*irregular);
            // 吊灯的锥光先落到窄检修台，再透过向海面散开的雾。
            for(int r=0;r<4;r++){
                for(int j=0;j<2;j++){
                    float sx=j==0?23.71:2.771;
                    float3 foot=mulPoint(bones[39],float3(sx,12.813+7.381*float(r),-7.61));
                    float3 localDirection=normalize(float3(-.219,-.931,.434));
                    float3 lens=foot-eye;
                    float3 q=dot(lens,d)*d-lens;
                    float lobe=gauss(length(q)/.431);
                    float clear=smoothstep(-1.13,.811,len-length(lens));
                    scatter+=float3(.713,1.133,1.327)*lobe*clear;
                    if(length(q)<4.){
                        float height=dot(q,localDirection);
                        float offset=length(q-localDirection*max(0.,height));
                        scatter+=float3(.063,.176,.234)*gauss(height*.661)*gauss(offset/(.361+.194*max(0.,height)))*clear*(.57+.761*irregular);
                    }
                }
            }
            scatter+=haze(eye,d,len,opening,10.,brow*.046)*(.63+.99*irregular);
            float3 pick=socket(bones,20,float3(0,-1.141,2.3));
            float3 farLight=projector(bones,1,1.,t);
            scatter+=beam(world,tex,phase,eye,d,len,pick,normalize(float3(.191,-.68,1.)),float3(.513,1.376,1.953),.157,37.,.921);
            scatter+=haze(eye,d,len,pick,2.366,float3(.577,1.373,1.846));
            scatter+=haze(eye,d,len,farLight,1.711,float3(1.517,3.641,5.194));
            // 吊舱两侧的光柱受旋翼尾流撕裂，直升机从远处的雨幕前方掠过。
            float3 other=projector(bones,1,-1.,t);
            scatter+=haze(eye,d,len,other,1.731,float3(.116,.274,.417));
            float3 seaSide=beamAxis(1,1.,t);
            float3 torch=beam(world,tex,phase,eye,d,len,farLight+.717*seaSide,seaSide,float3(.211,.497,.791),.071,49.,.246);
            scatter+=torch*(.217+.674*irregular);
            // 崖顶残留的少许天光被海雾掩盖，远闪时才显露岩层。
            float curtain=smoothstep(201.,281.,len)*smoothstep(1.,37.,p.y);
            float highLine=smoothstep(69.,129.,p.y);
            float hole=smoothstep(396.,683.,len);
            float pebbles=smoothstep(.311,.739,.621*irregular+.379*weather);
            float3 distantRain=float3(.023,.091,.131)*(.597+.873*irregular)*(.93+2.77*lightning);
            c=mix(c,distantRain,curtain*.949*(1.-.341*highLine)*(1.-hole));
            float jagged=skyNoise(shear(d*26.)+.564*irregular-.176*t,tex);
            float3 breakLight=float3(.079,.419,.691)*(.691+1.947*lightning);
            c+=breakLight*hole*(.536+.417*weather+.574*jagged+.671*smoothstep(.55,.81,jagged));
            c+=float3(.059,.214,.357)*curtain*(1.-hole)*(.411+lightning*.594)*(.614+.441*jagged);
            c+=float3(.039,.113,.167)*curtain*highLine*(.241+.813*lightning)*(.637+.691*pebbles);
            // 三层降雨在不同高度受风，门内阴影与闪电的光路相交处增加不规则的散射。
            float3 toKey=high-eye;
            float3 image=toKey-d*dot(toKey,d);
            float x=dot(image,g.right.xyz),y=dot(image,g.up.xyz);
            float radius=length(image);
            float tilt=x+.059*y;
            float strip=gauss(tilt/1.747)*gauss((y-12.61)/23.71);
            float fade=gauss(radius/15.774);
            float color=gauss((x+24.)/38.16)*gauss((y-2.)/11.73);
            float3 glow=0.;
            float extinction=1.;
            float delta=min(len,264.)/19.;
            float flakes=0.;
            for(int k=0;k<19;k++){
                float l=delta*(phase.y+k);
                float3 pos=eye+l*d;
                float3 q=pos+t*float3(10.13,17.81,3.18);
                float3 turbulent=float3(q.x-.427*q.y,.153*q.y,q.z-.296*q.y);
                float wave=skyNoise(turbulent*.116,tex);
                float dense=skyNoise(.341*turbulent+.366*wave,tex);
                float spray=skyNoise(turbulent*1.21+.16*wave+.216*dense,tex);
                float wet=pow(smoothstep(.341,.751,.391*wave+.37*dense+.239*spray),3.61);
                float highGale=smoothstep(36.,101.,pos.y);
                float cone=gauss(length(pos-high)/32.);
                float horizon=smoothstep(13.,61.,pos.x)*smoothstep(14.,85.,pos.y);
                float3 shelf=pos-float3(69.,94.,23.);
                float profile=gauss(shelf.y*.081)*gauss(shelf.z*.024);
                float rho=wet*(.001124+.00311*horizon+.00319*highGale+.00373*cone+.00371*lightning);
                rho*=1.-.691*smoothstep(113.,171.,l)*(1.-smoothstep(17.,29.,pos.y));
                float3 tint=float3(.019,.074,.119)*(.634+.287*highGale+1.399*lightning);
                tint+=float3(.094,.381,.571)*horizon*(.277+.714*lightning);
                tint+=float3(.211,.673,.88)*cone*(.823+.67*lightning);
                tint+=float3(.241,.663,.961)*horizon*profile*lightning;
                float absorb=1.-exp(-delta*rho);
                glow+=extinction*absorb*tint;
                flakes+=wet*max(0.,.681*spray+.319*dense-.51)*(1.+horizon+highGale);
                extinction*=1.-absorb;
            }
            float amount=1.-.61*lightning;
            c=c*extinction+glow;
            float pass=smoothstep(78.,151.,len);
            float3 silver=float3(.669,1.049,1.136);
            scatter+=silver*fade*pass*(.069+.141*lightning)*(.761+.431*weather);
            scatter+=float3(.003,.361,1.339)*strip*pass*(.041+.881*amount)*(.69+irregular*.897);
            scatter+=float3(.127,.291,.366)*color*(.431+.367*lightning)*pass*(.631+.737*irregular);
            scatter+=float3(.043,.167,.334)*flakes*(.111+.617*lightning);
            scatter+=haze(eye,d,len,high,7.236,silver*(1.446+1.016*lightning));
            // 雷光在竖直雨幕中留下高低相间的冷光条。山壁与机体投下的暗区保持通透。
            float3 sheet=eye+d*min(len*.79,131.)+float3(8.16,19.171,-.493)*t;
            float3 field=float3(sheet.x-.479*sheet.y,.114*sheet.y,sheet.z+.021*sheet.y);
            float vertical=skyNoise(field*.141,tex)*.46+skyNoise(shear(field*.377),tex)*.34+skyNoise(field*1.137,tex)*.20;
            float trail=pow(smoothstep(.319,.733,vertical),2.037);
            float darken=gauss(tilt*.069)*gauss((y-24.)*.071);
            float window=smoothstep(108.,141.,len);
            scatter+=float3(.079,.236,.397)*trail*window*(.066+.573*lightning)*(1.-.636*darken);
            float3 flare=socket(bones,39,float3(54.671,71.017,8.17));
            scatter+=haze(eye,d,len,flare,11.291,float3(.139,.231,.196))*(.521+.497*weather);
            float3 cleft=socket(bones,39,float3(52.917,72.116,11.216));
            scatter+=haze(eye,d,len,cleft,5.331,float3(.516,.833,.713))*(.436+.916*weather);
            float3 runway=socket(bones,71,float3(99.3,118.1,16.7));
            float3 distantWall=eye+d*min(213.,len);
            float moist=gauss(length(distantWall.xz-runway.xz)/53.);
            float cliff=smoothstep(173.,236.,len)*smoothstep(34.,86.,p.y);
            float overcast=.643*skyNoise(shear(d*9.13)+float3(-t*.723,t*.643,1.117),tex)+.357*irregular;
            float3 softCliff=float3(.024,.081,.133)*(.339+1.43*overcast)*(.711+lightning*2.861);
            float3 windowRay=eye+d*min(188.,len);
            float wall=smoothstep(14.,61.,windowRay.x)*smoothstep(42.,78.,windowRay.y);
            float curtainFog=smoothstep(147.,182.,len)*(1.-smoothstep(315.,489.,len));
            float veil=smoothstep(.161,.841,.573*vertical+.427*irregular);
            float wetCliff=curtainFog*wall*(.169+.591*veil);
            float shoulderRain=smoothstep(117.,159.,len)*smoothstep(41.,83.,windowRay.y);
            float island=smoothstep(14.,38.,windowRay.x)*(1.-smoothstep(91.,121.,windowRay.x));
            float line=gauss((windowRay.y-101.)*.067);
            float fleck=skyNoise((sheet*float3(.712,.316,.717)+.17*field)*.433,tex);
            float plume=smoothstep(.317,.747,.471*vertical+.263*weather+.266*fleck);
            float stormBand=shoulderRain*island*(.394+.616*plume)*(1.-.67*line);
            float3 frontMist=float3(.021,.064,.109)*(.649+1.291*vertical)*(.911+3.711*lightning);
            c=mix(c,frontMist,stormBand*.776);
            scatter+=float3(.051,.117,.193)*stormBand*(.071+.221*lightning);
            c=mix(c,softCliff,saturate(cliff*moist*.296+wetCliff));
            scatter+=float3(.029,.071,.127)*wetCliff*(.416+.481*lightning);
            scatter+=cliff*float3(.037,.116,.213)*moist*(.274+1.231*overcast)*(.291+.847*lightning);
            // 飞行甲板向山谷遮下一块阴影，从斜面上溢出的雾沿风向向上翻卷。
            float3 fold=eye+d*min(173.,len);
            float3 wind=fold+t*float3(13.98,21.11,7.37);
            float3 valley=wind*float3(.101,.071,.079);
            float bank=skyNoise(valley,tex)*.519+skyNoise(valley*2.741+.317*vertical,tex)*.291+skyNoise(valley*7.13+.631*fleck,tex)*.19;
            float reef=smoothstep(161.,191.,len)*smoothstep(19.,37.,fold.x)*smoothstep(28.,81.,fold.y);
            float stormRain=reef*(1.-smoothstep(61.,109.,fold.y))*(.413+1.071*bank);
            float3 aeolian=float3(.039,.131,.236)*(.461+.839*bank)*(.617+2.811*lightning);
            float sheeting=gauss((fold.y-65.617-.121*fold.x-13.*bank)/9.73);
            aeolian+=float3(.061,.137,.221)*sheeting*smoothstep(.36,.616,bank)*(.611+.776*lightning);
            c=mix(c,aeolian,min(.614,stormRain*.674));
            scatter+=float3(.047,.059,.073)*reef*(.131+.676*bank);
            // 厚云下方的断口照亮坡顶。视线落到峡谷底部时，只有被浅海反射的短波光能透过雨层。
            float shelfMask=gauss((fold.x-46.137)*.041)*gauss((fold.y-92.731)*.061);
            float lightRain=smoothstep(146.,198.,len)*shelfMask;
            float3 dropBend=float3(.471,.676,1.031)*(.317+1.361*lightning);
            scatter+=dropBend*lightRain*pow(saturate(1.331*bank),2.171)*(.817+.217*weather);
            float3 fork=high+float3(14.11,-1.341,16.71);
            scatter+=haze(eye,d,len,fork,26.671,float3(.164,.574,.724))*(.19+weather)*(.594+.921*lightning);
            // 海水反射在灯光方向上伸长，灯罩与水面之间的雨带染成饱和蓝青色。
            float3 sill=mulPoint(bones[5],float3(-11.316,-8.617,37.63));
            float3 junction=mulPoint(bones[5],float3(10.79,-8.17,38.1));
            scatter+=haze(eye,d,len,sill,5.471,float3(.003,.113,.281))*(.343+.813*vertical);
            scatter+=haze(eye,d,len,junction,6.113,float3(.003,.081,.281))*(.571+.517*vertical);
            float3 floor=mulPoint(bones[5],float3(1.114,-13.43,49.14));
            float3 lineAcross=floor-eye;
            float3 off=dot(lineAcross,d)*d-lineAcross;
            float2 dist=float2(dot(off,g.right.xyz)/24.417,dot(off,g.up.xyz)/5.676);
            float seaMist=gauss(length(dist))*smoothstep(-28.,1.17,len-length(lineAcross));
            scatter+=float3(.003,.057,.089)*seaMist*(.411+.537*vertical);
            // 浪峰后方的透射光沿波脊展开，泡沫随冲刷形成细暗线，近侧起伏会遮断背浪。
            float3 sillPoint=mulPoint(bones[5],float3(1.091,-12.811,55.411));
            float3 sight=sillPoint-eye;
            float3 hit=dot(sight,d)*d-sight;
            float across=dot(hit,g.right.xyz);
            float above=dot(hit,g.up.xyz)-.069*across;
            float sprayRim=gauss(across/21.17)*gauss(above/1.679)*smoothstep(-24.,7.,len-length(sight));
            scatter+=float3(.001,.091,.141)*sprayRim*(.527+1.059*vertical);
            float3 helix=mulPoint(bones[0],float3(-10.913,1.5,7.27));
            scatter+=haze(eye,d,len,helix,6.241,float3(.196,.538,.671))*lightning;
            // 前梁中间的小灯位于两层踏步下方，灯泡被检修架挡住时散射随之退去。
            float3 guide=mulPoint(bones[5],float3(-2.617,-10.739,32.547));
            scatter+=haze(eye,d,len,guide,2.046,float3(.137,1.093,2.931))*(.471+.517*vertical);
            // 湿润的镜头留下少量次级像，宝蓝色虚光随灯位穿过前胸，在小腿处减弱。
            float ghost=gauss((x+3.817)*.391)*gauss((y-33.)*.263)+gauss((x-5.351)*.391)*gauss((y-51.)*.286);
            scatter+=float3(.029,.154,.284)*ghost*pass*(.17+.294*weather);
            float3 shell=mulPoint(bones[0],float3(-.53,.17,8.619));
            scatter+=haze(eye,d,len,shell,2.19,float3(.91,.176,.004));
            float3 shoulder=marker(bones,1,3);
            float3 top=socket(bones,16,float3(-2.38,5.846,4.714));
            float3 direction=normalize(float3(.676,.267,.21));
            scatter+=beam(world,tex,phase,eye,d,len,shoulder,direction,silver*1.173,.246,37.,1.141);
            scatter+=haze(eye,d,len,shoulder,2.181,silver*1.417);
            scatter+=haze(eye,d,len,top,2.711,silver*1.877);
            scatter+=haze(eye,d,len,head,2.271,float3(.896,.713,.191));
            float3 frameLight=mulPoint(bones[39],float3(-4.31,87.31,10.14));
            scatter+=haze(eye,d,len,frameLight,6.91,silver*.577);
            // 防波堤上方的横风把浪沫抬到机库一侧。近处水雾偏蓝，山脊背后的天光在闪电时被压住。
            float3 galeSite=eye+d*min(149.,len);
            float cliffRain=smoothstep(.604,.829,d.x);
            float wallMist=1.-smoothstep(.11,.279,d.x);
            float highRain=smoothstep(21.,68.,galeSite.y);
            float squall=(.571+.611*irregular+.317*vertical)*smoothstep(65.,161.,len);
            float pale=1.-smoothstep(.117,.689,lightning);
            float3 shoreFog=float3(.023,.071,.103)*(.361+.921*highRain)*pale;
            scatter+=shoreFog*cliffRain*squall;
            scatter+=float3(.013,.046,.061)*wallMist*squall*(.297+1.761*lightning);
            float3 west=eye+d*min(141.,len);
            float icing=gauss((west.x+72.317)*.049)*gauss((west.y-56.713)*.044);
            scatter+=float3(.041,.071,.093)*icing*smoothstep(89.,147.,len)*(.054+.573*lightning)*(.731+.611*vertical);
            float curtainDepth=smoothstep(11.,151.,len)*smoothstep(29.,81.,galeSite.y);
            float shade=1.-curtainDepth*(.248*lightning+.131*wallMist*lightning);
            float sideDoor=gauss((galeSite.x+48.811)*.067)*gauss((galeSite.y-51.441)*.036);
            float veilOverBody=gauss((galeSite.x+12.317)*.046)*gauss((galeSite.y-71.917)*.051);
            float shadow=gauss((galeSite.x+25.317)*.057)*gauss((galeSite.y-35.917)*.053);
            shade*=1.-(.317-.067*lightning)*sideDoor*smoothstep(127.,197.,len);
            shade*=1.-.296*veilOverBody*lightning-.179*shadow*(.251+.73*lightning);
            // 灯架向海一侧的光晕只在肩顶留下窄亮边。远处的机体越过时遮住后面的光柱。
            float focus=gauss(tilt/8.41)*gauss((y-1.)/4.717);
            scatter+=float3(.674,1.731,2.717)*focus*pass*(.119+.911*pale);
            // 左侧闸廊的内拱在屋盖阴影里，冷反光只沿水湿的拱边进入竖井。
            float tunnelRoof=(1.-smoothstep(-18.,-9.,p.x))*(1.-smoothstep(9.,23.,p.z))*smoothstep(39.,64.,p.y);
            c*=shade*(1.-(.194+.246*pale)*tunnelRoof);
            float airflow=smoothstep(58.,173.,len)*(.59+.413*vertical);
            float sprayRock=gauss((galeSite.y-25.)*.041)*gauss((galeSite.x+39.)*.028);
            scatter+=float3(.041,.083,.103)*airflow*sprayRock*(.117+1.341*lightning);
            float salt=smoothstep(88.,141.,len)*smoothstep(41.,81.,galeSite.y)*gauss(length(galeSite.xz-high.xz)/63.);
            scatter+=float3(.027,.059,.077)*salt*pale*squall*smoothstep(.27,.497,d.x);
            // 躯干回到雨幕的暗部，照明来自有方向的高位灯。隔着灯罩看进去时，炉芯的橘光保留一条深色外沿。
            float3 toCore=g.core.xyz-eye;
            float3 cover=dot(toCore,d)*d-toCore;
            float radiusAtChest=length(cover);
            float cowl=gauss(radiusAtChest*.317)*smoothstep(-6.47,-1.37,len-length(toCore));
            float plate=gauss(radiusAtChest/14.74)*smoothstep(127.,151.,len)*(1.-smoothstep(201.,224.,len));
            float3 toFace=socket(bones,1,float3(.117,1.571,3.291))-eye;
            float flareDepth=gauss(length(toFace-dot(toFace,d)*d)/6.346);
            shade*=1.-.191*plate-.137*flareDepth*smoothstep(71.,141.,len);
            scatter*=shade*mix(float3(1.),float3(.714,.193,.091),cowl);
            c*=mix(float3(1.),float3(.954,.739,.427),cowl);
            float ghostH=gauss((x+1.631)*.181)*gauss((y-19.713)*.09);
            scatter+=float3(.003,.114,.411)*ghostH*(.173+.531*weather)*pale*pass;
        }
        c=mix(c,hazeColor,fog*sea);
        float3 port=mulPoint(bones[39],float3(17.43,48.46,-15.13));
        scatter+=haze(eye,d,len,port,33.,float3(.047,.097,.131)*(.451+irregular));
        if(bridge>.5){
            // 悬崖前的整层水雾、海侧闸口的碎雨和贴近镜头的风雨分开积分。
            float burst=g.sun.w;
            float surge=gauss((frame-500.8)*.179);
            float decay=1.-smoothstep(489.,519.,frame);
            float3 oceanBlue=float3(.025,.079,.114);
            float rear=smoothstep(128.,166.,len)*(.74+.26*smoothstep(18.,39.,p.z));
            float sky=smoothstep(242.,311.,len);
            float vapor=.56+.97*irregular;
            float3 rimLight=(oceanBlue+.351*burst*float3(.274,.516,.641))*vapor;
            float occlusion=smoothstep(31.,84.,p.y);
            float wind=pow(saturate(d.x+.014),2.);
            c=mix(c,rimLight,rear*(1.-.613*sky)*(.671+.206*occlusion));
            c*=1.-.16*smoothstep(34.,103.,len)*(1.-rear);
            c+=sky*float3(.098,.206,.297)*(.947+1.07*burst)*vapor;
            float3 seaCloud=float3(.044,.077,.054)*rear*(.114+.76*sky);
            c+=seaCloud*(.311+.911*irregular);
            // 门框外侧另有一根巡视灯桅。侧后方照进来的散射会透过门框绞索的间隙。
            float3 shearEdge=socket(bones,55,float3(-28.61,78.27,8.68))-eye;
            float3 leftEdge=socket(bones,39,float3(-8.,74.13,7.33))-eye;
            float upstream=gauss(length(leftEdge-d*dot(leftEdge,d))*.077);
            float downstream=gauss(length(shearEdge-d*dot(shearEdge,d))*.033);
            float arch=gauss(length(cross(high-eye,d))*.037);
            scatter+=float3(.918,1.134,1.046)*upstream*.067*(1.3+burst)*smoothstep(72.,91.,len)*(1.337*weather+.377*irregular);
            scatter+=float3(.012,.024,.037)*(downstream+.47*arch)*smoothstep(47.,76.,len)*(.474+1.341*irregular);
            // 光锥和胸甲互相遮挡。机体右肩、面镜和左侧散热翼各有一盏工灯。
            float3 lamp=marker(bones,1,3);
            float3 light=normalize(float3(.329,.461,.975));
            scatter+=beam(world,tex,phase,eye,d,len,lamp,light,float3(2.016,2.311,1.963),.293,44.,.593);
            scatter+=haze(eye,d,len,lamp,2.131,float3(1.496,1.679,1.31));
            lamp=socket(bones,16,float3(-2.38,5.846,4.714));
            scatter+=beam(world,tex,phase,eye,d,len,lamp,light,float3(3.621,4.113,3.164),.246,49.,.539);
            scatter+=haze(eye,d,len,lamp,1.213,float3(1.637,2.07,1.734));
            scatter+=haze(eye,d,len,head,1.166,float3(1.846,2.371,1.637));
            for(int j=0;j<2;j++){
                float3 thigh=marker(bones,j,1);
                float3 streak=thigh-eye;
                float3 diff=streak-d*dot(streak,d);
                float sx=dot(diff,g.right.xyz),sy=dot(diff,g.up.xyz);
                float trim=gauss((sx-.389*sy)/.127)*gauss(sy/.49);
                scatter+=float3(1.617,1.471,.773)*trim*smoothstep(-.739,-.066,len-length(streak));
                scatter+=haze(eye,d,len,thigh,.471,float3(.169,.177,.067));
            }
            // 透过急雨，炽热炉膛与遮挡网的光在几米内就混到一起。
            float3 boiler=socket(bones,0,float3(-.917,.411,8.64));
            scatter+=haze(eye,d,len,boiler,1.263,float3(7.711,.851,.001));
            scatter+=haze(eye,d,len,head,2.441,float3(.361,.273,.036));
            float3 opening=socket(bones,39,float3(9.11,71.33,-11.761));
            scatter+=haze(eye,d,len,opening,21.713,float3(.411,.437,.374))*(.79+irregular*.741);
            float3 spill=float3(.111,.471,.871);
            float3 pendant=socket(bones,39,float3(-4.87,97.9,10.5));
            scatter+=haze(eye,d,len,pendant,10.217,spill*.711*rim);
            scatter+=beam(world,tex,phase,eye,d,len,pendant,normalize(float3(-.349,-1.,-.329)),float3(.407,2.33,4.711),.108,45.,2.37);
            // 近处的旋翼下洗打散了灯束。水雾被强风拉长，角色会截断其后方的积分。
            float3 iris=high-eye;
            float rad=length(iris-d*dot(iris,d));
            float3 sunSide=normalize(float3(.593,.357,-.229));
            float3 low=socket(bones,20,float3(0,-1.771,-.691));
            float3 wing=high+float3(-9.,-46.,3.);
            float3 plume=wing-eye;
            float3 lampshift=plume-d*dot(d,plume);
            float2 drop=float2(dot(lampshift,g.right.xyz),dot(lampshift,g.up.xyz));
            float3 glow=0.;
            float extinction=1.;
            float extent=min(139.,len);
            float billow=0.;
            float dl=extent/14.;
            float base=.014+.039*decay+.054*burst+.213*surge;
            float shaft=gauss(rad*.031);
            float direction=pow(saturate(dot(d,sunSide)),7.);
            for(int j=0;j<14;j++){
                float travel=(j+phase.y)*dl;
                float3 worldPos=eye+d*travel;
                float3 fog=worldPos-float3(-11.614,-16.143,-7.462)*t;
                float3 densityPos=float3(fog.x-.653*fog.y,fog.y*.237,fog.z-.463*fog.y);
                float dark=skyNoise(densityPos*.096,tex);
                float surf=skyNoise(densityPos*.26+dark*.349,tex);
                float vaporSide=smoothstep(.19,.841,.691*dark+.309*surf);
                float edge=skyNoise(densityPos*.64+.271*surf,tex);
                float rr=distance(high,worldPos);
                float wash=exp(-.053*rr);
                float whiff=gauss((worldPos.x+14.9)*.048)*gauss((worldPos.y-89.)*.066);
                float rotor=exp(-.136*distance(worldPos,low));
                float wall=smoothstep(26.,69.,worldPos.x);
                float rho=pow(saturate(.041+1.111*vaporSide+.56*(edge-.483)),4.43);
                float beta=(.00086+.00427*wall+.00276*decay+.00236*burst+.021*rotor)*rho;
                float a=1.-exp(-dl*beta);
                float3 storm=float3(.086,.236,.341)*(.434+burst*1.211);
                storm+=float3(.037,.244,.376)*wash*(.77+8.417*surge+1.31*burst);
                storm+=float3(.077,.573,.941)*whiff*(.69+3.79*decay+.67*burst);
                storm+=float3(.117,.341,.437)*rotor*(.31+1.171*burst);
                storm+=float3(.096,.413,.656)*(direction*burst+.347*surge*shaft)*(.141+.763*wall);
                glow+=extinction*storm*a;
                float trail=pow(smoothstep(.34,.781,.479*surf+.521*edge),3.);
                billow+=trail*(.137+.863*wash+.497*wall)*(.63+.43*dark);
                extinction*=1.-a;
            }
            float3 lightRain=float3(.042,.101,.124)*irregular*burst*smoothstep(41.,96.,len);
            float noiseLight=gauss((frame-495.)*.149)+.41*burst;
            float3 lens=normalize(high-eye);
            float3 large=eye+d*min(33.4,len*.79);
            float3 stream=large+float3(11.23,21.79,6.87)*t;
            float3 domain=float3(stream.x-.531*stream.y,stream.y*.129,stream.z-.317*stream.y);
            float density=.49*skyNoise(domain*.181,tex)+.34*skyNoise(domain*.457,tex)+.17*skyNoise(shear(domain)*1.03,tex);
            float blade=smoothstep(.483,.719,density);
            float skyBeam=pow(saturate(dot(d,lens)),6.7);
            float veil=smoothstep(11.,61.,len)*blade;
            float3 gather=float3(.071,.186,.263)*billow*(.022+.111*noiseLight+.133*decay)*smoothstep(13.,43.,len);
            gather+=float3(.031,.099,.174)*veil*(.117+.176*decay+.521*burst+.942*surge)*(.751+1.163*skyBeam);
            c=c*extinction+glow+lightRain+gather;
            // 雾在灯柱中心透蓝，边缘随湿度漂移。上部云层只在远闪时进入视野。
            float3 shimmer=float3(.037,.159,.244)*smoothstep(34.,69.,len)*pow(max(0.,density*1.416-.29),2.91);
            scatter+=shimmer*(.71+1.417*surge+.841*decay);
            float grit=.3+.417*weather+.441*irregular+.161*blade;
            c+=float3(.0017,.0061,.0131)*grit*smoothstep(31.,61.,len);
            c+=float3(.019,.051,.071)*rear*vapor*.244;
            c*=.916+.25*blade;
            // 内侧湿墙接到透过门洞的漫反射，近侧碎雨被墙体和手臂截住。
            float3 steel=(float4(p-bones[55][3].xyz,0.)*bones[55]).xyz;
            float sideLight=gauss((steel.x+34.71)*.049)*gauss((steel.z-4.11)*.076);
            float wallLight=gauss((steel.y-52.71)*.036);
            c+=float3(.016,.023,.029)*sideLight*(.376+1.077*wallLight)*(.117+weather+.617*irregular);
            float3 wellGlow=socket(bones,39,float3(9.19,26.,-20.4));
            float meter=gauss(length(cross(wellGlow-eye,d))*.046);
            scatter+=float3(.087,.111,.103)*meter*smoothstep(83.,124.,len)*(.541+1.117*irregular);
            float3 stepLine=socket(bones,39,float3(-14.821,29.87,16.643));
            scatter+=haze(eye,d,len,stepLine,21.89,float3(.116,.167,.183))*(.613+irregular);
            float3 mask=float3(.074,.191,.266)*(1.-smoothstep(481.,484.,frame));
            c+=mask*rear*burst*vapor*.381;
            float3 lensLine=socket(bones,55,float3(-36.1,111.86,9.72))-eye;
            float distance=length(lensLine-dot(lensLine,d)*d);
            float axis=gauss(distance/5.41);
            scatter+=float3(.914,1.83,2.13)*axis*smoothstep(77.,98.,len)*(.217+1.491*surge+.531*burst)*rim;
            scatter+=float3(.071,.514,.863)*shaft*vapor*(base+.23*surge)*smoothstep(61.,111.,len);
            scatter+=float3(.023,.071,.103)*.447*vapor*gauss(length(drop*float2(.031,.019)))*smoothstep(83.,97.,len);
            float3 mistRim=socket(bones,55,float3(-21.391,49.6,5.984));
            scatter+=haze(eye,d,len,mistRim,13.71,float3(.093,.127,.171))*(.387+.611*irregular);
            float3 reflected=socket(bones,55,float3(-19.63,49.911,6.671));
            float3 spread=reflected-eye;
            float3 diff=spread-d*dot(d,spread);
            float haloSide=gauss(dot(diff,g.right.xyz)/2.67)*gauss(dot(diff,g.up.xyz)/9.611);
            scatter+=float3(.113,.217,.241)*haloSide*smoothstep(-4.36,.91,len-length(spread))*(.111+.647*(1.-smoothstep(489.,513.,frame)));
            float3 slip=socket(bones,15,float3(3.147,-1.311,4.171));
            scatter+=haze(eye,d,len,slip,5.331,float3(.121,.263,.337))*(.446+irregular);
            // 闸外吸入的海雾沿翼缘流动，掠过履带上缘的风将碎水卷向上方。
            float3 trailBase=socket(bones,15,float3(4.171,-3.31,6.111));
            float3 arcLine=trailBase-eye;
            float3 arcDelta=arcLine-dot(d,arcLine)*d;
            float2 hit=float2(dot(arcDelta,g.right.xyz),dot(arcDelta,g.up.xyz));
            float foam=gauss(hit.x/3.67)*gauss(hit.y/8.74)*smoothstep(-6.14,-.16,len-dot(d,arcLine));
            scatter+=float3(.087,.173,.217)*foam*(.391+.677*blade+.321*weather);
            float3 tip=socket(bones,20,float3(-.411,-1.827,3.634));
            scatter+=haze(eye,d,len,tip,.861,float3(1.071,3.811,5.41));
            float3 anchor=low-eye;
            float range=length(anchor-d*dot(d,anchor));
            scatter+=float3(.044,.163,.251)*gauss(range/3.71)*smoothstep(36.,64.,len)*(.201+.461*decay)*rim;
            // 弧光穿透风切雨带。前景直升机离镜头最近，雨幕只在它背后被照亮。
            float eddy=skyNoise(shear(domain*.311)+2.1*density,tex);
            float column=smoothstep(.292,.72,.479*density+.317*eddy+.204*irregular);
            float peak=gauss((frame-501.047)/3.231);
            float kick=gauss((frame-507.176)/2.03);
            float variation=peak*(.347+.481*column+.543*blade);
            scatter+=float3(.043,.231,.411)*variation*smoothstep(21.,71.,len)*(.337+1.06*skyBeam);
            scatter+=float3(.061,.129,.196)*kick*(.129+1.346*column)*smoothstep(33.,89.,len);
            // 探照灯经湿镜片内反射，在光轴另一侧形成一圈稀薄的蓝色虚像。
            float3 through=normalize(1.317*g.fwd.xyz-.317*lens);
            float radius=length(through-d);
            float irisGhost=gauss((radius-.112)*36.)+.073*gauss(radius*9.43);
            scatter+=float3(.004,.043,.341)*irisGhost*peak*(.31+.731*column);
            // 山脊以上是更亮的雨云，云层下缘的飞沫沿闸顶掠过。
            scatter+=float3(.033,.151,.276)*sky*(.17+.406*column+.077*burst);
            float erupt=gauss((frame-480.616)/2.354)+kick*.93;
            scatter+=float3(.036,.116,.196)*(1.-sky)*rear*erupt*column;
            // 大颗粒雨被螺旋桨切成细丝。两组方向略有差异，近侧雨柱扫过取景位置的时间短于山坡前的雨帘。
            float whiteout=gauss((frame-480.981)/3.17);
            float surgeLight=.617*gauss((frame-496.7)/5.13)+.837*gauss((frame-505.1)/5.911);
            float3 streaks=float3(0.);
            float absorb=1.;
            for(int j=0;j<5;j++){
                float span=11.31+float(j)*9.771+phase.y*2.91;
                if(span>len)break;
                float3 vRain=eye+span*d-float3(-10.461-.341*j,-22.317,-6.679+.416*j)*t;
                float3 wetDir=float3(vRain.x-(.464+.033*j)*vRain.y,vRain.y*.094,vRain.z-(.297-.021*j)*vRain.y);
                float cloud=.57*skyNoise(wetDir*.257,tex)+.31*skyNoise(wetDir*.981,tex)+.12*skyNoise(shear(wetDir)*1.174,tex);
                float drench=smoothstep(.451,.817,cloud);
                float hair=smoothstep(.311,.743,skyNoise(wetDir*float3(2.361,1.061,2.17),tex));
                float curtain=drench*drench*(.176+1.417*hair);
                float3 beamAxis=normalize(high-eye);
                float hot=gauss(length(cross(beamAxis,d))*2.31);
                float tau=.009*hair+.17*curtain*(.187+1.17*whiteout+.841*surgeLight);
                float a=1.-exp(-tau);
                float3 skyColor=float3(.019,.067,.101)*(.451+.317*hot+1.371*burst);
                skyColor+=float3(.011,.347,.881)*(.981*whiteout+.583*surgeLight)*(.211+.741*hot+.287*hair);
                streaks+=a*absorb*skyColor;
                absorb*=1.-a;
            }
            c=c*absorb+streaks;
            scatter*=.673+.327*absorb;
            // 离海面较近的另一股水雾由机翼吹向上层。它对灯口的散射较强，对远处山体只有漫射。
            float3 streamPos=socket(bones,0,float3(8.317,-14.71,6.61))-eye;
            float3 off=streamPos-d*dot(d,streamPos);
            float blueBand=gauss(dot(g.right.xyz,off)*.169)*gauss(dot(g.up.xyz,off)*.094);
            float edgeFlash=gauss((frame-500.917)/5.61);
            float droplet=skyNoise(shear(domain*.819)+.737*density,tex);
            scatter+=float3(.011,.133,.571)*blueBand*edgeFlash*smoothstep(39.41,51.71,len)*(.136+.679*blade+1.361*droplet*column);
            float3 cliff=socket(bones,55,float3(-48.11,83.47,-6.71))-eye;
            float annulus=gauss(length(cross(cliff,d))*.063);
            scatter+=float3(.031,.047,.047)*annulus*smoothstep(59.,94.,len)*(.391+column)*(1.-.537*surge);
            float3 spotlight=socket(bones,16,float3(-5.611,4.977,4.471));
            scatter+=haze(eye,d,len,spotlight,1.43,float3(1.291,.841,.37))*(.47+.93*irregular);
            // 旋翼后侧的水珠接到检修灯反射，光色在近机尾部逐渐由灰转蓝。
            float3 wake=socket(bones,20,float3(-.49,.74,-4.191))-eye;
            float behind=gauss(length(cross(wake,d))/5.917)*gauss((frame-498.911)/7.671);
            scatter+=float3(.014,.089,.193)*behind*(.157+1.613*column+.973*blade);
            // 岸边低灯把泛光打入轮架的淋水带，先照亮悬浮水滴，再照见倾斜的连杆。
            float3 endLine=socket(bones,55,float3(-42.671,37.91,1.73));
            float3 bearing=endLine-eye;
            float3 cast=bearing-dot(d,bearing)*d;
            float runoff=gauss(dot(cast,g.right.xyz)*.389)*gauss(dot(cast,g.up.xyz)*.146);
            float cover=smoothstep(-7.11,.19,len-length(bearing));
            scatter+=float3(.291,.314,.294)*runoff*cover*(.097+1.24*column)*(.191+.81*decay+.617*surge);
            float3 glowShaft=socket(bones,20,float3(-.64,-2.441,4.991))-eye;
            float3 cone=glowShaft-dot(d,glowShaft)*d;
            scatter+=float3(.044,.126,.211)*gauss(length(cone)/3.711)*smoothstep(-.87,.37,len-length(glowShaft))*(.227+.677*column+.617*blade);
        }
        for(int i=0;i<4;i++){
            float3 lamp=g.lampP[i].xyz;
            float3 laser=normalize(float3(.14,.713,1.047));
            float glow=1.137;
            if(g.cue.x==8.)continue;
            float3 axis=g.lampD[i].xyz;
            if(wide>.5){
                // 分别积分两排灯的散射。七盏并排的窄灯把近处的束腰拉宽，远处光锥随海雾减弱。
                float3 lampTint=i<2?float3(.029,1.041,3.741):float3(.066,1.127,3.41);
                float cell=floor(7.*fract(phase.y*13.267+.193*float(i)))-3.;
                float3 emitter=lamp+float3(cell*.717,0.,0.);
                scatter+=seaBeam(world,tex,phase,eye,d,len,emitter,axis,lampTint,.063,51.31,1.341);
            }else{
                scatter+=beam(world,tex,phase,eye,d,len,lamp,axis,float3(.137,1.117,3.041),.174,41.,1.611);
            }
            float3 pool=lamp+axis*(lamp.y/max(.18,-axis.y));
            if(g.cue.x==7.){
                float3 toBulb=lamp-eye;
                float3 rel=toBulb-dot(d,toBulb)*d;
                float width=dot(rel,g.right.xyz);
                float height=dot(rel,g.up.xyz)-.094*width;
                float glow=gauss(length(float2(.283*width,.657*height)));
                float source=gauss(length(float2(.403*width,.907*height)));
                float3 turbulence=eye+min(len,120.41)*d+t*float3(11.413,23.17,4.13);
                float water=skyNoise(turbulence*.591,tex);
                float broken=.473+1.174*water;
                float reveal=smoothstep(-3.3,-.413,len-dot(d,toBulb));
                scatter+=(i<2?float3(.091,.943,8.719):float3(.071,1.166,5.743))*glow*reveal*(.746+.316*weather)*broken;
                scatter+=float3(1.337,4.216,5.471)*source*reveal*broken;
                // 光斑中心落在真实水线，水雾的颜色和飞沫含量随波峰迎风面变化。
                float3 qc=pool-eye;
                float3 dif=qc-dot(qc,d)*d;
                float u=dot(dif,g.right.xyz);
                float v=dot(dif,g.up.xyz)+u*.091;
                float crest=gauss(length(float2(u/13.881,v/3.186)));
                float front=smoothstep(-22.11,.941,len-length(qc));
                scatter+=float3(.001,.076,.136)*crest*front*broken;
                scatter+=haze(eye,d,len,pool,7.91,float3(.001,.091,.123))*(.373+.719*weather);
            }
            scatter+=haze(eye,d,len,lamp,g.cue.x==8.?3.081:4.16,laser*float3(.39,.863,3.336)*glow*rim*(wide>.5?.139:1.));
        }
    }
    if(g.cue.w==2.||g.cue.w==3.){
        float grit=.373+.627*irregular+.311*weather;
        float3 airLight=float3(.083,.092,.104)*(.593+.46*grit);
        float depth=smoothstep(20.,97.,len);
        float amt=(.009+.193*depth)*grit;
        if(g.cue.w==2.){
            float3 base=g.cart.xyz;
            float4 a=steam(eye,d,len,base+float3(-11.18,.511,-8.737),float3(3.741,3.176,1.967),.57,t,phase.y,tex);
            float4 b=steam(eye,d,len,base+float3(-11.286,.571,4.218),float3(.741,.823,.619),.473,1.141*t,phase.y,tex);
            float4 f=steam(eye,d,len,base+float3(-10.93,.681,15.631),float3(3.93,3.71,2.84),.714,t+.71,phase.y,tex);
            float4 r=steam(eye,d,len,base+float3(-11.341,.693,-8.823),float3(.413,.376,.276),.711,t*.732+5.786,phase.y,tex);
            c=c*a.w*b.w*f.w*r.w+a.xyz+b.xyz+f.xyz+r.xyz;
            float plume=smoothstep(.066,.381,saturate(1.-a.w*r.w));
            scatter+=haze(eye,d,len,base+float3(-11.3,.941,-9.131),1.67,float3(.237,.154,.063))*(.17+plume);
            // 束光束腰在闸门关闭线前。背后风雨透进来，室内的水汽沿竖向吊装井逐层聚集。
            float3 scud=(eye+min(len,53.)*d)*float3(.037,.046,.069)+float3(.11*t,-.171*t,.077*t);
            float cloud=eddies(scud,tex);
            float vertical=smoothstep(19.,42.,p.y);
            float thick=smoothstep(24.,79.,len)*(.46+.72*smoothstep(.311,.646,cloud));
            float right=smoothstep(.09,.61,d.z);
            airLight+=float3(.143,.197,.261)*vertical*thick;
            airLight+=float3(.166,.201,.197)*right*thick*(.441+.71*cloud);
            amt+=.017*thick*right;
            scatter+=haze(eye,d,len,float3(22.01,37.81,37.916),7.46,float3(.561,.494,.26));
            // 穿过已经打开的外侧门缝才能看见海雾，闸板本身截断雾的积分长度。
            if(len>171.){
                float3 sky=float3(.068,.192,.329);
                // 潮湿海风从天井的远端翻入，只有视线穿过门缝才看见明暗分开的底云。
                float3 layer=(eye+d*102.)*float3(.036,.073,.067)+float3(.231,-.211,-.077)*t;
                float billow=smoothstep(.346,.662,eddies(layer,tex));
                float light=smoothstep(.213,.761,eddies(1.891*shear(layer)+.637,tex));
                float body=.324+.929*billow+.691*light;
                c+=sky*pow(grit,2.43)*(.643+.237*g.cue.y)*body;
            }
            float bay=smoothstep(34.,71.,len)*saturate(.43+.63*d.z);
            airLight+=float3(.213,.219,.186)*bay;
            float burst=smoothstep(.794,.999,g.cue.y);
            for(int j=0;j<3;j++){
                float3 lamp=float3(13.108,64.811+1.471*j,-2.741);
                scatter+=haze(eye,d,len,lamp,5.716,float3(.013,.193,.431)*(.317+burst)*grit);
                float3 target=normalize(float3(-1.24,-.33,.04));
                scatter+=beam(world,tex,phase,eye,d,len,lamp,target,float3(.079,.237,.457),.083,42.,.441);
            }
            // 机库里同时有跟车蒸汽和固定在升降井上的冷凝气。摄影机上摇时，后者沿护膝外侧向上滑动。
            float fr=t*24.;
            float raise=smoothstep(293.,329.,fr);
            float top=smoothstep(326.,349.,fr);
            float crest=smoothstep(348.,355.,fr);
            float pass=gauss((fr-278.31)/21.361);
            float fog=skyNoise((eye+d*36.1)*float3(.213,.138,.177)+float3(.233,-.657,.336)*t,tex);
            float surface=smoothstep(13.7,25.,len)*(1.-smoothstep(35.,55.,len));
            float near=gauss((p.y-37.4)/10.841)*gauss((p.z-7.41)/9.37);
            float far=gauss((p.y-32.817)/14.771)*gauss((p.z-27.741)/19.36)*smoothstep(28.,53.,len);
            float smoke=.476+1.073*fog;
            float3 lift=base+float3(-11.551,.976,-8.081);
            float puff=gauss((fr-263.)/19.871)+.516*gauss((fr-209.)/7.216);
            float4 wind=steam(eye,d,len,lift,float3(.577,.517,.419),1.671,t*.637,phase.x,tex);
            c=c*mix(1.,wind.w,puff)+wind.xyz*puff;
            scatter+=float3(.071,.063,.053)*far*smoke*(.233+.491*pass+.423*raise);
            scatter+=float3(.017,.019,.026)*surface*near*smoke*(.161+.716*top+.891*crest);
            float3 ledge=float3(13.31,66.811,24.516);
            scatter+=haze(eye,d,len,ledge,6.617,float3(.941,.911,.577)*(.127+.374*raise));
            float3 halfLine=base+float3(-7.714,19.37,-8.11);
            float relief=gauss(length(cross(d,halfLine-eye))/4.61);
            scatter+=float3(.036,.028,.017)*relief*raise*smoothstep(24.,34.,len);
            float3 spindle=base+float3(-10.91,26.876,-2.187);
            float spindleDepth=dot(spindle-eye,d);
            float axial=gauss(length(cross(d,spindle-eye))/4.211);
            scatter+=float3(.176,.19,.216)*axial*smoke*crest*smoothstep(-4.61,1.13,len-spindleDepth);
            // 绿灯下的蒸汽从每一层检修台蒸起，横向穿过背光机械。靠出口的尘雾保留暖色。
            float3 bayGlass=float3(21.414,29.741,-1.137);
            for(int j=0;j<4;j++){
                float3 signal=bayGlass+float3(.141,.176+4.731*(j-1),-.247*j);
                scatter+=haze(eye,d,len,signal,.991,float3(.291,1.471,.687)*grit);
            }
            float shaftMask=gauss((p.z+8.172)/3.279)*smoothstep(19.,30.,p.y)*(1.-smoothstep(68.,77.,p.y));
            float outside=smoothstep(16.,31.,len)*smoothstep(3.1,19.,p.x);
            float rail=gauss((p.z+3.61)/1.341)*smoothstep(16.,33.,p.y);
            float well=gauss((p.z-24.141)/3.941)*gauss((p.y-39.113)/19.771);
            c*=1.-outside*(.173*well+.236*rail);
            c+=float3(.016,.033,.044)*grit*outside*shaftMask;
            float3 room=eye+min(len,61.271)*d;
            float height=smoothstep(22.,37.,room.y);
            float margin=gauss((room.z-26.21)/9.077);
            float wash=gauss((room.z-18.371)/6.91);
            float point=gauss((room.z-33.921)/7.711);
            float prism=gauss((room.z+14.276)/14.481);
            float3 collar=base+float3(-11.07,26.917,-.224);
            float3 sideLight=base+float3(-1.741,24.94,8.623);
            float3 hinge=base+float3(-9.114,10.691,-1.713);
            float spine=gauss(length(cross(d,hinge-eye))/3.171);
            float dull=smoothstep(343.,351.,fr);
            float pan=smoothstep(229.,268.,fr);
            float open=smoothstep(268.,316.,fr);
            // 远处检修尘向高处过渡成海雾。连通门外的强化灯光被右侧机架截住，保留暗色颈线。
            scatter+=float3(.116,.103,.083)*smoke*outside*(.186+.541*height)*(.213+.064*open)*(.639*margin+.317*point);
            scatter+=float3(.029,.033,.039)*smoke*outside*(.466+.814*height)*wash*(.287+.497*open);
            scatter+=float3(.011,.013,.016)*smoke*outside*prism*(.417+.811*height)*(.367+.479*open)*(1.-.77*dull);
            scatter+=haze(eye,d,len,collar,4.011,float3(.121,.093,.041)*dull);
            scatter+=haze(eye,d,len,sideLight,3.917,float3(.761,.697,.571)*(.17+.316*open));
            scatter+=float3(.009,.006,.004)*spine*smoke*pan*(1.-.736*dull);
            float3 toe=base+float3(-13.479,4.511,-4.611);
            scatter+=haze(eye,d,len,toe,3.311,float3(.039,.027,.019)*(.17+.661*pan));
            float3 lensCoat=eye+d*min(len,26.33);
            float layer=skyNoise(lensCoat*float3(.571,.631,.341)+float3(.827,-.671,.187)*t,tex);
            float veil=(.236+.878*layer)*smoothstep(8.31,17.61,len);
            float3 softEdge=float3(21.36,76.711,-22.34);
            float topLamp=gauss(length(cross(d,softEdge-eye))/13.37);
            scatter+=float3(.041,.069,.091)*topLamp*burst*veil;
            float3 crossBeam=float3(23.013,62.611,-5.724);
            scatter+=haze(eye,d,len,crossBeam,4.716,float3(.083,.576,1.21)*(.113+.414*raise));
            // 顶排防爆灯穿过冷凝雾。以格栅位置为起点累积局部散射，远处背光在较厚的蒸汽里变白。
            float upper=smoothstep(326.,343.,fr);
            float peak=gauss((fr-343.337)/6.381);
            float breakIn=gauss((fr-337.841)/11.471);
            float release=smoothstep(346.,354.,fr);
            float3 overheadCorner=float3(19.731,75.17,-13.171);
            float3 stageFace=float3(21.819,38.147,37.491);
            float3 stageTop=float3(19.616,67.773,37.317);
            scatter+=haze(eye,d,len,stageFace,7.379,float3(.294,.271,.131)*grit*(.216+.017*raise));
            scatter+=haze(eye,d,len,stageTop,6.167,float3(.319,.317,.216)*grit*(.19+.176*raise));
            float crown=gauss(length(cross(d,overheadCorner-eye))/4.476);
            float highKey=.176+.934*peak+.47*release;
            float window=smoothstep(46.,72.,len);
            scatter+=float3(.723,1.196,1.417)*crown*highKey*(.371+.627*fog)*window*upper;
            float3 corner=float3(19.781,73.239,-30.321);
            scatter+=haze(eye,d,len,corner,3.717,float3(.139,.376,.736)*(.097+.411*breakIn));
            float3 hingeEdge=mulPoint(bones[14],float3(-5.613,.77,-3.871));
            float torch=gauss(length(cross(d,hingeEdge-eye))/2.081);
            float bounce=smoothstep(17.,25.,len)*torch*upper;
            scatter+=float3(.073,.081,.114)*smoke*bounce;
            float wellEdge=gauss((room.z-24.347)/5.247);
            scatter+=float3(.071,.079,.089)*wellEdge*outside*smoke*(.21+.614*raise);
            // 从通海门外侧的第二块翼板溢出的体积光，上摇尾部被闪电从后方短暂击亮。
            float3 az=normalize(float3(.517,.431,.93));
            float3 mastAt=float3(23.473,65.31,44.11);
            float body=gauss(length(cross(d,mastAt-eye))/3.171);
            float3 backRoom=eye+d*min(76.,len);
            float rag=skyNoise(backRoom*float3(.311,.611,.326)+float3(1.083,-.517,-.31)*t,tex);
            float scallop=smoothstep(.291,.721,rag);
            float arch=smoothstep(335.,354.,fr);
            scatter+=beam(world,tex,phase,eye,d,len,mastAt,az,float3(.119,.351,.526)*(.116+.861*arch),.051,61.,.697);
            scatter+=float3(.077,.113,.147)*scallop*body*arch*window;
            scatter+=float3(.094,.112,.131)*upper*scallop*window*gauss((backRoom.y-79.61)/5.416);
            float3 form=base+float3(-13.897,3.341,-6.917);
            float3 seaRim=base+float3(-9.477,1.31,10.91);
            float3 footLeft=base+float3(-17.394,6.144,-12.471);
            scatter+=haze(eye,d,len,form,3.144,float3(.017,.019,.026)*(.091+.141*raise));
            scatter+=haze(eye,d,len,seaRim,4.611,float3(.137,.117,.061)*(.141+.31*raise));
            scatter+=haze(eye,d,len,footLeft,6.417,float3(.00071,.0017,.0019)*raise);
            float3 spot=float3(21.491,88.93,-9.247);
            scatter+=haze(eye,d,len,spot,10.17,float3(.571,1.367,1.917)*burst*grit);
            float3 above=float3(-7.19,42.,8.74);
            scatter+=haze(eye,d,len,above,8.14,float3(.119,.153,.279)*burst);
            // 上摇末尾顶排灯逐个越过压梁。以灯罩的世界坐标和遮挡深度控制眩光，不绘制屏幕贴片。
            float3 overhead=float3(21.45,87.61,-24.16);
            float3 to=overhead-eye;
            float broad=length(to-d*dot(d,to));
            float area=.941+.331*weather;
            for(int k=-2;k<=2;k++){
                float3 source=overhead+float3(0,0,5.61*k);
                scatter+=haze(eye,d,len,source,7.316,float3(1.571,2.071,2.311)*area*pow(burst,6.7));
            }
            scatter+=float3(.056,.119,.191)*burst*gauss(broad/16.87)*area;
            float3 knee=mulPoint(bones[14],float3(-5.211,-.237,.814));
            float3 lens=knee-eye;
            float radius=length(lens-d*dot(d,lens));
            float gate=smoothstep(.951,.995,g.cue.y);
            scatter+=float3(.731,1.637,4.87)*gauss(radius/.391)*gate;
            scatter+=float3(.046,.111,.347)*gauss(radius/1.414)*gate;
            scatter+=haze(eye,d,len,float3(11.93,61.44,34.63),7.83,float3(.217,.214,.149)*grit);
            float3 light=float3(14.214,49.83,37.317);
            scatter+=beam(world,tex,phase,eye,d,len,light,normalize(float3(-.091,-.143,.861)),float3(.127,.336,.761),.046,47.,.511);
        }else{
            if(g.cue.x==4.)for(int j=0;j<3;j++){
                float3 lamp=float3(24.574+1.741*j,96.099-1.646*j,10.664)+float3(-.689,0,.711);
                // 灯丝过曝的白芯很窄，外围的短波散射需要越过灯架边缘。
                scatter+=haze(eye,d,len,lamp,1.679,float3(.011,.689,3.371));
                float3 emitter=lamp-eye;
                float cone=length(emitter-d*dot(d,emitter));
                float halo=gauss(cone/1.17)*smoothstep(-24.1,-3.27,len-dot(d,emitter));
                float tight=gauss(cone/.454)*smoothstep(-3.2,-.59,len-dot(d,emitter));
                scatter+=float3(.001,.029,.087)*halo+float3(1.281,5.467,9.461)*tight;
            }
            if(g.cue.x==4.){
                float3 gateLamp=float3(g.cart.w-.595,76.123,23.097);
                float transmission=exposedGuide(24.*t);
                scatter+=haze(eye,d,len,gateLamp,1.014,float3(.079,1.057,3.38)*transmission);
                float3 shaft=gateLamp-eye;
                float3 across=shaft-d*dot(d,shaft);
                scatter+=float3(.369,2.691,6.181)*gauss(length(across)/.447)*smoothstep(-2.19,-.431,len-dot(d,shaft))*transmission;
                for(int n=0;n<2;++n)scatter+=haze(eye,d,len,gateLamp+float3(.079,-.549-1.457*n,-.394),.215,float3(1.176,.011,.017));
            }
            if(g.cue.x==4.){
                float pulse=gateSky(t*24.);
                // 热空气在屋脊积聚，接住海面反射和黄铜吊灯的侧光。门框截断远处雾层，头顶保留一小块明亮的负空间。
                float3 chamberRoof=eye+len*d;
                float roof=smoothstep(86.71,99.36,chamberRoof.y)*smoothstep(39.,63.,len);
                if(roof>.001){
                    float3 high=eye+d*min(57.319,.876*len);
                    float3 steam=high*float3(.209,.329,.227)-float3(1.614,-.663,.479)*t;
                    float plume=skyNoise(shear(steam),tex)*.644+skyNoise(shear(steam*3.41),tex)*.356;
                    float layer=.331+1.117*smoothstep(.291,.697,plume);
                    float shaft=smoothstep(37.,69.,len)*(1.-smoothstep(18.,28.,chamberRoof.x));
                    scatter+=float3(.033,.029,.028)*roof*layer*(.149+.571*shaft+.738*pulse)*(.563+1.361*gauss((chamberRoof.x+1.391)/5.439));
                }
                // 炉口边界用胸架的三维剖面确定，湿空气先在受热上升的一侧起雾，沿内圈形成非均匀的橙色散射。
                float3 motor=(float4(chamberRoof-bones[0][3].xyz,0.)*bones[0]).xyz;
                float2 fan=motor.xy+float2(0.,.614+.102*(motor.z-7.071));
                float radius=length(fan);
                float guard=smoothstep(6.771,7.177,motor.z)*(1.-smoothstep(9.17,9.39,motor.z));
                float exposed=(1.-smoothstep(2.384,2.866,radius))*guard;
                float strong=smoothstep(.027,1.372,fan.y)*smoothstep(-1.674,1.411,fan.x)*(.241+.746*smoothstep(376.,393.,t*24.));
                float steam=skyNoise(motor*float3(1.513,1.211,.776)-float3(.116,1.347,.541)*t,tex);
                float vapor=(.371+.991*steam)*exposed;
                scatter+=float3(.077,.023,.007)*vapor*(.077+1.261*strong+2.711*pulse);
                scatter+=float3(.019,.016,.014)*vapor*(1.-smoothstep(-2.019,.26,fan.y));
                float valve=gauss(length(fan-float2(.51,1.416))/1.219);
                scatter+=float3(.317,.081,.007)*vapor*valve*(.116+1.091*smoothstep(377.,393.,t*24.));
                float eave=gauss((fan.y-2.614)/2.177)*gauss((fan.x-3.373)/2.734)*gauss((motor.z-7.873)/2.061);
                float oblique=gauss((fan.y-1.713)/1.867)*gauss((fan.x+2.511)/1.317)*gauss((motor.z-8.973)/1.991);
                scatter+=float3(.148,.546,.919)*eave*(.61*pulse+.142*smoothstep(378.,389.,t*24.))*(1.-.987*exposed);
                scatter+=float3(.011,.014,.018)*oblique*steam;
                // 重闸内侧的导轨迎向回闪方向，先在立边形成一条狭长的青蓝反光。
                if(pulse>.0001){
                    float3 jaw=(float4(chamberRoof-bones[39][3].xyz,0.)*bones[39]).xyz;
                    float track=gauss((jaw.x+1.317)/1.567)*gauss((jaw.z-25.17)/2.791);
                    float gate=gauss((jaw.z-24.716)/1.211)*(1.-smoothstep(-4.3,-1.1,jaw.x));
                    float3 rain=chamberRoof*float3(.766,.129,.376)+t*float3(.174,1.337,-.618);
                    float gust=.541+.839*skyNoise(shear(rain),tex);
                    scatter+=float3(.014,.041,.077)*track*pulse*gust;
                    scatter+=float3(.039,.038,.042)*gate*pulse*gust;
                }
                // 炉罩内沿返起一束暖光，视线错开后被外框截断。冷白回闪在水汽更厚的上半圈托起橘红余辉。
                float3 lens=g.core.xyz-eye;
                float hit=dot(d,lens);
                float3 lateral=hit*d-lens;
                float rotor=gauss(length(lateral-float3(-.641,.47,-.381))/1.477);
                float seal=smoothstep(-1.29,.096,len-hit);
                float drift=gauss(length(lateral-float3(-.261,1.041,.164))/2.18);
                scatter+=float3(.019,.003,.001)*rotor*seal*(.79+.671*pulse);
                scatter+=float3(.056,.013,.001)*drift*seal*(.141+1.96*pulse+1.171*smoothstep(383.,394.,t*24.));
                if(pulse>.0001){
                    // 回闪透过两翼间的海雾。用灯杯、门板的遮挡和纵深调制水汽亮度。
                    float3 q=eye+d*min(len*.847,34.19);
                    float3 eddy=q*float3(.48,.21,.41)-t*float3(.71,-1.39,.781);
                    float plume=skyNoise(eddy,tex)*.514+skyNoise(shear(eddy)*2.71,tex)*.293+skyNoise(eddy*5.73,tex)*.193;
                    float patch=smoothstep(.312,.729,plume);
                    float range=smoothstep(19.,81.,len);
                    float gleam=gauss(length((g.mask.xyz-eye)-d*dot(g.mask.xyz-eye,d))/14.83);
                    float3 span=marker(bones,1,3)-eye;
                    float shoulder=gauss(length(span-d*dot(span,d))/12.006);
                    float humidity=(.514+.909*patch)*(.397+.413*range);
                    scatter+=float3(.034,.047,.057)*pulse*humidity;
                    scatter+=float3(.049,.154,.273)*shoulder*pulse*(.26+.731*patch);
                    scatter+=float3(.041,.047,.063)*gleam*pulse*humidity;
                    // 蓝色工作灯照亮炉口边和肩盖的雨雾，门板外侧只接收来自海面的散射。
                    float3 shell=g.core.xyz+float3(4.067,.921,-.731)-eye;
                    float3 elbow=g.anchor.xyz+float3(-10.147,6.86,4.179)-eye;
                    float3 side=g.anchor.xyz+float3(-15.06,.33,9.264)-eye;
                    float plenum=gauss(length(shell-d*dot(shell,d))/5.04)*smoothstep(31.,52.,len);
                    float upper=gauss(length(elbow-d*dot(elbow,d))/3.461)*smoothstep(34.,43.,len);
                    float wall=gauss(length((side-d*dot(side,d))*float3(1.,.174,1.))/1.841);
                    float3 lens=g.core.xyz-eye;
                    float chamber=gauss(length(lens-d*dot(d,lens))/2.971);
                    float moisture=(.41+.89*patch)*pulse*(1.-.921*chamber);
                    scatter*=1.-.914*chamber*saturate(pulse);
                    scatter+=float3(.091,.013,.009)*pulse*chamber*smoothstep(31.,42.,len);
                    float3 port=g.anchor.xyz+float3(-18.61,.79,9.251)-eye;
                    float sideMist=gauss(length((port-d*dot(port,d))*float3(.476,.118,.347))/3.741);
                    scatter+=float3(.017,.027,.034)*sideMist*pulse*(.31+.974*patch);
                    float3 runner=g.anchor.xyz+float3(1.891,-7.647,4.441)-eye;
                    float aft=gauss(length(runner-d*dot(runner,d))/6.741);
                    scatter+=float3(.117,.261,.446)*aft*moisture*smoothstep(29.,49.,len);
                    scatter+=float3(.023,.086,.27)*moisture*(plenum+upper*.137);
                    scatter+=float3(.009,.091,.171)*wall*moisture;
                    for(int j=0;j<3;j++){
                        float3 lamp=float3(23.885+1.741*j,96.099-1.646*j,11.375);
                        // 近侧的水汽同样能被回闪照亮，较远的灯架遮挡不会在整层雾上形成直线断口。
                        float3 line=lamp-eye;
                        float range=dot(line,d);
                        float radial=length(line-d*range);
                        float fade=smoothstep(.579,.947,len/max(1.,range));
                        float3 air=eye+d*min(len*.773,range-12.);
                        float veil=skyNoise(shear(air*float3(.67,.314,.76))-float3(1.517,-2.147,.631)*t,tex);
                        scatter+=float3(.011,.327,1.131)*pulse*exp(-.554*radial)*fade*(.417+1.163*veil);
                    }
                }
            }
            float arc=g.cue.x==5.?1.:0.;
            for(int j=0;j<2;j++){
                float3 chest=marker(bones,j,0);
                float3 warm=float3(1.08,.964,.671);
                scatter+=haze(eye,d,len,chest,arc>.1?.666:.841,warm*(.226+.291*arc)*(arc>.1&&j==1?.37:1.));
            }
            float3 left=marker(bones,1,3);
            float3 axis=normalize(arc>.1?float3(.076,.214,1.):float3(-.181,.116+.014*g.cue.y,1.));
            if(arc>.1)scatter+=beam(world,tex,phase,eye,d,len,left,axis,float3(.334,.376,.317),.138,76.,.29);
            else{
                float3 p=eye+d*min(len*.831,49.87);
                float veil=skyNoise(p*float3(.517,1.271,.983)-t*float3(1.621,-2.017,.971),tex);
                float3 path=seaBeam(world,tex,phase,eye,d,len,left,axis,float3(.421,.829,1.211),.126,89.,.404);
                float3 throwRay=left-eye;
                float beamLength=length(throwRay-d*dot(d,throwRay));
                float ramp=smoothstep(2.627,14.279,beamLength);
                scatter+=path*(.417+.846*veil)*(.381+1.146*ramp);
                // 门外远端露出的海雾带有风剪，灯光在飘离光轴后迅速消失。
                if(ramp>.004){
                    float broad=shaft(eye,d,len,left,axis,.164,68.,.457);
                    float3 w=p*float3(.967,.219,.117)+t*float3(2.371,1.583,-1.191);
                    float curl=smoothstep(.214,.747,.447*veil+.553*skyNoise(shear(w),tex));
                    scatter+=float3(.213,.482,.827)*broad*ramp*(.374+1.231*curl);
                }
            }
            scatter+=haze(eye,d,len,left,arc>.1?.929:1.117,float3(1.017,1.068,.978)*(arc>.1?.589:.619));
            if(arc>.1){
                float f=24.*t;
                float pulse=smoothstep(395.4,401.6,f);
                float entrance=pulse*(1.-smoothstep(412.,436.,f));
                float peak=gauss((f-433.)*.063);
                float cross=gauss((f-418.)*.067);
                float pulseEnd=smoothstep(442.,475.,f);
                // 让灯罩在水汽中各自起晕。用依附在甲板上的离散积分近似矩形发光面，阴影由实际装甲遮挡。
                float3 cover=marker(bones,0,0);
                for(int j=-2;j<=2;j++){
                    float3 emitter=cover+mulAxis(bones[0],normalize(float3(.971,-.233,.191)))*(.333*float(j));
                    float power=.12+.291*entrance+.524*smoothstep(410.,431.,f)+.664*pulseEnd;
                    scatter+=haze(eye,d,len,emitter,.407,float3(1.067,1.04,.91)*power);
                }
                float3 upper=mulPoint(bones[0],float3(-4.163,4.349,7.237));
                float3 cooler=mulPoint(bones[0],float3(-3.731,3.895,7.783));
                // 狭长侧灯穿出检修孔后被门外飞沫拉散，到尾部还会扫到弧形钢板。
                float3 lip=mulPoint(bones[0],float3(-4.732,3.99,7.471));
                float3 bar=mulPoint(bones[0],float3(-6.883,3.121,6.841));
                scatter+=haze(eye,d,len,lip,1.676,float3(.094,.117,.176)*(.173+.811*pulseEnd));
                scatter+=haze(eye,d,len,bar,2.171,float3(.019,.066,.129)*(.066+.841*peak+1.34*pulseEnd));
                float bright=.242-.143*smoothstep(398.,409.,f)+.037*peak+.06*pulseEnd;
                scatter+=haze(eye,d,len,upper,.284,float3(4.361,3.97,3.041)*bright);
                scatter+=beam(world,tex,phase,eye,d,len,cooler,normalize(float3(.93,-.287,.469)),float3(1.637,2.961,3.817)*bright,.207,3.83,.228);
                float3 seam=mulPoint(bones[0],float3(-.707,2.948,8.512));
                scatter+=haze(eye,d,len,seam,.123,float3(2.611,2.476,1.576));
                float3 right=mulPoint(bones[0],float3(6.036,4.507,7.079));
                float3 tint=float3(.974,1.038,.756);
                float3 aim=normalize(float3(.23,.137,.971));
                scatter+=haze(eye,d,len,right,.673,tint*1.29);
                scatter+=haze(eye,d,len,right,.514,float3(4.931,5.014,3.41));
                scatter+=beam(world,tex,phase,eye,d,len,right,aim,tint*.136,.169,19.,.257);
                // 风暴中第一抹明光穿过门叶，容积雾与机架上的三联灯一起掠过镜头左侧。
                float3 work=g.cart.xyz+float3(-4.901,68.144,-1.688);
                float3 rear=normalize(float3(-.583,-.327,.89));
                scatter+=haze(eye,d,len,work,1.317,float3(1.141,1.174,.843)*(.217+pulse)*(.381-.253*pulseEnd)*(.561+.481*entrance));
                scatter+=haze(eye,d,len,work,.693,float3(3.337,3.567,3.014)*(.246+pulse)*(.536-.311*pulseEnd)*(.514+.49*entrance));
                scatter+=beam(world,tex,phase,eye,d,len,work,rear,float3(1.31,1.497,1.31)*pulse*(.57-.193*pulseEnd),.141,13.,.421);
                float3 sky=work+float3(-2.916,3.13,1.221);
                // 检修井侧面有一道狭窄的暖边。雾中只留下镶边发光，压住顶棚的直射。
                float3 joint=mulPoint(bones[0],float3(-3.317,10.271,-3.071));
                for(int k=-2;k<=2;k++){
                    scatter+=haze(eye,d,len,joint+float3(0,.971*k,0),.637,float3(.24,.116,.033)*(.341+.311*peak));
                }
                float3 edge=mulPoint(bones[1],float3(.357,1.721,3.117));
                scatter+=haze(eye,d,len,edge,.439,float3(.417,.463,.631)*(.411+.837*entrance));
                float3 kicker=mulPoint(bones[0],float3(-8.07,5.927,5.831));
                scatter+=haze(eye,d,len,kicker,1.119,float3(.817,1.137,1.429)*(.347*entrance+.019+.671*peak));
                float3 shaftStart=work+float3(-1.347,2.83,1.771);
                scatter+=haze(eye,d,len,shaftStart,2.97,float3(.041,.976,2.233)*entrance*.171);
                scatter+=haze(eye,d,len,sky,3.841,float3(.136,.941,1.478)*entrance*.513);
                float3 source=work+float3(1.51,3.37,2.411);
                scatter+=haze(eye,d,len,source,4.019,float3(.027,.217,.457)*entrance);
                float3 fog=eye+d*min(len*.731,18.744);
                float ceiling=gauss((uv.x-.913)/.191)*gauss((uv.y-.211)/.217)*smoothstep(21.,39.,len);
                float cloud=skyNoise(fog*float3(.784,1.29,.613)+float3(-.357,.177,.036)*t,tex);
                float band=.251+.881*smoothstep(.297,.746,cloud);
                // 厂门边的冷凝雾跨过前景肩罩，门外的冷光从右侧补入，在后方吊轨前形成较暖的雾带。
                float draft=gauss((f-402.76)/6.716);
                float damp=smoothstep(12.73,25.17,len);
                float steamLight=(.317+.783*band)*(.047+1.159*draft);
                scatter+=float3(.054,.041,.021)*ceiling*(.416+.736*band);
                scatter+=float3(.016,.027,.029)*steamLight*(.483+.583*damp);
                scatter+=float3(.009,.025,.044)*damp*band*gauss((f-469.2)/7.43);
                // 远肩的舷灯背后可见吊顶检修口。薄雾有层次地卷进画面，阴影仍由三维支架截断。
                float3 over=mulPoint(bones[0],float3(8.781,10.191,.037));
                float3 hanger=mulPoint(bones[0],float3(11.217,11.343,1.231));
                float3 guard=mulPoint(bones[0],float3(-.977,2.277,8.817));
                float3 flood=mulPoint(bones[0],float3(3.13,3.71,8.131));
                scatter+=haze(eye,d,len,over,4.411,float3(.047,.043,.029)*(.341+.896*cloud));
                scatter+=haze(eye,d,len,hanger,2.913,float3(.061,.053,.041)*(.937+band*.237));
                scatter+=haze(eye,d,len,guard,1.714,float3(.28,.737,1.171)*(.017+.111*cross));
                scatter+=haze(eye,d,len,flood,1.71,float3(.147,.311,.726)*(.004+.137*cross));
                float3 fogPattern=fog*float3(.673,2.713,.691)-float3(1.66,.019,.71)*t;
                float grit=skyNoise(fogPattern,tex)*.617+.281*skyNoise(shear(fogPattern)*2.67,tex)+.102*skyNoise(fogPattern*8.14,tex);
                float eddy=smoothstep(.329,.697,grit);
                float patch=gauss((uv.x-.61)*1.78)*gauss((uv.y-.619)*9.11);
                scatter+=float3(.041,.057,.064)*(.217+eddy)*patch*(.163+.201*pulseEnd+.376*entrance);
                float flareSide=gauss((uv.x-1.471)*2.541)*gauss((uv.y-.61)*1.67);
                scatter+=float3(.046,.211,.461)*pulse*band*flareSide*(1.31*entrance+.561);
                float plume=gauss(uv.x*.41+uv.y*3.611-2.617)*gauss(uv.x*2.91-2.536);
                scatter+=float3(.017,.047,.082)*entrance*band*smoothstep(16.,32.,len)*(.183+1.317*plume);
                float wake=skyNoise(fog*float3(.679,2.73,.931)+float3(-.883,.074,.396)*t,tex);
                scatter+=float3(.077,.119,.164)*plume*(.337+.011*cross+.219*peak)*smoothstep(.31,.67,wake)*smoothstep(17.,28.,len);
                scatter+=float3(.057,.064,.057)*(.811+.491*peak+.093*cross+.116*entrance)*band*smoothstep(23.,51.,len);
                // 弧光贴着车顶向前推进。光束因平台振动扫到近侧肩甲，雾受钢板遮挡。
                float3 cheek=mulPoint(bones[1],float3(-2.21,-.76,1.91));
                // 横移的检修灯透过胸前水汽时，先照到快锁，然后越过徽记，在钢板接缝处逐渐熄灭。
                float sweep=gauss((f-441.911)/10.796);
                float3 surfaceFog=mulPoint(bones[0],float3(-4.143+.084*(f-439.),2.964,7.931));
                float3 nearCap=mulPoint(bones[0],float3(-7.96,4.764,6.493));
                float3 bottom=mulPoint(bones[0],float3(-2.614,.973,8.213));
                float3 rimEdge=mulPoint(bones[0],float3(3.227,6.647,6.261));
                float3 halo=mulPoint(bones[0],float3(-5.997,1.047,8.073));
                float3 lift=mulPoint(bones[0],float3(5.991,2.944,7.659));
                scatter+=haze(eye,d,len,surfaceFog,2.157,float3(.036,.129,.253)*sweep*(.373+1.114*eddy));
                scatter+=haze(eye,d,len,nearCap,1.476,float3(.009,.037,.063)*sweep*(.631+.816*band));
                scatter+=haze(eye,d,len,bottom,1.716,float3(.021,.127,.287)*sweep*(.571+.816*eddy));
                scatter+=haze(eye,d,len,rimEdge,1.137,float3(.527,.31,.196)*(.176+.557*peak+.416*pulseEnd)*(.614+.936*band));
                scatter+=haze(eye,d,len,halo,2.987,float3(.097,.161,.223)*pulseEnd*(.411+.531*band));
                scatter+=haze(eye,d,len,lift,2.31,float3(.013,.219,.477)*entrance*(.519+.776*band));
                float3 jaw=mulPoint(bones[1],float3(-.759,-1.41,2.717));
                float3 rail=mulPoint(bones[0],float3(-6.73,5.38,6.63));
                float3 vent=mulPoint(bones[0],float3(-1.44,1.94,7.19));
                float ray=gauss((f-412.237)/12.317);
                scatter+=haze(eye,d,len,cheek,1.017,float3(.194,.109,.074)*(.611+.79*band));
                scatter+=haze(eye,d,len,jaw,.937,float3(.047,.139,.347)*(.11+.871*entrance));
                scatter+=haze(eye,d,len,rail,1.427,float3(.093,.141,.177)*(.127+.437*peak));
                scatter+=haze(eye,d,len,vent,3.871,float3(.116,.353,.616)*(.017+.411*ray)*(.537+.71*band));
                // 云间回闪的漫射光在门洞处最强，越过机甲面罩时只留下湿边上的微光。
                float breaker=canopySky(f);
                if(breaker>.0001){
                    float3 splash=g.anchor.xyz+float3(7.11,4.813,5.97);
                    float3 guide=g.mask.xyz+float3(.86,-.76,1.616);
                    float3 V=splash-eye,B=guide-eye;
                    float low=gauss(length(d*dot(d,V)-V)/8.814);
                    float high=gauss(length(d*dot(d,B)-B)/5.47);
                    float halo=gauss((uv.x-.827)/.361)*(.11+.89*smoothstep(16.17,31.97,len));
                    // 肩翼边上的细液滴接受集中照明，沿上方灯口形成有方向的反光。
                    float3 blade=marker(bones,1,3)-eye;
                    float3 ridgeV=mulPoint(bones[65],float3(11.971,14.541,.893))-eye;
                    float3 ab=blade-ridgeV;
                    float3 xb=ridgeV-dot(d,ridgeV)*d;
                    float3 vv=ab-dot(d,ab)*d;
                    float beamT=saturate(-dot(xb,vv)/max(.00013,dot(vv,vv)));
                    float3 beamPoint=ridgeV+ab*beamT;
                    float glint=gauss(length(beamPoint-d*dot(d,beamPoint))/.143);
                    scatter+=float3(.39,.623,.81)*glint*.649*breaker*(.731+.43*eddy);
                    float hazeBand=(.23+.437*band+.561*eddy)*(.64+.273*eddy);
                    scatter+=float3(.031,.051,.109)*breaker*hazeBand*(1.33*halo+.657*low+.574*high);
                    scatter+=float3(.071,.119,.196)*breaker*low*(.291+eddy)*smoothstep(17.,23.81,len);
                }
                // 前组边沿反射出蓝色检修灯的一部分弧面。蓝光在最近焦点外形成柔和光斑。
                float2 off=(uv-float2(1.154-.014*cross,1.361-.025*entrance))*float2(1.77778,1.);
                float distance=length(off*float2(.976,1.014));
                float ridge=.019*fb(off*23.71+1.24*t);
                float flare=1.-smoothstep(.454,.576,distance-ridge);
                float glint=gauss((distance-.513)*26.);
                scatter+=float3(.296,1.396,3.374)*(flare+.171*glint)*pulse*(2.017+2.166*entrance+.661*cross-.263*pulseEnd)*band;
                scatter+=float3(.024,.152,.324)*gauss((distance-.501)*8.01)*pulse;
            }else{
                // 闸口飘进来的细雨只在扫到的光束里亮起。
                // 在门外分四个纵深层采样被光锥截住的水滴。每层固定在世界坐标，
                // 水滴受同一股侧风吹落。曝光期间的位移由子帧积分，落到门板后方的粒子被深度裁掉。
                float loom=shaft(eye,d,len,left,axis,.203,81.,.611);
                if(loom>.000031){
                    float3 n=normalize(float3(.91,0,-.413));
                    float3 u=float3(-n.z,0,n.x);
                    float edge=dot(d,n);
                    float density=0.;
                    for(int k=0;k<4;k++){
                        float z=(7.116-3.247*float(k)-dot(eye,n))/max(.117,edge);
                        if(z>=len)continue;
                        float3 loc=eye+z*d;
                        float along=dot(loc-left,axis);
                        float radius=.713+.182*max(along,0.);
                        float3 diff=loc-left-along*axis;
                        float power=exp(-1.13*dot(diff,diff)/(radius*radius))*smoothstep(-.439,1.31,along);
                        if(power<.003)continue;
                        float2 drift=float2(dot(loc,u),loc.y);
                        drift+=t*float2(6.49+1.246*k,11.74+1.073*k);
                        float2 grid=(drift+float2(84.173,42.172)*k)*float2(4.37,3.197);
                        uint2 cell=uint2(floor(grid)+4096.);
                        float2 drop=fract(grid)-(.17+.66*float2(hash2(cell),hash2(cell+41737u)));
                        float radiusScale=hash2(cell+914857u);
                        float shine=exp(-dot(drop,drop)*(139.+134.*radiusScale));
                        density+=power*shine*radiusScale*radiusScale;
                    }
                    float3 q=eye+d*min(len,dot(left-eye,d)*.911);
                    float gust=smoothstep(.31,.67,skyNoise(q*float3(1.636,1.12,1.787)+float3(1.416,3.19,-1.371)*t,tex));
                    scatter+=float3(.379,.657,.879)*((.213+.627*gust)*loom+3.894*density);
                }
            }
            // 雨幕被吊顶和机体切开，回闪期间细滴会突然显形。
            if(g.cue.x==4.||g.cue.x==5.){
                bool mid=g.cue.x==4.;
                float flash=mid?gateSky(24.*t):canopySky(24.*t);
                if(flash>.00013){
                    float focus=mid?54.:19.47;
                    float3 aim=mid?float3(-2.49,5.71,4.631):float3(-1.3,7.376,5.334);
                    float dist=bayCurtain(eye,d,len,t,g.anchor.xyz+aim,focus,mid?.116:.019,tex);
                    float bright=mid?.507+.611*(1.-smoothstep(.012,.76,uv.x)):.137+.97*smoothstep(.142,.71,uv.x);
                    float3 density=mid?float3(.831,1.013,1.086):float3(.706,1.133,1.649);
                    // 海侧回击照到的是横穿门缝的雨幕。第一次照穿全帘，第二次只在亮顶短暂露出。
                    float shutter=gauss((24.*t-410.184)/.759)+.699*gauss((24.*t-422.02)/.631);
                    float aperture=.079*smoothstep(.211,.694,uv.y)+.471*shutter;
                    scatter+=density*dist*flash*bright*(mid?.293:aperture);
                }
            }
            airLight+=float3(.132,.096,.086)*smoothstep(12.,81.,len);
            amt*=.81;
        }
        if(g.cue.w==2.){
            float end=smoothstep(.613,1.,g.cue.y);
            // 外门缝隙由窄变宽，只有下方可见海的方向透出蓝白色电光。
            float flashShed=shedSky(t*24.);
            float3 q=eye+min(len,116.)*d;
            float moisture=eddies(q*float3(.071,.096,.056)-float3(.571,-.317,.181)*t,tex);
            float scum=smoothstep(.296,.749,moisture);
            float gap=smoothstep(76.,151.,len)*smoothstep(.027,.431,d.z);
            float angle=smoothstep(-.18,.639,d.z);
            float flicker=.31*gauss((t*24.-230.071)/2.481)+.457*gauss((t*24.-243.16)/2.731);
            scatter+=float3(.013,.041,.087)*gap*(.041+1.551*scum)*smoothstep(.116,.54,g.cue.y);
            scatter+=float3(.093,.531,1.443)*gap*(.143+1.857*scum)*flashShed;
            scatter+=float3(.084,.157,.199)*flashShed*angle*smoothstep(34.,73.,len)*(.317+.99*scum);
            scatter+=float3(.081,.027,.011)*flicker*gauss((len-31.16)/17.671)*(.41+.847*scum);
            // 雷光先照外海再打到钢窗上，窗格和后方的门徽遮住冷光。
            float ocean=gauss((t*24.-335.641)/13.817);
            float returnSky=gauss((t*24.-352.81)/3.241);
            scatter+=float3(.016,.051,.081)*gap*ocean*(.381+.811*scum);
            scatter*=1.-.279*gap*returnSky;
            float3 skyDirection=normalize(float3(.398,.256,.921));
            c+=float3(.007,.026,.044)*end*pow(saturate(dot(d,skyDirection)),8.)*grit;
            float3 rimLight=float3(29.315,68.171,46.49);
            scatter+=beam(world,tex,phase,eye,d,len,rimLight,normalize(float3(.226,-.072,1.)),float3(.319,.666,1.31),.076,123.,.617);
        }
        c=mix(c,airLight,amt);
        dst.write(float4(c+scatter,1),id);
        return;
    }
    // 低空浪雾有独立流向，沿水线滚动；远处的雨脚让地平线自然消隐。
    float hazeAmt=0.;
    for(int i=0;i<15;i++){
        float q=(i+.261+hash2(id)*.57)/15.;
        float l=mix(.4,min(len,239.),q*q);
        float3 pos=eye+d*l;
        float y=exp(-max(0.,pos.y)*.106);
        float3 a=pos*float3(.041,.212,.035)-float3(t*.349,.056*t,t*.042);
        float plume=skyNoise(a,tex)*.63+skyNoise(a*2.291,tex)*.261+skyNoise(a*4.66,tex)*.109;
        hazeAmt+=y*max(0.,plume-.316)*2.*q;
    }
    if(g.cue.x==14.){
        float rise=smoothstep(1187.,1211.,t*24.);
        // 背后乌云的透光边缘很窄，在肩灯熄入雨幕处仍留出微弱的银线。
        float3 pivot=g.anchor.xyz;
        float high=pow(saturate(dot(d,normalize(float3(-.41,.181,1.)))),11.);
        float density=skyNoise(float3(13.4*d.x-1.291*t,29.161*d.y+1.91*d.z,3.13),tex);
        float film=smoothstep(.31,.738,.527*weather+.313*irregular+.267*density);
        float fill=smoothstep(distance(pivot,eye)+2.,distance(pivot,eye)+74.,len);
        float rim=gauss((d.y-.161)/.126);
        scatter+=float3(.029,.041,.063)*high*rise*fill*rim*film*(.126+.713*density);
    }
    float seaMist=saturate(hazeAmt*min(len,239.)*(g.cue.x==14.?.000339:.000581));
    float3 blue=float3(.023,.063,.097)*(1.+g.sun.w*2.617);
    c=mix(c,blue*(.62+.67*irregular),seaMist);
    float farMist=smoothstep(123.,739.,len)*exp(-sq(d.y*12.2));
    if(g.cue.x==12.){
        // 海天相接处是被两层低云割开的闪电余光，只有无遮挡的方向才能看到远处通透的蓝色。
        float frame=24.*t;
        float pulse=.473*gauss((frame-847.)/11.071)+gauss((frame-889.)/6.641)+.94*gauss((frame-911.)/8.731)+.377*gauss((frame-929.)/12.17);
        float shine=smoothstep(31.,77.,len);
        float glare=gauss((d.y-.036)/.091);
        float gust=skyNoise(float3(d.x*9.3-.961*t,d.y*34.673,d.z*4.74),tex);
        float cool=skyNoise(float3(d.x*17.729-1.417*t,d.y*49.713,d.z*7.137)+.743*gust,tex);
        float seam=smoothstep(.21,.711,.671*gust+.471*cool-.147*weather);
        float3 sunLight=float3(.047,.211,.677)*(.316+.771*pulse)*(.117+1.911*seam);
        scatter+=sunLight*shine*(.14+.94*glare);
        farMist*=1.-.717*shine;
    }
    if(g.cue.w==6.&&p.z< -511.&&len<1099.){
        farMist*=.146;
        float3 gate=float3(-77.24,82.73,-711.);
        float3 path=gate-eye;
        float rad=length(path-d*dot(d,path));
        scatter+=float3(.029,.037,.033)*gauss(rad/53.1);
        for(int s=-1;s<2;s+=2){
            float3 nav=gate+float3(32.8*s,34.731,13.);
            scatter+=haze(eye,d,len,nav,13.73,float3(.369,.791,1.061));
            if(s<0){
                float3 head=gate+float3(-32.8,34.731,13.);
                float3 link=normalize(float3(-.87,-.417,1.41));
                scatter+=beam(world,tex,phase,eye,d,len,head,link,float3(.169,.646,.997),.04,87.,.136);
                scatter+=haze(eye,d,len,head,5.731,float3(1.714,2.527,2.471));
            }
        }
    }
    c=mix(c,blue*(.54+.45*irregular),.895*farMist);
    float4 spray=integrateSpray(earlier,later,tex,eye,d,len,g,fract(hash2(id)+g.fx.z),bones);
    if(g.cue.x==8.){
        // 灯心、椭圆散射、横向眩光与湿镜片上的纵向星芒有共同的投影中心。
        float f=t*24.;
        float3 axis=g.lampP[0].xyz-eye;
        float3 normal=axis/max(.01,dot(axis,g.fwd.xyz));
        float3 screen=d/dot(d,g.fwd.xyz)-normal;
        float2 coord=float2(dot(screen,g.right.xyz),-dot(screen,g.up.xyz))*length(axis);
        float x=coord.x+.166*coord.y;
        float y=coord.y-.158*coord.x;
        float gate=1.-smoothstep(578.94,581.014,f);
        float iris=gauss((x+.163)/2.731)*gauss((y+.041)/1.473);
        float crest=gauss(x/5.347)*gauss(y/3.274);
        float spark=gauss(x/12.641)*gauss(y/2.81);
        float ghost=gauss((x+.163*y)/1.786)*gauss(y/11.77);
        float vane=gauss((x-.257*y)/1.824)*gauss((y-2.174)/7.763);
        float spike=gauss((y+.24*x)/1.634)*gauss((x+6.017)/11.147);
        float diff=gauss((x+6.913)/11.751)*gauss((y-.413)/4.417);
        float speckle=.79+.26*weather+.171*irregular;
        float3 beam=float3(8.617,9.111,9.914)*iris;
        float hotspot=gauss((x+.191*y)/1.341)*gauss((y-.341)/.997);
        beam+=float3(13.713,17.141,21.71)*hotspot;
        beam+=float3(.014,.816,2.013)*crest;
        beam+=float3(.001,.263,.881)*spark;
        beam+=float3(.001,.041,1.019)*diff;
        beam+=float3(.001,.11,1.517)*ghost;
        beam+=float3(.001,.136,.633)*vane+float3(.001,.112,.871)*spike;
        beam+=float3(.003,.181,.463)*gauss((x+4.157)/9.661)*gauss((y+.176)/1.11);
        beam*=speckle*(.884+.311*g.sun.w);
        float glint=gauss((y+.19*x)/2.137)*gauss((x-.494)/13.647);
        beam+=float3(.001,.091,.757)*glint;
        c*=mix(float3(.981,1.077,.826),float3(.713,.744,.604),smoothstep(13.,59.,len));
        scatter*=float3(.137,.195,.213);
        // 水珠附着在镜片上，把海侧引导灯拉成不对称的光芒。亮度变化来自角度和水膜厚度。
        float2 path=float2(x+.816*t,y+3.641*t);
        float coarse=fb(path*float2(.471,.219));
        float split=fb(path*float2(.374,1.016)+1.391*coarse);
        float lensMist=fb(path*float2(2.041,1.629)+float2(split,coarse)*.713);
        float irisFilm=smoothstep(.283,.711,.397*coarse+.383*split+.22*lensMist);
        float flare=gauss((x-2.447)/1.183)*gauss((y+1.231)/12.74);
        float leftFleck=gauss((x+7.13)/3.961)*gauss((y+1.219)/3.93);
        beam*=float3(.317,.621,.831)*(.517+.616*irisFilm);
        float shutter=gauss((x-5.31)/5.317)*gauss((y-4.91)/4.711);
        beam*=1.-.361*shutter;
        beam+=float3(.003,.037,.671)*gauss((y+.951)/2.391)*gauss((x+6.77)/10.71)*(.37+irisFilm);
        beam+=float3(.041,.316,1.713)*flare*(.193+1.34*irisFilm);
        beam+=float3(.004,.081,.517)*leftFleck*(.227+1.717*irisFilm);
        beam+=float3(.17,.641,.961)*gauss((x+.641)/4.31)*gauss((y-.36)/1.917);
        scatter+=beam*gate*float3(.437,.837,1.163);
        c*=1.-.819*smoothstep(592.916,594.761,f);
        float early=1.-smoothstep(573.61,579.35,f);
        float strike=smoothstep(583.37,585.61,f)*(1.-smoothstep(589.,592.,f));
        float k=.291+.93*irregular+.47*weather;
        float3 highFog=float3(.029,.118,.163)*(.423*early+.459*strike)*k;
        float glancing=gauss((f-581.491)/4.047);
        float farBank=smoothstep(51.,97.,len);
        scatter+=float3(.013,.039,.054)*farBank*glancing*(.273+1.341*irregular);
        scatter+=highFog*smoothstep(38.,97.,len);
        float lamp=gauss((x-10.211)/5.797)*gauss((y-.113)/3.869);
        scatter+=float3(.017,.227,.623)*lamp*gate;
        scatter+=float3(.003,.097,1.071)*gauss((y+.73)/1.327)*gauss((x+4.331)/11.469)*gate;
        scatter+=float3(.009,.163,.736)*gauss(x/2.719)*gauss((y-5.716)/5.147)*gate;
        float clear=smoothstep(584.,587.,f)*(1.-smoothstep(589.7,591.74,f));
        // 灯被遮住的一段，只在遮挡物后方留下穿过细雨的色散。抑制镜头正中多余的蓝雾。
        float3 fill=float3(.023,.086,.183)*(.471+weather)*clear;
        float kneeGlint=gauss((y+3.717)/5.719)*gauss((x+6.613)/4.681);
        float returnLight=gauss((f-584.671)/2.711);
        float3 sheen=float3(.027,.089,.167)*kneeGlint*returnLight*(.317+1.237*irregular);
        scatter+=sheen*smoothstep(23.,47.,len);
        // 闪电在打开的闸门上勾出窄边，机甲从光源前方驶过时，雨雾里的逆光随之被截断。
        float aperture=gauss((x+11.317)/3.314)*gauss((y+.471)/5.917);
        float port=gauss((f-573.71)/2.137)+.791*gauss((f-586.417)/1.514)+.544*gauss((f-591.137)/1.776);
        float lightBreak=gauss((f-576.117)/3.334);
        float lensEdge=gauss((y-1.037)/1.917)*gauss((x+4.931)/7.743);
        scatter*=1.-lensEdge*lightBreak*.337;
        scatter+=float3(.004,.087,.931)*gauss((y+2.137)/3.71)*gauss((x+9.371)/4.617)*lightBreak;
        scatter+=float3(.091,.171,.219)*aperture*(.216+1.316*weather)*port*smoothstep(11.,34.,len);
        float sweep=gauss((f-593.31)/.853);
        float3 cloudAxis=eye+d*1.117;
        float3 drift=cloudAxis+float3(-.961,-.117,-.53)*(f-593.131);
        float sprayFold=skyNoise(shear(drift*2.16),tex);
        float roll=skyNoise(shear(drift*5.91)+.71*sprayFold,tex);
        float boil=skyNoise(drift*14.1+.317*roll,tex);
        float2 splashMap=drift.xy*float2(6.931,11.87)+drift.z*float2(.831,.719);
        float small=fb(splashMap+float2(1.11*sprayFold,.671*boil));
        float finer=fb(splashMap*2.17+float2(.731*small,.371*roll));
        float plume=smoothstep(.269,.719,.164*sprayFold+.211*roll+.117*boil+.31*small+.21*finer);
        float slope=dot(d,g.up.xyz)/g.up.w+.667*dot(d,g.right.xyz)/g.right.w;
        float blast=smoothstep(-.039,1.27,slope+.549*plume);
        c*=1.-.811*sweep*(1.-blast);
        scatter*=1.-.797*sweep*(1.-blast);
        scatter+=float3(.137,.423,.547)*sweep*blast*(.217+1.141*plume);
        float toward=gauss((f-589.127)/.683);
        float overhead=smoothstep(.131,.931,dot(d,g.up.xyz)/g.up.w+.39);
        c*=1.-.47*toward*overhead;
        scatter*=1.-.517*toward*overhead;
        spray.rgb*=1.-.597*toward*overhead-.367*sweep*(1.-blast);
        float returnFlow=gauss((f-593.071)/.717);
        float tide=smoothstep(-.717,.741,dot(d,g.up.xyz)/g.up.w-.437*dot(d,g.right.xyz)/g.right.w);
        float nearSurface=smoothstep(-1.111,.177,dot(d,g.up.xyz)/g.up.w);
        c*=1.+sweep*(1.113*small+.77*finer-.94);
        scatter*=1.+sweep*(1.113*small+.791*finer-.971);
        scatter+=float3(.071,.177,.244)*tide*returnFlow*(.061+.961*plume);
        scatter+=float3(.043,.147,.219)*gauss((f-590.141)/.619)*(1.-nearSurface)*(.347+plume);
        spray.rgb+=float3(.043,.123,.131)*sweep*pow(saturate(dot(d,g.right.xyz)/g.right.w+.317),2.66)*(.37+1.31*roll);
        scatter+=fill*smoothstep(38.71,71.,len);
        float reaction=gauss((f-573.91)/2.863)+gauss((f-586.69)/2.573);
        scatter+=float3(.011,.036,.061)*smoothstep(23.,67.,len)*reaction*(.391+1.361*weather);
        float lightPool=gauss(length(float2(x+.367,y+.137))/3.747);
        scatter+=float3(.004,.247,1.061)*lightPool*gauss((f-581.31)/2.047)*(.281+.37*weather);
        float3 mist=skyNoise(shear(d*6.311),tex)*float3(.143,.291,.367)+float3(.076,.113,.147);
        scatter+=mist*smoothstep(69.,118.,len)*(.139+.661*g.sun.w);
        // 低处气溶胶迎光，托架下部挡住散射。大灯熄灭后，留在斜撑和上护甲上的微弱反光显露出来。
        float edgeCut=smoothstep(16.,26.,len);
        float deckLight=gauss((x+6.611)/4.396)*gauss((y-1.817)/3.17)*edgeCut;
        float aftLight=gauss((x-6.771)/5.671)*gauss((y-3.441)/3.14)*smoothstep(16.,29.,len);
        float footwell=smoothstep(46.,57.,len)*(1.-smoothstep(68.,81.,len));
        float wall=gauss((x+13.14)/6.341)*smoothstep(81.,94.,len);
        float haloCut=gate*(.817*deckLight+.747*aftLight+.631*wall);
        scatter*=1.-min(.737,haloCut);
        float flicker=gauss((f-581.97)/2.547)+1.73*gauss((f-585.77)/1.491);
        scatter+=float3(.046,.123,.163)*footwell*(.571*gate+.736*flicker)*(.237+.71*irregular+.431*weather);
        float boom=gauss((f-573.417)/2.071)*gauss((x-11.687)/4.79);
        scatter+=float3(.121,.223,.239)*boom*smoothstep(48.,93.,len)*(.36+.59*weather);
        // 导轨的实体挡住低处的灯晕。远壁上的冷光只照亮雨幕，钢板朝海的一侧仍在深影中。
        float rail=gauss((x+6.41)/4.317)*gauss((y-1.217)/3.616);
        float braceLight=smoothstep(29.,32.,len)*(1.-smoothstep(42.,49.,len));
        float aft=gauss((x-7.116)/6.374)*gauss((y-3.984)/3.017);
        float hood=gauss((x+12.134)/4.17)*gauss((y-2.411)/3.161);
        float guard=gauss((x+16.541)/5.17)*gauss((y-2.711)/6.717);
        float shield=braceLight*(.923*rail+.427*aft)+footwell*.769*hood+guard*smoothstep(76.,96.,len)*.714;
        scatter*=1.-min(.861,shield)*gate;
        c*=1.-.511*braceLight*gate-.217*footwell*gate;
        float flareShift=gauss((x+2.173*y)/6.911)*gauss((y-.477)/2.191);
        scatter+=float3(.023,.291,1.37)*gate*flareShift*(.517+.431*irisFilm);
        scatter+=float3(.121,.212,.23)*gauss((x+5.131)/4.441)*gauss((y+2.071)/3.517)*flicker*smoothstep(33.,61.,len)*(.311+.711*weather);
        float hangarRim=gauss((f-581.211)/2.433);
        float hole=gauss((x+4.461)/3.571)*gauss((y-.986)/3.176);
        scatter-=min(scatter*.719,float3(.047,.137,.291)*hole*hangarRim*braceLight);
        scatter+=float3(.091,.177,.199)*boom*(.317+.781*weather)*smoothstep(92.,127.,len);
        float glowSea=gauss((f-574.261)/3.39);
        float lampChop=gauss((f-580.113)/3.917);
        float sourceStep=1.-smoothstep(578.914,582.943,f);
        float3 base=g.cart.xyz;
        float mistWeight=.397+.471*irregular+.617*weather;
        scatter+=haze(eye,d,len,base+float3(-15.414,-1.136,-16.133),1.763,float3(.513,.326,.171))*mistWeight*(.113+.571*sourceStep);
        scatter+=haze(eye,d,len,base+float3(-13.137,3.241,8.417),2.671,float3(.614,.718,.537))*mistWeight*(.39*glowSea+.479*lampChop);
        float wetKey=gauss((x+7.141)/6.346)*gauss((y+.417)/1.676);
        float curtain=gauss((x+3.117)/9.841)*gauss((y-.437)/2.813);
        scatter+=float3(.001,.241,1.176)*gate*curtain*(.471+.871*irisFilm);
        scatter+=float3(.001,.097,.429)*gate*wetKey*(.447+irisFilm);
        float rollAway=smoothstep(39.,57.,len)*(1.-smoothstep(72.,139.,len));
        float shade=gauss((x+12.71)/6.393)*gauss((y-3.17)/4.33)*rollAway;
        float3 reflected=float3(.017,.039,.053)*glowSea+float3(.031,.051,.053)*lampChop;
        scatter+=reflected*shade*(.617+.651*irregular);
        float anchor=gauss((x-4.17)/4.97)*gauss((y-3.991)/3.66);
        c*=1.-min(.873,gate*(.736*anchor+.261*rail))*braceLight;
        float gateSteel=smoothstep(68.,93.,len);
        c*=1.-.381*gateSteel*(1.-glowSea);
        // 云底压暗时，胸下阴影自然合拢，局部保留穿过甲间的冷白反射。
        float soot=gauss((f-580.961)/4.716);
        c*=1.-.351*soot*footwell;
        scatter*=1.-min(.561,(.447*soot+.297*gauss((f-586.11)/3.317))*footwell);
        // 灯打到迎风面。远处的投影在含气的浪口逐层消失，近处只有极薄的水膜在折射。
        float dullSky=smoothstep(67.,121.,len)*soot;
        c*=1.-.461*dullSky;
        scatter*=1.-.477*dullSky;
        float guideGleam=gauss((y-.317)/.913)*gauss((x+.491)/2.467)*gate;
        scatter+=float3(1.137,3.761,5.331)*guideGleam;
        float brightEdge=gauss((x+3.131)/4.211)*gauss((y-2.11)/2.61);
        scatter+=float3(.013,.127,.781)*brightEdge*gate*(.357+.611*weather);
        float glassEdge=gauss((f-590.747)/1.877);
        float soaked=1.-smoothstep(3.616,16.461,len);
        float rate=glassEdge*(.416+.811*plume);
        float freshAir=gauss((x+6.17)/5.771)*gauss((y+.517)/4.417);
        spray.rgb*=1.-saturate(.517*rate*(.291+.699*soaked));
        spray.w=mix(spray.w,1.,saturate(.661*rate));
        scatter*=1.-.711*glassEdge*freshAir;
        float saline=smoothstep(.347,.61,.311*small+.361*sprayFold+.391*finer);
        float exitSide=smoothstep(.117,.637,1.37*dot(d,g.right.xyz)/g.right.w-.57*dot(d,g.up.xyz)/g.up.w);
        float towardDeck=dot(d,g.up.xyz)/g.up.w;
        float ribEdge=gauss((towardDeck+.41-.971*(plume-.511))/.36);
        float seaAir=glassEdge*soaked;
        c*=1.+seaAir*(1.414*saline-.947);
        float3 brine=seaAir*float3(.051,.161,.273)*(.181+saline*.911)*ribEdge;
        scatter+=brine*(.431+.793*exitSide);
        // 底灯照进随踝部移动的水汽。被横栏挡住的光只留下短而克制的晕边。
        float3 ankleLamp=mulPoint(bones[14],float3(-3.011,-18.893,4.916));
        float3 moor=mulPoint(bones[69],float3(33.314,10.113,22.411));
        float edgeAcross=gauss((f-576.531)/5.271);
        scatter+=haze(eye,d,len,moor,1.371,float3(.83,.457,.14))*sourceStep;
        float3 gateHeel=haze(eye,d,len,ankleLamp,.946,float3(.626,.714,.573));
        float lowerSteel=gauss((x+5.731)/5.591)*gauss((y-.971)/2.711);
        float shoulderLight=gauss((x+5.961)/7.341)*gauss((y+3.874)/2.231);
        float footRim=edgeAcross*footwell*lowerSteel;
        scatter*=1.-.69*footRim-.37*gate*braceLight*lowerSteel;
        c*=1.+.893*footRim;
        scatter+=gateHeel*edgeAcross*(.361+1.14*weather);
        scatter+=float3(.001,.043,.417)*shoulderLight*gate*(.471+.813*irisFilm);
        float3 wetSuit=mulPoint(bones[14],float3(-4.314,-8.631,3.314));
        scatter+=haze(eye,d,len,wetSuit,2.341,float3(.317,.491,.341))*glassEdge;
        c*=1.+.316*glassEdge*footwell;
        float waveTurn=gauss((f-588.641)/.831);
        c*=1.-.163*waveTurn*soaked*exitSide;
        // 迎浪的一侧在折返时掀开了薄层的水。海沫被反冲的水面投影遮住，明暗分界随着浪头偏移。
        float across=dot(d,g.right.xyz)/g.right.w;
        float wakeLeft=smoothstep(.013,.737,-across)*smoothstep(-.067,-.067+1.,.173-towardDeck);
        float flip=smoothstep(577.13,583.91,f)*(1.-smoothstep(587.37,588.91,f));
        float cloak=flip*wakeLeft*(.71+.414*soaked)*(.812+.521*saline);
        spray.rgb*=max(.261,1.-.733*cloak);
        c*=max(.194,1.-.813*cloak);
        scatter*=max(.371,1.-.441*cloak);
        float sprayFront=gauss((f-585.116)/4.166)*smoothstep(.127,.791,across-.214*towardDeck);
        float ambientWave=sprayFront*(.617+.799*saline);
        float3 arcLight=float3(.021,.075,.123)*ambientWave;
        scatter+=arcLight*(.277+.581*soaked);
        float through=smoothstep(-.461,.691,towardDeck+.317*across);
        float curlGlint=gauss((f-585.624)/3.163)*through;
        float3 ribs=eye+d*4.11-float3(1.137,-.751,1.47)*(t-24.37);
        float crease=skyNoise(shear(ribs*1.243),tex);
        float rainCut=skyNoise(shear(ribs*5.982)+.611*crease,tex);
        float lineCut=smoothstep(.392,.619,.623*crease+.377*rainCut);
        scatter+=float3(.026,.094,.119)*curlGlint*(.113+.873*lineCut);
        // 临界角内的水沫靠镜面反射送回一束碎光。主灯被遮住后，沿视线的水膜厚度决定衰减。
        float wipe=gauss((f-589.04)/.576);
        float sprayPan=gauss((towardDeck+.733+(lineCut-.5)*.216)/.593);
        scatter+=float3(.091,.247,.373)*wipe*sprayPan*(.43+.611*lineCut);
        float veiling=smoothstep(589.437,591.3,f)*(1.-smoothstep(593.19,595.14,f));
        float fall=veiling*(.271+.188*soaked)*(.949-.397*exitSide);
        spray.rgb*=1.-.633*fall;
        scatter*=1.-.569*fall;
        c*=1.-.567*fall;
        float3 skinSide=d*float3(1.691,1.137,1.819)-float3(-2.373,.721,1.971)*(t-24.561);
        float distend=skyNoise(shear(skinSide*1.931),tex);
        float splitRay=skyNoise(shear(skinSide*7.113)+distend*.719,tex);
        float ring=skyNoise(shear(skinSide*27.49)+splitRay*.99,tex);
        float rippling=smoothstep(.417,.607,.511*distend+.307*splitRay+.182*ring);
        float shadow=smoothstep(588.939,590.341,f)*(1.-smoothstep(593.969,595.513,f));
        float sharpShell=skyNoise(shear(skinSide*7.79)+float3(.761*splitRay,.181*distend,.77*distend),tex);
        float reflectionMix=smoothstep(.409,.714,.516*distend+.277*splitRay+.207*sharpShell);
        float contrastBubble=shadow*(rippling-.524)*(.671+.317*rippling);
        float pinchUp=gauss((f-592.017)/2.137);
        // 近泡被薄水膜带走时形成折射亮斑。壳面分布依附于流动的水体，仅在临近浪顶时出现。
        float3 smallShell=skinSide*float3(2.11,1.613,2.741)+.11*sharpShell;
        float needleFine=skyNoise(shear(smallShell*11.37)+float3(.617*distend,.391*sharpShell,.17*splitRay),tex);
        float silvers=smoothstep(.64,.773,.451*reflectionMix+.267*sharpShell+.282*needleFine);
        float escaped=gauss((towardDeck-.672-.517*(reflectionMix-.447))/.371);
        float thrown=gauss((across-.057-.147*towardDeck-.337*(lineCut-.474))/.244);
        float gearWindow=pinchUp*escaped*thrown*(.173+1.417*silvers);
        scatter+=float3(.117,.667,1.173)*gearWindow;
        scatter+=pinchUp*float3(.031,.097,.127)*silvers*(.311+.511*through+.463*exitSide);
        scatter+=pinchUp*float3(.041,.141,.184)*reflectionMix*reflectionMix*(.169+1.09*through);
        c*=1.-.136*pinchUp*(1.-reflectionMix);
        scatter*=1.+.719*contrastBubble;
        spray.rgb*=1.+.843*contrastBubble;
        c*=1.+.881*contrastBubble;
        float exposed=smoothstep(.109,.75,towardDeck)*gauss((f-590.87)/1.761);
        scatter+=float3(.121,.42,.731)*exposed*gauss((across-.041)/.216)*(.517+1.691*rippling);
        float flashTip=gauss((f-590.491)/1.986)*smoothstep(.24,.89,towardDeck);
        float3 topFlash=gauss((across-.077-.183*towardDeck)/.251)*float3(.017,.493,.824);
        scatter+=topFlash*(.197+1.641*lineCut)*flashTip;
        float opening=gauss((f-592.916)/.891);
        float bottomSea=smoothstep(-.34,.91,-towardDeck+.29*across);
        float3 deep=gauss((f-591.117)/1.419)*exitSide*bottomSea*float3(.031,.117,.147);
        scatter+=deep*(.241+1.147*rippling);
        scatter+=opening*float3(.049,.119,.149)*(.091+.316*exitSide+.274*through)*(.396+1.117*rippling);
        float closing=gauss((f-590.861)/1.612);
        float sunlight=smoothstep(.241,.849,towardDeck+.19*rippling)*closing;
        float3 pinch=mulPoint(bones[14],float3(-2.61,-8.17,3.19));
        float washL=gauss((across+.163)/.46);
        float sprayCut=closing*smoothstep(11.,26.,len)*washL;
        float waterDark=gauss((f-591.067)/1.69)*soaked*(.814-.391*exitSide);
        scatter*=1.-.663*sprayCut-.272*waterDark;
        c*=1.-.241*waterDark;
        spray.rgb*=1.-.471*sprayCut-.291*waterDark;
        scatter+=haze(eye,d,len,pinch,4.193,float3(.369,1.261,1.693))*sunlight;
        float skyHole=gauss((across-.096-.174*(towardDeck-.47))/.214);
        scatter+=float3(.133,.707,1.416)*skyHole*sunlight*(.51+.619*lineCut);
        c*=1.+.537*sprayCut;
        float bottomHaze=gauss((f-589.976)/.914)*smoothstep(.127,.877,-towardDeck);
        spray.rgb*=1.-.337*bottomHaze;
        // 受灯的含气浪唇先透出蓝光，随后塌回背光面。亮暗分界同灯具和浪头一起运动。
        float lowerRight=gauss((x-6.346)/5.43)*gauss((y-6.337)/3.186);
        float3 first=gauss((f-573.441)/2.47)*lowerRight*float3(.017,.174,.314);
        scatter+=first*(.39+.813*plume);
        float glance=gauss((f-581.991)/2.31);
        float3 sprayBlue=float3(.007,.217,.447)*gauss((x-7.341)/4.31)*gauss((y-.683)/1.341);
        scatter+=sprayBlue*glance*(.31+1.03*plume);
        float quietSide=gauss((x+9.661)/4.97)*gauss((y-.779)/3.311);
        float curtainShade=gauss((f-578.87)/5.491)*quietSide;
        scatter*=1.-.49*curtainShade;
        c*=1.-.34*curtainShade;
        spray.rgb*=1.-.881*curtainShade;
        float angleToWind=gauss((f-578.17)/3.211);
        float threeQuarter=gauss((x-4.17)/4.014)*gauss((y-4.541)/2.241);
        float illuminated=edgeAcross*gate*gauss((x+3.271)/6.673)*gauss((y+.641-.113*x)/1.511);
        scatter+=float3(.003,.097,.747)*illuminated*(.711+.719*irisFilm);
        float shadowPool=threeQuarter*soaked*angleToWind;
        scatter*=1.-.676*shadowPool;
        spray.rgb*=1.-.711*shadowPool;
        c*=1.-.899*shadowPool;
        float highPuddle=gauss((f-575.71)/3.717)*gauss((x-2.314)/4.617)*gauss((y-.183)/2.311);
        scatter+=float3(.017,.271,.817)*highPuddle*(.371+.731*irisFilm);
        float waveCut=gauss((f-589.117)/.731)*through;
        scatter*=1.-.251*waveCut;
        spray.rgb*=1.-.297*waveCut;
        // 镜前最后一道浪向右侧回卷。通过半米到两米间的水雾积分，产生掠过镜头下缘的泡团和顶部的透光裂隙。
        float passage=smoothstep(588.67,590.416,f)*(1.-smoothstep(593.691,595.317,f));
        if(passage>.0001){
            float since=t-24.61;
            float3 shearWind=float3(-3.61,1.17,5.417);
            float3 offset=eye-shearWind*since;
            float3 sum=0.;
            float throughput=1.;
            for(int n=0;n<7;n++){
                float dist=.487+(float(n)+fract(hash2(id)*17.33+g.fx.z))*.217;
                if(dist>=len)break;
                float3 loc=offset+dist*d;
                float3 cell=loc*float3(2.173,4.411,2.717);
                cell.y+=.671*cell.x;
                float eddy=skyNoise(shear(cell),tex);
                float threadLight=skyNoise(shear(cell*3.71+eddy*.977),tex);
                float sprayPart=skyNoise(cell*9.317+threadLight*.793,tex);
                float value=.416*eddy+.411*threadLight+.173*sprayPart;
                float rich=smoothstep(.247,.741,value);
                float edgeFall=gauss((towardDeck+.531+(eddy-.49)*1.476)/.591);
                float depth=(.097+.611*edgeFall)*smoothstep(.273,.811,rich)*passage;
                float3 wetCloud=mix(float3(.011,.029,.047),float3(.143,.401,.493),smoothstep(.311,.767,rich));
                float weight=1.-exp(-depth*.262);
                sum+=wetCloud*weight*throughput;
                throughput*=1.-weight;
            }
            float dropShadow=gauss((f-591.217)/.889)*(.141+.341*soaked);
            float sideGlint=gauss((f-592.413)/1.171)*gauss((towardDeck-.616)/.63);
            c*=throughput*(1.-.581*dropShadow-.349*sideGlint*soaked);
            scatter*=throughput*(1.-.539*dropShadow);
            spray.rgb=spray.rgb*throughput+sum*(.581+.681*exitSide+.271*plume);
            // 自由液面先后产生折射和全反射。贴近浪顶时，侧后方的蓝光沿着气泡外沿扫过来。
            float lastArc=gauss((f-590.317)/.944)*soaked;
            float3 splashCoord=shear((eye+d*1.57-shearWind*since)*1.717);
            float vortex=skyNoise(splashCoord,tex);
            float carry=skyNoise(splashCoord*4.31+.741*vortex,tex);
            float fringe=skyNoise(shear(splashCoord*11.31+carry*.419),tex);
            float bent=gauss((towardDeck+.361+1.116*(vortex-.471))/.29);
            float needle=smoothstep(.477,.683,.57*vortex+.361*carry+.119*fringe);
            float3 touch=float3(.074,.316,.477)*needle*(.217+1.147*bent);
            scatter+=touch*lastArc;
            c*=1.-.286*lastArc*(1.-needle);
            float horizontal=dot(d,g.right.xyz)/g.right.w;
            float topWater=smoothstep(-.211,.971,towardDeck+.33*horizontal);
            scatter+=float3(.097,.163,.211)*gauss((f-593.31)/.669)*topWater*(.071+.391*needle);
        }
    }
    if(g.cue.x==7.){
        spray.rgb*=float3(.002,.026,.047);
        spray.w=mix(spray.w,1.,.493);
    }
    if(g.cue.x==14.){
        // 环绕迎风面通过机身轮廓压低环境散射。只有光柱照到的水珠有较强的前向亮斑。
        float frame=24.*t;
        float early=1.-smoothstep(1061.,1081.,frame);
        float center=gauss((frame-1097.47)/10.13);
        float side=gauss((frame-1115.41)/11.141);
        float aft=gauss((frame-1136.13)/14.617);
        float before=1.-smoothstep(1156.,1168.,frame);
        float plane=distance(g.anchor.xyz,eye);
        float cover=1.-smoothstep(plane*.997,plane*1.191,len);
        float3 loc=p-g.anchor.xyz;
        float seat=(1.-smoothstep(31.77,47.91,length(loc)))*cover*before;
        float hull=gauss((loc.y+1.447)/9.716)*gauss((loc.x+3.447)/12.37);
        float hand=gauss((loc.x+14.611)/9.731)*gauss((loc.y+11.176)/8.17);
        float shadow=gauss((loc.y+16.117)/10.11);
        float helm=gauss((loc.y-10.421)/5.211);
        float tight=gauss((loc.y-6.11)/5.177)*gauss((loc.x+11.319)/6.891);
        float flash=gauss((frame-1096.761)/5.637);
        float occluded=saturate(.091+center*(.531+.17*hull+.217*hand)+side*.477+aft*.336+early*.071);
        scatter*=1.-seat*occluded*(1.-.413*helm-.337*tight-.477*shadow);
        c*=1.-seat*(.091*early*shadow+.231*flash*(hull+.317*hand)+.216*side*hull);
        // 后方任务灯透过胸和大腿之间的三角缝，勾出下腹液压件和后缘，肩峰仍处在阴影中。
        float glance=gauss((frame-1143.41)/18.46);
        float amber=gauss((frame-1117.461)/7.73)+.363*gauss((frame-1081.113)/8.171);
        float3 shin=mulPoint(bones[2],float3(-2.471,1.411,5.671));
        float3 crestEdge=mulPoint(bones[0],float3(9.17,4.117,4.361));
        scatter+=haze(eye,d,len,shin,3.71,float3(.257,.277,.237))*glance*.246;
        scatter+=haze(eye,d,len,crestEdge,5.471,float3(.411,.711,.913))*amber*.231;
        scatter*=1.-seat*.386*glance*gauss((loc.x-17.217)/7.741)*gauss((loc.y+9.761)/11.117);
        // 岸边被背光和山脊遮住，退到很暗的蓝色，固定探照灯保留实心轮廓。
        float backdrop=smoothstep(plane*1.441,plane*3.147,len)*(1.-smoothstep(1098.1,1099.99,len));
        float bank=backdrop*(1.-smoothstep(-511.,-311.,p.z));
        float inlandGate=gauss((p.x+77.)/49.)*bank;
        float cloudCover=1.-smoothstep(1081.,1096.,frame);
        c*=1.-.311*cloudCover*inlandGate;
        scatter*=1.-.277*cloudCover*inlandGate;
        c*=1.-.49*inlandGate;
        scatter*=1.-.13*inlandGate;
        bank*=1.-.719*inlandGate;
        scatter*=1.-bank*(early*.719+.613*center+.276*side);
        c*=1.-bank*(early*.343+.166*center);
        // 工作灯在水膜和雾中呈现近白色的热芯，落在腿甲周围的余光偏黄绿。
        float3 pale=float3(.337,.413,.253);
        float peep=gauss((frame-1081.31)/5.116);
        float toward=gauss((frame-1096.61)/12.776)+.736*gauss((frame-1118.67)/4.616);
        float focus=1.-smoothstep(1134.,1158.,frame);
        if(focus>.001){
            for(int leg=0;leg<2;leg++){
                float side=leg==0?-1.:1.;
                float3 lamp=marker(bones,leg,1);
                float centre=length(lamp-eye);
                float3 drop=normalize(mulAxis(bones[12+leg],float3(side*.317,-1.,.317)));
                float3 hit=eye+d*centre;
                float3 local=hit-lamp;
                float length1=dot(drop,local);
                float radius=length(local-drop*length1);
                float tail=gauss((length1-5.717)/8.737)*gauss(radius/1.617);
                float shine=gauss(radius/.791)*gauss((length1-4.311)/6.347);
                float chase=gauss((frame-1096.71)/12.316)+gauss((frame-1116.73)/8.447);
                float3 spot=float3(.616,.877,1.037)*(.611+1.116*toward)*(.411+.991*weather);
                float raySpeed=smoothstep(centre-8.,centre+1.,len);
                float trim=leg==0?.011:.419*chase+.241*peep;
                scatter+=spot*(tail*.396+shine*.611)*raySpeed*trim*focus;
                scatter+=haze(eye,d,len,lamp,2.176,pale)*(.141+.173*early+.681*toward)*focus;
            }
        }
        float seaward=1.-smoothstep(1164.,1191.,24.*t);
        spray.rgb*=1.-(.922-.457*smoothstep(.07,1.,g.sun.w))*seaward;
        float pulse=smoothstep(.091,.927,g.sun.w);
        float port=seaward*(1.-smoothstep(1057.,1114.,t*24.));
        float low=1.-smoothstep(6.17,33.1,eye.y+d.y*min(len,distance(g.anchor.xyz,eye)));
        float cove=port*low*(1.-pulse)*(.531+.316*smoothstep(1055.,1087.,frame));
        // 浪后保留一层暗青色天空回光。由相机到浪面的实际视程决定雨幕的可见量。
        float bow=gauss((frame-1043.173)/11.31);
        c+=float3(.019,.118,.236)*low*bow*(.231+.816*weather)*smoothstep(23.,61.,len)*(1.-pulse);
        c*=1.-.489*cove;
        scatter*=1.-.251*cove;
        spray.rgb*=mix(float3(1.),float3(.217,.491,.891)*(.241+2.631*pulse),port);
        // 泡沫穿过暗蓝色浪谷，在腿甲前落下几行亮斑。水滴落得越低，天光占比越小。
        float heat=gauss((frame-1043.617)/14.416);
        float opening=1.-smoothstep(1064.,1097.,frame);
        float walkOver=gauss((p.x-g.anchor.x+1.027)/19.116)*gauss((p.y-6.311)/14.361);
        float shoreBreak=opening*(.631*walkOver+.247*heat+.193)*(.171+.797*low);
        c+=float3(.009,.047,.081)*shoreBreak*(.163+.771*weather)*(.617+.441*pulse);
        scatter+=float3(.011,.047,.071)*shoreBreak*(.193+.436*weather);
        spray.rgb*=1.+.416*opening*(1.-pulse)-.097*opening*pulse;
        // 无直射光时水雾仍会透出海面反光，浓度由体积透射率给出。
        float suspended=saturate(1.-spray.w)*opening;
        float foamTint=suspended*(.11+.671*weather)*(.791+.687*low);
        spray.rgb+=float3(.039,.097,.147)*foamTint*(.317+.417*pulse);
        spray.rgb*=mix(float3(1.),float3(1.217,1.061,.761),opening*(1.-pulse));
        spray.rgb*=1.-.477*smoothstep(1207.,1257.,t*24.)*(1.-smoothstep(.017,.431,g.sun.w));
        // 远处光幕被右侧厚云挡住，靠近水面的直接雷光由高处切断。远机的灯柱保留高光部分。
        float skyArc=smoothstep(149.,571.,len);
        float towardRight=smoothstep(.061,.491,d.x);
        float fringeShadow=opening*(.234+.751*towardRight)*(.081+.92*pulse)*skyArc;
        float darkCoast=smoothstep(.047,.317,d.y);
        c*=1.-fringeShadow*(.896-.273*darkCoast);
        scatter*=1.-fringeShadow*(.891-.177*darkCoast);
        // 闪电照亮断崖前的低云，云中雨丝被山风向海面切斜。雨水在前景钢板前截止。
        float onshore=skyArc*opening*towardRight*(1.-smoothstep(.177,.411,d.y));
        float cliffMask=onshore*(1.-smoothstep(1098.1,1099.99,len));
        float curtainLevel=skyNoise(d*float3(26.711,16.41,12.11)+t*float3(.34,.17,.01),tex);
        float lightRain=(.147+1.413*curtainLevel)*(.193+1.227*weather);
        scatter+=float3(.037,.131,.311)*pulse*cliffMask*lightRain;
        scatter+=float3(.017,.071,.171)*pulse*onshore*lightRain;
        float blind=gauss((frame-1083.31)/8.619)*skyArc*smoothstep(.211,.616,d.y);
        c*=1.-.641*blind;
        scatter*=1.-.497*blind;
        float sleeve=gauss((frame-1048.21)/8.13)*gauss((loc.y+13.)/14.7)*gauss((loc.x-16.91)/7.116)*seat;
        float3 lightningFoam=float3(.126,.394,.831)*sleeve*(.051+1.141*pulse)*(.171+.946*weather);
        scatter+=lightningFoam*.371;
        float wind=smoothstep(1264.,1297.,frame);
        float damp=gauss((frame-1301.47)/5.141)+.811*gauss((frame-1321.46)/4.41);
        float3 frontSea=eye+d*min(plane*.717,len);
        float trough=gauss((frontSea.y-6.317)/8.713);
        float veil=wind*.711*smoothstep(1.07,1.136,len/max(plane,.01))*smoothstep(.103,.286,d.x);
        scatter*=1.-veil*(1.-.637*damp);
        scatter+=float3(.134,.347,.396)*wind*damp*g.sun.w*trough*(.337+.616*weather);
        // 横风推来的雾幔分成两层。下层贴着浪峰向前掀，上层被旋翼洗流卷向上风侧。
        // 以光线在海面上方的真实高度筛选，机身和前景波面都会截断积分。
        float mastLead=1.-smoothstep(1057.,1091.,frame);
        float legArc=smoothstep(1061.,1084.,frame)*(1.-smoothstep(1144.,1161.,frame));
        float foamTravel=smoothstep(1181.,1218.,frame)*(1.-smoothstep(1304.,1332.,frame));
        float3 edgeRay=eye+d*min(.857*plane,len);
        float3 driftA=edgeRay*float3(.061,.087,.043)-float3(.457,-.234,.291)*(t-45.);
        float rotorDrop=skyNoise(driftA,tex);
        float depthMix=skyNoise(shear(driftA*2.41)+.87*rotorDrop,tex);
        float sheetAir=smoothstep(.221,.792,.673*rotorDrop+.527*depthMix);
        float riseSpray=gauss((edgeRay.y-9.21+8.7*(rotorDrop-.47))/13.47);
        float stepFront=gauss((frame-1046.617)/11.3)+.671*gauss((frame-1065.441)/7.61);
        float gale=gauss((frame-1095.714)/13.91)+.731*gauss((frame-1119.647)/8.217);
        float nearRay=smoothstep(3.,31.,len);
        float3 seaGlance=float3(.019,.063,.121)*(.516+1.117*stepFront)+float3(.127,.343,.536)*pulse;
        float seaLayer=nearRay*riseSpray*(.176+.847*sheetAir)*mastLead;
        scatter+=seaGlance*seaLayer*(.019+.073*port);
        // 浪沫越过大腿灯时散射掉多余的硬反差，外沿仍然保留冷色镜面线。
        float curlBack=gauss((edgeRay.y-g.anchor.y+19.46)/14.63);
        float legMist=legArc*nearRay*curlBack*(.291+.683*sheetAir);
        float3 wakeTint=float3(.014,.047,.082)+float3(.176,.427,.716)*g.sun.w;
        scatter+=legMist*wakeTint*(.016+.067*gale);
        c*=1.-legMist*(.141+.141*pulse);
        // 机身背后的横涌卷起一层半透明白沫，逆光侧受海面与云底的二次照明。
        float chop=gauss((edgeRay.y-9.7+7.1*(depthMix-.51))/8.641);
        float edgeWind=smoothstep(.031,.237,abs(d.x));
        float bayFoam=foamTravel*(1.-.47*gauss((frame-1232.41)/7.371))*chop*nearRay*(.157+1.471*sheetAir);
        float3 bayLight=float3(.036,.084,.114)*(.73+.511*edgeWind)+float3(.431,.976,1.051)*g.sun.w;
        scatter+=bayLight*bayFoam*.047;
        spray.w=mix(spray.w,1.,.323*seaward);
    }
    if(g.cue.x==12.&&t>36.32){
        // 回卷的大水墙遮挡光路。近处显示深水的粗糙面，向上透过浪脊才看见远处的白沫。
        float f=t*24.;
        float u=t-37.37;
        float gain=smoothstep(873.,889.,f);
        float drain=smoothstep(917.,953.,f);
        float relit=gauss((f-907.017)/2.364)+.791*gauss((f-914.031)/1.19)+1.137*gauss((f-915.917)/1.03);
        float3 source=img.read(id).xyz;
        float3 local=p-float3(g.legB.x,0.,g.legB.z);
        float3 origin=eye-float3(g.legB.x,0.,g.legB.z);
        float reach=17.47+.971*u+.431*sin(2.17*u);
        float3 atFront=origin+d*((reach-origin.z)/d.z);
        float3 current=atFront+float3(-1.417*u,-.161+u*1.16,.439*u);
        float folded=skyNoise(shear(current*1.867),tex);
        float tip=skyNoise(shear(current*5.134)+.861*folded,tex);
        float air=skyNoise(shear(current*16.367)+.671*tip,tex);
        float dense=smoothstep(.211,.87,.43*folded+.323*tip+.351*air);
        float y=atFront.y+.137*atFront.x-5.31+.416*drain+.441*(folded-.513)+.17*(air-.491);
        float wall=gauss((y+.061)/.73);
        float upper=smoothstep(-.21,.713,y+.491*drain);
        float near=smoothstep(10.441,16.037,local.z);
        float below=(1.-smoothstep(-.957,.361,y))*(.514+.486*near);
        float port=gauss((atFront.x+1.841+1.12*u)/3.141);
        float beam=gauss((atFront.x+1.971+.96*u)/1.197);
        // 被褶皱切开的近浪遮掉体积光，铁甲表面的高亮细节单独保留。
        float cavity=saturate((source.g-.84*source.b)*3.64);
        float deep=below*(1.-.137*cavity);
        float metal=(1.-near)*smoothstep(17.,28.,len)*(1.-smoothstep(33.7,42.,len));
        float glaze=upper*metal*(.693+.287*smoothstep(-1.37,1.413,atFront.x+2.713+u));
        float ink=1.-min(.946,.801*deep+.831*glaze);
        float3 exposed=c*ink*mix(.711,1.111,dense);
        float3 surface=source*(.249+.566*dense+.194*relit);
        exposed+=surface*(deep*.371+glaze*.537);
        exposed+=float3(.011,.041,.097)*deep*(.311+.711*tip);
        exposed+=float3(.137,.347,.511)*relit*beam*gauss((y-.449)/.947)*(.371+.777*dense);
        exposed+=float3(.113,.41,.631)*wall*port*(.247+.961*dense)*(.171+.834*relit);
        float space=saturate((near-.311)*1.461);
                // 透光的贴地层仍漂浮在被遮住的浪面前方，避免雾的边界咬死在水体的三角网格上。
        float opening=gauss((f-891.64)/7.17);
        float subsiding=smoothstep(911.,935.,f);
        float calm=gauss((f-940.17)/10.611);
        float ox=atFront.x+1.103+1.241*u;
        float oy=atFront.y+.154*atFront.x-4.981-.326*opening+.273*smoothstep(914.,924.,f)+1.09*smoothstep(920.,944.,f)+.241*gauss((f-945.)/4.417)-.161*smoothstep(949.,957.,f);
        float2 tide=float2(1.313*ox-2.61*u+.19*tip,2.477*oy+1.57*u+.311*folded);
        float sprayFoam=fb(tide*1.617+.476*tip);
        float strands=fb(tide*4.19+.613*sprayFoam+.261*air);
        float dust=fb(tide*9.77+float2(strands,tip)*.913);
        float texture=smoothstep(.231,.812,.397*sprayFoam+.377*strands+.31*dust+.141*(dense-.467));
        float wetRim=oy+.353*(folded-.47)+.241*(tip-.5)+.143*(strands-.53);
        float flank=gauss((ox-.43)/2.31);
        float lightHouse=gauss((ox-.437)/.946);
        float base=gauss((wetRim+.071)/(.611+.227*relit));
        float haze=gauss((wetRim+.313)/(1.024+.237*relit));
        float stream=gauss((ox-.741)/3.841);
        float cap=gauss((oy-.186-.116*texture)/.216);
        float clear=saturate(.761*upper*metal+.931*deep+.297*wall*space);
        float3 cold=float3(.043,.191,.316)*stream*(.331+.911*texture);
        float3 onshore=float3(.081,.571,.716)*(.171+.927*flank)*(.316+.671*texture)*(.427+.246*subsiding+.311*relit);
        float3 lens=float3(.084,.741,.861)*lightHouse*(.317+.841*texture)*(.137+1.317*relit+.491*calm);
        float3 sparkle=float3(.137,.467,.714)*pow(texture,3.)*(.136+1.197*tip)*(.571+1.416*relit);
        float3 turbulent=base*(cold+onshore+lens)+sparkle*cap;
        turbulent+=float3(.013,.11,.176)*haze*(.716+.641*tip)*(.316+.773*flank);
        turbulent+=float3(.397,1.017,1.291)*base*(.237+.911*flank)*relit;
        float forward=gauss((oy+.513)/.641)*(.43+.711*tip);
        float3 inward=float3(.017,.217,.139)*forward*lightHouse*(.341+1.167*strands)*(.473+.717*opening+.911*subsiding);
        float3 fleck=float3(.031,.83,.19)*gauss((oy+.571-.217*strands)/.249)*gauss((ox-.511)/.361);
        inward+=fleck*texture*(.341+.519*opening+.711*calm+.917*drain);
        // 直接反射与雾光共享一条透射路径，浅层悬浮气泡不接收背后钢板的二次直射。
        float hide=saturate(.763*base+.127*haze+.276*relit*base);
        exposed=exposed*(1.-hide*(1.-.41*cavity))+turbulent+inward;
                // 湿的髋甲在主光背面。沿腿甲外缘飞起的第二束白水向上散开，逆光从水滴间隙中透出。
        float3 high=mulPoint(bones[13],float3(-3.373,-3.147,3.761));
        float3 low=mulPoint(bones[13],float3(-3.317,-13.341,3.851));
        float3 axis=low-high;
        float3 projected=axis-d*dot(axis,d);
        float a=clamp(dot(eye-high,projected)/max(.013,dot(projected,projected)),0.,1.);
        float3 foot=mix(high,low,a)-eye;
        float axial=dot(d,foot);
        float x=dot(d*axial-foot,g.right.xyz);
        float segment=length(d*axial-foot);
        float3 streak=eye+d*(axial*.826);
        float3 layerCoord=streak-float3(g.legB.x,0.,g.legB.z)-float3(2.913*u,2.114*u,1.351*u);
        float big=skyNoise(shear(layerCoord*float3(.841,.691,.941)),tex);
        float small=skyNoise(shear(layerCoord*2.736)+.913*big,tex);
        float salt=skyNoise(shear(layerCoord*6.37)+.793*small,tex);
        float plume=smoothstep(.217,.794,.421*big+.326*small+.31*salt);
        float wind=(.197+1.13*plume)*(.391+.81*small);
        float backlight=(1.-smoothstep(-1.916,-.091,x+.367*(big-.49)-.433*a))*(1.-smoothstep(3.74,6.217,-x));
        float brine=gauss((x+1.641+.491*a-.777*(big-.37))/1.71);
        float wave=gauss((a-.491-.29*plume)/.316);
        float flash=gauss((f-891.13)/3.717)+.37*gauss((f-878.61)/2.947);
        float charge=.411+.611*opening+.37*flash+2.76*relit;
        float3 backSpray=float3(.073,.351,.761)*wind*charge*backlight;
        float3 throwOut=float3(.131,.541,.813)*brine*wave*charge*wind;
        float3 edge=float3(1.047,1.511,1.331)*gauss(segment/.327)*(.241+1.347*relit+.441*flash);
        float3 aureole=float3(.67,.993,.634)*gauss((x+.041)/.873)*gauss((a-.513)/.217)*relit;
        float seeing=smoothstep(axial-4.741,axial-1.616,len);
        float fog=smoothstep(15.171,22.714,len);
        float3 shoulderKey=(backSpray+throwOut)*(.481+.519*fog)+edge*seeing*(.427+.813*plume)+aureole*fog;
        // 外侧的薄筋在步幅中段接到沿海面扫过的白光，灯口周围只剩一圈离焦光。
        float3 hatch=mulPoint(bones[13],float3(4.791,-7.317,3.433));
        float3 fillet=mulPoint(bones[13],float3(5.801,-8.124,2.643));
        float3 filletD=fillet-eye;
        float3 hatchD=hatch-eye;
        float3 mark=dot(filletD,d)*d-filletD;
        float3 tray=dot(hatchD,d)*d-hatchD;
        float cover=gauss((f-885.917)/5.917);
        float amber=gauss((f-891.71)/6.131)+.941*gauss((f-902.417)/5.917);
        float rise=gauss((dot(mark,g.up.xyz)-.651)/1.51);
        float line=gauss((dot(mark,g.right.xyz)+.137*dot(mark,g.up.xyz))/.071)*rise;
        float halo=gauss((dot(mark,g.right.xyz)+.137*dot(mark,g.up.xyz))/.21)*rise;
        float3 seam=float3(.873,1.873,2.471)*cover*(.877*halo+2.41*line);
        float3 glow=float3(.471,.213,.061)*amber*gauss(length(tray)/.891);
        float across=gauss((x-4.617)/3.91)*gauss((a-.417)/.171);
        float3 flashLight=float3(.031,.096,.174)*(.167+.641*relit)*across*(.531+.819*big);
        float3 wetAtmos=shoulderKey+(seam+glow)*fog*(.617+.493*small)+flashLight;
        float leeward=gauss((x-8.97)/2.17)*(.217+.713*plume)*(.371+.641*flash+.976*relit);
        wetAtmos+=float3(.041,.291,.913)*leeward*smoothstep(31.,51.,len);
                // 侧面雨柱在膝后汇成薄雾，离腿越远对比度越低。髋甲的下缘浸在这层雾里。
        float mass=gauss((a-.34)/.461)*gauss((x+2.917)/1.687)*(.591+.81*plume);
        float arc=gauss((x-9.611)/2.84)*(.217+.811*small)*gauss((a-.361)/.291);
        float wash=gauss((a-.621-.123*(small-.461))/.131)*(.237+.471*plume+.347*salt);
        float portPulse=gauss((f-907.167)/2.413)+.457*gauss((f-914.043)/1.531)+.756*gauss((f-915.931)/.913);
        float openingPulse=gauss((f-884.031)/9.731);
        float foglight=.316+.477*openingPulse+1.736*portPulse+.293*gauss((f-911.617)/4.981);
        float distant=1.-exp(-mass*2.77-arc*(.31+.531*portPulse));
        float curtain=clamp(distant*fog*(.667+.366*plume),0.,.991);
        float3 stratified=float3(.017,.137,.37)*(.391+.931*plume)*(.317+1.41*foglight);
        stratified+=float3(.051,.237,.341)*(.217+.916*salt)*foglight*wind*(.617+.881*wave);
        float3 throwback=float3(.071,.331,.761)*arc*(.217+.71*foglight)*(.211+1.373*plume);
        float3 sunlight=float3(.217,.711,.817)*wash*portPulse;
        float3 hazed=mix(exposed,stratified,curtain);
        exposed=hazed+wetAtmos*(1.-.543*curtain)+throwback*fog+sunlight;
        clear=max(clear,curtain*.837);
        // 翻卷的薄水帘在小水滴上方透出青色边缘，保留内侧的水下绿色散射光。
        float rayForm=gauss((wetRim+.411+.35*(strands-.391))/.613);
        float emerald=gauss((ox-.71)/1.114)*rayForm*(.317+.711*texture);
        float greenLight=gauss((ox-.71)/.31)*gauss((wetRim+.649-.231*(strands-.479))/.247);
        float late=gauss((f-941.)/11.37)+.917*gauss((f-955.)/6.917);
        float spark=gauss((f-892.)/5.317)+.481*gauss((f-902.)/6.31);
        exposed+=float3(.031,.331,.136)*emerald*(.141+.241*late+.917*spark);
        exposed+=float3(.037,.917,.241)*greenLight*(.096+.37*late+.317*spark)*(.291+.676*strands);
        float mask=gauss((x-1.147)/1.931)*(.116+1.487*relit+.477*flash+.413*openingPulse);
        float xrail=gauss((x-.576)/.771);
        float strut=gauss((a-.243)/.144)*(.413+1.141*plume)*xrail;
        float glancing=gauss((a-.511)/.313);
        exposed+=float3(.331,.693,.717)*mask*strut*seeing;
        float3 strip=float3(.716,1.117,1.041)*(.491+.61*small)*gauss((x-.159)/.147);
        float silver=gauss((f-910.917)/2.831)+.27*gauss((f-919.491)/2.417);
        exposed+=strip*(.16+1.816*silver+.616*portPulse+.447*flash)*glancing*seeing;
                // 海水可见的颜色取决于迎风侧厚度。被后排白水照亮的区域沿流向卷起，上沿很薄，底部转为深蓝。
        float swellY=oy+.271*(texture-.486)+.211*(big-.451)+.19*(sprayFoam-.417);
        float outside=gauss((ox-1.34)/4.19);
        float midwater=gauss((swellY-.176)/.67)*outside;
        float downwash=gauss((swellY+.63)/.941);
        float slope=gauss((swellY+.071+.121*(ox-.376))/.686)*gauss((ox-.673)/2.631);
        float trough=(1.-smoothstep(-.761,-.069,swellY))*(.417+.583*near);
        float openingHit=gauss((f-888.013)/7.411);
        float atHeel=gauss((f-898.817)/5.919);
        float rimFlash=gauss((f-910.41)/2.111);
        float lastLift=smoothstep(917.,939.,f);
        float sheen=gauss((swellY-.164-.119*small)/.331);
        float3 storm=float3(.111,.473,.817)*midwater*(.39+.63*texture)*(.137+.713*openingHit+.613*rimFlash+.411*atHeel);
        storm+=float3(.121,.397,.541)*slope*(.416+.763*tip)*(.157+.713*rimFlash+.417*openingHit);
        storm+=float3(.017,.114,.197)*downwash*(.214+1.193*tip)*(.347+.43*openingHit+.24*atHeel);
        float3 glowLight=float3(.196,.391,.477)*sheen*outside*(.311+.841*dense)*(.07+.473*rimFlash+.413*openingHit);
        float excess=saturate(.917*lastLift+.487*subsiding);
        float greenWindow=gauss((ox-.77-.114*strands)/.617)*gauss((swellY+.373)/.291);
        float shine=smoothstep(.291,.736,exposed.g)*smoothstep(.161,.241,exposed.b);
        float wallAlpha=saturate(.641*excess+.413*drain);
        float absorb=(1.-.471*wallAlpha*shine*(.561+.639*downwash))*(1.-.317*trough*(.47+.431*dense));
        float3 caustic=float3(.011,.111,.037)*greenWindow*excess*(.031+.913*strands);
        exposed=exposed*absorb+storm*(1.-.427*excess)+glowLight+caustic;
        // 髋下的侧浪没有直射光，靠近水线只余一条短而亮的边缘。
        float shadow=gauss((x-5.811)/3.991)*gauss((a-.39)/.196)*(.397+.843*tip);
        float brace=gauss((x-5.017)/.431)*gauss((a-.519)/.091);
        float farReflection=gauss((x-8.971)/2.411)*(.391+.931*dense);
        exposed*=1.-.417*shadow*(.446+.614*subsiding)*(.391+.511*fog);
        exposed+=float3(.037,.133,.571)*farReflection*gauss((a-.294)/.31)*(.174+1.47*rimFlash+.711*atHeel);
        exposed+=float3(.239,.613,.817)*brace*(.411+.717*dense)*(.371+.871*rimFlash+.871*relit)*metal;
        float frontEdge=gauss((x+.191)/.417)*gauss((a-.57)/.163);
        exposed+=float3(.637,.814,.417)*frontEdge*(.217+.787*relit+1.417*rimFlash)*seeing;
        float darkRim=gauss((x-.014)/.636)*(.541+.647*subsiding);
        exposed*=1.-.674*darkRim*(1.-smoothstep(.216,.461,a))*(1.-.64*relit);
                // 海面灯束透过两次破碎的浪脊，白沫阻断下层的绿光。身后的雷云比近浪的照度变化更早。
        float returnFlow=gauss((f-885.317)/8.717)+.613*gauss((f-897.31)/8.777);
        float waveLight=gauss((f-905.713)/2.317)+.711*gauss((f-910.27)/2.617);
        float snap=gauss((f-914.37)/.931);
        float stratus=gauss((ox-.613)/2.467)*gauss((oy+.031+.091*ox)/.613);
        float3 ray=float3(.514,.721,.617)*stratus*waveLight*(.411+.781*small);
        float height=gauss((a-.437+.051*small)/.211);
        float casing=gauss((x-.911)/.719)*height*metal;
        float blast=gauss((x+.14)/1.369)*gauss((a-.491)/.231);
        float hinge=gauss((x-4.391)/1.143)*gauss((a-.596)/.091)*metal;
        float white=gauss((x-.771)/.33)*height;
        float coverEdge=smoothstep(.441,.81,a)*gauss((x-.847)/2.61);
        float slide=gauss((x+1.771)/1.476)*gauss((a-.611)/.216);
        float keyPulse=.313*returnFlow+.913*waveLight+.717*portPulse;
        float3 litBlade=float3(.617,.931,.961)*(.241+.817*plume)*(.241+.913*keyPulse);
        float3 foil=float3(.911,1.13,1.117)*white*seeing*(.093+.39*keyPulse);
        exposed*=1.-.677*casing;
        exposed+=litBlade*(.361*hinge+.137*blast+.43*slide)+foil;
        exposed+=ray*(.311+.716*rimFlash+.131*relit);
        float skyShaft=smoothstep(9.137,11.413,x)*smoothstep(21.,31.,len);
        float wetShaft=gauss((x-9.713)/1.09)*smoothstep(26.,33.,len);
        float fogFade=gauss((f-911.37)/8.231);
        float3 pale=float3(.011,.191,.611)*(.217+.611*salt)*(.167+.617*returnFlow+.53*fogFade);
        exposed+=pale*(.417*skyShaft+.71*wetShaft);
        float highWind=smoothstep(.121,.961,oy)*gauss((ox-2.37)/2.47);
        float troughCut=gauss((swellY+.771)/.861)*(1.-smoothstep(-2.17,1.14,ox));
        exposed*=1.-.447*highWind*(.37+.671*relit);
        exposed*=1.-.417*troughCut*(.47+.616*drain);
        float flare=gauss((ox-.653)/.386)*gauss((swellY+.61-.047*texture)/.237);
        float inner=gauss((ox-.617)/1.431)*gauss((swellY+.33)/.619);
        exposed+=float3(.046,.183,.041)*flare*(.491+.913*openingHit+.49*atHeel);
        exposed+=float3(.013,.091,.063)*inner*(.73+.517*tip)*(.217+.41*openingHit+.17*lastLift);
        exposed*=1.-.191*snap-.113*lastLift*coverEdge;
                // 通过像平面与钢板的真实交点复原未被雨雾吞没的反射。水珠越密，传回去的金属光程越短。
        float3 steel=(float4(p-bones[13][3].xyz,0.)*bones[13]).xyz;
        float guard=gauss((steel.y+7.761)/4.741)*smoothstep(2.741,3.351,steel.z)*(1.-smoothstep(5.997,6.531,steel.z));
        float plate=smoothstep(-3.78,-3.441,steel.x)*(1.-smoothstep(4.041,4.713,steel.x));
        float legMask=metal*plate*guard;
        float bevel=gauss((steel.x+2.941)/.151)*smoothstep(4.47,4.671,steel.z);
        float highPanel=gauss((steel.x+2.397)/.713)*gauss((steel.y+6.071)/.613)*smoothstep(4.461,4.531,steel.z);
        float glint=gauss((steel.x+3.631)/.061)*smoothstep(2.871,3.37,steel.z);
        float3 waterCoord=steel+float3(-.131*u,2.741*u,0.);
        float largeDrop=skyNoise(shear(waterCoord*float3(5.31,3.111,6.19)),tex);
        float fineDrop=skyNoise(shear(waterCoord*float3(21.917,8.631,7.117))+.671*largeDrop,tex);
        float flecks=smoothstep(.183,.847,.641*largeDrop+.633*fineDrop-.114);
        float shinePlate=.017+.391*openingHit+.83*rimFlash+.77*portPulse+.611*gauss((f-920.371)/4.941);
        float3 trim=float3(.613,1.073,1.211)*glint;
        float behindPlate=1.-smoothstep(-8.71,-7.37,steel.y);
        float passing=gauss((f-903.817)/8.917);
        float3 freshBlade=float3(1.137,1.714,1.451)*bevel*behindPlate;
        trim+=(freshBlade+float3(.643,.913,.896)*highPanel)*(.34+1.769*shinePlate+.453*passing);
        trim*=.246+1.337*flecks;
        float insetPlate=gauss((steel.x-.74)/.61)*gauss((steel.y+9.461)/.741);
        float wetPlate=gauss((steel.x+.696)/1.813)*gauss((steel.y+8.271)/1.331);
        float3 broken=float3(.243,.791,1.041)*wetPlate*pow(flecks,5.71)*(.049+.287*shinePlate);
        float3 saltLight=float3(.164,.423,.643)*insetPlate*(.147+1.41*flecks)*(.137+.747*rimFlash);
        float away=saturate(.117+.531*subsiding+.611*atHeel+.641*rimFlash+.417*openingHit);
        float reachFog=gauss((swellY+.071)/.551);
        float shadePlate=smoothstep(-10.147,-8.041,steel.y)*(.917-.317*reachFog);
        float clearSteel=legMask*shadePlate*(.61+.39*away)*(.636+.361*tip);
        float3 metalRay=source*float3(.577,.591,.684)+trim+broken+saltLight;
        float hazePass=gauss((steel.x+3.441)/.877)*gauss((steel.y+7.291)/1.537);
        float3 darkness=mix(exposed,metalRay,clamp(.916*clearSteel,0.,1.));
        exposed=darkness+legMask*(.413*trim+.391*broken);
        exposed*=1.-.37*legMask*hazePass*away;
        clear=max(clear,clearSteel);
        // 破碎的白水从主浪迎风缘向相机溅起。沿主卷动方向弯折，天空的反光被中间的浪壁切断。
        float lobe=gauss((ox-2.413)/2.331)*gauss((swellY-.327-.497*tip)/.751);
        float offshore=gauss((ox-3.37)/1.187)*gauss((swellY-.407-.217*plume)/.71);
        float2 shearFlow=float2(ox-2.791*u,oy*1.661+1.231*u)+.871*float2(salt,small);
        float clumps=fb(shearFlow*4.317+1.417*strands);
        float fine=fb(shearFlow*13.611+float2(dust,tip)*.417+.741*clumps);
        float shred=smoothstep(.217,.737,.617*clumps+.561*fine-.093*texture);
        float offshoreCrest=gauss((wetRim-.27-.41*sprayFoam-.167*shred)/.43);
        float advance=gauss((ox-2.947)/2.371);
        float lift=gauss((f-915.91)/6.631);
        float3 froth=float3(.117,.517,.831)*(.117+1.13*shred)*(.241+1.113*offshoreCrest);
        float3 sprayColor=froth*(.171+.537*rimFlash+.414*atHeel+.691*openingHit);
        float upSlope=gauss((ox-4.613+.211*swellY)/.47);
        float3 sideBeam=float3(.171,.719,1.076)*upSlope*(.217+.73*shred)*(.071+.641*lift+.466*atHeel);
        float windDark=(.436+.611*shred)*(.347+.644*lastLift+.619*rimFlash);
        exposed*=1.-.561*offshore*windDark;
        exposed+=sprayColor*(lobe*.517+offshoreCrest*(.166+.471*advance))*fog+sideBeam;
        float warm=gauss((swellY+.054)/.411)*gauss((ox-.134)/1.937);
        exposed+=float3(.161,.317,.431)*warm*(.19+.771*shred)*(.217+.917*portPulse+.791*rimFlash);
        float deepCyan=gauss((swellY+.447)/.617)*gauss((ox-1.614)/1.497);
        exposed+=float3(.009,.067,.071)*deepCyan*(.136+.531*tip);
                // 闪电退去时薄雾中重新显出深蓝的远浪。金属背光与前景白浪之间保留一条暗缝。
        float closed=gauss((f-917.913)/2.074);
        float coldPhase=gauss((f-891.417)/9.641)+.717*gauss((f-902.17)/4.731);
        float last=gauss((f-938.27)/9.319)+gauss((f-955.167)/6.547);
        float lineArm=gauss((x-.027)/.837)*gauss((a-.47)/.417);
        float coverRay=gauss((x-3.67)/3.91)*smoothstep(-.11,.916,swellY)*(.271+.761*tip);
        float dimmer=1.-.491*lineArm-.277*coverRay;
        float lightPath=(.131+.717*portPulse+.667*rimFlash+.487*closed);
        float3 lamp=float3(.914,1.136,.791)*bevel*(.247+1.747*behindPlate)*(.241+1.07*flecks)*lightPath;
        float3 liftLight=float3(.417,.691,1.414)*fineDrop*glint*(.191+lightPath)*(.471+.791*flecks);
        float clearView=saturate(legMask*away*(.111+.917*height));
        float opaque=gauss((x-.144)/1.317)*gauss((a-.353)/.37);
        exposed*=.791+.209*dimmer;
        exposed*=1.-.641*opaque*(.436+.44*drain+.213*rimFlash)*(.451+.531*metal);
        exposed+=clearView*(lamp+liftLight);
        float chargeDown=gauss((x-6.717)/2.367)*gauss((a-.33)/.211)*fog;
        float maskOut=gauss((ox-2.337)/1.641)*(.649+.311*shred);
        exposed*=1.-.601*chargeDown*maskOut*(.43+.47*lift+.27*lastLift);
        float brash=gauss((x+.13)/1.871)*gauss((a-.631)/.137);
        float3 arcLight=float3(.147,.441,.721)*brash*(.281+.713*tip)*(.181+.431*coldPhase+1.147*closed+.717*rimFlash);
        exposed+=arcLight;
        float lowwall=gauss((swellY+.711)/.637)*(.181+.819*near);
        float gateTime=gauss((f-889.3)/11.316)+gauss((f-906.617)/8.877);
        float above=gauss((swellY-.214)/.491);
        float offshoreDark=smoothstep(.171,1.199,swellY)*(.411+.593*smoothstep(.19,.831,tip));
        float edgeBreak=gauss((x-8.77)/1.337)*smoothstep(21.,34.,len);
        float3 lowBlue=float3(.021,.131,.283)*(.171+.846*tip)*(.296+.473*last+.417*gateTime);
        float3 pierce=float3(.046,.23,.927)*edgeBreak*offshoreDark*(.617+1.193*rimFlash+.793*closed);
        exposed+=lowBlue*lowwall*outside+pierce;
        float submerged=gauss((ox-.773)/.671)*gauss((swellY+.547)/.316);
        float trans=gauss((ox-.736)/1.263)*gauss((swellY+.313)/.936);
        float3 blueGreen=float3(.004,.273,.137)*trans*(.171+.891*tip);
        float3 yellowGreen=float3(.071,1.213,.241)*submerged*(.161+.81*shred);
        exposed+=(blueGreen+yellowGreen)*(.077+.361*openingHit+.111*atHeel);
        // 顶端水滴同时接受侧光与天空透光，水墙底部呈现被下一道浪遮住的冷色。
        float mistArc=gauss((ox-1.61)/3.714)*above*(.491+.517*shred);
        exposed+=float3(.077,.297,.613)*mistArc*(.117+.381*closed+.271*rimFlash);
        exposed*=1.-.211*gateTime*lowwall*(.241+.814*big)-.361*drain*below*(.373+.647*tip);
        exposed*=1.-.14*gauss((f-890.171)/10.42);
                // 白水向上分叉，隆起的膝甲在远端压出一条暗边，近端气泡留住深海绿。
        float retreat=smoothstep(909.,933.,f);
        float waveOff=gauss((f-910.613)/2.176)+.793*gauss((f-917.571)/1.336);
        float crownBand=gauss((swellY-.614-.191*shred)/.523);
        float crosswind=gauss((ox-1.117)/3.147)*(.41+.791*shred);
        float highRoof=smoothstep(.231,1.047,swellY+.231*(shred-.49));
        float eclipse=highRoof*smoothstep(20.,28.,len)*gauss((x-3.744)/4.017);
        float darkIron=gauss((x-.461)/1.49)*gauss((a-.311)/.241)*(.271+.711*away);
        float split=gauss((steel.x+3.347)/.147)*legMask;
        float shaftLight=gauss((steel.x+2.927)/.141)*legMask;
        float roofSun=gauss((f-907.31)/2.41)+.347*gauss((f-914.83)/1.737);
        float relief=gauss((swellY-.377)/.51)*(.317+.731*tip);
        float arch=gauss((x-6.71)/2.317)*gauss((a-.311)/.217);
        float path=gauss((swellY-.17-.331*(big-.317))/.73)*gauss((ox-2.1)/2.617);
        float lit=smoothstep(.311,.716,fineDrop);
        float3 harsh=float3(.971,1.476,1.397)*shaftLight*behindPlate*(.337+1.143*lit)*(.414+.931*waveOff+.461*roofSun);
        float3 lowMist=float3(.023,.071,.111)*crownBand*(.311+.711*big)*(.131+.471*waveOff);
        float interruption=saturate(.786*eclipse+.717*darkIron*smoothstep(22.,28.7,len)+.513*split+.516*arch);
        float coverMetal=interruption*(.841+.137*waveOff-.41*roofSun);
        float3 freshReflection=min(source,2.713)*(.337+.63*flecks);
        exposed=mix(exposed,lowMist+freshReflection*float3(.39,.47,.64),coverMetal);
        exposed+=harsh*(.141+.763*away)+trim*(.117+.217*waveOff)*legMask;
        clear=max(clear,interruption);
        float behind=gauss((ox-1.517)/3.1)*(.091+.83*shred);
        float topFeed=gauss((swellY-.397+.191*shred-.116*small)/.411);
        float3 flakes=float3(.143,.416,.713)*behind*topFeed*(.031+.347*waveOff+.137*retreat);
        float3 vapor=float3(.097,.427,.631)*crosswind*relief*(.163+.714*waveOff+.111*roofSun);
        float closing=gauss((f-945.617)/13.711);
        float2 rel=float2(ox-.714+.013*(f-941.),swellY+.271);
        float pulse=gauss((rel.y-.213*(tip-.491))/.266)*gauss(rel.x/.451);
        float angleArc=gauss((length(rel*float2(.876,1.37)+.173*float2(dust-.49,texture-.37))-.231)/.073);
        float diffuse=gauss((rel.y-.181)/.49)*gauss(rel.x/1.317);
        float3 prism=float3(.087,1.141,.361)*angleArc*pulse*(.137+.617*shred);
        prism+=float3(.079,.331,.319)*diffuse*(.416+1.071*clumps);
        float3 ice=float3(.041,.197,.361)*path*retreat*(.316+.611*shred);
        exposed+=vapor+flakes+ice+prism*(.113+.29*closing+.381*drain);
        exposed*=1.-.431*gauss((f-917.73)/1.614)*crownBand*(.643+.641*big);
        exposed*=1.-.247*gauss((f-884.37)/1.777)*above;
        // 退潮时装甲前的水帘裂成串流，厚浪散射蓝光，裂隙里能直接看见锚固件的反射与湿边。
        float wetSteel=legMask*smoothstep(-.047,.643,swellY+.236*(shred-.483)+.117*clumps);
        float patches=smoothstep(.19,.786,.591*clumps+.31*flecks+.426*big-.121);
        float drained=smoothstep(910.,927.,f);
        float renewed=saturate(wetSteel*(.227+.323*drained)*(.614+.476*patches));
        float3 salts=min(source,3.137)*float3(1.017,1.151,1.317)*(.431+.87*flecks);
        float3 azure=float3(.011,.037,.077)*(.346+.711*patches);
        exposed=mix(exposed,azure+salts,renewed);
        clear=max(clear,renewed);
        float granules=fb(shearFlow*11.91+.791*tip+float2(-.3,.4)*t);
        float gaps=smoothstep(.592,.871,.31*clumps+.391*texture+.613*granules+.117*flecks-.11);
        float dist=gauss((swellY-.471-.537*big)/.573)*smoothstep(.051,1.318,ox);
        float eddyPressure=drained*dist*(.191+.81*openingHit+.69*shred);
        float3 lipLight=float3(.081,.431,.913)*eddyPressure*(.029+1.046*gaps*gaps);
        float lowWind=smoothstep(3.6,6.8,ox)*gauss((swellY-.193)/1.571);
        exposed+=lipLight+float3(.019,.096,.241)*lowWind*drained*(.077+.713*gaps);
        exposed*=1.-drained*(1.-wetSteel)*(.107+.061*(1.-patches))*(1.-.913*gaps);
        exposed+=prism*(.461*closing+.817*drained)*(.791+1.131*gaps);
        c=mix(c,exposed,gain);
        scatter*=1.-clear*gain;
        spray.w=mix(spray.w,1.,clear*gain);
        spray.rgb*=1.-clear*gain;
    }
    if(g.cue.x==11.&&t*24.>813.){
        // 炉膛面向摄影机时按进气环的真实截面遮光。外圈下沿积冷水，灯芯的亮度保留下来。
        float fold=smoothstep(813.,832.,t*24.);
        float3 center=g.core.xyz;
        float3 sight=normalize(mulAxis(bones[0],float3(0.,-.103,.995)));
        float plane=dot(eye-center,sight)/max(.107,-dot(d,sight));
        float3 ray=(eye+plane*d)-center;
        float2 xy=float2(dot(ray,mulAxis(bones[0],float3(1,0,0))),dot(ray,mulAxis(bones[0],float3(0,.995,.103))));
        float radius=length(xy);
        float guard=fold*smoothstep(plane-2.4,plane-.231,len)*(1.-smoothstep(2.61,3.13,radius));
        float ember=smoothstep(.043,.64,c.r-max(c.g,c.b)*1.251);
        float cap=smoothstep(.191,.931,radius)*guard*ember;
        float high=smoothstep(-1.487,1.233,xy.y-.142*xy.x);
        float blade=1.-smoothstep(.16,1.47,c.r);
        float groove=gauss((radius-1.026)*4.476);
        float heat=.371+.736*high+.166*weather-.391*groove-.104*blade;
        c*=mix(float3(1.),float3(heat,.297+.597*high,.557),cap);
                // 炉口内层偏红，朝上的弧形鳍片露出少量橙色。排气口的底面和转轴背面都较暗。
        float steelArc=fract(.237+atan2(xy.y,xy.x)*2.069+.097*radius);
        float vane=1.-smoothstep(.017,.113,abs(steelArc-.47));
        float baffle=gauss((radius-1.693)/.743);
        float intake=gauss((radius-.979)/.171);
        float grain=skyNoise(float3(xy*7.1,.093*t),tex);
        float notch=guard*smoothstep(.41,.86,radius)*smoothstep(.031,.671,c.r-.813*c.b);
        float shadow=(1.-.173*vane*baffle-.83*intake)*(.314+.697*high)*(.816+.391*grain);
        c*=mix(float3(1.),float3(1.217,.627+.291*high,.331)*shadow,notch);
        float darkRing=guard*gauss((radius-1.111)/.176);
        float vent=guard*gauss((radius-1.936)/.793)*(.181+.716*grain)*high;
        c*=1.-.514*darkRing;
        scatter*=1.-.91*guard*smoothstep(.436,1.631,radius)*(1.-.713*vent);
        scatter+=float3(.684,.079,.0031)*vent*ember;
        // 热风沿着叶轮背板排出，内层先发橙光。近侧的高亮透过不均匀的水汽，薄雾把光带进右侧指缝。
        float hotView=smoothstep(819.,826.,t*24.);
        float ash=skyNoise(float3(xy*float2(3.61,1.57)+float2(-2.941,-1.137)*t,.67*t),tex);
        float gas=.71+.741*ash;
        float port=gauss((radius-1.47)/1.03)*guard;
        float heatShine=gauss((radius-.47)/.691)*guard;
        float drift=gauss((xy.y-.027*xy.x+.137)/.507)*gauss((xy.x-1.251)/2.076)*guard;
        float flame=hotView*(.41+.791*vent+.46*ember);
        scatter+=float3(.116,.021,.001)*port*gas*(.441+.941*(1.-high))*hotView;
        scatter+=float3(1.037,.197,.001)*heatShine*gas*flame;
        scatter+=float3(.431,.067,.0009)*drift*(.11+.891*ash)*flame;
        float openEdge=smoothstep(plane-2.14,plane-.637,len)*hotView;
        float ventEdge=gauss((radius-2.181)/.531)*(.117+.973*smoothstep(.12,1.697,xy.x));
        float lift=gauss((xy.y-1.419)/2.471)*gauss((xy.x-2.36)/1.317);
        scatter+=float3(.136,.024,.0009)*(ventEdge+lift*.741)*gas*openEdge;
        float revealed=gauss((xy.y-2.789)/1.941)*gauss((xy.x-3.846)/1.931)*hotView;
        float exhale=1.-smoothstep(836.,844.,t*24.);
        c*=mix(float3(1.),float3(.367,.394,.351),revealed*exhale);
        scatter*=mix(float3(1.),float3(.717,.629,.473),revealed*exhale);
        c+=float3(.073,.067,.031)*revealed*gas;
    }
    c=(c+scatter*mix(.344,1.,spray.w))*spray.w+spray.rgb;
    dst.write(float4(mix(c,water,g.storm.z),1.),id);
}
