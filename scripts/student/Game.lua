local UI=require("urhox-libs/UI")
local Art=require("game/Art")
local Audio=require("game/Audio")
local Practice=require("student/Practice")
local View=require("student/View")
local Hud=require("student/Hud")
local Records=require("student/Records")
local Voice=require("student/Voice")
local Game={}
local heldKeys={left=true,right=true,gas=true,brake=true}
local adjust={seat=true,left=true,right=true,center=true}

local function sound()
    Audio.ApplySettings({musicEnabled=false,sfxEnabled=Game.prefs.sound})
end

local function save()
    Game.saveFailed=not Records.save(Game.prefs)
end

local function clearInput()
    Game.held={}
    Game.touches={}
    Game.waitRelease=true
end

local function reset(lesson)
    if Game.voice then Game.voice:stop() end
    Game.g=Practice.new(lesson)
    Game.paused,Game.mode,Game.map=false,0,false
    clearInput()
end

local function guide(page)
    Game.page,Game.pageTime=page,0
    clearInput()
end

function Game.action(id)
    if not id or Game.inBackground then return end
    local g=Game.g
    if Game.page then
        if id=="skip" or (id=="advance" and Game.page==3) then
            guide(nil)
            if not Game.prefs.guided then
                Game.prefs.guided=true
                save()
            end
        elseif id=="advance" then guide(Game.page+1)
        elseif id=="back" and Game.page>1 then guide(Game.page-1)
        else return end
    elseif id=="reset" then
        reset(g.lesson)
    elseif g.result then
        if id=="next" then reset(g.lesson%3+1) else return end
    elseif id=="pause" then
        Game.paused=not Game.paused
        if Game.paused then Game.voice:stop() end
        clearInput()
    elseif Game.paused then
        local key=id:sub(1,-2)
        if id=="guide" then
            guide(1)
        elseif id=="sound" then
            Game.prefs.sound=not Game.prefs.sound
            sound()
            save()
        elseif id=="cues" then
            Game.prefs.cues=not Game.prefs.cues
            save()
        elseif adjust[key] then
            local prefs=Game.prefs
            local value=math.min(3,math.max(-3,prefs[key]+(id:sub(-1)=="+" and 1 or -1)))
            prefs[key]=value
            Game.view.mode=nil
            save()
        elseif id:match("^lesson[123]$") then
            reset(tonumber(id:sub(-1)))
        else return end
    elseif id=="screen" and Game.mode==0 then
        Game.map=not Game.map
        Game.view:update(g,Game.mode,Game.prefs,Game.map)
    elseif id=="shift" then
        local changed=g:shift()
        if changed then Game.map=g.gear>0 end
        Audio.Play(changed and "handbrake" or "fail",.4)
        return
    elseif id=="horn" then
        if g:honk() then Audio.Play("horn") end
        return
    elseif id:match("^view[0-5]$") then
        local mode=tonumber(id:sub(-1))
        Game.mode=Game.mode==mode and 0 or mode
        if Game.mode==4 then g:say("coach",true) end
        if Game.mode==5 then
            g:say(Game.rearTurn and "rearWang" or "rear")
            Game.rearTurn=not Game.rearTurn
        end
    else return end
    Audio.Play("click",.35)
end

function Game.start()
    graphics.windowTitle="向阳驾校 · 学员试驾"
    input.mouseVisible=true
    UI.Init({
        fonts={{family="sans",weights={normal="Fonts/MiSans-Regular.ttf",bold="Fonts/MiSans-Regular.ttf"}}},
        scale=UI.Scale.DEFAULT,
    })
    Art.FONT=UI.Theme.FontFace("sans","normal")
    Art.FONT_BOLD=UI.Theme.FontFace("sans","bold")
    Game.prefs=Records.load()
    Game.inBackground,Game.saveFailed=false,false
    sound()
    reset(1)
    guide(not Game.prefs.guided and 1 or nil)
    Game.view=View.new()
    Game.voice=Voice.new(Game.view.scene)
    Game.view:update(Game.g,0,Game.prefs,Game.map)
    Game.hud=Hud{game=Game}
    UI.SetRoot(Game.hud)
    SubscribeToEvent("Update","HandleUpdate")
    SubscribeToEvent("AppWillResignActive","HandleBackground")
    SubscribeToEvent("AppDidEnterBackground","HandleBackground")
    SubscribeToEvent("AppDidBecomeActive","HandleForeground")
