local app=require("student/Game")
local records=require("student/Records")
local save=records.save
function records.save(p) return save(p,"saves/cabin-"..graphics.width..".json") end
app.beginGuide()
app.prefs.seat=0
app.prefs.cues=true
app.view.mode=nil
V.atFrame(2,function()
    app.action("skip")
    V.assert(not app.page,"Drive without tutorial")
end)
local function check()
    local p=app.view.screen
    V.assert(p.x>graphics.width*.51 and p.y+p.h<graphics.height,"Screen in view")
    V.assert(app.hud:hit(p.x+p.w*.5,p.y+p.h*.5)=="screen","Actual monitor is tappable")
    V.assert(app.view.mirrors[1].visible and app.view.mirrors[3].visible,"Side glass visible")
end
V.atFrame(7,check)
V.atFrame(18,function() app.prefs.seat=3 app.view.mode=nil app.g.steer=1 end)
V.atFrame(23,check)
V.atFrame(29,function() app.prefs.seat=-3 app.view.mode=nil app.g.steer=-1 end)
V.atFrame(33,check)
V.atFrame(39,function() app.prefs.seat=0 app.view.mode=nil app.action("screen") end)
V.atFrame(43,function() V.assert(app.map,"Overhead feed") end)
V.atFrame(49,function() app.action("view1") end)
V.atFrame(52,function() V.assert(app.mode==1,"Left mirror") end)
