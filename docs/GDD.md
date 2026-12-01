# 驾校教练模拟器 · 游戏方案（GDD v0.2）

> 手机竖屏 · UrhoX / Lua 5.4 · 反应 + 判断的喜剧模拟
> 一句话：**你坐副驾，脚踩副刹。管早了她学不会，管晚了车就撞了。**

---

## 1. 定位

- 题材：驾校教练。玩家换到「被吐槽的那一方」，坐副驾带奇葩学员。
- 卖点：视角反转（人人学过车、被教练骂过）+ 一个真正的两难（出手 vs 放手）+ 天生适合短视频的名场面。
- 平台：手机竖屏在线小游戏（TapTap / 微信 / 抖音），单局 2~3 分钟。

---

## 2. 三个核心爽点（玩法映射）

| 层 | 爽点 | 对应机制 |
|---|---|---|
| ① 瞬间爽 | **卡点救场** —— 最后一刻踩副刹，「完美救场！」+ 慢镜头 | 副刹按住 = 强制动；停车间距 ≤1.5m 判「完美」；危险逼近时子弹时间 |
| ② 情绪爽 | **嘴替教练** —— 吼一嗓子、哄一句 | 「喊停」让她自己踩刹车（教学价值高，但会让她更慌）；「安抚」降紧张；**血压 = 你的血条** |
| ③ 长线爽 | **考试日只能看** —— 看自己带的徒弟磕磕绊绊考过 | 考试全自动、副刹锁死；通过率由平时「教」得怎么样决定 |

**核心两难**：每次出手，学员这次就「没学会」。
- 她能自己停住的时候你去踩 →「抢刹」：她不涨技能，还越来越依赖你（考试扣分）。
- 她要出事的时候你不踩 → 撞车：血压暴涨、她更慌。
- 最优解是「读人」：看她的**脚**和**脸**，判断这次她行不行。

---

## 3. 画面

```
┌──────────────────────────┐
│ ♥血压 128 ▓▓▓░  ☕1  📖1/3│  HUD 44（右侧 110 留给平台胶囊）
├──────────────────────────┤
│   天空 · 远处「金牌驾校」  │
│        ╱  道路  ╲         │  上半屏：路况（2.5D 俯视追尾，相机高 7m、俯 22°）
│      ╱ 🔺停🔺 🪿 ╲        │  · 近大远小的透视路面；相机够高，车头前 1m 的障碍也不会被车身挡住
│    ╱              ╲      │  · 教练车固定在画面下方（车尾 + 「学」字牌 + 车顶灯牌）
│  ╱     [教练车尾]    ╲    │  · 学员踩刹车 → 尾灯亮；踩油门 → 排气「轰」
│  29km/h                  │
├──────────────────────────┤
│ 💬"哎呀哪个是刹车"        │  中部：车内（固定 176 高）
│ ┌王阿姨┐   ┌脚下──────┐  │  · 左：学员半身像（表情 = 预警信号）
│ │ 表情 │   │离 刹  油  │  │  · 右：脚部特写（脚往哪个踏板挪 = 最关键的预警）
│ └──────┘   │   👟     │  │  · 技能 / 紧张两条小进度条
│ 技能▓▓░ 紧张▓░  └────────┘│
├──────────────────────────┤
│ [📢喊停] [♥安抚] [  副刹  ]│  底部：拇指热区（副刹占 2 倍宽，按住生效）
└──────────────────────────┘
```

### Style Bible「驾校喜剧 · 阳光训练场」
- Q 版卡通，粗描边（深墨蓝 `#2A2633`），圆角偏大，阴影统一落在右下。
- 主色：教练车白 + 红腰线；强调色：驾校黄（车顶灯牌、「学」字牌、标线）。
- 场地：浅灰沥青 + 黄色边线 + 草绿路肩 + 橙白雪糕筒；天空浅蓝，远处奶白色驾校楼。
- 人物：大头 2 头身，表情夸张；王阿姨 = 紫棕色泡面卷 + 红唇 + 金耳环 + 红底小碎花衬衫。
- 撞车只搞笑不吓人：雪糕筒乱飞、鹅毛四散、气囊糊脸；**不出现任何伤人画面**。
- 颜色语义：金 = 完美/奖励，绿 = 学员自己做对，橙 = 抢刹/警告，红 = 撞车/危险，灰 = 不可用。

---

## 4. 核心循环

```
接学员（看性格卡）
  → 练车 ×3 节（每节 4 个考点，约 35 秒）
      每个考点：远处出现 → 她做决定（看脚/看脸）→ 你：放手 / 喊停 / 踩副刹 → 判定
  → 每节结束：技能变化 + 「考试通过率」预估
  → 考试日（3 个考点，全自动，副刹锁死，只能看）
  → 过了：锦旗；挂了：补考
```
一整局约 2.5 分钟。血压爆表（≥200）= 教练气晕，本局结束。

---

## 5. 学员模型（数值）

| 属性 | 范围 | 作用 |
|---|---|---|
| 技能 S | 0~100 | 越高越能自己做对 |
| 紧张 T | 0~100 | 越高越容易出错、越不听指挥；空闲时回落到性格基线 |
| 依赖 D | 0~ | 每次「抢刹」+1，考试时每点 −4% 成功率 |

**每个考点她做对的概率**
`p = clamp(0.06 + 0.0105·S − 0.004·T − 0.04·D, 0.04, 0.95)`

做对时又分两种（体现「看着吓人但其实能停」）：
- **稳停**：脚早早挪到刹车上，提前缓刹，停在线前约 1.5m。
- **晚刹**：脚在刹车上方犹豫，最后一刻猛踩（会触发慢镜头，迷惑你）。占比 `max(0.1, 0.45 − 0.003·S)`。

做错时按性格分配（王阿姨）：
- **油门当刹车** 70%：脚一跺到底，车反而加速。
- **吓懵了** 30%：脚悬空不动，车滑行。

---

## 6. 玩家操作

| 操作 | 效果 | 代价 |
|---|---|---|
| **副刹**（按住） | 8.5 m/s² 强制动，压过她的一切操作 | 她这次学不到 |
| **喊停** | 0.45s 反应后她自己猛踩刹车；成功率 `0.92 − 0.007·T` | 紧张 +18、血压 +4；失败时她慌了直接踩油门 |
| **安抚** | 紧张 −25（冷却 5 秒） | 无，但要在她做决定**之前**用才有用 |
| **枸杞茶** | 血压 −30 | 每节 1 杯 |

**子弹时间**：危险考点里，当「副刹最晚还来得及」的余量 < 3m 且她没在刹车时，时间放慢到 0.3 倍，画面四周泛红、车内特写放大。她「晚刹」的时候也会触发，所以慢镜头**不等于**她要出事。

---

## 7. 判定表

| 结果 | 条件 | 技能 | 紧张 | 血压 |
|---|---|---|---|---|
| 她自己停住了 | 无人干预，停下 | +14 | −10 | −8 |
| 听指挥停住 | 喊停后她自己停下 | +10 | — | −3 |
| **完美救场** | 她要出事，你踩副刹，停车间距 ≤1.5m | +3 | +10 | −6 |
| 救下了 | 间距 1.5~4m | +2 | +6 | −2 |
| 救早了 | 间距 >4m | +1 | +2 | 0 |
| 抢刹 | 她本来能停，你踩了 | 0（依赖 +1） | +4 | +4 |
| 撞车 | 车头碰到障碍 | 0 | +25 | +30 |

子弹时间里血压每秒 +6；每节开始血压 −15。

---

## 8. 考点（MVP 两种）

1. **停车线**：前方白色停止线 + 一排雪糕筒挡路，路边红色「停」牌。撞上 → 雪糕筒乱飞。
2. **大鹅横穿**：训练场里的大鹅从路边走到路中间站定，冲你「嘎」。撞上 → 鹅毛四散，鹅气呼呼地飞走。

---

## 9. 学员图鉴（后续）

| 学员 | 做错时的方式 | 预警 |
|---|---|---|
| 王阿姨（MVP） | 油门当刹车 / 吓懵 | 哼歌走神，脚往油门挪 |
| 外卖小哥 | 抢黄灯、加速 | 一看手机就提速 |
| 赛车游戏玩家 | 过弯想漂移 | 眼神一亮，嘴角上扬 |
| 网红主播 | 单手开车直播 | 举起手机 |
| 胆小学霸 | 闭眼急刹（后车追尾） | 冒汗、手抖 |
| 富二代 | 不听喊停 | 翻白眼 |
| 退休大爷 | 反应慢但稳 | 新手教学关 |

---

## 10. MVP 范围（本次原型）

**做**
- 1 个学员（王阿姨），2 种考点，3 节练车 + 1 场考试。
- 2.5D 追尾路面、车内半身像（9 种表情）、脚部特写、副刹按住、喊停、安抚、枸杞茶。
- 子弹时间、完美救场演出、撞车喜剧演出、血压与气晕、考试通过率预估、锦旗结算。
- 全部美术程序化绘制（NanoVG），不依赖外部贴图。
- 桌面调试键：空格 = 副刹，Z = 喊停，X = 安抚。

