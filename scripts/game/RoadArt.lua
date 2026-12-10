-- RoadArt.lua
-- 上半屏路况（2.5D 追尾视角）：沿 Route 的真实几何绘制路面 —— 直道、圆弧弯道、
-- 路口、人行横道都会在画面上真实呈现，相机跟随路线朝向（带滞后）让转弯可被感知。
-- 集成 sky_strip.png / coach_car.png / 信号灯 / 天气滤镜 / 路边道具。

local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")
local AssetLoader = require("game/AssetLoader")

local RoadArt = {}
local PAL = Config.PAL
local col, fillCircle, inkStroke = Art.col, Art.FillCircle, Art.InkStroke
local floor, sin, cos, min, max, abs = math.floor, math.sin, math.cos, math.min, math.max, math.abs

local THETA = math.rad(22)
local SIN_T, COS_T, TAN_T = sin(THETA), cos(THETA), math.tan(THETA)
local HC = 7.0
local Z_FRONT = 8.0
local Z_REAR = Z_FRONT - Config.CAR_LEN
local Z_NEAR = 1.5
local Z_FAR = 145
local PROP_SCALE = 1.5

local cx, cy0, Fp, hy = 0, 0, 1, 0
local carS = 0
local carWx, carWz = 0, 0
local cosH, sinH = 1, 0
local route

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

local function Yr(h, z) return ((h - HC) * COS_T + z * SIN_T) / zcOf(h, z) end

--- 世界坐标 → 屏幕。x 向右、z 向前，hgt 为离地高度
local function PW(wx, wz, hgt)
    local dx, dz = wx - carWx, wz - carWz
    return P(dx * cosH - dz * sinH, hgt, dx * sinH + dz * cosH + Z_FRONT)
end

--- 世界坐标 → 相机纵深（判断在车前还是车后）
local function depthAt(wx, wz)
    local dx, dz = wx - carWx, wz - carWz
    return dx * sinH + dz * cosH + Z_FRONT
end

function RoadArt.SetupCam(l, d)
    cx = l.x + l.w / 2
    local yRear, yDecide = Yr(0, Z_REAR), Yr(0, Z_FRONT + Config.DECIDE_DIST)
    Fp = min(0.70 * l.h / (yDecide - yRear), 0.34 * l.w * zcOf(0, Z_REAR) / (2 * Config.CAR_HALF_W))
    cy0 = l.y + 0.95 * l.h + Fp * yRear
    hy = cy0 - Fp * TAN_T
    route = d and d.route or nil
    carS = d and d.car.s or 0
    if route then
        local wx, wz = route:Sample(carS)
        carWx, carWz = wx, wz
    else
        carWx, carWz = 0, carS
    end
    local h = (d and d.routeAngle) or 0
    cosH, sinH = cos(h), sin(h)
end

--- 取 [sFrom, sTo] 区间内的路线采样点索引（采样间距 1m）
---@return integer i0, integer i1, integer n
local function indexRange(sFrom, sTo)
    if not route then return 1, 0, 0 end
    local S = route.samples
    local n = #S
    if n < 2 then return 1, 0, 0 end
    local lo, hi = 1, n
    while hi - lo > 1 do
        local mid = (lo + hi) >> 1
        if S[mid].s <= sFrom then lo = mid else hi = mid end
    end
    local i0 = lo
    lo, hi = i0, n
    while hi - lo > 1 do
        local mid = (lo + hi) >> 1
        if S[mid].s <= sTo then lo = mid else hi = mid end
    end
    return i0, lo, n
end

