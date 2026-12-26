local Mesh=require("student/Mesh")
local City=require("student/City")
local Cabin=require("student/Cabin")
local View={}
View.__index=View

local function drivingViewport(scene,camera)
    local viewport=Viewport(scene,camera)
    viewport:SetRenderPath(cache:GetResource("XMLFile","EngineRes/RenderPaths/ForwardMobile.xml"))
    return viewport
end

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
    local px,py,pz=middle and 0 or side*1.045,middle and 1.45 or 1.066,middle and 2.113 or 2.145
    local width=middle and .275 or .232
    local node=Mesh.node(car,"Mirror camera",middle and 0 or side*1.0,middle and 1.37 or 1.07,middle and 2.103 or 2.07)
    local camera=node:CreateComponent("Camera")
    camera.nearClip=.04
    camera.farClip=75
    camera.viewMask=middle and 2 or 4
    camera.fov=middle and 20 or 43
    local tex=Texture2D()
    tex:SetNumLevels(1)
    local w,h=middle and 576 or 432,middle and 192 or 252
    assert(tex:SetSize(w,h,Graphics:GetRGBAFormat(),TEXTURE_RENDERTARGET))
    tex.renderSurface:SetViewport(0,drivingViewport(scene,camera))
    tex.renderSurface.updateMode=SURFACE_MANUALUPDATE
    local frame=Mesh.node(car,"Mirror housing",px,py,pz)
    local b=Mesh.batch(frame,1)
    local ratio=h/w
    b:fascia(0,0,.003,1.12,ratio+.122,.175,.069,0x10181f)
    b:fascia(0,0,.001,1.047,ratio+.046,.025,.022,0x54626b)
    if middle then
        -- Stalk up to the headliner.
        b:box(0,.46,.03,.07,.6,.05,0x1d2830)
    else
        -- Stalk from the housing in to the body side (frame units: 1 = width).
        b:box(-side*.28,-.327,.079,.22,.16,.145,0x141d22)
    end
    b:finish()
    local glass=Mesh.panel(frame,0,0,0,1,ratio,tex,true,1)
    frame:SetScale(width)
    return {node=node,frame=frame,glass=glass,tex=tex,ratio=ratio,
        pos=Vector3(px,py,pz),width=width,height=width*ratio,middle=middle,visible=false}
end

function View.new(g)
    local self=setmetatable({},View)
    local scene=Scene()
    self.scene=scene
    scene:CreateComponent("Octree")
    local zone=scene:CreateComponent("Zone")
    zone.boundingBox=BoundingBox(-900,900)
    zone.fogColor=Color(.42,.76,.99)
    zone.fogStart=46
    zone.fogEnd=164
    zone.ambientColor=Color(.88,.86,.85)
    local sun=Mesh.node(scene,"Windshield daylight")
    sun.rotation=Quaternion(35,132,0)
    local key=sun:CreateComponent("Light")
    key.lightType=LIGHT_DIRECTIONAL
    key.color=Color(.69,.63,.54)
    self.city=City.build(scene,g)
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
    assert(feed:SetSize(320,160,Graphics:GetRGBAFormat(),TEXTURE_RENDERTARGET))
    feed.renderSurface:SetViewport(0,drivingViewport(scene,cam))
    self.feed=feed
    self.feed.renderSurface.updateMode=SURFACE_MANUALUPDATE
    self.rearCamera=cam
    self.frame=0
    self.monitor=Cabin.display(self.car,feed)
    local guides=Mesh.node(self.car,"Rear clearance")
    local rails=Mesh.batch(guides,8)
    for s=-1,1,2 do
        for j,color in ipairs({0xfc533b,0xffd951,0x44ef98}) do
            local d=({.45,1.1,2.1,3.5})[j]
            local len=({.65,1,1.4})[j]
            rails:box(s*.87,.035,-.96-d-len/2,.037,.006,len-.035,color)
            rails:box(s*.744,.035,-.96-d,.255,.006,.033,color)
        end
    end
    rails:finish()
    local roof=Mesh.batch(Mesh.node(self.car,"Plan footprint"),16)
    roof:box(0,.05,1.26,1.74,.024,4.4,0xfff9e9)
    roof:box(0,.071,1.18,1.56,.012,2.78,0x253743)
    roof:box(0,.081,1.13,1.42,.012,1.55,0xe2e6e5)
    for s=-1,1,2 do roof:box(s*.62,.074,-.82,.4,.018,.18,0xee3826) end
    roof:finish()
    self.eyes=Mesh.node(self.car,"Driver eyes")
    self.camera=self.eyes:CreateComponent("Camera")
    self.camera.nearClip=.018
    self.camera.farClip=105
    self.camera.viewMask=1
    self.mirrors={}
    for s=-1,1 do self.mirrors[s+2]=mirror(scene,self.car,self.eyes,s) end
    renderer:SetViewport(0,drivingViewport(scene,self.camera))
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
    -- Passenger meshes live on bit 32. Only rear passengers also need bit 2
    -- for the interior mirror. Do not skin or draw them through the windshield.
    self.camera.viewMask=mode>=4 and 33 or 1
    local aspect=w/h
    local fov=80
    local shift=prefs.seat*.025
    local eyePos=Vector3(mode==5 and -.035 or -.38,1.29+shift+(mode==5 and .04 or 0),mode>=4 and 1.42 or 1.245)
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
        fov=aspect<1 and 88 or 51
        yaw,pitch=94,11
    elseif mode==5 then
        fov=aspect<1 and 105 or 52
        yaw,pitch=178,12
    else
        yaw,pitch=8,9
        fov=math.deg(2*math.atan(math.max(.59,1.39/aspect)))
    end
    self.camera.fov=fov
    self.eyes.rotation=Quaternion(pitch,yaw,0)

    local q=self.eyes.rotation
    local fwd,right,up=q*Vector3(0,0,1),q*Vector3(1,0,0),q*Vector3(0,1,0)
    local tanV=math.tan(math.rad(fov)*.5)

    if mode==0 then
        local x0,y0,x1,y1=w,h,0,0
        for sx=-1,1,2 do for sy=-1,1,2 do
            local offset=self.monitor.rotation*Vector3(sx*Cabin.screenWidth/2,sy*Cabin.screenHeight/2,0)
            local x,y=project(Cabin.screen+offset-eyePos,fwd,right,up,tanV,aspect)
            x0,y0=math.min(x0,x*w),math.min(y0,y*h)
            x1,y1=math.max(x1,x*w),math.max(y1,y*h)
        end end
        self.screen={x=x0,y=y0,w=x1-x0,h=y1-y0}
        local function onGlass(point)
            local x,y=project(point-eyePos,fwd,right,up,tanV,aspect)
            return x*w,y*h
        end
        local hx,hy=onGlass(Cabin.horn)
        local edge=onGlass(Cabin.horn+Vector3(.058,0,0))
        self.horn={x=hx,y=hy,width=(edge-hx)*2}
        local px,py=onGlass(Vector3(-.75,1.17,2.43))
        self.hud={x=px,y=py}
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

        local angle=middle and 6+prefs.center*2 or 6+prefs[i==1 and "left" or "right"]*3
        -- Approximate the change in reflected elevation when the seat moves.
        local eyeDistance=middle and 1.65 or 1.34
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
    end
