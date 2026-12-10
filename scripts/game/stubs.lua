-- tests/stubs.lua
-- 纯 Lua 环境下的严格 NanoVG / UrhoX UI / File / cjson / clientCloud 桩。

local Stubs = {}

local saveDepth = 0
Stubs.calls = 0

local function isColor(v) return type(v) == "table" and v.__nvgColor end
local function isPaint(v) return type(v) == "table" and v.__nvgPaint end

local function checkNum(fname, i, v)
    if type(v) ~= "number" then
        error(string.format("%s: arg #%d expected number, got %s", fname, i, type(v)), 3)
    end
    if v ~= v or v == math.huge or v == -math.huge then
        error(string.format("%s: arg #%d is NaN/inf", fname, i), 3)
    end
end

local SIG = {
    nvgBeginPath = 0, nvgClosePath = 0, nvgFill = 0, nvgStroke = 0, nvgResetScissor = 0,
    nvgMoveTo = 2, nvgLineTo = 2, nvgQuadTo = 4, nvgBezierTo = 6,
    nvgRect = 4, nvgRoundedRect = 5, nvgCircle = 3, nvgEllipse = 4, nvgArc = 6,
    nvgStrokeWidth = 1, nvgTranslate = 2, nvgRotate = 1, nvgScale = 2,
    nvgScissor = 4, nvgIntersectScissor = 4,
    nvgGlobalAlpha = 1, nvgFontSize = 1, nvgTextAlign = 1, nvgTransform = 6,
}

local function ctxCheck(fname, ctx)
    if ctx == nil then error(fname .. ": ctx is nil", 3) end
end

for name, n in pairs(SIG) do
    _G[name] = function(ctx, ...)
        ctxCheck(name, ctx)
        local args = { ... }
        for i = 1, n do checkNum(name, i, args[i]) end
        Stubs.calls = Stubs.calls + 1
    end
end

function nvgSave(ctx) ctxCheck("nvgSave", ctx); saveDepth = saveDepth + 1 end
function nvgRestore(ctx)
    ctxCheck("nvgRestore", ctx)
    saveDepth = saveDepth - 1
    if saveDepth < 0 then error("nvgRestore without nvgSave", 2) end
end

function nvgRGBA(r, g, b, a)
    for i, v in ipairs({ r, g, b, a }) do
        checkNum("nvgRGBA", i, v)
        if v < 0 or v > 255 or math.floor(v) ~= v then error("nvgRGBA: component out of range / non-integer: " .. tostring(v), 2) end
    end
    return { __nvgColor = true }
end
function nvgRGBAf(r, g, b, a)
    for i, v in ipairs({ r, g, b, a }) do checkNum("nvgRGBAf", i, v) end
    return { __nvgColor = true }
end

function nvgFillColor(ctx, c) ctxCheck("nvgFillColor", ctx); if not isColor(c) then error("nvgFillColor: not a color", 2) end end
function nvgStrokeColor(ctx, c) ctxCheck("nvgStrokeColor", ctx); if not isColor(c) then error("nvgStrokeColor: not a color", 2) end end
function nvgFillPaint(ctx, p) ctxCheck("nvgFillPaint", ctx); if not isPaint(p) then error("nvgFillPaint: not a paint", 2) end end

local function gradient(name, nNum)
    return function(ctx, ...)
        ctxCheck(name, ctx)
        local args = { ... }
        for i = 1, nNum do checkNum(name, i, args[i]) end
        if not isColor(args[nNum + 1]) or not isColor(args[nNum + 2]) then error(name .. ": colors required", 2) end
        return { __nvgPaint = true }
    end
end
nvgLinearGradient = gradient("nvgLinearGradient", 4)
nvgRadialGradient = gradient("nvgRadialGradient", 4)
nvgBoxGradient = gradient("nvgBoxGradient", 6)

Stubs.mockImages = false
function nvgCreateImage(ctx, path, flags)
    ctxCheck("nvgCreateImage", ctx)
    if Stubs.mockImages then return 1 end
    return 0
end
function nvgImageSize(ctx, h)
    ctxCheck("nvgImageSize", ctx)
    return 256, 256
end
function nvgImagePattern(ctx, ox, oy, ex, ey, angle, img, alpha)
    ctxCheck("nvgImagePattern", ctx)
    checkNum("nvgImagePattern", 1, ox); checkNum("nvgImagePattern", 2, oy)
    checkNum("nvgImagePattern", 3, ex); checkNum("nvgImagePattern", 4, ey)
    checkNum("nvgImagePattern", 5, angle); checkNum("nvgImagePattern", 7, alpha)
    return { __nvgPaint = true }
