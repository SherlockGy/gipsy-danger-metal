#include "Model.hpp"
using namespace sea;
// 仅输出局部三维测量值，供摄影机标定。参照点按样片 1280×720 画幅记录。
int main(int argc,char **argv){
    for(int i=1;i<argc;i++){
        float f=atof(argv[i]);
        auto p=perform(f/24.f);
        auto s=animate(p);
        V origin=pt(p.body);
        auto out=[&](const char* name,int bone,V local=O){
            auto a=pt(s[bone],local)-origin;
            printf("%s %s %.6f %.6f %.6f\n",argv[i],name,a.x,a.y,a.z);
        };
        out("visor",Head,V{0,-.212,3.308});
        out("brow",Head,V{0,1.572,3.223});
        out("edge",Head,V{-2.525,.282,1.091});
        out("chin",Head,V{0,-2.316,3.879});
        out("ear",Head,V{-2.966,-.541,-.692});
        out("top",Head,V{0,3.165,.043});
        out("fin",Chest,V{-2.691,12.226,-6.14});
        out("tip",Chest,V{-14.1282,10.0101,-3.4636});
        out("crown",Chest,V{7.581,12.173,-3.18});
        out("crest",Chest,V{14.1282,10.0101,-3.4636});
        out("chest",Chest,V{-2.1052,5.7472,6.684});
        out("strap",Chest,V{2.1052,5.7472,6.684});
        out("port",Chest,V{-7.48,5.963,4.994});
        out("plaque",Chest,V{-7.664,3.489,6.606});
        out("side",Chest,V{-12.061,3.141,3.99});
        out("core",Chest,V{0,-.099,8.88});
        out("ringL",Chest,V{-3.697,-.14,8.88});
        out("ringR",Chest,V{3.697,-.14,8.88});
        out("ringT",Chest,V{0,3.585,9.19});
        out("ringB",Chest,V{0,-3.79,8.56});
        out("shoulder",Cap0,V{-2.34,3.74,3.987});
        out("knob",Cap0,V{-4.16,1.49,-.631});
        out("axle",Foot0,V{-3.751,0,0});
        out("toe",Foot0,V{-2.68,-4.34,9.687});
        out("heel",Foot0,V{-2.77,.384,-5.97});
        out("foot",Foot0,V{-3.7,-4.46,0});
        out("foot2",Foot1,V{2.003,-4.46,5.31});
        out("knee",Leg0);
        out("flag",Chest,V{-2.722,15.116,-4.265});
        out("wingOrigin",Fin1);
        out("wingUnitX",Fin1,X);
        out("wingUnitY",Fin1,Y);
        out("wingUnitZ",Fin1,Z);
        out("blade",Fin1,V{15.821,8.201,1.363});
        out("peak",Fin1,V{11.836,14.496,.947});
        out("leftSill",Chest,V{-10.678,2.551,5.951});
        out("tiara",Chest,V{10.678,2.551,5.951});
        out("face",Head);
        out("helmX",Head,X);
        out("helmY",Head,Y);
        out("helmZ",Head,Z);
        out("bodyX",Chest,X);
        out("bodyY",Chest,Y);
        out("bodyZ",Chest,Z);
        out("floor",Dock,V{0,0,p.step*11.6f});
        out("wall",Dock,O);
        for(int j=0;j<2;j++){
            int k=Cap0+j;
            out(j?"ls":"rs",k);
            out(j?"lsX":"rsX",k,X);
            out(j?"lsY":"rsY",k,Y);
            out(j?"lsZ":"rsZ",k,Z);
        }
        out("cap34",Cap1,V{.737,1.17,5.68});
        out("capTip",Cap1,V{4.667,-2.413,4.69});
        out("capBase",Cap1,V{4.371,2.526,3.674});
        out("flame",Chest,V{0,-.614,8.429});
        out("seal",Chest,V{-10.678,2.551,5.951});
        out("sidePlate",Cap0,V{2.8,1.37,4.317});
        out("thighLamp",Thigh1,V{.174,-4.935,5.947});
        out("belly",Hips,V{0,.1,4.31});
        out("farArm",Arm1,V{1.3202,-4.94,3.8047});
        out("chopperL",Ship0,V{0,-.69,3.4239});
        out("chopperR",Ship1,V{0,-.69,3.4239});
        out("right",Hand0,V{-.466,.061,3.144});
        out("left",Hand1,V{.461,.132,2.421});
        out("knuckle",Digits+3,V{-.579,0,.976});
        out("tipR",Digits+5,V{0,0,.616});
        out("wrist",Hand0);
        out("index",Digits+2,V{0,0,.731});
        out("elbow",Fore0);
        out("palm",Hand0,V{.827,0,3.11});
        out("fingers",Hand0,V{0,0,5.86});
        out("footLight",Thigh0,V{-.174,-4.935,5.947});
        out("foreLight",Arm0,V{-1.3202,-4.94,3.8047});
        out("nearLamp",Cap0,V{-2.96,5.73,.41});
        // 门外远景的标志点包括四盏引导灯和足底。光源中心与运动平台同一局部系。
        out("carriage",Dolly);
        out("upperPlate",Leg0,V{-3.91,-3.37,3.47});
        out("outerKnee",Leg0,V{-4.347,-4.31,0});
        out("lowerPlate",Leg0,V{-3.91,-8.21,3.47});
        out("bottomPlate",Leg0,V{-3.91,-11.231,3.47});
        out("nearBrace",Leg0,V{-.31,-12.1,5.79});
        out("farKnee",Leg1,V{-4.177,-5.311,.131});
        out("farBrace",Leg1,V{-2.61,-12.16,3.99});
        out("heelMark",Leg0,V{-3.84,-17.94,-3.71});
        out("toeMark",Leg0,V{-3.715,-18.61,2.631});
        out("insignia",Dolly,V{-14.137,-1.27,-4.19});
        out("guard",Dolly,V{-14.177,0,7.3});
        out("guardHigh",Dolly,V{-14.077,0,22.76});
        out("pole",GateA,V{35.69,54.711,4.1});
        out("pod",Cap0,V{-2.38,5.846,4.714});
        out("upperL",Dolly,V{-12.214,-.721,30.092});
        out("upperR",Dolly,V{12.214,-.721,30.092});
        out("lowerL",Dolly,V{-12.214,-9.301,33.873});
        out("lowerR",Dolly,V{12.214,-9.301,33.873});
        out("railL",GateA,V{.813,35.7,2.43});
        out("railR",GateA,V{35.84,35.7,2.43});
        out("beamL",GateA,V{1.27,79.51,-11.5});
        out("beamR",GateA,V{34.41,79.51,-11.5});
        out("heel1",Foot1,V{3.711,-4.46,0});
        out("gateLeft",GateA,V{0,54,.07});
        out("gateRight",GateB,V{-8.81,124.18,1.117});
        for(int j=0;j<2;j++){
            int joint=j?Ship1:Ship0;
            out(j?"farAir":"nearAir",joint);
            out(j?"farTail":"nearTail",joint,V{0,2.89,-12.61});
            out(j?"farNose":"nearNose",joint,V{0,-.571,5.041});
        }
    }
}
