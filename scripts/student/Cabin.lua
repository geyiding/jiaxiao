local Mesh=require("student/Mesh")
local Riders=require("student/Riders")
local Cabin={
    screen=Vector3(.123,.967,1.99),screenWidth=.316,screenHeight=.158,
}
local black,leather,trim,linen=0x11171d,0x303941,0xbac5ca,0xdad5c6
local white,gold=0xfff9e9,0xffc02c
local function interior(car)
    local b=Mesh.batch(Mesh.node(car,"Cabin"),3)
    b.smooth=true
    b:box(0,.32,1.22,1.69,.13,2.67,black)
    b:box(0,1.666,1.02,1.79,.087,2.11,linen)
    b:box(0,1.584,1.925,1.68,.104,.155,0xb8b5aa)
    for s=-1,1,2 do b:box(s*.38,1.545,1.85,.57,.062,.18,linen) end
    b:box(0,.695,.28,1.62,.52,.38,leather)
    b:box(0,.95,.19,1.5,.07,.28,black)
    for s=-1,1,2 do
        b:box(s*.839,.637,1.22,.068,.58,2.54,leather)
        b:box(s*.835,.909,1.21,.071,.065,2.53,black)
        b:box(s*.811,.793,1.27,.03,.022,1.97,trim)
        b:box(s*.824,1.255,2.175,.063,.70,.117,black,0,-.586)
        b:box(s*.794,1.262,2.136,.05,.66,.093,linen,0,-.586)
        b:box(s*.818,1.275,.945,.072,.75,.131,linen)
        b:box(s*.79,1.26,.12,.134,.73,.27,linen,0,.35)
        b:fascia(s*.394,.835,.96,.544,.572,.16,.083,leather)
        b:oval(s*.394,.584,1.396,.29,.088,.355,leather,20)
        for k=-1,1,2 do
            b:oval(s*.394+k*.205,.85,1.12,.076,.294,.101,black,16)
            b:cone(s*.394+k*.066,1.081,1.041,.009,.009,.15,trim)
        end
        b:oval(s*.394,1.237,1.041,.137,.117,.091,leather,22)
        b:fascia(s*.335,1.078,.098,.27,.23,.151,.05,black)
        b:box(s*.795,.754,1.52,.064,.064,.6,black)
        b:box(s*.79,.842,1.68,.036,.066,.211,black)
        b:box(s*.766,.838,1.68,.017,.021,.148,trim)
        b:box(s*.768,.85,1.749,.019,.041,.018,trim)
        b:box(s*.793,.867,1.34,.012,.003,.905,0xb09e85)
        b:box(s*.824,.941,2.164,.089,.061,.102,black)
        b:box(s*.807,1.065,.949,.066,.264,.056,black)
        b:box(s*.943,.961,2.17,.24,.037,.058,black,s*.25)
        b:box(s*.894,.936,2.145,.105,.07,.13,black)
    end
    local profile={{.52,2.15,.46},{.753,2.019,.57},{.802,2.018,.72},{.839,2.028,.81},
        {.857,2.036,.86},{.89,2.05,1.03},{.924,2.082,1.15},{.941,2.143,1.27},
        {.948,2.266,1.25},{.942,2.53,.98}}
    b:surface(#profile-1,32,function(v,u)
        local p=profile[1+math.floor(v*(#profile-1)+.5)]
        local x=(u-.5)*1.69
        return Vector3(x,p[1]-.039*x*x,p[2]+.14*x*x),Mesh.rgb(leather,p[3]*(1-.22*x*x))
    end)
    for i=-60,60 do
        local x=i*.0137
        b:box(x,.908-.039*x*x,2.064+.14*x*x,.008,.0013,.002,0xb89d79)
    end
    for s=-1,1,2 do
        local x=s==1 and .493 or -.729
        local w=s==1 and .455 or .135
        b:fascia(x,.836,2.014,w+.012,.082,.075,.014,trim)
        b:fascia(x,.836,2.008,w,.072,.018,.012,black)
        for i=-2,2 do b:box(x,.836+i*.012,2.004,w-.016,.004,.009,0x47515b) end
        b:box(x,.837,1.999,.05,.009,.01,trim)
    end
    b:box(0,.592,1.745,.245,.349,.64,black)
    b:box(0,.716,1.66,.165,.125,.26,trim)
    b:cone(0,.766,1.659,.018,.018,.112,black)
    b:oval(0,.881,1.659,.041,.037,.054,black)
    b:box(0,.837,2.941,1.676,.074,1.015,white)
    b:box(0,.841,2.365,1.66,.116,.325,leather)
    for s=-1,1,2 do
        b:box(-.391+s*.397,.967,2.39,.615,.016,.024,black,.042*s)
        b:box(-.387+s*.397,.952,2.351,.42,.014,.022,black,-.061*s)
    end
    b:fascia(.05,.76,1.965,.361,.162,.108,.034,black)
    for i=1,3 do b:box(.05,.779+.014*i,1.961,.312,.006,.009,leather) end
    for i=-1,1 do
        b:ring(.05+.109*i,.731,1.952,.029,.004,trim,24)
        b:box(.05+.109*i,.747,1.949,.004,.011,.005,white)
    end
    b:fascia(.478,.748,2.004,.241,.059,.08,.009,gold)
    local plate=Mesh.node(car,"Driving school plate",.478,.748,2):CreateComponent("Text3D")
    plate:SetFont(cache:GetResource("Font","Fonts/MiSans-Regular.ttf"),32)
    plate:SetAlignment(HA_CENTER,VA_CENTER)
    plate:SetColor(Mesh.rgb(black))
    plate:SetText("教 练 车  02")
    plate.node:SetScale(.116)
    b:finish()

    local body=Mesh.batch(Mesh.node(car,"Flanks"),4)
    for s=-1,1,2 do
        body:box(s*.816,.586,.795,.109,.704,3.42,white)
        body:box(s*.873,.529,.795,.009,.117,3.42,0xd63b28)
        body:box(s*.853,.935,.805,.054,.058,3.26,black)
        body:box(s*.846,1.186,.947,.045,.55,.09,black)
        for _,z in ipairs({.12,1.19}) do body:box(s*.882,.791,z,.034,.035,.182,trim) end
        body:oval(s*.83,.296,0,.073,.316,.316,black)
    end
    body:finish()
end

function Cabin.display(car,feed)
    local p=Cabin.screen
    local n=Mesh.node(car,"Parking monitor",p.x,p.y,p.z)
    n.rotation=Quaternion(19,23,0)
    local b=Mesh.batch(n,1)
    b:fascia(0,0,.004,.353,.197,.038,.017,0x647482)
    b:fascia(0,0,.001,.348,.191,.02,.015,0x090d11)
    b:box(0,-.087,-.001,.034,.002,.001,trim)
    b:finish()
    Mesh.panel(n,0,0,0,Cabin.screenWidth,Cabin.screenHeight,feed,true,1)
    return n
end

local function cluster(car)
    local dashboard=Mesh.node(car,"Instruments",-.38,.985,2.15)
    local gauges=Mesh.batch(dashboard,1)
    gauges:fascia(0,0,-.101,.493,.196,.183,.088,leather)
    gauges:fascia(0,0,-.105,.473,.179,.035,.082,black)
    local needles={}
    for s=-1,1,2 do
        gauges:ring(.123*s,0,-.106,.071,.0035,trim,40)
        for i=0,32 do
            local a=(i/32*1.48-.74)*math.pi
            gauges:box(s*.123+math.sin(a)*.059,math.cos(a)*.059,-.11,.002,
                i%4==0 and .015 or .007,.002,i>26 and 0xf04d33 or white,-a)
        end
        local n=Mesh.node(dashboard,"Needle",s*.123,0,-.115)
        local needle=Mesh.batch(n,1)
        needle:box(0,.026,0,.003,.055,.003,0xff563b)
        needle:oval(0,0,-.003,.006,.006,.003,white,6)
        needle:finish()
        needles[s]=n
    end
    gauges:box(0,0,-.105,.084,.075,.008,0x18505c)
    gauges:finish()
    local gear=Mesh.node(dashboard,"Gear",0,0,-.112):CreateComponent("Text3D")
    gear:SetFont(cache:GetResource("Font","Fonts/MiSans-Regular.ttf"),48)
    gear:SetAlignment(HA_CENTER,VA_CENTER)
    gear:SetColor(Mesh.rgb(0xa4fff2))
    gear.node:SetScale(.135)
    return needles,gear
end

local function wheel(car)
    local column=Mesh.node(car,"Column",-.38,.912,1.927)
    column.rotation=Quaternion(21,0,0)
    local rim=Mesh.node(column,"Wheel")
    local b=Mesh.batch(rim,1)
    b.smooth=true
    b:ring(0,0,0,.19,.023,0x222931,88)
    b:ring(0,0,-.012,.172,.002,0x8d999d,56)
    for i=1,48 do
        local a=i*math.pi/24
        b:box(math.sin(a)*.177,math.cos(a)*.177,-.019,.008,.0013,.001,0xd5b382,-a)
    end
    for s=-1,1,2 do
        b:box(s*.123,-.012,0,.144,.059,.031,black,s*.19)
        b:box(s*.129,-.036,-.019,.103,.007,.008,trim,s*.18)
        b:box(s*.048,-.119,0,.03,.129,.023,trim,s*.196)
        b:box(s*.048,-.119,-.005,.022,.128,.024,black,s*.196)
        for i=1,3 do b:box(s*(.095+i*.015),-.011,-.021,.011,.017,.005,leather) end
    end
    b:oval(0,-.013,-.021,.106,.084,.044,leather,32)
    b:ring(0,0,-.063,.032,.003,trim,30)
    for s=-1,1,2 do b:box(s*.01,0,-.068,.006,.033,.003,trim,s*.62) end
    b:box(0,.19,-.021,.014,.041,.006,gold)
    b:finish()
    local hands={}
    for s=-1,1,2 do
        local n=Mesh.node(column,"Hand")
        local hand=Mesh.batch(n,1)
        hand.smooth=true
        local palm=n:CreateComponent("StaticModel")
        palm.model=cache:GetResource("Model","model/riders/"..(s==1 and "right" or "left")..".mdl")
        local mat=Material()
        mat:SetTechnique(0,cache:GetResource("Technique","Techniques/Diff.xml"))
        mat:SetCullMode(CULL_NONE)
        mat:SetTexture(TU_DIFFUSE,cache:GetResource("Texture2D","model/riders/driver.jpg"))
        palm:SetMaterial(mat)
        palm.viewMask=1
        hand:surface(10,24,function(v,u)
            local a=math.pi*2*u
            local r=.046+.028*v+.002*math.sin(v*24)
            return Vector3(s*(.132+.087*v)+r*math.cos(a),-.049-.351*v,-.095-.166*v+r*math.sin(a)),
                Mesh.rgb(0x304a55,.83+.19*math.cos(a+.5)+.038*math.sin(24*v))
        end)
        hand:oval(s*.132,-.06,-.095,.049,.032,.048,0x1e303a,18)
        hand:finish()
        hands[s]=n
    end
    return rim,hands
end

function Cabin.create(car)
    interior(car)
    local rim,hands=wheel(car)
    local needles,gear=cluster(car)
    local riders=Riders.create(car)
    local lastGear
    return function(g,mode)
        rim.rotation=Quaternion(0,0,-g.steer*504)
        for s=-1,1,2 do
            hands[s].rotation=Quaternion(0,0,s*12-g.steer*15)
            needles[s].rotation=Quaternion(0,0,130-math.abs(g.speed)*(s==1 and 58 or 80))
        end
        if lastGear~=g.gear then
            gear:SetText(g.gear<0 and "R" or "D")
            lastGear=g.gear
        end
        riders(g,mode)
    end
end

return Cabin
