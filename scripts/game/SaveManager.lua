-- SaveManager.lua
-- 双端存档架构（本地 30s 自动保存 + 云端 120s 自动保存 + 独立偏好 prefs.json + 换设备防覆盖弹窗 + 10s 看门狗）
-- 规范依据：minigame-ui-spec/references/save-architecture.md

local School = require("game/School")

local SaveManager = {}

local PREFS_FILE = "jiaxiao-prefs.json"
local SAVE_DIR = "saves"
local SAVE_FILE = "saves/jiaxiao-save.json"
local TMP_FILE = "saves/jiaxiao-save.tmp"
local BAK_FILE = "saves/jiaxiao-save.bak.json"

local CLOUD_KEY_HAS  = "jiaxiao_has_save"
local CLOUD_KEY_META = "jiaxiao_save_meta"
local CLOUD_KEY_DATA = "jiaxiao_save_data"

local LOCAL_INTERVAL = 30.0
local CLOUD_INTERVAL = 120.0
local CLOUD_TIMEOUT  = 10.0

local state = {
    prefs = { musicEnabled = true, sfxEnabled = true, vibrateEnabled = true },
    localTimer = 0,
    cloudTimer = 0,
    localSavedAt = 0,
    cloudSavedAt = 0,
    localFailed = false,
    cloudFailed = false,
    cloudBusy = false,
    cloudReqId = 0,
    cloudWatchdog = 0,
    cloudSyncedOnStart = false,
    cloudGateOpen = false,        -- 无本地档且有云档读取失败时锁定，防静默覆写
    startupStatus = "idle",       -- idle | checking | ready | cloud_fail
    startupMsg = "",
    dirty = false,
}

local function nowSec()
    if common and type(common.get_server_time) == "function" then
        local ok, t = pcall(common.get_server_time)
        if ok and type(t) == "number" and t > 0 then return math.floor(t) end
    end
    return os.time()
end

local function encodeJson(tbl)
    if not cjson then return false, "cjson_missing" end
    local ok, s = pcall(cjson.encode, tbl)
    return ok, s
end

local function decodeJson(raw)
    if not cjson or type(raw) ~= "string" or raw == "" then return nil end
    local ok, t = pcall(cjson.decode, raw)
    if ok and type(t) == "table" then return t end
    return nil
end

local function readFile(path)
    if not fileSystem or not File then return nil end
    if not fileSystem:FileExists(path) then return nil end
    local f = File(path, FILE_READ)
    if not f or not f:IsOpen() then return nil end
    local raw = f:ReadString()
    f:Close()
    return raw
end

local function writeFile(path, str)
    if not fileSystem or not File then return false end
    local f = File(path, FILE_WRITE)
    if not f or not f:IsOpen() then return false end
    local ok = f:WriteString(str)
    f:Flush()
    f:Close()
    return ok == true
end

local function copyTable(t)
    local ok, s = encodeJson(t)
    if not ok then return t end
    return decodeJson(s) or t
end

function SaveManager.FormatTime(ts)
    if not ts or ts <= 0 then return "尚未保存" end
    return os.date("%m-%d %H:%M:%S", ts)
end

function SaveManager.GetStatus()
    return state
end

---------------------------------------------------------------------------
-- 独立偏好（音乐 / 音效 / 振动）
---------------------------------------------------------------------------
function SaveManager.LoadPrefs()
    local raw = readFile(PREFS_FILE)
    local dec = decodeJson(raw)
    if dec then
        state.prefs.musicEnabled = dec.musicEnabled ~= false
        state.prefs.sfxEnabled = dec.sfxEnabled ~= false
        state.prefs.vibrateEnabled = dec.vibrateEnabled ~= false
    end
    return state.prefs
end

function SaveManager.SavePrefs(prefs)
    if prefs then state.prefs = prefs end
    local ok, s = encodeJson(state.prefs)
    if ok then writeFile(PREFS_FILE, s) end
end

