# 拼字龙灯尾声 · 开发文档

> 第四幕守城胜利后插入，玩家操控龙身一节走位，拼出"天下太平"四字，之后进入第五幕。
> 状态：核心逻辑已写入（campaign.gd / dragon_stage.gd / tanghe_world.gd / main.gd），UI 与收尾未完成，见第八节。

---

## 一、设计意图

守城是一个人在黑暗中扛；龙灯是所有人一起，在天亮后拼出那句话。

两件事是同一个主题的两面：你守住你这里，你看不见全局。龙灯的俯视镜头是整个游戏第一次让玩家从高处看见自己是什么的一部分。

帮过的人越多，龙灯的节数越多，字越完整。有缺口无人守的，那一节是暗的，字里有笔画残缺——但龙还是在舞。

---

## 二、流程

```
守城胜利（finish_watch）
    ↓
phase = "dragon_dance"
    ↓
_enter_dragon()         ← 建场景，初始化 TangheDragonStage
    ↓
玩家 WASD 走到目标光圈
    ↓
dragon_stage.status = "arrived"
    ↓
镜头切俯视，显示字形（2.4 秒）
    ↓
dragon_stage.confirm()  ← 切下一个字
    ↓
四字全部完成
    ↓
campaign.advance_dragon() → phase = "result"
    ↓
正常进入第五幕
```

---

## 三、新增文件

| 文件 | 说明 |
|------|------|
| `scripts/world/dragon_stage.gd` | 龙灯逻辑：节数、目标阵型、到位判断、鼓点计时 |

---

## 四、修改文件

### `scripts/core/campaign.gd`

| 改动 | 位置 |
|------|------|
| `state` 新增 `dragon_char: int` 字段 | `_initial_state()` |
| `finish_watch()` 胜利后 phase 改为 `"dragon_dance"`，同时写入 `dragon_char = 0` | `finish_watch()` |
| 新增 `dragon_node_count()` | 计算节数：1 基础 + 每个 gate_supported 加 1，上限 4 |
| 新增 `advance_dragon(char_confirmed)` | 推进字序；四字结束后 phase 改回 `"result"` |
| `restore()` 验证新增 `"dragon_dance"` phase 合法性 | `restore()` |
| phase 合法集合加入 `"dragon_dance"` | `restore()` |

### `scripts/world/tanghe_world.gd`

| 新增函数 | 作用 |
|----------|------|
| `show_dragon(stage_ref)` | 建龙灯场景：每节一个角色 + 竹竿灯笼 |
| `update_dragon_actors(stage_ref)` | 每帧同步各节位置和朝向 |
| `show_dragon_overhead(stage_ref)` | 切俯视镜头，亮起到位节的灯笼 |
| `release_dragon_overhead()` | 恢复镜头，清除俯视灯笼 |
| `show_dragon_complete()` | 四字全部完成后的大全景（待接） |

新增成员变量：`dragon_group`、`dragon_sections`、`dragon_lanterns`、`dragon_overhead_active`

### `scripts/main.gd`

| 改动 | 位置 |
|------|------|
| 新增成员：`dragon_stage`、`dragon_overhead`、`dragon_overhead_clock` | 顶部声明 |
| `_render()` 的 match 块加入 `"dragon_dance"` 分支 | `_render()` |
| 新增 `_enter_dragon()` | 初始化 TangheDragonStage，建场景，启用走动 |
| 新增 `_update_dragon(delta)` | 每帧驱动：推进 dragon_stage，处理俯视切换，驱动字序推进，播鼓点音效 |
| `_process()` 加入 dragon_dance 提前 return | `_process()` |

---

## 五、TangheDragonStage 接口

```gdscript
configure(node_count: int, hero_start: Vector2)   # 初始化
advance(delta, move_input, player_pos)             # 每帧驱动
confirm()                                          # 俯视结束后调用，推进下一字

status: String       # "walking" | "arrived" | "complete"
char_index: int      # 当前字序 0-3
sections: Array      # 各节当前 Vector2 位置
targets: Array       # 各节当前目标 Vector2 位置
drum_signal: bool    # 单帧标志：本帧有鼓点
current_char() -> String   # 当前字 "天"/"下"/"太"/"平"
player_target() -> Vector2 # 玩家节的目标位置
```

---

## 六、节数与跨幕因果

| 条件（来自 campaign.state.flags） | 节数 |
|-----------------------------------|------|
| 无支援 | 1 |
| east_support（第三幕还石或倾听） | +1 |
| wang_fu / wang_returns（第二幕带王福） | +1 |
| imperial_aid（第一幕选 show_edict） | +1 |
| 最多 | 4 |

节数 = `dragon_node_count()` = 1 + 支援门数（上限 4）

四字阵型里最多用 4 节。节数少于 4 时，用前 N 个位置，字形有笔画残缺。

---

## 七、阵型坐标（相对中心 x=0, z=-6，乘以 1.6）

```
天：(-1.5,-1.0) (-0.5,-1.0) (0.5,-1.0) (0.0, 0.5)
下：(-1.2,-0.5) (0.0,-0.5)  (1.2,-0.5) (0.0, 0.9)
太：(0.0,-1.2)  (-1.0, 0.0) (0.0, 0.0) (1.0, 0.5)
平：(-1.2,-0.6) (1.2,-0.6)  (-1.0, 0.5)(1.0, 0.5)
```

---

## 八、待完成

- [ ] `game_interface.gd` — `show_dragon()` / `update_dragon()` UI（目标光圈、当前字提示、节数进度）
- [ ] `_physics_process` 里 dragon 模式下调用 `update_dragon_actors()`
- [ ] `show_dragon_complete()` 接入四字全部完成后的大全景 + 过渡到第五幕文字结果
- [ ] 鼓点音效确认（现用 `sound.cue("bell", -12)`，可换专属鼓声）
- [ ] 存档：`dragon_char` 已写入 state，`restore()` 验证已加；dragon_dance 中途退出重进时 `dragon_stage` 重建即可，不需要额外字段

---

## 九、已知限制

- 龙灯节的视觉现在用现有角色模型（villager/hero）+ 竹竿灯笼，不是真实龙灯造型；后续可替换专属模型
- 俯视镜头用固定坐标，未做自适应缩放（节数少时字小，节数多时字大）
- NPC 节跟随逻辑是简单线性追踪，没有绳子物理
