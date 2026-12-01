-- tests/test_logic.lua  —  纯逻辑测试：判定规则 + 整局无头模拟 + 不同打法的平衡性
-- 运行（仓库根目录）：lua5.4 tests/test_logic.lua
package.path = "scripts/?.lua;tests/?.lua;" .. package.path
require("stubs")
local realPrint = print
print = function() end
local Config = require("game/Config")
local Student = require("game/Student")
local Drive = require("game/Drive")
local Game = require("game/Game")

local pass, fail = 0, 0
local function check(name, cond, extra)
    if cond then pass = pass + 1 else fail = fail + 1; realPrint("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or "")) end
end

local DT = 1 / 30

---------------------------------------------------------------------------
-- 1. 单个考点：强制学员意图，验证判定
---------------------------------------------------------------------------
local function runOne(intent, coach, opts)
    opts = opts or {}
    local st = Student.New("auntie")
    st.Roll = function() return intent end
    local got
    local d = Drive.New(st, "lesson", { opts.kind or "line" }, function(k) got = got or k end)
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

check("good, no touch -> self", runOne("good") == "self", runOne("good"))
check("late, no touch -> self", runOne("late") == "self", runOne("late"))
check("gas, no touch -> crash", runOne("gas") == "crash", runOne("gas"))
check("freeze, no touch -> crash", runOne("freeze") == "crash", runOne("freeze"))
check("goose gas -> crash", runOne("gas", nil, { kind = "goose" }) == "crash")
check("gas + perfect brake -> perfect", runOne("gas", perfectBrake) == "perfect", runOne("gas", perfectBrake))
check("freeze + perfect brake -> perfect", runOne("freeze", perfectBrake) == "perfect", runOne("freeze", perfectBrake))
check("gas + early brake -> early", runOne("gas", earlyBrake) == "early", runOne("gas", earlyBrake))
check("good + early brake -> grab", runOne("good", earlyBrake) == "grab", runOne("good", earlyBrake))
do
    local r, d = runOne("good", function(d)
        if d.cur and d.cur.state == "decided" and d:StudentBraking() then d.coachBrake = true end
    end)
    check("brake after she brakes -> still self", r == "self", r)
end
do -- 喊停：成功率拉满时，必定「听指挥停住」
    local r = runOne("gas", function(d)
        d.student.YellOkChance = function() return 1 end
        if d.cur and d.cur.state == "decided" and not d.cur.yellOk and d.cur.t > 0.1 then d:Yell() end
    end)
    check("yell ok -> yell", r == "yell", r)
end
do -- 喊停失败：她慌了踩油门 → 不管就撞
    local r = runOne("good", function(d)
        d.student.YellOkChance = function() return 0 end
        if d.cur and d.cur.state == "decided" and d.cur.t > 0.05 and d.cur.t < 0.1 then d:Yell() end
    end)
    check("yell fail on a good driver -> crash", r == "crash", r)
end
do -- 子弹时间：油门当刹车逼近时触发；学员稳停时不触发
    local _, d1 = runOne("gas", function(d) if d.slowTarget < 1 then d.sawSlow = true end end)
    check("slowmo triggers on gas", d1.sawSlow == true)
    local _, d2 = runOne("good", function(d) if d.slowTarget < 1 then d.sawSlow = true end end)
    check("no slowmo on good stop", d2.sawSlow ~= true)
    local _, d3 = runOne("late", function(d) if d.slowTarget < 1 then d.sawSlow = true end end)
    check("slowmo also on late (fake-out)", d3.sawSlow == true)
end
do -- 完美救场的停车间距
    local _, d = runOne("gas", perfectBrake)
    local e = d.cur or d.prev
    check("perfect gap <= 1.5", e.gap >= 0 and e.gap <= Config.PERFECT_GAP, e.gap)
    check("gap text formatted once", e.gapText ~= nil)
end

---------------------------------------------------------------------------
-- 2. 整局无头模拟：不同打法的考试通过率（设计验证：读人 > 一直踩 > 不管）
---------------------------------------------------------------------------
local STRATS = {}
-- 读人：知道她要出事才出手；不慌时先喊停让她学，喊失败了再卡点踩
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
-- 一直踩：一做决定就踩副刹
STRATS.grabby = function(d) d.coachBrake = d.cur ~= nil and d.cur.state == "decided" end
-- 只救不教：她要出事时卡点踩，从不喊
STRATS.saver = function(d)
    d.coachBrake = false
    local e = d.cur
    if e and e.state == "decided" and (e.intent == "gas" or e.intent == "freeze") then perfectBrake(d) end
end
-- 不管
STRATS.passive = function(d) d.coachBrake = false end

local function playRun(strat, seed)
    math.randomseed(seed)
    Game.Init()
    Game.StartLesson()
    local guard = 0
    while Game.state ~= "final" and Game.state ~= "faint" and guard < 30 * 600 do
        guard = guard + 1
        if Game.state == "lessonEnd" then
            Game.Next()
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

local N = 160
local results = {}
for name, strat in pairs(STRATS) do
    local passN, faintN, skill, rate = 0, 0, 0, 0
    for i = 1, N do
        local endState, passed = playRun(strat, 1000 + i)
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
check("reader beats saver (teaching matters)", results.reader.pass > results.saver.pass)
check("reader pass rate in 45%~90%", results.reader.pass >= 0.45 and results.reader.pass <= 0.9, results.reader.pass)
check("passive coach faints often", results.passive.faint > 0.5, results.passive.faint)
check("reader rarely faints", results.reader.faint < 0.1, results.reader.faint)

realPrint(string.format("test_logic: %d passed, %d failed", pass, fail))
if fail > 0 then os.exit(1) end
