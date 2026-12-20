local Mesh=require("student/Mesh")
local Practice=require("student/Practice")
local yard={}
local yellow,white,ink=0xffcd30,0xfff7e7,0x293645

local function sign(parent,x,y,z,size,str,color)
    local text=Mesh.node(parent,"Sign",x,y,z):CreateComponent("Text3D")
    text:SetFont(cache:GetResource("Font","Fonts/MiSans-Regular.ttf"),size)
    text:SetAlignment(HA_CENTER,VA_CENTER)
    text:SetText(str)
    text:SetColor(Mesh.rgb(color))
end
local function trafficCone(b,x,z)
    b:box(x,.032,z,.45,.06,.45,ink)
    for i=0,4 do
        b:cone(x,.062+i*.118,z,.17-i*.028,.142-i*.028,.119,i%2==0 and 0xff5b18 or white)
    end
end
local function tree(b,x,z,i)
    b:cone(x,.015,z,1.32,1.32,.005,0x697975)
    b:cone(x,0,z,.17,.11,2.75,0x805f4c)
    b:cone(x,0,z,.18,.155,1.05,white)
    local y=2.95+.21*(i%4)
    b:oval(x,y,z,1.68,1.58,1.48,i%2==0 and 0x338763 or 0x48995c,8)
    b:oval(x-.48,y+.8,z-.21,1.28,1.16,1.25,i%2==0 and 0x82bf4b or 0x92c94c,8)
    b:oval(x+.73,y+.26,z-.42,.98,.95,1.1,0x56a94d,7)
end
local function schoolCar(b,x,z)
    b:box(x,.03,z,2.02,.02,4.35,0x626970)
    b:box(x,.61,z,1.78,.68,4.26,white)
    b:box(x,.62,z,1.8,.13,4.28,0xde4330)
    b:box(x,1.12,z,1.58,.57,2.34,0x354b5a)
    b:box(x,1.42,z,1.64,.09,2.43,white)
    b:box(x,1.555,z,.51,.19,.35,yellow)
    b:box(x,.55,z-2.15,.48,.18,.025,yellow)
    for s=-1,1,2 do
        b:box(x+s*.68,.79,z-2.15,.33,.15,.025,0xe94332)
        for t=-1,1,2 do
            b:oval(x+s*.84,.32,z+1.36*t,.125,.335,.335,ink,8)
        end
    end
end

function yard.build(scene)
    local world=Mesh.node(scene,"Training ground")
    local b=Mesh.batch(world)
    b:box(0,-.11,0,140,.22,140,0x93989a)
    for _,l in ipairs(Practice.lines) do b:box(l[1],.006,-l[2],l[3],.012,l[4],yellow) end
    for s=-1,1,2 do
        for j=1,5 do b:box(s*(1.35+2.7*j),.004,-2.75,.1,.009,5.5,white) end
        b:box(s*8.1,.004,-5.5,13.48,.009,.08,white)
        b:box(s*6.65,.004,5.25,.13,.009,10.4,white)
        trafficCone(b,s*1.62,-.25)
        trafficCone(b,s*1.62,-5.85)
        for j=0,4 do
            trafficCone(b,s*(2+j*2.6),11.2)
            schoolCar(b,s*(5.2+j*3.2),-13)
        end
        for j=-3,3 do
            tree(b,s*17,j*5,j)
            b:box(s*20,1.1,j*5,.3,2.2,5,0xc2dbdb)
            b:box(s*20,2.28,j*5,.42,.16,5,0x637b8c)
        end
        for j=1,3 do
            tree(b,s*(2.4+j*4.2),13.2,j)
            tree(b,s*(j*5-2),-8.7,j)
        end
    end
    for j=-14,14 do
        for _,z in ipairs({-7.4,12.35}) do b:box(1.28*j,.145,z,1.28,.29,.31,j%2==0 and yellow or ink) end
        b:box(j*1.4,.008,9.7,.7,.012,.085,white)
    end
    for j=-4,4 do
        local h=10+(j%3)*2
        for s=-1,1,2 do
            b:box(j*8,h*.5,s*33,7.7,h,5,0xc1d5dc)
            for i=1,h/2 do b:box(j*8,2*i-.7,s*33,7.72,.72,5.1,0x93b2c3) end
        end
    end
    tree(b,-4.52,14.57,2)
    tree(b,4.57,14.48,3)
    for s=-1,1,2 do
        b:box(s*1.31,.012,9.25,.092,.018,2.4,white)
        trafficCone(b,s*1.1,10.85)
    end
    b:finish()
    local building=Mesh.node(world,"School",0,0,3.2)
    b=Mesh.batch(building)
    b:box(0,3,19,19,6,4.65,0xf1eedc)
    for j=-5,5 do
        for f=0,1 do
            local x,y=j*1.62,1.45+f*2.85
            b:box(x,y,16.58,1.29,1.95,.18,0x44788b)
            b:box(x,y,16.465,.052,1.94,.08,white)
            b:box(x,y+.42,16.465,1.31,.06,.08,white)
            b:box(x,y-1,16.45,1.44,.12,.35,0xd0ddd8)
        end
    end
    for i=0,2 do b:box(0,2.95*i+.06,18.6,19.5,.18,4.85,0x528998) end
    b:box(0,1.35,16.09,2.16,2.7,.18,0x2c4758)
    b:box(0,2.85,15.9,3.7,.2,1.57,0xf7b624)
    for j=-1,2 do b:box(j*1.48-.74,5.49,16.12,1.37,1.4,.15,white) end
    for j,str in ipairs({"向","阳","驾","校"}) do sign(building,(j-2.5)*1.48,5.49,16,118,str,0xe03929) end
    b:finish()
    b=Mesh.batch(Mesh.node(world,"Road signs"))
    for s=-1,1,2 do
        local x=s*2.37
        b:box(x,1.02,11.62,.065,2.04,.065,0x647480)
        b:oval(x,1.98,11.62,.445,.445,.055,0xe53d32,20)
        b:oval(x,1.98,11.565,.36,.36,.033,white,20)
        sign(world,x,1.98,11.51,42,s==-1 and "10" or "停",ink)
    end
    b:finish()
end
return yard
