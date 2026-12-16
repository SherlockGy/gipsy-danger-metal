"""只打包成片帧和光照实验。审片页断网可用，不载入样片画面。"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import csv
import json
import os
import re
import shutil
import subprocess
import zipfile

from Cues import ROOT, timeline
from Passes import STILLS, MODES, CACHE

LAYERS=[
    ("膝甲", "观察纵向滑移的高光和铸钢凹槽的暗部。"),
    ("面镜", "检查头盔的棱线、胸甲旧漆和金色面镜的反光。"),
    ("抬臂", "以炉芯和肩灯为参照，查看背光钢架的轮廓。"),
    ("锁紧", "前臂倾斜，湿面上的高光沿装甲边缘断续延伸。"),
    ("仰视", "闪电穿过雨雾，近侧肩甲只在弧面上收到强反光。"),
    ("背甲", "机位转到背后。检修脊两侧的灯光映在倾斜的钢片上。")
]
LOG="[review 逐镜审片][fps=24]"


def meter(paths):
    # 每组读取同一批 JPEG / PNG，屏幕读数始终对应查看器实际加载的文件。
    env = os.environ.copy()
    env.pop("TILES", None)
    raw = subprocess.check_output([str(ROOT/"build"/"match"), *map(str, paths)],
                                  env=env, text=True)
    rows = re.findall(r"均值 ([\d.]+) 中值 (\d+) 上沿 (\d+) 最高 (\d+)", raw)
    if len(rows) != len(paths):
        raise ValueError("测光表不完整")
    return [[float(a), int(b), int(c)] for a, b, c, _ in rows]


def pack(frames, light, dest):
    shots = [s for s in timeline() if s["refs"]]
    sequence = {f:r for s in shots for f, r in enumerate(s["refs"], s["first"])}
    source = ROOT/"assets"/"frame-map.csv"
    with source.open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.reader(f))[1:]
    if len(rows) != len(sequence) or {int(a[3]):int(a[1]) for a in rows} != sequence:
        raise ValueError("时码表与渲染时间轴不一致")

    # 白名单内的图像才会进入压缩包，避免把工作目录的其他文件带入。
    targets = {}
    for n in sequence:
        targets[f"b{n}"] = (frames/f"{n}.jpg", f"stills/b/{n}.jpg")
    for n in STILLS:
        for mode in ("control", *MODES):
            targets[f"{mode}{n}"] = (light/mode/f"{n:05d}.png", f"stills/light/{mode}-{n}.png")
    for file, _ in targets.values():
        if not file.is_file() or file.stat().st_size < 200:
            raise FileNotFoundError(file)
    paths = [a for a, _ in targets.values()]
    with ThreadPoolExecutor(4) as pool:
        batches = pool.map(meter, [paths[i:i+48] for i in range(0, len(paths), 48)])
        levels = dict(zip(targets, (v for batch in batches for v in batch)))
    lights = [dict(key=k, name=name, note=note) for k, (name, note) in zip(STILLS, LAYERS)]
    info = dict(shots=shots, diagnostics=lights, levels=levels)
    template = (ROOT/"quality"/"Review.html").read_text(encoding="utf-8")
    token = "/*审片数据*/null"
    if template.count(token) != 1:
        raise ValueError("模板中未找到唯一的审片数据位置")
    body = json.dumps(info, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    dest.mkdir(exist_ok=False, parents=True)
    for file, name in targets.values():
        target = dest/name
        target.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(file, target)
    (dest/"index.html").write_text(template.replace(token, body), encoding="utf-8")
    shutil.copyfile(source, dest/"帧号对照.csv")
    print(LOG, len(sequence), "个成片帧，", len(lights), "组光照对照")


def archive(dest, output):
    with zipfile.ZipFile(output, "x", compression=zipfile.ZIP_STORED) as z:
        for path in sorted(dest.rglob("*")):
            if path.is_file():
                z.write(path, "review/"+path.relative_to(dest).as_posix())
    print(LOG, "已打包", output.name)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path, help="审片包内的 stills/b 目录，文件名为不补零的帧号加 .jpg")
    parser.add_argument("--light", type=Path, default=CACHE, help="四组光照实验的根目录")
    parser.add_argument("--output", type=Path, default=ROOT/"export"/"review", help="尚不存在的输出目录")
    parser.add_argument("--zip", type=Path, help="另存到新压缩包")
    args=parser.parse_args()
    pack(args.frames, args.light, args.output)
    if args.zip:
        archive(args.output, args.zip)
