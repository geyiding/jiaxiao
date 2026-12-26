-- Render the actual driving HUD with a green light, a live turn signal,
-- a changing speed and pause controls. No player save writes.
local app=require("student/Game")
if app.page then
    app.prefs.roadTrained=true
    app.action("skip")
end
local g=app.g
app.prefs.sound=false
app.prefs.cues=true
local function target(id)
    local hud=app.hud
    for n=1,hud.count do
        local hit=hud.zones[n]
        if hit.id==id then
            local x,y=(hit.x+hit.w*.5)*hud.unit,(hit.y+hit.h*.5)*hud.unit
            V.assert(hud:hit(x,y)==id,"Hit "..id)
            return
        end
    end
    error("Missing "..id)
end
V.atFrame(6,function()
    for _,id in ipairs({"left","right","gas","brake","blinkL","blinkR","hazard","horn","pause"}) do target(id) end
    for i=0,5 do target("view"..i) end
    g.distance,g.time,g.speed=268,6,8.7
    g.z=3.46-g.distance
    g.started=true
    g:updateWorld(0)
    app.action("blinkR")
end)
V.atFrame(9,function()
    V.assert(g.signal==1 and not g.hazard and g.light.state=="green","Green and right indicator")
end)
V.atFrame(21,function()
    app.action("hazard")
    V.assert(g.hazard and g.signal==0,"Both signals")
end)
V.atFrame(37,function()
    app.action("reset")
    V.assert(not app.g.hazard and app.g.signal==0,"Reset clears signals")
end)
V.atFrame(41,function()
    app.action("pause")
    V.assert(app.paused,"Menu opened")
end)
V.atFrame(44,function()
    target("pause")
    target("sound")
    target("guide")
    for i=1,app.hud.count do
        local id=app.hud.zones[i].id
        V.assert(id~="gas" and id~="horn" and id~="hazard","Modal owns input")
    end
end)
