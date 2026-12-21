local Mesh=require("student/Mesh")
local Yard=require("student/Yard")
local Cabin=require("student/Cabin")
local View={}
View.__index=View

-- Mask 1 is visible from the driver's seat, 2 through the interior mirror,
-- 4 through the outside mirrors. A reflection never renders its own glass.
-- Mirrors are real car parts: housings and glass sit on the body at their
-- physical positions and are seen through the windshield/side windows.
-- Choosing a mirror turns the head toward it and zooms in on the glass.
local function mirror(scene,car,eyes,side)
    local middle=side==0
    -- Outside mirrors sit on the front corners of the body, inside the
    -- A-pillar sight lines from the driver's eye, glass facing back toward
    -- the driver (car local +Z is forward; body half-width .87 m).
    local px,py,pz=middle and 0 or side*1.04,middle and 1.447 or 1.064,middle and 2.113 or 2.145
    local width=middle and .339 or .228
    local node=Mesh.node(car,"Mirror camera",middle and 0 or side*1.0,middle and 1.37 or 1.07,middle and 2.103 or 2.07)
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
    local frame=Mesh.node(car,"Mirror housing",px,py,pz)
    local b=Mesh.batch(frame,1)
    local ratio=h/w
    b:box(0,0,.021,1.053,ratio+.065,.033,0x111b23)
    b:box(0,0,.003,1.022,ratio+.02,.005,0x647783)
    if middle then
        -- Stalk up to the headliner.
        b:box(0,.46,.03,.07,.6,.05,0x1d2830)
    else
        -- Stalk from the housing in to the body side (frame units: 1 = width).
        b:box(-side*.27,-.035,.005,.42,.05,.06,0x111b23)
    end
    b:finish()
    local glass=Mesh.panel(frame,0,0,0,1,ratio,tex,true,1)
    frame:SetScale(width)
    return {node=node,frame=frame,glass=glass,tex=tex,ratio=ratio,
        pos=Vector3(px,py,pz),width=width,height=width*ratio,middle=middle,visible=false}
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
    -- 车尾摄像头只拍场地和车身外侧，避免中控屏递归反射。
    local rear=Mesh.node(self.car,"Parking camera",0,.88,-.96)
    rear.rotation=Quaternion(31,180,0)
    self.rear=rear
    local cam=rear:CreateComponent("Camera")
    cam.nearClip,cam.farClip,cam.viewMask,cam.fov=.04,60,4,66
    local feed=Texture2D()
    feed:SetNumLevels(1)
    assert(feed:SetSize(512,256,Graphics:GetRGBAFormat(),TEXTURE_RENDERTARGET))
    feed.renderSurface:SetViewport(0,Viewport(scene,cam))
    self.feed=feed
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

-- Project a car-local offset from the eye; returns screen fractions or nil.
local function project(d,fwd,right,up,tanV,aspect)
    local zc=d:DotProduct(fwd)
    if zc<=.05 then return nil end
    local xc=d:DotProduct(right)
    local yc=d:DotProduct(up)
    return .5+(xc/zc)/(tanV*aspect)*.5,.5-(yc/zc)/tanV*.5
end