end

function nvgFontFace(ctx, name)
    ctxCheck("nvgFontFace", ctx)
    if type(name) ~= "string" then error("nvgFontFace: name must be string", 2) end
end
function nvgText(ctx, x, y, s)
    ctxCheck("nvgText", ctx); checkNum("nvgText", 1, x); checkNum("nvgText", 2, y)
    if type(s) ~= "string" then error("nvgText: text must be string, got " .. type(s), 2) end
end

NVG_ALIGN_LEFT, NVG_ALIGN_CENTER, NVG_ALIGN_RIGHT = 1, 2, 4
NVG_ALIGN_TOP, NVG_ALIGN_MIDDLE, NVG_ALIGN_BOTTOM = 8, 16, 32
NVG_CW, NVG_CCW = 2, 1

function Stubs.CheckBalanced()
    if saveDepth ~= 0 then error("nvgSave/nvgRestore unbalanced: depth=" .. saveDepth) end
end

---------------------------------------------------------------------------
-- 轻量 JSON 与虚拟文件系统 / 云存档桩（用于测试 SaveManager 与兑换码）
---------------------------------------------------------------------------
local function jsonEncode(v)
    local tv = type(v)
    if tv == "nil" then return "null"
    elseif tv == "boolean" then return v and "true" or "false"
    elseif tv == "number" then return tostring(v)
    elseif tv == "string" then
        local esc = v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n")
        return '"' .. esc .. '"'
    elseif tv == "table" then
        local isArr = (#v > 0)
        if isArr then
            local parts = {}
            for i = 1, #v do parts[i] = jsonEncode(v[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            local parts = {}
            for k, val in pairs(v) do
                parts[#parts + 1] = jsonEncode(tostring(k)) .. ":" .. jsonEncode(val)
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    end
    return "null"
end

local function jsonDecode(str)
    if type(str) ~= "string" or str == "" then return nil end
    local pos = 1
    local function skip()
        while pos <= #str and str:sub(pos, pos):match("%s") do pos = pos + 1 end
    end
    local parseVal
    local function parseStr()
        pos = pos + 1
        local out = {}
        while pos <= #str do
            local ch = str:sub(pos, pos)
            if ch == '"' then pos = pos + 1; return table.concat(out) end
            if ch == "\\" then
                local nxt = str:sub(pos + 1, pos + 1)
                if nxt == "n" then out[#out + 1] = "\n" else out[#out + 1] = nxt end
                pos = pos + 2
            else
                out[#out + 1] = ch
                pos = pos + 1
            end
        end
        return table.concat(out)
    end
    parseVal = function()
        skip()
        local ch = str:sub(pos, pos)
        if ch == '"' then return parseStr()
        elseif ch == "{" then
            pos = pos + 1
            local obj = {}
            skip()
            if str:sub(pos, pos) == "}" then pos = pos + 1; return obj end
            while pos <= #str do
                skip()
                local k = parseStr()
                skip(); pos = pos + 1 -- ':'
                obj[k] = parseVal()
                skip()
                local sep = str:sub(pos, pos)
                pos = pos + 1
                if sep == "}" then break end
            end
            return obj
        elseif ch == "[" then
            pos = pos + 1
            local arr = {}
            skip()
            if str:sub(pos, pos) == "]" then pos = pos + 1; return arr end
            while pos <= #str do
                arr[#arr + 1] = parseVal()
                skip()
                local sep = str:sub(pos, pos)
                pos = pos + 1
                if sep == "]" then break end
            end
            return arr
        elseif str:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
        elseif str:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
        elseif str:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
        else
            local num = str:match("^%-?%d+%.?%d*", pos)
            if num then pos = pos + #num; return tonumber(num) end
        end
        return nil
    end
    return parseVal()
end

cjson = { encode = jsonEncode, decode = jsonDecode }

Stubs.vfs = {}
FILE_READ, FILE_WRITE = 0, 1
fileSystem = {
    FileExists = function(_, p) return Stubs.vfs[p] ~= nil end,
    CreateDir = function() end,
}
function File(path, mode)
    local f = { _path = path, _mode = mode, _open = true }
    function f:IsOpen() return self._open end
    function f:ReadString() return Stubs.vfs[self._path] or "" end
    function f:WriteString(s) Stubs.vfs[self._path] = s; return true end
    function f:Flush() end
    function f:Close() self._open = false end
    return f
end

Stubs.cloudStore = { iscores = {}, values = {} }
Stubs.cloudMode = "ok" -- ok | error | hang
clientCloud = {
    userId = "test_user_1",
    BatchSet = function()
        local b = { iscores = {}, values = {} }
        function b:SetInt(k, v) self.iscores[k] = v end
        function b:Set(k, v) self.values[k] = v end
        function b:Save(cb)
            if Stubs.cloudMode == "error" then if cb.error then cb.error("mock_err") end
            elseif Stubs.cloudMode == "ok" then
                for k, v in pairs(self.iscores) do Stubs.cloudStore.iscores[k] = v end
                for k, v in pairs(self.values) do Stubs.cloudStore.values[k] = jsonDecode(jsonEncode(v)) end
                if cb.success then cb.success() end
            end
        end
        return b
    end,
    BatchGet = function()
        local b = { keys = {}, ikeys = {} }
        function b:GetInt(k) self.ikeys[#self.ikeys + 1] = k end
        function b:Get(k) self.keys[#self.keys + 1] = k end
        function b:Load(cb)
            if Stubs.cloudMode == "error" then if cb.error then cb.error("mock_err") end
            elseif Stubs.cloudMode == "ok" then
                local res = { iscores = {}, values = {} }
                for _, k in ipairs(self.ikeys) do res.iscores[k] = Stubs.cloudStore.iscores[k] end
                for _, k in ipairs(self.keys) do res.values[k] = Stubs.cloudStore.values[k] end
                if cb.success then cb.success(res) end
            end
        end
        return b
    end,
}

---------------------------------------------------------------------------
-- UrhoX UI 桩
---------------------------------------------------------------------------
local Widget = {}
Widget.__index = Widget
Widget.__name = "Widget"

function Widget:Init(props)
    self.props = props or {}
    self.children = {}
    self.visible = true
    self.layout = { x = 0, y = 0, w = 360, h = 400 }
    for _, c in ipairs(self.props.children or {}) do self:AddChild(c) end
end
function Widget:AddChild(c)
    assert(type(c) == "table" and c.props, "AddChild: child must be a widget")
    self.children[#self.children + 1] = c
    c.parent = self
end
function Widget:GetChildAt(i) return self.children[i] end
function Widget:GetAbsoluteLayout() return self.layout end
function Widget:SetText(t)
    assert(type(t) == "string", "SetText expects string, got " .. type(t))
    self.props.text = t
    Stubs.setTextCount = (Stubs.setTextCount or 0) + 1
end
function Widget:SetDisabled(v) self.props.disabled = v end
function Widget:SetFontColor(c) self.props.fontColor = c end
function Widget:SetVisible(v) self.visible = v end
function Widget:Show() self.visible = true end
function Widget:Hide() self.visible = false end
function Widget:IsVisible() return self.visible end
function Widget:SetStyle(st) for k, v in pairs(st) do self.props[k] = v end end
function Widget:GetValue() return self.props.value or "" end
function Widget:SetValue(v) self.props.value = v end
function Widget:Clear() self.props.value = "" end
function Widget:ScrollToTop() end
function Widget:Destroy() Stubs.destroyed = (Stubs.destroyed or 0) + 1 end
function Widget:ClearChildren() error("ClearChildren is forbidden in this project (UI 只建一次)") end

local function makeClass(base, name)
    local cls = setmetatable({}, { __index = base, __call = function(c, props)
        local o = setmetatable({}, c)
        o:Init(props or {})
        Stubs.created = (Stubs.created or 0) + 1
        return o
    end })
    cls.__index = cls
    cls.__name = name
    cls.Extend = function(self, n) return makeClass(self, n) end
    return cls
end
Widget.Extend = function(self, n) return makeClass(self, n) end
setmetatable(Widget, { __call = function(c, props) local o = setmetatable({}, c); o:Init(props or {}); return o end })

local UI = { Widget = Widget, Scale = { DEFAULT = 1 } }
for _, n in ipairs({ "Panel", "Label", "Button", "Row", "Column", "SafeAreaView", "SimpleGrid", "ScrollView", "Modal", "Toggle", "TextField" }) do
    UI[n] = makeClass(Widget, n)
end
UI.Spacer = function() return UI.Panel { flexGrow = 1 } end
UI.Theme = { FontFace = function(family, weight) return family .. "-" .. weight end }
UI.Init = function() end
UI.Shutdown = function() end
Stubs.inputHandlers = {}
UI.Input = { On = function(name, fn) Stubs.inputHandlers[name] = fn; return 1 end, Off = function() end }
UI.SetRoot = function(r) UI.root = r end
Stubs.UI = UI

package.preload["urhox-libs/UI"] = function() return UI end

function Stubs.Walk(w, fn)
    fn(w)
    for _, c in ipairs(w.children or {}) do Stubs.Walk(c, fn) end
end

return Stubs
