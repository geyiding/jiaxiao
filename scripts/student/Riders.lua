local Mesh=require("student/Mesh")
local Riders={}
local dir="model/riders/"

local function material(texture,cutout)
    local m=Material()
    m:SetTechnique(0,cache:GetResource("Technique",cutout and "Techniques/DiffAlpha.xml" or "Techniques/Diff.xml"))
    m:SetCullMode(CULL_NONE)
    m:SetTexture(TU_DIFFUSE,cache:GetResource("Texture2D",dir..texture))
    return m
end

local function rider(car,id,name,x,y,z,neck,offset,mask)
    local root=Mesh.node(car,name,x,y,z)
    local body=root:CreateComponent("StaticModel")
    body.model=cache:GetResource("Model",dir..id.."-body.mdl")
    local skin=material(id..".jpg")
    body:SetMaterial(0,skin)
    body:SetMaterial(1,material(id.."-coat.jpg"))
    body.viewMask=mask
    local head=Mesh.node(root,"Head",0,neck,offset)
    local face=head:CreateComponent("AnimatedModel")
    face.model=cache:GetResource("Model",dir..id.."-head.mdl")
    face:SetMaterial(0,skin)
    face:SetMaterial(1,material("eyes.jpg"))
    face:SetMaterial(2,material("brows.png",true))
    face:SetMaterial(3,material(id.."-hair.png",true))
    face.viewMask=mask
    local belt=Mesh.batch(Mesh.node(root,"Belt"),mask)
    local s=x>0 and 1 or -1
    local path={{.514,neck+.085,-.312},{.198,neck-.026,-.038},{.14,neck-.052,.074},{.095,neck-.102,.141},
        {.04,neck-.162,.163},{-.044,neck-.248,.167},{-.136,.109,.15},{-.218,.022,.054},
        {-.221,-.076,.015}}
    if id=="zhang" then
        path={{.346,neck+.056,-.38},{.162,neck-.073,.016},{.091,neck-.121,.089},
            {.03,neck-.18,.115},{-.054,.23,.124},{-.146,.113,.109},{-.211,.026,.025}}
    end
    for j=2,#path do
        local function p(k,d)
            local a=path[k]
            return Vector3(s*(a[1]+d),a[2]-d,a[3])
        end
        belt:quad(p(j-1,-.016),p(j-1,.016),p(j,.016),p(j,-.016),0x20252b,1.24-.055*j)
        belt:quad(p(j-1,-.016),p(j-1,-.014),p(j,-.014),p(j,-.016),0x43464b)
    end
    belt:finish()
    if id~="wang" then
        local glasses=Mesh.batch(Mesh.node(head,"Spectacles"),mask)
        local z=id=="zhang" and .136 or .127
        local metal=id=="zhang" and 0x665649 or 0x151c24
        for side=-1,1,2 do
            glasses:ring(side*.032,.122,z,.025,.0018,metal,24)
            glasses:box(side*.061,.124,z-.057,.003,.0035,.117,metal)
        end
        glasses:box(0,.126,z,.017,.003,.003,metal)
        glasses:finish()
    end
    return {root=root,name=name,head=head,face=face,yaw=id=="zhang" and -27 or 0}
end

function Riders.create(car)
    local people={}
    local elapsed=0
    local start=time.frameNumber
    return function(g,mode)
        -- Warm the rear seats in mirror order. The coach is only visible
        -- when turning around, so keep the first windshield upload small.
        local frame=time.frameNumber-start
        if not people[2] and (frame>=2 or mode==2 or mode==5) then
            people[2]=rider(car,"wang","王阿姨",-.245,.73,.428,.4334,.012,34)
        end
        if not people[3] and (frame>=3 or mode==2 or mode==5) then
            people[3]=rider(car,"xu","小许",.245,.701,.43,.4809,.008,34)
        end
        if not people[1] and (frame>=8 or mode>=4) then
            people[1]=rider(car,"zhang","张教练",.395,.689,1.257,.5064,.003,32)
        end
        local dt=math.max(0,math.min(g.time-elapsed,.1))
        elapsed=g.time
        for i,p in pairs(people) do
            local speaking=g.talking==p.name
            local t=g.time+i*1.27
            local panic=g.alert>0 or g.info.hit~=nil or (g.shake or 0)>.16
            local target=i==1 and ((mode==4 or speaking) and -66 or -23) or (i==2 and 9 or -13)
            if mode==5 and i~=1 then target=i==2 and 18 or -18 end
            p.yaw=p.yaw+(target-p.yaw)*math.min(1,dt*6)
            local nod=speaking and math.sin(t*11)*2 or math.sin(t*2)
            local gesture=0
            if i==1 and speaking and g.coachMotion then
                local age=g.time-g.motionAt
                local emphasis=math.sin(math.min(1,age/1.4)*math.pi)*math.sin(age*12)
                if g.coachMotion=="点头" then nod=nod+emphasis*11 else gesture=emphasis*18 end
            end
            p.head.rotation=Quaternion(nod+(panic and -6 or 0),p.yaw+gesture+math.sin(t*1.6)*4,math.cos(t)*2-g.steer*4)
            p.root.rotation=Quaternion(panic and 4 or math.sin(t*1.3)*.6,i==1 and -12 or 0,-g.steer*3)
            p.face:SetMorphWeight("Blink",math.max(0,1-math.abs(t%3.9-1.5)*12))
            p.face:SetMorphWeight("Talk",speaking and (.23+.21*math.sin(t*26)) or (panic and .24 or 0))
        end
    end
end
return Riders
