local Mesh=require("student/Mesh")
local Road=require("student/Road")
local City={}
local V=Vector3
local white,dark,steel=0xfff9e7,0x1b2836,0x526473
local function sign(parent,x,y,z,words,scale,yaw,col)
    local n=Mesh.node(parent,"Street sign",x,y,z)
    n.rotation=Quaternion(0,yaw or 0,0)
    local text=n:CreateComponent("Text3D")
    text:SetFont(cache:GetResource("Font","Fonts/MiSans-Regular.ttf"),48)
    text:SetAlignment(HA_CENTER,VA_CENTER)
    text:SetColor(Mesh.rgb(col or white))
    text:SetText(words)
    n:SetScale(scale)
    return n
end
local function paint(b,x,z,w,d,color,h)
    h=h or .014
    b:quad(V(x-w/2,h,z-d/2),V(x+w/2,h,z-d/2),V(x+w/2,h,z+d/2),V(x-w/2,h,z+d/2),color)
end
local function zebra(b,d)
    for j=-6,6 do paint(b,j*.81,d,.43,3.25,white,.023) end
end
local sin,cos,pi,abs=math.sin,math.cos,math.pi,math.abs
local facadeColors={0xffb551,0xc84329,0x3268ac,0x24995e,0xff833c,0xa868ad,0x0fada1,0xbd5726,0x2875b0}
local wallColors={0xf7db98,0xf5dac0,0xbcd7ed,0xe8ecbd,0xffb587,0xf8c4d3,0x9bdbca,0xf2d095,0xffdf9c}
local windows={5,118,352,451,698,789}
local shops={"烘焙","面馆","书店","药房","鲜果","花店","便利店","咖啡","车行"}
-- One material for the nine shop fronts. The upper-floor strips and return
-- walls use windows from the same tile, so corners have real depth.
local function facadeFace(batch,x,y,z,dx,dz,h,tile,upper)
    local g=batch.geom
    local row=math.floor((tile-1)/3)
    local u=((tile-1)%3)*512
    local top=upper and windows[2*row+1] or ({4,347,691})[row+1]
    local bottom=upper and windows[2*row+2] or ({338,680,1022})[row+1]
    local function pt(a,b)
        g:DefineVertex(V(x+dx*(a-.5),y+h*(1-b),z+dz*(a-.5)))
        g:DefineTexCoord(Vector2((u+5+a*502)/1536,(b==0 and top or bottom)/1024))
    end
    pt(0,0) pt(1,0) pt(1,1) pt(1,1) pt(0,1) pt(0,0)
end

local function crown(b,x,y,z,r,h,tint,segments)
    b:surface(5,segments or 8,function(v,u)
        local a,t=u*2*pi,(v-.5)*pi
        local dx,dy,dz=cos(a)*cos(t),sin(t),sin(a)*cos(t)
        local sun=math.max(0,dy*.8-dx*.45-dz*.39)
        local k=.64+.31*dy+.36*sun+.06*cos(5*a+2*t)
        local p=1+.05*sin(3*a+2*t)
        return V(x+r*dx*p,y+h*dy,z+r*dz*p),Mesh.rgb(tint,k)
    end)
end

local function tree(b,x,z,i)
    local y=4.05+i%3*.38
    local hue=({0x85cc24,0x42ba44,0xb2d433,0x30b961})[i%4+1]
    b:box(x,.255,z,1.34,.19,1.34,0xb8a898)
    b:box(x,.36,z,1.17,.04,1.17,0x674730)
    b:cone(x,.37,z,.22,.104,y-.82,0x916344,8)
    b:cone(x,.37,z,.226,.196,.83,0xffecd1,8)
    for side=-1,1,2 do
        b:box(x+side*.36,2.74,z,.14,1.52,.15,0x885338,-side*.57)
    end
    crown(b,x,y-.15,z,1.72,1.55,0x439b57)
    crown(b,x-.98,y+.05,z+.36,1.26,1.17,hue)
    crown(b,x+.95,y+.25,z-.12,1.29,1.25,hue)
    crown(b,x+.12,y+.36,z-1.03,1.25,1.16,hue)
    crown(b,x-.18,y+1.18,z+.05,1.54,1.47,hue)
