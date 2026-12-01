# SPEC：修复 `all_neighbors` 与"没有完美结局"的矛盾

**仓库**：https://github.com/yangyi626/tanghe-watch  
**涉及文件**：`data/acts/03_ningcun.json`、`scripts/core/campaign.gd`  
**优先级**：P1（影响核心主题表达）

---

## 问题

设计稿明确写道：

> 天亮了，倭寇退了。没有完美的结局——**这就是守望的真实重量。**

但第三幕金色选项 `listen`（"带我去听他们说"）目前设置了 `"all_neighbors": true` flag，`campaign.gd` 中的 `gate_supported()` 遇到这个 flag 时让**三个缺口全部有援手**：

```gdscript
func gate_supported(gate: String) -> bool:
    var flags: Dictionary = state["flags"]
    if flags.get("all_neighbors", false):
        return true   # ← 三门全部 supported，玩家守住自己那门后无任何 overrun
```

这意味着选了金色选项的玩家，第四幕三门全有人，没有任何遗憾，直接触发隐藏结局条件（如果同时满足其他条件），与主题冲突。

---

## 目标

金色选项 `listen` 应该带来**更多人响应**，而不是**消除所有损失**。调整后的行为：

- `listen` 让东门额外获得支援（在已有 `east_support` 的基础上，`listen` 本身也能覆盖东门）
- 南门和北门的支援仍由第二幕（`wang_fu`）和第一幕（`imperial_aid`）决定
- 任何玩家路线下，始终有至少一个缺口没有外来援手——玩家自己守的那个除外

这样：
- 选了 `listen` + 第二幕带王福 + 第一幕出示圣旨 → 东门和南门有援手，北门没有（除非玩家守北门）
- 选了 `listen` + 其他选项均为普通 → 只有东门有援手，其他两门没有
- `all_neighbors` 这个逻辑路径可以完全移除

---

## 修改方案

### 1. `data/acts/03_ningcun.json`

将 `listen` 选项的 flags 从：

```json
"flags": { "all_neighbors": true }
```

改为：

```json
"flags": { "east_support": true, "community_trust": true }
```

`community_trust` 是新 flag，暂时仅用于结果文案区分，不影响守城计算。`east_support` 已有定义，第三幕选 `return_stones` 也会给这个 flag——两者都能让东门有援手，但路径不同（一个是"还石头"，一个是"听民意"）。

`listen` 的 `result` 文字也要同步调整，不能再说"每个缺口旁边都有人主动守"，改为符合实际效果的表述：

```
汤和亲自去每家每户，三天后百姓主动来修墙。
修墙晚了三天，但东门那边，有更多人愿意站出来。
```

### 2. `scripts/core/campaign.gd`

移除 `gate_supported()` 中的 `all_neighbors` 分支：

```gdscript
# 删除这段
func gate_supported(gate: String) -> bool:
    var flags: Dictionary = state["flags"]
    if flags.get("all_neighbors", false):   # ← 删除
        return true                          # ← 删除
    match gate:
        ...
```

改后：

```gdscript
func gate_supported(gate: String) -> bool:
    var flags: Dictionary = state["flags"]
    match gate:
        "east":  return flags.get("east_support", false)
        "south": return flags.get("wang_fu", false) or flags.get("wang_returns", false)
        "north": return flags.get("imperial_aid", false)
    return false
```

---

## 验收标准

以下路线的第四幕结果必须符合预期：

| 第一幕 | 第二幕 | 第三幕 | 玩家守 | 东门 | 南门 | 北门 |
|---|---|---|---|---|---|---|
| 任意 | 任意 | `listen` | east | held | overrun | overrun |
| 任意 | `bring_along` | `listen` | east | held | supported | overrun |
| `show_edict` | `bring_along` | `listen` | south | supported | held | overrun |
| `show_edict` | `bring_along` | `listen` | north | supported | supported | held |
| 任意 | 任意 | `promise_later` | south | overrun | held | overrun |

**关键**：最后一行（`show_edict` + `bring_along` + `listen` + 守北门）是唯一一条"全部有援手"的路线，但北门是玩家自己守的，没有 overrun——这符合设计稿的意图：付出最多的玩家得到最好的结果，但"守住了"和"没有遗憾"不是同一件事。

---

## 测试

修改 `tests/run.gd`，补充以下断言：

1. `listen` 路线 + 守 east → south 和 north 均为 overrun
2. `listen` + `wang_fu` + 守 east → south 为 supported，north 为 overrun
3. `all_neighbors` flag 不再影响任何结果（可以不出现在任何测试路线里）

---

## 注意事项

- 不要修改设计稿原件 `docs/守望·汤和_游戏设计定稿.md`
- 不要改动第一、二、四、五幕的 JSON 数据
- 修改后用 `python3` 验证 JSON 合法，用 `godot --headless --path . --script tests/run.gd` 跑测试，全过再推送
- 推送到 `yangyi626/tanghe-watch` main 分支
