-- Drive.lua
-- 一节练车 / 一场考试的驾驶模拟（纯逻辑，不碰 UI）。
--
-- 世界坐标：s = 沿路前进方向（米），x = 横向（米，0 = 路中，右为正），h = 离地高度（米）。
-- car.s 是「车头」位置。考点的 e.s 是障碍物（雪糕筒 / 大鹅）位置，剩余距离 = e.s - car.s。
--
-- 碰撞设计（一维即可，车始终在路中间直行）：
--   ┌─────────────┐  e.s
--   │ 雪糕筒 / 鹅  │ ← 障碍物所在的那一排
--   └─────────────┘
--        ↑ remaining = e.s - car.s
--   ┌─────────────┐  car.s（车头）
--   │   教练车     │  长 4.5m
--   └─────────────┘
--   remaining ≤ 0 且车还在动 → 撞车；车速归零且 remaining > 0 → 停住，按「谁让它停的」判定。
--   边界：刚好贴着停（remaining 0~0.05）算停住；副刹提前把车停在决策点之外 → 不判定，松开后继续开。

local Config = require("game/Config")
local Student = require("game/Student")

local Drive = {}
Drive.__index = Drive

local min, max, random = math.min, math.max, math.random

local PARTICLES = 96
local FLOATERS = 10

