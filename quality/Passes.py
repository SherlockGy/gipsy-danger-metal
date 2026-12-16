"""在独立的工作目录用同一台渲染器复算光照对照，正式场景的着色器始终只读。"""
from pathlib import Path
import hashlib
import os
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
# 第二次回闪照亮面镜时，雨幕和肩罩高光同时可见，便于辨认各自的反射分量。
STILLS = (344, 440, 718, 790, 984, 1209)
WIDTH, HEIGHT, SAMPLES = 1920, 1080, 96
MODES = ("direct", "coat", "base")
CACHE = ROOT / "build" / "lighting"


def once(code, target, replacement):
    if code.count(target) != 1:
        raise ValueError("光照计算方式已改变，请重新核对对应项 " + target)
    return code.replace(target, replacement)


def generate(code, mode):
    # 编译时分别关闭固体表面的反弹路径、水层反射和基底的微面高光。
    trace, lobes = code["Trace.metal"], code["Microfacet.metal"]
    if mode == "direct":
        begin = trace.index("    float3 T=ortho(n),S=cross(n,T);")
        end = trace.index("    for(int j=0;j<2;j++){", begin)
        assert "visibleSample(surface.water" in trace[begin:end]
        trace = trace[:begin] + trace[end:]
    elif mode == "coat":
        # 仅关掉着色阶段的水层，保留已流过的水迹、漆层吸光和空中的雨。
        trace = once(trace, "float wet=saturate(layer.w);", "float wet=0.;")
        trace = once(trace, "float drop=saturate(field.w);", "float drop=0.;")
    elif mode == "base":
        # 删去两条基底光泽路径。上方水膜仍然会反射。
        trace = once(trace, "if(weight>.001&&dot(n,raydir)>.0001){", "if(false){")
        lobes = once(lobes, "return (gloss+matte)*mix(", "return matte*mix(")
    elif mode != "control":
        raise ValueError(mode)
    return {**code, "Trace.metal": trace, "Microfacet.metal": lobes}


def render(mode):
    prefix = f"[renderPass 灯光对照][mode={mode}]"
    originals = {p.name: p.read_text(encoding="utf-8") for p in (ROOT / "src").glob("*.metal")}
    shaders = generate(originals, mode)
    binary = ROOT / "build" / "sea"
    digest = hashlib.sha256(binary.read_bytes())
    digest.update(f"{WIDTH}x{HEIGHT}x{SAMPLES}".encode("ascii"))
    for name in sorted(shaders):
        digest.update(shaders[name].encode())
    # 缓存与生产渲染分开，同一批着色器和同一编译产物才可复用。
    directory = CACHE / mode / digest.hexdigest()[:16]
    (directory / "build").mkdir(parents=True, exist_ok=True)
    (directory / "src").mkdir(exist_ok=True)
    for folder in ("wet", "flow"):
        target = ROOT / "build" / folder
        pointer = directory / "build" / folder
        if not pointer.is_symlink():
            pointer.symlink_to(target, target_is_directory=True)
        assert pointer.resolve() == target.resolve()
    for name, source in shaders.items():
        (directory / "src" / name).write_text(source, encoding="utf-8")
    # 所有开关使用完全相同的 96 个位置、快门和光圈样本，逐项只改变一处光路。
    batch=",".join(map(str,STILLS))
    print(prefix,"按顺序复算",batch,flush=True)
    subprocess.run([str(binary),"parts",str(WIDTH),str(HEIGHT),str(SAMPLES),batch],
                   cwd=directory,check=True)
    for number in STILLS:
        file=f"{number:05d}.png"
        output=directory/"parts"/file
        dest = CACHE / mode / file
        if not dest.exists() or not dest.samefile(output):
            tmp = dest.with_name(file + f".{os.getpid()}.tmp")
            os.link(output, tmp)
            tmp.replace(dest)


if __name__ == "__main__":
    for item in sys.argv[1:] or ("control", *MODES):
        render(item)
