-- Drive.lua
-- 一节练车 / 一场考试的驾驶模拟（纯逻辑，支持 v0.1 兼容事件 + v0.2~v0.5 142条问题表驱动 + 7种教练手段 + 科目二正俯视 + 灯光模拟）。

local Config = require("game/Config")
local Student = require("game/Student")
local Problems = require("game/Problems")
local Director = require("game/Director")
local Audio = require("game/Audio")
local Route = require("game/Route")

local Drive = {}
Drive.__index = Drive

local min, max, abs, random, sin, cos = math.min, math.max, math.abs, math.random, math.sin, math.cos

local PARTICLES = 96
local FLOATERS = 12

local PHASE_MAP = {
    line         = "cruise",
    goose        = "hazard",
    intersection = "junction",
    crosswalk    = "junction",
    lane_change  = "lane",
    bus_stop     = "hazard",
    night_road   = "night",
    park_exit    = "exit",
    reverse_bay  = "sub2",
    parallel     = "sub2",
    slope        = "sub2",
    scurve       = "sub2",
    -- v0.3 补全的考点类型（让 turn/start/shift/prestart/park 五类问题不再是死数据）
    start        = "start",
    turn         = "turn",
    turn_left    = "turn",
    turn_right   = "turn",
    turn_s       = "turn",
    park         = "park",
    shift        = "shift",
}

-- 一个考点可以从多个阶段池里抽问题（例如「起步」同时覆盖上车准备 A 类 + 起步操作 B 类）
local PHASE_POOL = {
    start = { "prestart", "start" },
    shift = { "shift", "cruise" },
}

-- 操作型考点：不产生实体碰撞，车开过即通过；玩家需在问题时间窗内用喊话/安抚/手刹化解
local SOFT_KINDS = {
    start = true,
    shift = true,
    park  = true,
}

-- 必须完全停稳才能通过的考点（红灯 / 斑马线有行人）
local STOP_KINDS = {
    intersection = true,
    crosswalk    = true,
}

local function contains(tbl, val)
    if not tbl then return false end
    for _, v in ipairs(tbl) do
        if v == val then return true end
    end
    return false
end

function Drive.New(student, kind, plan, listener, opts)
    local d = setmetatable({}, Drive)
    opts = opts or {}
    d.student = student
    d.kind = kind
    d.exam = kind == "exam"
    d.modeType = opts.mode or "sub3"          -- "sub3" | "sub2"
    d.tier = opts.tier or (student and student.tier) or 1
    d.bonuses = opts.bonuses or {}
    d.remindedCat = opts.remindedCat
    d.v2Enabled = opts.v2Enabled == true      -- 完整问题表驱动开关（兼容旧 test_logic）
    d.plan = plan
    d.listener = listener
    d.director = opts.director or Director.New(d.tier, d.exam, d.modeType, d.remindedCat)

    -- 路线：把考点序列编译成带真实几何的路径（弯道有曲率、路口有宽度）
    d.route = (d.modeType == "sub2") and Route.Compile({ "line" }) or Route.Compile(plan, { firstTurnDir = opts.firstTurnDir })
    d.routeAngle = 0

    d.nextIdx = 1
    d.cur = nil
    d.prev = nil
    d.car = {
        s = 0, v = 0, a = 0, pitch = 0, brakeLight = 0,
        x = 0, yaw = 0, steerBias = 0, coachSteer = 0, prevCoachSteer = 0,
        onSlope = false, rollingBack = false, stalled = false,
        driftWarn = false,
    }
    d.dash = {
        rpm = 900,
        gear = 2,
        handbrakeOn = false,
        seatbeltOff = false,
        blinker = "none",          -- "none" | "left" | "right"
        lights = "off",            -- "off" | "low" | "high" | "fog"
        doorOpen = false,
        wiperOn = false,
        phoneOnDash = false,
        sunGlare = false,
    }
    d.mirror = {
        misaligned = false,
        alert = false,
        rearCarDist = 18,
        rearHonking = false,
        ebikeRight = false,
        ambulance = false,
    }
    d.env = {
        weather = opts.weather or "sunny",    -- "sunny" | "rain" | "fog" | "night"
        signal = "green",                     -- "green" | "yellow" | "red"
        crosswalk = false,
        schoolZone = false,
        curve = 0,
    }
    d.subject2 = {
        active = (d.modeType == "sub2" and d.v2Enabled),
        maneuver = "reverse_bay",
        carX = -1.8, carY = -6.5, carYaw = 0,
        bayX = 1.6, bayY = 0,
        progress = 0,
        clearance = 0.65,
        slopeHold = 0,
    }
    d.lightSim = {
        active = opts.lightSim == true,
        idx = 0,
        prompt = nil,
        timer = 0,
        maxTimer = 5.0,
        resolved = false,
        passedCount = 0,
        total = #Config.LIGHT_SIM_PROMPTS,
    }

    d.mode = "cruise"
    d.holdT = 0
    d.coachBrake = false
    d.waitLight = false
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
    d.examScore = 100
    d.passThreshold = (d.modeType == "sub2") and 80 or 90
    d.crossLessonBatteryDead = false

    d.activeProblems = {}
    d.statuses = {}               -- [id] = remainingTime
    d.problemSpawnCd = 1.1
    d.murphyUsed = 0

    d.stats = { perfect = 0, self = 0, yell = 0, point = 0, doit = 0, save = 0, early = 0, grab = 0, crash = 0 }
    d.particles = {}
    for i = 1, PARTICLES do d.particles[i] = { active = false } end
    d.floaters = {}
    for i = 1, FLOATERS do d.floaters[i] = { active = false } end
    d.banner = { text = nil, sub = nil, color = nil, t = 0, max = 1 }
    d.kmh = 0
    d.kmhText = "0"

    -- 跨节连锁：上一节 M05 忘关灯导致亏电打不着火
    if d.v2Enabled and opts.batteryDead then
        d:ActivateProblem(Problems.BY_ID["A05"], true)
    end
    -- 灯光模拟先导
    if d.lightSim.active then
        d:AdvanceLightSim()
    end

    d:Spawn(d.plan[1] == "start" and Config.START_SPAWN or Config.FIRST_SPAWN)
    student:SetFoot(Student.OFF_BRAKE, 0.25)
    student:Say(d.exam and Config.LINES.exam or Config.LINES.start, 1.4)
    return d
