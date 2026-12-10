-- Config.lua
-- 数值、文案、配色、7位学员、驾校升级、灯光模拟与兑换码配置（配置与逻辑分离）。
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
    hair       = { 104, 58, 82, 255 },
    lips       = { 214, 40, 66, 255 },
    blouse     = { 214, 64, 74, 255 },
    gold       = { 255, 204, 64, 255 },
    -- 语义
    good       = { 96, 210, 120, 255 },
    warn       = { 255, 160, 60, 255 },
    bad        = { 236, 72, 72, 255 },
    perfect    = { 255, 210, 64, 255 },
    teal       = { 52, 148, 164, 255 },
    grey       = { 150, 154, 164, 255 },
    text       = { 255, 252, 244, 255 },
    textDim    = { 188, 194, 208, 255 },
}

---------------------------------------------------------------------------
-- 一局的结构（兼容 v0.1 与 v0.2~v0.5 模式）
---------------------------------------------------------------------------
Config.LESSONS = 3
Config.LESSON_PLAN = {
    { "line", "goose", "line", "goose" },
    { "goose", "line", "line", "goose" },
    { "line", "goose", "goose", "line" },
}
Config.EXAM_PLAN = { "line", "goose", "line" }

Config.MODES = {
    sub3 = { key = "sub3", name = "科目三路考", lessons = 3, passScore = 90, desc = "路口信号灯 · 变道夜间 · 90分及格" },
    sub2 = { key = "sub2", name = "科目二场地", lessons = 3, passScore = 80, desc = "倒库侧方 · 坡道S弯 · 80分及格" },
}

---------------------------------------------------------------------------
-- 车辆与路面
---------------------------------------------------------------------------
Config.CAR_LEN = 4.5
Config.CAR_HALF_W = 0.9
Config.ROAD_HALF_W = 2.6
Config.CRUISE = 8.0              -- ≈29 km/h
Config.CRUISE_ACCEL = 2.2
Config.GAS_ACCEL = 2.8
Config.V_MAX = 13.0
Config.COAST_DECEL = 0.4
Config.SOFT_DECEL = 4.0
Config.HARD_DECEL = 7.0
Config.COACH_DECEL = 8.5
Config.SOFT_GAP = 1.5
Config.LATE_GAP = 0.4

Config.SPAWN_AHEAD = 50
Config.FIRST_SPAWN = 44
Config.START_SPAWN = 30        -- 起步考点：车还在低速，近距离就给"起步"问题
Config.NOTICE_DIST = 36
Config.SUDDEN_DIST = 27
Config.DECIDE_DIST = 25
Config.HOLD_AFTER_STOP = 0.9
Config.HOLD_AFTER_CRASH = 1.4
Config.END_DRIVE = 1.6

Config.GAS_DELAY = 0.95
Config.FREEZE_DELAY = 0.85
Config.YELL_REACT = 0.45

Config.PERFECT_GAP = 1.5
Config.GOOD_GAP = 4.0

-- 碰撞探针补偿：car.s 对应渲染 z=Z_FRONT(8.0)，但车贴图顶部（玩家眼中的「车头」）
-- 实际投影在 z≈5.35，两者相差约 2.65m。旧逻辑用探针点撞车，视觉上会提前 2.65m 判定。
-- 判定 / 停车间距 / 子弹时间统一用 (e.s - car.s + CAR_PROBE)，即「视觉车头到障碍物」的真实距离。
Config.CAR_PROBE = 2.65

Config.SLOWMO_U = 3.0
Config.SLOWMO_V = 2.5
Config.SLOWMO_SCALE = 0.3

-- 红灯 / 斑马线：停稳后必须等待的秒数（等红灯的体感节拍）
Config.LIGHT_WAIT = 1.8
Config.CROSSWALK_WAIT = 1.5
Config.PED_SPEED = 2.2
Config.LIGHT_YELLOW_DIST = 30        -- 绿灯接近到这个距离变黄（过还是不过）
Config.LIGHT_RED_DIST = 18            -- 黄灯接近到这个距离变红
Config.PED_TRIGGER_DIST = 26
Config.LIGHT_RED_SHARE = 0.5          -- 路口一开始就是红灯的比例（其余为绿灯，接近时才变）
Config.STOP_APPROACH = 14             -- 距停止线多少米内开始减速 / 判定停稳

