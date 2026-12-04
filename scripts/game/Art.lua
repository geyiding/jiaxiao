-- Art.lua
-- 美术基础：颜色工具、描边文字、图标（PNG 优先 + NanoVG 兜底）、锦旗、副刹踏板。

local Config = require("game/Config")
local AssetLoader = require("game/AssetLoader")

local Art = {}
Art.STRICT = false
Art.FONT = "sans"
Art.FONT_BOLD = "sans"

local floor, sin, cos, pi, min, max = math.floor, math.sin, math.cos, math.pi, math.min, math.max
local PAL = Config.PAL
local FALLBACK = { 255, 0, 255, 255 }

local ICON_SPRITES = {
    bp        = "image/icon/icon_bp.png",
    tea       = "image/icon/icon_tea.png",
    yell      = "image/icon/icon_yell.png",
    calm      = "image/icon/icon_calm.png",
    perfect   = "image/icon/icon_perfect.png",
    self      = "image/icon/icon_self.png",
    grab      = "image/icon/icon_grab.png",
    crash     = "image/icon/icon_crash.png",
    flag      = "image/icon/icon_flag.png",
    lock      = "image/icon/icon_lock.png",
    handbrake = "image/icon/icon_handbrake.png",
    point     = "image/icon/icon_point.png",
    doit      = "image/icon/icon_doit.png",
    gear      = "image/icon/icon_gear.png",
}

local function clamp255(v)
    v = floor(v + 0.5)
    if v < 0 then return 0 elseif v > 255 then return 255 end
    return v
end
Art.clamp255 = clamp255

local function col(c, a, k)
    if c == nil then
        if Art.STRICT then error("Art.col: color is nil", 2) end
        c = FALLBACK
    end
    k = k or 1
    return nvgRGBA(clamp255(c[1] * k), clamp255(c[2] * k), clamp255(c[3] * k), clamp255((c[4] or 255) * (a or 1)))
end
Art.col = col

local function mixWhite(c, t, a)
    if c == nil then
        if Art.STRICT then error("Art.mixWhite: color is nil", 2) end
        c = FALLBACK
    end
    return nvgRGBA(clamp255(c[1] + (255 - c[1]) * t), clamp255(c[2] + (255 - c[2]) * t),
        clamp255(c[3] + (255 - c[3]) * t), clamp255((c[4] or 255) * (a or 1)))
end
Art.mixWhite = mixWhite

function Art.rgba(r, g, b, a) return nvgRGBA(clamp255(r), clamp255(g), clamp255(b), clamp255(a)) end

local function fillCircle(nvg, x, y, r, c)
    nvgBeginPath(nvg); nvgCircle(nvg, x, y, r); nvgFillColor(nvg, c); nvgFill(nvg)
end
Art.FillCircle = fillCircle

local function inkStroke(nvg, w, a)
    nvgStrokeColor(nvg, col(PAL.ink, a or 1)); nvgStrokeWidth(nvg, w); nvgStroke(nvg)
end
Art.InkStroke = inkStroke

function Art.SoftShadow(nvg, x, y, rx, ry, a)
    nvgBeginPath(nvg)
    nvgEllipse(nvg, x, y, rx, ry)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, x, y, rx * 0.3, rx, nvgRGBA(0, 0, 0, clamp255(120 * a)), nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)
end

local function starPath(nvg, cx, cy, r, inner)
    nvgBeginPath(nvg)
    for i = 0, 9 do
        local a = -pi / 2 + i * pi / 5
        local rr = (i % 2 == 0) and r or r * (inner or 0.45)
        local x, y = cx + cos(a) * rr, cy + sin(a) * rr
        if i == 0 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgClosePath(nvg)
end
Art.StarPath = starPath

---------------------------------------------------------------------------
-- 文本
---------------------------------------------------------------------------
function Art.Text(nvg, x, y, text, size, c, a, strokeC, align)
    a = a or 1
    nvgFontFace(nvg, Art.FONT_BOLD)
    nvgFontSize(nvg, size)
    nvgTextAlign(nvg, align or (NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE))
    local o = max(1, size * 0.08)
    nvgFillColor(nvg, col(strokeC or PAL.ink, a))
    nvgText(nvg, x - o, y, text); nvgText(nvg, x + o, y, text)
    nvgText(nvg, x, y - o, text); nvgText(nvg, x, y + o + o * 0.6, text)
    nvgFillColor(nvg, col(c, a))
    nvgText(nvg, x, y, text)
end

function Art.TextPlain(nvg, x, y, text, size, c, a, align, bold)
    nvgFontFace(nvg, bold == false and Art.FONT or Art.FONT_BOLD)
    nvgFontSize(nvg, size)
    nvgTextAlign(nvg, align or (NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE))
    nvgFillColor(nvg, col(c, a or 1))
    nvgText(nvg, x, y, text)
