-- CharArt.lua
-- 角色与道具（PNG 精灵优先 + NanoVG 程序化矢量兜底）：
--   7 名学员半身像、方向盘+双手、脚部特写、大鹅、雪糕筒、树、停车牌、电动车、公交车。

local Config = require("game/Config")
local Art = require("game/Art")
local AssetLoader = require("game/AssetLoader")

local CharArt = {}
local NO_OPTS = {}
local PAL = Config.PAL
local col, mixWhite, fillCircle, inkStroke = Art.col, Art.mixWhite, Art.FillCircle, Art.InkStroke
local sin, cos, pi, min, max, abs = math.sin, math.cos, math.pi, math.min, math.max, math.abs

local CURLS_BACK = {}
for i = 0, 10 do
    local a = pi * 0.92 + i * (pi * 1.16 / 10)
    CURLS_BACK[#CURLS_BACK + 1] = { cos(a) * 1.0, sin(a) * 0.98 - 0.05 }
end
local CURLS_FRONT = { { -0.62, -0.62 }, { -0.3, -0.78 }, { 0.02, -0.82 }, { 0.34, -0.78 }, { 0.64, -0.6 } }
local FLOWERS = { { -1.45, 2.3 }, { -0.85, 2.85 }, { 0.75, 2.4 }, { 1.4, 2.95 }, { -1.75, 3.1 }, { 1.0, 1.75 }, { -0.95, 1.7 } }

local AUNTIE_SPRITES = {
    hum     = "image/auntie/face_hum.png",
    focus   = "image/auntie/face_focus.png",
    nervous = "image/auntie/face_nervous.png",
    panic   = "image/auntie/face_panic.png",
    freeze  = "image/auntie/face_freeze.png",
    proud   = "image/auntie/face_proud.png",
    happy   = "image/auntie/face_happy.png",
    annoyed = "image/auntie/face_annoyed.png",
    dizzy   = "image/auntie/face_dizzy.png",
    cry     = "image/auntie/face_cry.png",
}

local PANIC_FACES = { panic = true, freeze = true, dizzy = true, cry = true, annoyed = true }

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

local function drawComicOverlay(nvg, cx, hy, s, face, t, a)
    if face == "hum" then
        for i = 0, 1 do
            local k = (t * 0.8 + i * 0.5) % 1
            musicNote(nvg, cx + s * (1.05 + i * 0.35), hy - s * (0.4 + k * 0.9), s * 0.24, a * (1 - k))
        end
    elseif face == "focus" then
        local bx, by = cx + s * 1.02, hy - s * 0.62
        fillCircle(nvg, bx, by, s * 0.17, col(PAL.perfect, a * 0.92))
        Art.TextPlain(nvg, bx, by, "!", max(10, s * 0.24), PAL.ink, a)
    elseif face == "nervous" then
        local drop = (t * 0.9 % 1) * s * 0.22
        sweat(nvg, cx + s * 0.96, hy - s * 0.38 + drop, s * 0.18, a)
        sweat(nvg, cx - s * 0.96, hy - s * 0.28 + ((t * 0.9 + 0.45) % 1) * s * 0.2, s * 0.14, a * 0.9)
        -- 额角急躁漫画线（全员通用，强化慌乱感）
        for side = -1, 1, 2 do
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx + side * s * 0.72, hy - s * 0.86)
            nvgLineTo(nvg, cx + side * s * 0.96, hy - s * 1.04)
            nvgMoveTo(nvg, cx + side * s * 0.86, hy - s * 0.72)
            nvgLineTo(nvg, cx + side * s * 1.12, hy - s * 0.78)
            nvgStrokeColor(nvg, col(PAL.bad, a * 0.9)); nvgStrokeWidth(nvg, max(1.5, s * 0.06)); nvgStroke(nvg)
        end
    elseif face == "panic" then
        sweat(nvg, cx + s * 0.98, hy - s * 0.35 + (t * 0.6 % 1) * s * 0.2, s * 0.19, a)
    elseif face == "proud" then
        Art.StarPath(nvg, cx + s * 1.05, hy - s * 0.7, s * 0.2)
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
-- 7 名学员通用半身像入口（PNG 优先 + 动画叠加 + 程序化兜底）
---------------------------------------------------------------------------
function CharArt.StudentPortrait(nvg, studentKey, cx, cy, s, face, t, opts)
    opts = opts or NO_OPTS
    local a = opts.alpha or 1
    local shakeX = 0
    if face == "panic" then shakeX = sin(t * 60) * s * 0.04
    elseif face == "freeze" then shakeX = sin(t * 90) * s * 0.015
    elseif face == "nervous" then shakeX = sin(t * 32) * s * 0.018 end
    local bob = (face == "hum") and sin(t * 5) * s * 0.03 or 0
    local px, py = cx + shakeX, cy + bob

    local spritePath = nil
    if studentKey == "auntie" or studentKey == nil then
        spritePath = AUNTIE_SPRITES[face] or AUNTIE_SPRITES.hum
    else
        local suffix = PANIC_FACES[face] and "_panic.png" or "_normal.png"
        spritePath = "image/students/" .. studentKey .. suffix
    end

    -- 半身像整框按 s 映射到 (cx, cy) 对齐：头中心在 cy，肩底在 cy + 2.5*s
    local box = s * 3.8
    if AssetLoader.DrawSprite(nvg, spritePath, px - box * 0.5, py - box * 0.44, box, box, { alpha = a }) then
        drawComicOverlay(nvg, px, py, s, face, t, a)
        return
    end

    -- 兜底：无图时走程序化矢量（保证任何环境下都有清晰形象）
    CharArt.AuntieProcedural(nvg, cx, cy, s, face, t, opts, studentKey)