---------------------------------------------------------------------------
-- 本地主存档（.tmp 回读校验 + .bak 备份）
---------------------------------------------------------------------------
function SaveManager.PeekLocal()
    local raw = readFile(SAVE_FILE)
    local dec = decodeJson(raw)
    if dec and dec.version then return dec end
    local bak = decodeJson(readFile(BAK_FILE))
    if bak and bak.version then return bak end
    return nil
end

function SaveManager.SaveLocal(schoolState, opts)
    opts = opts or {}
    if not schoolState then return false end
    if not opts.keepTimestamp then
        schoolState.savedAt = nowSec()
        schoolState.saveSeq = (schoolState.saveSeq or 0) + 1
    end
    local ok, encoded = encodeJson(schoolState)
    if not ok then
        state.localFailed = true
        return false
    end
    if not fileSystem then
        -- 无头纯 Lua 环境（无 UrhoX fileSystem）只更新内存时间戳
        state.localSavedAt = schoolState.savedAt
        state.localFailed = false
        state.localTimer = 0
        return true
    end
    fileSystem:CreateDir(SAVE_DIR)
    -- 原子写：先写 tmp，校验可读且合法后再替换主文件与 bak
    if not writeFile(TMP_FILE, encoded) then
        state.localFailed = true
        return false
    end
    local verify = decodeJson(readFile(TMP_FILE))
    if not verify or verify.saveSeq ~= schoolState.saveSeq then
        state.localFailed = true
        return false
    end
    local prev = readFile(SAVE_FILE)
    if prev then writeFile(BAK_FILE, prev) end
    if not writeFile(SAVE_FILE, encoded) then
        state.localFailed = true
        return false
    end
    state.localSavedAt = schoolState.savedAt
    state.localFailed = false
    state.localTimer = 0
    return true
end

---------------------------------------------------------------------------
-- 云端 3 键同步
---------------------------------------------------------------------------
function SaveManager.IsCloudAvailable()
    if not clientCloud then return false end
    local ok, uid = pcall(function() return clientCloud.userId end)
    return ok and uid ~= nil and tostring(uid) ~= "0" and tostring(uid) ~= ""
end

local function isNewer(a, b)
    if not b then return true end
    if not a then return false end
    local ta, tb = tonumber(a.savedAt) or 0, tonumber(b.savedAt) or 0
    if ta ~= tb then return ta > tb end
    return (tonumber(a.saveSeq) or 0) > (tonumber(b.saveSeq) or 0)
end

local function makeSummary(schoolState)
    return {
        savedAt = schoolState.savedAt or 0,
        saveSeq = schoolState.saveSeq or 0,
        version = schoolState.version or 1,
        progress = (schoolState.level or 1) * 1000 + (schoolState.pennants or 0),
    }
end

function SaveManager.SaveCloud(schoolState, cb)
    if not schoolState then if cb then cb(false) end; return false end
    if not SaveManager.IsCloudAvailable() then
        state.cloudFailed = true
        if cb then cb(false, "offline") end
        return false
    end
    if state.cloudBusy then
        if cb then cb(false, "busy") end
        return false
    end
    state.cloudBusy = true
    state.cloudReqId = state.cloudReqId + 1
    local reqId = state.cloudReqId
    state.cloudWatchdog = CLOUD_TIMEOUT

    local snapshot = copyTable(schoolState)
    local meta = makeSummary(snapshot)

    local okCall = pcall(function()
        local batch = clientCloud:BatchSet()
        batch:SetInt(CLOUD_KEY_HAS, 1)
        batch:Set(CLOUD_KEY_META, meta)
        batch:Set(CLOUD_KEY_DATA, {
            savedAt = snapshot.savedAt,
            saveSeq = snapshot.saveSeq,
            payload = snapshot,
        })
        batch:Save({
            timeout = CLOUD_TIMEOUT,
            success = function()
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                state.cloudFailed = false
                state.cloudSavedAt = snapshot.savedAt or nowSec()
                state.cloudTimer = 0
                state.cloudSyncedOnStart = true
                if cb then cb(true) end
            end,
            error = function(err)
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                state.cloudFailed = true
                if cb then cb(false, err) end
            end,
        })
    end)
    if not okCall then
        state.cloudBusy = false
        state.cloudWatchdog = 0
        state.cloudFailed = true
        if cb then cb(false, "exception") end
        return false
    end
    return true
