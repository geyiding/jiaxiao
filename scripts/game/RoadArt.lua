-- RoadArt.lua
-- 上半屏路况（2.5D 俯视追尾视角）：集成 sky_strip.png / coach_car.png / 路口信号灯 / 天气滤镜 / 电动车与公交突发道具。

local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")
local AssetLoader = require("game/AssetLoader")

local RoadArt = {}
local PAL = Config.PAL
local col, fillCircle, inkStroke = Art.col, Art.FillCircle, Art.InkStroke
local floor, sin, cos, min, max = math.floor, math.sin, math.cos, math.min, math.max

local THETA = math.rad(22)
local SIN_T, COS_T, TAN_T = sin(THETA), cos(THETA), math.tan(THETA)
local HC = 7.0
local Z_FRONT = 8.0
local Z_REAR = Z_FRONT - Config.CAR_LEN
local Z_NEAR = 1.5
local Z_FAR = 140
local PROP_SCALE = 1.5

local cx, cy0, Fp, hy, carS = 0, 0, 1, 0, 0

local function zcOf(h, z)
    local zc = (HC - h) * SIN_T + z * COS_T
    if zc < 0.3 then zc = 0.3 end
    return zc
end

local function P(x, h, z)
    local zc = zcOf(h, z)
    local yc = (h - HC) * COS_T + z * SIN_T
    return cx + Fp * x / zc, cy0 - Fp * yc / zc
end
RoadArt.P = P

local function Sc(h, z) return Fp / zcOf(h, z) end
RoadArt.Sc = Sc

local function zOf(s) return s - carS + Z_FRONT end

local function Yr(h, z) return ((h - HC) * COS_T + z * SIN_T) / zcOf(h, z) end

function RoadArt.SetupCam(l, d)
    cx = l.x + l.w / 2
    local yRear, yDecide = Yr(0, Z_REAR), Yr(0, Z_FRONT + Config.DECIDE_DIST)
    Fp = min(0.70 * l.h / (yDecide - yRear), 0.34 * l.w * zcOf(0, Z_REAR) / (2 * Config.CAR_HALF_W))
    cy0 = l.y + 0.95 * l.h + Fp * yRear
    hy = cy0 - Fp * TAN_T
    carS = d and d.car.s or 0
end

local function quadGround(nvg, x1, x2, z1, z2)
    local ax, ay = P(x1, 0, z1)
    local bx, by = P(x2, 0, z1)
    local cx2, cy2 = P(x2, 0, z2)
    local dx, dy = P(x1, 0, z2)
    nvgBeginPath(nvg); nvgMoveTo(nvg, ax, ay); nvgLineTo(nvg, bx, by); nvgLineTo(nvg, cx2, cy2); nvgLineTo(nvg, dx, dy); nvgClosePath(nvg)
end

local function quad3(nvg, x1, h1, z1, x2, h2, z2, x3, h3, z3, x4, h4, z4)
    local ax, ay = P(x1, h1, z1)
    local bx, by = P(x2, h2, z2)
    local cx2, cy2 = P(x3, h3, z3)
    local dx, dy = P(x4, h4, z4)
    nvgBeginPath(nvg); nvgMoveTo(nvg, ax, ay); nvgLineTo(nvg, bx, by); nvgLineTo(nvg, cx2, cy2); nvgLineTo(nvg, dx, dy); nvgClosePath(nvg)
end

