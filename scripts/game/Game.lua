-- Game.lua
-- 整局状态机（v0.2~v0.5 完整版）：
--   school（驾校经营主页）→ intro（学员卡）→ drive（练车第1~3节：科三/科二/灯光模拟）
--     → lessonEnd → preExam（考前叮嘱）→ drive（考试）→ final（拿证/挂科 + 翻车时间线）
--   任何时候血压 ≥ BP_MAX → faint（教练气晕）
-- 兼容 v0.1：Game.Init() 默认准备好王阿姨，调用 Game.StartLesson() 即可直接开练。

local Config = require("game/Config")
local Student = require("game/Student")
local Drive = require("game/Drive")
local School = require("game/School")
local SaveManager = require("game/SaveManager")
local Audio = require("game/Audio")
local UpdateNotes = require("data/UpdateNotes")

local Game = {}

-- 每节课的「完整」路线：把所有路段都写进来，实际跑哪条由 filterPlanByTier 按难度决定。
-- 这样第 1 节课在 D2 就有转弯，而不是把新路段全堆到后面几节。
local LESSON_PLANS = {
    sub3 = {
        { "start", "line", "turn", "park" },
        { "start", "turn", "crosswalk", "line", "park" },
        { "start", "turn", "intersection", "turn_s", "park" },
    },
    sub2 = {
        { "reverse_bay", "parallel", "slope", "scurve" },
        { "slope", "reverse_bay", "scurve", "parallel" },
        { "reverse_bay", "slope", "parallel", "scurve" },
    },
}

local EXAM_PLANS = {
    sub3 = { "start", "turn", "crosswalk", "intersection", "park" },
    sub2 = { "reverse_bay", "parallel", "slope", "scurve" },
}

-- 难度决定路线复杂度：D1 全直道 · D2 加转弯 · D3 加人行横道 · D4 加路口红绿灯 · D5 加 S 弯
local ROUTE_TIERS = {
    [1] = { turns = false, crossings = false, lights = false, scurve = false },
    [2] = { turns = true,  crossings = false, lights = false, scurve = false },
    [3] = { turns = true,  crossings = true,  lights = false, scurve = false },
    [4] = { turns = true,  crossings = true,  lights = true,  scurve = false },
    [5] = { turns = true,  crossings = true,  lights = true,  scurve = true },
    [6] = { turns = true,  crossings = true,  lights = true,  scurve = true },
}

-- 低难度下把尚未解锁的路段替换成直道上可完成的等价考点，保证每节课的考点数量不变。
-- 候选按顺序尝试，跳过与上一个考点相同的，避免连续两个同款障碍。
local TIER_FALLBACK = {
    turn       = { "line", "bus_stop" },
    turn_left  = { "line", "bus_stop" },
    turn_right = { "line", "bus_stop" },
    turn_s     = { "lane_change", "goose" },
    crosswalk  = { "goose", "line" },
    intersection = { "bus_stop", "lane_change" },
}

