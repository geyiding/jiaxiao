# Maker 语音制作清单

## 现状

本地已经生成 143 条中文试听音频，文件在 `assets/audio/coach/`，对话清单在 `docs/voice-lines.json`。清单中的 `output_name` 与游戏资源路径一一对应，Maker 重新生成时请保持文件名，避免 Lua 侧改引用。

角色分配如下。

| 角色 | 音色方向 | 台词数量 | 使用场景 |
| --- | --- | ---: | --- |
| 张教练 | 中年偏老、干燥、语速快、带不耐烦 | 115 | 关键口令、闲聊、压线、换挡、过关 |
| 王阿姨 | 中年女声、紧张、被吓到时提高音调 | 16 | 急刹、按喇叭、转弯、后排吐槽 |
| 小许 | 年轻男声、碎碎念、略怂 | 12 | 回头、按喇叭、刚起步时吐槽 |

## Maker 接入

1. 读取 `docs/voice-lines.json`，共 31 组 143 句。`category` 仅供分组筛选。以 `scripts/student/VoiceLines.lua` 为准，用 `python tests/voice_manifest.py` 可重新导出，需有 `lupa.lua54`。
2. 先试听每个角色的候选音色，再由项目负责人明确确认。确认前不要消耗角色 Voice Slot。
3. 关键口令使用稳定、清晰的发音。`right`、`left`、`straight`、`prepare`、`stop`、`hold`、`wrongL`、`wrongR` 的语速可比普通闲聊快约 20%。
4. 每行单独调用一次 `text_to_dialogue`。先取 `coach_01`、`stop_01`、`brake_01`、`rear_01` 试听。按返回路径取成品，必要时转为 OGG Vorbis 单声道，放入 `assets/audio/coach/<output_name>.ogg`。覆盖同名文件时保留 `.meta`。只新增文件时用 `generate_resource_meta` 生成缺失元数据。
5. 逐条检查空文件、开头静音超过 250 ms、尾部爆音和人名读错。缺失音频仍需保留清单记录。

单条请求示例

```json
{"output_name":"coach_01","language_code":"cmn","stability":0.5,"inputs":[{"character_name":"张教练","text":"我脸上有库线啊？看镜子！"}]}
```

## 运行规则

- 口令优先级高于闲聊，打方向、回正、备刹车、停车和错误方向可以打断普通台词。
- 普通闲聊按场景洗牌，当前一轮未播完不重复同一句。
- 车速为零且超过 6 秒播放 `idle`，超过 15 秒切换到 `rush`。
- 关闭“口令”时停止新的字幕和语音。关闭“声音”只静音音频，字幕仍显示，方便验收台词逻辑。
- 暂停、切后台和重练时停止当前语音，避免声音跨局残留。

## 试听版限制

仓库中的本地试听音频使用 Windows 系统 TTS 合成，仅用于本地体验和流程验收。正式发布建议用 Maker 重新生成人声并重新做许可登记。