end

function CharArt.Auntie(nvg, cx, cy, s, face, t, opts)
    CharArt.StudentPortrait(nvg, "auntie", cx, cy, s, face, t, opts)
end

function CharArt.AuntieProcedural(nvg, cx, cy, s, face, t, opts, studentKey)
    opts = opts or NO_OPTS
    local a = opts.alpha or 1
    local gaze = opts.gaze or -1
    local shakeX = 0
    if face == "panic" then shakeX = sin(t * 60) * s * 0.04
    elseif face == "freeze" then shakeX = sin(t * 90) * s * 0.015 end
    cx = cx + shakeX
    local hy = cy + ((face == "proud") and -s * 0.04 or 0) + ((face == "hum") and sin(t * 5) * s * 0.03 or 0)

    local blouseCol = PAL.blouse
    local hairCol = PAL.hair
    if studentKey == "delivery" then blouseCol = { 245, 198, 44, 255 }; hairCol = { 62, 44, 34, 255 }
    elseif studentKey == "racer" then blouseCol = { 214, 48, 48, 255 }; hairCol = { 96, 56, 40, 255 }
    elseif studentKey == "streamer" then blouseCol = { 244, 152, 186, 255 }; hairCol = { 108, 66, 52, 255 }
    elseif studentKey == "nerd" then blouseCol = { 90, 140, 200, 255 }; hairCol = { 38, 40, 48, 255 }
    elseif studentKey == "rich" then blouseCol = { 42, 46, 58, 255 }; hairCol = { 76, 52, 36, 255 }
    elseif studentKey == "grandpa" then blouseCol = { 196, 174, 140, 255 }; hairCol = { 232, 234, 240, 255 } end

    if not opts.noBody then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 2.2, cy + s * 3.6)
        nvgBezierTo(nvg, cx - s * 2.1, cy + s * 1.9, cx - s * 1.6, cy + s * 1.3, cx - s * 0.6, cy + s * 1.2)
        nvgLineTo(nvg, cx + s * 0.6, cy + s * 1.2)
        nvgBezierTo(nvg, cx + s * 1.6, cy + s * 1.3, cx + s * 2.1, cy + s * 1.9, cx + s * 2.2, cy + s * 3.6)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(blouseCol, a)); nvgFill(nvg); inkStroke(nvg, max(1.5, s * 0.07), a)
        if not studentKey or studentKey == "auntie" then
            for _, f in ipairs(FLOWERS) do
                local fx, fy = cx + f[1] * s, cy + f[2] * s
                fillCircle(nvg, fx, fy, s * 0.12, col(PAL.text, a * 0.85))
                fillCircle(nvg, fx, fy, s * 0.05, col(PAL.gold, a))
            end
        end
    end

    local puff = (face == "panic") and 1.12 or 1.0
    local hairC = col(hairCol, a)
    for _, c in ipairs(CURLS_BACK) do
        fillCircle(nvg, cx + c[1] * s * puff, hy + c[2] * s * puff, s * 0.42 * puff, hairC)
    end
    fillCircle(nvg, cx, hy - s * 0.15, s * 1.05 * puff, hairC)

    for side = -1, 1, 2 do
        fillCircle(nvg, cx + side * s * 0.92, hy + s * 0.14, s * 0.22, col(PAL.skin, a))
        fillCircle(nvg, cx + side * s * 0.92, hy + s * 0.34, s * 0.13, col(PAL.gold, a))
    end
    nvgBeginPath(nvg); nvgEllipse(nvg, cx, hy + s * 0.08, s * 0.94, s * 0.96)
    local skinCol = (face == "freeze") and { 226, 220, 236, 255 } or PAL.skin
    nvgFillColor(nvg, col(skinCol, a)); nvgFill(nvg); inkStroke(nvg, max(1.5, s * 0.065), a)
    for _, c in ipairs(CURLS_FRONT) do
        fillCircle(nvg, cx + c[1] * s * puff, hy + c[2] * s * puff, s * 0.3 * puff, hairC)
    end

    local ey, ex, er = hy + s * 0.02, s * 0.34, s * 0.13
    local ink = col(PAL.ink, a)
    if face == "hum" or face == "proud" or face == "happy" then
        eyeArc(nvg, cx - ex, ey, er * 1.35, true, a)
        eyeArc(nvg, cx + ex, ey, er * 1.35, true, a)
    elseif face == "cry" then
        eyeArc(nvg, cx - ex, ey, er * 1.35, false, a)
        eyeArc(nvg, cx + ex, ey, er * 1.35, false, a)
    elseif face == "dizzy" then
        spiral(nvg, cx - ex, ey, er * 1.3, t, a); spiral(nvg, cx + ex, ey, er * 1.3, t, a)
    elseif face == "panic" or face == "freeze" then
        for side = -1, 1, 2 do
            fillCircle(nvg, cx + side * ex, ey, er * 1.65, col({ 255, 255, 255, 255 }, a))
            nvgBeginPath(nvg); nvgCircle(nvg, cx + side * ex, ey, er * 1.65); inkStroke(nvg, max(1.2, s * 0.05), a)
            fillCircle(nvg, cx + side * ex, ey, er * 0.45, ink)
        end
    else
        for side = -1, 1, 2 do
            fillCircle(nvg, cx + side * ex + gaze * s * 0.06, ey, er * 0.8, ink)
        end
    end

    local my = hy + s * 0.56
    local lips = col(PAL.lips, a)
    if face == "panic" or face == "cry" then
        nvgBeginPath(nvg); nvgEllipse(nvg, cx, my + s * 0.05, s * 0.22, s * 0.2)
        nvgFillColor(nvg, col({ 120, 20, 40, 255 }, a)); nvgFill(nvg)
    else
        nvgBeginPath(nvg); nvgMoveTo(nvg, cx - s * 0.16, my); nvgLineTo(nvg, cx + s * 0.16, my)
        nvgStrokeColor(nvg, lips); nvgStrokeWidth(nvg, max(1.5, s * 0.08)); nvgStroke(nvg)
    end
    drawComicOverlay(nvg, cx, hy, s, face, t, a)
