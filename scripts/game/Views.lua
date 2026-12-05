-- Views.lua
-- 自定义 UI 控件（只读状态并绘制，零重建、零帧内建表）：
--   NineSlice   商业化九宫格材质框（4+1套件）
--   RedDot      未读红点角标
--   RoadView    路况（2.5D 路考 / 科目二正俯视自动切换）+ 点击指点
--   MirrorView  后视镜小窗（暗雷情报 + 点击指点）
--   DashStrip   仪表条（转速/档位/手刹/安全带/转向灯/灯光/雨刮/手机 + 点击代劳）
--   CabinView   车内（7位学员立绘 + 可拖动方向盘 + 气囊 + 脚部特写 + 台词气泡）
--   BrakePedal  大副刹（多指独立 pointerId）
--   Icon / Portrait / CarPreview / ResultArt / BPBar / SkillBar

local UI = require("urhox-libs/UI")
local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")
local RoadArt = require("game/RoadArt")
local TopDownArt = require("game/TopDownArt")
local AssetLoader = require("game/AssetLoader")
local Game = require("game/Game")

local Views = {}
local PAL = Config.PAL
local min, max, sin, abs = math.min, math.max, math.sin, math.abs

function Views.Init()
    Art.FONT = UI.Theme.FontFace("sans", "normal")
    Art.FONT_BOLD = UI.Theme.FontFace("sans", "bold")
end

---------------------------------------------------------------------------
-- NineSlice：九宫格立体材质底框（替代裸几何边框）
---------------------------------------------------------------------------
local NineSlice = UI.Widget:Extend("NineSlice")
Views.NineSlice = NineSlice

function NineSlice:Init(props)
    props = props or {}
    props.position = props.position or "absolute"
    props.top = props.top or 0
    props.left = props.left or 0
    props.width = props.width or "100%"
    props.height = props.height or "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function NineSlice:SetPreset(preset)
    self.props.preset = preset
end

function NineSlice:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 1 or l.h <= 1 then return end
    AssetLoader.DrawNineSlice(nvg, self.props.preset or "card", l.x, l.y, l.w, l.h, self.props.alpha or 1)
end

---------------------------------------------------------------------------
-- RedDot：更新公告未读红点
---------------------------------------------------------------------------
local RedDot = UI.Widget:Extend("RedDot")
Views.RedDot = RedDot

function RedDot:Init(props)
    props = props or {}
    props.width = props.width or 16
    props.height = props.height or 16
    props.position = "absolute"
    props.top = props.top or -4
    props.right = props.right or -4
    props.zIndex = 20
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function RedDot:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local cx, cy, r = l.x + l.w * 0.5, l.y + l.h * 0.5, min(l.w, l.h) * 0.48
    Art.FillCircle(nvg, cx, cy, r + 1.5, Art.rgba(255, 255, 255, 240))
    Art.FillCircle(nvg, cx, cy, r, Art.col(PAL.bad))
    Art.TextPlain(nvg, cx, cy, "!", max(10, r * 1.3), PAL.text, 1)
end

---------------------------------------------------------------------------
-- RoadView（2.5D 路况 / 科目二正俯视 自动切换 + 点击指点前方）
---------------------------------------------------------------------------
local RoadView = UI.Widget:Extend("RoadView")
Views.RoadView = RoadView

local roadOpts = { slow = 0, exam = false, slowHint = 0, tagText = nil }
local tagCache = {}
local EXAM_TAG = "考试中 · 副刹锁死"

local function lessonTag(mode, lesson, idx, total)
    local m = mode == "sub2" and 2 or 3
    local key = m * 1000 + lesson * 100 + idx * 10 + total
    local s = tagCache[key]
    if not s then
        local pre = (m == 2) and "科二" or "科三"
        s = pre .. "第" .. lesson .. "节 · " .. idx .. "/" .. total
        tagCache[key] = s
    end
    return s
end
Views.LessonTag = lessonTag

function RoadView:Init(props)
    props = props or {}
    props.onClick = function()
        if Game.Driving() then Game.PointAt("road") end
    end
    UI.Widget.Init(self, props)
end