---------------------------------------------------------------------------
-- 背景（优先贴图 sky_strip.png + 代码叠字「金牌驾校」）
---------------------------------------------------------------------------
local function drawBackground(nvg, l, t, weather)
    local sky = hy > l.y + 6
    if sky then
        local sh = hy - l.y + 2
        if AssetLoader.DrawSprite(nvg, "image/bg/sky_strip.png", l.x, l.y, l.w, sh, { fit = "cover" }) then
            -- 招牌文字由代码精准叠加到楼顶红牌位置
            Art.TextPlain(nvg, l.x + l.w * 0.295, l.y + sh * 0.34, "金牌驾校", max(9, min(14, sh * 0.11)), PAL.gold, 1)
        else
            nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, sh)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, l.y, 0, hy, col(PAL.skyTop), col(PAL.skyLow)))
            nvgFill(nvg)
            local bw, bh = l.w * 0.34, min(l.h * 0.07, sh * 0.5)
            local bx, by = cx - bw * 0.15, hy - bh
            nvgBeginPath(nvg); nvgRect(nvg, bx, by, bw, bh)
            nvgFillColor(nvg, col(PAL.building)); nvgFill(nvg); inkStroke(nvg, 1.2)
            nvgBeginPath(nvg); nvgRoundedRect(nvg, bx + bw * 0.12, by - bh * 0.42, bw * 0.76, bh * 0.5, 3)
            nvgFillColor(nvg, col(PAL.bad)); nvgFill(nvg); inkStroke(nvg, 1.2)
            Art.TextPlain(nvg, bx + bw * 0.5, by - bh * 0.17, "金牌驾校", max(9, bh * 0.38), PAL.gold, 1)
        end
    end

    local gy = max(l.y, hy)
    nvgBeginPath(nvg); nvgRect(nvg, l.x, gy, l.w, l.y + l.h - gy)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, gy, 0, l.y + l.h, col(PAL.grassDark), col(PAL.grass)))
    nvgFill(nvg)

    local W = Config.ROAD_HALF_W
    quadGround(nvg, -W - 0.3, W + 0.3, Z_FAR, Z_NEAR)
    nvgFillColor(nvg, col({ 196, 198, 190, 255 })); nvgFill(nvg)
    quadGround(nvg, -W, W, Z_FAR, Z_NEAR)
    nvgFillColor(nvg, col(PAL.asphalt)); nvgFill(nvg)

    local base = floor(carS / 6) * 6
    for i = 18, -2, -1 do
        local s0 = base + i * 6
        local z1 = zOf(s0)
        if z1 > Z_NEAR - 3 and z1 < Z_FAR then
            quadGround(nvg, -W, W, z1 + 2.2, z1)
            nvgFillColor(nvg, col(PAL.asphaltDk, 0.55)); nvgFill(nvg)
        end
    end
    for side = -1, 1, 2 do
        quadGround(nvg, side * (W - 0.2), side * (W - 0.05), Z_FAR, Z_NEAR)
        nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg)
    end
    local base5 = floor(carS / 5) * 5
    for i = 22, -2, -1 do
        local z1 = zOf(base5 + i * 5)
        if z1 > Z_NEAR - 3 and z1 < Z_FAR then
            for side = -1, 1, 2 do
                quadGround(nvg, side * 1.95 - 0.06, side * 1.95 + 0.06, z1 + 2, z1)
                nvgFillColor(nvg, col(PAL.lineWhite, 0.85)); nvgFill(nvg)
            end
        end
    end
end

local function drawRoadside(nvg)
    local base = floor(carS / 12) * 12
    for i = 9, -1, -1 do
        local s0 = base + i * 12
        local z = zOf(s0)
        if z > Z_NEAR and z < 100 then
            local sc = Sc(0, z)
            for side = -1, 1, 2 do
                local idx = floor(s0 / 12) + (side == 1 and 1 or 0)
                local tx, ty = P(side * (5.2 + (idx % 3) * 0.9), 0, z + 4)
                CharArt.Tree(nvg, tx, ty, Sc(0, z + 4), idx % 2)
                local x, y = P(side * 3.05, 0, z)
                CharArt.Cone(nvg, x, y, sc, 1, 0)
            end
        end
    end
end