end

local function street(root,j,facade)
    local n=Mesh.node(root,"Shop row")
    local b,a=Mesh.batch(n),Mesh.batch(n)
    for s=-1,1,2 do
        local i=j+(s+1)*2
        local tile=1+((i*5+math.floor((i-1)/9)*3)%9)
        local tint=facadeColors[tile]
        local front=9.7+(i%3)*.46
        local levels=i%3
        local high=7.7+levels*2.91
        b:box(s*8.3,.08,0,5.7,.18,12,0xf6dcaf)
        b:box(s*5.57,.108,0,.25,.222,12,0xffefca)
        b:box(s*5.96,.18,0,.44,.035,12,0xe8ae66)
        for k=-5,5,2 do
            b:box(s*7.8,.174,k,4.65,.012,.027,0xb9a68f)
            b:box(s*5.57,.22,k,.252,.008,.04,0x95846d)
        end
        b:box(s*(front+4.5),high/2,0,9,high,11.85,wallColors[tile])
        facadeFace(a,s*(front-.03),.19,0,0,-s*11.76,7.5,tile,false)
        facadeFace(a,s*(front+4.5),.19,-5.95,8.92,0,7.5,tile,false)
        for f=1,levels do
            local y=7.68+(f-1)*2.91
            facadeFace(a,s*(front-.03),y,0,0,-s*11.76,2.92,tile,true)
            facadeFace(a,s*(front+4.5),y,-5.95,8.92,0,2.92,tile,true)
            b:box(s*(front-.22),y,0,.51,.16,11.95,0xffedcd)
        end
        b:box(s*(front+4.27),high+.08,0,9.74,.34,11.99,0xffefd8)
        b:box(s*(front+4.27),high+.33,0,9.35,.21,11.93,tint)
        b:box(s*(front-.21),4.96,0,.52,.14,11.97,0xffefd6)
        for k=-1,1,2 do b:box(s*(front-.11),high*.5,k*5.89,.28,high,.21,0xffecd1) end
        if tile~=2 and tile~=8 then
            for k=0,13 do
                local c=(k%2==1 or tile==5) and tint or 0xffefc8
                b:box(s*(front-.61),3.36,-5.2+k*.8,1.29,.11,.803,c,s*.25)
                b:box(s*(front-1.23),3.095,-5.2+k*.8,.083,.24,.8,c)
            end
        else
            b:box(s*(front-.54),3.4,0,1.15,.22,11.65,0x974024)
            for k=-1,1,2 do
                b:cone(s*(front-.8),2.68,k*4.45,.05,.05,.7,0xffbf48,6)
                crown(b,s*(front-.8),2.9,k*4.45,.285,.38,0xff4820)
            end
        end
        if i%3~=0 then
            local x=s*(front-1.42)
            b:box(x,4.96,-3.96,2.96,.104,.115,0x343b4f)
            b:fascia(x,4.19,-4.06,2.54,1.25,.2,.19,0xffebb5)
            b:fascia(x,4.19,-4.09,2.42,1.13,.04,.14,tint)
            sign(n,x,4.2,-4.105,shops[tile],1.29)
        end
        local z=s*2.65
        tree(b,s*6.79,z,i)
        if i%2==0 then
            b:cone(s*5.95,.2,-3.63,.095,.06,6.02,0x415776,7)
            b:cone(s*5.95,.2,-3.63,.165,.128,.57,0x31425a,8)
            b:box(s*5.23,6.25,-3.63,1.62,.102,.15,0x40546d,-s*.13)
            b:box(s*4.28,6.32,-3.63,.98,.145,.43,0x34486a)
            b:box(s*4.28,6.235,-3.63,.83,.055,.35,0xfff0b2)
        else
            b:box(s*6.87,.47,-z,1.08,.6,3.14,0xc57952)
            b:box(s*6.87,.74,-z,1.17,.17,3.24,0xffdeb5)
            for k=-1,1 do
                crown(b,s*6.87,.98,-z+k*.97,.67,.57,k==0 and 0x80c339 or 0x56b955,6)
                b:oval(s*6.34,1.28,-z+k*.97,.14,.12,.13,k==0 and 0xffb02b or 0xff6573,5)
            end
        end
    end
    b:finish()
    a:finishWith(facade)
    return n
