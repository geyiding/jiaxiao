-- Game.lua
-- 整局状态机：
--   intro（学员卡）→ drive（练车第 N 节）→ lessonEnd（本节小结）→ … → drive（考试）→ final（拿证 / 挂科）
--   任何时候血压 ≥ BP_MAX → faint（教练气晕）
-- UI 只读这里的数据；数据变化时 MarkDirty()，UI 下一帧只刷新变化的字段。

local Config = require("game/Config")
local Student = require("game/Student")
local Drive = require("game/Drive")

local Game = {}

function Game.Init()
    Game.listeners = Game.listeners or {}
    Game.clock = 0
    Game.Reset()
end

function Game.Reset()
    Game.student = Student.New(Config.STUDENT)
    Game.state = "intro"
    Game.lesson = 0
    Game.exam = false
    Game.drive = nil
    Game.bp = Config.BP_START
    Game.tea = Config.TEA_PER_LESSON
    Game.yellCd, Game.calmCd = 0, 0
    Game.timeScale = 1
    Game.brakeTouch = false          -- 来自 UI 触摸
    Game.brakeKey = false            -- 来自键盘（桌面调试）
    Game.brakeHeld = false
    Game.total = { perfect = 0, self = 0, yell = 0, save = 0, early = 0, grab = 0, crash = 0 }
    Game.lessonStats = nil
    Game.skillBefore = Game.student.skill
    Game.passed = false
    Game.footHintT = 0
    Game.hintsLeft = 2               -- 前两次做决定时提示「看脚」
    Game.slowHintShown = false
    Game.slowHintT = 0
    Game.examNoteT = 0
    Game.dirty = true
    print("[Game] Reset")
end

function Game.MarkDirty() Game.dirty = true end

function Game.Emit(evt)
    local fn = Game.listeners[evt]
    if fn then fn() end
end

local function setState(s)
    Game.state = s
    Game.dirty = true
    print("[Game] State -> " .. s)
    Game.Emit("state")
end

---------------------------------------------------------------------------
-- 结果结算（由 Drive 回调）
---------------------------------------------------------------------------
local function onOutcome(key, e)
    local info = Config.OUTCOMES[key]
    local st = Game.student
    Game.total[key] = (Game.total[key] or 0) + 1
    if Game.exam then                    -- 考试只看结果：不涨技能、不加血压（撞了就是挂科，不会变成气晕）
        Game.dirty = true
        print("[Game] Exam outcome " .. key)
        return
    end
    st:AddSkill(info.skill)
    st:AddTension(info.tension)
    st.dep = st.dep + (info.dep or 0)
    Game.AddBP(info.bp)
    Game.dirty = true
    print(string.format("[Game] Outcome %s -> skill=%.0f tension=%.0f dep=%d bp=%.0f", key, st.skill, st.tension, st.dep, Game.bp))
end

local function onDecide(e)
    if Game.hintsLeft > 0 and not Game.exam then
        Game.hintsLeft = Game.hintsLeft - 1
        Game.footHintT = 2.6
    end
end

local function newDrive(kind, plan)
    local d = Drive.New(Game.student, kind, plan, onOutcome)
    d.onDecide = onDecide
    Game.drive = d
    Game.timeScale = 1
end

function Game.AddBP(d)
    Game.bp = math.max(Config.BP_MIN, math.min(Config.BP_MAX, Game.bp + d))
    Game.dirty = true
end

---------------------------------------------------------------------------
-- 流程
---------------------------------------------------------------------------
function Game.StartLesson()
    if Game.state ~= "intro" and Game.state ~= "lessonEnd" then return false end
    if Game.lesson >= Config.LESSONS then return false end
    Game.lesson = Game.lesson + 1
    if Game.lesson > 1 then Game.AddBP(-Config.BP_LESSON_RECOVER) end
    Game.tea = Config.TEA_PER_LESSON
    Game.yellCd, Game.calmCd = 0, 0
    Game.skillBefore = Game.student.skill
    newDrive("lesson", Config.LESSON_PLAN[Game.lesson])
    setState("drive")
    return true
end

function Game.StartExam()
    if Game.state ~= "lessonEnd" or Game.lesson < Config.LESSONS then return false end
    Game.exam = true
    local st = Game.student
    st.boost = Config.EXAM_TENSION
    st.tension = math.max(st.tension, st.base + st.boost)
    Game.AddBP(-Config.BP_LESSON_RECOVER)
    Game.skillBefore = st.skill
    newDrive("exam", Config.EXAM_PLAN)
    setState("drive")
    return true
end

--- 下一步（结算页主按钮）：下一节 / 去考试
function Game.Next()
    if Game.state ~= "lessonEnd" then return false end
    if Game.lesson < Config.LESSONS then return Game.StartLesson() end
    return Game.StartExam()
end

--- 考试通过率预估（每个考点独立，任何一次撞车即挂科）
function Game.PassRate()
    local p = Game.student:ExamP()
    return p ^ #Config.EXAM_PLAN
end

---------------------------------------------------------------------------
-- 教练操作
---------------------------------------------------------------------------
-- 结算浮层出现后 Game.drive 仍保留（作为背景画面），只是不再更新
function Game.Driving() return Game.state == "drive" and Game.drive ~= nil end

function Game.SetBrakeTouch(on)
    if Game.brakeTouch == on then return end
    Game.brakeTouch = on
    if on and Game.Driving() and Game.exam and Game.examNoteT <= 0 then
        Game.examNoteT = 1.2
        Game.drive:Floater(Config.LINES.examLock, 0, Game.drive.car.s + 3, 1.6, Config.PAL.warn, 22, 1.2)
    end
    Game.dirty = true
end

function Game.CanYell() return Game.Driving() and not Game.exam and Game.yellCd <= 0 end
function Game.CanCalm() return Game.Driving() and not Game.exam and Game.calmCd <= 0 end
function Game.CanTea() return Game.Driving() and Game.tea > 0 and Game.bp > Config.BP_MIN end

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
    Game.tea = Game.tea - 1
    Game.AddBP(-Config.TEA_BP)
    print("[Game] Tea, bp=" .. Game.bp)
    return true
end

---------------------------------------------------------------------------
-- 每帧
---------------------------------------------------------------------------
function Game.Update(dt)
    dt = math.min(dt, 0.05)              -- 切后台回来防穿越
    Game.clock = Game.clock + dt
    if not Game.Driving() then return end
    local d = Game.drive

    -- 子弹时间：平滑过渡到目标倍率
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

    -- 冷却与计时（真实时间）
    if Game.yellCd > 0 then
        Game.yellCd = math.max(0, Game.yellCd - dt)
        if Game.yellCd <= 0 then Game.dirty = true end     -- 冷却结束才刷新按钮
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
        setState("faint")
        return
    end

    if d.done then
        Game.lessonStats = d.stats
        Game.timeScale = 1
        if Game.exam then
            Game.passed = not d.crashed
            setState("final")
        else
            setState("lessonEnd")
        end
    end
end

return Game
