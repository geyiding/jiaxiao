-- Director.lua
-- 翻车导演、12 条连锁反应、墨菲时刻与翻车时间线（GDD §14.6~§14.9）。

local Problems = require("game/Problems")

local Director = {}
Director.__index = Director

local random, min, max = math.random, math.min, math.max

local FIX_LIMB = {
    brake     = "foot",
    steer     = "hand",
    handbrake = "hand",
    point     = "hand",
    doit      = "hand",
    yell      = "mouth",
    calm      = "mouth",
}

function Director.New(tier, isExam, subject, remindedCat)
    local d = setmetatable({}, Director)
    d.tier = max(1, min(6, tier or 1))
    d.tierDef = Problems.TIERS[d.tier]
    d.isExam = isExam or false
    d.subject = subject or "sub3"
    d.remindedCat = remindedCat
    d.busy = { foot = 0, hand = 0, mouth = 0 }
    d.recentSaves = {}
    d.breatherT = 0
    d.climaxDone = false
    d.murphyDone = 0
    d.timeline = {}
    return d
end

function Director:SetBusy(limb, dur)
    if limb and self.busy[limb] ~= nil then
        self.busy[limb] = max(self.busy[limb], dur or 0.5)
    end
end

function Director:NoteSave(clock)
    self.recentSaves[#self.recentSaves + 1] = clock
    -- 清理 12 秒前记录；连救 3 次则给 3 秒喘息空窗（GDD §14.6）
    local kept = {}
    for _, ts in ipairs(self.recentSaves) do
        if (clock - ts) <= 12.0 then kept[#kept + 1] = ts end
    end
    self.recentSaves = kept
    if #kept >= 3 and self.breatherT <= 0 then
        self.breatherT = 3.0
        self.recentSaves = {}
    end
end

function Director:Update(dt)
    for k, v in pairs(self.busy) do
        if v > 0 then self.busy[k] = max(0, v - dt) end
    end
    if self.breatherT > 0 then
        self.breatherT = max(0, self.breatherT - dt)
    end
end

function Director:RecordTimeline(timeSec, problem, outcome, note)
    self.timeline[#self.timeline + 1] = {
        time = timeSec or 0,
        id = problem and problem.id or "EVENT",
        name = problem and problem.name or (note or "突发状况"),
        line = problem and problem.line or "",
        tellCh = problem and problem.tell and problem.tell.ch or "road",
        outcome = outcome or "info",
        deduct = (problem and problem.deduct) or 0,
        fatal = (problem and problem.fatal) or false,
        note = note or "",
    }
end

local function primaryLimb(prob)
    if not prob.fixes or #prob.fixes == 0 then return "foot" end
    return FIX_LIMB[prob.fixes[1]] or "mouth"
end

local function canCoexist(activeProblems, candidate)
    local fatalCount = 0
    local sameLimbFatal = 0
    local candLimb = primaryLimb(candidate)
    for _, ap in ipairs(activeProblems) do
        if ap.id == candidate.id then return false end
        if ap.def.fatal then
            fatalCount = fatalCount + 1
            if primaryLimb(ap.def) == candLimb and #(candidate.fixes or {}) == 1 then
                sameLimbFatal = sameLimbFatal + 1
            end
        end
    end
    -- 公平底线：同时出现的致命级问题最多 2 个，且不全部只能用同一部位救（GDD §14.9）
    if candidate.fatal and fatalCount >= 2 then return false end
    if candidate.fatal and sameLimbFatal >= 1 then return false end
    return true
end

--- 阶段匹配：phase 可以是字符串（严格相等），也可以是阶段池数组（任一命中）
local function phaseMatches(prob, phase)
    if not phase then return true end
    if type(phase) == "table" then
        for _, p in ipairs(phase) do
            if prob.phase == p then return true end
        end
        return false
    end
    return prob.phase == phase
end

local function matchesSubjectAndPhase(prob, subject, phase, student, tier)
    if prob.subject ~= "both" and prob.subject ~= subject then return false end
    if not phaseMatches(prob, phase) then return false end
    local isSig = student.def.signature and student.def.signature[prob.id]
    if prob.examOnly then return false end
    if not isSig and prob.tier > tier then return false end
    return true
end

function Director:PickNext(drive, phase, ignoreBreather)
    if not ignoreBreather and self.breatherT > 0 then return nil end
    local active = drive.activeProblems or {}
    if #active >= self.tierDef.maxConcurrent then return nil end

    local st = drive.student
    local statusMult = drive:StatusMultForPhase(phase)
    local bestProb, bestScore = nil, -1

    for _, prob in ipairs(Problems.LIST) do
        if matchesSubjectAndPhase(prob, self.subject, phase, st, self.tier) and canCoexist(active, prob) then
            local p = st:ProblemProb(prob, self.tierDef, statusMult, self.isExam, self.remindedCat)
            -- 墨菲时刻2：考试离车收尾阶段 M 类概率 ×2
            if self.isExam and prob.cat == "M" then p = min(0.92, p * 2.0) end
            -- 趁乱加权：当教练的手被占住，优先出非手部解法的问题（D3 起）
            if self.tierDef.pileOn > 0 and self.busy.hand > 0 then
                local limb = primaryLimb(prob)
                if limb ~= "hand" then p = p * self.tierDef.pileOn end
            end
            local roll = random() * p
            if roll > bestScore then
                bestScore = roll
                bestProb = prob
            end
        end
    end

    if bestProb and bestScore > 0.045 then
        return bestProb
    end
    return nil
end

--- 高潮节点：每节安排 1 个「三连」或双连危机
function Director:ShouldTriggerClimax(drive)
    if self.isExam or self.climaxDone or self.breatherT > 0 then return false end
    local prog = drive.nextIdx / max(1, #drive.plan)
    if prog >= 0.55 and #(drive.activeProblems or {}) == 0 then
        self.climaxDone = true
        return true
    end
    return false
end

--- 考场墨菲时刻 1：挑选一个练车时没见过或熟练度最低的问题
function Director:PickMurphyProblem(drive)
    local st = drive.student
    local pool = {}
    for _, prob in ipairs(Problems.LIST) do
        if (prob.subject == "both" or prob.subject == self.subject) and not prob.examOnly and prob.tier <= min(6, self.tier + 1) then
            local m = st.mastery[prob.id] or 0
            if not st.seen[prob.id] or m < 0.25 then
                pool[#pool + 1] = prob
            end
        end
    end
    if #pool == 0 then return Problems.BY_ID["M02"] end
    local chosen = pool[random(#pool)]
    if self.remindedCat and chosen.cat == self.remindedCat and random() < 0.70 then
        -- 考前叮嘱押中了！大幅降低概率，改选温和问题
        return Problems.BY_ID["M06"]
    end
    return chosen
end

--- 考场墨菲时刻 2（专属考试突袭：K08 / L14 / M08）
function Director:PickExamSpecial(phase)
    if phase == "exit" then return Problems.BY_ID["M08"] end
    if random() < 0.5 then return Problems.BY_ID["K08"] end
    return Problems.BY_ID["L14"]
end

--- 触发 12 条连锁反应（GDD §14.7）
function Director:EvaluateChains(drive, triggerId, reason)
    local spawned = {}
    local chainProb = self.tierDef.chain
    if reason == "coach_hard_brake" and random() < max(0.35, chainProb) then
        spawned[#spawned + 1] = "K07"
        if drive.car.v < 1.0 then spawned[#spawned + 1] = "B01" end
    elseif reason == "yell_fail" then
        spawned[#spawned + 1] = "D01"
    elseif reason == "steer_over" then
        spawned[#spawned + 1] = "G03"
        spawned[#spawned + 1] = "K01"
    elseif triggerId == "B01" and drive.car.onSlope then
        spawned[#spawned + 1] = "I09"
    elseif triggerId == "L08" then
        spawned[#spawned + 1] = "J07"
    elseif triggerId == "D06" and random() < max(0.30, chainProb) then
        spawned[#spawned + 1] = "L07"
    elseif triggerId == "L07" and random() < max(0.30, chainProb) then
        spawned[#spawned + 1] = "K07"
    elseif triggerId == "H04" then
        spawned[#spawned + 1] = "M02"
    elseif triggerId == "K03" and random() < max(0.35, chainProb) then
        spawned[#spawned + 1] = "D03"
    elseif triggerId == "M05" then
        drive.crossLessonBatteryDead = true
    end
    return spawned
end

return Director
