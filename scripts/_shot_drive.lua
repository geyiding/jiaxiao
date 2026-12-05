-- 临时验证入口：直接进入练车，用于截图检查车与障碍物的视觉接触
---@diagnostic disable: undefined-global
local UI = require("urhox-libs/UI")
local Game = require("game/Game")
local Views = require("game/Views")
local Screens = require("game/Screens")

function Start()
    graphics.windowTitle = "probe-check"
    math.randomseed(12345)
    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
                bold = "Fonts/MiSans-Bold.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
    })
    Views.Init()
    Game.Init()
    Game.StartLesson()
    UI.SetRoot(Screens.Build())
    SubscribeToEvent("Update", "HandleUpdate")
    print("[Shot] drive started, plan lesson 1")
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()
    Game.brakeKey = false
    Game.Update(dt)
    Screens.Refresh()
end

function Stop()
    UI.Shutdown()
end
