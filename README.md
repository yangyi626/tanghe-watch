# 守望 · 汤和

> **当前分支：`yongchang-modeling-workshop`（独立建模交付，禁止合入 `main`）。**
> 新迁入的《守望·永昌》位于 [`variants/yongchang-cinematic/`](variants/yongchang-cinematic/README.md)，使用 Godot 4.5.1，当前是**第一幕样章**，电影写实为制作目标，尚未完成画面验收。
> 启动新方向请用 `godot --path variants/yongchang-cinematic`，或在编辑器导入该目录下的 `project.godot`。运行前需先导入资源，完整命令见子工程说明。
> [建模制作方法、同步清单与逐轮验收](docs/branches/YONGCHANG_MODELING.md) · [体验分支来源与技术对照](docs/branches/YONGCHANG_CINEMATIC.md)。下方的五幕介绍、下载链接和根目录启动命令属于仓库原有《守望·汤和》，不代表本分支新方向的完成度或下载包。

> **你守住了什么，你就是什么人。**

望秦社 · 2026 开源游戏开发大赛（OSGJ）· 主题「守望」。Godot 4.5 制作的离线三维互动叙事游戏。

从南京的一道宫门，到宁村所的一夜城墙。走近那些等你的人，听出话里的迟疑，作出选择。你帮过谁，守城时谁就可能在那里回应你。

五幕包含探索、人物交谈、破绽追问、线索与金色选项、跨幕支援、长按守城、旧物回忆及四种结局。角色、配乐、环境音和战场静帧随项目交付，游玩无需登录、API Key 或网络服务。

下载 [v1.0.0-rc.1 开发候选版](https://github.com/yangyi626/tanghe-watch/releases/tag/v1.0.0-rc.1)：[Windows 试玩包](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-windows.zip)、[Web 试玩包](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-web.zip)、[独立 3D 资产包](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-3D-assets.zip)。运行方法、录像和验证范围见 [候选版交付记录](docs/RELEASE.md)。

![汤和与朱元璋的宫门对话](docs/screenshots/palace.png)

## 启动

使用 [Godot 4.5.1 Standard](https://godotengine.org/download/archive/4.5.1-stable/)（无需 .NET）。导入 `project.godot`，按 **F5**，或运行：

```sh
godot --editor --path .
godot --path .
```

| 操作 | 按键 |
| --- | --- |
| 行走 | WASD 或方向键 |
| 转动镜头 | 鼠标右键拖动 |
| 初次交互 | 走近自动触发 |
| 再次交谈、重看旧物 | E |
| 显示整句话、继续阅读 | Enter |
| 选择 | 点击按钮或数字 1 / 2 / 3 |
| 追问 | 点击金色追问按钮 |
| 返回未完成的主对话 | Tab 或“回到对话”按钮 |
| 行记 | J |
| 暂停、返回探索 | Esc |
| 第四幕守住 | 按住空格或鼠标左键；松开后进度回落 |

每幕都有可直接推进的主线入口，不必找齐线索才能通关。对话中可以回看上一句或继续探索，听过的话与决定留在行记。菜单提供音量及减少镜头晃动设置。窗口失焦自动暂停。

桌面进度保存在 Godot 用户目录的 `tanghe_campaign_v1.json`，完整写入后替换，另保留 `.bak`。Web 同时使用同名独立浏览器存储，同步写入并读回校验后才显示已保存，Godot 文件存档作为附加恢复来源。坏档优先尝试备份，不覆盖其他游戏存档；开始新故事前需要确认。开发测试使用 `TANGHE_SAVE_PATH` 或独立 `XDG_DATA_HOME`。

## 五幕与因果

| 幕 | 场景 | 这一刻在守什么 |
| --- | --- | --- |
| 一 | 皇宫廊道 | 情义、性命与选择去处的勇气 |
| 二 | 官道营地 | 一个老兵与他的家 |
| 三 | 宁村所井边 | 已被辜负过的信任 |
| 四 | 城墙三处缺口 | 那些回头望着你的人 |
| 五 | 庙中回望 | 一路留下的旧物与最后一句话 |

倾听百姓只增加东门支援；南门由王福的去向决定，北门由皇帝的援军决定。更多人回应不等于抹去代价。具体 SPEC 解释见 [实现记录](docs/IMPLEMENTATION.md)。

设计单局目标为 20～30 分钟；可跳过阅读、选择探索多少。最终时长因阅读和探索习惯不同，自动化通关与陌生玩家实测分别记录。

## 开发与检查

```sh
python3 tools/verify_content.py
godot --headless --editor --path . --import
godot --headless --path . --script tests/run.gd
godot --headless --path . --quit-after 30
```

检查包括冻结原件、JSON、模型/动画/音频、支援 SPEC、81 条选择路线、四结局、真实文件读写/备份/坏档恢复，以及实际场景中的移动、接近触发与长按结算。相同检查的 GitHub Actions 模板保存在 `docs/ci/verify.yml.example`；当前 GitHub OAuth 凭据缺少 `workflow` 权限，尚未启用远程工作流。无头检查不播放音频；音画与输入另在实际运行包中验证。

```text
scenes/             Godot 启动场景
scripts/core/       唯一叙事规则与补充文本解析
scripts/autoload/   当前战役、原子存档与恢复
scripts/world/      模块建筑、人物、移动、镜头、条件支援
scripts/ui/         对话、选择、行记、设置与守城反馈
scripts/presentation/ 原创音画播放

data/acts/          原五幕配置（1/2/4/5 保持上游原件）
data/story.json     完整补充对白、条件回应、回忆与结果演出
assets/             模型、字体、配乐、音效和战场静帧
tests/              规则、存档与场景验证
tools/              构建、素材预处理与原始音频/静帧制作方法
```

## 导出与试玩包

安装匹配的 Godot 4.5.1 导出模板后：

```sh
python3 tools/export_game.py
```

生成 `export/TangheWatch-web.zip`、`export/TangheWatch-windows.zip` 和 `export/manifest.json`。Windows 包解压后运行 `TangheWatch.exe`；Web 包应通过 HTTP/HTTPS 打开，例如在 `export/web/` 运行 `python3 -m http.server 8000`。Web 采用 Compatibility 渲染和单线程，不需跨域隔离头。

源码、导出成功、浏览器验证与 Windows 真机验证是不同范围；具体交付和未测范围见 [实现记录](docs/IMPLEMENTATION.md)。当前主要操作面向桌面键鼠，未实现触屏虚拟摇杆。

## 设计、历史与素材

- [游戏设计定稿](docs/守望·汤和_游戏设计定稿.md)：用户原文不变。
- [开发理解与完成路线](docs/DEVELOPMENT.md)：本版制作依据。
- [支援规则 SPEC](docs/SPEC-all-neighbors-fix.md)：原件不变。
- [历史与虚构](docs/HISTORY.md)：明初背景、庙中回望框架及史料入口。
- [素材与许可](docs/ASSETS.md)：Tripo 模型、实际动画、程序化美术、原创合成音频、字体和 QIN.EXE 署名。

原创代码使用 [MIT](LICENSE)。字体、QIN.EXE 引用和生成模型分别遵守其适用许可与条款。
