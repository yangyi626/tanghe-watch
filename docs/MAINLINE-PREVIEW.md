# 主线交互与战斗试玩预览

本轮把第三幕的帮助接进第四幕的实际守城。归还石料需要亲手搬运，倾听需要走访并听完对白；乡亲随后会在交战时搬来木板。玩家仍需移动、攻击、格挡、闪避、蓄力并接回伤者，胜利后看见各处缺口的后果，失败可保留前史重试。

[下载试玩预览](https://github.com/yangyi626/tanghe-watch/releases/tag/preview-20261201-mainline-action) · [主线实际游玩演示](videos/mainline-actions-e844c75.mp4) · [倾听路线](videos/listening-mainline-e844c75.mp4)

[![宫中交剑、归还石料和守城](videos/mainline-actions-e844c75.jpg)](videos/mainline-actions-e844c75.mp4)

## 下载与运行

| 文件 | 内容与运行方法 |
| --- | --- |
| [TangheWatch-windows.zip](https://github.com/yangyi626/tanghe-watch/releases/download/preview-20261201-mainline-action/TangheWatch-windows.zip) | 解压后运行 `TangheWatch.exe` |
| [TangheWatch-web.zip](https://github.com/yangyi626/tanghe-watch/releases/download/preview-20261201-mainline-action/TangheWatch-web.zip) | 解压后在该目录运行 `python3 -m http.server 8000`，用桌面浏览器打开 `http://localhost:8000` |
| [TangheWatch-3D-assets.zip](https://github.com/yangyi626/tanghe-watch/releases/download/preview-20261201-mainline-action/TangheWatch-3D-assets.zip) | 人物模型、纹理、动画与来源说明 |

构建固定为游戏源码 [`e844c75`](https://github.com/yangyi626/tanghe-watch/commit/e844c75)，引擎为 Godot 4.5.1。发布标签包含之后的录像文档提交 `87661ad`；游戏代码、对白、模型与构建相同。旧版预览、原始生成资产和此前录像继续保留用于版本对照。

WASD 行走，右键拖动探索镜头，Enter 继续阅读，J 打开行记，Esc 暂停。战斗用左键或 U 攻击，右键或 F 格挡，空格闪避，按住 R 再松开蓄力；第三幕行动和救援均按现场提示靠近后按住 E。对白与动作声音随包内置，完整操作说明见 [README](../README.md#启动)。

## 本轮效果与证据

宫中追问由汤和先说出问题，再经历两秒静默与皇帝的回答；交剑或出示圣旨有实际手部姿态和物件落桌。第三幕选择还石后，点击承诺不会立即获得纪念物；必须拿起、搬回并放下，才能得到回应。倾听三处也须实际完成，仍只增加东门支援；王福和皇帝援兵保留各自条件。

约 1 分 41 秒的主线录像采用“被动交剑、继续赶路、归还石料、亲守东门”的同一前史，剪接宫门、还石和交战三个原生片段。52 秒的倾听录像另用“出示圣旨、带王福同行、倾听乡亲”的路线。各段从正常新档通关捕获的原始存档继续，全部操作经过正常键鼠处理，保留游戏声音；具体输入、剪接、播放结束事件与指纹见 [录屏目录](videos/README.md)。

| 验证范围 | 结果 |
| --- | --- |
| 源码 | 必需导入、2329 项主断言、81 条选择路线、29 项战斗、15 项行动、21 项演出、985 项内容与 12 项存储检查通过 |
| 新档实际输入 | 五条流程覆盖四结局及援手对照，六处追问均触发；失败、重试与暂停有实际执行记录 |
| 当前 Web 包 | 16 项移动、对话、声音、暂停、刷新恢复、拿起与放回石料检查通过；第一幕从新档开始，第三幕由原捕获存档继续 |
| 当前 Windows EXE | 隔离 Wine 无头环境通过四结局与 330 项包内资源检查，Web 包也通过 330 项资源检查 |
| 文件交付 | ZIP、视频解码与文件指纹核对；随发布提供 acceptance.json、manifest.json 与 SHA256SUMS.txt |

此前的 Web 超时尝试仍记录为失败，成功的顺序重试没有改写其结果。倾听声轨确认录入四段对白，播放结束事件只有两条，缺失事件仍保留。

## 继续制作的部分

人物近脸、手指、服装精度和完整面部表演尚未达到电影级要求。守点空间和演出还需要持续精修，独立陌生玩家的 20～30 分钟节奏与美术体验尚未验收。

录制采用软件渲染和固定输出 24 FPS，不能用来判断实时性能。Windows 真机、目标 GPU/声音，以及当前 Web 版本一次不中断的完整通关还需要实测。
