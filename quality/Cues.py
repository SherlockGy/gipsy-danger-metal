"""从渲染器剪辑点推导样片帧号。镜头右边界不属于本镜头。"""
import csv
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOG = "[cues 对照时轴][fps=24]"
# 每行指定适合观察此机位的停留点。样片不包含的取景在动作表中留空。
SHOTS = [
    ("桅灯", 27, "红灯连闪，摄影机离开桅顶，船舱随横摇跌进浪谷。"),
    ("失速", 106, "隔着海面望向驾驶室，浪头长到比船更高。"),
    ("断电", 179, "机位落到湿甲板。舱灯熄灭，水墙吞没视线。"),
    ("履带上摇", 307, "贴着船台同速移动。以右脚踝轴心为基准，从检修栏杆摇到膝甲。"),
    ("闸门分开", 373, "通过逐渐变宽的缝隙看见胸甲，远处蓝灯和炉芯先后露出。"),
    ("面镜掠光", 440, "镜头沿胸甲上缘移向头盔。白光擦过水痕，面镜留在暖色侧。"),
    ("越过闸口", 511, "低机位穿过雨幕，近处直升机横移，远闸和头盔形成视差。"),
    ("外港全景", 553, "退到对岸。岸壁、船台和脚下的四盏灯共同给出机体尺度。"),
    ("没入浪下", 592, "镜头降到涌浪高度，浪唇遮住船台，海水越过镜头。"),
    ("水下灯束", 637, "蓝光在气泡后扩散，水下低频接入反应炉的转动。"),
    ("炉芯升温", 668, "由深水的冷光切到橙红炉膛，倒退出抬臂的空间。"),
    ("抱拳", 790, "右掌迎住左拳。左手背向上，锁紧、两轮闪光和松拳在同一镜头内完成。"),
    ("涉浪", 891, "贴着大腿追拍。腿甲把浪头劈开，水下的绿光被白沫吞没。"),
    ("迎风抬头", 982, "由水面切回肩头，近侧肩甲掠过，视线越过镜头。"),
    ("绕至背后", 1118, "从正面接近，贴臂绕到背面。摄影机退向远海，浪墙合拢。")
]

# 实拍样片为每秒 30 帧，新片为每秒 24 帧。用同一个时间标尺在镜头内取最近位置。
def timeline():
    source=(ROOT/"src"/"Timeline.hpp").read_text(encoding="utf-8")
    def numbers(key):
        field=re.search(r"constexpr int "+key+r"\[.*?\]=\{(.*?)\}",source)[1]
        return list(map(int,field.split(",")))
    cuts=numbers("cut")
    ins,outs=numbers("sampleIn"),numbers("sampleOut")
    assert cuts[-1]==1344 and len(cuts)==len(SHOTS)+1 and len(ins)==len(outs)==len(SHOTS)
    values=[]
    for index,(name,at,note) in enumerate(SHOTS):
        a,b=cuts[index:index+2]
        x,y=ins[index],outs[index]
        assert a<=at<b
        refs=[]
        if x>=0:
            refs=[min(y-1,x+math.floor((y-x)*(f-a)/(b-a)+.5)) for f in range(a,b)]
        values.append(dict(number=index+1,name=name,key=at,note=note,first=a,end=b,source=x,last=y,refs=refs))
    assert sum(len(s["refs"]) for s in values)==589
    return values


def stamp(frame,fps):
    if frame<0:
        return ""
    sec,f=divmod(frame,fps)
    return f"{sec//60:02d}:{sec%60:02d}:{f:02d}"


def write_csv(dst):
    dst.parent.mkdir(exist_ok=True,parents=True)
    with dst.open("x",newline="",encoding="utf-8-sig") as output:
        writer=csv.writer(output,lineterminator="\n")
        writer.writerow(["镜次","画面","成片入点（24 帧）","成片出点（不含）","帧数","样片入点（30 帧）","样片出点（不含）","取景与动作"])
        for s in timeline():
            writer.writerow([s["number"],s["name"],stamp(s["first"],24),stamp(s["end"],24),
                             s["end"]-s["first"],stamp(s["source"],30),stamp(s["last"],30),s["note"]])
    print(LOG,"已写入",dst.name)


if __name__=="__main__":
    write_csv(ROOT/"export"/"出击·分镜表.csv")
