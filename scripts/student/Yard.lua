local Mesh=require("student/Mesh")
local Practice=require("student/Practice")
local Yard={}
local yellow,white,ink=0xffcf32,0xfff9eb,0x242e35
local V=Vector3

-- Atlas rectangles are pixel edges in tests/bake_yard.py.
local function sheet(batch,a,b,c,d,u,v,r,t)
    local g=batch.geom
    local function vertex(p,x,y)
        g:DefineVertex(p)
        g:DefineTexCoord(Vector2(x/1024,y/batch.height))
    end
    vertex(a,u,v)
    vertex(b,r,v)
    vertex(c,r,t)
    vertex(c,r,t)
    vertex(d,u,t)
    vertex(a,u,v)
end

local function face(batch,x,y,z,dx,dz,h,...)
    sheet(batch,V(x-dx/2,y+h,z-dz/2),V(x+dx/2,y+h,z+dz/2),
        V(x+dx/2,y,z+dz/2),V(x-dx/2,y,z-dz/2),...)
end

local function stripe(b,x,z,w,d,color,y)
    local a,c=x-w/2,x+w/2
    local l,r=z-d/2,z+d/2
    b:quad(V(a,y,l),V(c,y,l),V(c,y,r),V(a,y,r),color)
end

local function cone(b,x,z)
    b:quad(V(x-.21,.019,z+.22),V(x+.26,.019,z+.22),
        V(x+.57,.019,z-.32),V(x+.29,.019,z-.42),0x515559)
    b:box(x,.035,z,.45,.06,.45,ink)
    for j=0,9 do
        local a,r=j*math.pi/5,(j+1)*math.pi/5
        local function p(theta,i)
            local radius=.17-.028*i
            return V(x+math.cos(theta)*radius,.065+i*.118,z+math.sin(theta)*radius)
        end
        for i=0,4 do
            b:quad(p(a,i),p(r,i),p(r,i+1),p(a,i+1),i%2==0 and 0xff5810 or white,.86-.25*math.cos(a))
        end
        b:quad(p(a,5),p(r,5),V(x,.655,z),V(x,.655,z),0x893119)
    end
end

local function tree(b,leaves,x,z,i)
    local h=4.7+.29*(i%5)
    b:box(x,1.55,z,.21,3.1,.22,0x694f41)
    b:box(x,.5,z,.23,1,.24,0xf5f0dc)
    local u=414*(i%2)
    local a=i*1.23
    for j=1,2 do
        face(leaves,x,2.38,z,h*.86*math.cos(a),h*.86*math.sin(a),h,u+2,2,u+411,376)
        a=a+math.pi/2
    end
end

local function schoolCar(b,atlas,x)
    local z=-13
    b:box(x,.58,z,1.78,.63,4.24,white)
    b:box(x,.63,z,1.80,.12,4.25,0xe04428)
    b:box(x,1.15,z-.1,1.54,.51,1.99,0x263b47)
    b:box(x,1.42,z-.1,1.59,.075,2.02,white)
    b:box(x,1.54,z,.56,.17,.27,yellow)
    face(atlas,x,1.46,z+.146,-.56,0,.16,786,739,1014,794)
    sheet(atlas,V(x+.77,1.4,z+.91),V(x-.77,1.4,z+.91),
        V(x-.87,.89,z+1.63),V(x+.87,.89,z+1.63),524,740,764,808)
    face(atlas,x,.26,z+2.134,-1.77,0,.63,523,817,766,895)
    for s=-1,1,2 do
        b:box(x+s*.73,.19,z+1.39,.24,.37,.56,ink)
        b:box(x+s*.73,.19,z-1.39,.24,.37,.56,ink)
        b:box(x+s*.94,.95,z+1.03,.19,.105,.13,white)
        b:box(x+s*.78,1.15,z-.21,.04,.51,.09,white)
    end
end

local function frontage(b,atlas,leaves)
    b:box(0,3,22.12,19,6,4.65,0xe8e2d1)
    face(atlas,0,0,19.76,19,0,6,2,2,1022,342)
    for _,y in ipairs({.08,3.28,5.95}) do b:box(0,y,19.66,19.35,.14,.53,0x4c6776) end
    for j=1,3 do b:box(0,j*.061,18.31+j*.26,4.6,.11,1.5,0xc4c3b8) end
    b:box(0,3.09,18.74,5.1,.29,2.1,0xf5ae23)
    b:box(0,2.92,18.74,5.04,.08,2.05,ink)
    b:box(0,5.14,19.25,7.2,1.36,.39,ink)
    face(atlas,0,4.46,19.04,7.2,0,1.36,3,651,509,750)
    for s=-1,1,2 do
        b:box(s*2.15,1.52,18.02,.19,2.97,.19,0xf9f3db)
        b:box(s*2.15,.35,18.02,.28,.7,.28,ink)
        local x=s*2.37
        b:box(x,1.02,11.62,.065,2.04,.065,0x96a3ab)
        b:box(x,.09,11.62,.29,.18,.29,0x545c63)
        local v=s<0 and 0 or 200
        face(leaves,x,1.504,11.55,.952,0,.952,829,v+2,1023,v+198)
        for j=1,3 do tree(b,leaves,s*(2.4+j*4.2),13.2,j+s) end
        tree(b,leaves,s*4.54,14.5,3+s)
        for j=1,3 do
            local cx=s*(1.55+4.3*j)
            face(atlas,cx,.02,12.65,4.3,0,.72,5,771,509,829)
            sheet(atlas,V(cx-2.15,.74,13.45),V(cx+2.15,.74,13.45),
                V(cx+2.15,.74,12.65),V(cx-2.15,.74,12.65),5,772,509,801)
        end
    end
