"""确认每个物理区域的完整压缩流、展开字节数及文件指纹。场景变动后不可混用旧缓存。"""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import zlib

from Cues import ROOT, timeline

BUILD=ROOT/"build"
FLOW=BUILD/"flow"
WET=BUILD/"wet"
STAMP=BUILD/"physics.key"
MANIFEST=BUILD/"qa"/"physics.json"
LOG="[bake 物理缓存][fps=24]"


def revision():
    # 音频和检查工具不会改变光线追踪结果。物理和画面使用同一版本的三维源文件。
    sha=hashlib.sha256()
    for p in sorted((ROOT/"src").iterdir()):
        if p.suffix in (".cpp",".mm",".hpp",".metal"):
            sha.update((p.name+"\n").encode("utf-8"))
            sha.update(hashlib.sha256(p.read_bytes()).digest())
    return sha.hexdigest()


def specs():
    # 用场景中已定义的区间枚举，不读取上一次镜头范围留下的额外文件。
    source=(ROOT/"src"/"Flow.hpp").read_text(encoding="utf-8")
    fields=re.findall(r"^\s*\{([1-9]\d*),(-?\d+),(\d+),\d+,\d+,\{",source,re.M)
    if len(fields)!=6:
        raise ValueError("体素区域数已变更，请同步检查边界")
    for key,a,b in fields:
        for f in range(int(a),int(b)+1):
            yield FLOW/f"{key}_{f}.rgz",256*128*256*2
    cuts=timeline()
    for tick in range(2*cuts[5]["first"],2*cuts[-1]["end"]):
        yield WET/f"{tick}.wet",2048*4096


def checked(item):
    p,expected=item
    size=p.stat().st_size
    if size<=0 or size>expected+65536:
        raise ValueError(f"物理缓存大小异常 {p}")
    packed=p.read_bytes()
    test=zlib.decompressobj()
    unpacked=test.decompress(packed,expected+1)
    if len(unpacked)!=expected or not test.eof or test.unused_data or test.unconsumed_tail:
        raise ValueError(f"物理缓存压缩流不完整 {p}")
    return str(p.relative_to(BUILD)),[size,hashlib.sha256(packed).hexdigest()]


def audit():
    # 除文件存在性外，逐个复核压缩数据校验码。只在全部通过后更新记录。
    with ThreadPoolExecutor(4) as executor:
        listing=dict(executor.map(checked,specs()))
    flow=sum(k.startswith("flow/") for k in listing)
    print(LOG,"体积场",flow,"份，水膜",len(listing)-flow,"份，压缩流完整",flush=True)
    return listing


def save(path,text):
    tmp=path.with_suffix(f".{os.getpid()}.part")
    tmp.write_text(text,encoding="utf-8")
    tmp.replace(path)


def bake():
    MANIFEST.parent.mkdir(parents=True,exist_ok=True)
    key=revision()
    last=STAMP.read_text(encoding="utf-8").strip() if STAMP.is_file() else ""
    # 只允许重做本脚本自行开始且未完成的缓存，已有成片和外部缓存不改名、不覆盖。
    if last==key:
        recorded=json.loads(MANIFEST.read_text(encoding="utf-8"))
        if recorded["revision"]!=key or audit()!=recorded["files"]:
            raise RuntimeError("物理缓存与对应的源文件记录不符，请在新目录重建")
        return
    if last!="pending "+key:
        if last or FLOW.exists() or WET.exists():
            raise FileExistsError("检测到另一版本或无记录的物理缓存。请在空目录解包复现")
        save(STAMP,"pending "+key+"\n")
    print(LOG,"计算六个体积场和表面水膜",flush=True)
    subprocess.run(["build/surge","build/flow"],cwd=ROOT,check=True)
    subprocess.run(["build/wetfilm","build/wet"],cwd=ROOT,check=True)
    data=dict(revision=key,files=audit())
    if key!=revision():
        raise RuntimeError("计算期间场景代码发生变化")
    save(MANIFEST,json.dumps(data,ensure_ascii=False,indent=2)+"\n")
    save(STAMP,key+"\n")


if __name__=="__main__":
    action=sys.argv[1] if len(sys.argv)>1 else "bake"
    if action=="key":
        print(revision())
    elif action=="audit":
        audit()
    elif action=="bake":
        bake()
    else:
        raise ValueError("仅支持 key、audit、bake")
