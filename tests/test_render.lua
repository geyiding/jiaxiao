-- tests/test_render.lua  —  渲染冒烟测试（严格 NanoVG 桩 + Art.STRICT）
-- 把所有 Render 路径按「待机态 / 激活态 / 极值态」各跑一遍：nil 颜色、NaN 坐标、越界颜色、
-- Save/Restore 不配对、非字符串文本都会直接报错。
-- 运行（仓库根目录）：lua5.4 tests/test_render.lua
package.path = "scripts/?.lua;tests/?.lua;" .. package.path
local Stubs = require("stubs")
local realPrint = print
print = function() end
local Config = require("game/Config")
local Art = require("game/Art")
local CharArt = require("game/CharArt")
local Game = require("game/Game")
local Views = require("game/Views")
local Screens = require("game/Screens")
Art.STRICT = true

local pass, fail = 0, 0
local function try(name, fn)
    local ok, err = pcall(fn)
    if ok then
        local ok2, err2 = pcall(Stubs.CheckBalanced)
        if ok2 then pass = pass + 1 else fail = fail + 1; realPrint("FAIL: " .. name .. " -> " .. tostring(err2)) end
    else
        fail = fail + 1; realPrint("FAIL: " .. name .. " -> " .. tostring(err))
    end
end

math.randomseed(7)
Views.Init()
Game.Init()
local root = Screens.Build()
local NVG = {}

local function place(w, x, y, ww, hh) w.layout = { x = x, y = y, w = ww, h = hh }; return w end
-- 两种屏幕：360×667（窄矮）与 390×844（标准）
local LAYOUTS = {
    { road = { 0, 44, 360, 363 }, cabin = { 0, 407, 360, 176 }, brake = { 188, 595, 164, 64 } },
    { road = { 0, 44, 390, 540 }, cabin = { 0, 584, 390, 176 }, brake = { 204, 772, 178, 64 } },
}
local views = {}
for i, L in ipairs(LAYOUTS) do
    views[i] = {
        place(Views.RoadView {}, table.unpack(L.road)),
        place(Views.CabinView {}, table.unpack(L.cabin)),
        place(Views.BrakePedal {}, table.unpack(L.brake)),
        place(Views.BPBar {}, 90, 17, 56, 10),
        place(Views.SkillBar {}, 60, 200, 200, 12),
    }
end

local function renderAll()
    for _, set in ipairs(views) do
        for _, w in ipairs(set) do w:Render(NVG) end
    end
    Stubs.Walk(root, function(w)
        local mt = getmetatable(w)
        local n = mt and mt.__name
        if n == "Icon" or n == "Portrait" or n == "ResultArt" or n == "BPBar" or n == "SkillBar" then
            w.layout = { x = 10, y = 10, w = n == "Icon" and 32 or 160, h = n == "Icon" and 32 or 190 }
            w:Render(NVG)
        end
    end)
end

local function step(n, dt)
    for _ = 1, n do
        Game.Update(dt or 1 / 60)
        Screens.Refresh()
        renderAll()
    end
end

-- 待机态：学员卡
try("intro idle", function() renderAll() end)

-- 激活态：一节课里依次强制 4 种意图，并穿插副刹 / 喊停 / 安抚
try("lesson all intents", function()
    local intents = { "gas", "good", "freeze", "late" }
    local k = 0
    Game.student.Roll = function() k = k + 1; return intents[(k - 1) % 4 + 1] end
    assert(Game.StartLesson(), "start lesson refused")
    local guard = 0
    while Game.state == "drive" and guard < 60 * 90 do
        guard = guard + 1
        local d = Game.drive
        local e = d.cur
        Game.brakeTouch = false
        if e and e.state == "decided" then
            if e.intent == "gas" then
                local u = (e.s - d.car.s) - d.car.v ^ 2 / (2 * Config.COACH_DECEL)
                Game.brakeTouch = u < 0.8
            elseif e.intent == "freeze" and e.t > 0.2 and not e.yellOk then
                Game.Yell()
            end
        elseif e and e.state == "approach" and Game.CanCalm() then
            Game.Calm()
        end
        if guard % 90 == 0 then Game.Tea() end
        Game.Update(1 / 60)
        Screens.Refresh()
        if guard % 2 == 0 then renderAll() end
    end
    Game.student.Roll = nil
    assert(Game.state == "lessonEnd", "lesson did not end: " .. Game.state)
    renderAll()
end)

