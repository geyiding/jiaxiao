-- NavStrip.lua
-- 导航条：路况区顶部的路线导航横条。
--   左：下一考点图标 + 名称 + 距离
--   中：前方 80m 路线形状（真实曲率投影，车头朝上，转弯一眼可见）
--   右：当前路段类型 + 操作提示
-- 玩家靠它建立「接下来要做什么」的预期，而不是靠台词猜。

local UI = require("urhox-libs/UI")
local Config = require("game/Config")
local Art = require("game/Art")
local AssetLoader = require("game/AssetLoader")
local Game = require("game/Game")

local NavStrip = UI.Widget:Extend("NavStrip")

local PAL = Config.PAL
local sin, cos, min, max, floor = math.sin, math.cos, math.min, math.max, math.floor

local EVENT_INFO = {
    start        = { label = "起步",   icon = "flag" },
    line         = { label = "停车线", icon = "cone" },
    goose        = { label = "注意",   icon = "warn" },
    intersection = { label = "路口",   icon = "light" },
    crosswalk    = { label = "人行道", icon = "ped" },
    turn         = { label = "转弯",   icon = "turnR" },
    turn_left    = { label = "左转",   icon = "turnL" },
    turn_right   = { label = "右转",   icon = "turnR" },
    park         = { label = "靠边",   icon = "P" },
    park_exit    = { label = "终点",   icon = "stop" },
    shift        = { label = "减速",   icon = "slow" },
    bus_stop     = { label = "公交站", icon = "bus" },
    lane_change  = { label = "变道",   icon = "lane" },
    night_road   = { label = "夜路",   icon = "light" },
    reverse_bay  = { label = "倒库",   icon = "P" },
    parallel     = { label = "侧方",   icon = "P" },
    slope        = { label = "坡道",   icon = "slow" },
    scurve       = { label = "S弯",    icon = "turnR" },
    turn_s       = { label = "S弯",    icon = "turnR" },
}

local AHEAD = 80