end

---------------------------------------------------------------------------
-- 特效池（零帧内分配）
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
-- 问题表驱动核心（v0.2~v0.5）
---------------------------------------------------------------------------
function Drive:StatusMultForPhase(phase)
    local function hit(p)
        if type(phase) == "table" then
            for _, v in ipairs(phase) do
                if v == p then return true end
            end
            return false
        end
        return phase == p
    end
    local m = 1.0
    if self.statuses["K03"] then m = m * 1.8 end
    if self.statuses["K01"] and hit("cruise") then m = m * 1.5 end
    if self.statuses["A03"] and (hit("lane") or hit("turn") or hit("exit")) then m = m * 2.0 end
    return m
end

function Drive:HasActiveProblem(pid)
    for _, ap in ipairs(self.activeProblems) do
        if ap.id == pid then return true end
    end
    return false
end

local function syncDashFromProblem(self, prob, active)
    local id = prob.id
    local on = active
    if id == "A01" or id == "M07" then self.dash.seatbeltOff = on
    elseif id == "B03" or id == "H04" or id == "M02" then self.dash.handbrakeOn = (id == "B03") and on or false
    elseif id == "A04" then self.dash.doorOpen = on
    elseif id == "A10" or id == "K03" then self.dash.phoneOnDash = on
    elseif id == "A03" then self.mirror.misaligned = on
    elseif id == "E08" then self.dash.blinker = on and "left" or "none"
    elseif id == "B04" or id == "E07" or id == "G01" or id == "H03" then
        if on then self.dash.blinker = "none" end
    elseif id == "J01" or id == "M05" then
        self.dash.lights = (id == "J01") and (on and "off" or "low") or (on and "high" or "off")
    elseif id == "J02" or id == "J06" then
        self.dash.lights = on and "high" or "low"
    elseif id == "J07" or id == "L08" or id == "L12" then
        if on and id == "L12" then self.env.weather = "rain" end
        self.dash.wiperOn = not on
    elseif id == "K13" then
        self.dash.sunGlare = on
    elseif id == "L07" or id == "F10" or id == "D06" or id == "G10" then
        self.mirror.rearHonking = on
        if on then Audio.Play("horn", 0.4) end
    elseif id == "E10" or id == "F11" or id == "M04" then
        self.mirror.ebikeRight = on
    elseif id == "L10" then
        self.mirror.ambulance = on
        if on then Audio.Play("horn", 0.5) end
    elseif id == "I09" then
        self.car.onSlope = on
        self.car.rollingBack = on
    end
end

--- 失败时告诉玩家「本来该做什么」，让玩家能建立因果，而不是只看到「你错了」
local METHOD_HINTS = {
    yell      = function(p) return "该喊「" .. (p.yellCmd or "刹车") .. "」" end,
    brake     = function() return "该踩副刹" end,
    calm      = function() return "该安抚她" end,
    handbrake = function() return "该拉手刹" end,
    steer     = function() return "该扶一把方向" end,
    point     = function() return "该指给她看" end,
    doit      = function() return "该替她操作" end,
}
local HINT_ORDER = { "yell", "brake", "calm", "handbrake", "steer", "point", "doit" }

local function correctHint(prob)
    local fixes = prob and prob.fixes or {}
    for _, k in ipairs(HINT_ORDER) do
        if contains(fixes, k) then
            local f = METHOD_HINTS[k]
            if f then return f(prob) end
        end
    end
    return nil
end