end

---------------------------------------------------------------------------
-- 方向盘 + 双手（支持教练抢方向盘时的旋转偏角）
---------------------------------------------------------------------------
function CharArt.Wheel(nvg, cx, cy, s, face, t, steerAngle)
    local shake = (face == "panic") and sin(t * 50) * s * 0.05 or 0
    local rot = (steerAngle or 0) * 0.65
    nvgSave(nvg)
    nvgTranslate(nvg, cx + shake, cy)
    nvgRotate(nvg, rot)
    local ww, wh = s * 3.4, s * 1.7
    if AssetLoader.DrawSprite(nvg, "image/cabin/wheel_hands.png", -ww * 0.5, -wh * 0.5, ww, wh) then
        nvgRestore(nvg)
        return
    end
    nvgBeginPath(nvg); nvgEllipse(nvg, 0, 0, s * 1.45, s * 0.55)
    nvgStrokeColor(nvg, col({ 36, 36, 44, 255 })); nvgStrokeWidth(nvg, s * 0.26); nvgStroke(nvg)
    nvgBeginPath(nvg); nvgMoveTo(nvg, -s * 1.3, s * 0.1); nvgLineTo(nvg, s * 1.3, s * 0.1)
    nvgStrokeColor(nvg, col({ 36, 36, 44, 255 })); nvgStrokeWidth(nvg, s * 0.16); nvgStroke(nvg)
    for side = -1, 1, 2 do
        nvgBeginPath(nvg); nvgEllipse(nvg, side * s * 1.12, -s * 0.32, s * 0.3, s * 0.24)
        nvgFillColor(nvg, col(PAL.skin)); nvgFill(nvg); inkStroke(nvg, max(1.2, s * 0.06))
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 脚部特写
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- 脚部特写：自动挡教练车，只有「刹车」一个踏板（教练靠副刹，学员靠这一脚）
-- footX 语义：0 = 脚在刹车上方（正确），1 = 脚离开刹车（去摸别的地方 / 悬空）
---------------------------------------------------------------------------
function CharArt.FootCam(nvg, x, y, w, h, st, t, hint)
    if not AssetLoader.DrawSprite(nvg, "image/foot/footwell_bg.png", x, y, w, h, { fit = "cover", radius = 12 }) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 12)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, col({ 34, 36, 46, 255 }), col({ 22, 24, 30, 255 })))
        nvgFill(nvg)
    end

    -- 刹车踏板居中偏左，脚在它上方或向右挪开
    local pedalCx = x + w * 0.42
    local pw, ph = w * 0.30, h * 0.34
    local px, py = pedalCx - pw * 0.5, y + h * 0.30
    local offBrake = st.footX or 0
    local pressed = (1 - min(1, offBrake)) * (st.press or 0)
    local sq = 1 - pressed * 0.14

    if pressed > 0.4 then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, px - 8, py - 8, pw + 16, ph + 16, 10)
        nvgFillColor(nvg, col(PAL.good, 0.30 + 0.25 * sin(t * 14))); nvgFill(nvg)
    end
    if not AssetLoader.DrawSprite(nvg, "image/foot/pedal_brake.png", px + pw * (1 - sq) * 0.5, py + ph * (1 - sq), pw * sq, ph * sq) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, px + pw * (1 - sq) * 0.5, py + ph * (1 - sq), pw * sq, ph * sq, 6)
        nvgFillColor(nvg, col({ 150, 154, 164, 255 }, 1, 1 - pressed * 0.3)); nvgFill(nvg)
        inkStroke(nvg, 1.6)
    end
    Art.TextPlain(nvg, pedalCx, y + h * 0.16, "刹车", 12, pressed > 0.4 and PAL.good or PAL.textDim, 1)

    -- 脚：在刹车上时压下，离开时向右挪
    local footPx = pedalCx + offBrake * w * 0.34
    local lift = (1 - (st.press or 0)) * (1 - min(1, offBrake) * 0.5)
    local sc = 1 + lift * 0.1
    local fw, fh = w * 0.34 * sc, h * 0.64 * sc
    local fy = y + h * 0.40 - lift * h * 0.04
    local footSpr = (pressed > 0.45) and "image/foot/foot_press.png" or "image/foot/foot_hover.png"
    if not AssetLoader.DrawSprite(nvg, footSpr, footPx - fw * 0.5, fy, fw, fh) then
        local sl, sw2 = h * 0.42 * sc, w * 0.15 * sc
        local sy = y + h * 0.46 - lift * h * 0.04
        nvgBeginPath(nvg); nvgEllipse(nvg, footPx, sy, sw2 * 0.5, sl * 0.45)
        nvgFillColor(nvg, col({ 236, 64, 96, 255 })); nvgFill(nvg); inkStroke(nvg, 1.2)
    end

    -- 离开刹车的方向提示（这是最关键的预警信号）
    if offBrake > 0.45 then
        local a = 0.45 + 0.45 * sin(t * 12)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, footPx + fw * 0.42, fy + fh * 0.5)
        nvgLineTo(nvg, footPx + fw * 0.42 + 16, fy + fh * 0.5)
        nvgStrokeColor(nvg, col(PAL.bad, a)); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, footPx + fw * 0.42 + 22, fy + fh * 0.5)
            ; nvgLineTo(nvg, footPx + fw * 0.42 + 14, fy + fh * 0.5 - 7)
            ; nvgLineTo(nvg, footPx + fw * 0.42 + 14, fy + fh * 0.5 + 7)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.bad, a)); nvgFill(nvg)
    end

    if hint > 0 then
        local k = 0.5 + 0.5 * sin(t * 10)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, x - 2, y - 2, w + 4, h + 4, 13)
        nvgStrokeColor(nvg, col(PAL.perfect, min(1, hint) * (0.5 + 0.5 * k))); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
        Art.Text(nvg, x + w / 2, y + h * 0.52, "看脚！", 22, PAL.perfect, min(1, hint))
    elseif st.footState == "search" or st.footState == "hesitate" or st.footState == "freeze" or st.footState == "gas" then
        local label, bgCol, txtCol, alpha
        if st.footState == "search" then
            label = "脚在找刹车!"
            bgCol, txtCol = PAL.bad, PAL.text
            alpha = 0.72 + 0.28 * sin(t * 16)
        elseif st.footState == "hesitate" then
            label = "犹豫中…"
            bgCol, txtCol = PAL.warn, PAL.ink
            alpha = 0.85
        elseif st.footState == "freeze" then
            label = "腿僵了!"
            bgCol, txtCol = PAL.skyTop, PAL.ink
            alpha = 0.92
        else
            label = "脚离开刹车了!"
            bgCol, txtCol = PAL.bad, PAL.text
            alpha = 0.82 + 0.18 * sin(t * 18)
        end
        local lw, lh = min(w - 14, Art.TextWidth(label, 11) + 18), 19
        local lx, ly = x + (w - lw) * 0.5, y + h - lh - 5
        nvgBeginPath(nvg); nvgRoundedRect(nvg, lx, ly, lw, lh, lh * 0.5)
        nvgFillColor(nvg, col(bgCol, alpha)); nvgFill(nvg)
        nvgStrokeColor(nvg, col(PAL.ink, 0.85)); nvgStrokeWidth(nvg, 1.2); nvgStroke(nvg)
        Art.TextPlain(nvg, x + w * 0.5, ly + lh * 0.5, label, 11, txtCol, 1)
    end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, 12)
    nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
