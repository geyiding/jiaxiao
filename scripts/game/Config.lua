-- Config.lua
-- 数值、文案、配色集中在这里（配置和逻辑分离）。单位：米、秒、米/秒。
-- 方案文档：docs/GDD.md

local Config = {}

---------------------------------------------------------------------------
-- 配色（Style Bible「驾校喜剧 · 阳光训练场」）
---------------------------------------------------------------------------
Config.PAL = {
    ink        = { 42, 38, 51, 255 },      -- 统一描边：深墨蓝
    bgDeep     = { 30, 34, 46, 255 },      -- 整体底色
    panel      = { 44, 50, 66, 255 },
    panelDark  = { 32, 36, 48, 255 },
    -- 场地
    skyTop     = { 120, 186, 236, 255 },
    skyLow     = { 206, 232, 246, 255 },
    grass      = { 128, 186, 92, 255 },
    grassDark  = { 104, 160, 74, 255 },
    asphalt    = { 132, 136, 146, 255 },
    asphaltDk  = { 118, 122, 132, 255 },
    lineYellow = { 250, 206, 60, 255 },
    lineWhite  = { 246, 246, 240, 255 },
    cone       = { 250, 120, 40, 255 },
    building   = { 244, 236, 220, 255 },
    -- 车
    carWhite   = { 248, 248, 244, 255 },
    carShade   = { 204, 208, 214, 255 },
    carRed     = { 222, 58, 58, 255 },
    glass      = { 70, 96, 128, 255 },
    tyre       = { 40, 40, 46, 255 },
    -- 人
    skin       = { 255, 214, 182, 255 },
    skinShade  = { 236, 182, 150, 255 },
    hair       = { 104, 58, 82, 255 },     -- 紫棕色泡面卷
    lips       = { 214, 40, 66, 255 },
    blouse     = { 214, 64, 74, 255 },
    gold       = { 255, 204, 64, 255 },
    -- 语义
    good       = { 96, 210, 120, 255 },    -- 学员自己做对
    warn       = { 255, 160, 60, 255 },    -- 抢刹 / 警告
    bad        = { 236, 72, 72, 255 },     -- 撞车 / 危险
    perfect    = { 255, 210, 64, 255 },    -- 完美救场 / 奖励
    grey       = { 150, 154, 164, 255 },
    text       = { 255, 252, 244, 255 },
    textDim    = { 188, 194, 208, 255 },
}

---------------------------------------------------------------------------
-- 一局的结构
---------------------------------------------------------------------------
Config.LESSONS = 3                              -- 练车节数
Config.LESSON_PLAN = {                          -- 每节的考点顺序
    { "line", "goose", "line", "goose" },
    { "goose", "line", "line", "goose" },
    { "line", "goose", "goose", "line" },
}
Config.EXAM_PLAN = { "line", "goose", "line" }  -- 考试考点

---------------------------------------------------------------------------
-- 车辆与路面
---------------------------------------------------------------------------
Config.CAR_LEN = 4.5
Config.CAR_HALF_W = 0.9
Config.ROAD_HALF_W = 2.6
Config.CRUISE = 8.0              -- 学员巡航速度（≈29 km/h）
Config.CRUISE_ACCEL = 2.2
Config.GAS_ACCEL = 2.8           -- 油门当刹车：一脚到底
Config.V_MAX = 13.0
Config.COAST_DECEL = 0.4         -- 吓懵了：脚悬空滑行
Config.SOFT_DECEL = 4.0          -- 学员正常刹车
Config.HARD_DECEL = 7.0          -- 学员晚刹 / 被吼后猛踩
Config.COACH_DECEL = 8.5         -- 副刹
Config.SOFT_GAP = 1.5            -- 学员稳停时的目标间距
Config.LATE_GAP = 0.4            -- 学员晚刹时的目标间距

Config.SPAWN_AHEAD = 50          -- 考点出现在车头前方多少米
Config.FIRST_SPAWN = 44
Config.DECIDE_DIST = 24          -- 剩余多少米时学员做决定
Config.HOLD_AFTER_STOP = 0.9     -- 停住后等多久再起步
Config.HOLD_AFTER_CRASH = 1.4
Config.END_DRIVE = 1.6           -- 最后一个考点之后再开多久结束本节

-- 学员做决定之后的动作延迟
Config.GAS_DELAY = 0.45          -- 油门当刹车：多久后一脚跺下去
Config.FREEZE_DELAY = 0.3
Config.YELL_REACT = 0.45         -- 被吼之后多久踩下去（再加 T×0.004）