end

function SaveManager.FetchCloudData(cb)
    if not SaveManager.IsCloudAvailable() then
        if cb then cb(false, nil, "offline") end
        return false
    end
    state.cloudBusy = true
    state.cloudReqId = state.cloudReqId + 1
    local reqId = state.cloudReqId
    state.cloudWatchdog = CLOUD_TIMEOUT

    local okCall = pcall(function()
        local batch = clientCloud:BatchGet()
        batch:Get(CLOUD_KEY_DATA)
        batch:Load({
            timeout = CLOUD_TIMEOUT,
            success = function(res)
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                local wrap = res and res.values and res.values[CLOUD_KEY_DATA]
                local payload = wrap and wrap.payload or wrap
                if type(payload) == "table" and payload.version then
                    state.cloudSavedAt = payload.savedAt or state.cloudSavedAt
                    state.cloudFailed = false
                    if cb then cb(true, School.New(payload)) end
                else
                    state.cloudFailed = true
                    if cb then cb(false, nil, "corrupt") end
                end
            end,
            error = function(err)
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                state.cloudFailed = true
                if cb then cb(false, nil, err) end
            end,
        })
    end)
    if not okCall then
        state.cloudBusy = false
        state.cloudWatchdog = 0
        state.cloudFailed = true
        if cb then cb(false, nil, "exception") end
    end
    return true
end

function SaveManager.StartupSync(onResolved)
    local localSave = SaveManager.PeekLocal()
    if localSave then
        state.localSavedAt = localSave.savedAt or 0
    end
    if not SaveManager.IsCloudAvailable() then
        state.startupStatus = "ready"
        state.cloudSyncedOnStart = false
        state.cloudGateOpen = true
        local chosen = localSave and School.New(localSave) or School.DefaultState()
        if onResolved then onResolved("local", chosen) end
        return
    end

    state.startupStatus = "checking"
    state.cloudBusy = true
    state.cloudReqId = state.cloudReqId + 1
    local reqId = state.cloudReqId
    state.cloudWatchdog = CLOUD_TIMEOUT
    state.startupCallback = onResolved

    local okCall = pcall(function()
        local batch = clientCloud:BatchGet()
        batch:GetInt(CLOUD_KEY_HAS)
        batch:Get(CLOUD_KEY_META)
        batch:Load({
            timeout = CLOUD_TIMEOUT,
            success = function(res)
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                local hasSave = res and res.iscores and (res.iscores[CLOUD_KEY_HAS] or 0) == 1
                local meta = res and res.values and res.values[CLOUD_KEY_META]
                if not hasSave and not meta then
                    -- 明确无云端存档
                    state.startupStatus = "ready"
                    state.cloudSyncedOnStart = true
                    state.cloudGateOpen = true
                    local chosen = localSave and School.New(localSave) or School.DefaultState()
                    if onResolved then onResolved(localSave and "local" or "new", chosen) end
                    return
                end
                if meta and meta.savedAt then state.cloudSavedAt = meta.savedAt end
                if localSave and not isNewer(meta, localSave) then
                    state.startupStatus = "ready"
                    state.cloudSyncedOnStart = true
                    state.cloudGateOpen = true
                    if onResolved then onResolved("local", School.New(localSave)) end
                else
                    SaveManager.FetchCloudData(function(okData, cloudState)
                        if okData and cloudState then
                            if not localSave or isNewer(cloudState, localSave) then
                                SaveManager.SaveLocal(cloudState, { keepTimestamp = true })
                                state.startupStatus = "ready"
                                state.cloudSyncedOnStart = true
                                state.cloudGateOpen = true
                                if onResolved then onResolved("cloud", cloudState) end
                            else
                                state.startupStatus = "ready"
                                state.cloudSyncedOnStart = true
                                state.cloudGateOpen = true
                                if onResolved then onResolved("local", School.New(localSave)) end
                            end
                        else
                            if localSave then
                                state.startupStatus = "ready"
                                state.cloudGateOpen = true
                                state.cloudFailed = true
                                if onResolved then onResolved("local_offline", School.New(localSave)) end
                            else
                                -- 换设备无本地档 + 已有云档拉取失败：禁止静默新建！
                                state.startupStatus = "cloud_fail"
                                state.cloudGateOpen = false
                                state.cloudFailed = true
                                state.startupMsg = "检测到云端有存档，但本次拉取失败，请重试或手动开始新档"
                                if onResolved then onResolved("cloud_fail", nil) end
                            end
                        end
                    end)
                end
            end,
            error = function(err)
                if reqId ~= state.cloudReqId then return end
                state.cloudBusy = false
                state.cloudWatchdog = 0
                state.cloudFailed = true
                if localSave then
                    state.startupStatus = "ready"
                    state.cloudGateOpen = true
                    if onResolved then onResolved("local_offline", School.New(localSave)) end
                else
                    state.startupStatus = "cloud_fail"
                    state.cloudGateOpen = false
                    state.startupMsg = "云端存档检查失败或超时（" .. tostring(err or "timeout") .. "）"
                    if onResolved then onResolved("cloud_fail", nil) end
                end
            end,
        })
    end)

    if not okCall then
        state.cloudBusy = false
        state.cloudWatchdog = 0
        state.cloudFailed = true
        if localSave then
            state.startupStatus = "ready"
            state.cloudGateOpen = true
            if onResolved then onResolved("local_offline", School.New(localSave)) end
        else
            state.startupStatus = "cloud_fail"
            state.cloudGateOpen = false
            state.startupMsg = "云端服务暂时不可用"
            if onResolved then onResolved("cloud_fail", nil) end
        end
    end
