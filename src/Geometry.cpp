#include "Model.hpp"
namespace sea {
void Model::polygon(M m,const vector<V2>& shape,float depth,int mat,float bevel,float taper,bool rivets){
    int k=shape.size();
    vector<V> a(k),n(k),b(k);
    float sign=0;
    V center=O;
    for(int i=0;i<k;i++){
        auto u=shape[i],v=shape[(i+1)%k];
        sign+=u.x*v.y-u.y*v.x;
        a[i]={u.x,u.y,0};center+=a[i]/float(k);
    }
    sign=sign>0?1:-1;
    float z=depth*.5f,e=min(z*.91f,bevel);
    for(int i=0;i<k;i++)n[i]=norm(cross(a[(i+1)%k]-a[i],Z))*sign;
    for(int i=0;i<k;i++){
        V normal=n[i]+n[(i+k-1)%k];
        b[i]=a[i]-normal*(e/max(.25f,simd_dot(normal,n[i])));
    }
    auto expand=[&](V p){return center+(p-center)*(1.f+taper);};
    int front=add(m,center+Z*z,Z,mat),back=add(m,center-Z*z,-Z,mat);
    for(int i=0;i<k;i++){
        add(m,b[i]+Z*z,Z,mat);
        add(m,expand(b[i])-Z*z,-Z,mat);
    }
    if(mat==Code||mat==Letters){
        float w=0,h=0;
        for(auto p:b){w=max(w,fabsf(p.x));h=max(h,fabsf(p.y));}
        auto map=[&](int i){V p=pt(simd_inverse(m),v(verts[i].pos));verts[i].uv={.5f+.5f*p.x/w,.5f-.5f*p.y/h};};
        map(front);
        for(int i=0;i<k;i++)map(front+2+2*i);
    }
    for(int i=0;i<k;i++){
        int j=(i+1)%k;
        tri(front,front+2+i*2,front+2+j*2);tri(back,back+2+j*2,back+2+i*2);
        face(m,a[i]+Z*(z-e),expand(a[i])-Z*(z-e),expand(a[j])-Z*(z-e),a[j]+Z*(z-e),n[i],mat);
        if(e>0){
            face(m,b[i]+Z*z,a[i]+Z*(z-e),a[j]+Z*(z-e),b[j]+Z*z,norm(n[i]+Z),mat,1);
            face(m,expand(b[i])-Z*z,expand(b[j])-Z*z,expand(a[j])-Z*(z-e),expand(a[i])-Z*(z-e),norm(n[i]-Z),mat,.85);
        }
        if(rivets){
            int count=max(1,int(simd_distance(b[i],b[j])/.38f));
            for(int t=0;t<count;t++){
                V p=mix(b[i],b[j],(t+.5f)/count)-n[i]*.115f+Z*z;
                cyl(m*at(p),.037f,.037f,Dark,6,0);
            }
        }
    }
}
void Model::hose(M m,V a,V b,V c,V d,float r,int mat,int steps){
    V last=a,right=X;
    for(int i=0;i<=steps;i++){
        float t=float(i)/steps,u=1-t;
        V p=a*(u*u*u)+b*(3*t*u*u)+c*(3*t*t*u)+d*(t*t*t);
        V tang=norm((b-a)*u*u+(c-b)*2*u*t+(d-c)*t*t);
        if(fabsf(simd_dot(tang,right))>.999f)right=Z;
        V up=norm(cross(tang,right));right=norm(cross(up,tang));
        for(int j=0;j<10;j++){
            V n=right*cosf(tau*j/10)+up*sinf(tau*j/10);
            int k=add(m,p+n*r,n,mat);
            if(i){int next=j==9?k-9:k+1;quad(k-10,next-10,next,k);}
        }
        last=p;
    }
}
void Model::lamp(M m,int count,float size,int mat){
    float w=(count*1.25f+.5f)*size;
    box(m,V{w,size*1.62f,size*.85f},Dark,size*.12f,size*.36f);
    box(m*at(Z*.42f*size),V{w-.31f*size,size*1.28f,size*.16f},Black,size*.032f);
    for(int j=0;j<count;j++){
        M light=m*at(V{(j-(count-1)*.5f)*1.25f*size,0,.54f*size});
        box(light,V{size*.96f,size*.91f,size*.14f},mat,size*.054f,size*.12f);
    }
}
void Model::joint(M m,float r,int mat){
    cyl(m,r,r*.77f,Dark,40,r*.08f);
    ring(m*at(Z*(r*.36f)),r*.96f,.70f*r,r*.21f,mat,48,.045);
    cyl(m*at(Z*(r*.425f)),r*.676f,r*.15f,Black,40);
    ring(m*at(Z*(r*.46f)),r*.64f,.49f*r,r*.13f,Steel,36,.02);
    cyl(m*at(Z*(r*.51f)),r*.49f,r*.13f,Slate,12);
    cyl(m*at(Z*(r*.556f)),r*.28f,r*.1f,Dark,8);
    bolts(m*at(Z*(r*.47f)),r*.83f,12,r*.039f);
}
void Model::create(){loadSector(FullRig);}
void Model::loadSector(int set){
    if(set==Fleet){trawler();return;}
    highGate=set==GateView;
    pierLights=set==PierView;
    wadeDetail=set==WadeView;
    elevated=set==ShoulderView;
    headwind=set==March;
    heatDetail=set==FurnaceView;
    heelDetail=set==Workshop;
    slipDetail=set==SlipView;
    // 抱拳时需要看清肩板和展开的指节。炉口特写另有近景装配，在合并场景编号之前分开两套细节。
    palmDetail=set==Channel;
    set=environment(set);
    latched=set==Portal;
    head();chest();back();
    size_t turbine=verts.size();
    core();
    fit(turbine,V{.833,.833,.919},V{0,-.614,7.071});
    if(palmDetail){
        // 海上导风罩完全开启。叶根凸出一段，固定外唇让出上下两侧的透光缝。
        for(size_t i=turbine;i<verts.size();i++){
            auto& vertex=verts[i];
            int slot=int(vertex.pos.w)>>6;
            V center=slot==Fan?O:V{0,-.614,7.071};
            V p=v(vertex.pos)-center,normal=v(vertex.normal);
            V scale={slot==Cowl?1.107f:1.086f,1.096,slot==Cowl?.776f:1.f};
            if(slot==Fan&&hypotf(p.x,p.y)<1.124f&&p.z>.647f)p.z-=.143f;
            vertex.pos=q(p*scale+center,vertex.pos.w);
            vertex.normal=q(norm(normal/scale),vertex.normal.w);
        }
    }
    waist();
    for(int s:{-1,1}){arms(s);hands(s);legs(s);}
    details();armor();machinery();fairings();
    if(elevated){
        // 右肩后面的独立导风口固定在背部，不随摇臂摆动。箱缘采用折边，上沿向后偏斜。
        bone=Chest;
        M cowl=at(V{-12.217,10.697,.271})*ry(.089f)*rz(-.109f)*rx(-.141f);
        polygon(cowl,{{-3.417,-2.17},{2.77,-2.114},{3.111,.413},{3.413,2.081},{3.183,2.303},{-3.1,2.147},{-3.393,1.963}},1.39,BluePlate,.137,.176,true);
        box(cowl*at(V{.12,1.947,.712}),V{6.281,.286,.128},Slate,.057,.101);
        box(cowl*at(V{0,1.861,.773}),V{6.171,.047,.052},Steel,.014);
        for(int n=0;n<5;n++){
            M block=cowl*at(V{-2.361f+n*1.193f,1.129,.727});
            box(block,V{1.161,1.171,.091},Blue,.042,.08);
            for(int k=0;k<4;k++){
                M slit=block*at(V{0,.116f*k-.271f,.07})*rx(.414);
                box(slit,V{.941,.083,.11},Dark,.016,.021);
                box(slit*at(Y*.049f),V{.927,.032,.159},Oxide,.012);
            }
            for(float side:{-1.f,1.f})bolt(block*at(V{.463f*side,.461,.08}),.041f,Steel);
        }
        // 伸出的半圆肩轴连在内侧板上。挡雨翼前倾，冷光进入肩窝时先扫过半圈锁环。
        bone=Cap0;
        M collar=at(V{3.261,1.537,3.741})*ry(-.347f)*rx(.367f)*rz(-.191f)*axes(X*.774f,Y*.761f,Z*.83f);
        cyl(collar,.994,.693,Dark,47,.061);
        ring(collar*at(Z*.366f),.942,.793,.241,Oxide,61,.043);
        ring(collar*at(Z*.424f),.889,.843,.166,Steel,61,.014);
        lathe(collar,{{.836,.374},{.711,.421},{.563,.303},{.393,.304},{.311,.357}},BluePlate,49);
        cyl(collar*at(Z*.291f),.377,.241,Slate,41,.059f);
        for(int k=0;k<23;k++){
            M guard=collar*rz(k*tau/23.f);
            box(guard*at(V{0,.737,.431}),V{.061,.146,.074},Steel,.017);
            if(k%2==0)bolt(guard*at(V{0,.693,.489}),.029f,Dark);
        }
        // 手臂外侧的两眼工作灯连在轴套上，前进时随上臂摆过画面。
        bone=Arm0;
        M cap=aim(V{-.691,-5.401,3.196},V{-.244,-.381,.891});
        box(cap,V{.821,.529,.437},Slate,.091,.143);
        ring(cap*at(Z*.223f),.217,.149,.161,Steel,25,.021);
        cyl(cap*at(Z*.296f),.146,.083,Light,20);
        for(int s:{-1,1})bolt(cap*at(V{.309f*s,.013,.236}),.049,Oxide);
        // 逆光一侧的三联工作灯安装在胸甲翻边。分离镜体、框口和防浪沿。
        bone=Chest;
        M banks=aim(V{5.718,4.747,6.836},V{-.367,-.229,.901})*rz(-.673);
        box(banks*at(-Z*.3f),V{1.451,.579,.801},BluePlate,.094,.129);
        box(banks*at(Z*.104f),V{1.246,.429,.247},Slate,.059,.076);
        box(banks*at(Y*.184f+Z*.203f),V{1.169,.083,.221},Steel,.023,.061);
        for(int k=-1;k<=1;k++){
            M work=banks*at(X*(k*.293f)+Z*.231f);
            box(work,V{.286,.257,.096},Rubber,.037,.041);
            box(work*at(Z*.067f),V{.213,.167,.07},Light,.029,.04);
            for(int l=-1;l<=1;l+=2)
                box(work*at(V{l*.043f,0,.104}),V{.007,.166,.007},Oxide,.001);
        }
        // 炉口上沿的一对牙板合在一起，反光被齿间凹槽切成细短弧线。
        for(int j=-5;j<6;j++){
            M pad=at(V{0,-.66,8.663})*rx(.102f)*rz(.174f*j);
            box(pad*at(Y*3.52f-Z*.073f),V{.558,.183,.314},Slate,.039,.049);
            box(pad*at(Y*3.612f+Z*.004f),V{.523,.061,.179},Oxide,.017);
            for(float x:{-.163f,.163f})bolt(pad*at(V{x,3.529,.081}),.029f,Steel);
        }
        bone=Arm0;
        // 上臂底侧的航行灯由外罩保护。铸壳、铬座和内嵌灯芯各有自己的厚度。
        M green=aim(V{-.077,-6.491,3.518},V{-.144,-.226,.934});
        box(green,V{1.304,.887,.397},Blue,.099,.201);
        ring(green*at(Z*.193f),.289,.143,.176,Dark,32,.037);
        ring(green*at(Z*.241f),.196,.124,.031,Silver,26,.01);
        cyl(green*at(Z*.273f),.113,.087,NavG,22);
        // 低机位能看见肩轴下方的双活塞座。承力外套止于大臂前，抛光芯杆埋进胸框内侧。
        bone=Chest;
        V pin={-10.471f,.671f,3.197f};
        M axle=aim(pin,V{-.627f,-.39f,.784f})*rz(-.431f);
        cyl(axle,.813f,1.571f,Dark,51,.117f);
        ring(axle*at(.593f*Z),.913f,.716f,.496f,BluePlate,53,.061f);
        ring(axle*at(.769f*Z),.852f,.786f,.097f,Steel,61,.019f);
        cyl(axle*at(.77f*Z),.679f,.141f,Slate,41,.037f);
        ring(axle*at(.836f*Z),.571f,.369f,.081f,Oxide,47,.016f);
        cyl(axle*at(.879f*Z),.371f,.073f,Black,36,.021f);
        for(int n=0;n<12;n++){
            M k=axle*rz(n*tau/12.f);
            bolt(k*at(V{.267,0,.918}),.048f,Steel);
            box(k*at(V{.886,.0,.41}),V{.079,.104,.34},Slate,.014f,.017f);
        }
        for(int j=0;j<2;j++){
            V a={-10.631f+.397f*j,.041f,3.163f+.671f*j};
            V b={-9.697f+.611f*j,-3.476f,2.161f+.673f*j};
            M bar=aim(a,b-a);
            float length=simd_distance(a,b);
            cyl(bar*at(Z*(length*.5f)),.217f,length,Silver,26,.071f);
            cyl(bar*at(Z*.624f),.491f,1.343f,Dark,41,.097f);
            for(int k=0;k<4;k++)ring(bar*at(Z*(.127f+.311f*k)),.517f,.476f,.071f,Slate,32,.016f);
            ring(bar*at(Z*1.274f),.423f,.218f,.213f,Oxide,41,.037f);
            ring(bar*at(Z*1.341f),.511f,.414f,.079f,Steel,46,.017f);
            ring(bar*at(Z*1.373f),.334f,.222f,.148f,Black,41,.011f);
            hose(I,a-X*.211f,a+V{-.889,-1.03,.719},b+V{-.411,.611,.07},b,.073f,Black,15);
        }
        // 胸侧护盖内有两组不同朝向的甲板灯。先看到朝外的光，机位转过肩下时才看得到靠胸的双灯。
        M bay=aim(V{-9.134,2.404,5.724},V{-.534,-.747,.676})*rz(-.211f);
        box(bay*at(Z*-.276f),V{.916,.771,.739},Black,.097f,.169f);
        box(bay*at(Z*.017f),V{.684,.607,.223},Dark,.079f,.141f);
        for(int i=0;i<2;i++){
            M face=bay*at(V{i?.114f:-.114f,0,.117f});
            box(face,V{.231,.351,.089},Slate,.028f,.056f);
            box(face*at(Z*.061f),V{.194,.287,.074},Light,.023f,.031f);
            line(face,V{-.103,.151,.067},V{.103,.151,.067},.043f,.097f,Steel);
        }
        box(bay*at(V{0,.257,.121}),V{.687,.079,.273},Oxide,.027f,.043f);
        for(float x:{-.337f,.337f})bolt(bay*at(V{x,-.153,.084}),.04f,Steel);

        // 肩窝里第二段连杆外面有半圆轴套，顶缘的避水槽只在低机位可见。
        M guard=at(V{-10.37,-.976,3.917})*ry(-.466f)*rz(-.397f)*rx(.344f);
        auto arc=[](float u,float v,float d){
            float r=1.019f+.044f*sinf(pi*v)+d;
            float a=-1.09f+2.311f*v;
            return V{-.977f+.686f*u,.471f+r*sinf(a),-.714f+r*cosf(a)};
        };
        skin(guard,20,37,arc,BluePlate,.147f);
        skin(guard,4,37,[&](float u,float v,float d){return arc(.817f+.137f*u,v,d+.033f);},Steel,.047f);
        for(int k=0;k<3;k++){
            skin(guard,12,2,[&](float u,float v,float d){return arc(.103f+.651f*u,.179f+.291f*k+.031f*v,d+.019f);},Slate,.057f);
        }
        for(int k=0;k<6;k++){
            V p=arc(.657f,.076f+.167f*k,.043f);
            bolt(guard*aim(p,arc(.657f,.076f+.167f*k,.217f)-p),.037f,Oxide);
        }
        // 防水边反折进入胸甲下层，湿润的锐边在手臂让开时接住海上的细长亮带。
        auto rainEdge=[](float u,float v,float d){
            float x=-10.966f+5.836f*u;
            return V{x+.063f*v,.614f-1.086f*u-.163f*sinf(pi*u)+.149f*v+.283f*u*u,
                4.277f+2.531f*u+.417f*sinf(u*pi)+.119f*v+d};
        };
        skin(I,47,6,rainEdge,Slate,.294f);
        skin(I,47,4,[&](float u,float v,float d){return rainEdge(u,.615f+.271f*v,.021f+.039f*sinf(pi*v)+d);},Steel,.076f);
        for(int k=0;k<7;k++)bolt(at(rainEdge(.103f+.118f*k,.214f,.026f)),.033f,Oxide);
        // 在肩罩下沿补足护套的斜面形状，随肩罩的独立关节摆动。
        bone=Cap0;
        M sleeve=at(V{.191,-1.236,3.743})*rz(.547)*ry(.173)*axes(X*.856f,Y*.891f,Z);
        polygon(sleeve,{{-1.747,-1.413},{-.673,-1.79},{1.423,-1.784},{1.814,-.974},{1.613,1.193},{.67,1.731},{-1.616,1.021}},.461,Dark,.123,.1,true);
        M cover=sleeve*at(Z*.218f);
        polygon(cover,{{-1.083,-1.571},{1.32,-1.539},{1.714,-1.246},{1.821,.744},{1.478,1.183},{-.773,1.314},{-1.306,.536}},.256,BluePlate,.076,.049,true);
        line(cover,V{-1.29,.569,.123},V{-1.071,-1.427,.123},.101,.071,Slate);
        line(cover,V{-1.274,.534,.139},V{-1.139,-.841,.159},.028,.064,Silver);
        for(int side:{-1,1})for(int k=0;k<7;k++)bolt(cover*at(V{.344f*float(k)-.8f,side*1.014f,.13}),.033,Steel);
        M deck=aim(V{1.057,-2.541,3.981},V{-.17,-.576,.901})*rz(.113);
        box(deck*at(-Z*.211f),V{.671,.381,.438},Black,.071f,.083f);
        box(deck,V{.623,.426,.217},Dark,.042,.083);
        for(float x:{-.097f,.097f}){
            ring(deck*at(V{x,0,.086}),.131,.093,.071,Oxide,26,.011);
            cyl(deck*at(V{x,0,.137}),.091,.053,Light,26);
        }
        for(int k=0;k<3;k++)line(cover,V{.97f+.097f*k,.011,.139},V{1.084f+.097f*k,-.717,.139},.037,.036,Dark);
    }
    for(Vertex& vertex:verts){
        int group=int(vertex.pos.w)>>6;
        V scale={1,1,1};
        V pos=v(vertex.pos);
        // 海上低机位的下颌和面镜需要跨过颈部护圈。保持头盔的横纵尺度一致。
        if(group==Head)scale=headwind?V{.964,1.087,.966}:V{.861,1.011,.914};
        if(elevated){
            // 斜下方能同时看见颞侧玻璃和前窗。夹框整体向外移，给前冠留出一条排水沟。
            if(group==Head){
                scale=V{.951,1.024,.979};
                pos.x-=.117f;
                pos.y+=.039f;
                pos.z-=.111f;
            }
            if(group==Fin1){
                // 较远一侧的散热翼向下折，翼尖探照灯连同外沿三道压边一起缩进肩线。
                scale=V{.88,.944,.996};
                pos.z-=.527f;
                pos.y+=.501f;
            }
        }
        if(headwind){
            // 迎浪的远景露出面镜底边，护颈向下让出视线。横移至机背时左右导风板分别压低。
            if(group==Head)pos.y-=.621f;
            if(group==Cap1){
                // 左肩的迎风边斜切入胸侧，后半片和后部的作业灯保持刚性。
                float fold=ease(.217f,3.827f,pos.z);
                pos.y-=fold*(.961f+.461f*ease(.611f,3.716f,pos.x));
                pos.x-=.416f*fold;
            }
            if(group==Fin0){
                float flex=ease(4.916f,10.761f,pos.y);
                pos.y-=flex*1.192f;
                pos.x-=.89f*flex;
            }
            if(group==Fin1){
                float flex=ease(3.611f,8.277f,pos.y);
                float sweep=ease(9.f,15.1f,pos.x);
                pos.y-=flex*(.617f+1.911f*sweep);
                pos.z-=flex*(.374f+.417f*sweep);
                pos.x+=.617f*flex;
            }
            if(group==Cap0||group==Cap1){
                if(group==Cap0){
                    float top=ease(1.17f,5.31f,pos.y);
                    float near=ease(1.11f,4.31f,pos.z);
                    float outer=1.f-ease(-3.531f,3.771f,pos.x);
                    pos.y-=top*(.313f+.711f*near+.737f*outer);
                    pos.z+=.47f*top*near;
                }
                pos.y+=group==Cap0?.217f:-.716f;
                scale=group==Cap0?V{1.08,.946,.989}:V{1.107,.911,1.073};
            }
            if(group==Chest&&pos.y>7.71f&&pos.z< -2.316f){
                float vent=ease(7.71f,12.32f,pos.y)*ease(3.217f,6.331f,-pos.z)*(1.f-ease(4.2f,6.97f,fabsf(pos.x)));
                pos.y-=vent*(.411f+.891f*ease(5.f,6.f,-pos.z));
                float rack=ease(7.911f,13.81f,pos.y)*ease(3.217f,4.41f,-pos.x);
                pos.y-=rack*(1.773f+.477f*ease(6.117f,8.716f,-pos.z));
            }
        }
        if(group==ShoulderRack||(!headwind&&(group==Cap0||group==Cap1)))scale=V{1.076,.994,1.036};
        if(elevated&&group==Cap1){
            // 肩罩在远端灯架下面下沉，逆光轮廓于腋窝上方折向前胸。
            scale=V{.936,.889,.946};
            pos.x-=.756f;
            pos.y-=1.427f;
            pos.z-=2.391f;
        }
        if(palmDetail){
            // 海面低机位能看见舷窗的外侧折角。两侧镜框、眉灯及下颌一起安装在同一盔体上。
            if(group==Head){
                scale=V{.931,1.024,.954};
                pos.y-=.063f+.513f*ease(.747f,2.871f,pos.y);
                pos.z+=.179f*ease(1.386f,2.897f,pos.y);
            }
            // 承力弧和前盖相连。缩短外端灯座支脚，保留前缘下方的让位槽。
            if(group==ShoulderRack){
                pos+=V{-.089f,-.669f,.411f};
            }
            if(group==Cap0){
                pos+=V{.194f,-.341f,-.073f};
            }
            if(group==Arm0&&pos.x<-.61f){
                // 起肘时外侧肱部的防水环缩在肩罩内，向肘端渐变到正常口径。同步变换漆面法线。
                float a=ramp(-8.711f,-2.417f,pos.y);
                float inset=1.f-.229f*a*a*(3.f-2.f*a);
                float slope=-.229f*6.f*a*(1.f-a)/6.294f;
                V n=v(vertex.normal);
                n.x/=inset;
                n.y-=n.x*slope*(pos.x+.61f);
                vertex.normal=q(norm(n),vertex.normal.w);
                pos.x=(pos.x+.61f)*inset-.61f;
            }
            if(group==Arm0&&pos.x>.03f){
                // 上臂内侧装甲在抬肘时收进导轨。保留前肩护环与肘轴，用逆转置法更新收口处的法线。
                auto slope=[](float lo,float hi,float y){
                    float t=ramp(lo,hi,y);
                    return 6.f*t*(1.f-t)/(hi-lo);
                };
                float under=ease(-11.13f,-6.847f,pos.y);
                float over=1.f-ease(-3.07f,-.716f,pos.y);
                float delta=slope(-11.13f,-6.847f,pos.y)*over-under*slope(-3.07f,-.716f,pos.y);
                float inset=1.f-.431f*under*over;
                V n=v(vertex.normal);
                n.x/=inset;
                n.y+=.431f*delta*(pos.x-.03f)*n.x;
                vertex.normal=q(norm(n),vertex.normal.w);
                pos.x=.03f+(pos.x-.03f)*inset;
            }
        }
        if(palmDetail&&(group==Chest||group==Fin0)&&pos.x< -4.691f&&pos.z< -2.061f&&pos.y>6.73f){
            // 抱拳时近肩翼的导流盖沿铰链向内折。保留壳体厚度和下方油管的净空。
            float left=ease(4.691f,7.637f,-pos.x);
            float rear=ease(2.061f,4.217f,-pos.z);
            float fold=left*rear*ease(6.73f,11.31f,pos.y);
            float tip=ease(7.61f,14.73f,-pos.x);
            pos.y-=(1.917f+1.723f*tip)*fold;
        }
        // 背鳍单独放样，侧翼仅压低外端。避免同一块刚性板两端发生不同尺度的变形。
        if((group==Chest||group==Fin0||group==Fin1)&&pos.y>7.41f&&pos.z<-.65f&&fabsf(pos.x)>4.36f)
            pos.y-=.037f*(pos.y-7.41f);
        if(group==Chest&&pos.y<.31f&&pos.z>=.16f&&fabsf(pos.x)>4.61f){
            float bend=ease(4.61f,11.04f,fabsf(pos.x))*ease(.31f,-4.f,pos.y);
            scale.x=1.f-.047f*bend;
        }
        vertex.pos=q(pos*scale,vertex.pos.w);
        vertex.normal=q(norm(v(vertex.normal)/scale),vertex.normal.w);
    }
    if(palmDetail){
        // 炉膛左上方的排热百叶沿护圈分布。槽口凹入外层装甲，每片雨唇朝下弯折。
        bone=Chest;
        auto vents=[](float u,float v,float d){
            float a=mix(2.263f,3.086f,u)+.089f*v;
            float r=mix(4.021f,5.467f,v)+.027f*cosf(3.7f*a);
            float x=cosf(a)*r;
            float y=sinf(a)*r-.491f;
            float z=7.687f-.143f*v-.337f*v*v+.194f*(1.f-v)*sinf(2.31f*u)+d;
            return V{x,y,z};
        };
        skin(I,37,10,vents,BluePlate,.467,-1);
        for(int k=0;k<12;k++){
            float line=.017f+.079f*k;
            float reach=.631f+.286f*sinf(pi*(k+.37f)/12.f);
            skin(I,5,11,[&](float u,float v,float d){
                return vents(line+.048f*u,.039f+reach*v,.023f+d+.009f*sinf(pi*v));
            },Dark,.031,-1);
            skin(I,4,17,[&](float u,float v,float d){
                float h=.056f*sinf(.7f*pi*u)+.027f*sinf(pi*v);
                return vents(line+.043f+.017f*u,.019f+v*(reach+.031f),.037f+h+d);
            },k%4?Oxide:Steel,.043,-1);
        }
        // 腋下的三处锁扣从前胸弧形骨架伸出。抬起手臂后能看到冲压内板、分段钢圈和系杆的投影。
        bone=Chest;
        auto crotch=[](float u,float v,float d){
            float drop=u*u;
            float x=-11.41f+.653f*u+1.681f*drop+.681f*v-.233f*sinf(pi*u);
            float y=.461f-4.747f*u+.317f*v;
            float z=.946f+3.327f*v+.241f*sinf(pi*u)-.217f*u;
            return V{x-d,y,z+.17f*d};
        };
        skin(I,37,21,crotch,BlackPlate,.906f,-1);
        for(float seam:{.241f,.827f}){
            skin(I,31,4,[&](float u,float v,float d){
                return crotch(.016f+.96f*u,seam+.041f*v,d+.054f+.031f*sinf(pi*v));
            },Oxide,.089f,-1);
        }
        skin(I,39,5,[&](float u,float v,float d){return crotch(.017f+.94f*u,.417f+.037f*v,.079f+d+.024f*sinf(pi*v));},Steel,.083f,-1);
        V pointA={-11.247,-.763,2.217},pointB={-9.487,-3.911,3.114};
        // 回油管套入胸廓的金属管箍，箍座的另一端沿法线埋进侧板。
        M lug=aim(pointB,norm(V{-.829,-.53,-.173}));
        box(lug*at(-Z*.773f),V{.841,.839,1.571},Dark,.114,.227);
        cyl(lug,.399,.334,Slate,26,.041);
        ring(lug*at(Z*.179f),.363,.241,.134,Oxide,26,.021);
        ring(lug*at(Z*.267f),.293,.211,.069,Steel,26,.011);
        hose(I,pointA,pointA+V{-.13,-2.71,.017},pointB+V{-.676,-.471,.013},pointB,.236,Dark,23);
        for(int k=0;k<3;k++){
            V p=V{-10.581f+.337f*k,.046f-1.521f*k,3.826f+.243f*k};
            M dock=aim(p,norm(V{-.936f,.121f-.161f*k,-.171f+.043f*k}));
            box(dock*at(V{-.297f,0,-.439f}),V{1.289,.949,.971},Dark,.127,.216);
            cyl(dock,.521f,.49f,Slate,29,.071);
            ring(dock*at(Z*.267f),.427f,.239f,.18f,Oxide,37,.031f);
            ring(dock*at(Z*.364f),.336f,.284f,.064f,Brass,37,.011f);
            ring(dock*at(Z*.39f),.314f,.283f,.027f,Silver,33,.006f);
            cyl(dock*at(Z*.261f),.236f,.107f,Black,23);
            for(int j=0;j<7;j++){
                bolt(dock*rz(tau*j/7.f)*at(V{.444,0,.286}),.023,Steel);
            }
        }
        // 贴肩的斜面盖板。光束从前缘的泄水唇穿出，下部沿气动罩边缘搭接。
        bone=Chest;
        M rack=at(V{-11.964,9.421,-5.71})*ry(.093f)*rx(.191f);
        auto bridge=[&](float u,float v,float d){
            float cap=u*u*(3-2*u);
            float x=-3.97f+7.897f*u+.337f*v*(.5f-u);
            float high=.33f+3.643f*u+.32f*sinf(pi*u)-.164f*ease(.969f,1.f,u);
            float y=mix(high,-4.417f+.961f*cap,v);
            float z=.566f*sinf(pi*u)+.276f*sinf(pi*v)-.447f*v+.414f*cap+.116f*u;
            return V{x,y,z+d};
        };
        skin(rack,55,20,bridge,BluePlate,.734f);
        skin(rack,64,5,[&](float u,float v,float d){return bridge(u,.011f+.033f*v,d+.051f);},Oxide,.134f);
        skin(rack,61,2,[&](float u,float v,float d){return bridge(u,.071f+.013f*v,d+.037f);},Black,.061f);
        for(int k=0;k<17;k++){
            float u=.033f+.058f*k;
            V p=bridge(u,.061f,.013f);
            bolt(rack*at(p),.037,k%3==1?Steel:Slate);
        }
        for(float u:{.181f,.735f,.914f}){
            skin(rack,3,18,[&](float s,float t,float d){
                return bridge(u+.003f*s-.073f*t,.117f+.779f*t,.021f+d);
            },Black,.054f);
        }
        M lip=rack*at(bridge(.078f,.014f,.037f))*rz(.531f)*rx(-.247f);
        box(lip,V{1.311,.257,.414},Dark,.067,.071);
        box(lip*at(Z*.211f),V{1.157,.197,.11},Oxide,.037,.041);
        for(int k=-2;k<=2;k++)
            box(lip*at(V{k*.211f,.022,.279}),V{.198,.131,.103},Light,.021,.018);
        M rail=rack*at(bridge(.717f,.047f,.026f))*rz(.331f);
        box(rail,V{1.781,.051,.097},Steel,.019);
    }
    if(headwind){
        // 后髋左右各有一扇托住腰架的铸钢护罩，外壳下沿包在大腿轴后方。腰灯留一条露出的三角形缺口。
        bone=Hips;
        for(float s:{-1.f,1.f}){
            M m=axes(X*s,Y,Z);
            auto belt=[&](float u,float v,float d){
                float pinch=ease(.347f,.826f,u);
                float up=.316f+.371f*ease(.11f,.37f,u)+.316f*pinch;
                float x=1.071f+7.881f*u+.273f*sinf(pi*v)-.479f*v*pinch;
                float y=-4.216f+.871f*u+v*(2.917f+5.741f*pinch+1.47f*sinf(pi*u))-.481f*u*u+.471f*sinf(pi*v);
                float z=-7.937f+2.031f*u*u+1.477f*pinch-.461f*sinf(pi*v)+.271f*sinf(pi*u)+.617f*v*v;
                return V{x+.716f*d*pinch,y+d*up*.217f,z-d};
            };
            skin(m,39,17,belt,Dark,.841f,-1);
            for(float w:{.211f,.317f,.879f})skin(m,42,3,[&](float u,float v,float d){
                return belt(.037f+.917f*u,w+.047f*v,d+.113f);
            },w>.7f?Blue:Slate,.146f,-1);
            auto lid=[](float u,float v,float d){
                float x=6.611f+3.331f*u+.271f*sinf(v*pi)-.691f*v*u;
                float y=-5.916f+.481f*u+(8.719f-1.416f*u)*v+.361f*sinf(u*pi);
                float z=-6.441f+u*(.216f+2.317f*u)+.216f*v+.716f*v*v-.667f*sinf(u*pi);
                return V{x+.617f*d*u,y,z-d};
            };
            skin(m,31,27,lid,BlackPlate,1.091f,-1);
            skin(m,19,21,[&](float u,float v,float d){
                return lid(.097f+.821f*u,.117f+.79f*v,.187f+d);
            },Dark,.381f,-1);
            for(float h:{.101f,.741f,.811f})skin(m,29,3,[&](float u,float v,float d){
                return lid(.013f+.941f*u,h+.036f*v,.263f+d);
            },h>.8f?Slate:Oxide,.084f,-1);
            M base=m*at(V{6.391,2.031,-6.217})*ry(pi-.631f)*rz(-.416f);
            polygon(base,{{-1.613,-.716},{-.731,-1.917},{.831,-1.711},{1.731,1.911},{-.561,2.687},{-1.311,1.741}},1.167,BluePlate,.19,.163,true);
            for(float x:{-.717f,.431f})for(int k=0;k<4;k++)
                bolt(base*at(V{x+.037f*k,.66f*k-.834f,.601}),.087f,Steel);
            V a={4.713,.957,-6.371},b={2.137,2.711,-7.061};
            rod(m,a,mix(a,b,.77f),.341f,Black,23);
            rod(m,mix(a,b,.717f),b,.246f,Steel,23);
            joint(m*at(a)*ry(.561f),.716f,Dark);
        }
        // 退向远海时，中央竖鳍先于肩部入画。上端弧面加深，中间有排水沟以及透光的检修窗。
        bone=Chest;
        M rear=at(V{0,11.674,-7.653})*ry(pi)*rx(.193f);
        auto scoop=[](float u,float v,float d){
            float s=2.f*u-1.f;
            float fall=ease(.06f,.83f,v);
            float x=(.757f+2.311f*fall+.216f*sinf(v*pi))*s;
            float y=-5.717f+11.117f*v-(.173f+.437f*v*v)*s*s+.223f*s*v+.177f*sinf(v*pi);
            float z=.41f+.581f*sinf(v*pi)-.614f*s*s+d+.417f*sinf(v*.61f*pi);
            return V{x,y,z};
        };
        skin(rear,39,47,scoop,Dark,1.163f,1);
        for(int k=0;k<2;k++){
            float sign=k?1.f:-1.f;
            auto shell=[&](float u,float v,float d){
                return scoop(.5f+sign*(.017f+u*.47f),.037f+.951f*v,d+.187f+.177f*sinf(u*pi));
            };
            skin(rear,23,31,shell,k?BluePlate:Blue,.221f,k?1:-1);
            for(float at:{.08f,.81f,.921f})skin(rear,3,26,[&](float u,float v,float d){
                return shell(at+.026f*u,.096f+.89f*v,.036f+d);
            },at>.917f?Oxide:Slate,.064f,k?1:-1);
            for(int i=0;i<17;i++){
                float v=.187f+i*.0481f;
                V pos=shell(.887f,v,.037f);
                bolt(rear*at(pos)*ry(sign*.479),.051f,i==16?Steel:Oxide);
            }
            M stay=rear*at(V{1.961f*sign,-1.141,.074f})*rz(-.241f*sign)*ry(.217f*sign);
            polygon(stay,{{-.411,-1.417},{-.736,1.716},{.131,2.416},{.479,.416},{.411,-1.117}},.497f,BluePlate,.063f,.027f,true);
            for(int j=0;j<8;j++)box(stay*at(V{-.011f,-.617f+j*.171f,.253f})*rx(.217f),V{.613,.053,.116},j==7?Steel:Dark,.016f);
        }
        skin(rear,9,31,[&](float u,float v,float d){return scoop(.491f+.018f*u,.137f+.846f*v,d+.184f);},Slate,.217f,1);
        skin(rear,11,15,[&](float u,float v,float d){return scoop(.496f+.008f*u,.173f+.391f*v,d+.227f);},Silver,.079f,1);
        M cone=rear*at(V{0,-2.491,1.383})*rx(-.341);
        box(cone,V{.77,.823,.346},Black,.09,.041);
        lamp(cone*at(Z*.211f),3,.219f,Backlight);
        // 弧形散热翼和肩罩之间通过折角的三片甲搭接，关节转动时可以从侧面看到内层连杆。
        for(float s:{-1.f,1.f}){
            M root=axes(X*s,Y,Z);
            auto hood=[&](float u,float v,float d){
                float x=4.419f+8.757f*u+.971f*v+.571f*sinf(u*pi);
                float y=4.747f+4.617f*v+1.947f*sinf(u*pi)+.617f*u-.213f*sinf(v*pi);
                float z=-7.939f+.641f*u+1.471f*u*u-1.467f*v-.871f*sinf(u*pi)+.571f*sinf(v*pi);
                if(s<0)y-=u*.841f;
                return V{x+d*.331f,y+d*.391f,z-d};
            };
            skin(root,21,16,hood,BlackPlate,.731f,-1);
            for(int j=0;j<3;j++){
                float k=.337f*j+.011f;
                skin(root,17,13,[&](float u,float v,float d){
                    return hood(k+.313f*u,.029f+.91f*v,.173f+.281f*sinf(pi*u)+d);
                },j==1?BluePlate:Blue,.316f,-1);
                skin(root,17,2,[&](float u,float v,float d){
                    return hood(k+.313f*u,.091f+.027f*v,.193f+.281f*sinf(pi*u)+d);
                },j==2?Brass:Steel,.111f,-1);
            }
            for(int j=0;j<11;j++){
                float u=.13f+.063f*j;
                M plate=root*at(hood(u,.131f,.417f))*ry(pi-.39f)*rz(.111f);
                bolt(plate,.091f,Slate);
            }
        }
        // 腋下的联轴舱在前臂收回时遮住横梁与肩轴之间的直通视线，向下叠置的重甲给肘关节留出前行空间。
        bone=Chest;
        for(float s:{-1.f,1.f}){
            M m=axes(X*s,Y,Z);
            auto flank=[&](float u,float v,float d){
                float arc=sin(pi*u);
                float x=6.416f+(s<0?6.471f:4.847f)*u+.191f*v-.171f*arc;
                float low=-5.737f+2.317f*u*u-.871f*arc;
                float y=low+(6.617f+.461f*arc-.371f*u)*v;
                float z=1.716f+.871f*arc+1.719f*v-.741f*u+.171f*sinf(v*pi);
                return V{x+.361f*d*u,y-.471f*d,z+d};
            };
            skin(m,27,17,flank,BlackPlate,3.671f,1);
            for(int j=0;j<3;j++){
                float w=.017f+j*.326f;
                skin(m,21,11,[&](float u,float v,float d){
                    return flank(.027f+.946f*u,w+.311f*v,.237f-.316f*v+.071f*sinf(u*pi)+d);
                },j==1?Dark:Oxide,.317f,1);
                for(float x:{.246f,.66f,.771f})bolt(m*at(flank(x,w+.137f,.201f))*ry(.47f),.091f,Slate);
            }
            for(float z:{-.917f,.071f}){
                V base={6.167f,-3.774f,z};
                V tip={11.941f,-1.147f,z+.917f};
                rod(m,base,tip,.531f,Black,21);
                rod(m,mix(base,tip,.67f),tip,.317f,Steel,16);
                joint(m*at(tip),.761f,Oxide);
            }
        }
        // 护肩前角在抬肘时翻转到最上方。灯罩与两道压筋一起跟随肩轴旋转。
        bone=Cap0;
        M shoulder=at(V{-2.14,3.414,5.337})*rz(-.417f)*rx(-.24f);
        box(shoulder*at(-Z*.374f),V{1.426,.643,1.219},Oxide,.097f,.167f);
        box(shoulder*at(Z*.211f),V{1.177,.471,.397},Slate,.074,.116);
        for(int n=0;n<3;n++){
            M boltPlate=shoulder*at(V{(n-1)*.296f,.04,.416});
            ring(boltPlate,.147,.119,.11,Dark,16,.009);
            cyl(boltPlate*at(Z*.067f),.103,.069,Light,16);
        }
        for(int k=0;k<2;k++)line(shoulder,V{-.626f+.093f*k,.144,.366},V{-1.437f+.087f*k,-.981,0.45},.071,.124,k?Dark:Steel);
        // 右肩外层导流板独立固定在肩架上，底面与承力筒留出关节抬升的空隙。
        bone=Chest;
        auto stepShield=[](float u,float v,float d){
            float x=-16.917f+9.627f*u-.779f*v-.267f*sinf(pi*u);
            float y=7.086f+1.941f*u+1.116f*sinf(pi*u)-.111f*v-.117f*sinf(pi*v);
            float z=-6.747f+v*7.273f-.236f*u;
            return V{x,y+d,z};
        };
        skin(I,31,13,stepShield,Dark,.919f,-1);
        for(int a=0;a<3;a++){
            float w=.017f+.324f*a;
            skin(I,31,8,[&](float u,float v,float d){return stepShield(.012f+.964f*u,w+.317f*v,d+.131f);},a==1?BluePlate:Blue,.27f,-1);
            for(float p:{.047f,.89f})for(int k=0;k<3;k++)bolt(at(stepShield(p,w+.056f+.096f*k,.147f))*rx(-pi*.5f),.077f,Steel);
        }
        for(float v:{.039f,.762f}){
            V hinge=stepShield(.091f,v,-1.471f);
            V seat=stepShield(.817f,v,-1.233f);
            rod(I,hinge,seat,.694f,Oxide,29);
            rod(I,hinge,V{-14.281,3.187,-1.141},.447f,Steel,23);
            joint(at(hinge)*ry(pi*.5f),.876f,Slate);
        }
        // 左臂迎着伴飞机的灯光。护套在肘部最宽，三层搭接甲片沿框架收进腕球。
        bone=Fore1;
        M lid=at(V{1.73,-5.237,2.536})*ry(.546f)*rz(.08f)*rx(-.081f);
        polygon(lid,{{-2.231,-.634},{-.943,-4.931},{.441,-6.24},{2.114,-2.769},{2.433,1.911},{1.471,4.114},{-.836,4.631},{-1.731,3.371}},1.174,Slate,.187,.091,true);
        polygon(lid*at(Z*.643f),{{-1.917,-.431},{-.717,-4.611},{.341,-5.641},{1.867,-2.479},{2.147,1.711},{1.141,3.911},{-.691,4.216},{-1.427,3.047}},.73,Blue,.147,.176,true);
        M crownL=lid*at(V{-.79,.116,1.079})*ry(-.279f)*rz(.113f);
        polygon(crownL,{{-.779,-1.17},{-.061,-4.111},{.783,-1.97},{.961,3.376},{-.33,3.813},{-.66,2.921}},.339,BluePlate,.083,.073,true);
        line(lid,V{1.77,1.811,1.031},V{1.561,-2.17,1.031},.246,.077,Red);
        line(lid,V{1.561,-2.17,1.031},V{.537,-4.184,1.031},.232,.077,Red);
        for(int i=0;i<4;i++){
            box(lid*at(V{.891f+.039f*i,.74f+.221f*i,1.021})*rz(.11f),V{1.06,.149,.163},Dark,.041,.049);
            bolt(lid*at(V{1.397f,.137f-.42f*i,1.047}),.093f,Steel);
        }
        M cuff=at(V{3.064,-6.627,.087})*ry(1.69f)*rx(-.011f);
        polygon(cuff,{{-1.671,-2.217},{-.376,-4.443},{1.113,-4.877},{2.417,-1.971},{2.46,2.271},{.716,4.317},{-1.361,4.073}},1.017,Oxide,.137,.071,true);
        polygon(cuff*at(Z*.517f),{{-1.461,-2.116},{-.372,-4.041},{.937,-4.331},{1.921,-1.897},{1.97,1.877},{.614,4.029},{-1.117,3.849}},.631,Blue,.121,.109,true);
        for(int k=0;k<3;k++){
            float x=1.013f+.239f*k;
            line(cuff,V{x,1.817,.844},V{x-.117f,-1.811,.844},.147,.217,k?Slate:Black);
        }
        M inner=at(V{-.914,-5.43,-2.741})*ry(pi+.279f)*rx(.134f);
        polygon(inner,{{-1.041,-4.317},{.297,-5.071},{1.69,-2.116},{1.783,3.337},{.127,4.166},{-1.941,2.019}},1.141,Blue,.149,.136,true);
        line(inner,V{1.416,3.211,.601},V{1.427,-1.944,.613},.234,.147,BluePlate);
        // 右前臂背风侧的检修盖采用折线截面，灯架穿过长边。上端托住转轴，下端在腕球之前收窄。
        bone=Fore0;
        // 前护甲外沿包住肘关节的套筒，让泡湿的红漆和裸钢错开接光。
        M prow=at(V{-2.317,-5.716,2.321})*ry(-.876f)*rx(.103f);
        polygon(prow,{{-1.461,-1.893},{-.179,-5.816},{1.344,-4.196},{1.636,3.127},{.976,4.697},{-.717,4.771},{-1.417,3.499}},.83,Blue,.163,.117,true);
        polygon(prow*at(Z*.417f),{{-1.298,-1.417},{-.16,-4.919},{1.163,3.441},{.739,4.126},{-.723,4.397},{-1.279,3.411}},.393,BluePlate,.093,.086,true);
        line(prow,V{.641,4.639,.611},V{1.217,3.117,.579},.231,.113,Red);
        line(prow,V{1.217,3.117,.579},V{.121,-4.171,.606},.271,.116,Red);
        for(float s:{-1.f,1.f})line(prow,V{.186f+s*.053f,-3.31,.693},V{.973f+s*.097f,3.117,.693},.071,.079,s>0?Dark:Oxide);
        for(int i=0;i<6;i++)bolt(prow*at(V{-.913f+.076f*(i%3),-.617f+.771f*i,.624}),.071f,Steel);
        M shell=at(V{.176,-6.111,-2.431})*ry(pi-.106f)*rz(.037f)*rx(.039f);
        polygon(shell,{{-3.43,-1.176},{-2.14,-3.471},{.651,-6.44},{2.793,-6.871},{3.019,-4.627},{2.691,4.613},{2.047,5.916},{-.719,6.247},{-3.167,4.443}},1.733,Oxide,.216,.097,true);
        polygon(shell*at(Z*.737f),{{-.937,-3.936},{1.173,-6.074},{2.49,-6.449},{2.746,-4.777},{2.381,4.891},{1.716,5.673},{-1.017,5.611},{-1.713,3.491}},.907,Blue,.123,.054,true);
        polygon(shell*at(Z*.873f),{{-3.237,-.676},{-1.781,-3.421},{-.783,-4.027},{-1.486,2.718},{-2.013,4.892},{-2.916,4.067}},.574,Slate,.1,.037,false);
        M blade=shell*at(V{1.417,-.186,1.186})*rz(.07f)*ry(.211f);
        polygon(blade,{{-1.117,-2.977},{.371,-5.219},{.713,-3.874},{.686,4.961},{-.567,4.281},{-1.11,1.971}},.481,BluePlate,.091,.131,true);
        for(int n=0;n<3;n++){
            M tread=shell*at(V{2.517f+n*.09f,-.216,1.114});
            line(tread,V{-.371,-4.871,.006},V{-.613,4.297,.013},.037,.059,n==1?Blue:Dark);
        }
        line(shell,V{-2.982,-.531,.99},V{-1.19,-1.471,1.124},.261,.097,Red);
        for(int k=0;k<6;k++)box(shell*at(V{-.69f,.593f+k*.433f,1.194})*rz(-.417f),V{1.019,.293,.123},Black,.041,.063);
        // 背侧两块降阶甲之间形成凹槽，护圈外缘接到肘套。弧面不与底板重合。
        M crop=shell*at(V{-1.169,.479,1.331})*ry(-.334f)*rz(.271f);
        polygon(crop,{{-1.279,-1.271},{-.637,-2.134},{1.241,-3.211},{.54,4.363},{-1.06,4.227},{-1.363,2.241}},.673,Blue,.173,.086,true);
        line(crop,V{-1.176,-.793,.373},V{.347,-1.487,.396},.491,.179,Red);
        line(crop,V{.347,-1.487,.396},V{1.014,-2.714,.391},.441,.171,Red);
        for(int n=0;n<7;n++)box(crop*at(V{-.073,.531f+.339f*n,.33})*rz(.119f),V{1.193,.171,.117},Dark,.049,.067);
        // 向后打开的气隙，槽内露出内套和导液管。临海边缘压得薄，较亮的一面随肘枢回转。
        M band=shell*at(V{2.132,-.384,1.319})*ry(.471f);
        polygon(band,{{-.417,-4.634},{-.131,-5.466},{.57,-4.93},{.687,4.371},{.116,5.214},{-.364,4.963}},.377,BluePlate,.087,.083,true);
        for(int k=0;k<3;k++){
            float y=4.713f-k*3.049f;
            line(band,V{-.183f,y-2.714f,.231},V{-.076f,y,.187},.094,.097,k?Dark:Oxide);
            for(int n=0;n<4;n++)bolt(band*at(V{.311f,y-.619f*n-.251f,.206}),.061f,Steel);
        }
        M brace=shell*at(V{-1.018,-2.617,1.314})*rz(.419f)*ry(-.177f);
        polygon(brace,{{-1.341,.089},{-.191,-1.728},{.754,-1.372},{1.314,1.217},{-.537,.677}},.339,Slate,.067,.091,true);
        polygon(brace*at(Z*.141f),{{-1.117,.071},{-.171,-1.481},{.457,-1.139},{.916,.871},{-.39,.513}},.213,Black,.073,.041,true);
        for(int n=0;n<2;n++){
            M port=brace*at(V{-.361f+n*.537f,-.521,.256})*rz(-.286f);
            cyl(port*rx(pi*.5f),.136,1.31,n?Steel:Oxide,17);
            for(int m=-1;m<=1;m++)ring(port*at(Y*(.374f*m))*rx(pi*.5f),.179,.128,.121,Dark,16);
        }
        // 迎浪侧外壳是连续锻板，中缝下陷，红色反光带沿压筋转向腕关节。
        // 上部有一块错层让位给液压头，掠光由有厚度的镀边反射，不在画面上描线。
        bone=Fore0;
        M flank=at(V{.766,-4.517,3.631})*ry(.251f)*rz(-.117f);
        polygon(flank,{{-.916,-1.846},{-.777,-3.711},{.157,-3.964},{1.012,-1.011},{1.347,1.921},{.996,3.164},{-.499,3.651},{-.944,2.263}},.559,Dark,.113,.11,true);
        polygon(flank*at(Z*.267f),{{-.731,-1.947},{-.626,-3.511},{.011,-3.681},{.83,-1.171},{1.121,1.827},{.79,2.936},{-.391,3.331},{-.796,2.191}},.346,BluePlate,.081,.077,true);
        for(int k=0;k<3;k++){
            float x=k==0?-.183f:k==1?.311f:.736f;
            int mat=k==0?Silver:k==1?Red:Steel;
            float width=k==1?.53f:.213f;
            line(flank,V{x,2.617,.483},V{x-.211f,.076,.496},width,.116,mat);
            line(flank,V{x-.211f,.076,.496},V{x-.676f,-2.486,.474},width,.109,mat);
        }
        for(int k=0;k<4;k++)bolt(flank*at(V{k%2?.693f:-.447f,k<2?2.961f:-.817f,.487}),.066,Oxide);
        // 肘后主板两侧向内收，开槽处钣金翻边，铆钉在亮面和暗面之间穿过。
        M ridge=shell*at(V{.979,-.419,1.513})*ry(.051f)*rz(.083f);
        polygon(ridge,{{-1.193,-3.57},{.11,-5.24},{1.13,-5.987},{1.51,2.614},{1.286,4.816},{.874,5.917},{-.671,4.411},{-1.317,2.111}},.417,Blue,.111,.093,true);
        polygon(ridge*at(Z*.113f),{{-1.091,-3.371},{.983,-5.693},{1.311,2.376},{1.177,4.871},{.863,5.619},{-.513,4.314},{-1.214,2.174}},.364,BluePlate,.121,.093,true);
        for(int k=0;k<3;k++){
            float x=.719f+.137f*k;
            line(ridge,V{x,-5.137f-.071f*k,.326},V{x+.161f,5.116f-.091f*k,.331},k==2?.071:.116,.086,k==1?Steel:Oxide);
        }
        for(int n=0;n<7;n++)bolt(ridge*at(V{-.781f-.101f*sinf(n),-2.971f+1.114f*n,.303}),.076,Steel);
        M gate=shell*at(V{-1.114,-2.391,1.671})*rz(.311f)*ry(-.114f);
        polygon(gate,{{-1.357,.609},{.341,-2.641},{1.017,-2.217},{1.417,1.127},{-.186,1.014}},.514,Oxide,.151,.061,true);
        polygon(gate*at(Z*.271f),{{-1.511,.581},{-.614,.079},{.526,-2.414},{.713,-2.236},{.534,.437},{-.336,.991}},.264,Red,.081,.047,true);
        polygon(gate*at(Z*.219f),{{-.38,-.113},{.496,-1.711},{.206,.127}},.334,Black,.053,.059,true);
        line(gate,V{-.231,-.653,.392},V{.394,-1.761,.391},.091,.067,Slate);

        // 检修灯座位于肘后外沿，暗处只看得见滤片间的三点绿光。
        M cap=shell*at(V{2.417,5.793,1.737})*rx(-.234f)*ry(.586f);
        box(cap*at(V{-.116,-.446,-.513}),V{1.176,1.789,1.214},Blue,.176,.107);

        box(cap,V{.93,.891,.623},Dark,.087,.107);
        for(int n=0;n<3;n++)cyl(cap*at(V{.264f*(n-1),.041,.317}),.077,.067,NavG,17);
        bone=Chest;
        // 外凸灯架用三角背板接上卷边，内凹三道引水槽沿斜边泄水。
        M wedge=at(V{-13.934,6.654,-4.143})*rz(.117f)*ry(-.161f);
        polygon(wedge,{{-1.937,-1.737},{2.714,-2.351},{3.719,1.853},{.146,2.181},{-1.277,2.029},{-1.919,1.257}},5.036f,BluePlate,.247f,.153f,true);
        for(int j=0;j<3;j++){
            M edge=wedge*at(V{.14f+j*.84f,.546,2.493})*rz(-.311f);
            box(edge,V{.556,2.036,.337},Dark,.071f,.111f);
            box(edge*at(V{.141,0,.116}),V{.187,1.793,.174},Slate,.036f,.061f);
            for(int s:{-1,1})bolt(edge*at(V{.081,.73f*s,.164}),.047,Steel);
        }
        // 取景从外侧转入背风面时，大臂外筒应与检修盖一起遮去管线的上半段。
        for(int j=0;j<2;j++){
            bone=Arm0+j;
            M m=axes(j?X:-X,Y,Z);
            // 后臂只在肩下保留短罩。下沿在两侧向肘部延伸，背中间能看到两根缸筒和下滑的活塞。
            // 用不同直径和成角的轮廓打断一整根光滑圆筒的反射，肩罩移动时侧臂仍有容差。
            auto shield=[&](float u,float v,float d){
                float angle=-1.691f+2.931f*u;
                float lip=ease(.677f,.971f,u)+1.f-ease(.016f,.237f,u);
                float shape=.164f*sinf(pi*u)+.091f*sinf(2*pi*u);
                float step=.434f*ease(.131f,.317f,v)-.271f*ease(.487f,.961f,v);
                float r=(j?3.476f:3.53f)+shape+step-.161f*v+.079f*sinf(pi*v)+d;
                float y=-2.347f-(3.081f+1.473f*lip+.419f*u)*v-.61f*sinf(pi*u);
                if(j)y-=(.611f+.359f*ease(.62f,.933f,u))*(1.f-v);
                return V{r*sinf(angle),y,-r*cosf(angle)};
            };
            skin(m,41,16,shield,Dark,.37f);
            for(int k=0;k<3;k++){
                skin(m,17,19,[&](float u,float v,float d){
                    return shield(.007f+k*.332f+.319f*u,.049f+.873f*v,.161f+d);
                },k==2?Slate:Blue,.324f);
                for(int n=0;n<4;n++){
                    float u=.028f+.328f*k;
                    bolt(m*at(shield(u,.293f+.171f*n,.166f))*ry(pi+1.691f-u*2.931f),.063f,Steel);
                }
            }
            for(int k=0;k<3;k++){
                skin(m,47,3,[&](float u,float v,float d){
                    float from=k==0?(j?.283f:.119f):k==1?.821f:.933f;
                    return shield(.013f+.976f*u,from+v*(k==1?.086f:k==0&&j?.096f:.043f),.216f+d);
                },k==0?(j?White:Red):k==1?Dark:Steel,.077f);
            }
            M waist=m*at(-Y*8.341f)*rx(pi*.5f);
            ring(waist*at(Z*1.963f),2.937f,2.016f,.491f,CastIron,46);
            ring(waist*at(Z*1.686f),2.846f,2.726f,.117f,Dark,46);
            // 下半部敞开，油缸轴向布置。两侧钢护边把光带切成短段，下端铰座偏心收口。
            for(int n=0;n<6;n++){
                float a=-1.43f+n*.457f;
                M ext=m*ry(-a)*at(V{0,-8.273,-2.92})*rx(pi*.5f);
                float span=.397f+.131f*sinf(n*1.21f);
                cyl(ext,.231,5.137,n==2||n==4?Piston:Steel,19);
                cyl(ext*at(-Z*(1.116f-span)),.354f,2.511f+span,n%2?Dark:Black,19);
                for(float d:{-1.991f,-1.516f,-.173f,.114f,1.933f}){
                    ring(ext*at(Z*(d+span*.24f)),.417f,.307f,.196f,d<0?Oxide:Steel,18);
                }
                box(ext*at(V{.016,-.347,-.71}),V{.07,.117,1.157},n==1?Brass:Dark,.019);
                if(n==1||n==4){
                    V a=V{-.073,-.147,1.97};
                    box(ext*at(a),V{.819,.847,.847},Oxide,.106,.147);
                    joint(ext*at(a-Y*.41f)*rx(pi*.5f),.279f,Slate);
                }
            }
            for(int k=0;k<2;k++){
                float s=k?1.f:-1.f;
                M rail=m*ry(-.97f*s)*at(V{-.031,-8.341,-3.317})*ry(pi)*rz(.11f*s);
                polygon(rail,{{-1.019,-1.746},{-.336,-2.633},{.479,-2.331},{.761,1.537},{.187,2.633},{-.976,2.381}},.713,Slate,.13,.095,true);
                polygon(rail*at(Z*.241f),{{-.916,-1.136},{-.261,-2.341},{.319,-2.046},{.616,1.361},{-.713,1.926}},.493,Blue,.113,.121,true);
                line(rail,V{-.844,.924,.469},V{.619,.544,.483},.161,.09,k?Oxide:Red);
                line(rail,V{-.791,.686,.476},V{.636,.334,.501},.067,.084,Black);
                for(int n=0;n<4;n++)bolt(rail*at(V{-.574f+.061f*n,.296f-.477f*n,.499}),.077,Oxide);
                hose(m,V{1.633f*s,-5.373,-2.476},V{1.713f*s,-6.437,-3.51},V{1.417f*s,-10.321,-3.249},V{1.127f*s,-11.74,-1.91},.117f,Rubber);
            }
            // 铰接座的六个嵌槽与下部金属套筒分层。中间凹槽留给肘部旋转。
            auto cuff=[&](float u,float v,float d){
                float angle=-1.53f+u*2.47f;
                float r=2.996f+.227f*sinf(pi*v)+d;
                return V{r*sinf(angle),-10.123f-1.384f*v+.54f*sinf(angle*.84f),-r*cosf(angle)};
            };
            skin(m,31,7,cuff,Slate,.316f);
            for(int n=0;n<7;n++){
                skin(m,6,4,[&](float u,float v,float d){
                    return cuff(.053f+.127f*n+.106f*u,.117f+.617f*v,.103f+d);
                },n%2?Dark:BluePlate,.171f);
            }
            bone=Cap0+j;
            if(j){
                // 内侧刹车环与主销随悬挂架转动。轴套向内没入球铰，密封圈露在斜切的护板下方。
                M journal=m*at(V{-.438f,-.133f,-3.421f})*ry(pi-.068f)*rx(.087f);
                cyl(journal*at(-Z*.319f),1.979f,1.437f,Black,68,.136f);
                lathe(journal,{{1.267,.309},{1.937,.313},{1.937,.479},{1.783,.614},{1.39,.603},{1.317,.548},{1.267,.309}},Slate,72);
                ring(journal*at(Z*.61f),1.799f,1.724f,.106f,Steel,72,.033f);
                ring(journal*at(Z*.633f),1.616f,1.384f,.093f,Dark,72);
                for(int k=0;k<20;k++){
                    M lug=journal*rz((k+.27f)*tau/20.f)*at(Y*1.514f+Z*.691f);
                    bolt(lug,.069f,k%5?Oxide:Steel);
                }
                cyl(journal*at(Z*.491f),1.286f,.51f,Black,52,.106f);
                ring(journal*at(Z*.721f),1.201f,1.091f,.147f,Oxide,68,.027f);
                ring(journal*at(Z*.748f),1.031f,.941f,.112f,CastIron,64);
                cyl(journal*at(Z*.794f),.881f,.231f,CastIron,16,.083f);
                cyl(journal*at(Z*.903f),.463f,.126f,Dark,12,.041f);
                bolt(journal*at(Z*.961f),.233f,Black);
                // 斜撑终止在前后贯通的轴承壳，避免抬臂时看到独立的细杆端头。
                M saddle=m*at(V{-2.184f,.552f,-1.136f})*rz(-.047f)*ry(pi+.156f);
                polygon(saddle,{{-1.481,-1.296},{.431,-1.427},{2.313,-.791},{2.913,.517},{2.641,1.87},{-.31,1.696},{-1.219,.87}},3.117f,Black,.213f,.133f);
                for(int n=0;n<2;n++){
                    V outer={-1.531f,.788f-.917f*n,-2.632f};
                    V inner={-4.453f,1.452f-1.457f*n,-1.827f};
                    rod(m,outer,inner,.363f,Dark,22);
                    rod(m,outer,mix(outer,inner,.571f),.511f,CastIron,22);
                    rod(m,mix(outer,inner,.504f),mix(outer,inner,.607f),.571f,Oxide,24);
                }
                // 两端的钢套筒套合，一端插入胸部滑槽，另一端咬住肩球。销轴随受力方向旋转。
                bone=ShoulderSleeve;
                M ramBase=at(Z*.867f);
                lathe(ramBase,{{1.471,-.44},{2.087,-.44},{2.216,.027},{2.11,4.613},{1.981,4.811},{1.941,6.72},{1.84,6.947},{1.483,6.947},{1.448,6.901},{1.448,-.44}},Dark,56);
                ring(ramBase*at(Z*6.714f),2.023f,1.941f,.247f,Slate,52,.033f);
                ring(ramBase*at(Z*6.936f),1.859f,1.443f,.177f,CastIron,52);
                for(int n=0;n<8;n++){
                    M stay=ramBase*rz((n+.5f)*tau/8.f)*at(Y*1.991f+Z*3.091f);
                    box(stay,V{.29,.403,5.836},n%2?Black:Dark,.052f,.071f);
                }
                bone=ShoulderRam;
                cyl(at(Z*4.023f),1.391f,9.683f,Dark,56,.107f);
                for(int n=0;n<12;n++){
                    M spline=rz((n+.283f)*tau/12.f)*at(Y*1.374f+Z*4.271f);
                    box(spline,V{.157,.074,6.861},n%3?CastIron:Oxide,.017f);
                }
                ring(at(Z*2.19f),1.677f,1.389f,.761f,Black,48,.086f);
                ring(at(Z*2.436f),1.731f,1.669f,.137f,Oxide,48,.024f);
                continue;
            }
            M mount=m*at(V{-.461,.811,-3.796})*ry(pi-.193f)*rz(.083f);
            polygon(mount,{{-3.626,-.991},{-1.92,-3.127},{1.917,-3.186},{3.271,-2.416},{2.793,2.471},{.153,3.517},{-2.016,3.044}},1.597,Dark,.22,.061,true);
            polygon(mount*at(Z*.793f),{{-3.32,-.636},{-.762,-2.874},{2.977,-2.279},{2.537,2.321},{-.391,2.946},{-2.077,2.419}},.596f,BluePlate,.109,.116,true);
            M edge=mount*at(V{.61,-.379,1.166})*rz(.144f);
            box(edge,V{3.911,.411,.28},Slate,.074,.114);
            box(edge*at(Z*.081f),V{3.844,.144,.197},Red,.037f,.057f);
            for(float k:{-1.f,1.f})bolt(edge*at(V{k*1.784f,0,.193}),.087f);
            for(int n=0;n<4;n++){
                M guard=mount*at(V{1.361,.233f+.349f*n,1.126})*rz(.119f);
                box(guard,V{1.759,.227,.193},Black,.067f,.096f);
                box(guard*at(V{-.011,.081,.037})*rx(.611),V{1.537,.104,.293},Steel,.027);
            }
        }
    }
    if(set==March)headland();
    if(set==Channel)breakwater();
    if(set==Inlet||set==Ocean||set==March||set==Channel){
        aircraft(0,set==Inlet);
        // 低角度只留外侧领航机。远机航路被肩后的云带遮住，不能在翼尖下方露出轮廓。
        if(!elevated)aircraft(1,set==Inlet);
    }
    if(set==Workshop||set==Portal||set==Inlet)harbor(set);
}
}