**不做（下一步）**
- 存档与总设置（双端存档、音乐音效开关、兑换码）。
- 音效与 BGM（目前所有反馈都是可视的，静音可玩）。
- 抢方向盘（转向类考点：倒车入库、侧方停车、S 弯）。
- 更多学员、驾校经营（口碑、升级教练车）、回放分享。

---

## 11. 后续路线

1. 验证手感：完美窗口宽度、子弹时间触发点、预警可读性（看脚能不能看懂）。
2. 加「抢方向盘」：滑动方向盘纠偏，引出倒车入库 / 侧方停车。
3. 加第 2、3 个学员（不同的出错方式和预警）。
4. 局外：驾校口碑、学员招募、教练车升级（香薰降血压、加大副刹）。
5. 「今日最惊险」自动回放 → 分享卡片。

> 详细的玩法扩展见 **第 14 节「防不胜防」**（142 条新手问题、7 种教练手段、翻车导演、连锁反应、墨菲时刻、难度 D1~D6）。

---

## 12. 工程结构（原型）

| 文件 | 职责 |
|---|---|
| `scripts/main.lua` | 入口：初始化 UI、每帧驱动 Game 与 Screens；桌面调试键 |
| `scripts/game/Config.lua` | 全部数值、文案、配色、学员数据 |
| `scripts/game/Student.lua` | 学员模型（技能/紧张/依赖、做决定、表情与脚的动画状态） |
| `scripts/game/Drive.lua` | 一节课/一场考试的驾驶模拟与判定（纯逻辑） |
| `scripts/game/Game.lua` | 整局状态机、血压、教练操作、考试通过率 |
| `scripts/game/Art.lua` · `CharArt.lua` · `RoadArt.lua` | 程序化美术：图标/锦旗/副刹、王阿姨/脚部/大鹅、2.5D 路况 |
| `scripts/game/Views.lua` · `Screens.lua` | 自定义控件与 UI 树（只建一次，之后只改属性） |
| `tests/test_logic.lua` | 判定规则 + 四种打法的整局平衡模拟 |
| `tests/test_render.lua` | 渲染冒烟（严格 NanoVG 桩，两种屏幕尺寸，待机/激活/极值态） |

运行测试（仓库根目录）：`lua5.4 tests/test_logic.lua`、`lua5.4 tests/test_render.lua`

平衡验证（160 局无头模拟，考试通过率）：读人 74% ＞ 只救不教 47% ≫ 一直踩副刹 0% ≈ 完全不管 2%（98% 气晕）。

---

## 13. 贴图提示词（替换程序化美术）

> 现状：原型里的所有画面（王阿姨、脚部特写、大鹅、雪糕筒、教练车、路面、图标、锦旗、按钮）都是 NanoVG **程序化绘制**，没有用任何贴图。
> 下面的提示词用于后期出正式贴图。每张图都对应一个绘制函数，换图时只改那个函数，玩法和布局不用动。

### 13.0 Style Bible（所有提示词共用，必须原样带上）

**画风**：Q 版卡通，**粗描边**（统一深墨蓝 `#2A2633`，线宽约为主体宽度的 2.5%）；平涂 + 一层柔和暗部（赛璐璐风格），高光少而干净；光源固定在左上，阴影落在右下；圆角偏大，造型圆润；饱和度高但协调。主题是「驾校喜剧 · 阳光训练场」。人物是大头 2 头身，表情要夸张、一眼能读懂。

**调色**：

| 用途 | 色值 |
|---|---|
| 描边 | `#2A2633` |
| 教练车白 / 红腰线 | `#F8F8F4` / `#DE3A3A` |
| 驾校黄（灯牌、「学」字牌、标线） | `#FACE3C` |
| 雪糕筒橙 | `#FA7828` |
| 沥青灰 / 草绿 | `#848892` / `#80BA5C` |
| 天空 | `#78BAEC` → `#CEE8F6` |
| 皮肤 / 暗部 | `#FFD6B6` / `#ECB696` |
| 泡面卷头发（紫棕） | `#683A52` |
| 口红 / 花衬衫 | `#D62842` / `#D6404A` |
| 金（耳环、奖励） | `#FFCC40` |
| 语义：绿 / 橙 / 红 | `#60D278` / `#FFA03C` / `#EC4848` |

**机位**：
- 王阿姨：**3/4 正面半身像**（头 + 肩 + 上半胸），所有表情构图、大小、位置完全一致，方便逐帧替换。
- 场地道具（雪糕筒、停车牌、树、大鹅）：**侧前方略俯视**（约 20°），立在地面上，脚底在同一条基线上。
- 脚部特写（踏板、脚、脚坑）：**正俯视**（90° 垂直向下）。
- 教练车：**正后方偏上**（相机在车后上方约 40° 俯视），左右对称居中。
- 图标、按钮：正面平视，扁平。

**所有文字都由代码叠加**：车顶「教练车」、车尾「学」、停车牌「停」、锦旗「金牌教练」、远景「金牌驾校」。出图时这些位置**留空白底色**，不要让 AI 画字。

英文 Style Bible（每条提示词开头粘贴，替换 `[STYLE ...]`）：
```
STYLE: polished premium mobile game asset, bold chunky cartoon style, thick clean dark navy outline (#2A2633) around every shape, flat cel shading with one soft shadow tone and minimal clean highlights, key light from the top-left, shadows to the bottom-right, rounded friendly shapes, big-head chibi proportions for characters with exaggerated readable expressions, bright sunny saturated but harmonious colors, theme "driving school comedy on a sunny training ground". PALETTE: outline navy #2A2633, car white #F8F8F4, car red stripe #DE3A3A, driving-school yellow #FACE3C, cone orange #FA7828, asphalt grey #848892, grass green #80BA5C, sky blue #78BAEC, skin #FFD6B6, purple-brown perm hair #683A52, lipstick #D62842, floral blouse red #D6404A, gold #FFCC40.
```

王阿姨角色设定（13.1、13.2 中出现她时，紧跟在 STYLE 后面粘贴，保证几张图是同一个人）：
```
CHARACTER: "Auntie Wang", a cheerful 56-year-old Chinese auntie learning to drive, chibi big-head proportions; tight curly purple-brown perm hair (#683A52) made of many small round curls covering the top and sides of the head, a row of small curls as bangs; round friendly face (#FFD6B6) with pink cheek blush and bright red lipstick (#D62842); small round gold earrings (#FFCC40); red short-sleeve blouse (#D6404A) covered with small white five-petal flowers and a white V collar. 3/4 front view bust (head, shoulders, upper chest), identical framing, size and position in every cell, plain background.
```

合图通用条款（每张合图提示词结尾粘贴，`{C}`、`{R}` 换成列数、行数）：
```
LAYOUT: one single sprite sheet, exactly {C} columns x {R} rows of equal square cells, filled strictly left-to-right, top-to-bottom in the order listed; each subject centered in its own cell, occupying about 72%-78% of the cell, with even white margins, never touching the cell edges, never overlapping or crossing into neighbouring cells. no grid lines, no dividing boxes, no borders, no frames around cells, pure flat solid white background (#FFFFFF), no drop shadow, no cast shadow, no text, no numbers, no letters, no watermark, no logo.
```

**切图流程**：
1. 按行列等分裁切。
2. 去掉白底，变成透明。
3. 裁到内容边界，四周留 4px 透明边。场地道具和大鹅以**底边中点**为锚点（代码按脚底落地点摆放）。
4. 缩放到表里的目标尺寸（建议先出 2048×2048 或 2048×1365 的原图）。

**出图总量**：6 张合图（共 45 件），外加 3 张单图。
以下内容继续由代码绘制，不出图：路面和草地（透视几何会跟着车速滚动）、白色停止线、尾灯光晕、子弹时间泛红、粒子（雪糕筒碎块复用 13.4 的倒地雪糕筒）、所有文字。

---

### 13.1 王阿姨表情（3×3，9 件）
**中文说明**：同一个王阿姨的 9 种表情，半身像构图完全一致。这些表情就是游戏里的「预警信号」，必须一眼看懂。替换 `CharArt.Auntie()`。

```
[STYLE ...] [CHARACTER ...] Nine facial-expression variants of the same character, same pose and framing in every cell.
Row 1: (1) humming - eyes closed in happy upward arcs, small round "o" singing mouth, head slightly tilted, relaxed, two small music notes floating near her head; (2) focused - small determined black dot eyes looking forward, brows slightly lowered, lips pressed in a flat line; (3) nervous - small jittery eyes, worried brows raised in the middle, wavy zigzag mouth, one blue sweat drop on the temple.
Row 2: (4) panic - huge white round eyes with tiny pupils, brows shot up, mouth wide open in a scream, two sweat drops, hair slightly frizzed; (5) frozen in shock - huge white eyes with dot pupils, straight thin mouth, face slightly pale lilac (#E2DCEC), vertical blue shock lines on the forehead; (6) proud - eyes closed in smug arcs, big open smile, chin up, a small gold sparkle star beside her head.
Row 3: (7) happy - eyes closed in soft arcs, warm open smile, strong pink blush; (8) annoyed - half-lidded eyes, brows angled down sharply, small pouting mouth, a red cartoon anger-vein mark on the temple; (9) dizzy - spiral swirl eyes, wobbly wavy mouth, three small gold stars circling above her head.
[LAYOUT C=3 R=3]
```

