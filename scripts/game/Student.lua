-- Student.lua
-- 学员模型（跨整局保留）：技能 / 紧张 / 依赖 + 分问题熟练度（mastery）+ 性格倾向 + 表现状态。

local Config = require("game/Config")
local Problems = require("game/Problems")

local Student = {}
Student.__index = Student

-- 自动挡：只有刹车踏板。0 = 脚在刹车上（正确），1 = 脚离开刹车（危险信号）
Student.ON_BRAKE, Student.OFF_BRAKE = 0, 1

local function clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end
Student.clamp = clamp

function Student.New(key, savedMastery, tier)
    local def = Config.STUDENTS[key]
    assert(def, "unknown student " .. tostring(key))
    local o = setmetatable({}, Student)
    o.key = key
    o.def = def
    o.skill = def.skill
    o.base = def.tension
    o.tension = def.tension
    o.boost = 0
    o.dep = 0
    o.tier = tier or 1
    -- 分问题熟练度 0..1 与单项依赖度
    o.mastery = {}
    if type(savedMastery) == "table" then
        for pid, val in pairs(savedMastery) do
            o.mastery[pid] = clamp(tonumber(val) or 0, 0, 1)
        end
    end
    o.seen = {}
    o.depByProblem = {}
    -- D6 地狱难度：学员自带 2 个顽固习惯（熟练度增长减半，基础概率+35%）
    o.stubborn = {}
    if o.tier >= 6 then
        local count = 0
        for pid in pairs(def.high or {}) do
            o.stubborn[pid] = true
            count = count + 1
            if count >= 2 then break end
        end
    end
    -- 表现
    o.face = "hum"
    o.faceT = 0
    o.faceHold = 0
    o.footX, o.footTX = Student.OFF_BRAKE, Student.OFF_BRAKE
    o.press, o.tPress = 0.3, 0.3
    o.wobble = false
    o.footState = "cruise"
    o.bubble = nil
    o.bubbleT = 0
    o.shake = 0
    return o
end

--- 性格系数（GDD §14.10：高发 ×2.5，中发 ×1.5，很少 ×0.3）
function Student:PersonalityMult(problemId)
    local d = self.def
    if d.high and d.high[problemId] then return 2.5 end
    if d.mid and d.mid[problemId] then return 1.5 end
    if d.low and d.low[problemId] then return 0.3 end
    return 1.0
end

--- 单个问题的出现概率（GDD §14.6）
function Student:ProblemProb(prob, tierDef, statusMult, isExam, remindedCat)
    local pid = prob.id
    local pMult = self:PersonalityMult(pid)
    local m = self.mastery[pid] or 0
    local stubbornMult = self.stubborn[pid] and 1.35 or 1.0
    local tierMult = tierDef and tierDef.mult or 1.0
    local p = prob.base * tierMult * pMult * stubbornMult * (1 + self.tension / 100) * (1 - 0.8 * m) * (statusMult or 1.0)
    if isExam then
        p = p + 0.15 * (self.depByProblem[pid] or 0)
        if remindedCat and prob.cat == remindedCat then
            p = p * 0.30                  -- 考前叮嘱：对应大类概率 -70%
        end
    end
    return clamp(p, 0.02, 0.92)
end

function Student:GainMastery(problemId, delta)
    local m = self.mastery[problemId] or 0
    local gain = delta or 0.25
    if self.stubborn[problemId] then gain = gain * 0.5 end
    self.mastery[problemId] = clamp(m + gain, 0, 1)
    self:AddSkill(gain * 16)
    return self.mastery[problemId]
end

function Student:MarkSeen(problemId)
    self.seen[problemId] = true
end

function Student:AddProblemDep(problemId, d)
    self.depByProblem[problemId] = (self.depByProblem[problemId] or 0) + (d or 1)
    self.dep = self.dep + (d or 1)
end

--- 平均熟练度（0..1）
function Student:AvgMastery()
    local sum, n = 0, 0
    for _, p in ipairs(Problems.LIST) do
        if p.tier <= self.tier then
            sum = sum + (self.mastery[p.id] or 0)
            n = n + 1
        end
    end
    return n > 0 and (sum / n) or 0
