# 守望·汤和 项目约定

- 改动玩法前先读 `docs/守望·汤和_游戏设计定稿.md`。设计稿是用户提供的定稿，保持原样，不要修改；实现决策记录在 `docs/DEVELOPMENT.md` 等独立文档中。
- 引擎：Godot 4.5 / GDScript。剧情数据放 `data/acts/`，叙事规则放 `scripts/core/`，3D 呈现放 `scripts/world/`，界面放 `scripts/ui/`。
- 存档只用独立的 `tanghe_campaign_v1` 命名空间（`user://tanghe_campaign_v1.json`），不读写其他项目的存档。
- 交付前跑：`godot --headless --editor --path . --import` 然后 `godot --headless --path . --script tests/run.gd`。原型能跑不等于完成验收。
- 复用代码与素材在 `docs/ASSETS.md` 里署名并保留原许可。不提交凭据、本地存档、导出二进制或私有证据。