try("crash line + goose (airbag, feathers, cones)", function()
    Game.Next()
    Game.student.Roll = function() return "gas" end
    local guard = 0
    while Game.state == "drive" and guard < 60 * 90 do
        guard = guard + 1
        Game.brakeTouch = false
        step(1)
    end
    Game.student.Roll = nil
    assert(Game.state == "lessonEnd" or Game.state == "faint", "unexpected " .. Game.state)
end)

try("exam (locked brake, slowmo)", function()
    Game.Reset()
    Game.lesson = Config.LESSONS
    Game.state = "lessonEnd"
    Game.student.skill = 60
    assert(Game.Next(), "exam refused")
    Game.SetBrakeTouch(true)
    local guard = 0
    while Game.state == "drive" and guard < 60 * 60 do
        guard = guard + 1
        step(1)
    end
    Game.SetBrakeTouch(false)
    assert(Game.state == "final", "exam end state " .. Game.state)
    Screens.OnState()
    renderAll()
end)

-- 极值态：所有表情、血压爆表、技能/紧张满格、极速、结算三种画面
try("extreme", function()
    for _, face in ipairs({ "hum", "focus", "nervous", "panic", "freeze", "proud", "happy", "annoyed", "dizzy", "cry" }) do
        CharArt.Auntie(NVG, 100, 100, 40, face, 3.3)
        CharArt.Auntie(NVG, 100, 100, 6, face, 0)
    end
    Game.Reset()
    Game.StartLesson()
    local d = Game.drive
    Game.student.skill, Game.student.tension, Game.student.dep = 100, 100, 9
    d.car.v = Config.V_MAX
    d.airbag, d.shake, d.flash = 0.4, 1, 0.5
    d:Banner("完美救场！", "perfect", "0.0m", 1.6)
    Game.timeScale = Config.SLOWMO_SCALE
    Game.footHintT, Game.slowHintT = 2, 2
    Game.student.bubble, Game.student.bubbleT = "一二三四五六七八九十一二", 1
    for _ = 1, 30 do d:Particle("cone", 0, d.car.s + 5, 1, 1, 1, 1, 1, Config.PAL.cone, 1) end
    renderAll()
    Game.AddBP(Config.BP_MAX)          -- 一次撞车加爆：下一帧应进入气晕
    step(2)
    assert(Game.state == "faint", "should faint, got " .. Game.state)
    Screens.OnState()
    for _, mode in ipairs({ "pass", "fail", "faint" }) do
        local ra = Views.ResultArt { mode = mode }
        place(ra, 0, 0, 324, 190); ra:Render(NVG)
        place(ra, 0, 0, 40, 30); ra:Render(NVG)
    end
    local p = Views.Portrait { face = "panic" }
    place(p, 0, 0, 150, 200); p:Render(NVG)
end)

try("refresh does not rebuild", function()
    local created = Stubs.created
    for _ = 1, 50 do Game.dirty = true; Screens.Refresh() end
    assert(Stubs.created == created, "widgets created during Refresh")
end)

try("global pointer-up releases only the brake finger", function()
    local up = Stubs.inputHandlers.PointerUp
    assert(up, "PointerUp hook missing")
    Game.Reset(); Game.StartLesson()
    local brake = views[1][3]
    brake.props.onPointerDown({ pointerId = 3 })
    assert(Game.brakeTouch, "brake not pressed")
    up({ pointerId = 5 })
    assert(Game.brakeTouch, "other finger released the brake")
    up({ pointerId = 3 })
    assert(not Game.brakeTouch, "brake finger did not release")
end)

realPrint(string.format("test_render: %d passed, %d failed (nvg calls: %d)", pass, fail, Stubs.calls))
if fail > 0 then os.exit(1) end
