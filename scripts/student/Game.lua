local UI=require("urhox-libs/UI")
local Art=require("game/Art")
local Audio=require("game/Audio")
local Road=require("student/Road")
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
    Game.press=nil
    Game.waitRelease=true
end

local function reset(lesson)
    if Game.voice then Game.voice:stop() end
    Game.g=Road.new(lesson)
    Game.g.briefed=Game.prefs.completed[tostring(lesson)]
    Game.paused,Game.mode,Game.map=false,0,false
    clearInput()
end

-- Warm-up owns a separate car. Replaying it cannot consume time, score,
-- mirrors or traffic-light phases from the paused run.
local function guide(page)
    Game.page,Game.pageTime=page,0
    if page==nil or page==1 then
        clearInput()
    else
        -- A held accelerator must not block the mirror or another finger.
        Game.held={}
    end
end

function Game.beginGuide()
    if Game.page then return end
    Game.returnTo={g=Game.g,mode=Game.mode,map=Game.map,paused=Game.paused}
    Game.g,Game.mode,Game.map=Road.new(1),0,false
    guide(1)
end

local function leaveGuide()
    local prev=Game.returnTo
    Game.g,Game.mode,Game.map,Game.paused=prev.g,prev.mode,prev.map,prev.paused
    Game.returnTo=nil
    guide(nil)
    if not Game.prefs.roadTrained then
        Game.prefs.roadTrained=true
        save()
    end
end

local function practice(dt,held)
    local page,g=Game.page,Game.g
    Game.pageTime=Game.pageTime+dt
    Game.held={}
    if page==1 and held.gas then
        Game.held.gas=true
        if g.speed==0 then Audio.Play("gas",.38) end
        g:step(dt,0,true,false)
        if g.speed>=4.1 then guide(2) end
    elseif page==5 then
        g.time=g.time+dt
        if g.time-g.blinkAt>=Road.signalDelay then
            Audio.Play("click",.3)
            guide(6)
        end
    elseif page==6 and held.right then
        Game.held.right=true
        g:change(1)
        if g.move then guide(7) end
    elseif page==7 then
        -- Complete the assisted manoeuvre at low speed, then wait for the brake.
        g:step(dt,0,g.speed<4.2,false)
        if not g.move then guide(8) end
    elseif page==8 and held.brake then
        if not g.braking then Audio.Play("brake",.45) end
        Game.held.brake=true
        g:step(dt,0,false,true)
        if g.speed==0 then
            Audio.Play("ding")
            local replay=Game.returnTo.paused
            leaveGuide()
            if not replay then
                Game.g.hint,Game.g.hintUntil="热身完成，踩油门上路",2.2
            end
        end
    end
    g.pending=nil
end

function Game.action(id)
    if not id or Game.inBackground then return end
    local g=Game.g
    if Game.page then
        if id=="skip" then leaveGuide()
        elseif Game.page==2 and id=="view3" then
            Game.mode=3
            g:look(3)
            guide(3)
        elseif Game.page==3 and (id=="view0" or id=="view3") then
            Game.mode=0
            guide(4)
        elseif Game.page==4 and id=="blinkR" then
            g:blink(1)
            guide(5)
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
            Game.beginGuide()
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
    elseif id=="retry" then
        if not g:canRetry() then return end
        g:retryApproach()
        Game.mode=0
        clearInput()
    elseif id=="hazard" then
        g:toggleHazard()
    elseif id=="blinkL" or id=="blinkR" then
        g:blink(id=="blinkL" and -1 or 1)
    elseif id=="horn" then
        if g:honk() then Audio.Play("horn") end
        return
    elseif id:match("^view[0-5]$") then
        local mode=tonumber(id:sub(-1))
        Game.mode=Game.mode==mode and 0 or mode
        g:look(Game.mode)
    else return end
    Audio.Play("click",.35)
end

function Game.start()
    graphics.windowTitle="向阳驾校 · 上路练车"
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
    Game.returnTo=nil
    guide(nil)
    if not Game.prefs.roadTrained then Game.beginGuide() end
    Game.view=View.new(Game.g)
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
    -- Modal actions commit on release, leaving the driving pedals immediate.
    if (Game.paused or Game.g.result) and not Game.page then
        if not previous and target and not Game.press then
            Game.press={id=id,key=target,slider=target:match("^(%a+)Slider$")}
        end
        local press=Game.press
        if not press or press.id~=id then return end
        if press.slider then
            local hud=Game.hud
            for i=1,hud.count do
                local z=hud.zones[i]
                if z.id==press.key then
                    local u=(pos.x/hud.unit-z.x-11)/math.max(1,z.w-22)
                    local value=math.max(-3,math.min(3,math.floor(u*6+.5)-3))
                    if Game.prefs[press.slider]~=value then
                        Game.prefs[press.slider]=value
                        press.changed=true
                        Game.view.mode=nil
                    end
                    break
                end
            end
        elseif target~=press.key then
            touches[id]="empty"
            Game.press=nil
        end
        return
    end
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
    local press=Game.press
    Game.touches=touches
    if press and not touches[press.id] then
        Game.press=nil
        if press.slider then
            if press.changed then save() end
        else Game.action(press.key) end
    end
    if Game.page then
        if input:GetKeyPress(KEY_ESCAPE) then Game.action("skip") end
    elseif input:GetKeyPress(KEY_ESCAPE) or input:GetKeyPress(KEY_P) then Game.action("pause") end
    if input:GetKeyPress(KEY_R) then Game.action("reset") end
    if input:GetKeyPress(KEY_RETURN) and Game.g.result then Game.action("next") end
    if input:GetKeyPress(KEY_F) then Game.action("retry") end
    if input:GetKeyPress(KEY_Q) then Game.action("blinkL") end
    if input:GetKeyPress(KEY_E) then Game.action("blinkR") end
    if input:GetKeyPress(KEY_B) then Game.action("hazard") end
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
        local page=Game.page
        local inputState=readControls(device or input)
        if Game.page==page then practice(dt,inputState) end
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
        if (g.crashes or 0)~=(g.lastCrashes or 0) then
            g.lastCrashes=g.crashes
            Audio.Play("crash",.48)
        elseif g.signal~=0 or g.hazard then
            local tick=math.floor((g.time-g.blinkAt)/.72)
            if tick~=g.lastTick then Audio.Play("click",.22) g.lastTick=tick end
        else g.lastTick=nil end
        if g.result then
            clearInput()
            Audio.Play(g.result.pass and "pass" or "fail")
            if g.result.mastered then Game.prefs.completed[tostring(g.lesson)]=true end
            if g.result.pass then
                local k=tostring(g.lesson)
                Game.prefs.roadBest[k]=math.max(g.result.score,Game.prefs.roadBest[k] or 0)
                save()
            end
        end
    end
    if not Game.paused and not Game.page then Game.voice:update(g,Game.prefs,dt) end
    Game.view:update(g,Game.mode,Game.prefs,Game.map)
end

function Game.background()
    if not Game.g then return end
    if Game.press and Game.press.changed then save() end
    Game.inBackground=true
    if Game.returnTo then Game.returnTo.paused=true end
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
