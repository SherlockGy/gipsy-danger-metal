#import <Foundation/Foundation.h>
#include "Model.hpp"
#include "Coating.hpp"
#include <map>
#include <utility>
#include <cmath>
#include <limits>
#include <cstring>
using namespace sea;

namespace {
constexpr int lockedPose=790;
// 以每个刚性关节为 glTF 节点。所有节点共用同一套世界空间姿态曲线，不另做蒙皮近似。
NSString *partName(int joint){
    NSArray *names=@[@"胸甲与反应炉座",@"头盔与面镜",@"腹甲",@"骨盆",@"涡轮",@"浮标",
        @"右上臂",@"左上臂",@"右前臂",@"左前臂",@"右掌",@"左掌",@"右大腿",@"左大腿",
        @"右小腿",@"左小腿",@"右肩甲",@"左肩甲",@"右足",@"左足"];
    if(joint<20)return names[joint];
    if(joint==ShoulderRack)return @"右肩升降灯座";
    if(joint==ShoulderSleeve)return @"左肩固定套筒";
    if(joint==ShoulderRam)return @"左肩伸缩轴";
    if(joint==Cowl)return @"炉壁隔热套筒";
    if(joint>=Digits&&joint<Boat){
        int local=(joint-Digits)%16;
        NSArray *fingers=@[@"食指",@"中指",@"无名指",@"小指",@"拇指"];
        return [NSString stringWithFormat:@"%@手%@第%d节",joint>=Digits+16?@"左":@"右",fingers[local/3],1+local%3];
    }
    NSArray *end=@[@"右液压缸",@"左液压缸",@"右活塞杆",@"左活塞杆",@"上段脊柱",@"下段脊柱",@"船坞",@"右散热翼",@"左散热翼"];
    return end[joint-Barrel0];
}
bool onBody(int j){return j==ShoulderSleeve||j==ShoulderRam||j==Cowl||j==ShoulderRack||(j<=Fin1&&j!=Buoy&&j!=Boat&&j!=Dock&&j!=GateA&&j!=GateB&&(j<Ship0||j>=Digits));}

// 运动模型以通用机架为基础。左上臂、浮动肩罩与两段滑轴整件取自环绕镜头，
// 只重排三角面引用，不移动局部坐标。手指仍沿用通用握持姿态。
void assembleActor(Model& base){
    base.create();
    Model close;
    close.loadSector(March);
    auto leftShoulder=[](int joint){
        return joint==Cap1||joint==Arm1||joint==ShoulderSleeve||joint==ShoulderRam;
    };
    vector<uint32_t> faces;
    faces.reserve(base.indices.size());
    for(size_t i=0;i<base.indices.size();i+=3){
        auto id=base.indices[i];
        if(leftShoulder(int(base.verts[id].pos.w)>>6))continue;
        faces.insert(faces.end(),base.indices.begin()+i,base.indices.begin()+i+3);
    }
    vector<uint32_t> index(close.verts.size(),UINT32_MAX);
    for(size_t i=0;i<close.indices.size();i+=3){
        if(!leftShoulder(int(close.verts[close.indices[i]].pos.w)>>6))continue;
        for(int k=0;k<3;k++){
            auto id=close.indices[i+k];
            if(index[id]==UINT32_MAX){
                index[id]=uint32_t(base.verts.size());
                base.verts.push_back(close.verts[id]);
            }
            faces.push_back(index[id]);
        }
    }
    base.indices.swap(faces);
}

struct Paint {NSString *name; V rgb; float metal,rough,coat; V emit=O;};
Paint coating(int m){
    // 通用查看器用金属度、粗糙度与清漆逼近金属表观。时变的雨膜和光路保留在原版着色器。
    switch(m){
        case Blue:case BluePlate:case Mark5:
            return {@"深蓝防锈漆",{.036,.069,.091},.49,.499,.31};
        case Graphic:return {@"右胸航空彩绘",{1,1,1},.266,.351,.287};
        case Mark34:return {@"肩部喷字",{1,1,1},.361,.377,.263};
        case Letters:return {@"签名漆",{1,1,1},.313,.413,.21};
        case Code:return {@"检修喷字",{1,1,1},.341,.371,.28};
        case Dark:return {@"发黑结构钢",{.028,.039,.048},.716,.541,.14};
        case CastIron:return {@"铸铁",{.033,.031,.028},.766,.531,.14};
        case Slate:return {@"石板灰面漆",{.063,.088,.105},.61,.516,.29};
        case Black:case BlackPlate:case Vent:return {@"深灰氧化钢",{.021,.029,.034},.79,.441,.13};
        case Rubber:case Tire:return {@"橡胶密封圈",{.014,.018,.021},.014,.62,.08};
        case Piston:return {@"液压活塞",{.62,.634,.611},.979,.206,.17};
        case Steel:return {@"拉丝钢",{.255,.287,.291},.918,.431,.14};
        case Silver:case Chrome:return {@"亮面钢",{.626,.645,.644},.928,.227,.22};
        case Oxide:return {@"氧化锻钢",{.199,.172,.144},.871,.413,.067};
        case Brass:return {@"黄铜",{.481,.262,.081},.88,.282,.103};
        case Emblem:case Red:return {@"红色标识",{.378,.041,.018},.287,.33,.26};
        case White:return {@"白色涂装",{.708,.719,.676},.227,.369,.161};
        case Warning:return {@"检修警示漆",{.671,.339,.04},.276,.421,.245};
        case Glass:return {@"金色面镜",{.579,.321,.04},.731,.144,.89,{.396,.194,.022}};
        case Hot:return {@"反应炉热芯",{.551,.067,.009},.491,.224,.17,{1.,.147,.008}};
        case Fire:return {@"炉壁辐射",{.434,.022,.003},.32,.339,.22,{.548,.045,.006}};
        case Light:return {@"工作灯",{.951,.913,.634},.174,.16,.62,{1.,.889,.583}};
        case NavR:return {@"红色航灯",{.776,.018,.013},.25,.13,.461,{1.,.022,.005}};
        case NavG:return {@"绿色航灯",{.012,.742,.217},.25,.13,.461,{.018,.943,.298}};
        case Backlight:return {@"冷色工作灯",{.361,.661,.842},.261,.194,.511,{.346,.634,.996}};
        default:return {@"结构钢",{.043,.059,.071},.689,.368,.141};
    }
}
NSArray *xyz(V v){return @[@(v.x),@(v.y),@(v.z)];}
NSArray *xyzw(Q v){return @[@(v.x),@(v.y),@(v.z),@(v.w)];}
using List=NSMutableArray *;
struct Gltf{
    NSMutableData *bin=[NSMutableData data];
    List meshes=[NSMutableArray array],nodes=[NSMutableArray array],materials=[NSMutableArray array];
    List accessors=[NSMutableArray array],views=[NSMutableArray array],animations=[NSMutableArray array];
    List roots=[NSMutableArray array],textures=[NSMutableArray array],images=[NSMutableArray array];
    std::map<int,int> materialIds;
    std::vector<int> active;
    int triCount=0,pointCount=0;

