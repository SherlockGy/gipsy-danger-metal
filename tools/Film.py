"""从公开源码重建模型、单张 4K 画面或整片。所有产物只写入 build 和 export。"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "quality"))
from Bake import bake, revision, save
from Cues import timeline

BUILD = ROOT / "build"
OUT = ROOT / "export"
FRAMES = BUILD / "master4"
MIX = ROOT / "assets" / "audio" / "终混.wav"
MOVIE = OUT / "Gipsy-Danger-4K.mp4"
LOG = "[film 出击复现][fps=24]"

# 左闭右开。慢速镜头需要更多样本压住雨幕中的细噪点。
BANDS = ((0, 573, 384), (573, 613, 64), (613, 727, 384),
         (727, 847, 64), (847, 944, 384), (944, 1344, 64))


def run(*args, cwd=ROOT):
    subprocess.run([str(a) for a in args], cwd=cwd, check=True)


def make(*names):
    run("make", "-j", 8, *["build/"+name for name in names])


def fresh(file):
    if file.exists():
        raise FileExistsError(f"{LOG} 目标已存在，请先移走需要保留的文件 {file.name}")


def validate(file):
    # 渲染器先落盘 .part，再原子重命名。中途停止的帧不能被当成完成帧。
    with file.open("rb") as f:
        header = f.read(25)
        f.seek(-12, 2)
        end = f.read()
    if (header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR"
            or struct.unpack(">IIB", header[16:25]) != (3840, 2160, 16)
            or end != b"\0\0\0\0IEND\xaeB\x60\x82"):
        raise ValueError(f"{LOG} 4K 帧规格或尾部不完整 {file.name}")


def single():
    # 镜头 6 没有海面体积场。只从片场水膜预热区间算到曝光末端。
    frame = 440
    target = OUT/f"{frame:05}.png"
    fresh(target)
    make("sea", "wetfilm")
    with TemporaryDirectory(dir=BUILD) as name:
        work = Path(name)
        (work/"src").symlink_to(ROOT/"src", target_is_directory=True)
        run(BUILD/"wetfilm", "build/wet", 2*frame+1, cwd=work)
        run(BUILD/"sea", "frames", 3840, 2160, 384, frame, cwd=work)
        result = work/"frames"/target.name
        validate(result)
        result.rename(target)
    print(LOG, "单帧完成", target.relative_to(ROOT))


def model():
    target = OUT/"Gipsy-Danger.glb"
    fresh(target)
    make("export-model")
    with TemporaryDirectory(dir=BUILD) as name:
        candidate = Path(name)/target.name
        run(BUILD/"export-model", candidate)
        run(sys.executable, "quality/CheckGlb.py", candidate)
        candidate.rename(target)
    print(LOG, "动作模型完成", target.relative_to(ROOT))


def signature():
    cuts = timeline()
    assert BANDS[0][0] == 0 and BANDS[-1][1] == cuts[-1]["end"] == 1344
    assert all(b[1] == c[0] for b,c in zip(BANDS, BANDS[1:]))
    data = json.dumps([revision(), 3840, 2160, BANDS]).encode("ascii")
    return hashlib.sha256(data).hexdigest()


def verify_key(create=False):
    stamp = BUILD/"master4.key"
    key = signature()
    if create and not stamp.exists() and not FRAMES.exists():
        save(stamp, key+"\n")
    if not stamp.is_file() or stamp.read_text(encoding="utf-8").strip()!=key:
        raise ValueError(f"{LOG} 序列与源码或采样设置不匹配，请换用干净工作目录")
    return key


def physics():
    make("surge", "wetfilm")
    bake()


def render():
    make("sea")
    physics()
    key = verify_key(create=True)
    FRAMES.mkdir(exist_ok=True)
    for first, end, samples in BANDS:
        if key != verify_key():
            raise RuntimeError("场景已改变")
        print(LOG, "渲染", first, "至", end-1, "每像素采样", samples, flush=True)
        run(BUILD/"sea", FRAMES, 3840, 2160, samples, first, end-1)
        for n in range(first,end):
            validate(FRAMES/f"{n:05}.png")
    verify_key()


def encode():
    fresh(MOVIE)
    verify_key()
    for n in range(BANDS[-1][1]):
        validate(FRAMES/f"{n:05}.png")
    make("encode")
    with TemporaryDirectory(dir=OUT) as name:
        target = Path(name)/MOVIE.name
        run(BUILD/"encode", FRAMES, MIX, target)
        target.rename(MOVIE)
    print(LOG, "完成", MOVIE.relative_to(ROOT))


def film():
    fresh(MOVIE)
    render()
    encode()


if __name__ == "__main__":
    tasks = {"sample":single, "model":model, "bake":physics, "frames":render, "encode":encode, "film":film}
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task", choices=tasks)
    task = parser.parse_args().task
    BUILD.mkdir(exist_ok=True)
    OUT.mkdir(exist_ok=True)
    tasks[task]()
