# 主线行动与演出

本轮把第三幕的决定落实为玩家行动，并让第一幕的递物、追问停顿和第四幕攻防使用同一套人物、镜头与声音。主线从新游戏可以通过正常键鼠操作走到四种结局；当前仍是制作中的叙事动作游戏，电影级人物精度和完整面部表演没有完成。

2026-12-02 继续改进了[宫中递剑／递旨](PALACE-HANDOFF.md)：双腕跟随托举目标，物件先落稳再松手，镜头交代手部接触与人物反应；暂停、跳过及结果恢复保持同一件物品。

## 玩家实际经历什么

- 第三幕选择还石后，玩家走到军中石料旁，按住 E 拿起，再以较慢速度搬回老人面前并放下。石料由手部锚点携带，原位置消失，送还处留下实物。只点击承诺不能推进，也不能提前获得石头纪念物。
- 选择倾听后，玩家分别走到老人、井边刻字和陈大面前。按住 E 会播放已有对应对白并显示字幕，话未说完不能完成这一步；放开或离开可以中断。完成三处之后才进入结果。它继续只增加东门支援，不改变南门与北门的条件。
- 第一幕人物看向汤和腰间的剑，追问先由汤和说出并显示他的字幕，再经历两秒停顿，最后才显示和播放回答。暂停恢复保留当前演出字幕，跳过后显示已经揭示的回答。交剑或出示圣旨有手部姿态和实际物件落桌；说话者与镜头相对应，选择只结算一次。
- 第二幕以递物、弯身回应或告别承接选择。人物仍使用已有模型与本地姿态，不宣称有完整面部表演。
- 第四幕保留实际攻防、闪避、蓄力和救援。部分敌人会绕向挡板，玩家照顾伤者时需要留意侧面。已建立的关系会带来搬木支撑和近处接应；兵器、木料和身体的命中使用不同声音与反馈。成功后的挡板生命和天光可以随存档恢复。
- 157 段对白、六种新增动作音效随源码交付；播放不需要在线服务。说话时降低音乐，关键沉默收住音乐与环境声，配音结束后停止说话姿态。

## 检查与证据

规则检查与实际输入分别执行。规则覆盖 81 条选择路线、支援条件、四结局、存档迁移、动作未完成不能推进、演出暂停/跳过，以及战后恢复。`tests/playthrough.gd` 从独立新档通过键盘/鼠标输入走完整主线，读状态只用于观察和寻路，没有位置、伤害或剧情快捷命令。

```sh
godot --headless --editor --path . --import
godot --headless --path . --script tests/run.gd
godot --headless --path . --script tests/combat.gd
godot --headless --path . --script tests/community.gd
godot --headless --path . --script tests/presentation.gd
python3 tools/verify_content.py
node --test tests/web_storage.test.mjs

TANGHE_ROUTE=hidden godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
TANGHE_ROUTE=lights godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
TANGHE_ROUTE=retire godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
TANGHE_ROUTE=loss TANGHE_PROVE_FAILURE=1 TANGHE_CHECK_PAUSE=1 godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
TANGHE_ROUTE=supported godot --headless --path . --fixed-fps 60 --script tests/playthrough.gd
```

Godot 导入可能在脚本加载失败时仍返回 0，因此还检查日志中的脚本错误；失败尝试保留，不能仅凭命令退出码宣布成功。无头流程会记录配音请求，但不播放音频，不能证明声画效果或实时帧率。

2026-12-01 本轮最终源码检查：2329 项主规则断言、81 条选择路线、29 项战斗检查、15 项行动检查、21 项演出检查、985 项内容检查与 12 项浏览器存储断言通过。另从新档通过正常输入完成隐藏、灯火、身退、孤城及援手对照五条流程，没有缺失的已知人物对白。孤城流程实际经历不操作失败、保留前史重试与交战暂停。这些是源码和无头输入证据，声画和目标硬件另验。

实际缩放窗口还检查了对话与追问按钮的位置。文本换行后，容器的最小高度会延后更新；本轮修复面板保留旧高度、把追问推到屏幕外的问题，在容器排布完成后恢复预设高度。录制驱动等待排布，检查按钮位于窗口内，并将输入转换为实际窗口坐标；无头窗口使用本地视口 InputEvent，仍通过正常界面处理，不调用剧情快捷方法。

语音清单保留容器时长与 `startTime`。Godot 的 Vorbis 时长使用末尾时间戳，包内检查将非零起始时间计入；使用 `python3 tools/synthesize_voice.py --refresh-timing` 可离线核对已有音频，保持音频字节与生成身份不变。

第一批 [真实输入守城录像](videos/guard-combat-e4a52e4.mp4) 对应源码 `e4a52e4`，不包含本轮新增的配音与行动演出。新的实际声画录像和对应包将按独立版本交付，不用旧视频代替新改动的验收。

本轮 [宫门实机片段](videos/palace-mainline-e844c75.mp4) 为 49 秒，包含实际游戏声音；源码 `e844c75`，使用正常通关捕获的检查点继续操作。两次追问确实触发，第一处静默为 48 个录制帧，即 2 秒，9 段语音完成播放；交剑选择为 B，与还石和守城示例采用相同前史。部分对白跳过，当前人物与面部精度仍未达到电影级。版本和文件指纹见 [录像证据](videos/palace-mainline-e844c75.json)。

同一前史的[主线演示](videos/mainline-actions-e844c75.mp4)已将宫门、还石和守城三个原生片段剪接交付，约 1 分 41 秒。可看到亲手归还石料后获得东门援手，交战时乡亲搬来木板、玩家接回伤者，再进入战后结果。各段从未经改写的真实通关存档继续，场景之间的剪接和范围见[证据文件](videos/mainline-actions-e844c75.json)。

[倾听片段](videos/listening-mainline-e844c75.mp4)独立展示第三幕另一条选择，约 52 秒；走访三处、对白和结果均来自正常操作。其四段声轨有实际录音匹配证据，播放结束事件只有两条，缺失事件仍显式保留在[记录](videos/listening-mainline-e844c75.json)中。

## 仍需完成

人物近脸、眼神、手指与服装结构仍需精修，当前头部与手臂变形只承担初步动作。三处守点的空间与机关需要继续区分；陌生玩家的 20～30 分钟体验、目标显卡性能和 Windows 真机尚未完成验收。软件录制采用固定输出帧率，不能作为目标平台实时性能结论。
