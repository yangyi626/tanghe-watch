# 守望 · 汤和

[最新实机录屏：递剑与递旨](docs/videos/palace-handoff-2054dd8.mp4) · [动作接触的前后对照](docs/PALACE-HANDOFF.md)。本段已接入主线，保留实际操作与游戏声音；人物精度和整体品质仍在制作。

> **你守住了什么，你就是什么人。**

望秦社 · 2026 开源游戏开发大赛（OSGJ）· 主题「守望」。Godot 4.5 制作的离线三维互动叙事游戏。

从南京的一道宫门，到宁村所的一夜城墙。走近那些等你的人，听出话里的迟疑，作出选择。你帮过谁，守城时谁就可能在那里回应你。

五幕包含探索、人物交谈、破绽追问、线索与金色选项、还石与倾听、跨幕支援、近战守城与救援、旧物回忆及四种结局。角色、对白、配乐和环境音随项目交付，游玩无需登录、API Key 或网络服务。

[主线实际游玩演示（1 分 41 秒，含游戏声音）](docs/videos/mainline-actions-e844c75.mp4)：宫中追问与交剑、亲手搬还石料、乡亲援手、近战和救援。三段采用同一前史，场景之间有剪接，均从正常通关捕获的存档继续操作。源码 `e844c75`；固定录制帧率不代表实时性能，人物近景与面部表演仍未达到电影级要求。

[![交剑、还石与守城的实际画面](docs/videos/mainline-actions-e844c75.jpg)](docs/videos/mainline-actions-e844c75.mp4)

[倾听乡亲的另一条路线（52 秒）](docs/videos/listening-mainline-e844c75.mp4)显示玩家走访三处并听完对白后，才落实承诺。[录屏目录与证据](docs/videos/README.md)列出各段前史、实际输入、音频和未验范围；先前录像继续保留用于对照。

[主线完善方案：交互、实际战斗与电影化体验](docs/MAINLINE-GAMEPLAY.md)记录整体制作方向。[当前守城实现](docs/MAINLINE-COMBAT.md)已将第四幕改为实际移动、攻击、格挡、闪避、蓄力与救援；此前的关系决定援手是否搬来支撑木。失败可以回到本次守点，成功才进入战后结果。人物演出和电影品质仍在继续制作。

[主线行动与演出](docs/MAINLINE-PRODUCTION.md)：第三幕的承诺需要玩家亲手拿起、搬运并放下石料，或听完三处已有对白后才能推进。第一幕接入目光、追问后的两秒停顿和手中物件落到桌面的演出。守城按兵器、木料与身体区分声音和反馈，战后的挡板损伤与天光可随存档恢复。当前仍使用先前的风格化人物，人物近景和完整面部表演尚未完成。

[视觉返工记录与实际对比](docs/VISUAL-REWORK.md)：旧版功能流程已经接通，但视觉完成度没有达到要求。本轮重做场景材质、宫门建筑、照明、角色呈现、镜头与对话界面，并补充同一风格的配角模型。尚在持续制作，测试通过不表示美术和体验已经验收。

[下载当前主线试玩预览](https://github.com/yangyi626/tanghe-watch/releases/tag/preview-20261201-mainline-action)：Windows/Web 包、人物资产与上述实际录像，构建固定为 `e844c75`。当前 Web 的移动、声音、暂停、刷新恢复和还石已通过实际操作检查；Windows 使用 Wine 无头验证，真机与目标 GPU 仍需实测。[运行与验证说明](docs/MAINLINE-PREVIEW.md)分别记录交付范围。

上一轮[视觉返工预览](https://github.com/yangyi626/tanghe-watch/releases/tag/preview-20261201-visual-rework)固定为 `23a1bd4`，继续保留 Windows/Web 包与七模型资产用于对照。

旧版 [v1.0.0-rc.1](https://github.com/yangyi626/tanghe-watch/releases/tag/v1.0.0-rc.1) 的 Windows/Web 包、模型包和录像保留用于版本对照；该包不包含本轮视觉返工。旧版运行方法和验证范围见 [交付记录](docs/RELEASE.md)。

![宫门对话的实际返工对比](docs/screenshots/rework/palace-comparison.jpg)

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
| 战斗攻击 / 蓄力 | 鼠标左键或 U；按住 R 后松开蓄力攻击 |
| 战斗格挡 / 闪避 | 鼠标右键或 F；空格闪避 |
| 接回伤者 | 靠近伤者，按住 E |
| 还石、倾听乡亲 | 根据第三幕任务走近目标，按住 E 拿放石料或听完对白；搬运时移动速度降低 |

每幕都有可直接推进的主线入口，不必找齐线索才能通关。对话中可以回看上一句或继续探索，听过的话与决定留在行记。菜单提供音量、减少镜头晃动和宽容战斗设置。窗口失焦自动暂停。退出交战后，下次从该守点开始，此前的故事选择保留。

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
godot --headless --path . --script tests/combat.gd
godot --headless --path . --script tests/community.gd
godot --headless --path . --script tests/presentation.gd
node --test tests/web_storage.test.mjs
godot --headless --path . --quit-after 30
```

检查包括冻结原件、JSON、模型/动画/音频、支援 SPEC、81 条选择路线、四结局、真实文件读写/备份/坏档恢复，以及实际场景中的移动、接近触发、攻防、救援、还石、暂停和演出跳过。Godot 的导入命令可能在脚本报错时仍返回 0，需要同时检查日志中的 `SCRIPT ERROR` / `ERROR:`。GitHub Actions 模板保存在 `docs/ci/verify.yml.example`，尚未启用远程工作流。无头检查不播放音频；音画与输入另在实际运行包中验证。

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
