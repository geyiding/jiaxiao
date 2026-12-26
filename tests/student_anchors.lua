-- The horn follows the steering column and the hazard switch follows the
-- top edge of the middle mirror. Check those anchors after every seat change.
local app=require("student/Game")
if app.page then
    app.prefs.roadTrained=true
    app.action("skip")
end
app.prefs.sound=false
app.prefs.cues=true

local function find(id)
    local hud=app.hud
    for i=1,hud.count do
        local z=hud.zones[i]
        if z.id==id then
            local x,y=(z.x+z.w/2)*hud.unit,(z.y+z.h/2)*hud.unit
            V.assert(hud:hit(x,y)==id,"Tappable "..id)
            return x,y,z
        end
    end
    error("Missing driving control "..id)
end

local function check()
    local view=app.view
    local x,y=find("horn")
    local hx,hy,zone=find("hazard")
    local mirror=view.mirrors[2]
    V.assertNear(x,view.horn.x,1,"Horn X")
    V.assertNear(y,view.horn.y,1,"Horn Y")
    V.assertNear(hx,mirror.x,1,"Hazard centre")
    V.assert(hy<mirror.y-mirror.h/2,"Hazards above rearview")
    V.assert(zone.y>=0 and y<graphics.height,"Controls on screen")
    V.assert(view.hud.y<y and view.hud.x<x,"Speed ahead of wheel")
    find("gas")
    find("brake")
    find("blinkR")
    for i=0,5 do find("view"..i) end
end
for index,seat in ipairs({0,3,-3}) do
    local begin=3+(index-1)*16
    V.atFrame(begin,function()
        app.prefs.seat=seat
        app.view.mode=nil
        app.g.started=true
        app.voice.bags.hornRed={require("student/RoadLines").hornRed[3]}
        app.voice:play(app.g,app.prefs,"hornRed")
    end)
    V.atFrame(begin+5,check)
end
V.atFrame(53,function() app.action("view4") end)
V.atFrame(58,function()
    for i=1,app.hud.count do
        local id=app.hud.zones[i].id
        V.assert(id~="horn" and id~="hazard","No floating dashboard controls over passenger")
    end
end)