local function drawTrafficLight(nvg, z, sig)
    local lx, ly = P(Config.ROAD_HALF_W + 0.55, 0, z)
    local sc = Sc(0, z) * PROP_SCALE
    local ph = 2.8 * sc
    nvgBeginPath(nvg); nvgRect(nvg, lx - sc * 0.06, ly - ph, sc * 0.12, ph)
    nvgFillColor(nvg, col({ 64, 68, 78, 255 })); nvgFill(nvg)
    local bw, bh = sc * 1.4, sc * 0.5
    nvgBeginPath(nvg); nvgRoundedRect(nvg, lx - bw * 0.8, ly - ph - bh * 0.5, bw, bh, sc * 0.1)
    nvgFillColor(nvg, col({ 34, 38, 48, 255 })); nvgFill(nvg); inkStroke(nvg, 1.5)
    local cols = {
        { k = "red",    c = PAL.bad,  dx = -0.32 },
        { k = "yellow", c = PAL.warn, dx = 0 },
        { k = "green",  c = PAL.good, dx = 0.32 },
    }
    for _, item in ipairs(cols) do
        local active = (sig == item.k)
        fillCircle(nvg, lx - bw * 0.3 + item.dx * bw * 0.85, ly - ph, sc * 0.14,
            col(item.c, active and 1.0 or 0.25))
    end
end

local function drawEventGround(nvg, e)
    if not e or e.state == "gone" then return end
    local zl = zOf(e.s) - 0.9
    if zl > Z_NEAR and zl < Z_FAR then
        if e.kind == "line" or e.kind == "intersection" or e.kind == "park_exit" then
            quadGround(nvg, -Config.ROAD_HALF_W + 0.25, Config.ROAD_HALF_W - 0.25, zl + 0.45, zl)
            nvgFillColor(nvg, col(PAL.lineWhite)); nvgFill(nvg)
        end
        if e.kind == "intersection" then
            for stripe = -2, 2 do
                quadGround(nvg, stripe * 0.9 - 0.25, stripe * 0.9 + 0.25, zl + 2.2, zl + 0.6)
                nvgFillColor(nvg, col(PAL.lineWhite, 0.78)); nvgFill(nvg)
            end
        end

        -- 起步：粗起步线
        if e.kind == "start" then
            quadGround(nvg, -Config.ROAD_HALF_W + 0.15, Config.ROAD_HALF_W - 0.15, zl + 0.6, zl - 0.1)
            nvgFillColor(nvg, col(PAL.lineWhite, 0.95)); nvgFill(nvg)
        end

        -- 转弯：右侧伸出的横向支路
        if e.kind == "turn" then
            quadGround(nvg, Config.ROAD_HALF_W - 0.15, Config.ROAD_HALF_W + 6.5, zl + 2.8, zl - 2.8)
            nvgFillColor(nvg, col(PAL.asphalt)); nvgFill(nvg)
            quadGround(nvg, Config.ROAD_HALF_W - 0.15, Config.ROAD_HALF_W + 6.5, zl + 2.8, zl + 2.5)
            nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg)
            quadGround(nvg, Config.ROAD_HALF_W - 0.15, Config.ROAD_HALF_W + 6.5, zl - 2.5, zl - 2.8)
            nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg)
            -- 右转引导箭头
            for i = 0, 3 do
                local zz = zl - 1.2 + i * 0.9
                quadGround(nvg, 0.55, 0.85, zz + 0.55, zz)
                nvgFillColor(nvg, col(PAL.lineWhite, 0.85)); nvgFill(nvg)
            end
        end

        -- 靠边停车：右侧停车框（纵向虚线 + 前后横线）
        if e.kind == "park" then
            local x1 = Config.ROAD_HALF_W - 2.1
            local x2 = Config.ROAD_HALF_W - 0.25
            for i = 0, 4 do
                local z1 = zl - 2.6 + i * 1.2
                quadGround(nvg, x1, x1 + 0.08, z1 + 0.75, z1)
                nvgFillColor(nvg, col(PAL.lineWhite, 0.8)); nvgFill(nvg)
            end
            quadGround(nvg, x1, x2, zl + 2.7, zl + 2.62)
            nvgFillColor(nvg, col(PAL.lineWhite, 0.9)); nvgFill(nvg)
            quadGround(nvg, x1, x2, zl - 2.62, zl - 2.7)
            nvgFillColor(nvg, col(PAL.lineWhite, 0.9)); nvgFill(nvg)
        end

        -- 换挡：减速带横条纹
        if e.kind == "shift" then
            for i = 0, 2 do
                local z1 = zl - 1.5 + i * 1.15
                quadGround(nvg, -Config.ROAD_HALF_W + 0.3, Config.ROAD_HALF_W - 0.3, z1 + 0.5, z1)
                nvgFillColor(nvg, col(PAL.lineYellow, 0.85)); nvgFill(nvg)
            end
        end
    end
