# v1.0.0-rc.1 交付记录

2026-12-01，五幕离线三维叙事开发候选版。游戏源码固定为 [`69e8addd3badf00a616d4f694b633541770f3689`](https://github.com/yangyi626/tanghe-watch/tree/69e8addd3badf00a616d4f694b633541770f3689)，其后的交付文档提交不改变候选版游戏代码或模型。

## 下载与运行

[GitHub Release](https://github.com/yangyi626/tanghe-watch/releases/tag/v1.0.0-rc.1) 提供以下文件：

| 文件 | 内容与用法 |
| --- | --- |
| [TangheWatch-windows.zip](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-windows.zip) | 解压后运行 `TangheWatch.exe`；字体、模型、配乐随包内置 |
| [TangheWatch-web.zip](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-web.zip) | 解压后在该目录运行 `python3 -m http.server 8000`，用桌面浏览器打开 `http://localhost:8000`；需键鼠 |
| [TangheWatch-3D-assets.zip](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-3D-assets.zip) | 汤和、朱元璋、王福 GLB、纹理、模型指纹及来源；汤和骨骼 GLB 内含行走、待机、坐姿 |
| [TangheWatch-actual-playthrough.mp4](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-actual-playthrough.mp4) | 4 分 37.75 秒连续实际输入通关，含游戏声音，使用加速阅读；录制源码为 `ca0f108` |
| [TangheWatch-final-tableau.mp4](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/TangheWatch-final-tableau.mp4) | 后续坐姿与结尾构图的独立短片；没有拼入上面的连续录像 |
| [acceptance.json](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/acceptance.json) | 源码、平台、实际输入和未测范围的验收摘要 |
| [manifest.json](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/manifest.json) / [SHA256SUMS.txt](https://github.com/yangyi626/tanghe-watch/releases/download/v1.0.0-rc.1/SHA256SUMS.txt) | 引擎版本、源码身份、导出文件及下载文件的 SHA-256 |

Web 单线程导出不需跨域隔离头。请通过 HTTP/HTTPS 打开，直接双击 HTML 无法加载游戏。玩法与存档位置见 [README](../README.md)。

模型也已直接提交到 [`assets/models/`](../assets/models/)，不依赖临时下载地址。生成模型适用 Tripo 的账号与服务条款；代码的 MIT 许可不自动覆盖生成模型，详见 [素材来源](ASSETS.md)。

## 本版已交付

- 新档到五幕结束的探索、交谈、追问、线索、选择、三门守城、旧物回忆与四种结局。
- SPEC 的分门支援、旧档迁移及前史对应的人物、对白和回忆。
- 三个 Tripo 人物身份、汤和骨骼动画、五幕程序化场景、镜头、战场静帧、原创合成配乐与音效。
- 行记、暂停、音量、减少晃动、失焦恢复、原子存档、备份与 Web 同步检查点。

## 验证与范围

| 范围 | 结果与限制 |
| --- | --- |
| 干净源码 | Godot 4.5.1 导入通过；1924 项规则/存档/场景断言，81 条选择路线；187 项内容检查；12 项 Web 存储断言通过 |
| 原件保留 | 设计定稿、SPEC、第一/二/四/五幕 JSON 的冻结指纹保持一致 |
| 本地实际输入 | 从新档经键鼠 InputEvent 完成隐藏路线和失守路线；没有传送或直接修改战役状态；后续场景另行复核 |
| Web 实际运行 | 真实新档走过前三幕、刷新后恢复对话；第四/五幕使用原捕获检查点分段续测到隐藏结局，音频有输出、无控制台错误；不同源码和分段不能证明同一最终源码连续通关 |
| Windows | 最终 EXE 在隔离 Wine 中启动并接受移动输入；物理 Windows 尚未验收 |
| 下载文件 | 三个 ZIP 完整性及文件指纹通过，并绑定游戏源码；导出成功不等于目标硬件性能验收 |

软件 Web 渲染约 3～5 FPS，不能据此推断目标 GPU 性能。部分短测试退出时有 GLES3 纹理释放告警，Wine 另有初始引导和 Unicode 告警。早期浏览器存档失败、测试驱动计时及导航失败记录均保留，没有当成通过。

发布后仍需完成物理 Windows 与目标 GPU 检查、独立陌生玩家 20～30 分钟节奏测试及历史/地方文化复核。当前 OAuth 缺少 `workflow` 权限，已交付 [CI 模板](ci/verify.yml.example)，尚无远程 CI 通过记录。本作面向桌面键鼠，未制作触屏虚拟摇杆或全程配音。

## 实际画面

宫门对话与村落议事画面来自同轮较早构建的真实浏览器路线；城墙结果与隐藏结局反映后续场景更新。以下为实际渲染截图。

![宫门对话](screenshots/palace.png)

![宁村所议事](screenshots/village.png)

![天亮后的城墙与支援结果](screenshots/watch.png)

![故人相坐的隐藏结局](screenshots/reunion.png)
