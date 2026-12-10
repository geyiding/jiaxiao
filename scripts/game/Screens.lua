-- Screens.lua
-- 全量 UI 树在 Build() 一次性创建，之后只通过 Show/Hide 与 SetText/SetStyle/SetPreset 增量刷新（绝不 ClearChildren/重建）。
-- 严格遵守 minigame-ui-spec：九宫格立体材质框、安全区 nativeMenuInset=false、右侧留空避开平台胶囊、定高详情防抖动。

local UI = require("urhox-libs/UI")
local Config = require("game/Config")
local Problems = require("game/Problems")
local School = require("game/School")
local SaveManager = require("game/SaveManager")
local UpdateNotes = require("data/UpdateNotes")
local Game = require("game/Game")
local Views = require("game/Views")

local Screens = {}
local PAL = Config.PAL
local refs = {}
local shown = {}

local OVERLAY_BG = { 14, 16, 24, 122 }
local TRANSPARENT = { 0, 0, 0, 0 }

---------------------------------------------------------------------------
-- 通用九宫格按钮与卡片组件
---------------------------------------------------------------------------
local function NineButton(opts)
    local frame = Views.NineSlice { preset = opts.preset or "btn_primary" }
    local lbl = UI.Label {
        text = opts.text or "",
        fontSize = opts.fontSize or 16,
        fontWeight = "bold",
        fontColor = opts.textColor or PAL.ink,
        textAlign = "center",
    }
    local children = {}
    if opts.icon then
        children[#children + 1] = Views.Icon { kind = opts.icon, size = opts.iconSize or 20 }
    end
    children[#children + 1] = lbl
    local btn = UI.Panel {
        width = opts.width,
        minWidth = opts.minWidth or 0,
        height = opts.height or 44,
        flexGrow = opts.flexGrow or 0,
        flexBasis = opts.flexBasis or "auto",
        flexShrink = opts.flexShrink or 0,
        paddingHorizontal = opts.paddingHorizontal or 10,
        flexDirection = "row",
        alignItems = "center",
        justifyContent = "center",
        gap = 5,
        backgroundColor = TRANSPARENT,
        overflow = opts.overflow or "hidden",
        transition = "scale 0.1s easeOut, opacity 0.15s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function(w, e)
            if w._disabled then return end
            if opts.onClick then opts.onClick(w, e) end
        end,
        children = {
            frame,
            UI.Row {
                flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 4,
                pointerEvents = "none",
                children = children,
            },
        },
    }
    if opts.redDot then
        btn:AddChild(opts.redDot)
    end
    btn._label = lbl
    btn._frame = frame
    btn.SetText = function(self, t) self._label:SetText(t) end
    btn.SetDisabled = function(self, dis)
        self._disabled = dis and true or false
        self:SetStyle({ opacity = self._disabled and 0.45 or 1.0 })
    end
    return btn
end

local function ActionButton(icon, text, preset, onClick)
    local frame = Views.NineSlice { preset = preset }
    local lbl = UI.Label { text = text, fontSize = 14, fontWeight = "bold", fontColor = PAL.text, textAlign = "center" }
    local p = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 62,
        flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 3,
        backgroundColor = TRANSPARENT,
        transition = "scale 0.1s easeOut, opacity 0.15s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function() onClick() end,
        children = {
            frame,
            Views.Icon { kind = icon, size = 20 },
            lbl,
        },
    }
    p._frame = frame
    p._label = lbl
    return p
end

local function Overlay(card)
    return UI.Panel {
        position = "absolute", top = 0, left = 0, width = "100%", height = "100%",
        zIndex = 50,
        backgroundColor = OVERLAY_BG,
        justifyContent = "center", alignItems = "center",
        children = { card },
    }
end

local function Card(children, opts)
    opts = opts or {}
    local list = { Views.NineSlice { preset = "card" } }
    for _, c in ipairs(children) do list[#list + 1] = c end
    return UI.Panel {
        width = opts.width or "91%",
        height = opts.height,
        flexDirection = "column",
        gap = opts.gap or 8,
        padding = opts.padding or 16,
        backgroundColor = TRANSPARENT,
        onClick = function() end,
        children = list,
    }
end

local function Title(text, color)
    return UI.Label {
        text = text, fontSize = 20, fontWeight = "bold", fontColor = color or PAL.gold,
        width = "100%", textAlign = "center",
    }
end

local function Chip(text, color)
    local lbl = UI.Label { text = text, fontSize = 12, fontWeight = "bold", fontColor = color or PAL.gold, flexShrink = 1 }
    local panel = UI.Panel {
        flexDirection = "row", alignSelf = "flex-start", alignItems = "center",
        paddingHorizontal = 8, height = 24,
        backgroundColor = TRANSPARENT, maxWidth = "100%",
        children = {
            Views.NineSlice { preset = "pill" },
            lbl,
        },
    }
    panel._label = lbl
    return panel
end

---------------------------------------------------------------------------
-- 1. 驾校经营主界面（schoolPage）
---------------------------------------------------------------------------
local function BuildSchoolPage()
    refs.schoolRedDot = Views.RedDot { top = -3, right = -3 }
    refs.schoolSettingsBtn = UI.Panel {
        width = 34, height = 34, flexShrink = 0,
        alignItems = "center", justifyContent = "center",
        overflow = "visible", backgroundColor = TRANSPARENT,
        onClick = function() Screens.OpenSettings() end,
        children = {
            Views.NineSlice { preset = "cell" },
            Views.Icon { kind = "gear", size = 20 },
            refs.schoolRedDot,
        },
    }
    refs.schoolLv = UI.Label { text = "Lv.1", fontSize = 14, fontWeight = "bold", fontColor = PAL.gold }
    refs.schoolRep = UI.Label { text = "口碑0", fontSize = 13, fontWeight = "bold", fontColor = PAL.text }
    refs.schoolMoney = UI.Label { text = "¥200", fontSize = 13, fontWeight = "bold", fontColor = PAL.perfect }

    local topBar = UI.Row {
        width = "100%", height = 46, flexShrink = 0, alignItems = "center",
        paddingLeft = 10, paddingRight = 106, gap = 6, overflow = "visible",
        backgroundColor = PAL.panelDark,
        children = {
            refs.schoolSettingsBtn,
            UI.Panel {
                height = 30, minWidth = 56, paddingHorizontal = 12, justifyContent = "center", alignItems = "center",
                children = { Views.NineSlice { preset = "pill" }, refs.schoolLv },
            },
            UI.Panel {
                height = 30, minWidth = 78, paddingHorizontal = 12, flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 4,
                children = { Views.NineSlice { preset = "pill" }, Views.Icon { kind = "perfect", size = 15 }, refs.schoolRep },
            },
            UI.Panel {
                height = 30, minWidth = 70, paddingHorizontal = 12, flexDirection = "row", alignItems = "center", justifyContent = "center", gap = 4,
                children = { Views.NineSlice { preset = "pill" }, refs.schoolMoney },
            },
        },
    }

    -- 顶部舞台展示区（左学员大立绘 + 右教练车与锦旗，自适应高度）
    refs.showPortrait = Views.Portrait { studentKey = "auntie", face = "hum", width = "42%", height = "100%" }
    refs.showTitle = UI.Label { text = "路边小驾校", fontSize = 14, fontWeight = "bold", fontColor = PAL.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 }
    refs.showPennants = UI.Label { text = "锦旗 ×0", fontSize = 12, fontColor = PAL.text }
    local showcase = UI.Row {
        width = "100%", flexGrow = 0.28, flexBasis = 0, minHeight = 132, paddingHorizontal = 20, paddingVertical = 16, gap = 10,
        backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "card" },
            refs.showPortrait,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", gap = 4, paddingRight = 10,
                children = {
                    UI.Row { width = "100%", height = 22, alignItems = "center", gap = 4, children = { refs.showTitle, refs.showPennants } },
                    Views.CarPreview { width = "100%", flexGrow = 1, flexBasis = 0 },
                },
            },
        },
    }

    -- 7 位学员 3×3 自适应网格（每行等高 flexGrow=1，彻底消除大块上下空白与底边裁剪）
    refs.studentCells = {}
    local rows = {}
    for r = 1, 3 do
        local rowCols = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local key = Config.STUDENT_ORDER[idx]
            if key then
                local def = Config.STUDENTS[key]
                local bg = Views.NineSlice { preset = "cell" }
                local port = Views.Portrait { studentKey = key, face = "hum", width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56 }
                local nameLbl = UI.Label { text = def.shortName, fontSize = 13, fontWeight = "bold", fontColor = PAL.text, width = "100%", height = 16, flexShrink = 0, textAlign = "center" }
                local tagLbl = UI.Label { text = "待带教", fontSize = 11, fontColor = PAL.good, width = "100%", height = 15, flexShrink = 0, textAlign = "center" }
                local cell = UI.Column {
                    flexGrow = 1, flexBasis = 0, height = "100%", padding = 7, gap = 2, alignItems = "center",
                    backgroundColor = TRANSPARENT, overflow = "hidden",
                    onClick = function() Game.SelectStudent(key) end,
                    children = { bg, port, nameLbl, tagLbl },
                }
                refs.studentCells[key] = { cell = cell, bg = bg, port = port, name = nameLbl, tag = tagLbl }
                rowCols[c] = cell
            else
                -- 尾行透明占位格防坍缩
                rowCols[c] = UI.Panel { flexGrow = 1, flexBasis = 0, height = "100%", backgroundColor = TRANSPARENT }
            end
        end
        rows[r] = UI.Row { width = "100%", flexGrow = 1, flexBasis = 0, gap = 6, children = rowCols }
    end

    local gridWrap = UI.Column {
        width = "100%", flexGrow = 0.72, flexBasis = 0, minHeight = 0, paddingHorizontal = 8, paddingVertical = 4, gap = 6,
        children = rows,
    }

    -- 固定高度学员详情条（防抖动）
    refs.detailName = UI.Label { text = "王阿姨 · 广场舞领队", fontSize = 15, fontWeight = "bold", fontColor = PAL.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 }
    refs.detailMastery = UI.Label { text = "熟练 0%", fontSize = 13, fontWeight = "bold", fontColor = PAL.good }
    refs.detailDesc = UI.Label { text = "", fontSize = 13, fontColor = PAL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    local detailBar = UI.Column {
        width = "96%", height = 70, flexShrink = 0, alignSelf = "center", padding = 10, gap = 4, overflow = "hidden",
        backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "cell" },
            UI.Row { width = "100%", height = 22, alignItems = "center", children = { refs.detailName, refs.detailMastery } },
            refs.detailDesc,
        },
    }

    -- 底部动作条
    refs.modeTierBtn = NineButton {
        text = "科三 · D1", preset = "btn_yell", textColor = PAL.text, fontSize = 14,
        flexGrow = 1.05, flexBasis = 0, height = 48,
        onClick = function()
            if Game.mode == "sub3" then
                Game.SelectMode("sub2")
            else
                Game.SelectMode("sub3")
                Game.CycleTier(1)
            end
        end,
    }
    refs.garageBtn = NineButton {
        text = "车库改装", preset = "btn_calm", textColor = PAL.text, fontSize = 14,
        flexGrow = 0.95, flexBasis = 0, height = 48,
        onClick = function() Screens.OpenGarage() end,
    }
    refs.startTeachBtn = NineButton {
        text = "开始带教", preset = "btn_primary", textColor = PAL.ink, fontSize = 17,
        flexGrow = 1.35, flexBasis = 0, height = 48, icon = "flag", iconSize = 18,
        onClick = function() Game.EnterIntro() end,
    }

    local bottomBar = UI.Row {
        width = "100%", height = 64, flexShrink = 0, paddingHorizontal = 8, gap = 6,
        alignItems = "center", backgroundColor = PAL.panelDark,
        children = { refs.garageBtn, refs.modeTierBtn, refs.startTeachBtn },
    }

    refs.schoolPage = UI.Column {
        position = "absolute", top = 0, left = 0, width = "100%", height = "100%",
        children = { topBar, showcase, gridWrap, detailBar, bottomBar },
    }
    return refs.schoolPage