end

local function drawSuddenWarn(nvg, x, y, sc, t)
    local r = max(8, sc * 0.36)
    local pulse = 0.72 + 0.28 * sin(t * 18)
    fillCircle(nvg, x, y, r + 2, col(PAL.text, 0.95 * pulse))
    fillCircle(nvg, x, y, r, col(PAL.bad, 0.96))
    nvgBeginPath(nvg); nvgCircle(nvg, x, y, r); inkStroke(nvg, 1.4)
    Art.TextPlain(nvg, x, y, "!", r * 1.35, PAL.text, 1)
end

local function drawEventObjects(nvg, e, d, t, front)
    if not e or e.state == "gone" then return end
    local z = zOf(e.s)
    if z < Z_NEAR or z > Z_FAR then return end
    if (z >= Z_FRONT - 0.3) ~= front then return end
    local sc = Sc(0, z) * PROP_SCALE
    if e.kind == "line" or e.kind == "park_exit" then
        local sx, sy = P(Config.ROAD_HALF_W + 0.7, 0, z - 0.6)
        CharArt.StopSign(nvg, sx, sy, Sc(0, z - 0.6) * PROP_SCALE, 1)
        if e.fade > 0.01 then
            for i = -1, 1 do
                local x, y = P(i * 1.3, 0, z)
                CharArt.Cone(nvg, x, y, sc, e.fade, 0)
            end
        end
    elseif e.kind == "intersection" then
        drawTrafficLight(nvg, z, d and d.env and d.env.signal or "red")
        local ex, ey = P(e.ebikeX or 1.4, 0, z - 0.4)
        CharArt.EBike(nvg, ex, ey, sc * 0.85, 1)
        if e.triggered and (e.state == "approach" or e.state == "decided") then
            drawSuddenWarn(nvg, ex, ey - sc * 1.55, sc, t)
        end
    elseif e.kind == "bus_stop" or e.kind == "lane_change" then
        local bx, by = P(e.busX or -0.9, 0, z)
        CharArt.Bus(nvg, bx, by, sc * 0.85, 1)
        if e.triggered and (e.state == "approach" or e.state == "decided") then
            drawSuddenWarn(nvg, bx, by - sc * 2.45, sc, t)
        end
    elseif e.kind == "goose" then
        local x, y = P(e.x, e.fh, z)
        if not e.fly then Art.SoftShadow(nvg, x, y, sc * 0.45, sc * 0.1, 0.8) end
        local honk = e.honkT > 0 or (e.state == "decided" and sin(t * 3) > 0.6)
        CharArt.Goose(nvg, x, y, Sc(e.fh, z) * PROP_SCALE, t, e.walk, honk, e.fly)
        if e.triggered and not e.fly and (e.state == "approach" or e.state == "decided") then
            drawSuddenWarn(nvg, x, y - sc * 1.45, sc, t)
        end
    elseif e.kind == "start" then
        -- 起步点两侧小旗（车开过近处后不再绘制，避免透视放大成巨旗）
        if z >= 4.5 then
            for side = -1, 1, 2 do
                local fx, fy = P(side * (Config.ROAD_HALF_W + 0.75), 0, z)
                local fs = min(Sc(0, z) * PROP_SCALE, 42)
                local h = fs * 2.1
                nvgBeginPath(nvg); nvgMoveTo(nvg, fx, fy); nvgLineTo(nvg, fx, fy - h)
                nvgStrokeColor(nvg, col(PAL.ink, 0.9)); nvgStrokeWidth(nvg, max(1.4, fs * 0.12)); nvgStroke(nvg)
                nvgBeginPath(nvg)
                nvgMoveTo(nvg, fx, fy - h)
                nvgLineTo(nvg, fx + fs * 1.15, fy - h + fs * 0.34)
                nvgLineTo(nvg, fx, fy - h + fs * 0.68)
                nvgClosePath(nvg)
                nvgFillColor(nvg, col(side > 0 and PAL.bad or PAL.good)); nvgFill(nvg)
                nvgStrokeColor(nvg, col(PAL.ink)); nvgStrokeWidth(nvg, max(1, fs * 0.08)); nvgStroke(nvg)
            end
        end
    elseif e.kind == "turn" then
        -- 右转指示牌（程序化箭头，避免字体缺字形）
        if z >= 4.5 then
        local sx, sy = P(Config.ROAD_HALF_W + 1.0, 0, z - 0.8)
        local ss = Sc(0, z - 0.8) * PROP_SCALE
        local cy = sy - ss * 1.55
        local r = ss * 0.58
        fillCircle(nvg, sx, cy, r, col(PAL.text))
        nvgBeginPath(nvg); nvgCircle(nvg, sx, cy, r); inkStroke(nvg, 1.4)
        local ax = sx - r * 0.30
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, ax, cy + r * 0.52)
        nvgLineTo(nvg, ax, cy - r * 0.08)
        nvgQuadTo(nvg, ax, cy - r * 0.42, ax + r * 0.36, cy - r * 0.42)
        nvgLineTo(nvg, sx + r * 0.30, cy - r * 0.42)
        nvgStrokeColor(nvg, col(PAL.bad)); nvgStrokeWidth(nvg, max(1.6, r * 0.24)); nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx + r * 0.62, cy - r * 0.42)
        nvgLineTo(nvg, sx + r * 0.16, cy - r * 0.76)
        nvgLineTo(nvg, sx + r * 0.16, cy - r * 0.08)
        nvgClosePath(nvg)
        nvgFillColor(nvg, col(PAL.bad)); nvgFill(nvg)
        end
    elseif e.kind == "park" then
        -- 蓝色 P 牌
        if z >= 4.5 then
        local px, py = P(Config.ROAD_HALF_W + 0.65, 0, z - 0.6)
        local ps = Sc(0, z - 0.6) * PROP_SCALE
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px - ps * 0.42, py - ps * 2.0, ps * 0.84, ps * 0.84, ps * 0.14)
        nvgFillColor(nvg, col(PAL.good)); nvgFill(nvg); inkStroke(nvg, 1.3)
        Art.TextPlain(nvg, px, py - ps * 1.58, "P", ps * 0.6, PAL.text, 1, nil, true)
        end
    end