end

--- v0.1 兼容：这一次做对的概率（明显静态障碍额外更稳，突发险情更考验反应）
function Student:PSuccess(extraTension, eventBonus)
    local T = clamp(self.tension + (extraTension or 0), 0, 100)
    return clamp(Config.P_BASE + Config.P_SKILL * self.skill - Config.P_TENSION * T - Config.P_DEP * self.dep + (eventBonus or 0),
        Config.P_MIN, Config.P_MAX)
end

--- 考试时（紧张 = 基线 + 考试加成）的单个考点成功率
function Student:ExamP()
    local T = clamp(self.base + Config.EXAM_TENSION, 0, 100)
    return clamp(Config.P_BASE + Config.P_SKILL * self.skill - Config.P_TENSION * T - Config.P_DEP * self.dep,
        Config.P_MIN, Config.P_MAX)
end

function Student:LateShare()
    return math.max(Config.LATE_SHARE_MIN, Config.LATE_SHARE_BASE - Config.LATE_SHARE_SKILL * self.skill)
end

--- 做决定：good / late / gas / freeze
function Student:Roll(eventKind)
    local bonus = (eventKind and Config.EVENT_SMART_BONUS and Config.EVENT_SMART_BONUS[eventKind]) or 0
    local p = self:PSuccess(0, bonus)
    local r = math.random()
    if r < p then
        if math.random() < self:LateShare() then return "late" end
        return "good"
    end
    if math.random() < self.def.failGas then return "gas" end
    return "freeze"
end

function Student:YellOkChance(bonus)
    local pen = self.def.yellPenalty or 0
    local base = Config.YELL_OK_BASE - pen + (bonus or 0)
    return clamp(base - Config.YELL_OK_T * self.tension, 0.15, 0.96)
end

function Student:AddTension(d) self.tension = clamp(self.tension + d, 0, 100) end
function Student:AddSkill(d) self.skill = clamp(self.skill + d, 0, 100) end

function Student:Say(text, dur)
    self.bubble = text
    self.bubbleT = dur or 1.6
end

function Student:SetFace(face, hold)
    if self.face ~= face then self.face = face; self.faceT = 0 end
    self.faceHold = hold or 0
end

function Student:SetFoot(x, press, wobble, footState)
    self.footTX = x
    self.tPress = press
    self.wobble = wobble or false
    self.footState = footState or (self.wobble and "hesitate" or "cruise")
end

function Student:IdleFace()
    if self.faceHold > 0 then return end
    local f
    if self.tension >= 70 then f = "panic"
    elseif self.tension >= 45 then f = "nervous"
    else f = "hum" end
    if self.face ~= f then self.face = f; self.faceT = 0 end
end

function Student:Update(dt, idle, tensionDecayBonus)
    self.faceT = self.faceT + dt
    if self.faceHold > 0 then self.faceHold = math.max(0, self.faceHold - dt) end
    if self.bubbleT > 0 then
        self.bubbleT = self.bubbleT - dt
        if self.bubbleT <= 0 then self.bubble = nil end
    end
    if idle then
        local target = self.base + self.boost
        local decay = Config.TENSION_DECAY + (tensionDecayBonus or 0)
        if self.tension > target then
            self.tension = math.max(target, self.tension - decay * dt)
        elseif self.tension < target then
            self.tension = math.min(target, self.tension + decay * dt)
        end
    end
    local tx = self.footTX
    if self.wobble then
        if self.footState == "search" then
            tx = tx + math.sin(self.faceT * 15) * 0.42
        else
            tx = tx + math.sin(self.faceT * 9) * 0.22
        end
    end
    local k = math.min(1, dt * 9)
    self.footX = self.footX + (tx - self.footX) * k
    self.press = self.press + (self.tPress - self.press) * math.min(1, dt * 14)
    if self.face == "panic" or self.face == "freeze" then
        self.shake = 1
    elseif self.face == "nervous" then
        self.shake = 0.45
    else
        self.shake = 0
    end
end

return Student
