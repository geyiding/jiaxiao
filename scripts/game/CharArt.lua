-- CharArt.lua
-- 角色与道具：王阿姨半身像（10 种表情）、脚部特写、大鹅、雪糕筒、树、停车牌。

local Config = require("game/Config")
local Art = require("game/Art")

local CharArt = {}
local NO_OPTS = {}
local PAL = Config.PAL
local col, mixWhite, fillCircle, inkStroke = Art.col, Art.mixWhite, Art.FillCircle, Art.InkStroke
local sin, cos, pi, min, max, abs = math.sin, math.cos, math.pi, math.min, math.max, math.abs

-- 泡面卷的位置（相对头半径），预先算好
local CURLS_BACK = {}
for i = 0, 10 do
    local a = pi * 0.92 + i * (pi * 1.16 / 10)
    CURLS_BACK[#CURLS_BACK + 1] = { cos(a) * 1.0, sin(a) * 0.98 - 0.05 }
end
local CURLS_FRONT = { { -0.62, -0.62 }, { -0.3, -0.78 }, { 0.02, -0.82 }, { 0.34, -0.78 }, { 0.64, -0.6 } }
local FLOWERS = { { -1.45, 2.3 }, { -0.85, 2.85 }, { 0.75, 2.4 }, { 1.4, 2.95 }, { -1.75, 3.1 }, { 1.0, 1.75 }, { -0.95, 1.7 } }

local function eyeArc(nvg, x, y, r, up, a)
    nvgBeginPath(nvg)
    if up then nvgArc(nvg, x, y + r * 0.4, r, pi * 1.15, pi * 1.85, NVG_CW)
    else nvgArc(nvg, x, y - r * 0.4, r, pi * 0.15, pi * 0.85, NVG_CW) end
    nvgStrokeColor(nvg, col(PAL.ink, a)); nvgStrokeWidth(nvg, max(1.5, r * 0.45)); nvgStroke(nvg)
end

local function spiral(nvg, x, y, r, t, a)
    nvgBeginPath(nvg)
    for i = 0, 18 do
        local ang = i * 0.7 + t * 6
        local rr = r * i / 18
        local px, py = x + cos(ang) * rr, y + sin(ang) * rr
        if i == 0 then nvgMoveTo(nvg, px, py) else nvgLineTo(nvg, px, py) end
    end
    nvgStrokeColor(nvg, col(PAL.ink, a)); nvgStrokeWidth(nvg, max(1.2, r * 0.22)); nvgStroke(nvg)
end

local function musicNote(nvg, x, y, s, a)
    fillCircle(nvg, x, y, s * 0.32, col(PAL.ink, a))
    nvgBeginPath(nvg); nvgMoveTo(nvg, x + s * 0.28, y); nvgLineTo(nvg, x + s * 0.28, y - s * 1.1)
    nvgLineTo(nvg, x + s * 0.75, y - s * 0.85)
    nvgStrokeColor(nvg, col(PAL.ink, a)); nvgStrokeWidth(nvg, max(1.2, s * 0.16)); nvgStroke(nvg)
end

local function sweat(nvg, x, y, s, a)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y - s)
    nvgBezierTo(nvg, x + s * 0.7, y - s * 0.1, x + s * 0.6, y + s * 0.6, x, y + s * 0.6)
    nvgBezierTo(nvg, x - s * 0.6, y + s * 0.6, x - s * 0.7, y - s * 0.1, x, y - s)
    nvgFillColor(nvg, col({ 140, 206, 255, 255 }, a)); nvgFill(nvg)
    nvgStrokeColor(nvg, col({ 60, 120, 200, 255 }, a)); nvgStrokeWidth(nvg, 1.2); nvgStroke(nvg)
end

