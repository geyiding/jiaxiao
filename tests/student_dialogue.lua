package.path="scripts/?.lua;"..package.path
local Practice=require("student/Practice")
local Voice=require("student/Voice")
local played={}
local source={}
function source:SetSoundType() end
function source:Stop() self.playing=false end
function source:Play(clip)
    self.playing=true
    played[#played+1]=clip.path
end
local scene={}
function scene:CreateChild() return self end
function scene:CreateComponent() return source end
cache={}
function cache:GetResource(_,path)
    local file=assert(io.open("assets/"..path,"rb"))
    assert(file:read(4)=="OggS")
    file:close()
    return {length=1,GetFrequency=function() return 24000 end,path=path}
end
local v=Voice.new(scene)
local prefs={sound=true,cues=true}
local g=Practice.new(1)
local function tick(n)
    for _=1,n do
        g.time=g.time+.05
        v:update(g,prefs,.05)
    end
end
tick(1200)
assert(#played==0 and not g.talking)
for _=1,20 do g:honk() tick(15) end
assert(#played==1 and not v.line)
tick(100)
g:say("rear")
tick(1)
assert(g.talking=="小许")
g:say("coach")
tick(1)
assert(g.talking=="小许")
g.speed=-1
g.info.inside=true
tick(1)
assert(v.key=="stop" and g.talking=="张教练")
tick(150)
assert(#played==3 and not g.talking)
g.result={pass=true}
tick(200)
assert(#played==4)
g=Practice.new(1)
prefs.sound=false
g:say("badshift")
tick(1)
assert(v.key=="badshift" and not source.playing)
prefs.cues=false
tick(1)
assert(not v.line and not g.talking)
prefs.sound,prefs.cues=true,true
tick(100)
assert(#played==4)
for lesson=1,3 do
    g=Practice.new(lesson)
    local turn,brake=0,false
    local calls={}
    for i=1,800 do
        g:step(.016,turn,true,brake)
        v:update(g,prefs,.016)
        if v.key and not calls[v.key] then
            calls[v.key]=true
            if v.key=="right" or v.key=="left" then turn=g.side
            elseif v.key=="straight" then turn=0
            elseif v.key=="stop" then brake=true end
        end
        if g.result then break end
    end
    assert(g.result and g.result.pass and calls.stop)
    if lesson~=1 then assert(calls.straight and calls[lesson==2 and "right" or "left"]) end
end
print("PASS: quiet idle, horn bursts, passengers, urgent stop, result, mute, all lessons")
