# 守望·永昌：独立电影体验方向

此工程从 QIN.EXE 的 `shouwang-yongchang` 工作区迁入 `tanghe-watch` 的 **`yongchang-cinematic-desktop` 分支**。保持独立，不合入 `main`，也不与根目录《守望·汤和》的规则、存档和发布包混用。

当前 **`yongchang-modeling-workshop`** 从上述体验分支建立，补齐六组模型更新及制作资料；[制作流程与逐轮打磨](docs/shouwang-yongchang/MODELING_WORKFLOW.md)、[本轮验证](docs/shouwang-yongchang/MODELING_VALIDATION.md)及[同步清单](../../docs/branches/YONGCHANG_MODELING.md)均随分支交付。电影写实品质仍待人工验收。

目标：电影写实的明代场景、真实材质与自然光；第一人称探索，关键段落切电影镜头；电脑下载版优先。**当前仅第一幕南京宫廷样章可玩，现有模型、动作、灯光与语音覆盖仍需打磨，尚未达到该画面目标。** 后四幕数据、模型和制作工具的存在不代表后四幕已完成。

[来源与技术差异](../../docs/branches/YONGCHANG_CINEMATIC.md) · [建模任务与接入约定](docs/shouwang-yongchang/MODELING_HANDOFF.md) · [62 项制作清单](docs/shouwang-yongchang/MODELING_ASSETS.csv) · [素材来源](docs/shouwang-yongchang/ASSET_CREDITS.md)

[第一幕品质样片制作与当前修订](docs/shouwang-yongchang/ACT01_QUALITY_SAMPLE.md)：先打磨雨廊老兵的一段完整体验；当前修订了检视构图和配音结束后的动作衔接，人物精修及完整品质样片仍待完成。

## 运行

使用 Godot **4.5.1 Standard**，无需 .NET、在线生成服务或 API Key。从仓库根目录执行：

```sh
godot --headless --editor --path variants/yongchang-cinematic --import
godot --path variants/yongchang-cinematic
```

也可在 Godot 项目管理器导入此目录的 `project.godot`，按 F5。导入根目录的工程会启动《守望·汤和》，请核对路径。

WASD 移动、鼠标观察、E 互动；Esc 暂停并释放鼠标。跟随界面提示进行逐句对话、追问和决定。已有音乐、环境声、部分角色配音和按钮音效均从本地资源播放。

存档文件为 `user://tanghe_campaign_v1.json`；此工程独立的 Godot 用户目录名为 `tanghe-watch-cinematic`，与根工程及旧 QIN.EXE 样章隔离，不自动读取旧档。

## 验证与制作

从仓库根目录执行，先完成上面的资源导入：

```sh
godot --headless --path variants/yongchang-cinematic --script tests/yongchang/test_story.gd
godot --headless --path variants/yongchang-cinematic --script tests/yongchang/test_act01.gd -- --verify
```

Blender 源文件在 `art-source/yongchang/`，运行模型在 `assets/yongchang/models/`，制作脚本在 `tools/yongchang/`。角色检视场景：`tests/yongchang/veteran_viewer.tscn`。历史验收报告中的 `export/`、`.local/` 证据链接留在原工作区，未随本次迁移公开；本次实测结果以技术对照文档为准。

Windows / Linux 导出使用 `tools/yongchang/build_desktop.py` 与官方 4.5.1 导出模板，例如：

```sh
python3 variants/yongchang-cinematic/tools/yongchang/build_desktop.py --godot /path/to/godot --output /path/to/new-output-directory --platforms windows linux
```

源码需先提交；未提交的本地审阅构建另加 `--candidate`。本次迁移不生成或发布新安装包；仓库原版 release 不包含此工程的新模型。本方案尚未验证 Web 导出。

生成工具仅供制作阶段手动使用；游玩和导出不需要调用它们。凭据使用环境变量且不得提交。MiniMax 工具含原工作区私有记账 CLI 的路径依赖，迁仓后需另行适配方可使用；不应通过直接运行旧脚本重新提交任务。