---------------------------------------------------------------------------
-- 7 名学员（GDD §14.10 性格矩阵）
---------------------------------------------------------------------------
Config.STUDENT_ORDER = { "auntie", "grandpa", "delivery", "nerd", "streamer", "racer", "rich" }

Config.STUDENTS = {
    auntie = {
        key = "auntie",
        name = "王阿姨",
        shortName = "王阿姨",
        age = "56岁",
        title = "广场舞领队",
        traits = { "油门当刹车", "爱哼歌", "心大" },
        intro = "小伙子，阿姨开车可稳了！",
        skill = 10,
        tension = 25,
        failGas = 0.7,
        unlockTier = 1,
        yellPenalty = 0,
        high = { D01 = true, D02 = true, K02 = true, J08 = true },
        mid  = { A01 = true, B01 = true, K05 = true },
        low  = { G09 = true, F03 = true },
        signature = { D01 = true, K02 = true },
    },
    grandpa = {
        key = "grandpa",
        name = "张大爷",
        shortName = "张大爷",
        age = "68岁",
        title = "退休老干部",
        traits = { "龟速稳健", "忘关转向灯", "慈祥慢热" },
        intro = "不急不急，安全第一嘛。",
        skill = 18,
        tension = 18,
        failGas = 0.35,
        unlockTier = 1,
        yellPenalty = 0,
        high = { D06 = true, C05 = true, M03 = true },
        mid  = { A06 = true, E08 = true },
        low  = { D05 = true, G09 = true },
        signature = { D06 = true, M03 = true },
    },
    delivery = {
        key = "delivery",
        name = "外卖小哥",
        shortName = "外卖哥",
        age = "24岁",
        title = "金牌骑手",
        traits = { "黄灯抢行", "被超就飙", "手速贼快" },
        intro = "还有两分钟超时，冲鸭！",
        skill = 22,
        tension = 30,
        failGas = 0.8,
        unlockTier = 2,
        yellPenalty = 0.05,
        high = { F03 = true, D05 = true, G09 = true, G04 = true },
        mid  = { K03 = true, E07 = true, B04 = true },
        low  = { B09 = true, D06 = true },
        signature = { F03 = true, G09 = true },
    },
    nerd = {
        key = "nerd",
        name = "胆小学霸",
        shortName = "学霸妹",
        age = "19岁",
        title = "刷题满分级",
        traits = { "闭眼急刹", "绿灯发呆", "一慌就抖" },
        intro = "科一我考了100分，但真车好可怕…",
        skill = 14,
        tension = 48,
        failGas = 0.25,
        unlockTier = 2,
        yellPenalty = 0.1,
        high = { D11 = true, B09 = true, F10 = true, D06 = true },
        mid  = { K07 = true, K01 = true, I04 = true },
        low  = { D05 = true, F03 = true },
        signature = { D11 = true, F10 = true },
    },
    streamer = {
        key = "streamer",
        name = "网红主播",
        shortName = "小主播",
        age = "22岁",
        title = "百万粉丝",
        traits = { "单手直播", "看弹幕分心", "爱聊天" },
        intro = "家人们点点关注，今天练科三！",
        skill = 16,
        tension = 22,
        failGas = 0.55,
        unlockTier = 3,
        yellPenalty = 0.1,
        high = { K03 = true, D10 = true, K05 = true },
        mid  = { D03 = true, F01 = true },
        low  = { A01 = true },
        signature = { K03 = true, D10 = true },
    },
    racer = {
        key = "racer",
        name = "赛车玩家",
        shortName = "模拟车手",
        age = "21岁",
        title = "方向盘外设党",
        traits = { "过弯想漂移", "猛打猛回", "弹射起步" },
        intro = "教练放心，秋名山我跑进两分！",
        skill = 24,
        tension = 20,
        failGas = 0.85,
        unlockTier = 3,
        yellPenalty = 0.12,
        high = { E02 = true, E03 = true, G03 = true, D05 = true },
        mid  = { B02 = true, C02 = true },
        low  = { D06 = true, F10 = true },
        signature = { E02 = true, G03 = true },
    },
    rich = {
        key = "rich",
        name = "任性少爷",
        shortName = "少爷",
        age = "23岁",
        title = "不差钱学员",
        traits = { "不听喊话", "爱超速", "蜜汁自信" },
        intro = "挂了就重交报名费呗，多大点事。",
        skill = 15,
        tension = 15,
        failGas = 0.75,
        unlockTier = 4,
        yellPenalty = 0.40,               -- 喊话成功率 -40%（GDD §14.10）
        high = { K06 = true, G07 = true, D05 = true },
        mid  = { E07 = true, G01 = true },
        low  = { B09 = true },
        signature = { K06 = true, G07 = true },
    },
}
Config.STUDENT = "auntie"