end

---------------------------------------------------------------------------
-- 2. 车库改装弹窗（garageOverlay）
---------------------------------------------------------------------------
local selectedUpgradeId = "big_brake"

local function BuildGarage()
    refs.garageCards = {}
    local cells = {}
    for i, uid in ipairs(Config.UPGRADE_ORDER) do
        local u = Config.UPGRADES[uid]
        local bg = Views.NineSlice { preset = (uid == selectedUpgradeId) and "cell_sel" or "cell" }
        local lvLbl = UI.Label { text = "Lv.0/3", fontSize = 12, fontWeight = "bold", fontColor = PAL.gold, width = "100%", textAlign = "center" }
        local card = UI.Column {
            height = 96, padding = 6, gap = 3, alignItems = "center", justifyContent = "center",
            backgroundColor = TRANSPARENT, overflow = "hidden",
            onClick = function()
                selectedUpgradeId = uid
                Screens.RefreshGarage()
            end,
            children = {
                bg,
                Views.Icon { kind = u.icon, size = 38 },
                UI.Label { text = u.name, fontSize = 13, fontWeight = "bold", fontColor = PAL.text, width = "100%", textAlign = "center" },
                lvLbl,
            },
        }
        refs.garageCards[uid] = { bg = bg, lv = lvLbl }
        cells[i] = card
    end
    cells[6] = UI.Panel { height = 96, backgroundColor = TRANSPARENT }

    -- B1 两行结构固定高度详情栏
    refs.garageDetailIcon = Views.Icon { kind = "grab", size = 34 }
    refs.garageDetailTitle = UI.Label { text = "加宽副刹 Lv.0", fontSize = 15, fontWeight = "bold", fontColor = PAL.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 }
    refs.garageBuyBtn = NineButton {
        text = "升级 ¥120", preset = "btn_primary", textColor = PAL.ink, fontSize = 14, width = 104, height = 36,
        onClick = function()
            Game.BuyUpgrade(selectedUpgradeId)
            Screens.RefreshGarage()
        end,
    }
    refs.garageDetailDesc = UI.Label { text = "", fontSize = 13, fontColor = PAL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.35 }

    local detailBox = UI.Column {
        width = "100%", height = 102, flexShrink = 0, padding = 10, gap = 6, overflow = "hidden",
        backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "cell" },
            UI.Row {
                width = "100%", height = 36, alignItems = "center", gap = 8,
                children = { refs.garageDetailIcon, refs.garageDetailTitle, refs.garageBuyBtn },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, overflow = "hidden",
                children = { refs.garageDetailDesc },
            },
        },
    }

    refs.garageMoney = UI.Label { text = "资金 ¥200", fontSize = 15, fontWeight = "bold", fontColor = PAL.perfect, width = "100%", textAlign = "center" }

    local card = Card({
        Title("教练车库改装"),
        refs.garageMoney,
        UI.SimpleGrid { columns = 3, gap = 6, width = "100%", children = cells },
        detailBox,
        NineButton {
            text = "关闭", preset = "btn_calm", textColor = PAL.text, width = "52%", height = 42, alignSelf = "center",
            onClick = function() refs.garageOverlay:Hide() end,
        },
    })
    refs.garageOverlay = Overlay(card)
    refs.garageOverlay:Hide()
    return refs.garageOverlay
