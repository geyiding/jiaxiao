# 学员试驾 · UrhoX 本地验收

2026-12-20，Windows，UrhoXRuntime 1.42.5，Direct3D 11。使用原项目的 [main.lua](../scripts/main.lua) 和本机运行器，独立桌面静默截图。[启动与操作](../README.md)

## 已验证

- `Play-UrhoX.cmd -Smoke` 从项目中文路径启动，432×828 跑完 60 帧。报告列出 4 台相机、23 个 CustomGeometry 和 8 个 Text3D。初次脚本未等待图形进程，修正后重测通过。
- [360×667](urhox-evidence/360-pass.json) 和 [390×844](urhox-evidence/390-pass.json) 的原生交互测试各 35/35 通过。通过输入适配层注入按键与触点，检查双指转向加油、换挡、视角、切后台、暂停、口令关闭、设置读回、三项通关、过界、重练和成绩读回。测试使用单独存档。
- [镜面与失败脚本](urhox-evidence/390-fail.json) 的 19 项断言通过。修正镜壳隐藏后玻璃仍挡住人物、回头时驾驶座头枕挡脸、复盘红线被车尾遮住等问题。独立复核查看了 16 张双屏画面。
- [音频开启测试](urhox-evidence/audio.json) 初始化 44.1 kHz 立体声，35/35 通过。未做真人听感验收。
- Lua 5.4 逻辑测试覆盖三科各四档口令反应延迟、8 条边界、斜向碰线、加减速和禁止带速换挡。UI 静态检查扫描 10 个 Lua 文件，0 项严重问题，0 项警告。

| 画面 | 360×667 | 390×844 |
|---|---|---|
| 驾驶 | [前窗与三镜](urhox-evidence/360-drive.png) | [前窗与三镜](urhox-evidence/390-drive.png) |
| 观察 | [内镜](urhox-evidence/360-center.png) · [右倒](urhox-evidence/360-right.png) | [内镜](urhox-evidence/390-center.png) · [右倒](urhox-evidence/390-right.png) |
| 乘员 | [副驾](urhox-evidence/360-coach.png) · [回头](urhox-evidence/360-rear.png) | [副驾](urhox-evidence/390-coach.png) · [回头](urhox-evidence/390-rear.png) |
| 暂停 | [调镜和选课](urhox-evidence/360-pause.png) | [调镜和选课](urhox-evidence/390-pause.png) |
| 复盘 | [通过](urhox-evidence/360-pass.png) · [压线](urhox-evidence/360-fail.png) | [通过](urhox-evidence/390-pass.png) · [压线](urhox-evidence/390-fail.png) |

[1280×720 横屏实机图](urhox-evidence/1280-drive.png)。截图仅重新压缩 PNG，保留原始尺寸。

## 横屏优先（2026-12-21 复核）

- `screen_orientation` 切为 `landscape`；`Play-UrhoX.ps1` 默认 1280×720；`tests/validate-student.ps1` 默认 844×390。
- 交互测试 35/35 在 844×390、1280×720、1301×585、390×844、360×667 五个尺寸下全部通过（Linux 无头软渲染）。
- 驾驶 HUD 的宽屏布局阈值由固定 `w>=900` 改为按宽高比 `w/h>=1.25`：16:9 横屏（844×390、667×375、568×320）都进入宽屏布局——对话条居中、挡位盘右移让开对话条、踏板与方向键分居两侧。
- 568×320 与 844×390 下暂停菜单和结算面板均完整可见（截图 [844 暂停](urhox-evidence/844-pause.png) · [568 暂停](urhox-evidence/568-pause.png) · [568 结算](urhox-evidence/568-pass.png) · [844 驾驶](urhox-evidence/844-drive.png)）。
- 竖屏 390×844 / 360×667 画面与改动前一致（宽屏判定未命中）。

## 镜面改为真实车身部件（2026-12-21 复核）

- 旧实现把左右外镜当成屏幕上的 2D HUD 贴片（固定在画面左右两侧，随车移动却不随视点变化），不符合汽车常识。
- 现在左右外镜与内镜都是挂在车身上的真实 3D 部件：外镜位于车门前角 A 柱根部外侧（车体局部 x=±1.0 m、y=1.05 m、z=2.15 m），玻璃朝驾驶员，带连接车身的支臂；内镜挂在风挡上部中央。
- 正视时三面镜子都在应在的位置真实可见；点选镜面后相机朝该镜转头并放大镜面，离开恢复。点击热区按镜面在屏幕上的实际投影计算；竖屏下若某外镜不在视野内则只保留视角栏入口。
- 截图：[正视三镜](urhox-evidence/mirrors/front-real.png) · [左镜聚焦](urhox-evidence/mirrors/left-focus.png) · [内镜聚焦](urhox-evidence/mirrors/middle-focus.png) · [右镜聚焦](urhox-evidence/mirrors/right-focus.png)。
- 验证：交互测试 35/35（844×390、1280×720、1301×585、390×844、360×667 全部通过），视图脚本 `tests/student_views.lua` 25/25 通过。

## 失败与限制

- 原教练模式 `tests/test_logic.lua` 有 4 项失败，涉及急加油后制动、指点、代操作和高速手刹。隔离运行原提交 `67b660e` 也为 38 通过、相同 4 项失败。旧版渲染桩测试 5/5 通过。
- GitHub 工作区缺少 Maker 本地绑定和引擎类型声明。Maker 托管预览不可用，Lua LSP 报未定义的引擎全局变量等诊断。采用本地运行器直接验证，启动日志仍报告 `themis_x64.dll` 缺失、映射表不可用、未登录存档目录回退。所列运行报告的 Lua、资源、引擎错误汇总均为 0。
- 角色使用旧立绘和三维座位、身体，近看有接缝。镜框按屏幕适配，镜面用随车相机和近似俯仰补偿。尚无实车光学校准、真人试驾、手机真机多点触控或长时间性能数据。未远程构建或发布。

## 复现

本机安装有 Maker 运行器、配套 Python 以及 `minigame-ui-spec` 静默桌面脚本。在项目根目录执行以下命令，输出放在 `.tmp/urhox/`。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/validate-student.ps1 -Case pass -Width 360 -Height 667
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/validate-student.ps1 -Case fail
& "$HOME/.taptap-maker/lua-lsp-venv/Scripts/python.exe" -c "from lupa.lua54 import LuaRuntime;LuaRuntime().execute('dofile([[tests/student_practice.lua]])')"
```
