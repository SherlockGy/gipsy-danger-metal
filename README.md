# 危险流浪者 · 出击

**Gipsy Danger — Sortie**　/　56 秒　/　3840 × 2160　/　24 fps　/　C++20 · Metal

[![危险流浪者在直升机探照灯下迎浪前行，成片第 1087 帧](docs/images/hero.jpg)](https://github.com/SherlockGy/gipsy-danger-metal/releases/tag/v1.0.0)

**[下载 4K 成片 ↗](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-4K.mp4)**　·　[从提示词到镜头](docs/lighting.md)　·　[制作手记](docs/production.md)　·　[编译与复现](docs/reproduce.md)　·　[全部发布资产](https://github.com/SherlockGy/gipsy-danger-metal/releases/tag/v1.0.0)

渔船的舱灯熄灭，下一束白光落在机库的履带上。危险流浪者穿过闸门，没入海水，在雷光里合拳。摄影机随它往前走，绕过肩头，留在逐渐合拢的浪墙外。

这是一部以《环太平洋》首次海上出击为参考的非官方短片。机甲、渔船、机库和外港由 C++ 构建，Objective-C++ 调度 Metal 完成光照、海面、雨水和曝光。15 个镜头共 1,344 帧，画面始终留在机舱外。

## 从哪里看起

| 想看什么 | 打开这里 |
| --- | --- |
| 影片 | [4K MP4 · 729 MiB](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-4K.mp4)　H.264、AAC 双声道，保留完整音乐尾音 |
| 提示词与布光 | [从提示词到镜头 · 机库里的光与雾](docs/lighting.md)　从国旗下的三盏灯拆解直射、散射和蒸汽，附 4 组提示词与 15 组交互对照 |
| 模型和动作 | [GLB · 168 MiB](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger.glb)　61 个运动部件，含「抱拳特写」和「完整出击」两段 96 Hz 动画 |
| 单帧细节 | [4K 剧照 · 836 MiB](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-Stills.zip)　22 张 16 位 PNG，附[帧号与校验值](assets/gallery.csv) |
| 运动和灯光 | [离线审片页 · 171 MiB](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/Gipsy-Danger-Review.zip)　8 个镜头、589 帧、6 组灯光实验，解压后打开 `review/index.html` |
| 声音 | [终混与分轨](assets/audio)　48 kHz、24 位立体声，另附 96 Hz 声源位置表 |
| 校验 | [SHA256SUMS.txt](https://github.com/SherlockGy/gipsy-danger-metal/releases/download/v1.0.0/SHA256SUMS.txt)　对应上面四个下载包，另有[检验记录](validation) |

## 第 31 秒

![从左到右依次为 744 帧接触、769 帧主闪、790 帧锁紧](docs/images/salute.jpg)

左拳手背朝上，右掌先接住拳峰，手指随后扣紧。两只手在第 **744 帧** 开始共用接触点，肩架继续往前压。第 **769 帧** 的主闪打亮雨幕，第 **790 帧** 能看清锁紧后的掌指和前臂。

在离线审片页按 `Home` 回到镜头起点，方向键逐帧查看，按 `P` 固定左图。切到「光照分解」可在相同的快门和光圈下，分别查看水膜、基底高光和间接反射对画面的影响。

## 运行工程

使用带 Metal 光线追踪能力的 Mac，安装 Xcode 命令行工具和 Python 3。下面的命令在工程根目录运行，不需要电影片段、完整原曲或预制物理缓存。

```sh
make -j8 check
python3 tools/Film.py sample
python3 tools/Film.py model
```

`sample` 会独立计算所需的水膜并渲染第 440 帧，`model` 会导出并回读动作模型。确认单帧可用后，按[复现指南](docs/reproduce.md)生成完整 4K 序列。只想看成片可直接下载 MP4。

| 目录 | 内容 |
| --- | --- |
| [src](src) | 机体和场景建模、刚体运动、分镜、Metal 着色器、拟音与混音 |
| [assets](assets) | [15 镜分镜表](assets/shots.csv)、[样片与成片时码映射](assets/frame-map.csv)、剧照索引、声音工程资产 |
| [quality](quality) | 动作约束、肩肘净空、分灯实验、GLB 导出和审片工具 |
| [tools](tools) | 渲染调度和 macOS 4K 编码入口 |
| [validation](validation) | 发布文件校验值、装配检查、画质与音画回读结果 |

## 素材与使用范围

本项目为非官方同人创作，角色与配乐的相关权利归各自权利人。仓库提供重建工程和本片使用的音轨，未附电影片段、参考图集或完整原曲。公开展示不代表对第三方素材的再授权。
