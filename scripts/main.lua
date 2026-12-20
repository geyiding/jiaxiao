---@diagnostic disable: undefined-global

-- Keep the original school simulation available without loading or syncing
-- its career save while the student prototype is running.
local STUDENT_MODE = true
if STUDENT_MODE then
    local Student = require("student/Game")
    function Start() Student.start() end
    function HandleUpdate(_, data) Student.update(data["TimeStep"]:GetFloat()) end
    function HandleBackground() Student.background() end
    function HandleForeground() Student.foreground() end
    function Stop() Student.stop() end
    return
end

-- ============================================================================
-- 驾校教练模拟器 · 完整版（v0.2~v0.5 + 正式美术 + 本地音效 + 双端存档）
-- 方案文档：docs/GDD.md
-- 桌面调试：空格=副刹（按住），Z=喊话指令盘，1/2/3=喊话选项，X=安抚，T=枸杞茶
-- ============================================================================

local UI = require("urhox-libs/UI")
local Game = require("game/Game")
local Views = require("game/Views")
local Screens = require("game/Screens")
local Audio = require("game/Audio")

function Start()
    print("=== [Jiaxiao] Start() ===")
    graphics.windowTitle = "驾校教练模拟器"
    math.randomseed(os.time())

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
    UI.SetRoot(Screens.Build())
    Game.StartupSync()

    SubscribeToEvent("Update", "HandleUpdate")
    if SubscribeToEvent then
        pcall(SubscribeToEvent, "AppWillResignActive", "HandleBackground")
        pcall(SubscribeToEvent, "AppDidEnterBackground", "HandleBackground")
        pcall(SubscribeToEvent, "AppDidBecomeActive", "HandleForeground")
    end
    print("=== [Jiaxiao] Start() complete ===")
end

local function HandleKeys()
    if not input then return end
    Game.brakeKey = input:GetKeyDown(KEY_SPACE)
    if input:GetKeyPress(KEY_Z) then Game.ToggleYellWheel() end
    if input:GetKeyPress(KEY_1) and Game.drive then
        local opts = Game.drive:GetYellOptions()
        if opts[1] then Game.CastYell(opts[1].cmd) end
    end
    if input:GetKeyPress(KEY_2) and Game.drive then
        local opts = Game.drive:GetYellOptions()
        if opts[2] then Game.CastYell(opts[2].cmd) end
    end
    if input:GetKeyPress(KEY_3) and Game.drive then
        local opts = Game.drive:GetYellOptions()
        if opts[3] then Game.CastYell(opts[3].cmd) end
    end
    if input:GetKeyPress(KEY_X) then Game.Calm() end
    if input:GetKeyPress(KEY_T) then Game.Tea() end
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()
    HandleKeys()
    Game.Update(dt)
    Screens.Refresh()
end

function HandleBackground()
    Game.OnBackground()
end

function HandleForeground()
    Game.OnForeground()
end

function Stop()
    print("[Jiaxiao] Stop")
    Game.OnBackground()
    Audio.Shutdown()
    UI.Shutdown()
end
