// 水雾体积在两个模拟帧间插值。深度先约束积分区间，避免雾层穿过机体。
float4 integrateSpray(texture3d<float> earlier, texture3d<float> later,texture3d<float> noiseTex,float3 eye,float3 dir,float depth,constant U& g,float jitter,constant float4x4* bones){
    float t=g.eye.w;
    float fade=g.storm.w;
    if(fade<.0001)return float4(0.,0.,0.,1.);
    float3 lo=g.flow.xyz,hi=lo+g.flow.w*float3(256.,128.,256.);
    int region=int(g.weather.w);
    float3 va=(lo-eye)/dir,vb=(hi-eye)/dir;
    float3 a=min(va,vb),b=max(va,vb);
    float l=max(0.,max(a.x,max(a.y,a.z))),h=min(depth,min(b.x,min(b.y,b.z)));
    if(h<=l)return float4(0.,0.,0.,1.);
    float tr=1.;
    float3 result=0.;
    float fact=fract(t*24.);
    // 重复曝光使用不同的分层位移，沿视线按涌浪的局部尺度积分。遇到过厚的液膜仍限制最大步长。
    float slices=region==5?57.:region==6?71.:108.;
    float dl=max(.926*g.flow.w,(h-l)/slices);
    if(region==5)dl=min(.523,dl);
    if(region==6)dl=min(.417,dl);
    float3 sun=g.sun.xyz;
    float rim=pow(saturate(dot(dir,sun)),5.);
    float3 hot=float3(.573,.828,.961)*(1.+1.86*g.sun.w);
    float3 shade=float3(.026,.073,.099)*(1.+g.sun.w);
    for(float s=l+jitter*dl;s<h;s+=dl){
        float3 p=eye+dir*s;
        float3 uv=(p-lo)/(hi-lo);
        float2 density=mix(earlier.sample(linearEdge,uv,level(0)).rg,later.sample(linearEdge,uv,level(0)).rg,fact);
        float4 foamJet=0.;
        float plumes=0.,mist=0.;
        float4 spindrift=0.;
        float4 airPocket=0.;
        float conveyor=0.;
        if(region==5&&p.y<12.17){
            // 水体上方只有被扯断的液片。前翻时倾斜、跌落后被侧风吹散，每个体积单元沿光线累计遮挡。
            float2 local=p.xz-g.legB.xz;
            if(density.x<.017){
                // 近浪未形成时只开主峰所在的水域。其余区域仍按缓存的含气量决定是否积分。
                float extent=t<36.33?14.87:24.67;
                if(local.y>extent||local.y< -4.19||p.y<-.9)continue;
            }
            float4 wave=stepWave(p.xz,g.legB.xz,t);
            float x=local.x;
            float span=wave.z;
            float leg=gauss((x+4.71)/1.611);
            float left=gauss((local.y-4.741)/3.117)*leg;
            float charge=gauss((t-35.619)/.971);
            float rise=gauss((t-37.36)/.811);
            float aft=smoothstep(37.9,39.7,t);
            float2 fold=float2(x-3.461*t,span+.43*p.y);
            float swirl=fb(fold*float2(.796,1.047)+.477*p.y)-.491;
            float tongue=fb(float2(.431*x+.371*p.y,span-.311*x)+swirl-.444*t)-.491;
            float scatter=fb(fold*2.113+t*.419+1.691*tongue);
            float foam=wave.w*.791+.619+1.337*swirl+.991*tongue+.617*scatter;
            float over=p.y-foam;
            float stage=span-stepLip(x,wave.w,t)-.361+.337*over;
            float skin=gauss((stage+1.261*tongue)/(.927+.317*charge));
            float wet=gauss((over+.917)/(over>0.?.891:1.61));
            float boot=left*gauss((p.y-4.617)/2.19);
            float burst=gauss((x-1.746)/4.937);
            float kick=gauss((t-35.197)/.363)*gauss((x-1.481)/1.89);
            float fall=gauss((t-36.167)/.619);
            float slide=(.61+.386*charge+.144*fall+.37*rise)*(.77+.47*burst);
            float lip=skin*wet*slide*(.217+.891*scatter);
            float pocket=gauss((over-.287)/1.416)*gauss((stage+1.11)/1.863);
            mist=pocket*(.227+.31*fall+.261*rise+.517*aft);
            plumes=lip+boot*(.316+.617*scatter);
            foamJet=float4(boot,kick,burst,foam);
            if(local.y>13.1){
                float4 ret=stepReturn(local,t);
                float pulse=gauss((x+1.41)/3.19);
                float rise=p.y-ret.w-.431*swirl-.316*tongue;
                float rim=gauss((rise-.091)/.431)*gauss((ret.z-.571)/.841)*(.49+1.17*scatter)*ret.y;
                float haze=gauss((rise-.147)/.977)*gauss((ret.z-.719)/1.937)*(.46+.51*scatter)*smoothstep(875.,890.,24.*t);
                float anchor=gauss((x+.131+.029*(24.*t-890.))/2.413);
                plumes+=rim*(.711+.914*pulse);
                mist+=haze;
                foamJet=float4(rim,haze,anchor,ret.w);
            }
        }
        if(region==6&&p.y<10.4&&p.y>-.2&&t<24.821){
            // 破浪线前方与水下相撞的局部液膜，薄层沿风向越过镜面，一秒内回到液面。
            float f=24.*t;
            float tick=f-573.;
            float2 uv=p.xz-float2(-28.13,80.61);
            float x=dot(uv,float2(.743,.6693));
            float fwd=dot(uv,float2(-.6693,.743));
            float span=fwd-(.523*tick+.00626*tick*tick+.112*x-.0091*x*x);
            float time=t-24.;
            if(density.x<.017&&(abs(span-1.11)>3.9||abs(x+1.216)>11.2))continue;
            float2 map=float2(.741*x+.51*span-.17*p.y,.731*p.y+.319*x-.14*span);
            float wind=fb(map*1.916-float2(2.936,2.861)*time)-.47;
            float top=5.17+1.316*smoothstep(-.31,1.717,x)-.081*(f-581.)+.191*sin(2.131*x-.41*f)+.67*wind;
            float head=gauss((p.y-top)/.861)*gauss((span-.197+.347*wind)/.516);
            head*=smoothstep(578.61,581.313,f)*(1.-smoothstep(586.,589.,f))*smoothstep(-1.,.617,x);
            float jet=gauss((p.y-4.217+.243*x+1.391*wind)/.769)*gauss((span-.39+1.11*wind)/.831);
            jet*=gauss((f-585.47)/2.634)*gauss((x+4.87)/2.631);
            // 回浪先从左舷折返，离开焦外后重新露出右侧深色浪背。
            float axis=p.y-3.11+.479*x+.19*(f-590.)+.971*wind;
            float sweep=gauss(axis/.991)*gauss((span-1.39-.319*axis)/.891);
            float tail=gauss((f-591.79)/1.79);
            sweep*=tail*gauss((x+1.671)/2.437);
            plumes=.463*head+.753*jet+1.163*sweep;
            foamJet=float4(head,jet,sweep,wind);
            if(g.cue.x==8.){
                // 卷水的前坡和背风面在焦平面两侧分层。仅在波头被撕开时，蓝灯才照到被卷进浪里的气泡。
                float k=f-584.;
                float gust=gauss((k-1.117)/5.173);
                float comb=gauss((k-4.149)/.977);
                float skew=x+3.286-.33*k-.016*k*k;
                float waterline=p.y-4.031+.093*k+.017*k*k;
                float elbow=gauss((waterline+.179*skew+.526*wind)/1.083)*gauss((span-3.44+.316*waterline+.63*wind)/.86);
                float gauze=elbow*gauss((skew+.831)/1.041)*comb;
                gauze*=1.-smoothstep(-1.747,-1.119,x+.247*wind);
                float trace=gauss((p.y-5.496-.331*x+.033*k+.477*wind)/.391);
                float lip=gauss((span-1.316+.487*wind+.217*x)/.437);
                float wash=lip*trace*gust*gauss((x-.067)/2.314);
                float coil=gauss((p.y-4.756-.36*x+.181*sin(2.31*x-.21*k)+wind)/.37);
                float second=gauss((span-1.31-.551*wind)/.576)*coil*gauss((k-6.711)/1.719)*gauss((x+.127)/.47);
                float touch=gauss((waterline+.061*skew+.941*wind-1.151)/.497)*gauss((span-1.861+wind)/.717);
                touch*=gauss((skew-1.317)/1.673)*gust;
                spindrift=float4(gauze,wash,second,touch);
                plumes+=1.341*gauze+1.137*wash+1.117*second+.361*touch;
                // 浪唇中裹入的小气泡在掠角下散射来自托架的蓝光。水帘下沿由更深一层的回水遮挡。
                float bubble=gauss((p.y-5.271-.671*x+.096*(k-1.)-.311*wind)/.523);
                float cap=gauss((span-1.573+.33*wind)/.791)*gauss((x+.33)/1.436);
                float early=bubble*cap*gauss((k-.531)/4.571);
                float secondary=gauss((p.y-2.991+.19*x+.064*(k-6.114)-.231*wind)/.241);
                float surface=gauss((span-3.117+.44*wind)/.457)*smoothstep(-.47,.771,x);
                float glint=secondary*surface*gauss((k-6.017)/.841);
                float washout=gauss((p.y-3.519-.037*x-.317*wind)/.491)*gauss((span-3.983+.231*wind)/.616);
                washout*=gauss((k-4.171)/1.071)*(1.-smoothstep(-1.647,-.941,x));
                float topSpray=gauss((p.y-4.894-.177*x-.263*wind)/.29)*gauss((span-1.414+.214*wind)/.511);
                topSpray*=gauss((x-.257)/.373)*gauss((k-7.841)/1.537);
                airPocket=float4(early,glint,washout,topSpray);
                plumes+=.716*early+.684*glint+.463*washout+.817*topSpray;
                // 向前甩出的卷浪铺成平面，前缘在近焦外又被打成一层含气量更高的细沫。
                float spread=gauss((k-5.047)/.553);
                float beneath=3.071-.237*x+.041*x*x-.31*(span-4.17);
                float contact=gauss((p.y-beneath+.446*wind)/.376);
                float foamFringe=gauss((span-4.327)/.631);
                conveyor=spread*contact*foamFringe*(1.-smoothstep(-1.241,.219,x+wind*.47));
                float lift=gauss((k-3.173)/.743)*gauss((x+3.397)/1.113);
                conveyor+=lift*gauss((span-4.717+.31*wind)/.617)*gauss((p.y-3.741-.261*wind)/.534);
                plumes+=1.211*conveyor;
            }
        }
        // 外海的侧浪先被小腿切开，回流在背风侧相撞。含气量用于求光线穿出水帘后的透过率。
        float4 tornSea=0.;
        float3 surfIn=0.;
        float3 sleeve=0.;
        if(region==4&&g.cue.x==14.){
            float age=t-52.713;
            float3 lee=p-g.anchor.xyz;
            if(t<48.47&&p.y>-.73&&p.y<30.7&&abs(lee.x)<33.&&lee.z>-2.43&&lee.z<37.){
                // 水雾按浪头的速度平移。夹在两胫间的回流最先冒起，继之是左腿带起的几条弧形水脊。
                float bow=t-43.686;
                float stride=t-45.587;
                float lamp=gauss((stride-.014)/.664);
                float first=gauss(bow/.834);
                float3 loc=p*float3(.346,.276,.169)+stride*float3(2.941,-.713,-2.171);
                float field=skyNoise(loc,noiseTex);
                float small=skyNoise(shear(loc*2.739)+.661*field,noiseTex);
                float pressure=smoothstep(.321,.761,.677*field+.391*small);
                float curl=1.637*sin(lee.x*.587+lee.z*.23-.631*p.y-.971*stride)+6.763*(field-.49)+2.417*(small-.47);
                float foamTop=2.413+1.131*bow-4.904*bow*bow-.361*abs(lee.x+2.411);
                float front=gauss((lee.z-10.661-4.27*bow-.817*curl)/5.561);
                float spill=gauss((lee.x+2.517+.341*p.y+curl)/8.741)*gauss((p.y-foamTop-.717*curl)/3.713);
                float x=lee.x-8.217+.451*(p.y-11.63)+.613*curl;
                float y=p.y-10.641-2.917*stride+4.904*stride*stride;
                float edge=gauss((lee.z-10.317+.316*y-1.331*stride+.761*curl)/4.917);
                float falling=gauss((x-.737*stride)/3.161)*gauss((y-.447*curl)/8.347);
                float chaff=gauss((x-3.791-.31*y)/6.917)*gauss((y+.741*curl)/6.71);
                float ledge=gauss((y-.311*lee.x+6.217-.677*curl)/4.37)*gauss((x-2.113)/9.17);
                float sail=gauss((lee.x-18.343+1.217*bow+.913*(p.y-17.)+.611*curl)/5.37);
                float arm=gauss((lee.z-11.716-9.611*bow+.233*curl)/5.141)*gauss((p.y-17.31+3.616*bow-.314*curl)/4.317);
                float comb=gauss((lee.x+24.113-.31*(p.y-14.111)+.53*curl)/3.11);
                float drip=gauss((lee.z-5.113-.59*curl)/4.117)*gauss((p.y-11.317-.314*curl)/8.271);
                float grave=gauss((lee.x-11.671+.371*y)/4.931)*gauss((t-46.713)/.936);
                float high=gauss((p.y-15.611+.794*curl)/7.771);
                float plume=spill*front*first;
                float emulsion=lamp*edge*(falling+.166*chaff+.169*ledge)+grave*high*edge*.161;
                float veil=arm*sail*first+comb*drip*first*.397;
                // 前涌的白水被胫甲分开。重水脊抛起后先落下，风吹薄的外缘吊得更久。
                float arcTime=bow+.187;
                float flare=gauss((arcTime-.137)/.744);
                float track=lee.x+6.079+.127*p.y-1.447*arcTime;
                float peak=6.217+1.67*arcTime-4.904*arcTime*arcTime-.717*abs(track);
                float wind=lee.z-10.361-2.317*arcTime+.341*p.y;
                float combing=gauss((p.y-peak-1.131*curl)/2.397)*gauss((wind+.671*curl)/4.171);
                float slide=gauss((track-1.071*curl)/5.633)*gauss((p.y-peak-.176*curl+.737)/4.317);
                float crest=gauss((wind+.217*track+.341*curl)/2.91)*slide;
                plume=plume*.41+flare*(.617*combing+.971*crest);
                // 背光透过手腕甩出的水，在细薄边缘形成弧光。手掌往下压时水向外散开。
                float arch=14.613-3.86*bow-4.904*bow*bow-.034*pow(abs(lee.x-15.371),2.);
                float toss=gauss((p.y-arch+.661*curl)/3.911)*gauss((lee.x-14.73-5.911*bow+.316*p.y)/7.61);
                float spray=toss*gauss((lee.z-14.491-6.49*bow+.531*curl)/3.317);
                veil+=1.791*spray*first+comb*drip*first*.981;
                float blade=skyNoise(shear(loc*5.313+curl*.113),noiseTex);
                float fragments=smoothstep(.347,.741,.461*blade+.316*small+.284*field);
                float hush=.041+1.53*pressure*pressure*(.191+1.741*fragments);
                surfIn=float3(plume*1.471,emulsion*1.213,veil*.309)*hush;
                mist+=dot(surfIn,float3(1.));
            }
            if(t>48.764&&t<52.61&&p.y>3.171&&p.y<53.71&&abs(lee.z)<36.11&&abs(lee.x)<39.41){
                // 后肩拦住一部分横雨。两股水从肩腋的开口和外侧灯架分开坠落，
                // 在后背与手肘之间相互错开，取材质深度作为积分终点。
                float stage=t-49.861;
                float a=smoothstep(48.764,49.49,t)*(1.-smoothstep(50.611,52.61,t));
                float3 local=(float4(p-bones[0][3].xyz,0.)*bones[0]).xyz;
                float3 uv=local*float3(.447,.087,.337)+stage*float3(1.317,1.731,.517);
                float chunk=skyNoise(shear(uv),noiseTex);
                float strand=skyNoise(uv*float3(3.471,1.417,2.341)+.317*chunk,noiseTex);
                float wisps=smoothstep(.327,.713,.747*chunk+.313*strand);
                float wind=(chunk-.491)*4.37+(strand-.471)*1.16;
                float fall= -local.y-3.317;
                float shadow=gauss((fall-10.631)/9.717)*smoothstep(-1.417,2.316,fall);
                float slip=gauss((fall-15.137)/8.173);
                float palm=gauss((local.z+6.747-.317*fall+.73*wind)/4.136);
                float side=gauss((local.x+9.437+.317*fall+.777*wind+1.131*stage)/3.17);
                float fold=gauss((local.x+10.217+.547*fall-.363*wind)/2.671);
                float arm=gauss((local.x+16.917+.481*fall+.833*wind)/6.137);
                float pool=gauss((local.z+8.437+.241*fall-.931*wind)/6.737);
                float y=7.662-local.y;
                float3 delta=local-float3(-17.188,7.662,-8.859);
                float3 light=normalize(float3(-.561,-.859,-.249));
                float dist=dot(delta,light);
                float size=.737+.151*max(0.,dist);
                float ray=gauss(length(delta-dist*light)/size);
                float haze=smoothstep(-.611,1.137,dist)*gauss((dist-5.941)/10.216);
                float glint=haze*ray*(.317+.941*wisps)*gauss((y-5.67)/10.317);
                float dark=gauss((local.z+3.631+wind)/3.173);
                float launch=gauss((t-49.77)/.577);
                float close=gauss((t-50.31)/.977);
                float wrist=gauss((local.x+18.761-.263*fall+wind)/9.411);
                float low=gauss((p.y-12.61+.193*local.x-.836*wind)/5.311)*gauss((local.z+10.477-.33*wind)/9.71);
                float sway=.073+1.447*wisps*wisps;
                float water=(.371*side*shadow*palm+.183*fold*slip*dark+.061*arm*pool*slip)*sway;
                float spread=low*(.413+.591*wrist)*(.163+.731*wisps);
                sleeve=a*float3(water*(.441+.357*launch),glint*.144,spread*(.083+.116*launch+.091*close));
                mist+=dot(sleeve,float3(1.));
            }
            if(t>49.04&&p.y>1.116&&p.y<46.1&&abs(lee.z)<54.&&abs(lee.x)<49.){
                float ramp=smoothstep(49.04,49.43,t);
                float gust=gauss((t-52.71)/.871);
                float fall=gauss((t-54.31)/.971);
                float crest=gauss((t-50.633)/.831);
                float turn=gauss((t-51.619)/.717);
                float spray=gauss((t-55.27)/.67);
                float3 uvw=p*float3(.213,.276,.141)+age*float3(1.719,-.963,1.547);
                float shroud=skyNoise(uvw,noiseTex);
                float wind=sin(lee.x*.316+lee.z*.137+age*3.17)*1.517+8.341*(shroud-.51);
                float3 bed=lee+float3(.379*p.y+3.729*age,wind,1.137*wind);
                // 大浪先撞右肘，随后越过腰部顶住另一侧。初速来自入射波，受重力落回近处的凹谷。
                float height=21.213+5.171*age-4.906*age*age;
                float y=p.y-height;
                float drop=t-54.187;
                float y1=p.y-21.973-1.931*drop+4.906*drop*drop;
                float west=gauss((lee.x+11.917+.147*y-.217*bed.y)/7.613)*gauss((lee.z+9.217+.549*y+.891*wind)/6.457);
                float east=gauss((lee.x-14.837+.391*y1-1.141*wind)/10.111)*gauss((lee.z+11.411-.467*y1+.636*wind)/7.761);
                float core=gauss((lee.x+1.917-.214*y+wind)/12.361)*gauss((lee.z+16.967-.261*y-.913*wind)/8.813);
                float arc=lee.x-.264*lee.z+wind;
                float lip=gauss((p.y-5.771-.347*abs(arc)-1.376*wind)/3.847);
                float outflow=gauss((abs(arc)-22.83)/14.46)*gauss((lee.z+3.317-.417*p.y-.573*wind)/7.921);
                float across=gauss((p.y-15.413-.136*lee.x+1.314*wind)/6.716);
                float haze=gauss((lee.x+16.877+wind)/6.167)*gauss((lee.z-3.961)/7.761)*across;
                float heel=gauss((lee.z+11.967+5.936*(t-50.41)+.681*lee.x+1.71*wind)/7.613)*gauss((p.y-5.616-.391*lee.x)/4.311)*gauss(lee.x/22.13);
                float wave=gauss((y-.774*wind)/5.447)*west*gust;
                float veil=gauss((y1+.899*wind)/5.679)*east*(fall+.317*turn);
                float charge=west*gauss((p.y-12.119-1.123*wind)/9.936);
                float spit=core*gauss((p.y-16.917-.747*wind)/10.717);
                float body=wave*2.16+veil*2.019+charge*(turn+.741*gust)+spit*(.491*gust+.597*fall+.31*spray);
                float flank=outflow*lip*(.57*crest+.59*turn+.78*gust+.46*fall+.676*spray);
                float rolls=smoothstep(.321,.687,shroud);
                float split=gauss((wind+.137*lee.x-.416*lee.z-1.771*sin(lee.x*.59+t*2.11))/2.343);
                float striate=(.191+.961*split)*(.117+.861*rolls);
                tornSea=ramp*float4(body*(.307-.119*gust),flank*(.12+.21*fall),heel*(.137*crest+.149*turn),haze*(.21*crest+.137*turn+.166*gust))*striate;
                mist+=dot(tornSea,float4(1.));
            }
            if(t>50.14&&p.y>1.14&&p.y<55.61&&abs(lee.x)<55.63&&lee.z<3.31&&lee.z> -63.11){
                // 浪头冲上手臂后，平铺的水片被腕部带离海面，在横风中翻断。扩散后的小液滴接住边灯的光。
                float pass=smoothstep(50.14,51.31,t)*(.137+.861*smoothstep(51.796,52.57,t));
                float3 uvw=lee*float3(.231,.174,.171)+float3(-.761,1.471,1.841)*age;
                float billow=skyNoise(uvw,noiseTex);
                float streak=skyNoise(shear(uvw*2.773)+1.67*billow,noiseTex);
                float wind=(billow-.491)*7.131+(streak-.571)*2.93;
                float x=lee.x-.257*wind;
                float y=p.y+.683*wind;
                float z=lee.z+.317*wind;
                float left=gauss((t-52.739)/.947);
                float right=gauss((t-54.371)/1.117);
                float pulse=gauss((t-51.647)/.811);
                float height=13.97+6.731*gauss((t-53.771)/1.137);
                float mouth=gauss((x+3.111+.61*y+wind)/13.31)*gauss((y-23.414-2.67*age+4.91*age*age)/8.11);
                float fall=age-1.773;
                float air=gauss((x-17.71-.17*y+.411*wind)/11.43)*gauss((y-24.138-2.19*fall+4.91*fall*fall)/7.347);
                float mass=gauss((x+1.417+.617*wind)/20.137)*gauss((y-height)/8.417);
                float arc=gauss((z+21.79+.341*x+.291*y+.971*wind+4.671*age)/6.431);
                float down=gauss((z+16.67-.447*x+.416*y-1.314*wind+7.11*fall)/8.417);
                float roll=gauss((z+18.13+1.317*wind+4.741*age)/11.961);
                float low=gauss((y-8.671-.117*x+wind)/5.117)*gauss(x/31.131);
                float branch=gauss((y-15.1-.17*x+2.71*wind)/6.311)*gauss((x-17.31)/19.37);
                float fan=gauss((z+35.611+.217*x+.117*y-.617*wind+4.311*age)/13.381);
                float salt=smoothstep(.291,.731,.713*streak+.391*billow);
                float spool=(.673+.411*salt+.316*sin(wind+2.13*age));
                float spray=mouth*left*arc+air*right*down;
                float body=mass*roll*(.516+.079*pulse)+low*fan*(.71+.217*right)+branch*down*.437;
                float led=gauss((x+16.71+.917*wind)/3.117)*gauss((y-22.637)/6.713)*gauss((z+12.117+.491*y+.766*wind)/6.437);
                float shore=gauss((x-12.31-.316*y+.417*wind)/11.617)*gauss((y-19.611)/6.937);
                // 水片的两侧被拉薄，中段保留较宽的包裹面。大滴从浪尖溅出，落到水膜上游。
                float strand=gauss((z+19.42+.371*x+.611*wind+6.117*age)/7.11);
                float erode=gauss((y-18.77-.316*x+2.37*age+3.17*age*age)/5.41);
                float rim=gauss((y-14.719+.27*x-.711*wind)/5.514)*gauss((x+6.117+2.17*age)/24.77);
                float shade=gauss((x-1.47)/24.27)*gauss((y-12.31)/7.167);
                float sheet=gauss((z+27.77-.21*x+5.91*age+wind*.317)/5.437);
                body+=strand*(.391*erode+.761*rim)+sheet*shade*.886;
                spray+=.736*strand*rim*(left+.716*right);
                float gap=smoothstep(1.14,4.117,p.y)*(1.-smoothstep(-9.,3.31,lee.z));
                spindrift=pass*gap*spool*float4(spray*.103,body*.073,led*(.014+.043*left+.031*right),shore*fan*(.037+.09*right));
                // 两次反射浪在后背两侧依次抬高，卷过手肘后失去支撑。上缘的含气面很薄，浪腹更暗，进风面先被撕开。
                float rebound=t-54.493;
                float after=t-52.753;
                float wakeX=lee.x-20.191+6.147*rebound;
                float surgeX=lee.x+17.41+3.776*after;
                float wakeY=p.y-29.441-2.71*rebound+4.906*rebound*rebound;
                float surgeY=p.y-32.147-4.41*after+4.906*after*after;
                float lay=lee.z+24.381+10.31*rebound;
                float curl=lee.z+16.917+8.21*after;
                float softWave=wind*.677+1.361*streak;
                float darkBody=gauss((wakeX+.471*wakeY+.717*softWave)/11.337)*gauss((wakeY+9.731-.761*softWave)/9.717);
                float arch=gauss((surgeX-.171*surgeY+.441*softWave)/7.37)*gauss((surgeY+6.67+.516*softWave)/9.717);
                float longRoll=gauss((lay-.427*wakeX-.374*wakeY+softWave)/7.916);
                float shortRoll=gauss((curl+.437*surgeX-.31*surgeY-softWave)/6.217);
                float trail=gauss((wakeY+.637*abs(wakeX-2.17)-.871*softWave)/2.713);
                float ray=gauss((surgeY+.517*abs(surgeX+.217)+.641*softWave)/3.37);
                float fold=gauss((wakeX-2.173-.217*wakeY+3.13*rebound)/8.061);
                float foamWest=gauss((surgeX+.317*surgeY+.416*softWave)/7.33);
                float flash=gauss(rebound/1.31)*longRoll;
                float early=gauss(after/.87)*shortRoll;
                float mill=gauss((lee.x-5.77-.131*softWave)/17.671)*gauss((p.y-18.71-.013*lee.x*lee.x+.817*softWave)/4.617);
                float apex=gauss((lay+6.941+.173*lee.x+.437*softWave)/6.917);
                spindrift.x+=gap*(.103+.291*salt)*(.941*flash*fold*trail+.56*early*foamWest*ray+.469*apex*mill*right);
                spindrift.y+=gap*(.093+.271*salt)*(darkBody*flash+arch*early*.816);
                spindrift.z+=gap*(.007+.039*salt)*early*ray*foamWest;
                // 反射浪与尾流交汇后，靠左的卷边先越过肘轴，另一侧的薄水片稍晚跨过脊背。
                // 以各自出水时刻计算抛物线。向外扩张的浪峰由风切和涡丝分开，浪腹透出更深的海色。
                float over=t-54.287;
                float pinch=gauss((over+.067)/.881);
                float side=-11.37+8.47*over;
                float hat=37.03+3.73*over-4.905*over*over;
                float horiz=lee.x-side;
                float cross=lee.z+27.137+11.74*over+.141*horiz;
                float vein=skyNoise(shear(uvw*5.211+2.3*billow)+.491*wind,noiseTex);
                float frost=(vein-.437)*4.61;
                float valley=gauss((lee.x-1.917+4.17*over)/13.47);
                float rope=hat-.147*abs(horiz-4.271)+1.917*wind+1.313*frost-9.713*valley;
                float rimZ=cross-.451*(p.y-31.)+.417*wind-.673*frost;
                float rimY=p.y-rope;
                float plane=gauss(rimZ/6.317)*gauss((horiz-6.17)/22.931);
                float lip=gauss(rimY/2.713)*gauss((rimZ+2.371+frost)/4.671);
                float layer=plane*gauss((rimY+5.371)/6.913);
                float bodyWave=gauss((cross+1.673-.111*wind)/12.317)*gauss((horiz-6.47)/25.411)*gauss((rimY+13.917)/8.434);
                float fineLip=gauss((p.y-rope-2.14-.64*wind)/4.61)*gauss((rimZ+2.619)/6.776)*gauss((horiz-6.17)/23.816);
                float surfEdge=smoothstep(11.,21.,p.y)*(1.-smoothstep(48.7,55.31,p.y));
                float extent=pinch*surfEdge*gap*(.231+.611*salt+.381*vein)*(1.-.44*valley);
                spindrift.x+=extent*(.133*layer+.203*lip*gauss((horiz-6.17)/27.336)+.031*fineLip);
                spindrift.y+=extent*(.251*bodyWave+.197*layer);
                spindrift.z+=extent*.039*lip;
                spindrift.w+=extent*.047*(fineLip+.316*layer);
                // 左肘下的回流被主浪推回，先贴着肘甲上行，再沿着风向抽成一片横向的水幕。
                float dip=t-51.877;
                float hi=gauss(dip/.423);
                float crestZ=lee.z+18.417+.237*lee.x+5.617*dip+.79*wind;
                float sag=gauss((lee.x+13.741-4.67*dip)/16.311);
                float ramp=17.71+.177*lee.x+5.317*dip-4.906*dip*dip+1.61*wind+.711*frost;
                float surf=gauss((p.y-ramp)/6.117)*gauss((crestZ+.376*p.y)/7.341);
                float brim=gauss((p.y-ramp-5.81)/3.91)*gauss((crestZ+.471*p.y+2.31)/6.317);
                float leap=hi*gap*sag*(.167+.631*salt+.361*vein);
                spindrift.x+=leap*(.119*surf+.136*brim);
                spindrift.y+=leap*.176*surf;
                float fanAge=t-50.381;
                float highSide=gauss(fanAge/1.131)*gauss((x+21.317-.437*y+2.1*fanAge)/13.611);
                float armMist=gauss((lee.z+11.131-.417*x+3.71*fanAge+wind)/8.31);
                float veilHeight=gauss((y-11.717+.227*x-1.37*wind)/9.611);
                spindrift.w+=gap*highSide*armMist*veilHeight*(.017+.091*salt);
                // 背灯的流明有限，肩高以上的气雾随横风散开；较厚的下层贴水向前翻涌。
                float pierce=gauss((lee.x+4.61-.136*lee.z)/19.71)*smoothstep(14.16,28.317,p.y);
                float spent=gauss((t-51.661)/.613)+.71*gauss((t-52.861)/.76)+.437*gauss((t-54.116)/.917);
                spindrift*=1.-saturate(pierce*spent*.777);
                // 机背开始缩小时，一片被后脚翻起的水沿迎风方向向左倾倒。浪尖在空中变薄，前沿先碎成细雨。
                float curlTime=t-54.811;
                float kick=gauss(curlTime/.961);
                float flight=lee.x-22.317+7.137*curlTime;
                float slope=lee.z+17.31+.236*flight+9.14*curlTime+.416*softWave;
                float apexHeight=39.97+1.431*curlTime-4.906*curlTime*curlTime;
                float streamY=p.y-apexHeight+.773*abs(flight)+.117*flight+.913*softWave+.596*frost;
                float stem=gauss((slope+1.073-.337*streamY)/4.617);
                float rimFold=gauss((streamY+.617*frost)/1.481)*stem;
                float tail=gauss((streamY+5.716)/4.377)*gauss((slope+.171*streamY)/4.371);
                float trough=gauss((p.y-16.771+.317*flight-.411*wind)/11.617);
                float massSide=gauss((slope+2.311)/7.61)*trough;
                float wrap=gauss((flight-.316*streamY-1.71)/8.91);
                float amount=kick*gap*wrap*(.473+.527*salt)*smoothstep(3.7,9.,p.y);
                float baseLine=gauss((lee.x-17.41+.137*p.y)/24.47)*smoothstep(8.131,23.417,p.y);
                spindrift*=1.-.613*kick*baseLine;
                spindrift.x+=amount*(.513*rimFold+.091*tail);
                spindrift.y+=amount*(.387*tail+.271*massSide);
                spindrift.z+=amount*.039*rimFold;
                mist+=dot(spindrift,float4(1.));
            }
        }
        if(density.x<.017&&plumes+mist<.016)continue;
        float3 flow=p*float3(.51,.38,.39)-t*float3(2.731,-.531,-4.981);
        if(region==5)flow=p*float3(1.317,.947,1.716)-t*float3(3.47,1.317,6.84);
        if(region==6){
            // 细密涡流沿斜向浪头平移，纹理在波顶被拉长，在翻卷端折回。
            float f=t*24.-573.;
            float speed=.523*f+.00626*f*f;
            float2 uv=p.xz+float2(.6693,-.743)*speed;
            float along=dot(uv,float2(-.6693,.743));
            float side=dot(uv,float2(.743,.6693));
            flow=float3(side+.411*p.y,1.469*p.y,along+.163*p.y)*1.839+float3(t*1.961,-t*2.711,0.);
        }
        if(region==3)flow=p*float3(2.17,2.361,1.964)-t*float3(4.61,-2.71,1.31);
        float big=skyNoise(flow,noiseTex);
        float small=skyNoise(flow*2.391+big,noiseTex);
        float med=skyNoise(flow*5.117+small,noiseTex);
        float fine=skyNoise(flow*13.481+med,noiseTex);
        float foam=.48*big+.27*small+.157*med+.093*fine;
        float rho=3.49*sq(density.x)*(.071+1.73*smoothstep(.29,.698,foam));
        float crestShare=skyNoise(p*float3(.081,.093,.042)+float3(-.319*t,12.,.143*t),noiseTex);
        float breakup=smoothstep(.24,.776,crestShare);
        float alpha;
        float3 lit;
        if(region==5){
            // 波尖获得背光，厚水下的光程衰减更快。被支腿挡住的液片不能把受光面涂满。
            float3 off=p-g.legB.xyz;
            float direct=gauss((p.y-5.17)/4.271);
            float washout=gauss((t-35.731)/1.074);
            float flare=gauss((t-37.121)/.871);
            float ebb=smoothstep(37.831,39.71,t);
            float flash=gauss((t-38.83)/.866);
            float x=off.x;
            float cover=gauss((x+4.177)/1.736);
            float streak=gauss((off.z-7.37)/4.117);
            float stratum=gauss((p.y-foamJet.w+.209)/1.713);
            float neck=gauss((p.y-foamJet.w-1.119)/1.747);
            float tip=gauss((p.y-foamJet.w+.477)/.734);
            float tunnel=gauss((x+.416)/4.171);
            float pulse=gauss((t-36.416)/.833);
            float porthole=gauss((x+1.)/2.314)*gauss((p.y-2.731)/1.173);
            float fluff=smoothstep(.336,.674,.336*small+.117*fine+.167*med+.47*big);
            float high=smoothstep(.277,.666,.161*foam+.613*big+.183*med);
            float channel=smoothstep(.321,.664,foam+.147*(med-.5)+.114*(small-.5));
            float solar=direct*(.177+.643*density.y+.726*fluff)*(.411+.643*neck+.576*stratum);
            solar*=.091+.941*channel+.551*med;
            float3 blue=float3(.237,.712,1.217)*(.151+.331*washout+.434*flare+.517*flash);
            lit=float3(.011,.047,.113)+blue*solar;
            lit+=float3(.041,.396,.531)*porthole*ebb;
            lit+=float3(.049,.173,.341)*cover*direct*(.17+high);
            float threads=smoothstep(.31,.701,.541*foam+.347*med+.223*fine);
            float veil=plumes*(.061+2.174*threads)*(.37+.79*high);
            float cloud=mist*(.029+.197*fluff);
            float reflecting=tip*(.39+.781*threads)+.363*neck;
            float strength=.417+washout*.713+flare*.796+flash*.317+.441*ebb;
            float3 sheet=blue*(.17+reflecting*(.217+.729*foamJet.z+.291*neck+.411*high));
            sheet+=float3(.647,2.141,2.773)*foamJet.y*stratum;
            sheet+=float3(.043,.219,.436)*foamJet.x*(.417+.917*high);
            sheet+=float3(.036,.29,.617)*cover*solar;
            sheet+=float3(.011,.117,.136)*tunnel*(.413+.611*flare);
            sheet*=.41+.893*threads;
            float face=smoothstep(2.97,5.291,p.y);
            float side=gauss((x+4.473)/2.417);
            float guard=1.-.417*side*gauss((t-35.319)/.817);
            float recover=gauss((t-36.364)/.561);
            float topFace=1.-smoothstep(4.17,8.34,x);
            float plume=gauss((x-.917)/2.741);
            float highlight=gauss((t-35.291)/.46)*gauss((x-.673)/2.184);
            float yOffset=p.y-foamJet.w;
            sheet*=strength*guard*(.431+.616*face+.276*topFace)*(.453+.371*plume+.381*recover+.371*flash);
            sheet+=float3(.514,.891,1.291)*highlight*stratum;
            lit*=.391+.799*guard;
            float emergence=1.-.741*smoothstep(36.713,37.311,t)*gauss((x+.417)/1.747)*gauss((p.y-2.77)/1.173);
            float topSide=.247+.947*smoothstep(-1.611,.611,yOffset);
            float dose=emergence*rho*(.044+.057*washout+.046*ebb)*fade*(.184+.993*channel)*(.151+.846*stratum+.41*cover);
            float water=(veil*.491+cloud*.814)*emergence*topSide;
            float main=gauss((t-35.367)/.467);
            float shaft=gauss((t-36.13)/.694);
            float spill=gauss((x+.891)/2.41)*gauss((p.y-3.41)/1.417)*(.141+flare+.913*flash+.897*ebb);
            sheet+=float3(.084,.496,.771)*spill;
            float rear=gauss((x-4.17)/3.714)*ebb;
            sheet*=1.-.511*main;
            float bodyShade=gauss((x+.417)/3.471)*gauss((t-36.)/.733);
            water*=1.-.471*bodyShade;
            dose*=1.-.517*bodyShade;
            float shallow=gauss((x+2.941)/3.41)*smoothstep(37.741,38.77,t);
            dose*=1.-.711*shallow;
            sheet*=1.-.614*shallow;
            lit*=1.-.431*shallow;
            lit+=float3(.143,.316,.557)*neck*shaft*tunnel;
            lit+=float3(.119,.433,.677)*spill;
            water*=.347+.923*smoothstep(.286,.677,big+.167*(small-.5));
            float catchWave=gauss((t-39.077)/.473)*gauss((off.x+.371)/3.673);
            water*=1.-.716*catchWave;
            dose*=1.-.697*catchWave;
            if(off.z>13.1){
                float hero=foamJet.z;
                float arc=hero*gauss((p.y-foamJet.w+.63)/.457)*gauss((t-37.416)/.641);
                float cloud=gauss((p.y-foamJet.w-.31)/.71)*(.23+1.41*threads);
                float offset=.59+.381*big+.217*threads;
                float3 brine=float3(.023,.133,.226)*(.291+.681*offset);
                float power=.513+.743*hero+.14*sin(1.691*t);
                float3 upper=float3(.178,.512,.876)*power*(.267+1.27*foamJet.x)*cloud;
                float3 side=float3(.073,.317,.449)*hero*offset;
                sheet=brine+upper+side;
                lit=brine+.63*upper+side*.57;
                water=(.417*veil+.713*cloud*mist)*(.831-.51*arc)*(.317+.796*fluff);
                dose=rho*.091*fade*(.257+channel)*(.681-.391*arc);
                float opt=1.-.314*ebb;
                float near=gauss((x+1.131)/1.596);
                float lateral=exp(-1.511*max(0.,p.y-foamJet.w-.19));
                sheet*=opt*(.716+.389*near)*(.536+.491*lateral);
                lit*=opt*(.617+.411*near)*(.571+.451*lateral);
                water*=.641+.417*near;
            }
            // 前一股浪回落时，贴近装甲的水幕缺口随流向右推进。背光先穿过细沫，再照到成股的水柱。
            float f=t*24.;
            float clear=gauss((f-882.6)/18.41);
            float charge=gauss((f-858.3)/17.13);
            float lift=gauss((f-905.1)/11.157);
            float tail=smoothstep(910.7,941.3,f);
            float crest=smoothstep(1.7,6.73,p.y);
            float veilBack=(1.-smoothstep(11.31,16.717,off.z));
            float ridge=gauss((off.x+4.341)/2.317)*veilBack;
            float shield=gauss((off.x-1.219)/3.74)*veilBack*(.217+.711*tail);
            float pack=smoothstep(.328,.791,.491*big+.281*med+.217*fine+.137*small-.033);
            float curl=smoothstep(.17,.817,.317*med+.441*small+.419*big-.093);
            float ripple=gauss((off.x-1.59)/3.313)*gauss((p.y-5.44)/1.971);
            float white=ripple*.51*charge+ridge*(.171+.371*lift)+clear*.191+lift*.239;
            float through=saturate(.171+.69*density.y+.391*crest);
            float3 skyLight=float3(.217,.57,.941)*(.033+.517*white)*(.231+curl)*(.471+through);
            float3 fill=float3(.073,.334,.469)*(.047+.391*white)*(.327+.474*pack)*through;
            sheet=sheet*(.447+.497*pack)+skyLight+fill;
            lit=lit*(.391+.647*pack)+skyLight*.671;
            float windward=1.-.541*tail*veilBack*crest-.213*shield;
            water*=windward*(.347+1.031*pack);
            dose*=windward*(.481+.799*curl);
            // 左侧两条筋条把浪分成一股高喷和一股回卷。厚处延长水中的光程，脱离液片后沿风向分岔。
            float sidePad=gauss((x+5.643+.11*sin(2.631*t)) / 2.876)*gauss((off.z-4.391)/3.917);
            float sideLight=gauss((p.y-6.577)/2.919)*(.091+.971*smoothstep(861.,892.,f));
            float whiteLip=gauss((p.y-6.117)/1.617)*gauss((x+2.916)/3.46)*veilBack;
            float grit=smoothstep(.261,.84,.431*small+.371*med+.331*fine+.217*(big-.517));
            float lace=.113+1.131*grit;
            float kicker=.271+.741*gauss((f-889.)/7.67)+1.111*gauss((f-911.)/7.171);
            float leak=sidePad*sideLight;
            float glint=gauss((x+3.471)/.677)*gauss((p.y-5.711)/2.184)*veilBack;
            float3 steel=float3(.213,.617,1.077)*(.243+.74*kicker);
            float3 crestWhite=steel*(.931*leak+.761*glint*lift+.417*whiteLip*clear);
            sheet+=crestWhite*lace;
            lit+=crestWhite*(.433+.691*grit);
            dose*=1.+leak*2.614*lace;
            // 主峰的透光边在侧向倒下后收窄。迎镜的回浪透出一条青色亮边，低处尽量保留深蓝。
            float run=gauss((off.z-17.711)/3.631);
            float near=smoothstep(882.,913.,f);
            float rip=gauss((x+2.13)/2.517)*gauss((p.y-3.671)/.917)*run;
            float3 frontLight=float3(.131,.34,.337)*near*rip*(.291+.991*grit);
            sheet+=frontLight;
            lit+=frontLight*.91;
            float jet=smoothstep( -4.19,2.31,x)*veilBack*gauss((p.y-5.11)/1.491)*charge;
            float gap=1.-.177*jet*(.96-.571*pack);
            water*=gap;
            dose*=gap;
            float boost=1.-.261*gauss((f-869.)/14.317)*gauss((x+4.19)/2.79);
            float wall=gauss((f-851.61)/8.713)*gauss((x+.176)/2.031)*gauss((p.y-6.461)/1.579);
            lit+=float3(.691,1.691,2.517)*wall*(.194+.716*pack);
            sheet+=float3(.781,2.071,3.47)*wall*(.217+1.073*pack);
            float lead=.441*gauss((f-855.)/13.173)+.46*gauss((f-873.)/12.317);
            float airy=smoothstep(2.4,5.17,p.y)*gauss((off.z-9.317)/4.91);
            float airLight=lead*airy*(.43+.718*grit);
            sheet+=float3(.171,.691,1.196)*airLight;
            lit+=float3(.171,.471,.963)*airLight;
            dose*=1.+.971*lead*airy;
            water*=1.+1.131*lead*airy;
            sheet*=boost;
            lit*=boost;
            // 遮住灯口的水柱越厚，进入浪面内部的绿光越少。卷入白沫的空腔有短暂的透光间隔。
            float green=gauss((off.x-2.217-.062*(f-847.))/2.514)*gauss((off.z-10.317)/3.463);
            float lamp=gauss((p.y-2.473-.39*(small-.471))/.696);
            float flood=gauss((f-851.7)/9.337);
            float leakG=green*lamp*(flood+.347*gauss((f-865.)/11.714));
            float3 under=float3(.054,1.117,.169)*leakG*(.21+.917*pack);
            lit+=under;
            sheet+=under*.717;
            float axisStop=smoothstep(882.,889.,f)*(1.-smoothstep(903.,925.,f));
            float greenBack=gauss((off.x+1.617+.077*(f-900.))/1.741)*gauss((p.y-3.837)/1.617)*axisStop;
            float backLight=1.-.871*greenBack;
            water*=backLight;
            dose*=backLight;
            // 横向泡沫的冷边在破裂后扫过下一道浪。天光只进入背坡卷起的细沫。
            float rimUp=gauss((p.y-4.716)/1.691);
            float rimEnd=gauss((off.x-3.711)/4.117)*gauss((off.z-6.614)/4.111);
            float foamKick=gauss((f-888.19)/7.716)+1.217*gauss((f-911.11)/6.31);
            float3 rolling=float3(.191,.541,1.071)*rimUp*foamKick*(.731+1.611*rimEnd);
            lit+=rolling*(.134+.77*grit);
            sheet+=rolling*(.24+.971*grit);
            float cut=gauss((f-899.)/7.314)*gauss((x+.917)/4.313)+.573*tail+.43*foamKick;
            // 被背光穿透的细雾较亮。没有直射光的主浪底部只留间接照明。
            float beamSide=(1.-smoothstep(-2.971,.619,x))*(1.-smoothstep(877.,892.,f));
            float baseWater=(1.-smoothstep(4.137,7.017,p.y));
            float curtain=smoothstep(917.,943.,f)*smoothstep(-2.137,1.971,x);
            float absorb=(1.-.491*cut)*(1.-beamSide*(.516+.414*baseWater))*(1.-.617*curtain);
            float silhouette=smoothstep(892.,913.,f)*gauss((x+.417)/3.911)*smoothstep(4.036,6.347,p.y)*veilBack;
            float shaded=1.-.737*silhouette;
            dose*=shaded;
            water*=shaded;
            float sprayKey=gauss((x+5.217)/1.497)*smoothstep(887.,945.,f)*gauss((p.y-5.641)/3.17)*veilBack;
            float foldKey=gauss((x+.371)/2.97)*gauss((p.y-7.416)/1.141)*gauss((f-848.7)/6.491);
            float3 winter=float3(.119,.317,.763)*(sprayKey+2.71*foldKey)*(.311+1.617*grit);
            lit+=winter;
            sheet+=winter;
            lit*=absorb;
            sheet*=absorb;
            // 回流只在左侧迎水面密集，靠近镜头的右侧浪尖退回深蓝。
            float settle=smoothstep(898.,927.,f);
            float crestBias=smoothstep(-2.73,-.691,x)*(.163+.831*settle);
            float port=gauss((x+5.316)/2.196)*gauss((off.z-5.416)/4.847);
            float vertical=gauss((p.y-5.671)/3.973)*port;
            float edgeSide=gauss((off.z-17.617)/4.713)*smoothstep(896.,931.,f);
            float keep=1.-.771*edgeSide*crestBias;
            float fadeBack=1.-.423*gauss((f-855.)/9.461)*gauss((p.y-4.741)/1.376);
            sheet*=keep*fadeBack;
            lit*=keep*fadeBack;
            float3 flashSide=float3(.027,.124,.277)*vertical*(.136+.731*settle)*(.386+1.17*grit);
            lit+=flashSide;
            sheet+=flashSide;
            dose*=1.+.741*vertical*settle;
            water*=1.+.617*vertical*settle;
            float carried=smoothstep(879.,892.,f);
            if(off.z>13.1){
                // 含气水层将翻起的脊线打散。沿着浪脊抛起的短水束比下层的泡尾更早接到天光。
                float cap=gauss((p.y-foamJet.w-.317*grit+.071)/.621);
                float laceFront=smoothstep(.317,.717,.37*big+.371*med+.217*fine+.213*small-.081);
                float stripe=(.091+1.13*laceFront)*(.317+.893*grit);
                float bank=gauss((x+.641+.041*(f-885.))/3.714);
                float shoulder=1.-.54*settle*smoothstep(-1.31,1.971,x);
                float opening=.93-.51*greenBack;
                float high=foamJet.x+foamJet.y*.417;
                float current=carried*cap*stripe*high*shoulder*opening*(.414-.161*settle);
                float3 light=float3(.081,.31,.491)*(.413+.536*bank+.311*foamKick)*(.179+1.13*grit)*cap;
                sheet+=light*.631;
                lit+=light*.391;
                float late=smoothstep(912.,953.,f);
                float rag=smoothstep(.213,.791,.344*grit+.367*med+.381*big);
                float damp=1.-late*(.576-.441*rag);
                water*=damp;
                dose*=damp;
                sheet*=1.-.246*late;
                lit*=1.-.217*late;
                float scoop=gauss((x+1.47+.047*(f-911.))/1.611)*gauss((p.y-foamJet.w+.336)/.341);
                float pearl=gauss((f-943.)/14.741)*scoop*stripe*high;
                sheet+=float3(.143,.976,1.116)*pearl*2.731;
                lit+=float3(.117,.793,.846)*pearl*2.071;
                water+=current*(.461+1.941*bank)+.317*pearl;
                dose+=current*(.436+.517*bank);
            }
            if(off.z<10.317){
                // 胫甲排水沿外缘竖直翻起，落水后由风把最薄的一层吹向右侧。
                float wind=1.173*smoothstep(4.371,8.413,p.y);
                float pad=gauss((x+5.691-.571*wind+.541*(big-.417))/1.831);
                float swept=gauss((off.z-5.417-.731*wind)/1.871)*smoothstep(2.317,4.541,p.y);
                float crest=gauss((p.y-5.117-1.273*big)/2.613);
                float spray=pad*swept*crest*(.124+.936*carried)*(.139+1.173*grit);
                float wing=gauss((x-5.616+.241*grit)/2.671)*gauss((p.y-4.113-.281*small)/1.247);
                float shoulder=smoothstep(893.,911.,f)*gauss((off.z-3.417)/2.614);
                float roll=shoulder*wing*(.113+.874*grit)*(.473+.771*med);
                float3 foamSide=float3(.056,.211,.477)*(.117+.411*foamKick+.714*lace)*roll;
                dose+=.847*roll;
                water+=.631*roll;
                lit+=foamSide;
                sheet+=foamSide;
                // 外缘有成股的暗水贯穿，纤薄的边沿才把云隙反射成亮斑。
                float follow=gauss((f-889.)/11.317)+gauss((f-911.)/7.11);
                float recess=gauss((x+5.117)/2.67)*smoothstep(3.47,6.91,p.y)*carried;
                float cut=1.-recess*(.841-.267*grit-.141*follow);
                lit*=cut;
                sheet*=cut;
                water*=cut;
                dose*=cut;
                float3 glint=float3(.071,.223,.371)*(.116+.69*foamKick+.531*grit);
                lit+=glint*spray;
                sheet+=glint*spray;
                water+=spray*(.079+.061*settle);
                dose+=spray*.13;
                // 腰部悬在远侧飞水后，浪墙从下方撞上去后形成偏斜的水柱，雾沫向外扩散。
                float returnWave=smoothstep(872.,906.,f);
                float stream=gauss((x+6.417-.47*(small-med)+.17*(p.y-6.67))/1.613);
                float mistFront=gauss((off.z-3.817+.261*(p.y-6.871))/1.177);
                float span=gauss((p.y-7.371+.971*(big-.47))/1.871);
                float lift=stream*mistFront*span*returnWave;
                float cloud=smoothstep(.271,.71,.371*big+.21*med+.246*fine+.267*small-.029);
                float3 sprayLight=float3(.037,.143,.311)*(.117+1.43*cloud);
                float scattered=lift*(.217+.941*cloud);
                sheet+=sprayLight*scattered;
                lit+=sprayLight*scattered;
                water+=scattered*.526;
                dose+=scattered*.637;
            }
            lit=mix(lit,sheet,water/(.01+water+dose));
            alpha=1.-exp(-(dose+water)*dl);
        }else if(region==6){
            float distance=max(.23,s);
            float rear=1.-smoothstep(4.,14.,distance);
            float f=t*24.;
            float sunThrough=smoothstep(580.,586.,f);
            float wet=smoothstep(.274,.683,.321*med+.314*small+.291*big+.134*fine);
            float halo=gauss((f-582.36)/3.671);
            float toLamp=dot(normalize(g.lampP[0].xyz-eye),dir);
            float nearLight=gauss((toLamp-1.)/.0113);
            // 乳白色来自多重散射，蓝光仅在靠灯一面增加透射。
            float shaft=.171+1.041*density.y+.586*rim;
            lit=float3(.103,.419,.749)*shaft*(.243+.843*wet);
            lit+=float3(.011,.713,1.391)*nearLight*(.633+1.336*halo);
            lit+=float3(.033,.183,.317)*rear*(.53+.951*wet);
            lit*=.257+.451*g.sun.w+.141*sunThrough;
            float impact=gauss((f-593.247)/.914);
            lit+=float3(.044,.317,.479)*impact*(.63+1.711*wet);
            float mixAir=.048+.017*rear+.006*sunThrough+.207*impact;
            mixAir+=.173*smoothstep(591.3,594.21,f)*rear;
            mixAir*=.281+1.629*pow(saturate(density.x),3.26);
            float dose=rho*mixAir*(.077+2.391*wet);
            float clump=smoothstep(.339,.72,foam+.107*med+.17*foamJet.w);
            float foamMix=plumes*(.166+1.577*clump)*(.191+1.891*wet);
            float3 surf=float3(.034,.247,.409)*(.347+.931*clump);
            surf+=float3(.031,.687,1.633)*foamJet.x*(1.117+.843*med);
            surf+=float3(.193,.51,.697)*foamJet.y*(.73+.737*wet);
            if(g.cue.x==8.){
                float atten=gauss((f-585.17)/3.67);
                float late=gauss((f-592.167)/1.117);
                surf*=1.-.741*foamJet.y;
                surf+=float3(.201,.779,1.171)*spindrift.x*(.37+1.37*med);
                surf+=float3(.113,.587,1.373)*spindrift.y*(.557+1.367*big);
                surf+=float3(.034,.661,1.791)*spindrift.z*(.917+1.647*wet);
                surf+=float3(.063,.274,.63)*spindrift.w*(.219+1.871*clump);
                dose*=1.-.61*atten-.69*gauss((f-590.37)/2.174)-.173*late;
                float veil=gauss((f-587.641)/4.917);
                float slope=gauss((p.y-3.574)/1.287);
                lit*=1.-.64*late;
                surf*=1.-.181*late-.194*veil*slope;
                float bottom=gauss((p.y-3.11)/.39);
                float seep=gauss((f-590.14)/.747)*bottom*rear;
                surf+=float3(.134,.368,.521)*seep*(.33+.717*wet);
                lit+=float3(.134,.368,.521)*seep;
                float froth=.419+.871*clump+.719*wet;
                surf+=float3(.113,.631,1.173)*froth*airPocket.x;
                surf+=float3(.132,.297,.411)*froth*airPocket.y;
                surf+=float3(.091,.294,.417)*froth*airPocket.z;
                surf+=float3(.051,.617,1.379)*froth*airPocket.w;
                surf+=float3(.141,.451,.674)*conveyor*(.359+.613*froth);
                if(conveyor>.023){
                    // 管壁反射与空气的细小纹路沿前倾液面迁移。体积积分前扰动局部密度，减弱匀亮的竖条。
                    float k=f-589.;
                    float2 local=p.xz-float2(-28.13,80.61);
                    float strand=dot(local,float2(.743,.6693));
                    float wave=dot(local,float2(-.6693,.743))-.716*k;
                    float2 bed=float2(.651*strand+.341*wave+.117*k,4.173*p.y+.937*strand+1.127*wave+.173*k);
                    float slick=fb(bed+float2(.417*small,.493*med));
                    float flake=fb(bed*2.37+float2(.879*slick,.61*big));
                    float torn=smoothstep(.276,.69,.617*slick+.436*flake);
                    float litEdge=gauss((p.y-3.331+.361*strand+.371*(wave-14.217))/.337);
                    surf*=.541+.567*torn;
                    surf+=float3(.081,.217,.311)*litEdge*torn;
                    foamMix*=.39+1.211*torn;
                }
            }
            surf*=.971+.774*g.sun.w;
            lit=mix(lit,surf,foamMix/(foamMix+dose+.0001));
            alpha=1.-exp(-(dose+foamMix)*dl*fade);
        }else if(region==3){
            // 护臂表面的水雾主要接收侧逆光。视线到达实体前停止，夹在掌后面的气团只从缝隙中露出。
            float3 air=float3(.051,.111,.171)*(.641+.559*foam);
            float3 key=float3(.201,.357,.463)*(.317+.761*foam)*(.26+.93*density.y);
            float phase=pow(saturate(dot(sun,dir)),4.);
            lit=mix(air,key,.34+.56*phase)*(1.+1.713*g.sun.w);
            lit+=float3(.828,.636,.251)*exp(-distance(p,g.core.xyz)*.246);
            float3 center=g.anchor.xyz+float3(-6.47,-.981,23.671);
            float spark=gauss(length((p-center)*float3(.196,.167,.216)));
            lit+=float3(.147,.294,.571)*spark*(.376+.63*big+1.04*g.sun.w);
            float decay=.19+.84*smoothstep(.367,.687,foam);
            float nearArm=1.-smoothstep(-11.693,-6.791,p.x-g.anchor.x);
            float reflected=gauss((t*24.-769.43)/2.354)+.066*gauss((t*24.-811.)/2.81);
            float stormShape=smoothstep(.34,.72,.577*big+.394*small+.029*fine);
            float strength=1.077*nearArm+.17;
            lit*=mix(1.,.371+.146*stormShape,nearArm);
            lit+=float3(.314,.711,1.106)*reflected*(.249+1.631*stormShape)*strength*(.27+.84*density.y);
            lit+=float3(.176,.268,.457)*gauss((t*24.-779.911)/4.961)*(.177+.74*stormShape);
            // 夹缝里的细滴沿切面飞出。背光前的水膜只遮去一道狭窄轮廓，指节下的雨雾更快透出背景。
            float transmission=1.;
            if(g.cue.x==11.){
                float f=t*24.;
                float impact=smoothstep(742.31,746.11,f)*(1.-smoothstep(756.,768.,f));
                float streak=gauss((f-779.371)/4.617);
                float side=smoothstep(-12.317,-7.431,p.x-g.anchor.x);
                float thinning=impact*(.337+.47*side)+.341*streak*side;
                transmission-=thinning*(.871+.217*(1.-stormShape));
                lit*=1.-.41*thinning;
            }
            alpha=1.-exp(-rho*dl*1.716*fade*decay*(.647+.541*nearArm)*transmission);
        }else{
            float collision=smoothstep(50.4,51.31,t)*(1.-smoothstep(52.73,54.616,t));
            rho*=mix(.157+1.24*breakup,1.,collision);
            if(region==4){
                float contour=gauss((abs(p.x)-13.17)/11.87);
                rho*=(.536+.68*contour)*(1.-.496*smoothstep(51.67,52.714,t));
                rho*=.266+.913*smoothstep(.31,.697,foam);
            }
            alpha=1.-exp(-rho*dl*.384*fade);
            lit=mix(shade,hot,.703*density.y*(.483+.457*foam+.461*rim));
            if(region==1)lit+=float3(.49,.176,.041)*g.cabin.w*exp(-distance(p,g.cabin.xyz)*.21);
            if(region==2){
                for(int i=0;i<4;i++)lit+=float3(.04,.317,1.351)*exp(-distance(p,g.lampP[i].xyz)*.207);
            }
            if(region==4){
                // 迎风面的翻卷水帘靠透射光显出厚度，背光处保留可见的剪切层。
                float flick=smoothstep(51.437,52.631,t)*smoothstep(5.,13.,p.y);
                lit=mix(lit,lit*float3(.616,.914,.976)+float3(.016,.039,.051)*(.476+foam),flick);
                lit+=float3(.36,.076,.009)*exp(-distance(p,g.core.xyz)*.23);
                lit+=float3(.31,.289,.159)*g.search.w*exp(-.0631*distance(p,g.mask.xyz))*coneFactor(normalize(p-g.mask.xyz),g.search.xyz,.164);
                if(g.cue.x==14.){
                    // 水滴靠受光面形成窄边，夹在钢架和浪背之间的空气保留暗蓝色。双层雾按光学厚度合成。
                    float trough=gauss((p.y-9.63)/6.767)*gauss((t-50.688)/.977);
                    float strike=gauss((t-52.68)/.916);
                    float lee=gauss((t-54.226)/1.39);
                    float thin=smoothstep(.367,.684,.533*foam+.267*med+.2*crestShare);
                    float pocket=smoothstep(.127,.761,.713*small+.31*big);
                    float gleam=gauss((foam-.536)/.071)*(.291+.919*pocket);
                    float3 ocean=float3(.016,.046,.069)*(1.+1.773*g.sun.w);
                    float3 blue=float3(.093,.193,.229)*(.211+.611*thin+.614*gleam);
                    float3 pale=float3(.174,.387,.391)*pow(g.sun.w,.813)*(.117+1.113*thin+.919*gleam);
                    float3 white=(ocean+blue+pale)*(.251+.836*breakup+.441*med);
                    float3 beam=float3(.741,.693,.479)*(.357+.941*pocket)*(.597+.653*crestShare);
                    float3 key=white*(.731+.137*strike+.317*lee);
                    float under=gauss((p.y-24.164)/12.617);
                    float foamDose=tornSea.x*(.016+.397*pow(thin,2.971)+.177*gleam);
                    float driftDose=tornSea.y*(.031+.416*thin*thin+.057*med)+tornSea.z*(.173+.971*thin);
                    float lampDose=tornSea.w*(.111+1.127*pow(pocket,2.69)+.37*gleam)*under;
                    float veil=foamDose+driftDose+lampDose;
                    float drop=smoothstep(50.19,51.411,t);
                    float open=gauss((t-51.571)/.647);
                    float hollow=gauss((p.x-.717)/13.171)*gauss((p.y-17.37)/15.37);
                    // 背后的两条卷浪分处不同深度。中间的回流落得早，露出脊柱下半段，右侧肘关节只间断穿出水雾。
                    float retreat=smoothstep(52.77,54.41,t);
                    float window=gauss((p.x-1.31)/15.716)*smoothstep(12.113,23.113,p.y);
                    float bay=smoothstep(12.361,24.71,p.y)*gauss((p.x-3.171)/29.77);
                    float clear=(1.-.9*open*hollow)*(1.-.673*retreat*window)*(1.-.231*bay);
                    // 浪壁上沿被风切去，极稀薄的喷雾在上方只保留零星透光的水滴。
                    float trimFoam=smoothstep(53.11,54.16,t)*smoothstep(22.17,33.16,p.y);
                    clear*=1.-.817*trimFoam*(1.-.377*gleam);
                    clear*=1.-.617*gauss((t-52.674)/1.191)*hollow;
                    float original=rho*.384*(.961-.69*trough-.473*drop*(1.-thin))*clear;
                    lit*=.943-.247*trough-.179*drop;
                    foamDose*=clear;driftDose*=clear;lampDose*=clear;veil*=clear;
                    float3 shaft=(beam+ocean)*lampDose;
                    float3 radiance=lit*original+key*foamDose+white*driftDose*(.447+.456*gleam)+shaft;
                    if(t<48.47){
                        // 将较大的透光水片与被吹成低密度细雾的部分分开积分。
                        float3 depthIn=surfIn*(.243+.961*thin*thin+.211*gleam)*(.351+.716*pocket+.391*crestShare);
                        float edge=.417+.641*gleam+.617*thin;
                        float3 aqua=float3(.227,1.136,2.971)*(.191+1.441*g.sun.w)*edge;
                        float3 milk=float3(.674,1.493,1.617)*(.021+.473*g.sun.w)*(.231+.497*pocket+.711*thin);
                        float3 ribbon=float3(.361,1.003,1.831)*(.014+.996*g.sun.w)*(.211+.611*thin+1.311*gleam);
                        // 控制背光下的散射亮度。取倒数补回雾层合成时针对远处深蓝海水的色衰。
                        float pulse=smoothstep(.091,.927,g.sun.w);
                        float opening=1.-smoothstep(1057.,1114.,t*24.);
                        float3 exposure=mix(float3(1.),float3(.217,.491,.891)*(.319+3.641*pulse),opening);
                        exposure*=.04+.421*smoothstep(.07,1.,g.sun.w);
                        radiance+=(aqua*depthIn.x+milk*depthIn.y+ribbon*depthIn.z)/max(exposure,float3(.051));
                        veil+=dot(depthIn,float3(1.));
                    }
                    if(t>48.764&&t<52.61){
                        // 迎着背灯的微滴呈偏暖的亮边，落到海面后混入灰蓝的泡沫。浪前的低雾颜色较暗。
                        float beam=gauss((t-49.87)/1.017);
                        float3 depth=sleeve*float3(.274+.631*pocket+.411*thin,.439+.971*thin+.387*med,.17+.613*pocket+.831*thin);
                        float3 hot=float3(.361,.324,.26)*(.494+.917*pocket+.531*gleam);
                        float3 lamp=float3(1.037,1.131,.747)*(.746+.861*thin+.537*gleam);
                        float3 floor=float3(.057,.104,.144)*(.71+.311*pocket+.171*gleam);
                        float3 salt=float3(.197,.291,.347)*(.351+.617*pocket);
                        radiance+=depth.x*(floor+.623*beam*hot+salt*(1.-.636*beam))+depth.y*lamp+depth.z*floor;
                        veil+=dot(depth,float3(1.));
                    }
                    if(t>50.14){
                        // 薄片的上缘透光，含气面有宽高光，波谷的喷雾保留海水的蓝绿色。
                        float3 salt=float3(.167,.337,.449)*(.574+1.177*thin+.811*gleam);
                        float3 pearl=float3(.291,.403,.441)*(.331+.857*pocket+1.617*gleam);
                        float3 lamp=float3(.271,.613,.579)*(.411+.71*thin+.473*gleam);
                        float3 mistFloor=float3(.091,.181,.236)*(.491+.991*pocket+.71*gleam);
                        float4 mass=spindrift*float4(.131+1.217*thin*thin+.391*gleam,.116+.71*thin+.117*med,
                                                    .281+1.131*pocket,.171+.71*thin*thin+.173*med);
                        mass*=1.-(.77-.31*gauss((t-54.257)/.391))*retreat*window;
                        mass.w*=.417;
                        mass.x*=.631+.411*gleam;
                        mass.y*=.427+.313*pocket;
                        float3 scatter=pearl*mass.x+salt*mass.y+lamp*mass.z+mistFloor*mass.w;
                        radiance+=scatter*(.973+.517*g.sun.w);
                        veil+=dot(mass,float4(1.));
                    }
                    lit=radiance/max(.000001,original+veil);
                    alpha=1.-exp(-(original+veil)*dl*fade);
                }
            }
        }
        result+=lit*tr*alpha;
        tr*=1.-alpha;
        if(tr<.004)break;
    }
    return float4(result,tr);
}