end

function Screens.RefreshGarage()
    local sc = Game.school
    refs.garageMoney:SetText("当前资金：¥" .. tostring(sc.money or 0))
    for _, uid in ipairs(Config.UPGRADE_ORDER) do
        local u = Config.UPGRADES[uid]
        local lv = (sc.upgrades and sc.upgrades[uid]) or 0
        local c = refs.garageCards[uid]
        c.bg:SetPreset(uid == selectedUpgradeId and "cell_sel" or "cell")
        c.lv:SetText("Lv." .. lv .. "/" .. u.maxLv)
    end
    local su = Config.UPGRADES[selectedUpgradeId]
    local slv = (sc.upgrades and sc.upgrades[selectedUpgradeId]) or 0
    refs.garageDetailIcon.props.kind = su.icon
    refs.garageDetailTitle:SetText(su.name .. " Lv." .. slv)
    refs.garageDetailDesc:SetText(su.desc)
    if slv >= su.maxLv then
        refs.garageBuyBtn:SetText("已满级")
        refs.garageBuyBtn:SetDisabled(true)
    else
        local cost = su.costs[slv + 1]
        refs.garageBuyBtn:SetText("升级 ¥" .. cost)
        refs.garageBuyBtn:SetDisabled((sc.money or 0) < cost)
    end
end

function Screens.OpenGarage()
    Screens.RefreshGarage()
    refs.garageOverlay:Show()
end

---------------------------------------------------------------------------
-- 3. 学员开课卡（introOverlay）
---------------------------------------------------------------------------
local function BuildIntro()
    refs.introPortrait = Views.Portrait { studentKey = "auntie", face = "hum", width = "46%", height = 186 }
    refs.introName = UI.Label { text = "王阿姨", fontSize = 22, fontWeight = "bold", fontColor = PAL.text }
    refs.introAge = UI.Label { text = "56岁", fontSize = 13, fontColor = PAL.textDim }
    refs.introChips = { Chip("", PAL.bad), Chip("", PAL.gold), Chip("", PAL.good) }
    refs.introQuote = UI.Label { text = "", fontSize = 14, fontColor = PAL.text, whiteSpace = "normal", width = "100%", textAlign = "center" }
    refs.introGoal = UI.Label { text = "带她考过科目三（90分及格）", fontSize = 14, fontWeight = "bold", fontColor = PAL.gold }

    local card = Card({
        Title("新学员报到"),
        UI.Row {
            width = "100%", height = 186, flexShrink = 0, gap = 10, alignItems = "stretch",
            children = {
                refs.introPortrait,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 6, justifyContent = "center",
                    children = {
                        refs.introName,
                        refs.introAge,
                        UI.Column { width = "100%", gap = 5, children = refs.introChips },
                    },
                },
            },
        },
        UI.Panel {
            width = "100%", minHeight = 44, flexShrink = 0, padding = 10, backgroundColor = TRANSPARENT,
            children = { Views.NineSlice { preset = "cell" }, refs.introQuote },
        },
        UI.Row {
            width = "100%", height = 26, alignItems = "center", justifyContent = "center", gap = 6,
            children = { Views.Icon { kind = "flag", size = 20 }, refs.introGoal },
        },
        UI.Row {
            width = "100%", gap = 10,
            children = {
                NineButton { text = "回驾校", preset = "btn_calm", textColor = PAL.text, flexGrow = 1, flexBasis = 0, height = 46,
                    onClick = function() Game.OpenSchool() end },
                NineButton { text = "开始练车", preset = "btn_primary", textColor = PAL.ink, flexGrow = 1.6, flexBasis = 0, height = 46,
                    onClick = function() Game.StartLesson() end },
            },
        },
    })
    refs.introOverlay = Overlay(card)
    refs.introOverlay:Hide()
    return refs.introOverlay
end

