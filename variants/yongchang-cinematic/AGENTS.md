# 《守望·永昌》独立电影体验方向

- 此子工程随 `yongchang-cinematic-desktop` 独立分支迁入。禁止合入 `main`，不自动创建 PR、合并、部署或发布。
- 保留根工程《守望·汤和》及其定稿原文；本方向的五幕依据与差异见 `../../docs/branches/YONGCHANG_CINEMATIC.md`。不要把两个版本的场景、规则或完成度混为一谈。
- Godot 4.5.1 Standard / GDScript。迁移阶段保留源工程 `scripts/yongchang/`、`scenes/yongchang/`、`data/yongchang/` 布局；在此目录作为项目根运行。父目录 `variants/.gdignore` 隔离根工程的资源扫描。
- 存档仅用 `user://tanghe_campaign_v1.json`；自定义用户目录为 `tanghe-watch-cinematic`，不读写根工程或 QIN.EXE 旧存档，不做自动迁档。
- 运行前先导入；交付前运行本目录的 `tests/yongchang/test_story.gd`、`tests/yongchang/test_act01.gd -- --verify`，后者必须带测试存档隔离参数，并按根约定验证根工程。日志放仓库 `.local/`，不提交缓存、存档、导出二进制、凭据或私有证据。
- 画面目标为电影写实、自然光、真实材质；第一人称探索及关键电影镜头。程序检查通过不能代替画面、音轨、人物动作和真人试玩验收。
- 本次迁移不授权新付费生成。恢复制作任务须先核对原始任务状态，避免重复消费。既有图片/音乐/语音离线播放；视频额度沿用用户上限，不能因迁仓重新计数。