function RoadView:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local d = Game.drive
    roadOpts.slow = max(0, min(1, (1 - Game.timeScale) / (1 - Config.SLOWMO_SCALE)))
    roadOpts.exam = Game.exam
    roadOpts.slowHint = Game.slowHintT
    if d and Game.exam then
        roadOpts.tagText = EXAM_TAG .. " · " .. math.floor(d.examScore) .. "分"
    elseif d then
        local idx = d.cur and d.cur.idx or max(1, d.nextIdx - 1)
        roadOpts.tagText = lessonTag(Game.mode, Game.lesson, idx, #d.plan)
    else
        roadOpts.tagText = nil
    end

    if d and d.subject2 and d.subject2.active then
        TopDownArt.Draw(nvg, l, d, Game.clock, roadOpts)
    else
        RoadArt.Draw(nvg, l, d, Game.clock, roadOpts)
    end
end

---------------------------------------------------------------------------
-- MirrorView：后视镜小窗（展示后车鸣笛/电动车/救护车/未调歪斜 + 点击指点）
---------------------------------------------------------------------------
local MirrorView = UI.Widget:Extend("MirrorView")
Views.MirrorView = MirrorView

function MirrorView:Init(props)
    props = props or {}
    props.onClick = function()
        if Game.Driving() then Game.PointAt("mirror") end
    end
    UI.Widget.Init(self, props)
end

function MirrorView:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local d = Game.drive
    local m = d and d.mirror or {}
    local t = Game.clock
    local alert = m.misaligned or m.rearHonking or m.ebikeRight or m.ambulance or m.alert

    AssetLoader.DrawNineSlice(nvg, alert and "cell_sel" or "cell", l.x, l.y, l.w, l.h, 0.94)
    nvgSave(nvg)
    nvgScissor(nvg, l.x + 5, l.y + 5, l.w - 10, l.h - 10)
    -- 镜内路面缩影
    nvgBeginPath(nvg); nvgRect(nvg, l.x + 5, l.y + 5, l.w - 10, l.h * 0.36)
    nvgFillColor(nvg, Art.col(PAL.skyTop, 0.85)); nvgFill(nvg)
    nvgBeginPath(nvg); nvgRect(nvg, l.x + 5, l.y + l.h * 0.36, l.w - 10, l.h * 0.6)
    nvgFillColor(nvg, Art.col(PAL.asphalt, 0.9)); nvgFill(nvg)

    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.62
    if m.misaligned then
        Art.TextPlain(nvg, cx, cy, "镜歪了!", 12, PAL.warn, 1)
    elseif m.alert then
        Art.TextPlain(nvg, cx, cy, "注意后方!", 11, PAL.perfect, 1)
    elseif m.ambulance then
        local flash = (sin(t * 16) > 0) and PAL.bad or PAL.skyTop
        Art.FillCircle(nvg, cx, cy - 4, 10, Art.col(flash))
        Art.TextPlain(nvg, cx, l.y + l.h - 11, "救护车!", 10, PAL.text, 1)
    elseif m.ebikeRight then
        CharArt.EBike(nvg, cx + 12, l.y + l.h - 6, 18, 1)
        Art.TextPlain(nvg, l.x + 26, cy, "右方!", 10, PAL.bad, 1)
    elseif m.rearHonking then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - 16, cy - 8, 32, 16, 4)
        nvgFillColor(nvg, Art.col(PAL.skyTop)); nvgFill(nvg); Art.InkStroke(nvg, 1.5)
        if sin(t * 14) > 0 then
            Art.TextPlain(nvg, cx, l.y + 14, "嘀嘀!", 11, PAL.perfect, 1)
        end
    else
        Art.TextPlain(nvg, cx, l.y + 13, "后视镜", 10, PAL.text, 0.85)
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- DashStrip：仪表条（转速/档位/手刹/安全带/转向灯/灯光/雨刮/手机 + 点击代劳）
---------------------------------------------------------------------------
local DashStrip = UI.Widget:Extend("DashStrip")
Views.DashStrip = DashStrip

