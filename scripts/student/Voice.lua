local Lines=require("student/VoiceLines")
local RoadLines=require("student/RoadLines")
local Voice={}
local praise={redGood=true,pedGood=true,goodSignal=true,speedGood=true,passCar=true,safeGap=true}
Voice.__index=Voice
local urgent={right=true,left=true,straight=true,tightL=true,tightR=true,stop=true}
local social={coach=true,rear=true,rearWang=true,horn=true,brake=true}

function Voice.new(scene)
    local source=scene:CreateChild("Driving dialogue"):CreateComponent("SoundSource")
    source:SetSoundType(SOUND_EFFECT)
    return setmetatable({source=source,bags={},last={},clock=0},Voice)
end

function Voice:stop()
    self.source:Stop()
    if self.game then self.game.talking=nil end
    self.line,self.key,self.reaction=nil,nil,nil
end

function Voice:pick(key)
    local bag=self.bags[key]
    if not bag or #bag==0 then
        bag={}
        for i,line in ipairs(RoadLines[key] or Lines[key]) do
            local j=math.random(i)
            bag[i]=bag[j]
            bag[j]=line
        end
        if #bag>1 and bag[#bag]==self.last[key] then bag[1],bag[#bag]=bag[#bag],bag[1] end
        self.bags[key]=bag
    end
    local line=table.remove(bag)
    self.last[key]=line
    return line
end

function Voice:update(g,prefs,dt)
    if self.game~=g then
        self:stop()
        self.game,self.eventId,self.result=g,nil,nil
        self.previous,self.ready,self.quiet,self.socialReady,self.ends=nil,{},0,0,nil
        self.praiseReady=0
    end
    self.clock=self.clock+dt
    local now=self.clock
    if g.road then
        local event=g.pending
        g.pending=nil
        if self.line and (now>=self.ends or not prefs.cues) then self:stop() end
        if not event or not prefs.cues then return end
        local key,p=event.key,event.priority
        if praise[key] and now<self.praiseReady then return end
        if g.result and self.line and (self.key=="bumpFast" or self.key=="bumpSoft") then return end
        if key=="bumpSoft" and self.line then return end
        if p<5 and now<(self.ready[key] or 0) then return end
        -- A fresh correction gets a shorter pause than banter. Neither queues up.
        local ready=p==3 and self.ends and self.ends+.55 or self.quiet
        if p<4 and (self.line or now<ready) then return end
        if p==4 and self.line and self.priority>=4 and key~="rider" and key~="pedWarn" and key~="redWarn" then return end
        self.priority=p
        self:play(g,prefs,key)
        self.quiet=self.ends+(p>=4 and 1.3 or 2.6)
        if praise[key] then self.praiseReady=self.ends+12 end
        self.ready[key]=now+(praise[key] and 55 or p>=4 and 6 or 15)
        return
    end
    local key=g:cue(true)
    local fresh=g.eventId~=self.eventId
    local changed=self.previous~=key
    self.previous,self.eventId=key,g.eventId
    if self.line and (now>=self.ends or not prefs.cues) then self:stop() end

    -- Consume events even while muted or busy. Never replay stale advice.
    if g.result then
        if self.result==g.result then return end
        self.result=g.result
        if self.key=="stop" and g.result.pass then return end
    elseif urgent[key] then
        if not changed or now<(self.ready[key] or 0) then return end
        if key~="stop" and self.key=="stop" then return end
    else
        if not key or not fresh or self.line or now<self.quiet then return end
        if social[key] and now<(self.socialReady or 0) then return end
        if now<(self.ready[key] or 0) then return end
        if key=="forward" and not g.backed then return end
        if key=="reverse" and (g.adjusted or 0)<.25 then return end
        if key=="brake" and (g.info.inside or g.info.nose>-.9) then return end
    end
    if not prefs.cues then return end

    self:play(g,prefs,key)
    self.quiet=self.ends+3
    self.ready[key]=now+(key=="stop" and 1.8 or urgent[key] and 3 or 12)
    if social[key] then self.socialReady=now+18 end
end

function Voice:play(g,prefs,key)
    self:stop()
    local line=self:pick(key)
    self.line,self.key,g.talking=line,key,line.who
    if g.road and line.who=="张教练" then
        local repeatFault=key:sub(1,5)=="again"
        local fixed=key:sub(1,5)=="fixed"
        self.reaction=repeatFault and "摇头" or fixed and "点头" or nil
        g.coachMotion,g.motionAt=self.reaction,g.time
    end
    local duration=line.duration
    if prefs.sound then
        local clip=cache:GetResource("Sound","audio/coach/"..line.id..".ogg")
        if clip and clip.length>0 then
            self.source:Play(clip,clip:GetFrequency(),.86)
            duration=clip.length
        end
    end
    self.ends=self.clock+duration
end

return Voice
