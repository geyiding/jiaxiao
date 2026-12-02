-- School.lua
-- 驾校经营系统（v0.5）：资金、口碑、驾校等级（D1~D6）、锦旗、战车改装、学员图鉴进度、兑换码与跨节标志。

local Config = require("game/Config")

local School = {}

function School.DefaultState()
    local mastery = {}
    for _, k in ipairs(Config.STUDENT_ORDER) do
        mastery[k] = {}
    end
    return {
        version = 1,
        savedAt = 0,
        saveSeq = 0,
        money = 200,
        rep = 0,
        level = 1,
        selectedTier = 1,
        selectedMode = "sub3",
        selectedStudent = "auntie",
        pennants = 0,
        graduated = {},               -- { [studentKey] = { sub2 = bool, sub3 = bool, count = N } }
        upgrades = {
            big_brake = 0,
            aroma = 0,
            mirror_pro = 0,
            thermos = 0,
            horn_calm = 0,
        },
        mastery = mastery,
        redeemedCodes = {},
        nextLessonBatteryDead = false, -- M05 忘关灯 → 下节开局亏电打不着火
        settings = {
            seenUpdateNoteId = "",
        },
    }
end

function School.New(state)
    local s = state or School.DefaultState()
    s.upgrades = s.upgrades or { big_brake = 0, aroma = 0, mirror_pro = 0, thermos = 0, horn_calm = 0 }
    s.graduated = s.graduated or {}
    s.mastery = s.mastery or {}
    s.redeemedCodes = s.redeemedCodes or {}
    s.settings = s.settings or { seenUpdateNoteId = "" }
    return s
end

function School.SyncLevel(state)
    local lv = 1
    for _, row in ipairs(Config.SCHOOL_LEVELS) do
        if (state.rep or 0) >= row.repNeed then lv = row.lv end
    end
    state.level = lv
    if (state.selectedTier or 1) > lv then state.selectedTier = lv end
    return lv
end

function School.LevelInfo(state)
    local lv = state and state.level or 1
    return Config.SCHOOL_LEVELS[lv] or Config.SCHOOL_LEVELS[1]
end

function School.MaxUnlockedTier(state)
    return School.LevelInfo(state).maxTier
end

function School.IsStudentUnlocked(state, studentKey)
    local def = Config.STUDENTS[studentKey]
    if not def then return false end
    return School.MaxUnlockedTier(state) >= (def.unlockTier or 1)
end

--- 真实改装数值加成（由 Drive.lua 与 Game.lua 消费，绝无假升级）
function School.GetBonuses(state)
    local u = state and state.upgrades or {}
    local lvBrake = u.big_brake or 0
    local lvAroma = u.aroma or 0
    local lvMirror = u.mirror_pro or 0
    local lvThermos = u.thermos or 0
    local lvHorn = u.horn_calm or 0
    return {
        brakeDecelBonus   = lvBrake * Config.UPGRADES.big_brake.perLv,
        lessonBpRecover   = lvAroma * Config.UPGRADES.aroma.perLv,
        tensionDecayBonus = lvAroma * 1.2,
        leadBonus         = lvMirror * Config.UPGRADES.mirror_pro.perLv,
        teaBpBonus        = lvThermos * Config.UPGRADES.thermos.perLv,
        extraTea          = lvThermos >= 3 and 1 or 0,
        yellBonus         = lvHorn * Config.UPGRADES.horn_calm.perLv,
        calmBonus         = lvHorn * 4,
    }
end

function School.BuyUpgrade(state, id)
    local def = Config.UPGRADES[id]
    if not def then return false, "未知改装项" end
    local cur = (state.upgrades and state.upgrades[id]) or 0
    if cur >= def.maxLv then return false, "已达满级" end
    local cost = def.costs[cur + 1]
    if (state.money or 0) < cost then return false, "驾校资金不足" end
    state.money = state.money - cost
    state.upgrades[id] = cur + 1
    return true, def.name .. " 升至 Lv." .. (cur + 1)
end

function School.AddReward(state, moneyDelta, repDelta)
    state.money = math.max(0, (state.money or 0) + (moneyDelta or 0))
    state.rep = math.max(0, (state.rep or 0) + (repDelta or 0))
    School.SyncLevel(state)
end

function School.RecordExamResult(state, studentKey, mode, passed)
    if passed then
        state.pennants = (state.pennants or 0) + 1
        state.graduated[studentKey] = state.graduated[studentKey] or { sub2 = false, sub3 = false, count = 0 }
        local g = state.graduated[studentKey]
        g[mode] = true
        g.count = (g.count or 0) + 1
        local tierMult = state.selectedTier or 1
        School.AddReward(state, 180 + tierMult * 60, 35 + tierMult * 10)
    else
        School.AddReward(state, 40, 8)
    end
end

function School.RedeemCode(state, codeRaw)
    if type(codeRaw) ~= "string" then return false, "请输入兑换码" end
    local code = string.upper((codeRaw:gsub("^%s+", ""):gsub("%s+$", "")))
    if code == "" then return false, "请输入兑换码" end
    local reward = Config.REDEEM_CODES[code]
    if not reward then return false, "兑换码无效或已过期" end
    state.redeemedCodes = state.redeemedCodes or {}
    if state.redeemedCodes[code] then return false, "该兑换码已领取过" end
    state.redeemedCodes[code] = true
    School.AddReward(state, reward.money, reward.rep)
    return true, reward.label
end

return School