end




---------------------------------------------------------------------------
-- 场地道具（PNG 优先 + 程序化兜底）
---------------------------------------------------------------------------
function CharArt.Cone(nvg, x, y, s, a, rot)
    local sz = 0.85 * s
    local spr = (rot and abs(rot) > 0.2) and "image/prop/cone_fallen.png" or "image/prop/cone.png"
    if AssetLoader.DrawSprite(nvg, spr, x - sz * 0.5, y - sz * 0.92, sz, sz, { alpha = a or 1, rot = rot }) then
        return
    end
    local h, w = 0.72 * s, 0.42 * s
    nvgSave(nvg)
    nvgTranslate(nvg, x, y)
    if rot and rot ~= 0 then nvgRotate(nvg, rot) end
    nvgBeginPath(nvg); nvgMoveTo(nvg, -w / 2, 0); nvgLineTo(nvg, -w * 0.1, -h); nvgLineTo(nvg, w * 0.1, -h); nvgLineTo(nvg, w / 2, 0); nvgClosePath(nvg)
    nvgFillColor(nvg, col(PAL.cone, a)); nvgFill(nvg)
    nvgRestore(nvg)
end

function CharArt.Tree(nvg, x, y, s, variant)
    local h = (2.6 + variant * 0.6) * s
    local spr = (variant == 1) and "image/prop/tree_b.png" or "image/prop/tree_a.png"
    if AssetLoader.DrawSprite(nvg, spr, x - h * 0.48, y - h * 0.96, h * 0.96, h * 0.96) then
        return
    end
    nvgBeginPath(nvg); nvgRect(nvg, x - s * 0.12, y - h * 0.45, s * 0.24, h * 0.45)
    nvgFillColor(nvg, col({ 132, 92, 60, 255 })); nvgFill(nvg)
    local c = variant == 1 and { 86, 160, 80, 255 } or { 98, 174, 88, 255 }
    fillCircle(nvg, x, y - h * 0.62, h * 0.3, col(c, 1, 0.85))
    fillCircle(nvg, x - h * 0.16, y - h * 0.5, h * 0.22, col(c))
    fillCircle(nvg, x + h * 0.17, y - h * 0.52, h * 0.21, col(c))
