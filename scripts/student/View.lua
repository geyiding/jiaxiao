local Mesh=require("student/Mesh")
local Yard=require("student/Yard")
local Cabin=require("student/Cabin")
local View={}
View.__index=View

-- Mask 1 is visible from the driver's seat, 2 through the interior mirror,
-- 4 through the outside mirrors. A reflection never renders its own glass.
local function mirror(scene,car,eyes,side)
    local middle=side==0
    local node=Mesh.node(car,"Mirror camera",side*1.035,middle and 1.4 or 1.031,middle and 2.072 or 2.018)
    local camera=node:CreateComponent("Camera")
    camera.nearClip=.04
    camera.farClip=75
    camera.viewMask=middle and 2 or 4
    camera.fov=middle and 20 or 43
    local tex=Texture2D()
    tex:SetNumLevels(1)
    local w,h=middle and 768 or 576,middle and 256 or 336
    assert(tex:SetSize(w,h,Graphics:GetRGBAFormat(),TEXTURE_RENDERTARGET))
    tex.renderSurface:SetViewport(0,Viewport(scene,camera))
    tex.renderSurface.updateMode=SURFACE_UPDATEALWAYS
    local frame=Mesh.node(eyes,"Mirror housing")
    local b=Mesh.batch(frame,1)
    local ratio=h/w
    b:box(0,0,.021,1.053,ratio+.065,.033,0x111b23)
    b:box(0,0,.003,1.022,ratio+.02,.005,0x647783)
    if middle then b:box(0,.366,.037,.072,.399,.05,0x1d2830) end
    b:finish()
    local glass=Mesh.panel(frame,0,0,0,1,ratio,tex,true,1)
    return {node=node,frame=frame,glass=glass,tex=tex,ratio=ratio}
end

function View.new()
    local self=setmetatable({},View)
    local scene=Scene()
    self.scene=scene
    scene:CreateComponent("Octree")
    local zone=scene:CreateComponent("Zone")
    zone.boundingBox=BoundingBox(-125,125)
    zone.fogColor=Color(.53,.82,.98)
    zone.fogStart=17
    zone.fogEnd=52
    Yard.build(scene)
    self.car=Mesh.node(scene,"Training car 02")
    self.updateCabin=Cabin.create(self.car)
    self.eyes=Mesh.node(self.car,"Driver eyes")
    self.camera=self.eyes:CreateComponent("Camera")
    self.camera.nearClip=.018
    self.camera.farClip=75
    self.camera.viewMask=1
    self.mirrors={}
    for s=-1,1 do self.mirrors[s+2]=mirror(scene,self.car,self.eyes,s) end
    renderer:SetViewport(0,Viewport(scene,self.camera))
    return self
end

function View:layout(mode,prefs)
    local w,h=graphics.width,graphics.height
    self.width,self.height,self.mode=w,h,mode
    local aspect=w/h
    local fov=math.max(64,math.min(104,104-(aspect-.47)*39))
    if mode==4 then fov=aspect<1 and 88 or 58 end
    if mode==5 then fov=aspect<1 and 105 or 68 end
    self.camera.fov=fov
    local shift=prefs.seat*.025
    self.eyes.position=Vector3(mode==5 and -.152 or -.38,1.235+shift+(mode==5 and .062 or 0),1.4)
    local yaw=({-42,20,48,89,171})[mode] or 0
    local pitch=({9,-8,9,5,6})[mode] or 10
    self.eyes.rotation=Quaternion(pitch,yaw,0)
    local d=.064
    local units=2*d*math.tan(math.rad(fov*.5))/h
    for i,m in ipairs(self.mirrors) do
        local s=i-2
        local middle=s==0
        local angle=middle and 6+prefs.center*2 or 19+prefs[i==1 and "left" or "right"]*3
        -- Approximate the change in reflected elevation when the seat moves.
        local eyeDistance=middle and .77 or (s==-1 and .90 or 1.55)
        m.node.rotation=Quaternion(angle+math.deg(math.atan(shift/eyeDistance)),180-s*17,0)
        local visible=mode==0 or i==mode
        m.frame.enabled=visible
        m.glass.enabled=visible
        m.tex.renderSurface.updateMode=visible and SURFACE_UPDATEALWAYS or SURFACE_MANUALUPDATE
        if visible then
            local mw=middle and math.min(w*.526,h*.342) or math.min(w*.298,h*.287)
            local x=middle and (aspect>1.1 and w*.207 or 0) or s*(w*.5-mw*.585)
            local y=middle and math.max(h*.147,61+mw*.18) or h*.493
            if mode==i then
                mw=math.min(w*.89,h*.57/m.ratio)
                x,y=0,h*.395
            end
            m.frame.position=Vector3(x*units,(h*.5-y)*units,d)
            m.frame:SetScale(mw*units)
            m.x,m.y,m.w,m.h=x+w*.5,y,mw,mw*m.ratio
        end
    end
end

function View:update(g,mode,prefs)
    self.car.position=Vector3(g.x,0,-g.z)
    self.car.rotation=Quaternion(0,-math.deg(g.yaw),0)
    self.updateCabin(g)
    if self.mode~=mode or self.width~=graphics.width or self.height~=graphics.height then
        self:layout(mode,prefs)
    end
end

function View:dispose()
    renderer:SetViewport(0,nil)
    for _,m in ipairs(self.mirrors) do m.tex.renderSurface:SetNumViewports(0) end
    self.scene:Dispose()
end
return View
