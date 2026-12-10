-- _proc/verify_route.lua
-- 路线系统 + 驾驶流程的离线验证：不渲染，只跑逻辑，把结果打到 stdout。

local function run()
    local Route = require("game/Route")
    local Config = require("game/Config")
    local Problems = require("game/Problems")
    local Student = require("game/Student")
    local Drive = require("game/Drive")

    print("=== 1. Route 几何 ===")
    local rt = Route.Compile({ "start", "line", "crosswalk", "turn_right", "park" }, {})
    print(string.format("route length=%.1fm, samples=%d, marks=%d", rt.length, #rt.samples, #rt.marks))
    for i, seg in ipairs(rt.segments) do
        print(string.format("  seg%d kind=%-11s geo=%-8s s=[%.1f,%.1f] evS=%.1f dir=%d",
            i, seg.kind, seg.geo, seg.s0, seg.s1, seg.evS, seg.dir))
    end
    -- 转弯后朝向应该变化 90 度（取弧段两端之外，避开半格采样误差）
    local turnSeg
    for _, seg in ipairs(rt.segments) do
        if seg.geo == "arc" then turnSeg = seg end
    end
    assert(turnSeg, "should have an arc segment")
    local _, _, hBefore = rt:Sample(turnSeg.s0 - 2)
    local _, _, hAfter = rt:Sample(turnSeg.s1 + 2)
    print(string.format("  heading before turn=%.1fdeg after=%.1fdeg delta=%.1fdeg",
        math.deg(hBefore), math.deg(hAfter), math.deg(hAfter - hBefore)))
    assert(math.abs(math.deg(hAfter - hBefore) - 90) < 3.0, "turn should be ~90deg")

    -- 采样单调性
    local prevS = -1
    for _, p in ipairs(rt.samples) do
        assert(p.s > prevS, "samples must be strictly increasing")
        prevS = p.s
    end
    print("  samples strictly increasing: OK")

    -- 路线上任意点查询
    for _, q in ipairs({ -10, 0, 20, 60, rt.length, rt.length + 50 }) do
        local x, z, h = rt:Sample(q)
        assert(type(x) == "number" and type(z) == "number" and type(h) == "number", "Sample returns numbers")
    end
    print("  Sample(-10..length+50): OK")

    print("=== 2. 难度分层 ===")
    local ROUTE_TIERS = {
        { turns = false, crossings = false },
        { turns = false, crossings = true },
        { turns = true, crossings = true },
    }
    local fullPlan = { "start", "line", "crosswalk", "turn_right", "park" }
    for tier, cfg in ipairs(ROUTE_TIERS) do
        local out = {}
        for _, kind in ipairs(fullPlan) do
            local isTurn = kind:find("turn") ~= nil
            local isCross = kind == "crosswalk"
            local keep = true
            if isTurn and not cfg.turns then keep = false end
            if isCross and not cfg.crossings then keep = false end
            if keep then out[#out + 1] = kind end
        end
        print(string.format("  D%d -> %s", tier, table.concat(out, " > ")))
    end

    print("=== 3. 一整局模拟（D3 含转弯+人行横道） ===")
    math.randomseed(12345)
    local st = Student.New("auntie", nil, 3)
    local got = {}
    local d = Drive.New(st, "lesson", { "start", "line", "crosswalk", "turn_right", "park" },
        function(k) got[#got + 1] = k end,
        { mode = "sub3", tier = 3, v2Enabled = true, weather = "sunny" })
    d.car.v = Config.CRUISE

    local DT = 1 / 30
    local frames, waits, signals = 0, 0, {}
    local maxFrames = 30 * 180
    while not d.done and frames < maxFrames do
        d:Update(DT)
        frames = frames + 1
        if d.waitLight then waits = waits + 1 end
        if d.env.signal ~= "green" then signals[d.env.signal] = (signals[d.env.signal] or 0) + 1 end
        -- 简单 AI：决策后按「最晚还来得及」的余量踩副刹，事件结束后松开
        local e = d.cur
        if e and e.state == "decided" and not d:StudentBraking() then
            local u = (e.s - d.car.s + Config.CAR_PROBE) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
            if u <= 1.0 then d.coachBrake = true end
        end
        if not e or e.state ~= "decided" then d.coachBrake = false end
    end
    print(string.format("  frames=%d (%.1fs), done=%s, crashed=%s", frames, frames * DT, tostring(d.done), tostring(d.crashed)))
    print(string.format("  outcomes: %s", table.concat(got, ",")))
    print(string.format("  wait-frames=%d (红灯/让行), signals=%s", waits,
        table.concat((function() local t = {} for k, v in pairs(signals) do t[#t + 1] = k .. ":" .. v end table.sort(t) return t end)(), " ")))
    print(string.format("  stats: perfect=%d self=%d yell=%d save=%d early=%d grab=%d crash=%d",
        d.stats.perfect or 0, d.stats.self or 0, d.stats.yell or 0,
        d.stats.save or 0, d.stats.early or 0, d.stats.grab or 0, d.stats.crash or 0))
    assert(d.done, "lesson should finish")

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