local DASH_ITEMS = {
    { id = "handbrake", label = "P" },
    { id = "seatbelt",  label = "带" },
    { id = "blinker",   label = "转" },
    { id = "lights",    label = "灯" },
    { id = "wiper",     label = "刮" },
    { id = "phone",     label = "机" },
}

local function itemAlert(d, id)
    if not d or not d.dash then return false, false end
    local ds = d.dash
    if id == "handbrake" then return ds.handbrakeOn, ds.handbrakeOn
    elseif id == "seatbelt" then return ds.seatbeltOff, ds.seatbeltOff
    elseif id == "blinker" then return ds.blinker ~= "none", d:HasActiveProblem("B04") or d:HasActiveProblem("E07") or d:HasActiveProblem("G01") or d:HasActiveProblem("H03") or d:HasActiveProblem("E08")
    elseif id == "lights" then
        local bad = d:HasActiveProblem("J01") or d:HasActiveProblem("J02") or d:HasActiveProblem("J06") or d:HasActiveProblem("M05") or (d.lightSim and d.lightSim.active)
        return ds.lights ~= "off", bad
    elseif id == "wiper" then return ds.wiperOn, d:HasActiveProblem("J07") or d:HasActiveProblem("L08")
    elseif id == "phone" then return ds.phoneOnDash, ds.phoneOnDash end
    return false, false
end

