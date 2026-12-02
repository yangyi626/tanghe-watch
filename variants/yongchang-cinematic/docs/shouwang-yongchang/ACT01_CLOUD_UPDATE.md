# 第一幕人物与演出同步

本次成果上传至 `tanghe-watch` 的独立分支 `yongchang-modeling-workshop`，工程位于 `variants/yongchang-cinematic/`。不合入 `main`，不向 `main` 发 PR。沿用《守望·永昌》五幕、第一人称探索及关键固定剧情用视频呈现的既定方案；与根工程的剧本、技术区别见 [方向说明](../../../../docs/branches/YONGCHANG_CINEMATIC.md)。

## 同步内容

- 汤和 YC-C01、皇帝 YC-C03、老兵 YC-C04、侍者 YC-C05：分别调整脸型、年龄皮肤与胡须，上传可编辑 `.blend`、运行 `.glb` 及各自贴图；保留骨架与 NLA 动作。制作方法见 [MODELING_WORKFLOW.md](MODELING_WORKFLOW.md)，结构与文件指纹见 [MODELING_ACT01_SNAPSHOT.json](MODELING_ACT01_SNAPSHOT.json)。
- 第一幕接入独立视频播放器、字幕与语音提示，支持暂停、跳过及影片缺失或提前结束时转实时演出；同步皇帝配音、兵符音效、人物近景、光照、字幕和输入修订。
- 同步录制、帧捕获、分脸及素材管理工具，以及必要的导出资源清单；本次不重新生成付费素材、不制作下载包，不上传本地录屏与缓存。

## 视频的实际状态

| 镜头 | 当前素材与游戏行为 |
| --- | --- |
| V01 入宫 | 生成任务失败（1026），无成片；使用实时演出。费用未核实，不能计为已确认扣费。 |
| V02 交符 | 成片 1344×768、12.25 秒；原始 MP4 与运行 OGV 已上传，在交符路线播放，游戏另行叠加语音和音效。 |
| V03 请命 | 未提交生成；使用实时演出。 |

配置中保留 V01、V03 的预期影片路径；路径缺失会走实时演出，不代表本次遗漏上传。历史累计提交两次、成功一条，不等同于两条已扣费。视频预算沿用用户最新授权：全作最多八条实际扣费、每条最多十五秒、768P；本次没有新增生成任务。方案与历史授权见 [ACT01_VIDEO_PLAN.md](ACT01_VIDEO_PLAN.md)。

## 上传前验证

本轮两个工程均完成 Godot 4.5.1 导入，随后完成以下检查：

| 检查 | 结果及范围 |
| --- | --- |
| 根工程回归 | 1924 通过、0 失败，81 条完整选择路线。 |
| 独立方向剧情 | 104 项、0 失败。 |
| 第一幕场景 | 150 项、0 失败；headless 模式跳过依赖窗口的鼠标捕获项。 |
| 视频播放器 | Xvfb 窗口模式真实解码，12 项、0 失败，覆盖暂停、跳过及返回实时演出等行为；音频驱动为 Dummy，不能代替听音验收。 |
| 模型结构审计 | 60 个模型、370 个关联文件，0 错误；面数、骨骼、动作与哈希见快照。 |
| 上传文件 | 导出清单列举资源均存在，凭据扫描与 `git diff --check` 通过。 |

验证日志留在各工程 `.local/upload-act01-20261203/`，不提交本地证据。结构审计与程序测试不代表画面验收；人物皮肤、头发、服装及实时演出仍低于电影写实目标，五幕整体尚未完成实机验收。

## 运行与复验

在 `variants/yongchang-cinematic/` 作为项目根运行 Godot 4.5.1，第一幕入口为 `scenes/yongchang/act01.tscn`。先执行 `godot --headless --editor --path . --import`，再执行 `godot --headless --path . --script tests/yongchang/test_story.gd` 和 `godot --headless --path . --script tests/yongchang/test_act01.gd -- --verify`。第一幕测试必须带 `--verify` 隔离存档。

播放器测试需要约一秒的动态 Theora 测试片，用来验证影片先于演出时间轴结束时的处理；不能用十二秒的正式成片替代该测试输入。可在工程根生成本地测试片，再在窗口环境复验（Linux 无显示器时用 Xvfb）：

```bash
mkdir -p .local
ffmpeg -f lavfi -i testsrc2=size=128x72:rate=12 -t 1 -an -c:v libtheora -y .local/player-test-motion.ogv
xvfb-run -a godot --path . --rendering-method gl_compatibility --audio-driver Dummy --script tests/yongchang/test_cinematic.gd -- --fixture=res://.local/player-test-motion.ogv
```
