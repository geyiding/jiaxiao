---@diagnostic disable: undefined-global

-- ============================================================================
-- 驾校教练模拟器 · 最小可玩原型
-- 上半屏：2.5D 路况；中部：车内（学员表情 + 脚部特写）；底部：喊停 / 安抚 / 副刹
-- 方案文档：docs/GDD.md
-- 桌面调试：空格 = 副刹（按住），Z = 喊停，X = 安抚
-- ============================================================================

local UI = require("urhox-libs/UI")
local Game = require("game/Game")
local Views = require("game/Views")
local Screens = require("game/Screens")

function Start()
    print("=== [Jiaxiao] Start() ===")
    graphics.windowTitle = "驾校教练模拟器"
    math.randomseed(os.time())

    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
                bold = "Fonts/MiSans-Bold.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
    })
    print("[Jiaxiao] UI initialized")

    Views.Init()
    Game.Init()
    UI.SetRoot(Screens.Build())

    SubscribeToEvent("Update", "HandleUpdate")
    print("=== [Jiaxiao] Start() complete ===")
end

local function HandleKeys()
    if not input then return end
    Game.brakeKey = input:GetKeyDown(KEY_SPACE)
    if input:GetKeyPress(KEY_Z) then Game.Yell() end
    if input:GetKeyPress(KEY_X) then Game.Calm() end
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()
    HandleKeys()
    Game.Update(dt)
    Screens.Refresh()
end

function Stop()
    print("[Jiaxiao] Stop")
    UI.Shutdown()
end
