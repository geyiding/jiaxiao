# 驾校教练模拟器 · 游戏方案（GDD v0.1）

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
