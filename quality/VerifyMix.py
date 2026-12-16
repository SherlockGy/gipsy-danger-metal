# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "scipy"]
# ///
"""比对分轨与母带波形，单独核对最后的原始乐音及其余响。"""
import sys
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile


def wave24(path):
    rate,data=wavfile.read(path)
    assert rate==48000 and data.shape==(2688000,2) and data.dtype==np.int32
    assert np.all((data&255)==0)
    return (data.astype(np.int64)>>8)


def verify(folder, score=None):
    log_prefix="[verifyMix 录音核验][frame=744]"
    # 公开工程直接读取三条最终波形，不依赖录混机器上的检测报告。
    mixed=wave24(folder/"终混.wav")
    music=wave24(folder/"音乐.wav")
    atmosphere=wave24(folder/"环境与机械.wav")
    delta=int(np.max(np.abs(mixed-music-atmosphere)))
    assert delta<=4 and np.max(np.abs(mixed))<8388607
    assert np.max(np.abs(mixed[-2400:]))==0 and np.max(np.abs(music[-1872:]))==0
    print(log_prefix,"分轨相加最大量化偏差",delta,"个单位，终混和音乐末尾静音检查通过")
    if score is None:
        return

    # 如果另有原始配乐，可额外检查结尾是否发生提前切断或淡出。
    hz,data=wavfile.read(score)
    assert hz==44100 and data.dtype==np.int16 and data.shape[1]==2
    tail=signal.resample_poly(data[round(239.5*hz):].astype(float)/32768.,160,147,axis=0,window=("kaiser",10.2))
    assert len(music)-len(tail)==1872
    frame=round(47.9*48000)
    residual=np.max(abs(music[frame:len(tail)]-tail[frame:]*.341*8388607))
    assert residual<1.51
    print(log_prefix,"原曲尾音误差 %.3f 个量化单位，补齐样本"%residual,len(music)-len(tail))


if __name__=="__main__":
    verify(Path(__file__).resolve().parents[1]/"assets"/"audio", Path(sys.argv[1]) if len(sys.argv)>1 else None)