---------------------------------------------------------------------------
-- 路面带：沿路线把 [x1, x2] 横向区间铺成一条带子
---------------------------------------------------------------------------
local function roadStrip(nvg, sFrom, sTo, step, x1, x2, color)
    if not route then return end
    local i0, i1 = indexRange(sFrom, sTo)
    if i1 <= i0 or i0 < 1 then return end
    local S = route.samples
    nvgBeginPath(nvg)
    local first = true
    local i = i0
    local ax, ay, bx, by
    while i <= i1 do
        local p = S[i]
        local c, s = cos(p.h), sin(p.h)
        local px, py = PW(p.x + c * x1, p.z - s * x1, 0)
        local qx, qy = PW(p.x + c * x2, p.z - s * x2, 0)
        if first then
            ax, ay, bx, by = px, py, qx, qy
            nvgMoveTo(nvg, px, py)
            nvgLineTo(nvg, qx, qy)
            first = false
        else
            nvgLineTo(nvg, qx, qy)
        end
        i = i + step
    end
    -- 反向回到起点，闭合带子
    i = i1
    while i >= i0 do
        local p = S[i]
        local c, s = cos(p.h), sin(p.h)
        local px, py = PW(p.x + c * x1, p.z - s * x1, 0)
        nvgLineTo(nvg, px, py)
        i = i - step
    end
    nvgClosePath(nvg)
    nvgFillColor(nvg, color)
    nvgFill(nvg)
end

---------------------------------------------------------------------------
-- 背景：天空 + 草地 + 沿路线铺设的沥青路面
---------------------------------------------------------------------------
local function drawBackground(nvg, l, t)
    if hy > l.y + 6 then
        local sh = hy - l.y + 2
        if not AssetLoader.DrawSprite(nvg, "image/bg/sky_strip.png", l.x, l.y, l.w, sh, { fit = "cover" }) then
            nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, sh)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, l.y, 0, hy, col(PAL.skyTop), col(PAL.skyLow)))
            nvgFill(nvg)
        end
    end

    local gy = max(l.y, hy)
    nvgBeginPath(nvg); nvgRect(nvg, l.x, gy, l.w, l.y + l.h - gy)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, gy, 0, l.y + l.h, col(PAL.grassDark), col(PAL.grass)))
    nvgFill(nvg)

    if not route then return end
    local W = Config.ROAD_HALF_W
    -- 路肩
    roadStrip(nvg, carS - 14, carS + Z_FAR, 2, -W - 0.35, W + 0.35, col({ 196, 198, 190, 255 }))
    -- 沥青
    roadStrip(nvg, carS - 14, carS + Z_FAR, 2, -W, W, col(PAL.asphalt))
    -- 沥青深浅分段（制造前进速度感）
    local base = floor(carS / 6) * 6
    for i = 20, -3, -1 do
        local s0 = base + i * 6
        if s0 > carS - 14 and s0 < carS + Z_FAR then
            roadStrip(nvg, s0, s0 + 2.2, 1, -W, W, col(PAL.asphaltDk, 0.45))
        end
    end
    -- 两侧黄边线
    for side = -1, 1, 2 do
        roadStrip(nvg, carS - 14, carS + Z_FAR, 2, side * (W - 0.2), side * (W - 0.05), col(PAL.lineYellow))
    end
    -- 中间白色虚线
    local base5 = floor(carS / 5) * 5
    for i = 24, -3, -1 do
        local z1 = base5 + i * 5
        if z1 > carS - 14 and z1 < carS + Z_FAR then
            for side = -1, 1, 2 do
                roadStrip(nvg, z1, z1 + 2, 1, side * 1.95 - 0.06, side * 1.95 + 0.06, col(PAL.lineWhite, 0.8))
            end
        end
    end
end

---------------------------------------------------------------------------
-- 路边：树与雪糕筒沿路线等距排布
---------------------------------------------------------------------------
local function drawRoadside(nvg)
    if not route then return end
    local base = floor(carS / 12) * 12
    for i = 9, -1, -1 do
        local s0 = base + i * 12
        local wx, wz, wh = route:Sample(s0)
        local d = depthAt(wx, wz)
        if d > Z_NEAR and d < 105 then
            local c, s = cos(wh), sin(wh)
            local sc = Sc(0, d)
            for side = -1, 1, 2 do
                local idx = floor(s0 / 12) + (side == 1 and 1 or 0)
                local tx, ty = PW(wx + c * side * (5.2 + (idx % 3) * 0.9), wz - s * side * (5.2 + (idx % 3) * 0.9), 0)
                local tsc = Sc(0, d + 4)
                CharArt.Tree(nvg, tx, ty, tsc, idx % 2)
                local px, py = PW(wx + c * side * 3.05, wz - s * side * 3.05, 0)
                CharArt.Cone(nvg, px, py, sc, 1, 0)
            end
        end
    end
end