end

local function pavement(root,index)
    local n=Mesh.node(root,"Sunlit asphalt")
    local b=Mesh.batch(n)
    -- Shade the gutter, tyre paths and scattered crown shadows in the same
    -- surface as the roadway. Adjacent section edges use identical samples.
    b:surface(20,24,function(v,u)
        local x,z=(u-.5)*11,(v-.5)*12
        local track=abs((x+1.775)%3.55-1.775)
        local road=.98-.047*math.exp(-((track-.87)^2)*9)-.16*(abs(x)/5.5)^8
        local d=((x-3.63)/2.65)^2+((z-1.35)/2.24)^2
        local leaf=sin(x*6.1+index)*cos(7*z)+.51*cos(9*x+10*z)
        local shade=math.max(0,math.min(1,(1-d)*3+leaf*.53))
        local k=road*(1-.25*shade)+.012*leaf
        return V(x,.001,z),Color(.343*k,.38*k,.467*k+.028*shade,1)
    end)
    b:finish()
    return n
end

local function speedSign(parent,d,limit)
    local n=Mesh.node(parent,"Limit "..limit,5.67,0,d)
    local b=Mesh.batch(n)
    b:cone(0,.15,0,.058,.047,2.44,0x566581,7)
    b:cone(0,.19,0,.145,.105,.32,0x273750,8)
    for _,p in ipairs({{.625,.02,0x394454},{.6,-.015,0xff392a},{.477,-.035,0xfffdf3}}) do
        for i=0,31 do
            local a,t=i*pi/16,(i+1)*pi/16
            local function pt(theta,r)
                return V(r*cos(theta),2.43+r*sin(theta),p[2])
            end
            b:quad(pt(a,0),pt(a,p[1]),pt(t,p[1]),pt(t,0),p[3])
        end
    end
    b:finish()
    sign(n,0,2.435,-.05,tostring(limit),1.36,0,0x19283a)
    n.rotation=Quaternion(0,13,0)
    return n
end

local function arrow(b,x,z)
    paint(b,x,z-.57,.17,2.48,white,.017)
    b:quad(V(x-.53,.017,z+.28),V(x,.017,z+1.96),V(x,.017,z+1.96),V(x+.53,.017,z+.28),white)
end