end

local function pointer(touches,held,id,pos)
    local target=Game.hud:hit(pos.x,pos.y)
    local previous=Game.touches[id]
    touches[id]=previous or target or "empty"
    if Game.waitRelease then return end
    if heldKeys[touches[id]] then
        if heldKeys[target] then held[target]=true end
    elseif not previous then Game.action(target) end
end

local function readControls(input)
    local touches,held={},{}
    local count=input:GetNumTouches()
    for i=0,count-1 do
        local touch=input:GetTouch(i)
        if touch then pointer(touches,held,touch.touchID,touch.position) end
    end
    if count==0 and input:GetMouseButtonDown(MOUSEB_LEFT) then
        pointer(touches,held,"mouse",input.mousePosition)
    end
    Game.touches=touches
    if Game.page then
        if input:GetKeyPress(KEY_RETURN) then Game.action("advance")
        elseif input:GetKeyPress(KEY_ESCAPE) then Game.action("skip") end
    elseif input:GetKeyPress(KEY_ESCAPE) or input:GetKeyPress(KEY_P) then Game.action("pause") end
    if input:GetKeyPress(KEY_R) then Game.action("reset") end
    if input:GetKeyPress(KEY_RETURN) and Game.g.result then Game.action("next") end
    if input:GetKeyPress(KEY_F) then Game.action("shift") end
    if input:GetKeyPress(KEY_H) then Game.action("horn") end
    for i=0,5 do
        if input:GetKeyPress(KEY_0+i) then Game.action("view"..i) end
    end
    held.gas=held.gas or input:GetKeyDown(KEY_W) or input:GetKeyDown(KEY_UP)
    held.brake=held.brake or input:GetKeyDown(KEY_S) or input:GetKeyDown(KEY_SPACE) or input:GetKeyDown(KEY_DOWN)
    held.left=held.left or input:GetKeyDown(KEY_A) or input:GetKeyDown(KEY_LEFT)
    held.right=held.right or input:GetKeyDown(KEY_D) or input:GetKeyDown(KEY_RIGHT)
    if Game.waitRelease then
        Game.waitRelease=next(touches)~=nil or held.gas or held.brake or held.left or held.right
        return {}
    end
    return held
end

function Game.update(dt,device)
    if Game.inBackground then return end
    Audio.Tick(dt)
    if Game.page then
        Game.pageTime=(Game.pageTime or 0)+dt
        readControls(device or input)
        Game.held={}
        Game.view:update(Game.g,Game.mode,Game.prefs,Game.map)
        return
    end
    local held=readControls(device or input)
    local g=Game.g
    if not Game.paused and not g.result then
        if held.brake and not Game.held.brake then Audio.Play("brake",.5)
        elseif held.gas and not Game.held.gas then Audio.Play("gas",.38) end
        Game.held=held
        g:step(dt,(held.right and 1 or 0)-(held.left and 1 or 0),held.gas,held.brake)
        if g.result then
            clearInput()
            Audio.Play(g.result.pass and "pass" or "fail")
            if g.result.pass then
                local k=tostring(g.lesson)
                Game.prefs.best[k]=math.min(g.time,Game.prefs.best[k] or math.huge)
                save()
            end
        end
    end
    if not Game.paused and not Game.page then Game.voice:update(g,Game.prefs,dt) end
    Game.view:update(g,Game.mode,Game.prefs,Game.map)
end

function Game.background()
    if not Game.g then return end
    Game.inBackground=true
    Game.paused=not Game.g.result
    clearInput()
    Game.voice:stop()
    Audio.Pause()
end

function Game.foreground()
    Game.inBackground=false
    clearInput()
    Audio.Resume()
end

function Game.stop()
    if Game.voice then Game.voice:stop() Game.voice=nil end
    Audio.Shutdown()
    if Game.view then Game.view:dispose() end
    UI.Shutdown()
    Game.view,Game.hud,Game.g=nil,nil,nil
end
return Game
