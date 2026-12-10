-- game/verify_all.lua
-- 最终回归验证：路线几何 + 难度分层 + 三种路线实跑 + 问题表完整性 + 渲染严格性。
-- 运行：.cli/UrhoXRuntime game/verify_all.lua -tapcode_dir=/workspace -tool_mode

local function run()
    local Route = require("game/Route")
    local Config = require("game/Config")
    local Problems = require("game/Problems")
    local Student = require("game/Student")
    local Drive = require("game/Drive")
    local Game = require("game/Game")
    local UI = require("urhox-libs/UI")
    local Art = require("game/Art")
    local Views = require("game/Views")
    local Screens = require("game/Screens")
    local Stubs = require("game/stubs")

    local pass, fail = 0, 0
    local function check(name, cond, extra)
        if cond then
            pass = pass + 1
        else
            fail = fail + 1
            print("FAIL: " .. name .. (extra ~= nil and (" -> " .. tostring(extra)) or ""))
        end
    end

    print("=== 1. Route 几何 ===")
    local rt = Route.Compile({ "start", "line", "crosswalk", "turn_right", "intersection", "turn_s", "park" }, {})
    check("route compiled", #rt.segments == 7, #rt.segments)
    check("route length sane", rt.length > 400 and rt.length < 700, rt.length)
    local arcSeg, sSeg
    for _, seg in ipairs(rt.segments) do
        if seg.geo == "arc" then arcSeg = seg end
        if seg.geo == "scurve" then sSeg = seg end
    end
    local _, _, hB = rt:Sample(arcSeg.s0 - 2)
    local _, _, hA = rt:Sample(arcSeg.s1 + 2)
    check("arc is ~90deg", math.abs(math.deg(hA - hB) - 90) < 3, math.deg(hA - hB))
    local _, _, sB = rt:Sample(sSeg.s0 - 2)
    local _, _, sA = rt:Sample(sSeg.s1 + 2)
    check("scurve net heading ~0", math.abs(math.deg(sA - sB)) < 3, math.deg(sA - sB))
    local prevS = -1
    local mono = true
    for _, p in ipairs(rt.samples) do
        if p.s <= prevS then mono = false end
        prevS = p.s
    end
    check("samples strictly increasing", mono)
    check("CurvatureAt on arc", math.abs(rt:CurvatureAt(arcSeg.evS) - arcSeg.curv) < 1e-6)
    check("CurvatureAt on straight", math.abs(rt:CurvatureAt(5)) < 1e-6)

    print("=== 2. 难度分层 ===")
    local LESSON_PLANS = {
        { "start", "line", "turn", "park" },
        { "start", "turn", "crosswalk", "line", "park" },
        { "start", "turn", "intersection", "turn_s", "park" },
    }
    for li, plan in ipairs(LESSON_PLANS) do
        for tier = 1, 6 do
            local out = Game.RoutePlan(plan, tier)
            check(string.format("L%d D%d count", li, tier), #out == #plan, #out)
            for i = 2, #out do
                check(string.format("L%d D%d no adjacent dup", li, tier), out[i] ~= out[i - 1], out[i])
            end
            if tier < 2 then
                for _, k in ipairs(out) do check("L" .. li .. " D1 straight", k ~= "turn" and k ~= "turn_s", k) end
            end
            if tier < 4 then
                for _, k in ipairs(out) do check("L" .. li .. " D" .. tier .. " no intersection", k ~= "intersection", k) end
            end
            if tier < 5 then
                for _, k in ipairs(out) do check("L" .. li .. " D" .. tier .. " no scurve", k ~= "turn_s", k) end
            end
        end
        local d2 = Game.RoutePlan(plan, 2)
        local hasTurn = false
        for _, k in ipairs(d2) do if k == "turn" then hasTurn = true end end
        check(string.format("L%d D2 has turn", li), hasTurn)
    end

    print("=== 3. 三种路线实跑 ===")
    local scenarios = {
        { name = "D1 直道", tier = 1, plan = { "start", "line", "goose", "park" } },
        { name = "D3 转弯+人行道", tier = 3, plan = { "start", "turn", "line", "crosswalk", "park" } },
        { name = "D4 路口红绿灯", tier = 4, plan = { "start", "turn", "crosswalk", "intersection", "park" } },
        { name = "D5 S弯", tier = 5, plan = { "start", "turn_s", "intersection", "park" } },
    }
    for _, sc in ipairs(scenarios) do
        math.randomseed(4321)
        local st = Student.New("auntie", nil, sc.tier)
        local got, waited = {}, 0
        local d = Drive.New(st, "lesson", sc.plan, function(k) got[#got + 1] = k end,
            { mode = "sub3", tier = sc.tier, v2Enabled = true, weather = "sunny" })
        d.car.v = Config.CRUISE
        local DT, frames = 1 / 30, 0
        while not d.done and frames < 30 * 240 do
            d:Update(DT)
            frames = frames + 1
            if d.waitLight then waited = waited + 1 end
            local e = d.cur
            if e and e.state == "decided" and not d:StudentBraking() then
                local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                if u <= 1.0 then d.coachBrake = true end
            end
            if not e or e.state ~= "decided" then d.coachBrake = false end
        end
        print(string.format("  [%s] %.1fs done=%s outcomes=%s waited=%.1fs",
            sc.name, frames * DT, tostring(d.done), table.concat(got, ","), waited * DT))
        check(sc.name .. " finished", d.done)
        check(sc.name .. " no crash", (d.stats.crash or 0) == 0, d.stats.crash)
        check(sc.name .. " no violation", (d.stats.violation or 0) == 0, d.stats.violation)
    end

    print("=== 4. 问题表 ===")
    check("142 problems", #Problems.LIST == 142, #Problems.LIST)
    local noCore, clutch, badCmd = {}, 0, {}
    local cmds = {}
    for _, c in ipairs(Problems.YELL_CMDS) do cmds[c] = true end
    for _, prob in ipairs(Problems.LIST) do
        local hasCore = false
        for _, f in ipairs(prob.fixes) do
            if f == "brake" or f == "yell" or f == "calm" then hasCore = true end
        end
        if not hasCore then noCore[#noCore + 1] = prob.id end
        if prob.name:find("离合") or prob.line:find("离合") then clutch = clutch + 1 end
        if not cmds[prob.yellCmd] then badCmd[#badCmd + 1] = prob.id .. ":" .. prob.yellCmd end
        for _, w in ipairs(prob.wrongCmds or {}) do
            if not cmds[w] then badCmd[#badCmd + 1] = prob.id .. ":wrong:" .. w end
        end
    end
    check("every problem solvable by brake/voice", #noCore == 0, table.concat(noCore, ","))
    check("no manual-clutch problems", clutch == 0, clutch)
    check("all yell cmds valid", #badCmd == 0, table.concat(badCmd, ","))

    print("=== 5. 渲染严格性 ===")
    Art.STRICT = true
    local NVG = {}
    local renders = 0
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

    local seenKinds = {}
    for _, tier in ipairs({ 1, 4, 5 }) do
        for lesson = 1, 3 do
            Game.OpenSchool()
            Game.school.rep = Config.SCHOOL_LEVELS[tier].repNeed
            require("game/School").SyncLevel(Game.school)
            Game.school.selectedTier = tier
            Game.school.selectedMode = "sub3"
            Game.SelectMode("sub3")
            Game.EnterIntro()
            for _ = 1, lesson - 1 do
                Game.tier = tier
                Game.StartLesson()
                Game.drive.done = true
                Game.Update(1 / 30)
            end
            Game.tier = tier
            Game.StartLesson()
            local d = Game.drive
            check(string.format("D%d-L%d has route", tier, lesson), d and d.route ~= nil)
            for _, k in ipairs(d.plan) do seenKinds[k] = true end
            for i = 1, 30 * 25 do
                local e = d.cur
                if e and e.state == "decided" and not d:StudentBraking() then
                    local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                    if u <= 1.0 then d.coachBrake = true end
                end
                if not e or e.state ~= "decided" then d.coachBrake = false end
                Game.Update(1 / 30)
                Game.dirty = true
                Screens.Refresh()
                if i % 5 == 0 then renderAll() end
                if d.done then break end
            end
            if d.cur then
                d.waitLight = true; d.env.signal = "red"; renderAll()
                d.waitLight = false; d.cur = nil; renderAll()
            end
        end
    end
    Game.OpenSchool()
    Game.dirty = true
    Screens.Refresh()
    renderAll()

    for _, must in ipairs({ "turn", "crosswalk", "intersection", "turn_s", "goose", "line", "park", "start" }) do
        check("rendered: " .. must, seenKinds[must] == true)
    end
    check("render produced frames", renders > 100000, renders)

    print(string.format("=== RESULT: %d passed, %d failed (renders=%d, nvg=%d) ===",
        pass, fail, renders, Stubs.calls))
    if fail > 0 then print("=== VERIFY FAILED ===") else print("=== ALL CHECKS PASSED ===") end
end

function Start()
    local ok, err = pcall(run)
    if not ok then
        print("[VERIFY ERROR] " .. tostring(err))
        print(debug.traceback())
    end
    engine:Exit()
end