-- p(做对) = clamp(P_BASE + P_SKILL·S − P_TENSION·T − P_DEP·D + eventBonus, P_MIN, P_MAX)
Config.P_BASE, Config.P_SKILL, Config.P_TENSION, Config.P_DEP = 0.06, 0.0105, 0.004, 0.04
Config.P_MIN, Config.P_MAX = 0.04, 0.95
Config.LATE_SHARE_BASE, Config.LATE_SHARE_SKILL, Config.LATE_SHARE_MIN = 0.45, 0.003, 0.1
Config.TENSION_DECAY = 3.0
Config.EXAM_TENSION = 25

Config.EVENT_SMART_BONUS = {
    line        = 0.20,
    park_exit   = 0.20,
    bus_stop    = 0.10,
    reverse_bay = 0.16,
    parallel    = 0.16,
    slope       = 0.12,
    scurve      = 0.16,
    night_road  = 0.05,
    goose       = 0.0,
    intersection = 0.0,
    lane_change = 0.0,
}
Config.SUDDEN_EVENTS = {
    goose        = true,
    lane_change  = true,
    bus_stop     = true,
}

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
-- 驾校经营：等级与 5 项教练车真实升级
---------------------------------------------------------------------------
Config.SCHOOL_LEVELS = {
    { lv = 1, repNeed = 0,   maxTier = 1, title = "路边小驾校" },
    { lv = 2, repNeed = 40,  maxTier = 2, title = "社区训练场" },
    { lv = 3, repNeed = 100, maxTier = 3, title = "示范驾校" },
    { lv = 4, repNeed = 180, maxTier = 4, title = "星级驾培" },
    { lv = 5, repNeed = 280, maxTier = 5, title = "金牌驾校" },
    { lv = 6, repNeed = 420, maxTier = 6, title = "传奇总教头" },
}

Config.UPGRADE_ORDER = { "big_brake", "aroma", "mirror_pro", "thermos", "horn_calm" }
Config.UPGRADES = {
    big_brake = {
        id = "big_brake",
        name = "加宽副刹",
        icon = "grab",
        maxLv = 3,
        costs = { 120, 260, 480 },
        perLv = 1.2,                     -- 副刹制动力 +1.2 m/s² / 级
        desc = "副刹制动力每级+1.2m/s²，卡点救场更稳",
    },
    aroma = {
        id = "aroma",
        name = "车载香薰",
        icon = "calm",
        maxLv = 3,
        costs = { 100, 220, 420 },
        perLv = 6,                       -- 每节起始血压更低 + 慢镜增压减缓
        desc = "学员紧张回落加速，每节额外降压6点",
    },
    mirror_pro = {
        id = "mirror_pro",
        name = "广角后视镜",
        icon = "point",
        maxLv = 3,
        costs = { 110, 240, 440 },
        perLv = 0.20,                    -- 预兆提前量 +0.20s / 级
        desc = "全部问题预兆提前0.20秒出现，读人更从容",
    },
    thermos = {
        id = "thermos",
        name = "大号保温杯",
        icon = "tea",
        maxLv = 3,
        costs = { 140, 280, 520 },
        perLv = 10,                      -- 枸杞茶降压 +10 / 级（Lv3 额外+1杯）
        desc = "枸杞茶降压每级+10，满级每节多带1杯",
    },
    horn_calm = {
        id = "horn_calm",
        name = "温柔喊话器",
        icon = "yell",
        maxLv = 3,
        costs = { 130, 260, 500 },
        perLv = 0.06,                    -- 喊话成功率 +6% / 级，紧张涨幅-3/级
        desc = "喊话成功率每级+6%，安抚效果更佳",
    },
}

---------------------------------------------------------------------------
-- 科目三夜间灯光模拟 5 道经典指令
---------------------------------------------------------------------------
Config.LIGHT_SIM_PROMPTS = {
    { text = "请开启前照灯",         expect = "low",    wrong = "off" },
    { text = "夜间同方向近距离跟车", expect = "low",    wrong = "high" },
    { text = "夜间通过急弯坡路",     expect = "flash",  wrong = "high" },
    { text = "夜间在无照明道路行驶", expect = "high",   wrong = "low" },
    { text = "雾天行驶请开灯",       expect = "fog",    wrong = "high" },
}