---------------------------------------------------------------------------
-- 王阿姨半身像。s = 头半径；face 见 Student；opts.noBody 只画头
---------------------------------------------------------------------------
function CharArt.Auntie(nvg, cx, cy, s, face, t, opts)
    opts = opts or NO_OPTS
    local a = opts.alpha or 1
    local shakeX = 0
    if face == "panic" then shakeX = sin(t * 60) * s * 0.04
    elseif face == "freeze" then shakeX = sin(t * 90) * s * 0.015 end
    cx = cx + shakeX
    local hy = cy + ((face == "proud") and -s * 0.04 or 0)
    local bob = (face == "hum") and sin(t * 5) * s * 0.03 or 0
    hy = hy + bob

    if not opts.noBody then
        -- 花衬衫
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 2.2, cy + s * 3.6)
        nvgBezierTo(nvg, cx - s * 2.1, cy + s * 1.9, cx - s * 1.6, cy + s * 1.3, cx - s * 0.6, cy + s * 1.2)
        nvgLineTo(nvg, cx + s * 0.6, cy + s * 1.2)
        nvgBezierTo(nvg, cx + s * 1.6, cy + s * 1.3, cx + s * 2.1, cy + s * 1.9, cx + s * 2.2, cy + s * 3.6)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.blouse, a)); nvgFill(nvg); inkStroke(nvg, max(1.5, s * 0.07), a)
        for _, f in ipairs(FLOWERS) do
            local fx, fy = cx + f[1] * s, cy + f[2] * s
            for k = 0, 4 do
                local ang = k * pi * 0.4
                fillCircle(nvg, fx + cos(ang) * s * 0.11, fy + sin(ang) * s * 0.11, s * 0.08, col({ 255, 236, 230, 255 }, a))
            end
            fillCircle(nvg, fx, fy, s * 0.06, col(PAL.gold, a))
        end
        -- 领口
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.6, cy + s * 1.2); nvgLineTo(nvg, cx, cy + s * 1.85); nvgLineTo(nvg, cx + s * 0.6, cy + s * 1.2)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.skinShade, a)); nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.75, cy + s * 1.15); nvgLineTo(nvg, cx - s * 0.05, cy + s * 1.95)
        nvgMoveTo(nvg, cx + s * 0.75, cy + s * 1.15); nvgLineTo(nvg, cx + s * 0.05, cy + s * 1.95)
        nvgStrokeColor(nvg, col({ 255, 240, 236, 255 }, a)); nvgStrokeWidth(nvg, s * 0.16); nvgStroke(nvg)
        -- 脖子
        nvgBeginPath(nvg); nvgRect(nvg, cx - s * 0.32, hy + s * 0.75, s * 0.64, s * 0.5)
        nvgFillColor(nvg, col(PAL.skinShade, a)); nvgFill(nvg)
    end

    -- 后脑泡面卷
    for _, c in ipairs(CURLS_BACK) do
        fillCircle(nvg, cx + c[1] * s, hy + c[2] * s, s * 0.44, col(PAL.hair, a))
    end
    for _, c in ipairs(CURLS_BACK) do
        nvgBeginPath(nvg); nvgArc(nvg, cx + c[1] * s, hy + c[2] * s, s * 0.26, pi * 1.1, pi * 1.7, NVG_CW)
        nvgStrokeColor(nvg, col(PAL.hair, a, 1.6)); nvgStrokeWidth(nvg, max(1, s * 0.07)); nvgStroke(nvg)
    end
    -- 耳朵 + 金耳环
    for side = -1, 1, 2 do
        fillCircle(nvg, cx + side * s * 0.9, hy + s * 0.12, s * 0.18, col(PAL.skinShade, a))
        local swing = sin(t * 4 + side) * s * 0.03
        nvgBeginPath(nvg); nvgCircle(nvg, cx + side * s * 0.94 + swing, hy + s * 0.42, s * 0.12)
        nvgFillColor(nvg, col(PAL.gold, a)); nvgFill(nvg); inkStroke(nvg, max(1, s * 0.04), a)
    end
    -- 脸
    nvgBeginPath(nvg); nvgEllipse(nvg, cx, hy + s * 0.05, s * 0.9, s * 0.98)
    local skin = PAL.skin
    if face == "freeze" then skin = { 226, 220, 236, 255 } end
    nvgFillColor(nvg, col(skin, a)); nvgFill(nvg); inkStroke(nvg, max(1.5, s * 0.07), a)
    -- 刘海卷
    for _, c in ipairs(CURLS_FRONT) do
        fillCircle(nvg, cx + c[1] * s, hy + c[2] * s, s * 0.3, col(PAL.hair, a))
    end
    for _, c in ipairs(CURLS_FRONT) do
        nvgBeginPath(nvg); nvgArc(nvg, cx + c[1] * s, hy + c[2] * s, s * 0.16, pi * 0.2, pi * 1.2, NVG_CW)
        nvgStrokeColor(nvg, col(PAL.hair, a, 1.7)); nvgStrokeWidth(nvg, max(1, s * 0.06)); nvgStroke(nvg)
    end
    -- 腮红
    local blush = (face == "happy" or face == "proud") and 0.75 or 0.45
    for side = -1, 1, 2 do
        nvgBeginPath(nvg); nvgEllipse(nvg, cx + side * s * 0.52, hy + s * 0.36, s * 0.17, s * 0.1)
        nvgFillColor(nvg, col({ 255, 120, 130, 255 }, a * blush)); nvgFill(nvg)
    end

    -- 眼睛 / 眉毛 / 嘴
    local ex, ey, er = s * 0.34, hy + s * 0.02, s * 0.13
    local gaze = opts.gaze or 0
    local ink = col(PAL.ink, a)
    if face == "hum" or face == "happy" or face == "proud" then
        for side = -1, 1, 2 do eyeArc(nvg, cx + side * ex, ey, er, true, a) end
    elseif face == "cry" then
        for side = -1, 1, 2 do
            eyeArc(nvg, cx + side * ex, ey, er, false, a)
            nvgBeginPath(nvg); nvgRoundedRect(nvg, cx + side * ex - s * 0.06, ey + s * 0.05, s * 0.12, s * (0.35 + 0.1 * sin(t * 8)), s * 0.05)
            nvgFillColor(nvg, col({ 120, 196, 255, 255 }, a * 0.9)); nvgFill(nvg)
        end
    elseif face == "dizzy" then
        for side = -1, 1, 2 do spiral(nvg, cx + side * ex, ey, er * 1.3, t * side, a) end
    elseif face == "panic" or face == "freeze" then
        for side = -1, 1, 2 do
            fillCircle(nvg, cx + side * ex, ey, er * 1.65, col({ 255, 255, 255, 255 }, a))
            nvgBeginPath(nvg); nvgCircle(nvg, cx + side * ex, ey, er * 1.65); inkStroke(nvg, max(1.2, s * 0.05), a)
            local jx = (face == "panic") and sin(t * 40 + side) * er * 0.25 or 0
            fillCircle(nvg, cx + side * ex + jx, ey, er * 0.45, ink)
        end
    elseif face == "annoyed" then
        for side = -1, 1, 2 do
            fillCircle(nvg, cx + side * ex + gaze * s * 0.06, ey + er * 0.25, er * 0.7, ink)
            nvgBeginPath(nvg); nvgMoveTo(nvg, cx + side * ex - er * 1.1, ey - er * 0.15); nvgLineTo(nvg, cx + side * ex + er * 1.1, ey - er * 0.15)
            nvgStrokeColor(nvg, ink); nvgStrokeWidth(nvg, max(1.5, s * 0.06)); nvgStroke(nvg)
        end
    else -- focus / nervous
        local jit = (face == "nervous") and sin(t * 25) * er * 0.3 or 0
        for side = -1, 1, 2 do
            fillCircle(nvg, cx + side * ex + gaze * s * 0.06 + jit, ey, er * 0.8, ink)
            fillCircle(nvg, cx + side * ex + gaze * s * 0.06 + jit + er * 0.25, ey - er * 0.3, er * 0.25, col({ 255, 255, 255, 255 }, a))
        end
    end
    -- 眉毛
    local by = ey - s * 0.3
    nvgStrokeColor(nvg, col(PAL.hair, a, 0.8)); nvgStrokeWidth(nvg, max(1.5, s * 0.08))
    for side = -1, 1, 2 do
        local inner, outer = cx + side * s * 0.16, cx + side * s * 0.52
        local iy, oy = by, by
        if face == "annoyed" then iy, oy = by + s * 0.1, by - s * 0.06
        elseif face == "nervous" or face == "cry" then iy, oy = by - s * 0.1, by + s * 0.03
        elseif face == "panic" or face == "freeze" then iy, oy = by - s * 0.16, by - s * 0.12
        elseif face == "focus" then iy, oy = by + s * 0.05, by - s * 0.02 end
        nvgBeginPath(nvg); nvgMoveTo(nvg, inner, iy); nvgLineTo(nvg, outer, oy); nvgStroke(nvg)
    end
    -- 嘴
    local my = hy + s * 0.56
    local lips = col(PAL.lips, a)
    if face == "hum" then
        local k = 0.8 + 0.2 * sin(t * 10)
        nvgBeginPath(nvg); nvgEllipse(nvg, cx, my, s * 0.12, s * 0.13 * k)
        nvgFillColor(nvg, lips); nvgFill(nvg)
    elseif face == "happy" or face == "proud" then
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - s * 0.3, my - s * 0.05)
        nvgBezierTo(nvg, cx - s * 0.2, my + s * 0.3, cx + s * 0.2, my + s * 0.3, cx + s * 0.3, my - s * 0.05)
        nvgClosePath(nvg)
        nvgFillColor(nvg, lips); nvgFill(nvg)
    elseif face == "panic" or face == "cry" then
        nvgBeginPath(nvg); nvgEllipse(nvg, cx, my + s * 0.05, s * 0.22, s * 0.2)
        nvgFillColor(nvg, col({ 120, 20, 40, 255 }, a)); nvgFill(nvg)
        nvgStrokeColor(nvg, lips); nvgStrokeWidth(nvg, max(1.5, s * 0.07)); nvgStroke(nvg)
    elseif face == "nervous" or face == "dizzy" then
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - s * 0.24, my)
        for i = 1, 4 do nvgLineTo(nvg, cx - s * 0.24 + i * s * 0.12, my + ((i % 2 == 1) and -s * 0.05 or s * 0.05)) end
        nvgStrokeColor(nvg, lips); nvgStrokeWidth(nvg, max(1.5, s * 0.07)); nvgStroke(nvg)
    elseif face == "annoyed" then
        nvgBeginPath(nvg); nvgArc(nvg, cx, my + s * 0.12, s * 0.15, pi * 1.15, pi * 1.85, NVG_CW)
        nvgStrokeColor(nvg, lips); nvgStrokeWidth(nvg, max(1.5, s * 0.08)); nvgStroke(nvg)
    else -- focus / freeze
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - s * 0.16, my); nvgLineTo(nvg, cx + s * 0.16, my)
        nvgStrokeColor(nvg, lips); nvgStrokeWidth(nvg, max(1.5, s * 0.08)); nvgStroke(nvg)
    end

    -- 漫画符号
    if face == "hum" then
        for i = 0, 1 do
            local k = (t * 0.8 + i * 0.5) % 1
            musicNote(nvg, cx + s * (1.05 + i * 0.35), hy - s * (0.4 + k * 0.9), s * 0.28, a * (1 - k))
        end
    elseif face == "nervous" or face == "panic" then
        sweat(nvg, cx + s * 0.95, hy - s * 0.35 + (t * 0.6 % 1) * s * 0.2, s * 0.17, a)
        if face == "panic" then sweat(nvg, cx - s * 1.0, hy - s * 0.1, s * 0.13, a) end
    elseif face == "freeze" then
        nvgStrokeColor(nvg, col({ 90, 110, 200, 255 }, a * 0.8)); nvgStrokeWidth(nvg, max(1, s * 0.05))
        for i = -2, 2 do
            nvgBeginPath(nvg); nvgMoveTo(nvg, cx + i * s * 0.14, hy - s * 0.62); nvgLineTo(nvg, cx + i * s * 0.14, hy - s * 0.38); nvgStroke(nvg)
        end
    elseif face == "annoyed" then
        local vx, vy = cx + s * 0.75, hy - s * 0.6
        nvgStrokeColor(nvg, col(PAL.bad, a)); nvgStrokeWidth(nvg, max(1.5, s * 0.07))
        for k = 0, 3 do
            local ang = k * pi / 2 + pi / 4
            nvgBeginPath(nvg); nvgArc(nvg, vx + cos(ang) * s * 0.17, vy + sin(ang) * s * 0.17, s * 0.1, ang + pi * 0.6, ang + pi * 1.4, NVG_CW)
            nvgStroke(nvg)
        end
    elseif face == "proud" then
        Art.StarPath(nvg, cx + s * 1.05, hy - s * 0.7, s * 0.22)
        nvgFillColor(nvg, col(PAL.perfect, a * (0.6 + 0.4 * sin(t * 8)))); nvgFill(nvg)
    elseif face == "dizzy" then
        for i = 0, 2 do
            local ang = t * 4 + i * 2.1
            Art.StarPath(nvg, cx + cos(ang) * s * 0.9, hy - s * 1.05 + sin(ang) * s * 0.18, s * 0.15)
            nvgFillColor(nvg, col(PAL.perfect, a)); nvgFill(nvg)
        end
    end
