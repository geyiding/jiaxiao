-- ============================================================================
-- 驾校教练模拟器 (Driving School Coach Simulator)
-- 空项目骨架 · 手机竖屏 · UrhoX 2D UI 工程
-- ============================================================================

local UI = require("urhox-libs/UI")

local CONFIG = {
    Title = "驾校教练模拟器",
    Subtitle = "项目已就绪",
}

local uiRoot_ = nil

function Start()
    graphics.windowTitle = CONFIG.Title

    UI.Init({
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } }
        },
        scale = UI.Scale.DEFAULT,
    })

    uiRoot_ = UI.SafeAreaView {
        width = "100%",
        height = "100%",
        backgroundColor = { 18, 22, 30, 255 },
        children = {
            UI.Panel {
                width = "100%",
                height = "100%",
                justifyContent = "center",
                alignItems = "center",
                gap = 10,
                pointerEvents = "box-none",
                children = {
                    UI.Label {
                        text = CONFIG.Title,
                        fontSize = 26,
                        fontColor = { 255, 255, 255, 255 },
                    },
                    UI.Label {
                        text = CONFIG.Subtitle,
                        fontSize = 14,
                        fontColor = { 140, 160, 200, 200 },
                    },
                },
            },
        },
    }

    UI.SetRoot(uiRoot_)

    SubscribeToEvent("Update", "HandleUpdate")

    print("=== 驾校教练模拟器 启动 (portrait) ===")
end

function Stop()
    UI.Shutdown()
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    -- 游戏逻辑入口
end
