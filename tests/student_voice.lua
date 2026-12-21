local app=require("student/Game")
local lines=require("student/VoiceLines")
local v=app.voice
app.prefs.guided,app.prefs.sound,app.prefs.cues=true,true,true
if app.page then app.action("skip") end
local records=require("student/Records")
local save=records.save
function records.save(p) return save(p,"saves/voice-validation.json") end
V.atFrame(7,function()
    V.assert(v.key=="start" and v.source:IsPlaying(),"Opening dialogue plays")
    local seen={}
    for _=1,#lines.idle do
        local id=v:pick("idle").id
        V.assert(not seen[id],"No repeated idle line")
        seen[id]=true
    end
    app.action("view4")
end)
V.atFrame(12,function()
    V.assert(v.key=="coach" and app.g.talking=="张教练" and v.source:IsPlaying(),"Coach responds")
    app.action("view5")
end)
V.atFrame(16,function()
    V.assert(v.key=="rear" and app.g.talking=="小许","Rear passenger responds")
    app.g.info.inside=true
    app.g.speed=-1
    v:update(app.g,app.prefs,.01)
    V.assert(v.key=="stop" and v.source:IsPlaying(),"Stop interrupts banter")
    app.action("pause")
    V.assert(not v.source:IsPlaying(),"Pause cuts sound")
    app.action("sound")
    app.action("pause")
    app.action("reset")
end)
V.atFrame(20,function()
    V.assert(not v.source:IsPlaying() and v.line~=nil,"Captions while muted")
    app.action("pause")
    app.action("sound")
    app.action("cues")
    app.action("pause")
end)
V.atFrame(25,function()
    V.assert(not v.source:IsPlaying() and not v.line,"Cues disabled")
    app.action("pause")
    app.action("cues")
    app.action("pause")
    app.action("view4")
end)
V.atFrame(46,function()
    V.assert(v.key=="coach" and v.source:IsPlaying(),"Resumed after toggles")
    V.assert(app.view.car:GetChild("张教练"):GetChild("Head"):GetComponent("AnimatedModel"):GetMorphWeight("Talk")>0,"Mouth animates")
end)
V.atFrame(50,function()
    app.action("horn")
    v:update(app.g,app.prefs,.01)
    V.assert(v.key=="horn" and v.source:IsPlaying(),"Horn prompts an immediate retort")
    app.action("reset")
    v:update(app.g,app.prefs,.01)
    for _=1,90 do v:update(app.g,app.prefs,.1) end
    V.assert(v.key=="idle","First idle prompt")
    for _=1,130 do v:update(app.g,app.prefs,.1) end
    V.assert(v.key=="rush","Escalating idle prompt")
    app.action("view4")
end)
