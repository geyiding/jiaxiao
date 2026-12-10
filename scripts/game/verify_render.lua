-- game/verify_render.lua
-- 渲染层严格验证：用 tests/stubs.lua 的严格 NanoVG 桩跑完整驾驶流程并逐帧渲染。
-- 桩会检查每个 nvg 调用的参数类型、NaN/Inf、save/restore 配对，能抓出真实 headless 抓不到的坐标错误。
-- 运行：.cli/UrhoXRuntime game/verify_render.lua -tapcode_dir=/workspace -tool_mode

package.path = "?.lua;" .. package.path

local function run()
    local Stubs = require("game/stubs")
    local UI = require("urhox-libs/UI")
    local Config = require("game/Config")
    local Art = require("game/Art")
    local Game = require("game/Game")
    local Views = require("game/Views")
    local Screens = require("game/Screens")
    local Route = require("game/Route")

    Art.STRICT = true
    local NVG = {}
    local renders = 0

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

    local W, H = 390, 844
    local L = {
        road = { 0, 44, W, 524 }, nav = { 0, 44, W, 46 }, mirror = { 288, 96, 94, 62 },
        dash = { 0, 568, W, 34 }, cabin = { 0, 602, W, 164 }, brake = { 216, 774, 166, 62 },
    }
    local function place(w, t) w.layout = { x = t[1], y = t[2], w = t[3], h = t[4] } end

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
            elseif not w.layout then
                w.layout = { x = 10, y = 10, w = 100, h = 100 }
            end
            if w.visible ~= false and w.Render then
                w:Render(NVG)
                renders = renders + 1
            end
        end)
        Stubs.CheckBalanced()
    end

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

        local frames = 0
        for i = 1, 30 * 25 do
            local e = d.cur
            if e and e.state == "decided" and not d:StudentBraking() then
                local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                if u <= 1.0 then d.coachBrake = true end
            end
            if not e or e.state ~= "decided" then d.coachBrake = false end
            Game.Update(DT)
            Game.dirty = true
            Screens.Refresh()
            if i % 4 == 0 then renderAll() end
            frames = frames + 1
            if d.done then break end
        end

        -- 边界状态：等灯 / 无当前考点
        d.waitLight = true; d.env.signal = "red"; renderAll()
        d.waitLight = false; d.cur = nil; renderAll()
        print(string.format("[render]   ok frames=%d done=%s renders=%d", frames, tostring(d.done), renders))
    end

    -- 直接构造 S 弯路线渲染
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
        for _ = 1, 30 * 10 do
            Game.Update(DT)
            Game.dirty = true
            Screens.Refresh()
            renderAll()
            if d.done then break end
        end
        print("[render]   S-curve route ok")
    end

    -- 驾校主页 / 结算页也要渲染到
    Game.OpenSchool()
    Game.dirty = true
    Screens.Refresh()
    renderAll()
    print("[render] school page ok")

    print("[render] ALL RENDER CHECKS PASSED (renders=" .. renders .. ", nvg calls=" .. Stubs.calls .. ")")
end

function Start()
    local ok, err = pcall(run)
    if not ok then
        print("[RENDER VERIFY FAILED] " .. tostring(err))
        print(debug.traceback())
    end
    engine:Exit()
end
