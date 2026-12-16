from pathlib import Path
# 每一段网格只在测试副本里记录起始顶点，数据顺序和影片构建保持相同。
book={
    'Geometry':[
        ('head();chest();back();',1),
        ('waist();',2),('if(elevated){',3),('if(headwind){',4),
        ('// 后髋左右各有一扇',5),('bone=Fore1;',6),('M wedge=at(V{-13.934',7),
        ('// 取景从外侧转入背风面时',8),('auto shield=',9),('M waist=m*at(-Y*8.341f)',10),
        ('auto cuff=',11),('M journal=',60),('M mount=m*at(V{-.461,.811,-3.796})',12),('if(set==March)headland();',13)],
    'Backplate':[
        ('bone=Hips;',20),('M spine=m;',21),('M tower=m*',22),('M housing=m*',23),
        ('bone=Arm0+(s>0);',24),('bone=Fore0+(s>0);',25),('M fair=',26),('auto ridge=',27),
        ('auto cowl=',28),('V lid=palmDetail',29),('bone=Thigh0+(s>0);',30)],
    'Limbs':[
        ('M m=axes(X*s,Y,Z);',40),('M elbow=m*',41),('bone=Cap0+j;',42),
        ('M hub=m*',43),('auto pad=',44),('auto top=[&]',53),('auto rear=[&]',54),('auto edge=[&]',55),('M bearing=',56),('M bracket=m*at(V{3.217',45),
        ('bool underCap=',46),('bone=Arm0+j;',47),('M upperLamp=',48),
        ('bone=Fore0+j;',49)],
    'Details':[
        ('bone=Arm0+(s>0);',50),('bone=Cap0+(s>0);',51),('bone=Hips;',52)]
}
for label,items in book.items():
    raw=Path('src/'+label+'.cpp').read_text(encoding="utf-8")
    lines=['#include <cstddef>','void auditMark(size_t offset,int index);']
    for l in raw.splitlines():
        for pattern,num in items:
            if l.strip().startswith(pattern) and not (label=="Geometry" and num in (3,4)):
                lines.append(f'    auditMark(verts.size(),{num});')
        lines.append(l)
    dst=Path("build/tags/"+label+".cpp")
    content='\n'.join(lines)+'\n'
    if not dst.exists() or dst.read_text(encoding="utf-8")!=content:
        dst.write_text(content,encoding="utf-8")
