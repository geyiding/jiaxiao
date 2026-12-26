local Mesh=require("student/Mesh")
local Riders=require("student/Riders")
local Cabin={
    screen=Vector3(.123,.967,1.99),screenWidth=.316,screenHeight=.158,
}
local black,leather,trim,linen=0x0b1221,0x233045,0xc5d7e0,0x434d61
local white,gold=0xfff9e9,0xffc02c
-- A continuous rolled edge around the windscreen, with warm bounce from
-- the street on the glass side and a cool shadow on the cabin side.
local function pillars(b,s)
    local samples={
        {.817,2.22,0x0c1524},{.804,2.19,0x131e2d},{.79,2.143,0x344358},
        {.774,2.13,0x485269},{.772,2.117,0x56647b},{.783,2.095,0x8996a7},
        {.799,2.071,0x9b9d9b},{.812,2.05,0xe9cb98},{.825,2.04,0x343b4a},
    }
    b:surface(9,#samples-1,function(v,u)
        local row=samples[1+math.floor(u*(#samples-1)+.5)]
        local y=.92+v*.704
        local k=.68+.33*math.sin(math.pi*v)+.1*v
        return Vector3(s*row[1],y,row[2]-(y-1.255)*.66),Mesh.rgb(row[3],k)
    end)
    b:box(s*.834,1.26,2.173,.025,.827,.06,0x121924,0,-.586)
end

local function cockpit(b)
    b:surface(10,28,function(v,u)
        local x=(u-.5)*1.8
        return Vector3(x,1.602-.035*v-.027*x*x,1.8+.29*v),Mesh.rgb(0x3b4554,.45+.58*v-.18*x*x)
    end)
    for s=-1,1,2 do
        pillars(b,s)
        b:fascia(s*.397,1.58,1.826,.656,.092,.11,.034,0x151c2a)
        b:fascia(s*.397,1.587,1.816,.639,.082,.022,.032,0x434f61)
        b:box(s*.397,1.56,1.814,.53,.003,.002,0x687286)
        b:box(s*.397,1.553,1.81,.12,.014,.01,0x273242)
    end
    -- Sunlit brow and a narrow bronze inlay flowing down into the air vents.
    b:surface(6,48,function(v,u)
        local x=(u-.5)*1.66
        local bright=.65+.37*math.sin(v*math.pi)+.21*(1-x)
        return Vector3(x,.858+v*.025-.039*x*x,2.023+.14*x*x+.006*v),
            Mesh.rgb(0xd8984b,bright)
    end)
    b:surface(5,32,function(v,u)
        local x=(u-.5)*1.54
        return Vector3(x,.948+.016*math.sin(v*math.pi)-.039*x*x,2.138+.283*v+.14*x*x),
            Mesh.rgb(0x3c4c5d,.64+.74*math.sin(math.pi*v)+.12*math.cos(9*x))
    end)
    for j=1,3 do
        b:box(-.368,.949+j*.002,2.228+.032*j,.59,.013,.012,0x0e1827)
    end
end

local function interior(car)
    local b=Mesh.batch(Mesh.node(car,"Cabin"),3)
    b.smooth=true
    b:box(0,.32,1.22,1.69,.13,2.67,black)
    b:box(0,1.666,1.02,1.79,.087,2.11,linen)
    cockpit(b)
    b:box(0,.695,.28,1.62,.52,.38,leather)
    b:box(0,.95,.19,1.5,.07,.28,black)
    for s=-1,1,2 do
        b:box(s*.839,.637,1.22,.068,.58,2.54,leather)
        b:box(s*.835,.909,1.21,.071,.065,2.53,black)
        b:box(s*.811,.793,1.27,.03,.022,1.97,trim)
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
    b:surface(5,24,function(v,u)
        local x=(u-.5)*1.676
        return Vector3(x,.875-.065*x*x-.045*v,2.43+v*1.024),
            Mesh.rgb(0xffd458,.65+.39*v+.04*math.cos(14*x))
    end)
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
    gauges:surface(8,32,function(v,u)
        local a=(.079+.842*u)*math.pi
        local k=.59+.53*math.sin(v*math.pi)+.21*math.sin(a)
        return Vector3(.261*math.cos(a),.01+(.099+.019*math.sin(v*math.pi))*math.sin(a),-.104+v*.211),Mesh.rgb(0x33435b,k)
    end)
    gauges:fascia(0,0,-.101,.493,.196,.183,.088,leather)
    gauges:fascia(0,0,-.105,.473,.179,.035,.082,black)
    local needles={}
    for s=-1,1,2 do
        gauges:ring(.123*s,0,-.106,.071,.0035,trim,40)
        gauges:ring(.123*s,0,-.108,.065,.0017,0x2f90ad,36)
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
    Cabin.horn=column.position+column.rotation*Vector3(0,0,-.07)
    local rim=Mesh.node(column,"Wheel")
    local b=Mesh.batch(rim,1)
    b.smooth=true
    b:surface(84,16,function(u,v)
        local a,t=2*math.pi*u,2*math.pi*v
        local grip=.022+.005*(math.abs(math.sin(a))^8)
        local radius=.191+grip*math.cos(t)
        local light=.82+.51*math.cos(a+.6)*math.cos(t)-.25*math.sin(t)
        local sheen=math.max(0,math.cos(t+1.1))^8
        return Vector3(radius*math.sin(a),radius*math.cos(a),grip*math.sin(t)),
            Mesh.rgb(0x26334a,light+.56*sheen)
    end)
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
    b:ring(0,0,-.059,.057,.003,trim,32)
    b:ring(0,0,-.062,.049,.002,0xdb9238,40)
    b:box(0,.19,-.022,.015,.04,.006,gold)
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
                Mesh.rgb(v<.12 and 0x172738 or 0x215271,.78+.34*math.cos(a+.5)+.055*math.sin(24*v))
        end)
        hand:oval(s*.132,-.064,-.095,.051,.028,.052,0x11213b,18)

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
            needles[s].rotation=Quaternion(0,0,130-math.abs(g.speed)*(g.road and (s==1 and 9 or 13) or (s==1 and 58 or 80)))
        end
        if lastGear~=g.gear then
            gear:SetText(g.gear<0 and "R" or "D")
            lastGear=g.gear
        end
        riders(g,mode)
    end
end

return Cabin
