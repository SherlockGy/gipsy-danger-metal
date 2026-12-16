# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "scipy"]
# ///
"""检查交付容器解码后的声音相对原终混的偏移与余响电平。"""
from pathlib import Path
import json
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import correlate,correlation_lags

ROOT=Path(__file__).resolve().parents[1]
RATE=48000
WINDOWS=(
    ("船舱",.43,2.83),("切入机库",7.92,9.8),("出闸",19.42,22.14),
    ("下潜",24.23,27.5),("合拳",30.89,31.38),("锁紧与回闪",31.38,34.7),
    ("迎浪",35.7,42.8),("铜管收束",47.9,50.34),("退远",50.34,52.72),
    ("尾音",52.72,54.96)
)


def load(path):
    hz,samples=wavfile.read(path)
    if hz!=RATE or samples.shape!=(56*RATE,2) or samples.dtype not in (np.int32,np.int16):
        raise ValueError(f"读回规格不符 {path} {hz} {samples.shape} {samples.dtype}")
    return samples.astype(np.float64)/(2.**(samples.dtype.itemsize*8-1))


def rms(v):
    return 10*np.log10(max(1e-18,float(np.mean(v*v))))


def check(path):
    log_prefix=f"[soundReturn 交付音轨核验][file={path.name}]"
    source=load(ROOT/"assets"/"audio"/"终混.wav")
    rendered=load(path)
    rows=[]
    # 每个窗口独立求左右声道时差，避免某一处少帧被整片的高相关性掩盖。
    for label,a,b in WINDOWS:
        sl=slice(round(a*RATE),round(b*RATE))
        ref=source[sl]
        target=rendered[sl]
        lag=[]
        similarity=[]
        for k in range(2):
            x=target[:,k]-target[:,k].mean()
            y=ref[:,k]-ref[:,k].mean()
            match=correlate(x,y,mode="full",method="fft")
            axis=correlation_lags(len(x),len(y),mode="full")
            lag.append(int(axis[np.argmax(match)]))
            similarity.append(float(np.mean(x*y)/np.sqrt(np.mean(x*x)*np.mean(y*y))))
        loudness=rms(target)-rms(ref)
        result={"片段":label,"起秒":a,"止秒":b,"时差样本":lag,"相关系数":similarity,
                "原轨均方根分贝":rms(ref),"读回均方根分贝":rms(target),"电平差分贝":loudness}
        rows.append(result)
        if max(abs(x)for x in lag)>3 or min(similarity)<.971 or abs(loudness)>.47:
            raise ValueError(f"时差或响度异常 {result}")
        if label in ("合拳","铜管收束","尾音"):
            print(log_prefix,label,"左右时差",lag,"样本，电平差 %.4f 分贝"%loudness)
    # 最后 39 毫秒是视频对齐补零，编码器的微弱量化噪声不应形成可听脉冲。
    tail=abs(rendered[-1872:]).max()
    if tail>.00032:
        raise ValueError(f"末端残留瞬变 {tail}")
    report={"说明":"从视频中读回双声道 PCM，与 48 kHz 终混对照。电平基于窗口内均方根。",
            "采样率":RATE,"结尾39毫秒峰值":float(tail),"窗口":rows}
    path.with_suffix(".json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(log_prefix,len(rows),"个检查段通过，末尾 39 毫秒峰值 %.7f"%tail)


if __name__=="__main__":
    check(Path(sys.argv[1]))