---------------------------------------------------------------------------
-- 考前叮嘱可选大类（6 大高频墨菲区）
---------------------------------------------------------------------------
Config.REMIND_TOPICS = {
    { cat = "M", name = "离车拉手刹", icon = "handbrake", desc = "防下车忘拉手刹/开门杀" },
    { cat = "J", name = "夜间灯光",   icon = "doit",      desc = "防远近光用错或超时" },
    { cat = "F", name = "路口让行",   icon = "flag",      desc = "防闯红灯、斑马线不让" },
    { cat = "G", name = "变道看镜",   icon = "point",     desc = "防不打灯、不看后视镜" },
    { cat = "I", name = "场地看点",   icon = "steer",     desc = "防倒库侧方坡道失误" },
    { cat = "K", name = "心态别慌",   icon = "calm",      desc = "防看手机、考官吓唬" },
}

---------------------------------------------------------------------------
-- 兑换码（纯本地可离线核验，防重复领取）
---------------------------------------------------------------------------
Config.REDEEM_CODES = {
    JIAXIAO666 = { money = 300, rep = 25, label = "驾校资金+300 · 口碑+25" },
    JINPAI888  = { money = 500, rep = 40, label = "驾校资金+500 · 口碑+40" },
    GOUQICHA   = { money = 200, rep = 15, label = "枸杞补给资金+200 · 口碑+15" },
}

---------------------------------------------------------------------------
-- 结果表
---------------------------------------------------------------------------
Config.OUTCOMES = {
    self    = { skill = 14, tension = -10, bp = -8, banner = "她自己停住了", color = "good" },
    yell    = { skill = 10, tension = 0,   bp = -3, banner = "听指挥 停住了", color = "good" },
    point   = { skill = 11, tension = -4,  bp = -4, banner = "指点化解！",   color = "good" },
    doit    = { skill = 0,  tension = 2,   bp = 2,  banner = "教练代劳了…", color = "warn", dep = 1 },
    perfect = { skill = 3,  tension = 10,  bp = -6, banner = "完美救场！",   color = "perfect" },
    save    = { skill = 2,  tension = 6,   bp = -2, banner = "救下了",       color = "text" },
    early   = { skill = 1,  tension = 2,   bp = 0,  banner = "救早了",       color = "grey" },
    violation = { skill = 0, tension = 18,  bp = 18, banner = "违规通过！",   color = "bad" },
    grab    = { skill = 0,  tension = 4,   bp = 4,  banner = "抢刹了…",     color = "warn", dep = 1 },
    crash   = { skill = 0,  tension = 25,  bp = 30, banner = "撞了！",       color = "bad" },
}
Config.STAT_ORDER = { "perfect", "self", "grab", "crash" }
Config.STAT_NAMES = { perfect = "完美救场", self = "自己停住", grab = "抢刹", crash = "撞车" }

---------------------------------------------------------------------------
-- 台词（≤12 字）
---------------------------------------------------------------------------
Config.LINES = {
    hum          = "最炫民族风~",
    start        = "起步咯稳得很~",
    noticeStatic = "前面有障碍，慢点…",
    noticeGoose  = "哎哟哪来的大鹅！",
    noticeSignal = "呀！突然变红灯！",
    noticeBus    = "哎呀大车突然切出！",
    decideOk     = "看到了看到了",
    decideLate   = "等等…再近点再踩！",
    searchBrake  = "糟了哪个是刹车？！",
    searchFreeze = "诶？刹车踩不到？！",
    decideGas    = "坏了踩成油门了！！",
    freeze       = "啊啊腿僵了踩不动！",
    self         = "我自己能停的~",
    yellOk       = "好好好听你的！",
    yellBad      = "你别吼我慌了！",
    calm         = "呼…不慌了~",
    grab         = "我自己能停的！",
    crashLine    = "这桶自己跑过来的",
    crashGoose   = "这鹅碰瓷！",
    saved        = "哎哟吓死我了",
    idleBrake    = "干嘛突然踩刹？",
    exam         = "考官好请多关照~",
    examLock     = "考试不能碰副刹！",
    examDoitLock = "考试不能代劳！",
}

return Config