local function drawGlyph(nvg, kind, cx, cy, r)
    local info = EVENT_INFO[kind] or EVENT_INFO.line
    local ic = info.icon
    local sw = max(1, r * 0.16)
    if ic == "cone" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.72, cy + r * 0.82)
        nvgLineTo(nvg, cx - r * 0.18, cy - r * 0.82)
        nvgLineTo(nvg, cx + r * 0.18, cy - r * 0.82)
        nvgLineTo(nvg, cx + r * 0.72, cy + r * 0.82)
        nvgClosePath(nvg)
        nvgFillColor(nvg, Art.col(PAL.cone)); nvgFill(nvg); Art.InkStroke(nvg, sw)
        nvgBeginPath(nvg); nvgRect(nvg, cx - r * 0.4, cy - r * 0.1, r * 0.8, r * 0.26)
        nvgFillColor(nvg, Art.col(PAL.text)); nvgFill(nvg)
    elseif ic == "light" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.55, cy - r, r * 1.1, r * 2, r * 0.35)
        nvgFillColor(nvg, Art.col({ 34, 38, 48, 255 })); nvgFill(nvg); Art.InkStroke(nvg, sw)
        local d = Game.drive
        local sig = d and d.env and d.env.signal or "green"
        Art.FillCircle(nvg, cx, cy - r * 0.55, r * 0.22, Art.col(PAL.bad, sig == "red" and 1 or 0.22))
        Art.FillCircle(nvg, cx, cy, r * 0.22, Art.col(PAL.warn, sig == "yellow" and 1 or 0.22))
        Art.FillCircle(nvg, cx, cy + r * 0.55, r * 0.22, Art.col(PAL.good, sig == "green" and 1 or 0.22))
    elseif ic == "ped" then
        Art.FillCircle(nvg, cx, cy - r * 0.6, r * 0.3, Art.col(PAL.skin))
        Art.InkStroke(nvg, sw * 0.8)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.3, cy - r * 0.26, r * 0.6, r * 0.72, r * 0.22)
        nvgFillColor(nvg, Art.col({ 214, 64, 74, 255 })); nvgFill(nvg); Art.InkStroke(nvg, sw * 0.85)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.2, cy + r * 0.44); nvgLineTo(nvg, cx - r * 0.34, cy + r * 0.95)
        nvgMoveTo(nvg, cx + r * 0.2, cy + r * 0.44); nvgLineTo(nvg, cx + r * 0.34, cy + r * 0.95)
        nvgStrokeColor(nvg, Art.col(PAL.ink)); nvgStrokeWidth(nvg, sw); nvgStroke(nvg)
    elseif ic == "turnL" or ic == "turnR" then
        nvgSave(nvg)
        nvgTranslate(nvg, cx, cy)
        if ic == "turnL" then nvgScale(nvg, -1, 1) end
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, -r * 0.42, r * 0.85); nvgLineTo(nvg, -r * 0.42, -r * 0.05)
        nvgQuadTo(nvg, -r * 0.42, -r * 0.5, r * 0.05, -r * 0.5); nvgLineTo(nvg, r * 0.5, -r * 0.5)
        nvgStrokeColor(nvg, Art.col(PAL.gold)); nvgStrokeWidth(nvg, max(1.6, r * 0.3)); nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, r * 0.95, -r * 0.5); nvgLineTo(nvg, r * 0.32, -r * 0.92)
        nvgLineTo(nvg, r * 0.32, -r * 0.08); nvgClosePath(nvg)
        nvgFillColor(nvg, Art.col(PAL.gold)); nvgFill(nvg)
        nvgRestore(nvg)
    elseif ic == "P" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.82, cy - r * 0.82, r * 1.64, r * 1.64, r * 0.28)
        nvgFillColor(nvg, Art.col(PAL.good)); nvgFill(nvg); Art.InkStroke(nvg, sw)
        Art.TextPlain(nvg, cx, cy, "P", r * 1.15, PAL.text, 1)
    elseif ic == "stop" then
        Art.FillCircle(nvg, cx, cy, r * 0.85, Art.col(PAL.bad)); Art.InkStroke(nvg, sw)
        Art.TextPlain(nvg, cx, cy, "停", r * 0.9, PAL.text, 1)
    elseif ic == "slow" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - r * 0.88); nvgLineTo(nvg, cx + r * 0.88, cy + r * 0.72)
        nvgLineTo(nvg, cx - r * 0.88, cy + r * 0.72); nvgClosePath(nvg)
        nvgFillColor(nvg, Art.col(PAL.warn)); nvgFill(nvg); Art.InkStroke(nvg, sw)
        Art.TextPlain(nvg, cx, cy + r * 0.16, "!", r * 0.95, PAL.ink, 1)
    elseif ic == "bus" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.8, cy - r * 0.68, r * 1.6, r * 1.36, r * 0.22)
        nvgFillColor(nvg, Art.col({ 74, 152, 226, 255 })); nvgFill(nvg); Art.InkStroke(nvg, sw)
        nvgBeginPath(nvg); nvgRect(nvg, cx - r * 0.62, cy - r * 0.48, r * 1.24, r * 0.42)
        nvgFillColor(nvg, Art.rgba(196, 228, 252, 215)); nvgFill(nvg)
    elseif ic == "lane" then
        nvgStrokeColor(nvg, Art.col(PAL.lineWhite, 0.8)); nvgStrokeWidth(nvg, sw)
        for i = -1, 1, 2 do
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx + i * r * 0.62, cy - r * 0.9); nvgLineTo(nvg, cx + i * r * 0.62, cy + r * 0.9)
            nvgStroke(nvg)
        end
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - r * 0.42, cy); nvgLineTo(nvg, cx + r * 0.42, cy)
        nvgStrokeColor(nvg, Art.col(PAL.gold)); nvgStrokeWidth(nvg, max(1.5, r * 0.28)); nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + r * 0.85, cy); nvgLineTo(nvg, cx + r * 0.34, cy - r * 0.36)
        nvgLineTo(nvg, cx + r * 0.34, cy + r * 0.36); nvgClosePath(nvg)
        nvgFillColor(nvg, Art.col(PAL.gold)); nvgFill(nvg)
    else -- flag / warn
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - r * 0.9); nvgLineTo(nvg, cx + r * 0.95, cy + r * 0.75)
        nvgLineTo(nvg, cx - r * 0.95, cy + r * 0.75); nvgClosePath(nvg)
        nvgFillColor(nvg, Art.col(PAL.perfect)); nvgFill(nvg); Art.InkStroke(nvg, sw)
        Art.TextPlain(nvg, cx, cy + r * 0.14, "!", r * 1.05, PAL.ink, 1)
    end
end
NavStrip.DrawGlyph = drawGlyph

