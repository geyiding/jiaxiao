-- Student.lua
-- 学员模型（跨整局保留）：技能 / 紧张 / 依赖 + 表现层状态（表情、脚、气泡）。
-- 只存数据和简单动画插值；判定逻辑在 Drive.lua。

local Config = require("game/Config")

local Student = {}
Student.__index = Student

-- 脚的位置用踏板下标表示：0 = 离合，1 = 刹车，2 = 油门（可以是小数 = 悬在中间）
Student.CLUTCH, Student.BRAKE, Student.GAS = 0, 1, 2

local function clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end
Student.clamp = clamp

function Student.New(key)
    local def = Config.STUDENTS[key]
    assert(def, "unknown student " .. tostring(key))
    local o = setmetatable({}, Student)
    o.key = key
    o.def = def
    o.skill = def.skill
    o.base = def.tension
    o.tension = def.tension
    o.boost = 0                 -- 考试时的紧张加成（回落目标 = base + boost）
    o.dep = 0
    -- 表现
    o.face = "hum"
    o.faceT = 0
    o.faceHold = 0              -- >0 时表情锁定，不被默认表情覆盖
    o.footX, o.footTX = Student.GAS, Student.GAS
    o.press, o.tPress = 0.3, 0.3
    o.wobble = false
    o.bubble = nil
    o.bubbleT = 0
    o.shake = 0                 -- 表情抖动（慌）
    return o
end

--- 这一次做对的概率
function Student:PSuccess(extraTension)
    local T = clamp(self.tension + (extraTension or 0), 0, 100)
    return clamp(Config.P_BASE + Config.P_SKILL * self.skill - Config.P_TENSION * T - Config.P_DEP * self.dep,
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

--- 做决定：good（稳停）/ late（晚刹）/ gas（油门当刹车）/ freeze（吓懵）
function Student:Roll()
    local p = self:PSuccess()
    local r = math.random()
    if r < p then
        if math.random() < self:LateShare() then return "late" end
        return "good"
    end
    if math.random() < self.def.failGas then return "gas" end
    return "freeze"
end

function Student:YellOkChance()
    return clamp(Config.YELL_OK_BASE - Config.YELL_OK_T * self.tension, Config.YELL_OK_MIN, Config.YELL_OK_BASE)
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

function Student:SetFoot(x, press, wobble)
    self.footTX = x
    self.tPress = press
    self.wobble = wobble or false
end

--- 默认表情：由紧张度决定（被锁定时不覆盖）
function Student:IdleFace()
    if self.faceHold > 0 then return end
    local f
    if self.tension >= 70 then f = "panic"
    elseif self.tension >= 45 then f = "nervous"
    else f = "hum" end
    if self.face ~= f then self.face = f; self.faceT = 0 end
end

--- dt = 模拟时间（受子弹时间影响）；idle = 没有正在处理的考点
function Student:Update(dt, idle)
    self.faceT = self.faceT + dt
    if self.faceHold > 0 then self.faceHold = math.max(0, self.faceHold - dt) end
    if self.bubbleT > 0 then
        self.bubbleT = self.bubbleT - dt
        if self.bubbleT <= 0 then self.bubble = nil end
    end
    if idle then
        local target = self.base + self.boost
        if self.tension > target then
            self.tension = math.max(target, self.tension - Config.TENSION_DECAY * dt)
        elseif self.tension < target then
            self.tension = math.min(target, self.tension + Config.TENSION_DECAY * dt)
        end
    end
    -- 脚：向目标踏板滑动（约 0.3 秒到位），犹豫时左右抖
    local tx = self.footTX
    if self.wobble then tx = tx + math.sin(self.faceT * 9) * 0.28 end
    local k = math.min(1, dt * 9)
    self.footX = self.footX + (tx - self.footX) * k
    self.press = self.press + (self.tPress - self.press) * math.min(1, dt * 14)
    self.shake = (self.face == "panic" or self.face == "freeze") and 1 or 0
end

return Student
