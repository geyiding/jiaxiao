-- Screens.lua
-- 整棵 UI 树只在 Build() 里建一次；之后只通过 Refresh()/OnState() 改属性（SetText/SetStyle/Show/Hide）。
--
-- 竖屏布局（360×667 验算：路况 ≈ 363，390×844：≈ 540）
--   ┌ HUD 44：♥ 血压 128 ▓▓░ [保温杯×1]（360 宽：12+22+28+34+48+66+4×6=234 ≤ 250；右侧 110 留给平台胶囊）┐
--   │ RoadView  flexGrow=1                                         │ 路况（2.5D）
--   │ CabinView 176                                                │ 学员 + 脚部特写
--   ├ 底部 84（拇指热区）：[喊停] [安抚] [    副刹（2 倍宽）   ]    ┤
--   └──────────────────────────────────────────────────────────────┘
-- 浮层：学员卡 / 本节小结 / 结算，绝对定位叠在最上层，遮罩 Alpha 120（≈47%）

local UI = require("urhox-libs/UI")
local Config = require("game/Config")
local Game = require("game/Game")
local Views = require("game/Views")

local Screens = {}
local PAL = Config.PAL
local refs = {}
local shown = {}

local OVERLAY_BG = { 14, 16, 24, 120 }
local CARD_BG = { 46, 52, 70, 255 }
local CELL_BG = { 34, 38, 52, 255 }

---------------------------------------------------------------------------
-- 按钮：主按钮（文字）与操作按钮（图标 + 2 字），按压缩放反馈
---------------------------------------------------------------------------
local function GameButton(opts)
    return UI.Button {
        text = opts.text,
        variant = "primary",
        fontSize = opts.fontSize or 19,
        minHeight = 52,
        width = opts.width or "56%",
        minWidth = 148,
        alignSelf = "center",
        flexShrink = 0,
        paddingHorizontal = 12,
        borderRadius = 14,
        backgroundColor = { 250, 196, 48, 255 },
        hoverBackgroundColor = { 255, 210, 80, 255 },
        pressedBackgroundColor = { 220, 168, 30, 255 },
        textColor = PAL.ink,
        transition = "scale 0.1s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function(w, e) opts.onClick(w, e) end,
    }
end

local function ActionButton(icon, text, bg, onClick)
    return UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 64,
        flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 4,
        borderRadius = 14, backgroundColor = bg,
        borderWidth = 2, borderColor = PAL.ink,
        transition = "scale 0.1s easeOut, opacity 0.15s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function() onClick() end,
        children = {
            Views.Icon { kind = icon, size = 24 },
            UI.Label { text = text, fontSize = 17, fontWeight = "bold", fontColor = PAL.text, maxLines = 1 },
        },
    }
end

local function Overlay(card)
    return UI.Panel {
        position = "absolute", top = 0, left = 0, width = "100%", height = "100%",
        backgroundColor = OVERLAY_BG,
        justifyContent = "center", alignItems = "center",
        children = { card },
    }
end

local function Card(children)
    return UI.Panel {
        width = "90%",
        flexDirection = "column", gap = 10, padding = 16,
        backgroundColor = CARD_BG, borderRadius = 18,
        borderWidth = 2, borderColor = PAL.gold,
        onClick = function() end,          -- 卡片本体吞掉点击
        children = children,
    }
end

local function Title(text, color)
    return UI.Label { text = text, fontSize = 22, fontWeight = "bold", fontColor = color or PAL.gold,
        width = "100%", textAlign = "center", maxLines = 1 }
end

local function Chip(text, color)
    return UI.Panel {
        flexDirection = "row", alignSelf = "flex-start", alignItems = "center",
        paddingHorizontal = 10, height = 28, borderRadius = 14,
        backgroundColor = color, maxWidth = "100%",
        children = { UI.Label { text = text, fontSize = 14, fontWeight = "bold", fontColor = PAL.ink, maxLines = 1, flexShrink = 1 } },
    }
end