| 格位 | 文件 | 代码表情 | 目标尺寸 |
|---|---|---|---|
| 第 1 行第 1 格 | `assets/image/auntie/face_hum.png` | `hum` | 384×384 |
| 第 1 行第 2 格 | `assets/image/auntie/face_focus.png` | `focus` | 384×384 |
| 第 1 行第 3 格 | `assets/image/auntie/face_nervous.png` | `nervous` | 384×384 |
| 第 2 行第 1 格 | `assets/image/auntie/face_panic.png` | `panic` | 384×384 |
| 第 2 行第 2 格 | `assets/image/auntie/face_freeze.png` | `freeze` | 384×384 |
| 第 2 行第 3 格 | `assets/image/auntie/face_proud.png` | `proud` | 384×384 |
| 第 3 行第 1 格 | `assets/image/auntie/face_happy.png` | `happy` | 384×384 |
| 第 3 行第 2 格 | `assets/image/auntie/face_annoyed.png` | `annoyed` | 384×384 |
| 第 3 行第 3 格 | `assets/image/auntie/face_dizzy.png` | `dizzy` | 384×384 |

慌乱时的抖动、哼歌时的轻微点头、音符飘动仍由代码做（对贴图做位移和缩放）。

### 13.2 车内补充 + 结算（3×2，6 件）
**中文说明**：第 10 种表情（哭）、方向盘和双手（叠在半身像前面的前景层）、撞车气囊、座椅靠背、空白锦旗、考试锁。

```
[STYLE ...] [CHARACTER ...] Six assets for the car-interior scene and the result screen.
Row 1: (1) the same Auntie Wang bust, crying - eyes squeezed shut in downward arcs, two streams of light blue tears, mouth open wailing; (2) foreground layer only: a dark charcoal car steering wheel seen from the driver's seat at chest height, wide horizontal ellipse rim with a horizontal spoke and a small center hub, two chibi hands (#FFD6B6) gripping the rim at ten and two o'clock, nothing else; (3) a big white car airbag puffing out, round soft pillow shape with a few fabric folds, small "poof" motion lines around it.
Row 2: (4) a grey-blue fabric car seat backrest and headrest seen from the front, rounded, empty; (5) a blank Chinese honor pennant (jinqi): rich red velvet vertical banner with a wooden hanging rod and gold knobs on top, a gold inner border, the bottom edge pointed like a V with short gold tassels, the center completely EMPTY with no characters; (6) a grey metal padlock icon, closed, rounded and chunky.
[LAYOUT C=3 R=2]
```

| 格位 | 文件 | 用途 | 目标尺寸 |
|---|---|---|---|
| 第 1 行第 1 格 | `assets/image/auntie/face_cry.png` | 表情 `cry`（挂科结算） | 384×384 |
| 第 1 行第 2 格 | `assets/image/cabin/wheel_hands.png` | `CharArt.Wheel()` | 384×192 |
| 第 1 行第 3 格 | `assets/image/cabin/airbag.png` | 撞车气囊 | 256×256 |
| 第 2 行第 1 格 | `assets/image/cabin/seat_back.png` | 座椅靠背 | 256×256 |
| 第 2 行第 2 格 | `assets/image/result/pennant.png` | `Art.Pennant()`，竖排字由代码写 | 256×448 |
| 第 2 行第 3 格 | `assets/image/icon/icon_lock.png` | 考试时锁住的副刹 | 128×128 |

### 13.3 脚部特写（3×2，6 件）
**中文说明**：全部正俯视。踏板竖着放，踏板面朝上；脚是从下方伸进画面的玫红运动鞋 + 深蓝裤腿，鞋尖朝上。替换 `CharArt.FootCam()`。

```
[STYLE ...] Six top-down (90 degrees straight down) assets for a close-up view of a car footwell.
Row 1: (1) clutch pedal - square-ish grey metal pedal pad with dark rubber horizontal grip ribs; (2) brake pedal - the same style, slightly wider square pad; (3) gas pedal - tall narrow rectangular grey metal pedal with rubber grip ribs.
Row 2: (4) a hot-pink sneaker (#EC4060) with a white sole rim and white laces, toe pointing up, the dark navy trouser leg (#3C4678) coming in from the bottom, foot lifted and hovering (slightly larger, soft shadow offset); (5) the same sneaker and trouser leg pressing down flat on a pedal (slightly smaller, shadow tight underneath); (6) an empty dark car footwell floor (#22242E) with a dark grey rubber floor mat with horizontal ribs, square, nothing on it.
[LAYOUT C=3 R=2]
```

| 格位 | 文件 | 目标尺寸 |
|---|---|---|
| 第 1 行第 1 格 | `assets/image/foot/pedal_clutch.png` | 96×96 |
| 第 1 行第 2 格 | `assets/image/foot/pedal_brake.png` | 112×96 |
| 第 1 行第 3 格 | `assets/image/foot/pedal_gas.png` | 64×144 |
| 第 2 行第 1 格 | `assets/image/foot/foot_hover.png` | 128×256 |
| 第 2 行第 2 格 | `assets/image/foot/foot_press.png` | 128×256 |
| 第 2 行第 3 格 | `assets/image/foot/footwell_bg.png` | 320×320 |

油门被跺到底时的红色闪烁、刹车踩下时的绿色描边、「离合 / 刹车 / 油门」三个字，仍由代码画。副刹按钮里的踏板直接复用 `pedal_brake.png`。

### 13.4 场地道具（3×3，9 件）
**中文说明**：侧前方略俯视，站在地面上，底边在同一条基线上。大鹅一律侧面朝右。替换 `CharArt.Cone / StopSign / Tree / Goose`。

```
[STYLE ...] Nine props for a sunny driving-school training ground, seen from the front-side and slightly above (about 20 degrees), every object standing on the ground with its base on the same baseline.
Row 1: (1) an orange traffic cone (#FA7828) with one white reflective band and a square base; (2) the same traffic cone knocked over, lying on its side; (3) a road stop sign: red octagon (#EC4848) with a thick white rim on a thin grey metal pole, the octagon face completely EMPTY with no letters.
Row 2: (4) a round cartoon tree with a fluffy green canopy made of three or four puffy balls and a short brown trunk; (5) a slightly taller, darker green variant of the same tree; (6) a plump white farm goose walking, side view facing right, orange beak and orange webbed feet, one foot lifted, grumpy eyebrow.
Row 3: (7) the same goose honking angrily, side view facing right, neck stretched forward, beak wide open, wings half raised; (8) the same goose knocked into the air, flapping wildly, feathers ruffled, comic startled face, a few loose feathers around it; (9) a single small white feather with a light grey shaft.
[LAYOUT C=3 R=3]
```

| 格位 | 文件 | 目标尺寸 |
|---|---|---|
| 第 1 行第 1 格 | `assets/image/prop/cone.png` | 128×128 |
| 第 1 行第 2 格 | `assets/image/prop/cone_fallen.png` | 128×128 |
| 第 1 行第 3 格 | `assets/image/prop/stop_sign.png` | 128×256 |
| 第 2 行第 1 格 | `assets/image/prop/tree_a.png` | 256×256 |
| 第 2 行第 2 格 | `assets/image/prop/tree_b.png` | 256×256 |
| 第 2 行第 3 格 | `assets/image/prop/goose_walk.png` | 192×192 |
| 第 3 行第 1 格 | `assets/image/prop/goose_honk.png` | 192×192 |
| 第 3 行第 2 格 | `assets/image/prop/goose_fly.png` | 192×192 |
| 第 3 行第 3 格 | `assets/image/prop/feather.png` | 48×48 |

雪糕筒被撞飞时的碎块直接用 `cone_fallen.png` 旋转。大鹅走路的上下颠动、被撞飞的旋转都由代码做。

### 13.5 通用图标（3×3，9 件）
**中文说明**：扁平、粗描边、圆润，缩到 24px 仍能认出。替换 `Art.DrawIcon()`。

```
[STYLE ...] Nine flat chunky game UI icons, front view, simple bold shapes that stay readable at 24 pixels.
Row 1: (1) blood pressure - a red heart (#EC4848) with a white heartbeat pulse line across it; (2) a cyan thermos tumbler with a dark lid and a few red goji berries visible inside; (3) a gold megaphone (#FFCC40) pointing right with two sound-wave arcs.
Row 2: (4) calm - a soft pink heart with a small gentle wave curl beside it; (5) perfect - a gold five-point star (#FFCC40) with a tiny shine; (6) success - a green circle (#60D278) with a bold white check mark.
Row 3: (7) grab - an orange open hand palm (#FFA03C) facing forward, like "stop"; (8) crash - a red spiky comic burst (#EC4848) with a yellow inner burst; (9) a small red triangular flag on a dark pole.
[LAYOUT C=3 R=3]
```