local function OpenIntro()
    local st = Game.student
    local def = st.def
    refs.introPortrait.props.studentKey = st.key
    refs.introName:SetText(def.name)
    refs.introAge:SetText(def.age .. " · " .. (def.title or ""))
    for i = 1, 3 do
        local tr = def.traits[i] or ""
        refs.introChips[i]:SetVisible(tr ~= "")
        if tr ~= "" then
            refs.introChips[i]._label:SetText(tr)
        end
    end
    refs.introQuote:SetText("“" .. def.intro .. "”")
    local modeDef = Config.MODES[Game.mode] or Config.MODES.sub3
    refs.introGoal:SetText(modeDef.name .. " · " .. modeDef.passScore .. "分及格 · D" .. Game.tier)
    refs.introOverlay:Show()
end

---------------------------------------------------------------------------
-- 4. 本节小结（lessonEndOverlay）
---------------------------------------------------------------------------
local function StatCell(key)
    local num = UI.Label { text = "0", fontSize = 20, fontWeight = "bold", fontColor = PAL.text }
    local cell = UI.Row {
        height = 56, alignItems = "center", gap = 8, paddingHorizontal = 10,
        backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "cell" },
            Views.Icon { kind = key, size = 30 },
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, children = {
                num,
                UI.Label { text = Config.STAT_NAMES[key], fontSize = 12, fontColor = PAL.textDim },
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
    refs.lessonSkill = UI.Label { text = "0", fontSize = 16, fontWeight = "bold", fontColor = PAL.good, width = 40, textAlign = "right" }
    refs.passRate = UI.Label { text = "0%", fontSize = 30, fontWeight = "bold", fontColor = PAL.gold }
    refs.nextBtn = NineButton {
        text = "下一节", preset = "btn_primary", textColor = PAL.ink, flexGrow = 1.5, flexBasis = 0, height = 46,
        onClick = function(w)
            w:SetDisabled(true)
            if Game.lesson < Config.LESSONS then Game.StartLesson() else Game.OpenPreExam() end
        end,
    }
    local card = Card({
        refs.lessonTitle,
        UI.SimpleGrid { columns = 2, gap = 8, width = "100%", children = cells },
        UI.Row {
            width = "100%", height = 26, flexShrink = 0, alignItems = "center", gap = 8,
            children = {
                UI.Label { text = "技能", fontSize = 14, fontColor = PAL.textDim },
                Views.SkillBar { flexGrow = 1, flexBasis = 0, height = 12 },
                refs.lessonSkill,
            },
        },
        UI.Row {
            width = "100%", height = 42, flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 10,
            children = {
                UI.Label { text = "预估过关率", fontSize = 14, fontColor = PAL.text },
                refs.passRate,
            },
        },
        UI.Row {
            width = "100%", gap = 10,
            children = {
                NineButton { text = "回驾校", preset = "btn_calm", textColor = PAL.text, flexGrow = 1, flexBasis = 0, height = 46,
                    onClick = function() Game.OpenSchool() end },
                refs.nextBtn,
            },
        },
    })
    refs.lessonOverlay = Overlay(card)
    refs.lessonOverlay:Hide()
    return refs.lessonOverlay
end

local function OpenLessonEnd()
    local s = Game.lessonStats or Game.total
    refs.lessonTitle:SetText("第" .. Game.lesson .. "节 结束")
    for _, key in ipairs(Config.STAT_ORDER) do refs.lessonNums[key]:SetText("×" .. (s[key] or 0)) end
    refs.lessonSkill:SetText(tostring(math.floor(Game.student.skill + 0.5)))
    refs.passRate:SetText(math.floor(Game.PassRate() * 100 + 0.5) .. "%")
    refs.nextBtn:SetText(Game.lesson < Config.LESSONS and "下一节" or "考前叮嘱")
    refs.nextBtn:SetDisabled(false)
    refs.lessonOverlay:Show()
end

---------------------------------------------------------------------------
-- 5. 考前叮嘱（preExamOverlay · 防墨菲时刻）
---------------------------------------------------------------------------
local function BuildPreExam()
    refs.remindCards = {}
    local gridCells = {}
    for i, item in ipairs(Config.REMIND_TOPICS) do
        local bg = Views.NineSlice { preset = "cell" }
        local cell = UI.Column {
            height = 76, padding = 6, gap = 4, alignItems = "center", justifyContent = "center",
            backgroundColor = TRANSPARENT,
            onClick = function()
                Game.SelectRemind(item.cat)
                Screens.RefreshPreExam()
            end,
            children = {
                bg,
                Views.Icon { kind = item.icon, size = 28 },
                UI.Label { text = item.name, fontSize = 13, fontWeight = "bold", fontColor = PAL.text, width = "100%", textAlign = "center" },
            },
        }
        refs.remindCards[item.cat] = bg
        gridCells[i] = cell
    end

    refs.remindDesc = UI.Label { text = "选1项考前叮嘱，该类墨菲失误概率-70%", fontSize = 14, fontColor = PAL.gold, width = "100%", whiteSpace = "normal", textAlign = "center" }

    local card = Card({
        Title("考前最后一句话"),
        UI.Label { text = "猜她考场最容易在哪掉链子？", fontSize = 13, fontColor = PAL.textDim, width = "100%", textAlign = "center" },
        UI.SimpleGrid { columns = 3, gap = 6, width = "100%", children = gridCells },
        UI.Panel {
            width = "100%", height = 52, flexShrink = 0, padding = 8, justifyContent = "center",
            backgroundColor = TRANSPARENT,
            children = { Views.NineSlice { preset = "cell" }, refs.remindDesc },
        },
        NineButton {
            text = "出发考试！", preset = "btn_primary", textColor = PAL.ink, width = "64%", height = 48, alignSelf = "center",
            onClick = function() Game.StartExam() end,
        },
    })
    refs.preExamOverlay = Overlay(card)
    refs.preExamOverlay:Hide()
    return refs.preExamOverlay
end

function Screens.RefreshPreExam()
    local sel = Game.remindedCat or "M"
    Game.remindedCat = sel
    for _, item in ipairs(Config.REMIND_TOPICS) do
        refs.remindCards[item.cat]:SetPreset(item.cat == sel and "cell_sel" or "cell")
        if item.cat == sel then
            refs.remindDesc:SetText(item.name .. "：" .. item.desc .. "（概率-70%）")
        end
    end
end

---------------------------------------------------------------------------
-- 6. 结算页 + 翻车时间线（finalOverlay）
---------------------------------------------------------------------------
local MAX_TIMELINE_ROWS = 10

local function BuildFinal()
    refs.finalArt = Views.ResultArt { mode = "pass", width = "100%", height = 140, flexShrink = 0 }
    refs.finalTitle = UI.Label { text = "", fontSize = 24, fontWeight = "bold", fontColor = PAL.gold, width = "100%", textAlign = "center" }
    refs.finalSub = UI.Label { text = "", fontSize = 13, fontColor = PAL.textDim, width = "100%", textAlign = "center" }

    refs.finalNums = {}
    local stats = {}
    for i, key in ipairs(Config.STAT_ORDER) do
        local num = UI.Label { text = "0", fontSize = 16, fontWeight = "bold", fontColor = PAL.text }
        refs.finalNums[key] = num
        stats[i] = UI.Row { flexGrow = 1, flexBasis = 0, justifyContent = "center", alignItems = "center", gap = 4,
            children = { Views.Icon { kind = key, size = 20 }, num } }
    end

    -- 预创建 10 条翻车时间线（固定高度 ScrollView）
    refs.timelineRows = {}
    local tlChildren = {}
    for i = 1, MAX_TIMELINE_ROWS do
        local tLbl = UI.Label { text = "", fontSize = 12, fontColor = PAL.textDim, width = 36 }
        local nLbl = UI.Label { text = "", fontSize = 13, fontWeight = "bold", fontColor = PAL.text, flexGrow = 1, flexBasis = 0, minWidth = 0 }
        local rLbl = UI.Label { text = "", fontSize = 12, fontWeight = "bold", fontColor = PAL.bad }
        local row = UI.Row {
            width = "100%", height = 27, alignItems = "center", paddingHorizontal = 12, gap = 6,
            backgroundColor = TRANSPARENT,
            children = { Views.NineSlice { preset = "cell" }, tLbl, nLbl, rLbl },
        }
        refs.timelineRows[i] = { row = row, t = tLbl, n = nLbl, r = rLbl }
        tlChildren[i] = row
    end

    refs.timelineScroll = UI.ScrollView {
        width = "100%", height = 122, flexShrink = 0, scrollY = true, overflow = "hidden",
        children = { UI.Column { width = "100%", gap = 3, children = tlChildren } },
    }

    local card = Card({
        refs.finalArt,
        refs.finalTitle,
        refs.finalSub,
        UI.Row { width = "100%", height = 30, flexShrink = 0, alignItems = "center", children = stats },
        UI.Label { text = "翻车时间线复盘", fontSize = 12, fontWeight = "bold", fontColor = PAL.gold, width = "100%" },
        refs.timelineScroll,
        UI.Row {
            width = "100%", gap = 10,
            children = {
                NineButton { text = "回驾校", preset = "btn_calm", textColor = PAL.text, flexGrow = 1, flexBasis = 0, height = 46,
                    onClick = function() Game.OpenSchool() end },
                NineButton { text = "再来", preset = "btn_primary", textColor = PAL.ink, flexGrow = 1.4, flexBasis = 0, height = 46,
                    onClick = function() Game.EnterIntro() end },
            },
        },
    }, { padding = 18 })
    refs.finalOverlay = Overlay(card)
    refs.finalOverlay:Hide()
    return refs.finalOverlay
end

local function OpenFinal()
    local mode, title, sub, color
    if Game.state == "faint" then
        mode, title, sub, color = "faint", "教练气晕了", "血压爆表 200，回家喝茶歇着吧", PAL.bad
    elseif Game.passed then
        mode, title, sub, color = "pass", "拿证了！" .. math.floor(Game.examScore or 100) .. "分", Game.student.def.name .. "送来一面锦旗！", PAL.gold
    else
        mode, title, sub, color = "fail", "挂科了 · " .. math.floor(Game.examScore or 0) .. "分", "差一点！复盘翻车点再来", PAL.bad
    end
    refs.finalArt.props.mode = mode
    refs.finalArt.props.studentKey = Game.student.key
    refs.finalTitle:SetText(title)
    refs.finalTitle:SetFontColor(color)
    refs.finalSub:SetText(sub)
    for _, key in ipairs(Config.STAT_ORDER) do refs.finalNums[key]:SetText("×" .. (Game.total[key] or 0)) end

    local tl = Game.timeline or {}
    for i = 1, MAX_TIMELINE_ROWS do
        local r = refs.timelineRows[i]
        local item = tl[i]
        if item then
            r.row:Show()
            r.t:SetText(string.format("%02ds", math.floor(item.time or 0)))
            r.n:SetText(item.name or "事件")
            local isBad = (item.outcome == "miss" or item.outcome == "crash")
            r.r:SetText(isBad and (item.deduct > 0 and ("-" .. item.deduct .. "分") or "失误") or "已化解")
            r.r:SetFontColor(isBad and PAL.bad or PAL.good)
        elseif i == 1 and #tl == 0 then
            r.row:Show()
            r.t:SetText("--")
            r.n:SetText("全程平稳过关，无重大失误")
            r.r:SetText("满分")
            r.r:SetFontColor(PAL.good)
        else
            r.row:Hide()
        end
    end
    if refs.timelineScroll.ScrollToTop then refs.timelineScroll:ScrollToTop() end
    refs.finalOverlay:Show()
end

---------------------------------------------------------------------------
-- 7. 总设置 & 更新公告 & 云存档防覆盖弹窗
---------------------------------------------------------------------------
local function SettingSwitchRow(icon, label, prefKey)
    local tg = UI.Toggle {
        value = Game.prefs and Game.prefs[prefKey] ~= false or true,
        onChange = function(_, val) Game.TogglePref(prefKey) end,
    }
    return UI.Row {
        width = "100%", height = 40, flexShrink = 0, paddingHorizontal = 10, gap = 8, alignItems = "center",
        backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "cell" },
            Views.Icon { kind = icon, size = 20 },
            UI.Label { text = label, fontSize = 14, fontWeight = "bold", fontColor = PAL.text, flexGrow = 1, flexBasis = 0 },
            tg,
        },
    }