function DashStrip:Init(props)
    props = props or {}
    props.onClick = function(e)
        if not Game.Driving() or not Game.drive then return end
        local l = self:GetAbsoluteLayout()
        local x = e and e.x or (l.x + l.w * 0.5)
        local rel = (x - l.x) / max(1, l.w)
        if rel < 0.34 then
            Game.PointAt("dash")
            return
        end
        local slot = math.floor((rel - 0.34) / 0.66 * #DASH_ITEMS) + 1
        local item = DASH_ITEMS[max(1, min(#DASH_ITEMS, slot))]
        if item then Game.DoIt(item.id) end
    end
    UI.Widget.Init(self, props)
end

function DashStrip:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local d = Game.drive
    local ds = d and d.dash or {}
    local t = Game.clock

    AssetLoader.DrawNineSlice(nvg, "pill", l.x + 2, l.y + 1, l.w - 4, l.h - 2, 0.96)
    -- 左区：转速条 + 档位（左留足边距避开九宫格边饰）
    local rpmRatio = max(0, min(1, (ds.rpm or 900) / 5000))
    local rw = l.w * 0.22
    Art.TextPlain(nvg, l.x + 34, l.y + l.h * 0.5, "RPM", 10, PAL.text, 0.9)
    Art.Bar(nvg, l.x + 50, l.y + l.h * 0.5 - 4, max(22, rw - 44), 8, rpmRatio, rpmRatio > 0.72 and PAL.bad or PAL.good)

    local gx = l.x + rw + 24
    AssetLoader.DrawNineSlice(nvg, "cell", gx - 12, l.y + 4, 26, l.h - 8, 1)
    Art.TextPlain(nvg, gx + 1, l.y + l.h * 0.5, tostring(ds.gear or 2), 14, PAL.gold, 1)

    -- 右区：6 个仪表开关状态
    local startX = l.x + l.w * 0.38
    local slotW = (l.w * 0.57) / #DASH_ITEMS
    for i, item in ipairs(DASH_ITEMS) do
        local sx = startX + (i - 1) * slotW
        local on, warn = itemAlert(d, item.id)
        local bgCol = warn and PAL.bad or (on and PAL.good or PAL.textDim)
        local alpha = (warn and (0.6 + 0.4 * sin(t * 14))) or (on and 0.95 or 0.55)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, sx + 2, l.y + 5, slotW - 4, l.h - 10, 6)
        nvgFillColor(nvg, Art.col(bgCol, alpha * 0.28)); nvgFill(nvg)
        nvgStrokeColor(nvg, Art.col(bgCol, alpha)); nvgStrokeWidth(nvg, warn and 2 or 1); nvgStroke(nvg)
        Art.TextPlain(nvg, sx + slotW * 0.5, l.y + l.h * 0.5, item.label, 12, warn and PAL.text or bgCol, min(1, alpha + 0.25))
    end

    -- 仪表类前兆：整条脉动高亮，引导玩家看这里
    if d then
        for _, ap in ipairs(d.activeProblems or {}) do
            local ch = ap.def and ap.def.tell and ap.def.tell.ch
            if not ap.resolved and ap.state == "tell" and ch == "dash" then
                local a = 0.45 + 0.45 * sin(t * 12)
                nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x + 1, l.y + 1, l.w - 2, l.h - 2, 9)
                nvgStrokeColor(nvg, Art.col(PAL.perfect, a)); nvgStrokeWidth(nvg, 2.5); nvgStroke(nvg)
                break
            end
        end
    end
end

---------------------------------------------------------------------------
-- CabinView：车内（7位学员立绘 + 可左右拖拽抢方向盘 + 脚部特写 + 气泡）
---------------------------------------------------------------------------
local CabinView = UI.Widget:Extend("CabinView")
Views.CabinView = CabinView

local cabinOpts = { gaze = -1 }

function CabinView:Init(props)
    props = props or {}
    local dragging = false
    local startX = 0
    props.onPointerDown = function(e)
        if not Game.Driving() then return end
        local l = self:GetAbsoluteLayout()
        if e and e.x and e.x <= l.x + l.w * 0.54 then
            dragging = true
            startX = e.x
        end
    end
    props.onPointerMove = function(e)
        if not dragging or not e or not e.x then return end
        local delta = (e.x - startX) / 56
        Game.SetCoachSteer(delta)
    end
    props.onPointerUp = function()
        if dragging then
            dragging = false
            Game.SetCoachSteer(0)
        end
    end
    props.onPointerLeave = function()
        if dragging then
            dragging = false
            Game.SetCoachSteer(0)
        end
    end
    UI.Widget.Init(self, props)
end

function CabinView:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local st = Game.student
    if not st then return end
    local d = Game.drive
    local t = Game.clock
    local x, y, w, h = l.x, l.y, l.w, l.h
    local slow = max(0, min(1, (1 - Game.timeScale) / (1 - Config.SLOWMO_SCALE)))

    nvgSave(nvg)
    nvgScissor(nvg, x, y, w, h)

    local lw = w * 0.52
    if not AssetLoader.DrawSprite(nvg, "image/cabin/cabin_bg.png", x, y, lw, h, { fit = "cover" }) then
        nvgBeginPath(nvg); nvgRect(nvg, x, y, lw, h)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, Art.rgba(58, 64, 82, 255), Art.rgba(34, 38, 50, 255)))
        nvgFill(nvg)
    end
    -- 右半底层暗面板衬托脚部特写
    nvgBeginPath(nvg); nvgRect(nvg, x + lw, y, w - lw, h)
    nvgFillColor(nvg, Art.rgba(26, 30, 40, 255)); nvgFill(nvg)

    -- 座椅靠背
    local s = min(h * 0.17, lw * 0.16)
    local hx, hy = x + lw * 0.5, y + h * 0.37
    if not AssetLoader.DrawSprite(nvg, "image/cabin/seat_back.png", hx - s * 2.1, hy - s * 1.4, s * 4.2, s * 4.2) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, hx - s * 1.9, hy - s * 1.3, s * 3.8, h, s * 0.8)
        nvgFillColor(nvg, Art.rgba(74, 78, 96, 255)); nvgFill(nvg)
    end

    nvgSave(nvg)
    if slow > 0.01 then
        local z = 1 + 0.14 * slow
        nvgTranslate(nvg, hx, hy); nvgScale(nvg, z, z); nvgTranslate(nvg, -hx, -hy)
    end
    CharArt.StudentPortrait(nvg, st.key, hx, hy, s, st.face, t, cabinOpts)
    local steerAng = d and d.car and ((d.car.steerBias or 0) + (d.car.coachSteer or 0)) or 0
    CharArt.Wheel(nvg, hx, hy + s * 2.25, s, st.face, t, steerAng)

    if d and d.airbag > 0 then
        local k = min(1, (1.3 - d.airbag) * 8)
        local r = s * 1.7 * k
        if not AssetLoader.DrawSprite(nvg, "image/cabin/airbag.png", hx - r * 1.1, hy + s * 0.9 - r * 1.1, r * 2.2, r * 2.2) then
            Art.FillCircle(nvg, hx, hy + s * 0.9, r, Art.rgba(250, 250, 252, 245))
            nvgBeginPath(nvg); nvgCircle(nvg, hx, hy + s * 0.9, r); Art.InkStroke(nvg, 2)
        end
        if k >= 1 then Art.Text(nvg, hx, hy + s * 0.9, "噗！", s * 0.75, PAL.ink, 1, PAL.text) end
    end
    nvgRestore(nvg)

    if slow > 0.01 then
        nvgBeginPath(nvg); nvgRect(nvg, x, y, lw, h)
        nvgFillColor(nvg, Art.rgba(220, 30, 40, 50 * slow)); nvgFill(nvg)
    end

    -- 抢方向盘提示条（当方向偏移时闪烁提示左右拖动）
    if d and d.car and abs(d.car.steerBias or 0) > 0.12 and not Game.exam then
        local a = 0.55 + 0.45 * sin(t * 12)
        AssetLoader.DrawNineSlice(nvg, "pill", x + 10, y + 6, lw - 20, 22, a)
        Art.TextPlain(nvg, x + lw * 0.5, y + 17, "◀ 拖动方向盘纠偏 ▶", 11, PAL.perfect, a)
    end

    -- 技能 / 紧张（内缩避开九宫格边饰）
    local by = y + h - 22
    AssetLoader.DrawNineSlice(nvg, "pill", x + 4, by - 4, lw - 8, 22, 0.92)
    local gw = (lw - 28) / 2
    for i = 0, 1 do
        local gx = x + 14 + i * gw
        local label = i == 0 and "技能" or "紧张"
        local v = i == 0 and st.skill or st.tension
        local c = i == 0 and PAL.good or (st.tension >= 60 and PAL.bad or PAL.warn)
        Art.TextPlain(nvg, gx + 14, by + 7, label, 11, PAL.text, 0.9)
        Art.Bar(nvg, gx + 28, by + 3, max(16, gw - 32), 8, v / 100, c)
    end

    -- 脚部特写
    local fx, fy = x + lw + 4, y + 6
    CharArt.FootCam(nvg, fx, fy, w - lw - 10, h - 12, st, t, Game.footHintT)

    -- 前兆引导：告诉玩家「现在该看哪」，而不是事后才弹「你错了」
    if d then
        local tellAp = nil
        for _, ap in ipairs(d.activeProblems or {}) do
            if not ap.resolved and ap.state == "tell" then tellAp = ap; break end
        end
        if tellAp then
            local TELL_HINT = {
                foot = "看脚！", hand = "看手！", dash = "看仪表！",
                mirror = "看后视镜！", face = "看她的脸！", voice = "听她说！", road = "看路！",
            }
            local ch = tellAp.def and tellAp.def.tell and tellAp.def.tell.ch
            local label = TELL_HINT[ch] or "注意！"
            local pulse = 0.72 + 0.28 * sin(t * 10)
            local bw = 84
            AssetLoader.DrawNineSlice(nvg, "pill", x + 8, y + 26, bw, 20, pulse)
            Art.TextPlain(nvg, x + 8 + bw * 0.5, y + 36, label, 11, PAL.perfect, 1)

            -- 高亮对应观察区
            local hx2, hy2, hw2, hh2
            if ch == "foot" then
                hx2, hy2, hw2, hh2 = fx, fy, w - lw - 10, h - 12
            elseif ch == "face" or ch == "voice" then
                hx2, hy2, hw2, hh2 = x + lw * 0.12, y + h * 0.08, lw * 0.76, h * 0.72
            elseif ch == "hand" then
                hx2, hy2, hw2, hh2 = hx - s * 2.1, hy + s * 1.25, s * 4.2, s * 2.0
            end
            if hx2 then
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, hx2, hy2, hw2, hh2, 8)
                nvgStrokeColor(nvg, Art.col(PAL.perfect, 0.45 + 0.45 * pulse))
                nvgStrokeWidth(nvg, 2.5); nvgStroke(nvg)
            end
        end
    end

    -- 台词气泡
    if st.bubble then
        local fs = 13
        local bw = min(w - 16, Art.TextWidth(st.bubble, fs) + 22)
        local bh = 26
        local bx = min(hx + s * 0.3, x + w - bw - 6)
        local bY = y + 6
        local a = min(1, st.bubbleT * 4)
        Art.Bubble(nvg, bx, bY, bw, bh, hx + s * 0.55, hy - s * 0.65, a)
        Art.TextPlain(nvg, bx + bw / 2, bY + bh / 2, st.bubble, fs, PAL.ink, a)
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- BrakePedal（大副刹）
---------------------------------------------------------------------------
local BrakePedal = UI.Widget:Extend("BrakePedal")
Views.BrakePedal = BrakePedal
Views.brakePointer = nil

