# 编译和复现

[项目首页](../README.md)　/　[制作手记](production.md)　/　[发布文件](https://github.com/SherlockGy/gipsy-danger-metal/releases/tag/v1.0.0)

## 先跑一张图

工程使用 macOS、C++20、Objective-C++、Metal、Core Graphics 和 AVFoundation。需要 `xcrun clang++`、`make`、Python 3.9 或更新版本，以及支持 Metal 光线追踪的设备。验证环境为 Apple M5 Max。声音分析和重新拟音才需要 `uv`，所需的 NumPy 与 SciPy 已在脚本头部声明。

在项目根目录运行以下命令。每一步都可以单独执行。

```sh
make -j8 check
python3 tools/Film.py sample
python3 tools/Film.py model
```

| 命令 | 结果 |
| --- | --- |
| `make -j8 check` | 运行骨架、拳掌、环绕净空、装配、曝光采样及后肩检查 |
| `sample` | 在独立临时目录预热水膜，以 384 次采样渲染 `export/00440.png`，3840 × 2160、16 位 |
| `model` | 生成 `export/Gipsy-Danger.glb`，回读两条动作曲线，通过检查后才移入输出目录 |

单帧适合确认设备、运行时着色器编译和 PNG 写出。可在[剧照包](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-Stills.zip)中找到同一帧 `stills/00440.png`。GPU、编译器及微小数值差异可能改变像素低位。下载包校验值对应已发布文件。

## 生成全片

完整制作需要长时间连续渲染。建议预留至少 85 GB 空间给帧序列、物理缓存和合片。工程内已经带有终混，无需另找配乐。

```sh
python3 tools/Film.py film
```

也可分阶段运行。`film` 已经包含以下步骤，`frames` 会先复核或生成物理缓存。

```sh
python3 tools/Film.py bake
python3 tools/Film.py frames
python3 tools/Film.py encode
```

- **物理缓存**　[质量检查脚本](../quality/Bake.py)按时间轴生成 `build/flow` 与 `build/wet`。逐个检查压缩流、展开长度和 SHA-256。源文件发生变化时，请在干净工程中重建，避免混用缓存。
- **帧序列**　`build/master4` 内为从 `00000.png` 到 `01343.png` 的 16 位图像。渲染器先写临时文件，写完后再更名。中断后重跑 `frames` 可跳过已经写完的帧。不要手工混入其他序列。
- **合片**　[Film.py](../tools/Film.py)检查帧号、尺寸、位深与文件尾。[Encode.mm](../tools/Encode.mm)通过系统 AVFoundation 合入 48 kHz 双声道终混，回读画幅、帧率与音画时长。输出为 `export/Gipsy-Danger-4K.mp4`。已有同名成品会保留，重跑前请先移走旧输出。

| 起止帧，含首尾 | 每像素采样 |
| --- | --- |
| 0–572 | 384 |
| 573–612 | 64 |
| 613–726 | 384 |
| 727–846 | 64 |
| 847–943 | 384 |
| 944–1343 | 64 |

**发布文件与本地编码**　发布片直接保留制作时的成片。母版采用 H.264、CRF 13、slow、24 帧 GOP 和 AAC 双声道。公开工程调用系统编码器，设定视频平均码率 108 Mbps。两者压缩策略不同。发布片沿用了前 1,181 帧，在肩部进入背面机位后以最终装配渲染第 1,181 至 1,343 帧。公开工程统一使用最终装配，因此从头重算不保证逐像素或逐字节一致。

## 复查动作与声音

下载模型后，以下命令可直接检查 GLB。示例假设模型已放进 `export`。

```sh
python3 quality/CheckGlb.py export/Gipsy-Danger.glb
shasum -a 256 -c validation/audio.sha256
uv run quality/VerifyMix.py
```

`assets/audio` 中三条 WAV 均为 56 秒双声道。`stage.csv` 第一列为秒，带 `Az` 和 `Dist` 后缀的列分别记录相对方位投影及距离。检查拟音时，可直接使用随附的数据，或重新运行声源跟踪。

```sh
make -j8 build/acoustic
build/acoustic > build/stage.csv
```

如需从头制作声音，请自行准备与时间轴匹配的原曲解码文件 `input/score.wav`，44.1 kHz、16 位立体声，时长约 295.461 秒。完整原曲不随项目分发。下面的命令生成独立复算结果，保留仓库中的三条成品音轨。

```sh
mkdir -p build/mix
uv run src/Sound.py input/score.wav assets/audio/stage.csv build/mix/终混.wav build/mix
uv run quality/VerifyMix.py input/score.wav
```

`VerifyMix.py` 默认检查随附的三条音轨。提供原曲时额外验证原曲尾部与已发布音乐轨的对齐情况。若要核对解码后的成片音轨，准备恰好 56 秒、48 kHz、立体声的 16 或 24 位 PCM 文件，执行 `uv run quality/SoundReturn.py build/return.wav`。脚本在同目录输出十段对照数据。

## 审片与分灯

直接打开[审片包](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-Review.zip)中的 `review/index.html` 即可离线使用，无须启动服务。地址末尾加 `#f744` 可定位到合拳接触瞬间。

| 操作 | 效果 |
| --- | --- |
| `P` | 固定当前帧到左侧，切换镜头会重置 |
| 方向键 | 左右逐帧，上下换镜头 |
| 空格、`K` | 按住空格临时看左图，按 K 循环播放或暂停 |
| 双击、拖动、`F` | 放大或还原、平移画面、切换专注模式 |

若想重算分灯图，先完成 `bake`。将审片包解压到 `input`，保留 `input/review/stills/b` 中的 589 张 JPEG。脚本从该目录取逐镜图，再独立生成并测量四组灯光结果。

```sh
make -j8 build/sea build/match
python3 quality/Passes.py
python3 quality/Review.py input/review/stills/b
```

分灯结果写到 `build/lighting`，新审片页写到 `export/review/index.html`。离线页使用 1280 × 720 的静帧和 1920 × 1080 的分灯 PNG。帧号表还给出原样片的时间位置，包内没有原片图像。

## 核对发布下载

把四个发布文件和 [SHA256SUMS.txt](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/SHA256SUMS.txt) 放到同一目录，在该目录执行以下命令。单独下载某项时也可以只计算该文件的校验值，与清单对应行比较。

```sh
shasum -a 256 -c SHA256SUMS.txt
```
