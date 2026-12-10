-- game/verify_render.lua
-- 渲染层验证：用真实 UrhoXRuntime 跑完整驾驶流程并逐帧渲染（含 NavStrip / RoadArt / CabinView）。
-- 目的：确认新增的路线渲染、导航条、单踏板脚部特写在真实 nvg 调用下不报错。
-- 运行：.cli/UrhoXRuntime game/verify_render.lua -tapcode_dir=/workspace -tool_mode

local function run()
    local UI = require("urhox-libs/UI")
    local Config = require("game/Config")
    local Game = require("game/Game")
    local Views = require("game/Views")
    local Screens = require("game/Screens")
    local Problems = require("game/Problems")
    local Route = require("game/Route")

    print("[render] init")
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
                bold = "Fonts/NotoSansSC-Bold.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
    })
    Views.Init()
    Game.Init({ startInSchool = true })
    local root = Screens.Build()
    UI.SetRoot(root)

    -- 手动给各控件一个布局（模拟器没有 Yoga 布局）
    local W, H = 390, 844
    local L = {
        road = { 0, 44, W, 524 }, nav = { 0, 44, W, 46 }, mirror = { 288, 96, 94, 62 },
        dash = { 0, 568, W, 34 }, cabin = { 0, 602, W, 164 }, brake = { 216, 774, 166, 62 },
    }
    local function place(w, t)
        w.layout = { x = t[1], y = t[2], w = t[3], h = t[4] }
    end

    local nvgs = {}
    local renders = 0

    -- 用真实的 NanoVG 上下文（headless 下 shader 会跳过，但路径构建与状态机仍会执行）
    local vg = nvgCreate(1)
    assert(vg and vg > 0 or type(vg) == "userdata", "nvgCreate failed")

    local function walk(w, fn)
        fn(w)
        for _, c in ipairs(w.children or {}) do walk(c, fn) end
    end

    local function renderAll()
        walk(root, function(w)
            local mt = getmetatable(w)
            local name = mt and mt.__name
            if name == "RoadView" then place(w, L.road)
            elseif name == "NavStrip" then place(w, L.nav)
            elseif name == "MirrorView" then place(w, L.mirror)
            elseif name == "DashStrip" then place(w, L.dash)
            elseif name == "CabinView" then place(w, L.cabin)
            elseif name == "BrakePedal" then place(w, L.brake)
            elseif w.layout == nil then
                w.layout = { x = 10, y = 10, w = 100, h = 100 }
            end
            if w.visible ~= false and w.Render then
                w:Render(vg)
                renders = renders + 1
            end
        end)
    end

    -- 跑三种难度的驾驶，每种渲染若干帧
    local plans = {
        { tier = 1, mode = "sub3", name = "D1 直道" },
        { tier = 4, mode = "sub3", name = "D4 路口" },
        { tier = 5, mode = "sub3", name = "D5 S弯" },
    }
    local DT = 1 / 30
    for _, sc in ipairs(plans) do
        print("[render] scenario: " .. sc.name)
        Game.OpenSchool()
        Game.school.selectedTier = sc.tier
        Game.SelectMode(sc.mode)
        Game.EnterIntro()
        assert(Game.StartLesson(), "StartLesson failed for " .. sc.name)
        local d = Game.drive
        assert(d and d.route, "drive should have a route")
        print(string.format("[render]   plan=%s routeLen=%.1f marks=%d",
            table.concat(d.plan, ">"), d.route.length, #d.route.marks))

        for i = 1, 30 * 20 do
            if i % 3 == 0 then
                local e = d.cur
                if e and e.state == "decided" and not d:StudentBraking() then
                    local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                    if u <= 1.0 then d.coachBrake = true end
                end
            end
            Game.Update(DT)
            Game.dirty = true
            Screens.Refresh()
            if i % 6 == 0 then renderAll() end
            if d.done then break end
        end
        -- 手动渲染几种边界状态：导航条在无 cur / 转弯中 / 等灯中
        d.waitLight = true
        d.env.signal = "red"
        renderAll()
        d.waitLight = false
        d.cur = nil
        renderAll()
        print(string.format("[render]   ok, total renders=%d, done=%s", renders, tostring(d.done)))
    end

    -- 单独验证 S 弯路线渲染（直接构造，不依赖课程）
    do
        print("[render] direct S-curve route")
        Game.OpenSchool()
        Game.school.selectedTier = 5
        Game.SelectMode("sub3")
        Game.EnterIntro()
        Game.StartLesson()
        local d = Game.drive
        d.route = Route.Compile({ "start", "turn_s", "intersection", "turn_s", "park" }, {})
        d.plan = { "start", "turn_s", "intersection", "turn_s", "park" }
        d.nextIdx = 1
        d.cur = nil
        d.prev = nil
        d:Spawn(Config.FIRST_SPAWN)
        for _ = 1, 60 * 8 do
            Game.Update(DT)
            Game.dirty = true
            Screens.Refresh()
            renderAll()
            if d.done then break end
        end
        print("[render]   S-curve route ok")
    end

    print("[render] ALL RENDER CHECKS PASSED (renders=" .. renders .. ")")
end

function Start()
    local ok, err = pcall(run)
    if not ok then
        print("[RENDER VERIFY FAILED] " .. tostring(err))
        print(debug.traceback())
    end
    engine:Exit()
end