end

---------------------------------------------------------------------------
-- 方向盘 + 双手（车内画面，画在半身像前面）
---------------------------------------------------------------------------
function CharArt.Wheel(nvg, cx, cy, s, face, t)
    local shake = (face == "panic") and sin(t * 50) * s * 0.05 or 0
    nvgBeginPath(nvg); nvgEllipse(nvg, cx, cy, s * 1.45, s * 0.55)
    nvgStrokeColor(nvg, col({ 36, 36, 44, 255 })); nvgStrokeWidth(nvg, s * 0.26); nvgStroke(nvg)
    nvgBeginPath(nvg); nvgEllipse(nvg, cx, cy, s * 1.45, s * 0.55)
    nvgStrokeColor(nvg, col({ 80, 80, 92, 255 })); nvgStrokeWidth(nvg, s * 0.08); nvgStroke(nvg)
    -- 轮辐 + 中心
    nvgBeginPath(nvg); nvgMoveTo(nvg, cx - s * 1.3, cy + s * 0.1); nvgLineTo(nvg, cx + s * 1.3, cy + s * 0.1)
    nvgStrokeColor(nvg, col({ 36, 36, 44, 255 })); nvgStrokeWidth(nvg, s * 0.16); nvgStroke(nvg)
    nvgBeginPath(nvg); nvgEllipse(nvg, cx, cy + s * 0.12, s * 0.38, s * 0.2)
    nvgFillColor(nvg, col({ 50, 50, 60, 255 })); nvgFill(nvg)
    -- 双手（10 点和 2 点）
    for side = -1, 1, 2 do
        local hx = cx + side * s * 1.12 + shake
        local hy = cy - s * 0.32 + (side == 1 and shake * 0.5 or 0)
        nvgBeginPath(nvg); nvgEllipse(nvg, hx, hy, s * 0.3, s * 0.24)
        nvgFillColor(nvg, col(PAL.skin)); nvgFill(nvg); inkStroke(nvg, max(1.2, s * 0.06))
    end
