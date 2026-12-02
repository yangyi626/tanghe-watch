# 《守望·永昌》五幕素材来源

- 程序与工程：望秦社 / QIN.EXE contributors；源码许可证见 licenses/SOURCE-MIT.txt。
- 引擎：Godot Engine 4.5.1，MIT；许可及第三方声明随包附在 licenses/。
  来源：https://github.com/godotengine/godot/tree/4.5.1-stable
- 中文字体：Noto Sans CJK SC，SIL Open Font License 1.1；许可随包附在 licenses/。
- 场景图、角色图及关键语音：由本项目通过用户提供的 MiniMax 服务生成。
  图像模型 MiniMax-H3-Image；生成请求与文件指纹保存在源码的 data/yongchang/production/
  以及 assets/yongchang/ 下的 provenance.json。对白近景由角色参考图重新构图。
- 音乐：通过 OpenAI Next 的 Suno 接口生成，suno-v6 / chirp-v6。
  本包 theme.ogg 由同批次候选一 clip_01.m4a 转码；候选二保留在源码中。
  生成方向为古琴、箫、弦乐与少量空气感合成器。生成记录见
  assets/yongchang/music/572fc4129f40/provenance.json。
- 第一幕交符视频：通过 MiniMax-H3 生成；原始 MP4 与来源记录保留在 assets/yongchang/cinematics/，运行 OGV 由该 MP4 转码，配音与音效由游戏单独播放。
- 石材、木材、灰泥：Poly Haven 的 slate_floor_02、wood_planks_grey、plastered_wall_02，CC0。
  https://polyhaven.com/a/slate_floor_02
  https://polyhaven.com/a/wood_planks_grey
  https://polyhaven.com/a/plastered_wall_02
- 雨声、脚步：本项目工具以合成噪声制作；生成源码 tools/yongchang/build_ambience.py。
- 按钮点击声：本项目原创合成木质短音；可用 tools/yongchang/build_ui_audio.py 重建，无外部素材或生成服务调用。
- 兵符碰触声：本项目合成；生成脚本 tools/yongchang/build_tally_audio.py。
- YC-C04 候见老兵使用 MakeHuman 的 hm08 人体、老年男性形变、默认骨架及权重、皮肤、眼睛和眉毛。MakeHuman 系统资产以 CC0 1.0 提供，可改作并随游戏分发。布巾、衣袍、鞋、行囊与背带、布纹、胡须几何及五段表演由本项目制作。人体材料和资产许可见 https://github.com/makehumancommunity/makehuman 和 https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html 。

AI 生成素材的使用仍受相应服务条款约束；源码 MIT 许可不替代第三方素材的条款。
五幕其他角色沿用同一 MakeHuman 人体与绑定体系。各身份的服装、头饰、道具、建筑、植被、场景布置和动作由本项目制作。石木表面采用上述 Poly Haven 贴图，其他程序材质见 tools/yongchang/model_surfaces.py。场景、服饰和对白均有艺术化处理。