| 格位 | 文件 | 代码 kind | 目标尺寸 |
|---|---|---|---|
| 第 1 行第 1 格 | `assets/image/icon/icon_bp.png` | `bp` | 128×128 |
| 第 1 行第 2 格 | `assets/image/icon/icon_tea.png` | `tea` | 128×128 |
| 第 1 行第 3 格 | `assets/image/icon/icon_yell.png` | `yell` | 128×128 |
| 第 2 行第 1 格 | `assets/image/icon/icon_calm.png` | `calm` | 128×128 |
| 第 2 行第 2 格 | `assets/image/icon/icon_perfect.png` | `perfect` | 128×128 |
| 第 2 行第 3 格 | `assets/image/icon/icon_self.png` | `self` | 128×128 |
| 第 3 行第 1 格 | `assets/image/icon/icon_grab.png` | `grab` | 128×128 |
| 第 3 行第 2 格 | `assets/image/icon/icon_crash.png` | `crash` | 128×128 |
| 第 3 行第 3 格 | `assets/image/icon/icon_flag.png` | `flag` | 128×128 |

### 13.6 UI 皮肤（3×2，6 件，九宫格用）
**中文说明**：正面、平整、左右对称，中间留空。边缘要匀直，装饰只放在四个角上，这样九宫格拉伸不会变形。

```
[STYLE ...] Six empty mobile game UI frames for 9-slice scaling, front view, flat and symmetric, uniform straight edges, decorations only in the corners, completely empty centers, thick navy outline.
Row 1: (1) primary button - rounded driving-school yellow (#FAC430) capsule with a soft glossy top highlight; (2) "yell" action button - rounded burnt orange (#C46E24) rectangle with a subtle top highlight; (3) "calm" action button - rounded teal (#34808C) rectangle with a subtle top highlight.
Row 2: (4) coach brake button panel - rounded deep red (#BE2C2C) rectangle with a vertical gradient (lighter top, darker bottom) and a thin darker inner bevel; (5) dialog card - dark slate blue (#2E3446) rounded panel with a thin gold (#FFCC40) rim; (6) stat cell - darker slate (#222634) rounded square with a faint inner bevel.
[LAYOUT C=3 R=2]
```

| 格位 | 文件 | 目标尺寸 | 九宫格切边 |
|---|---|---|---|
| 第 1 行第 1 格 | `assets/image/ui/ui_btn_primary.png` | 192×96 | 32 |
| 第 1 行第 2 格 | `assets/image/ui/ui_btn_yell.png` | 192×128 | 28 |
| 第 1 行第 3 格 | `assets/image/ui/ui_btn_calm.png` | 192×128 | 28 |
| 第 2 行第 1 格 | `assets/image/ui/ui_brake_panel.png` | 256×128 | 32 |
| 第 2 行第 2 格 | `assets/image/ui/ui_card.png` | 256×256 | 48 |
| 第 2 行第 3 格 | `assets/image/ui/ui_cell.png` | 128×128 | 24 |

### 13.7 单图：教练车（1:1，1024×1024 出图，切成 512×512）
**中文说明**：从车后上方约 40° 俯视的白色教练车，左右对称、居中。车顶的黄色灯牌、车尾的黄色「学」字牌都**留空**，字由代码写；尾灯是暗红色（刹车时的发光由代码叠加）。替换 `RoadArt` 里的 `drawCar()`。

```
[STYLE ...] A single white compact sedan used as a Chinese driving-school training car, seen from directly behind and above at about 40 degrees looking down, perfectly centered and left-right symmetric, the whole car visible. Car body white (#F8F8F4) with a horizontal red stripe (#DE3A3A) across the rear; dark blue-grey tinted rear window with one soft diagonal reflection; a small yellow (#FACE3C) box-shaped roof sign on top, its back face blank; a small blank yellow square plate in the middle of the trunk lid; dark red unlit tail lights at both rear corners; dark grey rear bumper, a small exhaust pipe on the left; the tops of the rear tyres visible below the bumper; a soft oval shadow on the ground under the car. pure flat solid white background (#FFFFFF), no text, no letters, no numbers, no license plate characters, no watermark.
```
文件：`assets/image/car/coach_car.png`。车头点头和车尾抬起改由代码对整张图做小幅上下位移和纵向缩放来模拟。

### 13.8 单图：天空远景条（4:1，2048×512）
**中文说明**：画面最上方那条天空和地平线。只在高屏上露出来，所以主体要靠下。驾校楼的招牌留空，字由代码写。替换 `RoadArt` 背景里的天空、云、树线和驾校楼。

```
[STYLE ...] A wide 4:1 horizon strip for the top of a driving-game screen: bright sunny sky gradient from sky blue (#78BAEC) at the top to pale blue (#CEE8F6) near the horizon, three fluffy white cartoon clouds; along the bottom edge a continuous row of round green tree tops, and slightly left of center a low cream-white (#F4ECDC) two-storey driving-school building with a row of blue windows and a blank red signboard on its roof, plus a smaller annex on its left. Everything sits on the bottom 30% of the image; the bottom edge is a clean straight horizon line. No road, no cars, no people, no text, no letters.
```
文件：`assets/image/bg/sky_strip.png`，底边对齐地平线，按宽度 `cover` 铺满。

### 13.9 单图：车内背景（2:1，1600×800）
**中文说明**：车内区域左半部分的底图：左上角露出一点挡风玻璃和天空，下面是深色仪表台，整体偏暗，好让王阿姨和气泡更突出。右半部分会被脚部特写盖住，画简单的车门内饰即可。

```
[STYLE ...] Interior of a compact car seen from the front passenger seat looking toward the driver's side, 2:1 wide, empty with no people: top-left shows a strip of windshield with bright sky, below it a dark charcoal dashboard (#1E2028) gently curving across; the rest is dim slate-blue (#3A4052 to #222632) interior with soft shapes of the door panel on the right; calm and dark so characters drawn on top stand out. No steering wheel, no people, no text, no logos.
```
文件：`assets/image/cabin/cabin_bg.png`，按 `cover` 铺满车内区域。

> 宣传素材（1:1 九宫格头像、16:9 宣传图、16:9 15 秒宣传视频）不在本次范围内，需要时按团队素材规范单独出。

---

## 14. 玩法扩展 v0.2：「防不胜防」

### 14.1 设计目标

> **玩家已经把能想到的都防住了，最后 NPC 还是在一个意想不到的地方出了问题。**

要做到「防不胜防」又不让人觉得被坑，靠的是四件事一起作用：

| 手段 | 做法 | 玩家的感受 |
|---|---|---|
| **问题多** | 13 大类、142 种新手问题（14.5），每个学员都有自己的坏习惯组合 | 「她怎么还能这样？」 |
| **同时来** | 「翻车导演」专挑你手忙的时候放第二个问题（14.6） | 「我只有一只手啊！」 |
| **连锁反应** | 救了这个，引发那个：急刹 → 她慌了 → 熄火 → 坡上溜车（14.7） | 「按下葫芦浮起瓢」 |
| **墨菲时刻** | 考试最后关头，她以为考完了，犯一个练车时从没犯过的错（14.8） | 「就差最后一步！！」 |

**公平底线**（详见 14.9）：每个问题都有预兆、都有解法、都能在练车里教会。输了能看回放，找到「原来是这里」。**防不胜防，但不是随机暴毙。**

### 14.2 教练手段（v0.2：从 3 个扩到 7 个）

教练只有**一只脚、一只手、一张嘴**。另一只手要端着保温杯，这本身也是梗：教练的保温杯从不离手。同一部位同时只能做一件事，忙不过来就是「防不胜防」的来源。

| 手段 | 占用 | 操作 | 效果 | 代价 |
|---|---|---|---|---|
| **副刹** | 脚 | 按住 | 强制减速 | 她这次学不到（抢刹） |
| **抢方向盘** | 手 | 在方向盘区域左右拖动 | 修正方向，松手后还给她 | 占手；拖太猛会让车身猛晃，她更慌 |
| **拉手刹** | 手（0.5 秒） | 点一下 | 立刻锁住后轮，防溜车 | 车速快时拉 = 甩尾（严重失误） |
| **喊话** | 嘴（冷却 1.5 秒） | 指令轮盘：按当前情况给 3 个指令，只有 1 个对 | 她自己去做，学得最多 | 紧张 +18；喊错了她照做，错上加错 |
| **指点** | 手（1 秒） | 点仪表 / 后视镜 / 路面上的目标 | 不出声地提醒，紧张不涨 | 慢：她 0.8 秒后才反应 |
| **代劳** | 手（0.5 秒） | 点仪表上的开关（打灯、挂空挡、拨灯光、松手刹、扣安全带） | 立刻纠正 | 她学不到；考试里不能用 |
| **安抚** | 嘴（冷却 5 秒） | 点一下 | 紧张 −25 | 要在她出错**之前**用才有用 |