---------------------------------------------------------------------------
-- 学员卡（全屏主从大立绘：左大立绘 + 右名字/性格）
---------------------------------------------------------------------------
local function BuildIntro()
    local def = Config.STUDENTS[Config.STUDENT]
    local chipColors = { PAL.bad, PAL.gold, PAL.good }
    local chips = {}
    for i, tr in ipairs(def.traits) do chips[i] = Chip(tr, chipColors[i] or PAL.textDim) end

    local card = Card({
        Title("新学员"),
        UI.Row {
            width = "100%", height = 200, flexShrink = 0, gap = 12, alignItems = "stretch",
            children = {
                Views.Portrait { face = "hum", width = "48%", height = 200 },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, gap = 8, justifyContent = "center",
                    children = {
                        UI.Label { text = def.name, fontSize = 26, fontWeight = "bold", fontColor = PAL.text, maxLines = 1 },
                        UI.Label { text = def.age, fontSize = 14, fontColor = PAL.textDim, maxLines = 1 },
                        UI.Column { width = "100%", gap = 6, children = chips },
                    },
                },
            },
        },
        UI.Panel {
            width = "100%", flexShrink = 0, padding = 10, borderRadius = 12, backgroundColor = CELL_BG,
            children = { UI.Label { text = "“" .. def.intro .. "”", fontSize = 15, fontColor = PAL.text,
                whiteSpace = "normal", width = "100%", textAlign = "center" } },
        },
        UI.Row {
            width = "100%", height = 28, flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 6,
            children = {
                Views.Icon { kind = "flag", size = 22 },
                UI.Label { text = "带她考过科目二", fontSize = 15, fontWeight = "bold", fontColor = PAL.text },
            },
        },
        GameButton { text = "开始练车", onClick = function(w)
            Game.StartLesson()
        end },
    })
    refs.introOverlay = Overlay(card)
    return refs.introOverlay
end

---------------------------------------------------------------------------
-- 本节小结（2×2 网格 + 技能条 + 考试通过率）
---------------------------------------------------------------------------
local function StatCell(key)
    local num = UI.Label { text = "0", fontSize = 22, fontWeight = "bold", fontColor = PAL.text, maxLines = 1 }
    local cell = UI.Row {
        height = 58, alignItems = "center", gap = 8, paddingHorizontal = 10,
        borderRadius = 12, backgroundColor = CELL_BG,
        children = {
            Views.Icon { kind = key, size = 32 },
            UI.Column { flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, children = {
                num,
                UI.Label { text = Config.STAT_NAMES[key], fontSize = 13, fontColor = PAL.textDim, maxLines = 1 },
            } },
        },
    }
    return cell, num
end

local function BuildLessonEnd()
    refs.lessonTitle = Title("第1节 结束")
    refs.lessonNums = {}
    local cells = {}
    for i, key in ipairs(Config.STAT_ORDER) do
        local cell, num = StatCell(key)
        cells[i] = cell
        refs.lessonNums[key] = num
    end
    refs.lessonSkill = UI.Label { text = "0", fontSize = 18, fontWeight = "bold", fontColor = PAL.good, width = 40, textAlign = "right" }
    refs.passRate = UI.Label { text = "0%", fontSize = 34, fontWeight = "bold", fontColor = PAL.gold }
    refs.nextBtn = GameButton { text = "下一节", onClick = function(w)
        w:SetDisabled(true)                          -- 防连点；下次打开时解锁
        Game.Next()
    end }
    local card = Card({
        refs.lessonTitle,
        UI.SimpleGrid { columns = 2, gap = 8, width = "100%", children = cells },
        UI.Row {
            width = "100%", height = 28, flexShrink = 0, alignItems = "center", gap = 8,
            children = {
                UI.Label { text = "技能", fontSize = 14, fontColor = PAL.textDim },
                Views.SkillBar { flexGrow = 1, flexBasis = 0, height = 12 },
                refs.lessonSkill,
            },
        },
        UI.Row {
            width = "100%", height = 46, flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 10,
            children = {
                UI.Label { text = "考试通过率", fontSize = 15, fontColor = PAL.text },
                refs.passRate,
            },
        },
        refs.nextBtn,
    })
    refs.lessonOverlay = Overlay(card)
    return refs.lessonOverlay