end

function Art.TextWidth(text, size)
    local w = 0
    for _, cp in utf8.codes(text) do
        w = w + (cp < 128 and size * 0.55 or size)
    end
    return w
end

function Art.Bubble(nvg, x, y, w, h, tailX, tailY, a)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, h * 0.45)
    nvgMoveTo(nvg, tailX, tailY)
    local bx = min(max(tailX, x + h * 0.6), x + w - h * 0.6)
    nvgLineTo(nvg, bx - h * 0.22, y + h - 1)
    nvgLineTo(nvg, bx + h * 0.22, y + h - 1)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col(PAL.text, a)); nvgFill(nvg)
    inkStroke(nvg, 2, a)
end

function Art.Bar(nvg, x, y, w, h, ratio, c, a)
    a = a or 1
    local r = h / 2
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, Art.rgba(18, 20, 28, 200 * a)); nvgFill(nvg)
    local fw = max(0, min(1, ratio)) * w
    if fw > 1 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, max(h, fw), h, r)
        nvgFillColor(nvg, col(c, a)); nvgFill(nvg)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x + 2, y + 1.5, max(0, fw - 4), h * 0.35, r)
        nvgFillColor(nvg, mixWhite(c, 0.45, 0.5 * a)); nvgFill(nvg)
    end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, r); inkStroke(nvg, 1.5, a)
end

function Art.BPColor(bp)
    if bp >= Config.BP_MAX - 25 then return PAL.bad end
    if bp >= 150 then return PAL.warn end
    return PAL.good
end

---------------------------------------------------------------------------
-- 图标（PNG 精灵优先，无图时程序化矢量兜底）
---------------------------------------------------------------------------
function Art.DrawIcon(nvg, kind, cx, cy, r, a)
    a = a or 1
    local sp = ICON_SPRITES[kind]
    if sp and AssetLoader.DrawSprite(nvg, sp, cx - r, cy - r, r * 2, r * 2, { alpha = a }) then
        return
    end

    local sw = max(1.4, r * 0.14)
    if kind == "bp" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy + r * 0.85)
        nvgBezierTo(nvg, cx - r * 1.15, cy + r * 0.15, cx - r * 1.05, cy - r * 0.85, cx, cy - r * 0.32)
        nvgBezierTo(nvg, cx + r * 1.05, cy - r * 0.85, cx + r * 1.15, cy + r * 0.15, cx, cy + r * 0.85)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.6, cy + r * 0.05); nvgLineTo(nvg, cx - r * 0.25, cy + r * 0.05)
        nvgLineTo(nvg, cx - r * 0.08, cy - r * 0.35); nvgLineTo(nvg, cx + r * 0.12, cy + r * 0.32)
        nvgLineTo(nvg, cx + r * 0.28, cy + r * 0.05); nvgLineTo(nvg, cx + r * 0.6, cy + r * 0.05)
        nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, sw); nvgStroke(nvg)
    elseif kind == "tea" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.45, cy - r * 0.45, r * 0.9, r * 1.25, r * 0.2)
        nvgFillColor(nvg, col({ 70, 180, 190, 255 }, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.5, cy - r * 0.72, r, r * 0.32, r * 0.12)
        nvgFillColor(nvg, col({ 52, 58, 72, 255 }, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
        fillCircle(nvg, cx - r * 0.12, cy + r * 0.1, r * 0.13, col(PAL.bad, a))
        fillCircle(nvg, cx + r * 0.14, cy + r * 0.25, r * 0.12, col(PAL.bad, a))
    elseif kind == "yell" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.7, cy - r * 0.2); nvgLineTo(nvg, cx + r * 0.35, cy - r * 0.62)
        nvgLineTo(nvg, cx + r * 0.35, cy + r * 0.62); nvgLineTo(nvg, cx - r * 0.7, cy + r * 0.2)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.gold, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
    elseif kind == "calm" then
        fillCircle(nvg, cx, cy, r * 0.7, col({ 120, 215, 225, 255 }, a)); inkStroke(nvg, sw, a)
        nvgBeginPath(nvg); nvgArc(nvg, cx, cy, r * 0.36, 0.2, 2.9, NVG_CW)
        nvgStrokeColor(nvg, col(PAL.ink, a)); nvgStrokeWidth(nvg, sw); nvgStroke(nvg)
    elseif kind == "perfect" then
        starPath(nvg, cx, cy, r * 0.95, 0.45)
        nvgFillColor(nvg, col(PAL.perfect, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
    elseif kind == "self" or kind == "point" then
        fillCircle(nvg, cx, cy, r * 0.85, col(PAL.good, a)); inkStroke(nvg, sw, a)
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - r * 0.38, cy + r * 0.02); nvgLineTo(nvg, cx - r * 0.1, cy + r * 0.34); nvgLineTo(nvg, cx + r * 0.42, cy - r * 0.3)
        nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, sw * 1.4); nvgStroke(nvg)
    elseif kind == "grab" or kind == "doit" then
        fillCircle(nvg, cx, cy, r * 0.85, col(PAL.warn, a)); inkStroke(nvg, sw, a)
        Art.TextPlain(nvg, cx, cy, "!", r * 1.2, PAL.ink, a)
    elseif kind == "crash" or kind == "handbrake" then
        starPath(nvg, cx, cy, r * 0.95, 0.55)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
    elseif kind == "lock" then
        nvgBeginPath(nvg); nvgArc(nvg, cx, cy - r * 0.2, r * 0.38, pi, 0, NVG_CW)
        nvgStrokeColor(nvg, col(PAL.grey, a)); nvgStrokeWidth(nvg, sw * 1.4); nvgStroke(nvg)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.55, cy - r * 0.15, r * 1.1, r * 0.9, r * 0.2)
        nvgFillColor(nvg, col(PAL.grey, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
    elseif kind == "flag" or kind == "steer" then
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - r * 0.4, cy + r * 0.8); nvgLineTo(nvg, cx - r * 0.4, cy - r * 0.75)
        nvgStrokeColor(nvg, col(PAL.ink, a)); nvgStrokeWidth(nvg, sw * 1.2); nvgStroke(nvg)
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - r * 0.35, cy - r * 0.75); nvgLineTo(nvg, cx + r * 0.65, cy - r * 0.35); nvgLineTo(nvg, cx - r * 0.35, cy + r * 0.05)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, sw, a)
    else -- gear
        fillCircle(nvg, cx, cy, r * 0.75, col(PAL.textDim, a)); inkStroke(nvg, sw, a)
        fillCircle(nvg, cx, cy, r * 0.28, col(PAL.panelDark, a))
    end