end

---------------------------------------------------------------------------
-- 脚部特写（最关键的预警信号）
---------------------------------------------------------------------------
local PEDAL_NAMES = { [0] = "离合", [1] = "刹车", [2] = "油门" }

function CharArt.FootCam(nvg, x, y, w, h, st, t, hint)
    -- 脚坑底色 + 脚垫
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 12)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, col({ 34, 36, 46, 255 }), col({ 22, 24, 30, 255 })))
    nvgFill(nvg)
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + w * 0.06, y + h * 0.58, w * 0.88, h * 0.38, 8)
    nvgFillColor(nvg, col({ 46, 48, 58, 255 })); nvgFill(nvg)
    for i = 1, 6 do
        local yy = y + h * 0.58 + i * h * 0.38 / 7
        nvgBeginPath(nvg); nvgMoveTo(nvg, x + w * 0.1, yy); nvgLineTo(nvg, x + w * 0.9, yy)
        nvgStrokeColor(nvg, nvgRGBA(30, 32, 40, 255)); nvgStrokeWidth(nvg, 1.5); nvgStroke(nvg)
    end

    local footPx = x + w * (0.2 + 0.3 * st.footX)
    -- 踏板
    for i = 0, 2 do
        local px = x + w * (0.2 + 0.3 * i)
        local pw = (i == 2) and w * 0.13 or w * 0.2
        local ph = (i == 2) and h * 0.42 or h * 0.26
        local py = (i == 2) and y + h * 0.2 or y + h * 0.28
        local near = 1 - min(1, abs(st.footX - i) * 2.2)
        local pressed = near * st.press
        local sq = 1 - pressed * 0.1
        if i == 2 and pressed > 0.5 then        -- 油门被跺到底：红色预警
            nvgBeginPath(nvg); nvgRoundedRect(nvg, px - pw / 2 - 5, py - 5, pw + 10, ph + 10, 8)
            nvgFillColor(nvg, col(PAL.bad, 0.35 + 0.35 * sin(t * 20))); nvgFill(nvg)
        elseif i == 1 and pressed > 0.4 then    -- 刹车踩下：绿色
            nvgBeginPath(nvg); nvgRoundedRect(nvg, px - pw / 2 - 4, py - 4, pw + 8, ph + 8, 8)
            nvgFillColor(nvg, col(PAL.good, 0.45)); nvgFill(nvg)
        end
        nvgBeginPath(nvg); nvgRoundedRect(nvg, px - pw / 2 * sq, py + ph * (1 - sq) / 2, pw * sq, ph * sq, 5)
        nvgFillColor(nvg, col({ 150, 154, 164, 255 }, 1, 1 - pressed * 0.3)); nvgFill(nvg)
        inkStroke(nvg, 1.5)
        for k = 1, 3 do
            local yy = py + ph * k / 4
            nvgBeginPath(nvg); nvgMoveTo(nvg, px - pw * 0.32, yy); nvgLineTo(nvg, px + pw * 0.32, yy)
            nvgStrokeColor(nvg, nvgRGBA(60, 62, 72, 255)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
        end
        Art.TextPlain(nvg, px, y + h * 0.1, PEDAL_NAMES[i], 12, i == 2 and { 255, 170, 160, 255 } or PAL.textDim, 1)
    end

    -- 腿 + 鞋（悬空时更大、影子更远；踩下时贴住踏板）
    local lift = 1 - st.press
    local sc = 1 + lift * 0.1
    local sl, sw = h * 0.42 * sc, w * 0.15 * sc
    local sy = y + h * 0.44 - lift * h * 0.04
    Art.SoftShadow(nvg, footPx + lift * 6, sy + lift * 8 + sl * 0.1, sw * 0.7, sl * 0.45, 0.8)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, footPx - sw * 0.45, sy + sl * 0.35)
    nvgLineTo(nvg, footPx - sw * 0.7, y + h)
    nvgLineTo(nvg, footPx + sw * 0.7, y + h)
    nvgLineTo(nvg, footPx + sw * 0.45, sy + sl * 0.35)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col({ 60, 70, 120, 255 })); nvgFill(nvg); inkStroke(nvg, 1.5)     -- 深蓝裤腿
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, footPx, sy - sl * 0.5)
    nvgBezierTo(nvg, footPx + sw * 0.62, sy - sl * 0.48, footPx + sw * 0.55, sy + sl * 0.2, footPx + sw * 0.45, sy + sl * 0.42)
    nvgLineTo(nvg, footPx - sw * 0.45, sy + sl * 0.42)
    nvgBezierTo(nvg, footPx - sw * 0.55, sy + sl * 0.2, footPx - sw * 0.62, sy - sl * 0.48, footPx, sy - sl * 0.5)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col({ 236, 64, 96, 255 })); nvgFill(nvg)                          -- 玫红运动鞋
    nvgStrokeColor(nvg, col({ 250, 250, 250, 255 })); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)
    inkStroke(nvg, 1.2)
    for k = 0, 2 do
        local ly = sy - sl * 0.15 + k * sl * 0.12
        nvgBeginPath(nvg); nvgMoveTo(nvg, footPx - sw * 0.22, ly); nvgLineTo(nvg, footPx + sw * 0.22, ly)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 230)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    end

    -- 引导：看脚！
    if hint > 0 then
        local k = 0.5 + 0.5 * sin(t * 10)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x - 2, y - 2, w + 4, h + 4, 13)
        nvgStrokeColor(nvg, col(PAL.perfect, min(1, hint) * (0.5 + 0.5 * k))); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
        Art.Text(nvg, x + w / 2, y + h * 0.52, "看脚！", 22, PAL.perfect, min(1, hint))
    end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 12)
    nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
