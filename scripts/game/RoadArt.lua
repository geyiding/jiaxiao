-- RoadArt.lua
-- 上半屏路况：2.5D 俯视追尾视角（相机在车后上方、向下俯 22°），教练车固定在画面下方，世界往后滚。
--
-- 投影（俯仰相机）：z = 物体到相机的水平纵深（米），h = 离地高度，x = 横向
--   zc = (HC - h)·sinθ + z·cosθ          （沿视线的深度）
--   yc = (h - HC)·cosθ + z·sinθ          （视线坐标系里的高度）
--   屏幕 x = 中心 + Fp·x / zc      屏幕 y = cy0 - Fp·yc / zc      每米像素 = Fp / zc
-- 相机高 7m、在车头后 8m：车顶灯牌挡不住车头前方的地面（完美救场停在 0~1.5m 时也能看清障碍物）。
-- Fp 由「车尾落在 95% 高度、决策点（前方 24m）落在 25% 高度」反推；高屏时再按「车宽 ≤ 34% 屏宽」封顶。

local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")

local RoadArt = {}
local PAL = Config.PAL
local col, fillCircle, inkStroke = Art.col, Art.FillCircle, Art.InkStroke
local floor, sin, cos, min, max = math.floor, math.sin, math.cos, math.min, math.max

local THETA = math.rad(22)
local SIN_T, COS_T, TAN_T = sin(THETA), cos(THETA), math.tan(THETA)
local HC = 7.0                        -- 相机高度
local Z_FRONT = 8.0                   -- 相机到车头的水平距离
local Z_REAR = Z_FRONT - Config.CAR_LEN
local Z_NEAR = 1.5                    -- 画面最近处
local Z_FAR = 140
local PROP_SCALE = 1.5                -- 考点物体（雪糕筒/鹅/停车牌）卡通化放大，远处也能一眼认出

-- 当前帧相机参数（模块级，避免每帧建表）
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

--- 该处每米多少像素（billboard 缩放）
local function Sc(h, z) return Fp / zcOf(h, z) end
RoadArt.Sc = Sc

local function zOf(s) return s - carS + Z_FRONT end

local function Yr(h, z) return ((h - HC) * COS_T + z * SIN_T) / zcOf(h, z) end

