package.path="scripts/?.lua;"..package.path
local Road=require("student/Road")
local Lines=require("student/RoadLines")
local Voice=require("student/Voice")
local source={calls=0}
function source:SetSoundType() end
function source:Stop() self.active=false end
function source:Play(clip) self.active=true self.calls=self.calls+1 end
local scene={}
function scene:CreateChild() return self end
function scene:CreateComponent() return source end
cache={}
function cache:GetResource(_,path)
    local f=assert(io.open("assets/"..path,"rb"))
    assert(f:read(4)=="OggS")
    f:close()
    return {length=2,GetFrequency=function() return 24000 end}
end
local prefs={cues=true,sound=true}
local v=Voice.new(scene)
local keys,ids,words=0,{},{}
for key,rows in pairs(Lines) do
    keys=keys+1
    for _=1,#rows do
        local row=v:pick(key)
        assert(not ids[row.id] and not words[row.text])
        ids[row.id]=true
        words[row.text]=true
        cache:GetResource("Sound","audio/coach/"..row.id..".ogg")
    end
end
local count=0
for _ in pairs(ids) do count=count+1 end
assert(count==245 and keys==56)
local function at(d,t,lane,speed)
    local g=Road.new(1)
    g.started=true
    g.distance,g.time,g.lane,g.speed=d,t,lane or 0,speed or 0
    g.x,g.z=g.lane*Road.width,3.46-d
    g:updateWorld(0)
    return g
end
local function tick(g,n)
    for _=1,n do g:step(.05,0,false,false) v:update(g,prefs,.05) end
end
for _,crossing in ipairs(Road.crossings) do
    local start=crossing-Road.schoolRange
    assert(at(start-.1,0).limit==40 and at(start+.1,0).limit==25)
    assert(at(crossing-.1,0).limit==25 and at(crossing+.1,0).limit==40)
end
local g=Road.new(1)
tick(g,1200)
assert(source.calls==0)
for _=1,14 do g:honk() tick(g,14) end
assert(source.calls==2 and v.key=="againHorn")
tick(g,100)
g:look(4)
tick(g,1)
assert(v.key=="roadCoach")
g:look(5)
tick(g,1)
assert(v.key=="roadCoach")
g.distance,g.speed,g.time=57,10,2
g:updateWorld(0)
tick(g,1)
assert(v.key=="redWarn")
tick(g,15)
assert(v.key=="redRun" and g.faults==1)
tick(g,2)
assert(g.faults==1)
prefs.cues=false
tick(g,1)
assert(not source.active and not v.line)
prefs.cues=true
prefs.sound=false
g=at(60,5)
tick(g,1)
assert(v.key=="redGood" and not source.active)
tick(g,186)
assert(v.key=="greenWait")
prefs.sound=true
for index,issue in ipairs({"noSignal","wrongSignal","lateSignal","mirror","goodSignal"}) do
    g=at(2,10,0,7)
    if index==5 then g:look(1) end
    if index~=1 then g:blink(index==2 and 1 or -1) end
    if index>=4 then g.time=g.time+1.4 end
    g:step(.02,-1,true,false)
    if issue~="goodSignal" then assert(g.pending.key==issue,issue) end
    for _=1,40 do g:step(.05,-1,false,false) end
    if issue=="goodSignal" then assert(g.pending.key==issue) end
    assert(g.changes==1 and g.lane==-1 and g.signal==0 and not g.move)
end
g=at(203,30,0,12)
tick(g,10)
assert(g.brakes==1 and g.speed==0 and v.key=="pedSave" and g.distance<208)
for _=1,50 do g:step(.1,0,true,false) end
assert(g.speed==0 and g.brakes==1)
for _=1,50 do g:step(.1,0,true,false) end
assert(g.speed>0)
g=at(136,15,0,7)
tick(g,4)
assert(g.crashes==1 and g.objects[3].hit)
for _=1,80 do g:step(.05,0,true,false) end
assert(g:canRetry() and g.crashes==2)
local d=g.distance
g:retryApproach()
assert(g.distance<d-10 and g.crashes==2 and not g.blocked)
g=at(46,1,-1,9)
g.objects[1].d=47
tick(g,1)
assert(g.crashes==1 and v.key=="carHit")
g=at(69,2.4,0,8)
tick(g,1)
assert(g.crashes==1 and v.key=="carHit")
g=at(6,1,-1,15)
tick(g,1)
assert(g.ahead.tail and not g.ahead.safe)
tick(g,3)
assert(not g.ahead.safe,"No praise while closing the gap")
g.speed=0
tick(g,30)
assert(g.ahead.safe,"Gap has grown after slowing down")
g=at(30,19.5,0,5)
tick(g,1)
assert(v.key=="yellow")
print("PASS: 56 groups, 245 distinct takes, quiet, horn, priority, lights, indicators, braking and impacts")

-- Drive from the actual spawn with only pedal, mirror, indicator and lane inputs.
local function trip(route,dt)
    local g=Road.new(route)
    local plan
    local last,calls=-10,0
    local seen={}
    for _=1,math.ceil(160/dt) do
        local gas,brake,side=g.speed<8.9,false,0
        local a,l,w=g.ahead,g.light,g.walker
        if w then
            gas=g.speed<5.9
            brake=g.speed>6.8 or (not w.done and w.d-g.distance<9)
        end
        if g.distance>=Road.bump-Road.bumpNotice and not g.bumpDone then
            gas=g.speed<4.9
            brake=g.speed>5.5
        end
        if l and l.state~="green" and l.d-g.distance<8 then brake=true end
        if l and l.state=="green" and l.remain<=2 and l.d-g.distance>9 and l.d-g.distance<24 then brake=true end
        if a and a.gap<49 and not g.move and not plan then
            local direction=g.lane==0 and -1 or -g.lane
            if g.lane==1 and a.kind=="bus" then direction=-1 end
            plan={dir=direction,t=g.time}
            g:look(direction+2)
            g:blink(direction)
        end
        if plan and g.time-plan.t>=1.25 and not brake and g.speed>.5 then
            side=plan.dir
            plan=nil
        end
        g:step(dt,side,gas,brake)
        if g.pending then seen[g.pending.key]=true end
        v:update(g,prefs,dt)
        if v.line and v.line~=last then calls=calls+1 last=v.line end
        if g.result then break end
    end
    print(route,dt,math.floor(g.distance),g.changes,g.brakes,g.faults,table.concat(g.history,","),calls)
    assert(g.result and g.distance==660 and g.brakes==0 and not g.crashes)
    assert(g.result.mastered, "Training goal "..g.goal.name.." "..g.progress)
    assert(g.changes>=1 and calls<g.time/2 and g.faults==0 and g.result.score==100)
end
for i=1,3 do for _,dt in ipairs({1/60,1/30,.1}) do trip(i,dt) end end