--- 按难度过滤考点：路线复杂度随驾校等级逐步解锁
local function filterPlanByTier(plan, tier)
    local cfg = ROUTE_TIERS[tier] or ROUTE_TIERS[1]
    local out = {}
    for _, kind in ipairs(plan) do
        local locked = false
        if (kind == "turn" or kind == "turn_left" or kind == "turn_right") and not cfg.turns then locked = true end
        if kind == "crosswalk" and not cfg.crossings then locked = true end
        if kind == "intersection" and not cfg.lights then locked = true end
        if kind == "turn_s" and not cfg.scurve then locked = true end
        if locked then
            local cands = TIER_FALLBACK[kind] or { "line" }
            local pick = cands[1]
            for _, c in ipairs(cands) do
                if c ~= out[#out] then pick = c; break end
            end
            out[#out + 1] = pick
        else
            out[#out + 1] = kind
        end
    end
    if #out == 0 then out[1] = plan[1] end
    return out
end

Game.RoutePlan = filterPlanByTier

function Game.Init(opts)
    opts = opts or {}
    Game.listeners = Game.listeners or {}
    Game.clock = 0
    Game.prefs = SaveManager.LoadPrefs()
    Audio.Init(Game.prefs)
    Game.school = opts.schoolState or School.New(SaveManager.PeekLocal())
    School.SyncLevel(Game.school)
    Game.Reset()
    if opts.startInSchool then
        Game.state = "school"
        Game.dirty = true
    end
end

function Game.StartupSync(onDone)
    SaveManager.StartupSync(function(kind, loadedState)
        if kind == "cloud_fail" then
            Game.cloudFailOpen = true
            Game.dirty = true
            Game.Emit("state")
            if onDone then onDone(kind) end
            return
        end
        Game.cloudFailOpen = false
        if loadedState then
            Game.school = School.New(loadedState)
            School.SyncLevel(Game.school)
            Game.Reset()
            Game.state = "school"
            Game.dirty = true
            Game.Emit("state")
        end
        if onDone then onDone(kind) end
    end)
end

function Game.Reset()
    local sKey = (Game.school and Game.school.selectedStudent) or Config.STUDENT
    local tier = (Game.school and Game.school.selectedTier) or 1
    local savedMastery = Game.school and Game.school.mastery and Game.school.mastery[sKey]
    Game.student = Student.New(sKey, savedMastery, tier)
    Game.state = "intro"
    Game.mode = (Game.school and Game.school.selectedMode) or "sub3"
    Game.tier = tier
    Game.lesson = 0
    Game.exam = false
    Game.drive = nil
    Game.bp = Config.BP_START
    local bonuses = School.GetBonuses(Game.school)
    Game.tea = Config.TEA_PER_LESSON + (bonuses.extraTea or 0)
    Game.yellCd, Game.calmCd = 0, 0
    Game.timeScale = 1
    Game.brakeTouch = false
    Game.brakeKey = false
    Game.brakeHeld = false
    Game.total = { perfect = 0, self = 0, yell = 0, point = 0, doit = 0, save = 0, early = 0, grab = 0, crash = 0 }
    Game.lessonStats = nil
    Game.skillBefore = Game.student.skill
    Game.passed = false
    Game.examScore = 100
    Game.remindedCat = nil
    Game.timeline = {}
    Game.yellWheelOpen = false
    Game.footHintT = 0
    Game.hintsLeft = 2
    Game.slowHintShown = false
    Game.slowHintT = 0
    Game.examNoteT = 0
    Game.paused = false
    Game.dirty = true
end

function Game.MarkDirty() Game.dirty = true end

function Game.Emit(evt)
    local fn = Game.listeners[evt]
    if fn then fn() end
end

local function setState(s)
    Game.state = s
    Game.yellWheelOpen = false
    Game.dirty = true
    Game.Emit("state")
end

function Game.OpenSchool()
    Game.Reset()
    setState("school")
end

function Game.SelectStudent(key)
    if not Config.STUDENTS[key] then return false end
    if not School.IsStudentUnlocked(Game.school, key) then return false end
    Game.school.selectedStudent = key
    Game.Reset()
    Game.state = "school"
    Game.dirty = true
    return true
end

function Game.SelectMode(mode)
    if not Config.MODES[mode] then return false end
    Game.school.selectedMode = mode
    Game.mode = mode
    Game.dirty = true
    return true
end

function Game.CycleTier(delta)
    local maxT = School.MaxUnlockedTier(Game.school)
    local cur = Game.school.selectedTier or 1
    local nxt = cur + (delta or 1)
    if nxt > maxT then nxt = 1 elseif nxt < 1 then nxt = maxT end
    Game.school.selectedTier = nxt
    Game.tier = nxt
    Game.dirty = true
    return nxt
end

function Game.EnterIntro()
    Game.Reset()
    setState("intro")
end

---------------------------------------------------------------------------
-- 结果结算（由 Drive 回调）
---------------------------------------------------------------------------
local function onOutcome(key, e)
    local info = Config.OUTCOMES[key]
    local st = Game.student
    Game.total[key] = (Game.total[key] or 0) + 1
    if Game.exam then
        Game.dirty = true
        return
    end
    st:AddSkill(info.skill)
    st:AddTension(info.tension)
    st.dep = st.dep + (info.dep or 0)
    Game.AddBP(info.bp)
    Game.dirty = true
end

local function onDecide(e)
    if Game.hintsLeft > 0 and not Game.exam then
        Game.hintsLeft = Game.hintsLeft - 1
        Game.footHintT = 2.6
    end
end

local function newDrive(kind, plan, opts)
    local bonuses = School.GetBonuses(Game.school)
    local dOpts = {
        mode = Game.mode,
        tier = Game.tier,
        bonuses = bonuses,
        remindedCat = Game.remindedCat,
        v2Enabled = opts and opts.v2Enabled ~= false,
        weather = opts and opts.weather or "sunny",
        lightSim = opts and opts.lightSim or false,
        batteryDead = Game.school and Game.school.nextLessonBatteryDead or false,
    }
    if Game.school then Game.school.nextLessonBatteryDead = false end
    local d = Drive.New(Game.student, kind, plan, onOutcome, dOpts)
    d.onDecide = onDecide
    Game.drive = d
    Game.timeScale = 1
end

function Game.AddBP(d)
    Game.bp = math.max(Config.BP_MIN, math.min(Config.BP_MAX, Game.bp + d))
    Game.dirty = true
end

---------------------------------------------------------------------------
-- 流程：练车 → 小结 → 考前叮嘱 → 考试 → 结算
---------------------------------------------------------------------------
function Game.StartLesson(opts)
    if Game.state ~= "intro" and Game.state ~= "lessonEnd" and Game.state ~= "school" then return false end
    if Game.lesson >= Config.LESSONS then return false end
    local bonuses = School.GetBonuses(Game.school)
    Game.lesson = Game.lesson + 1
    if Game.lesson > 1 then
        Game.AddBP(-(Config.BP_LESSON_RECOVER + (bonuses.lessonBpRecover or 0)))
    end
    Game.tea = Config.TEA_PER_LESSON + (bonuses.extraTea or 0)
    Game.yellCd, Game.calmCd = 0, 0
    Game.skillBefore = Game.student.skill

    -- 判断是否为扩展模式（默认启用全量 v0.2~v0.5 问题驱动；若旧 test_logic 调用无参且未进 school 则同样平滑运行）
    local useV2 = not (opts and opts.legacy == true)
    local plan = useV2 and filterPlanByTier(LESSON_PLANS[Game.mode][Game.lesson], Game.tier) or Config.LESSON_PLAN[Game.lesson]
    local weather = "sunny"
    local lightSim = false
    if useV2 and Game.mode == "sub3" and Game.lesson == 3 then
        weather = "night"
        lightSim = true
    end
    newDrive("lesson", plan, { v2Enabled = useV2, weather = weather, lightSim = lightSim })
    setState("drive")
    return true
end

function Game.OpenPreExam()
    if Game.state ~= "lessonEnd" or Game.lesson < Config.LESSONS then return false end
    setState("preExam")
    return true
end

function Game.SelectRemind(cat)
    Game.remindedCat = cat
    Game.dirty = true
end

function Game.StartExam(opts)
    if Game.state ~= "lessonEnd" and Game.state ~= "preExam" then return false end
    if Game.lesson < Config.LESSONS then return false end
    local bonuses = School.GetBonuses(Game.school)
    Game.exam = true
    local st = Game.student
    st.boost = Config.EXAM_TENSION
    st.tension = math.max(st.tension, st.base + st.boost)
    Game.AddBP(-(Config.BP_LESSON_RECOVER + (bonuses.lessonBpRecover or 0)))
    Game.skillBefore = st.skill

    local useV2 = not (opts and opts.legacy == true)
    local plan = useV2 and filterPlanByTier(EXAM_PLANS[Game.mode], Game.tier) or Config.EXAM_PLAN
    local weather = (useV2 and Game.mode == "sub3" and Game.tier >= 3) and "rain" or "sunny"
    newDrive("exam", plan, { v2Enabled = useV2, weather = weather, lightSim = (useV2 and Game.mode == "sub3" and Game.tier >= 3) })
    setState("drive")
    return true
end

function Game.Next()
    if Game.state ~= "lessonEnd" then return false end
    if Game.lesson < Config.LESSONS then return Game.StartLesson() end
    return Game.StartExam()
end

function Game.PassRate()
    local p = Game.student:ExamP()
    return p ^ #Config.EXAM_PLAN
end

---------------------------------------------------------------------------
-- 教练操作（7 种）
---------------------------------------------------------------------------
function Game.Driving() return Game.state == "drive" and Game.drive ~= nil and not Game.paused end

function Game.SetBrakeTouch(on)
    if Game.brakeTouch == on then return end
    Game.brakeTouch = on
    if on then Audio.UnlockOnGesture() end
    if on and Game.Driving() and Game.exam and Game.examNoteT <= 0 then
        Game.examNoteT = 1.2
        Game.drive:Floater(Config.LINES.examLock, 0, Game.drive.car.s + 3, 1.6, Config.PAL.warn, 22, 1.2)
    end
    Game.dirty = true
end

function Game.CanYell() return Game.Driving() and Game.yellCd <= 0 end
function Game.CanCalm() return Game.Driving() and not Game.exam and Game.calmCd <= 0 end
function Game.CanTea() return Game.Driving() and Game.tea > 0 and Game.bp > Config.BP_MIN end

function Game.ToggleYellWheel()
    if not Game.CanYell() then return false end
    Game.yellWheelOpen = not Game.yellWheelOpen
    Game.dirty = true
    return true
end

function Game.CastYell(cmd)
    if not Game.CanYell() then return false end
    Game.yellWheelOpen = false
    Game.drive:CastYell(cmd)
    Game.yellCd = Config.YELL_COOLDOWN
    Game.AddBP(Config.YELL_BP)
    Game.dirty = true
    return true
end

function Game.Yell()
    if not Game.CanYell() then return false end
    Game.drive:Yell()
    Game.yellCd = Config.YELL_COOLDOWN
    Game.AddBP(Config.YELL_BP)
    return true
end

function Game.Calm()
    if not Game.CanCalm() then return false end
    Game.drive:Calm()
    Game.calmCd = Config.CALM_COOLDOWN
    Game.AddBP(-Config.CALM_BP)
    return true
end

function Game.Tea()
    if not Game.CanTea() then return false end
    local bonuses = School.GetBonuses(Game.school)
    Game.tea = Game.tea - 1
    Game.AddBP(-(Config.TEA_BP + (bonuses.teaBpBonus or 0)))
    Audio.Play("calm", 0.5)
    return true
end

function Game.PullHandbrake()
    if not Game.Driving() then return false end
    return Game.drive:PullHandbrake()
end

function Game.SetCoachSteer(norm)
    if not Game.Driving() or Game.exam then return false end
    Game.drive:SetCoachSteer(norm)
    return true
end

function Game.PointAt(target)
    if not Game.Driving() or Game.exam then return false end
    return Game.drive:PointAt(target)
end

function Game.DoIt(switchId)
    if not Game.Driving() then return false end
    return Game.drive:DoIt(switchId)
end

---------------------------------------------------------------------------
-- 偏好、兑换码、公告、存档控制
---------------------------------------------------------------------------
function Game.TogglePref(key)
    Game.prefs[key] = not Game.prefs[key]
    SaveManager.SavePrefs(Game.prefs)
    Audio.ApplySettings(Game.prefs)
    Game.dirty = true
end

function Game.BuyUpgrade(id)
    local ok, msg = School.BuyUpgrade(Game.school, id)
    if ok then
        Audio.Play("ding", 0.6)
        SaveManager.SaveLocal(Game.school)
    end
    Game.dirty = true
    return ok, msg
end

function Game.RedeemCode(code)
    local ok, msg = School.RedeemCode(Game.school, code)
    if ok then
        Audio.Play("perfect", 0.6)
        SaveManager.SaveLocal(Game.school)
    end
    Game.dirty = true
    return ok, msg
end

function Game.HasUnreadNotes()
    return UpdateNotes.HasUnread(Game.school)
end

function Game.MarkNotesRead()
    if UpdateNotes.MarkRead(Game.school) then
        SaveManager.SaveLocal(Game.school)
        Game.dirty = true
    end
end

function Game.ManualSave(cb)
    SaveManager.SaveBoth(Game.school, function(okL, okC)
        Game.dirty = true
        if cb then cb(okL, okC) end
    end)
end

function Game.OnBackground()
    Game.paused = true
    Audio.Pause()
    if Game.school and SaveManager.GetStatus().cloudGateOpen then
        SaveManager.SaveLocal(Game.school)
        SaveManager.SaveCloud(Game.school)
    end
end

function Game.OnForeground()
    Game.paused = false
    Audio.Resume()
end

---------------------------------------------------------------------------
-- 每帧驱动
---------------------------------------------------------------------------
function Game.Update(dt)
    dt = math.min(math.max(dt or 0, 0), 0.05)
    Game.clock = Game.clock + dt
    Audio.Tick(dt)
    SaveManager.Update(dt, Game.school, Game.state == "school" or Game.state == "lessonEnd" or Game.Driving())

    if not Game.Driving() then return end
    local d = Game.drive

    local target = d.slowTarget
    local k = math.min(1, dt * (target < Game.timeScale and 14 or 6))
    Game.timeScale = Game.timeScale + (target - Game.timeScale) * k
    local slow = Game.timeScale < 0.6
    d.slowmo = slow
    if slow and not Game.slowHintShown and not Game.exam then
        Game.slowHintShown = true
        Game.slowHintT = 1.8
    end

    Game.brakeHeld = (Game.brakeTouch or Game.brakeKey) and not Game.exam
    d.coachBrake = Game.brakeHeld
    d:Update(dt * Game.timeScale)

    if Game.yellCd > 0 then
        Game.yellCd = math.max(0, Game.yellCd - dt)
        if Game.yellCd <= 0 then Game.dirty = true end
    end
    if Game.calmCd > 0 then
        Game.calmCd = math.max(0, Game.calmCd - dt)
        if Game.calmCd <= 0 then Game.dirty = true end
    end
    if Game.footHintT > 0 then Game.footHintT = math.max(0, Game.footHintT - dt) end
    if Game.slowHintT > 0 then Game.slowHintT = math.max(0, Game.slowHintT - dt) end
    if Game.examNoteT > 0 then Game.examNoteT = Game.examNoteT - dt end

    if slow and not Game.exam then Game.AddBP(Config.BP_SLOWMO_PER_SEC * dt) end

    if Game.bp >= Config.BP_MAX then
        Game.timeScale = 1
        Game.timeline = d.director.timeline
        Audio.Play("fail", 0.7)
        setState("faint")
        return
    end

    if d.done then
        Game.lessonStats = d.stats
        Game.timeScale = 1
        Game.timeline = d.director.timeline
        if d.crossLessonBatteryDead and Game.school then
            Game.school.nextLessonBatteryDead = true
        end
        -- 同步熟练度回 School 持久化表
        if Game.school and Game.school.mastery and Game.student then
            Game.school.mastery[Game.student.key] = Game.student.mastery
        end

        if Game.exam then
            Game.examScore = d.crashed and 0 or d.examScore
            Game.passed = (not d.crashed) and (Game.examScore >= d.passThreshold)
            if Game.school then
                School.RecordExamResult(Game.school, Game.student.key, Game.mode, Game.passed)
                SaveManager.SaveLocal(Game.school)
            end
            Audio.Play(Game.passed and "pass" or "fail", 0.75)
            setState("final")
        else
            if Game.school then SaveManager.SaveLocal(Game.school) end
            setState("lessonEnd")
        end
    end
end

return Game