喊话指令全集：刹车、慢点、加点油、打死、回正、回轮、看镜子、打灯、关灯、踩离合、慢松离合、挂空挡、拉手刹、松手刹、抬头、看远处、别看手机、安全带、关门、等一下、走。

### 14.3 情报来源（v0.2 画面：从 3 处扩到 6 处）

新手的问题从 6 个地方冒头，玩家的眼睛要在它们之间来回扫：

```
┌──────────────────────────┐
│ ♥血压 ▓▓░  ☕   [🪞后视镜] │ ← 【镜】后视镜小窗：后车、电动车、鸣笛
│                          │
│      路况（2.5D）         │ ← 【路】障碍、信号灯、车道线、弯道
│                          │
├──────────────────────────┤
│ 转速▮▮▯ 档3 ⊙手刹 ⚠安全带 ←→│ ← 【表】仪表条：转速/档位/手刹灯/安全带灯/转向灯/灯光
├──────────────────────────┤
│ [王阿姨 脸+双手] [脚部特写] │ ← 【脸】眼神和表情　【手】方向盘上的双手　【脚】踏板
│ 💬「左是哪边来着」          │ ← 【声】她的自言自语、考官的指令、后车喇叭
├──────────────────────────┤
│ [喊话] [指点/代劳] [手刹] [副刹]│
└──────────────────────────┘
```

预兆标记（14.5 表格里使用）：**【脸】**眼神表情，**【手】**方向盘上的手，**【脚】**脚部特写，**【表】**仪表条，**【镜】**后视镜，**【路】**路况，**【声】**台词和声音。
**暗雷**：只在【表】或【镜】上有预兆的问题。这类最容易漏看，是「防不胜防」的主要来源。

### 14.4 问题的数据结构（每一条都按这个格式配表）

| 字段 | 含义 |
|---|---|
| `id` / `name` | 编号和名称（如 `B03 不松手刹起步`） |
| `phase` | 会在什么情况下触发（起步前、起步、直行、转弯、路口、变道、停车、科目二项目、夜间、离车） |
| `base` | 基础出现概率（每次进入该情况时判定） |
| `tell` | 预兆出现在哪（脸/手/脚/表/镜/路/声）、提前多少秒 |
| `fake` | 虚晃概率：有预兆但她自己纠正了（用来骗抢刹） |
| `fix` | 能救的手段 + 有效时间窗 |
| `result` | 不管的后果：撞车 / 违规 / 熄火 / 损坏 / 紧张上升 / 引发其他问题 |
| `exam` | 考试判定：不合格 / 扣 10 / 扣 5 / 不扣分 |
| `chain` | 会引发哪些问题（见 14.7） |
| `tier` | 从哪个难度开始出现（D1~D6，见 14.6） |
| `mastery` | 这个问题单独的熟练度 0~1（她每个坏习惯都要单独教） |
| `line` | 她犯这个错时说的台词（≤12 字） |

### 14.5 新手问题大全（13 类 · 142 条）

> 考试一栏参考现行《机动车驾驶人考试内容与方法》评判标准中的常见条目（C1）。科目二满分 100、80 分及格，科目三满分 100、90 分及格。正式版按最新细则逐条校对。
> 「怎么救」缩写：**刹**＝副刹，**方**＝抢方向盘，**手刹**，**喊**「指令」，**指**＝指点，**代**＝代劳，**抚**＝安抚，**教**＝练车里提前教会（降低该问题概率）。

#### A. 上车与起步前（10 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| A01 | 忘系安全带 | 【表】安全带灯闪 +【声】叮叮叮；她直接去拧钥匙 | 急刹时脸撞方向盘（喜剧）；考试直接挂 | 喊「安全带」/ 代 | 不合格 | D1 |
| A02 | 座椅没调 | 【手】胳膊伸直才够到方向盘；【脚】脚尖才够到踏板 | 本节刹车力度只有 60%、转向变慢 | 指座椅 / 喊 | 扣 5 | D2 |
| A03 | 后视镜没调 | 【镜】后视镜里只照到车顶或她自己的脸 | 本节后视镜小窗失效，G 类问题概率 ×2 | 指后视镜 / 代 | 扣 5 | D2 |
| A04 | 车门没关严 | 【表】车门灯亮 +【声】呼呼漏风 | 起步后车门晃开，紧张 +20 | 喊「关门」 | 不合格 | D2 |
| A05 | 挂着挡就点火 | 【表】档位显示「1」，她直接拧钥匙 | 车猛地往前一窜 | 刹 / 代挂空挡 | 不合格 | D3 |
| A06 | 点火后不松钥匙 | 【声】启动机「咔咔咔」尖叫 | 启动机损坏，扣维修费 | 喊 | 扣 10 | D2 |
| A07 | 点火没踩离合 | 【脚】左脚不在离合上 | 车一抖熄火 | 喊「踩离合」 | 扣 10 | D3 |
| A08 | 起步前不看镜、不回头 | 【脸】眼睛一直盯正前方 | 后方来车剐蹭（引发 L07） | 指后视镜 / 喊 | 不合格 | D2 |
| A09 | 穿拖鞋 / 高跟鞋来练车 | 【脚】脚部特写里是拖鞋或高跟鞋 | 本节踩踏板偏移概率 ×1.5，可能卡在踏板下面 | 练车前喊「换鞋」 | 不让考 | D3 |
| A10 | 手机放仪表台上 | 【表】手机在震、亮屏 | 本节 K03（看手机）概率 ×3 | 代：没收手机 | — | D2 |

#### B. 起步（10 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| B01 | 离合松太快熄火 | 【脚】离合脚一下弹起；【表】转速掉到 0 | 熄火，后车鸣笛，紧张 +15 | 提前喊「慢松离合」；熄火后安抚 | 扣 10 | D1 |
| B02 | 起步闯动 | 【表】转速冲到 3000；【脚】油门踩深 | 车猛冲 1~2 米，前面有车就追尾 | 刹 | 扣 10 | D1 |
| B03 | 不松手刹就起步 | 【表】手刹灯亮；【声】发动机吃力，车不动 | 她继续加油，冒焦糊味 | 喊「松手刹」/ 代 | 及时纠正扣 10，没纠正不合格 | D1 |
| B04 | 起步不打灯 | 【表】转向灯没亮 | 后车不知道你要走 | 喊 / 代 | 扣 10 | D1 |
| B05 | 打错方向的灯 | 【表】左灯亮（应该打右灯） | 后车误判 | 喊 | 扣 10 | D2 |
| B06 | 灯没亮满 3 秒就走 | 【表】灯刚亮她就松离合 | — | 喊「等一下」 | 不合格（科三） | D3 |
| B07 | 起步时方向打太大 | 【手】方向盘大幅转动 | 冲向路边 | 方 | — | D2 |
| B08 | 挂成倒挡起步 | 【表】档位「R」，倒车灯亮 | 车往后窜！（看【镜】） | 刹 | 不合格 | D4 |
| B09 | 起步磨蹭超时 | 【脸】犹豫；【声】「我准备一下」 | 考试计时到 | 喊「走」（紧张 +） | 不合格（30 秒） | D2 |
| B10 | 油门离合同时猛踩 | 【脚】两只脚一起踩下；【表】转速爆表 | 发动机轰鸣但车不动，一松离合就猛窜 | 喊「松油门」/ 刹 | 扣 10 | D4 |

#### C. 离合与换挡（10 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| C01 | 换挡低头看挡 | 【脸】低头 | 方向跑偏，前方情况看不到（引发 D03） | 喊「抬头」 | 不合格 | D2 |
| C02 | 挂错挡（3 挡挂成 1 挡） | 【表】转速爆表；【声】发动机尖叫 | 车猛一顿，后车追尾 | 喊 / 代 | 扣 10 | D3 |
| C03 | 换挡不踩离合 | 【声】齿轮打齿「嘎啦啦」 | 变速箱损坏，扣维修费 | 喊「踩离合」 | 扣 10 | D3 |
| C04 | 半联动停太久 | 【表】转速高、车速低；【路】冒焦糊烟 | 离合片烧了 | 喊 | — | D3 |
| C05 | 低速挂高挡 | 【表】转速过低；【声】车身抖 | 熄火 | 喊「降挡」 | 扣 10 | D2 |
| C06 | 空挡滑行 | 【表】档位「N」，车速还很快 | 刹车距离变长 50% | 喊 | 不合格 | D4 |
| C07 | 左脚一直搭在离合上 | 【脚】左脚压着离合 | 上坡没劲，发动机空转 | 喊 | 扣 10 | D3 |
| C08 | 换挡时方向盘被带歪 | 【手】右手去挂挡，左手跟着往下拉 | 压线 | 方 | — | D3 |
| C09 | 找不到挡，乱拨 | 【手】手在挡杆上乱晃；【表】档位来回跳 | 车速掉，后车鸣笛 | 代 | — | D2 |
| C10 | 减速不降挡 | 【表】低转速高挡位 | 转弯时熄火 | 喊「降挡」 | 扣 10 | D3 |

