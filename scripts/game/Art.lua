-- Art.lua
-- 美术基础：颜色工具、描边文字、图标、锦旗、副刹踏板。全部 NanoVG 程序化绘制。
--
-- Style Bible「驾校喜剧 · 阳光训练场」
--   * Q 版卡通，统一深墨蓝描边（PAL.ink），圆角偏大，阴影统一落在右下
--   * 主色：教练车白 + 红腰线；强调色：驾校黄
--   * 颜色语义：金 = 完美/奖励，绿 = 学员自己做对，橙 = 抢刹/警告，红 = 撞车/危险，灰 = 不可用
-- 换成正式贴图时：保持上面的配色、描边粗细与阴影方向即可无缝衔接。

local Config = require("game/Config")

local Art = {}
Art.STRICT = false                 -- 测试时打开：颜色为 nil 直接报错；运行期兜底不崩
Art.FONT = "sans"
Art.FONT_BOLD = "sans"

local floor, sin, cos, pi, min, max = math.floor, math.sin, math.cos, math.pi, math.min, math.max
local PAL = Config.PAL
local FALLBACK = { 255, 0, 255, 255 }

local function clamp255(v)
    v = floor(v + 0.5)
    if v < 0 then return 0 elseif v > 255 then return 255 end
    return v
end
Art.clamp255 = clamp255

--- 颜色表 → NVGcolor；a = 透明度倍率，k = 亮度倍率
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
-- 文本（带描边，保证在任何底色上可读）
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

--- 中文为主的文字宽度估算（全角 ≈ 字号，半角 ≈ 0.55 字号），不分配内存
function Art.TextWidth(text, size)
    local w = 0
    for _, cp in utf8.codes(text) do
        w = w + (cp < 128 and size * 0.55 or size)
    end
    return w
end

--- 气泡（白底圆角 + 小尾巴），tailX/tailY = 尾巴尖
function Art.Bubble(nvg, x, y, w, h, tailX, tailY, a)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, h * 0.45)
    nvgMoveTo(nvg, tailX, tailY)
    local bx = min(max(tailX, x + h * 0.6), x + w - h * 0.6)
    nvgLineTo(nvg, bx - h * 0.22, y + h - 1)
    nvgLineTo(nvg, bx + h * 0.22, y + h - 1)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, clamp255(250 * a))); nvgFill(nvg)
    inkStroke(nvg, 2, a)
end

---------------------------------------------------------------------------
-- 小进度条
---------------------------------------------------------------------------
function Art.Bar(nvg, x, y, w, h, k, c, bg)
    k = max(0, min(1, k))
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, h / 2)
    nvgFillColor(nvg, bg and col(bg) or nvgRGBA(0, 0, 0, 110)); nvgFill(nvg)
    if k > 0.01 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, max(h, w * k), h, h / 2)
        nvgFillColor(nvg, col(c)); nvgFill(nvg)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x + 2, y + 1, max(1, w * k - 4), max(1, h * 0.35), h * 0.2)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 70)); nvgFill(nvg)
    end
end

--- 血压颜色：绿 → 黄 → 红
function Art.BPColor(bp)
    local k = (bp - Config.BP_START) / (Config.BP_MAX - Config.BP_START)
    if k < 0.35 then return PAL.good elseif k < 0.7 then return PAL.warn end
    return PAL.bad
end

---------------------------------------------------------------------------
-- 图标（r = 半径）
---------------------------------------------------------------------------
local function heartPath(nvg, cx, cy, r)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx, cy + r * 0.85)
    nvgBezierTo(nvg, cx - r * 1.25, cy + r * 0.05, cx - r * 0.95, cy - r * 0.95, cx, cy - r * 0.35)
    nvgBezierTo(nvg, cx + r * 0.95, cy - r * 0.95, cx + r * 1.25, cy + r * 0.05, cx, cy + r * 0.85)
    nvgClosePath(nvg)
end
Art.HeartPath = heartPath

local function burstPath(nvg, cx, cy, r, n)
    nvgBeginPath(nvg)
    for i = 0, n * 2 - 1 do
        local a = -pi / 2 + i * pi / n
        local rr = (i % 2 == 0) and r or r * 0.55
        local x, y = cx + cos(a) * rr, cy + sin(a) * rr
        if i == 0 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgClosePath(nvg)
