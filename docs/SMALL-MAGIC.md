# Small Magic 战斗能力分支

用户要求在独立分支引入 Small Magic 的代码与战斗能力。分支为 `feat/small-magic-combat`，起点为 TangHe `61a8d4d`。

## 源码来源与许可

`third_party/small-magic/` 是 https://git.patch.gg/blendi/small-magic.git 的 `v2.2.1` 原始 Git 跟踪文件快照，提交 `5a8fc4bbdfa75313a2bbb36ab4ffc66a2df4c1a7`。原文件保持逐字节不变，224 个文件的 SHA-256、字节大小和 Git tree 写在 [来源清单](../third_party/small-magic.SOURCE.json)。

游戏代码采用 [MIT](../third_party/small-magic/LICENSE)，版权属于 Patch；three-avbd 及其依赖保留原 MIT 声明与第三方 notices。快照中的三首 Kevin MacLeod 音乐采用 CC BY 4.0，五个 Kenney 脚步音为 CC0，原许可与署名均保留在 `public/LICENSES/` 和 `public/CREDITS.md`。详见 [上游许可说明](../third_party/small-magic/LICENCE-NOTES.md)。

正式版的 Mixamo 巫师/动作和 Sonniss 录音不在上游 Git 中，本次也未另行获取。原 [缺失素材说明](../third_party/small-magic/MISSING_ASSETS.md) 保持不变；当前快照可运行沙盒，不能据此声称已获得完整正式版双人对战资产。

```sh
python3 tools/verify_small_magic.py
node tools/combat_reference.mjs install
node tools/combat_reference.mjs build
node tools/combat_reference.mjs serve
```

浏览器打开 `http://127.0.0.1:5550/`。安装按上游锁文件在快照目录内独立进行，构建和 node_modules 不进入 Git。Godot 通过 `.gdignore` 跳过参考项目，正式游戏不依赖 Node、Three.js 或联网。

## 接到 Godot 的路径

| 上游实现 | 要学的能力 | 本分支落点 |
| --- | --- | --- |
| `src/blast.js` | 蓄力、释放、命中、恢复有完整时间顺序；命中短暂放慢 | `scripts/presentation/combat_beat.gd`，局部时钟与一次性命中事件 |
| `src/fx.js` | 有上限的粒子池、不同寿命的火星/碎屑/烟 | `scripts/presentation/impact_effects.gd`，MultiMesh 批次与固定容量 |
| `src/duel.js` | 碰撞/防御先决定结果，再发动作、音效与 UI | 独立练习场的石墙/木盾目标与同一次命中反馈 |
| `src/sound.js` | 声音分起音、冲击、余韵，并按强度变化 | 练习场复用本作离线音效，后续可扩展空间分层 |
| `src/ruin.js`、`src/physics/` | 击中后环境留下变化，可重置 | 练习场的局部预制碎块；原 WebGPU 建筑物理仍在浏览器参考里，尚未移植 |

移植实验通过 `godot --path . scenes/combat_lab.tscn` 单独打开。按住空格或鼠标左键蓄力，松开发射；数字 1/2 切换石墙与木盾，R 重置。它验证可复用的反馈组件，不改变正式五幕的剧情、三门支援和存档规则。

完整上游场景使用 Three.js/WebGL，自有建筑破坏另需 WebGPU；Godot 不能直接执行这些 JavaScript 模块。本分支同时保留可运行原版和原生实验，不把参考代码入库等同于整套物理/战斗系统已经移植。

## 本轮验证

- 224 个上游文件与指纹清单相符，原版按锁文件安装、构建通过。独立浏览器入口与未修改的沙盒在 Chromium 实际启动，取得了下面的原版画面；本机使用上游的 `capture/noruin/nosound` 参数，因此未计为完整对战、音频或 WebGPU 建筑破坏验收。缺失巫师的原 404/提示保留。
- Godot 原生练习场由普通键盘 InputEvent 完成蓄力、松开、石墙命中和木盾命中，并取得实际软件渲染画面。16 项检查验证了只结算一次、取消蓄力、局部时钟恢复、粒子池上限、持续损伤、重置及暂停时取消输入。
- 正式五幕原有 1924 项规则/存档/场景断言（81 条路线）、193 项内容检查及 12 项 Web 存储断言通过。原设计、SPEC 和冻结章节保持原样。

```sh
godot --headless --editor --path . --import
godot --headless --path . --script tests/combat_capability.gd
godot --headless --path . --script tests/run.gd
```

![本仓库内原版 Small Magic 的实际浏览器参考画面](screenshots/combat-lab/upstream-reference.png)

![Godot 战斗练习场](screenshots/combat-lab/ready.png)

![实际按键命中后留下的缺口和碎屑](screenshots/combat-lab/stone-impact.png)

当前 Godot 实验是能力起点：固定目标、程序化碎屑和局部命中时序。自由瞄准、完整近战动作、敌人 AI、原版建筑刚体求解及正式第四幕接线仍待逐步开发。截图与自动检查不代表艺术完成度或目标硬件性能已经验收。
