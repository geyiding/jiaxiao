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
    local urgentNow=urgent[key] and changed and key~=self.key
    local interrupt=urgentNow or (changed and g.result)
    -- 普通闲聊只在上一句完整播完后切换；只有方向、刹车等关键口令可以打断。
    local priority=live and (key=="coach" or key=="rear" or key=="rearWang" or key=="reverse" or key=="forward"
        or key=="brake")
    if live and key:sub(1,4)=="horn" and self.clock>=(self.hornReady or 0) then
        interrupt=true
    end
    -- 普通闲聊不抢话：一句完整播完后再切；口令与新对话事件仍可立即进入。
    if live and key~=self.key and key~="start" and key~="idle" and key~="rush" then
        interrupt=true
    end
    if not self.key or interrupt or (finished and (priority or self.clock>=self.nextLine and (live or changed or not event))) then
        local line=self:pick(key)
        if key:sub(1,4)=="horn" then self.hornReady=self.clock+1.4 end
        self.source:Stop()
        self.line,self.key,self.eventId=line,key,g.eventId
        local duration=math.max(1,utf8.len(line.text)*.2)
        if prefs.sound then
            local coach=line.who=="张教练"
            local path=coach and ("audio/coach/mp3/"..line.id..".mp3") or ("audio/coach/"..line.id..".ogg")
            local clip=cache:GetResource("Sound",path)
            if clip and clip.length>0 then
                local rate=clip:GetFrequency()
                self.source:Play(clip,rate,0.86)
                duration=clip.length
            end
        end
        self.ends=self.clock+duration
        self.nextLine=self.ends+(urgent[key] and .45 or (self.idle>6 and 2.8 or 1.2))
    end
    g.talking=self.clock<self.ends and self.line.who or nil
end

return Voice