    void tiles(){
        finish::Bake bake;
        NSArray *names=@[@"湿漆粗糙度和金属度",@"水珠法线",@"盐渍与磨损",@"胸甲彩绘",@"签名",@"编号",@"肩甲标识"];
        for(int i=0;i<finish::Count;++i)@autoreleasepool{
            NSData *block=bake.image(i);
            align();
            [views addObject:@{@"buffer":@0,@"byteLength":@(block.length),@"byteOffset":@(bin.length)}];
            [bin appendData:block];
            [images addObject:@{@"name":names[i],@"mimeType":@"image/png",@"bufferView":@(views.count-1)}];
            [textures addObject:@{@"source":@(i),@"sampler":@(i>=finish::Badge?1:0)}];
        }
    }
    NSNumber *material(int kind){
        if(!materialIds.count(kind)){
            materialIds[kind]=int(materials.count);
            Paint p=coating(kind);
            NSMutableDictionary *pbr=[@{@"baseColorFactor":xyzw(q(p.rgb,1)),@"metallicFactor":@(p.metal),@"roughnessFactor":@(p.rough)} mutableCopy];
            int stamp=finish::paintFor(kind);
            if(stamp>=0)pbr[@"baseColorTexture"]=@{@"index":@(stamp)};
            if(finish::plate(kind)){
                pbr[@"baseColorTexture"]=@{@"index":@(finish::Vessel)};
                pbr[@"metallicRoughnessTexture"]=@{@"index":@(finish::Luster)};
            }
            NSDictionary *coat=@{@"clearcoatFactor":@(p.coat),@"clearcoatRoughnessFactor":@.149};
            NSMutableDictionary *surface=[@{@"name":p.name,@"pbrMetallicRoughness":pbr,@"emissiveFactor":xyz(p.emit),@"doubleSided":@YES,@"extensions":@{@"KHR_materials_clearcoat":coat}} mutableCopy];
            if(finish::plate(kind))surface[@"normalTexture"]=@{@"index":@(finish::Micro),@"scale":@.761};
            [materials addObject:surface];
        }
        return @(materialIds[kind]);
    }
    void align(){
        uint32_t pad=0;
        [bin appendBytes:&pad length:(4-bin.length%4)%4];
    }
    NSNumber *field(const void *ptr,size_t bytes,NSUInteger n,int comp,NSString *type,int target,NSArray *lo=nil,NSArray *hi=nil){
        align();
        NSMutableDictionary *view=[@{@"buffer":@0,@"byteLength":@(bytes),@"byteOffset":@(bin.length)} mutableCopy];
        if(target)view[@"target"]=@(target);
        NSMutableDictionary *a=[@{@"bufferView":@(views.count),@"componentType":@(comp),@"count":@(n),@"type":type} mutableCopy];
        if(lo)a[@"min"]=lo;
        if(hi)a[@"max"]=hi;
        if(comp==5121)a[@"normalized"]=@YES;
        [bin appendBytes:ptr length:bytes];
        [views addObject:view];[accessors addObject:a];
        return @(accessors.count-1);
    }
    NSNumber *channel(const vector<float>& a,int stride,NSArray *lo=nil,NSArray *hi=nil){
        NSString *name=stride==1?@"SCALAR":stride==3?@"VEC3":@"VEC4";
        return field(a.data(),4*a.size(),a.size()/stride,5126,name,stride==3&&lo?34962:0,lo,hi);
    }
    static V center(){return {0,30.86f,-58.f};}