end

function Art.DrawIcon(nvg, kind, cx, cy, r, a)
    a = a or 1
    local lw = max(1.2, r * 0.14)
    if kind == "bp" then
        heartPath(nvg, cx, cy, r)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.7, cy)
        nvgLineTo(nvg, cx - r * 0.25, cy); nvgLineTo(nvg, cx - r * 0.05, cy - r * 0.4)
        nvgLineTo(nvg, cx + r * 0.15, cy + r * 0.3); nvgLineTo(nvg, cx + r * 0.3, cy); nvgLineTo(nvg, cx + r * 0.7, cy)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, clamp255(255 * a))); nvgStrokeWidth(nvg, lw * 0.9); nvgStroke(nvg)
    elseif kind == "tea" then        -- 保温杯泡枸杞
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.5, cy - r * 0.55, r * 1.0, r * 1.45, r * 0.25)
        nvgFillColor(nvg, col({ 120, 196, 210, 255 }, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.56, cy - r * 0.92, r * 1.12, r * 0.42, r * 0.12)
        nvgFillColor(nvg, col(PAL.ink, a, 1.6)); nvgFill(nvg); inkStroke(nvg, lw, a)
        for i = 0, 2 do fillCircle(nvg, cx - r * 0.22 + i * r * 0.22, cy + r * 0.25 + (i % 2) * r * 0.22, r * 0.12, col(PAL.bad, a)) end
    elseif kind == "yell" then       -- 喇叭
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.75, cy - r * 0.25); nvgLineTo(nvg, cx - r * 0.3, cy - r * 0.25)
        nvgLineTo(nvg, cx + r * 0.45, cy - r * 0.75); nvgLineTo(nvg, cx + r * 0.45, cy + r * 0.75)
        nvgLineTo(nvg, cx - r * 0.3, cy + r * 0.25); nvgLineTo(nvg, cx - r * 0.75, cy + r * 0.25)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.gold, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        for i = 1, 2 do
            nvgBeginPath(nvg); nvgArc(nvg, cx + r * 0.45, cy, r * (0.3 + i * 0.25), -0.7, 0.7, NVG_CW)
            nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, lw); nvgStroke(nvg)
        end
    elseif kind == "calm" then       -- 小爱心 + 波浪「~」
        heartPath(nvg, cx - r * 0.15, cy - r * 0.1, r * 0.78)
        nvgFillColor(nvg, col({ 255, 128, 170, 255 }, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + r * 0.25, cy + r * 0.75)
        nvgBezierTo(nvg, cx + r * 0.45, cy + r * 0.5, cx + r * 0.6, cy + r * 1.0, cx + r * 0.85, cy + r * 0.72)
        nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, lw); nvgStroke(nvg)
    elseif kind == "flag" then
        nvgBeginPath(nvg); nvgRect(nvg, cx - r * 0.6, cy - r * 0.85, r * 0.14, r * 1.7)
        nvgFillColor(nvg, col(PAL.ink, a, 1.8)); nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.46, cy - r * 0.85); nvgLineTo(nvg, cx + r * 0.75, cy - r * 0.55)
        nvgLineTo(nvg, cx - r * 0.46, cy - r * 0.2); nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, lw * 0.8, a)
    elseif kind == "perfect" or kind == "star" then
        starPath(nvg, cx, cy, r * 0.95)
        nvgFillColor(nvg, col(PAL.perfect, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
    elseif kind == "self" or kind == "check" then
        fillCircle(nvg, cx, cy, r * 0.9, col(PAL.good, a))
        nvgBeginPath(nvg); nvgCircle(nvg, cx, cy, r * 0.9); inkStroke(nvg, lw, a)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.42, cy + r * 0.02); nvgLineTo(nvg, cx - r * 0.1, cy + r * 0.35); nvgLineTo(nvg, cx + r * 0.45, cy - r * 0.32)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, clamp255(255 * a))); nvgStrokeWidth(nvg, lw * 1.5); nvgStroke(nvg)
    elseif kind == "grab" then       -- 手掌（抢刹）
        local c = col(PAL.warn, a)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.5, cy - r * 0.15, r * 1.0, r * 0.95, r * 0.3)
        nvgFillColor(nvg, c); nvgFill(nvg); inkStroke(nvg, lw, a)
        for i = 0, 3 do
            nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.5 + i * r * 0.26, cy - r * 0.8 + (i == 0 and r * 0.2 or 0), r * 0.22, r * 0.75, r * 0.11)
            nvgFillColor(nvg, c); nvgFill(nvg); inkStroke(nvg, lw * 0.7, a)
        end
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx + r * 0.35, cy - r * 0.05, r * 0.55, r * 0.22, r * 0.11)
        nvgFillColor(nvg, c); nvgFill(nvg); inkStroke(nvg, lw * 0.7, a)
    elseif kind == "crash" then
        burstPath(nvg, cx, cy, r, 8)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        burstPath(nvg, cx, cy, r * 0.5, 6)
        nvgFillColor(nvg, col(PAL.gold, a)); nvgFill(nvg)
    elseif kind == "lock" then
        nvgBeginPath(nvg); nvgArc(nvg, cx, cy - r * 0.1, r * 0.4, pi, 0, NVG_CW)
        nvgStrokeColor(nvg, col(PAL.textDim, a)); nvgStrokeWidth(nvg, r * 0.18); nvgStroke(nvg)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.6, cy - r * 0.1, r * 1.2, r * 0.9, r * 0.15)
        nvgFillColor(nvg, col(PAL.textDim, a)); nvgFill(nvg)
        fillCircle(nvg, cx, cy + r * 0.3, r * 0.12, col(PAL.ink, a))
    elseif kind == "book" then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, cx - r * 0.75, cy - r * 0.6, r * 1.5, r * 1.2, r * 0.12)
        nvgFillColor(nvg, col({ 90, 150, 230, 255 }, a)); nvgFill(nvg); inkStroke(nvg, lw, a)
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx, cy - r * 0.55); nvgLineTo(nvg, cx, cy + r * 0.55)
        nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, lw); nvgStroke(nvg)
    elseif kind == "close" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - r * 0.5, cy - r * 0.5); nvgLineTo(nvg, cx + r * 0.5, cy + r * 0.5)
        nvgMoveTo(nvg, cx + r * 0.5, cy - r * 0.5); nvgLineTo(nvg, cx - r * 0.5, cy + r * 0.5)
        nvgStrokeColor(nvg, col(PAL.text, a)); nvgStrokeWidth(nvg, lw * 1.4); nvgStroke(nvg)
    end