end

function CharArt.StopSign(nvg, x, y, s, a)
    local ph = 2.1 * s
    local w = 1.05 * s
    if AssetLoader.DrawSprite(nvg, "image/prop/stop_sign.png", x - w * 0.5, y - ph, w, ph, { alpha = a or 1 }) then
        if s > 12 then Art.TextPlain(nvg, x, y - ph * 0.72, "停", max(10, s * 0.38), PAL.text, a or 1) end
        return
    end
    nvgBeginPath(nvg); nvgRect(nvg, x - s * 0.05, y - ph, s * 0.1, ph)
    nvgFillColor(nvg, col({ 180, 184, 192, 255 }, a)); nvgFill(nvg)
    local r = 0.42 * s
    fillCircle(nvg, x, y - ph, r, col(PAL.bad, a))
    if r > 6 then Art.TextPlain(nvg, x, y - ph, "停", r * 1.05, PAL.text, a) end
end

function CharArt.Goose(nvg, x, y, s, t, walk, honk, fly)
    local k = s * 1.15
    local bob = walk > 0 and abs(sin(walk * 9)) * k * 0.05 or 0
    local spr = fly and "image/prop/goose_fly.png" or (honk and "image/prop/goose_honk.png" or "image/prop/goose_walk.png")
    local rot = fly and sin(t * 18) * 0.45 or 0
    if AssetLoader.DrawSprite(nvg, spr, x - k * 0.5, y - k * 0.94 - bob, k, k, { rot = rot }) then
        return
    end
    nvgSave(nvg)
    nvgTranslate(nvg, x, y - bob)
    nvgBeginPath(nvg); nvgEllipse(nvg, 0, -k * 0.42, k * 0.36, k * 0.22)
    nvgFillColor(nvg, col({ 252, 252, 250, 255 })); nvgFill(nvg); inkStroke(nvg, max(1, k * 0.035))
    fillCircle(nvg, k * 0.25, -k * 0.75, k * 0.12, col({ 252, 252, 250, 255 }))
    nvgRestore(nvg)