---------------------------------------------------------------------------
-- 信号灯
---------------------------------------------------------------------------
local function drawTrafficLight(nvg, wx, wz, sc, sig)
    local lx, ly = PW(wx, wz, 0)
    sc = sc * PROP_SCALE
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

---------------------------------------------------------------------------
-- 考点地面标线（沿路线朝向）
---------------------------------------------------------------------------
local function drawEventGround(nvg, e)
    if not e or e.state == "gone" or not route then return end
    local W = Config.ROAD_HALF_W
    local kind = e.kind
    local zl = e.s - 0.9

    if kind == "line" or kind == "park_exit" or kind == "start" then
        roadStrip(nvg, zl, zl + 0.55, 1, -W + 0.2, W - 0.2, col(PAL.lineWhite))
    end

    if kind == "intersection" or kind == "crosswalk" then
        -- 停止线
        roadStrip(nvg, zl, zl + 0.5, 1, -W + 0.2, W - 0.2, col(PAL.lineWhite))
        -- 人行横道条纹
        for stripe = -2, 2 do
            local o = stripe * 0.9
            roadStrip(nvg, zl + 2.0, zl + 3.4, 1, o - 0.28, o + 0.28, col(PAL.lineWhite, 0.8))
        end
        if kind == "intersection" then
            -- 横向交叉路面（真实横马路，宽度取自路线分段）
            local seg = route:SegmentAt(e.s)
            local cw = (seg and seg.width) or 16.5
            local z0 = zl + 4.4
            roadStrip(nvg, z0, z0 + cw, 2, -22, 22, col({ 118, 122, 132, 255 }))
            -- 重画本方向路面，压在交叉路面上
            roadStrip(nvg, z0, z0 + cw, 2, -W, W, col(PAL.asphalt))
            -- 横向道路的中心虚线
            for k = -20, 20, 4 do
                roadStrip(nvg, z0 + cw * 0.5 - 0.9, z0 + cw * 0.5 + 0.9, 1, k - 1.2, k + 1.2, col(PAL.lineYellow, 0.75))
            end
            -- 横向道路两侧边线
            for side = -1, 1, 2 do
                local zz = side > 0 and (z0 + cw - 0.25) or z0
                roadStrip(nvg, zz, zz + 0.25, 1, -22, 22, col(PAL.lineWhite, 0.55))
            end
        end
    end

    if kind == "turn_s" then
        -- S 弯：连续左右引导箭头
        for i = 0, 3 do
            local s0 = zl - 10 + i * 3.2
            local wx, wz, wh = route:Sample(s0)
            local ax, ay = PW(wx, wz, 0)
            local sc = Sc(0, depthAt(wx, wz))
            nvgSave(nvg)
            nvgTranslate(nvg, ax, ay)
            nvgRotate(nvg, (i % 2 == 0) and -0.8 or 0.8)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, 0, -sc * 0.9)
            nvgLineTo(nvg, sc * 0.5, -sc * 0.1)
            nvgLineTo(nvg, sc * 0.22, -sc * 0.1)
            nvgLineTo(nvg, sc * 0.22, sc * 0.9)
            nvgLineTo(nvg, -sc * 0.22, sc * 0.9)
            nvgLineTo(nvg, -sc * 0.22, -sc * 0.1)
            nvgLineTo(nvg, -sc * 0.5, -sc * 0.1)
            nvgClosePath(nvg)
            nvgFillColor(nvg, col(PAL.lineWhite, 0.7)); nvgFill(nvg)
            nvgRestore(nvg)
        end
    end

    if kind == "turn" or kind == "turn_left" or kind == "turn_right" then
        local dir = e.turnDir or 1
        -- 弯道外侧的引导箭头（路面上）
        for i = 0, 2 do
            local s0 = zl - 6 + i * 2.4
            local wx, wz, wh = route:Sample(s0)
            local c, s = cos(wh), sin(wh)
            local ax, ay = PW(wx, wz, 0)
            local sc = Sc(0, depthAt(wx, wz))
            nvgSave(nvg)
            nvgTranslate(nvg, ax, ay)
            nvgRotate(nvg, -dir * 0.9)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, 0, -sc * 0.9)
            nvgLineTo(nvg, sc * 0.5, -sc * 0.1)
            nvgLineTo(nvg, sc * 0.22, -sc * 0.1)
            nvgLineTo(nvg, sc * 0.22, sc * 0.9)
            nvgLineTo(nvg, -sc * 0.22, sc * 0.9)
            nvgLineTo(nvg, -sc * 0.22, -sc * 0.1)
            nvgLineTo(nvg, -sc * 0.5, -sc * 0.1)
            nvgClosePath(nvg)
            nvgFillColor(nvg, col(PAL.lineWhite, 0.75)); nvgFill(nvg)
            nvgRestore(nvg)
        end
    end

    if kind == "park" then
        local x1, x2 = W - 2.1, W - 0.25
        for i = 0, 4 do
            local s0 = zl - 2.6 + i * 1.2
            roadStrip(nvg, s0, s0 + 0.75, 1, x1, x1 + 0.08, col(PAL.lineWhite, 0.8))
        end
        roadStrip(nvg, zl + 2.62, zl + 2.7, 1, x1, x2, col(PAL.lineWhite, 0.9))
        roadStrip(nvg, zl - 2.7, zl - 2.62, 1, x1, x2, col(PAL.lineWhite, 0.9))
    end

    if kind == "shift" then
        for i = 0, 2 do
            local s0 = zl - 1.5 + i * 1.15
            roadStrip(nvg, s0, s0 + 0.5, 1, -W + 0.3, W - 0.3, col(PAL.lineYellow, 0.85))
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
    if not e or e.state == "gone" or not route then return end
    local wx, wz, wh = route:Sample(e.s)
    local depth = depthAt(wx, wz)
    if depth < Z_NEAR or depth > Z_FAR then return end
    if (depth >= Z_FRONT - 0.3) ~= front then return end
    local sc = Sc(0, depth) * PROP_SCALE
    local c, s = cos(wh), sin(wh)
    local W = Config.ROAD_HALF_W
    local kind = e.kind

    local function at(off, dOff, hgt)
        return PW(wx + c * off - s * dOff, wz - s * off - c * dOff, hgt or 0)
    end

    if kind == "line" or kind == "park_exit" then
        local sx, sy = at(W + 0.7, -0.6)
        CharArt.StopSign(nvg, sx, sy, Sc(0, depth - 0.6) * PROP_SCALE, 1)
        if e.fade > 0.01 then
            for i = -1, 1 do
                local x, y = at(i * 1.3, 0)
                CharArt.Cone(nvg, x, y, sc, e.fade, 0)
            end
        end
    elseif kind == "intersection" or kind == "crosswalk" then
        local wid = (kind == "intersection") and 12 or 9
        local lx, ly = at(W + 0.55, wid + 1.0)
        drawTrafficLight(nvg, wx + c * (W + 0.55) - s * (wid + 1.0), wz - s * (W + 0.55) - c * (wid + 1.0),
            Sc(0, depthAt(wx + c * (W + 0.55) - s * (wid + 1.0), wz - s * (W + 0.55) - c * (wid + 1.0))),
            d and d.env and d.env.signal or "red")
        -- 横穿行人
        if e.pedX then
            local px, py = at(e.pedX, 2.6)
            CharArt.Pedestrian(nvg, px, py, sc * 0.95, e.pedWalk or 0, t)
        end
    elseif kind == "bus_stop" or kind == "lane_change" then
        local bx, by = at(e.busX or -0.9, 0)
        CharArt.Bus(nvg, bx, by, sc * 0.85, 1)
        if e.triggered and (e.state == "approach" or e.state == "decided") then
            drawSuddenWarn(nvg, bx, by - sc * 2.45, sc, t)
        end
    elseif kind == "goose" then
        local x, y = at(e.x or 0, 0)
        if not e.fly then Art.SoftShadow(nvg, x, y, sc * 0.45, sc * 0.1, 0.8) end
        local honk = e.honkT > 0 or (e.state == "decided" and sin(t * 3) > 0.6)
        CharArt.Goose(nvg, x, y, Sc(e.fh, depth) * PROP_SCALE, t, e.walk, honk, e.fly)
        if e.triggered and not e.fly and (e.state == "approach" or e.state == "decided") then
            drawSuddenWarn(nvg, x, y - sc * 1.45, sc, t)
        end
    elseif kind == "start" then
        if depth >= 4.5 then
            for side = -1, 1, 2 do
                local fx, fy = at(side * (W + 0.75), 0)
                local fs = min(Sc(0, depth) * PROP_SCALE, 42)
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
    elseif kind == "turn_s" or kind == "turn" or kind == "turn_left" or kind == "turn_right" then
        local dir = e.turnDir or 1
        if depth >= 4.5 then
            local sx, sy = at(dir * (W + 1.0), -0.8)
            local ss = Sc(0, depth - 0.8) * PROP_SCALE
            local cy2 = sy - ss * 1.55
            local r = ss * 0.58
            fillCircle(nvg, sx, cy2, r, col(PAL.text))
            nvgBeginPath(nvg); nvgCircle(nvg, sx, cy2, r); inkStroke(nvg, 1.4)
            local flip = dir > 0 and 1 or -1
            nvgSave(nvg)
            nvgTranslate(nvg, sx, cy2)
            nvgScale(nvg, flip, 1)
            local ax = -r * 0.30
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, ax, r * 0.52)
            nvgLineTo(nvg, ax, -r * 0.08)
            nvgQuadTo(nvg, ax, -r * 0.42, ax + r * 0.36, -r * 0.42)
            nvgLineTo(nvg, r * 0.30, -r * 0.42)
            nvgStrokeColor(nvg, col(PAL.bad)); nvgStrokeWidth(nvg, max(1.6, r * 0.24)); nvgStroke(nvg)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, r * 0.62, -r * 0.42)
            nvgLineTo(nvg, r * 0.16, -r * 0.76)
            nvgLineTo(nvg, r * 0.16, -r * 0.08)
            nvgClosePath(nvg)
            nvgFillColor(nvg, col(PAL.bad)); nvgFill(nvg)
            nvgRestore(nvg)
        end
    elseif kind == "park" then
        if depth >= 4.5 then
            local px, py = at(W + 0.65, -0.6)
            local ps = Sc(0, depth - 0.6) * PROP_SCALE
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px - ps * 0.42, py - ps * 2.0, ps * 0.84, ps * 0.84, ps * 0.14)
            nvgFillColor(nvg, col(PAL.good)); nvgFill(nvg); inkStroke(nvg, 1.3)
            Art.TextPlain(nvg, px, py - ps * 1.58, "P", ps * 0.6, PAL.text, 1, nil, true)
        end
    end