function RoadArt.SetupCam(l, d)
    cx = l.x + l.w / 2
    local yRear, yDecide = Yr(0, Z_REAR), Yr(0, Z_FRONT + Config.DECIDE_DIST)
    Fp = min(0.70 * l.h / (yDecide - yRear), 0.34 * l.w * zcOf(0, Z_REAR) / (2 * Config.CAR_HALF_W))
    cy0 = l.y + 0.95 * l.h + Fp * yRear
    hy = cy0 - Fp * TAN_T                  -- 地平线（可能在画面外）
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
-- 背景：天空、远景驾校楼、草地、路面
---------------------------------------------------------------------------
local function drawBackground(nvg, l, t)
    local sky = hy > l.y + 6
    if sky then
    nvgBeginPath(nvg); nvgRect(nvg, l.x, l.y, l.w, hy - l.y + 1)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, l.y, 0, hy, col(PAL.skyTop), col(PAL.skyLow)))
    nvgFill(nvg)
    -- 云
    for i = 0, 2 do
        local x = l.x + ((i * 0.37 + t * 0.006) % 1.2 - 0.1) * l.w
        local y = l.y + (hy - l.y) * (0.25 + i * 0.18)
        local r = l.w * 0.035
        fillCircle(nvg, x, y, r, nvgRGBA(255, 255, 255, 210))
        fillCircle(nvg, x + r * 1.1, y + r * 0.2, r * 0.8, nvgRGBA(255, 255, 255, 210))
        fillCircle(nvg, x - r * 1.0, y + r * 0.25, r * 0.7, nvgRGBA(255, 255, 255, 210))
    end
    -- 远景：树线 + 驾校楼
    local tl = hy - l.h * 0.02
    for i = 0, 18 do
        local x = l.x + i * l.w / 18
        fillCircle(nvg, x, tl, l.w * (0.03 + (i % 3) * 0.008), col({ 96, 160, 96, 255 }))
    end
    local bw, bh = l.w * 0.34, min(l.h * 0.07, (hy - l.y) * 0.5)
    local bx, by = cx - bw * 0.15, hy - bh
    nvgBeginPath(nvg); nvgRect(nvg, bx, by, bw, bh)
    nvgFillColor(nvg, col(PAL.building)); nvgFill(nvg); inkStroke(nvg, 1.2)
    for i = 0, 5 do
        nvgBeginPath(nvg); nvgRect(nvg, bx + bw * (0.06 + i * 0.155), by + bh * 0.45, bw * 0.09, bh * 0.3)
        nvgFillColor(nvg, col(PAL.glass, 0.8)); nvgFill(nvg)
    end
    nvgBeginPath(nvg); nvgRoundedRect(nvg, bx + bw * 0.12, by - bh * 0.42, bw * 0.76, bh * 0.5, 3)
    nvgFillColor(nvg, col(PAL.bad)); nvgFill(nvg); inkStroke(nvg, 1.2)
    Art.TextPlain(nvg, bx + bw * 0.5, by - bh * 0.17, "金牌驾校", max(9, bh * 0.38), PAL.gold, 1)
    nvgBeginPath(nvg); nvgRect(nvg, bx - bw * 0.35, hy - bh * 0.55, bw * 0.3, bh * 0.55)
    nvgFillColor(nvg, col(PAL.building, 1, 0.92)); nvgFill(nvg); inkStroke(nvg, 1.2)
    end
    -- 草地
    local gy = max(l.y, hy)
    nvgBeginPath(nvg); nvgRect(nvg, l.x, gy, l.w, l.y + l.h - gy)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, 0, gy, 0, l.y + l.h, col(PAL.grassDark), col(PAL.grass)))
    nvgFill(nvg)
    -- 路面
    local W = Config.ROAD_HALF_W
    quadGround(nvg, -W - 0.3, W + 0.3, Z_FAR, Z_NEAR)
    nvgFillColor(nvg, col({ 196, 198, 190, 255 })); nvgFill(nvg)          -- 路缘
    quadGround(nvg, -W, W, Z_FAR, Z_NEAR)
    nvgFillColor(nvg, col(PAL.asphalt)); nvgFill(nvg)
    -- 路面横纹（滚动 → 速度感）
    local base = floor(carS / 6) * 6
    for i = 18, -2, -1 do
        local s0 = base + i * 6
        local z1 = zOf(s0)
        if z1 > Z_NEAR - 3 and z1 < Z_FAR then
            quadGround(nvg, -W, W, z1 + 2.2, z1)
            nvgFillColor(nvg, col(PAL.asphaltDk, 0.55)); nvgFill(nvg)
        end
    end
    -- 黄色边线
    for side = -1, 1, 2 do
        quadGround(nvg, side * (W - 0.2), side * (W - 0.05), Z_FAR, Z_NEAR)
        nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg)
    end
    -- 白色虚线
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

--- 路边装饰：雪糕筒 + 树，从远到近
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

---------------------------------------------------------------------------
-- 考点物体
---------------------------------------------------------------------------
-- 地面标线（永远在车下面画）
local function drawEventGround(nvg, e)
    if not e or e.state == "gone" or e.kind ~= "line" then return end
    local zl = zOf(e.s) - 0.9
    if zl > Z_NEAR and zl < Z_FAR then
        quadGround(nvg, -Config.ROAD_HALF_W + 0.25, Config.ROAD_HALF_W - 0.25, zl + 0.45, zl)
        nvgFillColor(nvg, col(PAL.lineWhite)); nvgFill(nvg)
    end
end