end

function CharArt.EBike(nvg, x, y, s, a)
    local sz = 1.45 * s
    if AssetLoader.DrawSprite(nvg, "image/prop/ebike.png", x - sz * 0.5, y - sz * 0.94, sz, sz, { alpha = a or 1 }) then
        return
    end
    fillCircle(nvg, x, y - sz * 0.45, sz * 0.35, col(PAL.gold, a)); inkStroke(nvg, 2, a)
end

function CharArt.Bus(nvg, x, y, s, a)
    local sz = 2.6 * s
    if AssetLoader.DrawSprite(nvg, "image/prop/bus.png", x - sz * 0.5, y - sz * 0.94, sz, sz, { alpha = a or 1 }) then
        return
    end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x - sz * 0.45, y - sz * 0.85, sz * 0.9, sz * 0.85, 8)
    nvgFillColor(nvg, col({ 64, 148, 224, 255 }, a)); nvgFill(nvg); inkStroke(nvg, 2, a)
end

---------------------------------------------------------------------------
-- 行人（斑马线上横穿的路人）
---------------------------------------------------------------------------
function CharArt.Pedestrian(nvg, x, y, s, walk, t)
    local k = s * 1.05
    local bob = abs(sin(walk * 7)) * k * 0.05
    local leg = sin(walk * 7) * k * 0.16
    nvgSave(nvg)
    nvgTranslate(nvg, x, y - bob)
    Art.SoftShadow(nvg, 0, bob, k * 0.32, k * 0.09, 0.7)
    -- 腿
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, -k * 0.12, -k * 0.42); nvgLineTo(nvg, -k * 0.12 - leg, -k * 0.02)
    nvgMoveTo(nvg, k * 0.12, -k * 0.42); nvgLineTo(nvg, k * 0.12 + leg, -k * 0.02)
    nvgStrokeColor(nvg, col({ 62, 70, 96, 255 })); nvgStrokeWidth(nvg, max(1.6, k * 0.13)); nvgStroke(nvg)
    -- 身体
    nvgBeginPath(nvg); nvgRoundedRect(nvg, -k * 0.26, -k * 1.0, k * 0.52, k * 0.62, k * 0.2)
    nvgFillColor(nvg, col({ 214, 64, 74, 255 })); nvgFill(nvg); inkStroke(nvg, max(1, k * 0.06))
    -- 头
    fillCircle(nvg, 0, -k * 1.22, k * 0.24, col(PAL.skin))
    nvgBeginPath(nvg); nvgCircle(nvg, 0, -k * 1.22, k * 0.24); inkStroke(nvg, max(1, k * 0.06))
    fillCircle(nvg, 0, -k * 1.34, k * 0.2, col({ 72, 52, 44, 255 }))
    nvgRestore(nvg)
end

return CharArt