end

local function OpenLessonEnd()
    local s = Game.lessonStats or Game.total
    refs.lessonTitle:SetText("第" .. Game.lesson .. "节 结束")
    for _, key in ipairs(Config.STAT_ORDER) do refs.lessonNums[key]:SetText("×" .. (s[key] or 0)) end
    refs.lessonSkill:SetText(tostring(math.floor(Game.student.skill + 0.5)))
    refs.passRate:SetText(math.floor(Game.PassRate() * 100 + 0.5) .. "%")
    refs.nextBtn:SetText(Game.lesson < Config.LESSONS and "下一节" or "去考试")
    refs.nextBtn:SetDisabled(false)
    refs.lessonOverlay:Show()
end

---------------------------------------------------------------------------
-- 结算：拿证 / 挂科 / 气晕
---------------------------------------------------------------------------
local function BuildFinal()
    refs.finalArt = Views.ResultArt { mode = "pass", width = "100%", height = 190, flexShrink = 0 }
    refs.finalTitle = UI.Label { text = "", fontSize = 26, fontWeight = "bold", fontColor = PAL.gold,
        width = "100%", textAlign = "center", maxLines = 1 }
    refs.finalSub = UI.Label { text = "", fontSize = 14, fontColor = PAL.textDim, width = "100%", textAlign = "center", maxLines = 1 }
    refs.finalNums = {}
    local stats = {}
    for i, key in ipairs(Config.STAT_ORDER) do
        local num = UI.Label { text = "0", fontSize = 18, fontWeight = "bold", fontColor = PAL.text }
        refs.finalNums[key] = num
        stats[i] = UI.Row { flexGrow = 1, flexBasis = 0, justifyContent = "center", alignItems = "center", gap = 4,
            children = { Views.Icon { kind = key, size = 24 }, num } }
    end
    local card = Card({
        refs.finalArt,
        refs.finalTitle,
        refs.finalSub,
        UI.Row { width = "100%", height = 36, flexShrink = 0, alignItems = "center", children = stats },
        GameButton { text = "再来", fontSize = 20, onClick = function()
            Game.Reset()
            Screens.OnState()
        end },
    })
    refs.finalOverlay = Overlay(card)
    return refs.finalOverlay
end

local function OpenFinal()
    local mode, title, sub, color
    if Game.state == "faint" then
        mode, title, sub, color = "faint", "教练气晕了", "血压爆表，回家歇着吧", PAL.bad
    elseif Game.passed then
        mode, title, sub, color = "pass", "拿证了！", Config.STUDENTS[Config.STUDENT].name .. "送来一面锦旗", PAL.gold
    else
        mode, title, sub, color = "fail", "挂科了", "补考费 ¥300", PAL.bad
    end
    refs.finalArt.props.mode = mode
    refs.finalTitle:SetText(title)
    refs.finalTitle:SetFontColor(color)
    refs.finalSub:SetText(sub)
    for _, key in ipairs(Config.STAT_ORDER) do refs.finalNums[key]:SetText("×" .. (Game.total[key] or 0)) end
    refs.finalOverlay:Show()
end