end

---------------------------------------------------------------------------
-- 教练车（优先 coach_car.png + 尾灯发光 + 「教练车」「学」字牌 + 俯仰与抢方向偏摆）
---------------------------------------------------------------------------
local curPitch = 0
local function dh(u) return curPitch * (2.25 - u) * 0.6 end

local function drawCar(nvg, car, shakeX)
    curPitch = car.pitch
    local zr, hw = Z_REAR, Config.CAR_HALF_W
    local latX = car.x or 0
    local cxCar, cyBottom = P(latX, 0, zr)
    local pxLeft, _ = P(latX - hw * 1.12, 0, zr)
    local pxRight, _ = P(latX + hw * 1.12, 0, zr)
    local carW = max(36, pxRight - pxLeft)
    local carH = carW * 0.92
    local bounceY = -car.pitch * 45

    nvgSave(nvg)
    nvgTranslate(nvg, cxCar + shakeX, cyBottom + bounceY)
    if car.yaw and car.yaw ~= 0 then nvgRotate(nvg, car.yaw * 0.35) end

    if AssetLoader.DrawSprite(nvg, "image/car/coach_car.png", -carW * 0.5, -carH * 0.92, carW, carH) then
        -- 左右后视镜（镜壳 + 镜面 + 支杆）
        local mw, mh = carW * 0.2, carH * 0.145
        for side = -1, 1, 2 do
            local mx = side * carW * 0.56
            local my = -carH * 0.66
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, side * carW * 0.43, my + mh * 0.5)
            nvgLineTo(nvg, mx - side * mw * 0.45, my + mh * 0.25)
            nvgStrokeColor(nvg, col(PAL.ink, 0.9)); nvgStrokeWidth(nvg, max(1, carW * 0.022)); nvgStroke(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, mx - mw * 0.5, my - mh * 0.5, mw, mh, mh * 0.4)
            nvgFillColor(nvg, col(PAL.carWhite)); nvgFill(nvg); inkStroke(nvg, 1.2)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, mx - mw * 0.38, my - mh * 0.36, mw * 0.76, mh * 0.72, mh * 0.3)
            nvgFillColor(nvg, col(PAL.glass)); nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, mx - mw * 0.3, my - mh * 0.3, mw * 0.3, mh * 0.16, mh * 0.08)
            nvgFillColor(nvg, col(PAL.text, 0.55)); nvgFill(nvg)
        end
        -- 车顶灯牌「教练车」与车尾「学」字牌（由代码精准叠加）
        Art.TextPlain(nvg, 0, -carH * 0.835, "教练车", max(8, carW * 0.08), PAL.bad, 1)
        Art.TextPlain(nvg, 0, -carH * 0.29, "学", max(9, carW * 0.10), PAL.ink, 1)
        -- 刹车尾灯光晕
        local glow = car.brakeLight or 0
        if glow > 0.05 then
            for side = -1, 1, 2 do
                local gx = side * carW * 0.35
                local gy = -carH * 0.33
                local gr = carW * 0.16
                nvgBeginPath(nvg); nvgCircle(nvg, gx, gy, gr)
                nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy, gr * 0.1, gr,
                    nvgRGBA(255, 65, 50, Art.clamp255(215 * glow)), nvgRGBA(255, 65, 50, 0)))
                nvgFill(nvg)
            end
        end
        -- 转向灯闪烁
        nvgRestore(nvg)
        return
    end
    nvgRestore(nvg)

    -- 兜底：程序化 3D 盒子车
    nvgSave(nvg)
    nvgTranslate(nvg, shakeX, 0)
    local cw = 0.74
    local d0 = dh(0)
    quad3(nvg, latX - hw, 0.97 + d0, zr, latX + hw, 0.97 + d0, zr, latX + hw, 0.3 + d0, zr, latX - hw, 0.3 + d0, zr)
    nvgFillColor(nvg, col(PAL.carWhite, 1, 0.94)); nvgFill(nvg); inkStroke(nvg, 2)
    quad3(nvg, latX - cw, 1.45, zr + 1.45, latX + cw, 1.45, zr + 1.45, latX + hw, 0.97 + d0, zr, latX - hw, 0.97 + d0, zr)
    nvgFillColor(nvg, col(PAL.glass)); nvgFill(nvg); inkStroke(nvg, 1.5)
    local xx, xy = P(latX, 0.81 + d0, zr)
    Art.TextPlain(nvg, xx, xy, "学", Sc(0.8, zr) * 0.2, PAL.ink, 1)
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 粒子 / 飘字 / 横幅 / 天气滤镜
---------------------------------------------------------------------------
local function drawParticles(nvg, d)
    for _, p in ipairs(d.particles) do
        if p.active then
            local z = zOf(p.s)
            if z > 1 then
                local x, y = P(p.x, p.h, z)
                local sc = Sc(p.h, z)
                local k = p.life / p.max
                if p.kind == "cone" then
                    CharArt.Cone(nvg, x, y, sc * PROP_SCALE, min(1, k * 2), p.rot)
                elseif p.kind == "feather" then
                    local fsz = sc * 0.32
                    if not AssetLoader.DrawSprite(nvg, "image/prop/feather.png", x - fsz * 0.5, y - fsz * 0.5, fsz, fsz, { alpha = min(1, k * 2), rot = p.rot }) then
                        nvgSave(nvg); nvgTranslate(nvg, x, y); nvgRotate(nvg, p.rot)
                        nvgBeginPath(nvg); nvgEllipse(nvg, 0, 0, sc * 0.12, sc * 0.045)
                        nvgFillColor(nvg, nvgRGBA(255, 255, 255, Art.clamp255(255 * min(1, k * 2)))); nvgFill(nvg)
                        nvgRestore(nvg)
                    end
                elseif p.kind == "smoke" then
                    fillCircle(nvg, x, y, sc * (0.15 + (1 - k) * 0.35), col(p.color, k * 0.6))
                else
                    Art.StarPath(nvg, x, y, sc * 0.12 * p.size * (0.5 + k * 0.5))
                    nvgFillColor(nvg, col(p.color, k)); nvgFill(nvg)
                end
            end
        end
    end
