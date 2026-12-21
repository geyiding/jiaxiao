-- Replay fixed vehicle poses. The normal frame loop still renders every view.
local app=require("student/Game")
local Practice=require("student/Practice")
app.prefs.guided=true
if app.page then app.action("skip") end
local phases={"idle","reverse","right","left","mirror"}
local path,counts
for frame=31,350 do
    V.atFrame(frame,function()
        local index=1+(frame-31)//64
        local step=(frame-31)%64
        if step==0 then
            path=Practice.new(({1,1,2,3,2})[index])
            app.mode=index==5 and 3 or 0
            counts={0,0,0}
        end
        if index~=1 then
            local turn=math.abs(path.x)<Practice.radius+.35 and math.abs(path.yaw)>.06
            path:step(.08,turn and path.side or 0,true,false)
        end
        local g=app.g
        g.lesson,g.side=path.lesson,path.side
        g.x,g.z,g.yaw,g.steer=path.x,path.z,path.yaw,path.steer
        g:inspect()
        if step>=4 then
            counts[1]=counts[1]+graphics.numPrimitives
            counts[2]=counts[2]+graphics.numBatches
            counts[3]=counts[3]+time.timeStep
        end
        if step==63 then
            V.assert(not path.result and not g.result,phases[index].." still in bounds")
            V.assert(counts[1]>0 and counts[2]>0,"Render counters available")
            print(("YARD %s primitives=%.1f batches=%.1f dt_ms=%.2f"):format(
                phases[index],counts[1]/60,counts[2]/60,counts[3]*1000/60))
        end
    end)
end

V.atFrame(351,function()
    app.mode=0
end)
V.atFrame(353,function()
    app.g.x=app.g.x+.025
end)
V.atFrame(356,function()
    local view=app.view
    for _,i in ipairs({1,3}) do
        V.assert(view.mirrors[i].lastRefresh==view.feedRefresh,"Mirrors and screen agree after stop")
    end
    V.assert(view.frame-view.feedRefresh<=2,"Final pose flushed")
end)
V.atFrame(365,function()
    local view=app.view
    V.assert(view.frame-view.feedRefresh>=9,"Static reverse screen sleeps")
    V.assert(view.frame-view.mirrors[1].lastRefresh>=9,"Static side mirror sleeps")
    app.action("screen")
    V.assert(view.feedRefresh==view.frame,"Map changes immediately")
    app.action("view1")
end)
V.atFrame(370,function()
    local view=app.view
    V.assert(view.mirrors[1].lastRefresh==view.frame,"Selected glass is live")
end)
