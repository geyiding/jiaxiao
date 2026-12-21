-- Rear axle coordinates in metres. Forward is -z here, +Z in the renderer.
local Practice = {}
local Lines = require("student/VoiceLines")
Practice.__index = Practice
local abs, min, max, sin, cos = math.abs, math.min, math.max, math.sin, math.cos
local width, nose, tail, axle, lock = .87, 3.46, .94, 2.61, .599
local radius = axle / math.tan(lock)
Practice.radius = radius
Practice.lessons = { "直退入库", "右倒入库", "左倒入库" }
Practice.lines = {
    {-1.35, 2.75, .1, 5.5, "左库线"}, {1.35, 2.75, .1, 5.5, "右库线"},
    {0, 5.5, 2.8, .1, "库底线"}, {-5.95, 0, 9.2, .1, "左库角外沿"},
    {5.95, 0, 9.2, .1, "右库角外沿"}, {0, -10.5, 21, .1, "前方边线"},
    {-10.5, -5.25, .1, 10.5, "场地左边线"}, {10.5, -5.25, .1, 10.5, "场地右边线"},
}

local function approach(v, target, step)
    return v + max(-step, min(step, target - v))
end

function Practice:inspect()
    local s,c = sin(self.yaw),cos(self.yaw)
    local offset, length = (tail-nose)/2, (nose+tail)/2
    local x,z = self.x + offset*s, self.z + offset*c
    local sx,sz = abs(c)*width + abs(s)*length, abs(s)*width + abs(c)*length
    local info = self.info
    info.hit = nil
    -- Project both boxes on the two world axes and two car axes. Includes
    -- the front overhang clipping the end of a stripe between two corners.
    for _,l in ipairs(Practice.lines) do
        local dx,dz,w,h = x-l[1],z-l[2],l[3]/2,l[4]/2
        if abs(dx) <= w+sx and abs(dz) <= h+sz
            and abs(dx*c-dz*s) <= width + w*abs(c) + h*abs(s)
            and abs(dx*s+dz*c) <= length + w*abs(s) + h*abs(c) then
            info.hit = l[5]
            break
        end
    end
    info.left,info.right = 1.3+x-sx,1.3-x-sx
    info.depth,info.nose = 5.45-z-sz,z-sz
    info.inside = not info.hit and min(info.left,info.right,info.depth)>0 and info.nose>=0
    return info
end

function Practice.new(lesson)
    local side = ({0,1,-1})[lesson]
    local self = setmetatable({
        lesson=lesson, side=side, gear=-1, speed=0, steer=0, time=0, distance=0, hold=0,
        alert=0, shifts=0, honks=0, lastHorn=-1, events={}, info={}, path={},
        x=side==0 and .11 or side*(radius+1.65), z=side==0 and -3.25 or -radius-.65,
        yaw=-side*math.pi/2,
    }, Practice)
    self:inspect()
    self.path[1]={self.x,self.z}
    return self
end

function Practice:say(key, panic, once)
    if once and self.events[once] then return end
    if once then self.events[once]=true end
    if panic then self.alert=1.8 end
    self.event,self.eventId,self.untilTime=key,(self.eventId or 0)+1,self.time+(panic and 2.5 or 2)
end

local jokes = {"horn","hornWang","hornXu","horn"}
function Practice:honk()
    if self.result or self.time-self.lastHorn < .7 then return false end
    local jokeIndex=self.honks%#jokes+1
    local joke=jokes[jokeIndex]
    self.lastHorn, self.honks = self.time, self.honks+1
    self:say(joke,true)
    return true
end

function Practice:shift()
    if self.result then return false end
    if self.speed~=0 then
        self:say("badshift",true)
        return false
    end
    self.gear,self.shifts = -self.gear,self.shifts+1
    self:say(self.gear>0 and "forward" or "reverse")
    return true
end

function Practice:cue(cues)
    if self.result then
        if self.result.pass then return self.shifts>0 and "rescue" or "pass" end
        return self.info.hit=="库底线" and "over" or "fail"
    end
    local event=self.untilTime and self.time<self.untilTime and self.event
    if cues==false then
        return event or nil
    end
    local i,angle = self.info,math.deg(self.yaw)
    local turning = abs(angle)>4+abs(self.speed)*3.5
    local curved = self.side~=0 and abs(angle)>65
    local early = curved and self.side*self.x>radius+.35+abs(self.speed)*.24
    local turn = angle<0 and "right" or "left"
    if i.inside then return self.speed==0 and "hold" or "stop" end
    if self.gear<0 and self.speed~=0 then
        if curved and not early and abs(self.steer)<.85 then return turn end
        if not turning and abs(self.steer)>.25 then return "straight" end
        if i.nose > -1.45 then return "prepare" end
    end
    if event then return event end
    if self.gear>0 then return "forward" end
    if early then return "early" end
    if turning then return turn end
    if abs(self.steer)>.25 then return "straight" end
    if min(i.left,i.right)<.09 and self.z>-.9 then
        return i.left<i.right and "tightL" or "tightR"
    end
    if i.nose > -1.45 then return "prepare" end
    return self.distance<.2 and "start" or "line"
end

function Practice:advice(cues)
    local key=self:cue(cues)
    if not key then return end
    local line=Lines[key][1]
    return line.who,line.text
end

function Practice:step(dt, turn, gas, brake)
    local remaining = min(dt,.1)
    while remaining>0 and not self.result do
        local h = min(remaining,1/120)
        remaining = remaining-h
        self.time,self.alert = self.time+h,max(0,self.alert-h)
        self.steer = approach(self.steer,turn,h*(turn==0 and 3.6 or 2.3))
        if brake and abs(self.speed)>1.35 then
            self:say("brake",true,"brake")
        end
        self.speed = approach(self.speed,gas and not brake and self.gear*1.62 or 0,
            h*(brake and 5.4 or gas and 1.18 or 1.65))
        local ds = h*self.speed
        local da = -ds*math.tan(self.steer*lock)/axle
        self.x,self.z = self.x-ds*sin(self.yaw+da/2), self.z-ds*cos(self.yaw+da/2)
        self.yaw = math.atan(sin(self.yaw+da),cos(self.yaw+da))
        self.distance = self.distance+abs(ds)
        local prev = self.path[#self.path]
        if (self.x-prev[1])^2+(self.z-prev[2])^2>.009 then
            if #self.path>=1024 then table.remove(self.path,1) end
            self.path[#self.path+1]={self.x,self.z}
        end
        local i=self:inspect()
        if self.distance<2.8 and self.steer*self.side<-.6 then
            self:say(self.side==1 and "wrongR" or "wrongL",true,"wrong")
        elseif self.side==0 and self.distance>1 and self.z<-.8 then
            self:say("first",false,"first")
        elseif self.side~=0 and abs(self.yaw)<1 and abs(self.yaw)>.6 then
            self:say("corner",false,"corner")
        end
        self.hold = i.inside and self.speed==0 and self.hold+h or 0
        if i.hit or self.hold>=.65 then
            self.speed=0
            self.path[#self.path+1]={self.x,self.z}
            self.result = { pass=not i.hit, title=i.hit and "压线了" or "稳稳入库",
                reason=i.hit and (i.hit.."碰线，"..(i.hit=="库底线" and "下次早点刹。" or "留意车角。"))
                    or (self.shifts>0 and "能救回来，也是本事。" or "一把进！后排都坐直了。") }
        end
    end
end

return Practice