#### D. 直行与车速（12 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| D01 | 油门当刹车（已实现） | 【脚】脚往油门挪，一跺到底；【路】车加速 | 撞车 | 刹（卡点）/ 喊 | 不合格 | D1 |
| D02 | 吓懵了，脚悬空（已实现） | 【脚】脚悬在半空；【脸】瞪眼僵住 | 撞车 | 刹 / 喊 | 不合格 | D1 |
| D03 | 方向慢慢跑偏压线 | 【手】方向盘慢慢偏；【路】车轮靠近黄线 | 轧线，剐路边雪糕筒 | 方（轻修） | 轧实线不合格 | D1 |
| D04 | 方向盘「画龙」 | 【手】双手左右小幅摆 | 车身走 S 形，后车不敢超 | 抚（根源是紧张）/ 喊「看远处」 | 不合格（方向控制不稳） | D2 |
| D05 | 车速过快 | 【表】速度表进红区 | 弯道冲出，刹不住 | 刹 / 喊「慢点」 | 超速不合格 | D2 |
| D06 | 龟速 | 【表】10 km/h；【镜】后车排长队鸣笛 | 后车鸣笛（她紧张），后车强行超车 | 喊「加点油」 | 扣 10 | D2 |
| D07 | 跟车太近 | 【路】前车车尾越来越大 | 前车一刹就追尾 | 刹 / 喊 | 扣 10 | D3 |
| D08 | 视线太近，盯着引擎盖 | 【脸】眼睛往下看 | 本节所有【路】类问题的预兆时间 −30% | 喊「看远处」 | — | D3 |
| D09 | 双手离开方向盘（比划、理头发） | 【手】两只手都离开了 | 跑偏 | 方 | 不合格 | D3 |
| D10 | 单手开车 | 【手】只剩一只手在方向盘上 | 转向变慢，回轮变慢 | 喊 | 扣 10 | D2 |
| D11 | 无故急刹 | 【脚】猛踩刹车；【镜】后车很近 | 被后车追尾（你没法阻止，只能提前安抚） | 抚（预防）/ 喊「别踩」 | 扣 10 | D4 |
| D12 | 下坡不控速 | 【表】车速越来越快；【路】下坡 | 冲进弯道 | 刹 / 喊「点刹」 | — | D3 |

#### E. 转向与转弯（12 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| E01 | 转弯前不减速 | 【表】车速不降；【路】弯道接近 | 冲出弯道 | 刹 / 喊「慢点」 | 不合格 | D1 |
| E02 | 方向打早（内切） | 【手】弯还没到就开始转 | 内侧后轮压马路牙、蹭雪糕筒 | 方（往回带） | 轧线不合格 | D2 |
| E03 | 方向打晚（外冲） | 【手】到弯了还不转 | 冲向对向车道 | 方 | 不合格 | D2 |
| E04 | 方向打反 | 【手】往错的那边转；【声】「左是哪边来着」 | 直接冲出路面 | 方（反向抢） | 不合格 | D3 |
| E05 | 回轮太慢 | 【手】转完弯不回 | 一直转，冲向路边 | 方 / 喊「回轮」 | — | D2 |
| E06 | 回轮过头 | 【手】回得太猛 | 车身左右晃 | 方 | 扣 10 | D3 |
| E07 | 转弯不打灯 | 【表】转向灯没亮 | — | 喊 / 代 | 不合格（科三） | D1 |
| E08 | 转完弯忘关转向灯 | 【表】转向灯一直闪；【声】嗒嗒嗒 | 后车误判 | 喊 / 代 | 扣 10 | D2 |
| E09 | 双臂交叉打结 | 【手】两只胳膊拧在一起 | 方向卡在一半转不动 | 方 | — | D4 |
| E10 | 右转不看右后方 | 【镜】右后视镜里有电动车 | 剐到电动车 | 刹 | 不合格 | D3 |
| E11 | 掉头位置不对（实线 / 路口中间） | 【路】掉头标志不在这里 | 违规 | 喊「等一下」 | 不合格 | D4 |
| E12 | 掉头不让行 | 【镜】对向来车 | 剐蹭 | 刹 | 不合格 | D4 |

#### F. 路口与信号灯（13 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| F01 | 没看灯闯红灯 | 【脸】在看别处；【路】红灯 | 闯红灯 | 刹 | 不合格 | D1 |
| F02 | 黄灯犹豫 | 【脚】在油门和刹车之间来回 | 停在路口正中间 | 喊明确指令（刹车 / 走） | 扣 10 | D2 |
| F03 | 黄灯抢行 | 【脚】猛踩油门 | 闯红灯 | 刹 | 不合格 | D3 |
| F04 | 看错灯（看了左转灯走直行） | 【脸】视线盯着错的那盏灯 | 闯红灯 | 喊 / 刹 | 不合格 | D4 |
| F05 | 停在停止线前太远 | 【路】车头离线 8 米 | 后车挤不进来 | 喊「往前点」 | 扣 10 | D2 |
| F06 | 越过停止线 | 【路】车头压过白线 | 违规 | 刹（卡点） | 不合格 | D2 |
| F07 | 过路口不减速 | 【表】车速不降 | 和横向来车擦肩而过 | 刹 | 不合格 | D2 |
| F08 | 斑马线不让行人 | 【路】行人在斑马线上 | 违规（吓到行人） | 刹 | 不合格 | D1 |
| F09 | 左转不让直行 | 【路】对向直行车 | 剐蹭 | 刹 | 不合格 | D3 |
| F10 | 绿灯了不走（发呆） | 【镜】后车鸣笛；【脸】放空 | 紧张 +20，后车骂人 | 喊「走」 | 扣 10 | D2 |
| F11 | 右转不看非机动车道 | 【镜】电动车贴着右边过来 | 剐蹭 | 刹 | 不合格 | D3 |
| F12 | 学校区域不减速 | 【路】学校标志、小学生 | 违规 | 刹 / 喊 | 不合格 | D3 |
| F13 | 红灯右转没停车观察 | 【路】右侧来车 | 剐蹭 | 刹 | 不合格 | D4 |

#### G. 变道、超车、会车（10 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| G01 | 变道不打灯 | 【表】转向灯没亮；【手】开始打方向 | 后车急刹 | 喊 / 代 | 不合格 | D2 |
| G02 | 变道不看镜、不回头 | 【脸】眼睛没看后视镜；【镜】后车在旁边车道 | 剐后车 | 方（往回拉）/ 刹 | 不合格 | D2 |
| G03 | 变道太猛 | 【手】一把打很大 | 车身甩，后座东西飞起来 | 方 | 扣 10 | D3 |
| G04 | 连续变两条道 | 【手】打了还在打 | 违规 | 方 | 不合格 | D4 |
| G05 | 实线变道 | 【路】车道线是实线 | 违规 | 方 | 不合格 | D3 |
| G06 | 骑线开 | 【路】车压在两条车道中间 | 后车不知道怎么走 | 方 | 扣 10 | D2 |
| G07 | 从右边超车 | 【路】从慢车右侧超过去 | 违规 | 喊「别超」 | 不合格 | D4 |
| G08 | 会车不减速、不靠右 | 【路】对向来车很近 | 擦后视镜 | 方 / 刹 | 扣 10 | D3 |
| G09 | 被超车时赌气加速 | 【脚】踩油门；【脸】不服气 | 并排飙车 | 刹 / 喊 | 不合格 | D4（外卖小哥 D2） |
| G10 | 看见后车就慌 | 【镜】后车贴近；【脸】频繁看镜 | 紧张 +25，引发 D04 画龙 | 抚 | — | D3 |

#### H. 停车与靠边（8 条）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| H01 | 靠边停太远 | 【路】离路边超过 50 厘米 | 停在车道中间 | 方（往右带） | 超 30 厘米扣 10，超 50 厘米不合格 | D2 |
| H02 | 靠边轧线、蹭马路牙 | 【路】右轮贴着路沿；【声】「咯吱」 | 轮毂刮花 | 方 | 不合格 | D2 |
| H03 | 靠边不打右灯 | 【表】转向灯没亮 | — | 喊 / 代 | 不合格 | D1 |
| H04 | 停车后不拉手刹 | 【表】手刹灯没亮 | 坡上溜车（见 14.7） | 手刹 / 喊 | 扣 10 | D1 |
| H05 | 没挂空挡就松离合 | 【表】档位不在 N；【脚】离合抬起 | 熄火或往前窜 | 喊 / 刹 | 扣 10 | D2 |
| H06 | 一脚急刹停车 | 【脚】刹车踩死 | 你的保温杯洒了（血压 +10） | 喊「慢点刹」 | 扣 10 | D2 |
| H07 | 停在不能停的地方 | 【路】公交站、消防通道、黄网格 | 违规 | 喊「往前点」 | 不合格 | D3 |
| H08 | 停车歪斜 | 【路】车身斜着 | — | 方 | 扣 10 | D2 |