end

local function drawFloaters(nvg, d)
    for _, f in ipairs(d.floaters) do
        if f.active then
            local z = max(Z_NEAR, zOf(f.s))
            local x, y = P(f.x, f.h, z)
            local k = f.life / f.max
            local pop = k > 0.85 and 1 + (k - 0.85) * 3 or 1
            Art.Text(nvg, x, y, f.text, f.size * pop, f.color, min(1, k * 3))
        end
    end
end

local function drawWeather(nvg, l, d, t)
    if not d or not d.env then return end
    local w = d.env.weather
    if w == "night" then
        nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, Art.rgba(12, 18, 36, (d.dash.lights == "off") and 165 or 85)); nvgFill(nvg)
        if d.dash.lights ~= "off" then
            local bx, by = P(d.car.x or 0, 0.5, Z_REAR + 4.4)
            local coneLen = (d.dash.lights == "high") and l.h * 0.65 or l.h * 0.42
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, bx - 22, by); nvgLineTo(nvg, bx - 120, by - coneLen)
            nvgLineTo(nvg, bx + 120, by - coneLen); nvgLineTo(nvg, bx + 22, by); nvgClosePath(nvg)
            nvgFillColor(nvg, Art.rgba(255, 244, 180, d.dash.lights == "high" and 75 or 48)); nvgFill(nvg)
        end
    elseif w == "rain" then
        nvgStrokeColor(nvg, Art.rgba(210, 232, 255, d.dash.wiperOn and 90 or 165))
        nvgStrokeWidth(nvg, 1.5)
        for i = 0, 18 do
            local rx = l.x + ((i * 47 + floor(t * 260)) % max(10, floor(l.w)))
            local ry = l.y + ((i * 83 + floor(t * 480)) % max(10, floor(l.h)))
            nvgBeginPath(nvg); nvgMoveTo(nvg, rx, ry); nvgLineTo(nvg, rx - 6, ry + 18); nvgStroke(nvg)
        end
    elseif w == "fog" then
        nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, Art.rgba(224, 232, 240, 110)); nvgFill(nvg)
    end
