-- Validate both modal skins with real hit areas and isolated preferences.
local app=require("student/Game")
local records=require("student/Records")
local save=records.save
local path="saves/skin-test-"..graphics.width..".json"
function records.save(p) return save(p,path) end
if app.page then app.action("skip") end
app.prefs.sound=false
app.prefs.cues=true
app.prefs.completed["1"]=true
local device={}
function device:GetKeyDown() return false end
function device:GetKeyPress() return false end
function device:GetNumTouches() return self.pt and 1 or 0 end
function device:GetTouch() return {touchID=1,position=self.pt} end
function device:GetMouseButtonDown() return false end
local function point(id,f)
    local hud=app.hud
    for i=1,hud.count do
        local item=hud.zones[i]
        if item.id==id then
            local x=(item.x+item.w*(f or .5))*hud.unit
            local y=(item.y+item.h/2)*hud.unit
            V.assert(hud:hit(x,y)==id,"Active: "..id)
            return Vector2(x,y)
        end
    end
    error("Missing target "..id)
end
local function tick(pt)
    device.pt=pt
    app.update(.02,device)
end
V.atFrame(6,function()
    app.action("pause")
    V.assert(app.paused,"Modal opened")
end)
V.atFrame(23,function()
    local lesson=app.g.lesson
    tick(point("lesson2"))
    tick(Vector2(2,2))
    tick()
    V.assert(app.paused and app.g.lesson==lesson,"Dragging off cancels route change")
    tick(point("seatSlider",.2))
    tick(point("seatSlider",.95))
    tick()
    V.assert(app.prefs.seat==3 and records.load(path).seat==3,"Slider drag and save")
end)
V.atFrame(28,function()
    for i=1,app.hud.count do
        V.assert(app.hud.zones[i].id~="seat+","No tap on disabled limit")
    end
end)
V.atFrame(34,function()
    tick(point("pause"))
    tick()
    V.assert(not app.paused,"Dismiss")
    app.action("reset")
    local g=app.g
    g.progress=g.goal.target
    g.distance,g.z,g.time,g.speed=659.99,3.46-659.99,98,2
    g:updateWorld(0)
    tick()
    V.assert(g.result and g.result.mastered and g.result.score==100,"Full score")
end)
V.atFrame(54,function()
    point("reset")
    point("next")
end)
V.atFrame(62,function()
    tick(point("next"))
    V.assert(app.g.lesson==1,"Button waits for release")
    tick()
    V.assert(app.g.lesson==2 and not app.g.result,"Next lesson")
end)