end

function View:update(g,mode,prefs,map)
    self.city(g)
    local shake=g.shake or 0
    self.car.position=Vector3(g.x,shake*.12*math.sin(g.time*65),-g.z)
    self.car.rotation=Quaternion(0,-math.deg(g.yaw),0)
    self.updateCabin(g,mode)
    local changed=self.mode~=mode or self.width~=graphics.width or self.height~=graphics.height
    if changed then
        self:layout(mode,prefs)
    end
    if self.map~=map then
        self.map=map
        self.rear.position=map and Vector3(0,7,.03) or Vector3(0,.88,-.96)
        self.rear.rotation=map and Quaternion(89.9,180,0) or Quaternion(31,180,0)
        self.rearCamera.viewMask=map and 20 or 12
        changed=true
    end
    -- Keep the selected glass live. Pace the small reflections independently
    -- of the main camera, then flush the exact final pose when the car stops.
    self.frame=self.frame+1
    local moving=self.x~=g.x or self.z~=g.z or self.yaw~=g.yaw
    local stopped=self.moving and not moving
    local started=moving and not self.moving
    self.moving=moving
    self.x,self.z,self.yaw=g.x,g.z,g.yaw
    local dt=math.min(time.timeStep,.1)
    for i,m in ipairs(self.mirrors) do
        local interval=m.middle and (moving and 1/15 or 1/10) or 1/20
        if started and not m.middle then m.elapsed=i==1 and interval-dt or 0 end
        m.elapsed=math.min((m.elapsed or 0)+dt,interval+dt)
        local due=(m.middle or moving or g.road) and m.elapsed+.00001>=interval
        local force=changed or stopped or mode==i
        local ready=self.frame>=i+2 or mode==i
        if m.visible and ready and (not m.lastRefresh or force or due) then
            m.tex.renderSurface:QueueUpdate()
            m.lastRefresh=self.frame
            m.elapsed=force and (i-1)*interval/3 or math.max(0,m.elapsed-interval)
        end
    end
    self.feedElapsed=math.min((self.feedElapsed or 0)+dt,1/20+dt)
    if (mode==0 or mode==4) and self.frame>=6 and
        (not self.feedRefresh or changed or stopped or self.feedElapsed+.00001>=1/20) then
        self.feed.renderSurface:QueueUpdate()
        self.feedRefresh=self.frame
        self.feedElapsed=math.max(0,self.feedElapsed-1/20)
    end
end

function View:dispose()
    renderer:SetViewport(0,nil)
    self.feed.renderSurface:SetNumViewports(0)
    for _,m in ipairs(self.mirrors) do m.tex.renderSurface:SetNumViewports(0) end
    self.scene:Dispose()
end
return View
