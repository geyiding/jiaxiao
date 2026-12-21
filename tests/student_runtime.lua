-- Run with UrhoXRuntime -validate-test=<absolute path to this file>.
local app=require("student/Game")
local records=require("student/Records")
local practice=require("student/Practice")
local testPath="saves/student-validation-"..graphics.width..".json"
local save=records.save
function records.save(p) return save(p,testPath) end
app.prefs={seat=0,left=0,center=0,right=0,best={},sound=true,cues=true}
app.view.mode=nil
app.page=1
V.atFrame(2,function()
    V.assert(app.g.time==0,"教学不计时")
    app.action("shift")
    V.assert(app.g.gear==-1,"教学阻断换挡")
    app.action("advance")
    app.action("back")
    V.assert(app.page==1,"返回第一张卡")
    for i=1,3 do app.action("advance") end
    V.assert(not app.page and records.load(testPath).guided,"记住教学完成状态")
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
local function drive(pass)
    local g=app.g
    for _=1,750 do
        if g.result then break end
        local turn=g.x*g.side<practice.radius+.35 and math.abs(g.yaw)>.06
        device.keys={[KEY_W]=true,[KEY_S]=pass and g.z>=3.8,
            [KEY_A]=turn and g.side==-1,[KEY_D]=turn and g.side==1}
        tick()
    end
    device.keys={}
    tick()
    V.assert(g.result and g.result.pass==pass,"Finish lesson "..g.lesson)
end
V.atFrame(5,function()
    V.assert(app.view.scene~=nil and #app.view.mirrors==3,"Scene with three mirrors")
    V.assert(app.g.gear==-1 and app.g.lesson==1,"Reverse gear at launch")
    tap("view1")
    V.assert(app.mode==1,"Left glass")
    device.press[KEY_0]=true
    tick()
    V.assert(app.mode==0,"Return to windshield")
    tap("shift")
    V.assert(app.g.gear==1,"Forward shift")
    tap("shift")
    device.contacts={contact("gas",3),contact("right",5)}
    for _=1,15 do tick() end
    V.assert(app.g.speed<0 and app.g.steer>.8,"Two contacts steer and reverse")
    device.contacts={}
    app.background()
    local x=app.g.x
    tick()
    app.foreground()
    tick()
    V.assert(app.paused and app.g.x==x,"Background requires manual resume")
end)
V.atFrame(8,function()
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
    V.assert(app.g.lesson==2 and app.mode==0,"Choose right reverse")
    V.assert(app.g:advice(app.prefs.cues)==nil,"No instructor prompts")
    drive(true)
    V.assert(records.load(testPath).best["2"]~=nil,"Best time saved")
end)
V.atFrame(17,function()
    tap("next")
    V.assert(app.g.lesson==3,"Next lesson")
    drive(true)
end)
V.atFrame(22,function()
    tap("next")
    drive(false)
    V.assert(app.g.info.hit=="库底线","Overrun hits bottom")
end)
V.atFrame(28,function()
    tap("reset")
    V.assert(not app.g.result and app.g.gear==-1 and app.g.distance==0,"Retry from rest")
    drive(true)
    local p=records.load(testPath)
    V.assert(p.best["1"] and p.best["2"] and p.best["3"] and true or false,"All records reloaded")
end)