-- 立起来的物体：在车头前方的画在车之后（贴着车头停下时不会被引擎盖挡住），已经被甩到车后的画在车之前
local function drawEventObjects(nvg, e, t, front)
    if not e or e.state == "gone" then return end
    local z = zOf(e.s)
    if z < Z_NEAR or z > Z_FAR then return end
    if (z >= Z_FRONT - 0.3) ~= front then return end
    local sc = Sc(0, z) * PROP_SCALE
    if e.kind == "line" then
        local sx, sy = P(Config.ROAD_HALF_W + 0.7, 0, z - 0.6)
        CharArt.StopSign(nvg, sx, sy, Sc(0, z - 0.6) * PROP_SCALE, 1)
        if e.fade > 0.01 then
            for i = -1, 1 do
                local x, y = P(i * 1.3, 0, z)
                CharArt.Cone(nvg, x, y, sc, e.fade, 0)
            end
        end
    elseif e.kind == "goose" then
        local x, y = P(e.x, e.fh, z)
        if not e.fly then Art.SoftShadow(nvg, x, y, sc * 0.45, sc * 0.1, 0.8) end
        local honk = e.honkT > 0 or (e.state == "decided" and sin(t * 3) > 0.6)
        CharArt.Goose(nvg, x, y, Sc(e.fh, z) * PROP_SCALE, t, e.walk, honk, e.fly)
    end
end

---------------------------------------------------------------------------
-- 教练车（3D 盒子投影：车尾 + 后窗 + 车顶灯牌）
---------------------------------------------------------------------------
-- u = 离车尾的距离；刹车时车尾抬起、加速时车尾下沉（模块级变量，避免每帧建闭包）
local curPitch = 0
local function dh(u) return curPitch * (2.25 - u) * 0.6 end

