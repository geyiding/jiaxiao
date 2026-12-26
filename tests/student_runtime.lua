-- Run with UrhoXRuntime -validate-test=<absolute path to this file>.
local app=require("student/Game")
local records=require("student/Records")
local testPath="saves/student-validation-"..graphics.width..".json"
local save=records.save
function records.save(p) return save(p,testPath) end
app.prefs={seat=0,left=0,center=0,right=0,best={},roadBest={},completed={},sound=true,cues=true}
app.view.mode=nil
app.beginGuide()
V.atFrame(2,function()
    V.assert(app.g.time==0,"教学不计时")
    app.action("blinkL")
    V.assert(app.g.signal==0,"教学阻断转向灯")
    app.action("skip")
    V.assert(not app.page and records.load(testPath).roadTrained,"Skip persisted")
    app.action("pause")
    app.action("guide")
    V.assert(app.page==1,"暂停时重看教学")
    app.action("skip")
    V.assert(app.paused and not app.page,"重看教学结束后保持暂停")
    app.action("pause")
end)

local device={keys={},press={},contacts={}}
function device:GetKeyDown(k) return self.keys[k] end
function device:GetKeyPress(k) return self.press[k] end
function device:GetNumTouches() return #self.contacts end
function device:GetTouch(i) return self.contacts[i+1] end
function device:GetMouseButtonDown() return false end
local function tick()
    app.update(.025,device)
    device.press={}
end
local function contact(id,number)
    local hud=app.hud
    for i=1,hud.count do
        local z=hud.zones[i]
        if z.id==id then
            local p=Vector2((z.x+z.w*.5)*hud.unit,(z.y+z.h*.5)*hud.unit)
            V.assert(hud:hit(p.x,p.y)==id,"Target "..id)
            return {touchID=number,position=p}
        end
    end
    error("Missing hit area "..id)
end
local function tap(id)
    device.contacts={contact(id,0)}
    tick()
    device.contacts={}
    tick()
end
local function finish()
    local g=app.g
    g.distance,g.z,g.speed=659.99,3.46-659.99,2
    g:updateWorld(0)
    tick()
    V.assert(g.result and g.result.score==100,"Finish road route "..g.lesson)
end
V.atFrame(5,function()
    V.assert(app.view.scene~=nil and #app.view.mirrors==3,"Scene with three mirrors")
    V.assert(app.g.road and app.g.gear==1 and app.g.lesson==1,"Forward gear at launch")
    tap("view1")
    V.assert(app.mode==1,"Left glass")
    device.press[KEY_0]=true
    tick()
    V.assert(app.mode==0,"Return to windshield")
    tap("blinkL")
    V.assert(app.g.signal==-1,"Left green arrow")
    tap("hazard")
    V.assert(app.g.hazard and app.g.signal==0,"Hazards cancel single indicator")
    device.press[KEY_B]=true
    tick()
    V.assert(not app.g.hazard,"Turn off hazards via keyboard")
    tap("hazard")
    tap("blinkR")
    V.assert(not app.g.hazard,"Right indicator cancels hazards")
    V.assert(app.g.signal==1,"Right turn indicator")
    device.contacts={contact("gas",3)}
    for _=1,55 do tick() end
    device.contacts={contact("gas",3),contact("right",5)}
    for _=1,30 do tick() end
    V.assert(app.g.speed>0 and app.g.x>0 and app.g.lane==1,"Two contacts accelerate and change lane")
    device.contacts={}
    app.background()
    local x=app.g.x
    tick()
    app.foreground()
    tick()
    V.assert(app.paused and app.g.x==x,"Background requires manual resume")
end)
V.atFrame(8,function()
    V.assert(not app.hud:hit(3,3),"No driving control behind modal")
    tap("seat+")
    tap("left-")
    tap("center-")
    tap("right+")
    tap("sound")
    tap("cues")
    local p=records.load(testPath)
    V.assert(not app.saveFailed and p.seat==1 and p.left==-1 and p.center==-1 and p.right==1 and not p.sound,"Preferences round trip")
    V.assert(not p.cues,"Coach cues off")
    tap("lesson2")
end)
V.atFrame(12,function()
    V.assert(app.g.lesson==2 and app.mode==0,"Choose school route")
    V.assert(not app.voice.line,"No instructor prompts")
    finish()
    V.assert(records.load(testPath).roadBest["2"]~=nil,"Best score saved")
end)
V.atFrame(17,function()
    tap("next")
    V.assert(app.g.lesson==3,"Next lesson")
    finish()
end)
V.atFrame(22,function()
    tap("next")
    finish()
end)
V.atFrame(28,function()
    tap("reset")
    V.assert(not app.g.result and app.g.gear==1 and app.g.distance==0,"Retry from rest")
    finish()
    local p=records.load(testPath)
    V.assert(p.roadBest["1"] and p.roadBest["2"] and p.roadBest["3"] and true or false,"All records reloaded")
end)