function View:layout(mode,prefs)
    local w,h=graphics.width,graphics.height
    self.width,self.height,self.mode=w,h,mode
    local aspect=w/h
    local fov=80
    local shift=prefs.seat*.025
    -- 前视和三面镜子共用车身中线；转头看乘客时才回到驾驶座。
    local eyePos=Vector3(mode==5 and -.152 or mode==4 and -.38 or 0,1.235+shift+(mode==5 and .062 or 0),mode>=4 and 1.4 or 1.30)
    self.eyes.position=eyePos
    local focus=self.mirrors[mode]
    local yaw,pitch
    if focus then
        -- Turn the head to look straight at the chosen mirror and zoom in.
        local d=focus.pos-eyePos
        local len=math.sqrt(d.x*d.x+d.y*d.y+d.z*d.z)
        yaw=math.deg(math.atan(d.x,d.z))
        pitch=-math.deg(math.asin(d.y/len))
        local halfW=math.atan(focus.width*.5/len)
        local frac=focus.middle and (aspect>=1 and .62 or .86) or (aspect>=1 and .58 or .86)
        local tanH=math.tan(halfW)/frac
        local tanV=math.max(.05,tanH/aspect)
        fov=math.max(6,math.min(110,math.deg(2*math.atan(tanV))))
    elseif mode==4 then
        fov=aspect<1 and 88 or 58
        yaw,pitch=89,5
    elseif mode==5 then
        fov=aspect<1 and 105 or 68
        yaw,pitch=171,6
    else
        yaw,pitch=0,11
        -- 固定横向取景范围，预留镜壳边距；超宽屏留出仪表台高度。
        fov=math.deg(2*math.atan(math.max(.694,1.61/aspect)))
    end
    self.camera.fov=fov
    self.eyes.rotation=Quaternion(pitch,yaw,0)

    local q=self.eyes.rotation
    local fwd,right,up=q*Vector3(0,0,1),q*Vector3(1,0,0),q*Vector3(0,1,0)
    local tanV=math.tan(math.rad(fov)*.5)

    if mode==0 then
        local sx,sy=project(Cabin.screen-eyePos,fwd,right,up,tanV,aspect)
        local z=(Cabin.screen-eyePos):DotProduct(fwd)
        if sx and z>.05 then self.screen={x=sx*w,y=sy*h,width=Cabin.screenWidth*h/(2*z*tanV)} end
        local ax,ay=project(Cabin.coach-eyePos,fwd,right,up,tanV,aspect)
        if ax then self.coach={x=ax*w,y=ay*h} end
    end
    for i,m in ipairs(self.mirrors) do
        local s=i-2
        local middle=s==0
        -- Face the glass back (-Z) toward the driver's eye; +Z is the rear.
        local d=m.pos-eyePos
        local len=math.sqrt(d.x*d.x+d.y*d.y+d.z*d.z)
        local nx,ny,nz=d.x/len,d.y/len,d.z/len
        local myaw=math.deg(math.atan(nx,nz))
        local mpitch=-math.deg(math.asin(ny))
        m.frame.rotation=Quaternion(mpitch,myaw,0)

        local angle=middle and 6+prefs.center*2 or 19+prefs[i==1 and "left" or "right"]*3
        -- Approximate the change in reflected elevation when the seat moves.
        local eyeDistance=middle and .81 or 1.34
        m.node.rotation=Quaternion(angle+math.deg(math.atan(shift/eyeDistance)),180-s*17,0)

        -- Project the physical glass rectangle for HUD hit zones.
        local hw,hh=m.width*.5,m.height*.5
        local corners={Vector3(-hw,-hh,0),Vector3(hw,-hh,0),Vector3(hw,hh,0),Vector3(-hw,hh,0)}
        local minx,maxx,miny,maxy=math.huge,-math.huge,math.huge,-math.huge
        local visible=true
        for _,c in ipairs(corners) do
            local r=m.frame.rotation*c
            local px,py=project(d+r,fwd,right,up,tanV,aspect)
            if not px then visible=false break end
            minx,maxx=math.min(minx,px),math.max(maxx,px)
            miny,maxy=math.min(miny,py),math.max(maxy,py)
        end
        if visible then
            visible=maxx>0 and minx<1 and maxy>0 and miny<1
        end
        m.visible=visible
        if visible then
            local x0,x1=math.max(0,minx),math.min(1,maxx)
            local y0,y1=math.max(0,miny),math.min(1,maxy)
            m.x,m.y,m.w,m.h=(x0+x1)*.5*w,(y0+y1)*.5*h,(x1-x0)*w,(y1-y0)*h
        else
            m.x,m.y,m.w,m.h=0,0,0,0
        end
        m.tex.renderSurface.updateMode=visible and SURFACE_UPDATEALWAYS or SURFACE_MANUALUPDATE
    end
end

function View:update(g,mode,prefs,map)
    self.car.position=Vector3(g.x,0,-g.z)
    self.car.rotation=Quaternion(0,-math.deg(g.yaw),0)
    self.updateCabin(g,mode)
    self.rear.position=map and Vector3(0,6,-1.4) or Vector3(0,.88,-.96)
    self.rear.rotation=map and Quaternion(68,180,0) or Quaternion(31,180,0)
    self.feed.renderSurface.updateMode=mode==0 and SURFACE_UPDATEALWAYS or SURFACE_MANUALUPDATE
    if self.mode~=mode or self.width~=graphics.width or self.height~=graphics.height then
        self:layout(mode,prefs)
    end
end

function View:dispose()
    renderer:SetViewport(0,nil)
    self.feed.renderSurface:SetNumViewports(0)
    for _,m in ipairs(self.mirrors) do m.tex.renderSurface:SetNumViewports(0) end
    self.scene:Dispose()
end
return View
