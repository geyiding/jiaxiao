local app=require("student/Game")
local records=require("student/Records")
local save=records.save
function records.save(p) return save(p,"saves/road-encounter-demo.json") end
if app.page then app.action("skip") end
app.prefs.sound=false
app.prefs.cues=true
local g=app.g
local function pose(d,t,side)
    g.distance,g.z,g.time,g.speed=d,3.46-d,t,0
    g.lane,g.x=side or 0,(side or 0)*3.55
    g.started,g.pending,g.workZone=true,nil,nil
    g:updateWorld(0)
    app.voice:stop()
    app.voice.ready,app.voice.quiet,app.voice.ends={},0,nil
end
V.atFrame(21,function()
    pose(358,17,-1)
    V.assert(g.ahead.breakdown,"Stopped car warning")
end)
V.atFrame(26,function() V.assert(app.voice.key=="stalled","Coach sees warning cone") end)
V.atFrame(36,function()
    pose(453,23)
    g.walkers[2].start=19.95
    g.speed=1
end)
V.atFrame(39,function() V.assert(g.walker.rider and app.voice.key=="rider","Rider instead of walker") end)
V.atFrame(51,function()
    pose(625,45)
end)
V.atFrame(56,function() V.assert(g.bumpWarn and app.voice.key=="bump","Speed hump warning") end)
V.atFrame(66,function()
    pose(659.98,53)
    g.progress=2
    g:fault("redRun")
    g.speed=2
end)
V.atFrame(71,function()
    V.assert(g.result and not g.result.mastered,"Finish without lesson goal")
end)
