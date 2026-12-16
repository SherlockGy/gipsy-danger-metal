#include "Model.hpp"
namespace sea {
// 链条按弧长等分。下沿相对车架向后走过的距离，恰好抵消车架的世界位移。
Train movingTrain(const Skeleton& joints,float t){
    Train train;
    std::copy(joints.begin(),joints.end(),train.begin());
    V base=launch(t);
    float advance=base.z+5.716f;
    // 液压悬挂只让上层作细小的垂向起伏，履带始终和地面相切。
    base.y=mix(15.46f,-30.86f,ease(23.446f,28.282f,t));
    for(int end=0;end<2;end++){
        M unit=at(base+V{0,-7.537f,end?16.607f:-11.424f})*axes(Z,Y,-X);
        for(int n=0;n<shoes;n++){
            float d=n*linkStep-advance;
            d-=chainLength*floorf(d/chainLength);
            float theta=0.f,x,y=.45f;
            if(d<2*halfRail){
                x=d-halfRail;y-=returnRadius;
            }else if(d<2*halfRail+pi*returnRadius){
                theta=(d-2*halfRail)/returnRadius;
                x=halfRail+returnRadius*sinf(theta);y-=returnRadius*cosf(theta);
            }else if(d<4*halfRail+pi*returnRadius){
                theta=pi;x=3*halfRail+pi*returnRadius-d;y+=returnRadius;
            }else{
                theta=pi+(d-4*halfRail-pi*returnRadius)/returnRadius;
                x=-halfRail+returnRadius*sinf(theta);y-=returnRadius*cosf(theta);
            }
            train[shoeBase+end*shoes+n]=unit*at(V{x,y,0})*rz(theta);
        }
        for(int i=0;i<wheels;i++){
            bool turn=i==0||i==wheels-1;
            float r=turn?1.59f:.591f;
            V q=turn?V{(i?1.f:-1.f)*halfRail,.45f,0}:V{(i-5)*.668f,-.669f,0};
            train[wheelBase+end*wheels+i]=unit*at(q)*rz(-advance/r);
        }
    }
    return train;
}
void Model::crawler(int set){
    bone=Dolly;
    bool inside=set==Workshop;
    // 纵向龙骨承受两列履带的反力。顶面与足底采用同一标高，护栏留出足尖净空。
    box(at(-Y*2.1f),V{27.73,4.18,41.04},CastIron,.162,.26);
    for(int k=0;k<7;k++){
        float z=k*6.f-17.98f;
        box(at(V{0,-.168,z}),V{28.15,.336,5.981},Enamel,.036);
        box(at(V{0,-4.461,z}),V{22.467,.71,5.886},Black,.087,.129);
        for(float x:{-8.f,8.f}){
            box(at(V{x,-4.91,z}),V{1.846,.876,5.933},Dark,.061);
            box(at(V{x,-.01,z}),V{7.499,.02,5.714},Asphalt,.004);
        }
    }
    for(int s:{-1,1}){
        M side=axes(Z,Y,X*s);
        M wall=side*at(Z*13.91f);
        for(int k=0;k<9;k++){
            float x=-18.4f+4.6f*k;
            M panel=wall*at(X*x);
            box(panel*at(-Y*2.226f),V{4.591f,4.223,.284},Enamel,.037);
            box(panel*at(-Y*.089f),V{4.6,.172,.437},ChromeYellow,.019);
            if(x<-2.f){
                float h=min(.73f,.126f*(-x-1.2f));
                box(panel*at(Y*(h*.5f-.113f)),V{4.603,h,.33},Enamel,.021);
                line(panel,V{-2.3,h+.139f,.123},V{2.3,h-.142f,.123},.106,.116,ChromeYellow);
            }
            for(float y:{-4.28f,-2.17f,-.29f}){
                box(panel*at(V{0,y,.162}),V{4.61,.061,.066},Oxide,.009);
                if(inside&&s==-1)for(int l=-5;l<=5;l++){
                    for(float dy:{-.092f,.092f})cyl(panel*at(V{l*.392f,y+dy,.151}),.029,.024,Steel,6,0);
                }
            }
            if(k<3||k>=7){
                box(panel*at(V{0,-2.27,.23}),V{.221,4.327,.201},CastIron,.029);
                for(int h=0;h<2;h++)
                    box(panel*at(V{0,-1.323f-1.771f*h,.216}),V{4.609,.114,.087},Oxide,.009);
            }
            box(panel*at(V{2.191,-4.236,.19}),V{.094,.068,.041},k%3==0?Amber:NavR,.008);
        }
        // 焊接的薄壁裙板、号牌和出击队徽位于主梁外缘。
        label(wall*at(V{7.811,-1.301,.193}),2.824,1.491,Flag);
        label(wall*at(V{-3.045,-1.283,.206}),1.74,1.654,Bay);
        for(int n=0;n<5;n++){
            float y=n?-2.409f-.947f*((n-1)/2):-1.358f;
            M place=wall*at(V{-4.197f+(n>0&&n%2==0?1.395f:0),y,.202});
            if(n==0){
                cyl(place,.507,.056,Oxide,28,.018);
                label(place,.987,.987,Graphic,.043);
            }else{
                label(place,.809,.801,Squadron);
                for(int i=int(verts.size())-4;i<verts.size();i++)verts[i].uv.x+=float(n-1);
                box(place*at(V{0,-.381,.016}),V{.481,.031,.061},n>2?White:Hull,.006);
            }
        }
        for(float x:{-4.197f,-2.802f,7.117f,8.472f,9.554f}){
            float y=x<0?-4.061f:x>9?-4.113f:-3.346f;
            M light=wall*at(V{x,y,.317})*rx(-1.571f);
            box(light,V{.311,.314,.144},Black,.019);
            box(light*at(Z*.078f),V{.12,.131,.037},Backlight,.007);
        }
        for(float x:{-6.971f,13.473f}){
            M m=wall*at(V{x,-2.827,.199});
            box(m*at(Y*.417f),V{1.126,4.711,.091},Black,.016,.056);
            for(float t:{-.49f,.49f})box(m*at(X*t),V{.121,4.981,.287},Oxide,.012);
            for(int n=-10;n<=10;n++)box(m*at(V{0,n*.232f,.102}),V{.914,.112,.141},Dark,.019);
        }
        // 折返梯的踏步和上层扶手是独立实物。近侧缝隙会透出橙色工作灯。
        M stairs=wall*at(Z*.872f);
        float lo=1.084f,hi=4.394f;
        for(int k=0;k<3;k++){
            float x=k%2?lo:hi,angle=k%2?1.f:-1.f;
            M start=stairs*at(V{x,-2.037f*k,0});
            stairFlight(start,(hi-lo)*angle,-2.037f,1.011f,15,Oxide);
            float end=x+(hi-lo+.423f)*angle;
            M base=stairs*at(V{end,-2.037f*(k+1),0});
            box(base,V{.92,.158,1.173},CastIron,.019);
            fence(base*at(Z*.551f),.947,.823,Oxide,1);
            fence(base*at(X*.451f*angle)*ry(pi/2),1.101,.846,Oxide,1);
            if(k!=1)box(base*at(V{0,-.091,.219}),V{.423,.033,.169},NavR,.006);
        }
        fence(wall*at(V{-7.991,0,-.271}),25,.764,Dark,27);
        fence(wall*at(V{13.155,0,-.271}),14.361,.764,Dark,16);
        for(float x:{-17.f,5.61f})for(int k=0;k<2;k++)box(wall*at(V{x+.31f*k,-1.641,.267}),V{.059,5.691,.069},Steel,.009);
        // 液压释放管路。接头、阀盘和法兰沿护壁延伸。
        M valve=wall*at(V{13.701,-2.594,.612});
        hose(valve,V{0,-1.981,0},V{0,.259,0},V{-.314,0,0},V{1,0,0},.189,Oxide,10);
        rod(valve,X*.71f,X*7.411f,.192,CastIron,14);
        for(int k=0;k<4;k++){
            M flange=valve*at(X*(.684f+k*1.627f))*ry(pi/2);
            cyl(flange,.279,.318,Steel,12);
            ring(flange,.303,.219,.124,Oxide,14);
        }
        M wheel=valve*at(V{1.363,0,.374});
        ring(wheel,.253,.216,.047,ChromeYellow,24,.009);
        for(int k=0;k<3;k++)box(wheel*rz(k*pi/3.f),V{.499,.034,.026},ChromeYellow,.005);
        if(inside&&s<0){
            // 横向承力箱藏在吊梯之后。钠灯扫过通孔，热光只落在下缘与两排铆钉上。
            M cradle=side*at(V{-.731,-5.077,12.916});
            box(cradle,V{7.331,1.671,1.12},CastIron,.071,.263);
            for(int k=0;k<2;k++){
                M brace=cradle*at(V{-.41f+1.49f*k,.031,.58});
                box(brace,V{k?2.331f:2.04f,.842,.134},Enamel,.019,.116);
                for(int n=-4;n<=4;n++)bolt(brace*at(V{n*.206f,-.34,.083}),.021,Steel);
            }
            M beam=wall*at(V{-.769,-5.463,-.267});
            box(beam,V{8.08,.537,.31},Oxide,.041,.12);
            line(beam,V{-4.037,.271,.196},V{4.047,.271,.196},.063,.046,Slate);
            for(int k=0;k<28;k++){
                M seat=cradle*at(V{.147f*k-2.21f,.573,.662});
                float len=.114f+.046f*((k*k+3*k+51)%7);
                box(seat,V{.106f,len,.116f},Black,.021);
            }
            M outrigger=wall*at(V{7.63,-4.493,.176});
            polygon(outrigger,{{-.96,.205},{3.918,.207},{3.936,.029},{.097,.031},{-.897,-.431}},.101,Oxide,.021);
            box(outrigger*at(V{1.381,.173,.037}),V{4.511,.071,.113},ChromeYellow,.017);
            for(int j:{-1,1}){
                M guide=wall*at(V{j<0?-2.434f:9.94f,-4.267,.116f});
                box(guide,V{.311,.151,.17},Black,.017);
                box(guide*at(Z*.107f),V{.123,.063,.081},j<0?Amber:NavR,.009);
            }
            for(int j=0;j<3;j++){
                M vent=side*at(V{j==0?-9.229f:j==1?4.187f:15.63f,.179f,j==2?10.971f:11.219f});
                M pipe=vent*rx(pi/2);
                cyl(pipe,.367,.531,Black,16);
                ring(vent*at(Y*.331f)*rx(pi/2),.412,.283,.391,Steel,20);
                for(int n=0;n<6;n++)
                    box(vent*at(V{.071f*n-.173f,.61,0}),V{.036,.198,.526},Dark,.007);
                if(j==0)for(float x:{-.927f,.944f}){
                    M seat=vent*at(V{x,.446,.047});
                    box(seat,V{.833,1.32,1.411},Dark,.071,.093);
                    box(seat*at(Z*.743f),V{.724,.904,.066},ChromeYellow,.014);
                    for(int k=0;k<5;k++)box(seat*at(V{(k-2)*.13f,0,.792}),V{.049,.971,.076},Dark,.014);
                }
            }
            for(int i=0;i<4;i++){
                M under=wall*at(V{7.871f+i*.717f,-5.04f,.614f});
                box(under,V{.711,1.591,.944},CastIron,.051,.074);
                box(under*at(V{0,-.331,.477}),V{.516,.741,.134},ChromeYellow,.026,.046);
                for(int k=0;k<5;k++)box(under*at(V{0,.631f-k*.079f,.493}),V{.561,.041,.131},Dark,.011);
                hose(under,V{0,-.376,.561},V{.27,-1.77,.71},V{.711,-.693,1.12},V{.381,-.173,.547},.041,Black);
            }
            for(int j=0;j<4;j++){
                M brake=side*at(V{-7.43f+.316f*j,1.72,12.972});
                box(brake,V{.273,1.943,.286},Black,.043);
                for(int k=0;k<4;k++)box(brake*at(V{.061f*k-.09f,.763,.163}),V{.046,.329,.059},ChromeYellow,.016);
                bolt(brake*at(V{0,-.663,.144}),.091,Oxide);
            }
        }
        // 止退臂与机身保持分离。后端铰接，前端是多道橡胶缓冲块。
        for(int j=0;j<2;j++){
            M block=side*at(V{j?13.291f:-6.563f,j?.604f:.803f,j?10.643f:11.611f})*rz(j?-.771f:.152f);
            if(!j)for(float ext:{-1.311f,1.311f}){
                box(block*at(V{0,-.653,ext}),V{1.917,1.789,.351},Oxide,.061,.247);
                for(int u=0;u<4;u++)box(block*at(V{-.841f+.557f*u,-.417,ext*1.11f}),V{.174,1.156,.12},ChromeYellow,.039);
            }
            box(block*at(Y*.617f),V{1.656,1.944,2.602},Black,.129,.229);
            for(float t:{-1.322f,1.322f}){
                M arm=block*at(Z*t);
                polygon(arm,{{-.878,-.277},{.97,-.391},{.541,1.806},{.319,2.074},{-.461,1.824}},.246,Dark,.041,.061,true);
                cyl(arm,.446,.487,Oxide,22);
                cyl(arm*at(Y*1.698f),.392,.483,Steel,22);
            }
            for(int n=0;n<13;n++)box(block*at(V{0,1.926,(n-6)*.191f}),V{1.982,.613,.149},Tire,.049,.162);
            box(block*at(V{-.401,2.166,1.162}),V{.131,.067,.061},NavR,.012);
        }
        // 两列四履带。踏板的沟槽在着地段跟随地面，不随车壳滑动。
        for(int end:{-1,1}){
            M unit=side*at(V{end<0?-11.424f:16.607f,-7.537,10.198});
            box(unit*at(Y*1.707f),V{8.696,2.254,4.601},Black,.16,.512);
            polygon(unit*at(Y*.336f),{{-5.117,-1.153},{-4.337,-1.586},{4.37,-1.586},{5.062,-.961},{4.876,.647},{2.091,1.72},{-2.267,1.72},{-4.974,.644}},4.209,Black,.131);
            M out=unit*at(Z*2.184f);
            polygon(out,{{-4.396,-.467},{4.39,-.471},{4.286,.371},{2.471,1.634},{-1.646,1.884},{-4.188,.911}},.344,CastIron,.092);
            for(float x:{-2.565f,2.565f}){
                box(out*at(V{x,.597,.174}),V{2.167,1.263,.171},ChromeYellow,.061,.133);
                box(out*at(V{x,.599,.288}),V{.456,.109,.161},Black,.027);
                if(end>0)for(int i=0;i<5;i++){
                    M piece=out*at(V{x*.619f+i*.321f-.681f,.572,.337});
                    box(piece,V{.314,1.163,.247},i%3==0?Oxide:Dark,.051,.147);
                    for(int j=0;j<4;j++)box(piece*at(V{0,j*.221f-.329f,.126})*rz(-.44f),V{.241,.113,.071},Steel,.009);
                }
                box(out*at(V{x+.61f,.553,.31}),V{.151,.113,.093},NavR,.017);
            }
            if(inside&&s<0){
                // 两端均有可翻下的链罩。背板压在滚轮外缘，托架进入水道前收进裙板。
                M fender=unit*at(Z*2.663f);
                if(end<0){
                    polygon(fender,{{-3.741,-.527},{4.114,-.591},{4.64,-.291},{4.34,.936},{-.076,2.781},{-3.41,2.626}},.241,Dark,.066,.074,true);
                    line(fender,V{-.161,2.869,.146},V{4.33,1.041,.146},.136,.18,Oxide);
                    box(fender*at(V{1.533,.501,.186}),V{2.442,1.12,.171},ChromeYellow,.063,.135);
                    M arm=fender*at(V{2.311,1.43,.194})*rz(-.397);
                    box(arm,V{1.51,.219,.291},Oxide,.053,.109);
                    for(float x:{-.66f,.67f})bolt(arm*at(V{x,0,.143}),.147,Steel);
                    cyl(fender*at(V{3.64,.51,.147}),.464,.143,Oxide,21,.057);
                    box(fender*at(V{2.39,.547,.331}),V{.09,.091,.113},NavR,.013);
                }else{
                    polygon(fender,{{-4.393,-.355},{4.623,-.364},{4.573,1.327},{.739,2.371},{-3.026,2.102},{-4.337,1.127}},.243,CastIron,.063,.103,true);
                    for(int j:{-1,1}){
                        M flap=fender*at(V{2.726f*j,.493,.189});
                        box(flap,V{2.171,.976,.231},ChromeYellow,.039,.137);
                        for(int c:{-1,1}){
                            M clamp=flap*at(V{c*.854f,-.273,.167});
                            box(clamp,V{.234,.516,.117},Oxide,.053,.044);
                            bolt(clamp*at(Z*.091f),.061,Steel);
                        }
                    }
                    for(int n=-2;n<=2;n++){
                        M hub=fender*at(V{n*.728f,.954,.331f});
                        box(hub,V{.63,1.287,.367},Oxide,.074,.106);
                        for(int k=0;k<5;k++)box(hub*at(V{0,k*.231f-.486,.211})*rz(.383),V{.511,.104,.161},Tread,.024);
                    }
                    for(int i=-1;i<=1;i++)box(fender*at(V{-2.221f+.094f*i,.516,.421}),V{.067,.171,.079},NavR,.019);
                    box(fender*at(V{.13,2.261,.191}),V{.541,.153,.151},Black,.03);
                    box(fender*at(V{.133,2.297,.294}),V{.164,.097,.084},Light,.019);
                }
            }
            // 两侧同相的节板共用运动矩阵，增加侧向滚轮和实际销轴，避免接地的一排齿随车体滑走。
            int pair=end>0?1:0;
            for(int i=0;i<wheels;i++){
                bone=wheelBase+pair*wheels+i;
                M m=axes(X,Y,-Z*s)*at(Z*12.382f);
                float r=i==0||i==wheels-1?1.592f:.587f;
                cyl(m,r,.39,Dark,24,.056);
                ring(m*at(Z*.179f),r*.901f,r*.773f,.143,Oxide,24,.018);
                cyl(m*at(Z*.239f),r*.443f,.121,Black,10,.019);
                if(inside&&s<0){
                    for(int k=0;k<6;k++){
                        M spoke=m*rz(k*tau/6);
                        box(spoke*at(V{0,r*.611f,.221}),V{.117f,.436f*r,.076f},CastIron,.009);
                        cyl(spoke*at(V{0,.31f*r,.31}),.071f,.057f,k==0?Steel:Oxide,6,.005f);
                    }
                }
            }
            for(int n=0;n<shoes;n++){
                bone=shoeBase+pair*shoes+n;
                M link=axes(X,Y,-Z*s)*at(Z*10.198f);
                box(link,V{linkStep*.943f,.228f,5.016f},Tread,.029);
                box(link*at(-Y*.111f),V{linkStep*.791f,.061,4.916},Tread,.019);
                box(link*at(V{0,-.023,2.519}),V{linkStep*.961f,.241,.186},CastIron,.026);
                if(inside&&s<0){
                    cyl(link*at(V{linkStep*.499f,.006f,2.47f}),.087f,.373f,Oxide,10,.01f);
                    cyl(link*at(V{linkStep*.499f,.006f,2.66f}),.047f,.029f,n%5?Steel:ChromeYellow,6,.007f);
                    box(link*at(V{0,.027,2.616}),V{.194,.063,.039},Tread,.009);
                }
            }
            bone=Dolly;
        }
    }
    if(slipDetail){
        // 低机位从托架侧下方看过来。检修走道上的封闭护壁在最前端分段，底部空隙能看到后排横档。
        M plate=axes(Z,Y,-X,V{-16.184,.343,19.613});
        box(plate*at(V{.029,.303,-.317}),V{20.871,1.896,.433},CastIron,.097,.164);
        for(int i=0;i<10;i++){
            M frame=plate*at(V{-9.366f+2.081f*i,.246,-.046});
            box(frame,V{2.047,1.741,.259},Enamel,.051,.061);
            box(frame*at(V{0,.629,.119}),V{1.917,.274,.091},Oxide,.039);
            for(float side:{-1.f,1.f}){
                box(frame*at(V{.962f*side,0,.113}),V{.061,1.671,.103},Steel,.011);
                for(float y:{-.69f,.721f})bolt(frame*at(V{.819f*side,y,.157}),.044,Steel);
            }
            if(i%4==1){
                M casing=frame*at(V{-.133,-.137,.117});
                box(casing,V{.841,.677,.153},Oxide,.067,.076);
                ring(casing*at(Z*.071f),.231,.177,.127,Steel,15,.018);
                cyl(casing*at(Z*.126f),.187,.067,Black,15,.019);
                bolt(casing*at(Z*.169f),.091,Oxide);
            }
        }
        box(plate*at(V{.071,1.249,.061}),V{21.139,.133,.554},Oxide,.031);
        box(plate*at(V{.071,-.711,.113}),V{21.139,.171,.417},Steel,.044);
        for(float y:{-3.478f,-2.741f,-2.011f})
            rod(plate,V{-10.214,y,.179},V{10.361,y,.179},.047,Steel,10);
        for(int n=0;n<7;n++){
            M beam=plate*at(V{-10.177f+3.411f*n,-2.711,.188});
            box(beam,V{.133,3.811,.171},CastIron,.031);
            for(float sign:{-1.f,1.f}){
                M end=beam*at(Y*1.711f*sign);
                box(end,V{.313,.461,.231},Oxide,.053,.061);
                bolt(end*at(Z*.139f),.079,Steel);
            }
        }
        // 靠舷尾灯沿钢制扶梯照亮第一股回浪。支架和灯罩共同接受出闸口的阴影。
        M winch=axes(Z,Y,-X,V{-14.814,-1.361,-16.13});
        for(float dx:{-1.113f,1.113f}){
            M frame=winch*at(X*dx);
            box(frame*at(V{.07,0,-.113}),V{.773,3.697,.789},CastIron,.171,.127);
            box(frame*at(V{0,0,.313}),V{.546,3.113,.141},Enamel,.047,.033);
            for(int i=0;i<5;i++){
                M cap=frame*at(V{0,.597f*i-1.319f,.39});
                box(cap,V{.381,.291,.077},i==0||i==3?ChromeYellow:Black,.018,.031);
                if(!i||i==3)box(cap*at(Z*.043f),V{.293,.137,.053},i?Amber:Light,.011);
            }
        }
        for(int i=-5;i<=5;i++)rod(winch,V{-1.11,.317f*i,.23},V{1.11,.317f*i,.23},.051,Steel,10);
    }
    // 托架海侧有一段越过履带前缘的检修踏板，两排导引灯随前梁朝下错位。
    if(!inside){
        box(at(V{0,-2.576,24.511}),V{28.13,5.078,8.93},CastIron,.191,.31);
        box(at(V{0,-.167,28.718}),V{28.41,.331,2.17},Enamel,.034);
        fence(at(V{0,.001,29.64}),18.756,1.046,Steel,13);
        for(float s:{-1.f,1.f}){
            M side=axes(Z,Y,s*X,V{s*13.87f,0,24.988});
            fence(side,9.271,.949,Steel,8);
            for(int j=0;j<4;j++)box(side*at(V{-3.447f+2.347f*j,-2.027,.282}),V{2.313,3.747,.301},Enamel,.039);
            box(side*at(V{-.346,-.113,.39}),V{9.117,.269,.333},Oxide,.023);
            M stem=at(V{11.961f*s,-5.017,29.03})*rx(-.263f);
            box(stem,V{6.171,10.91,3.691},CastIron,.264,.837);
            for(int k=0;k<3;k++)box(stem*at(V{0,-2.17f+1.68f*k,1.936}),V{5.211,.219,.811},Steel,.04);
            M ledge=at(V{7.227f*s,-3.957,30.518});
            for(int k=0;k<8;k++)box(ledge*at(V{.417f*k-1.46f,0,0}),V{.291,5.644,.736},Enamel,.037);
            hose(ledge,V{3,-4,-.243},V{0,-.451,-.226},V{1.37,1.331,-.224},V{-1.914,2.07,-.213},.211,Oxide);
            box(at(V{4.718f*s,-9.876,30.53}),V{2.991,.871,.718},Sensor,.107);
            // 履带前段伸出水密围栏，越过海堤时会被崖顶的闪光勾出外沿。
            M walkway=axes(Z,Y,X*s,V{s*14.31f,-5.421,14.617});
            box(walkway,V{18.513,.31,2.881},CastIron,.091);
            fence(walkway*at(Z*1.311f),18.63,2.043,Steel,15);
            fence(walkway*at(Y*2.284f+Z*1.319f),18.63,1.677,Steel,16);
            for(int n=0;n<14;n++){
                M post=walkway*at(V{-8.51f+1.321f*n,2.417,1.48});
                if(slipDetail&&s<0)box(post,V{.081,4.71,.117},CastIron,.023);
                else box(post,V{.129,4.71,.177},Steel,.041);
                box(post*at(V{0,-2.441,.021}),V{1.317,.31,.269},Steel,.071);
                if(n==2||n==7||n==11)box(post*at(V{0,1.711,.113}),V{.23,.306,.21},Amber,.064);
            }
            M fender=walkway*at(V{-10.511,.97,.671});
            for(int j=0;j<3;j++)rod(fender,V{0,.516f*j,.619},V{10.13,.516f*j,.619},.084,Steel,8);
        }
    }
    if(!inside){
        box(at(V{-2.617,-10.739,32.1}),V{1.961,.733,.811},Guide,.061,.19);
        // 越过主灯后的踏步降下两米，外沿立柱和侧向输水管可从海面看见。
        M porch=at(V{0,-2.73,pierLights?30.741f:35.176f});
        box(porch*at(-Y*.52f),V{20.611,1.04,7.461},CastIron,.109,.116);
        box(porch*at(Y*.016f),V{20.739,.311,7.516},Enamel,.061);
        fence(porch*at(Z*3.681f),20.719,1.347,Steel,13);
        for(float s:{-1.f,1.f}){
            M over=porch*axes(Z,Y,X*s)*at(Z*(pierLights&&s>0?6.491f:10.217f));
            fence(over*at(Y*.156f),7.531,1.391,Steel,5);
            // 两侧检修步道留出不同宽度的过光孔。右舷灯从管架外斜射，内侧钢腿缩短以免遮挡下排灯杯。
            float recess=s>0?(pierLights?3.761f:2.437f):0.f;
            box(over*at(V{0,-3.169f+.5f*recess,-1.484}),V{7.41f,5.796f-recess,2.876f},PortalWall,.117,.263);
            for(int k=0;k<4;k++){
                float x=1.846f*k-2.776f;
                box(over*at(V{x,-3.69f+.5f*recess,.103}),V{1.813f,6.231f-recess,.311},CastIron,.106,.157);
                box(over*at(V{x,-4.177f+.5f*recess,.291}),V{1.413f,4.879f-recess,.151},Dark,.036,.187);
            }
            hose(over,V{-4.317,-2.511,.661},V{.719,-2.514,.661},V{3.093,-2.517,.649},V{3.093,-3.461,.641},.217,Oxide,19);
            rod(over,V{3.093,-3.461,.641},V{3.093,-7.751,.636},.217,Oxide,17);
            for(int n=0;n<4;n++){
                float y=-2.736f-n*1.39f;
                cyl(over*at(V{3.093,y,.641})*rx(pi*.5f),.303,.167,Steel,17,.017);
                M support=over*at(V{-3.74f+1.68f*n,-3.742f+.5f*recess,.512});
                box(support,V{.173f,7.403f-recess,.31f},CastIron,.051);
                box(support*at(Z*.16f),V{.311f,7.39f-recess,.031f},Steel,.011);
            }
        }
    }
    // 海侧蓝色引导灯在不同高度成对布置，水面、城墙和雾均使用同一发光位置。
    for(int s:{-1,1}){
        for(int k=0;k<2;k++){
            // 机库内下排引导灯和防浪罩收在内侧，离地后再从车腹伸出。
            if(inside&&k)continue;
            V origin=inside?V{9.879f*s,k?-10.217f:-1.061f,k?22.736f:21.49f}:V{12.214f*s,k?-8.854f:-.273f,k?32.352f:28.571f};
            if(pierLights){
                V extension=guideSlide(k,s);
                M jack=at(origin)*rx(.287f);
                for(int side:{-1,1}){
                    V base={2.791f*side,-.714f,-4.72f};
                    V end=base+Z*2.83f+extension;
                    rod(jack,base,mix(base,end,.731f),.231,CastIron,16);
                    rod(jack,mix(base,end,.71f),end,.164,Piston,16);
                }
                origin+=extension;
            }
            if(pierLights&&k==0){
                // 两层灯之间以一对斜撑传递载荷，检修横梁上的反光带随斜面朝向渐隐。
                V end=V{12.214f*s,-8.854f,32.352f}+guideSlide(1,s);
                for(int j:{-1,1}){
                    V up=origin+V{j*2.198f,-1.21f,1.347f};
                    V down=end+V{j*2.521f,1.191f,1.799f};
                    rod(I,up,down,.277,Steel,13);
                    rod(I,mix(up,down,.19f),mix(up,down,.63f),.417,Enamel,11);
                    rod(I,mix(up,down,.326f),mix(up,down,.407f),.431,Silver,13);
                    cyl(at(down),.569,.313,Steel,16,.039);
                }
                V bar=mix(origin,end,.514f)+Z*1.17f;
                box(at(bar),V{5.313,.414,.791},Steel,.049);
            }
            M m=at(origin)*rx(.287f);
            box(m*at(-Z*1.43f),V{7.677,3.921,5.14},CastIron,.191,.793);
            box(m*at(Z*1.111f),V{6.291,1.621,.627},Black,.084,.369);
            for(int n=-3;n<=3;n++){
                M head=m*at(V{n*.717f,0,1.437});
                box(head,V{.694,1.161,.186},Guide,.044,.153);
            }
            for(float side:{-1.f,1.f}){
                box(m*at(V{3.311f*side,0,.9}),V{.282,2.967,.489},Oxide,.068,.081);
                for(int l=0;l<5;l++)bolt(m*at(V{side*3.311f,l*.549f-1.14f,1.191}),.107,Steel);
            }
        }
        if(inside){
            M carrier=at(V{s*5.041f,-4.501,19.71});
            box(carrier,V{6.417,4.471,4.11},Enamel,.211,.847);
            for(int k=0;k<12;k++)box(carrier*at(V{(k-5.5f)*.472f,0,2.12}),V{.257,3.733,.754},Dark,.061);
            continue;
        }
        M nose=at(V{s*9.874f,-7.252,19.56});
        box(nose,V{7.84,9.721,4.1},Enamel,.239,1.291);
        for(int k=0;k<12;k++)box(nose*at(V{(k-5.5f)*.512f,0,2.12}),V{.259,6.971,.754},Dark,.061);
        for(int k=0;k<4;k++)box(nose*at(V{0,1.4f*k-1.76f,2.594}),V{6.047,.397,.391},Oxide,.072);
    }
    if(inside)fence(at(V{0,0,20}),28.2,.927,Oxide,23);
}
}