function Drive.New(student, kind, plan, listener)
    local d = setmetatable({}, Drive)
    d.student = student
    d.kind = kind                     -- "lesson" | "exam"
    d.exam = kind == "exam"
    d.plan = plan
    d.listener = listener             -- function(key, event)
    d.nextIdx = 1
    d.cur = nil                       -- 正在处理的考点
    d.prev = nil                      -- 正在退场的考点
    d.car = { s = 0, v = 0, a = 0, pitch = 0, brakeLight = 0 }
    d.mode = "cruise"                 -- cruise / gas / coast / soft / hard / hold
    d.holdT = 0
    d.coachBrake = false
    d.time = 0
    d.endT = -1
    d.done = false
    d.slowTarget = 1
    d.slowmo = false
    d.puffT = 0
    d.shake = 0
    d.flash = 0
    d.flashColor = Config.PAL.bad
    d.airbag = 0
    d.crashed = false
    d.stats = { perfect = 0, self = 0, yell = 0, save = 0, early = 0, grab = 0, crash = 0 }
    d.particles = {}
    for i = 1, PARTICLES do d.particles[i] = { active = false } end
    d.floaters = {}
    for i = 1, FLOATERS do d.floaters[i] = { active = false } end
    d.banner = { text = nil, sub = nil, color = nil, t = 0, max = 1 }
    d.kmh = 0
    d.kmhText = "0"
    d:Spawn(Config.FIRST_SPAWN)
    student:SetFoot(Student.GAS, 0.3)
    student:Say(d.exam and Config.LINES.exam or Config.LINES.start, 1.4)
    print(string.format("[Drive] New %s plan=%d events", kind, #plan))
    return d
end

---------------------------------------------------------------------------
-- 特效池（预分配，不在每帧建表）
---------------------------------------------------------------------------
function Drive:Particle(kind, x, s, h, vx, vs, vh, life, color, size)
    for _, p in ipairs(self.particles) do
        if not p.active then
            p.active, p.kind = true, kind
            p.x, p.s, p.h = x, s, h
            p.vx, p.vs, p.vh = vx, vs, vh
            p.life, p.max = life, life
            p.color, p.size = color, size or 1
            p.rot, p.vr = random() * 6.28, (random() - 0.5) * 14
            return p
        end
    end
end

function Drive:Floater(text, x, s, h, color, size, life)
    local best, bestLife = nil, math.huge
    for _, f in ipairs(self.floaters) do
        if not f.active then best = f; break end
        if f.life < bestLife then best, bestLife = f, f.life end
    end
    best.active, best.text = true, text
    best.x, best.s, best.h = x, s, h
    best.color, best.size = color, size or 20
    best.life, best.max = life or 1.0, life or 1.0
end

function Drive:Banner(text, colorKey, sub, dur)
    local b = self.banner
    b.text, b.sub = text, sub
    b.color = Config.PAL[colorKey] or Config.PAL.text
    b.t, b.max = dur or 1.3, dur or 1.3
end

---------------------------------------------------------------------------
-- 考点
---------------------------------------------------------------------------
function Drive:Spawn(ahead)
    local kind = self.plan[self.nextIdx]
    if not kind then return end
    local e = {
        kind = kind, idx = self.nextIdx, s = self.car.s + ahead,
        state = "approach", intent = nil, t = 0, actT = -1,
        coachSaved = false, coachGrab = false, yellOk = false, yellT = -1,
        gap = 0, gapText = nil, result = nil,
        x = 0, fade = 1, fly = false, fh = 0, fvh = 0, walk = 0, honkT = 0,
    }
    if kind == "goose" then e.x = -4.6 end
    self.nextIdx = self.nextIdx + 1
    self.cur = e
    print(string.format("[Drive] Spawn #%d %s at s=%.1f", e.idx, kind, e.s))
end

function Drive:Remaining()
    local e = self.cur
    if not e then return math.huge end
    return e.s - self.car.s
end

function Drive:StudentBraking()
    return self.mode == "soft" or self.mode == "hard"
end

local function brakeDist(v, a) return v * v / (2 * a) end

local function decide(self, e)
    local st = self.student
    e.state = "decided"
    e.intent = st:Roll()
    e.t = 0
    print(string.format("[Drive] Decide #%d intent=%s skill=%.0f tension=%.0f p=%.2f", e.idx, e.intent, st.skill, st.tension, st:PSuccess()))
    if e.intent == "good" then
        st:SetFoot(Student.BRAKE, 0.12)
        st:SetFace("focus", 1.0)
        st:Say(Config.LINES.decideOk, 1.2)
    elseif e.intent == "late" then
        st:SetFoot(1.45, 0.0, true)
        st:SetFace("nervous", 2.0)
    elseif e.intent == "gas" then
        st:SetFoot(1.7, 0.0)
        st:SetFace("hum", 1.0)
        e.actT = Config.GAS_DELAY
    else -- freeze
        st:SetFoot(1.55, 0.0)
        e.actT = Config.FREEZE_DELAY
    end
    if self.onDecide then self.onDecide(e) end
end

local function stepIntent(self, e, dt, rem)
    local st, v = self.student, self.car.v
    if e.yellT >= 0 then
        e.yellT = e.yellT - dt
        if e.yellT < 0 then
            self.mode = "hard"
            st:SetFoot(Student.BRAKE, 1.0)
            st:SetFace("nervous", 1.0)
        end
        return
    end
    if self:StudentBraking() then return end
    if e.intent == "good" then
        if rem <= brakeDist(v, Config.SOFT_DECEL) + Config.SOFT_GAP then
            self.mode = "soft"
            st:SetFoot(Student.BRAKE, 0.6)
        end
    elseif e.intent == "late" then
        if rem <= brakeDist(v, Config.HARD_DECEL) + Config.LATE_GAP then
            self.mode = "hard"
            st:SetFoot(Student.BRAKE, 1.0)
            st:SetFace("panic", 0.8)
        end
    elseif e.actT >= 0 then
        e.actT = e.actT - dt
        if e.actT < 0 then
            if e.intent == "gas" then
                self.mode = "gas"
                st:SetFoot(Student.GAS, 1.0)
                st:SetFace("panic", 3.0)
                st:Say(Config.LINES.decideGas, 1.6)
                self:Floater("轰!", -0.6, self.car.s - Config.CAR_LEN, 0.6, Config.PAL.bad, 26, 0.9)
            else
                self.mode = "coast"
                st:SetFoot(1.55, 0.0)
                st:SetFace("freeze", 3.0)
                st:Say(Config.LINES.freeze, 1.6)
            end
        end
    end
end

local function resolve(self, e, key)
    local st = self.student
    e.state = "resolved"
    e.result = key
    self.stats[key] = (self.stats[key] or 0) + 1
    local info = Config.OUTCOMES[key]
    print(string.format("[Drive] Resolve #%d %s intent=%s gap=%.2f", e.idx, key, tostring(e.intent), e.gap))
    if key == "crash" then
        self.crashed = true
        self.car.v = 0
        self.mode = "hold"
        self.holdT = Config.HOLD_AFTER_CRASH
        self.shake = 1
        self.flash, self.flashColor = 0.6, Config.PAL.bad
        self.airbag = 1.3
        st:SetFace("dizzy", 1.6)
        st:SetFoot(1.5, 0.0)
        if e.kind == "goose" then
            st:Say(Config.LINES.crashGoose, 1.6)
            e.fly, e.fh, e.fvh = true, 0.3, 7
            for _ = 1, 22 do
                self:Particle("feather", e.x + (random() - 0.5) * 0.8, e.s, 0.5 + random() * 0.4,
                    (random() - 0.5) * 6, random() * 3, 1 + random() * 4, 1.4 + random() * 0.6, Config.PAL.lineWhite, 1)
            end
            self:Floater("嘎!!", e.x + 0.6, e.s, 1.6, Config.PAL.bad, 26, 1.1)
        else
            st:Say(Config.LINES.crashLine, 1.6)
            e.fade = 0
            for i = -1, 1 do
                self:Particle("cone", i * 1.4, e.s, 0.3, i * 3 + (random() - 0.5) * 2, 4 + random() * 3, 4 + random() * 2,
                    1.3, Config.PAL.cone, 1)
            end
        end
        for _ = 1, 10 do
            self:Particle("spark", (random() - 0.5) * 1.6, e.s, 0.5, (random() - 0.5) * 5, random() * 2, 1 + random() * 3,
                0.5, Config.PAL.perfect, 1)
        end
    else
        self.mode = "hold"
        self.holdT = Config.HOLD_AFTER_STOP
        if key == "self" then
            st:SetFace("proud", 1.4); st:Say(Config.LINES.self, 1.4)
        elseif key == "yell" then
            st:SetFace("annoyed", 1.4); st:Say(Config.LINES.yellOk, 1.4)
        elseif key == "grab" then
            st:SetFace("annoyed", 1.6); st:Say(Config.LINES.grab, 1.6)
        else
            st:SetFace("nervous", 1.2); st:Say(Config.LINES.saved, 1.4)
        end
        st:SetFoot(Student.BRAKE, 0.5)
        if key == "perfect" then
            self.shake = 0.5
            self.flash, self.flashColor = 0.35, Config.PAL.perfect
            for _ = 1, 16 do
                self:Particle("spark", (random() - 0.5) * 2.4, e.s - e.gap * 0.5, 0.4, (random() - 0.5) * 6, (random() - 0.5) * 2,
                    2 + random() * 3, 0.8, Config.PAL.perfect, 1.3)
            end
        end
        if e.kind == "goose" then e.honkT = 0.8 end
    end
    if e.coachSaved and key ~= "crash" then
        e.gapText = string.format("%.1fm", max(0, e.gap))     -- 只在判定时格式化一次
    end
    self:Banner(info.banner, info.color, e.gapText, key == "perfect" and 1.6 or 1.3)
    if self.listener then self.listener(key, e) end
end

---------------------------------------------------------------------------
-- 玩家操作（返回 true 表示生效）
---------------------------------------------------------------------------
function Drive:Yell()
    local st, e = self.student, self.cur
    local active = e and e.state == "decided" and not self:StudentBraking() and e.yellT < 0 and not e.yellOk
    if not active then
        st:AddTension(Config.YELL_TENSION * 0.5)
        st:SetFace("annoyed", 1.0)
        st:Say(Config.LINES.yellOk, 1.2)
        return true
    end
    local ok = random() < st:YellOkChance()
    st:AddTension(Config.YELL_TENSION)
    print(string.format("[Drive] Yell #%d ok=%s tension=%.0f", e.idx, tostring(ok), st.tension))
    if ok then
        e.yellOk = true
        e.yellT = Config.YELL_REACT + st.tension * 0.004
        st:SetFoot(1.3, 0.0)
        st:SetFace("nervous", 1.0)
        st:Say(Config.LINES.yellOk, 1.2)
    else
        -- 被吼慌了：一脚油门
        e.intent = "gas"
        e.actT = 0.25
        st:SetFace("panic", 2.0)
        st:Say(Config.LINES.yellBad, 1.4)
    end
    return true
end

function Drive:Calm()
    local st = self.student
    st:AddTension(-Config.CALM_TENSION)
    st:SetFace("happy", 1.0)
    st:Say(Config.LINES.calm, 1.0)
    return true
end

---------------------------------------------------------------------------
-- 每帧
---------------------------------------------------------------------------
function Drive:Update(dt)
    if self.done then return end
    self.time = self.time + dt
    local car, st = self.car, self.student
    local e = self.cur

    -- 考点：接近 → 做决定 → 执行
    local rem = self:Remaining()
    if e and e.state == "approach" and rem <= Config.DECIDE_DIST and car.v > 0.5 then
        decide(self, e)
    end
    if e and e.state == "decided" then
        e.t = e.t + dt
        stepIntent(self, e, dt, rem)
        -- 副刹介入的归属：她已经在刹 → 不算你的；她本来能停 → 抢刹；她要出事 → 救场
        if self.coachBrake and not e.coachSaved and not e.coachGrab and not self:StudentBraking() and e.yellT < 0 then
            if (e.intent == "good" or e.intent == "late") then
                e.coachGrab = true
                print("[Drive] Coach grab (she could stop)")
            else
                e.coachSaved = true
                print("[Drive] Coach save")
            end
        end
    end

    -- 车辆加速度
    local a
    if self.mode == "hold" then
        a = 0
        car.v = 0
        self.holdT = self.holdT - dt
        if self.holdT <= 0 then
            self.mode = "cruise"
            st:SetFoot(Student.GAS, 0.3)
            if self.prev then self.prev.state = "gone" end
            self.prev = self.cur
            if self.prev then self.prev.state = "clear" end
            self.cur = nil
            if self.nextIdx <= #self.plan and not (self.exam and self.crashed) then
                self:Spawn(Config.SPAWN_AHEAD)
            else
                self.endT = self.exam and self.crashed and 0.3 or Config.END_DRIVE
            end
        end
    elseif self.coachBrake then
        a = -Config.COACH_DECEL
    elseif self.mode == "gas" then
        a = Config.GAS_ACCEL
    elseif self.mode == "coast" then
        a = -Config.COAST_DECEL
    elseif self.mode == "soft" then
        a = -Config.SOFT_DECEL
    elseif self.mode == "hard" then
        a = -Config.HARD_DECEL
    else -- cruise
        if car.v < Config.CRUISE then a = Config.CRUISE_ACCEL
        else a = 0; car.v = Config.CRUISE end
    end
    car.a = a
    car.v = min(Config.V_MAX, max(0, car.v + a * dt))
    car.s = car.s + car.v * dt

    -- 判定：撞 / 停
    e = self.cur
    if e and (e.state == "decided" or e.state == "approach") then
        rem = e.s - car.s
        if rem <= 0 and (car.v > 0.2 or e.state == "decided") then
            e.gap = 0
            resolve(self, e, "crash")
        elseif car.v <= 0 and e.state == "decided" then
            e.gap = rem
            local key
            if e.coachSaved then
                if rem <= Config.PERFECT_GAP then key = "perfect"
                elseif rem <= Config.GOOD_GAP then key = "save"
                else key = "early" end
            elseif e.coachGrab then key = "grab"
            elseif e.yellOk then key = "yell"
            else key = "self" end
            resolve(self, e, key)
        end
    end

    -- 结束
    if self.endT >= 0 then
        self.endT = self.endT - dt
        if self.endT < 0 then
            self.done = true
            print("[Drive] Done " .. self.kind)
        end
    end

    -- 子弹时间：她没在刹、你也没踩，而副刹余量快没了
    self.slowTarget = 1
    e = self.cur
    if e and e.state == "decided" and not self.coachBrake and not self:StudentBraking() and e.yellT < 0 then
        local u = (e.s - car.s) - brakeDist(car.v, Config.COACH_DECEL)
        if u < Config.SLOWMO_U and car.v > Config.SLOWMO_V then self.slowTarget = Config.SLOWMO_SCALE end
    end

    -- 表现：车身俯仰、尾灯、排气
    local targetPitch = -a * 0.018
    car.pitch = car.pitch + (targetPitch - car.pitch) * min(1, dt * 8)
    local braking = (self.coachBrake or self:StudentBraking() or self.mode == "hold") and 1 or 0
    car.brakeLight = car.brakeLight + (braking - car.brakeLight) * min(1, dt * 12)
    if self.mode == "gas" then
        self.puffT = self.puffT - dt
        if self.puffT <= 0 then
            self.puffT = 0.07
            self:Particle("smoke", -0.55, car.s - Config.CAR_LEN, 0.25, (random() - 0.5) * 0.6, -1.5, 0.6 + random() * 0.4,
                0.7, Config.PAL.grey, 1)
        end
    end
    local kmh = math.floor(car.v * 3.6 + 0.5)
    if kmh ~= self.kmh then self.kmh = kmh; self.kmhText = tostring(kmh) end

    self:UpdateObjects(dt)
    self:UpdateFx(dt)
    local idle = not (self.cur and self.cur.state == "decided")
    if self.mode == "hold" then idle = false end
    st:Update(dt, idle)
    if idle and self.mode == "cruise" then st:IdleFace() end
end

function Drive:UpdateObjects(dt)
    for pass = 1, 2 do
        local e = pass == 1 and self.cur or self.prev
        if e and e.kind == "goose" then
            if e.fly then
                e.fvh = e.fvh - 14 * dt
                e.fh = e.fh + e.fvh * dt
                e.x = e.x + 6 * dt
                e.s = e.s + 4 * dt
            elseif e.state == "approach" or e.state == "decided" then
                local rem = e.s - self.car.s
                if rem < 44 and e.x < 0 then e.x = min(0, e.x + 2.2 * dt); e.walk = e.walk + dt end
            elseif e.state == "clear" then
                e.x = e.x + 2.4 * dt
                e.walk = e.walk + dt
            end
            if e.honkT > 0 then
                e.honkT = e.honkT - dt
                if e.honkT <= 0 then self:Floater("嘎!", e.x + 0.5, e.s, 1.4, Config.PAL.ink, 20, 0.8) end
            end
        elseif e and e.kind == "line" and e.state == "clear" then
            e.fade = max(0, e.fade - dt * 2.5)
        end
    end
    if self.prev and self.prev.state == "clear" and self.prev.s < self.car.s - 12 then self.prev.state = "gone" end
end

function Drive:UpdateFx(dt)
    for _, p in ipairs(self.particles) do
        if p.active then
            p.life = p.life - dt
            if p.life <= 0 then
                p.active = false
            else
                p.x = p.x + p.vx * dt
                p.s = p.s + p.vs * dt
                if p.kind == "smoke" then
                    p.vh = p.vh * (1 - dt)
                elseif p.kind == "feather" then
                    p.vh = max(-0.8, p.vh - 6 * dt)
                    p.vx = p.vx * (1 - dt * 1.5)
                else
                    p.vh = p.vh - 12 * dt
                end
                p.h = p.h + p.vh * dt
                if p.h < 0 and p.kind ~= "smoke" then p.h = 0; p.vh = -p.vh * 0.35; p.vx = p.vx * 0.6; p.vs = p.vs * 0.6 end
                p.rot = p.rot + p.vr * dt
            end
        end
    end
    for _, f in ipairs(self.floaters) do
        if f.active then
            f.life = f.life - dt
            f.h = f.h + dt * 1.2
            if f.life <= 0 then f.active = false end
        end
    end
    local b = self.banner
    if b.t > 0 then b.t = b.t - dt end
    if self.shake > 0 then self.shake = max(0, self.shake - dt * 2.5) end
    if self.flash > 0 then self.flash = max(0, self.flash - dt * 2) end
    if self.airbag > 0 then self.airbag = max(0, self.airbag - dt) end
end

return Drive
