-- Distances are measured from the front bumper, in metres.
local Road={}
Road.__index=Road
Road.lessons={"向阳大街","学府东路","滨河新街"}
Road.goals={
    {name="路口不闯灯",target=3,voice="goalLight",tip="先收油，红灯停在线前"},
    {name="主动礼让",target=2,voice="goalWalk",tip="有人过街时主动减速让行"},
    {name="规范变道",target=2,voice="goalLane",tip="先看同侧镜，打灯等两下再变道"},
}
Road.length=660
Road.bump=641
Road.bumpLimit=20
Road.signalDelay=1.1
Road.mergeTime=1.55
Road.decel=8.8
-- Allow time to look, signal and steer even if the driver keeps accelerating.
Road.mergeNotice=72
Road.bumpNotice=46
Road.stopMargin=3
Road.topSpeed=16.7
Road.accel=3.5
Road.reaction=2.1
Road.schoolAdvance=30
function Road.brakeNotice(speed)
    -- Budget for a driver who continues accelerating until they react.
    local delay=Road.reaction
    local accelerating=math.min(delay,math.max(0,(Road.topSpeed-speed)/Road.accel))
    local peak=speed+accelerating*Road.accel
    local travel=(speed+peak)*accelerating*.5+(delay-accelerating)*peak
    return math.max(27,travel+peak*peak/(2*Road.decel)+Road.stopMargin+1)
end
Road.width=3.55
Road.schoolRange=47
Road.schoolLimit=25
Road.streetLimit=40
Road.junctions={64,306,536}
Road.crossings={210,464}
local abs,min,max=math.abs,math.min,math.max
local function clamp(x,a,b) return max(a,min(b,x)) end
local clearance={cone=1.18,barrier=2.22,bus=2.05,car=1.75}
local repeats={redRun="againRed",noSignal="againLane",speed="againSpeed",carHit="againHit",
    barrierHit="againHit",coneHit="againHit",pedSave="againSave"}
local function family(key)
    if key=="carHit" or key=="barrierHit" or key=="coneHit" then return "hit" end
    if key=="noSignal" or key=="wrongSignal" or key=="mirror" or key=="lateSignal" then return "lane" end
    return key
end
local penalties={bumpFast={"过坎太快",3},redRun={"闯红灯",12},speed={"超速",4},noSignal={"没打灯",3},
    wrongSignal={"反向打灯",3},lateSignal={"打灯太晚",2},mirror={"没看镜",1},
    pedSave={"教练副刹",12},coneHit={"碰倒路锥",4},barrierHit={"撞围挡",8},carHit={"碰车",10}}
local priorities={rider=4,stalled=4,bump=3,bumpFast=4,againHorn=3,
    againRed=5,againLane=3,againHit=5,againSave=5,againSpeed=3,
    fixedLane=3,fixedRed=3,fixedSpeed=3,fixedWalk=3,pedSave=5,redRun=5,coneHit=5,barrierHit=5,carHit=5,pedWarn=4,
    redWarn=4,yellow=4,work=4,tail=4,near=4,edge=4,look=4,bus=3,slowZone=3,
    noSignal=3,wrongSignal=3,lateSignal=3,swap=3,speed=3,finishGood=6,finishRough=6}
local function add(g,kind,lane,d,speed,last,half)
    g.objects[#g.objects+1]={kind=kind,lane=lane,x=lane*Road.width,d=d,origin=d,
        speed=speed or 0,last=last or d,half=half or .48}
end

