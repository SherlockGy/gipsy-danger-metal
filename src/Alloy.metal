struct Vertex{float4 pos,n;float2 uv;float2 runoff;};
struct Frag{
    float4 p[[position]];float3 world,normal,local,axis;float edge;uint mat[[flat]];uint bone[[flat]];float2 decal;float2 runoff;
};
vertex float4 shadowVertex(uint id[[vertex_id]],constant U& g[[buffer(0)]],device const Vertex *vs[[buffer(1)]],device const float4x4 *bones[[buffer(2)]],constant float4& light[[buffer(3)]]){
    float4 p=vs[id].pos;
    return lightSpace((bones[uint(p.w)>>6]*float4(p.xyz,1.)).xyz,light.xyz,g);
}
vertex Frag modelVertex(uint id[[vertex_id]],constant U& g[[buffer(0)]],device const Vertex *vs[[buffer(1)]],device const float4x4 *bones[[buffer(2)]]){
    Vertex v=vs[id];uint key=uint(v.pos.w),b=key>>6;
    float4x4 m=bones[b];
    float3 p=(m*float4(v.pos.xyz,1)).xyz;
    return {project(p,g),p,(m*float4(v.n.xyz,0)).xyz,v.pos.xyz,v.n.xyz,v.n.w,key&63u,b,v.uv,v.runoff};
}
enum Mat {Blue,Slate,Dark,Black,Rubber,Steel,Silver,Brass,Red,White,Warning,Glass,Hot,Fire,Light,NavR,NavG,Vent,BluePlate,BlackPlate,Backlight,Beacon,Emblem,Mark5,Mark34,Stripe,Letters,Chrome,Jet,Sensor,Code,Hull,Cabin,Orange,Porthole,Signal,Hatch,Tire,Deck,Brine,Oxide,Piston,CastIron,Enamel,Granite,Asphalt,Concrete,ChromeYellow,Tread,Guide,Amber,Bay,Flag,Seal,Squadron,Fluorescent,Flood,Ochre,WarningBand,Chevron,PortalWall,Graphic};
// 直接看到一盏灯和在湿钢上反射看到同一盏灯时，共用局部坐标、闪烁和调光时间。
struct LampPoint{uint bone;float3 local,world;};
bool isLuminaire(uint m){
    return m==Light||m==Backlight||m==Sensor||m==Flood||m==Fluorescent||m==Guide||m==Amber||m==NavG||m==NavR||m==Beacon;
}
float3 radianceAt(LampPoint i,uint m,float gloss,constant U& g){
    float t=g.eye.w;
    float3 em=0.;
    if(m==Amber)em=float3(8.81,2.581,.263);
    if(g.cue.x==14.&&i.bone==12&&m==Amber&&i.local.y< -6.67){
        // 凸玻璃上的短高光由分段压条裁断，剩余琥珀色来自罩内的散射。
        float frost=gauss((i.local.y+7.87)/.557);
        float glow=gauss((i.local.x+.697)/.617);
        em=float3(.937,.263,.031)*(.397+.531*frost+.216*glow)*(.683+.557*g.sun.w);
    }
    // 腕背的琥珀色指示窗随开掌熄灭，槽两侧的压条仍然参与反射和遮挡。
    if(m==Amber&&i.bone==10&&g.cue.x==11.){
        float glow=smoothstep(710.,716.,t*24.)*(1.-smoothstep(729.4,734.27,24.*t));
        em=float3(4.421,2.961,1.487)*(.003+.997*glow);
    }
    if(m==Amber&&g.cue.x==12.&&i.bone==13)em=float3(.397,.171,.063)*(.29+.71*gauss((24.*t-899.471)/8.716)+.961*gauss((24.*t-889.17)/4.11));
    if(m==Fluorescent)em=float3(5.879,7.316,7.911)*(g.cue.x==5.?.00031:g.cue.x==4.?.0291:1.);
    if(m==Guide)em=float3(2.871,31.817,123.61)*(g.cue.x==5.?0.:g.cue.x==4.?.49:1.);
    if(m==Flood)em=float3(18.721,17.711,12.137)*(g.cue.x==6.?.0177:1.);
    if(m==Flood&&i.bone==5&&g.cue.w==3.)em*=g.cue.x==4.?.00167:.0003+(.046+.621*(1.-smoothstep(421.,463.,24.*t)))*smoothstep(395.,402.,24.*t);
    if(m==Guide&&g.cue.w==4.)em=float3(6.113,19.197,79.311);
    if(m==Light||m==Sensor||m==Backlight){
        em=m==Sensor?float3(31,51,74):m==Backlight?float3(2.51,4.94,6.29):float3(9.8,9.42,6.33);
        if(m==Backlight&&i.bone==3&&i.local.z<-7.)em=float3(.057,.681,1.671)*(.393+.747*gloss);
        if(i.bone==4)em=float3(14.,1.631,.038);
        if(i.bone==5&&m==Sensor)em*=.061;
        if(i.bone==0&&i.local.z>6.231&&g.cue.w==3.&&i.local.x>0.)em*=.134;
        if(i.bone==12||i.bone==13)em=g.cue.x==14.?float3(3.241,3.627,2.041)*(i.bone==12?.859:.441):g.cue.x==12.?float3(.057,.079,.074):g.cue.x>9.5?float3(8.61,8.321,4.09):float3(.793,.797,.374);
        if(g.cue.x<9.51&&(i.bone==6||i.bone==7))em*=.198;
        if(g.cue.x==11.&&i.bone==6)em*=.007;
        if(g.cue.x==14.){
            // 山脚检修层离镜位约八百米。迎风的探照灯保留穿雾的灯芯，其余照明由桁架遮住。
            if(i.bone==63)em*=mix(.074,.261,smoothstep(51.,89.,i.local.y))*float3(1.13,1.067,.894);
            // 转身后让肩后上灯承担逆光，检修灯降到值班档，保留圆形玻璃反光。
            if(i.bone==16||i.bone==17)em*=i.local.z< -1.?.004:.179;
            if(i.bone==0&&i.local.z>3.)em*=abs(i.local.x)>6.?.037:.133;
            if(i.bone==0&&i.local.z< -5.&&i.local.x>8.)em*=.071+.667*smoothstep(1201.,1231.,t*24.);
            if(i.bone==0&&m==Backlight)em*=float3(1.031,1.879,2.741);
            if(i.bone==3&&m==Backlight)em*=float3(1.116,.968,1.376);
            if(i.bone==6||i.bone==7)em*=i.bone==6?.819:.103;
            if(i.bone==1)em*=float3(1.231,.921,.494);
        }
        if(g.cue.x==4.){
            if(i.bone==0)em*=i.local.x< -7.?(i.local.y<1.11?.006:.17):.34;
            if(i.bone==6||i.bone==7)em*=.065;
            if(i.bone==0&&i.local.x>0.)em*=i.local.y<0.?.42:.061;
            if(i.bone==2)em*=.214;
        }
        if(g.cue.x==13.){
            if(i.bone==6||i.bone==16||i.bone==72)em*=i.bone==6&&i.local.y< -5.213&&i.local.y> -5.74&&i.local.z>3.29&&abs(i.local.x+.746)<.19?.074:.001;
            if(i.bone==0&&i.local.z>3.41&&i.local.x<0.)em*=i.local.x< -7.?(i.local.y<1.41?.011+1.316*gauss((t*24.-982.11)/17.13):.079):.379;
            if(i.bone==0&&i.local.z>3.41&&i.local.x>0.)em*=i.local.x>9.?.671:.117;
            if(i.bone==1)em*=float3(.197,.117,.036);
        }
    }
    if(g.cue.x==13.&&i.bone==0&&m==Light&&i.local.y>2.461)em*=i.local.x< -11.9?.017:i.local.x< -8.?1.017:i.local.x>8.?1.026:i.local.x>0.?.006:.731;
    if(g.cue.x==13.&&i.bone==0&&m==Light&&i.local.x< -9.417&&i.local.z>4.461&&i.local.y<=2.461){
        float cone=gauss((t*24.-983.917)/19.917);
        float close=smoothstep(1002.,1016.,24.*t);
        float sleeve=smoothstep(972.,978.,24.*t)*(1.-smoothstep(988.,995.,24.*t));
        em*=i.local.y>1.473?.047+.096*cone:.003+.911*cone*(1.-.997*sleeve)+.009*(1.-close);
    }
    if(g.cue.x==13.&&i.bone==0&&m==Light&&i.local.x>=-9.417&&i.local.x<-8.519&&i.local.y<2.617&&i.local.z>5.17){
        float cone=smoothstep(971.,978.,24.*t)*(1.-smoothstep(988.576,996.,24.*t));
        em*=.003+1.713*cone;
    }
    if(i.bone==56&&m==Light)em*=g.cabin.w*.38;
    if(m==NavG)em=float3(.051,3.65,.52)*(i.bone==8||i.bone==9?.011:i.bone==1?.216+.613*g.weather.x:1.);
    if(g.cue.x==11.&&i.bone==72&&m==NavG)em=float3(.163,1.641,.216);
    if(g.cue.x==13.&&i.bone==1&&m==NavG)em*=.193;
    if(g.cue.x==13.&&i.bone==6&&m==Light)em*=.006+1.31*gauss((t*24.-993.137)/5.479);
    if(g.cue.x==13.&&i.bone==17&&m==Light)em*=.061;
    if(g.cue.x==13.&&i.bone==0&&m==Light&&i.local.x>4.78&&i.local.x<6.41&&i.local.y>4.16&&i.local.y<5.31)
        em=float3(5.417,5.067,2.797)*(.486+.236*gauss((t*24.-995.61)/14.17));
    if(g.cue.x==13.&&i.bone==6&&m==NavG){
        float lamp=gauss((24.*t-984.63)/3.49);
        em=float3(1.741,7.636,2.073)*lamp;
    }
    if(g.cue.x==13.&&i.bone==16&&m==Light&&i.local.y< -1.779&&i.local.z>3.939)
        em=float3(3.237,3.337,2.811)*(.0007+1.471*gauss((24.*t-984.316)/7.164));
    if(m==NavR||m==Beacon)em=float3(15.34,.084,.023)*(m==Beacon?.021+g.buoy.w*2.6:.45+.46*sin(6.4*t));
    if(g.cue.x==13.&&i.bone==0&&m==NavR&&i.local.x<0.&&i.local.y>11.1)
        em=float3(.61,.023,.011)*(.817+.167*sin(3.6*t));
    if(g.cue.x==13.&&i.bone==1&&m==Red&&i.local.y>1.37)em+=float3(.619,.057,.013)*smoothstep(1.371,1.739,i.local.y);
    if(i.bone==1&&i.local.z<1.138&&i.local.y<1.43)em*=.211;
    if(g.cue.x==8.){
        if(m==Amber||m==NavR||m==NavG)em*=.003;
        if(m==Flood||m==Fluorescent)em*=.081;
        if(m==Guide)em*=float3(.027,.091,.049)*(1.-.971*smoothstep(579.17,581.617,g.eye.w*24.));
        if(m==Sensor)em*=.117;
        // 两盏埋在围壳里的梯灯。浪口每次闭合后，只透过很小的一段冷白高光。
        if(i.bone==5&&i.local.z< -14.3&&i.local.z> -17.91){
            float bridge=1.-smoothstep(581.313,585.941,24.*t);
            if(m==Amber)em=float3(4.381,1.317,.437)*bridge;
            if(m==Light)em=float3(1.317,1.611,1.417)*bridge;
        }
        if(m==Guide)em*=.191;
    }
    if(g.cue.x==11.){
        if(m==Light&&i.bone==16)em*=.004;
        // 远处的防波堤被举臂时的一股大雨隔开，水平方向的小灯透过雨帘仅余很弱的散射。
        if(i.bone==63)em*=.003+.997*smoothstep(729.,747.,24.*t);
        if(m==Light&&i.bone==72)em*=.043;

        if(m==Light&&i.bone==0&&i.local.x>0.)em*=i.local.y>4.71?.177:.513;
        if(m==Light&&i.bone==17)em*=.136;
        if(i.bone==0&&m==Light){
            em*=i.local.y>4.05?.569:i.local.y<2.311?.016:.517;
            if(abs(i.local.x)<3.41&&i.local.y>4.61&&i.local.y<6.31)em*=float3(1.031,1.046,.831);
            if(i.local.x< -8.06&&i.local.y>3.2&&i.local.y<4.)em*=.606;
            if(i.local.z>6.776&&i.local.x< -3.84&&i.local.y>3.97)em*=.117;
        }
        if(i.bone==63&&(m==Fluorescent||m==Light))em*=.477;
    }
    if(g.cue.x==7.){
        if(m==NavR||m==NavG)em*=i.bone==6||i.bone==8||i.bone==16?.917:.049;
        if(m==Light)em*=i.bone<=17?.041:.319;
        if(m==Fluorescent)em*=i.bone==69?.069:.127;
        if(m==Sensor&&i.bone==5)em*=.003;
        if(m==Guide){
            bool center=i.local.x> -4.1&&i.local.x<1.31;
            // 玻璃下的七片灯各有独立反射杯，最外两片被遮雨檐切去一部分通量。
            float lip=1.-smoothstep(1.019,2.817,abs(abs(i.local.x)-12.214));
            float phase=smoothstep(-8.,-2.,i.local.y);
            float frost=.813+.149*sin(21.44*i.local.x+.373*i.local.y);
            em*=center?float3(.139,.353,.286):float3(.571,.749,.878)*(.661+.409*lip)*frost*(.861+.139*phase);
        }
        if(m==Flood)em*=i.local.y>81.?.321:.91;
        if(i.bone==12||i.bone==13)em*=.47;
    }
    if(g.cue.x==6.){
        if((i.bone==0||i.bone==1||i.bone==6||i.bone==7)&&m==Light)em*=i.bone==0?.019:.061;
        if(m==NavR||m==NavG)em*=.0017;
        if(m==Sensor&&i.bone==20)em*=.137;
        if(m==Sensor&&i.bone==21)em*=.94;
        if(i.bone==12||i.bone==13)em*=.031;
    }
    if(g.cue.x==5.){
        if(i.bone==63&&m==Light)em*=.00033;
        if(i.bone==63&&i.local.y>94.&&i.local.z>9.63&&m==Amber)em*=.27;
        if(i.bone==71&&i.local.y>71.271){
            if(m==Amber)em*=.031;
            if(m==Fluorescent)em=float3(.386,.421,.394);
        }
        if(i.bone==0&&m==Light&&i.local.x< -3.87&&i.local.x> -4.87)em*=.667+20.*(1.-smoothstep(.035,.316,g.cue.y));
        if(i.bone==5&&m==Flood)em*=.047;
        if(i.bone==0&&i.local.x< -1.1&&i.local.y>8.03&&(m==Amber||m==Light))em*=.043;
        if(i.bone==63&&m==Amber)em*=i.local.y>95.2&&i.local.x>32.651?.131:.0041;
        if(i.bone==0&&m==Light&&i.local.x>1.2&&i.local.x<3.7&&i.local.y>4.691)em*=1.67;
        if(m==NavR||m==NavG)em*=.00016;
        if(i.bone==1&&m==Light&&i.local.x<-.23)em*=.001;
        if(i.bone==0&&m==Light)em*=i.local.x>1.?(.044+.089*smoothstep(.09,.67,g.cue.y)):.031+.287*smoothstep(.12,.81,g.cue.y);
    }
    if(g.cue.x==4.){
        if(m==Guide)em=i.bone==55?float3(.619,7.841,44.631)*exposedGuide(t*24.):float3(3.109,27.617,57.137);
        if(m==Light&&i.bone==0&&i.local.y>4.37)em*=.249;
        if(m==Light&&i.bone==0&&i.local.y<0.)em*=.474;
        if(i.bone==0&&m==NavG)em*=.031;
        if(i.bone==63&&m==Light)em*=i.world.y>93.?.091:.021;
        if(i.bone==63&&m==Amber)em*=.0032;
        if((i.bone==39||i.bone==55)&&m==NavR)em=float3(6.177,.031,.033);
        if((i.bone==63||i.bone==55||i.bone==39)&&m==Fluorescent)em*=.013;
        if(i.bone==1&&m==NavG)em*=.033;
        if(i.bone==0&&m==Light&&i.local.x>0.&&i.local.y<0.)em*=3.61;
    }
    // 机库里检修灯藏在格栅后面，远处小灯透过油污玻璃，保留不同的透光率。
    if(g.cue.x==3.&&i.bone==63){
        if(m==Light||m==Amber)em*=i.world.y>51.?.137:.131;
        if(m==Guide)em*=float3(.714,.439,.481);
        if(m==Fluorescent&&i.world.y<57.)em*=.123;
        if(m==Flood&&i.world.y<56.)em*=.207;
        if(m==NavG)em*=2.87;
    }
    return max(em,0.);
}
float3 pal(uint id){
    switch(id){
        case Blue:case BluePlate:return float3(.024,.047,.065);
        case Slate:return float3(.047,.066,.079);
        case Dark:return float3(.021,.029,.036);
        case Black:case BlackPlate:return float3(.012,.016,.019);
        case Rubber:return float3(.007,.008,.009);
        case CastIron:return float3(.021,.021,.018);
        case Enamel:return float3(.078,.064,.049);
        case Granite:return float3(.029,.037,.039);
        case Asphalt:return float3(.057,.06,.067);
        case Concrete:return float3(.253,.246,.227);
        case PortalWall:return float3(.031,.042,.047);
        case Tread:return float3(.013,.013,.014);
        case Chevron:case WarningBand:case ChromeYellow:return float3(.741,.354,.038);
        case Ochre:return float3(.382,.152,.021);
        case Steel:return float3(.184,.207,.215);
        case Oxide:return float3(.137,.131,.109);
        case Piston:return float3(.432,.453,.427);
        case Chrome:case Silver:return float3(.502,.516,.498);
        case Brass:return float3(.318,.203,.078);
        case Red:return float3(.228,.021,.008);
        case White:return float3(.649,.672,.637);
        case Warning:return float3(.728,.385,.038);
        case Emblem:return float3(.156,.032,.019);
        case Jet:return float3(.013,.041,.048);
        case Hull:return float3(.171,.033,.017);
        case Cabin:return float3(.536,.518,.431);
        case Orange:return float3(.751,.124,.017);
        case Porthole:return float3(.046,.057,.061);
        case Signal:return float3(.413,.013,.001);
        case Hatch:return float3(.117,.179,.189);
        case Tire:return float3(.006,.007,.009);
        case Deck:return float3(.103,.087,.057);
        case Brine:return float3(.31,.343,.298);
        default:return float3(.047,.092,.15);
    }
}
float sdBox(float2 p,float2 s){float2 d=abs(p)-s;return length(max(d,0.))+min(max(d.x,d.y),0.);}
// 斜切钢模的断笔与铆接表面共同磨损。坐标系固定在左右浮动肩甲上。
float cornerBox(float2 p,float2 size,float cut){
    float2 d=abs(p)-size;
    return max(max(d.x,d.y),d.x+d.y+cut);
}
float number(float2 v,int digit){
    float w=.157;
    float outline=cornerBox(v,float2(.646,.987),.186);
    float2 p=abs(v);
    float lower=cornerBox(v+float2(0,.461),float2(.644,.535),.153);
    float inside=cornerBox(v+float2(0,.472),float2(.318,.201),.047);
    float upper=sdBox(v-float2(-.483,.496),float2(.161,.489));
    float bar=sdBox(v-float2(0,.83),float2(.646,w));
    float f=max(lower,-inside);
    f=max(f,-sdBox(v+float2(.575,.408),float2(.393,.137)));
    if(digit==5)f=max(outline,min(f,min(upper,bar)));
    if(digit==3){
        float halfGlyph=cornerBox(float2(v.x,p.y-.513),float2(.646,.475),.218);
        f=max(halfGlyph,-sdBox(float2(v.x+.176,p.y-.508),float2(.461,.191)));
        f=max(min(f,sdBox(v-float2(.077,0),float2(.376,.151))),-sdBox(float2(v.x+.55,p.y-.47),float2(.276,.136)));
    }
    if(digit==4){
        f=sdBox(v-float2(.259,0),float2(.162,.985));
        f=min(f,sdBox(v+float2(0,.217),float2(.657,.164)));
        f=min(f,sdBox(float2(v.x-.427*v.y+.504,v.y-.424),float2(.171,.552)));
    }
    f=max(f,.024-abs(v.x+.079));
    return 1.-smoothstep(-.014,.014,f);
}
float insignia(float2 p){
    float a=abs(fract(atan2(p.x,p.y)*5./tau+.5)-.5)*tau/5.;
    float r=length(p);
    return 1.-smoothstep(.276,.348,dot(float2(.31,.951),r*float2(cos(a),sin(a))));
}
float2 flatUV(float3 p,float3 a){
    float3 n=abs(a);
    return n.z>=max(n.x,n.y)?p.xy:(n.x>n.y?p.zy:p.xz);
}
float hive(float2 p){
    float2 step=float2(1.,1.732);
    float2 a=fract(p/step)*step-step*.5;
    float2 b=fract(p/step+.5)*step-step*.5;
    float2 h=abs(dot(a,a)<dot(b,b)?a:b);
    return max(h.x,dot(h,float2(.5,.866)));
}
// 复用装甲局部空间的纹理，防止运动中表面划痕和检修标记随世界坐标滑动。
// 将表面雨水拆成流动水线和残留珠滴。水线前端较厚，细尾在重力方向的反向逐渐衰减。
float4 runnels(float2 pos,float2 slope,float t,float spacing,float footprint){
    float2 uv=pos/spacing;
    float drift=clamp(slope.x/(.27+abs(slope.y)),-.785,.785);
    float bank=noise(pos*float2(1.9,2.4));
    float rib=noise(pos*float2(8.9,11.44)+bank*.618);
    float a=uv.x+.36*bank+.087*rib+.298*drift*sin(6.77*pos.y+bank);
    float lane=floor(a);
    uint k=uint(int(lane))*37201u;
    float flux=hash(k);
    float y=pos.y*(.54+flux*.661)+(1.127-.731*hash(k+17u))*t+5.17*hash(k+1u);
    float shift=hash(uint(int(floor(y)))*3123u+k);
    float width=mix(.018,.078,shift*shift);
    float f=fract(y);
    float x=fract(a)-.21-.579*hash(k+7u);
    float leading=.181+.123*shift;
    float tail=1.-smoothstep(leading+.067,.992,f);
    float radius=width*(.381+.464*rib+.143*bank)*(.364+.636*tail);
    float z=max(footprint/spacing,.002);
    float attenuation=radius/max(radius,z*.417);
    float band=gauss(x/(radius+.206*z));
    float wake=band*tail*smoothstep(leading-.022,leading+.012,f);
    float cap=1.-smoothstep(.171,1.29,length(float2(x/(radius*1.547+.261*z),(f-leading)/(.014+.034*shift))));
    float fluxMask=smoothstep(.261,.611,flux)*smoothstep(.0,.236,shift);
    float wet=fluxMask*attenuation*(wake*.76+cap);
    // 固定水珠在继续聚集时增大。小于像素的圆帽以覆盖率参与反射。
    float2 tile=pos*float2(23.9,18.27);
    uint2 cell=uint2(int2(floor(tile)));
    float speed=.31+.81*hash2(cell+121u);
    float age=fract(t*speed+hash2(cell+11u));
    float2 center=.243+.518*float2(hash2(cell+312u),hash2(cell+677u));
    float2 q=fract(tile)-center;
    q.y*=.756;
    float r=.043+.197*pow(hash2(cell+3u),2.37);
    float rad=r*(.639+.361*age);
    float aa=min(.381,footprint*8.61);
    float bead=(1.-smoothstep(rad*.32,rad+.584*aa,length(q)))*saturate(rad/(.001+aa));
    bead*=smoothstep(.019,.139,age)*(1.-smoothstep(.76,.937,age))*smoothstep(.09,.62,hash2(cell));
    return float4(wet,bead,wake*fluxMask*attenuation,cap*fluxMask*attenuation);
}
// 从面镜曲面的弧长求水线横截面。前端积成弯月形，拉长的细尾在流动过程中逐渐断开。
// 返回弧向和垂向的液面法线分量，以及逆光下能看见的覆盖率。
float3 meniscus(float2 p,float t,float pitch,float footprint,float roll){
    float2 c=p/float2(pitch,1.);
    float groove=noise(p*float2(6.07,4.41)+3.91);
    float wander=noise(p*float2(14.87,15.71)+groove*1.34);
    c.x+=.297*groove+.069*wander-.134*roll*sin(5.71*p.y+.39*groove);
    uint lane=uint(int(floor(c.x)))*2971u;
    float speed=.478+1.181*hash(lane+37u);
    float fall=t*speed+hash(lane+732u)*8.7;
    float age=floor(fall);
    uint key=lane+uint(int(age))*10513u;
    float tilt=hash(key+42u);
    float head=.735-2.63*pow(fract(fall),1.25);
    float y=c.y-head;
    float x=(fract(c.x)-.223-.554*hash(key+152u))*pitch;
    float radius=(.0038+.0097*tilt*tilt)*(.71+.61*wander);
    float width=radius*(.31+.809*gauss(y*23.1)+.161*groove);
    float2 side=float2(x,min(0.,y+.008)*.49)/(width+.24*footprint);
    float r=length(side);
    float alpha=(1.-smoothstep(.751,1.187,r))*saturate(width/(footprint*.57+.0001));
    float depth=smoothstep(.21,.613,hash(key+1u))*(1.-smoothstep(.127,.746,y));
    depth*=smoothstep(.122,.339,fract(fall))*(1.-smoothstep(.854,1.,fract(fall)));
    float k=alpha*depth;
    return float3(side*k*float2(.931,.792),k);
}
fragment Surface metalFragment(Frag i[[stage_in]],constant U& g[[buffer(0)]],depth2d<float> sha[[texture(0)]],depth2d<float> shb[[texture(1)]],texture3d<float> tex[[texture(2)]],texture2d<float> atlas[[texture(3)]],texture2d<float> aFilm[[texture(4)]],texture2d<float> bFilm[[texture(5)]],constant float4x4 *bones[[buffer(1)]]){
    float3 p=i.world,v=normalize(g.eye.xyz-p),n=normalize(i.normal);
    float t=g.eye.w;
    if(dot(v,n)<0.)n=-n;
    float3 fixed=normalize(i.axis);
    float2 uv=flatUV(i.local,i.axis);
    if(i.bone==1 && abs(i.axis.y)<.81)uv=float2(atan2(i.local.x,i.local.z)*3.15,i.local.y);
    float2 p2=uv+float(i.bone)*.773;
    float d=length(g.eye.xyz-p);
    float worn=fb(p2*1.53);
    float dust=noise(p2*23.7),dirt=fb(p2*8.7);
    float rng=hash2(uint2(int2(floor(p2*float2(.361,.437)))));
    float2 scale=i.bone==1?float2(2.23,1.433):float2(2.77,2.29);
    float2 cell=p2/scale;
    cell.x+=.13*floor(cell.y)+.021;
    float2 panel=(.5-abs(fract(cell)-.5))*scale;
    float seam=min(panel.x,panel.y);
    float width=max(.006,min(.083,max(length(dfdx(uv)),length(dfdy(uv)))));
    float f=saturate(.042/width);
    float score=.53*(1.-smoothstep(.004,.006+width,seam))*f;
    float2 rivet=abs(fract((p2+.021)*8.3)-.5)/6.3;
    float l=length(float2(seam-.045,seam==panel.x?rivet.y:rivet.x));
    float pit=(1.-smoothstep(.008,.01+width,l))*f;
    float ridge=(1.-smoothstep(.003,.009+width,abs(l-.02)))*f;
    float streak=fb(p2*float2(24.,1.11)+worn*.56);
    float tint=tex.sample(wrap,i.local*.019).x;
    float gloss=noise(p2*5.6);
    int m=i.mat;
    bool badge=m==Graphic&&i.bone==0;
    if(badge)m=BluePlate;
    bool plate=m==Blue||m==BluePlate||m==Slate||m==Mark34||m==Mark5||m==Letters||m==Red;
    float3 paint=pal(m),em=0.;
    if(isLuminaire(m))em=radianceAt({i.bone,i.local,i.world},m,gloss,g);
    // 码头工装上的涂装由装置的局部坐标给出。旗面按十三行和错列星点磨蚀。
    float chip=0.,patina=0.;
    bool dressed=m>=CastIron;
    if(dressed){
        float2 st=i.decal;
        float3 cream=float3(.743,.702,.555),scarlet=float3(.551,.023,.012);
        float3 ink=float3(.016,.018,.019),brass=float3(.873,.451,.117);
        float3 blue=float3(.021,.041,.088);
        float2 p=2.*st-1.;
        if(m==Flag){
            paint=mix(scarlet,cream,step(.5,fract(st.y*6.5)));
            float2 uv=st*float2(2.5,13./7.);
            if(uv.x<=1.&&uv.y<=1.){
                float yy=uv.y*10.-.5;
                float odd=step(1.,fmod(floor(yy),2.));
                float xx=uv.x*6.+.5*odd;
                float mask=insignia((fract(float2(xx,yy))-.5)*1.587)*step(1.,xx+.5)*step(xx,6.)*step(.01,yy)*step(yy,8.99);
                paint=mix(blue,cream,mask);
            }
        }
        if(m==Bay){
            float shell=cornerBox(p-float2(0,.354),float2(.655,.631),.196);
            float hole=cornerBox(p-float2(.012,.369),float2(.269,.298),.115);
            float head=cornerBox(p-float2(0,-.401),float2(.655,.59),.218);
            head=max(head,-sdBox(p+float2(-.225,.249),float2(.518,.391)));
            float a=min(max(shell,-hole),head);
            float glyph=(1.-smoothstep(-.003,.004,a))*step(.019,abs(p.x-.092));
            paint=mix(pal(i.bone==5?Enamel:CastIron),i.bone==5?ink:cream,glyph);
        }
        if(m==Squadron){
            int id=int(floor(st.x));
            p.x=fract(st.x)*2.-1.;
            paint=pal(Enamel);
            float x=abs(p.x),y=p.y;
            if(id<2){
                float r=max(x+.31*max(0.,y)+.45*max(0.,y-.369),abs(y-.009)-.049);
                if(r<.792)paint=ink;
                if(r<.693){
                    if(id==0){
                        float arc=abs(x-.23+abs(y)*.49);
                        if(abs(p.x+y*.569+.146*sign(-y))<.191&&y>-.411&&y<.57)paint=scarlet;
                    }else{
                        paint=y<-.133?scarlet:brass;
                        if(abs(y+.151)<.081||x<.052||abs(x-.66*abs(y+.117))<.096)paint=ink;
                    }
                }
            }else if(id==2){
                // 肩章上叠印的交叉扳手与骷髅按旧漆磨蚀，阴刻处仍保留暗底。
                paint=ink;
                bool spanner=abs(x-.871*abs(y+.07))<.096;
                float rivet=length(float2(x-.616,abs(y+.021)-.701));
                if(spanner||rivet<.149)paint=cream*.71;
                if(rivet<.064)paint=ink;
                float r=length(float2(p.x,(y+.063)*1.286));
                if(r<.653||x<.437&&y<.581&&y>.041)paint=ink;
                if(r<.573||(x<.326&&y<.521&&y>.011))paint=cream;
                if(length(float2((x-.249)*.761,y+.07-x*.37))<.156||x<.044+.43*(y-.153)&&y>.151&&y<.267)paint=ink;
                if(y>.334&&y<.647&&fract(x*7.1)<.311)paint=ink;
                if(y>.21&&x>.356&&abs(y-.79*x)<.112)paint=ink;
            }else if(x+abs(y)*1.38<.952){
                paint=ink;
                if(abs(length(float2(x,y))-.31)<.057||abs(p.x+y*.976)<.173)paint=brass;
            }
        }
        if(m==Graphic&&i.bone!=0){
            float r=length(p);
            paint=mix(ink,scarlet,1.-smoothstep(.83,.902,r));
            if(abs(p.y-p.x*.342)<.146||abs(p.x+.414*p.y)<.164)paint=ink;
            if(abs(p.y+p.x*.421)<.133&&r<.736)paint=brass;
            if(r>.966)discard_fragment();
        }
        if(m==Seal){
            float x=abs(p.x),h=-p.y;
            float wings=.611*h+.538-.416*x;
            float stroke=min(abs(x-.292),abs(h+.779)+x*.09);
            float stripe=step(.303,fract(10.7*atan2(x,h+.79)));
            float eagle=step(0.,wings)*step(h,.541+.287*x)*step(x,.903)*stripe;
            float border=step(abs(cornerBox(p,float2(.912,.939),.492)),.046);
            float chest=step(x,.161+.077*h)*step(-.71,h)*step(h,.669);
            float plume=step(abs(x-.172+h*.24),.062)*step(.31,h)*step(h,.718);
            chest*=1.-plume;
            eagle*=1.-smoothstep(.29,.48,-h);
            if(g.cue.x==3.&&i.local.z>20.){
                // 巨型门徽在凹槽里，翼尖和鸟身先受斜照，外圈只见较窄的一条漆边。
                float arc=length(p*float2(.913,.844));
                float fan=step(.337,fract(7.39*atan2(x,h+.814)));
                float rays=step(0.,wings+.097)*step(h,.417+.39*x)*step(x,.917);
                eagle=mix(.073,.943,fan)*rays*(1.-smoothstep(.789,.896,arc));
                eagle=max(eagle,chest*smoothstep(-.736,-.211,h));
                border*=.614;
            }
            paint=mix(ink,cream,max(eagle,max(border,chest)));
        }
        if(m==WarningBand||m==Chevron){
            float x=m==Chevron?uv.x*1.71:uv.x*.47;
            paint=mix(ink,brass,step(.5,fract(x+uv.y*(m==Chevron?1.34:.379))));
        }
        // 海边厂房的混凝土吸湿度和积盐较高。先定底材，再按粗糙度和流水痕叠加损伤。
        float lime=fb(p2*float2(.881,.131)+3.13);
        float wash=fb(p2*float2(2.511,.163)+lime*.331);
        float abrasion=fb(p2*24.67+worn*.93);
        float grit=.41*dirt+.197*streak+.243*abrasion+.148*worn;
        patina=smoothstep(.532,.723,grit+.137*i.edge);
        chip=smoothstep(.588,.732,.371*grit+.327*abrasion+.303*dirt+.117*i.edge);
        if(m==Concrete||m==PortalWall){
            float joint=min(1.-abs(fract(uv.x/5.+.367*floor(uv.y/2.4))-.5)*2.,1.-abs(fract(uv.y/2.4)-.5)*2.);
            paint*=(.49+.903*lime)*(.17+1.26*wash)*(.61+.69*dirt)*(.27+.732*smoothstep(.001,.023,joint));
            paint=mix(paint,pal(Oxide)*.42,patina*.36);
        }else{
            paint*=.19+.451*wash+.331*streak+.391*abrasion+.354*lime;
            float3 rust=float3(.106,.031,.006)*(.3+.941*dirt);
            paint=mix(paint,rust,patina*.614);
            paint=mix(paint,pal(Black)*.71,chip*.901);
        }
        if(m==Granite){
            float3 p=i.local*float3(.23,.17,.28);
            float gash=skyNoise(p+grit*.139,tex);
            float runoff=skyNoise(p*float3(1.338,.063,1.519),tex);
            float deposit=smoothstep(.617,.79,runoff*.31+.318*gash+.411*lime+.171*i.edge);
            paint=mix(float3(.024,.027,.028),float3(.319,.334,.317),deposit);
            paint*=.416+1.147*streak;
        }
        if(m==ChromeYellow){
            float peel=smoothstep(.582,.637,.384*streak+.211*dirt+.29*abrasion+.179*worn);
            paint*=.063+(.87-.83*peel)*smoothstep(.193,.51,worn);
        }
        if(m==Tread)paint*=.227+.61*worn+.317*dirt;
        if(m==Seal&&i.bone==63)em=paint*(i.world.z>20.?.537:.142);
        if(m==Flag)em=paint*(.074+.301*smoothstep(.071,.968,st.y));
        if(m==Squadron||m==Graphic&&i.bone!=0)em=paint*.044;
        if(g.cue.w==2.){
            if(m==Flag||m==Graphic||m==Squadron||m==Bay||m==Seal){
                float salt=fb(p2*13.781+worn*.379);
                float rub=smoothstep(.566,.659,.664*salt+.316*abrasion+.111*dirt);
                if(m==Seal)rub*=.46;
                if(m==Flag)rub*=.347;
                if(m==Squadron)rub*=.641;
                float intact=(1.-.949*rub)*(.74+.543*streak);
                paint*=intact;em*=intact;
                if(m==Flag)em*=float3(1.127,.767,.57);
                if(m==Squadron&&st.y>.19)paint*=.611;
            }
            if(m==Seal&&i.world.x<8.)em*=float3(5.64,6.19,4.74);
            if(m==Seal&&i.world.z>20.)em+=paint*float3(.137,.154,.079);
            if(m==Enamel&&i.bone==5){
                float oxide=smoothstep(.293,.741,.423*dirt+.329*wash+.251*grit+.13*chip);
                paint=mix(paint*.41,float3(.157,.108,.064)*(.453+.647*abrasion),oxide);
                paint+=float3(.19,.139,.093)*pow(saturate(.613*abrasion+.516*worn+.233*streak),7.);
            }
        }
    }
    if(m==Mark34||m==Mark5){
        float2 pos=float2(i.local.x-(i.bone==16?-1.573:1.622),i.local.y-1.17);
        pos.y+=pos.x*(i.bone==16?-.133:.147);
        if(m==Mark34&&i.bone==16){
            pos.x=(i.local.x+(g.cue.x==11.?1.444:2.386))*(g.cue.x==11.?.914:1.163);
            pos.y=(i.local.y-(g.cue.x==11.?1.041:.794))*.936-(g.cue.x==11.?-.181:.23)*pos.x;
            if(g.cue.x==13.){
                pos.x=(i.local.x+2.003)*1.192;
                pos.y=(i.local.y-1.611)*1.064-.281*pos.x;
            }
        }
        if(m==Mark34&&i.bone==17){
            pos.x=(i.local.x-4.386)*1.161;
            pos.y=(i.local.y+.791)*.804+.229*pos.x;
        }
        float num=m==Mark5?number(pos/float2(1.341,1.006),5):
                max(number((pos+float2(.894,.16))/float2(1.163,1.016),3),number((pos-float2(.891,-.16))/float2(1.163,1.016),4));
        float2 row=float2(fract(pos.x/.551+.5)-.5,0.);
        row.x*=.551;
        row.y=abs(pos.y)-1.289;
        float stars=insignia(row/.231)*(1.-smoothstep(1.29,1.421,abs(pos.x)));
        float2 scriptUV=float2(.5+pos.x*.28,.75-(pos.y-1.067)*.61);
        float title=atlas.sample(linearEdge,clamp(scriptUV,float2(0,.511),float2(1.,.998))*float2(1.,.5)).r;
        if(m==Mark34)stars=title*step(0.,scriptUV.x)*step(scriptUV.x,1.);
        float faded=smoothstep(.169,.562,.7*dirt+.3*noise(p2*92.));
        float broken=smoothstep(.213,.611,.611*streak+.389*worn);
        if(i.bone==16){
            faded=.512+.488*faded;
            broken=.721+.279*broken;
        }
        paint=mix(pal(Blue),float3(.686,.641,.513),max(num,stars)*(i.bone==17?.774+.226*faded*broken:faded*broken)*(g.cue.x==13.?.337:g.cue.x==11.?.411:g.cue.x==7.?.867:g.cue.x==4.?1.:.638));
        if(g.cue.x==13.&&i.bone==16&&m==Mark34){
            float ink=max(num,.157*stars)*(.542+.431*dirt)*(.461+.513*broken);
            em+=float3(.047,.083,.109)*ink;
        }
        if(g.cue.x==11.&&i.bone==16&&m==Mark34){
            float letters=pow(max(num,stars*.387),.813)*(.327+.391*broken)*(.614+.416*worn);
            float crown=smoothstep(.061,1.049,1.-abs(.913-i.local.y)/2.416);
            paint=mix(paint,float3(.151,.192,.249)*(.422+.561*dirt),letters);
            em+=float3(.116,.179,.231)*letters*(.433+.791*crown)*(1.-.276*step(pos.x,-.316));
        }
    }
    if(i.bone==8&&i.local.x<-2.181&&abs(i.local.y+6.947)<.39&&abs(i.local.z-.536)<.317){
        float2 badge=float2(-(i.local.y+6.947)*5.14,(i.local.z-.536)*5.71);
        float stencil=number(badge,3)*smoothstep(.214,.596,.441*streak+.341*worn+.268*dirt);
        paint=mix(paint,float3(.754,.449,.067),.861*stencil);
    }
    if(m==Code||m==Letters){
        float2 u=i.decal;
        if(m==Code)u.y=.267+.733*u.y;
        if(m==Code&&(i.bone==1||i.bone==8))u.x=1.-u.x;
        u.y=u.y*.5+(m==Letters?.5:0.);
        float mask=atlas.sample(linearEdge,u*float2(1.,.5)).x*smoothstep(.244,.51,dirt);
        paint=mix(pal(m==Code?Dark:Blue),float3(.621,.541,.38),mask);
    }
    if(m==Warning){
        if(i.bone==17)paint=float3(.911,.666,.093)*(.551+.449*streak);
        else paint*=.048+.95*step(.52,fract((uv.x+uv.y)*1.711));
    }
    if(m==Emblem)paint=mix(pal(Blue),paint,smoothstep(.33,.58,dirt));
    // 叶片挡住发光的内壁。高温分布受轴向涡流和进气扰动控制，中心腔有独立深度。
    if(m==Hot||m==Fire){
        float2 plane=i.local.xy+(i.bone==0?float2(0.,.614):float2(0.));
        float k=length(plane);
        float heat=.113+.81*smoothstep(8.876,12.326,t)+.062*sin(3.542*t)+.538*gauss((t-g.weather.z-.143)*2.158);
        float angle=atan2(plane.y,plane.x);
        float2 w=plane*float2(1.06,1.1);
        float swirl=.827*t-.61*k;
        w=float2(cos(swirl)*w.x-sin(swirl)*w.y,sin(swirl)*w.x+cos(swirl)*w.y);
        float eddy=fb(w*1.917+float2(t*.261,.37*t));
        float cell=fb(plane*5.36+eddy*1.67-float2(t*.51,-.94*t));
        float centerGlow=gauss((k-.241)/.232);
        float bias=.117+.731*sin(angle+.14+.086*sin(.71*t))+.095*cos(angle*3.-.621*t);
        float active=(g.cue.x==10.?1.:0.);
        if(g.cue.x==4.)bias=-.184+.833*sin(angle+.134+.071*sin(.896*t))+.048*cos(angle*3.-.493*t);
        if(g.cue.x==11.)bias=.117+.711*sin(angle+.517+.073*sin(.821*t)-.319*smoothstep(817.,841.,t*24.))+.081*cos(angle*3.-.491*t);
        float fireBed=gauss((k-2.067)*(g.cue.x==11.?.767:1.117))*(.00028+1.16*smoothstep(.161,.573,bias));
        fireBed+=gauss((k-1.97)*1.21)*.216*active;
        float thermal=smoothstep(.146,.814,eddy*.516+cell*.31+.247*noise(plane*9.16+float2(.16,1.717*t)));
        float3 glow=mix(float3(3.912,.021,.0001),float3(7.241,.584,.002),thermal*thermal);
        em=glow*(.0011+fireBed)*(m==Fire?.156:1.)*(.331+1.683*heat)*(.446+.709*thermal);
        if(i.bone==4){
            if(k>.91){
                em*=.061;
            }else{
            float fire=.87+.93*heat;
            float hot=gauss((k-.31)*4.41)*.341+.681*(1.-smoothstep(.129,.719,k));
            float ring=gauss((k-.664)*12.1)*.429;
            float cap=gauss(k*4.878);
            float3 ceramic=mix(float3(2.093,.039,.001),float3(7.31,1.11,.059),thermal*thermal);
            em=ceramic*(hot+ring)*(.231+.911*cell)*fire;
            em+=float3(9.94,1.997,.326)*cap*fire*(.21+1.46*thermal);
            if(m==Fire)em*=.63;
            }
        }
    }
    if(g.cue.x==10.){
        // 前炉门和转子的局部坐标不同。先换算回同一个轴向截面，再计算上半圈的受热和下半圈的遮挡。
        float frame=t*24.;
        float rising=smoothstep(657.,676.,frame);
        float response=gauss((frame-680.41)/7.617);
        float depart=smoothstep(686.,706.,frame);
        float power=.391+.437*rising+.317*response-.076*depart;
        float3 q=(i.local-float3(0.,-.614,7.071))/float3(.833,.833,.919);
        float2 rz=float2(q.x,.99480*q.y+.10182*q.z);
        float depth=.9948*q.z-.10182*q.y;
        float2 disc=i.bone==4?i.local.xy/.833:rz;
        float r=length(disc);
        float a=atan2(disc.y,disc.x);
        float phase=13.*(a+.632*t+1.373+1.982*smoothstep(24.76,29.,t));
        float channel=smoothstep(-.971,.277,cos(phase-1.414+.11*r));
        float band=smoothstep(-.841,1.277,rz.y+.127*rz.x);
        float eddies=fb(disc*float2(2.917,3.4)+float2(1.43,-1.471)*t);
        float oxide=fb(5.763*disc+.741*eddies+float2(.719,t*.343));
        float soot=.417+.69*smoothstep(.113,.831,.561*oxide+.414*eddies+.096*streak);
        if(i.bone==0&&(m==Hot||m==Fire)){
            // 炉底不做均匀黄盘。上半圈的余热先从狭窄缝隙透出来，沿着内壁和叶根扩散。
            float body=gauss((r-2.387)/1.116);
            float feed=gauss((r-2.491-.086*oxide)/.761);
            float mask=smoothstep(-.84,1.347,rz.y+.16*rz.x+.431*eddies-.271);
            float gate=.074+.923*mask;
            float heat=power*body*gate*(.417+.71*soot);
            float3 fire=mix(float3(.171,.0017,.00031),float3(6.193,.223,.001),saturate(heat*1.117));
            fire+=float3(3.611,.391,.003)*feed*heat*heat*(.417+.871*oxide)*(.617+.491*channel);
            fire*=.141+.737*gate+.167*soot;
            // 热斑在上半圈里向右偏移，内层折边正后方保留较暗的冷却区。
            float tinder=gauss((r-2.193-.17*eddies)/.496)*smoothstep(-.113,.741,rz.y);
            float swirl=fb(disc*float2(1.973,4.316)+t*float2(-.687,-1.316)+oxide*2.461);
            float flash=.216*gauss((frame-659.416)/4.117)+.737*response;
            float spot=gauss((a-1.17-.237*tinder)/.741);
            fire+=float3(4.711,.491,.0011)*tinder*(.061+.746*swirl)*(.291+1.27*flash)*(.173+.876*spot);
            fire+=float3(1.316,.017,.001)*mask*(.116+.937*swirl)*gauss((r-1.71)/.671);
            float surge=gauss((frame-659.71)/4.381)*gauss((a-1.217)/1.377);
            fire+=float3(1.116,.093,.001)*surge*gate;
            em=fire*(m==Fire?.273:1.);
            em+=float3(.139,.009,.0001)*saturate(heat*soot);
        }
        if(i.bone==4){
            float angle=a*22.;
            float cell=.151+.786*smoothstep(-.317,.637,cos(angle-.091));
            if(m==Hot||m==Fire){
                float pinpoint=gauss(r/.121);
                float corona=gauss((r-.241)/.096);
                float lens=1.-smoothstep(.313,.467,r);
                float aperture=gauss((r-.514)/.123);
                float tooth=gauss((r-.817)/.061);
                float3 sun=float3(17.367,5.761,1.277)*pinpoint+float3(4.451,.131,.0007)*corona;
                sun+=float3(.611,.007,.001)*lens;
                sun*=.613+.714*oxide;
                sun+=float3(3.11,.21,.002)*(.511+.891*cell)*(tooth+.371*aperture);
                em=sun*(.439+.816*power)*(m==Fire?.361:1.);
                if(r>1.07)em=float3(.247,.011,.001)*(.211+soot)*(.233+.717*rising);
            }else{
                // 在耐热片的内侧留下暗红余温，金属外倒角接冷光，轴芯正中才保留明亮高温点。
                float angular=gauss((r-.637)/.171)*(.097+.73*cell);
                float ring=gauss((r-.937)/.431)*(.046+.163*oxide);
                float blade=smoothstep(1.07,1.531,r)*(.106+.473*soot);
                float glint=(m==Steel||m==Oxide)?.871:m==Black?.073:.391;
                em+=float3(.76,.031,.001)*glint*power*(angular+ring+.221*blade);
                // 转轴和隔热片之间的暗缝接到橘红色回光，只有切向掠角的倒棱亮起来。
                float lip=gauss((r-.651)/.297);
                float reflection=.147+.814*pow(saturate(1.-abs(dot(normalize(i.axis),float3(0.,0.,1.)))),1.46);
                float flash=.61+.377*response+.236*gauss((frame-661.)/4.41);
                em+=float3(1.913,.096,.002)*lip*reflection*flash*(.386+.614*soot);
                em+=float3(.344,.016,.001)*gauss((r-.637)/.49)*soot*power;
                paint*=.343+.711*oxide;
            }
        }
        if((i.bone==0||i.bone==73)&&depth>-.167&&r>2.71&&r<4.74&&m!=Fire&&m!=Hot){
            float side=gauss((r-3.146)/.284);
            float slot=(m==Oxide||m==Steel)?.811:m==Black?.031:.219;
            float window=(.317+.731*band)*(.177+.716*channel);
            float amount=slot*power*soot*side*window;
            em+=float3(1.376,.064,.0017)*amount;
            paint*=.461+.547*soot;
        }
    }
    if(g.cue.x==4.&&i.bone==0&&(m==Hot||m==Fire)){
        float2 fan=i.local.xy+float2(0,.614);
        float ridge=gauss((length(fan)-1.714)/.719)*smoothstep(.031,1.631,fan.y);
        em=mix(em,float3(3.621,.296,.003),.621*ridge);
    }
    if(g.cue.x==4.&&(m==Hot||m==Fire))em*=float3(.711,.373,.034)*(i.bone==4&&length(i.local.xy)<.916?float3(1.137,1.273,2.361):float3(1.));
    if(g.cue.x==13.){
        // 从下方看过去，炉膛上缘最热。透气孔和旋转叶片分属不同坐标系，叶根随角度逐渐被炉壁的红热覆盖。
        if(i.bone==0&&(m==Hot||m==Fire)){
            float2 plate=i.local.xy+float2(0.,.614);
            float upper=smoothstep(-.517,1.437,plate.y-.17*plate.x);
            float swirl=fb(plate*float2(2.917,3.617)+float2(-.438,.76)*t);
            float soot=fb(plate*6.91+swirl*.319-.84*t);
            float sinter=smoothstep(.239,.841,swirl*.631+soot*.571);
            float air=gauss((plate.x+.537)/1.37)*gauss((plate.y-1.171)/1.619);
            float high=gauss((plate.x+.674)/1.047)*gauss((plate.y-1.364)/.784);
            em*=float3(.924,.391,.147)*(.473+.641*upper)*(.578+.747*air+.391*sinter);
            em+=float3(2.193,.107,.001)*upper*(.413+.641*sinter)*air;
            em+=float3(6.761,2.517,.031)*high*high*(.381+1.317*sinter);
            em+=float3(2.917,.339,.002)*gauss((plate.y-.914)/1.107)*gauss((plate.x-1.337)/1.34)*sinter;
        }
        if(i.bone==4){
            float r=length(i.local.xy);
            float fillet=smoothstep(.331,1.37,r);
            float glow=fb(i.local.xy*5.661+streak*.417);
            float flight=m==Fire?1.71:m==Dark?.897:m==Oxide?.631:.259;
            em+=float3(.751,.017,.0003)*flight*fillet*(.161+.611*glow);
        }
    }
    if(g.cue.x==13.){
        // 后壁上方的黄橙色高温区透过翼片。靠近相机的隔热罩挡住余光，圆心和主轴保持暗红。
        float glow=smoothstep(992.,1011.,24.*t);
        if(i.bone==0&&(m==Hot||m==Fire)){
            float2 zone=i.local.xy+float2(.116,.614);
            float turbulence=fb(zone*4.631+streak*.391+t*.219);
            float flicker=gauss((length(zone)-1.876)/.86);
            float opening=smoothstep(-.287,1.137,zone.y-.149*zone.x);
            float bed=flicker*opening*(.271+.683*turbulence+.231*streak);
            em*=float3(.867,1.123,.613)*(.871+.136*turbulence);
            em+=float3(1.791,.284,.0011)*bed*(m==Fire?.791:1.14);
        }
        if(i.bone==4){
            float2 p=i.local.xy;
            float radial=gauss((length(p)-1.931)/.983);
            float rim=gauss((length(p)-2.414)/.441);
            float grain=fb(p*6.31+3.11*streak);
            float fillet=.347+.636*grain+.261*dirt;
            float hotBack=radial*(.547+.323*glow)*fillet;
            em+=float3(3.169,.191,.00043)*(hotBack+.26*rim)*(.316+.791*smoothstep(.124,1.176,length(p)));
        }
        if(i.bone==73){
            float3 q=i.local-float3(0.,-.614,7.071);
            float2 h=float2(q.x,.995*q.y+.092*q.z);
            float rim=gauss((length(h)-2.471)/.096)*smoothstep(1.71,2.491,h.y);
            float bead=gauss((length(h)-2.771)/.066)*gauss((h.x+.047)/1.311)*smoothstep(1.41,2.131,h.y);
            em+=float3(.361,.171,.019)*rim*(.26+.731*dirt);
            em+=float3(.131,.173,.153)*bead*(.116+.871*streak);
            // 罩口内缘反射炉壁，后侧固定的圆弧把转子反光柔化成一条断续的橘线。
            float inner=gauss((length(h)-2.481)/.271);
            float gate=gauss((q.z-2.86)/.611);
            float front=gauss((h.x+2.44)/.317)*gauss((h.y-.746)/1.242);
            float heat=smoothstep(997.,1029.,t*24.);
            float hotMetal=.461+.294*dirt+.37*streak;
            em+=float3(.216,.014,.0004)*gate*inner*(.117+.643*heat)*hotMetal;
            em+=float3(.457,.037,.0017)*gate*front*heat*hotMetal;
            em+=float3(.084,.0031,.0007)*gauss((h.x-2.327)/.733)*gauss((h.y-.861)/.947);
        }
    }
    if(g.cue.x==14.&&(m==Hot||m==Fire)){
        float rotor=length(i.local.xy);
        float ember=smoothstep(1067.,1133.,t*24.);
        if(i.bone!=4||rotor>.91)em*=float3(.043,.033,.011)+float3(.187,.141,.076)*ember;
        else em*=float3(1.14,.691,.39);
    }
    if(g.cue.x==11.&&(m==Hot||m==Fire)){
        if(i.bone==0){
            float2 burner=i.local.xy+float2(0.,.614);
            float screen=gauss((burner.x-.567)*.517)*(.26+.81*smoothstep(-.083,1.37,burner.y));
            // 炉壁在高温下有一层橙黄色的热辐射，周围导流叶片仍保持暗红色。
            // 降低迎风侧的叶背温度。穿过栅格的亮区主要落在转子中心和后方上半圈。
            float early=1.-smoothstep(717.,742.,24.*t);
            em*=float3(1.736,1.323,.187);
            em+=float3(4.771,1.019,.0041)*screen*(m==Fire?.131:1.);
            em*=.011+.019*early+(.969+.761*early)*smoothstep(-1.07,.214,burner.y+.179*burner.x+.116*early);
        }else em*=float3(1.741,1.09,.574)*(1.+.526*(1.-smoothstep(728.,742.,24.*t)));
        if(i.bone==4&&length(i.local.xy)<1.12){
            // 轴心与转子之间有一圈深红内反射，白热部只占最内缘。
            float r=length(i.local.xy);
            float red=gauss((r-.611)*3.93);
            em=em*float3(2.091,.761,.099)+float3(18.13,.917,.0004)*red*(.287+.757*fb(i.local.xy*8.17));
        }
        if(i.bone==0)em*=float3(1.31,.711,.316);
        // 进气叶片下缘只承接散射的橙光，不抹平散热片在炉壁上的阴影。
        if(i.bone==0&&i.local.y<1.48&&i.local.z>6.517){
            float2 q=i.local.xy+float2(0.,.614);
            float near=gauss((length(q)-1.997)*1.217);
            float hot=.081+.311*fb(q*2.816-t*.231)+.161*fb(q*7.317+1.711*t);
            em+=float3(2.937,.173,.003)*hot*near*(.037+.936*smoothstep(-1.37,.31,q.y));
        }
        float flare=gauss((24.*t-825.)/6.747);
        em*=1.+flare*float3(1.617,.831,.273);
        // 双手让出炉口时，背光下的导风叶遮住黄白热芯，仅保留红热炉壁和中心窄缝。
        float temper=smoothstep(814.,828.,24.*t);
        float active=i.bone==4?1.-smoothstep(.32,.941,length(i.local.xy)):0.;
        em*=mix(float3(1.),mix(float3(1.043,.931,.293),float3(1.316,.973,.417),active),temper);
        if(i.bone==4&&length(i.local.xy)>.865)em+=float3(.084,.009,.0004)*(.416+.537*smoothstep(-2.,1.1,i.local.y));
    }
    if(g.cue.x==11.){
        // 炉芯照亮隔热套的内缘。每片独立几何接住的光量取决于它距外端的深度和冷凝斑。
        if(i.bone==73&&m==Enamel){
            float3 w=(i.local-float3(.0,-.614,7.071))/float3(.833*1.107,.833*1.096,.919*.776);
            float y=.9948*w.y+.10182*w.z;
            float z=.9948*w.z-.10182*w.y;
            float coals=(.331+.771*dirt)*(.447+.661*streak);
            float heater=(.216+.793*smoothstep(-2.131,.933,y))*(1.-smoothstep(1.034,2.58,z-.167*w.x));
            float edgeDirt=fb(float2(y*6.117,w.x*3.281+z));
            float turns=.834+.166*sin(atan2(y,w.x)*17.+3.431+z*1.44);
            heater*=turns*(.274+1.194*edgeDirt);
            float hot=(.791+.231*sin(11.373*t))*(1.07+.113*fb(w.xy*5.491));
            em+=float3(1.37,.071,.0003)*heater*coals*hot;
        }
        // 从炉膛向外传热。隔热套内沿与转轴端面接受散热片的反射，环槽和螺栓保持冷黑。
        if((i.bone==73||i.bone==0)&&i.local.z>6.411&&i.local.z<9.59&&m!=Hot&&m!=Fire){
            float3 q=(i.local-float3(0.,-.614,7.071))/float3(.833,.833,.919);
            float2 r=float2(q.x,.9948*q.y+.10182*q.z);
            float l=length(r);
            if(l>3.04&&l<3.554){
                float elev=atan2(r.y,r.x);
                float mask=smoothstep(.013,.18,fract(elev*5.72958))*(1.-smoothstep(.718,.931,fract(elev*5.72958)));
                float fade=(1.-smoothstep(3.247,3.546,l))*(.186+.886*smoothstep(-3.,.39,r.y+.167*r.x));
                float roughness=.273+.846*fb(r*4.11+streak*.246)+.137*gloss;
                // 十三片转子遮住内缘，外唇只接到第二次反射的暗红光。
                float gate=smoothstep(-.546,.687,cos(13.*(elev+.632*t+3.355)+.91*l));
                float cover=((m==Oxide||m==Steel)?.71:(m==Black?.008:.197))*(.094+.993*gate);
                cover*=i.bone==73?.382:1.;
                float embers=1.-smoothstep(737.,744.,24.*t)+smoothstep(816.,835.,24.*t);
                em+=float3(1.133,.061,.0006)*roughness*fade*cover*(.316+.797*mask)*(.681+1.291*embers);
            }
        }
        if((m==Fire||m==Hot)&&i.bone==0){
            // 不均匀热床的桔红暗斑在转子背后出现。细小水汽抑制黄绿光。
            float2 q=i.local.xy+float2(.0,.614);
            float r=length(q);
            float bowl=fb(q*2.39+float2(-.334,.379)*t);
            float pulse=.516+.416*bowl+.246*fb(q*7.316+bowl+.294*t);
            float stripe=smoothstep(-2.3,1.917,q.y);
            em*=float3(1.042,1.171,.931)*pulse;
            em+=float3(.114,.005,.0001)*(.376+.711*bowl)*stripe*gauss((r-2.419)/.713);
        }
        if(i.bone==4&&m!=Hot&&m!=Fire){
            float l=length(i.local.xy);
            float lip=gauss((l-2.171)/.917)*smoothstep(.063,.867,i.local.z+.17);
            em+=float3(.244,.011,.0004)*lip*(.261+.913*dirt);
            float radial=gauss((l-.693)*1.927);
            float rock=fb(i.local.xy*7.72);
            em+=float3(.581,.019,.0006)*(.214+.961*rock)*(radial+.061);
        }
    }
    if(i.bone==0&&m==Brass&&i.local.z<-2.49&&i.local.y>8.067){
        float l=gauss((abs(i.local.x)-2.814)*4.)*smoothstep(7.94,10.,i.local.y);
        em+=float3(4.776,2.311,.361)*l*(.33+gloss)*(g.cue.w==3.?1.:.011);
    }
    if(i.bone==0&&m==Brass&&i.local.z>-2.49&&i.local.y>10.){
        float v=abs(i.local.x);
        float warm=smoothstep(5.52,8.21,v)*(1.-smoothstep(9.19,12.22,v));
        em=float3(1.461,.754,.273)*(.513+.691*gloss)*warm*(g.cue.w==3.?1.:.026);
    }
    if(m==Porthole){
        float light=(.41+.34*gloss+.27*streak)*(.38+.71*smoothstep(.052,1.24,abs(i.local.x)));
        // 窗后灯具在有水痕的玻璃上散开，舱顶灯带比下半部明亮。
        float2 port=abs(i.axis.x)>.7?i.local.zy:i.local.xy;
        float cx=port.x+.091*dot(v,float3(.7,0,.7))+.014*streak;
        float rim=gauss((port.y-5.38)*7.87);
        float blind=.18+.82*smoothstep(.121,.773,noise(float2(cx*2.409,port.y*.936)+4.13));
        float depth=.27+.71*gauss((port.y-5.324)*2.712);
        float objects=smoothstep(.22,.474,noise(float2(cx*7.78,port.y*3.24)))*(1.-smoothstep(4.66,4.92,port.y));
        float glow=depth*blind+.81*rim-.09*objects;
        em=float3(2.671,.932,.273)*light*g.cabin.w*(.111+.869*glow)*(.68+.31*sin(i.local.z*3.78+i.local.x*2.117));
    }
    if(m==Signal){
        float bulb=gauss((i.local.y-10.481)*17.42)*(.46+.54*pow(saturate(dot(n,v)),3.97));
        em=(float3(8.71,.119,.006)+float3(23.741,3.766,.43)*bulb)*(.001+g.alarm.w);
    }
    if(m==Red&&i.bone==1&&i.local.y>.713&&abs(i.local.x)<.297){
        float intensity=gauss((i.local.y-1.913)/.979)*smoothstep(.119,1.,g.weather.x);
        em+=float3(1.637,.081,.021)*intensity*(.631+.41*gloss);
    }
    // 盐水侵蚀以面板边、撞痕和铆孔为核，铁锈位于掉漆层之下。
    float2 micro=float2(dot(p2,float2(8.9,1.14)),dot(p2,float2(-24.,193.)));
    float scratch=pow(abs(noise(micro+streak*.43)*2.-1.),4.);
    float chips=fb(p2*59.264+fb(p2*3.51)*.834);
    float grind=fb(p2*float2(5.211,87.731)+chips*.487);
    float scrape=pow(smoothstep(.42,.87,grind),1.6)*smoothstep(.55,.72,fb(p2*2.313));
    // 一组带方向的擦痕和盐析边缘只影响涂层。裂口的中心能见到底漆下微亮的钢材。
    float slash=0.;
    for(int j=0;j<4;j++){
        float2 cell=p2*float2(.756,1.18)+float2(j*.217,j*1.14);
        uint2 k=uint2(int2(floor(cell)));
        float angle=(hash2(k+uint(j*279))-.5)*2.143;
        float2 point=fract(cell)-.5;
        float2 dir=float2(cos(angle),sin(angle));
        float d=abs(dot(point,float2(-dir.y,dir.x))+.017*(chips-.5));
        float mask=smoothstep(.36,.511,hash2(k+175u))*(1.-smoothstep(.04,.43,abs(dot(point,dir))));
        slash+=mask*(1.-smoothstep(.002,.005+width*.76,d))*saturate(.014/width);
    }
    float band=fb(p2*float2(14.12,.77)+dirt*.836);
    float salt=smoothstep(.576,.76,.58*band+.27*chips+.15*worn);
    float chipDepth=smoothstep(.63,.773,.63*chips+.12*streak+.25*dirt);
    float abrasion=noise(float2(dot(p2,float2(3.,-2.)),dot(p2,float2(88.,132.)))+worn*.91);
    float grains=skyNoise(i.local*113.,tex);
    float raw=.308*worn+.296*dirt+.181*dust+.191*grains+.364*i.edge+.149*ridge+.24*scratch;
    raw+=.146*smoothstep(.856,.971,abrasion)+.094*smoothstep(.65,.91,rng);
    float wear=saturate(smoothstep(.747,.916,raw)+chipDepth*.686+.45*slash+.64*scrape);
    float ground=smoothstep(.081,.581,streak);
    float brine=.467*dirt+.243*streak+.138*tint+.152*worn;
    if(plate||m==Hull||m==Cabin||m==Orange||m==Hatch||m==Steel||m==Brass||m==Silver||m==Dark){
        paint*=.354+.348*worn+.287*tint+.288*streak+.185*rng;
        float rust=smoothstep(.64,.846,brine+.057*i.edge+.117*scratch);
        paint=mix(paint,float3(.139,.051,.013),.71*rust);
        paint=mix(paint,float3(.227,.261,.269),wear*(plate?.836:.27));
        paint=mix(paint,float3(.059,.062,.05),.59*salt);
        paint*=.71+.331*band+.251*grind;
        paint*=1.-.69*score-.5*pit;
        paint+=ridge*.018;
        paint*=mix(1.,.34,smoothstep(.62,.82,.67*dirt+.33*streak));
    }
    // 肩甲上滚压的氧化皮和旧锈向下冲刷。磕痕沿板件曲线分布，避免整片相同光泽。
    if(i.bone==0&&plate&&i.local.z>2.139&&i.local.y>-.41){
        float3 q=i.local*float3(1.627,.527,1.711);
        float flake=skyNoise(shear(q)*1.311+streak*.131,tex);
        float scale=smoothstep(.319,.776,.517*dirt+.121*grind+.421*flake+.14*chips);
        float dark=smoothstep(.434,.619,.541*flake+.137*streak+.301*band+.061*grind);
        paint*=.357+.637*scale+.256*grains;
        paint=mix(paint,float3(.021,.019,.02),dark*.677);
        paint+=float3(.007,.009,.019)*smoothstep(.626,.767,.36*grains+.61*worn);
    }
    if(badge){
        float2 uv=i.decal;
        float4 pigment=atlas.sample(linearEdge,float2(1.-uv.x,.5+.5*uv.y));
        float alpha=step(0.,min(uv.x,uv.y))*step(max(uv.x,uv.y),1.)*pigment.w*(1.-wear*.963);
        paint=mix(paint,pigment.xyz*pigment.xyz*float3(.617,.394,.322)*(.39+.69*streak)*(g.cue.x==13.?1.687:1.),alpha);
    }
    if(i.bone==56){
        float rust=smoothstep(.43,.76,.72*streak+.22*gloss+.161*worn+.161*i.edge);
        if(m==Cabin||m==Hull||m==Orange||m==Hatch)paint=mix(paint,float3(.148,.052,.016),rust*.776);
        if(m==Hull)paint*=.66+.41*smoothstep(-.04,1.01,i.local.y);
    }
    // 表层的漆是电介质。只在磨穿、碰伤、打磨露底处增加金属反射权重。
    bool bare=m==Steel||m==Brass||m==Silver||m==Chrome||m==Piston;
    float exposed=smoothstep(.221,.841,wear);
    float metal=bare?.968:m==Oxide?.741:m==Rubber||m==Tire?.003:.043+.858*exposed;
    float rough=clamp(.269+.178*dirt+.156*streak-.074*i.edge-.102*gloss-.099*wear,.146,.77);
    if(g.cue.x==11.&&i.bone==73&&m==Enamel)rough=.401+.156*dirt;
    if(bare)rough*=.876;
    if(i.bone==0&&plate){
        float scale=skyNoise(i.local*float3(1.473,.517,1.877)+.539*worn,tex);
        rough+=.346*(scale-.567)+.161*(salt-.177);
        metal=saturate(metal+.437*smoothstep(.43,.71,scale));
    }
    if(i.bone==0&&plate&&i.local.z>4.718&&i.local.y>-.231){
        // 水汽、盐雾和返修涂料在不同尺度侵蚀清漆。旧打磨区会把长条形扫光分成不同亮度的反光片。
        float3 steel=i.local*float3(1.717,.749,1.162);
        float trace=skyNoise(steel+.229*streak,tex);
        float fatigue=skyNoise(steel*2.671+.381*trace,tex);
        float speckle=skyNoise(steel*4.69-.163*streak,tex);
        float grime=smoothstep(.376,.679,.433*trace+.411*fatigue+.156*speckle+.042*(grind-.55));
        float soot=smoothstep(.523,.669,.36*trace+.392*fatigue+.185*speckle+.069*streak);
        paint*=.373+grime*(.429+.641*streak)+.239*speckle;
        paint*=1.-.711*soot;
        rough=clamp(rough+.239*(grime-.36)+.171*soot,.087,.776);
        metal=saturate(metal*.827+.427*grime+.263*soot);
        // 排气口的警示字样和检修插框直接喷在弧面。所有遮罩使用同一套局部坐标，视差不随摄影机漂移。
        float2 q=i.local.xy+float2(3.327,-2.576);
        float2 letters=float2(q.x-.177*q.y,-q.y-.136*q.x);
        float2 stencil=letters*float2(.317,.323)+float2(.5,.0284);
        if(all(abs(letters)<float2(.238,.081))&&i.local.z<7.79){
            float stamp=atlas.sample(linearEdge,stencil).a;
            float dash=1.-smoothstep(.002,.003+width,abs(letters.y-.001));
            float ink=saturate(stamp+dash)*(.67+.28*grind);
            paint*=1.-.971*ink;
            rough=mix(rough,.713,ink);
            metal=mix(metal,.027,ink);
        }
        float2 panel=i.local.xy+float2(2.197,-3.262);
        float2 quarter=abs(float2(panel.x+.393*panel.y,panel.y-.398*panel.x))-.121*float2(1.134,.319);
        float gap=length(max(quarter,0.))+min(max(quarter.x,quarter.y),0.)-.027;
        float edge=1.-smoothstep(.006,.009+width,abs(gap));
        paint*=1.-.797*edge;
        rough=mix(rough,.637,edge);
    }
    if(dressed){
        bool cement=m==Granite||m==Concrete||m==PortalWall;
        float pitted=saturate(patina*1.162+.204*dirt);
        metal=m==CastIron?.713:m==Tread?.768:cement||m==Asphalt?.016:.112+.586*chip;
        rough=cement?.613+.213*dirt:m==Asphalt?.157+.217*worn:.241+.134*pitted+.079*worn-.104*i.edge;
    }
    // 氧化锻钢的底色偏暖，液压杆保留车刀周向纹和轴向擦洗痕，缸口附近有深色油膜。
    if(m==Oxide){
        float scale=fb(p2*float2(4.13,8.721)+.41*grind);
        float polish=saturate(.27*i.edge+.42*wear+.73*smoothstep(.43,.633,.648*scale+.352*grind));
        paint=mix(float3(.044,.047,.039),float3(.293,.301,.268),polish)*(.747+.361*worn);
        rough=.464-.228*polish+.102*(streak-.5);
    }
    if(m==Piston){
        float arc=atan2(i.local.y,i.local.x);
        float2 cuts=float2(arc,i.local.z);
        float turned=fb(cuts*float2(1.74,146.62));
        float polish=fb(cuts*float2(28.11,.951));
        paint*=.514+.296*turned+.464*polish;
        float grease=smoothstep(1.694,4.11,i.local.z+.392*polish);
        paint=mix(paint,float3(.079,.057,.021),.723*grease);
        rough=.127+.072*turned+.122*grease;
    }
    if(i.bone>=24&&i.bone<56&&m==Steel)rough=max(rough,.326);
    if(g.cue.x==10.){
        // 转子表面的氧化物和外壳上仍在流动的水膜具有不同的微表面粗糙度。
        if(i.bone==4)rough=clamp(.231+.217*dirt+.117*streak,.191,.63);
        if(i.bone==73)rough=clamp(rough*(.741+.361*streak),.12,.739);
    }
    if(m==Glass||m==Jet){rough=.092;metal=.0;}
    if(m==Rubber||m==Tire)rough=.547;
    if(m==Porthole){metal=.761;rough=.139;}
    if(m==Cabin||m==Hull||m==Orange)metal=.16;
    float3 dx=dfdx(p),dy=dfdy(p);
    float3 cx=cross(dy,n),cy=cross(n,dx);
    float det=dot(dx,cx);
    float inv=sign(det)/max(1.e-7,abs(det));
    // 板面以涂层修补、轧辊压痕和除锈刷痕三层起伏打破成片的等亮反光。
    // 空间坐标随骨骼运动，同一处涂层在底色、微面粗糙度和凹凸三个通道共用边界。
    float repairHeight=0.;
    float serviceAge=0.;
    float sanded=0.;
    float repairRegion=0.;
    if(i.bone==0||i.bone==1||i.bone==8||i.bone==9||i.bone==16||i.bone==17){
        float chest=i.bone==0?smoothstep(.33,2.73,i.local.y)*smoothstep(4.57,6.11,i.local.z):0.;
        float shoulder=i.bone==16||i.bone==17?1.:0.;
        float lid=i.bone==1?smoothstep(-.33,1.47,i.local.z):0.;
        float arm=i.bone==8||i.bone==9?.557:0.;
        repairRegion=(plate||m==Dark||m==Steel||m==Oxide||m==Silver)?max(max(lid,arm),max(chest,shoulder)):0.;
        float3 q=i.local+float(i.bone)*float3(3.451,.546,7.331);
        float3 wp=q*float3(2.371,1.963,1.316);
        float warp=skyNoise(shear(wp*.657),tex)-.5;
        float broad=skyNoise(wp+float3(.871,-1.72,.391)*warp,tex);
        float soft=skyNoise(shear(wp)*1.923+float3(.461,1.279,.936)*broad,tex);
        float flint=skyNoise(shear(wp*4.316)+.731*soft,tex);
        float tooth=skyNoise(wp*9.773-.961*flint,tex);
        float buff=fb(float2(dot(q,float3(2.817,1.31,2.73)),dot(q,float3(12.1,-38.18,18.11)))+float2(.33,1.93)*soft);
        float field=.319*broad+.291*soft+.211*flint+.116*tooth+.063*buff;
        float hot=smoothstep(.457,.646,field);
        float cold=1.-smoothstep(.327,.529,field);
        serviceAge=saturate((hot+.54*cold)*repairRegion);
        sanded=smoothstep(.493,.691,.77*field+.17*buff+.06*chips);
        float scratchWet=smoothstep(.536,.696,.694*buff+.216*grains+.09*band);
        float primer=smoothstep(.567,.703,.689*field+.177*buff+.134*scratchWet+.057*i.edge);
        float edge=1.-smoothstep(.043,.121,abs(field-.609)+.076*buff);
        float soot=smoothstep(.527,.719,.711*field+.182*streak+.107*grind);
        if(repairRegion>0.){
            float3 rolled=paint*(1.27-.693*hot+.349*cold+.19*(buff-.5));
            rolled=mix(rolled,float3(.151,.133,.093)*(.379+.61*tooth),.537*primer);
            rolled*=1.-.629*soot;
            rolled*=1.-.32*edge*(1.-.861*scratchWet);
            rolled+=float3(.037,.043,.047)*sanded*scratchWet;
            paint=mix(paint,rolled,repairRegion);
            rough=clamp(rough+repairRegion*(.194*hot-.071*cold+.103*soot-.063*scratchWet),.117,.731);
            metal=saturate(metal+repairRegion*(.31*sanded+.111*scratchWet-.166*soot));
            repairHeight=repairRegion*(.0094*broad+.0047*soft+.00174*flint+.000441*tooth-.0013*primer-.000671*scratchWet+.00227*hot);
        }
    }
    // 以米为单位推导起伏。低频形变打破平整钢板，高频层表现轧制纹、沙眼和刻痕。
    float dents=skyNoise(i.local*.821+3.,tex)+.37*skyNoise(i.local*2.25,tex)+.119*skyNoise(i.local*4.91,tex);
    float relief=repairHeight+.0187*dents+.0051*worn+.00187*dirt+.00037*grains-.00081*scratch-.00152*(score+pit)+.00121*ridge;
    relief+=.00056*chips-.0031*scrape-.00186*slash+.00076*grind+.00198*salt;
    if(dressed)relief+=.0097*patina+.00271*chip+.0081*fb(p2*.37);
    if(m==Granite)relief+=.267*fb(p2*.28)+.191*fb(p2*.93)+.053*fb(p2*5.37)+.671*skyNoise(i.local*.047,tex);
    if(m==Asphalt)relief*=.317;
    float3 gradient=(cx*dfdx(relief)+cy*dfdy(relief))*inv;
    gradient*=.97*min(1.,(m==Granite?.842:.138)/(length(gradient)+.00001));
    float3 dry=normalize(n-gradient*(plate||dressed?1.:.591));
    if(i.bone==18||i.bone==19||i.bone==14||i.bone==15){
        float2 s=i.local.zy;
        float rub=fb(s*float2(2.6,.63)+.783*worn);
        float wornEdge=smoothstep(.455,.801,rub+.245*i.edge+.108*chipDepth);
        float scrape=fb(s*float2(25.67,2.862)+.41*abrasion);
        if(plate){
            paint*=.51+.601*scrape+.57*wornEdge;
            rough=clamp(rough-.117*wornEdge-.072*grind,.119,.722);
            metal=saturate(metal+.371*wornEdge);
        }
        if(m==Brass||m==Oxide||m==Steel){
            float tarnish=smoothstep(.38,.604,.423*scrape+.37*grind+.274*chips);
            paint*=.19+.633*tarnish+.13*i.edge;
            metal=min(1.,metal+.0172);
        }
    }
    // 叠层玻璃局部凹凸比铸钢平缓，避免蜂巢格之外的凹凸干扰面镜。
    if(i.bone==1&&m!=Glass){
        float enamel=fb(p2*float2(5.31,10.33)+.31*worn);
        float impact=skyNoise(i.local*1.431+streak*.231,tex);
        float scuffed=smoothstep(.493,.76,.319*dirt+.386*impact+.211*enamel+.189*grind);
        float wear=gauss((i.local.y+1.361)*1.648);
        paint=mix(paint,float3(.262,.131,.077),wear*scuffed*.81);
        paint*=.419+.621*streak+.313*enamel;
        if(m==Red&&i.local.y<.12)paint*=.166+.829*smoothstep(.326,.798,grind-.321*scuffed);
        // 刮伤从颧骨向耳轴延伸。磨损处的底漆覆盖焊疤纹，保留钢边高光。
        float cheek=wear*smoothstep(1.071,1.921,abs(i.local.x));
        float scrape=fb(p2*float2(3.711,47.71)+enamel*.69+float2(0,3.61)*impact);
        paint=mix(paint,float3(.293,.177,.117),cheek*smoothstep(.43,.696,.59*scrape+.31*impact+.19*grains));
        paint*=1.-cheek*.69*smoothstep(.49,.881,enamel*.63+.36*chips);
        wear+=cheek*.24;
        rough=clamp(rough-.07*scuffed+.119*wear*salt,.133,.741);
        metal=saturate(metal+.471*scuffed);
        if(i.local.z<1.138&&i.local.y<1.43){metal*=.31;rough=rough*.54+.33;paint*=.126;if(!isLuminaire(m))em*=.211;}
        float lead=gauss((i.local.y+1.164)*2.14);
        float pit=smoothstep(.49,.611,.611*scrape+.289*impact+.237*dust);
        rough-=.076*cheek*pit;
        paint*=1.-.515*lead*max(cheek,.35)*pit;
    }
    if(i.bone==16||i.bone==17){
        // 轧板边缘的水流会冲开一部分油污和粉尘。修补漆与旧漆各自形成不规则反光。
        float runoff=skyNoise(i.local*float3(5.716,1.46,4.29)+grind*.41,tex);
        float grime=smoothstep(.37,.716,.623*runoff+.213*gloss+.228*chips);
        rough=clamp(rough+.169*grime-.149*gloss,.101,.744);
        paint*=.631+.391*grime+.171*worn;
        rough+=.073*grains-.0461;
        if(plate)metal=saturate(metal+.5*grime);
    }
    if(i.bone==8||i.bone==9){
        float polish=smoothstep(.44,.646,.43*grind+.31*wear+.27*gloss+.16*streak);
        paint*=.397+.309*polish+.254*band;
        rough=clamp(rough+.031-.117*polish,.137,.671);
    }
    if((i.bone>=24&&i.bone<55&&i.bone!=39)||i.bone==10||i.bone==11){
        float grease=skyNoise(i.local*float3(.91,3.81,1.02)+worn*.211,tex);
        paint*=.223+.163*grease+.266*wear;
        rough=clamp(rough+.169*grind-.119*wear,.263,.791);
        metal*=.54+.371*grease;
    }
    if(m==Glass)dry=normalize(n-.137*gradient);
    // 将重力和风映射到各关节局部切面。在手腕转动时，湿痕附着在甲片上，水珠向下流。
    float3 gravity=(float4(normalize(float3(.112,-.99,.038)),0.)*bones[i.bone]).xyz;
    float3 downhill=gravity-fixed*dot(gravity,fixed);
    float incline=length(downhill);
    float2 flow=flatUV(downhill,i.axis);
    if(i.bone==1&&abs(i.axis.y)<.81)flow=float2(dot(downhill,normalize(float3(i.local.z,0,-i.local.x))),downhill.y);
    float2 tile=p2*27.9;
    float2 id=floor(tile);
    float2 center=float2(hash2(uint2(int2(id))),hash2(uint2(int2(id))+41u));
    float2 dv=fract(tile)-(.19+.62*center);
    float rad=.027+.147*center.x*center.x;
    float drop=saturate(1.-dot(dv,dv)/(rad*rad));
    float close=1.-smoothstep(.004,.021,width);
    float flowSign=flow.y<0.?1.:-1.;
    float2 st=float2(uv.x,uv.y*flowSign);
    if(abs(flow.x)>abs(flow.y)*1.28)st=float2(uv.y,uv.x*(flow.x<0.?1.:-1.));
    float2 riv=st*float2(7.881,1.102);
    float wobble=.22*noise(riv*float2(.66,.71)+float2(.0,t*.31))+.082*noise(riv*float2(.871,3.73));
    float lane=floor(riv.x+wobble);
    float drift=hash(uint(int(lane)));
    float x=fract(riv.x+wobble)-.5;
    float y=fract(riv.y+t*(.876+1.642*drift)+drift)-.5;
    float streaks=gauss(x*(13.+5.*drift))*smoothstep(-.438,-.29,y)*(1.-smoothstep(.21,.491,y))*smoothstep(.32,.61,drift)*incline;
    float streaming=skyNoise(i.local*float3(11.,1.9,10.)-downhill*(t*1.63),tex);
    float4 channel=runnels(st,flow,t,.1927,width);
    float4 small=runnels(st+float2(2.131,.491),flow,t*.681,.0841,width);
    float rivulet=(channel.x+.487*small.x)*incline;
    float pearl=channel.y+.37*small.y;
    float glint=saturate(rivulet+pearl+.32*streaks);
    float coat=.00536*glint+.00181*drop*close+.00391*streaks;
    // 在同一曝光时刻还原表面厚度。多点采样压制远景下薄膜单元的闪动。
    float flowMM=0.;
    DrainTile skinPatch=drainTile(int(i.bone),i.local.x,i.local.y,i.local.z);
    float2 keyUV=skinPatch.id>0?float2(skinPatch.u,skinPatch.v):i.runoff;
    // 局部投影接缝上的两组三角形属于独立蓄水区，限制导数，避免滤波跨过图块。
    float2 lim=float2(.0117,.00586);
    float2 ax=clamp(dfdx(keyUV)*.268,-lim,lim),ay=clamp(dfdy(keyUV)*.268,-lim,lim);
    if(keyUV.x>=0.){
        float2 u=keyUV;
        float phase=fract(t*48.);
        for(int tap=0;tap<4;tap++){
            float2 loc=u+(tap%2==0?ax:-ax)+(tap<2?ay:-ay);
            float f0=aFilm.sample(linearEdge,loc,level(0.)).x;
            float f1=bFilm.sample(linearEdge,loc,level(0.)).x;
            flowMM+=mix(f0*f0,f1*f1,phase)*1.21025;
        }
        if(skinPatch.id==0&&i.bone<=1&&i.local.z<0.)flowMM=0.;
        if(skinPatch.id==0&&(i.bone==16||i.bone==17)&&i.local.z<1.)flowMM=0.;
        if(skinPatch.id==0&&i.bone>=8&&i.bone<=11&&i.local.x*(i.bone%2==0?-1.:1.)<.294)flowMM=0.;
    }
    float pools=smoothstep(.111,.819,flowMM);
    float large=1.-smoothstep(.018,.14,width);
    glint=saturate(glint*.831+pools*.91)*g.weather.x;
    coat*=mix(.94,.59,pools);
    float film=coat+.00336*streaming+.00171*ground+.00347*dents+flowMM*(.00129+.00077*large);
    float3 slope=(cx*dfdx(film)+cy*dfdy(film))*inv;
    slope*=min(1.,(.211+.453*glint)/(length(slope)+.00001));
    float3 wet=normalize(n-slope-.726*gradient);
    // 迎风面的薄膜会汇集成毫米至厘米宽的沟流，接近掠射角时在磨砂涂层的反光里打出竖向断裂。
    if((g.cue.x==14.||g.cue.x==11.)&&(plate||m==Steel||m==Silver)&&i.bone<=17){
        float2 ripple=st*float2(13.1,.793);
        float wander=fb(ripple*float2(.073,.416)+float2(0.,t*.33))-.5;
        float2 rippleVec=float2(ripple.x+1.99*wander,ripple.y+t*1.167);
        float river=fb(rippleVec);
        float trickle=fb(rippleVec*float2(2.363,3.7)-float2(.11,.39*t));
        float wetPath=smoothstep(.37,.697,.671*river+.468*trickle);
        float depth=((g.cue.x==11.?.413:.831)*(.027*river+.019*trickle))*(.519+.791*wetPath);
        float3 stream=(cx*dfdx(depth)+cy*dfdy(depth))*inv;
        float strength=(.44+.631*smoothstep(.64,1.,incline))*(.721+.444*dirt-.49*serviceAge);
        wet=normalize(wet-stream*strength);
        dry=normalize(dry-stream*.523);
        rough=clamp(rough+(.119-.226*wetPath)*strength,.099,.74);
        paint*=.679+.57*trickle;
    }
    if(m==Piston)wet=normalize(.17*wet+.83*n);
    if(m==Glass){
        // 逆解折面所用的弧长和高度，金色轮廓随真实的眉梁、下颌而折转。
        float3 shell=i.local/float3(.861,1.011,.914);
        if(g.cue.x==11.)shell=i.local/float3(.931,1.024,.954)+float3(0.,.063,0.);
        if(g.cue.x==13.)shell=i.local/float3(.951,1.024,.979)+float3(.117,-.039,.111);
        if(g.cue.x==14.)shell=i.local/float3(.964,1.087,.966)+float3(0,.621,0);
        float h=shell.y,angle=0.;
        for(int k=0;k<4;k++){
            float r=2.929+.328*smoothstep(0.,2.34,-h);
            angle=asin(clamp(shell.x/r,-.999,.999));
            h=shell.y-.367*sq(sin(angle));
        }
        float a=abs(angle);
        float top=.123+.351*saturate((a-.122)/.165)+.129*a-.163*saturate((a-1.196)/.143);
        float low=-.463-.528*saturate((a-.041)/.293)+.349*saturate((a-.334)/.105)+.326*saturate((a-.439)/.80)+.269*saturate((a-1.141)/.174);
        if(g.cue.x==13.){
            low-=.183+.062*smoothstep(.019,.334,a)*(1.-smoothstep(.346,.933,a));
            low+=.121*saturate((a-.041)/.293)-.211*saturate((a-.334)/.129);
            low+=angle>0.?.241*smoothstep(.011,.296,a):.063*smoothstep(.41,.913,a)+.279*smoothstep(.927,1.241,a)-.069*smoothstep(.01,.277,a)*(1.-smoothstep(.341,.51,a));
        }
        if(g.cue.x==11.){
            // 紧贴舱盖的水和夹层蜂窝使用同一套弧长坐标，避免下缘发光带悬在玻璃里。
            low-=.173+.064*smoothstep(.014,.343,a)*(1.-smoothstep(.361,.697,a));
            low+=.136*saturate((a-.041)/.293)-.179*saturate((a-.334)/.134);
        }
        float margin=min(abs(h-low),abs(h-top));
        float topShadow=g.cue.x==5.?.631+.369*smoothstep(.062,.217,top-h):.281+.719*smoothstep(.043,.264,top-h);
        float edgeLight=exp(-abs(low-h)*9.6)+.81*exp(-abs(top-h)*22.6)+.622*exp(-abs(a-1.28)*29.);
        if(g.cue.x==5.){
            // 出闸前将舷窗背光收在密封胶边，蜂窝中段只剩压低的琥珀光。
            edgeLight=2.619*exp(-abs(low-h)*21.11)+2.018*exp(-abs(top-h)*20.6)+.821*exp(-abs(a-1.28)*26.);
        }
        float2 pane=float2(angle*3.147,shell.y);
        float3 rib=meniscus(pane,t,.1931,width,flow.x);
        rib+=.753*meniscus(pane+float2(.717,0),t*.861,.0876,width,flow.x);
        float3 right=normalize((bones[1]*float4(cos(angle),0,-sin(angle),0)).xyz);
        float3 upwards=normalize(cross(n,right));
        rib*=g.weather.x;
        float amount=saturate(rib.z+.81*glint+.748*pools);
        glint=saturate(glint+rib.z);
        wet=normalize(mix(n,wet,.27+.93*amount)+right*rib.x+upwards*rib.y);
        // 两次折射穿过水和玻璃。水膜起伏使背层的蜂窝结构产生局部视差。
        float3 through=refract(refract(-v,wet,1./1.333),n,1.333/1.536);
        float3 localRay=(float4(through,0.)*bones[1]).xyz;
        float2 delta=float2(dot(localRay,float3(cos(angle),0,-sin(angle))),localRay.y);
        // 弧形夹层玻璃两面存在很小的厚度差；细密擦痕随弧长移动，保留透视和重力水线。
        float2 paneUV=float2(angle*3.147,h);
        float striae=fb(paneUV*float2(16.14,6.151)+.631*streak);
        float stain=skyNoise(i.local*9.37+striae*.631,tex);
        float coating=fb(paneUV*float2(3.719,9.17)+.471*stain);
        float scuffed=smoothstep(.438,.716,.41*striae+.36*coating+.23*chips);
        float2 abrasion=.0037*float2(striae-.5,coating-.5)+.0024*float2(stain-.5,grind-.5);
        float2 behind=paneUV+delta*(.161+.013*coating)+abrasion;
        // 机库内近景分辨得出夹层背后的六边形骨架。蜂窝沿窗弧排布并在边缘产生折射视差。
        if(g.cue.x==5.){
            // 窗框旁的密封涂层出现轻微厚差，较大的擦痕让后层网格产生不均匀的视差。
            float scale=.0019+.0053*smoothstep(.247,.86,striae);
            behind+=scale*float2(chips-.461+.761*(stain-.413),.26*(streak-.53)+.616*(grind-.5));
        }
        float hex=hive(behind*(g.cue.x==5.?7.437:g.cue.x==13.?9.436:g.cue.x==11.?6.537:9.731));
        float grid=smoothstep(.397,.486,hex);
        float edge=1.-smoothstep(.006,.039,margin);
        float hot=gauss((a-.99)*4.941)*(g.cue.x==4.?.16:1.);
        if(g.cue.x==5.)hot=.287*hot+.417*gauss((a-1.014)*14.37)*gauss((h+.317)*4.518);
        float cellTint=noise(behind*8.116);
        float haze=.75+.19*dust+.132*noise(behind*float2(5.1,2.13));
        float intensity=(.007+.493*hot+.079*gauss((a-.111)*12.)+.021*cellTint)*topShadow;
        float3 warm=mix(float3(1.06,.751,.186),float3(1.517,.653,.106),hot*.843);
        float3 glow=warm*intensity+float3(1.412,1.071,.376)*(2.111*edgeLight+.741*edge);
        float3 rim=float3(.737,.517,.213)*smoothstep(.371,.597,grid)*.091;
        float cover=1.+clamp((grid-.34)*(.877+.416*cellTint),-.54,.587)*min(1.,.022/width);
        // 弯曲水面把背层发光带偏折到雨线上。掠射处降低透射，保留冷色天光的反射。
        float oblique=pow(1.-saturate(dot(wet,v)),5.);
        float cool=pow(saturate(dot(reflect(-v,wet),normalize(float3(-.71,.614,.25)))),12.);
        float caustic=gauss((rib.x-.406)*5.13)*rib.z;
        float trans=(1.-.611*oblique)*(1.-.43*amount+.426*caustic);
        float variation=.76+.47*noise(behind*float2(4.77,1.337)+.583*streak);
        em=(glow*cover+rim*1.42)*(.82+.18*smoothstep(5.,13.,t))*haze*trans*variation;
        em+=float3(.261,.417,.59)*cool*(.193+1.241*amount)*(.391+g.sun.w);
        if(g.cue.x==14.){
            float dusk=1.-smoothstep(1084.,1117.,24.*t);
            float sweep=gauss((a-.721)/.534);
            float brass=(.316+.937*sweep+.31*hot)*(.34+.84*topShadow)*cover*(.51+.37*cellTint);
            float brace=smoothstep(.171,.327,a)*(.23+.77*topShadow)*(.911-.619*smoothstep(.719,1.219,a));
            float stop=gauss((angle+.911)/.176)*(.429+.969*g.sun.w);
            em=em*float3(.276,.327,.231)*(.13+brace)+brass*float3(.417,.423,.141)*(.314+.487*dusk+.419*g.sun.w)*(.127+.981*brace);
            em+=float3(.617,.647,.216)*stop;
        }
        if(g.cue.x==4.)em=em*float3(.59,.58,.486)+float3(.317,.221,.073)*topShadow*cover*(.38+.251*cellTint);
        // 硬质镀膜的光程由斜入射角和膜厚决定。薄的氧化斑只略微改变亮斑的色相。
        float thickness=133.+34.3*(coating-.5)+4.87*striae;
        float cosT=sqrt(1.-.504*(1.-sq(dot(v,n))));
        float3 phase=2.*tau*1.386*thickness*cosT/float3(624.,543.,452.);
        float3 iridescence=1.+.119*cos(phase)*(.71+.291*scuffed);
        float grit=saturate(.418*slash+.293*grains+.61*scuffed+.211*scratch);
        float amber=smoothstep(.011,.177,margin);
        em*=iridescence*(1.074-.327*grit-.171*scuffed);
        em+=float3(.073,.073,.051)*(.131+.781*scuffed+.43*scrape)*amber;
        em+=float3(.171,.121,.076)*slash*amber;
        if(g.cue.x==5.){
            float side=gauss((a-.814)*8.43)*gauss((h+.234)*3.173);
            // 玻璃中部隔着蜂窝遮光板。只有上沿的导光条和侧窗内壁能透出浓琥珀色。
            float film=smoothstep(.047,.176,margin);
            float fabric=saturate((cover-.521)*1.44);
            em+=float3(.518,.173,.011)*side*(.429+.711*coating);
            em*=mix(float3(1.147,1.173,.893),float3(.696,.694,.624),film);
            em*=1.+.847*(fabric-.517)*(.329+.671*film);
            em+=float3(.081,.053,.016)*film*(.344+.609*fabric)*(.211+.931*grit);
            float cell=smoothstep(.291,.683,.739*stain+.261*cellTint);
            float dustEdge=smoothstep(.273,.642,.36*grains+.331*striae+.191*grit+.137*grind);
            float scrapeLine=fb(paneUV*float2(8.714,89.7)+.719*coating);
            float metalDust=gauss((a-.651)/.342)*gauss((h+.173)/.771);
            float slit=gauss((a-.773)/.087)*gauss((h+.289)/.351);
            em*=1.-.116*dustEdge-.037*cell-.081*scrapeLine;
            em+=float3(.062,.069,.054)*metalDust*(.329+.561*grit+.473*cell)*film;
            em+=float3(.531,.136,.011)*slit*(.483+.456*cell);
            em+=float3(.105,.113,.094)*smoothstep(.514,.826,scrapeLine)*film*(.086+.639*stain);
            float end=smoothstep(1.026,1.152,a);
            em*=.799+.414*cell;
            em+=float3(1.411,.676,.074)*(.291+.87*fabric)*end*(.384+.483*coating);
        }
        if(g.cue.x==13.){
            // 护目窗双层玻璃在前折角接灯。侧窗被上缘遮光，远看的蜂窝落进暗部。
            float face=gauss((a-.213)*6.571);
            float side=smoothstep(.714,1.177,a);
            em*=mix(float3(.119,.127,.081),float3(.107,.113,.07),side)*(.397+grid*.684);
            em+=float3(.531,.419,.133)*face*(.447+.411*cover)*(.803+.366*grid)*(1.-.266*grit)*topShadow;
            float rimLight=(.873*exp(-abs(h-low)*33.)+.227*exp(-abs(h-top)*14.))*(.621+.794*grid);
            em+=float3(2.641,2.217,.971)*rimLight;
            em+=float3(.146,.137,.081)*smoothstep(.431,.61,grid)*(.39+.66*grit);
            em+=g.sun.w*float3(.503,.494,.106)*(.52+.311*grid);
            em*=1.-.317*gauss((a-.891)*4.714);
            em+=float3(.079,.074,.039)*smoothstep(1.071,1.173,a);
            em+=float3(.139,.131,.063)*smoothstep(.191,.661,grid)*smoothstep(.061,.476,a)*(.541+.492*topShadow);
            // 前部折棱能看见光束的虚像。光带穿过玻璃纤维后，在斜视方向迅速消光。
            float rim=gauss((-angle-.161+.051*h)/.069);
            float strip=gauss((-angle-.151+.047*h)/.017);
            float cut=gauss((-angle-.121+.017*h)/.076);
            float corner=smoothstep(-1.093,-.821,h)*(1.-smoothstep(.036,.397,h));
            float foil=.311+.731*topShadow;
            em*=(.469+.414*cut+.129*strip)*(1.-.629*smoothstep(.097,.243,angle));
            em+=float3(2.297,1.516,.246)*(.497*rim+.219*strip+.067*cut)*corner*(.714+.326*cover)*(.671+.511*grid)*foil;
            float edge=gauss((h-low-.027)/.033)*smoothstep(.315,.731,a);
            em+=float3(1.417,1.273,.731)*edge*(.413+.871*grid);
            em+=float3(.111,.093,.051)*gauss((a-.926)/.311)*(.229+.413*grid)*(.227+.73*smoothstep(.611,1.063,a));
            float bounce=gauss((24.*t-983.749)/.723)+.719*gauss((24.*t-986.431)/.839)+.219*gauss((24.*t-981.537)/1.07);
            em+=float3(1.417,1.221,.471)*bounce*(.331+.547*grid)*(.176+.914*topShadow)*(.263+.911*smoothstep(.271,1.167,1.-a));
            // 下框在玻璃前方，低角度能看见夹层内偏上一点的二次反射。光带在鼻梁折点向下包裹。
            float groove=smoothstep(.071,.29,a)*(1.-smoothstep(.991,1.111,a));
            float bias=.076+.059*groove+.019*grit+.033*gauss((a-.338)/.137);
            float height=h-low;
            float wire=gauss((height-bias)/.028)+.437*gauss((height-bias+.024)/.014);
            float gild=gauss((height-bias-.067)/.164);
            float foilTop=gauss((h-top+.129-.079*side)/.024);
            float post=gauss((a-.832-.094*(1.-h))/.023);
            float bridge=gauss((a-.317-.063*h)/.104);
            float core=gauss((angle+.241-.019*h)/.123);
            float3 gold=float3(1.283,1.091,.517);
            float dross=.571+.431*cover-.271*grit+.139*grid;
            em+=gold*dross*((.659*wire+.047*gild)*(.141+.931*groove)+.143*foilTop+.514*post);
            em+=gold*(.133*core+.081*bridge*wire)*dross*(.611+.539*grid)*(.231+.81*topShadow);
            em+=float3(.009,.007,.004)*(.331+.713*cover);
            em*=float3(.936,.919,.826)*(.826+.337*smoothstep(.147,.83,grid));
        }
        if(g.cue.x==11.){
            // 侧光扫过金属蜂窝时，遮光孔的底面低反射，冲压壁产生亮点，薄水层只画出窄边。
            float bevel=smoothstep(.319,.474,hex);
            float warmMesh=smoothstep(.431,.536,hex);
            float shellAngle=.591+.71*smoothstep(.049,.763,a);
            float filters=trans*(.661+.367*stain)*(1.-.461*grit);
            float glassRim=1.893*exp(-abs(low-h)*27.417)+.397*exp(-abs(top-h)*42.63)+.861*exp(-abs(a-1.262)*76.);
            float strength=(.013+.081*bevel+.193*warmMesh+.033*cellTint)*(.616+.447*cover)*shellAngle;
            float3 perforated=float3(1.786,1.471,.634)*strength*filters*(.741+.37*topShadow);
            float3 edgeShell=float3(2.319,2.136,1.136)*glassRim*(.53+.827*filters);
            em=em*float3(.061,.063,.073)+perforated+edgeShell;
            em+=float3(.217,.159,.041)*gauss((a-.331)*6.91)*(.341+.811*bevel)*topShadow;
            float occ=1.-smoothstep(.841,.927,a);
            float arch=gauss((a-.516)/.173)*gauss((h+.163)/.361);
            float seal=saturate(1.-abs(a-.877)*31.);
            em*=.023+.977*occ;
            em*=1.-.673*arch*(1.-.427*bevel);
            em+=float3(.311,.214,.091)*seal*(.414+.671*bevel);
        }
        paint=float3(.079,.058,.019)*(1.-grid*f*.52);
        rough=clamp(.191+.231*scuffed+.137*grind+.119*slash-.154*amount,.091,.681);
        metal=.081+.137*grit;
    }
    if(plate||m==Glass||m==Steel||m==Oxide||m==Dark){
        // 水膜厚度改变来自基底的散射，受光高光则由独立法线追踪。
        paint*=1.-.406*glint;
        rough*=1.-.316*glint;
    }
    float moisture=saturate(.073+.26*ground+.29*streaming+.27*gloss+.69*streaks+drop*close+.348*band-.29*salt);
    rough=clamp(rough+.069*salt+.073*(chips-.42)+.235*(grind-.49),.087,.77);
    moisture=mix(moisture,1.,glint);
    rough=mix(rough,.096,pools*.341);
    paint*=exp(-float3(.112,.072,.049)*flowMM);
    // 车削件按圆周取切线。装甲沿轧制和擦伤方向磨损，金属与油漆的光泽宽度不同。
    float3 brush=abs(fixed.x)<.871?float3(1.,.127,0.):float3(0.,.127,1.);
    if(m==Piston)brush=float3(-i.local.y,i.local.x,0.);
    if(i.bone==4||i.bone==1&&abs(fixed.y)<.81)
        brush=i.bone==1?float3(i.local.z,0,-i.local.x):float3(-i.local.y,i.local.x,0.);
    brush-=fixed*dot(fixed,brush);
    if(dot(brush,brush)<.0001)brush=cross(fixed,abs(fixed.y)<.87?float3(0,1,0):float3(1,0,0));
    float3 tangent=(bones[i.bone]*float4(normalize(brush),0)).xyz;
    float axial=m==Piston?.823:bare?.49:m==Oxide?.417:plate?.147+.377*exposed:.066;
    axial*=.67+.533*grind+.143*scrape;
    if(g.cue.x==11.){
        if(m==Glass){
            // 眉灯照亮内层蜂窝的金属边，回闪冷光透过前玻璃。
            float shine=gauss((t*24.-810.)/3.51);
            float h=hive(i.local.xy*9.596);
            em=em*float3(.961,.966,.831)+float3(.027,.031,.029)*(.251+.541*dirt)*(.187+.841*smoothstep(.379,.461,h));
            em+=float3(.267,.379,.557)*shine*(.316+.611*dirt);
        }
        if(i.bone==8&&i.local.x< -2.477&&plate){
            // 腕背挡水片上的旧喷号随压板斜面转动，字内的剥落与外壳共享同一层积盐。
            float2 q=float2((-i.local.y-.396)*1.716,(i.local.z-2.296)*1.311);
            q.x-=q.y*.197;
            q.y+=q.x*.077;
            float2 lineA=float2(clamp(q.x-.061*q.y,.0,.101),clamp(q.y,.0,.673));
            float ink=length(float2(q.x-.061*q.y,q.y)-lineA);
            float2 c=q-float2(.294,.0);
            ink=min(ink,length(c-float2(.0,clamp(c.y,.0,.647))));
            ink=min(ink,length(c-float2(clamp(c.x,.0,.321),.643)));
            ink=min(ink,length(c-float2(.321,clamp(c.y,.031,.641))));
            float2 u=q-float2(.833,.013);
            ink=min(ink,length(u-float2(clamp(u.x,.0,.487),.647)));
            ink=min(ink,length(u-float2(.487,clamp(u.y,.37,.647))));
            ink=min(ink,length(u-float2(clamp(u.x,.0,.487),.37)));
            ink=min(ink,length(u-float2(.0,clamp(u.y,.0,.209))));
            float2 v2=float2(.427,.249);
            ink=min(ink,length(u-v2*saturate(dot(u,v2)/dot(v2,v2))));
            float mask=(1.-smoothstep(.018,.053,ink+.024*(grind-.419)))*smoothstep(.219,.761,dirt*.633+worn*.367);
            paint=mix(paint,float3(.247,.293,.289),.821*mask);
            em+=float3(.139,.163,.177)*mask*(.731+1.417*gauss((t*24.-810.391)/2.961));
            rough+=mask*.094;
            metal*=1.-.573*mask;
        }
        if(i.bone==16&&(plate||m==Mark34)){
            // 肩顶的雾蓝旧漆覆盖编号。雨膜只在向外弯折的脊上连成一片，铸铁凹部仍吸光。
            float exposedBand=smoothstep(-.71,.996,i.local.x+.529*grind);
            float saltMask=smoothstep(.27,.713,.431*dirt+.419*grind+.15*worn);
            paint*=float3(.443,.523,.59)*(.619+.439*exposedBand+.34*saltMask);
            rough=clamp(rough+.044+.136*(1.-exposedBand)-.121*saltMask,.236,.749);
            metal=mix(metal,.769,.273);
        }
        if(i.bone==9&&m==Silver)paint*=.24;
        if(i.bone==8&&i.local.x< -2.637&&plate){
            // 雨流穿过肘甲上的修补漆。手腕转向海面时，迎光的外露钢条保留细窄的轮廓。
            float2 uv=float2(i.local.y,.926*i.local.z);
            float age=.491*fb(uv*float2(1.127,2.331)+.237*grind)+.326*fb(uv*3.171+worn*.153)+.183*dirt;
            float enamel=smoothstep(.341,.593,age);
            float3 tint=float3(.028,.077,.117)*(.267+1.643*enamel);
            paint=mix(paint,tint,.543+.319*grind);
            paint*=float3(.91,.946,.824)*(.426+.599*smoothstep(.391,.667,age));
            rough=clamp(rough+.181-.173*enamel,.236,.643);
            metal*=.711+.213*enamel;
        }
        if(i.bone==10){
            // 掌背粗铸层切断整条长反光。手指顶端的圆角和露出的铰轴独立承接探照灯。
            if(m==Blue||m==Dark||m==BluePlate)paint*=.863;
            rough=max(rough,.361+.251*grind);
            float yoke=smoothstep(1.31,2.196,-i.local.x)*smoothstep(1.194,2.381,i.local.z);
            if(m==Blue||m==Slate||m==BluePlate||m==Dark){
                float rub=smoothstep(.323,.666,.413*worn+.386*grind+.201*dirt);
                rough=mix(rough,.667+.133*rub,yoke);
                paint*=1.-yoke*(.13+.236*rub);
                rough=mix(rough,.514+.111*rub,yoke);
            }
            metal=mix(metal,.741,.486);
        }
        if(i.bone==11&&i.local.y< -1.61){
            paint*=.219;
            rough=max(rough,.497+.187*grind);
            metal=mix(metal,.781,.634);
        }
        if(i.bone>=24&&i.bone<36){
            // 指关节边缘局部抛光，压槽与轴盖保留不同粗糙度。刮痕和水珠共同截断长条反射。
            float rub=smoothstep(.391,.663,.354*dirt+.313*worn+.333*grind);
            float crown=smoothstep(.089,.521,-i.local.x+.217*rub);
            float nick=smoothstep(.769,.943,1.61*abs(i.local.y)+.176*rub);
            float breakUp=.01+.294*nick+.467*rub;
            metal=mix(metal,.913,.771);
            rough=clamp(.469+.148*worn-.243*breakUp-.049*crown,.194,.676);
            wet=normalize(wet*.701+dry*.299);
            paint*=float3(.537,.531,.46)+float3(.61,.593,.541)*breakUp;
            if(m==Oxide||m==Steel||m==Slate)rough=clamp(rough-.07,.161,.596);
            float sides=1.-smoothstep(.276,.443,abs(i.local.y));
            if(i.local.x>.034&&m!=Black){
                float recess=.361+.639*sides;
                paint*=1.-recess*.811;
                rough=max(rough,.459+.238*recess);
            }
            // 粗糙的端盖与运动的指背分开。指套迎光那条窄脊接到扫描灯的高光。
            float disc=smoothstep(.213,.379,abs(i.local.y))*(1.-smoothstep(.119,.491,abs(i.local.x)));
            rough=mix(rough,.716+.091*grind,disc);
            paint*=1.-disc*.861;
            float iron=fb(i.local.xy*float2(15.917,22.751)+i.local.z*float2(1.17,4.731));
            float strip=smoothstep(.416,.639,.473*iron+.249*worn+.278*rub);
            rough=mix(rough,.296+.197*grind+.147*strip,crown*.87);
            paint=mix(paint,float3(.063,.092,.107)*(.371+.591*rub-.167*strip),.317*crown);
            axial=clamp(axial+.141+.183*crown,.24,.687);
            if((i.bone-24)%3==2){
                // 最外面的耐磨压块有一层哑光氧化层，仅在边缘窄角度反光。
                float lid=smoothstep(.147,.491,i.local.z)*(1.-.491*nick)*(1.-.816*crown);
                rough=mix(rough,.691+.071*grind,lid);
                paint*=1.-.793*lid;
            }
        }
    }
    if(g.cue.x==13.){
        // 近侧轴承与面板用独立的表面粗糙度，受水的抛光边和沉进轴套的黑钢分开。
        if(i.bone==6||i.bone==8||i.bone==16){
            float cover=i.bone==16?.39:.204;
            if(!isLuminaire(m)){
                paint*=cover;
                metal=mix(metal,.89,.417);
                rough=clamp(rough+(i.bone==16?-.041:.124),.1,.87);
            }
        }
        // 右肩护套上的旧漆印记沿着铆接面排布。由底漆、银色压线和磨损后的蓝色回光共同显现。
        if(i.bone==16&&m==BluePlate&&i.local.z>4.713&&i.local.y<-.477){
            float2 aperture=i.local.xy/float2(1.076,.994)-float2(.459,-1.689);
            float2 uv=float2(.8156*aperture.x+.5786*aperture.y,-.5786*aperture.x+.8156*aperture.y);
            float2 stem=(uv-float2(-.416,.077))/float2(.296,.411);
            float outer=cornerBox(stem,float2(.661,1.),.247);
            float inner=cornerBox(stem,float2(.224,.671),.211);
            float mask=1.-smoothstep(-.039,.039,max(outer,-inner));
            float two=number(float2(.217-uv.x,uv.y-.29)/float2(.441,.204),5);
            float four=number((uv-float2(.217,-.127))/float2(.459,.214),4);
            float dust=smoothstep(.209,.627,.527*dirt+.211*streak+.212*worn);
            float old=max(mask,max(two,four))*(.491+.413*dust);
            float glint=gauss((24.*t-984.)/14.271);
            paint=mix(paint,float3(.243,.237,.207),old);
            rough=mix(rough,.51,old);
            em+=float3(.019,.021,.024)*old*(.027+.144*glint+1.276*glint*g.sun.w);
        }
        if(i.bone==1&&m!=Glass&&!isLuminaire(m)){
            // 面镜下方的金属折面接受海面反光，黑色格栅嵌在斜甲下，不跟随外壳变亮。
            float chin=gauss(length((i.local-float3(-.36,-1.624,3.616))*float3(.684,1.631,1.137)));
            float lid=gauss(length((i.local-float3(-.497,1.961,2.774))*float3(1.57,1.313,2.)));
            float armor=plate?1.:m==Black?.007:.079;
            float sky=dot(n,normalize(float3(-.081,.217,.986)));
            em+=float3(.0061,.0093,.0144)*chin*armor*(.161+.841*saturate(sky))*(.671+.671*streak);
            paint*=1.+armor*chin*.914;
            if(m==Red&&i.local.y>1.11){
                em+=float3(.79,.061,.007)*lid;
                paint*=float3(1.63,.911,.531);
            }
            if(m==Blue&&lid>.023){
                metal=.767;
                rough=clamp(rough-.119*lid,.13,.591);
            }
        }
        if(i.bone==0&&badge){
            float2 q=i.decal;
            float inside=step(0.,min(q.x,q.y))*step(max(q.x,q.y),1.);
            float4 crest=atlas.sample(linearEdge,float2(1.-q.x,.5+.5*q.y));
            float aged=inside*crest.w*(.24+.587*streak+.127*worn);
            paint*=1.+aged*float3(.417,.416,.311);
            em+=aged*crest.xyz*crest.xyz*float3(.014,.019,.014);
        }
        if(i.bone==0&&plate){
            // 装甲弧面上的薄水膜比迎风的肩罩平滑。紧固件处仍保留切开的亮边。
            float panel=smoothstep(5.1,7.14,i.local.z)*(1.-smoothstep(3.913,5.296,i.local.y));
            wet=normalize(mix(wet,n,panel*(.557-.331*glint)));
            paint=mix(paint,float3(.039,.078,.116)*(.261+.784*grind),panel*.461);
            rough=mix(rough,.384+.036*grind,panel*.491);
        }
        if(m==Hot||m==Fire){
            float2 q=i.local.xy+float2(0.,i.bone==0?.614:0.);
            float tinge=fb(q*3.413+float2(t*.471,t*.673));
            float broad=gauss((length(q)-1.917)*1.117)*smoothstep(-.611,1.17,q.y);
            float heat=(.514+.727*tinge)*broad;
            em=em*float3(1.731,.421,.153)+float3(7.393,.613,.009)*heat;
        }
        if(i.bone==0&&i.local.x< -7.57&&i.local.x> -10.61&&i.local.y>4.717&&i.local.z>3.61&&i.local.z<5.847&&!isLuminaire(m)){
            float q=gauss(length((i.local-float3(-9.164,5.281,4.817))*float3(.694,1.23,1.37)));
            paint*=1.-.819*q;
            rough=mix(rough,.594+.236*streak,q);
            metal=mix(metal,.677,q);
        }
        if(i.bone==0&&(m==Oxide||m==Steel||m==Black)&&i.local.z>7.991&&i.local.z<9.317){
            float2 q=i.local.xy+float2(0.,.614);
            float warm=gauss((length(q)-2.036)*2.01)*smoothstep(.031,1.331,q.y);
            em+=float3(.731,.027,.0001)*warm*(.336+.781*grind);
        }
    }
    if(g.cue.x==8.&&(i.bone==14||i.bone==15)){
        // 贴水望向胫甲，漆面上的流痕将灯组拉成多条碎光。
        float runoff=fb(float2(i.local.z+.391*i.local.x,i.local.y*.211)*3.67+.317*streak);
        paint*=float3(.61,1.094,1.61)*(.613+.746*runoff);
        rough=clamp(rough+.073+.19*(runoff-.457),.116,.711);
    }
    if(g.cue.x==8.&&i.bone==69&&m==Silver){
        // 海水冲刷的外闸肋板在宽光源照射下呈现破碎高光，远处板缝保留暗部。
        rough=max(rough,.446+.131*grind);
        paint*=.374;
        metal=.731;
    }
    if(g.cue.x==7.){
        // 栈桥下表面积盐，弧梁底部缺少天空反光。风雨冲刷过的顶板仍保留短亮边。
        if(i.bone==71&&m==Concrete){
            float wash=fb(i.local.zy*float2(2.771,.127)+.117*worn);
            float layer=smoothstep(-8.49,-1.011,i.local.y-119.71);
            paint*=mix(.339,.733,layer)*(.181+1.313*wash);
            rough=max(rough,.347+.36*wash);
        }
        if(m==Glass)em=em*float3(1.617,1.613,1.264)+float3(.517,.391,.067)*(.517+.419*dirt);
        if(m==Fire||m==Hot){
            float center=i.bone==4?.514:1.;
            em*=float3(1.973,1.074,.17)*center;
        }
        if(i.bone==39||i.bone==69)paint*=.67+.711*fb(i.local.xy*float2(1.336,.261));
    }
    if(g.cue.x==6.){
        // 装甲在出海方向几乎没有正面照明，紧接着的闪电从崖壁背侧照透浪雾。
        // 门框按钢带的朝向积下盐霜与冲刷斑痕，淋湿的高处和受遮挡的低处光泽不同。
        if((i.bone==39||i.bone==55)&&(m==CastIron||m==Enamel||m==Concrete||m==PortalWall)){
            float2 uv=float2(i.local.x+.36*i.local.z,i.local.y);
            float stain=.437*fb(uv*float2(1.981,.217)+.439*streak)+.237*fb(uv*1.39+.267*worn)+.336*fb(uv*float2(.531,.297));
            float steel=smoothstep(.457,.631,stain);
            float2 lap=fract(uv*float2(1.381,.746)+float2(.144*floor(uv.y*.746),0.));
            float cut=1.-smoothstep(.013,.041,min(lap.x,lap.y));
            float leak=.437*fb(uv*float2(4.91,.179))+.561*worn;
            metal=mix(metal,.813,.47*steel);
            rough=clamp(rough+.431*(.47-steel)+.119*streak,.119,.746);
            paint*=((i.bone==39&&m==CastIron?.223:.349)+.263*leak+1.31*steel)*(1.-cut*.49);
            paint*=1.-.473*smoothstep(.414,.637,leak);
            paint+=float3(.049,.029,.013)*smoothstep(.596,.699,stain)*smoothstep(.391,.661,dirt);
            if(i.bone==55&&m==Concrete){
                float dry=smoothstep(48.,94.,i.local.y);
                rough=clamp(.237+.076*streak+.051*dirt,.216,.463);
                metal=.336;
                paint=mix(paint,float3(.299,.297,.249)*(.817+.29*leak),.63*dry+.16);
                paint*=1.02+dry;
            }
        }
        if(i.bone==72){
            rough=clamp(.131+.346*worn+.176*dirt,.221,.661);
            paint*=float3(.517,.384,.291);
            if(m==Steel||m==Oxide)metal*=.671;
        }
        if(m==Glass)em=em*float3(1.497,2.166,1.401)+float3(.829,.497,.041)*(.731+.28*dirt);
        if(m==Fire||m==Hot)em*=float3(2.618,2.064,.43)*(i.bone==4?.271:1.);
    }
    if(g.cue.x==5.){
        // 下摆的圆形锁座和排气楔块表面氧化较少，边角露出细的亮边。
        if(i.bone==0&&i.local.x< -4.39&&i.local.y>4.831&&i.local.y<6.148&&i.local.z>5.421&&m==Oxide){
            paint=mix(paint,float3(.143,.118,.084),.74);
            rough=clamp(rough*.84+.119,.271,.533);
        }
        // 室内收小导航灯亮度。金属夹框和受热的灯杯在不同入射角下露出高反光边缘。
        if(i.bone==65&&i.local.y>11.391&&i.local.z>.521){
            if(m==Silver||m==Brass)em=float3(1.137,.676,.337)*(.229+.811*worn)*(.431+.834*smoothstep(.086,.417,fract(i.local.x*1.617)));
            if(m==Red&&i.local.x<9.09)em+=float3(.237,.137,.059)*(.717+.281*worn);
            if(m==Red)em+=float3(.43,.026,.014)*smoothstep(9.09,9.92,i.local.x);
            if(m==BluePlate)em+=float3(.176,.201,.259)*smoothstep(11.309,11.974,i.local.x)*smoothstep(14.131,14.763,i.local.y)*(.341+.816*streak);
        }
        if(m==Hot||m==Fire)em*=.077;
        if(i.bone==0&&badge){
            float2 uv=i.decal;
            float4 pigment=atlas.sample(linearEdge,float2(1.-uv.x,.5+.5*uv.y));
            float ink=step(0.,min(uv.x,uv.y))*step(max(uv.x,uv.y),1.)*pigment.w*(1.-.876*wear);
            paint=mix(paint,pigment.xyz*pigment.xyz*float3(.966,.437,.314)*(.383+.687*streak),ink*.79);
            metal=mix(saturate(metal+.237),.24,ink);
            rough=mix(rough,.451+.139*grind,ink);
        }
        if(i.bone==0&&i.local.x>-.48&&i.local.x<.38&&i.local.z>7.041&&plate)paint*=.71;
        if(i.bone==65&&m==Steel&&i.local.x>10.54&&i.local.y>13.87&&i.local.z>.41){
            float cover=smoothstep(11.076,12.373,i.local.x);
            em+=float3(.916,.774,.491)*(.129+.187*cover*float(i.local.y>14.792))*(.613+.691*streak);
        }
        if(i.bone==0&&badge&&i.decal.x>0.&&i.decal.x<1.&&i.decal.y>0.&&i.decal.y<1.){
            float rising=gauss((t*24.-440.47)/9.821);
            float stain=smoothstep(.276,.717,.541*dirt+.179*streak+.276*grind);
            float ink=atlas.sample(linearEdge,float2(1.-i.decal.x,.5+.5*i.decal.y)).w;
            paint*=mix(1.,.161+1.414*rising+.113*stain,ink);
            // 老化色漆在凹凸处掉色，金属与油墨层的高光宽度不同。
            float wornInk=smoothstep(.391,.696,.383*grind+.311*chips+.323*dirt+.324*i.edge);
            float redInk=smoothstep(.091,.333,paint.x-max(paint.y,paint.z));
            paint*=mix(float3(1.),float3(.873,.357,.296)*(.72+.36*stain),redInk*ink);
            paint=mix(paint,float3(.031,.041,.052)*(.476+1.167*streak),wornInk*ink*.43);
            rough=max(rough,.461+.244*stain);
            metal=mix(metal,.653+.179*stain,.334*ink*redInk);
        }
        if(i.bone==63&&i.local.y>94.76&&i.local.x>31.17&&i.local.z>4.13&&m==Steel){
            paint*=.096;
            rough=.531;
        }
        if(i.bone==1&&i.local.y>1.386&&i.local.z>1.877&&abs(i.local.x)<.584&&m!=Glass){
            // 额灯两侧的折边有亮度，向后退的钢板依旧处在吸光区。
            float lip=smoothstep(.07,.21,abs(i.local.x))*(1.-smoothstep(.29,.571,abs(i.local.x)));
            float cap=smoothstep(1.917,2.717,i.local.y);
            if(plate||m==Steel||m==Slate||m==Red){
                rough=mix(rough,.143+.198*streak,.891*lip);
                paint+=float3(.317,.303,.247)*lip*(.361+.716*cap)*(.113+.831*grind);
            }
        }
        if(i.bone==0&&abs(i.local.x)<.931&&i.local.y>3.257&&i.local.y<6.317&&i.local.z>6.117&&m==Red){
            paint=mix(paint,float3(.473,.009,.016),.531+.441*streak);
            metal*=.316;
            rough=max(rough,.392);
        }
        if(i.bone==0&&i.local.x< -1.1&&i.local.y>8.03&&m==Brass)em*=.043;
        if(i.bone==1&&i.local.x< -1.876&&i.local.y<.714&&m!=Glass){
            float wash=smoothstep(.431,.74,.451*worn+.376*streak+.179*grind);
            paint*=.616+1.317*wash;
            rough=clamp(rough+.271*(wash-.413),.117,.779);
        }
        if(i.bone==1&&m==Glass){
            float arc=abs(atan2(i.local.x/.861,i.local.z/.914-.193))/.912;
            float heat=gauss((arc-.909)*6.1);
            float stripe=smoothstep(.023,.216,i.local.y);
            em*=float3(1.27,1.167,1.033)*(.704+.172*heat+.113*stripe);
            em+=float3(.091,.027,.006)*heat*(.41+.49*dirt);
            float tip=smoothstep(1.847,2.411,abs(i.local.x));
            rough=mix(rough,.493+.181*dust,tip);
        }
        if(i.bone==1&&i.local.y>2.511&&abs(i.local.x)<.491&&m==Slate){
            float crest=smoothstep(2.511,2.891,i.local.y);
            paint*=1.-.904*crest;rough=mix(rough,.657,crest);
        }
        if(i.bone==1&&i.local.y>1.11&&abs(i.local.x)>1.19&&i.local.z>.564&&i.local.y<2.04){
            // 进风口内壁经过发黑处理，只有上缘接住吊顶的工灯。
            if(m==Black||m==Rubber||m==Dark){
                metal=.841;paint*=.121;rough=.561+.173*grind;
            }
        }
        if(i.bone==1&&m==Red&&i.local.y<.23){
            float stain=smoothstep(.426,.611,.291*dirt+.446*worn+.277*streak);
            paint*=.217+.836*stain;
            rough=max(rough,.579);
        }
        if(i.bone==1&&i.local.y<.231&&m!=Glass&&abs(i.local.x)>1.06){
            // 颧部的红色识别线在旧漆斑块的边沿磨穿，横向露出修补过的氧化钢。
            float stripe=fb(p2*float2(4.146,27.376)+float2(.19,.461)*(1.321*dirt+.73*streak));
            float mottled=fb(p2*float2(7.26,4.14)+.59*stripe);
            float iron=smoothstep(.359,.644,.397*mottled+.39*stripe+.213*grains);
            float scuff=smoothstep(.361,.621,.441*stripe+.331*mottled+.228*grind+.086*i.edge);
            float clean=smoothstep(.419,.687,.413*dirt+.377*chips+.21*stripe);
            float oxidized=smoothstep(-1.83,-1.31,i.local.y)*(1.-smoothstep(-.64,-.038,i.local.y))*smoothstep(1.06,1.88,abs(i.local.x));
            if(m==Red){
                float3 color=float3(.234,.011,.013)*(.417+1.217*grind);
                float chip=saturate(.154*serviceAge+.337*iron+.594*wear+.296*clean);
                paint=mix(color,float3(.069,.051,.039)*(.116+1.324*stripe),chip);
                metal=mix(.177,.853,chip);
                rough=.396+.183*grind;
            }else if(plate){
                float3 color=mix(float3(.064,.051,.047),float3(.197,.141,.117),iron)*(.47+.931*stripe);
                paint=mix(paint,color,oxidized*(.311+.607*scuff));
                rough=clamp(rough+oxidized*(.191-.269*scuff),.144,.663);
                metal=saturate(metal+.391*oxidized*scuff);
            }
        }
        if(m==Red&&i.bone==1&&i.local.y>.4)paint*=.096;
        // 吊车冷光掠过胸甲时，装甲漆的磨蚀集中在焊缝和结构折角，中央保留大面积露钢的蓝色反射。
        if(i.bone==0&&i.local.z>4.93&&plate){
            float central=smoothstep(-5.336,-.611,i.local.x)*(1.-smoothstep(1.77,4.86,i.local.x));
            float clear=smoothstep(3.417,6.031,i.local.y);
            float patch=smoothstep(.26,.811,.341*grind+.447*streak+.212*worn);
            paint*=mix(float3(.876,.856,.964),float3(1.24,1.283,1.256)*(.918+.217*patch),central);
            rough=mix(rough,.259+.194*patch,.487*central+.237*clear);
            if(i.local.x< -5.236&&i.local.y>5.411)paint*=.881;
        }
        if(m==Brass&&i.bone==0&&i.local.z<0.&&i.local.y>9.)paint*=.123;
    }
    if(g.cue.x==4.){
        // 门楣遮住左腹大部分顶光，只让冷光落在弧面边缘和几排铆钉上。
        if(i.bone==73&&i.local.z>9.081){
            // 炉外氧化表面把上方溢色压成很窄的铜红反光。
            float edge=smoothstep(9.734,10.04,i.local.z);
            float warm=.101+.672*smoothstep(-1.166,1.984,i.local.y);
            if(m==Steel)em+=float3(.237,.167,.109)*edge*(.083+.119*grind);
            if(m==Oxide||m==Dark)em+=float3(.043,.005,.001)*warm*(.36+.714*dirt);
            metal=clamp(metal+.117,.631,.91);
            rough=clamp(.164+.089*grind+.146*streak,.151,.441);
        }
        if(i.bone==2&&m==Oxide)paint*=.147;
        if(i.bone==2&&i.local.x<-.376){
            paint*=mix(float3(.463,.481,.641),float3(.834,.863,.891),smoothstep(.29,.811,grind));
            rough=clamp(rough+.063,.243,.719);
        }
        if(i.bone==1&&i.local.y>.14&&i.local.z>1.061&&m!=Glass){
            paint*=float3(.697,.696,.661);
            rough=clamp(rough+.086,.217,.666);
        }
        if(i.bone==65&&(m==Steel||m==Silver||m==Brass)&&i.local.y>11.464&&i.local.z>.373)
            em+=float3(.666,.367,.197)*(.024+.853*smoothstep(10.41,13.99,i.local.y))*(.514+.821*grind);
        if(i.bone==0&&i.local.y<3.016&&i.local.y> -4.19&&i.local.z>7.083&&m!=Fire&&m!=Hot&&length(i.local.xy+float2(0,.614))<4.){
            metal*=.893;
            paint*=.511;
            rough=clamp(rough+.116,.311,.719);
        }
        if(i.bone==2&&i.local.x<-.91&&plate){
            paint*=.439;
            rough=clamp(.29+.411*worn,.251,.69);
            metal=mix(metal,.67,.336);
        }
        if(i.bone==0&&i.local.y< -2.197&&i.local.x< -4.891&&i.local.z>5.167){
            paint=mix(paint,float3(.019,.027,.033),.817);
            metal=.731;
            rough=.339+.263*grind;
        }
        if(i.bone==0&&m==Steel&&i.local.x>4.13&&i.local.z>3.07){
            paint*=.37;
            rough=clamp(rough+.211,.25,.73);
        }
        if(m==Hot||m==Fire){
            em*=float3(.907,1.05,.167);
            if(i.bone==0)em+=float3(.414,.023,.002)*(m==Fire?.07:.411);
        }
        if(m==CastIron&&(i.bone==39||i.bone==55))metal*=.71;
        if((i.bone==39||i.bone==55)&&(m==PortalWall||m==CastIron||m==Black)){
            // 迎风面从铆接的竖井向外流挂。海盐结壳、深色磨痕与湿膜密度分开。
            float2 uv=i.local.xy;
            float corrosion=.61*fb(uv*float2(1.97,.291)+.381*streak)+.39*fb(uv*2.896+grind*.276);
            float wash=smoothstep(.31,.671,corrosion);
            float scouring=.43*wash+.271*grind+.27*dirt;
            float oil=smoothstep(.387,.616,scouring);
            float3 tone=m==CastIron?float3(.064,.139,.227):m==Black?float3(.061,.091,.127):float3(.079,.086,.096);
            paint=mix(paint,tone,.671)*(.211+.737*oil+.711*wash+.141*grind);
            rough=clamp(rough+.079-.37*wash+.187*(grind-.46),.156,.751);
            metal*=.731;
        }
        if(i.bone==0&&m==Graphic)paint*=.016;
        if(i.bone==1&&m==Red&&i.local.y>.42)paint=float3(.67,.021,.041)*(.776+.336*dirt);
        if(i.bone==2&&abs(i.local.x)<1.17&&i.local.z>6.7)paint*=.29;
        if(i.bone==2&&plate){
            float scale=skyNoise(i.local*float3(4.417,7.32,4.157)+streak*.664,tex);
            float wear=smoothstep(.413,.672,.611*scale+.389*grind);
            paint=mix(paint,float3(.261,.269,.244),wear*.661);
            metal=.497+.469*wear;
            rough=clamp(rough-.119*wear,.096,.571);
        }
        if((i.bone==0||i.bone==1)&&m==Red)paint*=1.426;
    }
    float coverage=saturate(.027+.74*moisture+.282*glint-.17*salt)*(.141+.859*g.weather.x);
    if(m==Rubber||m==Tire)coverage*=.51;
    coverage*=1.-.237*serviceAge*(1.-glint);
    // 压花护指上只有真实贴附的液滴会形成亮点，流动薄膜被涂层沟槽分开。
    if(i.bone>=24&&i.bone<=35){
        float gap=smoothstep(.021,.263,abs(i.local.y));
        coverage*=mix(.017+.026*gap,.416,glint);
        if(m==Dark){
            rough=max(rough,.647+.129*grind);
            paint*=.487;
        }
    }
    if((i.bone>=24&&i.bone<55&&i.bone!=39)||i.bone==10||i.bone==11)coverage*=.279+.713*glint;
    if(g.cue.x==11.&&i.bone==11&&i.local.y< -1.61)coverage*=.067;
    if(g.cue.x==11.&&i.bone==10)coverage*=.061+.213*glint;
    if(g.cue.x==14.){
        // 背风面的轴套在肩檐下，以粗铸铁和消光旧漆为主。切削露出的钢边留一道窄高光。
        if(i.bone==17&&i.local.z<-.61){
            float r=length(i.local.xy+float2(.438,.133));
            float under=(1.-smoothstep(1.96,2.46,r))*(1.-smoothstep(4.54,4.91,-i.local.z));
            float scuff=smoothstep(.41,.74,.51*grind+.23*streak+.343*gloss);
            float bare=(m==Steel?.38:m==Oxide?.73:1.)*under;
            float stay=(1.-smoothstep(-2.41,-1.23,i.local.x))*(1.-smoothstep(2.74,3.71,-i.local.z));
            float sheltered=max(stay,bare);
            paint*=1.-(.797-.151*scuff)*sheltered;
            rough=mix(rough,.574+.121*grind-.119*scuff,sheltered);
            coverage*=1.-sheltered*(.882-.116*glint);
            wet=normalize(mix(wet,dry,.317*sheltered));
        }
        // 伸缩件压在内肩背光处，缸筒贴着挡水圈。保留细机加工纹，不让反光连成白条。
        if(i.bone==74||i.bone==75){
            float scored=skyNoise(i.local*float3(4.83,5.19,27.43),tex);
            float edge=m==Oxide?.74:.09;
            rough=mix(.538+.137*scored,.314+.153*scored,edge);
            coverage*=.053+.219*edge+.117*glint;
            paint*=.173+.173*streak+.271*edge;
            wet=normalize(mix(wet,dry,.537));
        }
        // 上臂识别带随底漆侵蚀，保留擦痕中不连续的白漆和水珠反射。
        if(i.bone==7&&m==White&&i.local.z<.41){
            float aged=smoothstep(.346,.764,.49*grind+.36*streak+.261*worn);
            paint=mix(pal(Blue)*.971,paint*.541,aged);
            rough=clamp(rough+.117*aged,.217,.68);
            coverage*=.44+.317*glint;
        }
        if(i.bone==8&&m==NavG)em*=31.217;
        if(m==NavG||m==NavR){
            if(i.bone==1||i.bone==0||i.bone==64||i.bone==65)em*=.011;
        }
        if(i.bone==8&&m==Red){
            float flare=gauss((t*24.-1088.61)/8.44)+gauss((t*24.-1139.41)/9.416);
            float rim=gauss((i.local.z-4.134)/.681);
            em+=float3(.261,.029,.013)*rim*(.117+.769*flare)*(.377+.871*grind);
        }
        if(i.bone==10&&m==Sensor){
            float wrist=smoothstep(1087.,1106.,24.*t)*(1.-smoothstep(1139.,1157.,24.*t));
            em*=float3(.061,.043,.031)*(.003+1.573*wrist);
        }
        // 肘套背侧反射的主要是被机体挡住的海天线。沟沿的镀层高光窄，板中部更粗糙。
        if(i.bone==8){
            float gap=smoothstep(2.141,3.067,-i.local.z);
            float cut=smoothstep(.371,.746,.571*grind+.314*streak+.173*gloss);
            float rim=gap*(.67+.214*cut);
            rough=mix(rough,.351+.281*cut,rim);
            coverage*=1.-.634*rim;
            paint*=1.-(.771-.431*cut)*gap;
            if(m==Red){
                paint*=1.617;
                em+=float3(.148,.017,.011)*(.17+.983*cut)*(.647+.713*g.sun.w);
            }
        }
    }
    if(g.cue.x==11.){
        if(i.bone>=24&&i.bone<36){
            float wetGate=smoothstep(.297,.873,.317*streak+.417*moisture+.391*glint);
            float exposed=smoothstep(.073,.43,-i.local.x);
            float side=smoothstep(.214,.39,abs(i.local.y))*(1.-exposed);
            float wornTip=skyNoise(i.local*float3(3.73,7.21,4.413),tex);
            float bare=smoothstep(.469,.671,.511*grind+.389*wornTip+.22*streak);
            coverage=coverage*(.114+.419*exposed)*(.193+.917*bare)+.066*wetGate*(.213+.787*exposed);
            rough+=.037+.116*side;
            metal*=1.-.417*side;
            wet=normalize(mix(wet,dry,.279+.331*side));
            paint*=.391+.657*bare;
        }
        if(i.bone==8){
            float panel=smoothstep(2.41,3.351,-i.local.x)*(1.-smoothstep(.591,2.971,i.local.z));
            float trough=gauss((i.local.z-.424)/.317);
            float joint=skyNoise(i.local*float3(1.73,1.21,4.136),tex);
            float aged=smoothstep(.316,.692,.613*grind+.416*joint);
            float bare=smoothstep(.479,.913,.411*worn+.277*grind+.417*streak);
            float rear=1.-smoothstep(-1.661,-.441,i.local.z);
            paint=mix(paint,float3(.019,.051,.071)*(.577+.713*aged+.416*bare),.614*panel);
            rough=mix(rough,.386+.117*aged-.123*trough,panel*.417);
            wet=normalize(mix(wet,dry,.331*panel));
            coverage*=1.-.351*panel-.246*rear;
            rough=clamp(rough+.133*panel-.176*bare*trough,.237,.726);
            float cut=smoothstep(.317,.71,.327*grind+.481*joint+.272*bare);
            paint*=.411+cut*1.217;
        }
        if(i.bone==16){
            float stripe=gauss((i.local.x+1.631)/1.436);
            float flange=gauss((i.local.y+.664)/.36);
            paint*=float3(.783,.859,.943);
            rough=mix(rough,.593-.087*stripe+.077*flange,.73);
            coverage*=.476-.159*flange;
            wet=normalize(mix(wet,dry,.361));
        }
        if(i.bone>=24&&i.bone<36){
            float side=smoothstep(.276,.537,abs(i.local.y));
            float bare=smoothstep(.493,.791,.517*grind+.417*worn+.191*streak);
            paint*=1.-.571*side;
            rough=mix(rough,.379+.113*streak-.19*bare,side);
            coverage*=1.-.557*side;
        }
        if(i.bone==10){
            float top=smoothstep(1.313,1.941,-i.local.x)*smoothstep(1.11,2.317,i.local.z);
            paint*=1.-.476*top;
            rough=max(rough,.416+.111*top+.131*grind);
            coverage*=1.-.627*top;
            float rails=smoothstep(.931,1.41,-i.local.x)*smoothstep(.731,1.417,i.local.z);
            coverage*=1.-.597*rails;
            rough+=.111*rails;
        }
        if(i.bone>=24&&i.bone<36){
            float outside=smoothstep(.271,.58,-i.local.x);
            float joint=1.-smoothstep(.071,.166,abs(i.local.z));
            float ring=gauss((length(i.local.xz)-.281)/.131)*smoothstep(.24,.367,abs(i.local.y));
            float wetness=skyNoise(i.local*float3(17.17,6.91,9.311),tex);
            float pearl=smoothstep(.433,.74,.711*wetness+.361*grind);
            float cap=smoothstep(.147,.411,-i.local.x);
            float drop=smoothstep(.411,.73,.776*pearl+.267*worn);
            rough=mix(rough,.324+.117*wetness-.139*drop,.771*cap);
            coverage*=1.-.771*ring;
            paint*=1.-.477*ring-.239*joint;
            paint+=float3(.027,.039,.051)*outside*pearl*(1.-ring);
            coverage+=.177*outside*drop;
            rough=mix(rough,.391+.251*wetness,cap*.861);
            coverage*=.61+.241*pearl;
            float plateMist=skyNoise(i.local*float3(12.93,6.71,17.31),tex);
            paint*=.347+.771*plateMist;
            coverage*=.116+.771*smoothstep(.393,.619,plateMist);
            // 开掌时刻，四道纵向防滑筋分几段转出主光。铰链外侧的机油仅照出低亮的细边。
            float sidewall=smoothstep(.136,.351,abs(i.local.y));
            float belt=gauss((i.local.z-.399)/.631);
            float lightRim=gauss((i.local.x+.167)/.127);
            float scuff=skyNoise(i.local*float3(11.6,6.1,7.14),tex);
            float3 steelTone=float3(.036,.063,.076)*(.39+.93*scuff);
            paint=mix(paint,steelTone,.47*sidewall*belt);
            rough=mix(rough,.477-.197*lightRim+.051*scuff,.751*sidewall*belt);
            coverage+=sidewall*belt*(.071+.217*lightRim)*(.17+1.047*scuff);
            // 指套侧壁贴着盐水，只有紧靠轴圈的切削线保留亮点。正对机位的压块用耐磨深漆封住。
            if((i.bone-24)%3==2){
                float closed=smoothstep(.161,.316,abs(i.local.y));
                float lockFace=smoothstep(.611,.911,i.local.z);
                float outsideFace=smoothstep(.044,.216,-i.local.x);
                float mask=saturate(.287+.416*outsideFace+.46*lockFace+.317*closed);
                float wetRim=gauss((i.local.x+.196)/.041)*closed;
                coverage*=1.-(.879-.571*wetRim)*mask;
                rough=mix(rough,.627+.093*wetness-.257*wetRim,mask);
                paint*=1.-(.717-.217*wetRim)*mask;
                dry=normalize(mix(dry,n,.16*mask));
                // 圆盖脊线上的水膜与压垫分开着色。风把水推到两条侧脊，窄边反射随指节转动出现。
                float capArc=smoothstep(.291,.401,-i.local.x)*smoothstep(-.21,.11,i.local.z);
                float seams=gauss((abs(i.local.y)-.246)/.051)*capArc;
                float fleck=skyNoise(i.local*float3(33.,13.,7.),tex);
                float base=skyNoise(i.local*float3(9.,6.1,5.6)+float(i.bone)*.371,tex);
                float pattern=.647*base+.353*fleck;
                float wear=gauss((i.local.y-.171)/.047)*smoothstep(.173,.481,i.local.z);
                float film=capArc*(.046+.513*smoothstep(.467,.671,pattern))+.31*seams+.316*wear;
                wet=normalize(mix(wet,n,.57*capArc));
                dry=normalize(mix(dry,n,.377*capArc));
                rough=mix(rough,.27+.149*(1.-fleck)-.121*wear,saturate(.917*capArc+.071*seams));
                coverage=mix(coverage,.679,saturate(film));
                paint=mix(paint,float3(.027,.043,.051)*(.373+.641*fleck),.911*capArc);
                // 水在纵向沟内连成短珠，背风的指背保留近黑漆层，在轴盖两侧刻出湿亮细线。
                float rivet=gauss((abs(i.local.y)-.281)/.027)*smoothstep(.187,.326,-i.local.x);
                float gutter=gauss((i.local.y+.206)/.041)*smoothstep(.247,.43,-i.local.x);
                float along=skyNoise(i.local*float3(4.117,19.371,4.61)+float(i.bone)*.576,tex);
                float flow=smoothstep(.391,.61,.611*along+.389*pattern);
                float hairline=(.971*rivet+.619*gutter)*(.117+.891*flow);
                float coarse=capArc*(1.-.671*hairline)*(.437+.563*(1.-flow));
                coverage=mix(coverage,.069,.947*coarse);
                wet=normalize(mix(wet,dry,.371*coarse));
                rough=mix(rough,.481,.816*coarse);
                paint*=1.-.543*coarse;
                coverage=mix(coverage,.979,saturate(hairline));
                rough=mix(rough,.116,saturate(hairline));
            }
        }
        if(i.bone==16)coverage*=.39+.357*glint;
        if(i.bone==8){
            float ridge=gauss((i.local.z-.967)/.613)*smoothstep(.871,2.731,-i.local.x);
            float salt=skyNoise(i.local*float3(6.317,1.363,5.901),tex);
            float ship=skyNoise(i.local*11.72+salt*.36,tex);
            float line=smoothstep(.377,.731,.671*salt+.511*ship);
            float scar=smoothstep(.371,.639,.441*salt+.427*ship+.147*grind);
            paint=mix(paint,paint*(.331+.937*scar),ridge);
            rough=mix(rough,.277+.384*scar,ridge*.761);
            // 湿横梁上相邻的防滑脊受磨损程度不同。亮边沿水线断开，端部保留高光。
            coverage*=mix(.511+.199*glint+.339*grind,.213+.481*line,ridge);
            float gate=smoothstep(.617,1.011,i.local.z)*smoothstep(2.317,3.631,-i.local.x);
            float cap=smoothstep(-2.19,-.981,i.local.y);
            float3 spat=float3(.021,.069,.102)*(.324+1.231*scar+.417*grind);
            if(m==BluePlate||m==Blue)paint=mix(paint,spat,gate*.731);
            rough=mix(rough,.331+.153*grind+.079*scar,gate*.733);
            coverage+=gate*(.047+.073*salt+.111*cap);
            wet=normalize(mix(wet,dry,.371*ridge));
            // 掌根的宽面保留积水，横向承力槽的边上先干。宽面上只让贯穿裂纹附近的水流改变法线。
            float plateFace=smoothstep(1.037,2.616,-i.local.x)*(1.-.671*ridge);
            float flat=plateFace*(.716+.213*scar);
            wet=normalize(mix(wet,n,flat*.649));
            dry=normalize(mix(dry,n,flat*.467));
            rough=clamp(rough+.061*plateFace-.096*ridge,.221,.743);
            coverage*=1.-.263*plateFace;
            // 顺着上方的承力槽分开漆面和露钢。切过板面的反光随排水间断，板腹仍有散射的冷光。
            float edge=gauss((i.local.z-1.174-.043*i.local.y)/.377);
            float band=gauss((i.local.z-.914)/.714)*smoothstep(1.137,2.771,-i.local.x);
            float patch=skyNoise(i.local*float3(4.61,.776,2.337)+float3(-1.147,.093,.311),tex);
            float patching=smoothstep(.316,.764,patch*.677+salt*.323);
            rough=mix(rough,.391+.137*patching-.084*edge,.626*band);
            coverage*=1.-.631*band;
            if(m==Blue||m==BluePlate||m==Slate){
                float3 blue=float3(.014,.031,.046)*(.434+.671*patching+.461*scar);
                paint=mix(paint,blue,.61*band);
            }
            wet=normalize(mix(wet,n,band*.453));
            dry=normalize(mix(dry,n,band*.416));
            // 样片近景可见的旧黄漆压印位于靠腕的检修板。使用指向胸腔的局部坐标，回闪时只从漆面反射出颜色。
            if(m==BluePlate&&i.local.x< -3.367){
                float2 symbol=float2((-i.local.y-5.766+.097*i.local.z)/.202,(i.local.z+.037)/.173);
                float bevel=abs(symbol.y);
                float stripe=smoothstep(.443,.594,bevel)*(1.-smoothstep(.71,1.,bevel));
                float block=1.-smoothstep(.837,.991,abs(symbol.x)+.251*bevel);
                float wedge=1.-smoothstep(.213,.393,abs(symbol.x-.21)+.163*bevel);
                float middle=(1.-smoothstep(.127,.241,abs(symbol.y)))*(1.-smoothstep(.731,.927,abs(symbol.x)));
                float shade=saturate(middle+block*stripe+wedge*(1.-smoothstep(.831,1.,bevel)));
                float ink=shade*smoothstep(.221,.437,.581*ship+.311*salt+.167*worn);
                paint=mix(paint,float3(.411,.291,.047)*(.671+.361*scar),ink);
                rough=mix(rough,.431+.111*grind,ink);
                metal*=1.-ink*.779;
                coverage*=1.-.379*ink;
            }
        }
        if(i.bone==0&&plate){
            // 胸甲上沿汇流，外露中央的清漆呈大块连续的天光。铆钉和剥漆周围仍留水珠。
            float mid=smoothstep(1.647,3.076,i.local.y)*smoothstep(4.19,6.711,i.local.z);
            float heel=gauss((i.local.y-4.176)/1.141)*gauss((i.local.x+1.746)/1.489);
            float sheet=mid*(.61+.36*heel);
            wet=normalize(mix(wet,n,sheet*.837));
            dry=normalize(mix(dry,n,sheet*.731));
            rough=mix(rough,.341+.113*grind-.167*heel,sheet);
            coverage=mix(coverage,.611+.17*grind,sheet);
            paint*=1.-.391*mid+.247*heel;
        }
    }
    if(g.cue.x==13.){
        if(i.bone==0&&plate){
            float collar=smoothstep(4.1,5.17,i.local.y)*smoothstep(4.,6.1,-i.local.x);
            float enamel=gauss((i.local.y-2.49)/2.17)*gauss((i.local.x+2.463)/2.31);
            wet=normalize(mix(wet,n,enamel*.539));
            coverage*=1.-.551*collar;
            rough=clamp(rough+.096*collar-.117*enamel,.137,.697);
        }
        if(i.bone==16){
            // 反光沿着迎风面的窄边聚拢，外侧编号的旧漆只保留低亮度的漫反射。
            float shoulder=smoothstep(.121,1.669,i.local.x);
            float cross=smoothstep(3.281,5.031,i.local.y);
            float gate=1.-(.157+.843*shoulder)*(1.-cross);
            rough=clamp(rough+.221*gate-.086*shoulder,.119,.76);
            coverage*=1.-.611*gate;
            // 旧涂层保留低频海蓝。雨丝沿肩脊合并，只有冲蚀处才留下细颗粒高光。
            if(m==White){
                float salt=skyNoise(i.local*float3(3.216,6.717,19.11),tex);
                float bar=smoothstep(.296,.821,salt*.54+.46*grind);
                paint=mix(float3(.01,.031,.047),float3(.228,.268,.291),bar*.497);
                coverage*=.441;
                rough=max(rough,.471);
            }
            float smoothCoat=smoothstep(3.211,4.481,i.local.z);
            wet=normalize(mix(wet,n,.374*smoothCoat));
            dry=normalize(mix(dry,n,.477*smoothCoat));
            if(m==BluePlate||m==Blue){
                float3 pigment=float3(.012,.033,.053)*(.627+.379*grind+.281*glint);
                paint=mix(paint,pigment,.537*smoothCoat);
                rough=mix(rough,.361+.117*grind,.471*smoothCoat);
            }
        }
    }
    if(m==Enamel||m==CastIron)coverage=max(coverage,.39*streak);
    if(m==Asphalt)coverage=max(coverage,.667+.261*band);
    if(g.cue.x==3.){
        if(i.bone==14){
            // 受力面的油漆被往复摩擦磨暗，只有负载高的压边保留半镜面反光。
            float skirt=1.-smoothstep(-4.836,-3.61,i.local.x);
            float angle=smoothstep(-15.41,-11.616,i.local.y);
            float dark=skirt*angle;
            float frost=.411+.591*grind;
            coverage*=1.-.619*dark;
            paint*=1.-.277*dark;
            rough=mix(rough,.376+.119*streak,dark*.714);
            float shaft=smoothstep(-1.771,.171,i.local.y);
            paint*=1.-.466*shaft;
            coverage*=1.-.731*shaft;
            rough=mix(rough,.496,shaft*.74);
            float strut=smoothstep(1.16,2.241,i.local.z)*(1.-smoothstep(-14.,-11.14,i.local.y));
            coverage*=1.-.587*strut;
            rough=mix(rough,.466,strut*.586);
            float hue=gauss((i.local.y+16.93)/2.437)*gauss((i.local.z+1.647)/1.171);
            paint=mix(paint,paint*float3(1.116,.843,.617),hue*frost);
        }
        if(i.bone==18){
            float seat=smoothstep(1.816,3.24,i.local.z);
            float low=1.-smoothstep(-3.023,-1.514,i.local.y);
            float slot=seat*low;
            rough=mix(rough,.489,slot*.741);
            paint*=1.-.66*slot;
            coverage*=1.-.687*slot;
        }
        if(i.bone==5){
            float flap=1.-smoothstep(-5.64,-4.871,i.local.y);
            if(m==ChromeYellow){
                paint*=float3(1.131,.683,.347);
                paint*=.641+.697*grind;
                em+=paint*float3(.367,.193,.079)*flap;
            }
            if(m==Flag)em*=float3(1.156,.676,.429);
            if(m==Enamel){
                float run=skyNoise(i.local*float3(1.47,.341,4.61),tex);
                float worn=skyNoise(i.local*float3(2.91,.113,13.671),tex);
                paint*=.334+.891*run+.341*worn;
                rough=mix(rough,.271+.13*worn,.36);
            }
        }
        if(i.bone==63){
            if(m==Bay){
                float scratch=skyNoise(i.local*float3(1.317,.243,9.177),tex);
                paint*=.241+1.184*scratch;
                em+=paint*float3(.336,.371,.371);
            }
            if(m==Seal&&i.local.z>22.){
                em*=i.local.x<7.?float3(.937,1.11,.817):float3(1.177,1.129,.597);
            }
            if(m==Bay){
                float ledge=gauss((i.local.z+7.91)/1.681)*gauss((i.local.y-38.811)/3.117);
                em+=paint*float3(1.21,1.016,.683)*ledge*(.691+1.317*smoothstep(339.,348.,24.*g.eye.w));
            }
            // 远侧翼徽只有鼓起的漆面接近灯心颜色。格栅背面应有遮挡，不整面泛黄。
            if(i.world.z>24.&&i.world.y>28.&&i.world.x>12.){
                float zinc=skyNoise(i.world*float3(1.621,.396,1.714),tex);
                float scale=gauss((i.local.y-54.76)/31.61);
                if(m==Concrete||m==Slate){
                    paint*=.671+.437*zinc;
                    em+=float3(.047,.071,.073)*zinc*scale;
                }
                if(m==Seal){
                    float rim=smoothstep(.151,.396,dot(paint,float3(.214,.67,.116)));
                    em*=.617+1.297*rim;
                    em+=paint*float3(.141,.191,.367)*scale*rim;
                }
            }
            if(m==Deck&&i.world.y<6.83){
                float grain=fb(i.world.xz*float2(1.917,3.771)+1.71);
                paint=mix(paint,float3(.513,.537,.623)*(.617+.494*streak),.541);
                em+=paint*float3(.041,.046,.054)*(.411+1.147*grain);
            }
        }
    }
    if(g.cue.x==3.&&i.bone==63&&(m==Asphalt||m==Deck)&&i.world.y<6.88){
        // 行走轨迹碾开水膜，轨道井附近留下不连续的湿印和油污。
        float channel=gauss((abs(i.world.x)-11.841)/3.967);
        float grain=fb(i.world.xz*float2(1.751,.374))+fb(i.world.xz*float2(4.731,3.17))*.437;
        float damp=smoothstep(.417,.943,grain-.131*channel);
        rough=mix(.493,.204,damp);
        wet=normalize(mix(wet,dry,.46));
        coverage=mix(.191,.719,damp);
        paint*=.511+.813*damp;
    }
    if(m==Concrete||m==PortalWall)coverage*=.36;
    if(m==Granite)coverage=.216+.161*streak+.119*glint;
    return {float4(em,float(m)),float4(dry,rough),float4(paint,metal),float4(wet,coverage),float4(tangent*axial,glint)};
}
