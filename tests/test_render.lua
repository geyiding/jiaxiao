-- tests/test_render.lua
-- 全屏与多页面严格渲染冒烟测试（360×667 与 390×844 双分辨率 · 待机/激活/极值态 + Art.STRICT）。

package.path = "scripts/?.lua;tests/?.lua;" .. package.path
local Stubs = require("stubs")
local realPrint = print
print = function() end
local Config = require("game/Config")
local Problems = require("game/Problems")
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
Game.Init({ startInSchool = true })
local root = Screens.Build()
local NVG = {}

local function place(w, x, y, ww, hh) w.layout = { x = x, y = y, w = ww, h = hh }; return w end
local LAYOUTS = {
    { road = { 0, 44, 360, 347 }, mirror = { 258, 52, 94, 62 }, dash = { 0, 391, 360, 34 }, cabin = { 0, 425, 360, 164 }, brake = { 196, 597, 156, 62 } },
    { road = { 0, 44, 390, 524 }, mirror = { 288, 52, 94, 62 }, dash = { 0, 568, 390, 34 }, cabin = { 0, 602, 390, 164 }, brake = { 216, 774, 166, 62 } },
}
local views = {}
for i, L in ipairs(LAYOUTS) do
    views[i] = {
        place(Views.RoadView {}, table.unpack(L.road)),
        place(Views.MirrorView {}, table.unpack(L.mirror)),
        place(Views.DashStrip {}, table.unpack(L.dash)),
        place(Views.CabinView {}, table.unpack(L.cabin)),
        place(Views.BrakePedal {}, table.unpack(L.brake)),
        place(Views.BPBar {}, 90, 17, 44, 10),
        place(Views.SkillBar {}, 60, 200, 200, 12),
        place(Views.CarPreview {}, 180, 50, 170, 96),
    }
end

local function renderAll()
    for _, set in ipairs(views) do
        for _, w in ipairs(set) do w:Render(NVG) end
    end
    Stubs.Walk(root, function(w)
        local mt = getmetatable(w)
        local n = mt and mt.__name
        if n == "Icon" or n == "Portrait" or n == "ResultArt" or n == "BPBar" or n == "SkillBar" or n == "NineSlice" or n == "RedDot" or n == "CarPreview" then
            w.layout = { x = 10, y = 10, w = n == "Icon" and 32 or (n == "RedDot" and 16 or 150), h = n == "Icon" and 32 or (n == "RedDot" and 16 or 140) }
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

-- 1. 驾校主界面 & 车库改装 & 设置 & 公告（含 PNG 路径开启与关闭双态）
try("school home + garage + settings + notes (procedural & sprite mode)", function()
    Stubs.mockImages = false
    renderAll()
    Screens.OpenGarage(); Screens.RefreshGarage(); renderAll()
    Screens.OpenSettings(); renderAll()
    Stubs.mockImages = true
    renderAll()
    Stubs.mockImages = false
end)

-- 2. 科目三（含灯光模拟、雨夜滤镜、7学员肖像、喊话轮盘）
try("sub3 drive + night light sim + rain + 7 students", function()
    for _, sKey in ipairs(Config.STUDENT_ORDER) do
        CharArt.StudentPortrait(NVG, sKey, 100, 100, 32, "panic", 1.2)
    end
    Game.SelectStudent("auntie")
    Game.SelectMode("sub3")
    Game.EnterIntro()
    Game.StartLesson()
    local d = Game.drive
    d.env.weather = "night"
    d.lightSim.active = true
    d:AdvanceLightSim()
    d:ActivateProblem(Problems.BY_ID["L10"], true)
    d:ActivateProblem(Problems.BY_ID["E10"], true)
    Game.ToggleYellWheel()
    Screens.Refresh()
    step(15)
    d.env.weather = "rain"
    Game.SetCoachSteer(0.5)
    step(15)
end)

-- 3. 科目二正俯视（倒库 / 坡道 / S弯）
try("sub2 topdown maneuvers", function()
    Game.OpenSchool()
    Game.SelectMode("sub2")
    Game.EnterIntro()
    Game.StartLesson()
    for _, m in ipairs({ "reverse_bay", "parallel", "slope", "scurve" }) do
        Game.drive.subject2.maneuver = m
        step(10)
    end
end)

-- 4. 结算（锦旗 / 挂科 + 翻车时间线 / 气晕）+ 考前叮嘱
try("preExam + final pass/fail/faint + timeline", function()
    Game.lesson = Config.LESSONS
    Game.state = "lessonEnd"
    Game.OpenPreExam()
    Screens.RefreshPreExam()
    renderAll()

    Game.timeline = {
        { time = 12, id = "A01", name = "忘系安全带", outcome = "miss", deduct = 100 },
        { time = 28, id = "M02", name = "下车前不拉手刹", outcome = "yell", deduct = 0 },
    }
    Game.passed = true
    Game.examScore = 95
    Game.state = "final"
    Screens.OnState()
    renderAll()

    Game.passed = false
    Game.examScore = 70
    Screens.OnState()
    renderAll()

    Game.state = "faint"
    Screens.OnState()
    renderAll()
end)

-- 5. 控件零重建校验
try("refresh does not rebuild", function()
    local created = Stubs.created
    for _ = 1, 50 do Game.dirty = true; Screens.Refresh() end
    assert(Stubs.created == created, "widgets created during Refresh")
end)

realPrint(string.format("test_render: %d passed, %d failed (nvg calls: %d)", pass, fail, Stubs.calls))
if fail > 0 then os.exit(1) end
