# 向阳驾校 · 别慌，往回打！

在左侧驾驶座练倒库。张教练坐在副驾，王阿姨和小许在后排。先听教练喊一次打方向和回正，再关掉口令，只看车门红条、锥桶和库线，试试能不能停在正中间。横屏游玩，左右外镜和前窗能同时看清；竖屏仍可玩。

![UrhoX 驾驶位实机画面](docs/urhox-evidence/844-drive.png)

## 启动

Windows 已安装 TapTap Maker 本地运行器时，双击 [Play-UrhoX.cmd](Play-UrhoX.cmd)。启动文件读取本机安装记录，使用 UrhoX 直接运行 [scripts/main.lua](scripts/main.lua)。已在 UrhoXRuntime 1.42.5 上验证。也可以在项目目录手动指定窗口或运行器。

```powershell
.\Play-UrhoX.cmd -Width 844 -Height 390
.\Play-UrhoX.cmd -Runtime "D:\UrhoX\UrhoXRuntime.exe"
```

默认打开 1280×720 横屏；手机横屏最小测到 568×320。

点左上角选择直退、右倒或左倒。默认挂倒挡，按住油门起步。整车入库后刹停 0.65 秒即可通过。车身压线时，复盘会标出碰到的那条线。

| 操作 | 键盘 | 触屏或鼠标 |
|---|---|---|
| 给油、制动 | `W`、`S` 或空格 | 按住对应踏板 |
| 左右打方向 | `A`、`D`，松手回正 | 按住左、右箭头 |
| 停稳换挡 | `F` | 点挡位 |
| 看左镜、内镜、右镜 | `1`、`2`、`3` | 点镜子或视角栏 |
| 看教练、回头、看前方 | `4`、`5`、`0` | 点视角栏 |
| 鸣笛 | `H` | 点喇叭 |
| 暂停、重练、结算后换科 | `P` 或 `Esc`、`R`、回车 | 暂停和结算页有对应按钮 |

暂停后可调整座高、三面镜子的俯角、点位口令和声音。练习记录与旧版经营存档分开。要恢复教练模式，将入口中的 `STUDENT_MODE` 设为 `false`。

[游戏策划](docs/Student3D-GDD.md) · [资产清单](docs/Student3D-Assets.md) · [UrhoX 验收及截图](docs/UrhoX-QA.md) · [早期网页样片](demo-3d/README.md)
