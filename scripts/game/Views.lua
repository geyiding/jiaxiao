-- Views.lua
-- 自定义 UI 控件：由 Yoga 负责摆位，Render(nvg) 里程序化绘制。
--   RoadView    上半屏路况（2.5D）
--   CabinView   车内：学员半身像 + 脚部特写 + 技能/紧张
--   BrakePedal  副刹（按住生效）
--   Icon / Portrait / ResultArt / BPBar / SkillBar
-- 控件只「读」Game 的状态并绘制：不在 Render 里改数据、不建控件、不在每帧拼字符串。

local UI = require("urhox-libs/UI")
local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")
local RoadArt = require("game/RoadArt")
local Game = require("game/Game")

local Views = {}
local PAL = Config.PAL
local min, max, sin = math.min, math.max, math.sin

function Views.Init()
    Art.FONT = UI.Theme.FontFace("sans", "normal")
    Art.FONT_BOLD = UI.Theme.FontFace("sans", "bold")
    print("[Views] fonts:", tostring(Art.FONT), tostring(Art.FONT_BOLD))
end

---------------------------------------------------------------------------
-- RoadView
---------------------------------------------------------------------------
local RoadView = UI.Widget:Extend("RoadView")
Views.RoadView = RoadView

local roadOpts = { slow = 0, exam = false, slowHint = 0, tagText = nil }
local tagCache = {}
local EXAM_TAG = "考试中 · 只能看"

local function lessonTag(lesson, idx, total)
    local key = lesson * 100 + idx * 10 + total
    local s = tagCache[key]
    if not s then
        s = "第" .. lesson .. "节 · 考点" .. idx .. "/" .. total      -- 只在第一次出现时拼接
        tagCache[key] = s
    end
    return s
end
Views.LessonTag = lessonTag

function RoadView:Init(props)
    props = props or {}
    props.pointerEvents = "none"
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
        roadOpts.tagText = EXAM_TAG
    elseif d then
        local idx = d.cur and d.cur.idx or max(1, d.nextIdx - 1)
        roadOpts.tagText = lessonTag(Game.lesson, idx, #d.plan)
    else
        roadOpts.tagText = nil
    end
    RoadArt.Draw(nvg, l, d, Game.clock, roadOpts)
end

---------------------------------------------------------------------------
-- CabinView
---------------------------------------------------------------------------
local CabinView = UI.Widget:Extend("CabinView")
Views.CabinView = CabinView

local auntieOpts = { gaze = -1 }

function CabinView:Init(props)
    props = props or {}
    props.pointerEvents = "none"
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
    -- 车内底色 + 挡风玻璃一角 + 仪表台
    nvgBeginPath(nvg); nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, Art.rgba(58, 64, 82, 255), Art.rgba(34, 38, 50, 255)))
    nvgFill(nvg)
    local lw = w * 0.52
    nvgBeginPath(nvg); nvgRect(nvg, x, y, lw, h * 0.16)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h * 0.16, Art.col(PAL.skyTop), Art.col(PAL.skyLow)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y + h * 0.16); nvgBezierTo(nvg, x + lw * 0.3, y + h * 0.1, x + lw * 0.7, y + h * 0.1, x + lw, y + h * 0.18)
    nvgLineTo(nvg, x + lw, y + h * 0.24); nvgLineTo(nvg, x, y + h * 0.24); nvgClosePath(nvg)
    nvgFillColor(nvg, Art.rgba(30, 32, 42, 255)); nvgFill(nvg)
    -- 座椅靠背
    local s = min(h * 0.17, lw * 0.16)
    local hx, hy = x + lw * 0.5, y + h * 0.37
    nvgBeginPath(nvg); nvgRoundedRect(nvg, hx - s * 1.9, hy - s * 1.3, s * 3.8, h, s * 0.8)
    nvgFillColor(nvg, Art.rgba(74, 78, 96, 255)); nvgFill(nvg)

    -- 子弹时间：特写推近
    nvgSave(nvg)
    if slow > 0.01 then
        local z = 1 + 0.14 * slow
        nvgTranslate(nvg, hx, hy); nvgScale(nvg, z, z); nvgTranslate(nvg, -hx, -hy)
    end
    CharArt.Auntie(nvg, hx, hy, s, st.face, t, auntieOpts)
    CharArt.Wheel(nvg, hx, hy + s * 2.25, s, st.face, t)
    if d and d.airbag > 0 then                    -- 撞车：气囊糊脸
        local k = min(1, (1.3 - d.airbag) * 8)
        local r = s * 1.7 * k
        Art.FillCircle(nvg, hx, hy + s * 0.9, r, Art.rgba(250, 250, 252, 245))
        nvgBeginPath(nvg); nvgCircle(nvg, hx, hy + s * 0.9, r); Art.InkStroke(nvg, 2)
        nvgBeginPath(nvg); nvgArc(nvg, hx - r * 0.2, hy + s * 0.7, r * 0.5, 3.6, 5.2, NVG_CW)
        nvgStrokeColor(nvg, Art.rgba(200, 200, 210, 255)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
        if k >= 1 then Art.Text(nvg, hx, hy + s * 0.9, "噗！", s * 0.8, PAL.ink, 1, PAL.text) end
    end
    nvgRestore(nvg)
    if slow > 0.01 then
        nvgBeginPath(nvg); nvgRect(nvg, x, y, lw, h)
        nvgFillColor(nvg, Art.rgba(220, 30, 40, 50 * slow)); nvgFill(nvg)
    end

    -- 技能 / 紧张
    local by = y + h - 22
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + 6, by - 4, lw - 12, 20, 10)
    nvgFillColor(nvg, Art.rgba(16, 18, 26, 200)); nvgFill(nvg)
    local gw = (lw - 12) / 2
    for i = 0, 1 do
        local gx = x + 6 + i * gw
        local label = i == 0 and "技能" or "紧张"
        local v = i == 0 and st.skill or st.tension
        local c = i == 0 and PAL.good or (st.tension >= 60 and PAL.bad or PAL.warn)
        Art.TextPlain(nvg, gx + 18, by + 6, label, 12, PAL.textDim, 1)
        Art.Bar(nvg, gx + 34, by + 2, gw - 42, 8, v / 100, c)
    end

    -- 脚部特写
    local fx, fy = x + lw + 4, y + 8
    CharArt.FootCam(nvg, fx, fy, w - lw - 12, h - 16, st, t, Game.footHintT)

    -- 台词气泡（最后画，可以盖住脚部特写）
    if st.bubble then
        local fs = 14
        local bw = Art.TextWidth(st.bubble, fs) + 22
        local bh = 28
        local bx = min(hx + s * 0.4, x + w - bw - 6)
        local bY = y + 6
        local a = min(1, st.bubbleT * 4)
        Art.Bubble(nvg, bx, bY, bw, bh, hx + s * 0.65, hy - s * 0.75, a)
        Art.TextPlain(nvg, bx + bw / 2, bY + bh / 2, st.bubble, fs, PAL.ink, a)
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- BrakePedal：按住生效。触摸按下记 pointerId，全局抬起时按 id 松开（防多指误松）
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
-- 小控件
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
    if Game.bp >= Config.BP_MAX - 25 then         -- 快爆了：闪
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
    -- 底：本节之前的技能（浅），上：现在（绿）
    Art.Bar(nvg, l.x, l.y, l.w, l.h, st.skill / 100, PAL.good)
    local k0 = (Game.skillBefore or 0) / 100
    if k0 > 0.01 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, max(l.h, l.w * k0), l.h, l.h / 2)
        nvgFillColor(nvg, Art.rgba(255, 255, 255, 90)); nvgFill(nvg)
    end