end

---------------------------------------------------------------------------
-- 场地道具（billboard，x/y = 落地点屏幕坐标，s = 每米像素）
---------------------------------------------------------------------------
function CharArt.Cone(nvg, x, y, s, a, rot)
    local h, w = 0.72 * s, 0.42 * s
    nvgSave(nvg)
    nvgTranslate(nvg, x, y)
    if rot and rot ~= 0 then nvgRotate(nvg, rot) end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, -w * 0.62, -h * 0.08, w * 1.24, h * 0.1, h * 0.03)
    nvgFillColor(nvg, col(PAL.cone, a, 0.8)); nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, -w / 2, 0); nvgLineTo(nvg, -w * 0.1, -h); nvgLineTo(nvg, w * 0.1, -h); nvgLineTo(nvg, w / 2, 0)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col(PAL.cone, a)); nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, -w * 0.34, -h * 0.32); nvgLineTo(nvg, -w * 0.22, -h * 0.6); nvgLineTo(nvg, w * 0.22, -h * 0.6); nvgLineTo(nvg, w * 0.34, -h * 0.32)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, Art.clamp255(240 * a))); nvgFill(nvg)
    if s > 14 then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, -w / 2, 0); nvgLineTo(nvg, -w * 0.1, -h); nvgLineTo(nvg, w * 0.1, -h); nvgLineTo(nvg, w / 2, 0)
        nvgClosePath(nvg)
        inkStroke(nvg, max(1, s * 0.03), a)
    end
    nvgRestore(nvg)