function BrakePedal:Init(props)
    props = props or {}
    props.onPointerDown = function(e)
        Views.brakePointer = e and e.pointerId or 0
        Game.SetBrakeTouch(true)
    end
    props.onPointerUp = function()
        Views.brakePointer = nil
        Game.SetBrakeTouch(false)
    end
    props.onPointerLeave = function()
        Views.brakePointer = nil
        Game.SetBrakeTouch(false)
    end
    UI.Widget.Init(self, props)
end

function BrakePedal:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local press = Game.brakeTouch and 1 or (Game.brakeHeld and 1 or 0)
    local pulse = (Game.drive and Game.drive.slowmo and not Game.exam and Game.state == "drive") and 1 or 0
    Art.BrakePedal(nvg, l.x, l.y, l.w, l.h, press, Game.exam and Game.state == "drive", pulse, Game.clock)
end

---------------------------------------------------------------------------
-- 通用小控件：Icon / BPBar / SkillBar / Portrait / CarPreview / ResultArt
---------------------------------------------------------------------------
local Icon = UI.Widget:Extend("Icon")
Views.Icon = Icon

function Icon:Init(props)
    props = props or {}
    if props.size then
        props.width = props.width or props.size
        props.height = props.height or props.size
    end
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function Icon:Render(nvg)
    local l = self:GetAbsoluteLayout()
    Art.DrawIcon(nvg, self.props.kind, l.x + l.w / 2, l.y + l.h / 2, min(l.w, l.h) / 2 * 0.92, self.props.alpha or 1)
