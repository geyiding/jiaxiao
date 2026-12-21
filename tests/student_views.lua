-- Repeatable viewpoints for visual inspection with -screenshot-frame.
local app=require("student/Game")
local Practice=require("student/Practice")
local function switch(id)
    app.action("view"..id)
    V.assert(app.mode==id,"View "..id)
end
-- Mirrors are real car parts now: housings and glass stay enabled always.
-- Focusing a mirror turns the head and zooms; it never hides other mirrors.
local function checkGlass(id)
    for i,m in ipairs(app.view.mirrors) do
        V.assert(m.glass.enabled and m.frame.enabled,"Glass and housing "..i)
    end
    V.assert(app.mode==id,"View mode "..id)
    if id>=1 and id<=3 then
        V.assert(app.view.camera.fov<60,"Zoomed toward mirror "..id)
    end
end
V.atFrame(5,function() switch(2) end)
V.atFrame(8,function() checkGlass(2) end)
V.atFrame(15,function() switch(4) end)
V.atFrame(18,function() checkGlass(4) end)
V.atFrame(25,function() switch(5) end)
V.atFrame(28,function() checkGlass(5) end)
V.atFrame(35,function()
    app.action("reset")
    app.action("pause")
    V.assert(app.paused,"Pause")
end)
V.atFrame(45,function()
    app.action("lesson2")
    local g=app.g
    for _=1,215 do
        local turn=g.x<Practice.radius+.35 and math.abs(g.yaw)>.06
        g:step(.025,turn and 1 or 0,true,false)
    end
    V.assert(g.distance>7 and not g.result,"Approach right bay")
    switch(3)
end)
V.atFrame(48,function() checkGlass(3) end)
V.atFrame(55,function()
    app.action("reset")
    app.action("pause")
    app.action("lesson1")
    for _=1,90 do app.g:step(.1,0,true,false) end
    V.assert(app.g.info.hit=="库底线","Finish beyond stripe")
end)