local function drawCar(nvg, car, shakeX)
    curPitch = car.pitch
    local zr, hw = Z_REAR, Config.CAR_HALF_W
    nvgSave(nvg)
    nvgTranslate(nvg, shakeX, 0)
    -- 影子
    quadGround(nvg, -hw - 0.15, hw + 0.15, zr + 4.6, zr - 0.25)
    nvgFillColor(nvg, nvgRGBA(20, 24, 30, 90)); nvgFill(nvg)
    -- 引擎盖（向前下倾，车头 0.75m）
    local u3, u4 = 3.3, 4.5
    quad3(nvg, -hw, 0.75 + dh(u4), zr + u4, hw, 0.75 + dh(u4), zr + u4, hw, 0.97 + dh(u3), zr + u3, -hw, 0.97 + dh(u3), zr + u3)
    nvgFillColor(nvg, col(PAL.carWhite)); nvgFill(nvg); inkStroke(nvg, 1.5)
    -- 车顶
    local cw = 0.74
    local r1, r2 = 1.45, 3.0
    local rh = 1.45
    quad3(nvg, -cw, rh + dh(r2), zr + r2, cw, rh + dh(r2), zr + r2, cw, rh + dh(r1), zr + r1, -cw, rh + dh(r1), zr + r1)
    nvgFillColor(nvg, col(PAL.carWhite, 1, 0.97)); nvgFill(nvg); inkStroke(nvg, 1.5)
    -- 车顶灯牌「教练车」
    local s1, s2, sh = 2.0, 2.5, 0.32
    quad3(nvg, -0.5, rh + sh + dh(s2), zr + s2, 0.5, rh + sh + dh(s2), zr + s2, 0.5, rh + sh + dh(s1), zr + s1, -0.5, rh + sh + dh(s1), zr + s1)
    nvgFillColor(nvg, col(PAL.lineYellow, 1, 1.05)); nvgFill(nvg); inkStroke(nvg, 1.2)
    quad3(nvg, -0.5, rh + sh + dh(s1), zr + s1, 0.5, rh + sh + dh(s1), zr + s1, 0.5, rh + dh(s1), zr + s1, -0.5, rh + dh(s1), zr + s1)
    nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg); inkStroke(nvg, 1.2)
    local lx, ly = P(0, rh + sh * 0.5 + dh(s1), zr + s1)
    local _, ly2 = P(0, rh + sh + dh(s1), zr + s1)
    Art.TextPlain(nvg, lx, ly, "教练车", max(9, (ly - ly2) * 1.35), PAL.bad, 1)
    -- 后窗（斜面）
    local w1, w2 = 0.95, 1.45
    quad3(nvg, -cw, rh + dh(w2), zr + w2, cw, rh + dh(w2), zr + w2, hw - 0.06, 0.98 + dh(w1), zr + w1, -hw + 0.06, 0.98 + dh(w1), zr + w1)
    nvgFillColor(nvg, col(PAL.glass)); nvgFill(nvg); inkStroke(nvg, 1.5)
    -- 后窗反光
    quad3(nvg, -cw * 0.6, rh - 0.05 + dh(w2), zr + w2 - 0.03, -cw * 0.3, rh - 0.05 + dh(w2), zr + w2 - 0.03,
        -hw * 0.1, 1.02 + dh(w1), zr + w1 + 0.03, -hw * 0.45, 1.02 + dh(w1), zr + w1 + 0.03)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 60)); nvgFill(nvg)
    -- 后备箱盖
    quad3(nvg, -hw, 0.98 + dh(w1), zr + w1, hw, 0.98 + dh(w1), zr + w1, hw, 0.97 + dh(0), zr, -hw, 0.97 + dh(0), zr)
    nvgFillColor(nvg, col(PAL.carWhite)); nvgFill(nvg); inkStroke(nvg, 1.5)
    -- 车轮
    for side = -1, 1, 2 do
        quad3(nvg, side * 0.62, 0.38 + dh(0), zr + 0.4, side * 0.9, 0.38 + dh(0), zr + 0.4, side * 0.9, 0, zr + 0.4, side * 0.62, 0, zr + 0.4)
        nvgFillColor(nvg, col(PAL.tyre)); nvgFill(nvg)
    end
    -- 车尾面
    local d0 = dh(0)
    quad3(nvg, -hw, 0.97 + d0, zr, hw, 0.97 + d0, zr, hw, 0.3 + d0, zr, -hw, 0.3 + d0, zr)
    nvgFillColor(nvg, col(PAL.carWhite, 1, 0.94)); nvgFill(nvg); inkStroke(nvg, 2)
    -- 红腰线
    quad3(nvg, -hw, 0.66 + d0, zr, hw, 0.66 + d0, zr, hw, 0.58 + d0, zr, -hw, 0.58 + d0, zr)
    nvgFillColor(nvg, col(PAL.carRed)); nvgFill(nvg)
    -- 尾灯（刹车时亮）
    local glow = car.brakeLight
    for side = -1, 1, 2 do
        local x1, x2 = side * 0.6, side * 0.86
        if glow > 0.05 then
            local gx, gy = P((x1 + x2) / 2, 0.8 + d0, zr)
            local gr = Sc(0.8, zr) * 0.45
            nvgBeginPath(nvg); nvgCircle(nvg, gx, gy, gr)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy, gr * 0.1, gr, nvgRGBA(255, 60, 50, Art.clamp255(200 * glow)), nvgRGBA(255, 60, 50, 0)))
            nvgFill(nvg)
        end
        quad3(nvg, x1, 0.88 + d0, zr, x2, 0.88 + d0, zr, x2, 0.72 + d0, zr, x1, 0.72 + d0, zr)
        nvgFillColor(nvg, glow > 0.5 and nvgRGBA(255, 90, 80, 255) or col({ 170, 30, 36, 255 })); nvgFill(nvg); inkStroke(nvg, 1.2)
    end
    -- 「学」字牌
    quad3(nvg, -0.27, 0.92 + d0, zr - 0.01, 0.27, 0.92 + d0, zr - 0.01, 0.27, 0.7 + d0, zr - 0.01, -0.27, 0.7 + d0, zr - 0.01)
    nvgFillColor(nvg, col(PAL.lineYellow)); nvgFill(nvg); inkStroke(nvg, 1.2)
    local xx, xy = P(0, 0.81 + d0, zr)
    Art.TextPlain(nvg, xx, xy, "学", Sc(0.8, zr) * 0.2, PAL.ink, 1)
    -- 保险杠
    quad3(nvg, -hw - 0.03, 0.34 + d0, zr - 0.05, hw + 0.03, 0.34 + d0, zr - 0.05, hw + 0.03, 0.22 + d0, zr - 0.05, -hw - 0.03, 0.22 + d0, zr - 0.05)
    nvgFillColor(nvg, col({ 70, 74, 84, 255 })); nvgFill(nvg)
    -- 排气管
    local ex, ey = P(-0.55, 0.26 + d0, zr - 0.06)
    fillCircle(nvg, ex, ey, Sc(0.26, zr) * 0.05, col({ 40, 40, 46, 255 }))
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 粒子 / 飘字 / 横幅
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
                    nvgSave(nvg); nvgTranslate(nvg, x, y); nvgRotate(nvg, p.rot)
                    nvgBeginPath(nvg); nvgEllipse(nvg, 0, 0, sc * 0.12, sc * 0.045)
                    nvgFillColor(nvg, nvgRGBA(255, 255, 255, Art.clamp255(255 * min(1, k * 2)))); nvgFill(nvg)
                    nvgStrokeColor(nvg, nvgRGBA(150, 150, 160, Art.clamp255(200 * min(1, k * 2)))); nvgStrokeWidth(nvg, 1); nvgStroke(nvg)
                    nvgRestore(nvg)
                elseif p.kind == "smoke" then
                    fillCircle(nvg, x, y, sc * (0.15 + (1 - k) * 0.35), col(p.color, k * 0.6))
                else -- spark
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