end

local BPBar = UI.Widget:Extend("BPBar")
Views.BPBar = BPBar

function BPBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function BPBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    local k = (Game.bp - Config.BP_MIN) / (Config.BP_MAX - Config.BP_MIN)
    Art.Bar(nvg, l.x, l.y, l.w, l.h, k, Art.BPColor(Game.bp))
    if Game.bp >= Config.BP_MAX - 25 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x - 2, l.y - 2, l.w + 4, l.h + 4, l.h)
        nvgStrokeColor(nvg, Art.col(PAL.bad, 0.5 + 0.5 * sin(Game.clock * 12))); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    end
end

local SkillBar = UI.Widget:Extend("SkillBar")
Views.SkillBar = SkillBar

function SkillBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function SkillBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    local st = Game.student
    if not st then return end
    Art.Bar(nvg, l.x, l.y, l.w, l.h, st.skill / 100, PAL.good)
    local k0 = (Game.skillBefore or 0) / 100
    if k0 > 0.01 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, max(l.h, l.w * k0), l.h, l.h / 2)
        nvgFillColor(nvg, Art.rgba(255, 255, 255, 90)); nvgFill(nvg)
    end
end

local Portrait = UI.Widget:Extend("Portrait")
Views.Portrait = Portrait
local portraitOpts = { gaze = 0 }

function Portrait:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

local function drawPortrait(nvg, l, studentKey, face, t, locked)
    local s = min(l.h / 4.4, l.w / 4.2)
    local cx, cy = l.x + l.w / 2, l.y + l.h * 0.42
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)
    nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x + 2, l.y + 2, l.w - 4, l.h - 4, 10)
    local c1 = locked and Art.rgba(60, 66, 84, 255) or Art.rgba(255, 236, 190, 255)
    local c2 = locked and Art.rgba(38, 42, 54, 255) or Art.rgba(246, 190, 110, 255)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, s * 0.5, s * 3.0, c1, c2))
    nvgFill(nvg)
    CharArt.StudentPortrait(nvg, studentKey, cx, cy, s, face, t, { gaze = 0, alpha = locked and 0.45 or 1 })
    if locked then
        Art.DrawIcon(nvg, "lock", cx, l.y + l.h * 0.55, min(l.w, l.h) * 0.2, 0.95)
    end
    nvgRestore(nvg)