end

---------------------------------------------------------------------------
-- 锦旗（结算：拿证）
---------------------------------------------------------------------------
local PENNANT_MAIN = { "金", "牌", "教", "练" }
local PENNANT_SIDE = { "王", "阿", "姨", "敬", "赠" }

function Art.Pennant(nvg, cx, top, h, t)
    local w = h * 0.56
    local x = cx - w / 2
    local sway = sin(t * 2) * h * 0.006
    -- 挂杆
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x - w * 0.1, top, w * 1.2, h * 0.045, h * 0.02)
    nvgFillColor(nvg, col({ 150, 96, 48, 255 })); nvgFill(nvg); inkStroke(nvg, 2)
    fillCircle(nvg, x - w * 0.12, top + h * 0.022, h * 0.03, col(PAL.gold))
    fillCircle(nvg, x + w * 1.12, top + h * 0.022, h * 0.03, col(PAL.gold))
    -- 旗面（底部三角）
    local y0, y1, y2 = top + h * 0.04, top + h * 0.84, top + h * 0.97
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y0); nvgLineTo(nvg, x + w, y0)
    nvgLineTo(nvg, x + w + sway, y1); nvgLineTo(nvg, cx + sway, y2); nvgLineTo(nvg, x + sway, y1)
    nvgClosePath(nvg)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y0, x + w, y0, col({ 200, 30, 40, 255 }), col({ 236, 54, 60, 255 })))
    nvgFill(nvg); inkStroke(nvg, 2.5)
    -- 金边
    nvgBeginPath(nvg)
    local m = w * 0.07
    nvgMoveTo(nvg, x + m, y0 + m); nvgLineTo(nvg, x + w - m, y0 + m)
    nvgLineTo(nvg, x + w - m + sway, y1 - m * 0.4); nvgLineTo(nvg, cx + sway, y2 - m * 1.4); nvgLineTo(nvg, x + m + sway, y1 - m * 0.4)
    nvgClosePath(nvg)
    nvgStrokeColor(nvg, col(PAL.gold)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    -- 流苏
    for i = 0, 6 do
        local fx = x + w * (0.08 + i * 0.14) + sway
        local fy = y1 + (y2 - y1) * (1 - math.abs(fx - cx - sway) / (w / 2)) - 2
        nvgBeginPath(nvg); nvgMoveTo(nvg, fx, fy); nvgLineTo(nvg, fx + sway * 2, fy + h * 0.05)
        nvgStrokeColor(nvg, col(PAL.gold)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    end
    -- 竖排大字
    local fs = h * 0.13
    for i, ch in ipairs(PENNANT_MAIN) do
        Art.Text(nvg, cx + w * 0.08 + sway * 0.5, y0 + h * 0.1 + (i - 0.5) * fs * 1.12, ch, fs, PAL.gold, 1, { 120, 20, 24, 255 })
    end
    local fs2 = h * 0.045
    for i, ch in ipairs(PENNANT_SIDE) do
        Art.TextPlain(nvg, x + w * 0.2 + sway * 0.5, y0 + h * 0.36 + (i - 1) * fs2 * 1.2, ch, fs2, PAL.gold, 0.95)
    end
end

---------------------------------------------------------------------------
-- 副刹踏板（按钮内的画面）
---------------------------------------------------------------------------
function Art.BrakePedal(nvg, x, y, w, h, press, locked, pulse, t)
    local base = locked and { 90, 94, 104, 255 } or { 190, 44, 44, 255 }
    -- 底板
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 16)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, col(base, 1, 1.12), col(base, 1, 0.72)))
    nvgFill(nvg)
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + 1, y + 1, w - 2, h - 2, 15)
    nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    -- 呼吸光圈（子弹时间提示「现在决定」）
    if pulse > 0 and not locked then
        local k = 0.5 + 0.5 * sin(t * 12)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, 18)
        nvgStrokeColor(nvg, col(PAL.perfect, pulse * (0.4 + 0.6 * k))); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
    end
    -- 踏板本体（左侧）
    local pw, ph = min(h * 0.62, w * 0.36), h * 0.66
    local px = x + w * 0.08
    local py = y + (h - ph) / 2 + press * 4
    local sq = 1 - press * 0.08
    nvgSave(nvg)
    nvgTranslate(nvg, px + pw / 2, py + ph / 2)
    nvgScale(nvg, sq, sq)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, -pw * 0.42, -ph / 2); nvgLineTo(nvg, pw * 0.42, -ph / 2)
    nvgLineTo(nvg, pw / 2, ph / 2); nvgLineTo(nvg, -pw / 2, ph / 2)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col(locked and { 120, 124, 134, 255 } or { 70, 72, 80, 255 }, 1, 1 - press * 0.25)); nvgFill(nvg)
    inkStroke(nvg, 2)
    for i = 1, 4 do
        local yy = -ph / 2 + ph * i / 5
        nvgBeginPath(nvg); nvgMoveTo(nvg, -pw * 0.36, yy); nvgLineTo(nvg, pw * 0.36, yy)
        nvgStrokeColor(nvg, nvgRGBA(20, 20, 26, 200)); nvgStrokeWidth(nvg, 2.5); nvgStroke(nvg)
    end
    nvgRestore(nvg)
    if locked then Art.DrawIcon(nvg, "lock", px + pw / 2, py + ph / 2, ph * 0.3) end
    -- 文字
    local tx = px + pw + (x + w - px - pw) / 2
    Art.Text(nvg, tx, y + h * 0.42, "副刹", min(24, h * 0.36), locked and PAL.textDim or PAL.text, 1)
    Art.TextPlain(nvg, tx, y + h * 0.75, locked and "考试中" or (press > 0.5 and "刹!" or "按住"), 13,
        locked and PAL.textDim or (press > 0.5 and PAL.perfect or { 255, 214, 200, 255 }), 1)
end

return Art