end

local function shelter(b,atlas,s)
    local x=s*14.34
    b:box(x,2.64,4.8,3.5,.18,8.7,0x307aac)
    b:box(x,2.51,4.8,3.44,.11,8.58,0xf3efe2)
    face(atlas,x+s*1.43,.12,4.8,0,8.35,2.35,3,853,500,1011)
    for j=0,3 do
        local z=.62+j*2.78
        for side=-1,1,2 do b:box(x+side*1.44,1.27,z,.092,2.54,.092,0x627783) end
        if j<3 then
            b:box(x,.46,z+1.4,.53,.094,2.41,0xdea457)
            b:box(x+s*.24,.72,z+1.4,.092,.43,2.41,0xdda454)
            for leg=0,1 do b:box(x,.22,z+.5+leg*1.78,.43,.44,.09,ink) end
        end
    end
    local u=s==1 and 522 or 776
    face(atlas,x-s*1.78,2.07,4.8,0,-s*3.6,.97,u,650,u+242,717)
    face(atlas,x-s*1.48,1.19,10.95,0,-s*2.65,.76,787,812,1012,880)
    for j=-1,1,2 do b:box(x-s*1.51,.92,10.95+j,.065,1.85,.065,ink) end
end

function Yard.build(scene)
    local world=Mesh.node(scene,"Training ground")
    local ground=Mesh.panel(world,0,0,0,40,40,cache:GetResource("Texture2D","image/training-ground.jpg"),false,7,1)
    ground.rotation=Quaternion(90,0,0)
    local b=Mesh.batch(Mesh.node(world,"Paint and cones"))
    for _,l in ipairs(Practice.lines) do stripe(b,l[1],-l[2],l[3],l[4],yellow,.012) end
    for s=-1,1,2 do
        for j=1,5 do stripe(b,s*(1.35+2.7*j),-2.75,.1,5.5,white,.009) end
        stripe(b,s*8.1,-5.5,13.48,.08,white,.009)
        stripe(b,s*6.65,5.25,.13,10.4,white,.009)
        stripe(b,s*1.31,9.25,.092,2.4,white,.021)
        cone(b,s*1.62,-.25)
        cone(b,s*1.62,-5.85)
        cone(b,s*1.1,10.85)
        for j=0,4 do cone(b,s*(2+j*2.6),11.2) end
    end
    for j=-14,14 do
        for _,z in ipairs({-7.4,12.35}) do
            b:box(1.28*j,.145,z,1.276,.29,.31,j%2==0 and yellow or ink)
        end
        stripe(b,j*1.4,9.7,.7,.085,white,.014)
    end
    b:finish()

    local facade=Mesh.material("DiffUnlit",cache:GetResource("Texture2D","image/yard.jpg"))
    local canopy=Mesh.material("DiffUnlitAlpha",cache:GetResource("Texture2D","image/leaves.png"))
    -- Keep the two small atlas batches shared across the perimeter. Only
    -- the dense parking geometry benefits from separate frustum culling.
    local solid,atlas,leaves=Mesh.batch(world),Mesh.batch(world),Mesh.batch(world)
    local parking=Mesh.batch(Mesh.node(world,"Parked cars"))
    atlas.height,leaves.height=1024,512
    frontage(solid,atlas,leaves)
    for s=-1,1,2 do
        face(atlas,0,0,19.97*s,40*s,0,11.2,4,355,1020,637)
        face(atlas,19.97*s,0,0,0,-40*s,11.2,4,355,1020,637)
        for j=0,4 do schoolCar(parking,atlas,s*(5.2+j*3.2)) end
        for j=1,3 do tree(parking,leaves,s*(j*5-2),-8.7,j) end
        for j=-3,3 do tree(solid,leaves,s*17,j*5,j) end
        shelter(solid,atlas,s)
    end
    parking:finish()
    solid:finish()
    atlas:finishWith(facade)
    leaves:finishWith(canopy)
end
return Yard
