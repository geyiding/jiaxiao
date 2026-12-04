-- AssetLoader.lua
-- 懒加载并缓存 PNG 贴图句柄与尺寸；支持等比精灵绘制（contain/cover/旋转/镜像/着色）与真九宫格缩放绘制。
-- 无图形上下文（如纯 Lua 桩未提供 nvgCreateImage 或贴图缺失）时返回 false，由调用方平滑回退到程序化矢量兜底。

local AssetLoader = {}

local cacheImg = {}     -- [relPath] = handle (0 表示加载失败)
local cacheSize = {}    -- [relPath] = { w, h }
local min, max = math.min, math.max

AssetLoader.PRESETS = {
    card        = { path = "image/ui/ui_card.png",        border = 48 },
    cell        = { path = "image/ui/ui_cell.png",        border = 24 },
    cell_sel    = { path = "image/ui/ui_cell_sel.png",    border = 28 },
    pill        = { path = "image/ui/ui_pill.png",        border = 24 },
    btn_primary = { path = "image/ui/ui_btn_primary.png", border = 30 },
    btn_yell    = { path = "image/ui/ui_btn_yell.png",    border = 28 },
    btn_calm    = { path = "image/ui/ui_btn_calm.png",    border = 28 },
    brake_panel = { path = "image/ui/ui_brake_panel.png", border = 32 },
}

local FALLBACK_COLS = {
    card        = { { 46, 52, 70, 255 },  { 255, 204, 64, 255 } },
    cell        = { { 34, 38, 52, 255 },  { 76, 86, 114, 255 } },
    cell_sel    = { { 42, 48, 66, 255 },  { 255, 204, 64, 255 } },
    pill        = { { 28, 32, 44, 240 },  { 255, 204, 64, 220 } },
    btn_primary = { { 250, 196, 48, 255 },{ 42, 38, 51, 255 } },
    btn_yell    = { { 196, 110, 36, 255 },{ 42, 38, 51, 255 } },
    btn_calm    = { { 52, 128, 140, 255 },{ 42, 38, 51, 255 } },
    brake_panel = { { 190, 44, 44, 255 }, { 42, 38, 51, 255 } },
}

function AssetLoader.Resolve(nvg, relPath)
    if not nvg or not relPath or type(nvgCreateImage) ~= "function" then return nil, 0, 0 end
    local h = cacheImg[relPath]
    if h == nil then
        local ok, res = pcall(nvgCreateImage, nvg, relPath, 0)
        h = (ok and type(res) == "number" and res > 0) and res or 0
        cacheImg[relPath] = h
        if h > 0 and type(nvgImageSize) == "function" then
            local ok2, iw, ih = pcall(nvgImageSize, nvg, h)
            if ok2 and iw and ih and iw > 0 and ih > 0 then
                cacheSize[relPath] = { iw, ih }
            end
        end
    end
    if h <= 0 then return nil, 0, 0 end
    local sz = cacheSize[relPath]
    if not sz then return h, 128, 128 end
    return h, sz[1], sz[2]
end

--- 在矩形 (x, y, w, h) 内按 contain/cover/fill 绘制贴图；成功返回 true
function AssetLoader.DrawSprite(nvg, relPath, x, y, w, h, opts)
    local hImg, iw, ih = AssetLoader.Resolve(nvg, relPath)
    if not hImg or w <= 0 or h <= 0 then return false end
    opts = opts or {}
    local fit = opts.fit or "contain"
    local dw, dh = w, h
    if fit ~= "fill" and iw > 0 and ih > 0 then
        local ir = iw / ih
        local br = w / max(1, h)
        if (fit == "contain" and ir > br) or (fit == "cover" and ir < br) then
            dw = w
            dh = w / ir
        else
            dh = h
            dw = h * ir
        end
    end
    local ax = opts.anchorX or 0.5
    local ay = opts.anchorY or 0.5
    local cx = x + w * ax
    local cy = y + h * ay
    local x0 = -dw * ax
    local y0 = -dh * ay
    local alpha = opts.alpha ~= nil and opts.alpha or 1.0

    nvgSave(nvg)
    if fit == "cover" then nvgIntersectScissor(nvg, x, y, w, h) end
    nvgTranslate(nvg, cx, cy)
    if opts.rot and opts.rot ~= 0 then nvgRotate(nvg, opts.rot) end
    if opts.flipX then nvgScale(nvg, -1, 1) end

    local paint
    if opts.tint and type(nvgImagePatternTinted) == "function" then
        local t = opts.tint
        local a = max(0, min(255, math.floor((t[4] or 255) * alpha + 0.5)))
        paint = nvgImagePatternTinted(nvg, x0, y0, dw, dh, 0, hImg, nvgRGBA(t[1], t[2], t[3], a))
    else
        paint = nvgImagePattern(nvg, x0, y0, dw, dh, 0, hImg, alpha)
    end
    nvgBeginPath(nvg)
    if opts.radius and opts.radius > 0 then
        nvgRoundedRect(nvg, x0, y0, dw, dh, opts.radius)
    else
        nvgRect(nvg, x0, y0, dw, dh)
    end
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    nvgRestore(nvg)
    return true
