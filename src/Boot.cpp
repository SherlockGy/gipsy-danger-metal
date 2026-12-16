#include "Model.hpp"
namespace sea {
// 踝轴是足与小腿的公共原点。鞋底分三块承重，中段留出供船台限位器伸入的净空。
void Model::boot(int s){
    int j=s>0;
    // 胫骨由膝部关节带动。前甲与两侧液压筒的尺寸都从踝轴向上量取，使用同一个纵向原点。
    M frame=axes(X*s,Y,Z)*at(-Y*20.94f);
    // 局部横坐标沿足尖，纵坐标向上，第三轴朝向机体外侧。
    M side=axes(Z,Y,X*s);
    bone=Foot0+j;
    polygon(side,{{-5.98,-1.9},{-5.95,-3.63},{-4.96,-4.18},{-1.87,-4.18},{.221,-3.54},{2.61,-3.911},{3.584,-4.2},{8.99,-4.2},{10.14,-3.67},{9.286,-2.651},{4.52,-1.58},{.861,.63},{-3.565,.496}},6.119,Black,.113);
    for(int k=0;k<2;k++){
        float p=k?6.38:-3.892;
        for(int i=-1;i<=1;i++){
            M block=at(V{2.114f*i,-4.199,p})*rx(pi/2);
            box(block,V{2.072,k?6.94f:4.43f,.393},Oxide,.058,.3);
            for(int u=0;u<(k?13:8);u++)
                box(block*at(V{0,(u-(k?6.f:3.5f))*.509f,.203}),V{1.992,.421,.116},Rubber,.024,.10);
        }
    }
    // 足弓上的长弯甲和前端独立抗撞包边。
    auto vamp=[](float u,float v,float d){
        float a=(u-.5f)*2.49f;
        float z=1.65f+7.183f*v-.523f*abs(sinf(a));
        float y=1.271f-5.17f*v+2.166f*v*v;
        float r=3.578f+.337f*sinf(v*pi*.81f);
        return V{(r+d)*sinf(a),y-(2.21f-.779f*v)*(1.f-cosf(a))+d*cosf(a),z};
    };
    for(int i=0;i<3;i++){
        skin(I,9,16,[&](float u,float v,float d){return vamp((i+.004f+u*.991f)/3.f,v,d);},Blue,.183);
        for(float u:{.015f,.985f})for(int k=1;k<=12;k++){
            float x=(u+i)/3.f,b=k/13.f;
            V p=vamp(x,b,.006);
            cyl(aim(p,vamp(x,b,.106)-p+Y*.19f),.039,.021,Steel,7,.004);
        }
    }
    for(int h=0;h<3;h++){
        float offset=(h-1)*2.32f,rem=h==1?.211f:0.f;
        M tip=side*at(V{rem,rem,offset});
        polygon(tip,{{7.692,-3.917},{9.94,-3.833},{10.371,-3.371},{10.086,-2.956},{8.942,-1.991},{7.652,-1.804}},2.28,Slate,.103,.029,true);
        polygon(tip*at(Z*.058f),{{8.293,-2.551},{10.141,-3.563},{10.46,-3.146},{9.378,-2.04},{8.152,-1.721}},2.36,Blue,.091);
        for(int u=0;u<3;u++)line(tip,V{8.96f+u*.197f,-2.108,.979},V{9.76f+u*.143f,-2.968,.979},.071,.114,Oxide);
    }
    // 回收时在脚跟两侧受力的挑梁，以及拖曳绞盘的闭锁销。
    polygon(side,{{-6.411,-.069},{-6.63,.851},{-3.713,2.19},{-1.619,2.73},{-.793,.96},{-2.824,-.817},{-4.13,-.016}},6.26,Dark,.098);
    for(int sign:{-1,1}){
        M cheek=side*axes(X,Y,Z*sign);
        polygon(cheek*at(Z*2.966f),{{-6.623,.489},{-6.561,1.039},{-3.112,2.727},{-.514,3.179},{-.828,1.607},{-3.639,.392},{-5.681,.203}},.801,Blue,.09,.009,true);
        polygon(cheek*at(Z*3.193f),{{-6.47,-.134},{-6.69,.59},{-4.493,.741},{-1.893,1.763},{-.733,.824},{-.822,-1.287},{-2.88,-1.829},{-4.821,-.687}},.721,Blue,.085,.019,true);
        polygon(cheek*at(Z*2.901f),{{-6.05,-2.47},{-5.44,-3.911},{-1.92,-4.07},{-1.18,-3.06},{-2.14,-1.72},{-4.52,-.926}},.754,Black,.092);
        joint(cheek*at(V{-4.416,-1.791,3.127}),1.216,Oxide);
        ring(cheek*at(V{-4.416,-1.791,3.73}),.81,.732,.13,Steel,42,.014);
        polygon(cheek*at(Z*3.121f),{{-3.126,-2.058},{-2.471,-3.229},{-1.612,-3.738},{1.722,-3.388},{2.991,-1.723},{.391,1.011},{-2.324,.055}},1.016,Dark,.098);
        for(int u=0;u<2;u++){
            M lug=cheek*at(V{u?.431f:-1.762f,u?-2.141f:-2.42f,3.312})*rz(u?-.143f:.438f);
            polygon(lug,{{-.861,-.376},{-.571,-.806},{0,-.936},{.654,-.687},{.881,-.236},{.871,1.828},{-.892,1.691}},.967,Oxide,.115,.011,true);
            box(lug*at(V{0,.994,.497}),V{1.61,.243,.142},Black,.034);
            for(float x:{-.42f,.42f})bolt(lug*at(V{x,1.331,.498}),.162,Steel);
            M hub=lug*at(Z*.55f);
            cyl(hub,.684,.121,Dark,36);
            ring(hub*at(Z*.071f),.626,.509,.129,Brass,40,.021);
            cyl(hub*at(Z*.129f),.449,.136,Oxide,8);
            ring(hub*at(Z*.179f),.366,.34,.031,Dark,32,.005);
            bolts(hub*at(Z*.124f),.569,8,.036);
        }
        // 双层主轴的最外圈由固定螺栓、扇形磨耗片和压条组成。
        M pin=cheek*at(Z*3.31f);
        cyl(pin,1.686,1.191,Black,64,.12);
        ring(pin*at(Z*.626f),1.566,1.211,.177,Oxide,64,.027);
        ring(pin*at(Z*.694f),1.312,1.153,.123,Steel,64,.024);
        cyl(pin*at(Z*.665f),1.132,.154,Tire,64);
        for(int k=0;k<10;k++){
            float a=k*tau/10;
            lathe(pin,{{.604,.737},{1.122,.737},{1.122,.781},{1.088,.813},{.626,.813},{.604,.794},{.604,.737}},k%3==1?Oxide:Brass,6,a+.022f,a+tau/10-.022f);
            bolt(pin*rz(a+.31f)*at(V{1.417,0,.724}),.056,Steel);
        }
        ring(pin*at(Z*.821f),.652,.52,.076,Oxide,48,.018);
        cyl(pin*at(Z*.797f),.527,.134,Black,32);
        cyl(pin*at(Z*.876f),.439,.067,Rubber,8);
        ring(pin*at(Z*.832f),1.149,1.066,.086,Black,64,.011);
        ring(pin*at(Z*.884f),1.069,1.038,.021,Brass,64,.003);
        ring(pin*at(Z*.832f),.863,.837,.073,Dark,52,.011);
        for(float x:{-.677f,.677f}){
            box(pin*at(V{x,0,.875}),V{.123,1.879,.116},Black,.016,.04);
            box(pin*at(V{x,0,.933}),V{.071,1.861,.039},Brass,.009,.021);
            for(int s:{-1,1})bolt(pin*at(V{x,s*.796f,.951}),.064,Steel);
        }
        for(int j=0;j<32;j++){
            M rack=pin*rz((j+.31f)*tau/32);
            box(rack*at(V{0,1.313,.756}),V{.132,.246,.101},j%4==0?Steel:Dark,.016,.03);
            cyl(rack*at(V{0,1.421,.826}),.028,.071,Oxide,6);
        }
        if(heelDetail&&sign==1){
            // 机库内的机位几乎贴着脚弓。近景补上主轴的外压盖、锁销、收折的前端止滑片和表面冲压筋。
            ring(pin*at(Z*.846f),1.693,1.478,.176,Black,96,.031);
            ring(pin*at(Z*.863f),1.512,1.456,.144,Oxide,96,.021);
            ring(pin*at(Z*.867f),1.223,1.152,.061,Dark,96,.011);
            ring(pin*at(Z*.913f),1.13,1.106,.067,Brass,96,.007);
            for(int i=0;i<28;i++){
                float a=tau*i/28.f;
                M bearing=pin*rz(a);
                lathe(bearing,{{1.466,.936},{1.381,.934},{1.339,.928},{1.218,.875}},i%7?Black:Oxide,5,.007f,.211f);
                bolt(bearing*rz(.112f)*at(V{1.413,0,.94}),.036,Oxide);
            }
            for(float x:{-.583f,.583f}){
                M slot=pin*at(V{x,0,.936});
                box(slot,V{.088,1.887,.092},Black,.011,.029);
                box(slot*at(Z*.061f),V{.049,1.739,.036},Brass,.008);
                for(float y:{-.823f,0.f,.823f})bolt(slot*at(V{0,y,.09}),.026,Steel);
            }
            for(int k=0;k<10;k++){
                M line=pin*rz((float(k)+.147f)*tau/10);
                lathe(line,{{.631,.811},{.733,.817},{.844,.807},{.851,.794}},k%3?Oxide:Dark,5,.018f,.587f);
                box(line*at(V{.82,0,.845}),V{.544,.033,.037},Black,.006);
            }

            // 斜拉筋从踝轴后方抱住活塞底座。两片弧形罩板在拉筋下缘搭接，沿板缝留一条黑色泄水槽。
            M back=cheek*at(Z*3.779f);
            polygon(back,{{-6.906,1.517},{-6.574,.071},{-4.906,-.379},{-2.378,.714},{-2.316,1.714},{-2.617,5.431},{-3.096,5.194}},.519,Slate,.117,.104,true);
            auto hood=[](float u,float v,float d){
                float lo=1.174f+.921f*u+.941f*u*u;
                float hi=1.847f+3.747f*u;
                float z=-6.847f+4.271f*u-.094f*sinf(pi*u);
                float y=mix(lo,hi,v);
                float x=.641f*sinf(pi*(.747f*u+.05f))+.041f+d+.141f*sinf(pi*v);
                return V{z,y,x};
            };
            skin(back,23,9,hood,Blue,.271f,1);
            skin(back,23,2,[&](float u,float v,float d){return hood(u,.036f+.087f*v,d+.041f);},Slate,.051f,1);
            for(float u:{.071f,.447f,.941f}){
                V p=hood(u,.061,.117);
                bolt(back*at(p),.041,Steel);
            }
            M clamp=back*at(V{-5.76,.473,.379})*rz(.23f);
            box(clamp,V{1.98,.217,.173},BluePlate,.029,.041);
            for(float x:{-.717f,.714f})cyl(clamp*at(V{x,0,.101}),.071,.126,Black,13,.021);

            // 沿轴箱下缘接到脚掌的两层折板。前端明亮的窄边与暗色检修盖之间保留一条泄水缝。
            polygon(cheek*at(Z*3.723f),{{1.44,1.278},{2.092,1.311},{4.493,-1.087},{4.189,-1.439},{3.412,-1.731},{2.328,-1.466},{1.267,.039}},.421,Slate,.071,.017,true);
            polygon(cheek*at(Z*3.949f),{{1.564,-.042},{1.952,.739},{2.574,.848},{4.01,-.81},{3.704,-1.22},{3.057,-1.397},{2.159,-.967}},.128,Blue,.034,.029,true);
            polygon(cheek*at(Z*3.987f),{{1.676,-.163},{2.416,.607},{3.073,-.078},{3.507,-1.128},{2.803,-1.229},{2.106,-.958}},.086,BluePlate,.031,.017,true);
            polygon(cheek*at(Z*3.824f),{{1.391,-3.793},{1.541,-4.127},{2.179,-4.119},{2.843,-3.146},{3.147,-1.681},{2.014,-.977}},.263,Dark,.091,.031,true);
            polygon(cheek*at(Z*3.963f),{{1.537,-3.824},{1.673,-4.061},{2.121,-4.074},{2.674,-3.074},{2.899,-1.681},{2.212,-1.346}},.181,Steel,.043,.031,true);
            line(cheek,V{1.532,-3.828,4.091},V{2.263,-1.338,4.08},.051,.037,Brass);
            M footRail=cheek*at(Z*3.677f);
            polygon(footRail,{{2.66,-1.761},{4.391,-.362},{5.091,-.853},{7.451,-2.127},{9.169,-2.391},{9.521,-2.991},{8.973,-3.433},{6.171,-2.996},{3.949,-2.327}},.319,Blue,.067,.019,true);
            for(int k=0;k<3;k++){
                float dy=.081f*k;
                line(footRail,V{3.17,-1.69f-dy,.171},V{8.43,-2.868f-dy,.182},.026,.044,k?Oxide:Steel);
            }
            for(int k=0;k<2;k++){
                M cleat=footRail*at(V{4.516f+k*3.413f,-1.35f-k*1.176f,.183f})*rz(-.444f);
                box(cleat,V{.071,.799,.119},k?Oxide:Slate,.014);
                for(float y:{-.31f,.31f})bolt(cleat*at(V{0,y,.066}),.039,Steel);
            }
            for(int i=0;i<7;i++){
                M clip=cheek*at(V{3.944f+i*.669f,-3.726,3.85});
                box(clip,V{.651,.761,.129},Black,.057,.117);
                box(clip*at(Z*.084f),V{.594,.764,.077},Oxide,.033,.134);
                for(int k=0;k<4;k++)box(clip*at(V{0,.217f-.144f*k,.041}),V{.513,.093,.193},Dark,.019);
                for(float x:{-.218f,.218f})bolt(clip*at(V{x,-.294,.133}),.021,Steel);
            }
            for(float x:{-2.88f,-2.57f})for(int k=0;k<4;k++){
                M link=cheek*at(V{x+.372f*k,.711f+.161f*k,3.661})*rz(.354);
                box(link,V{.294,.061,.109},Dark,.014);
            }
        }
        // 深色防尘盖和脚弓之间的楔形卡隼有两道机加工纹，斜照时显出局部金属底色。
        M latch=cheek*at(V{-2.223,-1.367,4.061})*rz(.481f);
        box(latch,V{1.274,.784,.171},Oxide,.041,.139);
        for(float x:{-.37f,.37f}){
            box(latch*at(V{x,0,.107}),V{.541,.431,.189},Brass,.066,.051);
            bolt(latch*at(V{x,0,.213}),.113,Black);
        }
        line(latch,V{-.67,.31,.124},V{.647,.31,.124},.043,.076,Steel);
        // 过渡甲顺着脚弓向前倾，在踝轴前保留铰链暗缝。
        polygon(cheek*at(Z*3.289f),{{.632,1.476},{1.362,2.559},{2.631,1.366},{4.122,-.138},{3.151,-1.361},{2.263,-1.548},{1.633,-1.126},{1.031,.027}},.636,Blue,.098,.04,true);
        polygon(cheek*at(Z*3.344f),{{2.037,-3.937},{3.32,-4.145},{8.996,-4.047},{9.761,-3.491},{8.536,-2.692},{4.273,-1.841},{2.545,-1.78}},.652,Slate,.086,.035,true);
        polygon(cheek*at(Z*3.573f),{{3.37,-2.091},{7.592,-3.12},{7.711,-2.613},{8.793,-2.646},{7.361,-1.747},{5.261,-.754},{4.214,-.314},{3.497,-1.437}},.327,Blue,.079,.023,true);
        M inset=cheek*at(V{5.792,-3.393,3.71});
        box(inset,V{3.771,.982,.167},Dark,.039,.173);
        for(int k=0;k<7;k++){
            M hatch=inset*at(V{(k-3)*.497f,-.049,.092});
            box(hatch,V{.428,.81,.111},CastIron,.034,.074);
            for(int v=0;v<4;v++)box(hatch*at(V{0,v*.151f-.243f,.053}),V{.364,.078,.053},Dark,.011);
        }
        for(int k=0;k<3;k++)line(cheek,V{4.24,-1.65f-.111f*k,3.761},V{7.391,-2.459f-.111f*k,3.759},.021,.022,Slate);
        line(cheek,V{2.52,-4.107,3.714},V{3.064,-1.839,3.714},.298,.188,Slate);
        polygon(cheek*at(Z*3.881f),{{2.13,-4.162},{2.517,-4.214},{3.24,-1.61},{2.139,-1.844}},.127,Slate,.051,.063,true);
        for(int u=0;u<6;u++){
            M relief=cheek*at(V{-5.82f+u*.711f,-.014f+u*.313f,3.637})*rz(.387);
            box(relief,V{.687,.061,.032},Oxide,.01);
            for(int b=0;b<3;b++)bolt(relief*at(V{b*.211f-.221f,.117,.019}),.028,Steel);
        }
    }
    // 小腿轴向较长，压板嵌入铰链。轴套外缘光亮，内腔在光照下保持暗色。
    // 实拍脚掌前缘的投影短于大腿宽度的两倍，压缩足尖而保持足根和轴心不动。
    for(auto& vertex:verts){
        if((int(vertex.pos.w)>>6)!=bone||vertex.pos.z<1.51f)continue;
        vertex.pos.z=1.51f+(vertex.pos.z-1.51f)*.937f;
        vertex.normal=q(norm(v(vertex.normal)/V{1,1,.937}),vertex.normal.w);
    }
    // 小腿骨架为内外两根主梁。两侧可见细管、活塞、膝轴和纺锤形后整流罩。
    bone=Leg0+j;
    M ankle=side*at(-Y*20.94f);
    cyl(ry(pi/2),2.581,7.429,Dark,40,.149);
    for(int sign:{-1,1}){
        M out=ankle*axes(X,Y,Z*sign);
        M knee=out*at(V{0,20.94,3.336});
        cyl(knee,2.447,1.687,Black,48,.212);
        ring(knee*at(Z*.826f),2.341,1.439,.227,Oxide,48,.083);
        ring(knee*at(Z*.943f),2.317,1.739,.267,Dark,40,.079);
        for(int k=0;k<15;k++){
            M sector=knee*rz(k*tau/15);
            box(sector*at(V{0,1.913,1.006}),V{.682,.488,.171},Slate,.048,.138);
            bolt(sector*at(V{0,1.929,1.104}),.084,Oxide);
        }
        cyl(knee*at(Z*.948f),1.456,.627,Black,36,.143);
        cyl(knee*at(Z*1.201f),.986,.276,Dark,18,.081);
        ring(knee*at(Z*1.249f),1.414,1.317,.136,Brass,40,.023);
        ring(knee*at(Z*1.347f),.689,.538,.128,Slate,24);
        for(int i=0;i<5;i++)box(knee*rz((i-2)*.211f)*at(V{0,1.239,1.276}),V{.197,.104,.096},i>2?Black:NavG,.022);
        M brace=out*at(Z*2.31f);
        polygon(brace,{{-2.816,.814},{1.762,.399},{2.341,7.639},{3.961,15.526},{1.297,20.951},{-2.371,20.061},{-2.791,15.861},{-2.244,9.137}},2.12,Black,.14,.032);
        for(int k=0;k<2;k++){
            M cylinder=out*at(V{-2.871f-k*.721f,2.431f+k*1.236f,2.399f-.982f*k})*rz(.121f);
            rod(cylinder,O,Y*15.87f,.359f,Steel,18);
            rod(cylinder,Y*.496f,Y*5.87f,.574f,Oxide,20);
            for(int i=0;i<4;i++)cyl(cylinder*at(Y*(5.94f-.298f*i))*rx(1.571f),.631,.151,Dark,20);
            rod(cylinder,Y*11.19f,Y*15.91f,.538,Black,16);
            hose(cylinder,V{.446,.721,.541},V{.771,4.942,.641},V{.012,8.481,.887},V{.21,15.64,.122},.103,Rubber,18);
        }
        for(int k=0;k<2;k++){
            M kidney=out*at(V{-4.827f-k*.331f,6.584f+6.371f*k,.769});
            ball(kidney,V{1.483,3.726,1.386},Black,30);
            skin(kidney,13,11,[](float x,float y,float d){
                float a=-1.67f+x*2.169f,b=-1.09f+y*2.227f;
                return V{(1.519f+d)*cosf(b)*sinf(a),(3.812f+d)*sinf(b),(1.437f+d)*cosf(a)*cosf(b)};
            },Slate,.133);
            for(int r=0;r<11;r++)box(kidney*at(V{-.06,.25f*(r-5),1.456f-.016f*(r-5)*(r-5)}),V{1.213,.135,.259},Dark,.04,.05);
        }
        // 罩与胫骨之间露出短联杆和波纹防尘套。高亮随膝盖伸展停在轴套上。
        for(int k=0;k<2;k++){
            M shock=out*at(V{-3.671f-k*.881f,8.346f+k*.872f,2.681f-k*.513f})*rz(.166f);
            rod(shock,-Y*4.76f,Y*7.113f,.321f,k?Oxide:Silver,16);
            cyl(shock*rx(pi/2),.443,2.617,Dark,24);
            for(int l=0;l<13;l++)cyl(shock*at(Y*(1.16f-l*.192f))*rx(pi/2),.484,.083,Oxide,16,.01);
            for(float h:{-3.1f,4.739f}){
                M link=shock*at(Y*h);
                cyl(link*rx(pi/2),.471,2.14,Black,16);
                ring(link*rx(pi/2),.518,.418,.286,Steel,16);
                cyl(link*at(Z*.201f),.49,.472,Oxide,16);
                bolt(link*at(Z*.507f),.181,Steel);
            }
        }
        polygon(out*at(Z*3.156f),{{-2.81,.427},{1.734,1.527},{1.271,6.024},{1.42,9.579},{-2.979,13.864},{-3.204,10.196},{-2.26,6.121}},1.084,Blue,.144,.04,true);
        polygon(out*at(Z*3.608f),{{-2.724,1.197},{-.393,1.421},{-.394,7.772},{-2.761,10.416},{-2.374,6.434}},.241,Slate,.063,.026,true);
        polygon(out*at(Z*3.307f),{{-3.226,10.118},{1.729,6.116},{3.376,10.471},{4.108,15.793},{2.483,18.624},{-1.406,19.533},{-3.338,16.393}},1.31,Blue,.132,.071,true);
        polygon(out*at(Z*3.969f),{{-2.846,10.081},{.991,7.291},{.216,18.301},{-2.201,18.594},{-3.162,15.933}},.253,Blue,.082,.003,true);
        polygon(out*at(Z*3.946f),{{1.37,7.116},{2.976,10.311},{3.314,15.427},{2.86,17.32},{.491,18.294}},.214,Blue,.075,.021,true);
        line(out,V{-.56,1.434,3.786},V{-.271,13.788,4.041},.102,.126,Dark);
        line(out,V{-.427,1.434,3.768},V{-.096,13.788,4.012},.044,.093,Silver);
        for(int k=0;k<12;k++)box(out*at(V{-3.449,12.864f+k*.359f,3.301}),V{.627,.222,.923},Oxide,.061,.082);
        for(int k=0;k<7;k++)line(out,V{2.111,15.281f+k*.321f,3.99},V{3.89,16.009f+k*.321f,3.988},.089,.171,Black);
        line(out,V{.726,1.853,3.731},V{1.438,6.47,3.761},.073,.095,Red);
        for(int k=0;k<2;k++)box(out*at(V{-1.647,2.28f+k*1.729f,3.773}),V{1.484,1.397,.052},Blue,.018,.156);
    }
    auto front=[](float u,float v,float d){
        float angle=(u-.5f)*pi;
        float y=1.513f+v*16.774f-.774f*cosf(angle);
        float r=2.58f+2.21f*ease(.318f,.908f,v)+.351f*cosf(v*tau+.139f)-.473f*ease(.816f,1.f,v);
        return V{(3.398f+.456f*v+d)*sinf(angle),y,(r+d)*cosf(angle)+.309f*v};
    };
    for(int i=0;i<4;i++)skin(frame,9,19,[&](float u,float v,float d){return front((i+.99f*u)/4,v,d);},Blue,.21);
    polygon(at(V{0,-3.27,4.738}),{{-2.849,-1.379},{0,-3.187},{2.906,-1.398},{2.838,2.374},{0,1.816},{-2.846,2.391}},1.069,Slate,.162,.087,true);
    for(int k=0;k<6;k++)box(at(V{0,-4.622f+.311f*k,5.292}),V{3.481,.169,.155},Dark,.031,.04);
    lamp(at(V{0,-2.362,5.321}),3,.186,Backlight);
    // 上段胫甲的冷弯钢板向膝轴外展。外缘有两层倾斜压边，足尖受力时给伸缩油缸留出行程。
    auto shinCover=[](float u,float v,float d){
        float a=mix(-1.69f,2.051f,u);
        float c=cosf(a),h=sinf(a);
        float open=ease(.041f,.879f,v);
        float x=3.744f+.637f*open+.379f*sinf(pi*v)+.156f*h;
        float y0=-13.136f+1.787f*h+.431f*c;
        float y1=-3.014f+.811f*h+.441f*c;
        float z=4.663f+1.224f*open+.261f*sinf(pi*v);
        float phase=1.f-ease(.446f,.986f,fabsf(h));
        float indent=ease(.451f,.871f,v)*phase;
        return V{(x+d)*h*(1.107f-.107f*h*h),mix(y0,y1,v),
            .219f+(z+d)*c*(1.207f-.207f*c*c)-.371f*indent};
    };
    M mirror=axes(X*s,Y,Z);
    constexpr float seams[]={0,.151f,.351f,.579f,.768f,1.f};
    for(int layer=0;layer<2;layer++)for(int n=0;n<5;n++){
        float x=seams[n],width=seams[n+1]-seams[n]-.00241f;
        auto slab=[&](float u,float v,float d){
            float f=x+u*width,overlap=.537f+.049f*cosf(f*4.371f);
            float at=layer?mix(overlap+.019f,1.f,v):mix(.019f,overlap,v);
            float stagger=(layer?.013f:.109f)+.061f*cosf(1.496f*u)*sinf(pi*v);
            return shinCover(f,at,d+stagger);
        };
        skin(mirror,12,17,slab,n==0?Slate:Blue,.319);
        for(float loc:{.018f,.941f}){
            skin(mirror,13,2,[&](float a,float b,float d){return slab(a,loc+b*.027f,d+.033f);},loc<.2f?Oxide:BluePlate,.051);
        }
        for(int k=0;k<7;k++){
            float u=(.5f+k)/7.f;
            V p=slab(u,.077f,.033f);
            M stud=mirror*aim(p,slab(u,.077f,.123f)-p);
            bolt(stud,.038,n==3?Oxide:Steel);
        }
        // 外侧检修窗与短导轨独立于表面涂装，反光在边缘处断开。
        if(n==3&&layer==1){
            for(int k=0;k<5;k++){
                skin(mirror,8,2,[&](float u,float v,float d){return slab(.316f+u*.571f,.147f+.113f*k+.056f*v,d+.046f);},Dark,.093);
            }
            skin(mirror,2,5,[&](float u,float v,float d){return slab(.127f+.123f*u,.136f+.336f*v,d+.047f);},Slate,.109);
        }
    }
    // 护胫外侧由三段折弯板承重。上壳、下裙与两者间的暗缝随截面收分，避免反光跨过所有零件。
    struct Flange{V lo,mid,hi;};
    const Flange edgeBand[]={
        {{5.084,-8.777,-2.937},{4.976,-7.26,-3.127},{4.47,-5.913,-2.967}},
        {{5.311,-9.16,-1.76},{5.26,-7.339,-1.971},{4.98,-5.279,-1.437}},
        {{5.337,-9.261,.247},{5.278,-7.293,.134},{5.212,-4.666,.287}},
        {{5.346,-10.17,2.487},{5.227,-7.743,2.477},{4.983,-3.351,2.188}},
        {{4.544,-11.031,4.137},{4.811,-8.327,4.537},{4.569,-3.41,4.18}},
        {{3.231,-11.817,5.764},{3.349,-9.031,5.514},{3.291,-3.851,5.261}},
        {{.78,-12.447,6.464},{1.014,-9.417,6.371},{.781,-4.616,6.181}},
        {{.093,-12.311,6.413},{.187,-9.547,6.414},{.086,-4.829,6.211}}
    };
    for(int n=0;n<7;n++)for(int upper=0;upper<2;upper++){
        Flange a=edgeBand[n],b=edgeBand[n+1];
        if(slipDetail&&!j){
            // 浪尖下的仰视能看清右胫外罩。前压板低于后止口，遇浪时在两层钢板间留下排水的通道。
            auto rampProfile=[](Flange c){
                float crest=ease(1.916f,5.136f,c.mid.z);
                float socket=1.f-ease(1.313f,4.121f,c.mid.z);
                float nose=1.f-ease(.216f,1.817f,c.mid.x);
                c.hi.y-=.617f+.261f*crest-.116f*nose;
                c.mid.y-=.047f+.111f*crest;
                c.lo.y-=.411f+.247f*crest-.213f*socket;
                c.hi.z-=.133f*socket-.117f*crest;
                c.mid.x+=.111f*socket+.171f*crest;
                c.lo.x+=.327f*socket+.216f*crest;
                c.lo.z+=.231f*crest;
                return c;
            };
            a=rampProfile(a);b=rampProfile(b);
        }
        auto panel=[&](float u,float v,float d){
            float across=.008f+.984f*u;
            V lo=mix(upper?a.mid:a.lo,upper?b.mid:b.lo,across);
            V hi=mix(upper?a.hi:a.mid,upper?b.hi:b.mid,across);
            V p=mix(lo,hi,.026f+.951f*v);
            V axis=norm(V{p.x*1.141f,0,p.z});
            float chamfer=.066f*(1-ease(0,.091f,min(min(v,1-v),min(u,1-u))));
            float curve=(upper?.163f:.039f)*sinf(pi*u)*(.874f+.21f*sinf(pi*v));
            return p+axis*(d+.051f+curve-chamfer);
        };
        skin(mirror,13,15,panel,upper||n>=2?Blue:Slate,.271f,-1);
        for(float y:{.034f,.936f}){
            skin(mirror,12,2,[&](float u,float v,float d){return panel(u,y+.03f*v,d+.031f);},upper&&y<.1f?Oxide:BluePlate,.033f,-1);
        }
        for(float x:{.061f,.929f})for(float y:{.123f,.893f}){
            V p=panel(x,y,.029f);
            bolt(mirror*aim(p,panel(x,y,.17f)-p),.041f,Oxide);
        }
        if(slipDetail&&!j){
            // 止口各自倒角，边缘有窄的金属压条。旧漆的折角仍可映到下方的湿板。
            if(upper){
                skin(mirror,9,4,[&](float u,float v,float d){return panel(u,.891f+.071f*v,.043f+.029f*sinf(pi*v)+d);},Steel,.047f,-1);
                if(n==2||n==4)for(int z=0;z<4;z++){
                    float x=.117f+z*.169f;
                    V p=panel(x,.817f,.034f);
                    bolt(mirror*aim(p,panel(x,.817f,.17f)-p),.057f,Steel);
                }
            }else{
                skin(mirror,17,7,[&](float u,float v,float d){
                    return panel(u,.016f+.221f*v,d+.094f+.066f*sinf(pi*v));
                },n==2||n==6?Silver:Slate,.116f,-1);
                skin(mirror,17,3,[&](float u,float v,float d){return panel(u,.019f+.056f*v,d+.159f);},Steel,.067f,-1);
            }
        }
        if(slipDetail&&!j&&!upper&&(n==2||n==3)){
            // 上围板磨损的浅色漆与检修斜纹顺着甲片折角，不跨越拼缝。
            skin(mirror,18,11,[&](float u,float v,float d){
                float s=n==3?.013f+u*(.117f+.63f*v):.077f+.911f*u;
                return panel(s,.171f+.637f*v,d+.127f);
            },n==2?Silver:Ochre,.107f,-1);
        }
        if(n==2&&!upper){
            skin(mirror,11,6,[&](float u,float v,float d){return panel(.031f+.937f*u,.116f+.723f*v,d+.046f);},Steel,.064f,-1);
        }
        if(n==5&&!upper){
            skin(mirror,11,9,[&](float u,float v,float d){return panel(.067f+.898f*u,.113f+.793f*v,d+.041f);},BluePlate,.057f,-1);
        }
    }
    if(slipDetail&&!j){
        // 护胫在脚踝上方收束。留出横贯承力座的检查带，间隙中能看到三节深色支承连杆。
        auto skirt=[](float u,float v,float d){
            float a=mix(-.416f,1.547f,u);
            float z=sinf(a),x=cosf(a);
            float top=-11.017f-2.271f*u-.141f*ease(.177f,.713f,u);
            float bottom=-19.141f-.714f*u+.673f*sinf(pi*u);
            float fluting=.163f*sinf(6.f*pi*u)+.191f*sinf(pi*v);
            float r=5.411f+.411f*u-.537f*v+.671f*sinf(pi*u)+fluting+d;
            return V{x*r,mix(top,bottom,v),z*r+.211f*v};
        };
        for(int n=0;n<4;n++){
            auto front=[&](float u,float v,float d){return skirt(.25f*n+.004f+.241f*u,v,d);};
            skin(mirror,11,18,front,n==0?Slate:Blue,.317f,-1);
            skin(mirror,11,4,[&](float u,float v,float d){return front(u,.016f+.083f*v,d+.067f);},n==0?Steel:BluePlate,.051f,-1);
            skin(mirror,11,2,[&](float u,float v,float d){return front(u,.01f+.018f*v,d+.096f);},Steel,.041f,-1);
            for(float x:{.116f,.861f})for(float y:{.166f,.829f}){
                V p=front(x,y,.043f);
                bolt(mirror*aim(p,front(x,y,.17f)-p),.053f,Oxide);
            }
        }
        for(int n=0;n<6;n++){
            float a=.196f+.139f*n;
            V p=skirt(a,0,-.486f),q=skirt(a,-.327f,-.613f);
            rod(mirror,p,q,.277,Dark,14);
            rod(mirror,p,mix(p,q,.217f),.333,Oxide,14);
            rod(mirror,mix(p,q,.26f),mix(p,q,.33f),.311,Steel,14);
        }
        // 脚踝后部的铸钢弓。打在外缘的冷光绕过圆弧后落进检修口，里侧露出轴承挡圈和三粒铆钉。
        auto shoeArc=[](float u,float v,float d){
            float a=mix(-1.419f,1.867f,u);
            float r=mix(4.061f,2.361f,v)+.217f*cosf(2.17f*a);
            float edge=.337f*sinf(pi*v)+.416f*sinf(pi*u);
            return V{6.181f+edge-.79f*v+.261f*cosf(a)+d,-20.411f+cosf(a)*r,-1.836f+sinf(a)*r};
        };
        skin(mirror,36,11,shoeArc,Blue,.361f,-1);
        skin(mirror,38,5,[&](float u,float v,float d){return shoeArc(u,.689f+.281f*v,d+.113f);},Slate,.119f,-1);
        skin(mirror,38,4,[&](float u,float v,float d){return shoeArc(u,.617f+.057f*v,d+.137f);},Steel,.091f,-1);
        skin(mirror,38,4,[&](float u,float v,float d){return shoeArc(u,.093f+.041f*v,d+.091f);},BluePlate,.117f,-1);
        M axle=mirror*axes(Y,Z,X,V{4.947,-20.411,-1.836});
        cyl(axle,2.627,.627,CastIron,32,.133);
        cyl(axle*at(Z*.369f),2.316,.149,Black,32,.061);
        ring(axle*at(Z*.471f),2.227,2.011,.187,Oxide,32,.047);
        ring(axle*at(Z*.533f),2.071,1.873,.113,Oxide,32,.031);
        // 下部有偏心挡片遮住轴心。挡片下沿略向后收，金属弧边前后两端的厚度不同。
        auto latch=[](float u,float v,float d){
            float z=mix(-4.717f,.49f,u)+.63f*v;
            float y=mix(-18.734f+.47f*u,-21.517f-1.19f*u,v);
            return V{5.91f+.33f*sinf(pi*u)-.34f*v+.116f*u+d,y,z};
        };
        skin(mirror,19,9,latch,CastIron,.216f,-1);
        skin(mirror,19,3,[&](float u,float v,float d){return latch(u,.09f+.061f*v,d+.074f);},Slate,.057f,-1);
        for(float x:{.139f,.517f,.863f}){
            V p=latch(x,.316f,.093f);
            bolt(mirror*aim(p,X),.093f,Steel);
        }
        for(int k=0;k<13;k++){
            M swing=axle*rz(-1.47f+.243f*k)*at(V{2.057,0,.634});
            bolt(swing,.076f,k%3?Oxide:Steel);
        }
        // 弓上半片与小腿板叠瓦，内收处给足背留旋转余量，前缘加厚形成两条错开的积水槽。
        auto heelRoof=[&](float u,float v,float d){
            V p=shoeArc(.03f+.741f*u,.019f,d);
            V q=skirt(.013f+.346f*u,.03f,d);
            q.z-=.147f+2.933f*(1.f-u);
            q.x+=.171f;
            V w=mix(p,q,v);w.x+=.317f*sinf(pi*v)+.137f*sinf(u*pi);
            return w;
        };
        skin(mirror,24,17,heelRoof,Blue,.29f,-1);
        for(float k:{.127f,.847f}){
            skin(mirror,4,17,[&](float u,float v,float d){return heelRoof(k+.024f*u,v,.047f+d);},Steel,.066f,-1);
        }
    }
    if(heelDetail){
        // 膝后的折叠支承随胫骨运动。软管从背侧进入开口，斜置轴承上方是两段止挡盖。
        M lateral=axes(Z,Y,X*s);
        M bracket=lateral*at(Z*3.471f);
        polygon(bracket,{{-8.974,-1.614},{-7.714,-4.291},{-6.766,-5.551},{-5.64,-4.811},{-4.936,-1.517},{-5.937,2.183},{-8.09,2.814}},1.247,Black,.153,.116,true);
        polygon(bracket*at(Z*.724f),{{-8.676,-.691},{-7.539,-3.871},{-5.814,-3.966},{-5.977,.071},{-7.414,1.531}},.317,Slate,.091,.091,true);
        M arm=bracket*at(V{-7.447,2.181,.521})*rz(.197);
        box(arm,V{1.836,4.971,1.066},Dark,.166,.231);
        box(arm*at(V{-.549,.061,.551}),V{.497,4.711,.161},Steel,.031,.097);
        for(int j=0;j<5;j++){
            M rib=arm*at(V{.481,-1.903f+j*.877f,.57});
            box(rib,V{.681,.731,.256},BluePlate,.046,.071);
            bolt(rib*at(Z*.141f),.077,Steel);
        }
        rod(bracket,V{-8.711,-1.977,.471},V{-7.344,-4.311,.47},.153,Steel,14);
        rod(bracket,V{-8.711,-1.977,.471},V{-7.931,-3.36,.47},.211,Ochre,16);
        for(int k=0;k<3;k++){
            hose(bracket,V{-6.81,-2.79,.131f*k},V{-6.27,-7.71,1.337f+.151f*k},V{-3.77,-2.34,1.517f+.174f*k},V{-2.47,-.61,.176f*k},.133,Black,22);
        }
        M slide=lateral*at(V{-3.366,.713,4.926})*rz(-.716f);
        box(slide,V{4.91,2.841,1.34},Blue,.249,.493);
        for(int j=0;j<3;j++){
            M plate=slide*at(V{1.454f*j-1.583,.387,.694});
            box(plate,V{1.36,1.893,.149},j==0?Slate:BluePlate,.034,.104);
            box(plate*at(V{.466,-.324,.076}),V{.116,.811,.056},Dark,.014);
            bolt(plate*at(V{.389,.516,.09}),.061,Steel);
        }
        box(slide*at(V{-.071,-1.113,.677}),V{3.77,.286,.191},Steel,.036,.116);
        // 油缸外侧的弧片分两段投影在长行程杆上，贴边一圈窄高光标明缸体的半径。
        for(int half=0;half<2;half++){
            M cover=lateral*at(V{-6.437,-16.187f+half*8.166f,4.137})*rz(half?-.077f:.159f);
            auto skinplate=[&](float u,float v,float d){
                float span=1.-.301f*(1.-ease(.091f,.384f,v))-.163f*ease(.791f,.971f,v);
                float a=-1.311f+2.74f*u;
                float z=(1.431f*span+d)*sinf(a)-.417f*sinf(2*pi*v);
                float y=6.011f*v-2.871f+.614f*u;
                float x=(.97f*span+d)*cosf(a)-.334f;
                return V{z,y,x};
            };
            skin(cover,18,26,skinplate,Dark,.184,1);
            skin(cover,2,25,[&](float u,float v,float d){return skinplate(.116f+.057f*u,.031f+.941f*v,.044f+d);},Steel,.046,1);
            for(int k=0;k<4;k++){
                skin(cover,18,2,[&](float u,float v,float d){return skinplate(u,.167f+k*.181f+.014f*v,d+.061f);},k==3?Oxide:Black,.047,1);
            }
        }
        M lever=lateral*at(V{-4.677,-11.137,4.781})*rz(.27);
        rod(lever,Y*-5.17f,Y*4.871f,.381,Dark,20);
        for(int j=0;j<16;j++){
            M link=lever*at(Y*(.591f*j-4.331f))*rx(pi*.5f);
            ring(link,.549,.341,.547,j%5?Black:Oxide,18,.041);
        }
        // 外侧侧板和小腿之间由三角腹板过渡，末端弯向踝轴。沿长边补上不锈钢包边和一列沉头螺栓。
        auto wedge=[](float u,float v,float d){
            float z=1.316f+.976f*u+(1.711f+.311f*u)*powf(v,2.57f);
            float x=4.677f+.261f*sinf(pi*v)-.677f*u+.263f*v+d;
            float y=mix(-19.137f+.147f*u,-8.677f-.176f*u,v);
            return V{x,y,z};
        };
        skin(mirror,9,31,wedge,Slate,.181,-1);
        skin(mirror,3,31,[&](float u,float v,float d){return wedge(.827f+.096f*u,v,d+.053f);},Steel,.057,-1);
        for(int n=0;n<7;n++){
            V p=wedge(.669,.044f+.131f*n,.061);
            bolt(mirror*at(p)*ry(pi*.369f),.044,Oxide);
        }
        // 膝下承力甲先绕过后侧油缸，再收向胫骨。五道折线用同一组轮廓，压边沿实际曲率转折。
        const Flange band[]={
            {{3.891,-9.941,-5.321},{4.461,-7.061,-5.544},{4.013,-5.061,-4.87}},
            {{4.921,-11.133,-4.833},{5.143,-7.337,-4.752},{4.281,-4.681,-3.971}},
            {{5.446,-11.774,-3.103},{5.633,-7.391,-3.217},{5.118,-4.711,-2.613}},
            {{5.491,-12.163,-1.749},{5.771,-7.414,-1.619},{5.447,-4.432,-1.326}},
            {{5.661,-14.04,-.221},{5.857,-8.526,.143},{5.573,-4.388,.477}},
            {{5.421,-12.493,2.248},{5.731,-8.382,2.317},{5.311,-4.166,2.438}},
            {{4.861,-9.957,3.691},{5.119,-7.196,4.117},{4.434,-3.431,4.171}},
            {{3.881,-9.831,4.841},{4.141,-7.132,5.027},{3.661,-3.511,5.157}},
            {{2.766,-9.233,5.563},{2.663,-7.664,5.841},{2.647,-4.353,5.693}}
        };
        for(int k=0;k<8;k++){
            const Flange& a=band[k];
            const Flange& b=band[k+1];
            auto plate=[&](float u,float v,float d){
                float s=.001f+.998f*u;
                V lo=mix(a.lo,b.lo,s),mid=mix(a.mid,b.mid,s),top=mix(a.hi,b.hi,s);
                V p=mix(lo,top,v)+4.f*v*(1-v)*(mid-.5f*(lo+top));
                V normal=norm(V{p.x*.961f,0,p.z*.571f});
                float fold=.043f*sinf(pi*s)*(.413f+.716f*sinf(pi*v));
                float shoulder=k<=3?.046f:.091f;
                float bevel=shoulder*(1-ease(.002f,.069f,min(v,1-v)));
                return p+normal*(d+fold-bevel)+Y*(.097f*sinf(pi*u)*v);
            };
            skin(mirror,16,22,plate,k==0?Slate:Blue,.342,-1);
            skin(mirror,16,3,[&](float u,float v,float d){return plate(u,.022f+.021f*v,d+.087f);},k<4?BluePlate:Oxide,.079,-1);
            skin(mirror,16,2,[&](float u,float v,float d){return plate(u,.044f+.007f*v,d+.076f);},k==2?Steel:Slate,.036,-1);
            if(k==1||k==4||k==6){
                skin(mirror,2,19,[&](float u,float v,float d){return plate(.923f+.051f*u,.016f+.948f*v,d+.064f);},Slate,.091,-1);
                for(int j=0;j<7;j++){
                    float h=.094f+.129f*j;
                    V p=plate(.947f,h,.078f);
                    bolt(mirror*aim(p,plate(.947f,h,.169f)-p),.038,Oxide);
                }
            }
            if(k>=4){
                // 斜压住上半副护胫的联动护板随膝轴转向，下面仍能看到短行程活塞。
                auto shell=[&](float u,float v,float d){
                    float lean=.849f-.204f*(k-4+u);
                    return plate(u,mix(lean,.991f,v),d+.289f+.353f*v-.137f*(1-ease(0,.11f,v)));
                };
                skin(mirror,13,16,shell,Blue,.357,-1);
                for(int j=0;j<2;j++){
                    skin(mirror,13,2,[&](float u,float v,float d){return shell(u,.167f*j+.041f+.027f*v,d+.047f);},j?Dark:BluePlate,.076,-1);
                }
            }
        }
        M cover=ankle*at(V{0,0,4.166});
        polygon(cover,{{-2.916,9.63},{-2.139,3.131},{-1.681,1.876},{-.241,1.464},{-.096,7.733},{-1.181,9.183}},.431,Slate,.086,.081,true);
        polygon(cover*at(Z*.034f),{{-.081,1.449},{1.643,1.459},{1.316,6.147},{3.784,10.237},{.111,10.019}},.491,Blue,.093,.041,true);
        line(cover,V{-.113,1.463,.269},V{-.101,7.46,.283},.063,.061,Oxide);
        for(int k=0;k<4;k++){
            M edge=cover*at(V{-1.376,4.131f+k*.171f,.226});
            box(edge,V{1.974,.033,.043},Oxide,.009);
            bolt(edge*at(V{.743,0,.023}),.022,Steel);
        }
        for(int h:{0,1}){
            M jack=mirror*at(V{2.531f+.136f*h,-14.69f+7.96f*h,-6.287f-.217f*h})*rx(-.111f);
            // 收口改成斜切的分片外罩。两道吸能波纹和窄检修口绕后侧油管折返。
            auto curve=[](float u,float v,float d){
                float a=-1.894f+3.326f*u;
                float w=1.f-.371f*ease(.681f,.987f,v)-.264f*(1-ease(.071f,.247f,v));
                float r=1.611f*w+.036f*cosf(6.f*a);
                float y=mix(-3.831f+.423f*sinf(a),3.446f-.189f*cosf(a),v);
                float back=-.731f*ease(.57f,.971f,v)+.447f*(1.-ease(.094f,.241f,v));
                return V{(r+d)*cosf(a),y,(r+d)*sinf(a)+back};
            };
            for(int n=0;n<4;n++){
                float b0=n<2?.0f:.544f;
                skin(jack,15,19,[&](float u,float v,float d){
                    float s=(n%2+u*.997f)*.5f;
                    float t=mix(b0,n<2?.536f:1.f,v);
                    float offset=n<2?.074f:0.f;
                    return curve(s,t,d+offset-.056f*(1.f-ease(.0,.046,min(u,1.f-u))));
                },n==0?BluePlate:n==1?Blue:Slate,.226,-1);
            }
            for(float v:{.026f,.093f,.481f,.521f,.761f,.791f,.964f})
                skin(jack,26,3,[&](float u,float y,float d){return curve(u,v+.019f*y,d+.096f);},v>.94f?Steel:Oxide,.089,-1);
            for(float u:{.136f,.871f})skin(jack,2,22,[&](float x,float v,float d){return curve(u+x*.027f,v,d+.094f);},Dark,.113,-1);
            for(int i=0;i<12;i++){
                M seat=jack*at(V{1.416f,-1.091f+.207f*i,-.101});
                box(seat,V{.421,.13,1.41},Black,.051,.022);
                box(seat*at(V{.187f,-.047,.051f})*rz(.266),V{.076,.157,.971},Oxide,.018,.02);
            }
            M tube=jack*at(V{1.139,.17,1.483});
            rod(tube,-Y*4.f,Y*4.f,.237,Steel,18);
            rod(tube,-Y*2.693f,Y*2.116f,.317,Black,18);
            for(int n=0;n<12;n++)ring(tube*at(Y*(-1.716f+.247f*n))*rx(pi*.5f),.341f,.291f,.159,Oxide,20,.029);
        }
        {
            M pinSeat=cover*at(V{-2.819,4.141,.041})*rz(.357);
            for(int n=0;n<13;n++){
                M fin=pinSeat*at(Y*(.327f*n-1.413f));
                box(fin,V{.487,.257,.367},Oxide,.067,.112);
                box(fin*at(Z*.167f),V{.381,.099,.084},Black,.021);
            }
        }
        // 上下两段整流罩由贯通的压杆连接。镀铬杆只从相邻两片挡板的切口露出来。
        for(int s:{-1,1}){
            M yoke=mirror*at(V{2.317f+.391f*s,-10.44f,-5.917f+.387f*s});
            rod(yoke,Y*-4.21f,Y*4.61f,.71,Black,26);
            rod(yoke,Y*-2.371f,Y*1.679f,.771,Oxide,26);
            for(int n=0;n<6;n++){
                M joint=yoke*at(Y*(.327f*n-.407f))*rx(pi*.5f);
                ring(joint,.893,.761,.161,n%2?Steel:Dark,22,.024);
            }
            hose(yoke,V{.47,-.617,-.13},V{1.716,-.241,.16},V{1.341,1.341,.321},V{.173,1.893,.33},.085,Rubber,12);
        }
        M groove=mirror*at(V{3.297,-12.111,-5.427});
        rod(groove,Y*-6.811f,Y*6.47f,.169,Black,14);
        for(int n=0;n<7;n++){
            M tab=groove*at(Y*(.741f*n-3.871f));
            rod(tab,O,Z*1.607f,.113,Dark,10);
        }
        M hub=ankle*at(V{0,20.94,4.789});
        cyl(hub,2.23,.481,Black,64,.136);
        ring(hub*at(Z*.283f),1.873,1.714,.094,Oxide,66,.021);
        cyl(hub*at(Z*.257f),1.572,.173,Dark,48,.104);
        M lamp=hub*at(V{.821,-.267,.343});
        ring(lamp,.514,.337,.173,Black,48,.036);
        cyl(lamp,.362,.091,Dark,48,.041);
        for(int k=-3;k<4;k++)lathe(lamp,{{.333,.091},{.283,.097},{.279,.071}},NavG,6,1.43f+.287f*k,1.679f+.287f*k);
        M plug=hub*at(V{-2.001,-1.317,.143});
        for(int k=0;k<7;k++)cyl(plug*at(V{-.047f*k,0,.181f*k}),1.071f+.071f*sinf(2.16f*k),.231,Oxide,30,.047);
        cyl(plug*at(V{-.311,0,1.376}),.861,.271,Black,24,.081);
    }
    // 收紧近景的前缘投影，使下方镀铬支柱只露出接头，保留膝轴和足底实际位置。
    // 裙底留一行短油缸。套环固定在外筒上，露出的亮杆连接下方主梁。
    for(int i=0;i<4;i++){
        float u=i*.24f+.131f;
        V tip=mix(edgeBand[3].lo,edgeBand[5].lo,u)-V{.196,.141,.319};
        V root=tip-V{.427,1.641,.38};
        rod(mirror,root,tip,.277,Oxide,16);
        rod(mirror,tip,mix(root,tip,.587f),.31,Steel,16);
        rod(mirror,root,mix(root,tip,.386f),.39,Dark,16);
        rod(mirror,mix(root,tip,.551f),mix(root,tip,.607f),.36,Black,16);
    }
    for(int k=0;k<2;k++){
        float edge=.121f+(.741f*k);
        V hi=shinCover(edge,.897,.139),lo=shinCover(edge,.13,.193);
        rod(mirror,hi,lo,.108,Oxide);
        rod(mirror,hi,mix(hi,lo,.3f),.174,Dark);
        rod(mirror,mix(hi,lo,.814f),lo,.16,Steel);
    }
    if(heelDetail){
        for(auto& vertex:verts){
            if((int(vertex.pos.w)>>6)!=bone)continue;
            V p=v(vertex.pos);
            float band=ease(-18.94f,-13.36f,p.y)*(1-ease(-7.79f,-.91f,p.y));
            // 按折弯映射的逆转置校正法线，掠射高光能沿收口边连续滑过。
            auto slope=[](float a,float b,float t){float v=ramp(a,b,t);return 6*v*(1-v)/(b-a);};
            float rise=slope(-18.94f,-13.36f,p.y)-slope(-7.79f,-.91f,p.y);
            float lip=ease(1.421f,5.51f,p.z);
            float taper=1-.199f*band*lip;
            float dy=-.199f*p.z*rise*lip;
            float dz=taper-.199f*p.z*band*slope(1.421f,5.51f,p.z);
            V axis=v(vertex.normal);
            axis.z/=dz;
            axis.y-=axis.z*dy;
            vertex.pos.z=p.z*taper;
            vertex.normal=q(norm(axis),vertex.normal.w);
        }
    }
}
}