end

---------------------------------------------------------------------------
-- 教练车
---------------------------------------------------------------------------
local curPitch = 0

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
        Art.TextPlain(nvg, 0, -carH * 0.835, "教练车", max(8, carW * 0.08), PAL.bad, 1)
        Art.TextPlain(nvg, 0, -carH * 0.29, "学", max(9, carW * 0.10), PAL.ink, 1)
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
        nvgRestore(nvg)
        return
    end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 粒子 / 飘字 / 横幅 / 天气
---------------------------------------------------------------------------
local function drawParticles(nvg, d)
    for _, p in ipairs(d.particles) do
        if p.active and route then
            local wx, wz, wh = route:Sample(p.s)
            local c, s = cos(wh), sin(wh)
            local depth = depthAt(wx + c * p.x, wz - s * p.x)
            if depth > 1 then
                local x, y = PW(wx + c * p.x, wz - s * p.x, p.h)
                local sc = Sc(p.h, depth)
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
        if f.active and route then
            local wx, wz, wh = route:Sample(f.s)
            local c, s = cos(wh), sin(wh)
            local x, y = PW(wx + c * f.x, wz - s * f.x, f.h)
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
    drawBackground(nvg, l, t)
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

    if d and d.lightSim and d.lightSim.active and d.lightSim.prompt then
        local ls = d.lightSim
        local bw = min(l.w - 20, 310)
        AssetLoader.DrawNineSlice(nvg, "card", l.x + (l.w - bw) * 0.5, l.y + 42, bw, 48, 0.96)
        Art.TextPlain(nvg, l.x + l.w * 0.5, l.y + 60, ls.prompt.text, 14, PAL.gold, 1)
        Art.Bar(nvg, l.x + (l.w - bw) * 0.5 + 14, l.y + 76, bw - 28, 6, ls.timer / ls.maxTimer, PAL.warn)
    end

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