end

function SaveManager.ConfirmNewGameAfterCloudFail()
    state.startupStatus = "ready"
    state.cloudGateOpen = true
    state.cloudSyncedOnStart = true
    local fresh = School.DefaultState()
    SaveManager.SaveLocal(fresh)
    return fresh
end

function SaveManager.MarkDirty()
    state.dirty = true
end

function SaveManager.SaveBoth(schoolState, cb)
    local okL = SaveManager.SaveLocal(schoolState)
    if not SaveManager.IsCloudAvailable() then
        state.cloudFailed = true
        if cb then cb(okL, false) end
        return okL, false
    end
    SaveManager.SaveCloud(schoolState, function(okC)
        if cb then cb(okL, okC) end
    end)
    return okL, true
end

function SaveManager.Update(dt, schoolState, allowAutoSave)
    dt = math.min(math.max(dt or 0, 0), 0.05)
    -- 10 秒客户端看门狗：防平台 SDK 漏回调
    if state.cloudBusy and state.cloudWatchdog > 0 then
        state.cloudWatchdog = state.cloudWatchdog - dt
        if state.cloudWatchdog <= 0 then
            state.cloudReqId = state.cloudReqId + 1
            state.cloudBusy = false
            state.cloudFailed = true
            if state.startupStatus == "checking" then
                local localSave = SaveManager.PeekLocal()
                if localSave then
                    state.startupStatus = "ready"
                    state.cloudGateOpen = true
                    if state.startupCallback then state.startupCallback("local_offline", School.New(localSave)) end
                else
                    state.startupStatus = "cloud_fail"
                    state.cloudGateOpen = false
                    state.startupMsg = "云存档读取超时（10s），请重试"
                    if state.startupCallback then state.startupCallback("cloud_fail", nil) end
                end
            end
        end
    end

    if not allowAutoSave or not schoolState or not state.cloudGateOpen then return end

    state.localTimer = state.localTimer + dt
    if state.localTimer >= LOCAL_INTERVAL then
        state.localTimer = 0
        SaveManager.SaveLocal(schoolState)
    end

    if state.cloudSyncedOnStart and SaveManager.IsCloudAvailable() then
        state.cloudTimer = state.cloudTimer + dt
        if state.cloudTimer >= CLOUD_INTERVAL then
            state.cloudTimer = 0
            SaveManager.SaveCloud(schoolState)
        end
    end
end

return SaveManager
