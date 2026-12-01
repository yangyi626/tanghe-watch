# 素材生成接入

本方向只在 `shouwang-yongchang` 开发，不合入 `main`。生成素材用于开发期制作；游戏运行时优先读取固定文件。

## 当前可执行范围

- 已完成 OpenAI Next Suno 的一次主题曲生成，服务返回的两首候选均已下载：[试听与文件记录](../../assets/yongchang/music/572fc4129f40/README.md)。
- 参数按用户提供的接口约定：`suno-v6`、`input_type: "10"`、`mv: "chirp-v6"`。`Authorization: Bearer <key>` 已通过本次真实提交及查询验证。
- MiniMax 官方图片指南已读取，当前示例为 `MiniMax-H3-Image`，接口 `https://api.minimax.cn/v1/images/generations`。图片、视频和新角色配音的调用尚未实现或发生；不要沿用旧文档猜测模型。
- MiniMax 视频 V2 的模型、价格与任务边界已核对，见[视频制作与成本](MINIMAX_VIDEO.md)。用户强调视频昂贵、先读文档；本轮没有提交视频任务。
- 请求为主菜单纯器乐，实际听感、无人声要求与循环点仍待试听确认；两首候选尚未接入游戏。原始 M4A 保留，Godot 原生播放前需转为工程支持的音频格式。

## 本次任务与传输

2026-12-01（北京时间），任务 `task_QFELGVRvI6n68wpEfUg5KSAJFfMJHAKe` 返回 `SUCCESS`，全部两条音轨已下载。任务记录保存在本地忽略目录 `.local/ai-jobs/main-theme-001-curl.json`，来源清单随音频保存。

本环境的 Python urllib 提交与音频下载均遇到 HTTP 403；标准 curl 请求成功。脚本默认使用 curl 完成 API 请求和音频下载，也保留 `--http-client urllib`。API 密钥通过 stdin 交给 curl，媒体下载不携带 API 鉴权，来源清单不保存密钥或签名 URL。

## 密钥

调用脚本从环境变量 `OPENAI_NEXT_API_KEY` 读取 Suno 服务密钥。MiniMax 使用独立的 `MINIMAX_API_KEY`，不能把两个服务的 Key 混用。

不要把密钥填写在脚本、提示词、命令行参数或提交到 Git 的文件中。`.env`、`.env.local` 与 `.local/` 已忽略；脚本不自动加载 `.env`，使用时须由本机环境注入变量。

## 单次生成与恢复

先查看请求，不联网、不创建计费任务：

```bash
python3 tools/yongchang/suno_music.py submit \
  --prompt-file data/yongchang/prompts/main_theme.txt --dry-run
```

配置好环境变量后，提交一次：

```bash
python3 tools/yongchang/suno_music.py submit \
  --prompt-file data/yongchang/prompts/main_theme.txt \
  --job .local/ai-jobs/main-theme-001-curl.json
```

返回 `task_id` 后，继续查询原任务，每次查询间隔 10 秒，成功后下载全部片段：

```bash
python3 tools/yongchang/suno_music.py fetch \
  --job .local/ai-jobs/main-theme-001-curl.json --wait
```

音频写到 `assets/yongchang/music/<任务指纹>/`。根据 URL 或 MIME 保存为 m4a、mp3 等格式；生成后需试听确定使用哪一首。旁边的 `provenance.json` 记录提示词、模型、任务 ID、文件指纹及时间，不保存 API Key 或带签名的音频 URL。

脚本不自动重试提交。同一个 job 文件已存在时拒绝再次提交；网络中断或提交结果未知时，先到服务商核对是否已产生任务，不能删除记录后盲目重发。查询或下载中断后，重新执行 `fetch` 即可；已下载且指纹一致的完整任务直接复用本地文件。

离线验证（模拟服务响应，不生成计费任务）：

```bash
python3 -m unittest discover -s tools/yongchang -p 'test_*.py' -v
```

## 首幕素材顺序

1. 主菜单纯器乐：一次请求，保留服务返回的全部片段，试听后选用。
2. 南京宫廷与侧廊概念图：先统一空间、材质和人物比例；概念图不能替代可行走的 3D 场景。
3. 汤和与朱元璋角色设定、兵符与棋子特写：先核实历史边界与来源，再生成候选素材。
4. 关键对白配音：待首幕台词稳定后制作，避免反复重生成。
5. 视频：待镜头和演出确定后制作短片，优先用于转场，保留字幕跳过入口。

首幕灰盒应先验证交互闭环；素材不能代替对探索、对话、决定及存档的实现。未来想象的具体视觉语言仍是待细化事项。
