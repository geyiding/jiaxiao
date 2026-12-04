-- Audio.lua
-- 本地 WAV 音效与 BGM 管理：独立静音开关、50ms 同音效防抖、首次交互后解锁、后台暂停/恢复。
-- 无音频上下文时（如无头纯 Lua 测试）安全静默降级。

local Audio = {}

Audio.BGM_PATH = "audio/bgm_school.wav"
Audio.SFX_PATHS = {
    click     = "audio/sfx_click.wav",
    brake     = "audio/sfx_brake.wav",
    gas       = "audio/sfx_gas.wav",
    yell      = "audio/sfx_yell.wav",
    calm      = "audio/sfx_calm.wav",
    horn      = "audio/sfx_horn.wav",
    handbrake = "audio/sfx_handbrake.wav",
    perfect   = "audio/sfx_perfect.wav",
    crash     = "audio/sfx_crash.wav",
    ding      = "audio/sfx_ding.wav",
    pass      = "audio/sfx_pass.wav",
    fail      = "audio/sfx_fail.wav",
}

local scene_ = nil
local musicSource_ = nil
local effectSource_ = nil
local settings_ = { musicEnabled = true, sfxEnabled = true, vibrateEnabled = true }
local unlocked_ = false
local paused_ = false
local lastPlayAt_ = {}
local nowSec_ = 0

local function ensureSources()
    if not Scene or not audio then return false end
    if not scene_ then
        scene_ = Scene()
        local mn = scene_:CreateChild("JiaxiaoMusic")
        local en = scene_:CreateChild("JiaxiaoSfx")
        musicSource_ = mn:CreateComponent("SoundSource")
        effectSource_ = en:CreateComponent("SoundSource")
        if musicSource_ and SOUND_MUSIC then musicSource_:SetSoundType(SOUND_MUSIC) end
        if effectSource_ and SOUND_EFFECT then effectSource_:SetSoundType(SOUND_EFFECT) end
    end
    return musicSource_ ~= nil and effectSource_ ~= nil
end

function Audio.ApplySettings(prefs)
    prefs = prefs or {}
    settings_.musicEnabled = prefs.musicEnabled ~= false
    settings_.sfxEnabled = prefs.sfxEnabled ~= false
    settings_.vibrateEnabled = prefs.vibrateEnabled ~= false
    if audio and SOUND_MUSIC and SOUND_EFFECT then
        audio:SetMasterGain(SOUND_MUSIC, (settings_.musicEnabled and not paused_) and 1.0 or 0.0)
        audio:SetMasterGain(SOUND_EFFECT, (settings_.sfxEnabled and not paused_) and 1.0 or 0.0)
    end
    if settings_.musicEnabled and unlocked_ and not paused_ then
        Audio.PlayMusic()
    elseif not settings_.musicEnabled and musicSource_ and musicSource_:IsPlaying() then
        musicSource_:Stop()
    end
    return true
end

function Audio.Init(prefs)
    Audio.ApplySettings(prefs)
    return true
end

function Audio.Tick(dt)
    nowSec_ = nowSec_ + (dt or 0)
end

function Audio.UnlockOnGesture()
    if unlocked_ then return end
    unlocked_ = true
    if settings_.musicEnabled and not paused_ then
        Audio.PlayMusic()
    end
end

function Audio.PlayMusic(gain)
    if not settings_.musicEnabled or paused_ then return false end
    if not cache or not audio then return false end
    if not ensureSources() then return false end
    if musicSource_:IsPlaying() then return true end
    local sound = cache:GetResource("Sound", Audio.BGM_PATH)
    if not sound then return false end
    sound:SetLooped(true)
    musicSource_:Play(sound, 0, math.max(0, math.min(1, gain or 0.30)))
    return true
end

function Audio.Play(key, gain)
    Audio.UnlockOnGesture()
    if not settings_.sfxEnabled or paused_ then return false end
    local path = Audio.SFX_PATHS[key]
    if not path then return false end
    -- 50ms 节流，防止连续触发叠音刺耳
    local prev = lastPlayAt_[key]
    if prev and (nowSec_ - prev) < 0.05 then return false end
    lastPlayAt_[key] = nowSec_
    if not cache or not audio then return false end
    if not ensureSources() then return false end
    local sound = cache:GetResource("Sound", path)
    if not sound then return false end
    sound:SetLooped(false)
    effectSource_:Play(sound, 0, math.max(0, math.min(1, gain or 0.65)))
    return true
end

function Audio.Pause()
    paused_ = true
    if audio and SOUND_MUSIC and SOUND_EFFECT then
        audio:SetMasterGain(SOUND_MUSIC, 0.0)
        audio:SetMasterGain(SOUND_EFFECT, 0.0)
    end
end

function Audio.Resume()
    paused_ = false
    Audio.ApplySettings(settings_)
end

function Audio.Shutdown()
    if musicSource_ then pcall(function() musicSource_:StopImmediate() end) end
    if effectSource_ then pcall(function() effectSource_:StopImmediate() end) end
    musicSource_, effectSource_ = nil, nil
    if scene_ then pcall(function() scene_:Dispose() end); scene_ = nil end
end

return Audio