end

function CharArt.Tree(nvg, x, y, s, variant)
    local h = (2.6 + variant * 0.6) * s
    nvgBeginPath(nvg); nvgRect(nvg, x - s * 0.12, y - h * 0.45, s * 0.24, h * 0.45)
    nvgFillColor(nvg, col({ 132, 92, 60, 255 })); nvgFill(nvg)
    local c = variant == 1 and { 86, 160, 80, 255 } or { 98, 174, 88, 255 }
    fillCircle(nvg, x, y - h * 0.62, h * 0.3, col(c, 1, 0.85))
    fillCircle(nvg, x - h * 0.16, y - h * 0.5, h * 0.22, col(c))
    fillCircle(nvg, x + h * 0.17, y - h * 0.52, h * 0.21, col(c))
    fillCircle(nvg, x - h * 0.06, y - h * 0.75, h * 0.16, mixWhite(c, 0.18))
end

function CharArt.StopSign(nvg, x, y, s, a)
    local ph = 2.1 * s
    nvgBeginPath(nvg); nvgRect(nvg, x - s * 0.05, y - ph, s * 0.1, ph)
    nvgFillColor(nvg, col({ 180, 184, 192, 255 }, a)); nvgFill(nvg)
    local r = 0.42 * s
    local cy = y - ph
    nvgBeginPath(nvg)
    for i = 0, 7 do
        local ang = pi / 8 + i * pi / 4
        local px, py = x + cos(ang) * r, cy + sin(ang) * r
        if i == 0 then nvgMoveTo(nvg, px, py) else nvgLineTo(nvg, px, py) end
    end
    nvgClosePath(nvg)
    nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, Art.clamp255(255 * a))); nvgStrokeWidth(nvg, max(1, r * 0.1)); nvgStroke(nvg)
    if r > 6 then Art.TextPlain(nvg, x, cy + r * 0.04, "停", r * 1.05, PAL.text, a) end
