# 素材与代码来源

游戏离线运行。以下资产已随源码接入，不需要玩家登录 Tripo 或提供 API Key。

| 资产 | 来源 / 版本 | 使用位置 |
| --- | --- | --- |
| 汤和原始模型 `assets/models/tanghe.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a23146-3f7e-7dc7-8168-5843eec2d669` | 原始角色参考；游戏使用下列带骨骼版本 |
| 汤和 `tanghe_rig.glb` | 同一模型的绑定任务 `01a2314e-55a5-7235-b2e5-5a1afc8de566`，Mixamo 命名骨骼 | 玩家角色与守城 |
| 汤和行走 / 待机 / 坐姿 | Tripo 原生预设 `preset:biped:walk`、`preset:biped:idle`、`preset:biped:sit`；重定向任务 `01a2316d-b978-7496-95e0-3ec0f592d992`、`01a2316e-edf5-7eea-93a7-3f1e23ecf13c`、`01a231a3-baf8-73d1-b5c6-7443079252fd` | 已按骨骼名合入角色 GLB，移除水平根运动，由实际移动输入驱动 |
| 朱元璋 `emperor.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a23153-4df1-7b67-b94b-78122ad0f945` | 召见、故人来访 |
| 王福 `veteran.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a23169-28d7-7f17-b651-4a5ad43e567a` | 官道、第三幕桥梁、南门支援 |
| 宦官 `eunuch.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a231ca-f43e-76ea-8773-b196125a4068`，约 1.6 万三角面，2K PBR | 宫门宦官、来使的服饰变体 |
| 老婆婆 `grandmother.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a231d0-a491-745a-a5f4-4dac036a26c8`，2K PBR | 老井边背柴的老人 |
| 村民 `villager.glb` | Tripo Studio HD `v3.1-20260211`，任务 `01a231d5-f4af-7baf-91de-0494c9ecdfdf`，2K PBR | 村民、农人和士兵基础体；头盔、甲片为本作几何变体，少年使用缩放版本 |
| `assets/materials/` | `tools/make_materials.py` 固定种子 1387 原创生成石材、木纹、灰泥、瓦面及接触阴影贴图 | 建筑与人物落地；原创纹理适用 MIT |
| TangHe Story Serif | [Noto Serif SC](https://github.com/notofonts/noto-cjk/tree/main/Serif) Regular 的字符子集；以 `tools/subset_story_font.py` 制作并更名 | 标题、章名、人物姓名与建筑匾额；[SIL OFL 1.1](../assets/fonts/NotoSerifCJK-OFL.txt) |
| 建筑、服饰变体、道具、植被、船只、水面和箭矢 | 本项目的 `character.gd`、`geometry.gd`、`tanghe_world.gd` 原创程序化资产 | 五幕场景与条件人物 |
| `assets/battle/coast.png`、`impact.png`、`dawn.png` | 本项目三维场景渲染，含同一组已登记模型；由 `tools/render_battle.gd` 复现 | 守城静帧与 Tween。它们是三维渲染静帧，不冒称另一次在线图片生成 |
| `assets/audio/` 中配乐和音效（不含 `voices/`） | `tools/synthesize_audio.py` 与 `tools/synthesize_combat_audio.py` 原创合成，固定种子与音高；无外部录音采样 | 宫廷低弦、笛声主题、战鼓、风浪、脚步、衣料；钢刃碰撞、挥刀、身体受击、木料受损和石料落地分别播放 |
| `assets/audio/voices/` 中 157 段中文对白 | Microsoft Edge read-aloud，由 `edge-tts` 7.4.2 生成；文本、声音、语速、音高、时长和 SHA-256 见 `manifest.json`，制作方法见 `tools/synthesize_voice.py` | 每段按实际说话者与原文身份查找；准备好的 OGG 随源码和包交付，无运行时服务请求。属于文字转语音，不冒称真人演员表演 |
| Noto Sans CJK SC 字体 | [Noto CJK](https://github.com/notofonts/noto-cjk)，原文件未修改 | 随包中文；[SIL OFL 1.1](../assets/fonts/NotoSansCJK-OFL.txt) |
| 网格、材质、碰撞等基础辅助函数的模式 | [QIN.EXE](https://github.com/yangyi626/QIN.EXE)，`palace_world.gd`；分支组织参考 `rain_audience_core.gd` | 保留[原 MIT 声明](licenses/QIN-EXE-MIT.txt)，叙事核心独立实现 |
| 攻防时序、命中反馈与有界碎屑池的参考 | [Small Magic](https://git.patch.gg/blendi/small-magic) v2.2.1，© 2026 Patch | 原码保存在 `feat/small-magic-combat` 分支；Godot 粒子实现进入主线，保留[MIT 声明](licenses/Small-Magic-MIT.txt) |
| 拼字龙灯（龙头、龙身、龙尾）与宁村所城门楼 | 本项目 `dragon_lantern.gd`、`gate_tower.gd` 原创程序化几何，按 `docs/MODELING-BRIEF.md` 第 1、2 项的尺寸搭建；是美术 `.glb` 交付前的替身 | 第四幕尾声龙灯与城门楼；美术交付后可替换 |
| 守城刀、挡板、木箱、刀的余迹与战斗姿态 | 本项目 `gate_stage.gd`、`pose_driver.gd`、`character.gd` | 基于已交付汤和骨骼做本地叠加姿态和手部锚定；来敌复用同一骨骼，外加独立头盔、面巾与护具轮廓。未重新提交生成任务 |

## 生成提示与处理

汤和：年长、短灰须、深蓝明代交领军服与克制的甲片、黑色便帽、完整成人比例、独立人物、A 姿态、低多边形叙事游戏风格，排除清代辫发和西式奇幻装备。

朱元璋：早明皇帝、短须、黑色折角帽、赭金衣饰、自然站姿、完整人物、与汤和一致的哑光低多边形风格，排除清式服饰与欧式奇幻风格。生成结果为带护肩的风格化形象，不宣称是严格服饰复原。

王福：五十余岁的中国老兵、疲惫温和的脸、朴素灰褐交领衣、绑腿与草鞋、手持家书、肩背微垂、完整低多边形角色，无豪华铠甲或场景底座。

原始交付包含 Godot 4.5 不支持的 meshopt 压缩和量化扩展。本项目解码同一交付文件，保留纹理、模型和骨骼；未为导入问题重新生成模型。`tools/normalize_glb.mjs` 与 `attach_motions.mjs` 记录处理方法，文件指纹见 `data/model_manifest.json`。开发期 Smart Mesh 请求被权限拒绝，未产生交付任务，未当成成功资产。

## 许可边界

本项目原创代码、程序化资产与合成音频使用根目录 [MIT](../LICENSE)。QIN.EXE 的原声明和字体的 OFL 随包保留。Tripo 生成模型的使用适用账号与服务条款（[Tripo 官网](https://www.tripo3d.ai/)）；本仓库不把服务生成资产自动改称 MIT，也不以代码许可替代其适用条款。所有生成内容为本作委托创建，未导入公共图库或他人工作区的模型。

上述原创合成音频指本项目用数学信号制作的配乐和音效。中文对白由外部语音服务生成，其适用条款与代码许可分开；不将这些服务输出自动声明为 MIT。[edge-tts](https://github.com/rany2/edge-tts) 仅为制作工具依赖，未随游戏打包它的运行代码。

无素材任务授权 URL、OAuth 回调、上传签名、密钥或私有操作记录进入仓库。原始任务、失败记录和未公开的原始交付由作者私有开发账本保留。

视觉返工中的三个人物分别强调宦官的窄黑帽与酒红衣、老婆婆的灰发与背柴轮廓、青年村民的灰蓝粗布衣与自然成人比例。均为本作独立委托生成；沿用同一解码流程，无在线游玩依赖。专门少年模型请求被并发额度拒绝，恢复结果仅为 `admitting`、执行未确认，没有算作已交付资产或重新提交。

额外尝试为朱元璋绑定骨骼的原记录在 2026-12-01 重新查询时已为 `expire`，没有模型交付；保留此前的拒绝记录，不把它算成已交付骨骼。当前演出使用原有模型、本地头部/手臂变形和结尾髋膝姿态，尚未具备完整面部或手指表演。
