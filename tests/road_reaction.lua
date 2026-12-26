package.path="scripts/?.lua;"..package.path
local Road=require("student/Road")
local function spawn(route,d,speed,time)
    local g=Road.new(route)
    g.distance,g.z,g.speed,g.time,g.started=d,3.46-d,speed,time or 1,true
    g:updateWorld(0)
    return g
end
local function stopAfter(kind,start,target,speed,delay,dt)
    local g=spawn(1,start,speed)
    local at,first
    for i=1,600 do
        local brake=at and g.time-at>=delay-.0001
        g.pending=nil
        g:step(dt,0,not brake,brake)
        if not at and g.pending and g.pending.key==kind then at,first=g.time,target-g.distance end
        if g.speed==0 then break end
    end
    assert(at,"missing "..kind)
    assert(g.speed==0 and g.brakes==0 and not g.crashes and g.distance<target,
        ("%s %.1f km/h delay %.1f, warning %.2fm, stopped %.2fm, saves %d"):format(
        kind,speed*3.6,delay,first,target-g.distance,g.brakes))
    return target-g.distance
end
local minimum=math.huge
for _,dt in ipairs({1/60,1/30,.1}) do
    for _,speed in ipairs({25/3.6,40/3.6,16.7}) do
        for _,delay in ipairs({1,1.5,2}) do
            minimum=math.min(minimum,stopAfter("redWarn",6,64,speed,delay,dt),
                stopAfter("pedWarn",151,210,speed,delay,dt),
                stopAfter("rider",405,464,speed,delay,dt))
        end
    end
end
print(("PASS: 81 delayed braking runs, minimum %.2fm remaining"):format(minimum))
for _,dt in ipairs({1/60,1/30,.1}) do
    for _,s in ipairs({{64,140,"work",-1},{306,391,"stalled",1}}) do
        local g=spawn(s[3]=="stalled" and 2 or 1,s[1]+.1,40/3.6,s[3]=="stalled" and 5 or 11)
        local at
        for k=1,800 do
            local age=at and g.time-at or 0
            if at and age>=2 and not g.checked then
                g.checked=true
                g:look(s[4]+2)
                g:blink(s[4])
            end
            g.pending=nil
            g:step(dt,age>=3.25 and s[4] or 0,true,false)
            if not at and g.pending and g.pending.key==s[3] then at=g.time end
            if g.distance>s[2] then break end
        end
        assert(at and g.distance>s[2] and not g.crashes and g.lane==s[4],s[3])
    end
end
print("PASS: six delayed merges after two seconds, indicator then steer")
local g=spawn(3,216,8)
g:fault("noSignal")
assert(g.pending.key=="noSignal")
g.pending=nil
g:fault("noSignal")
assert(g.pending.key=="againLane")
g.pending=nil
g:look(1)
g:blink(-1)
g.time=g.time+1.4
for _=1,19 do g:step(.1,-1,false,false) end
assert(g.progress==1 and g.pending.key=="fixedLane")
local function bump(speed)
    local car=spawn(1,640.8,speed)
    car:step(.1,0,false,false)
    return car
end
local fast,slow=bump(11),bump(5)
assert(fast.loss==3 and fast.pending.key=="bumpFast")
assert(slow.loss==0 and slow.pending.key=="bumpSoft" and slow.shake<fast.shake)
print("PASS: repeat mistake, redemption, bump speed, penalties")
