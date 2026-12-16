// 从各关节的发光几何中心测量。水面、雨滴、装甲和空气都以同一盏灯的世界坐标为准。
float3 socket(constant float4x4 *bones,int index,float3 local){
    return (bones[index]*float4(local,1.)).xyz;
}
// 右门检修灯在挡板后逐渐露出，灯杯、潮湿装甲的反射和门口水雾使用同一个透光系数。
float exposedGuide(float f){
    return .00011+.018*smoothstep(355.3,360.,f)+.168*smoothstep(357.6,368.9,f)+.814*smoothstep(368.7,389.,f);
}
float3 marker(constant float4x4 *bones,int j,int type){
    float side=float(2*j-1);
    if(type==0)return socket(bones,0,float3(side*2.1052,5.7472,6.684));
    if(type==6)return socket(bones,0,float3(side*10.678,2.551,5.951));
    if(type==1)return socket(bones,12+j,float3(side*.174,-4.935,5.947));
    if(type==2)return socket(bones,6+j,float3(side*1.3202,-4.94,3.8047));
    if(type==3)return socket(bones,64+j,j==0?float3(-14.724,4.874,-6.97):float3(15.821,8.201,1.363));
    if(type==4)return socket(bones,16+j,float3(side*3.884,2.997,-5.352));
    return socket(bones,56,float3(side*1.271,6.2936,3.6861));
}
// 出闸时的近机使用机腹灯，远机使用横梁上的双灯。其余机位保留机头下的搜索灯。
float3 projector(constant float4x4 *bones,int j,float side,float t){
    if(t*24.>475.5&&t*24.<654.5){
        if(j==0)return socket(bones,20,float3(side*1.164,-1.667,-1.041));
        if(t*24.<572.5&&abs(side)>.9){
            // 远机灯筒的转轴在球座中心，出光面在转轴前方。归一到玻璃外缘，避免发光点埋进球座。
            float tilt=side>0.?.73:.133;
            return socket(bones,21,float3(side*3.411,-.891-.541*sin(tilt),1.841+.541*cos(tilt)));
        }
        return socket(bones,21,float3(side*3.411,-.891,1.841));
    }
    return socket(bones,20+j,float3(side*1.61,-.6907,3.4239));
}
float3 shipLamp(float3 p,constant float4x4* bones,int j,float t){
    return projector(bones,j,0.,t)-p;
}
float3 shipAxis(int j,float t){
    float side=float(j*2-1);
    if(t>=19.791&&t<22.232)return j?normalize(float3(-.918,-.216,-.196)):normalize(float3(-1.,-.403,-.316));
    if(t>=22.232&&t<27.263)return j?normalize(float3(-.811,-.621,.134)):normalize(float3(.079,-.977,1.077));
    if(t>27.261&&t<35.284)return normalize(float3(-.231-.085*sin(t*1.01),-1.,.567+.131*cos(t*.86)));
    return normalize(float3(-side*.37+.36*sin(t*.779+side*2.),-.76,.82+.41*cos(t*.94)));
}
float3 beamAxis(int j,float side,float t){
    if(t*24.>=475.5&&t*24.<533.5&&j==0)return normalize(float3(-.474-.196*smoothstep(511.,534.,t*24.),-.967+.026*side,-.847));
    if(t*24.>=475.5&&t*24.<533.5&&j==1)return side<0.?normalize(float3(-1.,-.375,-.417)):normalize(float3(-1.,-.791,-.257));
    if(t*24.>=533.5&&t*24.<654.5&&j==0)return normalize(float3(.316+side*.057,-.841,.994));
    if(t*24.>=533.5&&t*24.<654.5&&j==1)return side<0.?normalize(float3(-.991,-.611,.141)):normalize(float3(-.914,-.267,.25));
    if(t>=29.411&&t<35.277)return normalize(float3(-.211+side*.325,-1.,.317+.123*cos(.71*t)));
    if(t*24.>=1032.5){
        // 外侧先扫机体正面，随后追过摄影机；另一灯头继续照向海面。
        float f=t*24.;
        if(!j){
            float pivot=smoothstep(1061.,1117.,f);
            // 远机的两束灯形成扇面，外侧灯先扫过雨墙，再把光斑压低到浪尖。
            float3 seek=side>0.?float3(.555,-.555,.62):float3(0.,-.798,.603);
            float3 bank=side>0.?float3(.57,-.617,.541):float3(-.317,-.921,.217);
            return normalize(mix(seek,bank,pivot)+float3(.037*cos(t),0.,.031*sin(.61*t)));
        }
        if(side>0.){
            // 灯头从掠海位抬到镜头的右上方。第二次向外甩时，由近到远扫过云底。
            float3 pick=mix(float3(-.075,-.965,.25),float3(-.281,-.814,.461),smoothstep(1061.,1082.,f));
            pick=mix(pick,float3(-.324,-.309,.894),smoothstep(1093.,1116.,f));
            pick=mix(pick,float3(-.338,-.582,.739),smoothstep(1121.,1134.,f));
            pick=mix(pick,float3(.155,-.887,.435),smoothstep(1135.,1155.,f));
            return normalize(mix(pick,float3(-.147,-.863,.483),smoothstep(1155.,1163.,f)));
        }
        float3 across=normalize(float3(-1.,-.189,.121));
        float3 glare=normalize(float3(-.571,-.452,.736));
        float3 off=normalize(float3(-.354,-.899,.259));
        float3 base=normalize(float3(-.602,-.78,.172));
        base=normalize(mix(base,across,smoothstep(1063.,1081.,f)));
        base=normalize(mix(base,glare,smoothstep(1081.,1097.,f)));
        base=normalize(mix(base,off,smoothstep(1097.,1118.,f)));
        base=normalize(mix(base,float3(-.771,-.637,-.013),smoothstep(1118.,1134.,f)));
        return normalize(mix(base,float3(-.729,-.684,.027),smoothstep(1134.,1156.,f)));
    }
    return normalize(shipAxis(j,t)+float3(side*.155,0,0));
}
float coneFactor(float3 v,float3 axis,float angle){
    float a=saturate(dot(v,axis));
    return exp((a-1.)/(.5*sq(angle)));
}