local function wheel(b,x,z,r,side)
    local hub=abs(x)
    -- Concentric rings run around the axle, including tyre shoulders, a
    -- polished lip and recessed spokes. The contact point stays at road level.
    local rings={{-.24,.76,dark},{-.18,.99,0x121923},{-.025,1,0x202632},
        {.015,.88,0x0e1520},{.024,.68,0x121927},{.032,.66,0xd2e2e6},
        {.033,.54,0x495769},{.034,.25,0x53657a},{.048,.22,0xe7edf3},{.05,0,0x607380}}
    b:surface(#rings-1,20,function(v,u)
        local ring=rings[math.floor(v*(#rings-1)+1.5)]
        local a=u*pi*2
        local tint=ring[3]
        if ring[2]==.54 and math.floor(20*u+.5)%4<=1 then tint=0xc6d7e6 end
        return V(side*(hub+ring[1]),r+.014+cos(a)*ring[2]*r,z+sin(a)*ring[2]*r),
            Mesh.rgb(tint,.86+cos(a)*.18)
    end)
end

local function hull(b,rings,count)
    -- Loft a rounded cross section from the sills through the beltline to the roof.
    -- Each ring defines height, half-width, front, rear, corner exponent and colour.
    b:surface(#rings-1,count,function(v,u)
        local p=rings[math.floor(v*(#rings-1)+1.5)]
        local a=2*pi*u
        local x,z=sin(a),cos(a)
        local function curve(k) return k<0 and -((-k)^p[5]) or k^p[5] end
        local shine=math.max(0,-.75*x-.67*z)^16
        local side=.81-.14*x-.05*z
        local bright=shine*(p[7] or .15)
        local color=Mesh.rgb(p[6],side)
        return V(curve(x)*p[2],p[1],(p[3]+p[4])/2+(p[3]-p[4])/2*curve(z)),
            Color(math.min(1,color.r+bright),math.min(1,color.g+bright),math.min(1,color.b+bright*.91))
    end)
end

local function vehicle(root,kind,i)
    local n=Mesh.node(root,kind)
    local b=Mesh.batch(n)
    local bus=kind=="bus"
    local c=bus and 0x009fa9 or ({0xf9bf31,0xff5326,0x2876da,0x18bba4})[i%4+1]
    local r,w=bus and 4.7 or 2.1,bus and 1.17 or .88
    local base,shadow=0x111c33,0x283341
    if bus then
        hull(b,{
            {.23,1.01,4.51,-4.51,.16,base},{.33,1.15,4.68,-4.68,.16,0x016078},
            {.52,w,r,-r,.15,c},{1.2,w,r,-r,.15,c},{1.25,w,r,-r,.15,white},
            {1.45,w,r,-r,.15,white},{1.54,w,r,-r,.15,0x132339},
            {1.67,w,r,-r,.16,0x0f304e},{2.28,w,r,-r,.16,0x2d5775},
            {2.46,w,r,-r,.16,0x5288a2},{2.49,w,r,-r,.16,0x407293},
            {2.77,w,r,-r,.16,0x28465e},{2.85,w,r,-r,.16,0x112336},
            {2.88,w,r,-r,.16,c},{3.01,1.14,4.64,-4.64,.18,c},
            {3.12,1.01,4.5,-4.5,.21,white},{3.14,0,0,0,.45,white}},32)
        for j=-3,3 do
            for s=-1,1,2 do
                b:box(s*1.17,2.18,j*1.24,.043,1.26,.078,base)
                b:box(s*1.175,.91,j*1.24,.028,.69,.025,0x046378)
            end
        end
        b:box(0,3.22,.4,1.52,.18,3.58,0xcad7dc)
        b:fascia(0,2.55,-4.754,1.55,.5,.07,.085,base)
        sign(n,0,2.56,-4.77,"26 路",.74,0,0xffbc28)
        for k=1,4 do b:box(0,.83+k*.087,-4.71,1.26,.048,.028,0x09586d) end
        b:box(0,1.64,-4.705,1.6,.055,.025,0x172331)
    else
        local notch=i%2==0 and .23 or 0
        hull(b,{
            {.21,.71,1.88,-1.88,.41,base},{.27,.825,2,-2,.36,0x162033},
            {.36,.876,2.088,-2.075,.33,c},{.48,w,2.1,-r,.35,c},
            {.65,w,2.076,-2.075,.36,c},{.79,.884,2.04,-2.063,.38,c,.29},
            {.87,.885,1.91,-2.01,.4,c,.37},{.945,.858,1.38,-1.89,.45,c,.19},
            {.98,.836,1.12,-1.74+notch,.4,base},{1.03,.818,1.05,-1.7+notch,.42,0x142940},
            {1.24,.783,.82,-1.55+notch,.43,0x1d4561,.24},{1.36,.75,.647,-1.46+notch,.45,0x5286a7,.26},
            {1.39,.743,.6,-1.44+notch,.46,0x3c708c},{1.48,.71,.46,-1.36+notch,.52,0x1c3a58},
            {1.5,.705,.445,-1.35+notch,.53,0x111d31},{1.54,.683,.39,-1.26+notch,.55,c,.36},
            {1.59,.56,.28,-1.16+notch,.58,c,.42},{1.605,.02,-.34,-.38,.78,c}},32)
        b:fascia(0,.415,-2.106,1.43,.14,.06,.066,0x24303e)
        b:fascia(0,.76,-2.094,1.39,.125,.06,.06,0x321b27)
        b:box(0,.773,-2.097,1.23,.029,.012,0xff5140)
        b:box(0,.9,-2.002,1.22,.025,.03,0xffdeb8)
        b:oval(0,1.505,-1.322+notch,.698,.05,.134,c,12)
        b:box(0,1.483,-1.44+notch,.46,.024,.03,0xff4938)
        b:box(0,.49,2.075,1.32,.19,.053,base)
    end
    for s=-1,1,2 do
        for j=-1,1,2 do wheel(b,w-.017,j*r*.624,bus and .48 or .347,s) end
        local mx=bus and 4.43 or .85
        b:box(s*w,bus and 2.35 or 1.03,mx,.23,.057,.094,dark)
        b:oval(s*(w+.097),bus and 2.32 or 1.075,mx,.137,bus and .225 or .072,.115,c,9)
        if not bus then
            b:box(s*.778,1.22,-.27,.056,.5,.096,0x132337,s*.21)
            for j=-1,1,2 do
                b:box(s*.883,.87,j*.63,.025,.042,.196,0xd9e6ed)
                b:box(s*.876,.61,j*.64-.52,.019,.46,.013,0x662d23)
            end
            b:box(s*.882,.316,0,.04,.073,1.82,base)
        end
        local x=s*(w-.255)
        b:fascia(x,.77,-r-.012,.394,bus and .525 or .182,.12,.09,0x631727)
        b:fascia(x,.775,-r-.026,.345,bus and .438 or .123,.03,.052,0xff291f)
        b:box(x,.803,-r-.033,.27,.04,.015,0xffbea0)
        b:oval(x,.696,r-.015,.19,.088,.071,0xfffbce,9)
    end
    b:fascia(0,.568,-r-.019,.51,.18,.051,.03,base)
    b:box(0,.568,-r-.025,.456,.144,.018,bus and 0xffba29 or 0x1a60bf)
    for j=-2,2 do b:box(j*.071,.57,-r-.037,.035,.071,.008,white) end
    b:surface(4,24,function(v,u)
        local a=u*pi*2
        local f=math.sqrt(v)
        return V((w+.57)*f*math.sin(a)+.28,.033,(r+.38)*f*math.cos(a)+.19),
            Mesh.rgb(v<.8 and shadow or 0x687582,.54+.44*v)
    end)
    b:finish()
    return n
end

local function obstruction(root,o,i)
    if o.stalled then
        local car=vehicle(root,"car",i)
        local lamps=Mesh.node(car,"Emergency blinkers")
        local beam=Mesh.batch(lamps)
        for side=-1,1,2 do
            beam:fascia(side*.68,.78,-2.16,.29,.17,.04,.055,0xffbe17)
            beam:box(side*.68,.8,-2.17,.19,.06,.01,0xffffbe)
        end
        beam:finish()
        return car
    end
    if o.speed>0 then return vehicle(root,o.kind,i) end
    local n=Mesh.node(root,o.kind)
    local b=Mesh.batch(n)
    if o.kind=="cone" then
        b:box(0,.055,0,.62,.11,.62,dark)
        for k=0,4 do b:cone(0,.11+k*.18,0,.245-k*.044,.201-k*.044,.18,k%2==0 and 0xff5112 or white) end
    else
        b:box(0,.7,0,2.7,.98,.13,0xef5527)
        for k=-3,3 do b:box(k*.37,.72,-.08,.16,.97,.03,white,-.34) end
        for side=-1,1,2 do
            b:box(side,.67,0,.13,1.34,.14,steel)
            b:box(side,.06,0,.36,.12,.94,dark)
            b:box(side,1.34,0,.21,.21,.16,0xffac1f)
        end
        b:box(0,1.59,0,1.95,.68,.12,0x154b69)
        sign(n,0,1.59,-.075,"施工绕行",.89)
    end
    b:finish()
    return n
end
local function walker(root,w)
    local n=Mesh.node(root,"Crossing pedestrian")
    local b=Mesh.batch(n)
    b.smooth=true
    local face=-w.side
    local hair=0x412636
    local skin=0xffb071
    -- A compact summer outfit with a satchel and a sun visor.
    b:oval(0,1.025,0,.208,.34,.245,0xffaa17,12)
    b:oval(0,.799,0,.171,.153,.196,0x243866,10)
    b:oval(0,1.288,0,.16,.07,.169,0xffda67,8)
    b:oval(0,1.508,0,.23,.247,.215,skin,14)
    b:oval(-face*.064,1.57,0,.214,.231,.231,hair,12)
    b:oval(face*.023,1.69,0,.242,.157,.256,0x128fbe,10)
    b:oval(face*.186,1.65,0,.167,.033,.268,0x1cbde1,9)
    b:oval(face*.216,1.491,0,.045,.039,.039,skin,7)
    b:oval(-face*.189,1.046,0,.147,.251,.213,0xc04d30,10)
    b:oval(-face*.258,.99,0,.104,.132,.197,0xff7137,8)
    for s=-1,1,2 do
        b:oval(.03*face,1.474,s*.212,.058,.063,.042,skin,7)
        b:oval(.189*face,1.536,s*.117,.029,.041,.025,dark,8)
        b:oval(.209*face,1.55,s*.12,.012,.012,.012,white,6)
        b:oval(-.228*face,1.1,s*.192,.048,.12,.04,0xcc5220,6)
    end
    b:finish()
    if w.rider then
        local bike=Mesh.batch(n)
        bike.smooth=true
        local wheels={}
        for s=-1,1,2 do
            local hub=Mesh.node(n,"Scooter wheel",s*.56,.218,0)
            local wheelMesh=Mesh.batch(hub)
            wheelMesh:ring(0,0,0,.174,.044,0x122033,16)
            wheelMesh:ring(0,0,0,.137,.016,0xcbd5df,12)
            for k=1,3 do wheelMesh:box(0,0,0,.273,.024,.021,0x546572,k*pi/3) end
            wheelMesh:finish()
            wheels[#wheels+1]=hub
            bike:oval(face*.036,.54,s*.106,.092,.294,.081,0x183054,9)
            bike:oval(face*.09,.305,s*.106,.163,.055,.079,white,9)
            bike:box(face*.249,1.126,s*.22,.53,.105,.115,skin,-face*.25)
            bike:oval(face*.116,1.16,s*.213,.177,.094,.093,0xffa11d,9)
        end
        bike:box(0,.25,0,1.13,.101,.25,0x0d8f9d)
        bike:box(.5*face,.617,0,.072,.898,.08,steel,face*.115)
        bike:box(.452*face,1.06,0,.071,.068,.563,dark)
        bike:box(-.34*face,1.01,0,.38,.449,.51,0xffb930)
        bike:box(-.34*face,1.18,0,.398,.039,.54,dark)
        bike:finish()
        return function(x,t,side)
            n.position=V(x,.006,w.d)
            n.rotation=Quaternion(0,side==w.side and 0 or 180,0)
            for _,wheelNode in ipairs(wheels) do
                wheelNode.rotation=Quaternion(0,0,-math.deg(x/.218))
            end
        end
    end
    local joints={}
    for side=-1,1,2 do
        for j=1,2 do
            local leg=j==1
            local limb=Mesh.node(n,"Stride",0,leg and .775 or 1.196,side*(leg and .102 or .244))
            local a=Mesh.batch(limb)
            a.smooth=true
            if leg then
                a:oval(0,-.305,0,.101,.393,.092,0x233964,9)
                a:oval(.04*face,-.667,0,.155,.087,.103,0xe74326,9)
                a:oval(.04*face,-.71,0,.16,.046,.11,white,9)
            else
                a:oval(0,-.214,0,.067,.211,.068,skin,8)
                a:oval(0,-.065,0,.099,.163,.092,0xffae22,9)
                a:oval(0,-.436,0,.074,.088,.068,skin,8)
            end
            a:finish()
            joints[#joints+1]={limb,side*(leg and 29 or -24)}
        end
    end
    return function(x,t,side)
        local swing=math.sin(t*7.6)
        n.position=V(x,.045*abs(swing),w.d)
        n.rotation=Quaternion(0,side==w.side and 0 or 180,0)
        for _,j in ipairs(joints) do j[1].rotation=Quaternion(0,0,swing*j[2]) end
    end
end

local function junction(root,b,d)
    paint(b,0,d,10.85,.35,white,.026)
    zebra(b,d+2.6)
    b:box(0,-.06,d+6,64,.08,12,0x505d76)
    b:box(5.79,2.92,d+7,.22,5.84,.23,steel)
    b:box(2.88,5.7,d+7,6,.2,.21,steel)
    b:fascia(0,5.35,d+6.84,3.32,1.23,.32,.23,0x162638)
    local lights={}
    for i,key in ipairs({"red","yellow","green"}) do
        local x=(i-2)*1.04
        b:oval(x,5.35,d+6.8,.435,.435,.06,0x374350)
        local n=Mesh.node(root,key,x,5.35,d+6.72)
        local a=Mesh.batch(n)
        a.smooth=true
        a:oval(0,0,0,.4,.4,.085,({0xff3124,0xffc427,0x22fb8c})[i],16)
        a:finish()
        lights[key]=n
    end
    return function(state)
        for k,n in pairs(lights) do n:SetEnabled(k==state) end
    end
end
function City.build(scene,g)
    local root=Mesh.node(scene,"Xiangyang district")
    local b=Mesh.batch(root)
    local lights,objects,people,blocks,cross,stops={},{},{},{},{},{}
    local facade=Mesh.material("DiffUnlit",cache:GetResource("Texture2D","image/sunny-shops.jpg"))
    local skyTexture=cache:GetResource("Texture2D","image/sunny-sky.jpg")
    local distant=Mesh.node(root,"Summer skyline")
    Mesh.panel(distant,15,19.2,74,90,46,skyTexture,false,7,1)
    local backdrop=Mesh.panel(distant,0,17.5,-64,95,44,skyTexture,false,7,1)
    backdrop.rotation=Quaternion(0,180,0)
    local roads={}
    -- Prepare the visible street first. Fill the rear and distant slots over
    -- subsequent frames, reusing one set of geometry for the entire trip.
    local poolSize=18
    local function place(j)
        local index=j%poolSize+1
        if not roads[index] then roads[index]=pavement(root,index) end
        local z=j*12
        local visible=true
        for _,d in ipairs(Road.junctions) do
            if math.abs(z-d-6)<10 then visible=false end
        end
        roads[index].position=V(0,0,z)
        if visible and not blocks[index] then blocks[index]=street(root,index,facade) end
        if blocks[index] then
            blocks[index]:SetEnabled(visible)
            blocks[index].position=V(0,visible and 0 or -100,z)
        end
    end
    for _,d in ipairs({17,98,345,569}) do speedSign(root,d,Road.streetLimit) end
    for _,d in ipairs(Road.crossings) do
        speedSign(root,d-Road.schoolRange,Road.schoolLimit)
        -- Repeat the normal limit beyond the crossing, clear of the waiting zone.
        speedSign(root,d+14,Road.streetLimit)
    end
    for _,d in ipairs(Road.junctions) do
        for lane=-1,1 do arrow(b,lane*Road.width,d-11) end
    end
    for side=-1,1,2 do
        paint(b,side*5.29,330,.14,760,white)
        for j=-5,119 do
            local z=j*6
            local gap=false
            for _,d in ipairs(Road.junctions) do if z>=d and z<d+13 then gap=true end end
            if not gap then paint(b,side*Road.width*.5,z,.15,3.1,white) end
        end
    end
    for i,d in ipairs(Road.junctions) do
        lights[i]=junction(root,b,d)
    end
    for i,w in ipairs(g.walkers) do
        zebra(b,w.d)
        for s=-1,1,2 do
            b:box(s*5.48,1.78,w.d-38,.1,3.56,.1,steel)
            b:box(s*5.48,3.22,w.d-38,1.94,1.2,.14,0x15658e)
            sign(root,s*5.48,3.44,w.d-38.1,"学校",.92)
            sign(root,s*5.48,2.96,w.d-38.1,"慢行",.86,0,0xffd65b)
        end
    end
    local function shelter()
        local n=Mesh.node(root,"Bus shelter")
        local m=Mesh.batch(n)
        m:box(6,1.62,0,.11,3.24,.11,dark)
        m:box(6,2.77,0,1.14,1.22,.16,0x0b806a)
        sign(n,6,2.8,-.1,"公交站",.65)
        m:box(7.67,2.84,-3.9,2.3,.16,6.8,0x138977)
        m:box(7.67,2.7,-3.9,2.25,.12,6.75,white)
        m:box(8.59,1.57,-3.9,.12,1.8,6.5,0x7aadc1)
        m:box(8.02,.7,-3.9,.62,.13,4.3,0xeaab4b)
        for j=-1,1 do
            m:box(8.47,1.46,-3.9+3.18*j,.16,2.55,.15,steel)
            m:box(8.02,.44,-3.9+1.95*j,.18,.48,.18,dark)
        end
        m:finish()
        return n
    end
    for j=-10,10 do
        local col=j%2==0 and 0xffbd23 or 0x162435
        b:box(j*.5,.046,Road.bump,.5,.095,.57,col)
        b:box(j*.5,.018,Road.bump-.38,.5,.055,.25,col,0,-.28)
        b:box(j*.5,.018,Road.bump+.38,.5,.055,.25,col,0,.28)
    end
    b:box(5.6,1.4,Road.bump-19,.09,2.8,.09,steel)
    b:fascia(5.6,2.62,Road.bump-19,2.34,1.24,.1,.12,0xffb928)
    sign(root,5.6,2.83,Road.bump-19.08,"减速带",.9,0,dark)
    sign(root,5.6,2.36,Road.bump-19.08,"20 km/h",.68,0,dark)
    paint(b,0,Road.length,10.8,.6,0xffd350)
    b:box(0,5,Road.length,11,.99,.17,0x007d69)
    sign(root,0,5,Road.length-.12,"向 阳 驾 校     ·     终 点",1.42)
    for s=-1,1,2 do b:box(s*5.42,2.45,Road.length,.16,4.9,.2,steel) end
    b:finish()
    local last,start=nil,time.frameNumber
    return function(state)
        local frames=time.frameNumber-start+1
        distant.position=V(0,0,state.distance)
        local base=math.floor(state.distance/12)
        -- Prioritise the first visible stretch. After the windshield and UI
        -- have rendered, grow the rear/forward horizon alongside the mirrors.
        if base~=last or (frames>=4 and frames<=12) then
            last=base
            local rear=math.min(7,math.max(0,frames-4))
            for j=base-rear,base+math.min(10,math.max(4,frames)) do place(j) end
        end
        for i,l in ipairs(state.lights) do
            lights[i](l.state)
            local active=l.crossX and math.abs(l.d-state.distance)<78
            if active and not cross[i] then cross[i]=vehicle(root,"car",i+2) end
            local n=cross[i]
            if n then n:SetEnabled(not not active) end
            if active then
                n.position=V(l.crossX*l.crossDir,0,l.d+6)
                n.rotation=Quaternion(0,90*l.crossDir,0)
            end
        end
        for i,w in ipairs(state.walkers) do
            if math.abs(w.d-state.distance)<110 then
                people[i]=people[i] or walker(root,w)
                people[i](w.x,w.start and not w.done and state.time-w.start or 0,w.side)
            end
        end
        for i,o in ipairs(state.objects) do
            if o.kind=="bus" and math.abs(o.last-state.distance)<110 then
                stops[i]=stops[i] or shelter()
                stops[i].position=V(0,0,o.last)
            end
            if math.abs(o.d-state.distance)<89 and not objects[i] then
                objects[i]=obstruction(root,o,i)
            end
            local n=objects[i]
            if n then
                n.position=V(o.x,o.hit and .26 or 0,o.d)
                if o.kind=="cone" then n.rotation=Quaternion(o.hit and 90 or 0,0,0)
                elseif o.kind=="car" then
                    n:SetEnabled(not o.gone)
                    if o.stalled then n:GetChild("Emergency blinkers"):SetEnabled(state.time%.72<.43) end
                    n.rotation=Quaternion(0,o.heading or 0,0)
                end
            end
        end
    end
end
return City