    // 由于原生渲染器按双面求交，镜像件的绕序须按法线校正后再交给通用查看器。
    void geometry(const Model& m){
        std::map<int,std::map<int,vector<uint32_t>>> pieces;
        for(size_t i=0;i<m.indices.size();i+=3){
            uint32_t a=m.indices[i],b=m.indices[i+1],c=m.indices[i+2];
            auto &va=m.verts[a],&vb=m.verts[b],&vc=m.verts[c];
            int joint=int(va.pos.w)/64;
            if(!onBody(joint))continue;
            V normal=cross(v(vb.pos)-v(va.pos),v(vc.pos)-v(va.pos));
            if(simd_length_squared(normal)<1.e-14f)continue;
            if(simd_dot(normal,v(va.normal)+v(vb.normal)+v(vc.normal))<0)std::swap(b,c);
            pieces[joint][int(va.pos.w)%64].insert(pieces[joint][int(va.pos.w)%64].end(),{a,b,c});
            ++triCount;
        }
        auto pose=animate(perform(lockedPose/float(fps)));
        vector<uint32_t> remap(m.verts.size()*3,UINT32_MAX);
        for(auto& [joint,parts]:pieces){
            active.push_back(joint);
            List primitives=[NSMutableArray array];
            for(auto& [paint,indices]:parts)@autoreleasepool{
                vector<float> pos,normal,uv,tangent;
                bool worn=finish::plate(paint),stamp=finish::paintFor(paint)>=0;
                vector<uint8_t> tint;
                vector<uint32_t> faces,seen;
                V lo=V{1e9,1e9,1e9},hi=-lo;
                unsigned plane=0;
                for(size_t k=0;k<indices.size();++k){
                    if(worn&&k%3==0){
                        V a=v(m.verts[indices[k]].pos);
                        V face=simd_abs(cross(v(m.verts[indices[k+1]].pos)-a,v(m.verts[indices[k+2]].pos)-a));
                        plane=face.x>face.y?(face.x>face.z?0:2):(face.y>face.z?1:2);
                    }
                    uint32_t id=indices[k]+plane*uint32_t(m.verts.size());
                    if(remap[id]==UINT32_MAX){
                        auto a=m.verts[indices[k]];
                        V p=v(a.pos),n=v(a.normal);
                        if(!std::isfinite(simd_reduce_add(n))||!std::isfinite(simd_reduce_add(p)))std::abort();
                        remap[id]=pos.size()/3;seen.push_back(id);
                        lo=simd_min(lo,p);hi=simd_max(hi,p);
                        pos.insert(pos.end(),{p.x,p.y,p.z});
                        normal.insert(normal.end(),{n.x,n.y,n.z});
                        if(worn||stamp){
                            V2 texel=worn?finish::panelUV(p,plane,joint):finish::paintUV(a,paint,joint);
                            uv.insert(uv.end(),{texel.x,texel.y});
                        }
                        if(worn){
                            // 面板局部坐标是正投影，因此沿等 V 线求切向，保证查看器之间的凹凸方向一致。
                            V axisU=plane==0?Z:X,axisV=plane==1?-Z:-Y;
                            V along=cross(n,axisV);
                            if(simd_length_squared(along)<1.e-9f)along=cross(n,axisU);
                            if(simd_dot(along,axisU)<0.f)along=-along;
                            along=norm(along);
                            float sign=simd_dot(cross(n,along),axisV)>=0.f?1.f:-1.f;
                            tangent.insert(tangent.end(),{along.x,along.y,along.z,sign});
                        }
                        float flake=.702f+.229f*a.normal.w+.042f*sinf(2.076f*p.y+.314f*p.x)+.026f*cosf(.941f*p.z);
                        uint8_t k=uint8_t(sat(flake)*255.);
                        tint.insert(tint.end(),{k,k,k,255});
                    }
                    faces.push_back(remap[id]);
                }
                pointCount+=int(seen.size());
                for(auto id:seen)remap[id]=UINT32_MAX;
                NSNumber *p=channel(pos,3,xyz(lo),xyz(hi));
                NSNumber *n=field(normal.data(),4*normal.size(),normal.size()/3,5126,@"VEC3",34962);
                NSNumber *color=field(tint.data(),tint.size(),tint.size()/4,5121,@"VEC4",34962);
                NSNumber *f=field(faces.data(),4*faces.size(),faces.size(),5125,@"SCALAR",34963);
                NSMutableDictionary *layout=[@{@"POSITION":p,@"NORMAL":n,@"COLOR_0":color} mutableCopy];
                if(!tangent.empty())layout[@"TANGENT"]=field(tangent.data(),4*tangent.size(),tangent.size()/4,5126,@"VEC4",34962);
                if(!uv.empty())layout[@"TEXCOORD_0"]=field(uv.data(),4*uv.size(),uv.size()/2,5126,@"VEC2",34962);
                [primitives addObject:@{@"attributes":layout,@"indices":f,@"material":material(paint)}];
            }
            NSString *name=partName(joint);
            [roots addObject:@(nodes.count)];
            [nodes addObject:@{@"name":name,@"mesh":@(meshes.count),@"translation":xyz(pt(pose[joint])+center()),@"rotation":xyzw(simd_normalize(simd_quaternion(pose[joint])).vector),@"extras":@{@"joint":@(joint)}}];
            [meshes addObject:@{@"name":name,@"primitives":primitives}];
        }
    }