function Drive:ActivateProblem(prob, forceImmediate)
    if not prob or self:HasActiveProblem(prob.id) then return nil end
    local leadBonus = self.bonuses.leadBonus or 0
    local tierDef = self.director.tierDef
    local baseLead = forceImmediate and 0.1 or ((tierDef.lead or 1.0) * (prob.tell.lead or 1.0) + leadBonus)
    local isFake = (not self.exam) and (random() < (tierDef.fake or 0) * (prob.fake or 0.15) * 4)
    local ap = {
        id = prob.id,
        def = prob,
        state = "tell",               -- tell -> active -> resolved
        tellT = baseLead,
        activeT = 0,
        window = prob.fatal and 2.6 or 3.4,
        fake = isFake,
        yellT = -1,
        pointT = -1,
        resolved = false,
    }
    self.activeProblems[#self.activeProblems + 1] = ap
    self.student:MarkSeen(prob.id)
    syncDashFromProblem(self, prob, true)
    -- 视觉与语音预警（每个通道都要有「主视野可见」的表现，玩家才知道该看哪）
    self.student:Say(prob.line, 1.8)
    local ch = prob.tell.ch
    if ch == "face" or ch == "voice" then
        self.student:SetFace(prob.fatal and "panic" or "nervous", 1.8)
    elseif ch == "foot" then
        self.student:SetFoot(Student.OFF_BRAKE, 0.2, true)
    elseif ch == "hand" then
        self.car.steerBias = (random() < 0.5 and -1 or 1) * 0.42
        self.student:SetFace("nervous", 1.6)
    elseif ch == "dash" then
        -- 仪表类：让对应指示灯闪烁，并让学员紧张地瞟仪表
        syncDashFromProblem(self, prob, true)
        self.student:SetFace("nervous", 1.8)
    elseif ch == "mirror" then
        -- 后视镜类：后视镜出现红框/后车逼近
        self.mirror.alert = true
        self.student:SetFace("nervous", 1.6)
        self.student:Say("后…后面有车？", 1.6)
    elseif ch == "road" then
        -- 路面类：车身开始跑偏，提示玩家注意方向
        self.car.steerBias = (random() < 0.5 and -1 or 1) * 0.28
        self.car.driftWarn = true
    end
    return ap
end

function Drive:ResolveProblem(ap, method, success)
    if not ap or ap.resolved then return end
    ap.resolved = true
    ap.state = "resolved"
    local prob = ap.def
    syncDashFromProblem(self, prob, false)
    self.car.steerBias = 0
    self.car.rollingBack = false
    self.car.driftWarn = false
    self.mirror.alert = false

    if prob.isStatus and not success then
        self.statuses[prob.id] = 6.0
    end

    if success then
        self.director:NoteSave(self.time)
        if method == "yell" or method == "point" or method == "self" then
            self.student:GainMastery(prob.id, method == "self" and 0.35 or 0.25)
            self.stats[method] = (self.stats[method] or 0) + 1
            self:Banner(prob.name .. " 已化解", "good", "+熟练度", 1.1)
            Audio.Play("ding", 0.55)
        elseif method == "doit" then
            self.student:AddProblemDep(prob.id, 1)
            self.stats.doit = (self.stats.doit or 0) + 1
            self:Banner("代劳：" .. prob.name, "warn", "她没学会", 1.1)
            Audio.Play("click", 0.5)
        else
            self.stats.save = (self.stats.save or 0) + 1
            self:Banner("稳住：" .. prob.name, "perfect", method == "steer" and "修正方向" or "及时拉刹", 1.1)
            Audio.Play("ding", 0.5)
        end
        self.director:RecordTimeline(self.time, prob, method, "成功化解")
    else
        -- 没救住：扣分/加压/连锁
        self.student:AddTension(prob.fatal and 20 or 10)
        if self.exam then
            self.examScore = max(0, self.examScore - (prob.deduct or 0))
            if prob.exam == "fail" then
                self.crashed = true
                self:Banner("考试不合格：" .. prob.name, "bad", "扣100分", 1.6)
            elseif (prob.deduct or 0) > 0 then
                self:Banner("扣" .. prob.deduct .. "分 · " .. prob.name, "warn", "注意细节", 1.3)
            end
        else
            self:Banner("失误：" .. prob.name, prob.fatal and "bad" or "warn", correctHint(prob) or prob.line, 1.6)
        end
        if prob.fatal then Audio.Play("crash", 0.6) else Audio.Play("horn", 0.45) end
        self.director:RecordTimeline(self.time, prob, "miss", prob.line)

        -- 触发连锁反应
        local chains = self.director:EvaluateChains(self, prob.id, "miss")
        for _, cid in ipairs(chains) do
            local cp = Problems.BY_ID[cid]
            if cp then self:ActivateProblem(cp, false) end
        end
    end
end

function Drive:AdvanceLightSim()
    local ls = self.lightSim
    ls.idx = ls.idx + 1
    if ls.idx > ls.total then
        ls.active = false
        ls.resolved = true
        self:Banner("灯光模拟结束", "good", ls.passedCount .. "/" .. ls.total .. " 正确", 1.4)
        return
    end
    local p = Config.LIGHT_SIM_PROMPTS[ls.idx]
    ls.prompt = p
    ls.timer = ls.maxTimer
    ls.studentWrong = random() < (self.exam and 0.45 or 0.55)
    self.dash.lights = ls.studentWrong and p.wrong or p.expect
    self.student:Say(p.text, 2.0)
    Audio.Play("ding", 0.5)
end

---------------------------------------------------------------------------
-- 考点生成与旧逻辑兼容
---------------------------------------------------------------------------
function Drive:Spawn(ahead)
    local kind = self.plan[self.nextIdx]
    if not kind then return end
    local e = {
        kind = kind, idx = self.nextIdx, s = self.car.s + ahead,
        state = "approach", intent = nil, t = 0, actT = -1,
        noticed = false, triggered = false, sigChangeT = -1,
        ebikeX = 3.8, busX = -2.3,
        coachSaved = false, coachGrab = false, yellOk = false, yellT = -1,
        gap = 0, gapText = nil, result = nil,
        x = 0, fade = 1, fly = false, fh = 0, fvh = 0, walk = 0, honkT = 0,
        soft = SOFT_KINDS[kind] == true,
        turnDir = 1, pedX = nil, pedWalk = 0, pedSpeed = 1.5,
    }
    if kind == "goose" then e.x = -4.4 end
    local mark = self.route and self.route.marks[self.nextIdx]
    if mark then e.turnDir = mark.dir end
    if kind == "intersection" then
        -- 一部分路口一开始就是红灯（必须停），其余接近时才变灯
        self.env.signal = (random() < Config.LIGHT_RED_SHARE) and "red" or "green"
        self.env.crosswalk = true
    elseif kind == "crosswalk" then
        self.env.signal = "green"
        self.env.crosswalk = true
        e.pedX = 4.6
    else
        self.env.signal = "green"
        self.env.crosswalk = false
    end
    if self.modeType == "sub2" and self.v2Enabled then
        self.subject2.active = true
        self.subject2.maneuver = kind
        self.subject2.progress = 0
        self.subject2.carX = (kind == "reverse_bay") and -1.8 or -1.2
        self.subject2.carY = -6.0
        self.subject2.carYaw = 0
        self.car.onSlope = (kind == "slope")
    else
        self.car.onSlope = false
    end
    self.nextIdx = self.nextIdx + 1
    self.cur = e

    -- 完整问题表驱动：为当前阶段抽选问题
    if self.v2Enabled then
        local phase = PHASE_POOL[kind] or PHASE_MAP[kind] or "cruise"
        if self.exam and self.murphyUsed == 0 and self.nextIdx > 2 then
            self.murphyUsed = 1
            self:ActivateProblem(self.director:PickMurphyProblem(self), false)
        elseif self.exam and self.nextIdx > #self.plan and self.murphyUsed < 2 then
            self.murphyUsed = 2
            self:ActivateProblem(self.director:PickExamSpecial("exit"), false)
        elseif self.director:ShouldTriggerClimax(self) then
            local p1 = self.director:PickNext(self, phase, true)
            local p2 = self.director:PickNext(self, "cruise", true)
            if p1 then self:ActivateProblem(p1, false) end
            if p2 then self:ActivateProblem(p2, false) end
        else
            local picked = self.director:PickNext(self, phase, false)
            if picked then self:ActivateProblem(picked, false) end
        end
    end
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

-- 新考点类型的预警台词（避免统一说「前面有障碍」）
local KIND_NOTICE_LINES = {
    start      = "起步前检查一下…",
    turn       = "前面路口，慢点…",
    turn_left  = "前面要左转…",
    turn_right = "前面要右转…",
    turn_s     = "前面是 S 弯…",
    crosswalk  = "前面人行道…",
    park       = "靠边停车咯…",
    shift      = "注意换挡…",
}

local function notice(self, e, rem)
    local st = self.student
    if Config.SUDDEN_EVENTS and Config.SUDDEN_EVENTS[e.kind] then
        if not e.triggered and rem <= Config.SUDDEN_DIST then
            e.triggered = true
            e.noticed = true
            st:SetFace("nervous", 1.8)
            st:SetFoot(0.55, 0.08, true, "hesitate")
            if e.kind == "goose" then
                st:Say(Config.LINES.noticeGoose, 1.3)
                self:Floater("突然冲出!", 0, e.s, 3.2, Config.PAL.perfect, 18, 1.0)
                Audio.Play("horn", 0.35)
            elseif e.kind == "intersection" then
                self.env.signal = "yellow"
                e.sigChangeT = 0.45
                st:Say(Config.LINES.noticeSignal, 1.3)
                self:Floater("突然变灯!", 1.2, e.s, 3.6, Config.PAL.perfect, 18, 1.0)
            else
                st:Say(Config.LINES.noticeBus, 1.3)
                self:Floater("突然切出!", -0.8, e.s, 3.8, Config.PAL.perfect, 18, 1.0)
                Audio.Play("horn", 0.3)
            end
        end
    else
        if not e.noticed and rem <= Config.NOTICE_DIST then
            e.noticed = true
            st:SetFace("focus", 2.2)
            st:Say(KIND_NOTICE_LINES[e.kind] or Config.LINES.noticeStatic, 1.4)
            st:SetFoot(0.30, 0.12, false, "ready")
        end
    end
end

-- 路口 / 人行横道：接近时信号灯自动变化，让「该减速/该停」有路面依据
local function updateSignal(self, e, rem)
    if not e or e.state == "gone" or e.state == "clear" then return end
    if e.kind ~= "intersection" and e.kind ~= "crosswalk" then return end
    if self.waitLight then return end
    if e.kind == "crosswalk" and rem <= Config.PED_TRIGGER_DIST and not e.pedStarted then
        e.pedStarted = true
        self:Floater("行人过街!", 0, e.s, 3.0, Config.PAL.perfect, 18, 1.0)
        Audio.Play("horn", 0.3)
    elseif e.kind == "intersection" then
        -- 绿灯接近 → 黄灯（要判断过还是不过）→ 红灯（必须停）
        if self.env.signal == "green" and rem <= Config.LIGHT_YELLOW_DIST then
            self.env.signal = "yellow"
            self:Floater("黄灯!", 1.0, e.s, 2.6, Config.PAL.warn, 20, 1.0)
        elseif self.env.signal == "yellow" and rem <= Config.LIGHT_RED_DIST then
            self.env.signal = "red"
            self:Floater("红灯!", 1.0, e.s, 2.4, Config.PAL.bad, 22, 1.0)
        end
    end
end

local function decide(self, e)
    local st = self.student
    e.state = "decided"
    e.noticed = true
    if Config.SUDDEN_EVENTS and Config.SUDDEN_EVENTS[e.kind] then e.triggered = true end
    e.intent = st:Roll(e.kind)
    e.t = 0
    if e.intent == "good" then
        st:SetFoot(Student.ON_BRAKE, 0.18, false, "brake")
        st:SetFace("focus", 1.6)
        st:Say(Config.LINES.decideOk, 1.3)
    elseif e.intent == "late" then
        st:SetFoot(0.42, 0.05, true, "hesitate")
        st:SetFace("nervous", 2.2)
        st:Say(Config.LINES.decideLate, 1.4)
    elseif e.intent == "gas" then
        st:SetFoot(Student.OFF_BRAKE, 0.08, true, "search")
        st:SetFace("nervous", 2.2)
        st:Say(Config.LINES.searchBrake, 1.3)
        e.actT = Config.GAS_DELAY
    else
        st:SetFoot(Student.OFF_BRAKE, 0.0, true, "search")
        st:SetFace("nervous", 2.0)
        st:Say(Config.LINES.searchFreeze, 1.3)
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
            st:SetFoot(Student.ON_BRAKE, 1.0, false, "brake")
            st:SetFace("nervous", 1.0)
        end
        return
    end
    if self:StudentBraking() then return end
    if e.intent == "good" then
        if rem <= brakeDist(v, Config.SOFT_DECEL) + Config.SOFT_GAP then
            self.mode = "soft"
            st:SetFoot(Student.ON_BRAKE, 0.6, false, "brake")
        end
    elseif e.intent == "late" then
        if rem <= brakeDist(v, Config.HARD_DECEL) + Config.LATE_GAP then
            self.mode = "hard"
            st:SetFoot(Student.ON_BRAKE, 1.0, false, "brake")
            st:SetFace("panic", 0.8)
        end
    elseif e.actT >= 0 then
        e.actT = e.actT - dt
        if e.actT < 0 then
            if e.intent == "gas" then
                self.mode = "gas"
                st:SetFoot(Student.OFF_BRAKE, 1.0, false, "gas")
                st:SetFace("panic", 3.0)
                st:Say(Config.LINES.decideGas, 1.6)
                self:Floater("轰!", -0.6, self.car.s - Config.CAR_LEN, 0.6, Config.PAL.bad, 26, 0.9)
                Audio.Play("gas", 0.55)
            else
                self.mode = "coast"
                st:SetFoot(0.75, 0.0, false, "freeze")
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
    if key == "violation" then
        -- 红灯 / 斑马线有行人时冲过停止线
        self.shake = 0.4
        self.flash, self.flashColor = 0.3, Config.PAL.bad
        st:SetFace("panic", 1.4)
        st:Say((e.kind == "crosswalk") and "哎呀有人！" or "红灯没看见！", 1.6)
        Audio.Play("horn", 0.7)
        self:Banner("违规通过！", "bad", (e.kind == "crosswalk") and "斑马线不让行人" or "闯红灯", 1.5)
        if self.exam then
            self.examScore = max(0, self.examScore - (e.deductStop or 100))
        end
        self.director:RecordTimeline(self.time, { id = e.kind == "crosswalk" and "F08" or "F01",
            name = e.kind == "crosswalk" and "斑马线不让行人" or "没看灯闯红灯",
            deduct = 100, fatal = true, line = st.bubble or "" }, "miss", "路口违规")
    elseif key == "crash" then
        self.crashed = true
        self.examScore = 0
        self.car.v = 0
        self.mode = "hold"
        self.holdT = Config.HOLD_AFTER_CRASH
        self.shake = 1
        self.flash, self.flashColor = 0.6, Config.PAL.bad
        self.airbag = 1.3
        st:SetFace("dizzy", 1.6)
        st:SetFoot(Student.OFF_BRAKE, 0.25, false, "cruise")
        Audio.Play("crash", 0.75)
        self.director:RecordTimeline(self.time, { id = "CRASH", name = "撞车事故", deduct = 100, fatal = true }, "crash", e.kind)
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
            Audio.Play("ding", 0.45)
        elseif key == "yell" then
            st:SetFace("annoyed", 1.4); st:Say(Config.LINES.yellOk, 1.4)
            Audio.Play("ding", 0.5)
        elseif key == "grab" then
            st:SetFace("annoyed", 1.6); st:Say(Config.LINES.grab, 1.6)
            Audio.Play("brake", 0.45)
        else
            st:SetFace("nervous", 1.2); st:Say(Config.LINES.saved, 1.4)
        end
        st:SetFoot(Student.ON_BRAKE, 0.5, false, "brake")
        if key == "perfect" then
            self.shake = 0.5
            self.flash, self.flashColor = 0.35, Config.PAL.perfect
            Audio.Play("perfect", 0.7)
            self.director:NoteSave(self.time)
            for _ = 1, 16 do
                self:Particle("spark", (random() - 0.5) * 2.4, e.s - e.gap * 0.5, 0.4, (random() - 0.5) * 6, (random() - 0.5) * 2,
                    2 + random() * 3, 0.8, Config.PAL.perfect, 1.3)
            end
        end
        if e.kind == "goose" then e.honkT = 0.8 end
    end
    if e.coachSaved and key ~= "crash" then
        e.gapText = string.format("%.1fm", max(0, e.gap))
    end
    self:Banner(info.banner, info.color, e.gapText, key == "perfect" and 1.6 or 1.3)
    if self.listener then self.listener(key, e) end
end

--- 操作型考点通过：不撞车，未化解的问题按失误结算，然后照常生成下一个考点
function Drive:PassEvent(e)
    -- 倒序遍历：ResolveProblem 可能触发连锁反应往列表尾部追加，不影响已访问的索引
    for i = #self.activeProblems, 1, -1 do
        local ap = self.activeProblems[i]
        if ap and not ap.resolved then
            self:ResolveProblem(ap, "miss", false)
        end
    end
    e.state = "clear"
    e.result = e.result or "pass"
    self.prev = e
    self.cur = nil
    self.waitLight = false
    self.env.signal = "green"
    if self.nextIdx <= #self.plan and not (self.exam and self.crashed) then
        self:Spawn(Config.SPAWN_AHEAD)
    else
        self.endT = (self.exam and self.crashed) and 0.3 or Config.END_DRIVE
    end
end

---------------------------------------------------------------------------
-- 7 种教练手段
---------------------------------------------------------------------------
function Drive:GetYellOptions()
    local target = nil
    for _, ap in ipairs(self.activeProblems) do
        if not ap.resolved then target = ap; break end
    end
    if target then
        local right = target.def.yellCmd or "刹车"
        local w1 = (target.def.wrongCmds and target.def.wrongCmds[1]) or "加点油"
        local w2 = (target.def.wrongCmds and target.def.wrongCmds[2]) or "打死"
        return {
            { cmd = right, correct = true,  problemId = target.id },
            { cmd = w1,    correct = false, problemId = target.id },
            { cmd = w2,    correct = false, problemId = target.id },
        }
    end
    return {
        { cmd = "刹车",   correct = true },
        { cmd = "慢点",   correct = true },
        { cmd = "加点油", correct = false },
    }
end

function Drive:CastYell(cmd)
    local st, e = self.student, self.cur
    self.director:SetBusy("mouth", 0.8)
    Audio.Play("yell", 0.55)

    -- 检查是否命中灯光模拟
    if self.lightSim.active and self.lightSim.prompt then
        local p = self.lightSim.prompt
        if cmd == "打灯" or cmd == "关灯" then
            self.dash.lights = p.expect
            self.lightSim.passedCount = self.lightSim.passedCount + 1
            self:Banner("灯光正确！", "good", p.text, 0.9)
            self:AdvanceLightSim()
            return true
        end
    end

    -- 优先查找精确匹配指令的活跃问题；若无精确匹配，再取首个支持喊话的活跃问题
    local targetAp = nil
    for _, ap in ipairs(self.activeProblems) do
        if not ap.resolved and contains(ap.def.fixes, "yell") and cmd ~= nil and cmd == ap.def.yellCmd then
            targetAp = ap
            break
        end
    end
    if not targetAp then
        for _, ap in ipairs(self.activeProblems) do
            if not ap.resolved and contains(ap.def.fixes, "yell") then
                targetAp = ap
                break
            end
        end
    end
    if targetAp then
        local isRight = (cmd == nil) or (cmd == targetAp.def.yellCmd)
        st:AddTension(Config.YELL_TENSION)
        local ok = isRight and (random() < st:YellOkChance(self.bonuses.yellBonus))
        if ok then
            self:ResolveProblem(targetAp, "yell", true)
            return true
        else
            -- 喊错或吓慌了：连锁反应 D01
            st:SetFace("panic", 2.0)
            st:Say(Config.LINES.yellBad, 1.4)
            self:ResolveProblem(targetAp, "yell", false)
            if self.v2Enabled then
                local chains = self.director:EvaluateChains(self, targetAp.id, "yell_fail")
                for _, cid in ipairs(chains) do
                    local cp = Problems.BY_ID[cid]
                    if cp then self:ActivateProblem(cp, false) end
                end
            end
            return true
        end
    end

    -- 兜底走 v0.1 刹车喊停流程
    return self:Yell()
end

function Drive:Yell()
    local st, e = self.student, self.cur
    self.director:SetBusy("mouth", 0.8)
    local active = e and e.state == "decided" and not self:StudentBraking() and e.yellT < 0 and not e.yellOk
    if not active then
        st:AddTension(Config.YELL_TENSION * 0.5)
        st:SetFace("annoyed", 1.0)
        st:Say(Config.LINES.yellOk, 1.2)
        return true
    end
    local ok = random() < st:YellOkChance(self.bonuses.yellBonus)
    st:AddTension(Config.YELL_TENSION)
    if ok then
        e.yellOk = true
        e.yellT = Config.YELL_REACT + st.tension * 0.004
        st:SetFoot(0.35, 0.0, false, "ready")
        st:SetFace("nervous", 1.0)
        st:Say(Config.LINES.yellOk, 1.2)
    else
        e.intent = "gas"
        e.actT = 0.25
        st:SetFace("panic", 2.0)
        st:Say(Config.LINES.yellBad, 1.4)
    end
    return true
end

function Drive:Calm()
    local st = self.student
    self.director:SetBusy("mouth", 0.6)
    st:AddTension(-(Config.CALM_TENSION + (self.bonuses.calmBonus or 0)))
    st:SetFace("happy", 1.0)
    st:Say(Config.LINES.calm, 1.0)
    Audio.Play("calm", 0.55)
    -- 清除心理紧张类问题
    for _, ap in ipairs(self.activeProblems) do
        if not ap.resolved and contains(ap.def.fixes, "calm") then
            self:ResolveProblem(ap, "self", true)
        end
    end
    return true
end

--- 口头纠偏：等价于喊「回正」（不再有方向盘拖拽输入）
function Drive:SetCoachSteer(norm)
    norm = max(-1, min(1, norm or 0))
    if abs(norm) > 0.12 then
        self:CastYell("回正")
    end
end

--- 手段别名：拉手刹 = 喊「拉手刹」
function Drive:PullHandbrake()
    return self:CastYell("拉手刹")
end

--- 指点（手部 1.0s，不出声提醒，紧张不涨，0.8s 生效）
function Drive:PointAt(target)
    local cmd = (target == "mirror") and "看镜子" or ((target == "dash") and "看路" or "看远处")
    return self:CastYell(cmd)
end

--- 口头指令：等价于喊对应开关的指令（不再替她操作）
local SWITCH_CMD = {
    blinker  = "打灯",
    lights   = "打灯",
    wiper    = "看路",
    seatbelt = "安全带",
    handbrake= "拉手刹",
    phone    = "别看手机",
    visor    = "看远处",
    door     = "关门",
    gear     = "挂P挡",
    mirror   = "看镜子",
}

function Drive:DoIt(switchId)
    return self:CastYell(SWITCH_CMD[switchId] or "慢点")
end

---------------------------------------------------------------------------
-- 每帧更新
---------------------------------------------------------------------------
function Drive:Update(dt)
    if self.done then return end
    self.time = self.time + dt
    self.director:Update(dt)
    local car, st = self.car, self.student
    local e = self.cur

    -- 灯光模拟倒计时
    if self.lightSim.active and self.lightSim.prompt then
        self.lightSim.timer = self.lightSim.timer - dt
        if self.lightSim.timer <= 0 then
            if self.dash.lights == self.lightSim.prompt.expect then
                self.lightSim.passedCount = self.lightSim.passedCount + 1
            else
                if self.exam then self.examScore = max(0, self.examScore - 10) end
                self:Banner("灯光未按指令操作", "bad", self.exam and "扣10分" or "注意听题", 1.1)
            end
            self:AdvanceLightSim()
        end
    end

    -- 活跃问题表驱动推进
    for _, ap in ipairs(self.activeProblems) do
        if not ap.resolved then
            if ap.pointT >= 0 then
                ap.pointT = ap.pointT - dt
                if ap.pointT < 0 then
                    self:ResolveProblem(ap, "point", true)
                end
            elseif ap.state == "tell" then
                ap.tellT = ap.tellT - dt
                if ap.tellT <= 0 then
                    if ap.fake then
                        ap.resolved = true
                        ap.state = "resolved"
                        syncDashFromProblem(self, ap.def, false)
                        self:Banner("虚惊一场！她自己改了", "good", ap.def.name, 1.0)
                    else
                        ap.state = "active"
                        ap.activeT = 0
                    end
                end
            elseif ap.state == "active" then
                ap.activeT = ap.activeT + dt
                if ap.def.id == "I09" then
                    car.v = max(-3.0, car.v - 2.2 * dt)
                end
                if ap.activeT >= ap.window then
                    self:ResolveProblem(ap, "miss", false)
                end
            end
        end
    end
    -- 清理已完成的问题
    for i = #self.activeProblems, 1, -1 do
        if self.activeProblems[i].resolved then
            table.remove(self.activeProblems, i)
        end
    end
    for k, remT in pairs(self.statuses) do
        if remT - dt <= 0 then self.statuses[k] = nil else self.statuses[k] = remT - dt end
    end

    -- 副刹占脚 & 解掉致命制动问题
    if self.coachBrake then
        self.director:SetBusy("foot", 0.3)
        for _, ap in ipairs(self.activeProblems) do
            if not ap.resolved and contains(ap.def.fixes, "brake") and ap.state == "active" then
                self:ResolveProblem(ap, "brake", true)
            end
        end
    end

    -- 考点：提前觉察/突发险情 → 做决定 → 执行
    local rem = self:Remaining()
    local isStopKind = e and STOP_KINDS[e.kind] or false
    if e and e.state == "approach" and car.v > 0.5 then
        notice(self, e, rem)
        -- 路口 / 人行横道不走「撞车判定」，由 STOP_WAIT 逻辑单独处理
        if rem <= Config.DECIDE_DIST and not isStopKind then
            decide(self, e)
        end
    end
    updateSignal(self, e, rem)
    if e and e.sigChangeT and e.sigChangeT >= 0 then
        e.sigChangeT = e.sigChangeT - dt
        if e.sigChangeT < 0 then
            self.env.signal = "red"
            self:Floater("红灯!", 1.2, e.s, 2.2, Config.PAL.bad, 22, 0.9)
        end
    end
    if e and e.state == "decided" then
        e.t = e.t + dt
        stepIntent(self, e, dt, rem)
        if self.coachBrake and not e.coachSaved and not e.coachGrab and not self:StudentBraking() and e.yellT < 0 then
            if (e.intent == "good" or e.intent == "late") then
                e.coachGrab = true
            else
                e.coachSaved = true
            end
        end
    end

    -- 雨天刹车距离 +30%（GDD §14.7）
    local wetFactor = (self.env.weather == "rain") and 0.77 or 1.0
    local coachDecel = (Config.COACH_DECEL + (self.bonuses.brakeDecelBonus or 0)) * wetFactor

    -- 车辆加速度
    local a
    if self.mode == "hold" then
        a = 0
        car.v = 0
        self.holdT = self.holdT - dt
        if self.holdT <= 0 then
            self.mode = "cruise"
            st:SetFoot(Student.OFF_BRAKE, 0.25, false, "cruise")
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
        a = -coachDecel
    elseif self.mode == "gas" then
        a = Config.GAS_ACCEL
    elseif self.mode == "coast" then
        a = -Config.COAST_DECEL
    elseif self.mode == "soft" then
        a = -Config.SOFT_DECEL * wetFactor
    elseif self.mode == "hard" then
        a = -Config.HARD_DECEL * wetFactor
    else
        if car.v < Config.CRUISE then a = Config.CRUISE_ACCEL
        else a = 0; car.v = Config.CRUISE end
    end
    car.a = a
    car.v = min(Config.V_MAX, max(0, car.v + a * dt))
    car.s = car.s + car.v * dt

    -- 相机朝向平滑跟随路线（带滞后，让转弯产生「车头在转」的体感）
    if self.route then
        local _, _, rh = self.route:Sample(car.s + 3.0)
        self.routeAngle = self.routeAngle + (rh - self.routeAngle) * min(1, dt * 2.2)
    end

    -- 横向偏移 & 方向盘纠偏
    local netSteer = car.steerBias + car.coachSteer * 0.9
    car.x = max(-1.6, min(1.6, car.x + netSteer * (car.v * 0.14) * dt))
    if abs(netSteer) < 0.08 then
        car.x = car.x * max(0, 1 - dt * 1.8)
    end
    car.yaw = car.yaw + (netSteer * 0.35 - car.yaw) * min(1, dt * 6)

    -- 科目二正俯视坐标推进
    if self.subject2.active and self.cur then
        local prog = max(0, min(1, 1 - (self.cur.s - car.s) / Config.SPAWN_AHEAD))
        self.subject2.progress = prog
        self.subject2.carY = -5.5 + prog * 6.5
        self.subject2.carX = (car.x * 0.8) + sin(prog * 3.14) * (1 - abs(car.coachSteer)) * 0.9
        self.subject2.carYaw = car.yaw + (self.subject2.maneuver == "reverse_bay" and prog * 1.1 or 0)
        self.subject2.clearance = max(0.05, 0.72 - abs(self.subject2.carX - 0.5) * 0.35)
    end

    -- 仪表转速与挡位更新
    self.dash.rpm = math.floor(850 + (car.v / Config.V_MAX) * 3200 + (self.mode == "gas" and 1200 or 0))
    if car.v <= 0.2 then self.dash.gear = self.subject2.maneuver == "reverse_bay" and "R" or 1
    elseif car.v < 5.5 then self.dash.gear = 2
    else self.dash.gear = 3 end

    -- 判定：撞 / 停
    e = self.cur
    if e and (e.state == "decided" or e.state == "approach") then
        -- gapReal = 玩家眼中「车头顶端」到障碍物的真实距离（见 Config.CAR_PROBE）
        local gapReal = e.s - car.s + Config.CAR_PROBE

        -- 路口 / 人行横道：独立流程（等灯 / 让行人）
        if STOP_KINDS[e.kind] and not e.resolvedStop then
            local mustStop = (e.kind == "intersection" and self.env.signal ~= "green")
                or (e.kind == "crosswalk" and (e.pedStarted or true))
            if gapReal <= 0 then
                -- 冲过停止线：红灯 / 有行人 = 违规
                if mustStop then
                    e.resolvedStop = true
                    self.waitLight = false
                    self.mode = "cruise"
                    self.holdT = 0
                    resolve(self, e, "violation")
                else
                    e.resolvedStop = true
                    self:PassEvent(e)
                end
            elseif mustStop and gapReal < Config.STOP_APPROACH and car.v > 0.05 then
                -- 接近停止线：自动缓刹（学员看到红灯/行人会自己减速）
                if self.mode ~= "hold" and not self.coachBrake then
                    self.mode = "soft"
                    st:SetFoot(Student.ON_BRAKE, 0.55, false, "brake")
                    if not e.brakeAnnounced then
                        e.brakeAnnounced = true
                        st:Say((e.kind == "crosswalk") and "有人过马路，慢点…" or "红灯，减速…", 1.6)
                        st:SetFace("focus", 1.6)
                    end
                end
            end
            if car.v <= 0 and gapReal > 0 and gapReal < Config.STOP_APPROACH and mustStop then
                -- 停稳在停止线前 → 等待 → 变绿放行
                if not self.waitLight then
                    self.waitLight = true
                    self.waitT = (e.kind == "crosswalk") and Config.CROSSWALK_WAIT or Config.LIGHT_WAIT
                    self.mode = "hold"
                    self.holdT = 99
                    st:SetFoot(Student.ON_BRAKE, 0.4, false, "brake")
                    st:Say((e.kind == "crosswalk") and "让她先过…" or "红灯，等等~", 1.6)
                    self:Banner((e.kind == "crosswalk") and "礼让行人" or "红灯停", "good", "停稳等待", 1.2)
                    Audio.Play("ding", 0.45)
                end
                self.waitT = self.waitT - dt
                if self.waitT <= 0 then
                    e.resolvedStop = true
                    self.env.signal = "green"
                    self.waitLight = false
                    self.mode = "cruise"
                    self.holdT = 0
                    st:SetFoot(Student.OFF_BRAKE, 0.25, false, "cruise")
                    self:Banner("绿灯，走", "good", nil, 0.9)
                    self:PassEvent(e)
                end
            end
            if e.resolvedStop then
                self:UpdateObjects(dt)
                self:UpdateFx(dt)
                st:Update(dt, false, self.bonuses.tensionDecayBonus)
                return
            end
            -- 未到判定条件：跳过下面的撞车判定
            self:UpdateObjects(dt)
            self:UpdateFx(dt)
            local idleS = not (e.state == "decided" or e.noticed)
            st:Update(dt, idleS, self.bonuses.tensionDecayBonus)
            return
        end

        if gapReal <= 0 and e.soft then
            -- 操作型考点（起步/换挡/靠边停车）：不产生实体碰撞，开过即通过
            self:PassEvent(e)
        elseif gapReal <= 0 and (car.v > 0.2 or e.state == "decided") then
            e.gap = 0
            resolve(self, e, "crash")
        elseif car.v <= 0 and e.state == "decided" then
            e.gap = gapReal
            local key
            if e.coachSaved then
                if gapReal <= Config.PERFECT_GAP then key = "perfect"
                elseif gapReal <= Config.GOOD_GAP then key = "save"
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
        end
    end

    -- 子弹时间（同样按视觉车头距离，保证和撞车判定同步）
    self.slowTarget = 1
    e = self.cur
    if e and e.state == "decided" and not self.coachBrake and not self:StudentBraking() and e.yellT < 0 then
        local u = (e.s - car.s + Config.CAR_PROBE) - brakeDist(car.v, coachDecel)
        if u < Config.SLOWMO_U and car.v > Config.SLOWMO_V then self.slowTarget = Config.SLOWMO_SCALE end
    end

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
    local idle = not (self.cur and (self.cur.state == "decided" or self.cur.noticed))
    if self.mode == "hold" then idle = false end
    st:Update(dt, idle, self.bonuses.tensionDecayBonus)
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
            elseif e.triggered or e.state == "decided" then
                if e.x < 0 then e.x = min(0, e.x + 6.4 * dt); e.walk = e.walk + dt * 2.2 end
            elseif e.state == "clear" then
                e.x = e.x + 2.4 * dt
                e.walk = e.walk + dt
            end
            if e.honkT > 0 then
                e.honkT = e.honkT - dt
                if e.honkT <= 0 then self:Floater("嘎!", e.x + 0.5, e.s, 1.8, Config.PAL.text, 20, 0.8) end
            end
        elseif e and e.kind == "intersection" then
            if e.triggered or e.state == "decided" then
                e.ebikeX = max(1.1, (e.ebikeX or 3.8) - 5.2 * dt)
            end
        elseif e and e.kind == "crosswalk" then
            -- 行人从右侧走上斑马线，走到路中间停住
            if e.pedStarted then
                e.pedX = e.pedX - Config.PED_SPEED * dt
                e.pedWalk = (e.pedWalk or 0) + dt
                if e.pedX < -0.6 then e.pedX = -0.6; e.pedWalk = e.pedWalk + dt * 0.3 end
            end
        elseif e and (e.kind == "bus_stop" or e.kind == "lane_change") then
            if e.triggered or e.state == "decided" then
                e.busX = min(-0.75, (e.busX or -2.3) + 3.6 * dt)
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