#### I. 科目二场地项目（11 条，切换成正俯视）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| I01 | 倒库方向打早 | 【手】还没到点就打死；【镜】库角离车尾太近 | 压库角线 | 方（回一圈） | 不合格 | D2 |
| I02 | 倒库方向打晚 | 【镜】库角已经过了她还没打 | 车尾出库 | 方 | 不合格 | D2 |
| I03 | 看错后视镜参照点 | 【脸】盯着错的那边镜子 | 方向全反 | 指后视镜 | 不合格 | D3 |
| I04 | 倒库中途停车超 2 秒 | 【脸】发呆；【表】车停着 | — | 喊「走」 | 不合格 | D3 |
| I05 | 倒库不入库 | 【路】车停在库外 | — | 方 / 喊 | 不合格 | D2 |
| I06 | 侧方停车轮胎压线 | 【路】轮子贴线 | — | 方 | 扣 10 | D2 |
| I07 | 侧方停车车身出线 | 【路】车身超出库线 | — | 方 | 不合格 | D3 |
| I08 | 坡道停车不准 | 【路】离定点线超过 50 厘米 | — | 刹（卡点） | 超 50 厘米不合格，以内扣 10 | D2 |
| I09 | 坡道起步后溜 | 【表】车速变负；【镜】车在往后退 | 后溜超 30 厘米不合格（后面是别的教练车） | 手刹（卡点）/ 刹 | 不合格 | D2 |
| I10 | S 弯 / 直角转弯轧线 | 【路】车轮贴着边线 | — | 方 | 不合格 | D2 |
| I11 | 背错点位（按别的考场的点打方向） | 【声】「我在网上看的」 | 全程方向都偏 | 喊 / 教 | 不合格 | D4 |

#### J. 灯光与夜间（9 条，含「灯光模拟考试」节奏小游戏）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| J01 | 夜间不开灯 | 【表】大灯没亮；【路】画面变暗 | 看不见障碍（所有【路】预兆变弱） | 喊 / 代 | 不合格 | D3 |
| J02 | 会车用远光 | 【表】远光灯标亮；【路】对向车闪灯 | 对向司机骂人 | 喊「变近光」/ 代 | 不合格 | D3 |
| J03 | 灯光模拟听错指令 | 【声】考官念完，她拨反了 | — | 考前教（只能练车时纠正） | 不合格 | D3 |
| J04 | 雾天不开雾灯 | 【路】起雾 | 视线变差 | 喊 / 代 | 不合格 | D4 |
| J05 | 超车不交替远近光 | 【表】灯没闪 | — | 喊 | 不合格 | D4 |
| J06 | 过路口用远光 | 【表】远光亮 | — | 喊 | 不合格 | D4 |
| J07 | 下雨不开雨刮 / 开成最快档 | 【路】雨点糊满屏幕 | 视线被挡 | 代 | — | D3 |
| J08 | 把雨刮当转向灯拨 | 【路】雨刮突然刷起来；【声】「哎？」 | 该打的灯没打 | 喊 / 代 | 不合格 | D2 |
| J09 | 灯光操作超时 | 【声】考官念完 5 秒她还在找开关 | — | 考前教 | 不合格 | D3 |

#### K. 心理与注意力（14 条，「状态类」：持续一段时间，放大其他问题）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| K01 | 紧张手抖 | 【手】双手发抖；【脸】冒汗 | D04 画龙概率 ×2 | 抚 | — | D1 |
| K02 | 哼歌走神 | 【脸】闭眼哼歌；【声】最炫民族风 | 所有预兆延迟 0.3 秒出现 | 喊 / 指 | — | D1（王阿姨） |
| K03 | 看手机（导航、消息、直播） | 【手】一只手举手机；【脸】低头 | 预兆全消失 2 秒 | 喊「别看手机」/ 代：没收 | 不合格 | D2 |
| K04 | 低头找东西（口红掉了） | 【脸】弯腰往下看 | 方向跑偏 + 什么都看不到 | 喊「抬头」 | 不合格 | D3 |
| K05 | 转头跟你聊天 | 【脸】转过来看你；【声】「小伙子你结婚没」 | 前方情况看不到 | 喊「看路」 | — | D2 |
| K06 | 过度自信不听话 | 【脸】得意；【声】「阿姨心里有数」 | 本节喊话成功率 −30% | 让她吃一次亏（反而涨熟练度） | — | D3 |
| K07 | 一听喇叭就慌 | 【镜】后车鸣笛 | 紧张 +30，可能引发 D11 急刹 | 抚（预防） | — | D2 |
| K08 | 被考官一句话吓到 | 【声】考官：「你确定？」 | 紧张 +40 | 考前叮嘱 | — | 考试 |
| K09 | 慌了，刹车油门一起踩 | 【脚】两只脚都踩下去 | 车一边轰一边抖 | 刹 + 抚 | 扣 10 | D4 |
| K10 | 打喷嚏 / 虫子飞进车里 | 【声】「阿——」；【脸】闭眼 | 2 秒完全失控 | 方 + 刹 | — | D3 |
| K11 | 腿抽筋 | 【脚】脚僵住；【声】「哎哟哎哟」 | 踏板动不了 | 刹 | — | D4 |
| K12 | 夜间犯困打哈欠 | 【脸】眼睛半闭 | 反应慢 50% | 喊 / 开窗（代） | — | D4 |
| K13 | 太阳晃眼 | 【路】画面泛白；【脸】眯眼 | 【路】预兆变弱 | 代：放下遮阳板 | — | D3 |
| K14 | 后座家长瞎指挥 | 【声】后座：「往左！往左！」 | 她听家长的，不听你的 | 喊「听我的」（血压 +10） | — | D4 |

#### L. 环境突发（14 条，外部触发，考的是她的反应）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| L01 | 公交车后面鬼探头 | 【路】停着的公交车 + 车后露出一只脚 | 行人冲出来 | 刹（要预判） | 不合格 | D3 |
| L02 | 电动车逆行 | 【路】远处一个小黑点越来越近 | 正面相向 | 刹 / 方 | — | D2 |
| L03 | 大鹅 / 鸡 / 狗横穿（已实现大鹅） | 【路】路边有动物在溜达 | 撞到动物 | 刹 | 不合格 | D1 |
| L04 | 广场舞队伍占道 | 【路】音乐声越来越大；【声】「小苹果」 | 队伍走到路中间不走了 | 刹 / 喊「等」 | — | D2 |
| L05 | 碰瓷大爷 | 【路】大爷在路边看你的车，蠢蠢欲动 | 停得不够早，就被「碰」上（赔钱） | 提前刹 | — | D3 |
| L06 | 前车急刹 | 【路】前车尾灯亮 | 追尾 | 刹 | 不合格 | D2 |
| L07 | 后车鸣笛催促 | 【镜】后车贴近闪灯 | 触发 K07 | 抚 | — | D2 |
| L08 | 洒水车 | 【声】《兰花草》音乐；【路】水雾 | 挡风玻璃糊住（引发 J07） | 代：开雨刮 | — | D3 |
| L09 | 施工改道 | 【路】前方路障、箭头指示 | 冲进施工区 | 方 / 刹 | 不合格 | D3 |
| L10 | 救护车来了 | 【镜】后面红蓝灯；【声】鸣笛 | 不让行 | 喊「靠边」/ 方 | 不合格 | D4 |
| L11 | 皮球滚出来（后面跟着小孩） | 【路】一个球滚到路上 | 小孩跟着冲出来 | 刹（看到球就该减速） | 不合格 | D3 |
| L12 | 突然下雨 | 【路】雨点；刹车距离变长 | 所有刹车距离 +30% | 喊「慢点」 | — | D3 |
| L13 | 隔壁教练车失控 | 【路】另一辆教练车蛇形开过来 | 被别人撞 | 刹 / 方 | — | D4 |
| L14 | 送考家长冲进场地送水 | 【路】大妈举着保温杯跑过来 | 场地被打断 | 刹 | 不合格（考场被干扰）| 考试 |

#### M. 离车与收尾（9 条，墨菲时刻高发区）

| ID | 问题 | 预兆 | 不管的后果 | 怎么救 | 考试 | 难度 |
|---|---|---|---|---|---|---|
| M01 | 熄火前不挂空挡 | 【表】档位还在 1 挡 | 车往前一窜 | 代 / 刹 | 扣 10 | D2 |
| M02 | 下车前不拉手刹 | 【表】手刹灯没亮 | 人下车了，车自己溜走（她追车） | 手刹 | 扣 10（溜车不合格） | D1 |
| M03 | 下车不熄火 | 【声】发动机还在响 | — | 喊 | 扣 5 | D1 |
| M04 | 开门不回头看 | 【镜】后面有电动车过来；【手】已经在拉门把手 | 开门杀 | 喊「等一下」 | 不合格 | D2 |
| M05 | 忘关灯 | 【表】大灯还亮 | 第二天电瓶没电（下一节开局打不着火） | 代 | — | D2 |
| M06 | 忘拔钥匙 | 【表】钥匙还插着 | — | 喊 | — | D1 |
| M07 | 车还在滑就解安全带 | 【表】车速不为 0；【手】去按安全带扣 | 急刹时人往前冲 | 喊「先停好」 | 不合格 | D3 |
| M08 | 考完太激动，一脚油门 | 【脸】狂喜；【脚】跺下去 | 撞上考场的雪糕筒 | 刹（考试结束后才能踩） | 不合格（还没下车就不算考完） | 考试 |
| M09 | 锁车把你锁在里面 | 【声】「嘀」一声 | 你被关在车里（纯搞笑，不扣分） | — | — | D2 |