function Road.new(lesson)
    local g=setmetatable({goal=Road.goals[lesson],progress=0,mistakes={},fix={},road=true,lesson=lesson,gear=1,time=0,speed=0,steer=0,x=0,z=3.46,yaw=0,
        distance=0,alert=0,info={},lane=0,signal=0,limit=Road.streetLimit,objects={},lights={},walkers={},
        mirrors={},history={},faults=0,loss=0,changes=0,good=0,brakes=0,lastHorn=-1,
        hold=0,shake=0,swapTimes={}},Road)
    for i,d in ipairs(Road.junctions) do
        g.lights[i]={d=d,offset=({0,6,13})[i]+(lesson-1)*3}
    end
    for i,d in ipairs(Road.crossings) do
        local side=(i+lesson)%2==0 and 1 or -1
        g.walkers[i]={rider=i==2,d=d,side=side,x=side*6.6}
    end
    local a,b=({0,1,-1})[lesson],({-1,0,1})[lesson]
    add(g,"car",b,24,5.6,47,2.1)
    add(g,"bus",1,107,3,lesson==2 and 121 or 147,4.7)
    add(g,"cone",a,137)
    add(g,"barrier",a,144)
    add(g,"car",a,251,5.5,290,2.1)
    local middle=lesson==3 and 0 or b
    local final=lesson==2 and -1 or -b
    add(g,"cone",middle,378)
    g.objects[#g.objects].breakdown=true
    add(g,"car",middle,385,0,nil,2.1)
    g.objects[#g.objects].stalled=true
    add(g,"bus",1,412,2.6,428,4.7)
    add(g,"car",a,491,4.6,524,2.1)
    add(g,"cone",final,599)
    add(g,"barrier",final,607)
    g:updateWorld(0)
    return g
end

function Road:say(key)
    local p=priorities[key] or 2
    -- Only one reaction survives a simulation step. Consequences always apply.
    if self.pending and self.pending.priority>=p then return end
    self.pending={key=key,priority=p}
    if p>=4 and p<6 then self.alert=1.35 end
end

function Road:credit(lesson)
    if self.lesson~=lesson or self.progress>=self.goal.target then return end
    self.progress=self.progress+1
    self.earnedUntil=self.time+2.2
end

function Road:corrected(kind,normal,fixed)
    local remembered=self.fix[kind]
    if remembered then self.lastFix=kind end
    self.fix[kind]=nil
    self:say(remembered and fixed or normal)
end

function Road:fault(key)
    local p=penalties[key]
    if self.move then self.move.clean=false end
    self.faults,self.loss=self.faults+1,self.loss+p[2]
    self.history[#self.history+1]=p[1]
    self.notice,self.noticeUntil=p[1],self.time+2.6
    local kind=family(key)
    self.mistakes[kind]=(self.mistakes[kind] or 0)+1
    self.fix[kind]=true
    if self.lastFix==kind then self.lastFix=nil end
    self:say(self.mistakes[kind]>1 and repeats[key] or key)
end

function Road:honk()
    if self.result or self.time-self.lastHorn<.65 then return false end
    local again=self.lastHorn>=0 and self.time-self.lastHorn<2
    self.lastHorn=self.time
    if again and self.time<(self.hornReply or 0) then return true end
    self.hornReply=self.time+8
    self:say(again and "againHorn" or self.light and self.light.state=="red" and self.light.d-self.distance<30 and "hornRed" or "roadHorn")
    return true
end

function Road:look(mode)
    if mode==1 or mode==3 then self.mirrors[mode-2]=self.time end
    if mode==4 or mode==5 then
        if self.speed>.2 then self:say("look")
        else
            if mode==4 then self:say("roadCoach")
            else
                self:say(self.rearTurn and "rearAunt" or "rearXu")
                self.rearTurn=not self.rearTurn
            end
        end
    end
end

function Road:toggleHazard()
    self.hazard=not self.hazard
    self.signal=0
    self.blinkAt=self.time
end

function Road:blink(side)
    self.hazard=false
    self.signal=self.signal==side and 0 or side
    self.blinkAt=self.time
    self.reminded=false
end

function Road:change(side)
    if self.move or self.result or self.hold>0 then return end
    if abs(self.lane+side)>1 then self:say("edge") return end
    if self.speed<.1 then
        self.hint="轻踩油门后再变道"
        self.hintUntil=self.time+1.8
        return
    end
    self.changes=self.changes+1
    self.move={from=self.x,to=(self.lane+side)*Road.width,side=side,t=0}
    self.lane=self.lane+side
    local times=self.swapTimes
    times[#times+1]=self.time
    if #times>3 then table.remove(times,1) end
    local issue
    if self.signal==0 then issue="noSignal"
    elseif self.signal~=side then issue="wrongSignal"
    elseif self.time-self.blinkAt<Road.signalDelay then issue="lateSignal"
    elseif self.time-(self.mirrors[side] or -10)>6 then issue="mirror" end
    if #times==3 and self.time-times[1]<7 then self:say("swap") end
    if issue then
        self:fault(issue)
    else
        self.move.clean=true
        -- A correct signal is not permission to squeeze into occupied space.
        for _,o in ipairs(self.objects) do
            if not o.hit and not o.gone and abs(o.x-self.move.to)<clearance[o.kind] then
                local closing=max(0,self.speed-(o.velocity or o.speed))
                if o.gap> -4.3-2*o.half and o.gap<closing*Road.mergeTime+5 then
                    self.move.clean=false
                    self.notice,self.noticeUntil="目标车道太挤，先减速",self.time+2.4
                    break
                end
            end
        end
    end
end

-- Return to a safe approach after a blocked lane. Preserve the incident and score.
function Road:retryApproach()
    if not self:canRetry() then return end
    local o=self.ahead
    local target=max(0,self.distance-36)
    for _,other in ipairs(self.objects) do
        if other~=o and other.lane==o.lane and other.d<o.d and other.d>=target-3 then
            target=max(0,other.d-13)
        end
    end
    self.lane=o.lane
    self.x,self.distance,self.z=o.x,target,3.46-target
    self.yaw,self.steer,self.speed,self.signal,self.hold=0,0,0,0,0
    self.move,self.blocked,self.pending,self.workZone=nil,nil,nil,nil
    o.bump,o.warn,o.tail=nil,nil,nil
    self.hint,self.hintUntil="重新起步，提前变道",self.time+2
    self.noticeUntil=nil
    self:updateWorld(0)
end

function Road:canRetry()
    return self.speed==0 and self.ahead and self.ahead.gap<7 and not self.result
end

function Road:updateWorld(dt)
    local d,t=self.distance,self.time
    self.light=nil
    for _,l in ipairs(self.lights) do
        local phase=(t+l.offset)%22
        -- Two vehicles cross during red, with an all-clear interval before green.
        l.crossX=phase<10 and ((phase%5)*8-20) or nil
        l.crossDir=phase<5 and 1 or -1
        l.state=phase<11 and "red" or phase<19 and "green" or "yellow"
        l.remain=math.ceil((phase<11 and 11 or phase<19 and 19 or 22)-phase)
        if not self.light and d<=l.d then self.light=l end
    end
    self.walker,self.schoolAhead=nil,nil
    for _,w in ipairs(self.walkers) do
        if w.d>d and w.d-d<=Road.schoolRange+Road.schoolAdvance and not self.schoolAhead then
            self.schoolAhead=w
        end
        if not w.start and w.d-d<=max(Road.schoolRange,Road.brakeNotice(self.speed)) then w.start=t end
        if w.start then
            w.x=w.side*max(-7,6.6-(t-w.start)*(w.rider and 1.96 or 1.54))
            w.done=w.side*w.x < -5.85
        end
        if not self.walker and w.d>d and w.start then self.walker=w end
    end
    self.limit=self.walker and self.walker.d-d<Road.schoolRange and Road.schoolLimit or Road.streetLimit
    self.ahead=nil
    for _,o in ipairs(self.objects) do
        local prev=o.d
        if d>o.origin-55 and o.speed>0 and not o.gone then
            if o.kind=="car" and not o.departed then
                for _,l in ipairs(self.lights) do
                    if l.d>o.last and l.d-o.last<22 and l.state=="green" and o.d>=o.last-.01 and l.remain>=4 then
                        o.departed=true
                        o.exit=l.d+4
                        o.last=o.exit+24
                    end
                end
            end
            if o.exit and o.d>=o.exit then
                local side=o.lane>0 and 1 or -1
                o.depart=(o.depart or 0)+o.speed*dt
                local angle=min(math.pi/2,o.depart/4)
                o.heading=side*math.deg(angle)
                o.x=o.lane*Road.width+side*(4*(1-math.cos(angle))+max(0,o.depart-2*math.pi))
                o.d=o.exit+4*math.sin(angle)
                o.gone=abs(o.x)>19
            else
                o.d=min(o.last,o.d+o.speed*dt)
            end
        end
        if dt>1e-7 then o.velocity=(o.d-prev)/dt end
        o.gap=o.d-o.half-d
        if not o.hit and o.gap>=-4.3-2*o.half and abs(o.x-self.x)<clearance[o.kind] then
            if not self.ahead or o.gap<self.ahead.gap then self.ahead=o end
        end
    end
end

function Road:checkLight(l)
    local gap=l.d-self.distance
    if gap<0 then
        if l.crossed then return end
        l.crossed=true
        if l.state=="red" then self:fault("redRun") else self:credit(1) end
        return
    end
    if gap>Road.brakeNotice(Road.topSpeed) then return end
    if l.state=="red" then
        if self.speed>.5 and gap<Road.brakeNotice(self.speed) and not l.warn and not l.amber then
            l.warn=true
            self:say("redWarn")
        elseif self.speed==0 and gap<10 and not l.waited then
            l.waited=true
            self.good=self.good+1
            self:corrected("redRun","redGood","fixedRed")
        end
        l.green=nil
    elseif l.state=="yellow" and gap<math.max(35,self.speed*3.1) and gap>self.speed^2/14+1 and not l.amber then
        l.amber=true
        self:say("yellow")
    elseif l.state=="green" and gap<12 and self.speed==0 then
        l.green=l.green or self.time
        if self.time-l.green>2.8 and not l.nudge and not self.aheadNear and l.remain>=4 then
            l.nudge=true
            self:say("greenWait")
        end
    else l.green=nil end
end

function Road:hazards(dt)
    local o,w,t=self.ahead,self.walker,self.time
    self.aheadNear=o and o.gap<10
    local school=self.schoolAhead
    if school and not school.school and not school.done then
        school.school=true
        self:say("slowZone")
    end
    if w and not w.done then
        local gap=w.d-self.distance
        if w.start then
            if self.braking and self.speed<=Road.schoolLimit/3.6 and not w.saved then w.yielded=true end
            if gap<Road.brakeNotice(self.speed) and not w.warn and self.speed>.3 then
                w.warn=true
                self:say(w.rider and "rider" or "pedWarn")
            end
            if gap<=Road.stopMargin and self.speed>0 and not w.saved then
                self.speed,self.brakes,w.saved=0,self.brakes+1,true
                self.shake=.28
                self:fault("pedSave")
            elseif gap<13 and self.speed==0 and not w.wait and not w.saved then
                w.wait=true
                self.good=self.good+1
                w.yielded=true
                self:corrected("pedSave","pedGood","fixedWalk")
            end
        end
    end
    if w and w.done and not w.scored then
        w.scored=true
        if w.yielded and not w.saved then self:credit(2) end
    end
    local toBump=Road.bump-self.distance
    if toBump<=Road.bumpNotice and toBump>5 and not self.bumpWarn then
        self.bumpWarn=true
        self:say("bump")
    elseif toBump<=0 and not self.bumpDone then
        self.bumpDone=true
        if self.speed*3.6>Road.bumpLimit+1 then
            self.shake=.52
            self:fault("bumpFast")
        else
            self.shake=.09
            self:say("bumpSoft")
        end
    end
    for _,l in ipairs(self.lights) do
        local gap=l.d+6-self.distance
        if l.crossX and gap<1.1 and gap>-5.3 and not l.bump
            and abs(l.crossX*l.crossDir-self.x)<2.93 then
            l.bump=true
            self.shake,self.hold,self.speed=.42,.9,0
            self.crashes=(self.crashes or 0)+1
            self:fault("carHit")
        end
    end
    self.blocked=nil
    if o then
        local vehicle=o.kind=="car" or o.kind=="bus"
        local beforeJunction=self.light and self.light.d-self.distance<o.gap
        if o.tail then o.closest=min(o.closest,o.gap) end
        if o.gap<=.06 then
            if not o.bump then
                o.bump=true
                self.shake=.42
                self.crashes=(self.crashes or 0)+1
                self:fault(vehicle and "carHit" or o.kind=="cone" and "coneHit" or "barrierHit")
                self.speed,self.hold=0,.6
                if o.kind=="cone" then o.hit=true end
            end
            if not o.hit then self.blocked=o self.speed=0 end
        elseif o.kind=="bus" and o.gap<Road.mergeNotice and not beforeJunction and not o.warn then
            o.warn=true self:say("bus")
        elseif (not vehicle or o.stalled) and o.gap<Road.mergeNotice and not beforeJunction and not self.workZone then
            self.workZone=o.d+10
            self:say((o.breakdown or o.stalled) and "stalled" or "work")
        elseif vehicle and o.gap<math.min(Road.brakeNotice(self.speed),math.max(11,self.speed*3.8)) and not o.tail and self.speed>2
            and self.speed>(o.velocity or 0) and not self.move then
            o.tail,o.closest=true,o.gap self:say("tail")
        elseif vehicle and o.tail and not o.bump and self.speed==0 and o.gap<3 and not o.near then
            o.near=true self:say("near")
        elseif vehicle and o.tail and not o.safe and not o.bump and o.gap>max(12,self.speed*1.8)
            and o.gap>o.closest+4 and self.speed<=(o.velocity or 0) then
            o.safe=true self:say("safeGap")
        end
    end
    if self.workZone and self.distance>self.workZone then self.workZone=nil end
    for _,car in ipairs(self.objects) do
        if car.speed>0 and not car.passed and car.gap < -2*car.half-6 then
            car.passed=true
            if not car.bump and car.tail and not car.depart and abs(self.x-car.x)>1.75 then self:say("passCar") end
        end
    end
    if self.speed*3.6>self.limit+1 then
        self.fast=(self.fast or 0)+dt
        if self.fast>.85 and not self.fastWarn and t>=(self.speedReady or 0) then
            self.speedReady=t+9
            self.fastWarn=t self:fault("speed")
        end
    elseif self.speed*3.6<=self.limit-1 then
        if self.fastWarn and t-self.fastWarn>2 and self.speed>4 then self:corrected("speed","speedGood","fixedSpeed") end
        self.fast,self.fastWarn=0,nil
    end
end

function Road:step(dt,turn,gas,brake)
    if self.result then return end
    if turn~=0 and turn~=self.lastTurn then self:change(turn) end
    self.lastTurn=turn
    if brake and not self.braking and self.speed>10 and not self.walker
        and not (self.light and self.light.d-self.distance<28) then self:say("hardBrake") end
    self.braking=brake
    local left=min(dt,.15)
    while left>0 and not self.result do
        local h=min(left,1/60)
        left=left-h
        self.time=self.time+h
        self.hold,self.shake,self.alert=max(0,self.hold-h),max(0,self.shake-h),max(0,self.alert-h)
        local m=self.move
        if m then
            m.t=min(1,m.t+h*min(1/Road.mergeTime,self.speed/10))
            local f=m.t
            self.x=m.from+(m.to-m.from)*f*f*(3-2*f)
            self.steer=.19*m.side*math.sin(2*math.pi*f)
            self.yaw=-.145*m.side*math.sin(math.pi*f)
            if f>=1 then
                if m.clean then
                    self.good=self.good+1
                    self:credit(3)
                    self:corrected("lane","goodSignal","fixedLane")
                end
                self.move,self.steer,self.yaw=nil,0,0
                self.signal=0
            end
        end
        if self.signal~=0 and not self.move and not self.reminded and self.time-self.blinkAt>8 then
            self.reminded=true self:say("leftOn")
        end
        local w=self.walker
        local stop=self.hold>0 or self.blocked or (w and w.saved and not w.done)
        self.speed=stop and 0 or clamp(self.speed+h*(brake and -Road.decel or gas and Road.accel or -1.6),0,Road.topSpeed)
        if self.speed>1 and not self.started then
            self.started=true
            self:say(self.briefed and "start" or self.goal.voice)
        end
        local l=self.light
        self.distance=min(Road.length,self.distance+h*self.speed)
        self.z=3.46-self.distance
        self:updateWorld(h)
        self:hazards(h)
        if l then self:checkLight(l) end
        if self.distance>=Road.length then
            self.speed=0
            self.result={pass=true,mastered=self.progress>=self.goal.target,score=max(0,100-self.loss),title="到站了，歇会儿"}
            self:say(self.loss==0 and self.result.mastered and "finishGood" or "finishRough")
        end
    end
end

return Road
