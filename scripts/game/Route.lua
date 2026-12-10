-- Route.lua
-- 路线系统：把考点序列编译成带真实几何的路径（引道 / 直道 / 圆弧弯道 / 路口），
-- 提供「里程 → 世界坐标 + 朝向」采样查询，供 2.5D 真透视渲染、导航条与事件定位共用。
--
-- 坐标约定：wx 向右、wz 向前（车辆初始朝向），h 为车身纵轴相对 +Z 的偏角，
-- 右转为正（自上方俯视顺时针）。曲率 k = dh/ds，右转 k>0，左转 k<0。

local Config = require("game/Config")

local Route = {}
Route.__index = Route

local sin, cos, abs, min, rad = math.sin, math.cos, math.abs, math.min, math.rad

local DS = 1.0

---@class RouteSegment
---@field idx integer
---@field kind string
---@field geo string
---@field s0 number
---@field s1 number
---@field evS number
---@field angle number
---@field radius number
---@field curv number
---@field width number
---@field dir number

---@class RouteSample
---@field x number
---@field z number
---@field h number
---@field s number

---@class RouteMark
---@field s number
---@field kind string
---@field dir number
---@field idx integer
---@field geo string

---@class Route
---@field segments RouteSegment[]
---@field samples RouteSample[]
---@field marks RouteMark[]
---@field length number

-- 每种考点的几何：pre = 事件点之前的引道长度，post = 通过后的缓冲长度
local GEO = {
    start        = { geo = "straight", pre = 16, post = 20 },
    line         = { geo = "straight", pre = 34, post = 18 },
    goose        = { geo = "straight", pre = 34, post = 18 },
    bus_stop     = { geo = "straight", pre = 30, post = 18 },
    lane_change  = { geo = "straight", pre = 30, post = 18 },
    park         = { geo = "straight", pre = 26, post = 16 },
    park_exit    = { geo = "straight", pre = 22, post = 14 },
    shift        = { geo = "straight", pre = 24, post = 16 },
    night_road   = { geo = "straight", pre = 30, post = 18 },
    crosswalk    = { geo = "crossing", pre = 30, post = 18, width = 4.5 },
    intersection = { geo = "crossing", pre = 30, post = 18, width = 16.5 },
    turn         = { geo = "arc", pre = 24, post = 18, radius = 13, angle = 90 },
    turn_left    = { geo = "arc", pre = 24, post = 18, radius = 13, angle = 90, dir = -1 },
    turn_right   = { geo = "arc", pre = 24, post = 18, radius = 13, angle = 90, dir = 1 },
    turn_s       = { geo = "scurve", pre = 24, post = 18, radius = 14, angle = 60 },
}

local function geoOf(kind)
    return GEO[kind] or GEO.line
end

---@param plan string[]
---@param opts table?
---@return Route
function Route.Compile(plan, opts)
    opts = opts or {}
    ---@type Route
    local rt = setmetatable({}, Route)
    rt.segments = {}
    rt.marks = {}
    rt.samples = {}

    local samples = rt.samples
    local x, z, h = 0, 0, 0
    local s = 0
    local autoDir = opts.firstTurnDir or 1
    rt.turnDir = autoDir

    local function emit(ns, nh)
        if ns <= 0 then return end
        local k = (nh - h) / ns
        local left = ns
        while left > 0.0001 do
            local step = min(DS, left)
            local hm = h + k * step * 0.5
            x = x + sin(hm) * step
            z = z + cos(hm) * step
            h = h + k * step
            s = s + step
            samples[#samples + 1] = { x = x, z = z, h = h, s = s }
            left = left - step
        end
    end

    samples[#samples + 1] = { x = 0, z = 0, h = 0, s = 0 }
    emit(opts.lead or 26, h)

    for i, kind in ipairs(plan) do
        local def = geoOf(kind)
        local dir = def.dir or autoDir
        ---@type RouteSegment
        local seg = { idx = i, kind = kind, geo = def.geo, s0 = s, dir = dir, evS = 0 }
        emit(def.pre, h)
        seg.evS = s
        if def.geo == "arc" then
            local ang = rad(def.angle or 90) * dir
            local len = abs(ang) * def.radius
            seg.angle = ang
            seg.radius = def.radius
            seg.curv = ang / len
            emit(len, h + ang)
            autoDir = -autoDir
        elseif def.geo == "scurve" then
            -- S 弯：先向 dir 转 angle，再反向转 2×angle，再转回 angle（净朝向不变）
            local ang = rad(def.angle or 60) * dir
            local len = abs(ang) * def.radius
            seg.angle = ang
            seg.radius = def.radius
            emit(len, h + ang)
            emit(len * 2, h - 2 * ang)
            emit(len, h + ang)
        elseif def.geo == "crossing" then
            seg.width = def.width
            emit(def.width, h)
        end
        emit(def.post, h)
        seg.s1 = s
        rt.segments[#rt.segments + 1] = seg
        rt.marks[#rt.marks + 1] = { s = seg.evS, kind = kind, dir = dir, idx = i, geo = def.geo }
    end

    emit(opts.tail or 70, h)
    rt.length = s
    return rt
end

--- 里程 → 世界坐标，返回 x, z, h 三个值（渲染热路径，不分配表）
---@param s number
---@return number, number, number
function Route:Sample(s)
    local S = self.samples
    local n = #S
    if n == 0 then return 0, s, 0 end
    if s <= 0 then
        local p = S[1]
        return p.x - sin(p.h) * s, p.z - cos(p.h) * s, p.h
    end
    if s >= S[n].s then
        local p = S[n]
        local d = s - p.s
        return p.x + sin(p.h) * d, p.z + cos(p.h) * d, p.h
    end
    local i = self._hint or 1
    if i < 1 or i >= n or S[i].s > s or S[i + 1].s <= s then
        local lo, hi = 1, n
        while hi - lo > 1 do
            local mid = (lo + hi) >> 1
            if S[mid].s <= s then lo = mid else hi = mid end
        end
        i = lo
    end
    self._hint = i
    local a, b = S[i], S[i + 1]
    local span = b.s - a.s
    local t = span > 0.0001 and (s - a.s) / span or 0
    return a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t, a.h + (b.h - a.h) * t
end

--- 里程 → 世界坐标（表形式，供非热路径使用）
---@param s number
---@return { x: number, z: number, h: number }
function Route:At(s)
    local x, z, h = self:Sample(s)
    return { x = x, z = z, h = h }
end

--- 所在分段
---@param s number
---@return RouteSegment?
function Route:SegmentAt(s)
    for i = #self.segments, 1, -1 do
        local seg = self.segments[i]
        if s >= seg.s0 then return seg end
    end
    return self.segments[1]
end

--- 里程 + 横向偏移 → 世界坐标
---@param s number
---@param off number
---@return number, number, number
function Route:Offset(s, off)
    local p = self:At(s)
    return p.x + cos(p.h) * off, p.z - sin(p.h) * off, p.h
end

--- 里程处的曲率（1/米，右转为正），直道为 0
---@param s number
---@return number
function Route:CurvatureAt(s)
    local seg = self:SegmentAt(s)
    if seg and seg.geo == "arc" and seg.s1 and s <= seg.s1 then return seg.curv or 0 end
    return 0
end

--- 前方 nextS 里程处的相对转向（弧度），用于导航条与弯道预警
---@param s number
---@param ahead number
---@return number
function Route:HeadingDelta(s, ahead)
    local a = self:At(s).h
    local b = self:At(s + ahead).h
    return b - a
end

return Route