-- 结果判定（停车间距，米）
Config.PERFECT_GAP = 1.5
Config.GOOD_GAP = 4.0

-- 子弹时间：副刹余量 < SLOWMO_U 米且车速 > SLOWMO_V 时触发
Config.SLOWMO_U = 3.0
Config.SLOWMO_V = 2.5
Config.SLOWMO_SCALE = 0.3

---------------------------------------------------------------------------
-- 学员（性格数据驱动，后续加学员只加表）
---------------------------------------------------------------------------
Config.STUDENTS = {
    auntie = {
        name = "王阿姨",
        age = "56岁",
        traits = { "油门当刹车", "爱哼歌", "心大" },
        intro = "小伙子，阿姨开车可稳了！",
        skill = 10,
        tension = 25,                -- 性格基线（空闲时回落到这里）
        failGas = 0.7,               -- 做错时：油门当刹车 vs 吓懵
    },
}
Config.STUDENT = "auntie"

-- p(做对) = clamp(P_BASE + P_SKILL·S − P_TENSION·T − P_DEP·D, P_MIN, P_MAX)
Config.P_BASE, Config.P_SKILL, Config.P_TENSION, Config.P_DEP = 0.06, 0.0105, 0.004, 0.04
Config.P_MIN, Config.P_MAX = 0.04, 0.95
Config.LATE_SHARE_BASE, Config.LATE_SHARE_SKILL, Config.LATE_SHARE_MIN = 0.45, 0.003, 0.1
Config.TENSION_DECAY = 3.0       -- 每秒向基线回落
Config.EXAM_TENSION = 25         -- 考试紧张加成

---------------------------------------------------------------------------
-- 教练操作
---------------------------------------------------------------------------
Config.YELL_TENSION = 18
Config.YELL_BP = 4
Config.YELL_COOLDOWN = 1.5
Config.YELL_OK_BASE, Config.YELL_OK_T, Config.YELL_OK_MIN = 0.92, 0.007, 0.25
Config.CALM_TENSION = 25
Config.CALM_BP = 2
Config.CALM_COOLDOWN = 5.0
Config.TEA_BP = 30
Config.TEA_PER_LESSON = 1

---------------------------------------------------------------------------
-- 血压（教练血条）
---------------------------------------------------------------------------
Config.BP_START = 115
Config.BP_MAX = 200
Config.BP_MIN = 100
Config.BP_SLOWMO_PER_SEC = 6
Config.BP_LESSON_RECOVER = 15

---------------------------------------------------------------------------
-- 结果表
---------------------------------------------------------------------------
Config.OUTCOMES = {
    self    = { skill = 14, tension = -10, bp = -8, banner = "她自己停住了", color = "good" },
    yell    = { skill = 10,  tension = 0,   bp = -3, banner = "听指挥 停住了", color = "good" },
    perfect = { skill = 3,  tension = 10,  bp = -6, banner = "完美救场！", color = "perfect" },
    save    = { skill = 2,  tension = 6,   bp = -2, banner = "救下了", color = "text" },
    early   = { skill = 1,  tension = 2,   bp = 0,  banner = "救早了", color = "grey" },
    grab    = { skill = 0,  tension = 4,   bp = 4,  banner = "抢刹了…", color = "warn", dep = 1 },
    crash   = { skill = 0,  tension = 25,  bp = 30, banner = "撞了！", color = "bad" },
}
Config.STAT_ORDER = { "perfect", "self", "grab", "crash" }   -- 结算页 2×2 网格
Config.STAT_NAMES = { perfect = "完美救场", self = "自己停住", grab = "抢刹", crash = "撞车" }

---------------------------------------------------------------------------
-- 台词（≤12 字）
---------------------------------------------------------------------------
Config.LINES = {
    hum      = "最炫民族风~",          -- 音符用 NanoVG 画，不依赖字体字形
    start    = "阿姨起步咯~",
    decideOk = "看到了看到了",
    decideGas = "哎呀哪个是刹车",
    freeze   = "啊啊啊啊",
    self     = "阿姨稳得很~",
    yellOk   = "凶什么凶！",
    yellBad  = "你别吼我！",
    calm     = "好嘞~",
    grab     = "我自己能停的！",
    crashLine = "这桶自己跑过来的",
    crashGoose = "这鹅碰瓷！",
    saved    = "哎哟吓死我了",
    idleBrake = "干嘛呀？",
    exam     = "考官好~",
    examLock = "考试不能碰！",
}

return Config
