# 候见老兵 YC-C04 · G1 样板美术验收

**2026-12-01，修订版通过 G1 样板复验。** 下列签发针对 Blender 源文件 SHA-256 `918434625070205c20a70c6b0d01863f0d5ca2d3edad64f8f9888b55a35ebd8e`、运行 GLB `96492a9d9a8ff57a97d37f12974c33a7e2e69b5e06cfe35e4653824571d38d16`。首轮受审包另存于下文。

| 复验项目 | 观察与证据 |
| --- | --- |
| 抓带 | 3.125 秒动作的掌指侧、袖侧可读出抬手、合指、提带和回落。手与背带三角面相交由 38/75 帧降至 0/75 帧，第 34 帧五指末节到带面的最小距离依次为 4.35、2.11、1.68、2.81、1.43 mm。[双机位](../../export/yongchang-model-production/review/grip-dual.mp4) · [逐帧测量](../../export/yongchang-model-production/review/veteran-grip.csv) |
| 袖形、嘴角 | 屈肘时袖口边缘与手腕可分辨。张闭口及低头序列中可见两侧嘴角，首轮唇缘硬刺已消除。[动作对照](../../export/yongchang-model-production/review/grip-phases.jpg) |
| 全身与行囊 | 正式雨廊八向及低后位能辨认后腰行囊、背带和全身轮廓。已补走、坐和起身动作。[雨廊](../../export/yongchang-model-production/review/corridor-recheck.jpg) · [步态与坐起](../../export/yongchang-model-production/review/gait.jpg) |

几何相交统计覆盖左手与背带。全场碰撞、连续 LOD 过渡和目标硬件性能列入整体验收。

## 首轮记录

**2026-12-01，首轮判定退修。** 按建模交接书 G1，在第一幕 Godot 雨廊正式灯光下检查了全身、近脸、侧背和提紧行囊动作。老兵的站姿、后腰行囊位置和背带大致走向可以保留。抓带、袖形和胡须须修改，复验通过后再以此样板制作其余角色。[交接书](MODELING_HANDOFF.md) · [动作图板](../../export/yongchang-veteran-g1/art-review/action.jpg) · [雨廊八向与距离图板](../../export/yongchang-veteran-g1/art-review/corridor.jpg)

## 受审版本

| 文件 | SHA-256 |
| --- | --- |
| YC-C04-veteran-G1-model-kit.zip | `cd02c46fe6b9cebf54fcb12a4f163c3c9dbd6ff49860b9bf83295f75702bbe9a` |
| YC-C04-veteran.glb | `524790fb00a27b7649182ac649ab3b57e174f80c7982e00cf6ae4505464fe0db` |

已比对压缩包内外的 Blender 源模型、运行 GLB 和录屏，同名文件分别逐字节相同。原片为 Linux 软件渲染实录，960 × 540，无声。补拍使用同一 GLB、正式场景和定点相机。下文的秒数是原片时间，帧号是 Blender 源动作帧号。Godot 中 `Tighten` 片长 3.125 秒，补拍定位按源帧号除以 24。[受审模型包](../../export/yongchang-veteran-g1/YC-C04-veteran-G1-model-kit.zip) · [原始实录](../../export/yongchang-veteran-g1/review/realtime.mp4) · [技术记录](VETERAN_G1.md)

## 退修与复验条件

| 项目 | 定位与观察 | 下版达到什么才通过 |
| --- | --- | --- |
| 左手抓带 | `Tighten` 第 13–31、47–65 帧，左手三角面与背带相交，共 38/75 帧。第 34 帧没有测出相交，但从掌指侧看，手指平搭在带面上，无名指和小指末节距带最近分别为 37.16、58.87 mm，提紧瞬间看不出手在承重。 | 在正式雨廊从掌指侧和袖侧连续播放起手、扣带、提紧、松开。能看出指腹扣住带边、背带随手受力、松手后回落。逐帧复查两个相交区间并扫完全段，两侧均无可见穿出。 |
| 肩肘和袖口 | 原片 00:27，抬臂时从肩到肘鼓成一团，袖口挡住掌带交界，从袖侧尤其明显。 | 用同一机位比对起手、屈肘最大和松手三刻。屈肘内侧可见布料折叠，外侧仍能读出臂形，袖口边缘清晰，能看到手握住背带。 |
| 胡须和嘴角 | 原片 00:18，说话时上唇和下颌出现离散的深色硬刺，嘴角轮廓被遮，开合难读。 | 在正式对话距离连续播放 `Speak`，对照同一台词近景的张嘴、闭嘴帧。两侧嘴角和开合轮廓清楚，须缘连续，转头时无明显闪烁。 |

[抓带峰值掌指侧](../../export/yongchang-veteran-g1/art-review/originals/grip-peak.png) · [峰值袖侧](../../export/yongchang-veteran-g1/art-review/originals/grip-side.png) · [00:27 袖形原帧](../../export/yongchang-veteran-g1/art-review/originals/27.png) · [00:18 对话原帧](../../export/yongchang-veteran-g1/art-review/originals/18.png)

几何检查在 Blender 4.0.2 中单独播放 `Tighten`，静音 NLA 轨。将变形后的手和背带放到世界坐标，取三个顶点均由左手骨组权重主导的手部三角面，与带面逐帧求交。拇指 24 帧、食指 33 帧、中指 1 帧有交叉，各指帧段有重合。掌部、无名指、小指未检出。CSV 的相交数按手部三角面去重，末节距离取对应骨组顶点到带面的最小无符号距离。两项指标都不能给出穿出深度，须结合动作画面判断。[75 帧数据](../../export/yongchang-veteran-g1/art-review/grip.csv) · [Blender 检测脚本](../../export/yongchang-veteran-g1/art-review/grip_check.py) · [Godot 补拍脚本](../../export/yongchang-veteran-g1/art-review/review_shots.gd)

## 本版可保留与待验项目

- 正式雨廊每隔 45° 检查一个方向，八向可辨全身站姿。低后位及背侧可见后腰行囊和背带走向。两条离宫反应都能恢复 `Wait`。下一版沿用这些机位和动作衔接作对照。[八向、低后位及距离图板](../../export/yongchang-veteran-g1/art-review/corridor.jpg) · [行囊挂点](../../export/yongchang-veteran-g1/art-review/originals/rear-pack.png)
- R03 两张角色图用于对照老兵的疲态、衣料层次和行囊轮廓。明初服制及其结构依据仍待补。[R03 电影构图](../../assets/yongchang/visuals/veteran_cinematic.png) · [R03 人物方向](../../assets/yongchang/visuals/veteran.png)
- 已检查 1.6、3.0、5.0 m 三个定点画面，5.0 m 画面受廊柱遮挡。连续 LOD 切换需换无遮挡路径复验。现有导入报告中胡须在各距离保留原始几何。[5.0 m 原图](../../export/yongchang-veteran-g1/art-review/originals/lod-5.0.png) · [各表面 LOD](VETERAN_G1.md)
- 原片的行走段是玩家走近老兵。老兵自身行走、歇坐与坐姿衣摆仍待制作和验收，全面碰撞、Windows 实机和目标独显 1080p60 仍待验证。此次签发限于表中所列版本的 G1 样板。五幕及其余 P0 资产仍在制作范围内。[制作清单](MODELING_ASSETS.csv)