---------------------------------------------------------------------------
-- 主界面
---------------------------------------------------------------------------
function Screens.Build()
    refs.bp = UI.Label { text = tostring(Config.BP_START), fontSize = 18, fontWeight = "bold", fontColor = PAL.good,
        width = 34, maxLines = 1 }
    refs.teaNum = UI.Label { text = "×1", fontSize = 16, fontWeight = "bold", fontColor = PAL.text }
    refs.tea = UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 4, height = 40, minWidth = 60, paddingHorizontal = 10,
        borderRadius = 20, backgroundColor = { 60, 120, 132, 255 }, flexShrink = 0,
        transition = "scale 0.1s easeOut, opacity 0.15s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function() Game.Tea() end,
        children = { Views.Icon { kind = "tea", size = 24 }, refs.teaNum },
    }
    local hud = UI.Row {
        width = "100%", height = 44, flexShrink = 0, alignItems = "center",
        paddingLeft = 12, paddingRight = 110, gap = 6,       -- 右侧 110 留给小游戏平台胶囊
        backgroundColor = PAL.panelDark,
        children = {
            Views.Icon { kind = "bp", size = 22 },
            UI.Label { text = "血压", fontSize = 14, fontColor = PAL.textDim },
            refs.bp,
            Views.BPBar { width = 48, height = 10, flexShrink = 0 },
            refs.tea,
        },
    }

    refs.road = Views.RoadView { width = "100%", flexGrow = 1, flexBasis = 0 }
    refs.cabin = Views.CabinView { width = "100%", height = 176, flexShrink = 0 }

    refs.yellBtn = ActionButton("yell", "喊停", { 196, 110, 36, 255 }, function() Game.Yell() end)
    refs.calmBtn = ActionButton("calm", "安抚", { 52, 128, 140, 255 }, function() Game.Calm() end)
    refs.brake = Views.BrakePedal { flexGrow = 2, flexBasis = 0, height = 64 }

    local bottom = UI.Row {
        width = "100%", flexShrink = 0, gap = 8, alignItems = "center",
        paddingHorizontal = 8, paddingTop = 8, paddingBottom = 12,
        backgroundColor = PAL.panelDark,
        children = { refs.yellBtn, refs.calmBtn, refs.brake },
    }

    local main = UI.Panel {
        width = "100%", height = "100%", flexDirection = "column",
        children = { hud, refs.road, refs.cabin, bottom },
    }

    local root = UI.SafeAreaView {
        width = "100%", height = "100%", backgroundColor = PAL.bgDeep,
        children = { main, BuildIntro(), BuildLessonEnd(), BuildFinal() },
    }
    refs.lessonOverlay:Hide()
    refs.finalOverlay:Hide()

    -- 手指在副刹上按住后滑出 / 在别处抬起：按 pointerId 松开（另一根手指点「喊停」不会误松副刹）
    local ok, err = pcall(function()
        UI.Input.On("PointerUp", function(e)
            if Views.brakePointer ~= nil and (e == nil or e.pointerId == nil or e.pointerId == Views.brakePointer) then
                Views.brakePointer = nil
                Game.SetBrakeTouch(false)
            end
        end)
    end)
    print("[Screens] global PointerUp hook:", ok, err)

    Game.listeners.state = Screens.OnState
    Game.dirty = true
    Screens.OnState()
    print("[Screens] UI tree built")
    return root
end

-- 状态切换：只做 Show/Hide 与填数据
function Screens.OnState()
    local s = Game.state
    if s == "intro" then refs.introOverlay:Show() else refs.introOverlay:Hide() end
    if s == "lessonEnd" then OpenLessonEnd() else refs.lessonOverlay:Hide() end
    if s == "final" or s == "faint" then OpenFinal() else refs.finalOverlay:Hide() end
    if s ~= "drive" then
        Views.brakePointer = nil
        Game.SetBrakeTouch(false)
    end
    Game.dirty = true
end

-- 只在数据变脏时调用；值没变就不 set
local function setEnabled(key, w, on)
    if shown[key] ~= on then
        shown[key] = on
        w:SetStyle({ opacity = on and 1 or 0.4 })
    end
end

function Screens.Refresh()
    if not Game.dirty then return end
    Game.dirty = false
    local bp = math.floor(Game.bp + 0.5)
    if shown.bp ~= bp then
        shown.bp = bp
        refs.bp:SetText(tostring(bp))
        local c = (bp >= Config.BP_MAX - 25) and PAL.bad or (bp >= 150 and PAL.warn or PAL.good)
        if shown.bpColor ~= c then shown.bpColor = c; refs.bp:SetFontColor(c) end
    end
    if shown.tea ~= Game.tea then
        shown.tea = Game.tea
        refs.teaNum:SetText("×" .. Game.tea)
    end
    setEnabled("teaOn", refs.tea, Game.CanTea())
    setEnabled("yellOn", refs.yellBtn, Game.CanYell())
    setEnabled("calmOn", refs.calmBtn, Game.CanCalm())
end

return Screens
