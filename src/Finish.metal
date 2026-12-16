// 在宽容度较高的线性光域积累子帧，保留高光的拖尾。
kernel void integrate(texture2d<float,access::read> src[[texture(0)]],texture2d<float,access::read_write> dst[[texture(1)]],constant float4& params[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    float3 rgb=src.read(id).xyz;
    float3 prev=params.x>0.?dst.read(id).xyz:float3(0.);
    dst.write(float4(prev+min(rgb,48.)*params.y,1),id);
}
kernel void reduceImage(texture2d<float,access::read> src[[texture(0)]],texture2d<float,access::write> dst[[texture(1)]],uint2 id[[thread_position_in_grid]]){
    uint2 i=id*2;
    float4 c=src.read(i)+src.read(i+uint2(1,0))+src.read(i+uint2(0,1))+src.read(i+1);
    dst.write(c*.25,id);
}
kernel void convolve(texture2d<float> src[[texture(0)]],texture2d<float,access::write> dst[[texture(1)]],constant float4& params[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    float2 sz=float2(src.get_width(),src.get_height());
    float2 uv=(float2(id)+.5)/sz;
    float w=0.;float3 c=0.;
    for(int j=-10;j<=10;j++){
        float k=exp(-sq(float(j)*.19));
        c+=src.sample(linearEdge,uv+float(j)*params.xy/sz).xyz*k;
        w+=k;
    }
    dst.write(float4(c/w,1),id);
}
float3 tone(float3 x){
    x=max(x,0.);
    return saturate((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14));
}
// 迎浪时溅到镜片边缘的失焦水滴。雨滴只在镜头的局部造成轻微折射。
float3 lensFilm(float2 p,float t,float scale,float strength){
    float2 grid=float2(scale,.5625*scale);
    float2 x=p*grid;
    float2 tile=floor(x);
    float2 f=fract(x);
    uint key=uint(tile.x)+1291u*uint(tile.y);
    float k=hash(key);
    float life=2.6+3.1*k;
    float z=fract(t/life+hash(key+521u));
    float seed=floor(t/life+hash(key+521u))*73.;
    float2 center=float2(.19+.62*hash(key+313u+uint(seed)),.21+.35*hash(key+1u+uint(seed))+.22*pow(z,3.));
    float2 d=f-center;
    d.y*=.79+.14*hash(key+223u);
    d.x+=.011*sin(23.*d.y+.577*t+seed);
    float rad=(.041+.144*pow(hash(key+51u),3.))*(.67+.27*z);
    float q=length(d)/rad;
    float edge=smoothstep(.12,.43,abs(p.x-.5)+.44*abs(p.y-.5));
    float mask=edge*strength*smoothstep(.49,.78,k)*smoothstep(.018,.101,z)*(1.-smoothstep(.43,.94,z));
    float rim=gauss((q-.89)*3.1);
    float a=mask*(1.-smoothstep(.76,1.31,q));
    return float3(a*d/rad*.0035,a*(.161+.329*rim));
}
// 印片的分色密度按片场连续变化。低照度主要修正厂灯色温，高光保留蓝白灯芯和闪电的冷色过渡。
float3 printBalance(float3 pixel,float3 center,float3 nearBlur,float3 wideBlur,float shot,float f){
    if(shot!=12.&&(shot<3.||(shot>11.&&shot!=13.&&shot!=14.)||shot==10.))return pixel;
    constexpr float3 weight=float3(.2126,.7152,.0722);
    float3 ink=255.*saturate(pixel);
    float y=dot(ink,weight);
    float3 foot=0.,shade=0.,steel=0.,soft=0.,glint=0.;
    float relief=.086;
    if(shot==3.){
        // 上摇过程中由钨丝检修灯渐变至闸口天光，地板反射留一层铜色。
        float daylight=smoothstep(273.,339.,f);
        foot=mix(float3(.07,-4.16,-4.42),float3(-.38,-2.61,-2.23),daylight);
        shade=mix(float3(3.41,-.936,-1.873),float3(.61,-.97,-.85),daylight);
        steel=mix(float3(4.61,2.19,1.29),float3(1.14,.14,-1.01),daylight);
        soft=mix(float3(.74,-1.09,-1.58),float3(.83,-.59,-4.61),daylight);
        glint=mix(float3(10.31,9.83,-4.34),float3(6.15,10.29,1.54),daylight);
        relief=.211;
        shade-=.761*gauss((f-307.4)/12.47)+.741*gauss((f-232.64)/11.81);
        soft-=5.641*gauss((f-351.41)/2.131);
        shade-=float3(1.967,1.241,1.041)*gauss((f-244.831)/12.441);
        shade+=float3(.866,1.147,1.194)*smoothstep(300.,333.,f);
        steel+=float3(.516,.751,.863)*gauss((f-333.541)/13.743);
        glint+=float3(3.871,3.976,3.017)*gauss((f-272.163)/21.164);
        glint-=7.86*gauss((f-351.41)/2.131);
        // 顶排灯逐步挤入镜头。低位保持履带内侧的深黑，迎光面受两次短促回闪。
        float orbit=smoothstep(306.,323.,f);
        float deck=1.-smoothstep(219.,236.,f);
        float hull=gauss((f-275.71)/14.271);
        float turn=gauss((f-346.36)/1.319);
        float blink=gauss((f-338.51)/1.749);
        float start=gauss((f-229.96)/2.191);
        float warm=gauss((f-239.17)/2.471);
        float rim=gauss((f-331.11)/3.476);
        float cold=gauss((f-317.716)/3.411);
        float mist=smoothstep(344.,354.,f);
        foot-=float3(.953,.891,.781)*(deck+.61*hull);
        shade+=float3(.731,.831,1.061)*(1.73*orbit-1.436*hull-1.31*deck-.371);
        shade+=float3(1.311,1.271,1.136)*(1.73*turn-2.431*start+.511*mist-.611*blink);
        steel+=float3(1.723,2.031,2.461)*(.61*orbit-.461*hull-.77*deck+.557*cold+.691*turn-1.17*blink);
        soft+=float3(.991,1.311,1.441)*(.714*orbit-1.073*hull-.617*deck+1.24*warm+1.74*cold+.79*turn-2.93*blink);
        glint+=float3(8.163,8.71,7.731)*(.749*rim+1.14*start+.49*warm+.449*turn+.367*mist+.516*cold);
        // 从运输台走灯过渡到顶排开口，暗漆、钢板、湿面和灯芯各有不同的曝光余量。
        struct Crane {float frame;float3 foot,shade,steel,soft,glint;};
        constexpr Crane points[]={
            {206.f,float3(-1.15,-2.23,-1.75),float3(3.82,2.35,0.92),float3(9.45,6.95,4.05),float3(11.33,6.09,3.53),float3(8.98,5.55,2.94)},
            {224.f,float3(-1.30,-1.66,-1.52),float3(5.72,5.79,3.42),float3(10.38,9.78,6.58),float3(15.89,10.89,5.53),float3(13.41,11.38,7.41)},
            {242.f,float3(-2.51,-2.45,-1.46),float3(2.57,4.22,3.76),float3(8.26,8.58,6.80),float3(15.89,11.75,6.33),float3(18.68,19.84,11.88)},
            {257.f,float3(-2.17,-3.05,-2.73),float3(0.32,0.84,0.57),float3(4.64,3.00,2.38),float3(14.29,8.31,2.31),float3(24.04,24.04,13.78)},
            {276.f,float3(-2.53,-3.33,-3.47),float3(-0.54,0.95,0.26),float3(4.31,3.74,3.40),float3(15.07,10.24,4.26),float3(24.04,24.04,17.56)},
            {294.f,float3(-2.10,-3.24,-3.15),float3(0.88,2.21,1.80),float3(5.96,6.61,6.54),float3(15.89,14.50,8.96),float3(23.28,24.04,20.37)},
            {310.f,float3(-1.80,-2.85,-2.54),float3(1.54,3.35,2.49),float3(6.78,7.30,8.25),float3(15.60,15.13,11.49),float3(24.04,24.04,19.05)},
            {328.f,float3(-1.32,-2.17,-1.95),float3(1.96,2.24,1.49),float3(9.97,9.86,7.97),float3(15.89,15.89,13.29),float3(24.04,24.04,19.56)},
            {340.f,float3(-1.33,-2.03,-1.77),float3(0.13,-1.34,-2.62),float3(7.40,4.47,2.30),float3(12.40,7.26,3.05),float3(24.04,21.16,9.58)},
            {347.f,float3(-0.26,-1.11,-0.73),float3(4.50,3.18,1.18),float3(10.38,8.31,5.30),float3(15.89,12.05,6.05),float3(24.04,24.04,14.39)},
            {354.f,float3(0.24,-0.19,-0.24),float3(2.90,1.86,0.76),float3(5.32,2.38,-0.06),float3(4.96,-3.91,-4.39),float3(12.54,0.82,-2.60)}
        };
        int index=0;
        while(index<9&&f>points[index+1].frame)++index;
        Crane a=points[index],b=points[index+1];
        float weight=smoothstep(a.frame,b.frame,f);
        foot+=mix(a.foot,b.foot,weight);
        shade+=mix(a.shade,b.shade,weight);
        steel+=mix(a.steel,b.steel,weight);
        soft+=mix(a.soft,b.soft,weight);
        glint+=mix(a.glint,b.glint,weight);
    }else if(shot==4.){
        // 门缝的蓝光经过肩甲时，黑铁与湿漆的暗部仍然分开。
        float fan=gauss((f-379.8)/1.771);
        foot=float3(-.87,-1.87,-1.77);
        shade=float3(1.37,.68,.74);
        steel=float3(-.27,.41,-2.89);
        soft=float3(.87,.05,-3.73)-7.1*fan;
        glint=float3(-3.46,-1.04,-1.93)-5.1*fan;
        relief=.146;
        float tail=smoothstep(369.,391.,f);
        shade+=float3(.57,.38,.14)*tail;
        soft-=float3(1.81,1.54,1.86)*(1.-tail);
    }else if(shot==5.){
        float turn=smoothstep(415.,445.,f);
        foot=float3(-2.03,-2.54,-2.65);
        shade=float3(-.88,-.35,.89);
        steel=mix(float3(.31,-.38,-3.2),float3(-1.56,.53,1.33),turn);
        soft=mix(float3(1.67,.01,-3.3),float3(-2.16,.83,2.21),turn);
        glint=float3(2.3,4.67,4.21);
        relief=.142;
    }else if(shot==6.){
        foot=float3(-3.22,-2.34,-1.57);
        shade=float3(-3.07,-.58,1.82);
        steel=float3(-2.94,-1.46,-2.08);
        soft=float3(-1.97,-2.97,-3.21);
        glint=float3(4.74,4.63,4.17);
        relief=.226;
        // 逆光段中保留门内深色部件的黑位，靠海一侧的湿亮边更接近白光。
        steel-=float3(.097,.917,2.717);
        glint+=2.77;
        // 暗处甲板的反射有轻微的绿偏。灯杆转向门外后，强闪压在镜片的跟光上，压缩上沿的饱和度。
        float flare=smoothstep(491.,499.,f)*(1.-smoothstep(504.,506.11,f));
        float after=smoothstep(505.14,506.66,f)*(1.-smoothstep(509.,511.37,f));
        float reverse=gauss((f-514.83)*.497);
        float pulse=gauss((f-480.79)*.67);
        float shore=smoothstep(516.,519.,f);
        float bounce=.59*gauss((f-477.14)/1.31)+.463*gauss((f-483.17)/.711);
        foot+=float3(.717,.717,-.67)+shore*float3(1.14,.963,.473);
        shade+=float3(.136,.443,-1.314)+shore*float3(1.214,1.061,.883);
        steel+=float3(.173,-.711,-2.631)+shore*float3(1.114,1.31,2.671);
        steel+=float3(-3.316,-2.037,-3.391)*flare+float3(2.13,.991,.71)*bounce+float3(.21,2.131,3.74)*after+float3(1.13,3.41,4.113)*reverse;
        soft+=float3(-.471,-.579,-2.613)-float3(6.871,2.619,4.776)*flare;
        soft+=float3(1.691,6.717,9.441)*after+float3(4.663,10.117,14.21)*reverse;
        soft+=float3(7.131,6.791,4.317)*bounce-float3(5.916,7.471,5.461)*pulse;
        glint+=float3(11.136,10.241,9.271)+float3(1.671,3.117,2.913)*flare;
        glint-=float3(19.831,19.367,18.53)*after+float3(34.74,36.131,33.981)*reverse;
        glint-=float3(13.61,13.14,11.638)*gauss((f-511.97)*.61);
        glint+=float3(.713,2.147,3.114)*pulse-float3(3.241,2.316,.961)*shore;
    }else if(shot==7.){
        foot=float3(-1.043,-.331,-.23);
        shade=float3(-.879,.879,-.637);
        steel=float3(.217,2.971,2.474);
        soft=float3(1.31,-1.43,-1.56);
        // 暴雨中两次闪光将中间调抬高，保留冷白高光下的闸墙纹理和长焦水雾。
        float storm=gauss((f-543.94)/1.102)+gauss((f-550.61)/1.163)+.16*gauss((f-546.7)/1.253);
        shade-=float3(.11,.19,.61);
        steel-=float3(.23,.41,1.091)+float3(3.79,5.71,5.13)*storm;
        soft+=float3(1.693,-.741,-1.631)-float3(8.717,9.711,8.147)*storm;
        glint=float3(25.163,24.74,25.431);
        float onset=gauss((f-543.14)*1.41)+.57*gauss((f-549.791)*1.47);
        float secondary=.621*gauss((f-546.871)*1.41)+.796*gauss((f-572.11)*1.91);
        soft+=float3(5.817,5.313,4.331)*secondary;
        steel+=float3(3.617,3.871,3.911)*secondary;
        glint+=float3(7.717,7.311,8.131)*secondary;
        shade+=float3(1.337,.816,.41)*onset;
        steel+=float3(5.113,6.137,6.667)*onset;
        soft+=float3(6.71,8.11,9.137)*onset;
        glint+=float3(9.311,10.13,10.97)*onset;
        // 雷光从崖壁穿至海面时，导引灯外圈和远处湿壁的亮度分开处理。
        float settle=smoothstep(548.36,552.71,f)*(1.-smoothstep(564.14,571.31,f));
        float sweep=gauss((f-542.21)/.931)+.913*gauss((f-546.04)/.913);
        float radius=smoothstep(89.,132.,y)*(1.-smoothstep(154.,208.,y));
        float faded=1.-smoothstep(540.,543.,f)+.643*smoothstep(562.,569.91,f)*(1.-smoothstep(570.,572.,f));
        float white=radius*(6.37*faded+2.79*storm);
        float head=gauss((f-544.19)/.917)+.913*gauss((f-550.837)/.781);
        float shore=gauss((y-33.71)/10.711);
        shade+=float3(.83,.56,-.741)*shore+.91*sweep;
        steel+=float3(.71,.516,-.246)*shore+3.171*sweep;
        soft+=float3(.21,-.471,-.899)+2.741*sweep+white-2.47*head;
        glint+=white+4.673*sweep+2.41*storm-1.96*settle;
        foot-=float3(.046,.117,.416);
        float cool=gauss((f-549.11)/.771)+gauss((f-553.04)/.71);
        shade-=float3(.71,1.286,1.673)*cool;
        steel-=float3(.91,2.311,3.176)*cool;
        soft-=float3(.81,2.177,3.317)*cool;
        relief=.143;
    }else if(shot==8.){
        float wash=smoothstep(575.,589.,f);
        foot=float3(-2.46,-1.83,.57);
        shade=float3(-3.21,.94,.67);
        steel=float3(-2.15,.41,-2.84);
        soft=mix(float3(-3.7,2.36,-2.17),float3(1.24,-1.21,-4.7),wash);
        glint=float3(4.67,4.19,7.81);
        relief=.176;
        float cusp=smoothstep(578.,584.,f)*(1.-smoothstep(590.,596.,f));
        soft+=float3(1.67,1.2,1.39)*cusp;
        glint+=float3(3.91,4.76,7.18)*cusp;
    }else if(shot==9.){
        foot=float3(-2.37,-2.23,-1.74);
        shade=float3(-4.06,1.47,1.17);
        steel=float3(-5.74,1.22,-2.3);
        soft=float3(-2.52,1.37,-1.23);
        glint=float3(9.38,-.86,4.47);
        relief=.081;
    }else if(shot==12.){
        relief=0.133;
        // 水面透光、青色反照和受闪电照射的白沫分区配平，深水留出层次。
        struct StridingPrint {float frame;float3 foot,shade,steel,soft,glint;};
        constexpr StridingPrint points[]={
            {847.f,float3(0.84,3.62,4.61),float3(-5.44,5.04,8.74),float3(-2.10,7.50,-5.16),float3(-7.60,-1.46,-10.31),float3(-10.45,-11.22,-13.84)},
            {851.f,float3(1.26,5.02,5.78),float3(-7.34,2.52,7.77),float3(-5.30,1.31,-7.99),float3(-12.44,-13.86,-20.66),float3(-5.74,-10.09,-22.16)},
            {856.f,float3(1.36,5.54,6.95),float3(-6.22,7.43,15.50),float3(-4.54,10.65,9.02),float3(-15.28,-4.29,-14.16),float3(-0.96,16.94,-3.84)},
            {861.f,float3(1.07,4.85,6.51),float3(-5.77,10.74,15.94),float3(-3.50,14.14,14.99),float3(-16.58,-0.54,-12.21),float3(-8.53,6.85,5.42)},
            {865.f,float3(0.73,3.53,5.77),float3(-4.62,11.26,16.27),float3(-3.24,16.35,17.21),float3(-18.95,-5.13,-15.49),float3(3.72,10.67,16.74)},
            {870.f,float3(0.71,2.82,4.84),float3(-4.71,8.92,16.66),float3(-6.20,10.26,9.86),float3(-19.06,-14.57,-22.02),float3(-0.03,-1.24,1.92)},
            {875.f,float3(1.15,3.18,4.59),float3(-3.97,10.48,17.56),float3(-4.03,12.80,6.52),float3(-14.08,-12.28,-17.50),float3(-4.19,-8.21,4.77)},
            {880.f,float3(1.76,3.81,4.60),float3(-4.71,9.72,15.11),float3(-8.31,-2.49,-13.86),float3(-16.56,-22.81,-25.85),float3(-2.50,-14.17,-9.66)},
            {884.f,float3(2.78,4.89,5.01),float3(-0.87,14.63,14.74),float3(-12.09,-10.67,-17.58),float3(-15.59,-18.76,-19.61),float3(3.77,-10.08,1.15)},
            {888.f,float3(4.18,6.69,6.10),float3(9.75,21.92,19.13),float3(-2.23,18.23,17.18),float3(-8.60,1.83,5.43),float3(4.55,12.90,41.78)},
            {891.f,float3(4.70,7.43,7.03),float3(9.64,22.42,21.94),float3(0.16,22.23,21.71),float3(-0.67,15.50,18.42),float3(16.54,28.64,49.98)},
            {896.f,float3(3.98,7.30,6.97),float3(-2.23,18.87,21.96),float3(-9.29,1.90,-0.77),float3(-15.67,-9.59,-10.96),float3(15.59,11.09,18.22)},
            {902.f,float3(3.42,6.03,6.27),float3(-2.46,16.04,21.77),float3(-5.99,11.38,10.31),float3(-6.47,9.45,8.17),float3(33.08,27.14,30.84)},
            {905.f,float3(4.18,6.03,5.96),float3(13.24,22.33,20.74),float3(10.34,31.76,31.76),float3(10.69,27.13,30.28),float3(23.02,32.09,48.03)},
            {907.f,float3(2.30,3.31,3.52),float3(6.99,15.02,13.26),float3(2.01,21.61,21.16),float3(-4.45,5.26,10.53),float3(5.04,11.88,25.58)},
            {910.f,float3(2.66,4.21,4.63),float3(3.81,16.24,17.78),float3(-1.18,16.58,19.69),float3(-16.30,-9.01,-1.22),float3(-7.56,-7.97,2.73)},
            {914.f,float3(2.05,4.04,4.88),float3(4.57,18.92,19.30),float3(2.64,21.49,24.87),float3(-0.02,5.04,7.64),float3(16.32,13.04,21.74)},
            {918.f,float3(0.61,3.60,5.75),float3(-0.91,11.29,16.17),float3(-0.07,20.12,21.00),float3(3.72,14.85,13.95),float3(16.22,8.51,14.10)},
            {923.f,float3(-0.45,2.47,4.61),float3(-3.34,5.21,8.10),float3(-2.69,15.67,14.13),float3(0.89,23.96,25.54),float3(33.07,31.45,35.29)},
            {928.f,float3(-0.64,2.03,3.37),float3(-4.82,2.51,3.75),float3(-3.33,11.12,6.41),float3(4.57,23.07,25.35),float3(34.02,33.48,39.96)},
            {933.f,float3(-0.91,0.76,1.46),float3(-5.39,-1.83,-2.80),float3(-4.52,6.46,1.07),float3(5.95,22.89,21.89),float3(32.24,31.19,38.68)},
            {940.f,float3(-1.06,0.07,0.28),float3(-5.86,-4.88,-8.80),float3(-5.40,-0.92,-5.08),float3(1.12,8.86,6.59),float3(34.76,27.07,30.04)},
            {946.f,float3(-1.24,-0.20,0.00),float3(-6.19,-4.89,-7.15),float3(-4.24,-0.70,-4.89),float3(-3.21,-0.15,-1.88),float3(30.25,17.38,19.05)},
            {951.f,float3(-1.18,0.82,1.50),float3(-5.35,0.34,-1.77),float3(-4.49,-1.85,-7.47),float3(-8.78,-8.03,-4.47),float3(23.04,5.29,7.17)},
            {956.f,float3(-1.02,1.54,2.82),float3(-5.37,3.35,4.21),float3(-6.53,-2.26,-8.17),float3(-7.85,-9.30,-6.46),float3(18.61,1.09,9.26)}
        };
        int index=0;
        while(index<23&&f>points[index+1].frame)++index;
        StridingPrint a=points[index],b=points[index+1];
        float weight=smoothstep(a.frame,b.frame,f);
        foot+=mix(a.foot,b.foot,weight);
        shade+=mix(a.shade,b.shade,weight);
        steel+=mix(a.steel,b.steel,weight);
        soft+=mix(a.soft,b.soft,weight);
        glint+=mix(a.glint,b.glint,weight);
    }else if(shot==13.){
        relief=.079;
        // 低机位从炉侧仰望面镜，积雨云来回遮住头灯。按钢面反光强度控制阴影蓝与日光白。
        struct Gauze {float frame;float3 foot,shade,steel,soft,glint;};
        constexpr Gauze points[]={
            {957.f,float3(-3.36,-3.15,-2.52),float3(-0.42,0.81,1.40),float3(1.22,1.52,2.59),float3(7.08,8.16,7.68),float3(2.08,9.83,6.17)},
            {960.f,float3(-2.79,-2.23,-1.55),float3(1.23,2.51,3.22),float3(1.95,1.51,2.54),float3(7.69,6.32,5.02),float3(4.95,12.29,7.65)},
            {963.f,float3(-2.60,-1.95,-1.18),float3(1.22,2.04,2.49),float3(-0.45,-2.18,-1.89),float3(4.97,4.89,2.73),float3(7.74,13.95,8.38)},
            {966.f,float3(-2.34,-1.73,-1.22),float3(-0.11,-0.03,0.08),float3(-2.42,-6.41,-7.53),float3(0.01,-0.27,-0.65),float3(11.36,18.44,12.40)},
            {970.f,float3(-1.59,-1.05,-1.43),float3(-2.75,-3.15,-3.67),float3(-2.57,-9.02,-12.05),float3(-7.91,-11.55,-8.13),float3(18.99,21.63,11.02)},
            {975.f,float3(-2.90,-2.21,-2.59),float3(-3.47,-4.56,-4.59),float3(-0.99,-4.42,-6.64),float3(-5.55,-8.87,-8.18),float3(17.96,25.41,16.35)},
            {978.f,float3(-3.73,-2.69,-2.55),float3(-3.33,-4.23,-3.78),float3(0.92,-0.75,-3.31),float3(-3.49,-4.09,-2.94),float3(19.42,28.73,20.22)},
            {979.f,float3(-3.20,-2.17,-1.77),float3(-2.72,-3.04,-2.63),float3(1.29,0.00,-2.76),float3(-1.75,0.18,0.50),float3(18.24,28.02,19.57)},
            {980.f,float3(-2.65,-1.18,-1.35),float3(-2.28,-1.13,-3.42),float3(1.20,0.68,-6.07),float3(5.44,6.17,0.00),float3(16.84,31.01,25.92)},
            {981.f,float3(-1.94,-1.40,-1.13),float3(-2.73,-1.14,-2.35),float3(-0.59,4.72,-2.43),float3(-6.02,10.72,-1.09),float3(8.44,24.39,10.68)},
            {982.f,float3(-1.81,-1.44,-1.10),float3(-3.46,-1.44,-2.71),float3(-0.56,2.66,-5.16),float3(-9.36,4.28,-7.37),float3(7.97,21.22,6.51)},
            {983.f,float3(-1.63,-1.37,-1.04),float3(-5.42,-1.33,-4.60),float3(-3.92,-7.69,-20.05),float3(-10.17,-0.58,-8.07),float3(-13.64,5.34,1.56)},
            {984.f,float3(-1.74,-1.50,-1.30),float3(-6.45,-2.33,-5.33),float3(-4.33,-9.83,-22.31),float3(-9.25,-4.98,-16.99),float3(-1.17,6.72,-1.56)},
            {985.f,float3(-2.19,-2.15,-2.65),float3(-7.14,-6.84,-7.72),float3(-2.84,-6.44,-13.99),float3(-7.61,0.16,-2.37),float3(-10.32,2.93,-0.02)},
            {986.f,float3(-1.89,-1.66,-1.11),float3(-4.16,-1.74,-3.80),float3(6.33,3.54,-12.54),float3(11.94,7.51,-7.09),float3(6.26,-1.25,-3.77)},
            {987.f,float3(-1.87,-1.69,-0.98),float3(-2.99,-1.87,-2.55),float3(-1.73,2.54,-11.84),float3(4.42,8.10,-6.62),float3(12.30,13.66,6.91)},
            {988.f,float3(-2.18,-2.37,-2.12),float3(-4.00,-5.15,-5.82),float3(-0.65,0.53,-3.82),float3(3.84,6.93,3.50),float3(14.91,18.15,10.15)},
            {990.f,float3(-3.82,-2.83,-1.46),float3(-1.80,-2.05,-1.03),float3(1.90,3.91,4.46),float3(8.85,13.17,12.05),float3(29.21,33.12,21.54)},
            {995.f,float3(-4.05,-2.98,-1.96),float3(-2.82,-2.64,-2.33),float3(-0.31,0.08,0.02),float3(-3.39,-3.22,1.27),float3(20.51,25.45,15.71)},
            {1001.f,float3(-2.79,-2.08,-0.91),float3(-3.98,-3.45,-3.07),float3(1.72,-0.76,-1.89),float3(-6.36,-5.02,-0.53),float3(16.08,22.00,11.52)},
            {1005.f,float3(-2.41,-1.91,-1.08),float3(-3.82,-3.11,-2.93),float3(1.91,-2.64,-5.23),float3(-4.41,-1.55,2.89),float3(21.41,25.43,12.78)},
            {1012.f,float3(-2.23,-2.22,-2.25),float3(-4.17,-3.13,-3.15),float3(4.60,-2.85,-6.91),float3(-1.82,5.36,12.31),float3(24.98,26.45,12.57)},
            {1017.f,float3(-3.45,-4.03,-4.59),float3(-7.20,-6.57,-6.81),float3(2.49,-7.21,-11.30),float3(-7.66,-0.08,8.43),float3(23.62,24.83,10.34)},
            {1025.f,float3(-4.49,-5.48,-5.95),float3(-8.62,-7.67,-7.61),float3(0.28,-9.54,-12.68),float3(-10.60,-1.31,8.84),float3(19.16,23.67,10.46)},
            {1032.f,float3(-4.85,-5.89,-6.09),float3(-8.94,-7.72,-7.59),float3(1.75,-7.29,-9.03),float3(-13.56,-3.01,7.45),float3(16.24,23.56,11.51)}
        };
        int index=0;
        while(index<23&&f>points[index+1].frame)++index;
        Gauze a=points[index],b=points[index+1];
        float weight=smoothstep(a.frame,b.frame,f);
        foot+=mix(a.foot,b.foot,weight);
        shade+=mix(a.shade,b.shade,weight);
        steel+=mix(a.steel,b.steel,weight);
        soft+=mix(a.soft,b.soft,weight);
        glint+=mix(a.glint,b.glint,weight);
    }else if(shot==14.){
        relief=0.084;
        // 将甲片和浪花按密度分区，雷击后的余辉连续回落。
        struct OrbitPrint {float frame;float3 foot,shade,steel,soft,glint;};
        constexpr OrbitPrint points[]={
            {1033.f,float3(-6.28,-1.93,0.58),float3(-4.59,-3.65,-8.36),float3(4.12,3.12,-7.96),float3(-0.91,2.60,1.05),float3(10.99,14.67,9.64)},
            {1040.f,float3(-6.43,-2.99,-0.27),float3(-7.16,-5.12,-9.88),float3(2.71,0.52,-13.65),float3(0.79,-0.27,-5.13),float3(25.04,34.08,16.54)},
            {1047.f,float3(-4.05,-2.95,-2.10),float3(-10.57,-10.50,-15.10),float3(-8.62,-2.68,-15.26),float3(2.12,7.12,4.20),float3(13.67,19.65,25.81)},
            {1051.f,float3(-3.13,-2.97,-3.32),float3(-6.86,-6.84,-13.23),float3(-4.84,-2.56,-15.23),float3(11.62,19.66,12.01),float3(15.93,20.59,31.70)},
            {1053.f,float3(-4.12,-4.55,-5.61),float3(-7.79,-8.34,-15.62),float3(-8.87,-7.24,-21.31),float3(2.29,-3.87,-8.37),float3(21.61,22.79,24.09)},
            {1056.f,float3(-5.04,-5.33,-6.83),float3(-7.56,-3.25,-7.97),float3(-7.86,-6.58,-14.13),float3(2.80,3.08,0.70),float3(42.06,42.39,29.17)},
            {1066.f,float3(-3.97,-3.81,-5.21),float3(-8.96,-3.95,-6.66),float3(-0.50,5.48,4.18),float3(8.69,20.28,21.15),float3(40.34,42.39,37.67)},
            {1073.f,float3(-1.20,-0.69,-1.77),float3(-6.88,-1.96,-3.68),float3(-0.05,3.71,-4.40),float3(8.33,14.17,13.31),float3(26.32,35.76,31.42)},
            {1080.f,float3(-0.99,-0.77,-1.44),float3(-6.22,-3.34,-9.23),float3(-6.94,0.88,-11.12),float3(3.92,15.14,9.01),float3(2.00,20.33,37.68)},
            {1086.f,float3(-0.81,-0.08,-0.65),float3(-6.71,1.59,-1.22),float3(0.57,3.59,-7.30),float3(16.52,18.91,10.79),float3(32.00,36.33,31.91)},
            {1092.f,float3(-0.59,-0.24,-0.55),float3(-4.86,-0.43,-2.58),float3(-6.61,-1.02,-11.61),float3(-0.14,1.40,-7.29),float3(15.14,21.73,16.07)},
            {1097.f,float3(-0.08,-0.06,-0.54),float3(-1.25,-1.05,-5.31),float3(-4.38,-5.11,-20.21),float3(-8.66,-12.57,-23.97),float3(4.52,5.50,10.42)},
            {1100.f,float3(0.60,0.74,-0.12),float3(1.75,2.32,-7.66),float3(-2.17,-0.43,-16.86),float3(-13.17,-16.68,-25.26),float3(10.54,9.68,-10.47)},
            {1106.f,float3(1.25,2.18,1.05),float3(0.99,3.65,-2.57),float3(3.06,6.36,-3.46),float3(-1.50,7.00,-2.27),float3(19.78,26.83,19.50)},
            {1111.f,float3(1.22,2.98,1.79),float3(-2.02,3.84,3.86),float3(3.48,2.21,-3.27),float3(3.08,8.88,6.15),float3(25.05,28.98,25.54)},
            {1115.f,float3(0.44,2.23,1.48),float3(-4.16,2.09,2.53),float3(-1.50,-3.49,-11.39),float3(-3.55,-7.07,-8.90),float3(12.77,12.48,12.51)},
            {1118.f,float3(-0.05,1.04,0.72),float3(-3.07,2.79,0.61),float3(-8.69,-11.74,-17.63),float3(-3.05,-9.88,-11.33),float3(8.15,12.66,23.92)},
            {1120.f,float3(0.04,0.91,0.32),float3(0.26,5.97,2.27),float3(-0.79,-2.53,-10.36),float3(2.77,-2.43,-6.28),float3(2.36,-4.24,3.27)},
            {1124.f,float3(-0.35,0.81,-0.27),float3(-0.40,3.33,-0.19),float3(7.00,3.45,-8.55),float3(3.93,1.44,-2.83),float3(10.90,-3.70,-11.57)},
            {1129.f,float3(-0.87,0.21,-0.38),float3(-0.84,-0.51,-6.44),float3(9.64,9.02,-0.72),float3(0.07,8.85,18.69),float3(19.38,11.96,2.54)},
            {1138.f,float3(0.00,0.93,0.16),float3(-0.19,-1.37,-6.82),float3(7.37,4.10,-2.44),float3(-8.11,4.40,20.83),float3(15.17,15.97,14.84)},
            {1149.f,float3(1.33,2.69,1.10),float3(-1.56,-2.05,-6.28),float3(1.11,-7.04,-14.70),float3(-11.61,-11.19,-6.05),float3(10.10,15.77,12.59)},
            {1161.f,float3(1.10,3.34,2.16),float3(-1.23,1.06,0.04),float3(2.65,-4.56,-13.08),float3(6.17,9.20,8.13),float3(13.18,25.57,29.27)},
            {1177.f,float3(-0.17,0.10,0.09),float3(-0.85,-0.91,-1.00),float3(0.50,-0.34,-1.27),float3(3.47,3.77,2.96),float3(4.86,6.05,5.32)},
            {1194.f,float3(-3.20,-1.48,-0.57),float3(-10.23,-13.32,-13.67),float3(3.03,-3.70,-8.80),float3(27.22,28.89,21.22),float3(37.22,42.39,27.02)},
            {1203.f,float3(-5.05,-1.39,1.78),float3(-9.13,-12.56,-14.68),float3(3.44,-3.64,-6.60),float3(24.30,21.29,24.26),float3(42.39,42.39,35.76)},
            {1213.f,float3(-5.14,-0.02,4.23),float3(-4.35,-6.10,-4.47),float3(5.16,-1.04,-0.06),float3(25.86,20.52,22.33),float3(42.39,42.39,40.01)},
            {1220.f,float3(-5.65,0.05,4.50),float3(-3.61,-4.08,-1.91),float3(4.15,-0.29,1.57),float3(23.53,18.63,21.68),float3(42.39,42.39,39.87)},
            {1231.f,float3(-6.15,-1.15,3.24),float3(-5.16,-6.35,-3.42),float3(4.95,0.83,3.43),float3(23.50,20.16,21.09),float3(42.39,42.39,38.07)},
            {1238.f,float3(-7.25,-3.14,-0.26),float3(-12.23,-16.99,-13.20),float3(-6.07,-13.66,-11.32),float3(13.99,5.97,10.18),float3(40.66,42.39,34.49)},
            {1242.f,float3(-5.30,-2.98,-0.70),float3(-12.02,-12.07,-8.49),float3(-7.75,-12.72,-8.50),float3(1.51,-3.68,3.15),float3(23.84,28.29,28.29)},
            {1246.f,float3(-7.72,-4.11,-0.40),float3(-12.92,-13.15,-7.76),float3(-4.70,-3.38,-2.76),float3(8.32,-2.26,-1.43),float3(33.16,42.39,24.17)},
            {1253.f,float3(-7.84,-2.49,1.77),float3(-6.36,-5.57,-0.69),float3(4.28,1.57,4.65),float3(20.29,16.46,17.12),float3(38.10,42.39,25.14)},
            {1261.f,float3(-6.04,-2.43,1.36),float3(-6.99,-7.34,-1.81),float3(6.57,5.94,7.18),float3(24.86,23.82,16.65),float3(30.58,40.28,16.21)},
            {1264.f,float3(-5.19,-2.45,1.09),float3(-9.69,-8.10,-1.32),float3(-11.44,-18.74,-8.62),float3(-3.53,-17.47,-11.32),float3(2.76,7.94,-3.22)},
            {1268.f,float3(-5.63,-2.67,2.34),float3(-6.70,-4.58,0.90),float3(-0.13,1.60,2.01),float3(18.02,20.43,14.03),float3(18.16,27.89,12.04)},
            {1276.f,float3(-5.67,-1.77,3.65),float3(-4.59,-1.76,1.26),float3(-0.55,-4.50,-1.78),float3(26.87,27.55,25.59),float3(28.76,38.14,20.44)},
            {1290.f,float3(-5.14,-0.33,4.46),float3(-4.28,-1.96,1.78),float3(-1.44,-6.20,-3.34),float3(21.69,20.24,19.00),float3(25.49,26.57,17.29)},
            {1297.f,float3(-4.53,-0.69,2.84),float3(-5.70,-5.56,-1.12),float3(-1.97,-7.84,-4.36),float3(15.43,5.92,5.12),float3(22.66,25.32,12.42)},
            {1301.f,float3(-3.66,-1.26,0.74),float3(-4.17,0.36,-0.30),float3(-4.49,-8.94,-4.37),float3(-4.56,-20.49,-7.10),float3(-0.25,5.83,2.93)},
            {1304.f,float3(-5.32,-2.33,0.44),float3(-9.57,-9.92,-6.54),float3(-7.40,-17.55,-14.76),float3(9.34,1.55,-1.62),float3(19.03,22.40,10.75)},
            {1308.f,float3(-6.13,-2.40,1.55),float3(-10.62,-12.63,-8.39),float3(-9.54,-17.53,-14.49),float3(9.04,-7.18,0.69),float3(26.46,30.45,18.94)},
            {1311.f,float3(-5.19,1.48,6.28),float3(-8.11,-3.94,1.36),float3(-4.22,-9.12,-7.51),float3(14.19,11.77,6.75),float3(29.16,38.15,17.79)},
            {1318.f,float3(-4.74,1.53,6.05),float3(-8.98,-9.28,-3.60),float3(-3.66,-14.01,-13.20),float3(14.55,6.17,0.88),float3(25.88,32.08,13.94)},
            {1321.f,float3(-3.98,-0.92,2.13),float3(-7.38,-7.60,-3.76),float3(-9.01,-17.48,-12.13),float3(-3.73,-18.14,-9.28),float3(15.80,19.65,13.22)},
            {1325.f,float3(-4.87,-1.57,1.62),float3(-7.85,-8.19,-3.09),float3(-1.94,-6.01,-2.34),float3(13.15,11.62,8.35),float3(18.43,26.78,14.75)},
            {1326.f,float3(-4.87,-1.57,1.62),float3(-7.85,-8.19,-3.09),float3(-1.94,-6.01,-2.34),float3(13.15,11.62,8.35),float3(18.43,26.78,14.75)}
        };
        int index=0;
        while(index<45&&f>points[index+1].frame)++index;
        OrbitPrint a=points[index],b=points[index+1];
        float weight=smoothstep(a.frame,b.frame,f);
        foot+=mix(a.foot,b.foot,weight);
        shade+=mix(a.shade,b.shade,weight);
        steel+=mix(a.steel,b.steel,weight);
        soft+=mix(a.soft,b.soft,weight);
        glint+=mix(a.glint,b.glint,weight);
    }else{
        // 两次雷光分开做密度补偿，不把肩灯周围的大面积蓝雾抬成均匀灰色。
        float strike=gauss((f-769.2)/4.31)+gauss((f-810.31)/4.54);
        float hold=smoothstep(732.,756.,f)*(1.-smoothstep(802.,826.,f));
        foot=float3(-2.41,-2.08,-.7);
        shade=float3(-1.17,-1.48,-.64);
        steel=float3(1.46,-2.43,-3.14);
        soft=float3(4.21,-2.78,-4.04);
        glint=mix(float3(1.29,1.93,4.45),float3(5.76,2.91,-1.78),hold);
        float lift=gauss((f-741.3)/3.87)+.89*gauss((f-812.)/4.01);
        shade+=lift*float3(1.91,2.41,3.11);
        steel+=lift*float3(2.41,3.19,4.21);
        shade-=strike*float3(1.41,1.77,2.13);
        steel-=strike*float3(4.81,4.64,4.22);
        soft-=strike*float3(5.13,4.741,3.86);
        relief=.149+.027*hold-.057*strike;
        float cold=gauss((f-769.41)/4.43);
        float second=gauss((f-810.21)/2.349);
        // 伸臂时反应炉正对镜头，回闪过后先恢复胸灯、最后恢复前臂的反差。
        float shield=gauss((f-734.17)/3.21)+.751*gauss((f-773.1)/1.714);
        shade-=1.84*shield;
        steel-=3.74*shield;
        soft-=3.96*shield;
        shade-=float3(1.9,1.831,1.641)*cold;
        steel-=float3(6.771,7.841,5.66)*cold;
        soft-=float3(10.721,12.383,8.211)*cold;
        glint+=float3(-4.241,-1.03,-2.309)*cold;
        steel+=float3(-1.17,1.41,4.967)*second;
        soft+=float3(-4.13,.79,5.713)*second;
        glint+=float3(-9.41,-.67,5.37)*second;
        // 掌缘越过胸前时压低雾中高光。第二道回闪进入旧漆，蓝色通道先恢复。
        struct Hold {float frame;float3 foot,shade,steel,soft,glint;};
        constexpr Hold points[]={
            {707.f,float3(-2.52,-2.48,-0.87),float3(-2.86,-1.00,0.20),float3(-2.64,6.70,7.35),float3(-5.94,1.08,2.83),float3(-17.73,-6.53,-0.30)},
            {720.f,float3(-0.74,-0.71,-0.57),float3(-0.80,1.02,-0.16),float3(2.37,0.61,-3.09),float3(1.35,-7.98,-12.11),float3(-6.64,-9.17,-14.69)},
            {734.f,float3(-0.91,-1.11,-1.04),float3(-2.96,-3.09,-4.46),float3(2.21,-7.24,-11.93),float3(3.57,-3.93,-9.90),float3(0.95,-0.37,-9.29)},
            {743.f,float3(-1.30,-1.03,-0.66),float3(-0.72,-0.64,-2.52),float3(1.53,0.96,-1.37),float3(4.00,1.76,-0.37),float3(-1.57,-9.50,-3.60)},
            {751.f,float3(-0.96,-0.36,0.02),float3(-1.75,-1.72,-1.22),float3(-4.91,-8.51,-8.76),float3(1.57,3.16,1.30),float3(15.15,27.62,11.45)},
            {764.f,float3(-0.49,0.47,0.44),float3(-1.46,-1.49,-1.42),float3(-6.14,-12.11,-11.67),float3(-0.41,-2.90,-9.49),float3(-4.29,-0.30,-14.15)},
            {769.f,float3(0.48,0.85,0.64),float3(3.85,4.75,1.06),float3(7.96,9.75,-1.05),float3(-4.04,-10.45,-14.61),float3(-16.83,-5.60,6.27)},
            {777.f,float3(0.88,1.63,1.40),float3(3.08,4.90,2.63),float3(1.06,-4.79,-11.24),float3(-4.81,-17.21,-25.66),float3(10.00,1.36,-15.16)},
            {787.f,float3(0.34,1.53,2.19),float3(1.32,0.84,1.01),float3(-1.16,-4.82,-5.44),float3(3.25,0.62,-2.07),float3(2.86,6.82,5.83)},
            {803.f,float3(0.45,1.30,2.06),float3(1.93,0.36,-0.06),float3(-0.40,-0.19,-0.03),float3(2.78,3.13,1.94),float3(-13.93,-8.13,2.94)},
            {810.f,float3(0.91,0.87,1.08),float3(1.87,1.04,1.25),float3(-3.05,0.96,2.90),float3(-4.73,2.07,6.13),float3(-8.03,1.27,3.33)},
            {816.f,float3(1.37,1.37,0.72),float3(1.93,-0.29,-2.18),float3(5.09,6.34,4.66),float3(6.34,4.07,1.66),float3(-0.65,-0.29,5.06)},
            {826.f,float3(2.09,2.12,0.70),float3(-0.55,-2.36,-5.22),float3(1.83,-0.88,-2.88),float3(5.40,1.51,-0.57),float3(6.99,12.49,5.43)},
            {837.f,float3(0.79,1.57,0.70),float3(-1.91,-1.82,-4.09),float3(0.36,-3.61,-5.11),float3(1.98,2.06,2.80),float3(-3.34,-1.75,4.28)},
            {846.f,float3(-1.93,-1.48,-0.33),float3(-4.75,-1.73,-1.53),float3(-0.84,-4.09,-5.84),float3(-3.04,2.18,3.50),float3(-6.44,5.04,8.84)}
        };
        int index=0;
        while(index<13&&f>points[index+1].frame)++index;
        Hold a=points[index],b=points[index+1];
        float weight=smoothstep(a.frame,b.frame,f);
        foot+=mix(a.foot,b.foot,weight);
        shade+=mix(a.shade,b.shade,weight);
        steel+=mix(a.steel,b.steel,weight);
        soft+=mix(a.soft,b.soft,weight);
        glint+=mix(a.glint,b.glint,weight);
    }

    float3 shift=mix(foot,shade,smoothstep(7.3,24.3,y));
    shift=mix(shift,steel,smoothstep(22.3,48.8,y));
    shift=mix(shift,soft,smoothstep(48.,99.4,y));
    shift=mix(shift,glint,smoothstep(98.,174.6,y));
    // 保持黑位与白点的斜率。限制局部增益，防止水滴和投光灯外圈出现描边。
    float3 room=mix(1.-exp(-max(ink,0.)*.194),1.-exp(-max(255.-ink,0.)*.048),step(0.,shift));
    ink+=shift*room*smoothstep(.23,5.41,y);
    float here=dot(center,weight);
    float pool=dot(.833*nearBlur+.167*wideBlur,weight);
    float lift=(here-pool)/(here+pool+.011);
    float mask=smoothstep(8.,33.,y)*(1.-smoothstep(142.,251.,y))*(1.-smoothstep(.69,.99,abs(lift)));
    ink*=1.+mask*relief*lift;
    return ink*(1./255.);
}
kernel void printFilm(texture2d<float> src[[texture(0)]],texture2d<float,access::write> dst[[texture(1)]],texture2d<float> small[[texture(2)]],texture2d<float> mid[[texture(3)]],texture2d<float> far[[texture(4)]],texture2d<float> streak[[texture(5)]],constant U& g[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    float2 size=float2(src.get_width(),src.get_height()),uv=(float2(id)+.5)/size;
    float2 d=uv-.5;
    float t=g.eye.w;
    float2 dv=d*dot(d,d);
    float2 st=uv-dv*.017;
    float wet=g.weather.x*(.16+.71*gauss((t-3.1)*.82)+.68*gauss((t-7.57)*.81)+.36*gauss((t-20.6)*1.16)+.49*gauss((t-24.38)*.91)+.37*gauss((t-31.78)*1.17)+.67*gauss((t-36.61)*.73)+.59*gauss((t-50.11)*.931));
    float3 drops=lensFilm(uv,t,21.,wet)+lensFilm(uv,t+13.,37.,wet*.71);
    float splash=1.31*gauss((t-24.414)*2.51)+.797*gauss((t-8.429)*2.71)+.37*gauss((t-36.873)*2.31);
    float run=smoothstep(23.886,24.371,t)*(1.-smoothstep(24.81,25.29,t));
    float flow=fb(uv*float2(11.134,3.416)-float2(0,3.774*(t-24.)));
    float2 pane=uv+float2(.009*flow,-.089*sq(clamp(t-24.12,0.,2.5)));
    drops+=lensFilm(pane,t+9.,9.7,run*1.74);
    drops+=lensFilm(pane,t+13.14,52.3,run*.971);
    if(g.cue.x==14.){
        // 风卷起少量近场海水扫过前镜组，焦点仍在机身。雨珠沿曲面滑动，背后亮斑在高光侧拉开。
        float f=t*24.;
        float arm=gauss((f-1097.21)/5.917);
        float rear=gauss((f-1265.71)/7.916)+gauss((f-1304.971)/8.391);
        float2 delta=float2(.007*flow,-.173*sq(clamp(t-45.576,0.,.77)));
        float3 nearBeads=lensFilm(uv+delta,t+4.126,6.383,.833*arm);
        nearBeads+=lensFilm(uv+delta*.51,t+6.117,10.134,1.324*arm+.537*rear);
        nearBeads+=lensFilm(uv,t+6.307,16.713,.574*arm+.516*rear);
        drops+=nearBeads;
    }
    if(g.cue.x==12.){
        // 低机位离回浪很近。两批落在保护玻璃上的水珠受侧风偏移，浅景深内只见薄边与小范围折射。
        float f=t*24.;
        float contact=gauss((f-855.61)/7.713);
        float splash=gauss((f-882.31)/12.917)+.876*gauss((f-917.971)/13.771)+.414*gauss((f-945.017)/11.617);
        float fade=smoothstep(904.41,922.71,f);
        float2 bias=float2(.00313*flow,-.0677*smoothstep(876.131,903.,f)-.1417*fade);
        float3 edge=lensFilm(uv+bias,13.117+t,8.731,.991*splash+.691*contact);
        edge+=lensFilm(uv+.316*bias,6.917+t,6.013,1.117*splash);
        edge+=lensFilm(uv-.141*bias,9.714+t,14.611,.614*splash+.551*contact);
        drops+=edge;
    }
    drops*=1.-g.storm.z;
    float film=(.132+.87*smoothstep(.289,.641,flow))*splash;
    float2 bend=float2(noise(uv*14.6+float2(.79*t,-3.116*t)),flow)-.5;
    st+=drops.xy+(.011*film+.0047*g.storm.z)*bend;
    float3 c=src.sample(linearEdge,st).xyz;
    c.r=src.sample(linearEdge,st+.0023*dv).r;
    c.b=src.sample(linearEdge,st-.002*dv).b;
    float3 a=small.sample(linearEdge,st).xyz,b=mid.sample(linearEdge,st).xyz,e=far.sample(linearEdge,st).xyz;
    float3 s=streak.sample(linearEdge,st).xyz;
    // 只让强光形成长尾，消除普通阴影经过大核模糊后产生的无来源泛灰。
    float3 halo=.046*a+.038*max(b-.042,0.)+.029*max(e-.083,0.);
    if(g.cue.x==10.){
        // 距离很近时光晕来自少数热面，沿机械开口向外扩散。避免宽泛的低频红光吞没叶片暗部。
        float approach=1.-smoothstep(666.,693.,t*24.);
        halo*=float3(.29,.53,.671)+float3(.109,.123,.071)*(1.-approach);
        float3 floor=float3(.027,.024,.019);
        c+=float3(.087,.111,.131)*max(c-.747*a-.273*b-floor,0.);
        c=max(c-float3(.067,.011,.002)*max(e.r-.143,0.),0.);
    }
    if(g.cue.x==11.){
        // 灼热的扇叶仅形成窄的余辉。横向反射留在转子正中，雨水折射的蓝光保留原来的扩散半径。
        float fire=smoothstep(.093,.461,b.r-1.431*b.g-.699*b.b);
        float3 surface=max(c-float3(.671,.594,.374)*a,0.);
        c+=float3(.087,.049,.004)*surface*fire;
        c=max(c-float3(.064,.006,.0002)*fire*max(e.r-.047,0.),0.);
        halo*=mix(float3(1.),float3(.281,.624,.913),fire);
        s*=mix(float3(1.),float3(.414,.52,.731),fire);
    }
    c=c*.934+halo+max(s-.68,0.)*float3(.036,.061,.104)*(g.cue.x==7.?.037:g.cue.w==4.?.131:g.cue.w==3.?.364:1.);
    if(g.cue.w==4.){
        float strength=(g.cue.x==6.?.047:g.cue.x==7.?.039:.087)+(g.cue.x==7.?.013:g.cue.x==8.?.027:.417)*gauss((t-23.931)*4.216);
        float3 source=max(e-.076,0.)+max(b-.217,0.)*.39;
        c+=source*strength*float3(.441,.719,1.267);
    }
    c=mix(c,b+float3(.131,.216,.32)*(.51+g.sun.w),drops.z*.51);
    c=mix(c,b*.686+.314*e,saturate(.123*film));
    if(g.cue.x==8.){
        float f=t*24.;
        float l=dot(c,float3(.224,.693,.083));
        float3 blur=.314*a+.436*b+.25*e;
        float soak=smoothstep(586.1,593.1,f);
        // 浪撞击镜片前，闪亮的水珠扩大高光在乳剂中的扩散半径。暗处的舱门骨架保留硬边。
        float crest=smoothstep(.031,.217,l)*gauss((f-584.91)/6.319);
        float haloLift=gauss((f-585.113)/6.617);
        c=mix(c,blur,(.017+.114*soak+.124*crest));
        c*=mix(float3(1.),float3(.943,.974,1.094),haloLift);
        c+=max(c-.786*a,0.)*.179*crest;
        c*=mix(float3(.641,.684,.71),float3(1.121,1.016,.937),smoothstep(.041,.31,l)+soak*(1.-smoothstep(.041,.31,l)));
        c+=max(c-.971*a,0.)*.217*(1.-soak);
        float signal=1.-smoothstep(581.,584.,f);
        float storm=smoothstep(583.,585.6,f)*(1.-smoothstep(589.,591.3,f));
        c*=mix(float3(.939,.995,1.001),float3(.914,.959,1.061),soak);
        c+=float3(.003,.008,.009)*signal;
        c*=.951-.027*signal+.079*storm-.041*gauss((f-582.61)/1.261)-.214*gauss((f-590.32)/1.116);
        float blue=saturate((c.b-.071)*2.)*signal;
        float pale=smoothstep(.614,2.41,l);
        c.r+=.136*pale*signal;
        c.g*=1.-blue*(.281-.26*pale);
        c+=float3(.007,.019,.026)*(1.-soak)*smoothstep(.43,1.,l);
        c*=mix(.821,1.111,smoothstep(.051,.539,l))*(1.-soak)+soak;
        c+=.031*max(e-.079,0.)*signal;
        c*=1.+.216*gauss((f-573.46)/3.17)+.146*gauss((f-581.21)/.87)+.267*gauss((f-591.21)/.717)+.297*gauss((f-593.646)/.77);
        c*=1.-.167*gauss((f-589.96)/.671);
        // 水面掠过镜片后，水滴和气泡让反差缓慢恢复。两次飞沫遮住引导灯的时间不同。
        c*=1.-.294*gauss((f-585.964)/1.917)-.109*gauss((f-588.789)/2.376);
        c*=1.+.246*gauss((f-596.141)/.671)+.083*gauss((f-574.46)/1.437);
        c*=1.-.361*gauss((f-583.973)/.569)-.113*gauss((f-589.61)/1.21);
        c*=1.-.21*gauss((f-586.041)/.586)+.097*gauss((f-585.09)/.51);
        c*=1.-.083*gauss((f-575.087)/.69)-.121*gauss((f-595.24)/.751)-.131*gauss((f-597.24)/.716);
        c*=1.+.257*gauss((f-577.337)/1.917)-.141*gauss((f-580.31)/.811);
        c*=1.-.057*gauss((f-595.613)/2.29)+.249*gauss((f-600.017)/1.064);
        c*=1.+.517*gauss((f-605.516)/1.469)+.47*gauss((f-609.66)/1.096);
        c+=float3(.008,.014,.023)*gauss((f-573.174)/1.947);
        c*=1.-.106*gauss((f-577.417)/1.373)-.086*gauss((f-583.916)/.791)+.013*gauss((f-592.171)/1.136);
        c*=1.-.076*gauss((f-588.21)/1.041)-.057*gauss((f-590.174)/.963);
        c*=1.+.197*gauss((f-576.134)/.544)+.144*gauss((f-578.781)/1.191)-.237*gauss((f-583.04)/.717);
        c*=1.-.114*gauss((f-585.03)/.517)-.193*gauss((f-591.126)/.611)+.213*gauss((f-593.153)/.641);
        float arc=gauss((f-584.171)/4.361);
        c+=arc*max(c-.851*b,0.)*float3(.067,.141,.196)*smoothstep(.071,.311,l);
        c*=1.-.051*gauss((f-590.153)/.611)-.109*gauss((f-593.071)/.676);
        c*=mix(float3(1.),float3(1.071,.976,.903),gauss((f-593.91)/2.37));
        // 靠近临界角的水珠和灯杯保留高光，近黑的水体不跟着整幅抬亮。
        float rising=smoothstep(573.13,577.161,f)*(1.-smoothstep(588.,591.11,f));
        float sparkle=smoothstep(.213,.611,l);
        float waterGloss=gauss((f-584.416)/4.931);
        float reflectivity=.207*rising+.219*waterGloss;
        float filmHold=smoothstep(583.111,585.,f)*(1.-smoothstep(588.631,590.611,f));
        c*=1.+reflectivity*(sparkle-.171-.23*filmHold);
        c*=1.-.071*filmHold*gauss((l-.216)/.176);
        c+=max(c-a*.827,0.)*(.103*rising+.137*waterGloss)*smoothstep(.133,.341,l);
        c*=1.+.051*gauss((f-589.117)/.513)+.041*gauss((f-591.973)/.793);
        float crown=gauss((f-581.113)/4.141);
        float crash=gauss((f-575.437)/3.937);
        float shoulderFilm=smoothstep(.271,.839,l);
        c*=mix(float3(1.),float3(.947,.989,.921),crash);
        c*=1.+crash*(.368*shoulderFilm-.137);
        c*=1.-.107*gauss((f-581.911)/1.347);
        c+=crash*max(c-.814*b,0.)*float3(.021,.137,.213);
        float opticalEdge=(.247*crown+.127*filmHold);
        c*=1.+opticalEdge*(smoothstep(.224,.671,l)-.199);
        c+=max(c-.829*b,0.)*opticalEdge;
        c*=1.-.044*gauss((f-593.179)/.747);
        c*=mix(float3(1.),float3(.976,.987,.874),gauss((f-590.614)/1.613));
        float glinting=gauss((f-590.879)/1.493);
        c*=1.+glinting*.416*smoothstep(.217,.643,l);
        float refract=gauss((f-592.73)/2.061);
        c*=1.+.031*gauss((f-591.027)/.735)+.102*gauss((f-593.117)/.684);
        c*=mix(float3(1.),float3(1.043,1.012,.956),glinting);
        c+=max(c-.887*b,0.)*refract*.277;
        c*=1.+.391*refract*(smoothstep(.246,.617,l)-.227)+.074*gauss((f-587.333)/.951);
        // 镜片从水面上方被拍入水中。按遮光、追浪与重新透光分配曝光，保留浪顶和蓝灯的高光肩部。
        float stepOut=gauss((f-577.741)/2.561);
        float curlUp=gauss((f-586.726)/1.397);
        c*=1.+.037*gauss((f-574.139)/.936)+.024*gauss((f-576.014)/.741)+.051*stepOut;
        c*=mix(float3(1.),float3(.927,1.044,1.036),stepOut);
        c*=1.-.074*gauss((f-582.276)/.911)+.041*gauss((f-581.121)/.687);
        c*=1.+.034*gauss((f-585.071)/.694)+.069*curlUp;
        c*=mix(float3(1.),float3(1.071,.964,.911),gauss((f-580.076)/.631));
        c*=1.-.084*gauss((f-593.147)/.976)+.027*gauss((f-591.076)/.613);
        // 水幕完全合拢前，闸口最后一次反照穿过涡流。冷光消退时水下转为含绿的暗蓝。
        float vent=smoothstep(598.3,603.4,f);
        c*=1.+.231*gauss((f-600.473)/.796)-.136*gauss((f-607.047)/.721)+.094*gauss((f-611.083)/.56);
        c*=mix(float3(1.),float3(1.143,.994,.919),vent);
        c*=mix(float3(1.),float3(.954,.986,1.097),gauss((f-591.711)/1.801));
        c*=1.-.073*gauss((f-581.441)/2.33)-.127*gauss((f-585.641)/.911);
        c*=mix(float3(1.),float3(.829,1.034,.973),gauss((f-573.337)/3.179));
        c*=mix(float3(1.),float3(.979,1.041,.871),gauss((f-580.891)/3.671));
        c+=float3(.027,.079,.123)*smoothstep(.441,1.37,l)*gauss((f-579.716)/3.431);
    }
    if(g.cue.x==9.){
        float f=t*24.;
        float depth=smoothstep(614.41,620.31,f);
        float swirl=gauss((f-637.3)/6.93);
        float glare=smoothstep(.181,1.137,dot(c,float3(.243,.689,.068)));
        float3 veil=.367*a+.453*b+.18*e;
        c=mix(c,veil,.347*(1.-depth)+.076*glare+.046*depth);
        float burst=gauss((f-622.41)/4.391)+.713*gauss((f-635.41)/8.147);
        c*=1.-.051*depth-.061*swirl+.131*burst-.113*gauss((f-616.89)/1.73);
        c*=1.-.036*smoothstep(619.,623.13,f)*(1.-smoothstep(642.,648.,f));
        c*=1.+.056*gauss((f-618.7)/2.13)+.076*gauss((f-634.11)/6.41)-.058*gauss((f-653.)/1.317);
        c+=float3(.007,.017,.021)*gauss((f-633.64)/5.847)*(1.-glare)*smoothstep(.21,.947,1.-uv.y);
        c.b*=1.-.064*glare;
        c.r*=1.-.216*depth*(1.-glare);
        c+=.064*max(c-.641*a,0.);
        c+=float3(.001,.016,.027)*(1.-depth);
    }
    if(g.cue.x==7.){
        float l=dot(c,float3(.224,.693,.083));
        float humidity=.611+.143*g.sun.w;
        float3 soft=.34*a+.48*b+.18*e;
        c*=mix(float3(.67,.797,.706),float3(1.027,1.043,.979),smoothstep(.021,.517,l));
        c+=humidity*max(soft-1.517,0.)*float3(.044,.099,.137);
        float glass=smoothstep(1.41,4.61,l);
        c=mix(c,a*.694+b*.306,.114*glass);
        c+=max(c-.91*a,0.)*float3(.227,.256,.243);
        c=mix(c,a,.137*smoothstep(.191,1.31,l));
        c*=float3(1.011,.994,1.076)*(.907+.083*g.sun.w+.031*gauss((t*24.-552.71)*.216));
    }
    if(g.cue.x==6.){
        float l=dot(c,float3(.229,.682,.089));
        float f=gauss((t*24.-501.)*.206);
        float3 shift=mix(float3(.954,.991,.974),float3(1.096,1.017,.944),smoothstep(.12,.61,l));
        float settle=smoothstep(485.,494.,t*24.);
        float white=1.-.167*gauss((t*24.-480.361)*.434);
        c*=shift*(.639+.473*smoothstep(.014,.54,l)+.061*f+.081*(1.-settle))*white;
        c*=.87+.171*g.sun.w+.091*gauss((t*24.-497.14)*.233);
        c*=1.+.047*gauss((t*24.-478.71)*.671)-.173*gauss((t*24.-505.11)*1.236);
        c*=1.+.143*gauss((t*24.-493.49)*.407)-.046*gauss((t*24.-499.1)*.346);
        c*=1.-.066*gauss((t*24.-507.73)*.761)+.127*gauss((t*24.-509.31)*1.617);
        c*=1.-.047*gauss((t*24.-504.63)*.791)+.147*gauss((t*24.-513.27)*.334);
        c*=1.+.066*gauss((t*24.-501.74)*.661);
        // 闸外第一帧仍处在上个镜头灯束的余辉里，随后才到达雷光的全幅曝光。
        c*=.689+.311*smoothstep(476.,477.,t*24.);
        float shutter=t*24.;
        c*=1.+.067*gauss((shutter-477.19)*1.13)+.037*gauss((shutter-483.14)*1.21);
        c*=1.-.051*gauss((shutter-482.03)*2.661)+.077*gauss((shutter-490.37)*.713)-.046*gauss((shutter-481.071)*2.13);
        c*=1.-.017*gauss((shutter-509.11)*1.39)+.004*gauss((shutter-506.71)*.49);
        c*=1.-.028*gauss((shutter-500.33)*.391)+.051*gauss((shutter-515.091)*1.33);
        c+=float3(.027,.061,.126)*max(0.,b.b-.377)*f;
        c+=max(c-1.061*a,0.)*float3(.431,.521,.476);
        c=mix(c,.577*a+.267*b+.156*e,.073*smoothstep(.137,1.37,l));
        c+=max(.46*a+.33*b+.21*e-.631,0.)*float3(.077,.146,.176);
        // 夜间高亮遇到湿滤镜会向邻近暗部扩散，弱光区仍然保留金属微结构。
        float storm=.613*gauss((t*24.-480.63)/3.47)+gauss((t*24.-500.141)/8.711);
        float water=fb(uv*float2(12.173,6.611)-float2(.317*t,2.143*t));
        float dew=smoothstep(.21,.683,water)*(.73+.736*storm);
        c=mix(c,a*.631+b*.291+e*.078,.073*dew);
        c+=max(.641*b+.359*e-.061,0.)*float3(.021,.037,.047)*dew;
    }
    if(g.cue.x==11.){
        // 扫光抵达湿润前组时，弱色散和散射沿光轴向外展开，强闪结束后恢复局部对比。
        float beam=.83*gauss((t*24.-769.71)*.436)+.331*gauss((t*24.-811.)*.423);
        float3 diffusion=a*.27+b*.47+e*.26;
        c+=max(e-.036,0.)*float3(.096,.164,.097)*beam;
        float emberBloom=smoothstep(.104,.774,c.r-1.697*max(c.g,c.b));
        c=mix(c,diffusion,.029+.093*beam+.169*emberBloom);
        c+=max(.467*a+.36*b+.173*e-.032,0.)*float3(.063,.027,.002)*emberBloom;
        c*=float3(.916,.973,.953)*(1.-.057*smoothstep(812.,827.,t*24.));
        if(t*24.>818.){
            // 长焦镜组的单侧拖光。取样来自实际穿过指缝的红热金属，手掌遮住发光点时亮带一并收回。
            float frame=t*24.;
            float2 focus=toUV(project(g.core.xyz,g));
            float amplitude=smoothstep(818.37,824.17,frame);
            float2 delta=(st-focus)*float2(1.,.5625);
            float influence=1.-smoothstep(.091,.206,length(delta*float2(.87,2.31)));
            if(influence>.0001){
                float pitch=mix(.019,-.176,smoothstep(831.43,845.61,frame));
                float2 radial=float2(1.,pitch/.5625);
                float energy=0.,veil=0.;
                for(int h=0;h<27;h++){
                    float dist=(h+.35)/27.;
                    float2 uvTap=st-radial*(.114*dist);
                    float3 tap=small.sample(linearEdge,uvTap).xyz;
                    float heat=max(.0,tap.r-max(tap.b*2.431,tap.g*1.87));
                    float amber=smoothstep(.106,1.217,tap.g)*smoothstep(.813,4.617,tap.r);
                    float2 local=(uvTap-focus)*float2(1.,.5625);
                    float window=gauss((local.y+.0003)/.0064)*gauss(local.x/.0213);
                    float radiant=min(6.1,heat)*(.031+.969*amber)*exp(-dist*3.613)*window;
                    energy+=radiant;
                    veil+=max(.0,min(4.717,tap.r)-1.1*tap.g)*exp(-dist*1.731);
                }
                float profile=amplitude*influence*(.717+.493*gauss((frame-826.71)/4.14));
                c+=profile*(float3(.0741,.0183,.00077)*energy+float3(.00093,.000191,.0000031)*veil);
            }
        }
        float f=24.*t;
        float pulse=gauss((f-769.113)/2.541);
        float tail=gauss((f-775.93)/5.416);
        float second=gauss((f-810.266)/4.171);
        float floorLight=dot(c,float3(.214,.716,.07));
        float mid=smoothstep(.019,.17,floorLight);
        float hot=smoothstep(.147,.766,floorLight);
        // 高光滚降保持雷光的峰值，降低厚云和远方雾带的中灰，保留前臂的暗蓝底色。
        float reflectance=.929+.126*hot-.082*mid*(1.-hot);
        float under=1.-.119*tail-.164*second-.093*gauss((f-748.)/8.41);
        float stock=reflectance*under;
        float ember=max(c.r-max(c.g,c.b)*1.39,0.);
        // 暗红区与中心白热金属分开，暖色反光只保留在炉口轮廓。
        float star=1.-smoothstep(1.671,4.331,c.r);
        float hotMetal=smoothstep(.073,1.117,ember)*star;
        c*=1.-float3(.09,.233,.41)*hotMetal;
        c+=float3(.023,.006,.001)*smoothstep(.143,.934,ember)*smoothstep(.034,.327,c.r);
        stock=mix(stock,.844,pulse*.639);
        stock*=1.-.143*gauss((f-817.31)/5.631);
        stock+=.211*gauss((f-727.516)/12.771)+.084*gauss((f-844.11)/8.216);
        stock+=.101*gauss((f-799.517)/12.617);
        stock+=.071*gauss((f-779.416)/4.741);
        stock-=.076*gauss((f-766.41)/2.71);
        stock-=.176*gauss((f-772.31)/2.11)+.086*gauss((f-778.36)/3.49);
        stock+=.041*gauss((f-781.96)/1.49);
        stock+=.069*gauss((f-770.03)/.93);
        // 引雷的一瞬先从云底透亮，第二次回闪的亮线只在积水和未遮挡的远天保存。
        stock*=1.+.091*gauss((f-708.)/4.41)+.037*gauss((f-838.)/9.79);
        stock*=1.-.143*gauss((f-769.037)/.737)+.113*gauss((f-772.29)/1.16);
        stock*=1.+.144*gauss((f-767.516)/.931)-.086*gauss((f-771.011)/.562);
        stock*=1.-.062*gauss((f-813.66)/1.653)-.109*gauss((f-809.)/.576)+.13*gauss((f-806.01)/.704);
        stock*=1.+.039*gauss((f-790.31)/9.14);
        c*=mix(float3(1.),float3(.97,.971,.917),second);
        float push=gauss((f-776.3)/5.413)+.407*gauss((f-730.)/12.36);
        c+=max(.546*a+.341*b+.113*e-.097,0.)*float3(.046,.161,.244)*push;
        // 快门积分以后再校准短闪期间的光圈。远端灯光沉下去时，近侧海雾保留一点蓝色。
        stock*=1.-.129*gauss((f-718.91)/10.11)-.041*gauss((f-730.14)/2.21);
        stock*=1.+.093*gauss((f-733.616)/1.036)-.041*gauss((f-741.03)/2.56);
        stock*=1.+.141*gauss((f-767.211)/1.749)-.127*gauss((f-769.01)/.683)+.061*gauss((f-770.133)/.836);
        stock*=1.-.193*gauss((f-783.9)/2.917)-.041*gauss((f-792.31)/7.744);
        stock*=1.-.074*gauss((f-806.13)/.849)-.123*gauss((f-811.799)/1.513)-.197*gauss((f-813.)/.64);
        stock*=1.+.104*gauss((f-824.411)/5.21)+.039*gauss((f-831.49)/3.31);
        float headFall=1.-smoothstep(730.,744.,f);
        float3 redAir=max(c.r-max(c.g,c.b)*1.814,0.)*float3(1.,.146,.041);
        c-=redAir*.087*headFall;
        c*=mix(float3(1.),float3(1.101,1.046,.931),pulse);
        stock*=1.+.094*gauss((f-723.)/11.71)+.116*gauss((f-750.21)/3.81);
        stock*=1.-.119*gauss((f-779.21)/5.716)-.136*gauss((f-824.41)/3.671);
        // 头顶雷光照进镜面时小幅收光，云脚过境后恢复。两次回闪之间不改变黑点。
        stock*=1.-.096*gauss((f-769.397)/2.441)+.169*gauss((f-761.413)/5.711)+.093*gauss((f-777.91)/5.769);
        stock*=1.+.077*gauss((f-730.441)/5.331)-.071*gauss((f-805.416)/5.177);
        stock*=1.+.141*gauss((f-823.31)/3.717)-.057*gauss((f-843.41)/4.379);
        c*=stock;
        c+=float3(.0019,.0031,.0043)*(1.-mid)*smoothstep(722.,746.,f);
        float apron=gauss((f-746.71)/4.391)+.717*gauss((f-755.17)/5.17);
        c*=1.+.063*apron+.083*gauss((f-827.17)/12.711)+.011*gauss((f-810.037)/2.417);
        c*=1.-.047*gauss((f-778.841)/4.917)-.043*gauss((f-744.619)/2.491);
        // 抬臂遮住第一束灯时压低照到前景的返光，露出的天空和尾灯分别保留色温。
        float driftStop=gauss((f-729.219)/1.371);
        float stopDown=.207*driftStop+.063*gauss((f-727.236)/1.249);
        float dimFog=gauss((f-780.794)/2.776);
        stopDown+=.076*dimFog+.127*gauss((f-798.186)/2.261);
        stopDown+=.084*gauss((f-766.011)/.771)+.019*gauss((f-767.671)/1.116);
        float rebound=.079*gauss((f-775.339)/1.013)+.061*gauss((f-786.26)/1.711);
        rebound+=.081*gauss((f-815.1)/2.02)+.039*gauss((f-841.137)/5.367);
        c*=1.-stopDown+rebound;
        c*=1.-.077*gauss((f-767.116)/.713)+.096*gauss((f-772.137)/.873)+.043*gauss((f-769.11)/1.914);
    }
    if(g.cue.x==13.){
        float flash=saturate(g.sun.w*.88);
        float3 wet=.31*a+.41*b+.28*e;
        c+=float3(.031,.146,.273)*max(wet-.064,0.)*flash;
        c=mix(c,wet,.031+.071*flash);
        float density=smoothstep(.169,.731,dot(c,float3(.271,.619,.11)));
        c*=mix(float3(1.),float3(.947,.971,1.151),density*flash);
        // 保留暗部的低饱和蓝；经过云隙时湿甲的乳白高光先于暗部抬升。
        float f=t*24.;
        float y=dot(c,float3(.211,.716,.073));
        float glint=smoothstep(.07,.291,y);
        c+=max(.43*b+.57*e-.287,0.)*float3(.074,.131,.119)*glint;
        c*=float3(1.023,1.012,1.037)*(1.+.057*gauss((f-968.)/7.11)+.049*gauss((f-1006.)/6.31));
        c*=mix(.839,1.056,glint)*(1.-flash*.066-.026*gauss((f-980.41)/2.83));
        c+=float3(.0026,.0044,.0092)*(1.-glint)*(.674+flash*.671);
        float near=gauss((f-981.51)/.962);
        float frost=gauss((f-983.241)/.621);
        // 保留第一次强闪的暖白芯，压低远处侧光经过镜片后在红通道的漫溢。
        c*=1.+near*float3(.064,.047,.011)-frost*float3(.141,.04,.016);
    }
    if(g.cue.x==12.){
        // 在金属受光侧留下窄白边，翻开的水膜内部受天光照射，前缘仍被浪体自己挡住。
        float surge=gauss((t-37.417)/.563);
        float intensity=dot(c,float3(.211,.716,.073));
        c*=mix(.653,1.027+.117*surge,smoothstep(.117,.511,intensity))+.067*surge;
        c+=float3(.021,.051,.083)*max(e-.384,0.);
        // 随着前浪经过镜面，主光由水面整体反射收成腿侧的一线。长焦逆光处扩散，暗部保留密度。
        float f=24.*t;
        float transfer=smoothstep(883.,900.,f);
        float pulse=gauss((f-864.9)/6.1);
        float cross=gauss((f-880.21)/8.17);
        float late=gauss((f-947.)/11.631);
        float dim=gauss((f-858.)/11.3);
        float3 sparkle=max(.117*a+.53*b+.353*e-.24,0.);
        c+=sparkle*float3(.163,.147,.176)*(.941+.31*late);
        float3 smear=.311*a+.374*b+.315*e;
        float peak=gauss((f-857.4)/14.91);
        // 在蓝色高光中保留贴水的气泡。泡沫漫反射沿浪脊铺开，不把整块钢板柔化。
        float seaBlue=smoothstep(.023,.237,c.b-.711*c.r);
        c=mix(c,smear,.026+.083*peak+.094*seaBlue);
        float shineEdge=smoothstep(.173,.731,dot(c,float3(.19,.71,.1)));
        c+=max(.361*a+.469*b+.17*e-.071,0.)*float3(.036,.063,.067)*seaBlue*shineEdge;
        c*=1.+.044*transfer-.071*pulse-.186*dim+.067*cross;
        float strength=smoothstep(.06,.451,intensity);
        c*=mix(.841,1.131,strength);
        // 浪花被侧光击亮时让高光趋向冷白，保留深水透出的微弱导航绿。
        float hue=dot(c,float3(.2126,.7152,.0722));
        float catchLight=smoothstep(.191,1.641,hue);
        c=mix(float3(hue)*float3(.281,.839,1.29),c,.931-.113*catchLight);
        float whiteOut=gauss((f-911.07)/6.941);
        float seaFill=smoothstep(923.,950.,f);
        float charge=gauss((f-890.17)/5.837);
        c*=float3(.797,1.017,1.079)*(1.+.054*transfer+.073*late-.164*dim);
        c*=1.-.129*charge+.089*seaFill-.021*whiteOut;
        c*=1.-.139*gauss((f-902.)/1.491)-.061*gauss((f-914.)/1.471)+.117*gauss((f-897.71)/2.417);
        c*=1.-.217*gauss((f-910.37)/1.737)-.137*gauss((f-913.17)/1.371)+.147*gauss((f-903.731)/.93);
        // 后半拍的薄雾靠暗部层次显出纵深，保留水面下的绿光。
        float heldGreen=smoothstep(.013,.319,c.g-.894*c.b);
        float smoke=smoothstep(882.,891.,f)*(1.-.887*heldGreen);
        c*=1.-.197*gauss((f-897.461)/6.97)*(1.-.781*heldGreen)-.173*gauss((f-890.117)/.971);
        c*=1.-smoke*float3(.126,.26,.237);
        c*=1.+float3(.143,.311,-.096)*heldGreen*(.811+.19*peak);
        // 雷击时主闪间隔很短。快门打开期间的光量由穿过雨层的第一道回光和二次冲击分别决定。
        float corona=.194*gauss((f-887.731)/3.416)+.337*gauss((f-891.371)/.961);
        float bounce=.294*gauss((f-903.031)/.713)-.266*gauss((f-904.123)/.721);
        float firstCrest=.129*gauss((f-905.17)/.653)+.347*gauss((f-907.847)/.914);
        float secondCrest=.253*gauss((f-911.471)/1.177)+.121*gauss((f-914.116)/.76);
        float strike=.31*gauss((f-917.043)/.617)+.213*gauss((f-915.187)/.816);
        float skyglow=.67+.391*smoothstep(.031,.916,intensity);
        c*=1.+skyglow*(corona+bounce+firstCrest+secondCrest-strike);
        c*=1.-.221*gauss((f-909.187)/.631)-.217*gauss((f-890.17)/.597);
        c*=1.+.229*gauss((f-916.036)/.469)-.17*gauss((f-917.173)/.53)+.064*gauss((f-918.067)/.617);
        float head=smoothstep(.067,.417,e.g)*(1.-smoothstep(.214,.917,e.r));
        c+=float3(.009,.037,.064)*head*gauss((f-885.211)/1.141);
        float frost=smoothstep(919.17,931.43,f);
        float hot=gauss((f-909.931)/1.367)+.43*gauss((f-916.861)/1.419);
        float core=gauss((f-908.047)/2.317)+.47*gauss((f-915.97)/.67);
        float density=smoothstep(.071,.331,intensity);
        c*=1.-.147*frost*density+.157*gauss((f-916.016)/.641)+.046*core;
        c+=max(c-.294,0.)*float3(.441,.313,.19)*hot;
        c*=1.-.081*gauss((f-884.37)/1.417);
        // 灯口的白芯只留在穿透效率高的波片里，控制低亮度绿色散射。
        float firstStep=gauss((f-852.13)/12.97);
        c*=1.-heldGreen*firstStep*float3(.127,.192,.023);
        c+=float3(.137,.073,.039)*firstStep*heldGreen*smoothstep(.761,1.61,c.g);
        c*=1.+.117*gauss((f-885.)/.931)+.103*gauss((f-894.)/.711)+.091*gauss((f-905.)/.617);
        c+=(.081+.071*transfer)*max(c-.971*a,0.);
    }
    if(g.cue.x==14.){
        float back=smoothstep(1176.,1211.,t*24.);
        float flare=.161*gauss((t*24.-1241.)/4.87);
        float3 gauze=max(.23*a+.381*b+.389*e-.107,0.);
        float3 halation=gauze*float3(.03,.079,.092)*(.36+1.781*flare);
        float late=smoothstep(1116.,1144.,t*24.)*(1.-smoothstep(1167.,1186.,t*24.));
        float tip=.679*gauss((24.*t-1081.)/5.71);
        float3 pick=.411*a+.373*b+.216*e;
        float out=gauss((24.*t-1118.)/13.67);
        c+=float3(.223,.274,.221)*max(pick-.072,0.)*(.71*late+.987*tip+.61*out);
        float filmLight=dot(c,float3(.211,.713,.076));
        float middle=1.-smoothstep(.132,.613,filmLight);
        float shaft=gauss((24.*t-1099.)/7.67);
        c*=1.+.151*late+.146*tip-.194*gauss((24.*t-1053.)/17.31);
        c*=1.+(.193-.439*middle)*tip+(.162-.361*middle)*out+(.071-.143*middle)*shaft;
        c+=back*halation;
        c*=mix(float3(1.),float3(.636,.694,.667)+.481*flare,back);
        float tail=smoothstep(1221.,1261.,t*24.)*(1.-.867*flare);
        c*=1.+tail*(.184-.461*(1.-smoothstep(.031,.264,filmLight)));
        c*=1.-.166*gauss((t*24.-1254.)/8.811)*smoothstep(.057,.211,filmLight);
        float3 gel=float3(.0061,.0056,.0037)*gauss((t*24.-1157.31)/14.43)*gauss(filmLight/.091);
        c+=gel*(.471+.714*smoothstep(.008,.076,filmLight));
    }
    if(g.cue.w==2.){
        float high=smoothstep(.866,.981,g.cue.y);
        float3 bright=max(e-.144,0.)+.417*max(b-.221,0.);
        c+=bright*float3(.121,.126,.114)*(.531+high);
        c*=1.011+.171*smoothstep(.173,.519,g.cue.y)-.083*high+.136*gauss((24.*t-256.141)/26.976);
        c*=.83+.179*smoothstep(.04,.317,dot(c,float3(.21,.72,.07)));
        float f=24.*t;
        float toe=1.-smoothstep(244.,262.,f);
        float shade=smoothstep(303.,321.,f)*(1.-smoothstep(344.,352.,f));
        float shoulder=smoothstep(.026,.246,dot(c,float3(.211,.713,.076)));
        c*=1.+toe*(.273*shoulder-.117-.18*gauss((f-244.3)/5.76))-.136*shade;
        // 低照度部分保留银盐颗粒的细节。靠近门楣时，灯杯边缘透过湿镜面泛出淡蓝色。
        float meter=dot(c,float3(.236,.687,.077));
        float lift=smoothstep(287.,324.,f);
        float release=smoothstep(345.,355.,f);
        float metallic=smoothstep(.063,.536,meter);
        float cool=gauss((f-274.93)/22.711);
        float3 scatter=.41*a+.351*b+.239*e;
        c*=float3(.949,1.,1.023)*(.756+.317*metallic-.032*cool+.047*lift-.078*release);
        c+=max(c-.896*a,0.)*float3(.171,.166,.143)*(.873+.217*lift);
        float mark=gauss((f-337.36)/8.396);
        float crest=smoothstep(348.,355.,f);
        float pool=gauss((f-283.171)/11.667);
        float base=gauss((f-245.71)/17.267);
        float aperture=smoothstep(273.,324.,f);
        c*=float3(1.,.994,.986)*(1.-.099*base+.031*pool-.044*aperture-.054*crest);
        c*=1.-.064*gauss((f-212.137)/2.773)-.033*gauss((f-302.71)/9.726);
        c*=1.-.047*gauss((f-338.73)/1.726)+.044*gauss((f-346.26)/1.243)-.021*aperture;
        c+=max(c-.876*a,0.)*float3(.149,.153,.171)*(.211+.591*aperture);
        c+=max(.514*a+.486*b-.163,0.)*float3(.054,.077,.123)*mark;
        c+=max(.41*b+.59*e-.071,0.)*float3(.063,.091,.116)*crest;
        // 闸门将开时地面的回汽翻起。镜片下沿沾到浅薄水雾，回光只在两侧的高入射角区域升起。
        float flareEdge=smoothstep(337.,355.,f)*gauss((uv.y-1.043)/.132);
        float flareLeft=.116*gauss((uv.x-.037)/.173)+.189*gauss((uv.x-1.013)/.166);
        c+=float3(.49,.551,.607)*flareEdge*flareLeft*(.414+.849*release);
        c+=max(scatter-.173,0.)*float3(.047,.069,.086)*(.097+release);
        c*=1.+.116*gauss((f-208.17)/8.931)-.096*gauss((f-330.31)/9.717)-.146*gauss((f-347.287)/2.83);
    }
    if(g.cue.x==4.){
        // 乳剂在肩甲和灯口的细亮边起晕，闪电经过时降低明部的局部反差。
        float strike=gauss((t*24.-381.94)*.79);
        float wash=1.-smoothstep(.025,.27,g.cue.y);
        float y=dot(c,float3(.21,.72,.07));
        float3 soft=.421*a+.369*b+.21*e;
        c*=.911+.247*smoothstep(.021,.277,y)+.039*wash;
        c+=smoothstep(.081,.618,y)*max(c-a*.745,0.)*.22;
        c*=.942+.326*smoothstep(.051,.613,y);
        c+=max(a-.176,0.)*float3(.018,.074,.091)*(.637+.717*strike);
        c+=max(soft-.021,0.)*float3(.077,.134,.163)*(.211+.771*strike+.367*wash);
        c+=float3(.0021,.0011,.0011)*(1.-smoothstep(.009,.091,y));
        float flash=gateSky(24.*t);
        float red=smoothstep(.03,.37,c.x-max(c.y,c.z));
        float glass=smoothstep(.011,.327,soft.x-max(soft.y,soft.z));
        // 炉口在潮湿玻璃上拖出一层散射。暴雨最密时，膜内漫反射压低窄小的金属高光。
        float bleed=saturate(.103*red+glass*(.023+.429*flash));
        c=mix(c,.79*a+.21*b,bleed);
        c+=max(.391*b+.609*a-.061,0.)*float3(.046,.017,.011)*glass;
        c*=1.-.178*min(1.,flash);
        c*=1.-.087*gauss((t*24.-357.22)/1.093)-.057*gauss((t*24.-371.04)/.721)
             +.036*gauss((t*24.-379.94)/.59)-.091*gauss((t*24.-381.94)/.749);
    }
    if(g.cue.x==5.){
        // 舱内钨丝厂灯在潮湿镜片上起一层很薄的暖晕，保留小高光周围的暗边。
        float y=dot(c,float3(.231,.691,.078));
        float3 soft=.437*a+.357*b+.206*e;
        c+=max(soft-.29,0.)*float3(.043,.057,.083);
        c+=max(c-.797*a,0.)*.104;
        float spark=.713*gauss((t*24.-400.7)/4.56)+2.481*gauss((t*24.-398.04)/.853)+.236*gauss((t*24.-413.67)/17.113);
        c*=.941+.069*smoothstep(.035,.196,y)+.281*smoothstep(.216,1.11,y);
        c*=float3(1.048,.988,.944)*(.998+.137*spark);
        c+=float3(.0036,.0052,.0077)*(1.-smoothstep(.021,.076,y));
        // 将高光的肩部收回到灯杯内部，保留低色温门缝和湿冷环境之间的色差。
        float bracket=gauss((t*24.-441.157)/8.836);
        float last=smoothstep(446.,468.,t*24.);
        float lower=1.-smoothstep(.056,.396,y);
        c*=1.-.113*lower-.139*last+.116*bracket;
        // 门外第二次反射先经过左肩，余光在门缝停留数帧。
        c*=1.+.081*gauss((t*24.-423.91)/5.67)+.077*gauss((t*24.-410.33)/.63);
        c*=mix(float3(.923,.996,1.014),float3(1.01,1.009,1.017),smoothstep(.017,.277,y));
    }
    c*=g.grade.x*exp(-1.29*dot(d,d));
    float lum=dot(c,float3(.26,.67,.07));
    // 用相同的感光曲线保留反应炉与灯丝，同时给光线到不了的地方一个自然的暗部趾区。
    c=mix(lum,c,g.cue.w==3.?1.166:1.087);
    if(g.cue.w==3.){
        // 飞行甲板的工灯保留金色灯丝。暗钢和检修井的亮度由中间调单独控制。
        c*=mix(.84,1.264,smoothstep(.067,.391,lum));
    }
    c=tone(c*(.879+.117*smoothstep(.037,.614,lum)));
    c=pow(c,float3(.502))*.991+float3(.005,.008,.012);
    if(g.cue.x==10.){
        float iron=smoothstep(.071,.413,c.r-.497*c.b)*(1.-smoothstep(.431,.823,c.r));
        float warm=smoothstep(.43,.81,c.r)*smoothstep(.11,.411,c.g);
        c*=float3(1.-.179*iron,1.-.086*iron+.021*warm,1.+.071*warm);
        // 高亮水滴从橙色炉壁横穿到蓝钢时，限制偏紫的彩边，保留水滴中心的亮度。
        float purple=smoothstep(.016,.149,min(c.r,c.b)-c.g);
        float level=dot(c,float3(.25,.651,.099));
        c=mix(c,level*float3(.986,1.016,1.067),purple*.971);
    }
    // 按暗部、中间调和亮部的相对间距校正乳剂反差。两次强闪保留完整的亮度过渡。
    if(g.cue.x==11.){
        float y=dot(c,float3(.2126,.7152,.0722));
        float phase=smoothstep(728.,743.,24.*t)*(1.-smoothstep(807.,827.,24.*t));
        float hot=gauss((24.*t-769.41)/3.47)+.971*gauss((24.*t-810.37)/3.821);
        float toe=smoothstep(.014,.112,y)*(1.-smoothstep(.141,.241,y));
        float bell=smoothstep(.198,.416,y)*(1.-smoothstep(.516,.917,y));
        float guide=.371+.629*phase;
        c*=1.+guide*(.167*bell-.211*toe)*(1.-saturate(hot));
    }
    if(g.cue.x==4.){
        float y=dot(c,float3(.2126,.7152,.0722));
        float silver=smoothstep(.09,.271,y)*(1.-smoothstep(.346,.773,y));
        c*=1.+.109*silver-.071*(1.-smoothstep(.026,.096,y));
    }
    if(g.cue.x==6.){
        float y=dot(c,float3(.2126,.7152,.0722));
        c+=float3(.011,.019,.036)*smoothstep(.517,.746,y)*(1.-smoothstep(.87,.997,y));
    }
    if(g.cue.x==11.){
        // 厚雾的低反差区域压去一层蓝底，镜面和雨滴随电光保留高亮。
        float f=24.*t;
        float hold=smoothstep(759.,767.,f)*(1.-smoothstep(811.3,818.,f));
        float veil=.33*gauss((f-781.213)/6.41)+.138*gauss((f-766.96)/2.91);
        float density=dot(c,float3(.213,.715,.072));
        float pearl=smoothstep(.303,.63,density)*(1.-smoothstep(.681,.969,density));
        float gray=smoothstep(.081,.183,density)*(1.-smoothstep(.331,.461,density));
        c*=1.+hold*(.164*pearl-.097*gray)*veil;
    }
    c=printBalance(c,src.sample(linearEdge,st).xyz,a,b,g.cue.x,t*24.);
    // 每一帧单独纹理化。相邻颗粒弱相关，降低极细灯丝旁边的数码白噪声。
    uint frame=uint(round(t*24.));
    uint2 key=id+uint2(146171u,812173u)*frame;
    float grain=hash2(key)-.5;
    float fringe=hash2(key+uint2(1,0))+hash2(key-uint2(1,0))+hash2(key+uint2(0,1))+hash2(key-uint2(0,1))-2.;
    float density=dot(c,float3(.2126,.7152,.0722));
    c+=(grain+.191*fringe)*(.013+.005*smoothstep(.019,.321,density))*(1.-.53*smoothstep(.651,.979,density));
    c*=g.grade.y;
    dst.write(float4(c,1),id);
}
