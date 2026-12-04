-- tests/test_logic.lua
-- 全量纯逻辑与数值平衡验证：
--   1. v0.1 判定基线（稳停 / 晚刹 / 油门当刹车 / 吓懵 / 抢刹 / 完美救场 / 喊停 / 子弹时间）
--   2. v0.2~v0.5 142 条问题完整性校验 + 7 种教练手段 + 翻车导演 + 12 连锁反应 + 科目二/三 + 灯光模拟 + 墨菲时刻
--   3. 7 位学员、5 项真实改装升级、双端存档与换设备防覆盖、兑换码、更新公告未读红点、违禁词扫描
--   4. 蒙特卡洛跨打法平衡验证（N = 80）

package.path = "scripts/?.lua;tests/?.lua;" .. package.path
local Stubs = require("stubs")
local realPrint = print
print = function() end

local Config = require("game/Config")
local Problems = require("game/Problems")
local Student = require("game/Student")
local Director = require("game/Director")
local School = require("game/School")
local SaveManager = require("game/SaveManager")
local UpdateNotes = require("data/UpdateNotes")
local Drive = require("game/Drive")
local Game = require("game/Game")

local pass, fail = 0, 0
local function check(name, cond, extra)
    if cond then
        pass = pass + 1
    else
        fail = fail + 1
        realPrint("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""))
    end
end

local DT = 1 / 30

---------------------------------------------------------------------------
-- 1. 142 条问题表完整性与违禁词检查
---------------------------------------------------------------------------
check("exactly 142 problems", #Problems.LIST == 142, #Problems.LIST)
do
    local seen = {}
    local validYell = {}
    for _, cmd in ipairs(Problems.YELL_CMDS) do validYell[cmd] = true end
    local BANNED = { "老虎机", "赌局", "豪赌", "庄家", "筹码", "777", "Jackpot", "轮盘", "拉霸", "水果机", "抽奖", "摇奖", "开奖", "押注", "下注", "赔率", "梭哈", "抽卡", "大满贯", "红包", "提现" }
    local bannedHit = nil
    local missingYell = nil
    for _, p in ipairs(Problems.LIST) do
        assert(not seen[p.id], "duplicate id: " .. p.id)
        seen[p.id] = true
        if not validYell[p.yellCmd] then missingYell = p.id .. ":" .. tostring(p.yellCmd) end
        for _, bw in ipairs(BANNED) do
            if p.name:find(bw, 1, true) or p.line:find(bw, 1, true) then bannedHit = p.id .. ":" .. bw end
        end
    end
    check("all problem IDs unique", true)
    check("all yellCmd in 21-command set", missingYell == nil, missingYell)
    check("zero banned gambling words in Problems", bannedHit == nil, bannedHit)
end

---------------------------------------------------------------------------
-- 2. v0.1 核心判定回归
---------------------------------------------------------------------------
local function runOne(intent, coach, opts)
    opts = opts or {}
    local st = Student.New("auntie")
    st.Roll = function() return intent end
    local got
    local d = Drive.New(st, "lesson", { opts.kind or "line" }, function(k) got = got or k end, { v2Enabled = false })
    d.car.v = Config.CRUISE
    for _ = 1, 30 * 20 do
        if coach then coach(d) end
        d:Update(DT)
        if got then break end
    end
    return got, d
end

local function perfectBrake(d)
    local e = d.cur
    if not e or e.state ~= "decided" then return end
    local u = (e.s - d.car.s) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
    if u <= 0.7 then d.coachBrake = true end
end
local function earlyBrake(d)
    if d.cur and d.cur.state == "decided" then d.coachBrake = true end
end

check("good, no touch -> self", runOne("good") == "self")
check("late, no touch -> self", runOne("late") == "self")
check("gas, no touch -> crash", runOne("gas") == "crash")
check("freeze, no touch -> crash", runOne("freeze") == "crash")
check("goose gas -> crash", runOne("gas", nil, { kind = "goose" }) == "crash")
check("gas + perfect brake -> perfect", runOne("gas", perfectBrake) == "perfect")
check("gas + early brake -> early", runOne("gas", earlyBrake) == "early")
check("good + early brake -> grab", runOne("good", earlyBrake) == "grab")

-- 2.1 静态障碍智能加成 + 提前觉察 + 找刹车动画过渡 + 突发大鹅冲出
do
    local st = Student.New("auntie")
    local pLine = st:PSuccess(0, Config.EVENT_SMART_BONUS.line)
    local pGoose = st:PSuccess(0, Config.EVENT_SMART_BONUS.goose)
    check("static line has higher smart success than sudden goose", pLine > pGoose + 0.10, pLine - pGoose)

    -- 静态桩桶在 36m 提前进入 noticed + focus
    local st2 = Student.New("auntie")
    local dNotice = Drive.New(st2, "lesson", { "line" }, nil, { v2Enabled = false })
    dNotice.car.v = Config.CRUISE
    local sawFocusBeforeDecide = false
    for _ = 1, 30 * 10 do
        dNotice:Update(DT)
        if dNotice.cur and dNotice.cur.state == "approach" and dNotice.cur.noticed and st2.face == "focus" then
            sawFocusBeforeDecide = true
            break
        end
    end
    check("static line triggers noticed + focus before decide", sawFocusBeforeDecide)

    -- gas 错误决策先经历 nervous + search 找刹车，再切换 panic + gas，不救依然撞车
    local stGas = Student.New("auntie")
    stGas.Roll = function() return "gas" end
    local resGas
    local dGas = Drive.New(stGas, "lesson", { "line" }, function(k) resGas = resGas or k end, { v2Enabled = false })
    dGas.car.v = Config.CRUISE
    local sawSearch, sawGasFace = false, false
    for _ = 1, 30 * 20 do
        dGas:Update(DT)
        if dGas.cur and dGas.cur.state == "decided" then
            if stGas.face == "nervous" and stGas.footState == "search" and stGas.wobble then sawSearch = true end
            if stGas.face == "panic" and stGas.footState == "gas" then sawGasFace = true end
        end
        if resGas then break end
    end
    check("gas intent shows search-brake -> panic-gas -> crash", sawSearch and sawGasFace and resGas == "crash")

    -- freeze 错误决策先经历 nervous + search，再切换 freeze + freeze，不救依然撞车
    local stFrz = Student.New("auntie")
    stFrz.Roll = function() return "freeze" end
    local resFrz
    local dFrz = Drive.New(stFrz, "lesson", { "line" }, function(k) resFrz = resFrz or k end, { v2Enabled = false })
    dFrz.car.v = Config.CRUISE
    local sawFrzSearch, sawFrzFace = false, false
    for _ = 1, 30 * 20 do
        dFrz:Update(DT)
        if dFrz.cur and dFrz.cur.state == "decided" then
            if stFrz.face == "nervous" and stFrz.footState == "search" then sawFrzSearch = true end
            if stFrz.face == "freeze" and stFrz.footState == "freeze" then sawFrzFace = true end
        end
        if resFrz then break end
    end
    check("freeze intent shows search-brake -> freeze -> crash", sawFrzSearch and sawFrzFace and resFrz == "crash")

    -- 突发大鹅在 SUDDEN_DIST 之前藏在路边，触发后再冲向路中
    local stGoose = Student.New("auntie")
    stGoose.Roll = function() return "gas" end
    local dGoose = Drive.New(stGoose, "lesson", { "goose" }, nil, { v2Enabled = false })
    dGoose.car.v = Config.CRUISE
    local stayedOffRoad, dashedOut = true, false
    for _ = 1, 30 * 12 do
        dGoose:Update(DT)
        local e = dGoose.cur
        if not e then break end
        local rem = dGoose:Remaining()
        if rem > Config.SUDDEN_DIST and e.x > -4.0 then stayedOffRoad = false end
        if e.triggered and e.x > -3.5 then dashedOut = true; break end
    end
    check("sudden goose stays off-road until SUDDEN_DIST then dashes", stayedOffRoad and dashedOut)
end

do
    local r = runOne("gas", function(d)
        d.student.YellOkChance = function() return 1 end
        if d.cur and d.cur.state == "decided" and not d.cur.yellOk and d.cur.t > 0.1 then d:Yell() end
    end)
    check("yell ok -> yell", r == "yell", r)
end

---------------------------------------------------------------------------
-- 3. v0.2~v0.5：7 种教练手段、导演、连锁、科二、灯光模拟、墨菲时刻
---------------------------------------------------------------------------
do
    local st = Student.New("auntie", nil, 3)
    st.YellOkChance = function() return 1 end
    local d = Drive.New(st, "lesson", { "intersection", "park_exit" }, nil, { v2Enabled = true, tier = 3, lightSim = true })
    d.activeProblems = {}
    -- 喊话轮盘三选一正确指令 → 涨熟练度
    local ap = d:ActivateProblem(Problems.BY_ID["A01"], true)
    check("ActivateProblem A01 active", ap ~= nil and d.dash.seatbeltOff == true)
    local opts = d:GetYellOptions()
    check("GetYellOptions returns 3 commands", #opts == 3 and opts[1].cmd == "安全带")
    d:CastYell("安全带")
    check("CastYell resolves A01 & gains mastery", ap.resolved and (st.mastery["A01"] or 0) >= 0.25)

    -- 多问题并发：已有其他可喊话问题在前，喊“安全带”仍精确命中 A01
    d.activeProblems = {}
    local apOther = d:ActivateProblem(Problems.BY_ID["B04"], true)
    local apA01 = d:ActivateProblem(Problems.BY_ID["A01"], true)
    d:CastYell("安全带")
    check("CastYell matches A01 cleanly even with another active problem ahead", apA01.resolved and not apOther.resolved)

    -- 指点：0.8s 后生效且不加紧张
    local tBefore = st.tension
    local ap2 = d:ActivateProblem(Problems.BY_ID["A03"], true)
    d:PointAt("mirror")
    for _ = 1, 30 do d:Update(DT) end
    check("PointAt resolves A03 without raising tension", ap2.resolved and st.tension <= tBefore)

    -- 代劳：立即解决但加依赖，不涨熟练度
    d.activeProblems = {}
    local mBefore = st.mastery["B04"] or 0
    local ap3 = d:ActivateProblem(Problems.BY_ID["B04"], true)
    d:DoIt("blinker")
    check("DoIt resolves B04 with dep+1 and 0 mastery", ap3.resolved and st.dep >= 1 and (st.mastery["B04"] or 0) == mBefore)

    -- 拉手刹救坡道后溜 I09；高速拉手刹甩尾
    d.car.v = 1.0
    local ap4 = d:ActivateProblem(Problems.BY_ID["I09"], true)
    check("PullHandbrake saves slope rollback I09", d:PullHandbrake() == true and ap4.resolved)
    d.car.v = 9.0
    local tHigh = st.tension
    check("PullHandbrake at high speed triggers drift", d:PullHandbrake() == false and st.tension > tHigh)

    -- 抢方向盘纠正 D03
    local ap5 = d:ActivateProblem(Problems.BY_ID["D03"], true)
    d:SetCoachSteer(-0.6)
    check("SetCoachSteer resolves D03", ap5.resolved)

    -- 灯光模拟 5 题
    local ls = d.lightSim
    local beforePass = ls.passedCount
    d:DoIt("lights")
    check("LightSim DoIt advances prompt", ls.passedCount == beforePass + 1)

    -- M05 忘关灯跨节连锁
    d.director:EvaluateChains(d, "M05", "miss")
    check("M05 sets crossLessonBatteryDead", d.crossLessonBatteryDead == true)
end

do -- 导演公平底线：同时致命问题 <= 2
    local st = Student.New("rich", nil, 6)
    local dir = Director.New(6, false, "sub3", nil)
    local d = Drive.New(st, "lesson", { "intersection" }, nil, { v2Enabled = true, tier = 6, director = dir })
    for _, id in ipairs({ "D01", "D03", "E01", "F01", "L03" }) do
        local p = dir:PickNext(d, "cruise", true)
        if p then d:ActivateProblem(p, true) end
    end
    local fatalN = 0
    for _, ap in ipairs(d.activeProblems) do if ap.def.fatal then fatalN = fatalN + 1 end end
    check("Director enforces max 2 concurrent fatal problems", fatalN <= 2, fatalN)
end

do -- 科目二正俯视 + 考前叮嘱(-70%) + 考试扣分制
    local st = Student.New("nerd", nil, 2)
    local pBefore = st:ProblemProb(Problems.BY_ID["M02"], Problems.TIERS[2], 1.0, true, nil)
    local pRemind = st:ProblemProb(Problems.BY_ID["M02"], Problems.TIERS[2], 1.0, true, "M")
    check("Pre-exam reminder cuts M-class prob by 70%", math.abs(pRemind / pBefore - 0.3) < 0.05, pRemind / pBefore)

    local d2 = Drive.New(st, "exam", { "reverse_bay", "parallel", "slope", "scurve" }, nil, { v2Enabled = true, mode = "sub2", tier = 2 })
    check("Subject 2 initializes top-down mode", d2.subject2.active == true and d2.passThreshold == 80)
end

---------------------------------------------------------------------------
-- 4. 驾校经营升级真实生效 + 双端存档 + 防覆盖弹窗 + 兑换码 + 公告红点
---------------------------------------------------------------------------
do
    Stubs.vfs = {}
    Stubs.cloudStore = { iscores = {}, values = {} }
    Stubs.cloudMode = "ok"
    Game.Init({ startInSchool = true })

    local b0 = School.GetBonuses(Game.school)
    Game.school.money = 1000
    local okBuy = Game.BuyUpgrade("big_brake")
    local b1 = School.GetBonuses(Game.school)
    check("BuyUpgrade big_brake increases brakeDecelBonus", okBuy and b1.brakeDecelBonus > b0.brakeDecelBonus)

    local okCode = Game.RedeemCode("jiaxiao666")
    local dupCode = Game.RedeemCode("JIAXIAO666")
    check("RedeemCode grants once and blocks duplicate", okCode == true and dupCode == false)

    check("UpdateNotes initially unread", Game.HasUnreadNotes() == true)
    Game.MarkNotesRead()
    check("UpdateNotes MarkRead clears unread", Game.HasUnreadNotes() == false)

    -- 云存档上传与换设备防覆盖检查
    SaveManager.SaveBoth(Game.school)
    check("Cloud save populated 3 keys", Stubs.cloudStore.iscores["jiaxiao_has_save"] == 1 and Stubs.cloudStore.values["jiaxiao_save_meta"] ~= nil)

    -- 模拟新设备（清本地），云读取失败 → 必须阻断且弹出 cloudFailOpen
    Stubs.vfs = {}
    Stubs.cloudMode = "error"
    local gotKind = nil
    Game.StartupSync(function(kind) gotKind = kind end)
    check("New device + cloud error triggers cloud_fail anti-overwrite gate", gotKind == "cloud_fail" and Game.cloudFailOpen == true)
end

---------------------------------------------------------------------------
-- 5. 整局无头平衡验证（N = 80，确保读人 > 只救不教 > 抢刹 > 不管）
---------------------------------------------------------------------------
local STRATS = {}
STRATS.reader = function(d)
    local e = d.cur
    d.coachBrake = false
    if not e or e.state ~= "decided" then
        if Game.CanCalm() and d.student.tension > 45 and e and e.state == "approach" then Game.Calm() end
        return
    end
    local bad = e.intent == "gas" or e.intent == "freeze"
    if not bad then return end
    if not e.yellOk and e.t > 0.15 and e.t < 0.5 and d.student.tension < 55 and Game.CanYell() then Game.Yell() end
    if not e.yellOk or e.yellT >= 0 then perfectBrake(d) end
end
STRATS.grabby = function(d) d.coachBrake = d.cur ~= nil and d.cur.state == "decided" end
STRATS.saver = function(d)
    d.coachBrake = false
    local e = d.cur
    if e and e.state == "decided" and (e.intent == "gas" or e.intent == "freeze") then perfectBrake(d) end
end
STRATS.passive = function(d) d.coachBrake = false end

local function playRun(strat, seed)
    math.randomseed(seed)
    Stubs.vfs = {}
    Game.Init({ schoolState = School.DefaultState() })
    Game.StartLesson({ legacy = true })
    local guard = 0
    while Game.state ~= "final" and Game.state ~= "faint" and guard < 30 * 600 do
        guard = guard + 1
        if Game.state == "lessonEnd" then
            Game.StartLesson({ legacy = true })
            if Game.state == "lessonEnd" then Game.StartExam({ legacy = true }) end
        elseif Game.state == "drive" then
            if not Game.exam then
                strat(Game.drive)
                Game.brakeKey = Game.drive.coachBrake
            end
            Game.Update(DT)
        end
    end
    return Game.state, Game.passed
end

local N = 80
local results = {}
for name, strat in pairs(STRATS) do
    local passN, faintN, skill = 0, 0, 0
    for i = 1, N do
        local endState, passed = playRun(strat, 2000 + i)
        if passed then passN = passN + 1 end
        if endState == "faint" then faintN = faintN + 1 end
        skill = skill + Game.student.skill
    end
    results[name] = { pass = passN / N, faint = faintN / N, skill = skill / N }
    realPrint(string.format("  %-8s pass %3.0f%%  faint %3.0f%%  final skill %5.1f", name,
        results[name].pass * 100, results[name].faint * 100, results[name].skill))
end
check("reader beats grabby", results.reader.pass > results.grabby.pass + 0.15)
check("reader beats passive", results.reader.pass > results.passive.pass + 0.15)
check("reader beats saver", results.reader.pass > results.saver.pass)
check("passive faints often", results.passive.faint > 0.5, results.passive.faint)

realPrint(string.format("test_logic: %d passed, %d failed", pass, fail))
if fail > 0 then os.exit(1) end
