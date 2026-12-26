local app=require("student/Game")
if app.page then
    app.prefs.roadTrained=true
    app.action("skip")
end
local phases={{18,1,6},{49,3,8},{111,18,6},{198,30,3},{354,55,5}}
for frame=31,350 do
    V.atFrame(frame,function()
        local index=1+(frame-31)//64
        local step=(frame-31)%64
        if step==0 then
            app.action("reset")
            local p=phases[index]
            local g=app.g
            g.distance,g.z,g.time,g.speed=p[1],3.46-p[1],p[2],p[3]
            g:updateWorld(0)
            if index==4 then g.walkers[1].start=g.time-3 end
            if index==5 then app.action("view3") end
        end
        if step==63 then
            V.assert(not app.g.result and app.g.road,"Street "..index)
            V.assert(graphics.numPrimitives>0 and graphics.numBatches>0,"Rendered city")
        end
    end)
end
V.atFrame(357,function()
    app.action("reset")
    app.action("screen")
    V.assert(app.map,"Overhead camera")
    app.action("view1")
end)
V.atFrame(370,function()
    local view=app.view
    V.assert(view.mirrors[1].lastRefresh==view.frame,"Selected mirror updates")
end)
