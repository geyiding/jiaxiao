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

    -- 屏幕尺寸：UI.Layout() 用 graphics.width/height 做布局，必须先给值
    local W, H = 390, 844
    graphics.width = W
    graphics.height = H

    local function walk(w, fn)
        fn(w)
        for _, c in ipairs(w.children or {}) do walk(c, fn) end
    end

    local function renderAll()
        UI.Layout()
        walk(root, function(w)
            if w.visible ~= false and w.Render then
                w:Render(NVG)
                renders = renders + 1
            end
        end)
        Stubs.CheckBalanced()
    end

    -- 覆盖 3 节课 × 3 档难度，确保路口 / 人行横道 / S 弯 / 转弯全都真实渲染过
    local scenarios = {}
    for _, tier in ipairs({ 1, 4, 5 }) do
        for lesson = 1, 3 do
            scenarios[#scenarios + 1] = { tier = tier, lesson = lesson }
        end
    end
    local DT = 1 / 30
    local seenKinds = {}
    for _, sc in ipairs(scenarios) do
        local name = string.format("D%d-L%d", sc.tier, sc.lesson)
        print("[render] scenario: " .. name)
        Game.OpenSchool()
        -- SyncLevel 会把难度压回驾校等级上限，先把口碑拉到对应等级
        Game.school.rep = Config.SCHOOL_LEVELS[sc.tier].repNeed
        require("game/School").SyncLevel(Game.school)
        Game.school.selectedTier = sc.tier
        Game.school.selectedMode = "sub3"
        Game.SelectMode("sub3")
        Game.EnterIntro()
        -- 连开 N 节课（lessonEnd 后 Next 会推进）
        for _ = 1, sc.lesson - 1 do
            Game.tier = sc.tier
            assert(Game.StartLesson(), "StartLesson failed")
            Game.drive.done = true
            Game.Update(DT)
        end
        Game.tier = sc.tier
        assert(Game.StartLesson(), "StartLesson failed for " .. name)
        local d = Game.drive
        assert(d and d.route, "drive should have a route")
        print(string.format("[render]   plan=%s routeLen=%.1f marks=%d",
            table.concat(d.plan, ">"), d.route.length, #d.route.marks))
        for _, k in ipairs(d.plan) do seenKinds[k] = true end

        local frames = 0
        for i = 1, 30 * 30 do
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
        if d.cur then
            d.waitLight = true; d.env.signal = "red"; renderAll()
            d.waitLight = false; d.cur = nil; renderAll()
        end
        print(string.format("[render]   ok frames=%d done=%s renders=%d", frames, tostring(d.done), renders))
    end

    -- 关键路段必须都被真实渲染过
    for _, must in ipairs({ "turn", "crosswalk", "intersection", "turn_s" }) do
        assert(seenKinds[must], "segment kind never rendered: " .. must)
    end
    print("[render] all segment kinds rendered: turn/crosswalk/intersection/turn_s")

    -- 直接构造 S 弯路线渲染
    do
        print("[render] direct S-curve route")
        Game.OpenSchool()
        Game.school.rep = Config.SCHOOL_LEVELS[5].repNeed
        require("game/School").SyncLevel(Game.school)
        Game.school.selectedTier = 5
        Game.tier = 5
        Game.SelectMode("sub3")
        Game.EnterIntro()
        Game.tier = 5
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