**合计**：A 10 + B 10 + C 10 + D 12 + E 12 + F 13 + G 10 + H 8 + I 11 + J 9 + K 14 + L 14 + M 9 = **142 条**。

### 14.6 难度曲线与「翻车导演」

**难度阶段**（由驾校等级和学员星级共同决定）：

| 阶段 | 解锁的问题 | 出错倍率 | 同时最多问题数 | 预兆提前量 | 虚晃比例 | 连锁概率 | 导演「趁乱」 |
|---|---|---|---|---|---|---|---|
| D1 新手村 | 标 D1 的 20 条 | ×1.0 | 1 | 1.2 秒 | 0% | 0% | 关 |
| D2 上手 | +52 条（累计 72） | ×1.3 | 2 | 1.0 秒 | 10% | 10% | 关 |
| D3 熟练 | +45 条（累计 117） | ×1.7 | 2 | 0.85 秒 | 15% | 20% | 开（×1.5） |
| D4 老司机 | +22 条（累计 139） | ×2.2 | 3 | 0.7 秒 | 20% | 30% | 开（×2） |
| D5 金牌教练 | 全部 139 条（另有 3 条考试专属） | ×2.8 | 3 | 0.6 秒 | 25% | 40% | 开（×2.5） |
| D6 地狱模式 | 全部 + 学员自带 2 个「顽固习惯」 | ×3.5 | 4 | 0.5 秒 | 30% | 50% | 开（×3） |

**单个问题的出现概率**：
`p = base × 阶段倍率 × 性格系数 × (1 + 紧张/100) × (1 − 0.8 × 熟练度) × 状态加成`

- **熟练度按问题分开记**：一节课只能重点教几个问题，142 个不可能全教会。这正是「防不胜防」的根本原因。
- **状态加成**：K 类问题在生效期间放大其他问题，例如看手机时 D03 跑偏 ×3。

**翻车导演**（类似《求生之路》的 AI 导演，节奏是起伏的，不是均匀发牌）：
1. **紧张度曲线**：导演记录你的「忙碌值」（手、脚、嘴占用了几个，最近 3 秒救了几次）。
2. **趁乱**（D3 起）：你的手被占住时，下一个问题优先从「只有手能救」以外的通道出，比如你在抢方向盘，就来一个只能靠喊话或副刹救的问题，概率 × 表中倍率。
3. **喘口气**：连续救了 3 次之后，强制给 3 秒空窗。不让人一直紧绷，也让下一波更有冲击力。
4. **高潮点**：每节课安排 1 个「三连」节点，例如路口同时出现黄灯、电动车和她在看手机。

### 14.7 连锁反应（按下葫芦浮起瓢）

| 起因 | 引发 | 说明 |
|---|---|---|
| 你猛踩副刹 | K07 慌 → B01 熄火 | 救下来了，但她吓到了 |
| 坡道熄火 B01 | I09 后溜 | 熄火 = 没动力 → 溜车，你的手要立刻去拉手刹 |
| 抢方向盘太猛 | G03 车身甩 → K01 手抖 | 修正过头也是问题 |
| 喊话失败 | D01 油门当刹车 | 已实现：吼慌了一脚油门 |
| A03 后视镜没调 | G02、E10、M04 概率 ×2 | 开头的小问题，后面才爆 |
| K03 看手机 | D03 跑偏 + F01 闯红灯 | 一个分心，两个后果 |
| L08 洒水车 | J07 雨刮 → J08 拨错成转向灯 | 一路连到灯光问题 |
| D06 龟速 | L07 后车鸣笛 → K07 慌 → D11 急刹 → 被追尾 | 四连 |
| H04 不拉手刹 | M02 下车溜车 | 停车时漏了，离车时才爆 |
| M05 忘关灯 | 下一节开局 A 类问题：打不着火 | 跨节连锁 |
| L12 下雨 | 刹车距离 +30% → 你的「卡点」全部要提前 | 改变你的手感 |
| 你代劳太多 | 依赖 +1 → 考试时该问题概率 +15% | 帮她做的，她就不会 |

### 14.8 墨菲时刻（考试专属）

考试 = 3~5 个常规考点 + **2 个墨菲时刻**：
1. **没练过的**：从熟练度最低、或练车时从没出现过的问题里抽 1 个（「考场特供」）。
2. **最后一刻**：考试结束前（靠边停车、离车阶段），M 类问题概率 ×2。她以为考完了，一放松就忘拉手刹。
3. **考官干扰**：考官的指令或语气触发 K08（紧张 +40）。
4. **考前叮嘱**：考试前一晚可以叮嘱 1 件事，对应问题的概率 −70%。玩家要猜墨菲时刻会落在哪。

结算时显示「翻车时间线」：考试全程每个问题的出现点，挂科的那一条高亮，再附一句她的台词。玩家会知道：要是早点教她 M02 就好了。

### 14.9 公平底线（防不胜防，但不是随机暴毙）

1. **必有预兆**：每个问题至少一个预兆通道，最短提前 0.5 秒（D6）。
2. **必有解法**：每个问题至少一种手段能救；同时出现的「致命级」（会撞车的）问题最多 2 个，且不会都只能用同一部位救。
3. **必能教会**：每个问题都有熟练度，练车时她在你喊话或指点后自己做对一次，熟练度 +0.25。
4. **必能复盘**：挂科、撞车都有回放和时间线，标出「这里有预兆」。
5. **扣分可容错**：科目三 90 分及格。扣 10 分的问题允许漏 1 个，不合格级的一个都不能漏。玩家要学会**分轻重**：先救致命的，再管扣分的。

### 14.10 学员性格 × 问题倾向

| 学员 | 高发（×2.5） | 中发（×1.5） | 很少（×0.3） | 招牌问题 |
|---|---|---|---|---|
| 王阿姨 | D01 D02 K02 J08 | A01 B01 K05 | G09 F03 | 油门当刹车、哼歌走神 |
| 外卖小哥 | F03 D05 G09 G04 | K03 E07 B04 | B09 D06 | 黄灯抢行、被超车就飙 |
| 赛车游戏玩家 | E02 E03 G03 D05 | B02 C02 | D06 F10 | 过弯想漂移 |
| 网红主播 | K03 D10 K05 | D03 F01 | A01 | 单手开车直播 |
| 胆小学霸 | D11 B09 F10 D06 | K07 K01 I04 | D05 F03 | 闭眼急刹、绿灯不走 |
| 富二代 | K06 G07 D05 | E07 G01 | B09 | 不听喊话（喊话成功率 −40%） |
| 退休大爷 | D06 C05 M03 | A06 E08 | D05 G09 | 慢、忘关转向灯 |

性格系数作用在该学员的全部问题上；招牌问题在 D1 就会出现，不受难度解锁限制。

### 14.11 计分

| 场合 | 怎么算 | 结果 |
|---|---|---|
| 练车 | 教学分 = 本节所有问题熟练度的提升总和；撞车、气晕另算 | 1~3 星，解锁下一节 |
| 科目二 | 100 分起扣，按 14.5「考试」一栏 | ≥80 分通过 |
| 科目三 | 100 分起扣 | ≥90 分通过 |
| 血压 | 沿用 v0.1：撞车 +30，抢刹 +4，子弹时间每秒 +6 | 爆表 = 气晕 |

### 14.12 实现分期

| 版本 | 系统 | 问题（条） | 新画面 |
|---|---|---|---|
| v0.2 | 问题数据表 + 熟练度 + 翻车导演 + 连锁；手段：喊话轮盘、指点、代劳、拉手刹、抢方向盘 | A、B、D、H、K、M（63 条） | 仪表条、后视镜小窗、方向盘双手 |
| v0.3 | 科目三路考：路口、信号灯、变道、夜间；灯光模拟节奏小游戏；考试扣分制 | C、E、F、G、J、L（68 条） | 路口与信号灯、对向车道、夜间与雨天滤镜 |
| v0.4 | 科目二场地（正俯视）；墨菲时刻；考前叮嘱；翻车时间线 | I（11 条）+ 全部调优 | 场地俯视图、回放时间线 |
| v0.5 | 7 个学员全部上线；D1~D6 难度阶段；驾校经营 | 性格矩阵 | 学员图鉴、驾校主界面 |

v0.2 的代码改动重点是把 `Drive.lua` 里写死的「停车线 / 大鹅」两种考点，改成「问题表驱动」：每个问题是一条配置，导演负责安排出场时机，判定走统一流程。这样以后加问题只需要加表。
