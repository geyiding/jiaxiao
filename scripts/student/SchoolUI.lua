-- Shared driving-school widget skins. All dimensions are in layout units.
local atlas=require("student/SchoolAtlas")
local Art=require("game/Art")
local Skin={}
Skin.__index=Skin
local min,max,floor=math.min,math.max,math.floor
local function round(x) return floor(x+.5) end
local ink={32,39,56}
local white={255,252,241}
local function typeface(v,x,y,s,size,c,left,bold)
    local align=left and (NVG_ALIGN_LEFT+NVG_ALIGN_MIDDLE) or nil
    Art.TextPlain(v,x,y,s,size,c,1,align)
    if bold then Art.TextPlain(v,x+.65,y,s,size,c,1,align) end
end
Skin.text=typeface

function Skin.new(v,owner)
    local image=nvgCreateImage(v,"image/ui/school_kit.png",0)
    assert(image and image>0,"Missing school UI sprites")
    return setmetatable({image=image,owner=owner},Skin)
end

local function patch(v,image,sx,sy,sw,sh,x,y,w,h)
    if w<=0 or h<=0 then return end
    local mx,my=w/sw,h/sh
    local paint=nvgImagePattern(v,x-sx*mx,y-sy*my,atlas.width*mx,atlas.height*my,0,image,1)
    nvgBeginPath(v)
    nvgRect(v,x,y,w,h)
    nvgFillPaint(v,paint)
    nvgFill(v)
end

function Skin:draw(v,name,x,y,w,h,fill)
    local f=atlas[name]
    if not fill then
        local scale=min(w/f[3],h/f[4])
        local dw,dh=f[3]*scale,f[4]*scale
        x,y=x+(w-dw)/2,y+(h-dh)/2
        w,h=dw,dh
    end
    patch(v,self.image,f[1],f[2],f[3],f[4],x,y,w,h)
end

-- Shared integer edges, corners last. Only the flat section of a panel
-- is stretched. Clipboards, medals and banners retain their original artwork.
local borders={paper=64,dash=72,steel=54,ivory=33,sand=33,well=34,status=29,
    metalPlate=26,goldPlate=24,tabDark=25,tabGold=25,focus=19}
local order={5,2,4,6,8,1,3,7,9}
function Skin:panel(v,name,x,y,w,h,edge)
    local f=atlas[name]
    local b=borders[name]
    local d=min(edge or 16,floor(w*.46),floor(h*.46))
    local xx={round(x),round(x+d),round(x+w-d),round(x+w)}
    local yy={round(y),round(y+d),round(y+h-d),round(y+h)}
    local u={f[1],f[1]+b,f[1]+f[3]-b,f[1]+f[3]}
    local t={f[2],f[2]+b,f[2]+f[4]-b,f[2]+f[4]}
    nvgSave(v)
    if nvgShapeAntiAlias then nvgShapeAntiAlias(v,0) end
    for _,i in ipairs(order) do
        local a=(i-1)%3+1
        local r=math.ceil(i/3)
        patch(v,self.image,u[a],t[r],u[a+1]-u[a],t[r+1]-t[r],
            xx[a],yy[r],xx[a+1]-xx[a],yy[r+1]-yy[r])
    end
    nvgRestore(v)
end

-- Preserve end caps on long glossy buttons and the tail on speech bubbles.
function Skin:strip(v,name,x,y,w,h)
    local f=atlas[name]
    local cap=math.floor(f[4]*.52)
    local edge=min(round(h*.52),floor(w*.4))
    local pointer=name=="coach" or name=="angry" or name=="passenger" or name=="praise"
    if pointer then cap=92 edge=round(h*.59) end
    local half=floor(f[3]/2)
    local m=round(w/2)
    local mid=pointer and 24 or 0
    local pad=pointer and round(h*.16) or 0
    local u={0,cap,half-mid,half+mid,f[3]-cap,f[3]}
    local xx={0,edge,m-pad,m+pad,w-edge,w}
    nvgSave(v)
    if nvgShapeAntiAlias then nvgShapeAntiAlias(v,0) end
    for j=1,5 do
        if u[j+1]>u[j] then
            patch(v,self.image,f[1]+u[j],f[2],u[j+1]-u[j],f[4],
                x+xx[j],y,xx[j+1]-xx[j],h)
        end
    end
    nvgRestore(v)
end

function Skin:pressed(id)
    local app=self.owner.game
    if app.held[id] then return true end
    for _,key in pairs(app.touches) do if key==id then return true end end
    return false
end

local icons={reset="replay",next="next",guide="help",skip="close",retry="back",pause="play"}
function Skin:button(v,id,x,y,w,h,str,primary,disabled)
    if not disabled then self.owner:zone(id,x,y,w,h) end
    local down=not disabled and self:pressed(id)
    if down then x,y,w,h=x+2,y+4,w-4,h-5 end
    local symbol=icons[id]
    local key=disabled and "disabled" or primary and "yellow" or "navy"
    self:strip(v,key,x,y,w,h)
    local size=min(h*.59,31)
    local font=min(19,h*.37,(w-(symbol and size+23 or 15))/utf8.len(str))
    local start=x+(w-Art.TextWidth(str,font)-(symbol and size+7 or 0))/2
    if symbol then self:draw(v,symbol,start,y+h*.47-size/2,size,size) end
    typeface(v,x+w*.5+(symbol and (size+7)/2 or 0),y+h*.47,str,font,primary and ink or white,false,true)
end

function Skin:toggle(v,id,x,y,on,label)
    self.owner:zone(id,x,y,103,43)
    typeface(v,x+19,y+21,label,16,white,false,true)
    local down=self:pressed(id) and 2 or 0
    self:draw(v,on and "switchOn" or "switchOff",x+42,y+5+down,59,34)
end

function Skin:adjust(v,key,x,y,w,value)
    local function knob(id,icon,pos,off)
        if not off then self.owner:zone(id,pos,y,44,43) end
        local push=not off and self:pressed(id) and 3 or 0
        nvgSave(v)
        if off then nvgGlobalAlpha(v,.38) end
        self:draw(v,"roundDark",pos+2,y+2+push,39,39-push)
        self:draw(v,icon,pos+11,y+11+push,21,21)
        nvgRestore(v)
    end
    knob(key.."-","minus",x,value<=-3)
    knob(key.."+","plus",x+w-44,value>=3)
    self.owner:zone(key.."Slider",x+44,y,w-88,42)
    self:strip(v,"blackSlot",x+48,y+15,w-96,13)
    local marker=x+55+(value+3)*(w-110)/6
    self:draw(v,"goldDial",marker-13,y+8,26,26)
end

function Skin:header(v,cx,y,title)
    self:draw(v,"hazardPlate",cx-129,y,258,54,true)
    typeface(v,cx,y+26,title,23,ink,false,true)
end

-- Smoothly settle onto the dashboard. Positions used for touch are animated too.
function Skin:lift(state)
    if self.state~=state then
        self.state=state
        self.elapsed=0
    end
    self.elapsed=min(.25,self.elapsed+math.min(time.timeStep,.06))
    local t=self.elapsed/.25
    return round((1-t)^3*24-5*math.sin(t*math.pi)*(1-t))
end
return Skin
