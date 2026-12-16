#pragma once
// 参照右胸上的老式航空彩绘手工勾勒。矢量路径以左上为原点，输出到文字图集下半幅。
// 贴花在装甲坐标下随钢板变形和磨损，颜色为油墨反射率，不携带环境光照。
static void paintInsignia(CGContextRef canvas){
    CGContextSaveGState(canvas);
    CGContextTranslateCTM(canvas,0,512);
    CGContextScaleCTM(canvas,1024./214.,-512./101.);
    CGContextSetLineJoin(canvas,kCGLineJoinRound);
    CGContextSetLineCap(canvas,kCGLineCapRound);
    using P=CGPoint;
    auto color=[&](int c,bool stroke){
        CGFloat a[]={CGFloat((c>>16)&255)/255,CGFloat((c>>8)&255)/255,CGFloat(c&255)/255,1.};
        // 显式指定描边的颜色空间。默认灰度画笔会把绿色分量误作透明度，抹掉深色边线。
        if(stroke)CGContextSetRGBStrokeColor(canvas,a[0],a[1],a[2],1.);
        else CGContextSetRGBFillColor(canvas,a[0],a[1],a[2],1.);
    };
    auto path=[&](int c,std::initializer_list<P> coords,float edge=0.f,int line=0x080a0f){
        CGContextBeginPath(canvas);
        auto f=*coords.begin();
        CGContextMoveToPoint(canvas,f.x,f.y);
        for(auto it=coords.begin()+1;it!=coords.end();++it)CGContextAddLineToPoint(canvas,it->x,it->y);
        if(c>=0){
            color(c,false);
            CGContextClosePath(canvas);
        }
        if(edge>0){
            color(line,true);
            CGContextSetLineWidth(canvas,edge*1.26);
        }
        CGContextDrawPath(canvas,c<0?kCGPathStroke:edge>0?kCGPathFillStroke:kCGPathFill);
    };
    auto disk=[&](int c,P center,float x,float y,float angle=0.f){
        CGContextSaveGState(canvas);
        CGContextTranslateCTM(canvas,center.x,center.y);
        CGContextRotateCTM(canvas,angle);
        color(c,false);
        CGContextFillEllipseInRect(canvas,CGRectMake(-x,-y,2*x,2*y));
        CGContextRestoreGState(canvas);
    };
    constexpr int carbon=0x090c12,satin=0x1c2631,metal=0x55616b,gold=0xffb552,cream=0xffe6aa,shadow=0xbc5914;
    disk(carbon,{108,54},78.1,41.3,-.039);
    disk(0xc80d0c,{108,54},77.4,40.4,-.039);
    disk(0xeb0f09,{112,50},72.4,36.9,-.066);
    for(int k=0;k<6;k++)path(-1,{{31.+k*3,72.+k*2.51},{82.+k*1.31,50.+k*2.474}},1.3,carbon);
    path(carbon,{{12,46},{20,39},{46,41},{58,45},{71,43},{110,47},{117,50},{137,54},{150,51},{151,55},{143,57},{158,59},{164,64},{142,64},{138,68},{130,68},{122,63},{100,63},{80,59},{64,63},{43,59},{56,54},{45,49}});
    path(metal,{{16,45},{19,42},{34,44},{31,46}});
    path(satin,{{38,43},{69,47},{79,51},{102,51},{103,56},{82,56},{59,50},{52,51},{46,46}});
    path(-1,{{119,57},{136,55},{150,52}},1,metal);
    path(-1,{{132,61},{149,61},{154,63}},1,metal);
    disk(satin,{79,25},12.7,10.1,.236);
    for(int k=0;k<4;k++)disk(carbon,{91.+6*k,28.+1*k},12.,5.+k*.4,.096);
    path(metal,{{80,18},{86,21},{105,26},{118,30},{104,30},{98,27},{91,28}});
    path(-1,{{66,23},{71,19},{78,17},{84,21}},1.6,cream);
    path(gold,{{78,31},{84,25},{91,26},{99,34},{114,42},{109,48},{95,43},{89,40},{91,47},{99,52},{92,58},{77,57},{71,47},{75,40}},1.);
    path(shadow,{{83,39},{97,35},{111,45},{98,42},{88,43},{81,52},{72,52}});
    disk(gold,{73,27},6.93,7.33,.121);
    path(gold,{{67,25},{65,28},{68,30},{69,34},{76,36},{83,34},{79,29},{81,24}},.69);
    path(carbon,{{66,24},{71,19},{79,19},{83,24},{81,29},{75,29},{77,24},{73,26}});
    path(-1,{{68,26},{71,27},{72,26}},.857,carbon);
    path(-1,{{67,31},{71,31}},.951,0xa7190b);
    path(cream,{{75,34},{81,32},{88,36},{84,42},{76,41}});
    path(gold,{{74,39},{67,45},{57,40},{46,40},{44,36},{39,37},{37,41},{42,44},{55,45},{66,51},{80,46}},.982);
    path(gold,{{85,34},{77,36},{64,50},{46,50},{39,45},{36,46},{38,52},{46,53},{67,55},{78,50},{90,39}},.941);
    path(cream,{{86,35},{82,36},{67,52},{75,49}});
    path(satin,{{77,50},{87,42},{92,46},{103,51},{123,54},{111,61},{91,63},{78,58}},1.);
    path(metal,{{80,52},{85,48},{90,48},{88,53},{98,54},{93,57}});
    path(gold,{{82,58},{96,58},{114,66},{128,66},{147,73},{139,81},{119,76},{102,74},{89,69},{76,62}},1.131);
    path(cream,{{108,66},{115,68},{129,68},{144,73},{132,74}});
    path(carbon,{{146,72},{155,76},{166,86},{177,87},{181,96},{170,94},{148,85},{137,82}},.83);
    path(-1,{{150,76},{155,77},{166,87},{173,88}},1.,metal);
    path(gold,{{72,62},{77,59},{85,60},{94,65},{108,60},{114,59},{122,61},{116,66},{97,76},{86,75},{79,71}},1.227);
    path(cream,{{82,62},{91,65},{96,70},{115,61},{116,63},{98,72},{88,69}});
    path(carbon,{{116,60},{128,56},{139,56},{149,54},{151,56},{140,61},{123,65}});
    path(carbon,{{54,81},{60,77},{77,75},{85,71},{91,75},{80,81},{68,80},{56,83}});
    for(int j=0;j<3;j++)path(-1,{{104.+j*2,48},{107.+j*2,52}},.783,cream);
    // 油墨边线和三段层次压低大片单色，让小比例下的轮廓也能读清。
    path(-1,{{78,25},{86,23},{94,26},{105,28},{113,32}},1.43,gold);
    path(-1,{{83,29},{92,28},{98,31},{106,32}},.86,cream);
    path(-1,{{82,34},{95,33},{102,38},{112,43}},1.54,carbon);
    path(-1,{{84,37},{88,35},{96,38}},1.07,shadow);
    path(-1,{{66,26},{69,23},{74,24}},.87,cream);
    path(-1,{{56,53},{67,55},{73,54},{83,44}},1.11,carbon);
    path(-1,{{45,44},{65,49},{71,44}},1.09,shadow);
    path(-1,{{33,48},{56,53},{57,54},{22,50},{19,47}},1.01,metal);
    path(-1,{{66,61},{79,57},{95,61},{112,62}},1.12,metal);
    path(-1,{{136,57},{143,56},{151,57}},1.22,metal);
    path(-1,{{121,57},{125,60},{132,59},{136,56}},1.53,metal);
    path(-1,{{136,76},{150,81},{162,87}},.84,cream);
    path(-1,{{139,72},{150,75},{154,79}},1.33,carbon);
    path(-1,{{137,72},{144,75}},1.41,cream);
    path(-1,{{56,81},{73,77},{78,76}},1.39,metal);
    disk(carbon,{73,30},.681,.671);
    for(int j=0;j<6;j++){
        path(-1,{{27.+j*1.3,38.+j*1.7},{25.+j*1.3,49.+j*1.81}},.73,metal);
        path(-1,{{89.+j*2.,50.+j*.07},{91.+j*2,53.+j*.21}},.54,cream);
    }
    CGContextRestoreGState(canvas);
}