end

--- 真九宫格拉伸绘制（四角保真不变形）；无图时使用四层立体倒角兜底
function AssetLoader.DrawNineSlice(nvg, preset, x, y, w, h, alpha)
    if not nvg or w <= 1 or h <= 1 then return end
    alpha = alpha ~= nil and alpha or 1.0
    local cfg = AssetLoader.PRESETS[preset]
    if cfg then
        local hImg, iw, ih = AssetLoader.Resolve(nvg, cfg.path)
        if hImg and iw > 0 and ih > 0 then
            local sb = min(cfg.border or 28, iw * 0.38, ih * 0.38)
            local db = min(sb * 0.72, w * 0.36, h * 0.36)
            local sx = { 0, sb, iw - sb, iw }
            local sy = { 0, sb, ih - sb, ih }
            local dx = { x, x + db, x + w - db, x + w }
            local dy = { y, y + db, y + h - db, y + h }
            for r = 1, 3 do
                for c = 1, 3 do
                    local sw = sx[c + 1] - sx[c]
                    local sh = sy[r + 1] - sy[r]
                    local dw = dx[c + 1] - dx[c]
                    local dh = dy[r + 1] - dy[r]
                    if dw > 0.3 and dh > 0.3 and sw > 0.3 and sh > 0.3 then
                        local scX = dw / sw
                        local scY = dh / sh
                        local ox = dx[c] - sx[c] * scX
                        local oy = dy[r] - sy[r] * scY
                        local paint = nvgImagePattern(nvg, ox, oy, iw * scX, ih * scY, 0, hImg, alpha)
                        nvgBeginPath(nvg)
                        nvgRect(nvg, dx[c], dy[r], dw, dh)
                        nvgFillPaint(nvg, paint)
                        nvgFill(nvg)
                    end
                end
            end
            return true
        end
    end

    -- 无外部贴图时的四层笔触立体框兜底（绝非单线平框）
    local fc = FALLBACK_COLS[preset] or FALLBACK_COLS.card
    local bg, rim = fc[1], fc[2]
    local a = max(0, min(255, math.floor((bg[4] or 255) * alpha + 0.5)))
    local ra = max(0, min(255, math.floor((rim[4] or 255) * alpha + 0.5)))
    local rad = min(14, h * 0.25)

    -- 底部立体厚度阴影
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y + 3, w, h, rad)
    nvgFillColor(nvg, nvgRGBA(16, 18, 26, max(0, min(255, math.floor(170 * alpha))))); nvgFill(nvg)
    -- 主体底板
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, rad)
    nvgFillColor(nvg, nvgRGBA(bg[1], bg[2], bg[3], a)); nvgFill(nvg)
    -- 顶部高光条
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x + 3, y + 2, max(1, w - 6), max(2, h * 0.16), rad * 0.5)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, max(0, min(255, math.floor(38 * alpha))))); nvgFill(nvg)
    -- 外描边
    nvgBeginPath(nvg); nvgRoundedRect(nvg, x, y, w, h, rad)
    nvgStrokeColor(nvg, nvgRGBA(rim[1], rim[2], rim[3], ra)); nvgStrokeWidth(nvg, 2); nvgStroke(nvg)
    return false
end

function AssetLoader.ClearCache()
    cacheImg = {}
    cacheSize = {}
end

return AssetLoader