local function drawBanner(nvg, l, b)
    if not b.text or b.t <= 0 then return end
    local k = 1 - b.t / b.max                    -- 0 → 1
    local a = min(1, b.t / 0.25)
    local pop = k < 0.12 and (1.6 - k / 0.12 * 0.6) or 1
    local y = l.y + l.h * 0.36
    local size = min(40, l.w * 0.1)
    nvgSave(nvg)
    nvgTranslate(nvg, l.x + l.w / 2, y)
    nvgScale(nvg, pop, pop)
    nvgRotate(nvg, -0.05)
    local bw = Art.TextWidth(b.text, size) + 40
    nvgBeginPath(nvg); nvgRoundedRect(nvg, -bw / 2, -size * 0.85, bw, size * 1.7, 12)
    nvgFillColor(nvg, nvgRGBA(20, 22, 30, Art.clamp255(150 * a))); nvgFill(nvg)
    nvgStrokeColor(nvg, col(b.color, a)); nvgStrokeWidth(nvg, 3); nvgStroke(nvg)
    Art.Text(nvg, 0, 0, b.text, size, b.color, a)
    if b.sub then Art.Text(nvg, 0, size * 1.25, b.sub, size * 0.6, PAL.text, a) end
    nvgRestore(nvg)
end

---------------------------------------------------------------------------
-- 整个上半屏
---------------------------------------------------------------------------
-- opts: slow(0..1 子弹时间强度), exam, slowHint(秒), lessonText, eventText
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
        drawEventObjects(nvg, d.prev, t, false)
        drawEventObjects(nvg, d.cur, t, false)
        drawCar(nvg, d.car, 0)
        drawEventObjects(nvg, d.prev, t, true)
        drawEventObjects(nvg, d.cur, t, true)
        drawParticles(nvg, d)
        drawFloaters(nvg, d)
    end
    nvgRestore(nvg)
    nvgSave(nvg)
    nvgScissor(nvg, l.x, l.y, l.w, l.h)

    local slow = opts.slow or 0
    if slow > 0.01 then
        -- 子弹时间：四周泛红 + 上下黑边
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

    -- 左上：第几节 · 考点进度；考试时显示「考试中」
    local tag = opts.tagText
    if tag then
        local tw = Art.TextWidth(tag, 14) + 20
        nvgBeginPath(nvg); nvgRoundedRect(nvg, l.x + 8, l.y + 8, tw, 26, 13)
        nvgFillColor(nvg, opts.exam and col(PAL.bad, 0.9) or nvgRGBA(20, 24, 32, 170)); nvgFill(nvg)
        Art.TextPlain(nvg, l.x + 8 + tw / 2, l.y + 21, tag, 14, PAL.text, 1)
    end
    -- 左下：车速
    if d then
        local sx, sy = l.x + 10, l.y + l.h - 52
        nvgBeginPath(nvg); nvgRoundedRect(nvg, sx, sy, 84, 42, 12)
        nvgFillColor(nvg, nvgRGBA(20, 24, 32, 170)); nvgFill(nvg)
        local fast = d.car.v > Config.CRUISE + 0.5
        Art.TextPlain(nvg, sx + 34, sy + 22, d.kmhText, 26, fast and PAL.bad or PAL.text, 1)
        Art.TextPlain(nvg, sx + 66, sy + 26, "km/h", 12, PAL.textDim, 1)
    end
    nvgRestore(nvg)
end

return RoadArt