end

--- 王阿姨大立绘（学员卡 / 结算）
local Portrait = UI.Widget:Extend("Portrait")
Views.Portrait = Portrait
local portraitOpts = { gaze = 0 }

function Portrait:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

local function drawPortrait(nvg, l, face, t)
    local s = min(l.h / 5.0, l.w / 4.6)
    local cx, cy = l.x + l.w / 2, l.y + s * 1.55
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)
    nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 14)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, s * 0.5, s * 3.2, Art.rgba(255, 236, 190, 255), Art.rgba(250, 196, 120, 255)))
    nvgFill(nvg)
    CharArt.Auntie(nvg, cx, cy, s, face, t, portraitOpts)
    nvgRestore(nvg)
end

function Portrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    drawPortrait(nvg, l, self.props.face or "hum", Game.clock)
end

--- 结算大图：pass = 锦旗，fail = 王阿姨哭，faint = 血压爆表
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
    if mode == "pass" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 14)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, l.x + l.w / 2, l.y + l.h / 2, 10, l.h * 0.8, Art.rgba(255, 236, 170, 255), Art.rgba(240, 180, 90, 255)))
        nvgFill(nvg)
        for i = 0, 11 do                       -- 放射光
            local a = t * 0.3 + i * math.pi / 6
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, l.x + l.w / 2, l.y + l.h / 2)
            nvgLineTo(nvg, l.x + l.w / 2 + math.cos(a) * l.w, l.y + l.h / 2 + math.sin(a) * l.w)
            nvgLineTo(nvg, l.x + l.w / 2 + math.cos(a + 0.18) * l.w, l.y + l.h / 2 + math.sin(a + 0.18) * l.w)
            nvgClosePath(nvg)
            nvgFillColor(nvg, Art.rgba(255, 255, 255, 50)); nvgFill(nvg)
        end
        Art.Pennant(nvg, l.x + l.w / 2, l.y + l.h * 0.03, l.h * 0.94, t)
    elseif mode == "fail" then
        drawPortrait(nvg, l, "cry", t)
        nvgSave(nvg)
        nvgTranslate(nvg, l.x + l.w * 0.78, l.y + l.h * 0.78); nvgRotate(nvg, -0.25)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, -44, -20, 88, 40, 6)
        nvgStrokeColor(nvg, Art.col(PAL.bad)); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
        Art.TextPlain(nvg, 0, 0, "挂科", 24, PAL.bad, 1)
        nvgRestore(nvg)
    else -- faint
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 14)
        nvgFillColor(nvg, Art.rgba(60, 30, 40, 255)); nvgFill(nvg)
        local r = min(l.w, l.h) * 0.32
        local k = 1 + 0.06 * sin(t * 14)
        Art.DrawIcon(nvg, "bp", l.x + l.w / 2, l.y + l.h * 0.46, r * k)
        Art.Text(nvg, l.x + l.w / 2, l.y + l.h * 0.86, "200", 30, PAL.bad, 1)
    end
end

return Views
