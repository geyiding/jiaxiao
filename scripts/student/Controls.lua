-- Pixel frames in the supplied 1344 x 756 sheet. Leave one transparent texel
-- around the anti-aliased silhouettes, and share one GPU image across all views.
local Controls={}
local frames={
    gas={48,37,126,200}, brake={204,72,179,131},
    left={411,73,129,130}, right={556,73,129,130},
    blinkL={712,73,129,130}, blinkR={856,73,130,130},
    horn={1013,72,130,132}, hazard={1162,73,141,130},
    lcd={282,284,213,136}, limit={521,277,149,150}, lights={698,301,241,102},
    track={967,293,335,44}, fill={977,378,158,23}, car={1197,353,106,67},
    pause={42,467,121,123}, settings={185,467,121,123}, reset={327,467,121,123},
    sound={469,467,121,123}, mute={611,467,121,123}, back={754,467,121,123},
    close={896,467,121,123}, help={1038,467,121,123}, camera={1180,467,121,123},
    view1={43,622,138,98}, view3={202,622,138,98}, view2={361,629,140,91},
    view0={522,621,140,99}, view4={682,619,140,101}, view5={843,624,140,96},
}
-- The little car in the source sits on a filled progress track. Limit the
-- paint to its silhouette so the track beneath it can be driven independently.
local carOutline={1,53,1,45,3,44,4,31,10,25,14,24,20,9,26,3,60,2,67,4,82,23,
    96,27,102,32,104,52,98,57,88,57,84,64,70,66,64,62,62,57,38,57,34,64,20,66,14,62,11,56}
function Controls.new(v)
    local image=nvgCreateImage(v,"image/ui/road_controls.png",0)
    assert(image and image>0,"Missing driving control atlas")
    return setmetatable({image=image},{__index=Controls})
end

function Controls:draw(v,key,x,y,w,h,dim,stretch)
    local frame=frames[key]
    local sx,sy=w/frame[3],h/frame[4]
    if not stretch then
        sx=math.min(sx,sy)
        sy=sx
        x,y=x+(w-frame[3]*sx)/2,y+(h-frame[4]*sy)/2
        w,h=frame[3]*sx,frame[4]*sy
    end
    local ox,oy=x-frame[1]*sx,y-frame[2]*sy
    local paint
    if dim and nvgImagePatternTinted then
        paint=nvgImagePatternTinted(v,ox,oy,1344*sx,756*sy,0,self.image,nvgRGBA(dim,dim,dim,255))
    else
        paint=nvgImagePattern(v,ox,oy,1344*sx,756*sy,0,self.image,dim and dim/255 or 1)
    end
    nvgBeginPath(v)
    if key=="car" then
        nvgMoveTo(v,x+carOutline[1]*sx,y+carOutline[2]*sy)
        for i=3,#carOutline,2 do nvgLineTo(v,x+carOutline[i]*sx,y+carOutline[i+1]*sy) end
        nvgClosePath(v)
    else
        nvgRect(v,x,y,w,h)
    end
    nvgFillPaint(v,paint)
    nvgFill(v)
end

function Controls:progress(v,x,y,w,fraction)
    self:draw(v,"track",x,y,w,16,nil,true)
    local reach=(w-10)*fraction
    if reach>1 then self:draw(v,"fill",x+5,y+3.5,reach,9,nil,true) end
    self:draw(v,"car",x+(w-33)*fraction,y-6,33,21)
end

local active={red=1,yellow=2,green=3}
function Controls:lights(v,x,y,w,state)
    local s=w/241
    self:draw(v,"lights",x,y,w,102*s)
    for i=1,3 do
        if active[state]~=i then
            nvgBeginPath(v)
            nvgCircle(v,x+(49+(i-1)*70)*s,y+51*s,30*s)
            nvgFillColor(v,nvgRGBA(12,18,26,232))
            nvgFill(v)
        end
    end
end

return Controls
