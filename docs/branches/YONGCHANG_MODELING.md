# 《守望·永昌》建模制作与同步分支

本分支 **`yongchang-modeling-workshop`** 从独立体验分支 `yongchang-cinematic-desktop` 的 `e256fcdbad1f2ab492f92cfa031f1fbc245b7792` 创建，用于交付当前模型、可编辑源文件和逐轮改进方法。长期独立，**不合并到 `main`，不向 `main` 发 PR**。根目录《守望·汤和》保留原状。

## 从哪里看

- [制作方法、五幕用途、实测规格及验收步骤](../../variants/yongchang-cinematic/docs/shouwang-yongchang/MODELING_WORKFLOW.md)
- [首次同步的历史文件指纹、面数、贴图尺寸、骨骼与动作清单](../../variants/yongchang-cinematic/docs/shouwang-yongchang/MODELING_SNAPSHOT.json)
- [第一幕人物修订后的模型审计快照](../../variants/yongchang-cinematic/docs/shouwang-yongchang/MODELING_ACT01_SNAPSHOT.json)
- [第一幕人物、视频演出及本次云端同步说明](../../variants/yongchang-cinematic/docs/shouwang-yongchang/ACT01_CLOUD_UPDATE.md)
- [本轮同步与验证结果](../../variants/yongchang-cinematic/docs/shouwang-yongchang/MODELING_VALIDATION.md)
- [可编辑 Blender 源文件](../../variants/yongchang-cinematic/art-source/yongchang/)
- [运行模型](../../variants/yongchang-cinematic/assets/yongchang/models/)
- [与仓库原有技术和剧本的区别](YONGCHANG_CINEMATIC.md)

## 2026-12-02 同步结果

核对源制作工作区与体验分支后，上一批模型已存在，本次只同步遗漏更新：

| 更新 | 运行文件与制作文件 | 展示用途 |
| --- | --- | --- |
| YC-C06 百姓男性 | `.glb`、`.blend` | 第四幕 `TakeHand` 牵手接应 |
| YC-C07 百姓女性 | `.glb`、`.blend` | 第四幕 `ReachBelow` 向下接应 |
| YC-C08 守军 | `.glb`、`.blend` | 第四幕 `BraceDoor` 顶门 |
| YC-C09 等待者／伤者 | `.glb`、`.blend` | 第四幕 `ReachAbove` 向上求援 |
| YC-A17 西侧缺口 | `.gltf`、`.bin`、`.blend` | 可独立驱动的 `StoneBasket` |
| YC-A18 门洞缺口 | `.gltf`、`.bin`、`.blend` | 可独立驱动的 `GateBar` |

同步了相应 Blender 制作脚本、第四幕动作／道具接入及已有后续幕回归脚本；场景脚本也包含源版本的灯光与远景树调整。其他模型、材质和源文件与制作工作区逐文件 SHA-256 对照，三目录共 348 文件一致；一致的文件不重复修改。未覆盖体验分支的存档隔离、焦点修复或构建配置。没有改写五幕剧情，没有调用付费生成服务。

现有 60 个运行模型文件包含变体，不能解释为 62 项任务全部验收。角色基于 MakeHuman 人体和骨架，在 Blender 中制作衣物、形变、角色差异和动作；建筑道具主要由 Blender 参数化几何制作，导入 Godot 4.5.1。模型仍有明显简化感，电影写实目标尚未通过整体美术验收。

此分支提供源码工程与模型制作资料；不发布新的 Windows 包。启动时导入 `variants/yongchang-cinematic/project.godot`，详见[运行说明](../../variants/yongchang-cinematic/README.md)。
