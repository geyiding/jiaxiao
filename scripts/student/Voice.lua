local Lines=require("student/VoiceLines")
local Voice={}
Voice.__index=Voice
local urgent={right=true,left=true,straight=true,stop=true,hold=true,prepare=true,
    tightL=true,tightR=true,wrongL=true,wrongR=true,badshift=true}

function Voice.new(scene)
    local source=scene:CreateChild("Driving dialogue"):CreateComponent("SoundSource")
    source:SetSoundType(SOUND_EFFECT)
    return setmetatable({source=source,bags={},last={},clock=0},Voice)
end

function Voice:stop()
    self.source:Stop()
    if self.game then self.game.talking=nil end
    self.key,self.line=nil,nil
end

function Voice:pick(key)
    local bag=self.bags[key]
    if not bag or #bag==0 then
        bag={}
        for i,line in ipairs(Lines[key]) do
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
        self.game,self.idle,self.eventId=g,0,nil
    end
    self.clock=self.clock+dt
    self.idle=g.speed==0 and self.idle+dt or 0
    if not prefs.cues then
        if self.key then self:stop() end
        return
    end
    local key=g:cue(true)
    local event=key==g.event and g.time<g.untilTime
    if self.idle>6 and not event and not g.result and not g.info.inside then
        key=self.idle>15 and "rush" or "idle"
    end
    local changed=key~=self.key
    local live=event and self.eventId~=g.eventId
    local finished=self.clock>=(self.ends or 0)
    local interrupt=changed and (urgent[key] or g.result)
    if live and (key=="coach" or key=="rear" or key=="rearWang" or key=="reverse" or key=="forward"
        or key=="brake" or (key:sub(1,4)=="horn" and (self.clock>=(self.hornReady or 0)))) then
        interrupt=true
    end
    if not self.key or interrupt or (finished and not g.result and
        (live or (self.clock>=self.nextLine and (changed or not event)))) then
        local line=self:pick(key)
        if key:sub(1,4)=="horn" then self.hornReady=self.clock+1.4 end
        self.source:Stop()
        self.line,self.key,self.eventId=line,key,g.eventId
        local duration=math.max(1,utf8.len(line.text)*.2)
        if prefs.sound then
            local path="audio/coach/"..line.id..".ogg"
            local clip=cache:GetResource("Sound",path)
            if clip and clip.length>0 then
                self.source:Play(clip,0,.86)
                duration=clip.length
            end
        end
        self.ends=self.clock+duration
        self.nextLine=self.ends+(urgent[key] and .45 or (self.idle>6 and 2.8 or 1.2))
    end
    g.talking=self.clock<self.ends and self.line.who or nil
end

return Voice