end

function Portrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local sKey = self.props.studentKey or (Game.student and Game.student.key) or "auntie"
    drawPortrait(nvg, l, sKey, self.props.face or "hum", Game.clock, self.props.locked)
end

local CarPreview = UI.Widget:Extend("CarPreview")
Views.CarPreview = CarPreview

function CarPreview:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function CarPreview:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)
    AssetLoader.DrawSprite(nvg, "image/bg/sky_strip.png", l.x, l.y, l.w, l.h * 0.68, { fit = "cover", radius = 10 })
    nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y + l.h * 0.65, l.w, l.h * 0.35)
    nvgFillColor(nvg, Art.col(PAL.asphalt)); nvgFill(nvg)
    if not AssetLoader.DrawSprite(nvg, "image/car/coach_car.png", l.x + l.w * 0.16, l.y + l.h * 0.16, l.w * 0.68, l.h * 0.80) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x + l.w * 0.25, l.y + l.h * 0.35, l.w * 0.5, l.h * 0.45, 8)
        nvgFillColor(nvg, Art.col(PAL.carWhite)); nvgFill(nvg); Art.InkStroke(nvg, 2)
    end
    nvgRestore(nvg)
end

local ResultArt = UI.Widget:Extend("ResultArt")
Views.ResultArt = ResultArt

function ResultArt:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function ResultArt:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local mode, t = self.props.mode or "pass", Game.clock
    local sKey = self.props.studentKey or (Game.student and Game.student.key) or "auntie"
    if mode == "pass" then
        nvgSave(nvg)
        nvgScissor(nvg, l.x, l.y, l.w, l.h)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 14)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, l.x + l.w / 2, l.y + l.h / 2, 10, l.h * 0.8, Art.rgba(255, 236, 170, 255), Art.rgba(240, 180, 90, 255)))
        nvgFill(nvg)
        for i = 0, 11 do
            local a = t * 0.3 + i * math.pi / 6
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, l.x + l.w / 2, l.y + l.h / 2)
            nvgLineTo(nvg, l.x + l.w / 2 + math.cos(a) * l.w, l.y + l.h / 2 + math.sin(a) * l.w)
            nvgLineTo(nvg, l.x + l.w / 2 + math.cos(a + 0.18) * l.w, l.y + l.h / 2 + math.sin(a + 0.18) * l.w)
            nvgClosePath(nvg)
            nvgFillColor(nvg, Art.rgba(255, 255, 255, 50)); nvgFill(nvg)
        end
        Art.Pennant(nvg, l.x + l.w / 2, l.y + l.h * 0.03, l.h * 0.94, t)
        nvgRestore(nvg)
    elseif mode == "fail" then
        drawPortrait(nvg, l, sKey, "cry", t, false)
        nvgSave(nvg)
        nvgTranslate(nvg, l.x + l.w * 0.76, l.y + l.h * 0.76); nvgRotate(nvg, -0.25)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, -44, -20, 88, 40, 6)
        nvgStrokeColor(nvg, Art.col(PAL.bad)); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
        Art.TextPlain(nvg, 0, 0, "挂科", 22, PAL.bad, 1)
        nvgRestore(nvg)
    else
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 14)
        nvgFillColor(nvg, Art.rgba(60, 30, 40, 255)); nvgFill(nvg)
        local r = min(l.w, l.h) * 0.32
        local k = 1 + 0.06 * sin(t * 14)
        Art.DrawIcon(nvg, "bp", l.x + l.w / 2, l.y + l.h * 0.44, r * k)
        Art.Text(nvg, l.x + l.w / 2, l.y + l.h * 0.85, "200", 28, PAL.bad, 1)
    end
end

return Views