    void clip(NSString *name,int first,int end,int rate){
        // 数据按 96 Hz 采样，保留碰撞发生时的细小退让。四元数转入同一半球以免插值绕远路。
        vector<Skeleton> rows;
        vector<float> seconds;
        for(int k=0;k<=(end-first)*rate/24;k++){
            float t=k/float(rate);
            seconds.push_back(t);
            rows.push_back(animate(perform(first/24.f+t)));
        }
        NSNumber *time=channel(seconds,1,@[@0],@[@(seconds.back())]);
        List tracks=[NSMutableArray array],samplers=[NSMutableArray array];
        for(int i=0;i<active.size();i++)@autoreleasepool{
            vector<float> pos,rotation;
            Q last={0,0,0,1};
            for(auto& b:rows){
                M m=b[active[i]];
                V a=pt(m)+center();
                Q q=simd_normalize(simd_quaternion(m)).vector;
                if(simd_dot(q,last)<0)q=-q;
                last=q;
                pos.insert(pos.end(),{a.x,a.y,a.z});
                rotation.insert(rotation.end(),{q.x,q.y,q.z,q.w});
            }
            for(int j=0;j<2;j++){
                NSString *path=j?@"rotation":@"translation";
                NSNumber *out=channel(j?rotation:pos,j?4:3);
                [tracks addObject:@{@"sampler":@(samplers.count),@"target":@{@"node":@(i),@"path":path}}];
                [samplers addObject:@{@"input":time,@"output":out,@"interpolation":@"LINEAR"}];
            }
        }
        [animations addObject:@{@"name":name,@"channels":tracks,@"samplers":samplers}];
    }
    void save(NSString *path){
        align();
        NSDictionary *data=@{
            @"asset":@{@"version":@"2.0",@"generator":@"出击 · C++ 刚性关节导出器"},
            @"buffers":@[@{@"byteLength":@(bin.length)}],
            @"bufferViews":views,@"accessors":accessors,@"materials":materials,
            @"meshes":meshes,@"nodes":nodes,@"animations":animations,@"scene":@0,
            @"extensionsUsed":@[@"KHR_materials_clearcoat"],
            @"images":images,@"textures":textures,
            @"samplers":@[@{@"magFilter":@9729,@"minFilter":@9987,@"wrapS":@10497,@"wrapT":@10497},
                          @{@"magFilter":@9729,@"minFilter":@9987,@"wrapS":@33071,@"wrapT":@33071}],
            @"scenes":@[@{@"name":@"危险流浪者 · 出击",@"nodes":roots}],
            @"extras":@{@"defaultFrame":@(lockedPose),@"contactFrame":@(clap),@"fps":@(fps),@"units":@"m"}
        };
        NSError *error=nil;
        NSMutableData *text=[[NSJSONSerialization dataWithJSONObject:data options:NSJSONWritingSortedKeys error:&error] mutableCopy];
        if(!text)throw std::runtime_error(error.localizedDescription.UTF8String);
        while(text.length%4)[text appendBytes:" " length:1];
        uint32_t size=28+text.length+bin.length;
        uint32_t header[]={0x46546c67,2,size,uint32_t(text.length),0x4E4F534A};
        uint32_t chunk[]={uint32_t(bin.length),0x004E4942};
        NSMutableData *file=[NSMutableData dataWithBytes:header length:sizeof header];
        [file appendData:text];[file appendBytes:chunk length:sizeof chunk];[file appendData:bin];
        if(![file writeToFile:path options:NSDataWritingWithoutOverwriting error:&error])
            throw std::runtime_error(error.localizedDescription.UTF8String);
    }
};
}
int main(int argc,char** argv){
    const char *prefix="[export 机甲导出][frame=790]";
    @autoreleasepool{
        if(argc!=2){fprintf(stderr,"%s 需要指定输出文件。\n",prefix);return 2;}
        try{
            Model model;assembleActor(model);
            Gltf scene;
            scene.tiles();
            scene.geometry(model);
            scene.clip(@"抱拳特写",cut[Salute],cut[Stride],96);
            scene.clip(@"完整出击",0,frames,96);
            scene.save([NSString stringWithUTF8String:argv[1]]);
            printf("%s %zu 个运动部件，%d 个三角面，%d 个顶点，%lu 个材质分组。\n",prefix,scene.active.size(),scene.triCount,scene.pointCount,(unsigned long)scene.materials.count);
        }catch(const std::exception& e){
            fprintf(stderr,"%s 导出失败 %s\n",prefix,e.what());return 2;
        }
    }
}
