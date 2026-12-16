#include "Model.hpp"
namespace sea {
void Model::arms(int s){
    int j=s>0;
    M m=axes(X*s,Y,Z);
    bone=Arm0+j;
    ball(I,V{3.61,3.86,3.48},Black,32);
    joint(m*at(V{0,0,2.031})*ry(.12),2.84,Dark);
    M humerus=at(-Y*6.63f)*rx(pi/2);
    cyl(humerus,1.661,10.19,Steel,28);
    ring(humerus*at(-Z*1.721f),2.7,1.661,2.13,Black,32);
    for(int i=0;i<10;i++){
        M rail=ry(tau*i/10)*at(V{0,-6.72,1.784});
        cyl(rail*rx(pi/2),.368,8.63,i%3?Dark:Brass,12);
        cyl(rail*at(Y*1.71f)*rx(pi/2),.47,4.82,Slate,12);
        box(rail*at(V{0,-1.97,.354}),V{.29,4.94,.18},Silver,.028);
    }
    for(int i=0;i<3;i++){
        M ring0=humerus*at(Z*(i*.651f-.92f));
        ring(ring0,2.745,2.166,.583,i==1?Blue:Slate,36);
        if(i==0)ring(ring0*at(Z*.24f),2.788,2.69,.132,Red,40);
    }
    M cover=m*at(V{.317,-6.76,2.21})*rx(.092);
    polygon(cover,{{-1.44,-2.42},{.98,-2.482},{2.26,-.155},{2.06,1.57},{-1.912,1.37}},1.53,Blue,.107,.077,true);
    box(cover*at(V{0,.41,.782}),V{2.64,.192,.127},Red,.026);
    box(cover*at(V{.026,-.42,.817}),V{.876,.19,.075},Code,.017);
    for(int k=0;k<2;k++){
        float x=2.23f+.451f*k;
        hose(m,V{x,-1.775,-2.5},V{x+1.38f,-4.5,-3.21},V{x-.27f,-7.7,-2.f},V{1.313,-11.82,-1.535},.22,Rubber);
    }
    M elbow=m*at(V{0,-12.32,0})*ry(pi*.5f);
    cyl(elbow,2.29,4.18,Steel,32);
    for(float side:{-1.f,1.f})joint(elbow*at(Z*side*1.83f)*ry(side>0?0:pi),1.93,Slate);
    // 独立的浮动肩罩保留上臂抬起的余量，护肩外侧安装三段同心转轴。
    bone=Cap0+j;
    if(!j){
        // 大臂顶端由车削端盖、装配槽和半包围的防浪罩组成，灯杯位于外缘的最顶端。
        bone=ShoulderRack;
        M seat=m*at(palmDetail?V{1.921,2.283,3.179}:V{3.143,2.961,3.313})*rx(-.169f);
        polygon(seat,{{-1.37,-1.233},{.93,-1.34},{1.371,.461},{1.19,1.973},{.621,2.44},{-.851,2.347},{-1.371,1.691}},2.041,BluePlate,.133,.019,true);
        M roll=seat*at(palmDetail?V{1.178,1.661,.291}:V{1.153,.983,.391})*ry(palmDetail?1.143f:1.291f)*rx(-.061);
        cyl(roll,1.36,2.89,Blue,36,.172);
        ring(roll*at(Z*1.447f),1.252,1.013,.241,Oxide,36,.044);
        cyl(roll*at(Z*1.523f),1.032,.191,Slate,34,.071);
        ring(roll*at(Z*1.619f),1.016,.82,.091,Steel,40,.019);
        bolts(roll*at(Z*1.601f),1.137,13,.081,Dark);
        ring(roll*at(Z*1.236f),1.371,1.317,.091,ChromeYellow,40,.018);
        // 负重外环分为三道卷边，表面埋入条形检查窗。
        for(int k=0;k<9;k++){
            M tab=roll*rz(k*.438f-.926f)*at(V{0,1.347,.213});
            box(tab,V{.462,.116,1.649},k%3==0?CastIron:BluePlate,.047,.079);
            box(tab*at(V{0,.056,.171}),V{.137,.034,1.061},Dark,.012);
            for(int v:{-1,1})bolt(tab*at(V{0,.074,.684f*v})*rx(-pi*.5f),.056,Oxide);
        }
        M pod=m*at(palmDetail?V{2.589,4.614,4.126}:V{2.38,5.601,4.421})*ry(.14f)*rx(-.561f);
        box(pod*at(-Z*.813f),V{1.67,.921,2.227},Slate,.11,.227);
        lamp(pod*at(Z*.291f),3,.319);
        for(float s:{-1.f,1.f})bolt(pod*at(V{.633f*s,0,.327}),.091,Steel);
        if(palmDetail){
            // 复合轴承最外圈的绿色状态灯。上缘黑罩接住雨水，下侧留一道透光口。
            // 上肩靠后的空心支座跟转盘一起运动。围板遮住支撑脚，顶部露出刮亮的檐口。
            M tray=at(V{-.016f,4.639f,4.071f})*rz(.233f)*rx(.083f);
            for(float s:{-1.f,1.f}){
                V foot={.681f*s,-.517f,-.046f};
                rod(tray,foot,V{-2.543f+.797f*s,-.77f,-.816f},.233,Dark,12);
                box(tray*at(foot),V{.336,.917,.513},CastIron,.051,.097);
            }
            box(tray,V{2.467,1.036,.926},BlackPlate,.137,.203);
            box(tray*at(V{0,.487,-.021}),V{2.461,.111,.917},Slate,.034,.144);
            box(tray*at(V{.011f,.346,.466}),V{1.919,.043,.073},Oxide,.014,.019);
            for(int k=0;k<8;k++){
                box(tray*at(V{-.827f+.233f*k,.029,.463}),V{.171,.447,.046},Dark,.019,.043);
                bolt(tray*at(V{-.817f+.231f*k,.441,.471}),.027,Steel);
            }
            M collar=at(V{-3.881f,4.311f,4.921f})*ry(-.591f)*rx(-.177f);
            box(collar*at(V{.094,-.113,-.167}),V{.891,.731,.991},Oxide,.147,.164);
            cyl(collar,.364,.55,Blue,24,.053);
            ring(collar*at(Z*.271f),.281,.192,.116,Oxide,24,.027);
            cyl(collar*at(Z*.329f),.234,.147,Black,24,.031);
            ball(collar*at(Z*.391f),V{.061,.041,.058},NavG,14);
            lathe(collar*at(Z*.194f)*rz(.076f),{{.363,-.187},{.394,.233},{.376,.314}},BluePlate,21,.041,2.911);
        }
        // 肩甲向后收进肘部护板，迎光的一侧为焦橙色警示条和三根外露压条。
        bone=Cap0;
        auto flange=[](float u,float v,float d){
            float x=3.627f+1.913f*ease(.19f,.91f,v)+.17f*sinf(pi*v);
            float y=-1.074f-5.267f*v;
            float z=-2.726f+.626f*u-.847f*sinf(pi*v);
            return V{x+d+.319f*sinf(u*2.841f),y-.587f*u,z-1.121f+u*1.936f};
        };
        skin(m,22,17,flange,Slate,.691f);
        skin(m,6,19,[&](float u,float v,float d){return flange(.166f+.314f*u,.073f+.771f*v,d+.047f);},Orange,.107f);
        for(int k=0;k<3;k++){
            skin(m,7,3,[&](float u,float v,float d){return flange(u,.837f+.056f*k+.036f*v,.083f+d);},k==1?Silver:Steel,.061);
            for(int n=0;n<7;n++)bolt(m*at(flange(.086f+n*.134f,.155f+.231f*k,.041f))*ry(1.6f),.053f,Dark);
        }
        for(int j=0;j<3;j++)rod(m,V{3.623,-2.883,-3.313f+.37f*j},V{5.527,-6.071,-3.311f+.37f*j},.257,Dark,12);
    }
    bool aftCover=headwind&&j;
    M hub=m*at(aftCover?V{3.281,2.29,-.64}:V{3.181,1.317,-.64})*ry(pi/2);
    if(aftCover){
        // 后板与侧板绕同一肩轴合拢，回缩油缸和滚圈上移到外罩以内。
        joint(hub,1.443f,Oxide);
        ring(hub*at(Z*.686f),1.074f,1.028f,.117f,Steel,54);
        for(int k=0;k<3;k++){
            M piston=m*at(V{2.747f,1.773f,-1.53f+k*.592f})*rz(-.237f);
            cyl(piston*rx(pi/2),.263f,1.95f,Dark,16);
            cyl(piston*at(-Y*.67f)*rx(pi/2),.19f,1.36f,Steel,16);
        }
    }else{
        joint(hub,2.146,Steel);
        ring(hub*at(Z*1.041f),1.612,1.558,.144,Brass,48);
        for(int k=0;k<3;k++){
            M piston=m*at(V{3.26f,-1.258f,-1.5f+k*.632f})*rz(-.144);
            cyl(piston*rx(pi/2),.316,4.131,Dark,16);
            cyl(piston*at(-Y*1.251f)*rx(pi/2),.228,2.49,Silver,16);
        }
    }
    // 护肩的前板从内侧高点斜削至外侧的低点，外圈在手臂抬起时露出承力轴。
    auto pad=[&](float u,float v,float d){
        float scoop=ease(.12f,.89f,u);
        float x=mix(-2.754f,4.738f,u)-v*(.943f-.138f*u)+.136f*sinf(u*pi);
        float y0=2.631f-3.678f*ramp(.0f,.51f,u)-1.19f*scoop-.431f*ease(.83f,.988f,u);
        float y1=4.664f-1.421f*u+.116f*sinf(pi*u)-.644f*ease(.815f,1.f,u);
        // 左肩外壳护住收拢的装填侧，外沿下垂。编号保持在同一块曲面上。
        if(j){
            y1+=.773f+1.485f*u*u;
            y0-=.702f*ease(.42,.91,u);
        }
        if(headwind&&j){
            // 向前送拳时内侧削平，上缘保留凸出的承力肩脊，外端逐渐压低。
            float fold=ease(.236f,.951f,u);
            y1-=.911f*fold;
            y0+=.671f*(1.f-fold)-.116f*fold;
        }
        // 靠近镜头的右肩从塔形顶角向胸侧折落，外缘承力面留给编号。
        if(!j){
            float ridge=.959f*expf(-powf((u-.527f)/.144f,2.f));
            y1+=ridge-.591f*ease(.68f,.916f,u);
            y0-=.697f*(1-ease(.317f,.514f,u));
        }
        float z=3.778f+1.482f*sinf(u*2.728f+.29f)+.317f*u-.485f*v-.826f*powf(v,9);
        if(headwind&&j)z+=.419f*sinf(u*pi);
        // 右肩顶的承力脊向外倾斜，内侧止口下压避开灯架。相邻曲面跟随同一组边界。
        if(!j){
            float crest=expf(-powf((u-.516f)/.164f,2.f));
            float forward=1.f-ease(.021f,.246f,u);
            x+=v*(.761f*crest+.314f*ease(.11f,.317f,u)*(1.f-scoop))-.593f*forward;
            y0+=.39f*crest-.213f*forward-.197f*expf(-powf((u-.238f)/.116f,2.f));
            y1+=.146f*crest-.354f*forward;
            if(headwind){
                // 护肩盖向内收平，沿下压的上翼形成一条从锁骨到肩峰的宽斜面。
                float slope=ease(.667f,.991f,u);
                y1+=.796f-.811f*crest-.819f*slope;
                y0+=.516f*forward;
                x+=.419f*u-.944f*forward;
                z-=.373f*forward+.317f*slope;
            }
            z+=.231f*crest-.211f*forward;
            if(elevated){
                // 内层挡板按肩轴外径让出空间，外层承力盖随后跨过弧形夹缝。
                float tip=1.f-ease(.064f,.511f,u);
                float roll=1.f-ease(.014f,.211f,v);
                float edge=1.f-ease(.136f,.471f,u);
                y1+=.539f*tip-.377f*crest;
                y0+=.426f*tip-.671f*crest+.144f*expf(-powf((u-.29f)/.136f,2.f));
                x-=.593f*tip-.217f*roll;
                float bend=expf(-powf((u-.173f)/.139f,2.f));
                z+=.111f*bend-.197f*roll+.046f*sinf(pi*v)*edge;
                // 靠近脖颈的承力角平直收口，折点下方露出轴套上沿。
                float tongue=1.f-ease(.026f,.391f,u);
                float front=ease(.386f,.976f,v);
                float side=expf(-powf((u-.38f)/.293f,2.f));
                y1+=.434f*side-.141f*crest-.25f*tongue;
                y0+=.394f*tip+.181f*side;
                x+=.474f*tongue-.062f*front*tip;
                // 大面沿压边折转，消除承力端的圆鼓。主折面后方下降较慢，给支架留出暗隙。
                float bevel=ease(.046f,.163f,u)*(1.f-ease(.181f,.366f,u));
                y0+=.347f*bevel-.137f*expf(-powf((u-.413f)/.183f,2.f));
                z-=.794f*tip-.061f*roll;
                x+=.089f*tongue;
                y1-=.273f*expf(-powf((u-.174f)/.143f,2.f));
                z-=.236f*side+.181f*bevel*roll;
                z+=.181f*front*tongue;
                z+=.083f*side+.238f*tongue*front;
            }
            if(palmDetail){
                // 肩顶在灯架下先起弧，再转入靠近胸口的前缘。内侧保留一块宽而暗的老漆面。
                float h=expf(-powf((u-.519f)/.244f,2.f));
                float lip=1.f-ease(.051f,.437f,u);
                float chamfer=1.f-ease(.002f,.076f,min(u,1-u));
                y1+=.301f*h-1.213f*crest-.371f*lip;
                y0-=.417f*lip+.537f*h-.337f*ease(.674f,.941f,u);
                x+=.173f*lip-.171f*ease(.417f,.77f,u);
                z+=.147f*sinf(pi*v)*(.191f+.519f*h)-.211f*chamfer;
                z+=.156f*expf(-powf((u-.366f+.061f*v)/.146f,2.f))-.169f*crest;
                // 上沿切平，前缘以压折钢板收口。下半片只在靠外一侧向上让开腕甲。
                float fold=expf(-powf((u-.607f)/.204f,2.f));
                float sweep=1.f-ease(.636f,.937f,u);
                float rainLip=ease(.517f,1.f,v);
                float fin=ease(.58f,.937f,u);
                z+=.366f*powf(v,9.f)+rainLip*(.147f*fold-.237f*fin-.089f);
                z-=.183f*expf(-powf((u-.363f+.061f*v)/.148f,2.f));
                x+=.491f*fold*v-.061f*lip-.361f*fin;
                y1+=.049f*fold+.071f*sweep-.399f*fin;
                y0+=.217f*fold+.636f*fin-.173f*lip;
                // 三条安装筋共用折线，靠近内侧的平面留给甲面反光。
                float edge=expf(-powf((u-.447f-.124f*v)/.171f,2.f));
                z+=.114f*edge*(1.f-.341f*v);
                // 护肩下缘沿灯架上提，止口从内侧切出一段平缓的弧。折角依旧连在中间罩壳上。
                float saddle=expf(-powf((u-.186f)/.183f,2.f));
                float rib=expf(-powf((u-.571f)/.331f,2.f));
                float flare=ease(.629f,.964f,u);
                float underside=1.f-ease(.016f,.741f,v);
                float cut=ease(.041f,.23f,u);
                y0+=.236f+.797f*saddle+.436f*rib-.146f*flare;
                y1+=.027f*ease(.423f,.589f,u)-.191f*saddle-.391f*fin;
                x+=v*(.373f*fold+.836f*fin-.339f*lip);
                x+=.164f*flare-.216f*(1.f-cut);
                z+=.126f*underside+.167f*v-.017f*flare+.071f*saddle;
                z-=.113f*ease(.486f,.713f,u)*sinf(pi*v);
                y0-=.317f*flare+.287f*saddle;
                z+=.131f*sinf(pi*v)*rib-.113f*lip;
                y0-=.193f*(1.f-cut);
                // 将编号区压出向外的扇形承力面。面向镜头的下沿下垂，近肩的收口不拉低整条边。
                float forwardTip=expf(-powf((u-.413f)/.243f,2.f));
                float corner=expf(-powf((u-.761f)/.176f,2.f));
                float tipRidge=expf(-powf((u-.564f)/.143f,2.f));
                float rearRim=ease(.661f,.942f,u);
                y0-=.931f*corner+.681f*forwardTip+.169f*tipRidge;
                y1+=.341f*forwardTip-.713f*corner-.373f*rearRim;
                z+=.207f*forwardTip*sinf(pi*v)-.141f*corner+.083f*rearRim;
                x+=.37f*v*tipRidge+.014f-.277f*rearRim;
                // 靠灯座的一角由两道斜折面过渡至顶沿，折脊下端在下翻边上方消失。
                float shoulder=expf(-powf((u-.783f+.019f*v)/.227f,2.f));
                float edgeWidth=u-.604f-.099f*v;
                float ridgeSide=expf(-powf(edgeWidth/.047f,2.f));
                float shoulderCorner=ease(.411f,.971f,v);
                x-=1.194f*shoulder*shoulderCorner;
                y1-=.284f*shoulder;
                float bow=expf(-powf((u-.334f)/.177f,2.f));
                y0-=.111f*bow;
                y0-=.491f*expf(-powf((u-.441f)/.177f,2.f));
                y1-=.239f*shoulder+.117f*ridgeSide;
                z+=.107f*ridgeSide*shoulderCorner+.163f*shoulder*ease(.14f,.621f,v);
                // 近胸侧的薄沿向下弯，贴住内侧圆形轴座，避免抬臂后从下方直视轴心。
                y0+=.117f*expf(-powf((u-.203f)/.179f,2.f));
                float foldLine=expf(-powf((u-.531f)/.191f,2.f));
                y0+=.373f*foldLine-.633f*ease(.617f,.946f,u);
                // 靠铰轴一侧退让腕背的挡水片，中央高点与前缘仍由一条连续的滚压边相连。
                float hinge=expf(-powf((u-.613f)/.173f,2.f));
                y0+=.917f*hinge+.283f*expf(-powf((u-.377f)/.113f,2.f));
                z+=.087f*hinge*(1.f-v);
                y1+=.191f*foldLine-.291f*ease(.691f,.937f,u);
                z-=.373f*ease(.476f,.819f,u)*v;
            }
        }
        return V{x+d*.644f*(u-.33f),mix(y0,y1,v)+d*.27f*v,z+d};
    };
    for(int n=0;n<4;n++){
        float u0=n*.25f+.001f;
        skin(m,11,21,[&](float u,float v,float d){return pad(u0+u*.248f,v,d);},BluePlate,.43);
    }
    auto top=[&](float u,float v,float d){
        V p=pad(u,1,0);
        p.y+=.217f*sinf(pi*v)+d-.117f*v;
        p.z=mix(p.z,-3.366f-.611f*sinf(pi*u),v);
        if(aftCover){
            // 拱脊由前板连续延至后缘。向外端压低肩峰，内端藏进背鳍的遮檐。
            float back=ease(.211f,1.f,v),tip=ease(.571f,.993f,u);
            p.y+=back*(.459f-.537f*u-1.014f*tip+.477f*sinf(pi*u));
            p.z+=back*(.493f*powf(1.f-u,3.f)-.423f*sinf(pi*u)-.321f*tip);
            p.x+=back*(.573f*tip+.271f*(1.f-u));
        }
        return p;
    };
    skin(m,48,11,top,Blue,.387);
    auto rear=[&](float u,float v,float d){
        V p=top(u,1,0);
        if(aftCover){
            // 给圆形承力座让出下方开口。面和卷边使用同一截面，尾端沿筒肩向内翻折。
            float curve=sinf(pi*u),turn=ease(.741f,.991f,u);
            float lip=3.267f-3.732f*u+.143f*curve+.541f*turn;
            float trim=.067f*(1.f-ease(.0f,.058f,u))+.141f*ease(.977f,1.f,u);
            p.x+=v*(.611f*u-.219f)+.098f*curve-.167f*turn*sinf(pi*v);
            p.y=mix(p.y,lip,v)+.11f*d;
            p.z-=.514f*sinf(pi*.759f*v)+.347f*v+.118f*curve*sinf(pi*v);
            p.z+=.113f*ease(.917f,1.f,v)+.11f*(1.f-ease(.0f,.067f,v))+trim-d;
            return p;
        }
        p.x+=v*(1.82f*u-.85f);
        p.y-=v*(4.391f+u*.862f+1.51f*sinf(pi*u));
        // 下端从收拢位置让出胸肋上方的间隙，保持同一条后缘同时连接侧板和上盖。
        if(palmDetail&&!j){
            float recess=1.f-ease(.591f,.913f,u);
            float arched=expf(-powf((u-.447f)/.213f,2.f));
            p.y+=v*(1.221f+2.117f*recess+1.886f*arched);
            p.z+=v*(.431f+.946f*recess);
        }
        p.z-=.784f*sinf(pi*v)+d;
        return p;
    };
    if(aftCover){
        // 浅海侧风化涂层、压缝、背光的止水胶条与薄金属包边各占一层。
        skin(m,58,20,rear,Dark,.353f);
        for(int k=0;k<3;k++){
            float a=k==0?.009f:k==1?.302f:.819f;
            float b=k==0?.296f:k==1?.813f:.993f;
            skin(m,k==1?42:21,22,[&](float u,float v,float d){
                float t=mix(a,b,u);
                float skew=.09f*v*(1.f-v)*sinf(pi*t);
                return rear(t+skew,.023f+.882f*v,.097f+d+.033f*sinf(pi*u));
            },k==0?Slate:BluePlate,.151f);
        }
        for(int k=0;k<3;k++){
            skin(m,58,4,[&](float u,float v,float d){
                return rear(.003f+.994f*u,k==0?.071f+.032f*v:k==1?.863f+.051f*v:.921f+.059f*v,d+(k==2?.034f:.142f)+.029f*sinf(pi*v));
            },k==0?Slate:k==1?Oxide:Black,.096f);
        }
        for(int i=0;i<25;i++){
            float u=.036f+i*.038f;
            V point=rear(u,.829f,.147f),a=rear(u+.003f,.829f,0)-rear(u-.003f,.829f,0);
            V b=rear(u,.832f,0)-rear(u,.826f,0);
            bolt(m*aim(point,norm(cross(a,b))),.046f,i%4==0?Steel:Oxide);
        }
        // 下唇的承力筋覆住球铰上缘，侧边内卷，留出排水缝和完整的承力弧。
        auto skirt=[&](float u,float v,float d){
            float t=.176f+.656f*u;
            V p=rear(t,.894f,0.f);
            float height=.477f+1.31f*powf(max(.0001f,sinf(pi*u)),.731f);
            p.z+=.347f-.269f*v+.138f*v*v+.117f*ease(.837f,1.f,v)-d;
            p.y-=height*v;
            p.x-=.416f*v;
            return p;
        };
        skin(m,37,10,skirt,Dark,.299f);
        skin(m,36,4,[&](float u,float v,float d){
            return skirt(.009f+.978f*u,.758f+.119f*v,.049f+d);
        },Slate,.097f);
        for(int n=0;n<9;n++){
            float t=.126f+.079f*n;
            bolt(m*at(skirt(t,.62f,.014f))*ry(pi),.062f,n%3?Dark:Oxide);
        }
        for(int i=0;i<3;i++)patch(m,5,8,[&](float u,float v){
            return rear(.119f+.038f*i+.022f*u+.068f*v,.389f+.298f*v,.162f);
        },i==2?Oxide:WarningBand);
    }else skin(m,36,12,rear,Blue,.54);
    auto edge=[&](float u,float v,float d){
        V start=pad(u,0,0);
        V rearEdge=rear(u,1,0);
        if(aftCover){
            // 底面是朝上的马鞍形止口，内凹处让摆臂穿过，外缘仍衔接肩顶。
            V seat=top(u,v,0);
            seat.y-=.548f+.224f*sinf(pi*v)+d;
            seat=mix(seat,start,1.f-ease(.0f,.234f,v));
            seat=mix(seat,rearEdge,ease(.739f,1.f,v));
            return seat;
        }
        V bend=mix(start,rearEdge,v);
        bend.x+=.51f*sinf(pi*v);
        bend.y+=.46f*sinf(pi*v)+d;
        if(palmDetail&&!j){
            float relief=1.f-ease(.43f,.736f,u);
            bend.y+=1.283f*sinf(pi*v)*relief;
        }
        return bend;
    };
    if(aftCover)skin(m,37,29,edge,Black,.173f,-1);
    else skin(m,29,11,edge,Dark,.29);
    for(int k=0;k<2;k++){
        skin(m,16,14,[&](float u,float v,float d){
            V upper=top(float(k),v,0),lower=edge(float(k),v,0);
            V p=mix(lower,upper,u);
            p.x+=(2*k-1)*(.45f*sinf(pi*u)+d);
            return p;
        },k?Blue:Dark,.196,k?-1:1);
    }
    for(int k=0;k<3;k++){
        float v=k==0?.055f:k==1?.922f:.977f;
        for(int i=0;i<41;i++){
            float u=(i+.5f)/41;
            cyl(m*at(pad(u,v,.018f))*ry((u-.5f)*1.127f),.031,.047,Steel,6,0);
        }
    }
    if(!j){
        // 连接灯座与折面的承力筋。内侧两根不锈钢细边沿着高点转向。
        for(float offset:{0.f,.033f})skin(m,3,21,[&](float u,float v,float d){
            float t=.647f-.137f*v+.033f*sinf(v*pi)+offset+u*.014f;
            return pad(t,v,d+.063f+.057f*sinf(pi*u));
        },offset==0?Slate:Oxide,.129);
    }
    if(!j&&elevated){
        // 导雨板的内端向前折出。受力肋、下层暗边和最外侧的镀层分开建模。
        auto duct=[&](float u,float v,float d){
            V p=pad(.003f+.417f*u,.031f+.083f*v,d+.046f);
            float corner=1.f-ease(.166f,.531f,u);
            p.y+=.163f*corner+.032f*sinf(pi*v);
            p.x-=.179f*corner;
            p.z+=.014f+.089f*corner+.031f*sinf(pi*v);
            return p;
        };
        skin(m,37,7,duct,BluePlate,.278f);
        skin(m,33,8,[&](float u,float v,float d){
            float q=.006f+.299f*u;
            V p=pad(q,.076f+.277f*v,.041f+.124f*(1-v)+d);
            p.y+=.056f+.34f*ease(.011f,.613f,u);
            return p;
        },BluePlate,.224);
        patch(m,9,27,[&](float u,float v){return pad(.219f+.036f*u-.093f*v,.153f+.851f*v,.049f);},White);
        skin(m,36,3,[&](float u,float v,float d){return duct(u,.716f+.017f*v,d+.017f);},Steel,.031);
        skin(m,35,2,[&](float u,float v,float d){return duct(u,v*.176f,d+.012f);},Dark,.093);
    }
    if(!j&&elevated){
        // 从八个仰拍角度共同解出的外盖，用一条刚性压边连接罩壳、挡水舌与下层传动座。
        // 在第四个点处回折，光线从近侧导雨槽跳到远侧内肩。上下两组截面共享同一组折角。
        auto shield=[](float u,float v,float d){
            constexpr V lower[]={
                {-2.886,-.143,5.256},{-1.641,-.231,6.116},{-.119,.093,6.279},
                {.84,.514,6.245},{1.939,1.391,6.251},{1.491,1.779,5.806},
                {2.448,2.546,5.161},{3.197,3.026,4.661},{3.784,3.342,4.206}
            };
            constexpr V upper[]={
                {-2.014,4.67,4.416},{-1.017,4.686,4.627},{.147,4.727,4.664},
                {1.001,4.556,4.587},{1.637,4.391,4.316},{1.746,4.381,4.293},
                {2.414,4.214,4.164},{3.063,4.039,4.063},{3.753,3.917,3.926}
            };
            float q=8.f*u;
            int k=std::clamp(int(q),0,7);
            float s=q-k;
            auto section=[&](const V* r){
                V a=r[k],b=r[k+1];
                V m=k==0||k==4||k==5?b-a:(b-r[k-1])*.5f;
                V n=k==7||k==3||k==4?b-a:(r[k+2]-a)*.5f;
                return mix(a,b,s*s*(3.f-2.f*s))+s*(1.f-s)*((1.f-s)*m-s*n);
            };
            V lo=section(lower),hi=section(upper);
            V p=mix(lo,hi,v);
            float end=ease(.541f,.973f,u);
            float outer=1.f-ease(.414f,.764f,u);
            float bow=.211f+.154f*outer-.187f*end;
            p.z+=bow*sinf(pi*v)+.046f*sinf(2.f*pi*v)*outer;
            p.y+=.169f*sinf(pi*v)*(1.f-end);
            p.x-=.184f*sinf(pi*v)*(1.f-end);
            p.z+=.117f*ease(.661f,.993f,v)*outer;
            return p+V{.111f+.19f*end,.221f,1.f}*d;
        };
        skin(I,96,32,shield,BluePlate,.536f);
        // 让编号随船舷方向转动。斜塔形根肋接住滑过头顶的第二道冷光。
        patch(I,41,24,[&](float u,float v){
            return shield(.001f+.27f*u,.137f+.634f*v,.012f);
        },Mark34);
        for(int j=0;j<2;j++){
            float ridge=.186f-.016f*j;
            skin(I,7,43,[&](float u,float v,float d){
                float along=v*.91f+.067f;
                return shield(ridge+.013f*u-.051f*sinf(1.51f*along*pi),along,d+.023f+.034f*sinf(pi*u));
            },j?BluePlate:Slate,.113f);
        }
        for(int k=0;k<12;k++){
            float t=.18f+.056f*k;
            float u=.178f-.051f*sinf(1.51f*t*pi);
            V p=shield(u,t,.041f);
            bolt(aim(p,shield(u,t,.151f)-p),.026f,Oxide);
        }
        // 在最受冲刷的薄边上铺一层掉漆的合金，端头收钝。下裙露出暗色夹层。
        auto lip=[&](float u,float v,float d){
            float w=.009f+(.056f+.133f*ease(.49f,1.f,u))*v;
            V p=shield(u,w,d+.019f+.036f*sinf(v*pi));
            return p;
        };
        skin(I,96,9,lip,BluePlate,.063f);
        skin(I,96,3,[&](float u,float v,float d){return lip(u,.127f+.227f*v,d+.013f);},Silver,.041f);
        skin(I,96,2,[&](float u,float v,float d){return lip(u,.497f+.093f*v,d+.011f);},Steel,.034f);
        auto flap=[&](float u,float v,float d){
            float f=.612f+.388f*u;
            V p=shield(f,0,d-.041f+.029f*sinf(pi*v));
            p.x+=.236f*(1.f-v)*u;
            p.y-=(.696f+.113f*u)*(1.f-v);
            p.z-=.051f*(1.f-v)+.13f*(1.f-u);
            return p;
        };
        skin(I,48,9,flap,Dark,.736f);
        for(int k=0;k<4;k++){
            skin(I,3,7,[&](float u,float v,float d){
                return flap(.106f+.071f*k+.032f*u+.018f*v,.166f+.787f*v,d+.041f);
            },k%2?Oxide:Slate,.061f);
        }
        skin(I,48,3,[&](float u,float v,float d){return flap(u,v*.063f,.016f+d);},Slate,.033f);
        for(int k=0;k<32;k++){
            float u=.019f+.031f*k;
            V p=lip(u,.734f,.019f);
            bolt(aim(p,lip(u,.734f,.241f)-p),.019f,k%4==1?Steel:Oxide);
        }
        // 肩板的检修盖依照压制外形贴合。嵌条和沉头铆钉有独立倒角，雨水通过横向导流沟排出。
        for(int j=0;j<3;j++){
            float groove=.143f+j*.164f;
            auto grooveLine=[&](float u,float v,float d){
                float a=.246f+.273f*u;
                float h=groove-.081f*u+.036f*sinf(pi*u)+.0083f*v;
                return shield(a,h,d+.013f+.011f*sinf(pi*v));
            };
            skin(I,42,4,grooveLine,Dark,.037f);
            skin(I,43,2,[&](float u,float v,float d){return grooveLine(u,.073f+.201f*v,d+.007f);},Steel,.021f);
            for(int k=0;k<7;k++){
                float a=.032f+k*.149f;
                V p=grooveLine(a,.447f,.013f);
                M lock=aim(p,grooveLine(a,.447f,.237f)-p);
                ring(lock,.032f,.023f,.011f,Oxide,11,.002f);
                cyl(lock,.022f,.013f,k%4?Dark:Steel,7,.003f);
            }
        }
        for(int j=0;j<3;j++){
            float root=.273f+.124f*j;
            auto band=[&](float u,float v,float d){
                return shield(root+.013f*u-.033f*v-.011f*sinf(3.14159f*v),.13f+.714f*v,.019f+d+.027f*sinf(pi*u));
            };
            skin(I,5,36,band,BluePlate,.061f);
            skin(I,2,24,[&](float u,float v,float d){return band(.696f+.129f*u,.193f+.281f*v,.009f+d);},Oxide,.021f);
            for(int k=0;k<3;k++){
                float f=.176f+.263f*k;
                V p=band(.413f,f,.014f);
                bolt(aim(p,band(.413f,f,.419f)-p),.021f,Steel);
            }
        }
        // 白条和旧漆紧贴同一张滚压板，闪电时只在冲蚀处露出少量金属底色。
        patch(I,7,23,[&](float u,float v){
            return shield(.759f+.031f*u+.091f*v,.167f+.818f*v,.006f);
        },White);
        for(int j=0;j<3;j++){
            auto seam=[&](float u,float v,float d){
                return shield(.194f+j*.174f+.0041f*u-.023f*v,.081f+.894f*v,d+.004f+.011f*sinf(pi*u));
            };
            skin(I,4,29,seam,j==1?Slate:Blue,.036f);
        }
    }
    if(!j&&(palmDetail||elevated)){
        // 近景肩罩下的卷边、内衬和分区铆接。肩顶钢绳座后方留出独立的照明缺口。
        auto lip=[&](float u,float v,float d){
            float a=(palmDetail?.023f:.077f)+(palmDetail?.957f:.866f)*u;
            V p=pad(a,.073f*v,d+.093f+.064f*sinf(pi*v));
            if(elevated)p.z-=.311f*(1.f-ease(.247f,.477f,u));
            p.y-=.161f*(1.f-v)*sinf(pi*u);
            return p;
        };
        skin(m,74,5,lip,Slate,.177);
        skin(m,74,2,[&](float u,float v,float d){return lip(u,.297f+.151f*v,d+.029f);},Steel,.031);
        for(int k=0;k<14;k++){
            float u=.026f+.071f*k;
            V b=lip(u,.671f,.027f);
            bolt(m*aim(b,lip(u,.671f,.21f)-b),.036f,Oxide);
        }
        for(int k=0;k<3;k++){
            float u0=k==0?.09f:k==1?.148f:.377f;
            float u1=k==0?.341f:k==1?.411f:.537f;
            skin(m,3,26,[&](float u,float v,float d){
                float x=mix(u0,u1,v)+.026f*u-.061f*sinf(pi*v);
                return pad(x,.077f+.829f*v,(palmDetail?.217f:1.f)*(.036f+.069f*sinf(pi*u))+d);
            },k==1?BluePlate:Slate,.127);
        }
        if(palmDetail){
            // 压折处翻出圆角亮边，焊口以下仍保留深色底漆。
            skin(m,57,6,[&](float u,float v,float d){
                float edge=.029f+.624f*u;
                float q=.987f-.019f*v;
                return pad(edge,q,.017f+.039f*sinf(pi*v)+d);
            },Steel,.046);
            skin(m,53,5,[&](float u,float v,float d){
                return pad(.049f+.561f*u,.959f-.014f*v,.034f+d);
            },Dark,.043);
        }
        M backing=m*at(V{-.571f,-.437f,4.131f})*ry(-.336f);
        for(int k=-1;k<=1;k++){
            rod(backing,V{-.836f+.147f*k,-.37,-.241},V{-.391f+.141f*k,0,.441},.084,Steel,9);
            box(backing*at(V{-.517f+.146f*k,-.117,.369}),V{.106,.214,.273},Black,.017);
        }
    }
    // 外缘压边与局部磨损的编号共面，前板下缘的收口有两层凸边。
    if(j){
        patch(m,44,24,[&](float u,float v){return pad(.582f+u*.415f,.077f+v*.534f,.018);},Mark34);
        for(int k=0;k<4;k++){
            patch(m,7,6,[&](float u,float v){
                float x=.369f+.049f*k+.026f*u+.016f*v;
                return pad(x,.027f+.212f*v,.063);
            },Warning);
        }
    }else if(palmDetail){
        // 肩甲内缘的褪色斜白带由磨损法线切开。光从腕下掠过时只露出较短的一端。
        patch(m,9,29,[&](float u,float v){return pad(.179f+.026f*u-.077f*v,.093f+.876f*v,.047);},White);
        skin(m,18,8,[&](float u,float v,float d){
            float fillet=.591f-.172f*v+.031f*sinf(v*pi);
            return pad(fillet+u*.033f,.196f+.769f*v,.027f+.046f*sinf(pi*u)+d);
        },Slate,.059);
        // 俯视近肩时，旧漆编号横过中央折线，左端被结构筋和压条挡住。
        patch(m,73,34,[&](float u,float v){return pad(.119f+u*.813f,.013f+v*.894f,.021);},Mark34);
        // 顶盖止水唇从灯座下沿向外展开，到分界处向内回收。边缘在近端留下黑色阴缝。
        auto ribLine=[&](float a,float b,float d){
            float u=.614f-.191f*a+.033f*sinf(pi*a)+.019f*b;
            float v=.166f+.793f*a;
            return pad(u,v,d+.071f+.044f*sinf(pi*b));
        };
        skin(m,42,7,ribLine,Slate,.12f);
        skin(m,39,3,[&](float u,float v,float d){return ribLine(u,.837f+.161f*v,d+.013f);},Steel,.037f);
    }else patch(m,35,18,[&](float u,float v){return pad(.443f+u*.479f,.147f+v*.672f,.017);},Mark34);
    if(!j)patch(m,4,22,[&](float u,float v){return pad(.905f+.032f*u,.01f+.978f*v,.024);},Red);
    for(int k=0;k<2;k++)skin(m,48,2,[&](float u,float v,float d){
        return pad(u,(k?.87f:.014f)+.035f*v,.056f+d);
    },k?Blue:Slate,.11);
    // 内侧斜削位置露出两道承重轴承和独立锁紧环，外缘加厚并以铆接压条收口。
    // 轴承后退至前板内侧，外圈由弧形防浪罩半包覆，只留联动环和阴影内的卡块。
    M socketFront=m*at(palmDetail&&!j?V{-1.487,1.376,2.814}:V{-1.311,.831,2.284})*ry(-.32f);
    size_t socketBase=verts.size();
    joint(socketFront,1.894,Oxide);
    ring(socketFront*at(Z*1.001f),1.676,1.541,.167,Dark,64,.034);
    ring(socketFront*at(Z*1.041f),.877,.821,.124,Brass,48,.014);
    for(int k=0;k<32;k++){
        M clip=socketFront*rz(k*tau/32)*at(Y*1.39f+Z*1.01f);
        box(clip,V{.114,.27,.134},k%4==0?Oxide:Slate,.026);
    }
    auto collar=[](float u,float v,float d){
        float a=-.376f+3.734f*u;
        float r=1.911f-.113f*v+d;
        return V{r*cosf(a),r*sinf(a),-.139f+1.333f*v};
    };
    skin(socketFront,43,6,collar,Dark,.126f);
    ring(socketFront*at(Z*1.096f),1.927,1.491,.213,Black,48,.051);
    fit(socketBase,V{.817,.817,.941},pt(socketFront));
    if(palmDetail&&!j){
        // 三道紧配合的金属圈露在护板下方。一对细的压轮和黑色硬止口压住大环。
        M flange=socketFront*at(Z*.973f);
        ring(flange,1.446,1.307,.169,Oxide,68,.031);
        ring(flange*at(Z*.091f),1.414,1.363,.043,Silver,68,.011);
        ring(flange,1.177,1.061,.217,Steel,63,.038);
        ring(flange*at(Z*.124f),1.193,1.141,.087,Oxide,66,.014);
        for(int k=0;k<2;k++){
            M stay=flange*rz(-.216f-k*.307f)*at(-Y*1.157f+Z*.114f);
            box(stay,V{.317,.896,.207},Dark,.041,.073);
            cyl(stay*at(Z*.131f),.111,.093,Steel,17,.021);
            bolt(stay*at(Z*.177f),.063,Oxide);
        }
    }
    // 向内突出的圆角唇边有两条不等宽的拉丝压条。切到低角度时能看到一条完整的反光。
    for(int k=0;k<3;k++){
        auto lip=[&](float u,float v,float d){
            u*=.721f;
            V p=pad(u,0,0);
            float edge=sin(pi*.5f*min(1.f,u*6.711f));
            float y=(k+v*.982f)/3.f;
            p.y-=(1.217f-1.027f*ease(.073f,.59f,u))*(.817f+.183f*edge)*y;
            p.y+=.337f*y*sinf(pi*min(1.f,u*1.761f));
            p.x-=.533f*(1.f-edge)*y;
            p.z+=.11f+.238f*sinf(pi*y*.691f)-.197f*y+d;
            p.z+=k==0?.054f:k==1?.021f:-.017f;
            return p;
        };
        skin(m,32,6,lip,k==1?BluePlate:k==0?Slate:Blue,.177f,-1);
        if(k==0)for(int t=0;t<20;t++){
            float q=(t+.5f)/20;
            bolt(m*at(lip(q,.53,.043))*ry(.54f*q-.49f),.03,Dark);
        }
        if(k==2)skin(m,36,3,[&](float u,float v,float d){return lip(u,.811f+.13f*v,d+.031f);},Oxide,.031f,-1);
    }
    for(float x:{.052f,.882f}){
        skin(m,2,23,[&](float u,float v,float d){return pad(x+u*.0181f,.092f+.768f*v,.044f+d);},Dark,.063);
        for(int k=0;k<14;k++){
            M boltPlate=m*at(pad(x+.009f,.132f+k*.053f,.073f))*ry((x-.36f)*1.1f);
            bolt(boltPlate,.034f,Oxide);
        }
    }
    for(int j=0;j<12;j++){
        M ringBolt=socketFront*rz(j*tau/12+.108)*at(Y*.659f+Z*1.026f);
        bolt(ringBolt,.059,Dark);
    }
    ring(socketFront*at(Z*1.056f),.531,.452,.066,Slate,48,.012);
    cyl(socketFront*at(Z*1.063f),.353,.113,Dark,16,.032);
    cyl(socketFront*at(Z*1.128f),.176,.043,Oxide,12,.011);
    M light=m*at(pad(.043,.269,.197))*ry(-.501f)*rz(-.141);
    lamp(light,3,.124);
    // 安装座从肩盖尾缘挑出，避免灯口藏在后甲内。法线指向斜后下方。
    if(aftCover){
        // 灯脚与曲面共用安装位置，保留灯罩上方完整的反光脊。
        V seat=rear(.706f,.075f,.099f);
        M cradle=m*at(seat)*ry(pi-.253f)*rz(.229f);
        box(cradle*at(V{0,.024,-.193}),V{1.573,.592,.763},Blue,.099f,.188f);
        box(cradle*at(V{0,.242,.013}),V{1.637,.169,.641},Slate,.044f,.073f);
        lamp(cradle*at(Z*.227f)*rx(.267f),3,.217f);
    }else{
        M bracket=m*at(V{3.217,3.168,-3.841})*ry(pi);
        box(bracket,V{1.964,1.217,1.449},Blue,.141,.271);
        box(bracket*at(V{.061,.469,.249}),V{2.017,.271,1.382},Slate,.084,.117);
        for(float x:{-.831f,.831f})bolt(bracket*at(V{x,.26,.74}),.081f,Oxide);
        M rearLamp=m*at(V{3.325,3.249,-4.663})*ry(2.655f)*rx(.359f);
        box(rearLamp,V{1.726,.721,.645},Dark,.106,.17);
        lamp(rearLamp*at(Z*.331f),3,.323);
    }
    if(aftCover){
        M fender=m*at(V{3.934,2.516,-1.293})*ry(1.496f);
        cyl(fender,.341f,.476f,Black,20);
        lamp(fender*at(Z*.244f),2,.103f,NavR);
    }else lamp(m*at(V{4.785,1.418,-1.26})*ry(1.5f),2,.103,j?NavR:NavG);
    if(!headwind||!j){
        // 低机位能从背后看到让位槽。后端检修盖缩在新肩罩里，盖底与铰接肘板间保留空隙。
        bool underCap=palmDetail&&!j;
        M socket=m*at(underCap?V{-.389,3.233,-3.461}:V{-.389,1.519,-4.631})*ry(pi)*rz(underCap?.247f:.14f);
        size_t beforeSocket=verts.size();
        polygon(socket,{{-3.613,.43},{-2.901,-1.328},{1.927,-1.643},{3.43,.506},{2.92,1.31},{-2.71,2.15}},.681,Blue,.132,.021,true);
        polygon(socket*at(Z*.339f),{{-2.643,.533},{-2.122,-.72},{1.76,-1.02},{2.84,.426},{2.381,.966},{-2.447,1.562}},.33,Slate,.096,.077,true);
        box(socket*at(Z*.526f),V{1.491,.248,.101},Code,.014);
        for(int k=0;k<3;k++)box(socket*at(V{1.81,-.311f+k*.193f,.534f})*rz(.17f),V{.518,.054,.106},Dark,.018);
        if(underCap)fit(beforeSocket,V{.919,.536,1.},pt(socket));
    }
    // 装甲内侧还露出一截套筒与活塞，上下臂之间留有真实的活动缝。
    bone=Arm0+j;
    for(int k=0;k<3;k++){
        M band=at(Y*(-2.741f-1.098f*k))*rx(pi*.5f);
        lathe(band,{{2.858,-.682},{3.544,-.677},{3.636,-.492},{3.463,.143},{3.194,.612},{3.07,.659},{2.859,.442}},k==1?Dark:Blue,52);
        if(k==1)ring(band*at(-Z*.423f),3.594,3.391,.136,Red,60,.018);
    }
    M upperLamp=m*at(V{1.184,-4.94,3.358})*ry(.296);
    box(upperLamp,V{1.513,.916,.49},Dark,.09,.135);
    lamp(upperLamp*at(Z*.285f),3,.337);
    for(int k=0;k<5;k++){
        float x=(k-2)*.74f;
        M piping=m*at(V{x,-7.34,-2.538f+.104f*x*x})*rx(pi*.5f);
        cyl(piping,.194,4.24,k==2?Brass:Steel,12);
        cyl(piping*at(Z*1.521f),.267,.82,Dark,12);
    }
    // 外侧肩肘间的护板盖住传动轴。上半部的编号和下半部的防滑压线随上臂摆动。
    if(!j){
        auto shroud=[](float u,float v,float d){
            float a=mix(-.764f,.936f,u);
            float z=.061f+(3.396f+d)*sinf(a);
            float y=-9.946f+4.687f*v+.34f*u;
            float x=3.047f+.36f*sinf(pi*v)-.264f*v;
            return V{(x+d)*cosf(a),y,z};
        };
        skin(m,24,21,shroud,Blue,.291,-1);
        for(float z:{.036f,.937f}){
            skin(m,2,18,[&](float u,float v,float d){return shroud(z+.027f*u,v,d+.053f);},Slate,.067,-1);
        }
        patch(m,19,7,[&](float u,float v){return shroud(.514f+.341f*u,.51f+.151f*v,.017f);},Letters,-1);
        for(int i=0;i<16;i++){
            V p=shroud(.218f+.044f*i,.126f,.013f);
            bolt(m*aim(p,shroud(.218f+.044f*i,.126f,.131f)-p),.039,Steel);
        }
    }
    bone=Fore0+j;
    size_t start=verts.size();
    M fore=at(-Y*6)*rx(pi/2);
    cyl(fore,1.744,11.99,Black,36);
    for(int i=0;i<8;i++){
        M p=ry(tau*i/8)*at(V{0,-6.32,1.857});
        cyl(p*rx(pi/2),.302,9.64,Dark,14);
        cyl(p*at(Y*1.08f)*rx(pi/2),.361,5.87,Silver,14);
        for(int k=0;k<3;k++)cyl(p*at(-Y*(2.172f+k*.31f))*rx(pi/2),.39,.224,Brass,14);
    }
    for(int k=0;k<6;k++){
        M brace=fore*at(Z*(k*1.348f-3.25f));
        ring(brace,2.627,2.04,.476,k%2?Steel:Slate,28);
    }
    for(float side:{-1.f,1.f}){
        M plate=m*at(V{side*2.458f,-6.42,.26})*ry(side*pi*.5)*rx(-.11);
        polygon(plate,{{-2.461,-3.1},{-.96,-5.96},{1.747,-5.4},{3.124,.22},{2.86,4.523},{-2.51,3.56}},1.37,Blue,.131,.041,true);
        polygon(plate*at(Z*.771f),{{-1.816,-2.834},{-.87,-4.921},{.372,-4.677},{1.767,3.762},{-1.654,3.084}},.314,Slate,.073,.19,true);
        line(plate,V{-.91,-4.366,.963},V{-1.324,2.855,.963},.227,.036,Red);
        for(int i=0;i<12;i++)box(plate*at(V{.026f,i*.481f-2.51f,.947})*rz(.09),V{1.318,.081,.056},Dark,.011);
    }
    M guard=m*at(V{.596,-6.916,2.6})*ry(.137)*rx(-.061);
    polygon(guard,{{-1.744,-4.576},{1.319,-5.131},{2.21,4.462},{-1.923,4.021},{-1.327,.741}},1.194,Blue,.129,.083,true);
    line(guard,V{-1.667,3.93,.613},V{-1.179,.718,.613},.26,.065,Red);
    line(guard,V{-1.179,.718,.613},V{-1.474,-4.376,.613},.26,.065,Red);
    line(guard,V{-1.54,3.84,.613},V{2,4.174,.613},.27,.064,Red);
    for(int j=0;j<4;j++)box(guard*at(V{.612f,-2.26f+.231f*j,.626})*rz(.12),V{1.96,.115,.065},Steel,.009);
    lamp(guard*at(V{.273,2.971,.664}),4,.104,Backlight);
    // 检修锁座与上方护板一同锻形，使其根部坐在甲皮上。
    M latch=guard*at(V{.021,-.276,.601});
    box(latch,V{1.146,.91,.126},Dark,.029,.169);
    box(latch*at(Z*.077f),V{.87,.269,.058},Code,.011);
    for(int k=0;k<4;k++)bolt(latch*at(V{.419f*(k%2?1:-1),.263f*(k<2?1:-1),.074}),.043f);
    for(int k=0;k<3;k++)ring(at(V{0,-11.47f-k*.31f,0})*rx(pi/2),2.103f-.157f*k,1.21,.269,k==1?Silver:Dark,36);
    joint(m*at(V{1.798,-11.706,0})*ry(pi*.5),1.003,Brass);
    // 护腕外壳在肘部宽厚，腕部收拢，压边沿着受力方向延伸。
    auto guardSide=[](float u,float v,float d){
        float a=(-1.166f+1.956f*u);
        float y=mix(-11.694f+1.066f*cosf(a),-1.088f+.715f*sinf(2.41f*a),v);
        float x=3.68f+.387f*sinf(pi*v)-.107f*a+.051f*v;
        return V{(x+d)*cosf(a),y,.274f+(3.776f+d)*sinf(a)};
    };
    skin(m,42,31,guardSide,BluePlate,.296,-1);
    // 两片带弧度的复合装甲贴合肘上缘。根部护圈和锁扣分开加工，腕部留滑轨开口。
    skin(m,11,13,[&](float u,float v,float d){
        float arc=.121f+.43f*u+.037f*ease(.6f,1.f,v);
        return guardSide(arc,.034f+.888f*v+.046f*u,d+.138f+.082f*sinf(v*pi));
    },Blue,.247,-1);
    for(float a:{.163f,.517f}){
        for(int j=0;j<13;j++){
            float v=.112f+.062f*j;
            float arc=a+.037f*ease(.6f,1.f,v);
            M lug=m*at(guardSide(arc,v,.147f+.082f*sinf(v*pi)))*ry(pi*.5f+1.166f-1.956f*arc);
            cyl(lug,.062,.043,Dark,8);
            bolt(lug*at(Z*.014f),.041,Steel);
        }
    }
    // 检修钢印与两段磨损刻度，贴在护腕曲面上，不形成独立投影。
    patch(m,14,7,[&](float u,float v){
        float f=.59f+.26f*u;
        return guardSide(.31f+.077f*v,f,.167f+.082f*sinf(f*pi));
    },Code);
    for(int k=0;k<3;k++){
        skin(m,2,12,[&](float u,float v,float d){
            float f=.15f+.231f*v;
            return guardSide(.251f+k*.019f+.009f*u,f,.158f+.082f*sinf(f*pi)+d);
        },k==1?Slate:Dark,.028,-1);
    }
    // 外侧长护板两条起筋在腕口合流。钢质顶边留窄缝，两排沉头螺栓与轨道平行。
    for(int band=0;band<2;band++){
        float a=band?.833f:.711f;
        auto lip=[&](float u,float v,float d){
            float joint=.061f*(1-v)*(1-v)-.014f*v;
            float cover=(band?.139f:.081f)*sinf(u*pi*.841f);
            return guardSide(a+u*.079f+joint,.007f+.977f*v,d+.034f+cover);
        };
        skin(m,7,28,lip,band?Blue:Slate,.091,-1);
        patch(m,2,23,[&](float u,float v){return lip(.27f+.216f*u,v,.011f);},band?Oxide:Steel,-1);
        for(int k=0;k<6;k++){
            float y=.041f+.167f*k;
            skin(m,4,2,[&](float u,float v,float d){return lip(u,y+.007f*v,d+.019f);},Dark,.053,-1);
        }
    }
    for(float u:{.084f,.652f,.951f})for(int h=0;h<21;h++){
        float t=(h+.5f)/21;
        bolt(m*at(guardSide(u,t,.019))*ry(pi*.5f+1.166f-1.956f*u),.043f,Oxide);
    }
    M elbowShroud=m*at(V{2.617,-1.091,-.134})*ry(pi*.5f)*rx(-.147f);
    polygon(elbowShroud,{{-2.994,-.697},{-2.947,1.123},{-1.716,2.53},{.911,2.46},{2.14,1.518},{2.166,-.782},{.817,-2.128},{-1.61,-1.631}},1.92,Blue,.251,.19,true);
    M cuff=m*at(V{.261,-.69,2.394})*rx(-.193f)*ry(.289f);
    polygon(cuff,{{-2.83,.976},{-2.627,-1.78},{-1.71,-2.343},{1.114,-2.311},{2.419,-1.469},{2.47,.53},{1.804,1.11},{-2.451,1.53}},1.237,Blue,.207,.081,true);
    polygon(cuff*at(Z*.62f),{{-2.43,.68},{-2.132,-1.217},{-1.46,-1.942},{.902,-2.011},{1.916,-1.327},{2.216,.346},{1.656,.832},{-2.11,1.144}},.17,BluePlate,.117,.077,true);
    M bearing=elbowShroud*at(V{.776f,.311f,j?1.026f:.671f});
    ring(bearing,1.161,.886,.257,Black,40,.089);
    ring(bearing*at(Z*.117f),1.036,.934,.144,Oxide,36,.021);
    cyl(bearing*at(Z*.122f),.876,.061,BluePlate,32);
    ring(bearing*at(Z*.19f),.637,.574,.119,Dark,32);
    bolts(bearing*at(Z*.227f),.846,8,.079,Oxide);
    for(int h=0;h<3;h++){
        M nav=m*at(guardSide(.431f+h*.038f,.844f,.032f))*ry(1.846);
        cyl(nav,.071,.066,Oxide,10,.011);
    }
    // 弧形护腕向前伸到腕轴之前。银边留出真实接缝，由独立压条与沉头螺钉固定。
    for(int n=0;n<9;n++){
        float from=.124f*n;
        auto strip=[&](float u,float v,float d){
            float t=from+u*.122f;
            float a=.519f-.219f*t+.052f*(1-v);
            float width=4.12f+.294f*sinf(t*pi)-.21f*t;
            float r=width+d-.073f*powf(sat(1.f-25.f*min(u,1.f-u)),2.f);
            return V{r*cosf(a),.251f-11.166f*t,.266f+r*sinf(a)};
        };
        skin(m,13,3,strip,n%3==0?Oxide:Steel,.169f,1);
        for(float edge:{.073f,.911f}){
            V a=strip(edge,.476f,.029f);
            bolt(m*aim(a,strip(edge,.476f,.119f)-a),.047,Dark);
        }
        skin(m,13,2,[&](float u,float v,float d){return strip(u,1.01f+v*.311f,d+.016f);},BluePlate,.133f,1);
    }
    // 近臂肘盖分成上下两片，下缘的小孔给压条和伸缩套让位。
    M cowl=m*at(V{2.691f,-.139f,3.377f})*ry(.963f)*rx(.16f)*rz(-.061f);
    polygon(cowl,{{-1.341,-1.041},{.973,-1.277},{1.151,1.36},{.616,1.921},{-.973,1.774},{-1.51,.747}},.717,Blue,.143,.214,true);
    polygon(cowl*at(Z*.382f),{{-1.116,-.88},{.879,-1.11},{1.013,1.31},{.617,1.771},{-.956,1.64},{-1.391,.71}},.131,BluePlate,.053,.194,true);
    line(cowl,V{1.019,1.071,.43},V{.929,-1.129,.47},.039,.046,Steel);
    for(int k=0;k<5;k++)bolt(cowl*at(V{-.86,-.731f+.511f*k,.471}),.043,Dark);
    for(size_t i=start;i<verts.size();i++){
        Vertex& vert=verts[i];
        V p=v(vert.pos);
        float a=.647f+.194f*ease(-12.1f,-4.f,p.y)+.092f*ease(-4.f,-1.f,p.y);
        V k=V{a,1.f,a*(.866f+.16f*ease(.01f,-2.1f,p.z))};
        vert.pos=q(p*k,vert.pos.w);
        vert.normal=q(norm(v(vert.normal)/k),vert.normal.w);
    }
    // 外侧压条和钢护圈等宽锻造。钢面高出蓝漆面，压边分段咬合，不随透视改变宽度。
    if(!j){
        // 右肘外侧轴承收进承力罩，装甲的下缘从肘根沿腕轴收拢。每块独立锻板保留接缝。
        auto slab=[](float u,float v,float d){
            float aft=ease(.71f,.974f,u);
            float fore=1.-ease(.0f,.111f,u);
            float y=1.813f-11.946f*u+.73f*aft*(1.-v)+.069f*sinf(2*pi*u);
            float z1=1.47f-.394f*u-.116f*sinf(pi*u);
            float z0=-2.114f+.799f*u+.319f*ease(.41f,.493f,u)+2.029f*ease(.75f,1.016f,u)+.714f*fore;
            float z=mix(z0,z1,v);
            float x=3.571f+.19f*ease(-.017f,.187f,u)-.12f*ease(.221f,.326f,u)
                -.914f*ease(.526f,1.041f,u)-.039f*sinf(u*2.f*pi);
            float curl=.167f*ease(1.f,2.19f,-z)+.233f*fore+.169f*ease(.80f,.96f,u);
            return V{x-.026f*z*z-.137f*ease(.711f,1.f,v)+d-curl,y,z};
        };
        skin(m,83,12,[&](float u,float v,float d){return slab(u,v,d-.117f);},Dark,.317f,-1);
        for(int seg=0;seg<3;seg++){
            float s0=seg==0?.013f:seg==1?.314f:.759f;
            float s1=seg==0?.311f:seg==1?.756f:.986f;
            auto topFace=[&](float u,float v,float d){
                float drift=(seg==0?.018f*u:seg==1?.018f*(1.-u)-.021f*u:-.021f*(1.-u))*(v-.493f);
                return slab(mix(s0,s1,u)+drift,v,d+.067f*ease(0,.05f,v));
            };
            skin(m,29,17,topFace,BluePlate,.241f,-1);
            for(int edge=0;edge<2;edge++)for(int k=0;k<7;k++){
                float u=.058f+.146f*k,v=edge?.91f:.104f;
                V c=topFace(u,v,.003f);
                if((seg==2&&v<.5f)||(k>3&&seg==2))continue;
                bolt(m*aim(c,topFace(u,v,.019f)-c),.027f,k%4?Dark:Oxide);
            }
        }
        // 下部格栅是行程检修口。在雨幕下，斜面先接住回闪，再显露较暗的窄排水孔。
        auto lip=[&](float u,float v,float d){
            return slab(.271f+.182f*u,.047f+.078f*v,d+.101f-.016f*v+.017f*sinf(pi*v));
        };
        skin(m,19,4,lip,Slate,.126f,-1);
        for(int k=0;k<8;k++){
            float a=k/8.f;
            skin(m,5,3,[&](float u,float v,float d){return lip(a+.014f+.094f*u,.071f+.823f*v,d+.031f);},k<2?Dark:Oxide,.093f,-1);
        }
        for(int n=0;n<17;n++){
            int j=n%3;
            float u=.482f+.0133f*n;
            V c=slab(u,.043f,-.631f);
            c.z-=.533f+.023f*float(j);
            M slot=m*at(c)*ry(pi*.5f+.181f)*rz(pi*.5f-.181f);
            box(slot,V{.133,.417,.366},Dark,.033);
            box(slot*at(Z*.201f),V{.074,.354,.046},j?Slate:Steel,.013);
        }
        for(float x:{2.39f,2.47f}){
            M pipe=m*at(V{x,-5.197,-2.35});
            rod(pipe,V{0,-1.66,.561},V{.117,.813,-.278},.077,x<2.4f?Oxide:Silver,12);
        }
        auto flange=[](float t,float v,float d){
            float y=.493f-10.826f*t;
            float z=1.594f-.516f*t-.063f*sin(pi*t)+v*.158f;
            float x=3.426f+.202f*ease(.0f,.19f,t)-.148f*ease(.194f,.31f,t)
                -.781f*ease(.54f,1.066f,t)-.028f*sinf(2*pi*t);
            x+=.021f*sinf(pi*v)+d-.056f*v;
            return V{x,y,z};
        };
        skin(m,65,2,[&](float u,float v,float d){return flange(u,-.261f+1.523f*v,d-.043f);},Dark,.36,-1);
        for(int n=0;n<10;n++){
            float t=n*.0999f;
            auto rail=[&](float u,float v,float d){
                float s=t+.0973f*u;
                float land=.066f*sinf(v*pi*.831f);
                float end=.047f*powf(sat(1-22*min(u,1-u)),2.f);
                return flange(s,v,d+land-end);
            };
            skin(m,11,6,rail,n==3||n==6?Oxide:Steel,.163,-1);
            for(float t:{.126f,.811f}){
                V p=rail(t,.276,.013);
                M ring=m*aim(p,rail(t,.276,.081)-p);
                cyl(ring,.029,.027,Dark,12,.006);
                bolt(ring*at(Z*.007f),.016,Oxide);
            }
            skin(m,12,3,[&](float u,float v,float d){
                return flange(t+.0984f*u,1.139f+v*1.22f,d-.017f+.091f*sinf(pi*v));
            },BluePlate,.14,-1);
        }
        // 肘盖上角为较厚的圆弧，内侧的银色压边折向腕部，给掠过甲板的斜光留出高光。
        V right=norm(V{.253,-1.,-.093}),out=norm(V{.961,.262,-.322});
        V up=norm(cross(right,out));
        M dome=m*axes(right,up,norm(cross(up,right)),V{2.481,-.297,3.338});
        polygon(dome,{{-1.941,-.634},{-1.876,.679},{-1.39,1.014},{.96,.97},{1.316,.659},{1.331,.221},{.956,-.84},{-1.438,-.936}},.864,Blue,.139,.093,true);
        polygon(dome*at(Z*.411f),{{-1.74,-.463},{-1.738,.56},{-1.29,.893},{.891,.839},{1.201,.577},{1.23,.27},{.86,-.719},{-1.296,-.781}},.159,BluePlate,.061,.06,true);
        line(dome,V{1.316,.309,.349},V{.947,-.871,.37},.047,.111,Silver);
        for(int k=0;k<5;k++)bolt(dome*at(V{.741f-.476f*k,.749,.489}),.031,Steel);
        // 沉槽底面的细金属反光和两角的红色记号。
        M label=m*axes(-Y,Z,X,V{3.499,-.29,1.991});
        box(label,V{.449,.328,.076},Slate,.022,.061);
        box(label*at(Z*.033f),V{.317,.119,.043},Black,.014,.047);
        box(label*at(V{-.096,.021,.059}),V{.097,.041,.034},Red,.006);
        box(label*at(V{.071,.021,.059}),V{.066,.041,.034},Steel,.006);
        // 延伸的硬质压条从手肘滑到腕部，下面是排水槽。压条侧面受指套投影影响。
        if(palmDetail){
            auto lip=[](float u,float v,float d){
                float y=mix(1.323f,-10.096f,u);
                float z=1.047f-.207f*u-.117f*sinf(pi*u)+v*.119f;
                float x=3.832f-.141f*u-.91f*ease(.52f,1.029f,u)+d+.017f*sinf(v*pi);
                x-=.186f*ease(.163f,0.f,u);
                x-=.627f*ease(.78f,1.f,u)*ease(0.f,1.f,v);
                return V{x,y,z};
            };
            for(int i=0;i<7;i++){
                float s=i/7.f+.001f;
                skin(m,14,4,[&](float u,float v,float d){return lip(s+.141f*u,v,d);},i==3?Steel:BluePlate,.137f,-1);
                for(float u:{.079f,.919f}){
                    V p=lip(s+.141f*u,.531f,.026f);
                    bolt(m*aim(p,X),.034,Oxide);
                }
                skin(m,14,2,[&](float u,float v,float d){return lip(s+.141f*u,1.21f+.713f*v,d-.064f);},Black,.161f,-1);
            }
        }
        if(palmDetail){
            // 高位在肘根处折入下沿，给身后的肩部留出活动间隙。护板自身变窄时按雅可比矩阵调整法线。
            auto slope=[](float a,float b,float t){float w=ramp(a,b,t);return 6.f*w*(1-w)/(b-a);};
            for(size_t k=start;k<verts.size();k++){
                auto& vertex=verts[k];
                if((int(vertex.pos.w)>>6)!=Fore0)continue;
                V p=v(vertex.pos),axis=v(vertex.normal);
                float a=ease(-4.638f,-.631f,p.y);
                float b=1-.381f*ease(-1.14f,1.171f,p.y);
                float h=a*b;
                float dh=slope(-4.638f,-.631f,p.y)*b-.381f*a*slope(-1.14f,1.171f,p.y);
                float tip=ease(-11.871f,-7.316f,p.y);
                float dt=slope(-11.871f,-7.316f,p.y);
                float wall=ease(.061f,4.116f,p.z);
                float fold=.961f*h+.169f*tip;
                float dy=-(.961f*dh+.169f*dt)*wall;
                float dz=1.f-fold*slope(.061f,4.116f,p.z);
                float envelope=ease(-12.14f,-8.766f,p.y)*(1.-.541f*ease(-3.627f,.37f,p.y));
                float slopeC=slope(-12.14f,-8.766f,p.y)*(1.-.541f*ease(-3.627f,.37f,p.y))-.541f*ease(-12.14f,-8.766f,p.y)*slope(-3.627f,.37f,p.y);
                float swage=ease(-2.74f,.721f,p.z);
                // 腕骨一端略低于肘。用曲率连续的收口替代横向完全对称的排水槽。
                float bevel=.37f*envelope;
                dy-=.37f*slopeC*swage;
                dz-=bevel*slope(-2.74f,.721f,p.z);
                float advance=ease(-12.117f,-10.047f,p.y);
                float nearWrist=1.-ease(-9.937f,-2.176f,p.y);
                float relief=.137f+1.457f*nearWrist;
                float blade=advance*relief;
                float dBlade=slope(-12.117f,-10.047f,p.y)*relief-1.457f*advance*slope(-9.937f,-2.176f,p.y);
                float polish=ease(-2.981f,2.311f,p.z);
                dy-=.49f*dBlade*polish;
                dz-=.49f*blade*slope(-2.981f,2.311f,p.z);
                axis.z/=dz;
                axis.y-=dy*axis.z;
                vertex.pos.z=p.z-fold*wall-bevel*swage-.49f*blade*polish;
                vertex.normal=q(norm(axis),vertex.normal.w);
            }
        }
        if(palmDetail){
            // 前臂根部的厚挡水板在肘下形成阴影。前缘金属包边随臂板收窄，开槽与下方的弯轨保持间隙。
            auto deflector=[](float u,float v,float d){
                float y=-1.231f-8.461f*u+.141f*v*(.5f-u);
                float fore=ease(.286f,1.21f,u);
                float aft=1.f-ease(.021f,.253f,u);
                float x=3.764f-.837f*fore-.197f*v*v-.171f*aft+.066f*sinf(pi*v);
                float upper=1.454f+.049f*aft-.417f*u-.097f*fore+.091f*sinf(pi*u)+.027f*ease(.777f,1.f,u);
                // 折边后倾，随腕缘的排水槽向下收。上唇和下边条之间始终留一线遮阴。
                x+=.123f*v*(1.f-aft);
                float lower=.284f-.271f*fore+.361f*aft+.087f*ease(.763f,.969f,u);
                float z=mix(lower,upper,v);
                return V{x+d,y,z};
            };
            skin(m,68,13,[&](float u,float v,float d){return deflector(u,v,d-.119f);},Black,.241,-1);
            for(int k=0;k<5;k++){
                float a=.201f*k;
                auto edge=[&](float u,float v,float d){
                    return deflector(a+.196f*u+.011f*(v-.531f),v,d+.038f+.043f*sinf(pi*u));
                };
                skin(m,19,12,edge,k==4?Slate:BluePlate,.184,-1);
                skin(m,19,5,[&](float u,float v,float d){return edge(u,.054f+.131f*v,.047f*sinf(pi*v)+.029f+d);},k==1?Slate:Steel,.069f,-1);
                skin(m,19,4,[&](float u,float v,float d){return edge(u,.869f+.146f*v,.031f+.071f*sinf(pi*v)+d);},k==2?Oxide:Blue,.079f,-1);
                skin(m,29,5,[&](float u,float v,float d){return edge(u,.913f+.073f*v,.113f+d);},Slate,.081f,-1);
                // 折弯外缘有一条磨亮的合金边。压板在段落接合处下沉，螺钉齐平。
                skin(m,33,4,[&](float u,float v,float d){return edge(u,.98f+.027f*v,.129f+.021f*sinf(pi*v)+d);},Steel,.074f,-1);
                skin(m,35,5,[&](float u,float v,float d){
                    float waterline=.583f+.154f*v+.016f*sinf(pi*u);
                    return edge(u,waterline,.017f+.031f*sinf(pi*v)+d);
                },k==2||k==3?CastIron:BluePlate,.083f,-1);
                for(float u:{.11f,.147f,.853f,.89f}){
                    V p=edge(u,.838f,.103f);
                    bolt(m*aim(p,X),.0183f,Oxide);
                }
                for(float h:{.078f,.93f}){
                    V p=edge(h,.69f,.031f);
                    bolt(m*aim(p,X),.037f,Oxide);
                }
            }
            // 外端护板的回折部包住轴带。侧边只留一道细银压边，外漆挡住大部分活塞。
            auto arched=[](float u,float v,float d){
                float r=1.f-ease(.04f,.275f,u);
                float front=ease(.629f,.967f,u);
                float fl=1.-ease(.123f,.911f,v);
                float x=3.51f+.211f*fl-.481f*r-.149f*front+.061f*sinf(pi*v);
                float y=1.316f-1.93f*u+.057f*v-.113f*ease(.587f,.911f,v);
                float z=mix(1.041f+.26f*r+.083f*front,3.074f-.217f*r-.326f*front-.191f*u,v);
                return V{x-.316f*v*v+d-.141f*front,y,z};
            };
            skin(m,37,16,arched,BluePlate,.29,-1);
            skin(m,27,5,[&](float u,float v,float d){
                return arched(u,.441f+.081f*v,d+.026f+.037f*sinf(pi*v));
            },Blue,.084f,-1);
            skin(m,29,4,[&](float u,float v,float d){
                return arched(u,.017f+.041f*v,d+.029f+.049f*sinf(pi*v));
            },Dark,.137f,-1);
            for(int k=0;k<8;k++){
                V p=arched(.076f+.124f*k,.864f,.011f);
                bolt(m*aim(p,X),.041,Oxide);
            }
            // 前臂迎风面由六段压条连成。末段沿腕口降低，外层覆盖银灰防蚀漆，铆钉周围都露出旧底色。
            auto railCap=[](float u,float v,float d){
                float y=1.436f-8.819f*u;
                float y0=ease(.036f,.307f,u);
                float y1=ease(.79f,1.f,u);
                float x=3.874f+.111f*y0-.386f*y1-.036f*sinf(3*pi*u);
                float upper=.601f+.041f*y0-.113f*y1-.087f*u;
                // 上侧包边与腕甲的主斜面齐平。内侧向上折返，在灯带下方留出暗的泄水口。
                float w=.183f+.093f*y0-.043f*y1;
                float z=upper+.057f+.076f*y0-.013f*y1+w*(v-.503f)+.061f*sinf(pi*u);
                return V{-x-d-.034f*sinf(pi*v)+.067f*v+.031f*sinf(1.7f*pi*u)*v,y,z};
            };
            skin(I,77,6,[&](float u,float v,float d){return railCap(u,1.542f*v-.314f,d-.053f);},Dark,.271f);
            constexpr float split[]={.003f,.113f,.289f,.434f,.62f,.802f,.923f,.996f};
            for(int i=0;i<7;i++){
                auto strip=[&](float u,float v,float d){
                    float a=mix(split[i]+.003f,split[i+1]-.004f,u);
                    return railCap(a,v,d+.017f+.019f*sinf(pi*u));
                };
                skin(I,23,12,strip,i==1?Steel:Silver,.097f);
                // 铝青铜止水唇由氧化银条遮住大半，冲刷磨出的细边露出暖色。
                skin(I,34,3,[&](float u,float v,float d){return strip(u,.047f+.061f*v,d+.011f);},i%3==1?Steel:Brass,.024f);
                skin(I,28,3,[&](float u,float v,float d){return strip(u,.917f+.033f*v,d+.009f);},Steel,.023f);
                for(float u:{.081f,.904f})bolt(aim(strip(u,.434f,.006f),-X),.018f,Oxide);
            }
            // 肘轴旁的两只承压盖下沉到侧甲里，圆盖有凹槽和不等距排水孔。
            for(int j=0;j<2;j++){
                M port=at(V{-3.627f,1.149f-.971f*j,-1.277f-.133f*j})*ry(-pi*.5f);
                cyl(port,.617f,.354f,Dark,33,.041f);
                ring(port*at(Z*.169f),.569f,.471f,.151f,Oxide,37,.026f);
                cyl(port*at(Z*.172f),.462f,.117f,BlackPlate,37,.047f);
                bolts(port*at(Z*.249f),.521f,11,.031f,Slate);
                M screw=port*rz(.894f*j+.216f)*at(Z*.231f);
                box(screw,V{.213,.054,.019},Steel,.013f,.014f);
            }
            // 两道圆盖之间有一块共用的压檐。在入水侧切成斜口，让上方板材径流流向两侧。
            M inset=axes(-Y,Z,-X,V{-3.817f,.841f,-.411f})*rz(-.101f);
            polygon(inset,{{-1.183f,.277f},{.234f,.171f},{.793f,-.191f},{.817f,-.473f},{-.617f,-.117f},{-1.244f,-.461f}},.183f,BlackPlate,.071f,.031f,true);
            for(float y:{-.47f,.33f})bolt(inset*at(V{y,-.016,.111}),.026f,Oxide);
            // 腕侧的检修板用两道弯折接缝封边，短导轨在两端压入侧甲，避免由干净的直线切开大块金属。
            auto flank=[](float u,float v,float d){
                float y=-.677f-6.196f*u+.094f*v-.213f*(1-v)*u;
                float z=.677f-2.243f*(1-v)+.097f*ease(.711f,1.f,u)+.186f*u*u;
                float x=3.76f+.068f*sinf(pi*u)-.27f*ease(.671f,1.f,u)-.119f*(1-v)*(1-v)+.047f*v;
                return V{-x-d,y,z};
            };
            for(int i=0;i<4;i++){
                constexpr float band[]={.016f,.263f,.517f,.753f,.991f};
                float gain=.043f+.031f*sinf(i*1.442f);
                auto face=[&](float u,float v,float d){
                    float a=mix(band[i],band[i+1]-.004f,u)+.064f*(1.-v)*ease(.581f,1.f,band[i]);
                    return flank(a,v,d+gain+.033f*sinf(pi*u)*sinf(pi*v));
                };
                skin(I,15,21,face,BluePlate,.231f);
                skin(I,13,3,[&](float u,float v,float d){return face(u,.603f+.012f*v,.017f+d);},BlackPlate,.044f);
                for(float v:{.071f,.541f,.676f,.959f}){
                    for(float u:{.081f,.943f})bolt(aim(face(u,v,.007f),-X),.024f,Oxide);
                }
            }
            M tab=axes(-Y,Z,-X,V{-3.939f,-4.176f,-.397f})*rz(.061f);
            box(tab,V{.43,.059,.041},Oxide,.017f,.021f);
            box(tab*at(V{-.043,.01,.023}),V{.279,.034,.024},Steel,.011f);
            // 右臂受力板下沿加一处拆装座。长孔切成不同宽度，两端的锁紧钩从包边中露出。
            M service=axes(-Y,Z,-X,V{-3.413,-1.949,-1.971})*rz(.037f)*rx(.446f);
            polygon(service,{{-1.63,-.117},{-.983,-.229},{1.346,-.19},{1.639,.184},{.737,.274},{-1.446,.179}},.379,Dark,.053,.031,true);
            box(service*at(V{.081,.067,.189}),V{2.419,.243,.094},Slate,.039,.033);
            for(int n=0;n<11;n++){
                M lip=service*at(V{-.916f+n*.197f,.039f,.244f});
                box(lip,V{.157,.157,.037},n%3?Slate:Oxide,.014,.021);
                box(lip*at(V{.011,-.056,.029}),V{.146,.041,.044},n%3?Oxide:Steel,.017,.009);
            }
            for(float side:{-1.f,1.f}){
                M hook=service*at(V{side*1.267f,-.076,.199});
                box(hook,V{.231,.271,.211},Blue,.059,.057);
                bolt(hook*at(Z*.099f),.069,Steel);
            }
            // 与检修座平行的薄板沉入底层，窄槽中间保留下缘被水打亮的一道素钢。
            box(service*at(V{.176,-.091,.254}),V{1.637,.036,.069},Steel,.014,.021);
            box(service*at(V{.176,.101,.253}),V{1.771,.034,.066},Oxide,.014,.021);
            for(int n=0;n<13;n++){
                M rail=service*at(V{-.291f+.099f*n,.071,.303});
                box(rail,V{.027,.084,.024},Black,.006,.007);
            }
            // 肘盖上的三角止动标，压入边框内，漆膜磨到金属的地方只占细小的一圈。
            M badge=axes(-Y,Z,-X,V{-3.786f,.631f,1.436f})*ry(-.136f)*rx(.191f);
            polygon(badge,{{-.347,-.156},{.051,-.189},{.244,.177},{-.136,.161}},.106,Slate,.021,.063,true);
            polygon(badge*at(Z*.051f),{{-.257,-.109},{.004,-.111},{.161,.104},{-.076,.117}},.061,BlackPlate,.014,.027,true);
            ring(badge*at(V{-.036,.011,.089}),.091,.071,.036,Steel,17,.006);
            for(int k=0;k<2;k++)bolt(badge*at(V{-.036f+k*.141f,-.039f+.031f*k,.089}),.024,Oxide);
            // 前臂护甲的斜红边沿着分段外壳渐渐埋入腕口。齿槽处留有缺口。
            auto vermilion=[](float u,float v,float d){
                float y=-2.617f-6.081f*u;
                float z=-1.994f+.936f*u+.083f*v-.117f*ease(.573f,.911f,u);
                float x=-3.784f+.191f*(1.f-u)+.517f*ease(.437f,1.016f,u)-.083f*sinf(pi*u);
                return V{x-d+.14f*(1.f-ease(.191f,.51f,u)),y,z};
            };
            for(int n=0;n<5;n++)skin(I,13,5,[&](float u,float v,float d){
                return vermilion(n*.2f+.196f*u,v,d+.043f*sinf(pi*u));
            },Red,.111,-1);
            // 肘板侧面的短立筋由底边起弧，到上端渐渐沉进同一片冲压板。
            auto clasp=[](float u,float v,float d){
                float z=.376f-2.096f*u;
                float y=.489f-.214f*u-.189f*v;
                float x=-3.766f-.109f*sinf(pi*u)+.153f*ease(.637f,1.f,u)-.043f*sinf(pi*v);
                return V{x-d,y,z};
            };
            // 腕轴背面的三联缓冲套在起手时从画面左边露出来，随后跟着前臂转到底面。
            // 三个油缸与有倒角的压盖共用轴线，带凹槽的卡环用独立的圆周段围住活塞。
            M clips=at(V{-.207f,-9.981f,-2.937f})*rz(-.076f)*rx(-.381f);
            box(clips*at(V{0,-.051,.201}),V{2.879,.907,.831},BlackPlate,.136,.203);
            for(int k=0;k<3;k++){
                float w=.826f*(k-1);
                float roll=.243f*(k-1);
                M socket=clips*at(V{w,-.937f+.091f*roll,.047f+.09f*w*w})*ry(roll)*rx(pi*.5f);
                cyl(socket,.286f,2.043f,Slate,29,.056f);
                cyl(socket*at(Z*.611f),.241f,.819f,k==2?Steel:CastIron,29,.027f);
                ring(socket*at(Z*.763f),.362f,.211f,.121f,k==2?Silver:Oxide,32,.026f);
                cyl(socket*at(Z*.991f),.277f,.317f,Oxide,24,.031f);
                for(int n=0;n<3;n++){
                    float h=-.661f+.271f*n;
                    ring(socket*at(Z*h),.353f,.256f,.163f,n==1?Blue:Steel,31,.031f);
                    ring(socket*at(Z*(h+.103f)),.314f,.254f,.037f,Black,31,.011f);
                }
                ring(socket*at(Z*.33f),.336f,.217f,.113f,BluePlate,37,.026f);
                ring(socket*at(Z*.407f),.331f,.247f,.041f,Oxide,37,.013f);
                for(float w:{-.169f,.169f}){
                    box(socket*at(V{w,-.233,.317}),V{.081,.121,.873},Dark,.016,.023);
                    bolt(socket*at(V{w,-.296,.063})*rx(pi*.5f),.044f,Steel);
                }
            }
            for(int j=0;j<3;j++){
                M rail=clips*at(V{.023f,.113f+.191f*j,-.291f});
                box(rail,V{2.641,.136,.244},j==1?Slate:Oxide,.047f,.077f);
                box(rail*at(V{-.133f,.029f,-.133f}),V{2.136,.044,.06},Silver,.014f,.021f);
                for(float x:{-1.241f,1.241f})bolt(rail*at(V{x,-.016,-.12})*ry(pi),.047f,Steel);
            }
            for(float dir:{-1.f,1.f}){
                V u={.832f*dir,-9.631,-3.077},v={1.716f*dir,-7.341,-2.761};
                rod(I,u,v,.162f,Dark,19);
                rod(I,mix(u,v,.617f),v,.187f,Blue,19);
                M shoe=aim(v,V{dir*.21f,-.166f,-.91f});
                box(shoe,V{.467,.751,.431},Slate,.071f,.131f);
                ring(shoe*at(Z*.214f),.214,.136,.143,Steel,22,.037f);
                bolt(shoe*at(Z*.227f),.101f,Dark);
            }
            skin(I,27,7,clasp,Blue,.166,-1);
            skin(I,21,3,[&](float u,float v,float d){return clasp(u,.291f+.164f*v,.029f+d);},Slate,.047,-1);
        }
    }
    if(palmDetail&&j){
        // 松掌时从肩下露出的左肘背面。双联液压筒嵌在相邻护板之间，活塞与壳体分别接光。
        bone=Fore1;
        auto backing=[](float u,float v,float d){
            float a=.211f+1.114f*u+.079f*(1-v);
            float waist=ease(.11f,.93f,v);
            float neck=1.f-ease(.03f,.381f,v);
            float y=mix(-9.191f,-.337f,v)+.76f*u-.42f*sinf(pi*u)*v;
            float r=3.281f+.19f*waist+.236f*sinf(pi*v)-.296f*neck;
            r+=.199f*sinf(pi*u)-.17f*ease(.789f,1.f,v);
            return V{-(r+d)*sinf(a),y,-(r+d)*cosf(a)};
        };
        skin(I,26,37,backing,Dark,.336f,1);
        // 沿肘轴的方向留出两条排水槽。板边折向内侧，拼接处露出一条弧光。
        for(int side=0;side<2;side++){
            auto fair=[&](float u,float v,float d){
                float lo=side?.731f:.006f;
                float hi=side?.973f:.336f+.094f*ease(.657f,.99f,v);
                float x=mix(lo,hi,u);
                float h=.013f+.951f*v-.106f*(1.f-u)*(1.f-v);
                float lift=.093f+.131f*sinf(pi*u)+.073f*sinf(pi*v);
                return backing(x,h,d+lift);
            };
            skin(I,17,42,fair,side?Slate:BluePlate,.241f,1);
            skin(I,3,37,[&](float u,float v,float d){
                return fair(.061f+.044f*u,.041f+.881f*v,d+.036f);
            },side?Oxide:Steel,.059f,1);
            for(int k=0;k<7;k++){
                float u=side?.73f:.267f;
                float v=.103f+.14f*k;
                V p=fair(u,v,.046f);
                bolt(aim(p,fair(u,v,.163f)-p),.052f,Oxide);
            }
            for(int k=0;k<3;k++){
                float v=.617f+.09f*k;
                skin(I,12,3,[&](float s,float t,float d){
                    return fair(.191f+.616f*s,v+.057f*t-.054f*s,.027f+d);
                },Black,.064f,1);
            }
        }
        for(int shaft=0;shaft<2;shaft++){
            float u=.469f+.157f*shaft;
            V lo=backing(u,.114f,.396f);
            V hi=backing(u,.938f,.51f);
            V dir0=norm(hi-lo);
            V mid=mix(lo,hi,shaft?.417f:.519f);
            rod(I,lo,hi,.139f,Steel,28);
            rod(I,mid,hi,.207f,Slate,28);
            rod(I,lo-dir0*.191f,lo+dir0*.357f,.22f,Oxide,29);
            for(float h:{.071f,.09f,.877f,.964f}){
                M seat=aim(mix(mid,hi,h),dir0);
                ring(seat,.231f,.187f,.077f,Oxide,24,.011);
            }
            for(V end:{lo,hi}){
                M carrier=aim(end,dir0);
                box(carrier,V{.571f,.617f,.379f},Slate,.051f,.096f);
                for(float x:{-.24f,.24f})bolt(carrier*at(V{x,0,.194}),.049f,Silver);
            }
        }
        // 相对掌心的腕箍有两层，外片遮住内片上缘。向下翻腕时，檐口刚好掠过远处舰灯的反射。
        auto guardLip=[](float u,float v,float d){
            float a=.81f-.393f*u+.197f*(v-.5f)-.073f*sinf(pi*u);
            float r=2.663f+1.473f*u+.447f*sinf(pi*u)+.131f*sinf(pi*v)+d;
            float y=-11.926f+4.383f*u+.113f*v;
            return V{-r*sinf(a),y,-r*cosf(a)};
        };
        skin(I,37,13,guardLip,BluePlate,.431f,-1);
        skin(I,32,4,[&](float u,float v,float d){
            return guardLip(.027f+.919f*u,.111f+.091f*v,.051f+d+.016f*sinf(pi*v));
        },Steel,.091f,-1);
        skin(I,28,3,[&](float u,float v,float d){
            return guardLip(.009f+.957f*u,.716f+.124f*v,.037f+d+.017f*sinf(pi*v));
        },Oxide,.069f,-1);
        for(int n=0;n<3;n++){
            float u0=.021f+.316f*n;
            skin(I,13,5,[&](float u,float v,float d){
                return guardLip(u0+.314f*u,.843f+.116f*v,.041f+d+.024f*sinf(pi*v));
            },n==0?Steel:Silver,.063f,-1);
            V p=guardLip(u0+.113f,.493f,.063f);
            bolt(aim(p,guardLip(u0+.113f,.493f,.39f)-p),.054,Oxide);
        }
        // 腕口护板下的亮边向肘轴延伸，中途由两颗螺栓夹住。掌心包裹左拳时，钢边藏在下方。
        auto skirt=[](float u,float v,float d){
            float y=mix(-8.931f,-2.673f,u)+.116f*v;
            float t=-.944f+.486f*u-.114f*sinf(pi*u)+.244f*(v-.5f);
            float r=3.911f+.427f*sinf(pi*u)-.149f*u+.133f*sinf(pi*v)+d;
            return V{r*sinf(t),y,-r*cosf(t)};
        };
        skin(I,29,13,skirt,Dark,.331f,-1);
        // 排水铆缝把铬边隔成三段，转到下方后光带断在护板的接缝里。
        for(int i=0;i<3;++i){
            float lo=i==0?.081f:i==1?.344f:.731f;
            float hi=i==0?.314f:i==1?.713f:.963f;
            skin(I,17,6,[&](float u,float v,float d){
                float a=mix(lo,hi,u);
                float camber=.131f+.071f*sinf(pi*u);
                return skirt(a,.414f+camber*v+.233f*a,.109f+.073f*sinf(pi*v)+d);
            },Silver,.163f,-1);
        }
        for(float x:{.341f,.771f}){
            V p=skirt(x,.191f,.029f);
            bolt(aim(p,skirt(x,.191f,.161f)-p),.069,Steel);
        }
        auto root=[](float u,float v,float d){
            float z=-2.971f+.773f*ease(.077f,.91f,v)-.721f*sinf(pi*u)-d;
            float x=-3.161f+.671f*v+.341f*sinf(pi*u)+.317f*u;
            float y=-9.671f+4.771f*u+.311f*v;
            return V{x,y,z};
        };
        skin(I,27,13,root,Dark,.437f);
        // 远臂的内侧护板横跨两组液压缸，左拳回落以后露出贴着外沿的窄钢片。
        auto splashGuard=[](float u,float v,float d){
            float a=mix(-1.06f,.347f,u);
            float down=1.f-v;
            float y=-10.716f+(7.941f-.316f*sinf(pi*u))*v+.517f*u;
            float angle=.73f*ease(.13f,.611f,v)-.61f*ease(.693f,1.f,v);
            float r=3.333f+.381f*u+.177f*sinf(pi*u)-.411f*down+angle;
            float x=(r+d)*sinf(a)+.217f*ease(.77f,.99f,v);
            float z=-(r+d)*cosf(a);
            return V{x,y,z};
        };
        skin(I,31,41,splashGuard,BlackPlate,.261f,-1);
        for(int k=0;k<3;k++){
            auto rail=[&](float u,float v,float d){
                float t=.163f+.257f*k+.224f*u-.071f*v;
                float s=.023f+.764f*v+.173f*u*u;
                return splashGuard(t,s,.147f*sinf(pi*v)*sinf(pi*u)+d+.034f);
            };
            skin(I,15,23,rail,k?Dark:Slate,.162f,-1);
            skin(I,4,21,[&](float u,float v,float d){
                return rail(.047f+.041f*u,.127f+.714f*v,.079f+d+.031f*sinf(pi*u));
            },k==1?Silver:Steel,.126f,-1);
            for(float v:{.111f,.317f,.874f}){
                V p=rail(.871f,v,.023f);
                bolt(aim(p,rail(.871f,v,.147f)-p),.061f,Steel);
            }
        }
        // 光线从上方撞在护罩斜口。露出的检修卡扣提供一小片暖色反射。
        auto brow=[](float u,float v,float d){
            float y=-9.171f+6.271f*v-.67f*u;
            float a=.419f+.936f*u;
            float radius=3.311f+.913f*sinf(pi*.841f*v)+.177f*sinf(pi*u)+d;
            return V{radius*sinf(a),y,-radius*cosf(a)};
        };
        skin(I,19,31,brow,BluePlate,.219f,-1);
        for(int i=0;i<3;i++)skin(I,17,6,[&](float u,float v,float d){
            return brow(.036f+.869f*u,.117f+.336f*i+.061f*v+.061f*u,.087f+.073f*sinf(pi*v)+d);
        },i==1?Dark:Slate,.11f,-1);
        // 左腕卸力后，正对镜头的是一段包到肘外侧的斜箍，卡座和气隙把反射分成四截。
        auto collar=[](float u,float v,float d){
            float a=-.39f+1.516f*u;
            float y=-5.711f+1.211f*u+.297f*sinf(2.731f*u)+.813f*(v-.5f);
            float radius=3.712f+.249f*sinf(pi*u)+.113f*sinf(pi*v)+d;
            return V{-radius*sinf(a),y,-radius*cosf(a)};
        };
        skin(I,43,18,collar,Dark,.327f,1);
        for(int k=0;k<4;k++){
            auto lip=[&](float u,float v,float d){
                return collar(.013f+.249f*k+.224f*u,.113f+.817f*v,.041f+.117f*sinf(pi*u)+d);
            };
            skin(I,13,13,lip,k<2?Blue:BluePlate,.174f,1);
            skin(I,14,4,[&](float u,float v,float d){
                return lip(.031f+.934f*u,.037f+.213f*v,.041f+.044f*sinf(pi*v)+d);
            },k==3?Slate:Steel,.116f,1);
            for(float x:{.131f,.811f}){
                V base=lip(x,.633f,.016f);
                bolt(aim(base,lip(x,.633f,.31f)-base),.049f,Steel);
            }
        }
        // 装甲束带下方的楔形开口，滚轮只在侧视角看见。排水坡面朝腕侧下倾。
        for(int j=0;j<2;j++){
            auto bracket=[&](float u,float v,float d){
                float t=.079f+j*.311f+.277f*u;
                float a=.011f+.947f*t;
                float y=-4.616f+2.217f*v+.147f*t-.5f*u+.711f*v*t;
                float r=3.714f+.327f*sinf(pi*u)+.131f*sinf(pi*v)+d;
                return V{-r*sinf(a),y,-r*cosf(a)};
            };
            skin(I,11,18,bracket,BluePlate,.23f);
            for(int k=0;k<4;k++)skin(I,9,4,[&](float u,float v,float d){
                return bracket(.143f+.761f*u,.219f+.129f*k+.077f*v-.087f*u,.069f+d);
            },k==0?Oxide:Black,.116f);
            skin(I,3,21,[&](float u,float v,float d){
                return bracket(.817f+.097f*u,.041f+.914f*v,.086f+.059f*sinf(pi*u)+d);
            },Steel,.151f);
        }
        // 肘盖外侧的导流楔，有一条凸出的铬钢护边和两条加强筋。
        auto elbow=[](float u,float v,float d){
            float a=mix(.23f,1.373f,u);
            float y=-1.977f+1.777f*v+.677f*u-.073f*sinf(pi*u);
            float r=3.81f+.436f*sinf(pi*u)*sinf(pi*v)+.193f*ease(.371f,.914f,u)-.221f*v;
            return V{-(r+d)*sinf(a),y,-(r+d)*cosf(a)};
        };
        skin(I,29,14,elbow,Blue,.446f,1);
        for(float y:{.073f,.696f,.814f})skin(I,24,3,[&](float u,float v,float d){
            return elbow(.163f+.751f*u,y+.041f*v,.051f+d);
        },y<.1f?Steel:Dark,.077f,1);
    }
}
void Model::hands(int s){
    int j=s>0;
    M m=axes(X*s,Y,Z);
    bone=Hand0+j;
    // 球头周围由止推轴承、分瓣护圈和短行程软管连接。开合时轴承随手腕回转。
    ball(I,V{1.497,1.638,1.406},Oxide,32);
    lathe(I,{{.241,-1.487},{1.316,-1.463},{1.652,-1.216},{1.873,-.626},{1.792,-.427},{1.583,-.369},{1.531,-.316},{1.441,-.196}},Dark,52);
    ring(at(-Z*.627f),1.873,1.428,.341,Blue,56);
    ring(at(-Z*.377f),1.68,1.493,.156,Oxide,56);
    ring(at(-Z*.281f),1.568,1.386,.071,Brass,60,.016);
    for(int i=0;i<21;i++){
        M joint=rz(i*tau/21);
        lathe(joint,{{1.681,-1.152},{1.849,-.831},{1.886,-.641},{1.844,-.59},{1.664,-.613}},i%3==0?Oxide:Slate,5,.013,.276);
        bolt(joint*rz(.143f)*at(V{1.69,0,-.42})*ry(.341f),.066,Steel);
        if(i%2==0)box(joint*rz(.146f)*at(V{1.719,0,-.346}),V{.183,.183,.162},Black,.027);
    }
    for(int i=-3;i<=3;i++){
        float a=.429f*i;
        M loop=m*rz(a);
        hose(loop,V{1.457,.081,-.591},V{1.823,.061,.496},V{1.49,.083,.915},V{.868,.065,1.627},i%2?.081:.121,i%3?Rubber:Steel,14);
        ring(loop*at(V{1.544,.07,-.288}),.151,.071,.119,Oxide,14);
    }
    box(at(Z*1.842f),V{1.968,4.586,3.267},Black,.214,.513);
    M back=m*at(V{.976,.016,1.747})*ry(pi*.5);
    polygon(back,{{-1.869,-1.871},{-.22,-2.405},{1.748,-1.694},{1.672,1.66},{.111,2.144},{-1.612,2.241}},.628,Blue,.092,.081,true);
    for(int k=0;k<4;k++){
        float y=1.703f-k*1.12f;
        M rail=m*at(V{1.311,y,2.033})*ry(pi*.5);
        box(rail,V{2.58,.77,.214},Slate,.058,.217);
        box(rail*at(Z*.124f),V{1.981,.214,.139},Dark,.028,.074);
        // 指根保护条以铰链接到掌骨，单独保留槽口和滚轧反光。
        for(float side:{-1.f,1.f}){
            M linkage=rail*at(V{side*1.003f,.003,.101});
            ring(linkage*at(Z*.023f),.191,.119,.073,Oxide,22,.011);
            ring(linkage*at(Z*.044f),.138,.11,.091,Dark,14,.012);
            box(rail*at(V{-.024,side*.216f,.122}),V{1.591,.036,.091},Oxide,.009);
        }
        for(int j=0;j<12;j++){
            M slit=rail*at(V{(j-5.5f)*.141f,0,.209f})*rz(.174f);
            box(slit,V{.051,.16,.051},Black,.012);
        }
        for(float side:{-1.f,1.f})box(rail*at(V{0,.264f*side,.117}),V{1.706,.064,.072},Black,.014,.031);
        for(float side:{-1.f,1.f})bolt(rail*at(V{side*1.001f,0,.205}),.093);
        box(m*at(V{-1.02,y,1.77}),V{.44,.876,1.861},Rubber,.083,.093);
        M cable=m*at(V{.249,y,3.632f-.139f*abs(k-1)+(k==3?.173f:0.f)});
        cyl(cable*rx(pi*.5),.423,1.06,Oxide,21);
        ring(cable*rx(pi*.5),.494,.326,.516,Dark,26);
        for(int n=-1;n<2;n++)ring(cable*rx(pi*.5)*at(Z*(n*.164f)),.498,.456,.046,Steel,26,.009);
        M lateral=m*at(V{.271,y>0?2.327f:-2.327f,1.842})*rx(y>0?-pi*.5:pi*.5);
        if(k==0||k==3){
            polygon(lateral,{{-.861,-1.264},{.69,-1.451},{1.146,.263},{.784,1.247},{-.476,1.476},{-.84,.689}},.276,Dark,.074,.018,true);
            for(int row=0;row<4;row++){
                M slot=lateral*at(V{.079,-.714f+.462f*row,.148})*rz(-.137);
                box(slot,V{1.066,.26,.096},Oxide,.029,.116);
                box(slot*at(Z*.057f),V{.854,.113,.031},Black,.013,.053);
            }
        }
    }
    // 手背承重筋从腕根延伸到四个指根。受力区留在掌垫另一侧，每道钢筋的长边单独倒角。
    for(int k=0;k<4;k++){
        float y=1.703f-k*1.12f;
        // 左拳上方有两根来自对侧的指尖，背板沿用既有埋入式护条，右手外露面才有凸起。
        if(j)continue;
        auto railWidth=[](float u){
            return .523f-.091f*ease(.717f,.987f,u)-.046f*ease(.71f,1.f,1.f-u);
        };
        auto knuckleRail=[&](float u,float v,float d){
            float x=mix(1.514f,1.891f,ease(.03f,.44f,u))-.161f*ease(.886f,1.f,u);
            float w=railWidth(u);
            float z=.047f+u*(3.594f-.087f*abs(k-1));
            if(palmDetail){
                x-=.241f*ease(.191f,.747f,u);
                w-=.027f*ease(.176f,.664f,u);
            }
            return V{x+.107f*sinf(pi*v)+d,y+(v-.5f)*2.f*w,z};
        };
        if(palmDetail){
            // 手背隆起的筋板向指根收窄，每道铰链前有排水槽。指缝处压低凸沿。
            auto plate=[&](float u,float v,float d){
                float w=.13f+.714f*v;
                return knuckleRail(.347f+.599f*u,w,.029f+.091f*sinf(pi*w)+d);
            };
            skin(m,11,8,plate,Slate,.131,-1);
            // 外掌护板沿关节盖翻出一小段磨白的金属边，指背横槽各自接住雨光。
            skin(m,19,3,[&](float u,float v,float d){
                return plate(.036f+.891f*u,.017f+.057f*v,.017f+.017f*sinf(pi*v)+d);
            },Oxide,.031,-1);
            for(int n=0;n<3;n++){
                float tab=.617f+.086f*n;
                skin(m,3,6,[&](float u,float v,float d){
                    return knuckleRail(tab+.011f*u,.117f+.773f*v,.149f+d+.013f*sinf(pi*u));
                },Steel,.071,-1);
            }
            for(int n=0;n<4;n++){
                float c=.371f+.149f*n;
                skin(m,2,6,[&](float u,float v,float d){return plate(c+.029f*u,.047f+.866f*v,d+.013f);},n%3?Dark:Oxide,.041,-1);
            }
        }
        skin(m,19,8,knuckleRail,Blue,.137f,-1);
        skin(m,16,2,[&](float u,float v,float d){return knuckleRail(.117f+.834f*u,.144f+.079f*v,d+.017f);},Slate,.051f,-1);
        for(float u:{.144f,.841f}){
            V p=knuckleRail(u,.61f,.013f);
            // 螺栓按中心距落位，单独舍入间距，通用模型的雨膜栅格才不会随指套代码变化。
            if(!palmDetail){
                float offset=(.61f-.5f)*2.f*railWidth(u);
                p.y=y+offset;
            }
            bolt(m*aim(p,X),.053,Oxide);
        }
    }
    // 手掌外侧的弧面护片挡住明亮的止推杆。指根一侧留出转动余量，靠腕一侧有两道沟槽。
    if(!j){
        auto flank=[](float u,float v,float d){
            float arch=sinf(pi*v),rise=sinf(pi*u);
            float z=-.61f+.83f*(1.-arch)+u*(4.37f-.721f*(1.-arch));
            float y=-1.941f-.143f*arch-.581f*ease(0,.294f,u)+.227f*ease(.82f,1.f,u)+.369f*ease(.67f,1.f,v);
            float x=1.89f*v-.29f+.143f*rise;
            return V{x,y-d,z};
        };
        skin(m,29,16,flank,BluePlate,.31f,-1);
        if(palmDetail){
            // 小指侧的排水阶梯沿掌缘逐条缩短，局部覆上带切削纹的光泽漆。
            for(int k=0;k<6;k++){
                float reach=.553f+.071f*k;
                skin(m,4,9,[&](float u,float v,float d){
                    return flank(reach+.013f*u,.146f+.613f*v,.131f+.017f*sinf(pi*u)+d);
                },k%3==0?Oxide:Steel,.091f,-1);
            }
        }
        for(int k=0;k<3;k++){
            float x=k*.315f;
            skin(m,26,5,[&](float u,float v,float d){
                return flank(.116f+.817f*u,.017f+x+.286f*v,d+.091f+.051f*sinf(v*pi));
            },k==0?Dark:Blue,.186f,-1);
        }
        for(float u:{.133f,.27f,.891f})for(float v:{.176f,.776f}){
            V p=flank(u,v,.137f);
            bolt(m*aim(p,-Y),.061f,Oxide);
        }
        for(int k=0;k<2;k++){
            float g=.176f+.036f*k;
            skin(m,3,26,[&](float u,float v,float d){
                return flank(g+.011f*u+.09f*(v-.5f),.067f+.731f*v,d+.153f);
            },Dark,.091f,-1);
        }
        // 腕部外侧的分片护甲向下包裹。内缘略带铜色，与手背之间保留黑色止动线。
        for(int k=0;k<4;k++){
            float a=-2.071f+.417f*k;
            lathe(m*rz(a),{{1.384,-1.627},{1.961,-1.369},{2.013,-.974},{1.916,-.173},{1.667,.369},{1.489,.531}},k==0?Slate:Blue,12,.009,.406);
            lathe(m*rz(a),{{1.966,-1.333},{1.991,-1.207},{1.917,-1.117}},k>0?Oxide:Dark,12,.044,.351);
        }
    }
    // 右手指根外甲按掌背弧度收进腕口。曲线从承压面背后开始，掌垫、指根和腕部球心不动。
    if(palmDetail&&!j){
        for(auto& vertex:verts){
            if((int(vertex.pos.w)>>6)!=Hand0)continue;
            V p=v(vertex.pos),axis=v(vertex.normal);
            // 摄影机贴近腕根。分瓣护圈向上臂侧缩短，保留球轴、掌垫和指根安装孔的交叠量。
            auto sleeve=[](V x){
                float skirt=1.f-ease(-1.671f,.717f,x.z);
                float side=ease(-1.773f,-.061f,x.x-.261f*x.y);
                float join=1.f-ease(-.47f,.77f,x.z);
                float ledge=skirt*(.127f+.873f*side);
                x.y+=join*.147f*ease(-.71f,-2.06f,x.y);
                x.x-=join*.161f*ease(-.191f,1.291f,x.x);
                x.z+=.991f*ledge;
                return x;
            };
            if(p.z<.771f){
                V centre=sleeve(p);
                M jacobian=axes((sleeve(p+X*.003f)-centre)/.003f,(sleeve(p+Y*.003f)-centre)/.003f,(sleeve(p+Z*.003f)-centre)/.003f);
                axis=norm(dir(simd_transpose(simd_inverse(jacobian)),axis));
                p=centre;
                vertex.pos=q(p,vertex.pos.w);
                vertex.normal=q(axis,vertex.normal.w);
            }
            float z=ramp(-.09f,2.61f,p.z);
            float side=ramp(-.39f,2.24f,p.y);
            float curve=.308f+.39f*side*side*(3.f-2.f*side);
            float a=z*z*(3.f-2.f*z);
            float delta=max(-p.x-.69f,0.f);
            if(delta<=0)continue;
            float dz=delta*curve*(6.f*z*(1.f-z)/2.7f);
            float dy=delta*a*.39f*(6.f*side*(1.f-side)/2.63f);
            axis.x/=1.f-curve*a;
            axis.y-=dy*axis.x;
            axis.z-=dz*axis.x;
            vertex.pos.x+=delta*curve*a;
            if(p.y>.71f){
                vertex.pos.y=.71f+(p.y-.71f)*.839f;
                axis.y/=.839f;
            }
            vertex.normal=q(norm(axis),vertex.normal.w);
        }
    }
    if(palmDetail&&!j){
        // 压力指示窗嵌在腕背的第二条筋。透光缝低于侧壁，向内翻腕时自然藏入护罩。
        M gauge=at(V{-1.587f,-.257f,2.131f})*ry(-pi*.5f)*rz(-.269f);
        box(gauge,V{.349,.787,.283},Dark,.067,.092);
        box(gauge*at(Z*.111f),V{.221,.683,.136},Oxide,.043,.077);
        box(gauge*at(Z*.164f),V{.124,.576,.083},Black,.017,.041);
        for(int k=-1;k<=1;k++){
            box(gauge*at(V{0,k*.132f,.196f}),V{.049,.119,.045},Amber,.009,.013);
        }
        for(float x:{-.083f,.083f})
            box(gauge*at(V{x,.013,.21}),V{.046,.574,.071},Oxide,.021,.017);
    }
    if(headwind&&!j){
        // 右掌外侧装一块分层滚压背板和棱镜航行灯，凸起的灯壳连到环状腕骨，不占用指节的行程。
        M cover=at(V{-1.643,-.193,1.773})*ry(-pi*.5f);
        polygon(cover,{{-1.593,-1.713},{.872,-2.074},{1.714,-1.163},{1.487,1.951},{-.961,2.194},{-1.443,.741}},.681,Oxide,.141,.083,true);
        polygon(cover*at(Z*.221f),{{-1.487,-1.481},{.743,-1.793},{1.41,-1.261},{1.208,1.713},{-.696,2.063},{-1.211,.781}},.449,Blue,.117,.102,true);
        for(int i=0;i<4;i++){
            M stiff=cover*at(V{.411,-1.381f+i*.861f,.471})*rz(.127f);
            box(stiff,V{1.287,.419,.11},Slate,.043,.147);
            box(stiff*at(V{.041,.027,.053}),V{1.191,.201,.117},Dark,.031,.147);
            bolt(stiff*at(V{-.417,.029,.106}),.079);
        }
        M lampBase=cover*at(V{-.471,-.69,.503})*ry(-.114f)*rz(.491f);
        box(lampBase,V{1.173,1.314,.671},Dark,.129,.116);
        box(lampBase*at(Z*.293f),V{.813,1.121,.314},Silver,.147,.087);
        box(lampBase*at(Z*.451f),V{.683,.98,.154},Black,.063,.037);
        for(int n=0;n<4;n++)box(lampBase*at(V{0,(n-1.5f)*.197f,.539}),V{.553,.181,.191},Sensor,.046,.044);
        // 从前臂下方能看到的背甲一直折到指根，靠拇指的一角切平，给屈曲的指骨留出空间。
        M gauntlet=cover*at(V{.423,.544,.64})*ry(-.073f);
        polygon(gauntlet,{{-2.067,.136},{-.96,-.873},{1.714,-1.271},{2.356,-.474},{2.376,1.177},{1.634,1.591},{-1.611,1.497}},.426,Dark,.163,.129,true);
        polygon(gauntlet*at(Z*.187f),{{-1.841,.246},{-.841,-.734},{1.617,-1.131},{2.17,-.391},{2.214,1.087},{1.537,1.343},{-1.446,1.276}},.317,Blue,.107,.073,true);
        line(gauntlet,V{-1.431,1.111,.364},V{1.936,1.163,.39},.141,.073,Oxide);
        for(int k=0;k<5;k++){
            M lock=gauntlet*at(V{.37f+k*.311f,.714,.359})*rz(-.191f);
            box(lock,V{.174,.61,.081},Black,.041,.033);
            box(lock*at(V{.043,.014,.046}),V{.061,.466,.023},Slate,.013);
        }
        for(float x:{-.913f,1.626f})bolt(gauntlet*at(V{x,-.431,.346}),.081,Steel);
        for(float side:{-1.f,1.f})line(cover,V{-.631,1.79f*side,.524},V{1.27,1.433f*side,.469},.117,.107,BluePlate);
    }
    // 四指与拇指各有三节，指骨的根部和末端都有独立的金属铰链。
    for(int k=0;k<5;k++)for(int n=0;n<3;n++){
        bone=Digits+j*16+k*3+n;
        size_t knuckle=verts.size();
        float l=k==4?(n==0?1.51f:n==1?1.36f:1.11f):(n==0?1.49f:n==1?1.225f:1.04f)*(k==3?.921f:1.f);
        float w=k==4?1.182f:1.019f;
        M pivot=rx(pi/2);
        cyl(pivot,.469,w,Dark,24,.041);
        for(float side:{-1.f,1.f}){
            M knuckle=pivot*at(Z*side*w*.499f)*ry(side>0?0:pi);
            cyl(knuckle,.384,.079,Slate,24,.024);
            ring(knuckle*at(Z*.043f),.326,.27,.048,Black,20,.011);
            cyl(knuckle*at(Z*.066f),.271,.051,Dark,8,.017);
            // 关节使用分瓣轴盖、密封圈和花键，低角度时可看见相邻的止动销。
            ring(knuckle*at(Z*.094f),.227,.171,.028,Oxide,24,.006);
            ring(knuckle*at(Z*.091f),.171,.132,.018,Black,24,.004);
            cyl(knuckle*at(Z*.099f),.127,.031,Slate,12,.006);
            cyl(knuckle*at(Z*.116f),.061,.009,Dark,6,.002);
            for(int j=0;j<8;j++){
                M nut=knuckle*rz(j*pi*.25f+.189f)*at(X*.299f+Z*.076f);
                cyl(nut,.023,.034,Steel,6,0);
                cyl(nut*at(Z*.018f),.011,.009,Dark,6,0);
            }
        }
        M p=m*at(Z*l*.51f);
        box(p,V{1.064f,w*.891f,l*.861f},n==2?Slate:Dark,.083,.128);
        box(p*at(X*.538f),V{.303f,w*.951f,l*.874f},Blue,.061,.09);
        box(p*at(-X*.563f),V{.22f,w*.827f,l*.661f},Rubber,.053,.081);
        for(float y:{-.288f,.288f})bolt(p*at(V{.711,y,0})*ry(pi/2),.076);
        for(int j=0;j<3;j++){
            M ridge=p*at(V{.704,0,(j-1)*l*.153f})*ry(pi*.5);
            box(ridge,V{.067,.917,.058},Dark,.009);
        }
        if(n==2){
            // 末节压块采用哑光耐磨钢。正面开槽，避免整块截面反射成白色方块。
            M tip=p*at(Z*.44f*l);
            box(tip,V{.89f,w*.817f,j&&k!=4?.318f:.34f},Dark,.057,.135);
            if(j)for(int r=0;r<6;r++){
                M insert=tip*at(V{(r-2.5f)*.103f,0,k==4?.157f:.156f});
                box(insert,V{.069,w*.547f,.028f},r==1||r==4?Oxide:Black,.009,.02);
            }
        }
        if(!j&&k<4&&n==0){
            // 外伸的盾板以转轴为圆心收边。手指弯曲时滚到掌背里，露出防滑槽。
            M lid=m*at(V{.756,0,.667})*ry(pi*.5f);
            polygon(lid,{{-.639,-.329},{-.277,-.514},{.419,-.531},{.871,-.414},{.895,.367},{.459,.496},{-.292,.49},{-.581,.294}},.224,BluePlate,.107,.019,true);
            for(int i=0;i<3;i++){
                M kerf=lid*at(V{-.237f+.231f*i,0,.109})*rz(.046f);
                box(kerf,V{.073,.851,.046},Dark,.016);
                box(kerf*at(V{.041,0,.016}),V{.024,.761,.021},Oxide,.007);
            }
        }
        if(palmDetail&&!j&&k<4){
            // 外指套用两段曲率跨越轴盖，钢脊沿指背起伏。朝向掌垫的接触面不加厚。
            auto hood=[&](float u,float v,float d){
                float a=(u-.5f)*2.734f;
                float radius=.394f-.043f*n;
                float z=mix(-.16f+.099f*a*a,l*(n==2?1.019f:.896f)-.109f*a*a,v);
                float curve=1.-.226f*ease(.443f,.99f,v);
                float x=.387f+(radius*curve+d)*cosf(a)+.037f*sinf(pi*v);
                float y=(.469f*curve+d)*sinf(a);
                return V{x,y,z};
            };
            skin(m,17,16,hood,n==0?BluePlate:Blue,.163f,1);
            for(int b=0;b<3;b++){
                skin(m,13,2,[&](float u,float v,float d){
                    return hood(.09f+.829f*u,.239f+.187f*b+.047f*v,d+.034f);
                },b==1?Slate:Dark,.047f,1);
            }
            for(float h:{.227f,.774f}){
                V p=hood(h,.789f,.037f);
                bolt(m*aim(p,hood(h,.789f,.16f)-p),.044f,Steel);
            }
        }
        if(palmDetail&&!j&&k<4&&n<2){
            // 两节外壳在侧面按椭圆倒角。末节与左手承力面配合，保留原有接触曲率。
            for(size_t r=knuckle;r<verts.size();r++){
                auto& v0=verts[r];
                V p=v(v0.pos);
                float face=ease(.087f,.331f,-p.x);
                float groove=ease(.709f,1.f,p.z/l);
                float crown=ease(.431f,.811f,-p.x);
                float side=ease(.144f,.346f,fabsf(p.y));
                float inset=face*side*(.166f+.119f*groove);
                float angle=1.-.221f*crown-.317f*groove*face;
                V scale=V{1.-inset,angle,1.f};
                v0.pos=q(p*scale,v0.pos.w);
                v0.normal=q(norm(v(v0.normal)/scale),v0.normal.w);
            }
        }
        // 为转轴两侧的六角端盖预留轴向游隙。
        if(k!=4)fit(knuckle,V{1,.876,1});
        if(!j&&k!=4){
            // 四指外侧的弧形铸件从根部向指尖收细。保留向内一侧的橡胶垫和止动面的最大外廓。
            for(size_t vtx=knuckle;vtx<verts.size();++vtx){
                auto &v0=verts[vtx];
                V pos=v(v0.pos);
                float u=sat(pos.z/l);
                float rounding=ease(.339f,.951f,u);
                float taper=n==2?.129f+.176f*rounding:n==1?.097f+.081f*rounding:.033f+.063f*rounding;
                float outside=ease(-.091f,-.556f,pos.x);
                float depth=outside*((n==2?.34f:n==1?.216f:.126f)+.057f*rounding);
                float radial=1.f-(palmDetail&&n<2?.366f:.19f)*powf(sat(abs(pos.y)/.46f),2.f);
                V k={1.f-depth,1.f-taper*ease(.296f,-.071f,pos.x),1.f};
                // 近景把背甲外侧沿铰轴倒圆，保持内侧四个承力面的完整轮廓。
                if(palmDetail){
                    float edge=ease(n==2?.349f:.127f,n==2?.537f:.463f,-pos.x);
                    float lip=ease(.391f,1.f,u);
                    k.x*=1.f-edge*(n==0?.106f:n==1?.241f:.371f)*(.71f+.291f*lip);
                    k.y*=1.f-.174f*edge*lip;
                    k.z*=1.f-.089f*edge*lip;
                    // 保留末节前端四块压垫与左拳的接触三角形，修薄其余外缘。中节铸件沿指根自然收窄。
                    float inner=ease(.076f,.543f,pos.x);
                    float stop=n==2?1.f-ease(.719f,.876f,u):1.f;
                    float dorsal=ease(n==2?.322f:.159f,n==2?.566f:.519f,-pos.x);
                    float cap=ease(.043f,.37f,std::abs(pos.y));
                    float saddle=ease(.06f,.291f,u)*(1.f-.317f*lip);
                    float shoulder=1.f-.419f*cap;
                    k.x*=1.f-stop*inner*((n==2?.319f:n==1?.334f:.231f)*(.69f+.391f*cap)+.083f*lip);
                    k.x*=1.f-.136f*dorsal*lip;
                    k.y*=1.f-stop*(.133f+.091f*lip)*(.37f+.631f*saddle);
                    k.z*=1.f-stop*.063f*cap*lip;
                    pos.x-=stop*.057f*inner*shoulder*saddle;
                    // 指端的合金背板在铰轴外收口。承力垫仍抵住拳背，前缘和侧面各有独立圆角。
                    if(n==2){
                        float front=ease(.11f,.921f,u);
                        float side=ease(.123f,.377f,std::abs(pos.y));
                        float middle=ease(.061f,.437f,std::abs(pos.x));
                        float curvature=ease(.284f,.884f,u);
                        float seat=ease(.694f,.923f,u);
                        float rim=1.f-seat;
                        front*=rim;
                        curvature*=rim;
                        k.x*=1.f-front*(.283f+.183f*side);
                        k.y*=1.f-front*(.294f+.123f*middle);
                        k.z*=1.f-curvature*(.097f*side+.061f*middle);
                        // 四块末端承压垫的接触边在局部 Z 大于 1.07 米。保留这一段，从压垫肩口收拢护片和铰链端盖。
                        float endCap=1.f-ease(.817f,1.069f,pos.z);
                        float roll=ease(.036f,.39f,std::abs(pos.y));
                        float grade=ease(.036f,.491f,std::abs(pos.x));
                        float form=.614f+.386f*ease(-.337f,.431f,pos.z);
                        k.x*=1.f-endCap*(.049f+.169f*roll)*form;
                        k.y*=1.f-endCap*(.116f+.121f*grade)*form;
                        float curve=ease(.287f,1.063f,pos.z);
                        k.z*=1.f-.097f*endCap*(roll+.517f*grade)*curve;
                    }
                    if(n==1){
                        float endRim=ease(.173f,.686f,u);
                        k.x*=1.f-.121f*endRim;
                        k.y*=1.f-.087f*endRim;
                    }
                }
                pos.x*=1.-(1-radial)*outside;
                v0.pos=q(pos*k,v0.pos.w);
                v0.normal=q(norm(v(v0.normal)/k),v0.normal.w);
            }
        }
        if(palmDetail&&!j&&k<4&&n==2){
            // 指甲沿末节转轴向指尖包圆。两侧的双槽比承力面短，内缘止于承压垫外侧。
            float reach=l+.111f;
            auto cap=[&](float u,float v,float d){
                float theta=(u-.5f)*2.769f;
                float round=ease(.587f,1.f,v);
                float roll=ease(0.f,.316f,v);
                float span=.337f+.041f*roll-.043f*round+d;
                float rail=.077f+.156f*roll-.117f*round;
                float radius=.211f+.027f*roll-.061f*round;
                float flow=cosf(theta);
                float x=rail+(radius+d)*flow+.024f*sinf(pi*v);
                float y=span*sinf(theta);
                float z=mix(-.21f+.121f*theta*theta,reach-.136f*theta*theta,v);
                return V{-x,y,z};
            };
            skin(I,21,23,cap,BluePlate,.109f,-1);
            for(float u0:{.194f,.762f}){
                skin(I,4,18,[&](float u,float v,float d){
                    return cap(u0+.046f*u,.123f+.751f*v,-.003f+d+.014f*sinf(pi*u));
                },Steel,.032f,-1);
            }
            for(float v0:{.254f,.317f}){
                skin(I,13,2,[&](float u,float v,float d){
                    return cap(.231f+.531f*u,v0+.036f*v,.017f+d);
                },Oxide,.027f,-1);
            }
        }
    }
}
void Model::legs(int s){
    int j=s>0;
    M m=axes(X*s,Y,Z);
    bone=Thigh0+j;
    size_t start=verts.size();
    cyl(at(-Y*9.74f)*rx(pi/2),2.96,17.79,Dark,32);
    joint(m*at(X*2.51f)*ry(pi/2),2.672,Slate);
    for(int i=0;i<8;i++){
        M tube=ry(tau*i/8)*at(V{0,-8.9,2.535})*rx(pi/2);
        cyl(tube,.64,17.3,Steel,16);
        cyl(tube*at(Z*1.29f),.76,10.36,Black,16);
        cyl(tube*at(-Z*5.531f),.721,.881,Warning,16);
    }
    for(float side:{-1.f,1.f}){
        M plate=m*at(V{side*3.044f,-8.354,0})*ry(side*pi/2);
        polygon(plate,{{-3.013,-5.87},{.472,-8.754},{3.051,-7.05},{3.45,4.71},{1.811,8.349},{-1.311,8.631},{-3.262,6.916}},1.29,Blue,.18,.014,true);
        line(plate,V{-2.714,-5.87,.657},V{-2.71,6.416,.657},.292,.084,Red);
        joint(plate*at(V{0,5.914,.686}),1.234,Dark);
    }
    M f=m*at(V{.31,-9.29,3.296});
    polygon(f,{{-3.02,-5.64},{-.73,-7.23},{2.76,-6.11},{3.24,4.51},{1.96,7.48},{-.862,4.976},{-3.018,4.242}},1.96,Blue,.129,.036,true);

    lamp(f*at(V{1.152,-5.731,1.03}),4,.137,NavG);
    line(f,V{-2.511,3.63,1.008},V{.026,4.296,1.008},.277,.074,Red);
    line(f,V{.026,4.296,1.008},V{1.837,6.821,1.008},.277,.074,Red);
    for(int k=0;k<5;k++)box(f*at(V{.42,-3.91f+.301f*k,1.012}),V{2.76,.167,.151},Dark,.016);
    // 迎浪侧的大腿外壳覆住内骨架，灯孔周围是双层防撞框。
    auto thigh=[](float u,float v,float d){
        float a=-1.431f+u*3.12f;
        float y=-16.41f+1.92f*sinf(a)+v*(13.82f+1.92f*sinf(a));
        float r=3.79f+.69f*sinf(2.361f*v+.746f);
        return V{(r+d)*sinf(a),y,(r+.481f+d)*cosf(a)};
    };
    for(int k=0;k<6;k++)skin(m,7,13,[&](float u,float v,float d){return thigh(.0008f+(u*.99f+k)/6.f,v,d);},Blue,.213);
    skin(m,26,3,[&](float u,float v,float d){return thigh(u,.828f+.019f*v-.111f*cosf(pi*u),d+.033f);},Red,.048);
    for(float a:{.128f,.713f})for(int k=0;k<28;k++)cyl(m*at(thigh(a,(k+.5)/28,.019))*ry(-1.43f+a*3.12f),.046,.034,Steel,7,.008);
    // 迎浪侧的两条磨亮压筋和搭接缝。表面按大腿的横截面弯曲，露出磨损底漆和螺帽。
    for(float center:{.187f,.273f}){
        float half=center<.2f?.0114f:.0154f;
        for(int k=0;k<3;k++){
            float start=k==0?-1.36f:k==1?-.57f:.77f;
            float span=k==0?.797f:k==1?1.331f:.59f;
            skin(m,5,23,[&](float u,float v,float d){
                float a=center+half*(start+span*u);
                float rise=.097f*max(0.f,1.f-9.f*powf(max(.0f,abs(start+span*u)-.756f),2));
                return thigh(a,.128f+.773f*v,d+.047f+rise);
            },k==1?Steel:k==0?Dark:Slate,.081f);
        }
        for(float h:{.149f,.294f,.534f,.847f}){
            V n=thigh(center,h,.171);
            bolt(m*at(n)*ry(-1.431f+3.12f*center),.074,Oxide);
        }
    }
    // 灯座贴合正面的曲率，灯下的大块耐磨盖板向膝轴收窄。上层搭边在仰拍时单独反光。
    M inset=m*at(V{.106,-5.149,4.966})*ry(.061f)*rx(.021f);
    auto pad=[](float u,float v,float d){
        float r=u*2.f-1.f;
        float a=r*(1.216f+.344f*v);
        float z=4.983f-.09f*a*a-.717f*powf(1.f-v,1.83f)+d;
        return V{a-.191f+.241f*v,-13.77f+v*6.993f+.391f*r-.139f*r*r,z};
    };
    skin(m,18,14,[&](float u,float v,float d){return pad(u,v,d+.436f);},Dark,.373);
    skin(m,19,15,[&](float u,float v,float d){return pad(.061f+.878f*u,.093f+.886f*v,d+.543f);},BluePlate,.277);
    for(float u:{.035f,.963f}){
        skin(m,4,16,[&](float a,float v,float d){return pad(u+.023f*a,.016f+.956f*v,d+.574f);},Steel,.176);
        for(int i=0;i<6;i++)bolt(m*at(pad(u,.138f+i*.146f,.568f)),.054f,Steel);
    }
    for(int i=0;i<2;i++){
        skin(m,20,4,[&](float u,float v,float d){return pad(.058f+.883f*u,.071f+.813f*i+.031f*v,d+.591f);},i?Slate:Steel,.157);
    }
    skin(m,13,4,[&](float u,float v,float d){return pad(.133f+.721f*u,.157f+.093f*v,d+.546f);},Slate,.041);
    for(int i=0;i<8;i++)box(m*at(pad(.28f+i*.063f,.203,.563f))*rz(.247f),V{.091,.39,.064},Dark,.006);

    box(inset,V{2.56,3.933,.731},Blue,.111,.301);
    box(inset*at(Z*.346f),V{1.811,2.19,.39},Black,.073,.215);
    // 密封式灯组共用压环。中心灯泡四周的分面玻璃柔化小视角下的亮斑。
    M beam=inset*at(V{0,.281,.631});
    ring(beam,.846,.716,.519,Steel,32,.037);
    cyl(beam*at(Z*.037f),.724,.216,Black,28,.019);
    ring(beam*at(Z*.169f),.671,.542,.139,Brass,32,.031);
    cyl(beam*at(Z*.163f),.539,.107,Light,36,.021);
    for(int i=0;i<11;i++){
        M prism=beam*rz(tau*i/11.f)*at(V{0,.424,.224})*rx(-.33);
        box(prism,V{.147,.31,.061},Light,.016,.043);
    }
    ring(beam*at(Z*.251f),.176,.157,.047,Steel,20,.007);
    bolts(beam*at(Z*.254f),.773,12,.046,Dark);
    // 海上正面可见灯下左右两枚琥珀色方格，金属压框和三道护条朝斜下方收束。
    box(inset*at(V{0,-1.336,.489}),V{2.136,1.116,.227},Dark,.058,.13);
    for(float x:{-.469f,.469f}){
        M window=inset*at(V{x,-1.322,.638})*rx(.157);
        box(window,V{.856,.914,.216},Oxide,.051,.107);
        box(window*at(Z*.111f),V{.698,.762,.057},headwind?Black:Brass,.02,.056);
        for(int k=0;k<3;k++)box(window*at(V{0,-.179f+.179f*k,.142}),V{.686,.029,.024},Steel,.007);
    }
    for(float x:{-1.139f,1.139f}){
        rod(inset,V{x,1.577,.377},V{x,-1.537,.47},.067,Steel,12);
        for(float y:{-1.596f,-.672f,.889f,1.57f})bolt(inset*at(V{x,y,.476}),.073,Slate);
    }
    if(headwind){
        // 迎风腿灯上扣半圈挡雨板，灯芯下方由遮扉把反射分成三束。
        for(int j=0;j<3;j++){
            M blind=beam*at(V{0,-.412f+.217f*j,.309f})*rx(-.281f);
            box(blind,V{1.103,.053,.131},Oxide,.016,.013);
        }
        lathe(beam*rz(.213f),{{.874,-.053},{.948,.064},{.916,.41},{.837,.436}},Blue,27,.071,2.707);
        for(float side:{-1.f,1.f}){
            M sideBar=inset*at(V{1.219f*side,-1.041,.584})*rx(-.081f);
            box(sideBar,V{.211,3.781,.373},Dark,.057,.081);
            box(sideBar*at(V{0,-.036,.166}),V{.099,3.571,.116},Steel,.027,.021);
        }
        // 靠摄影机的右腿有两扇防水观察窗。中间的厚隔条让两个光斑在晃动中仍可区分。
        M housing=inset*at(V{.044,-2.771,.89})*rx(-.104f);
        box(housing,V{2.387,1.759,.593},Blue,.177,.163);
        for(float x:{-.573f,.573f}){
            M port=housing*at(V{x,.009,.287})*ry(.117f*x);
            box(port,V{1.084,1.321,.304},Oxide,.071,.127);
            box(port*at(Z*.137f),V{.917,1.229,.116},Black,.066,.131);
            box(port*at(Z*.181f),V{.783,1.117,.124},s<0?Amber:Slate,.083,.117);
            for(int t=0;t<3;t++){
                box(port*at(V{-.071f,.281f*t-.309f,.246}),V{.817,.043,.049},t?Dark:Steel,.011);
            }
            for(float v:{-.799f,.807f})bolt(port*at(V{x*.469f,v,.063}),.069,Steel);
        }
    }
    if(wadeDetail&&s>0){
        // 贴浪机位的局部细化。两根凸筋宽度不同，贴合护板的弧面。筋根和排水槽由独立侧壁封住。
        auto flange=[&](float x,float z,float width,float height){
            auto surface=[&](float u,float v,float d){
                float a=2.f*u-1.f, y=-13.81f+v*height;
                float r=1.f-.093f*cosf(4.13f*v);
                float crown=.063f*(1.f-.747f*a*a)+.076f*(1.f-v)*v;
                float breadth=max(0.f,.237f-v)*.341f;
                return V{x+width*r*a+.061f*sinf(3.14f*v)+.391f*breadth,
                         y+.081f*a,z+crown+d-.087f*(1.f-v)+.019f*a};
            };
            skin(m,12,26,[&](float u,float v,float d){return surface(u,v,d);},Dark,.274);
            for(float u:{.014f,.871f}){
                skin(m,4,26,[&](float a,float v,float d){return surface(u+a*.117f,v,d+.047f);},Steel,.084);
            }
            for(int k=0;k<2;k++){
                float span=k?.361f:.621f;
                auto face=[&](float u,float v,float d){
                    float a=.174f+.654f*u;
                    return surface(a,v*span+(k?.632f:.004f),d+.117f+.033f*(1.f-(u*2.f-1.f)*(u*2.f-1.f)));
                };
                skin(m,12,19,face,Slate,.14);
                for(float v:{.039f,.967f}){
                    auto head=m*at(face(.491f,v,.006f));
                    ring(head,.073,.041,.031,Black,22,.005);
                    bolt(head*at(.007f*Z),.042f,Steel);
                }
            }
        };
        flange(-3.246f,3.554f,.197f,11.03f);
        flange(-2.709f,4.431f,.186f,10.841f);
        // 检修螺塞藏在铰接板里，六角锁芯和内圈倒角在闪光时露出，其余时间保持暗色。
        M plate=m*at(V{-2.037,-7.136,4.477})*ry(-.161f);
        polygon(plate,{{-.376,-3.817},{.184,-3.47},{.391,-1.47},{.367,1.217},{.206,1.343},{-.386,1.073}},
                .163f,Dark,.043f,.011f,true);
        M lid=plate*at(V{.009,.774,.087});
        cyl(lid,.206,.071,Black,56,.017);
        ring(lid*at(.031f*Z),.183,.134,.057,Steel,52,.008);
        ring(lid*at(.047f*Z),.119,.076,.041,Slate,32,.007);
        bolt(lid*at(.064f*Z),.071,Dark);
        for(int i=0;i<3;i++)box(plate*at(V{0,-1.911f-.133f*i,.079}),V{.391,.061,.047},Black,.011,.031);
        // 外侧有一排可排出积水的开口。两枚琥珀格栅分开入光，后缘的弧形挡边只接到天空反射。
        M cap=m*at(V{3.913,-7.417,2.773})*ry(.49f)*rz(.156f);
        polygon(cap,{{-1.639,-3.87},{.019,-5.07},{1.67,-3.73},{1.413,2.413},{.436,3.461},{-1.76,3.763}},
                .781f,Dark,.071f,.041f,true);
        polygon(cap*at(Z*.361f),{{-.717,-2.871},{.473,-3.511},{1.413,-3.143},{1.397,1.461},{.811,2.67},{-.671,2.713}},.31,Blue,.071,.049,true);
        for(int i=0;i<7;i++){
            M vent=cap*at(V{.551,-1.71f+.197f*i,.53})*rz(.173);
            box(vent,V{1.117,.117,.073},Black,.014,.039);
            box(vent*at(Y*.057f+Z*.033f)*rx(-.391),V{1.127,.061,.079},Slate,.014,.03);
        }
        M rim=cap*at(V{.587,.211,.617})*ry(-.17f);
        box(rim,V{1.431,1.071,.263},Black,.052,.111);
        for(float x:{-.296f,.296f}){
            M hatch=rim*at(V{x,0,.137})*ry(-.244);
            box(hatch,V{.531,.804,.191},Oxide,.041,.066);
            box(hatch*at(Z*.094f),V{.364,.627,.047},Amber,.017,.047);
            for(float y:{-.147f,.117f})box(hatch*at(V{0,y,.129}),V{.426,.037,.054},Dark,.007);
        }
        line(cap,V{1.416,-2.771,.54},V{1.387,1.447,.54},.077,.071,Steel);
        // 外甲嵌入蓄水槽，切出一段斜向的受力骨架。七道扭曲的侧壁在不同俯角下依次露出。
        auto sloping=[](float u,float v,float d){
            float x=1.103f+.561f*v+(2.29f-.476f*v)*u;
            float y=-11.491f+1.617f*u+(4.37f-.816f*u)*v;
            float z=5.413f-.661f*u*u+.203f*sinf(3.14159f*v)-.116f*v;
            return V{x,y,z+d};
        };
        skin(m,19,16,sloping,Black,.734);
        for(int j=0;j<2;j++){
            auto side=[&](float u,float v,float d){
                return sloping((j?.874f:.013f)+.109f*u,v,.154f+.051f*sinf(3.14159f*u)+d);
            };
            skin(m,8,17,side,Slate,.181);
            skin(m,4,17,[&](float u,float v,float d){return side(.077f+.193f*u,v,d+.019f);},Steel,.053);
        }
        for(int j=0;j<7;j++){
            float edge=.024f+.136f*j;
            auto blade=[&](float u,float v,float d){
                float t=edge+.103f*v+.104f*u*(1.f-edge);
                return sloping(.126f+.753f*u,t,d+.049f+.217f*v+.041f*sinf(3.14159f*u));
            };
            skin(m,12,5,blade,j==2?Dark:BluePlate,.117);
            skin(m,12,3,[&](float u,float v,float d){return blade(u,.896f+v*.104f,d+.013f);},j%3?Slate:Steel,.043);
        }
        // 斜向护壳压过深色通风槽，留下磨亮的三角形台肩和两枚偏暖的检修盖。
        M web=m*at(V{1.861,-8.811,5.684})*ry(.317)*rz(-.137);
        polygon(web,{{-.716,-.491},{-.384,-.693},{1.74,.483},{1.913,.619},{1.64,2.367},{-.813,2.716}},
                .316f,Dark,.071,.074,true);
        polygon(web*at(.137f*Z),{{-.653,-.387},{-.384,-.51},{1.597,.607},{1.793,.837},{1.566,2.268},{-.58,2.61}},
                .179f,Blue,.061,.039,true);
        line(web,V{-.367,-.486,.231},V{1.617,.663,.231},.061,.087,Steel);
        line(web,V{-.597,-.219,.236},V{-.543,1.68,.237},.057,.076,Dark);
        for(int j=0;j<3;j++){
            bolt(web*at(V{-.41f+j*.796f,-.117f+.46f*j,.241f}),.039,Steel);
        }
        M facet=m*at(V{.981,-9.964,5.729})*ry(-.214)*rz(.043);
        polygon(facet,{{-.448,-2.126},{.116,-2.074},{.254,.961},{-.561,.297}},.334,Slate,.041,.034,true);
        polygon(facet*at(.161f*Z),{{-.346,-1.443},{.097,-1.241},{.216,.817},{-.443,.376}},.079,Steel,.021,.024,true);
        for(int j=0;j<4;j++){
            box(facet*at(V{-.257,-1.211f+.177f*j,.206}),V{.176,.046,.041},Dark,.006);
        }
        M bridge=m*at(V{-.059,-6.663,5.931})*rz(-.169);
        line(bridge,V{-1.716,.51,.01},V{-.436,-.081,.011},.164,.186,Slate);
        line(bridge,V{-1.716,.476,.094},V{-.436,-.117,.094},.061,.049,Steel);
        line(bridge,V{-.441,-.071,.01},V{.911,-.071,.011},.137,.176,Dark);
        for(int j=0;j<7;j++)bolt(bridge*at(V{-.377f+.191f*j,-.064f,.094}),.027,Brass);
    }
    fit(start,V{1.093f,1.01f,1.02f});
    boot(s);
}
}