function NavStrip:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function NavStrip:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local d = Game.drive
    if not d or not d.route then return end
    -- 科目二是正俯视场地，路线导航没有意义
    if d.subject2 and d.subject2.active then return end
    local rt = d.route
    local s = d.car.s
    local x, y, w, h = l.x, l.y, l.w, l.h
    local t = Game.clock

    AssetLoader.DrawNineSlice(nvg, "pill", x, y, w, h, 0.92)

    -- 左：下一考点
    local cur = d.cur
    local kind = cur and cur.kind or nil
    local info = EVENT_INFO[kind or ""] or EVENT_INFO.line
    local nx = x + 14
    drawGlyph(nvg, kind or "park_exit", nx, y + h * 0.5, 11)
    Art.TextPlain(nvg, nx + 24, y + h * 0.30, cur and info.label or "全程完成", 11, PAL.gold, 1)
    local remain = cur and max(0, cur.s - s) or 0
    Art.TextPlain(nvg, nx + 24, y + h * 0.72, cur and (floor(remain) .. " 米") or "--", 12, PAL.text, 1)

    -- 中：路线形状
    local mx0 = x + w * 0.27
    local mx1 = x + w * 0.66
    local mcx = (mx0 + mx1) * 0.5
    local baseY = y + h - 9
    local topY = y + 7
    local KZ = (baseY - topY) / AHEAD
    local KX = KZ * 3.2

    local px, pz, ph0 = rt:Sample(s)
    local c0, s0 = cos(ph0), sin(ph0)
    local function proj(as)
        local qx, qz = rt:Sample(as)
        local dx, dz = qx - px, qz - pz
        return mcx + (dx * c0 - dz * s0) * KX, baseY - (dx * s0 + dz * c0) * KZ
    end

    nvgSave(nvg)
    nvgScissor(nvg, mx0 - 2, y + 2, (mx1 - mx0) + 4, h - 4)

    -- 走过的路
    nvgBeginPath(nvg)
    for i = 0, 12 do
        local sx2, sy2 = proj(s - i / 12 * 24)
        if i == 0 then nvgMoveTo(nvg, sx2, sy2) else nvgLineTo(nvg, sx2, sy2) end
    end
    nvgStrokeColor(nvg, Art.col(PAL.panelDark, 0.85)); nvgStrokeWidth(nvg, 8); nvgStroke(nvg)

    -- 前方路线
    local N = 56
    nvgBeginPath(nvg)
    for i = 0, N do
        local sx2, sy2 = proj(s + i / N * AHEAD)
        if i == 0 then nvgMoveTo(nvg, sx2, sy2) else nvgLineTo(nvg, sx2, sy2) end
    end
    nvgStrokeColor(nvg, Art.col(PAL.panelDark, 0.95)); nvgStrokeWidth(nvg, 9); nvgStroke(nvg)
    nvgStrokeColor(nvg, Art.col(PAL.textDim, 0.7)); nvgStrokeWidth(nvg, 1.6); nvgStroke(nvg)

    -- 考点标记
    local marks = rt.marks
    for i = 1, #marks do
        local mk = marks[i]
        local aheadM = mk.s - s
        if aheadM > -6 and aheadM <= AHEAD then
            local mxp, myp = proj(mk.s)
            local isNext = cur and (mk.idx == cur.idx or mk.s == cur.s)
            if aheadM < 0 then
                Art.FillCircle(nvg, mxp, myp, 3.4, Art.col(PAL.grey, 0.45))
            else
                local r = isNext and 9 or 6
                if isNext then
                    local pulse = 0.5 + 0.5 * sin(t * 6)
                    nvgBeginPath(nvg); nvgCircle(nvg, mxp, myp, r + 4)
                    nvgFillColor(nvg, Art.col(PAL.perfect, 0.18 + 0.22 * pulse)); nvgFill(nvg)
                    nvgStrokeColor(nvg, Art.col(PAL.perfect, 0.55 + 0.45 * pulse)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
                end
                drawGlyph(nvg, mk.kind, mxp, myp, r)
            end
        end
    end

    -- 车
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, mcx, baseY - 8); nvgLineTo(nvg, mcx - 6.5, baseY + 3); nvgLineTo(nvg, mcx + 6.5, baseY + 3)
    nvgClosePath(nvg)
    nvgFillColor(nvg, Art.col(PAL.carWhite)); nvgFill(nvg)
    nvgStrokeColor(nvg, Art.col(PAL.ink)); nvgStrokeWidth(nvg, 1.6); nvgStroke(nvg)
    nvgRestore(nvg)

    -- 右：路段提示
    local seg = rt:SegmentAt(s + 6) or rt:SegmentAt(s)
    local rx0 = mx1 + 6
    local rw = x + w - rx0 - 8
    if rw > 34 and seg then
        local segLabel, segHint, hintCol
        if seg.geo == "arc" then
            segLabel = seg.dir > 0 and "右转弯" or "左转弯"
            segHint = "提前减速"
            hintCol = PAL.warn
        elseif seg.geo == "scurve" then
            segLabel = "S 弯"
            segHint = "控速打方向"
            hintCol = PAL.warn
        elseif seg.geo == "crossing" then
            segLabel = seg.kind == "crosswalk" and "人行横道" or "交叉路口"
            if d.env.signal == "red" then
                segHint, hintCol = "红灯 停车等待", PAL.bad
            elseif d.env.signal == "yellow" then
                segHint, hintCol = "黄灯 别抢", PAL.warn
            else
                segHint, hintCol = "绿灯 注意瞭望", PAL.good
            end
        else
            segLabel = "直路"
            if d.env.weather == "night" then
                segHint, hintCol = "夜间 用近光", PAL.textDim
            else
                segHint, hintCol = "保持车速", PAL.textDim
            end
        end
        Art.TextPlain(nvg, rx0 + rw * 0.5, y + h * 0.30, segLabel, 11, PAL.text, 1)
        Art.TextPlain(nvg, rx0 + rw * 0.5, y + h * 0.72, segHint, 10, hintCol, 1)
    end
end

return NavStrip