end

---------------------------------------------------------------------------
-- 锦旗（PNG 底图 + 代码叠字「金牌教练」）
---------------------------------------------------------------------------
function Art.Pennant(nvg, cx, topY, h, t)
    local w = h * 0.58
    local sway = sin((t or 0) * 2.2) * 0.03
    nvgSave(nvg)
    nvgTranslate(nvg, cx, topY); nvgRotate(nvg, sway)

    if not AssetLoader.DrawSprite(nvg, "image/result/pennant.png", -w * 0.54, 0, w * 1.08, h) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, -w * 0.56, 0, w * 1.12, h * 0.06, 4)
        nvgFillColor(nvg, col(PAL.gold)); nvgFill(nvg); inkStroke(nvg, 2)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, -w * 0.48, h * 0.06); nvgLineTo(nvg, w * 0.48, h * 0.06)
        nvgLineTo(nvg, w * 0.48, h * 0.76); nvgLineTo(nvg, 0, h * 0.94); nvgLineTo(nvg, -w * 0.48, h * 0.76)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col({ 200, 34, 42, 255 })); nvgFill(nvg); inkStroke(nvg, 2.5)
    end

    local chars = { "金", "牌", "教", "练" }
    local fs = max(14, w * 0.22)
    for i, ch in ipairs(chars) do
        Art.Text(nvg, 0, h * (0.20 + (i - 1) * 0.145), ch, fs, PAL.gold, 1)
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 副刹踏板（使用 ui_brake_panel + pedal_brake + 文字）
---------------------------------------------------------------------------
function Art.BrakePedal(nvg, x, y, w, h, press, locked, pulse, t)
    local dy = press * 4
    if locked then
        AssetLoader.DrawNineSlice(nvg, "cell", x, y, w, h, 1)
        Art.DrawIcon(nvg, "lock", x + w * 0.25, y + h * 0.5, min(h * 0.28, 16))
        Art.TextPlain(nvg, x + w * 0.62, y + h * 0.5, "考试锁定", 15, PAL.textDim, 1)
        return
    end
    if pulse > 0 then
        local a = 0.4 + 0.4 * sin((t or 0) * 14)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x - 4, y - 4, w + 8, h + 8, 18)
        nvgStrokeColor(nvg, col(PAL.perfect, a)); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
    end
    AssetLoader.DrawNineSlice(nvg, "brake_panel", x, y + dy, w, h - 2, 1)
    local pw = min(40, h * 0.58)
    local px = x + 12
    local py = y + dy + (h - pw) * 0.5
    if not AssetLoader.DrawSprite(nvg, "image/foot/pedal_brake.png", px, py, pw, pw * 0.88) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, px, py + 4, pw, pw * 0.72, 6)
        nvgFillColor(nvg, col({ 58, 62, 74, 255 })); nvgFill(nvg); inkStroke(nvg, 2)
    end
    Art.Text(nvg, x + w * 0.62, y + dy + h * 0.5, press > 0.5 and "踩死中!" or "踩副刹", 19, PAL.text, 1)
end

return Art
