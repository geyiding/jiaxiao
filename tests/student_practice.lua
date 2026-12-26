package.path = "scripts/?.lua;"..package.path
local Practice = require("student/Practice")
local function run(lesson,delay,brakeDelay)
    local g=Practice.new(lesson)
    local start,release,stop=math.huge,math.huge,math.huge
    for _=1,1200 do
        g:honk()
        local cue=g:cue(true)
        if cue==(lesson==2 and "right" or "left") then start=math.min(start,g.time+delay) end
        if cue=="straight" then release=math.min(release,g.time+delay) end
        if cue=="stop" then stop=math.min(stop,g.time+(brakeDelay or delay)) end
        g:step(.016,g.time>=start and g.time<release and g.side or 0,true,g.time>=stop)
        if g.result then break end
    end
    assert(g.result and g.result.pass, ("lesson %d delay %.2f %s"):format(lesson,delay,g.info.hit or "timeout"))
    local z=g.z
    g:step(.1,1,true,false)
    assert(g.z==z and not g:shift())
end
for lesson=1,3 do
    for _,d in ipairs({0,.15,.25,.4}) do run(lesson,d) end
    run(lesson,.4,.5)
    run(lesson,.4,.55)
end
local g=Practice.new(1)
assert(g:advice(false)==nil)
assert(g:honk() and g:advice(false)=="张教练")
g:step(5,0,true,false)
assert(g.distance<.02 and not g:shift() and g.gear==-1)
g:step(.1,0,true,true)
assert(g.speed==0 and g:shift() and g.gear==1)
local function inspect(x,z,a)
    g.x,g.z,g.yaw=x,z,a or 0
    return g:inspect()
end
assert(not inspect(0,3.2).inside and inspect(0,4).inside)
for _,p in ipairs({{.45,4,0,2},{-.45,4,0,1},{0,4.52,0,3},{.22,4,-.1,2},
    {-9.61,-4,0,7},{9.61,-4,0,8},{-4,-.91,0,4},{4,-.91,0,5},{0,-7.1,0,6}}) do
    assert(inspect(p[1],p[2],p[3]).hit==Practice.lines[p[4]][5])
end
local failed=Practice.new(1)
for _=1,150 do failed:step(.1,0,true,false) end
assert(not failed.result.pass and failed.info.hit=="库底线")
print("PASS: 18 cue-driven runs, 8 boundaries, angled corner, overrun, shift and stop")