end

local function BuildUpdateNotes()
    refs.notesSummary = UI.Label { text = "最新更新", fontSize = 13, fontWeight = "bold", fontColor = PAL.gold }
    refs.notesCount = UI.Label { text = "共1期", fontSize = 12, fontColor = PAL.text }
    local cards = {}
    for idx, entry in ipairs(UpdateNotes.entries) do
        local itemRows = {}
        for j, txt in ipairs(entry.items or {}) do
            itemRows[j] = UI.Row {
                width = "100%", alignItems = "flex-start", gap = 6,
                children = {
                    UI.Label { text = "•", fontSize = 14, fontColor = PAL.gold, flexShrink = 0 },
                    UI.Label { text = txt, fontSize = 13, fontColor = PAL.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "normal", lineHeight = 1.35 },
                },
            }
        end
        local badge = (idx == 1) and Chip("最新", PAL.perfect) or UI.Panel { width = 1 }
        local body = {
            Views.NineSlice { preset = (idx == 1) and "cell_sel" or "cell" },
            UI.Row {
                width = "100%", alignItems = "center", gap = 6,
                children = {
                    Chip(entry.date, PAL.gold),
                    UI.Label { text = entry.title, fontSize = 14, fontWeight = "bold", fontColor = PAL.text, flexGrow = 1, flexBasis = 0, minWidth = 0 },
                    badge,
                },
            },
        }
        for _, r in ipairs(itemRows) do body[#body + 1] = r end
        cards[idx] = UI.Column { width = "100%", padding = 10, gap = 5, backgroundColor = TRANSPARENT, children = body }
    end

    refs.notesScroll = UI.ScrollView {
        width = "100%", height = 270, flexShrink = 0, scrollY = true, overflow = "hidden",
        children = { UI.Column { width = "100%", gap = 8, children = cards } },
    }
    local card = Card({
        Title("更新公告"),
        UI.Row {
            width = "100%", height = 26, alignItems = "center",
            children = { refs.notesSummary, UI.Spacer(), Chip("共" .. #UpdateNotes.entries .. "期", PAL.text) },
        },
        refs.notesScroll,
        NineButton {
            text = "知道了", preset = "btn_primary", textColor = PAL.ink, width = "52%", height = 42, alignSelf = "center",
            onClick = function() refs.updateNotesOverlay:Hide() end,
        },
    })
    refs.updateNotesOverlay = Overlay(card)
    refs.updateNotesOverlay:Hide()
    return refs.updateNotesOverlay
end

local function BuildSettings()
    refs.localTimeLbl = UI.Label { text = "本地：尚未保存", fontSize = 12, fontColor = PAL.textDim }
    refs.cloudTimeLbl = UI.Label { text = "云端：尚未保存", fontSize = 12, fontColor = PAL.textDim }

    refs.saveNowBtn = NineButton {
        text = "保存游戏", preset = "btn_primary", textColor = PAL.ink, fontSize = 14, flexGrow = 1, flexBasis = 0, height = 38,
        onClick = function(w)
            w:SetDisabled(true)
            Game.ManualSave(function()
                w:SetDisabled(false)
                Screens.RefreshSettings()
            end)
        end,
    }
    refs.pullCloudBtn = NineButton {
        text = "读取云档", preset = "btn_calm", textColor = PAL.text, fontSize = 14, flexGrow = 1, flexBasis = 0, height = 38,
        onClick = function(w)
            w:SetDisabled(true)
            SaveManager.FetchCloudData(function(ok, cloudState)
                w:SetDisabled(false)
                if ok and cloudState then
                    Game.school = School.New(cloudState)
                    School.SyncLevel(Game.school)
                    SaveManager.SaveLocal(Game.school, { keepTimestamp = true })
                    Game.OpenSchool()
                end
                Screens.RefreshSettings()
            end)
        end,
    }

    refs.redeemInput = UI.TextField {
        value = "", placeholder = "输入兑换码（如 JIAXIAO666）",
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 36, fontSize = 13, borderRadius = 8,
        backgroundColor = { 248, 248, 250, 255 }, textColor = PAL.ink,
    }
    refs.redeemMsg = UI.Label { text = "礼包码可获得驾校资金与口碑", fontSize = 12, fontColor = PAL.textDim, width = "100%" }
    local redeemBtn = NineButton {
        text = "兑换", preset = "btn_yell", textColor = PAL.text, fontSize = 14, width = 74, height = 36,
        onClick = function()
            local raw = refs.redeemInput.GetValue and refs.redeemInput:GetValue() or ""
            local ok, msg = Game.RedeemCode(raw)
            refs.redeemMsg:SetText(msg)
            refs.redeemMsg:SetFontColor(ok and PAL.good or PAL.bad)
            if ok and refs.redeemInput.Clear then refs.redeemInput:Clear() end
        end,
    }

    refs.notesRedDot = Views.RedDot { top = -4, right = -4 }
    local notesBtn = NineButton {
        text = "更新公告", preset = "btn_calm", textColor = PAL.text, fontSize = 14, flexGrow = 1, flexBasis = 0, height = 40,
        overflow = "visible", redDot = refs.notesRedDot,
        onClick = function()
            Game.MarkNotesRead()
            Screens.RefreshSettings()
            if refs.notesScroll.ScrollToTop then refs.notesScroll:ScrollToTop() end
            refs.updateNotesOverlay:Show()
        end,
    }

    local card = Card({
        Title("系统设置"),
        SettingSwitchRow("yell", "背景音乐", "musicEnabled"),
        SettingSwitchRow("calm", "游戏音效", "sfxEnabled"),
        SettingSwitchRow("grab", "震动反馈", "vibrateEnabled"),
        UI.Column {
            width = "100%", padding = 10, gap = 5, backgroundColor = TRANSPARENT,
            children = {
                Views.NineSlice { preset = "cell" },
                UI.Label { text = "自动保存：本地30秒 · 云端120秒", fontSize = 11, fontColor = PAL.gold },
                refs.localTimeLbl,
                refs.cloudTimeLbl,
                UI.Row { width = "100%", gap = 8, children = { refs.saveNowBtn, refs.pullCloudBtn } },
            },
        },
        UI.Column {
            width = "100%", padding = 10, gap = 5, backgroundColor = TRANSPARENT,
            children = {
                Views.NineSlice { preset = "cell" },
                UI.Row { width = "100%", gap = 6, children = { refs.redeemInput, redeemBtn } },
                refs.redeemMsg,
            },
        },
        UI.Row {
            width = "100%", gap = 8, overflow = "visible",
            children = {
                notesBtn,
                NineButton { text = "回驾校", preset = "btn_yell", textColor = PAL.text, fontSize = 14, flexGrow = 1, flexBasis = 0, height = 40,
                    onClick = function() refs.settingsOverlay:Hide(); Game.OpenSchool() end },
                NineButton { text = "关闭", preset = "btn_primary", textColor = PAL.ink, fontSize = 14, flexGrow = 1, flexBasis = 0, height = 40,
                    onClick = function() refs.settingsOverlay:Hide() end },
            },
        },
    })
    refs.settingsOverlay = Overlay(card)
    refs.settingsOverlay:Hide()
    return refs.settingsOverlay
end

function Screens.RefreshSettings()
    local st = SaveManager.GetStatus()
    if st.localFailed then
        refs.localTimeLbl:SetText("本地：保存失败")
        refs.localTimeLbl:SetFontColor(PAL.bad)
    else
        refs.localTimeLbl:SetText("本地：" .. SaveManager.FormatTime(st.localSavedAt))
        refs.localTimeLbl:SetFontColor(PAL.textDim)
    end
    if st.cloudFailed then
        refs.cloudTimeLbl:SetText("云端：保存失败（离线或超时）")
        refs.cloudTimeLbl:SetFontColor(PAL.bad)
    else
        refs.cloudTimeLbl:SetText("云端：" .. SaveManager.FormatTime(st.cloudSavedAt))
        refs.cloudTimeLbl:SetFontColor(PAL.textDim)
    end
    local unread = Game.HasUnreadNotes()
    refs.notesRedDot:SetVisible(unread)
    refs.schoolRedDot:SetVisible(unread)
    if refs.hudRedDot then refs.hudRedDot:SetVisible(unread) end
end

function Screens.OpenSettings()
    Screens.RefreshSettings()
    refs.settingsOverlay:Show()
end

local function BuildCloudFail()
    refs.cloudFailMsg = UI.Label { text = "云存档读取失败，请重试或确认开启新档", fontSize = 14, fontColor = PAL.text, width = "100%", whiteSpace = "normal", textAlign = "center" }
    local card = Card({
        Title("云存档读取失败", PAL.bad),
        refs.cloudFailMsg,
        UI.Row {
            width = "100%", gap = 10,
            children = {
                NineButton {
                    text = "开始新档", preset = "btn_calm", textColor = PAL.text, flexGrow = 1, flexBasis = 0, height = 44,
                    onClick = function()
                        Game.school = SaveManager.ConfirmNewGameAfterCloudFail()
                        Game.cloudFailOpen = false
                        refs.cloudFailOverlay:Hide()
                        Game.OpenSchool()
                    end,
                },
                NineButton {
                    text = "重试读取", preset = "btn_primary", textColor = PAL.ink, flexGrow = 1.4, flexBasis = 0, height = 44,
                    onClick = function()
                        refs.cloudFailOverlay:Hide()
                        Game.StartupSync()
                    end,
                },
            },
        },
    })
    refs.cloudFailOverlay = Overlay(card)
    refs.cloudFailOverlay:Hide()
    return refs.cloudFailOverlay
end

---------------------------------------------------------------------------
-- 8. 驾驶主界面（drivePage）与喊话三选一指令盘
---------------------------------------------------------------------------
local function BuildDrivePage()
    refs.hudRedDot = Views.RedDot { top = -3, right = -3 }
    local hudGear = UI.Panel {
        width = 30, height = 30, flexShrink = 0, alignItems = "center", justifyContent = "center",
        overflow = "visible", backgroundColor = TRANSPARENT,
        onClick = function() Screens.OpenSettings() end,
        children = { Views.NineSlice { preset = "cell" }, Views.Icon { kind = "gear", size = 18 }, refs.hudRedDot },
    }
    refs.bp = UI.Label { text = tostring(Config.BP_START), fontSize = 17, fontWeight = "bold", fontColor = PAL.good, width = 32 }
    refs.teaNum = UI.Label { text = "×1", fontSize = 14, fontWeight = "bold", fontColor = PAL.text }
    refs.tea = UI.Panel {
        flexDirection = "row", alignItems = "center", gap = 3, height = 34, minWidth = 54, paddingHorizontal = 8,
        backgroundColor = TRANSPARENT, flexShrink = 0,
        transition = "scale 0.1s easeOut, opacity 0.15s easeOut",
        onPointerDown = function(e, w) w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(e, w) w:SetStyle({ scale = 1.0 }) end,
        onClick = function() Game.Tea() end,
        children = { Views.NineSlice { preset = "btn_calm" }, Views.Icon { kind = "tea", size = 20 }, refs.teaNum },
    }
    local hud = UI.Row {
        width = "100%", height = 44, flexShrink = 0, alignItems = "center",
        paddingLeft = 10, paddingRight = 106, gap = 5, overflow = "visible",
        backgroundColor = PAL.panelDark,
        children = {
            hudGear,
            Views.Icon { kind = "bp", size = 20 },
            refs.bp,
            Views.BPBar { width = 44, height = 10, flexShrink = 0 },
            refs.tea,
        },
    }

    refs.road = Views.RoadView { width = "100%", height = "100%" }
    refs.mirror = Views.MirrorView { position = "absolute", top = 54, right = 8, width = 94, height = 62, zIndex = 10 }
    refs.nav = Views.NavStrip { position = "absolute", top = 0, left = 0, width = "100%", height = 46, zIndex = 12 }
    local roadWrap = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0,
        children = { refs.road, refs.mirror, refs.nav },
    }

    refs.dashStrip = Views.DashStrip { width = "100%", height = 34, flexShrink = 0 }
    refs.cabin = Views.CabinView { width = "100%", height = 164, flexShrink = 0 }

    -- 喊话三选一指令盘浮层（预创建 3 枚指令按钮）
    refs.yellCmdBtns = {}
    local cmdRow = {}
    for i = 1, 3 do
        local b = NineButton {
            text = "刹车", preset = "btn_yell", textColor = PAL.text, fontSize = 14,
            flexGrow = 1, flexBasis = 0, height = 40,
            onClick = function(w)
                Game.CastYell(w._cmdText)
                refs.yellWheel:Hide()
            end,
        }
        refs.yellCmdBtns[i] = b
        cmdRow[i] = b
    end
    refs.yellWheel = UI.Column {
        position = "absolute", bottom = 84, left = 10, right = 10, zIndex = 30,
        paddingHorizontal = 22, paddingVertical = 16, gap = 8, backgroundColor = TRANSPARENT,
        children = {
            Views.NineSlice { preset = "card" },
            UI.Row {
                width = "100%", alignItems = "center",
                children = {
                    UI.Label { text = "选择喊话指令", fontSize = 14, fontWeight = "bold", fontColor = PAL.gold },
                    UI.Spacer(),
                    NineButton { text = "取消", preset = "btn_calm", textColor = PAL.text, fontSize = 12, width = 56, height = 28,
                        onClick = function() Game.yellWheelOpen = false; refs.yellWheel:Hide() end },
                },
            },
            UI.Row { width = "100%", gap = 6, children = cmdRow },
        },
    }
    refs.yellWheel:Hide()

    refs.yellBtn = ActionButton("yell", "喊话", "btn_yell", function() Game.ToggleYellWheel() end)
    refs.calmBtn = ActionButton("calm", "安抚", "btn_calm", function() Game.Calm() end)
    refs.brake   = Views.BrakePedal { flexGrow = 2.6, flexBasis = 0, height = 62 }

    local bottom = UI.Row {
        width = "100%", height = 78, flexShrink = 0, gap = 6, alignItems = "center",
        paddingHorizontal = 8, paddingTop = 6, paddingBottom = 10,
        backgroundColor = PAL.panelDark,
        children = { refs.yellBtn, refs.calmBtn, refs.brake },
    }

    refs.drivePage = UI.Column {
        position = "absolute", top = 0, left = 0, width = "100%", height = "100%",
        children = { hud, roadWrap, refs.dashStrip, refs.cabin, bottom, refs.yellWheel },
    }
    return refs.drivePage
end

---------------------------------------------------------------------------
-- 构建整棵 UI 树与增量刷新
---------------------------------------------------------------------------
function Screens.Build()
    local root = UI.SafeAreaView {
        width = "100%", height = "100%", nativeMenuInset = false, backgroundColor = PAL.bgDeep,
        children = {
            BuildSchoolPage(),
            BuildDrivePage(),
            BuildIntro(),
            BuildLessonEnd(),
            BuildPreExam(),
            BuildGarage(),
            BuildFinal(),
            BuildSettings(),
            BuildUpdateNotes(),
            BuildCloudFail(),
        },
    }

    local ok, err = pcall(function()
        UI.Input.On("PointerUp", function(e)
            if Views.brakePointer ~= nil and (e == nil or e.pointerId == nil or e.pointerId == Views.brakePointer) then
                Views.brakePointer = nil
                Game.SetBrakeTouch(false)
            end
        end)
    end)
    print("[Screens] PointerUp hook:", ok, err)

    Game.listeners.state = Screens.OnState
    Game.dirty = true
    Screens.OnState()
    return root
end

local function refreshSchoolHome()
    local sc = Game.school
    if not sc then return end
    local lvInfo = School.LevelInfo(sc)
    refs.schoolLv:SetText("Lv." .. tostring(sc.level or 1))
    refs.schoolRep:SetText("口碑" .. tostring(sc.rep or 0))
    refs.schoolMoney:SetText("¥" .. tostring(sc.money or 0))
    refs.showTitle:SetText(lvInfo.title)
    refs.showPennants:SetText("已获锦旗 ×" .. tostring(sc.pennants or 0))

    local sel = sc.selectedStudent or "auntie"
    refs.showPortrait.props.studentKey = sel
    for _, key in ipairs(Config.STUDENT_ORDER) do
        local item = refs.studentCells[key]
        local unlocked = School.IsStudentUnlocked(sc, key)
        local grad = sc.graduated and sc.graduated[key]
        item.bg:SetPreset(key == sel and "cell_sel" or "cell")
        item.port.props.locked = not unlocked
        if not unlocked then
            item.tag:SetText("Lv." .. Config.STUDENTS[key].unlockTier .. "解锁")
            item.tag:SetFontColor(PAL.grey)
        elseif grad and (grad.count or 0) > 0 then
            item.tag:SetText("已拿证×" .. grad.count)
            item.tag:SetFontColor(PAL.gold)
        else
            item.tag:SetText("可带教")
            item.tag:SetFontColor(PAL.good)
        end
    end

    local sDef = Config.STUDENTS[sel]
    refs.detailName:SetText(sDef.name .. " · " .. (sDef.title or sDef.age))
    local avgM = math.floor((Game.student and Game.student:AvgMastery() or 0) * 100 + 0.5)
    refs.detailMastery:SetText("熟练 " .. avgM .. "%")
    refs.detailDesc:SetText(table.concat(sDef.traits or {}, " / ") .. " · “" .. sDef.intro .. "”")

    local modeShort = (Game.mode == "sub2") and "科二" or "科三"
    refs.modeTierBtn:SetText(modeShort .. " · D" .. tostring(sc.selectedTier or 1))
    Screens.RefreshSettings()
end

local function syncNavVisible()
    if not refs.nav then return end
    local isSub2 = (Game.mode == "sub2")
    refs.nav:SetVisible(not isSub2 and Game.state == "drive")
    if refs.mirror then
        refs.mirror:SetStyle({ top = isSub2 and 8 or 54 })
    end
end

function Screens.OnState()
    local s = Game.state
    syncNavVisible()
    if s == "school" then
        refs.schoolPage:Show(); refs.drivePage:Hide(); refreshSchoolHome()
    else
        refs.schoolPage:Hide(); refs.drivePage:Show()
    end
    if s == "intro" then OpenIntro() else refs.introOverlay:Hide() end
    if s == "lessonEnd" then OpenLessonEnd() else refs.lessonOverlay:Hide() end
    if s == "preExam" then Screens.RefreshPreExam(); refs.preExamOverlay:Show() else refs.preExamOverlay:Hide() end
    if s == "final" or s == "faint" then OpenFinal() else refs.finalOverlay:Hide() end
    if Game.cloudFailOpen then
        refs.cloudFailMsg:SetText(SaveManager.GetStatus().startupMsg or "云端存档读取失败")
        refs.cloudFailOverlay:Show()
    else
        refs.cloudFailOverlay:Hide()
    end
    if s ~= "drive" then
        Views.brakePointer = nil
        Game.SetBrakeTouch(false)
        refs.yellWheel:Hide()
    end
    Game.dirty = true
end

local function setEnabled(key, w, on)
    if shown[key] ~= on then
        shown[key] = on
        w:SetStyle({ opacity = on and 1 or 0.4 })
    end
end

function Screens.Refresh()
    if not Game.dirty then return end
    Game.dirty = false
    syncNavVisible()
    if Game.state == "school" then refreshSchoolHome() end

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

    if Game.yellWheelOpen and Game.drive then
        local opts = Game.drive:GetYellOptions()
        for i = 1, 3 do
            local o = opts[i]
            local btn = refs.yellCmdBtns[i]
            if o then
                btn._cmdText = o.cmd
                btn:SetText(o.cmd)
                btn:Show()
            else
                btn:Hide()
            end
        end
        refs.yellWheel:Show()
    else
        refs.yellWheel:Hide()
    end

    local unread = Game.HasUnreadNotes()
    if shown.unread ~= unread then
        shown.unread = unread
        refs.schoolRedDot:SetVisible(unread)
        refs.hudRedDot:SetVisible(unread)
        refs.notesRedDot:SetVisible(unread)
    end
end

return Screens
