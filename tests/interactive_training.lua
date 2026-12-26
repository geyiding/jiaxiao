-- Run on an isolated save; test the real touch zones and several held inputs.
local app=require("student/Game")
local records=require("student/Records")
local save=records.save
local path="saves/road-warmup-"..graphics.width..".json"
function records.save(p) return save(p,path) end
app.prefs.sound=false
app.prefs.roadTrained=false
app.beginGuide()
local original=app.returnTo.g
local device={}
function device:GetKeyPress() return false end
function device:GetKeyDown() return false end
function device:GetNumTouches() return self.point and 1 or 0 end
function device:GetTouch() return {touchID=2,position=self.point} end
function device:GetMouseButtonDown() return false end
local function tick(n)
    for _=1,n or 1 do app.update(.05,device) end
end
local function press(id,n)
    local h=app.hud
    for i=1,h.count do
        local z=h.zones[i]
        if z.id==id then
            device.point=Vector2((z.x+z.w*.5)*h.unit,(z.y+z.h*.5)*h.unit)
            tick(n)
            device.point=nil
            tick()
            return
        end
    end
    error("Missing practice target "..id)
end
V.atFrame(10,function()
    V.assert(app.page==1 and app.g.time==0,"No idle drift")
    app.action("horn")
    V.assert(app.g.lastHorn==-1,"Disabled horn ignored")
    press("gas",28)
    V.assert(app.page==2 and app.g.speed>=4,"Accelerated")
    local z=app.g.z
    tick(180)
    V.assert(app.g.z==z and app.g.faults==0,"Thinking time is safe")
end)
V.atFrame(17,function() press("view3") V.assert(app.page==3 and app.mode==3,"Mirror") end)
V.atFrame(24,function() press("view0") V.assert(app.page==4 and app.mode==0,"Front") end)
V.atFrame(31,function()
    press("blinkR")
    V.assert(app.page==5 and app.g.signal==1,"Indicator")
    tick(25)
    V.assert(app.page==6,"Ready to merge")
end)
V.atFrame(39,function()
    press("right")
    V.assert(app.page==7 and app.g.move,"Moving")
    tick(60)
    V.assert(app.page==8 and app.g.lane==1 and not app.g.move and app.g.faults==0,"Changed lane")
end)
V.atFrame(48,function()
    press("brake",16)
    V.assert(not app.page and app.g==original and app.g.distance==0,"Independent warm-up")
    V.assert(records.load(path).roadTrained,"Training saved")
end)
V.atFrame(54,function()
    app.g.distance=86
    app.action("pause")
    app.action("guide")
    V.assert(app.page==1,"Replay")
    app.action("skip")
    V.assert(app.g==original and app.g.distance==86 and app.paused,"Replay restores trip")
    app.action("pause")
    app.action("reset")
end)
