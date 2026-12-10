-- game/verify_route.lua
-- 路线系统 + 驾驶流程的离线验证：不渲染，只跑逻辑，结果打到 stdout。
-- 运行：.cli/UrhoXRuntime game/verify_route.lua -tapcode_dir=/workspace -tool_mode
-- 注意：Runtime 读的是 dist 里的构建产物，改完必须先 build。

local function run()
    local Route = require("game/Route")
    local Config = require("game/Config")
    local Problems = require("game/Problems")
    local Student = require("game/Student")
    local Drive = require("game/Drive")
    local Game = require("game/Game")

    print("=== 1. Route 几何 ===")
    local rt = Route.Compile({ "start", "line", "crosswalk", "turn_right", "intersection", "turn_s", "park" }, {})
    print(string.format("route length=%.1fm, samples=%d, marks=%d", rt.length, #rt.samples, #rt.marks))
    for i, seg in ipairs(rt.segments) do
        print(string.format("  seg%d kind=%-12s geo=%-8s s=[%.1f,%.1f] evS=%.1f dir=%d w=%s",
            i, seg.kind, seg.geo, seg.s0, seg.s1, seg.evS, seg.dir, tostring(seg.width)))
    end

    -- 转弯 90 度
    local turnSeg
    for _, seg in ipairs(rt.segments) do
        if seg.geo == "arc" then turnSeg = seg end
    end
    assert(turnSeg, "should have an arc segment")
    local _, _, hB = rt:Sample(turnSeg.s0 - 2)
    local _, _, hA = rt:Sample(turnSeg.s1 + 2)
    local delta = math.deg(hA - hB)
    print(string.format("  arc heading delta=%.1fdeg (expect ~90)", delta))
    assert(math.abs(delta - 90) < 3.0, "arc should be ~90deg")

    -- S 弯：净朝向不变
    local sSeg
    for _, seg in ipairs(rt.segments) do
        if seg.geo == "scurve" then sSeg = seg end
    end
    if sSeg then
        local _, _, sB = rt:Sample(sSeg.s0 - 2)
        local _, _, sA = rt:Sample(sSeg.s1 + 2)
        local sDelta = math.deg(sA - sB)
        print(string.format("  scurve net heading delta=%.1fdeg (expect ~0)", sDelta))
        assert(math.abs(sDelta) < 3.0, "scurve should return to original heading")
        assert(sSeg.s1 - sSeg.s0 > 60, "scurve should be long enough to feel like a curve")
    end

    -- 采样单调
    local prevS = -1
    for _, p in ipairs(rt.samples) do
        assert(p.s > prevS, "samples must be strictly increasing")
        prevS = p.s
    end
    print("  samples strictly increasing: OK")
    for _, q in ipairs({ -10, 0, 20, 60, rt.length, rt.length + 50 }) do
        local x, z, h = rt:Sample(q)
        assert(type(x) == "number" and type(z) == "number" and type(h) == "number", "Sample returns numbers")
    end
    print("  Sample(-10..length+50): OK")
    assert(math.abs(rt:CurvatureAt(turnSeg.evS) - turnSeg.curv) < 1e-6, "CurvatureAt on arc")
    assert(math.abs(rt:CurvatureAt(5)) < 1e-6, "CurvatureAt on straight")

    print("=== 2. 难度分层（3 节课 × 6 难度，考点数量必须保持不变） ===")
    -- 与 Game.lua 的 LESSON_PLANS 保持一致
    local LESSON_PLANS = {
        { "start", "line", "turn", "park" },
        { "start", "turn", "crosswalk", "line", "park" },
        { "start", "turn", "intersection", "turn_s", "park" },
    }
    for lesson, plan in ipairs(LESSON_PLANS) do
        local lastCount = nil
        for tier = 1, 6 do
            local out = Game.RoutePlan(plan, tier)
            print(string.format("  L%d D%d (%d) -> %s", lesson, tier, #out, table.concat(out, " > ")))
            assert(#out == #plan, string.format("L%d D%d: event count changed", lesson, tier))
            -- 不允许连续两个同款考点（会显得单调）
            for i = 2, #out do
                assert(out[i] ~= out[i - 1], string.format("L%d D%d: duplicate adjacent %s", lesson, tier, out[i]))
            end
            -- 未解锁的路段不能出现
            if tier < 2 then
                for _, k in ipairs(out) do assert(k ~= "turn" and k ~= "turn_s", "L" .. lesson .. " D1 must be straight") end
            end
            if tier < 3 then
                for _, k in ipairs(out) do assert(k ~= "crosswalk", "L" .. lesson .. " D" .. tier .. " has crosswalk") end
            end
            if tier < 4 then
                for _, k in ipairs(out) do assert(k ~= "intersection", "L" .. lesson .. " D" .. tier .. " has intersection") end
            end
            if tier < 5 then
                for _, k in ipairs(out) do assert(k ~= "turn_s", "L" .. lesson .. " D" .. tier .. " has scurve") end
            end
            lastCount = #out
        end
        -- D2 起，每节课都该有转弯（否则玩家永远只看到直道）
        local d2 = Game.RoutePlan(plan, 2)
        local hasTurn = false
        for _, k in ipairs(d2) do if k == "turn" then hasTurn = true end end
        assert(hasTurn, string.format("L%d: D2 should have a turn", lesson))
    end
    print("  event count constant, no duplicates, unlocks respected: OK")

    print("=== 3. 三种路线各跑一局 ===")
    local scenarios = {
        { name = "D1 全直道",   tier = 1, plan = { "start", "line", "goose", "park" } },
        { name = "D3 转弯+人行道", tier = 3, plan = { "start", "turn", "line", "crosswalk", "park" } },
        { name = "D4 路口红绿灯", tier = 4, plan = { "start", "turn", "crosswalk", "intersection", "park" } },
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
            -- 测试 AI：障碍物类考点在「最晚来得及」时踩副刹；路口/人行道靠自动缓刹
            local e = d.cur
            if e and e.state == "decided" and not d:StudentBraking() then
                local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                if u <= 1.0 then d.coachBrake = true end
            end
            if not e or e.state ~= "decided" then d.coachBrake = false end
        end
        print(string.format("  [%s] frames=%d (%.1fs) done=%s crashed=%s waited=%.1fs",
            sc.name, frames, frames * DT, tostring(d.done), tostring(d.crashed), waited * DT))
        print(string.format("     outcomes=%s  violations=%d", table.concat(got, ","), d.stats.violation or 0))
        assert(d.done, sc.name .. ": lesson should finish")
        assert((d.stats.crash or 0) == 0, sc.name .. ": auto-brake AI should not crash")
        assert((d.stats.violation or 0) == 0, sc.name .. ": auto-brake AI should not run the light")
    end

    print("=== 4. 问题表完整性 ===")
    local noCore = {}
    for _, prob in ipairs(Problems.LIST) do
        local hasCore = false
        for _, f in ipairs(prob.fixes) do
            if f == "brake" or f == "yell" or f == "calm" then hasCore = true end
        end
        if not hasCore then noCore[#noCore + 1] = prob.id end
    end
    print(string.format("  problems=%d, without brake/yell/calm=%d", #Problems.LIST, #noCore))
    assert(#Problems.LIST == 142, "142 problems")
    assert(#noCore == 0, "every problem solvable by brake or voice")
    local clutch = 0
    for _, prob in ipairs(Problems.LIST) do
        if prob.name:find("离合") or prob.line:find("离合") then clutch = clutch + 1 end
    end
    print(string.format("  problems mentioning 离合: %d", clutch))
    assert(clutch == 0, "no manual-clutch problems left")

    print("=== ALL CHECKS PASSED ===")
end

function Start()
    local ok, err = pcall(run)
    if not ok then
        print("[VERIFY FAILED] " .. tostring(err))
        print(debug.traceback())
    end
    engine:Exit()
end
