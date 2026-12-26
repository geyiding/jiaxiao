# 向阳驾校通用 UI

五张透明原图共 112 个控件。文件名与切图对应，便于在游戏内查找。原图保留在本目录。每个名字只出现一次。

| 原图 | 数量 | 用途 |
|---|---:|---|
| school_buttons.png | 24 | 长按钮、圆钮、方钮、页签 |
| school_panels.png | 12 | 弹窗、内容底板、标题牌 |
| school_icons.png | 36 | 操作、声音、奖励、计时等图标 |
| school_widgets.png | 24 | 进度、开关、选择、装饰 |
| school_driving.png | 16 | 对白、警告、成绩单和驾校奖品 |

## 接入与复用

切图坐标保存在 `frames.json`，原点在左上角，宽高以像素计。`size` 是运行时图集内的最长边上限。导出的单张透明 PNG 保留原始切片尺寸。游戏运行时只加载 `assets/image/ui/school_kit.png` 这张合并图集，不会逐张加载素材。

运行时通过 `scripts/student/SchoolUI.lua` 绘制，命名坐标由 `scripts/student/SchoolAtlas.lua` 提供。按钮支持按下、松开、禁用和移出取消。面板按九宫格拉伸，长按钮与对白框保留两端和气泡尖角。带插画的素材按原比例缩放。文字、得分和练习进度由游戏动态填入。金橙分数使用项目中的独立数字图集。

在 Windows 项目根目录可执行下列命令重新打包。它会重写合并图集与坐标模块，并可选导出全部单图。

```powershell
& ./docs/ui-kit/pack-school-ui.ps1 -ExportDirectory "$PWD/.tmp/school-sprites"
```

暂停页和结算页的布局仍由 `scripts/student/Hud.lua` 负责。驾驶舱实体按钮继续使用原有的 `road_controls.png`。通用资源库中未对应当前玩法的礼物、分享、音乐等图标仅作为备用素材。