end

local function drawBanner(nvg, l, b)
    if not b.text or b.t <= 0 then return end
    local k = 1 - b.t / b.max
    local a = min(1, b.t / 0.25)
    local pop = k < 0.12 and (1.6 - k / 0.12 * 0.6) or 1
    local y = l.y + l.h * 0.36
    local size = min(34, l.w * 0.085)
    nvgSave(nvg)
    nvgTranslate(nvg, l.x + l.w / 2, y)
    nvgScale(nvg, pop, pop)
    nvgRotate(nvg, -0.04)
    local bw = min(l.w - 28, Art.TextWidth(b.text, size) + 44)
    AssetLoader.DrawNineSlice(nvg, "card", -bw / 2, -size * 0.9, bw, size * 1.8, a)
    Art.Text(nvg, 0, 0, b.text, size, b.color, a)
    if b.sub then Art.Text(nvg, 0, size * 1.35, b.sub, size * 0.56, PAL.text, a) end
    nvgRestore(nvg)
end

function RoadArt.Draw(nvg, l, d, t, opts)
    RoadArt.SetupCam(l, d)
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)
    local shakeX, shakeY = 0, 0
    if d and d.shake > 0 then
        shakeX = sin(t * 83) * 7 * d.shake
        shakeY = sin(t * 71) * 4 * d.shake
        nvgTranslate(nvg, shakeX * 0.5, shakeY)
    end
    drawBackground(nvg, l, t, d and d.env and d.env.weather)
    if d then
        drawRoadside(nvg)
        drawEventGround(nvg, d.prev)
        drawEventGround(nvg, d.cur)
        drawEventObjects(nvg, d.prev, d, t, false)
        drawEventObjects(nvg, d.cur, d, t, false)
        drawCar(nvg, d.car, 0)
        drawEventObjects(nvg, d.prev, d, t, true)
        drawEventObjects(nvg, d.cur, d, t, true)
        drawParticles(nvg, d)
        drawFloaters(nvg, d)
        drawWeather(nvg, l, d, t)
    end
    nvgRestore(nvg)
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)

    local slow = opts.slow or 0
    if slow > 0.01 then
        nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x + l.w * 0.1, l.y + l.h * 0.12, l.w * 0.8, l.h * 0.76, l.w * 0.2, l.w * 0.3,
            nvgRGBA(255, 40, 40, 0), nvgRGBA(200, 20, 30, Art.clamp255(150 * slow))))
        nvgFill(nvg)
        local bar = l.h * 0.06 * slow
        nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, bar); nvgRect(nvg, l.x, l.y + l.h - bar, l.w, bar)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, Art.clamp255(220 * slow))); nvgFill(nvg)
    end
    if d and d.flash > 0 then
        nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, col(d.flashColor, min(0.5, d.flash))); nvgFill(nvg)
    end
    if d then drawBanner(nvg, l, d.banner) end
    if (opts.slowHint or 0) > 0 then
        Art.Text(nvg, l.x + l.w / 2, l.y + l.h * 0.2, "她行不行？", 24, PAL.perfect, min(1, opts.slowHint))
    end

    -- 灯光模拟实时考官题干条
    if d and d.lightSim and d.lightSim.active and d.lightSim.prompt then
        local ls = d.lightSim
        local bw = min(l.w - 20, 310)
        AssetLoader.DrawNineSlice(nvg, "card", l.x + (l.w - bw) * 0.5, l.y + 42, bw, 48, 0.96)
        Art.TextPlain(nvg, l.x + l.w * 0.5, l.y + 60, ls.prompt.text, 14, PAL.gold, 1)
        Art.Bar(nvg, l.x + (l.w - bw) * 0.5 + 14, l.y + 76, bw - 28, 6, ls.timer / ls.maxTimer, PAL.warn)
    end

    -- 活跃暗雷状态角标（最多展示 2 条）
    if d and d.activeProblems and #d.activeProblems > 0 then
        local py = l.y + 40
        for i = 1, min(2, #d.activeProblems) do
            local ap = d.activeProblems[i]
            local label = ap.def.name
            local tw = Art.TextWidth(label, 12) + 28
            AssetLoader.DrawNineSlice(nvg, "pill", l.x + 8, py, tw, 24, 0.92)
            Art.TextPlain(nvg, l.x + 8 + tw * 0.5, py + 12, label, 12, ap.def.fatal and PAL.bad or PAL.warn, 1)
            py = py + 28
        end
    end

    local tag = opts.tagText
    if tag then
        local tw = Art.TextWidth(tag, 13) + 28
        AssetLoader.DrawNineSlice(nvg, "pill", l.x + 8, l.y + 8, tw, 26, 0.92)
        Art.TextPlain(nvg, l.x + 8 + tw / 2, l.y + 21, tag, 13, opts.exam and PAL.bad or PAL.text, 1)
    end

    if d then
        local sx, sy = l.x + 10, l.y + l.h - 48
        AssetLoader.DrawNineSlice(nvg, "pill", sx, sy, 100, 40, 0.92)
        local fast = d.car.v > Config.CRUISE + 0.5
        Art.TextPlain(nvg, sx + 36, sy + 20, d.kmhText, 24, fast and PAL.bad or PAL.text, 1)
        Art.TextPlain(nvg, sx + 72, sy + 24, "km/h", 11, PAL.textDim, 1)
    end
    nvgRestore(nvg)
end

return RoadArt
