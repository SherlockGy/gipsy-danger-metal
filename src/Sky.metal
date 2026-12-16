// 同一放电事件共用一条弯折主通道，支路在回闪期逐渐消退。
float boltOffset(float y,float seed){
    float x=0.,f=7.,a=.056;
    for(int n=0;n<8;n++){
        float q=y*f;
        float t=floor(q);
        x+=a*(mix(hash(uint(int(t)+int(seed))),hash(uint(int(t)+int(seed)+1)),fract(q))-.5);
        f*=2.26;a*=.567;seed+=47.;
    }
    return x;
}
float bolt(float2 p,float seed,float width){
    float y=p.y;
    float x=boltOffset(y,seed)+.22*y;
    float d=abs(p.x-x);
    float c=3.4*gauss(d/width)+.78*exp(-d/.0081)+.26*exp(-d/.046);
    for(int k=0;k<9;k++){
        float base=.086+.36*hash(k+uint(seed));
        float span=.047+.187*hash(k+uint(seed)+58);
        float f=(base-y)/span;
        if(f<0.||f>1.)continue;
        float u=boltOffset(base,seed)+.22*base;
        float curve=boltOffset(y,seed+k+116.)-boltOffset(base,seed+k+116.);
        float delta=abs(p.x-u-(k%2==0?.47:-.63)*(base-y)-curve*.761);
        c+=(1.-f)*(.78*gauss(delta/width)+.31*exp(-delta/.005));
    }
    return c*smoothstep(-.01,.067,y)*(1.-smoothstep(.21,.44,y));
}
// 在低云层内逐点积分透射率，同时沿光线取样计算云块自遮挡。
float skyNoise(float3 p,texture3d<float> tex){return tex.sample(wrap,p/128.,level(0)).x;}
// 将连续三维风场沿各自斜向的涡带细分，消除云层中的轴向采样格。
float3 shear(float3 p){
    return float3(.8*p.y+.6*p.z,-.8*p.x+.36*p.y-.48*p.z,-.6*p.x-.48*p.y+.64*p.z);
}
float eddies(float3 p,texture3d<float> tex){
    float n=0.,a=.49;
    for(int k=0;k<6;k++){
        n+=a*skyNoise(p,tex);
        p=shear(p)*2.162+float3(8.74,11.74,4.31);
        a*=.508;
    }
    return n;
}
float cloudMass(float3 p,texture3d<float> tex,float t,bool fine){
    float3 a=p*float3(.0043,.0077,.00447)+float3(-t*.056,0,t*.029);
    float w=skyNoise(a*.47+21.,tex);
    float vort=skyNoise(shear(a)*1.648+17.22,tex)-.5;
    a.y+=w*1.29+vort*.44;
    a.xz+=float2(.48*vort,.711*w);
    float3 b=shear(a)*2.41+7.179;
    float3 h=shear(b)*2.18+17.93;
    float n=.528*skyNoise(a,tex)+.268*skyNoise(b,tex)+.132*skyNoise(h,tex);
    if(fine){
        float3 j=shear(h)*2.13;
        n+=.078*skyNoise(j,tex)+.037*skyNoise(shear(j)*2.19,tex)+.017*skyNoise(j*5.32,tex);
    }else n+=.068;
    float layer=smoothstep(129.,224.,p.y+w*59.+vort*27.)*(1.-smoothstep(311.,529.,p.y));
    return saturate((n+.108*w-.502)*5.47)*layer;
}
float3 firmament(float3 r,constant U &g,texture3d<float> tex,float jitter){
    float t=g.eye.w;
    float3 L=normalize(g.sun.xyz*float3(1,.61,1));
    float s=saturate(dot(L,r));
    float lightning=g.sun.w;
    float3 low=float3(.15,.285,.37),high=float3(.016,.047,.093);
    float3 sky=mix(low,high,smoothstep(-.055,.49,r.y));
    sky+=ice*(pow(s,4.)*.48+2.3*pow(s,52.));
    sky+=lightning*ice*(.82+pow(s,9.)*4.0);
    float3 p=g.eye.xyz;
    float h=max(.055,r.y);
    float t0=max(0.,(52.-p.y)/h),t1=min((520.-p.y)/h,3300.);
    float dt=(t1-t0)/67.;
    float3 c=0.;
    float a=1.;
    if(r.y>-.06){
        for(int i=0;i<67;++i){
            float dist=t0+dt*(i+jitter);
            float3 x=p+r*dist;
            float rho=cloudMass(x,tex,t,true);
            if(rho<.004)continue;
            float sun=.48*cloudMass(x+L*27.,tex,t,false)+.33*cloudMass(x+L*68.,tex,t,false)+.19*cloudMass(x+L*170.,tex,t,false);
            float tr=exp(-dt*rho*.042);
            float3 hsky=ice*(.009+.131*smoothstep(129.,352.,x.y));
            float3 wind=ice*(.123+1.23*pow(s,5.)+1.98*pow(s,32.))*exp(-5.87*sun)*(.47+.53*smoothstep(111.,254.,x.y));
            // 次级散射在密云底部仍留下微弱的天光。在逆光云缘压窄亮带。
            float halo=pow(saturate(dot(r,normalize(float3(.506,.29,-.763)))),9.);
            wind+=float3(.57,.928,1.28)*(.079+1.194*halo)*exp(-3.16*sun-.61*rho)*smoothstep(86.,309.,x.y);
            float3 spark=ice*lightning*(.36+2.3*pow(s,8.))*(1.-sun*.81);
            float3 rgb=hsky+wind+spark;
            c+=a*(1.-tr)*rgb;
            a*=tr;
            if(a<.008)break;
        }
    }
    c+=sky*a;
    float haze=exp(-max(-.08,r.y)*6.5);
    float3 horizon=float3(.105,.20,.272)+ice*(.29*pow(s,6.)+lightning*(.81+pow(s,4.)));
    horizon+=float3(.165,.14,.106)*pow(saturate(dot(r,normalize(g.key.xyz*float3(1,.05,1)))),9.);
    float wisps=skyNoise(float3(r.x*28.,r.y*60.,r.z*28.)+float3(-t*.074,5.,0.),tex);
    c=mix(c,horizon*(.82+.25*wisps),saturate(haze*.84));
    // 冷暖气流间形成被风吹散的低云，底部雨幕随风倾斜。近层遮暗远层的亮部。
    float bankAbove=max(.079,r.y+.042);
    float3 world=p+min(1340.,(126.-p.y)/bankAbove)*r;
    float3 layer=world*float3(.0087,.0168,.00793)+float3(-t*.111,13.,t*.037);
    float3 co=shear(layer);
    float slow=skyNoise(co*.36,tex)-.5;
    float curl=skyNoise(co*1.674+17.09,tex)-.5;
    float3 scud=shear(layer+float3(slow+curl*.583,2.74*slow,1.14*curl));
    float n=eddies(scud,tex);
    float3 strata=shear(r*float3(6.44,17.4,6.62)+float3(-t*.073,0,t*.016));
    float gust=eddies(strata*.76,tex)-.5;
    float veins=eddies(strata*2.148+float3(1.21,2.38,.785)*gust,tex);
    float3 side=normalize(float3(.493,.321,-.81));
    float halo=pow(saturate(dot(r,side)),6.)+.64*pow(saturate(dot(r,normalize(float3(-.24,.24,.81)))),6.);
    float ridge=smoothstep(.311,.711,veins+.581*gust);
    float nearLayer=smoothstep(.039,.308,r.y);
    float upper=smoothstep(.27,.702,n-.054*gust);
    float3 crest=mix(float3(.27,.546,.84),float3(.48,.692,.811),ridge);
    float3 source=float3(.153,.391,.681)*halo*(.081+ridge*.247)*(.34+.66*nearLayer);
    c*=float3(.212,.381,.528)*(1.+.64*(veins-.49));
    c+=source*(.87+.302*sin(t*.769))*(.49+.518*ridge);
    float obscurity=(.173+1.218*upper)*nearLayer;
    float hazeRim=.15+.41*saturate(.5+gust);
    c=mix(c,crest*(.021+.042*lightning)*hazeRim,1.-exp(-obscurity));
    // 碎云下端被风拉成斜向雨丝。
    float rainFall=eddies(float3(.027*world.x-t*.147,.0017*world.z,5.64*r.y+slow*.094),tex);
    c+=float3(.042,.094,.144)*gauss((r.y-.184)*6.7)*smoothstep(.365,.689,rainFall)*(.192+.673*ridge);
    // 破浪前的远方风暴靠近视轴，云中放电短暂托起肩背剪影。
    float approach=smoothstep(36.381,38.296,t)*(1.-smoothstep(40.389,41.046,t));
    float swell=gauss((t-4.384)/1.916)+.381*gauss((t-23.941)/2.781);
    float bank=gauss((r.y-.13)*4.63)*(.19+.64*smoothstep(.23,.667,n));
    c+=float3(.045,.116,.238)*bank*(1.412*approach+.673*swell)*(.34+.76*ridge);
    // 由低云内部向外透出的蓝青回闪，强调后侧轮廓。靠近镜头的云底依然有遮光。
    float lightWell=pow(saturate(dot(normalize(float3(.567,.36,-.817)),r)),5.);
    float openings=smoothstep(.352,.791,.36*ridge+.64*(1.-upper)+.19*gust);
    float glimmer=(.49*swell+.771*approach)*(.123+.837*lightning);
    c+=float3(.104,.467,.961)*glimmer*lightWell*(.492+1.621*openings)*(.47+.68*veins);
    c+=float3(.073,.259,.414)*lightning*pow(saturate(dot(r,normalize(float3(.149,.179,-.891)))),4.)*(.17+1.31*ridge);
    if(g.cue.x==12.){
        // 机体穿过低云时，远处窄缝里的回闪先照亮海天线，后照到穿过雨幕的水滴。
        float phase=gauss((t*24.-888.317)/7.197)+1.193*gauss((t*24.-911.31)/6.417);
        float floor=smoothstep(-.217,.013,r.y);
        float front=gauss((r.y-.091)/.211)*floor;
        float patch=smoothstep(.317,.864,.371*veins+.243*ridge+.316*n+.267*gust);
        float band=pow(saturate(dot(r,normalize(float3(.317,.071,-.92)))),5.);
        float beam=.241+.917*phase+.291*gauss((t*24.-899.)/3.931);
        c+=float3(.116,.481,1.193)*beam*band*(.137+1.691*patch)*(.261+.947*front);
    }
    if(g.cue.x==11.||g.cue.x==13.){
        // 肩后的低气压云层把脸和深色腕甲分离。光线被不规则云块遮蔽，反射环境从同一方向进入。
        float v=pow(saturate(dot(r,normalize(float3(.655,.423,-.597)))),3.);
        float seam=smoothstep(.16,.81,.397*gust+.236*(1.-upper)+.518*veins+.457*(1.-n));
        float light=pow(saturate(dot(r,normalize(float3(.848,.19,-.357)))),8.);
        c+=float3(.064,.167,.344)*v*(.141+.837*seam+1.43*light)*(.48+.62*ridge+.616*lightning);
        c+=float3(.59,.99,1.32)*(.41+.69*seam)*lightning*(g.cue.x==11.?.237:.41);
    }
    if(g.cue.x==14.){
        float front=1.-smoothstep(1153.,1193.,t*24.);
        float passage=gauss((t*24.-1120.)/4.14);
        float high=smoothstep(.163,.591,r.y);
        float haze=pow(saturate(dot(r,normalize(float3(.273,.297,-.97)))),3.);
        float fold=smoothstep(.411,.61,.713*veins+.316*n+.146*gust);
        float murk=pow(.347+.763*fold,1.271);
        float3 low=float3(.069,.197,.318)*murk*(.24+.717*haze)*(.41+.617*veins);
        float breakOut=.497+.713*smoothstep(1121.,1146.,t*24.)-.217*gauss((t*24.-1056.)/12.61);
        float cloudy=.551+.463*fold+.247*smoothstep(.241,.614,n);
        c=mix(c,(c*float3(.711,.841,.926)*cloudy+low*.761)*breakOut,front*(1.-.096*high));
        float early=1.-smoothstep(1077.,1108.,24.*t);
        float east=smoothstep(-.27,.531,r.x);
        c*=1.-front*early*(.037+.416*east);
        float broken=gauss((r.y-.246)/.147)*(.341+.473*fold)*(.651+.466*veins);
        c+=front*float3(.046,.161,.291)*broken*(.116+.419*early+.357*passage);
        c+=front*float3(.039,.121,.183)*(.391+.811*fold)*passage;
        // 第一轮雷光自左舷厚云的背后透出来。中层的云卷横移，近层的雨影继续挡住右边天幕。
        float frontWake=1.-smoothstep(1064.,1084.,t*24.);
        if(frontWake>.0001){
            float time=t-43.719;
            float3 frontAir=r*float3(3.69,5.731,4.117)+float3(7.461,3.917,9.711)-time*float3(.053,-.056,.131);
            float swellCloud=eddies(frontAir+veins*.317,tex);
            float breaking=skyNoise(shear(frontAir*2.91)+swellCloud*.714,tex);
            float strata=smoothstep(.303,.754,.479*swellCloud+.334*breaking+.187*veins);
            float3 bankDir=normalize(float3(-.126+.083*time,.437,-.893));
            float spill=pow(saturate(dot(r,bankDir)),9.317);
            float brightEdge=pow(saturate(dot(r,bankDir)),29.117);
            float pool=gauss((r.y-.427+.117*(breaking-.43))/.27);
            float lightningBurst=pow(saturate(g.sun.w*.941),.767);
            float rim=smoothstep(.436,.771,strata*.56+.441*fold);
            float shadow=1.-(.641*spill+.183*rim);
            shadow*=.431+.539*smoothstep(.091,.447,r.x)+.23*(1.-smoothstep(.237,.513,r.y));
            float slate=lightningBurst*frontWake;
            c*=1.-slate*min(.974,shadow*.947);
            c*=1.-.317*frontWake*(1.-lightningBurst)*smoothstep(.241,.717,r.x)*(.337+.863*strata);
            float3 blueEdge=float3(.811,1.746,2.631)*(.411+.767*strata+.191*fold);
            c+=slate*blueEdge*(.276*spill+.433*brightEdge)*(.537+.463*pool);
            c+=float3(.009,.034,.067)*pool*(.667+.83*strata)*spill*frontWake;
        }
        // 海平线上方是低空翻滚的积雨云。边缘吃光，云内保持阴影。
        // 由两道不同风速的湿层构造起伏的云底，远景旋转时保持在同一片天空中。
        float aft=smoothstep(1176.,1214.,24.*t);
        if(aft>.0001){
            float f=24.*t;
            float age=t-52.71;
            float3 base=r*float3(7.14,11.671,3.89)+float3(.153,-.056,.137)*age;
            float3 air=base+float3(.421,.233,1.17)*(skyNoise(base*.713,tex)-.473);
            float billow=eddies(air*1.63+float3(33.81,47.13,-7.34),tex);
            float flake=eddies(shear(air*.971)+float3(.137,71.31,11.37)+billow*.613,tex);
            float detail=skyNoise(air*9.163+float3(.11,-.19,.16)*age,tex);
            float layer=skyNoise(shear(air*21.717)+detail,tex);
            float pressure=.516*billow+.367*flake+.079*detail+.038*layer;
            float charge=smoothstep(.433,.61,pressure);
            float edge=gauss((pressure-.496)*21.746);
            float fissure=gauss((r.y-.214-.037*r.x+.091*(flake-.511))*21.67);
            float backlight=pow(saturate(dot(r,normalize(float3(-.43,.31,1.)))),21.);
            float low=gauss((r.y-.137+.141*(billow-.41))/.114);
            float topCloud=pow(saturate(dot(r,normalize(float3(.336,.379,1.)))),21.);
            float3 plume=float3(.071,.141,.183)*(.041+1.013*edge)*(.14+.857*charge);
            c*=1.-aft*(.43-.263*charge-.121*edge);
            c+=aft*plume*low*backlight*(.089+.361*detail+.371*layer);
            float after=gauss((f-1242.11)/7.361);
            float run=gauss((f-1264.457)/4.441);
            float hail=gauss((f-1300.913)/5.317)+gauss((f-1321.41)/4.31);
            float shaft=gauss((f-1308.13)/8.373)+gauss((f-1321.47)/5.676);
            float left=pow(saturate(dot(r,normalize(float3(.45,.257,.909)))),12.);
            float arch=pow(saturate(dot(r,normalize(float3(.071,.197,1.)))),8.);
            float hot=gauss((r.y-.156+.016*detail+.036*r.x+.164*(pressure-.491))/.039);
            float3 cell=float3(.211,.717,.861)*(.247+edge+.771*charge)*(.294+.636*detail);
            float3 glow=float3(.321,.833,.791)*(.129+charge+.537*edge);
            float light=1.743*after*arch+2.977*run*left+1.667*hail*(.147+1.371*topCloud+.639*backlight);
            float3 lateral=float3(.317,.917,.959)*backlight*(.023+.471*fissure+.283*hot)*(.26+.714*charge+.566*edge);
            c+=aft*lightning*light*glow*(.271+.883*billow);
            c+=aft*cell*hot*(.14+.236*after+.781*backlight+.231*left)*(.169+2.377*lightning);
            float source=pow(saturate(dot(r,normalize(float3(-.47,.336,1.)))),71.);
            c+=aft*lateral*(.087+.73*after+.367*run+1.471*shaft+.193*hail);
            float chasm=smoothstep(.419,.634,pressure)*.887+.159;
            float slit=gauss((r.y-.086+.127*(billow-.63)+.04*sin(14.73*r.x-1.34*t))/.066);
            float cloud=gauss((r.y-.223+.219*(flake-.471))/.134)*(.17+.717*edge+.337*chasm);
            float hole=aft*smoothstep(1213.,1266.,f);
            c*=1.-hole*(.961-.373*chasm-.167*slit);
            c+=aft*float3(.147,.279,.31)*cloud*backlight*(.067+1.397*run+1.561*shaft+.694*hail);
            c+=aft*float3(.363,.671,.663)*slit*lightning*(.271+.811*flake)*(.081+1.294*left);
            c+=hole*float3(.093,.266,.293)*slit*(.211+.761*chasm)*(.267+1.61*lightning);
            // 海平线上低矮的逆光云沿横风延伸到远处。最窄的缝只照到浪顶，靠右才有云内回闪。
            float lamp=pow(saturate(dot(r,normalize(float3(-.371,.196,.911)))),251.);
            float sunset=pow(saturate(dot(r,normalize(float3(-.423,.093,.931)))),54.);
            float glint=gauss((r.y-.113+.171*(flake-.57)-.073*detail+.093*(layer-.471))/.023);
            float line=gauss((r.y-.036+.061*(billow-.47)+.047*(flake-.527)+.021*(detail-.611))/.013);
            float narrow=gauss((r.y-.137+.027*r.x+.017*detail+.033*(flake-.531))/.009);
            float slip=gauss((r.y-.131+.23*(billow-.611)+.074*(detail-.336))/.061);
            float spot=gauss((r.y-.176+.081*(pressure-.438))/.031);
            float open=smoothstep(1281.,1303.,f);
            float gap=smoothstep(.349,.676,.37*charge+.491*edge+.329*detail);
            float lum=gauss((f-1209.57)/19.137);
            float3 tin=float3(.116,.263,.311)*(.016+1.117*gap);
            float3 stratum=float3(.049,.111,.164)*(.326+.611*edge+.417*charge);
            c+=aft*tin*sunset*(.081+.371*lightning)*(.311*glint+1.136*line+.34*narrow);
            c+=aft*tin*(.061+.419*run+.631*shaft)*(.573*slip+1.371*glint+1.916*line);
            c+=aft*tin*lamp*(.177+.976*spot+.619*slip)*open*(.31+3.171*lightning);
            c+=aft*stratum*lum*(.377*glint+.197*slip+.317*line);
            c+=aft*float3(.061,.129,.157)*(.131+1.433*gap)*sunset*(.031+.376*lum)*slip;
            c*=1.-.861*open*(1.-smoothstep(.017,.231,lightning))*(1.-lamp);
            c+=hole*tin*(1.471*slip+1.471*narrow+.51*spot)*lightning*(.071+.917*sunset);
            c+=hole*tin*glint*(.167*run+.536*shaft)*smoothstep(.02,.36,-r.x);
            c+=aft*float3(.147,.361,.481)*gauss((r.y-.186+.096*flake)*39.)*(.13+.641*edge)*(shaft+.471*run);
            c+=aft*source*cell*(.08+1.419*shaft+.617*hail);
            // 远退后一侧云层变厚。亮口被云舌分开，电光在右面的间隙中亮起。
            float band=gauss((r.y-.173+.017*sin(7.73*r.x+age)+.091*(billow-.493))/.087);
            float seamUp=gauss((r.y-.317+.091*(pressure-.39))/.124);
            float crossing=gauss((t-50.41)/.931);
            float over=smoothstep(49.131,50.17,t);
            float core=gauss((r.x+.277+.136*(pressure-.57))/.14);
            float side=smoothstep(.271,.743,.574*edge+.247*charge+.371*detail);
            float ray=pow(saturate(dot(r,normalize(float3(-.353,.293,1.)))),19.);
            float wick=gauss((f-1310.77)/6.147);
            float thunder=gauss((f-1241.81)/4.361)+gauss((f-1264.317)/5.61);
            float3 cool=float3(.137,.201,.227)*over*(.171+1.217*side)*ray;
            float3 cold=float3(.261,.317,.341)*(.214+.916*side)*(.371+.91*flake);
            c*=1.-over*(.479+.177*crossing+.197*wick)*(1.-.417*lightning);
            c+=cool*(.271+.71*band+.231*seamUp)*(.437*crossing+.221*thunder+.517*shaft);
            c+=cold*(.637*seamUp+.513*band+.767*glint)*core*over*(.171*crossing+.071+.541*lightning);
            c+=over*cold*.097*left*edge*(.13+thunder)*lightning;
            // 雷暴后缘被较近的云层遮住，云内的闪光先照亮右上方，再沿云底掠过。
            float gapLight=gauss((r.y-.216-.16*r.x+.131*(pressure-.49))/.073);
            float centerLight=pow(saturate(dot(r,normalize(float3(-.417,.366,1.)))),96.);
            float lowFlash=gauss((r.y-.151+.117*(flake-.49)+.037*(detail-.47))/.041);
            float far=aft*smoothstep(1237.,1291.,f);
            float3 shade=float3(.031,.089,.116)*(.311+.67*side+.441*flake);
            c*=1.-far*(.697-.453*lightning)*(1.-.83*centerLight);
            c*=1.-.741*wick*(1.-.971*gapLight)*over;
            c+=far*shade*centerLight*(.167+1.471*gapLight+.23*lowFlash)*(.171+1.741*wick+1.631*lightning);
            c+=over*shade*lowFlash*(.147+.671*slip+.441*lamp)*(1.-.773*wick)*(.317+.961*after+.771*run);
            // 持续逆风把两层云底错开。近处的深蓝云团截断后层闪电，只在右上角与远海之间露出狭长的透光区。
            float wedge=smoothstep(1253.,1305.,f);
            float beacon=gauss((f-1308.17)/2.76)+.81*gauss((f-1321.61)/3.69);
            float switchBack=gauss((f-1241.47)/5.37)+gauss((f-1264.31)/4.764);
            float ice=gauss((r.x+.399+.043*(billow-.51))/.079)*gauss((r.y-.221+.061*(pressure-.53))/.041);
            float slope=gauss((r.y-.116+.013*r.x+.037*(flake-.457)+.013*(detail-.47))/.021);
            float baseLine=gauss((r.y-.044+.021*cos(7.113*r.x+age)+.041*(pressure-.46))/.017);
            float zone=smoothstep(.106,.417,-r.x+.081*(detail-.541));
            float ear=gauss((r.x+.271+.017*edge)/.282)*smoothstep(.091,.34,r.y+.077*flake);
            float bloom=.177+1.117*edge+.371*layer+.311*detail;
            float upwind=gauss((r.y-.197-.084*r.x+.149*(billow-.419))/.143);
            float flashPulse=saturate(.31+1.47*lightning);
            float3 bounce=float3(.271,.744,.917)*(.214+.93*charge+.541*edge);
            float ceiling=smoothstep(.031,.171,r.y+.034*flake);
            // 海上雷雨从云层内部透出，暗云舌下方留出平行延伸的窄缝。发光边缘跟随受风移动的云底。
            float yaw=r.x+.17;
            float opening=smoothstep(.153,.307,r.y+.031*(billow-.514)+.017*sin(71.*r.x+1.47*t));
            float spread=gauss((yaw+.016*detail)/.314);
            float shelf=gauss((r.y-.102+.043*(pressure-.481)+.019*r.x)/.029);
            float amber=gauss((f-1301.316)/4.717)+.87*gauss((f-1321.77)/3.77);
            float rim=gauss((r.y-.233+.061*(pressure-.5)+.016*r.x)/.047);
            float glare=gauss((r.x+.071)/.187)*rim;
            float surge=(.19+.971*amber)*(.371+1.096*lightning);
            float3 lightningTop=float3(.417,1.226,1.333)*(.671+.761*edge+.373*charge);
            c*=1.-.461*wedge*smoothstep(.017,.27,r.x)*(1.-.341*opening);
            c+=surge*lightningTop*(1.011*opening*spread+.731*glare)*wedge;
            c+=wedge*float3(.184,.431,.463)*(.471+.721*edge)*shelf*zone*(.184+2.771*beacon+amber);
            float curtain=gauss((r.y-.137+.167*(pressure-.53))/.097)*(.713+.181*charge+.271*detail);
            float strip=smoothstep(.047,.341,r.x)*smoothstep(.041,.314,r.y);
            float lunar=gauss((r.x-.356)/.121)*gauss((r.y-.266)/.143);
            float cloudWall=gauss((r.y-.113+.024*(billow-.473)+.013*r.x)/.011);
            float hazeLight=.31+.741*charge+.631*edge;
            c*=1.-saturate(.696*wedge*curtain+.331*wedge*strip+.531*run*(1.-strip));
            c+=float3(.316,.717,.877)*wedge*cloudWall*zone*hazeLight*(.091+1.091*beacon+.417*amber);
            c+=float3(.437,1.041,.917)*run*lunar*hazeLight*(.179+1.274*lightning);
            c*=1.-over*wedge*(.619-.37*zone)*(.513+.421*ceiling);
            c+=float3(.066,.179,.247)*over*(.971*edge+.411*detail)*(.731+.537*upwind)*(.074+.441*lightning+.274*switchBack);
            c+=bounce*flashPulse*over*(.137+.917*beacon+.531*switchBack)*(.311*upwind+.313*ear);
            c+=float3(.067,.386,.479)*wedge*(.167+1.271*lightning)*(1.+3.87*beacon)*ice*bloom;
            c+=float3(.134,.416,.531)*wedge*(.331+2.31*beacon+.741*switchBack)*zone*flashPulse*(.877*slope+.641*baseLine)*bloom;
            // 借远处一层更深的雨墙切开蓝绿天光。风口处留一条低云照亮浪尖，再由南侧云系吞掉。
            float maskLine=skyNoise(shear(float3(r.x*5.31,r.y*13.47,r.z*7.131)+float3(-.091,-.243,.199)*age),tex);
            float turbulent=.671*maskLine+.213*billow+.116*detail;
            float openingEast=gauss((r.y-.116-.041*r.x+.117*(turbulent-.51))/.038);
            float edgeEast=smoothstep(.019,.467,-r.x);
            float stormBank=smoothstep(-.191,.347,r.x)*gauss((r.y-.187+.147*(pressure-.47))/.247);
            float hide=gauss((f-1244.31)/13.7)+.641*gauss((f-1307.16)/11.49);
            float thick=gauss((r.y-.174+.313*(turbulent-.439))/.174)*(.363+.617*charge);
            float gate=smoothstep(1193.31,1228.41,f);
            float fadeShadow=gate*(.463*thick+.517*hide*stormBank);
            c*=1.-fadeShadow;
            float3 lightPatch=float3(.369,.843,1.14)*openingEast*(.371+.711*edge);
            float3 through=float3(.169,.637,.741)*gauss((r.y-.247+.27*(turbulent-.517))/.141)*(.296+1.079*charge);
            c+=gate*edgeEast*(lightPatch*(.143+1.317*lightning+.633*hide)+through*(.21+1.613*beacon+.417*lightning));
            // 低云近岸的投影比水面的反光暗，积雨云上端留一小段透光区。
            float shadeTop=gauss((r.y-.237+.17*(pressure-.467))/.113);
            float stripe=gauss((r.y-.097+.039*r.x+.117*(billow-.467))/.041);
            float seaRim=smoothstep(.037,.21,-r.x);
            float upperGap=gauss((r.y-.341+.087*(turbulent-.547))/.113);
            float highGlow=gauss((f-1242.147)/7.631);
            float lateCut=smoothstep(1246.,1263.,f);
            c*=1.-gate*lateCut*(.197+.396*shadeTop+.151*thick)*(1.-.713*stripe*seaRim);
            c+=float3(.239,.611,.737)*upperGap*highGlow*(.71+1.13*lightning)*(.471+.716*edge);
            c+=float3(.231,.537,.613)*stripe*seaRim*(.021+1.317*lightning)*gate*(.191+.746*edge+.611*charge);
            // 雷光沿低云底部短暂传向侧后方，雨墙两侧留下方向互异的冷边。
            float flashBack=gauss((f-1307.731)/3.317)+1.73*gauss((f-1320.871)/3.617);
            float starboard=gauss((r.x+.411)/.213)*gauss((r.y-.173-.163*(billow-.447))/.0831);
            float crepuscular=gauss((r.y-.094+.161*(turbulent-.511)+.149*r.x)/.019);
            float spur=gauss((r.y-.131+.473*(pressure-.429))/.181)*gauss((r.x+.237)/.241);
            float flareEdge=gauss((billow-.561)/.117)*(.611+.887*edge+.381*layer);
            float spike=gauss((f-1264.917)/6.477);
            float eastward=gauss((r.x-.36)/.213)*gauss((r.y-.319-.271*(pressure-.41))/.143);
            c*=1.-gate*(.217*flashBack*thick+.516*spike*eastward);
            c+=float3(.27,.867,.983)*starboard*flashBack*(.17+1.17*flareEdge)*(.173+.671*lightning);
            c+=float3(.173,.773,.947)*crepuscular*flashBack*seaRim*(.311+.947*flareEdge);
            c+=float3(.143,.379,.441)*spur*spike*flareEdge*(.11+1.43*charge);
            c+=float3(.117,.437,.479)*gauss((r.y-.326+.037*r.x+.17*(pressure-.441))/.109)*(flashBack+.47*spike)*(1.-.479*eastward);
        }
        // 后方只有云缝受逆光，暗部保留夜海本身的冷色。
        float angle=gauss((r.y-.139)/.173)*(.041+1.519*smoothstep(.491,.717,.68*veins+.32*n));
        c+=float3(.041,.079,.106)*angle*(1.-front);
        c*=1.-.391*(1.-front)*smoothstep(1213.,1258.,t*24.)*(1.-.516*fold);
        float exit=smoothstep(1104.,1117.,t*24.)*front;
        float3 lowCloud=c*float3(.741,.773,.817)+float3(.021,.041,.061)*(.391+.663*n);
        c=mix(c,lowCloud,.781*exit);
        c+=front*float3(.043,.093,.137)*smoothstep(1131.,1156.,24.*t)*haze*(.61+.71*fold);
        c+=float3(.018,.051,.086)*gauss((t*24.-1114.)/7.891)*(.731+.456*n);
    }
    if(g.cue.x==13.){
        float flash=g.sun.w;
        float rank=smoothstep(.16,.79,.37*gust+.53*veins+.51*(1.-upper));
        float lit=pow(saturate(dot(r,normalize(float3(.913,.611,-.364)))),4.);
        float beam=pow(saturate(dot(r,normalize(float3(.61,.467,-.791)))),6.);
        float comp=1.-smoothstep(967.,986.,t*24.);
        float seaWindow=smoothstep(967.,981.,t*24.)*(1.-smoothstep(1006.,1024.,t*24.));
        c*=.886-.146*seaWindow;
        c*=float3(.878,.833,.637)*(.649+.336*comp+.617*lit);
        // 后方云层的裂口固定在世界方向，镜头摆过肩后才露出，保留与头灯不同的色温。
        float storm=pow(saturate(dot(r,normalize(float3(.549,.586,-.617)))),31.);
        float shoulder=pow(saturate(dot(r,normalize(float3(.816,.507,-.291)))),39.);
        float edge=1.-smoothstep(968.,983.,24.*t);
        c+=float3(.057,.237,.491)*(storm*edge*.444+shoulder*.416)*(.473+.751*rank);
        c+=float3(.14,.367,.441)*(.19+.67*rank)*beam*(.267+.213*comp);
        c+=float3(.641,1.617,2.746)*flash*(.631+.446*lit)*(.391+.517*rank);
        // 远云受雷电照亮时，厚云处仍留深蓝。峰值亮缝单独在参与介质里积分。
        float plume=eddies(r*30.811+float3(-1.71,.79,.46)*(t-41.),tex);
        float gap=smoothstep(.337,.709,.57*plume+.31*veins+.21*gust);
        float corridor=smoothstep(.544,.721,r.y)*smoothstep(-.391,-.121,r.z);
        c*=mix(float3(1.),float3(.237,.48,.911)*(.361+.946*gap)*(1.-.426*corridor),smoothstep(.014,.314,flash));
        // 压低东侧低云的出光，风将上方偏暖的薄层分开。高位回闪时由厚云自身决定明暗。
        float height=smoothstep(.421,.633,r.y);
        float shelf=smoothstep(.661,.741,r.x)*(1.-smoothstep(.341,.536,r.y));
        float path=gauss((24.*t-993.41)/10.47);
        float valley=smoothstep(-.31,-.109,r.z);
        float dim=(.437*edge+.311*gauss((24.*t-1017.3)/7.67)+.103*(1.-valley))*shelf;
        float bright=pow(saturate(dot(r,normalize(float3(.85,.526,-.117)))),24.);
        float pale=pow(saturate(dot(r,normalize(float3(.711,.631,-.391)))),13.);
        float opening=pow(saturate(dot(r,normalize(float3(.361,.637,-.691)))),68.);
        float moisture=.417+.481*rank+.497*gap;
        float3 overcast=c*(1.-min(.964,dim));
        float crown=gauss((r.y-.631)/.101)*pale;
        overcast+=float3(.096,.141,.161)*crown*moisture*(.883+.397*edge-.411*valley)*(1.-.517*path);
        overcast+=float3(.053,.091,.167)*opening*(.134+.947*edge)*moisture;
        overcast+=float3(.056,.079,.114)*bright*path*moisture*(.536+.611*valley);
        overcast*=mix(float3(1.071,.976,.891),float3(1.069,1.,.946),height);
        c=mix(c,overcast,1.-smoothstep(.038,.349,flash));
    }
    if(lightning>.012&&((t>2.8&&t<3.66)||(t>33.58&&t<33.949)||(t>44.01&&t<44.77))){
        float seed=t<5.?171.:t<36.?486.:271.;
        float angle=atan2(r.x,abs(r.z));
        float2 coord=float2(angle-(t<5.?-.121:t<36.?1.066:-.47),r.y);
        if(g.cue.x==11.){coord.y=(coord.y-.084)*.826;coord.x+=.029+.383*(.311-coord.y);}
        float cloudLight=exp(-len2((coord-float2(.083,.245))*float2(5.,6.)));
        float bolts=bolt(coord,seed,g.cue.x==11.?.003716:.00159);
        if(g.cue.x==11.){
            // 左右两支受到云层的遮挡不同，主放电脉络从机体右端斜落至腕口后的海平面。
            float mainLine=boltOffset(coord.y,seed)+.22*coord.y;
            float shield=gauss((coord.x-mainLine)/.01);
            bolts*=.176+.917*shield;
        }
        c+=lightning*float3(.51,.821,1.168)*(bolts*(g.cue.x==11.?10.87:2.17)+cloudLight*(.711+veins*.841));
    }
    if(g.cue.x==11.){
        // 风暴右侧是埋在低云内的回闪。透过密云看到局部亮口，远天保留纵深。
        float bank=pow(saturate(dot(r,normalize(float3(.917,.209,-.277)))),5.);
        float fall=pow(saturate(dot(r,normalize(float3(.462,.54,-.819)))),4.);
        float mist=smoothstep(.09,.741,.573*ridge+.52*n+.38*veins);
        c=mix(c,c*float3(1.074,1.141,.929),.871);
        c+=float3(.027,.194,.274)*bank*(.39+.691*mist)*(.476+.491*ridge);
        c+=float3(.549,.772,1.135)*lightning*fall*pow(.317+.611*ridge,1.4);
        float returnFlash=gauss((t*24.-810.17)/3.33);
        c*=mix(float3(1.),float3(.181,.773,1.391),returnFlash);
        // 镜头贴着前臂横摇时，背光云层从近肩后露出来。远处阴云压住另一侧的海天线。
        float frame=t*24.;
        float sunBreak=gauss((frame-736.1)/10.17)+.459*gauss((frame-755.11)/12.41);
        float upperRim=pow(saturate(dot(r,normalize(float3(.053,.439,-.946)))),14.1);
        float skyShelf=pow(saturate(dot(r,normalize(float3(.23,.537,-.841)))),7.81);
        float curtain=pow(saturate(dot(r,normalize(float3(.937,.171,-.281)))),9.);
        float openings=.394+.943*ridge+.381*upper;
        c+=float3(.257,.549,.961)*openings*(upperRim*(.121+.417*sunBreak)+.053*skyShelf);
        c*=1.-curtain*(.431-.194*mist)*(1.-returnFlash);
    }
    if(g.cue.x==14.){
        // 天幕最底部有一层卷动的冷雾。逐段按光程混合被雨幕散射过的天光，削弱远云细节。
        float a=24.*t;
        float port=1.-smoothstep(1147.,1187.,a);
        float mast=1.-smoothstep(1066.,1092.,a);
        float3 drift=r*float3(2.81,5.74,3.96)-float3(.046,.027,.069)*(t-45.);
        float shape=skyNoise(shear(drift),tex);
        float deep=skyNoise(drift*2.231+shape*.271,tex);
        float density=smoothstep(.217,.77,.631*shape+.527*deep);
        float shaftLift=pow(saturate(dot(r,normalize(float3(-.433,.407,-.819)))),9.);
        float veil=gauss((r.y-.291+.14*(shape-.51))/.61);
        float lowWind=gauss((r.y-.19+.14*(deep-.5))/.336);
        float3 cloudTint=mix(float3(.068,.108,.141),float3(.077,.204,.364),port);
        float3 stormLight=mix(float3(.58,1.573,1.67),float3(.541,1.381,2.043),port);
        float3 shroud=cloudTint*(.081+.541*density)+stormLight*lightning*(.071+.343*density);
        c=mix(c,shroud,(.146+.213*lowWind)*veil*(.37+.671*smoothstep(.02,.47,lightning)));
        c+=float3(.316,.673,.873)*shaftLift*mast*lightning*(.131+.561*shape);
    }
    // 云底只接收被厚云过滤后的天光，回闪时保留短促的高动态范围。
    return c*float3(.516,.571,.569)*(.907+.321*saturate(lightning));
}
kernel void skyPass(texture2d<float,access::write> out[[texture(0)]],texture3d<float> tex[[texture(1)]],constant U& g[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    float2 uv=(float2(id)+.5)/float2(out.get_width(),out.get_height());
    out.write(float4(firmament(ray(uv,g),g,tex,hash2(id)),1),id);
}
fragment Surface horizon(Quad i[[stage_in]],texture2d<float> sky[[texture(0)]]){
    return {float4(sky.sample(linearEdge,i.uv).xyz,1.),float4(0.),float4(0.),float4(0.),float4(0.)};
}
