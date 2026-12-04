-- TopDownArt.lua
-- 科目二场地正俯视渲染器（倒车入库 / 侧方停车 / 坡道定点 / S弯）：优先使用 coach_car_top.png + 程序化兜底。

local Config = require("game/Config")
local Art = require("game/Art")
local AssetLoader = require("game/AssetLoader")

local TopDownArt = {}
local PAL = Config.PAL
local col, inkStroke = Art.col, Art.InkStroke
local sin, cos, min, max, abs = math.sin, math.cos, math.min, math.max, math.abs

local MANEUVER_TITLE = {
    reverse_bay = "科目二 · 倒车入库",
    parallel    = "科目二 · 侧方停车",
    slope       = "科目二 · 坡道定点",
    scurve      = "科目二 · 曲线行驶",
}

function TopDownArt.Draw(nvg, l, d, t, opts)
    opts = opts or {}
    local x, y, w, h = l.x, l.y, l.w, l.h
    nvgSave(nvg)
    nvgScissor(nvg, x, y, w, h)

    -- 阳光草地边界 + 沥青场地
    nvgBeginPath(nvg); nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, col(PAL.grass)); nvgFill(nvg)

    local padX, padY = 14, 14
    local fx, fy, fw, fh = x + padX, y + padY, w - padX * 2, h - padY * 2
    nvgBeginPath(nvg); nvgRoundedRect(nvg, fx, fy, fw, fh, 12)
    nvgFillColor(nvg, col(PAL.asphalt)); nvgFill(nvg)
    nvgStrokeColor(nvg, col(PAL.lineYellow)); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)

    local s2 = d and d.subject2 or {}
    local maneuver = s2.maneuver or "reverse_bay"
    local scale = min(fw / 12, fh / 15)
    local ox, oy = x + w * 0.5, y + h * 0.56

    local function toScreen(wx, wy)
        return ox + wx * scale, oy - wy * scale
    end

    -- 绘制科目二黄线库位/标线
    if maneuver == "reverse_bay" or maneuver == "parallel" then
        local bw = (maneuver == "reverse_bay") and 2.8 or 2.4
        local bh = (maneuver == "reverse_bay") and 5.4 or 6.0
        local bx, by = toScreen((s2.bayX or 1.6) - bw / 2, (s2.bayY or 0) + bh / 2)
        nvgBeginPath(nvg); nvgRect(nvg, bx, by, bw * scale, bh * scale)
        nvgFillColor(nvg, Art.rgba(250, 206, 60, 26)); nvgFill(nvg)
        nvgStrokeColor(nvg, col(PAL.lineYellow)); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)
        Art.TextPlain(nvg, bx + bw * scale * 0.5, by + bh * scale * 0.5, "P", max(20, scale * 1.4), PAL.lineYellow, 0.45)
    elseif maneuver == "slope" then
        local sx0, sy0 = toScreen(-2.6, 1.5)
        nvgBeginPath(nvg); nvgRect(nvg, sx0, sy0, 5.2 * scale, 5.5 * scale)
        nvgFillColor(nvg, Art.rgba(108, 112, 124, 255)); nvgFill(nvg)
        nvgBeginPath(nvg); nvgMoveTo(nvg, sx0, sy0 + 2.2 * scale); nvgLineTo(nvg, sx0 + 5.2 * scale, sy0 + 2.2 * scale)
        nvgStrokeColor(nvg, col(PAL.lineYellow)); nvgStrokeWidth(nvg, 4); nvgStroke(nvg)
        Art.TextPlain(nvg, sx0 + 2.6 * scale, sy0 + 1.4 * scale, "定点线", 13, PAL.lineYellow, 0.9)
    else -- scurve
        nvgBeginPath(nvg)
        for i = 0, 12 do
            local u = i / 12
            local px, py = toScreen(sin(u * 4.2) * 2.1, -6 + u * 12)
            if i == 0 then nvgMoveTo(nvg, px, py) else nvgLineTo(nvg, px, py) end
        end
        nvgStrokeColor(nvg, col(PAL.lineYellow)); nvgStrokeWidth(nvg, max(18, scale * 2.2)); nvgStroke(nvg)
        nvgBeginPath(nvg)
        for i = 0, 12 do
            local u = i / 12
            local px, py = toScreen(sin(u * 4.2) * 2.1, -6 + u * 12)
            if i == 0 then nvgMoveTo(nvg, px, py) else nvgLineTo(nvg, px, py) end
        end
        nvgStrokeColor(nvg, col(PAL.asphaltDk)); nvgStrokeWidth(nvg, max(12, scale * 1.7)); nvgStroke(nvg)
    end

    -- 四角雪糕筒
    local corners = { { -3.8, -5.5 }, { 3.8, -5.5 }, { -3.8, 5.0 }, { 3.8, 5.0 } }
    for _, c in ipairs(corners) do
        local cxp, cyp = toScreen(c[1], c[2])
        if not AssetLoader.DrawSprite(nvg, "image/prop/cone.png", cxp - 12, cyp - 14, 24, 24) then
            Art.FillCircle(nvg, cxp, cyp, 7, col(PAL.cone)); inkStroke(nvg, 1.5)
        end
    end

    -- 俯视教练车
    local carX, carY = toScreen(s2.carX or -1.4, s2.carY or -3.0)
    local cw, ch = scale * 2.0, scale * 4.2
    local yaw = s2.carYaw or 0
    nvgSave(nvg)
    nvgTranslate(nvg, carX, carY)
    nvgRotate(nvg, yaw)
    if not AssetLoader.DrawSprite(nvg, "image/car/coach_car_top.png", -cw * 0.55, -ch * 0.55, cw * 1.1, ch * 1.1) then
        nvgBeginPath(nvg); nvgRoundedRect(nvg, -cw * 0.5, -ch * 0.5, cw, ch, 8)
        nvgFillColor(nvg, col(PAL.carWhite)); nvgFill(nvg); inkStroke(nvg, 2)
        nvgBeginPath(nvg); nvgRect(nvg, -cw * 0.45, -ch * 0.12, cw * 0.9, ch * 0.24)
        nvgFillColor(nvg, col(PAL.glass)); nvgFill(nvg)
        nvgBeginPath(nvg); nvgRoundedRect(nvg, -cw * 0.25, -ch * 0.08, cw * 0.5, ch * 0.14, 3)
        nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg)
    end
    nvgRestore(nvg)

    -- 抢方向盘纠偏引导箭头
    if d and d.car and abs(d.car.steerBias or 0) > 0.12 then
        local dir = d.car.steerBias > 0 and -1 or 1
        local ax = carX + dir * (cw * 0.9)
        nvgBeginPath(nvg); nvgArc(nvg, carX, carY, cw * 0.85, -1.2, 1.2, dir > 0 and NVG_CW or NVG_CCW)
        nvgStrokeColor(nvg, col(PAL.perfect, 0.6 + 0.4 * sin(t * 10))); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)
        Art.Text(nvg, ax, carY - ch * 0.4, dir > 0 and "◀ 修方向" or "修方向 ▶", 13, PAL.perfect, 1)
    end

    -- 顶部标签与实时库边距
    local tag = opts.tagText or MANEUVER_TITLE[maneuver] or "科目二"
    local tw = Art.TextWidth(tag, 12) + 28
    AssetLoader.DrawNineSlice(nvg, "pill", x + 10, y + 10, tw, 26, 0.92)
    Art.TextPlain(nvg, x + 10 + tw * 0.5, y + 23, tag, 12, PAL.text, 1)

    local clr = s2.clearance or 0.5
    local clrText = string.format("边距 %.2fm", clr)
    local cw2 = Art.TextWidth(clrText, 12) + 28
    AssetLoader.DrawNineSlice(nvg, "pill", x + 10, y + 40, cw2, 24, 0.9)
    Art.TextPlain(nvg, x + 10 + cw2 * 0.5, y + 52, clrText, 12, clr < 0.25 and PAL.bad or PAL.good, 1)

    -- 结算横幅（含闪红/闪金）
    if d and d.banner and d.banner.t > 0 and d.banner.text then
        local b = d.banner
        local a = min(1, b.t * 3)
        local bw = min(w - 32, Art.TextWidth(b.text, 22) + 40)
        AssetLoader.DrawNineSlice(nvg, "card", x + (w - bw) * 0.5, y + h * 0.34, bw, 56, a)
        Art.Text(nvg, x + w * 0.5, y + h * 0.34 + 28, b.text, 22, b.color, a)
    end

    nvgRestore(nvg)
end

return TopDownArt
