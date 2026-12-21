local Mesh=require("student/Mesh")
local Cabin={
    screen=Vector3(0,.928,1.862),screenWidth=.414,
    coach=Vector3(.415,.93,1.652),
}
local black,leather,trim,linen=0x15212c,0x354755,0xa6bdc4,0xdad5c6
local white,gold=0xfff9e9,0xffc02c
local function interior(car)
    local b=Mesh.batch(Mesh.node(car,"Cabin"),3)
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
        b:box(s*.815,1.255,2.175,.111,.88,.117,black,0,-.586)
        b:box(s*.81,1.262,2.136,.096,.85,.093,linen,0,-.586)
        b:box(s*.818,1.275,.945,.072,.75,.131,linen)
        b:box(s*.79,1.26,.12,.134,.73,.27,linen,0,.35)
        b:box(s*.394,.775,1.119,.585,.707,.166,leather,0,-.16)
        b:box(s*.394,.572,1.418,.59,.15,.59,leather)
        b:box(s*.457,1.157,1.044,.254,.184,.145,black)
        b:box(s*.457,1.168,1.021,.24,.152,.117,leather)
        b:box(s*.39,1.005,.235,.278,.201,.126,black)
    end
    b:box(0,.754,2.286,1.69,.38,.637,leather)
    b:box(0,.898,2.12,1.68,.107,.37,0x445764)
    b:box(0,.809,1.956,1.67,.014,.032,trim)
    b:box(0,.592,1.745,.245,.349,.64,black)
    b:box(0,.716,1.66,.165,.125,.26,trim)
    b:cone(0,.766,1.659,.018,.018,.112,black)
    b:oval(0,.881,1.659,.041,.037,.054,black)
    b:box(0,.87,2.788,1.69,.074,1.3,white)
    for s=-1,1,2 do
        b:box(-.391+s*.397,.967,2.39,.615,.016,.024,black,.042*s)
        b:box(-.387+s*.397,.952,2.351,.42,.014,.022,black,-.061*s)
        b:box(s*.106,.909,1.929,.18,.086,.04,black)
        for i=1,4 do b:box(s*.106,.87+i*.016,1.902,.161,.006,.009,leather) end
    end
    local screen=Cabin.screen
    b:box(0,screen.y,screen.z+.022,Cabin.screenWidth+.019,.257,.035,black,0,-.192)
    b:box(0,.745,1.91,.331,.174,.07,leather)
    for i=1,3 do b:box(0,.726+.014*i,1.872,.296,.006,.009,black) end
    b:box(.478,.847,1.929,.276,.077,.013,gold)
    local plate=Mesh.node(car,"Driving school plate",.478,.85,1.918):CreateComponent("Text3D")
    plate:SetFont(cache:GetResource("Font","Fonts/MiSans-Regular.ttf"),32)
    plate:SetAlignment(HA_CENTER,VA_CENTER)
    plate:SetColor(Mesh.rgb(black))
    plate:SetText("教 练 车  02")
    plate.node:SetScale(.139)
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

local function cluster(car)
    local dashboard=Mesh.node(car,"Instruments",-.38,.985,2.15)
    local gauges=Mesh.batch(dashboard,1)
    gauges:box(0,0,0,.532,.178,.165,black)
    gauges:box(0,0,-.09,.484,.154,.02,0x0d1924)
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
    b:ring(0,0,0,.19,.023,0x283842,64)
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
    b:oval(0,-.013,-.021,.118,.087,.044,leather,24)
    b:ring(0,0,-.063,.032,.003,trim,30)
    for s=-1,1,2 do b:box(s*.01,0,-.068,.006,.033,.003,trim,s*.62) end
    b:box(0,.19,-.021,.014,.041,.006,gold)
    b:finish()
    local hands={}
    for s=-1,1,2 do
        local n=Mesh.node(column,"Hand")
        local hand=Mesh.batch(n,1)
        local skin=0xffbd8b
        hand:oval(s*.19,0,-.024,.043,.051,.034,skin,12)
        hand:oval(s*.163,.018,-.044,.017,.036,.014,skin)
        hand:oval(s*.151,.043,-.041,.018,.012,.011,skin)
        for i=0,3 do hand:oval(s*.211,.032-.021*i,0,.023,.012,.031,skin) end
        hand:oval(s*.216,-.063,-.062,.041,.086,.05,skin)
        hand:oval(s*.245,-.205,-.131,.073,.18,.093,0x186467)
        hand:oval(s*.23,-.115,-.096,.056,.043,.067,0x13484f)
        hand:finish()
        hands[s]=n
    end
    return rim,hands
end

local function passenger(car,x,y,z,w,face,panic,angle,col,mask)
    local person=Mesh.node(car,face,x,y,z)
    person.rotation=Quaternion(0,angle,0)
    local b=Mesh.batch(person,mask)
    b:oval(0,-.221,.046,w*.48,.18,.131,col,12)
    b:box(-.011,-.216,-.084,.035,.296,.018,black,.65)
    b:finish()
    local normal=cache:GetResource("Texture2D","image/"..face..".png")
    local scared=cache:GetResource("Texture2D","image/"..panic..".png")
    local head,mat=Mesh.panel(person,0,0,-.069,w,w,normal,false,mask)
    return {node=person,head=head,mat=mat,normal=normal,scared=scared}
end

function Cabin.create(car)
    interior(car)
    local rim,hands=wheel(car)
    local needles,gear=cluster(car)
    local people={
        passenger(car,.41,1.234,1.398,.451,"students/grandpa_normal","students/grandpa_panic",79,0x9b6448,1),
        passenger(car,-.285,1.212,.47,.342,"auntie/face_happy","auntie/face_panic",180,0xd43f41,3),
        passenger(car,.275,1.209,.475,.341,"students/nerd_normal","students/nerd_panic",180,0x39608c,3),
    }
    local lastGear,lastPanic
    return function(g)
        rim.rotation=Quaternion(0,0,-g.steer*504)
        for s=-1,1,2 do
            hands[s].rotation=Quaternion(0,0,s*18-g.steer*26)
            needles[s].rotation=Quaternion(0,0,130-math.abs(g.speed)*(s==1 and 58 or 80))
        end
        if lastGear~=g.gear then
            gear:SetText(g.gear<0 and "R" or "D")
            lastGear=g.gear
        end
        local panic=g.alert>0 or not not g.info.hit
        for i,p in ipairs(people) do
            if panic~=lastPanic then p.mat:SetTexture(TU_DIFFUSE,panic and p.scared or p.normal) end
            local t=g.time*(panic and 21 or 2)+i
            p.head.position=Vector3(0,math.sin(t)*(panic and .017 or .004),-.069)
            p.head.rotation=Quaternion(0,0,math.cos(t)*(panic and 5 or 1.3)-g.steer*5)
        end
        lastPanic=panic
    end
end

return Cabin