end

--- 大鹅（侧面朝右）。opts: walk 走路计时, honk 是否在叫, fly 是否被撞飞
function CharArt.Goose(nvg, x, y, s, t, walk, honk, fly)
    local k = s * 0.9
    local bob = walk > 0 and abs(sin(walk * 9)) * k * 0.05 or 0
    nvgSave(nvg)
    nvgTranslate(nvg, x, y - bob)
    if fly then nvgRotate(nvg, sin(t * 18) * 0.6) end
    -- 脚
    if not fly then
        local ph = walk * 9
        for i = -1, 1, 2 do
            local fx = i * k * 0.12 + sin(ph + (i + 1)) * k * 0.08
            nvgBeginPath(nvg); nvgMoveTo(nvg, fx, -k * 0.28); nvgLineTo(nvg, fx, -k * 0.02)
            nvgStrokeColor(nvg, col({ 255, 150, 40, 255 })); nvgStrokeWidth(nvg, max(1, k * 0.05)); nvgStroke(nvg)
            nvgBeginPath(nvg); nvgEllipse(nvg, fx + k * 0.05, 0, k * 0.09, k * 0.035)
            nvgFillColor(nvg, col({ 255, 150, 40, 255 })); nvgFill(nvg)
        end
    end
    -- 身体
    nvgBeginPath(nvg); nvgEllipse(nvg, 0, -k * 0.42, k * 0.42, k * 0.24)
    nvgFillColor(nvg, col({ 252, 252, 250, 255 })); nvgFill(nvg); inkStroke(nvg, max(1, k * 0.035))
    -- 翅膀（被撞飞时乱扇）
    local wing = fly and sin(t * 40) * 0.5 or (honk and sin(t * 25) * 0.3 or 0)
    nvgSave(nvg)
    nvgTranslate(nvg, -k * 0.05, -k * 0.46)
    nvgRotate(nvg, -0.2 - wing)
    nvgBeginPath(nvg); nvgEllipse(nvg, -k * 0.08, 0, k * 0.26, k * 0.12)
    nvgFillColor(nvg, col({ 226, 228, 234, 255 })); nvgFill(nvg); inkStroke(nvg, max(1, k * 0.03))
    nvgRestore(nvg)
    -- 脖子 + 头
    local nx = honk and k * 0.42 or k * 0.3
    local ny = honk and -k * 0.82 or -k * 0.95
    nvgBeginPath(nvg); nvgMoveTo(nvg, k * 0.28, -k * 0.5); nvgQuadTo(nvg, k * 0.42, -k * 0.7, nx, ny)
    nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, k * 0.17); nvgStroke(nvg)
    nvgBeginPath(nvg); nvgMoveTo(nvg, k * 0.28, -k * 0.5); nvgQuadTo(nvg, k * 0.42, -k * 0.7, nx, ny)
    nvgStrokeColor(nvg, col({ 252, 252, 250, 255 })); nvgStrokeWidth(nvg, k * 0.12); nvgStroke(nvg)
    fillCircle(nvg, nx, ny, k * 0.1, col({ 252, 252, 250, 255 }))
    nvgBeginPath(nvg); nvgCircle(nvg, nx, ny, k * 0.1); inkStroke(nvg, max(1, k * 0.03))
    -- 喙（叫的时候张开）
    local open = honk and k * 0.05 or 0
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, nx + k * 0.07, ny - k * 0.03); nvgLineTo(nvg, nx + k * 0.26, ny - open); nvgLineTo(nvg, nx + k * 0.07, ny + k * 0.03)
    nvgClosePath(nvg)
    nvgFillColor(nvg, col({ 255, 150, 40, 255 })); nvgFill(nvg)
    if honk then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, nx + k * 0.07, ny + k * 0.02); nvgLineTo(nvg, nx + k * 0.24, ny + open * 1.6); nvgLineTo(nvg, nx + k * 0.07, ny + k * 0.05)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col({ 230, 120, 30, 255 })); nvgFill(nvg)
    end
    fillCircle(nvg, nx + k * 0.02, ny - k * 0.03, max(1, k * 0.025), col(PAL.ink))
    -- 生气的眉毛
    nvgBeginPath(nvg); nvgMoveTo(nvg, nx - k * 0.04, ny - k * 0.09); nvgLineTo(nvg, nx + k * 0.07, ny - k * 0.05)
    nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, max(1, k * 0.025)); nvgStroke(nvg)
    nvgRestore(nvg)
end

return CharArt
