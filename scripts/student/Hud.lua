local UI=require("urhox-libs/UI")
local Art=require("game/Art")
local Road=require("student/Road")
local Hud=UI.Widget:Extend("StudentHud")
local min,max=math.min,math.max
local ink={18,32,42,247}
local white={249,251,252}
local gold={255,206,56}
local grey={180,201,212}
local mint={101,234,206}
local coral={255,124,91}
local Controls=require("student/Controls")
local viewIds={1,2,0,3,4,5}
local hazardNames={car="前车",bus="公交靠站",cone="施工绕行",barrier="施工绕行"}
local guideSteps={
    {"gas","按住黄色油门","先起步，练一次右变道","W",1},
    {"view3","看右后视镜","车已暂停，确认右边有没有车","3",2},
    {"view0","看回前方","点方向盘图标，回到驾驶位","0",3},
    {"blinkR","打开右转向灯","点绿色右箭头，告诉后车你要变道","E",4},
    {"blinkR","等转向灯闪两下","留点时间，让后车看见你","",4},
    {"right","点白色右箭头","向右变一条车道","D",5},
    {"right","正在向右变道","车身回正后再刹车","",5},
    {"brake","按住红色刹车","把车停稳，完成热身","S",6},
}

local controls={{"seat","座椅高度"},{"left","左镜俯角"},{"center","内镜俯角"},{"right","右镜俯角"}}
local function rect(v,x,y,w,h,c,r)
    nvgBeginPath(v)
    nvgRoundedRect(v,x,y,w,h,r or 6)
    nvgFillColor(v,Art.col(c))
    nvgFill(v)
end
local function label(v,x,y,str,size,c,left)
    x=math.floor(x)
    y=math.floor(y)
    Art.TextPlain(v,x,y,str,size,c or white,1,left and (NVG_ALIGN_LEFT+NVG_ALIGN_MIDDLE) or nil)
end
local function line(v,x,y,a,b,c,t)
    nvgBeginPath(v)
    nvgMoveTo(v,x,y)
    nvgLineTo(v,a,b)
    nvgStrokeWidth(v,t)
    nvgStrokeColor(v,Art.col(c))
    nvgStroke(v)
end
function Hud:Init(props)
    self.game=props.game
    self.zones={}
    UI.Widget.Init(self,{width="100%",height="100%",pointerEvents="none"})
end

function Hud:zone(id,x,y,w,h)
    self.count=self.count+1
    local hit=self.zones[self.count] or {}
    hit.id,hit.x,hit.y,hit.w,hit.h=id,x,y,w,h
    self.zones[self.count]=hit
end
function Hud:hit(x,y)
    if not self.count then return end
    x,y=x/self.unit,y/self.unit
    for j=self.count,1,-1 do
        local z=self.zones[j]
        if x>=z.x and x<z.x+z.w and y>=z.y and y<z.y+z.h then return z.id end
    end
end

local Skin=require("student/SchoolUI")
local Numbers=require("student/NumberFont")
local title=Skin.text
local dark={35,40,55}
local mocha={106,78,57}
local redInk={178,53,32}
local greenInk={17,114,79}

function Hud:button(v,id,x,y,w,h,str,active)
    self.skin:button(v,id,x,y,w,h,str,active)
end

function Hud:menu(v,w,h)
    local sk,app=self.skin,self.game
    local compact=w<530
    local a=min(w-18,582)
    local height=compact and min(500,h-38) or 424
    local x,y=(w-a)*.5,(h-height)*.5+10+sk:lift("pause")
    local cx=w/2
    sk:panel(v,"dash",x,y,a,height,31)
    sk:header(v,cx,y-22,"练车暂停")
    self:icon(v,"pause","close",x+a-47,y-7,48,48)
    local inset=compact and 21 or 29
    local start=x+inset
    local content=a-2*inset
    local top=y+42
    sk:toggle(v,"cues",start+3,top,app.prefs.cues,"口令")
    sk:toggle(v,"sound",start+content-108,top,app.prefs.sound,"声音")
    if not compact then
        sk:draw(v,"settings",cx-13,top+8,26,26)
        sk:draw(v,"divider",cx-94,top+17,69,8,true)
        sk:draw(v,"divider",cx+25,top+17,69,8,true)
    end
    local leftWidth=compact and content or content*.41
    local courseY=y+94
    for i,str in ipairs(Road.lessons) do
        local active=i==app.g.lesson
        local completed=app.prefs.completed[tostring(i)]
        local id="lesson"..i
        local ww=compact and (leftWidth-10)/3 or leftWidth
        local xx=start+(compact and (i-1)*(ww+5) or 0)
        local yy=courseY+(compact and 0 or (i-1)*74)
        local hh=compact and 76 or 66
        self:zone(id,xx,yy,ww,hh)
        if sk:pressed(id) then yy=yy+3 end
        sk:strip(v,active and "tabGold" or "tabDark",xx,yy,ww,hh)
        local tx=xx+ww/2
        if not compact then
            sk:draw(v,completed and "check" or "pin",xx+15,yy+15,30,34)
            tx=tx+14
        end
        title(v,tx,yy+hh*.34,str,compact and 15 or 18,active and dark or white,false,true)
        title(v,tx,yy+hh*.67,Road.goals[i].name,compact and 12 or 14,active and mocha or grey)
        if completed and compact then sk:draw(v,"check",xx+ww-19,yy-3,21,21) end
    end
    local ax=compact and start or start+leftWidth+19
    local aw=start+content-ax
    local ay=compact and courseY+79 or courseY
    local rh=compact and min(55,(height-280)/4) or 52
    sk:panel(v,"well",ax,ay,aw,rh*4+6,17)
    for i,pair in ipairs(controls) do
        local key,yy=pair[1],ay+3+(i-1)*rh+rh/2
        local value=app.prefs[key]
        title(v,ax+13,yy,pair[2],15,white,true,true)
        title(v,ax+90,yy,value>0 and "+"..value or tostring(value),15,gold,false,true)
        sk:adjust(v,key,ax+104,yy-21,aw-113,value)
    end
    local foot=y+height-82
    if app.saveFailed then title(v,cx,foot-13,"调整仅本局有效",14,coral,false,true) end
    local bw=(content-14)*.29
    self:button(v,"guide",start,foot,bw,54,"教学",false)
    self:button(v,"reset",start+bw+7,foot,bw,54,"重练",false)
    self:button(v,"pause",start+2*bw+14,foot,content-2*bw-14,54,"继续",true)
end

local fixes={lane="这回知道先看镜打灯了",redRun="这回知道等红灯了",speed="后来总算肯松油门了",pedSave="后来你比我先踩刹车了"}
function Hud:result(v,w,h)
    local g,sk=self.game.g,self.skin
    local r=g.result
    local compact=w<490
    local a=min(w-16,524)
    local height=compact and min(420,h-108) or 365
    local cx=w/2
    local x,y=(w-a)/2,(h-height)/2-8+sk:lift(r)
    sk:panel(v,"paper",x,y,a,height,33)
    sk:header(v,cx,y-22,"练车成绩单")
    local left,inner=x+26,a-52
    local hero=compact and 71 or 103
    local pop=min(1,sk.elapsed/.25)
    local shift=math.sin(pop*math.pi)*5
    sk:draw(v,r.mastered and "steeringCup" or "car",left+4,y+40-shift,hero,89)
    local markX=compact and cx-7 or cx-19
    local score=tostring(r.score)
    local fs=compact and 46 or 66
    local maxWidth=compact and a-257 or 143
    local scoreW=Numbers.Measure("crit",score,fs)
    fs=fs*min(1,maxWidth/scoreW)
    scoreW=Numbers.Draw(v,"crit",score,markX-10,y+80,fs)
    title(v,markX+scoreW*.5+4,y+90,"分",compact and 16 or 20,dark,false,true)
    local flagX=compact and x+a-72 or x+a-115
    local fw=compact and 94 or 142
    sk:strip(v,r.mastered and "success" or "warning",flagX-fw/2,y+47,fw,39)
    title(v,flagX,y+66,r.mastered and "已掌握" or "再练练",17,white,false,true)
    title(v,flagX,y+102,g.goal.name.." "..g.progress.."/"..g.goal.target,compact and 12 or 16,dark,false,true)
    local statsY=y+141
    local function stat(col,icon,text)
        local tx=left+(col-.5)*inner/3
        local sz=compact and 13 or 16
        local pad=compact and 20 or 26
        local offset=tx-(Art.TextWidth(text,sz)+pad+4)/2
        sk:draw(v,icon,offset,statsY-pad/2,pad,pad)
        title(v,offset+pad+4,statsY,text,sz,dark,true,true)
    end
    stat(1,"pin",Road.length.." 米")
    stat(2,"next","变道 "..g.changes.." 次")
    stat(3,"timer",string.format("%.0f 秒",g.time))
    local counts,issues={},{}
    for _,s in ipairs(g.history) do
        if not counts[s] then issues[#issues+1]=s end
        counts[s]=(counts[s] or 0)+1
    end
    local top={}
    for i=1,min(3,#issues) do top[i]=issues[i].." ×"..counts[issues[i]] end
    local note=fixes[g.lastFix] or (g.faults==0 and (r.mastered and "这趟我都快坐困了" or "分数不错，功课还没交齐")
        or ("张教练的小本本  ·  记了 "..g.faults.." 笔"))
    local detail=g.faults==0 and "全程没有扣分" or table.concat(top,"   ")
    local ny=y+164
    local nh=compact and min(98,height-318) or 79
    sk:panel(v,"sand",left,ny,inner,nh,19)
    local noteX=compact and cx or cx+25
    if not compact then sk:draw(v,"tasks",left+16,ny+12,46,54) end
    title(v,noteX,ny+nh*.34,note,compact and 16 or 18,dark,false,true)
    title(v,noteX,ny+nh*.69,detail,min(16,(inner-(compact and 28 or 102))/Art.TextWidth(detail,1)),
        g.faults>0 and redInk or greenInk,false,true)
    local hint=r.mastered and ("下一课  ·  "..Road.goals[g.lesson%3+1].name) or g.goal.tip
    local best=self.game.prefs.roadBest[tostring(g.lesson)] or r.score
    local record=self.game.saveFailed and "本次未保存" or "最佳 "..best.." 分"
    local yy=ny+nh+19
    if compact then
        title(v,cx,yy,hint,15,dark,false,true)
        title(v,cx,yy+25,record.."    副刹 "..g.brakes.." 次",14,mocha)
    else
        title(v,left+5,yy,hint,15,dark,true,true)
        title(v,x+a-116,yy,record.."    副刹 "..g.brakes.." 次",14,mocha)
    end
    local by=y+height-81
    local bw=(inner-12)/2
    self:button(v,"reset",left,by,bw,55,compact and "再练" or "再跑一趟",not r.mastered)
    self:button(v,"next",left+bw+12,by,bw,55,"换条街",r.mastered)
    self:speech(v,w,h,y+height+3)
end


function Hud:practice(v,w,h)
    local app=self.game
    local page=app.page
    local step=guideSteps[page]
    local wide=w>=720
    self:driveKeys(v,w,h)
    self:viewTabs(v,w)
    local target
    for i=1,self.count do
        if self.zones[i].id==step[1] then target=self.zones[i] end
    end
    local x,y,bw,bh=target.x,target.y,target.w,target.h
    -- Only the highlighted control and skip can receive touches in the drill.
    self.count=0
    if page~=5 and page~=7 then self:zone(step[1],x,y,bw,bh) end
    if page==2 or page==3 then
        local mirror=app.view.mirrors[3]
        if mirror.visible then
            self:zone("view3",(mirror.x-mirror.w/2)/self.unit,(mirror.y-mirror.h/2)/self.unit,
                mirror.w/self.unit,mirror.h/self.unit)
        end
    end
    local pad=3+1.8*math.sin(app.pageTime*5)
    for _,sx in ipairs({-1,1}) do
        for _,sy in ipairs({-1,1}) do
            local x0=x+bw*.5+sx*(bw*.5+pad)
            local y0=y+bh*.5+sy*(bh*.5+pad)
            line(v,x0-sx*12,y0,x0+sx*1.5,y0,gold,3)
            line(v,x0,y0,x0,y0-sy*12,gold,3)
        end
    end
    local card=min(342,w-26)
    local top=wide and h-139 or h-259
    if wide then card=min(card,w-410) end
    local left=(w-card)*.5
    self.skin:strip(v,"status",12,12,124,41)
    label(v,74,32,"上路热身   "..step[5].." / 6",15,gold)
    self:button(v,"skip",144,12,93,41,"跳过",false)
    self.skin:panel(v,"dash",left,top-5,card,120,20)
    local key=step[4]
    title(v,w/2-(key~="" and 17 or 0),top+29,step[2],21,gold,false,true)
    if key~="" then
        local kx=w/2+utf8.len(step[2])*10-5
        self.skin:draw(v,"squareDark",kx-2,top+14,31,30)
        label(v,kx+13,top+29,key,16,white)
    end
    label(v,w/2,top+60,step[3],min(16,(card-44)/utf8.len(step[3])),white)
    local ratio=page==1 and app.g.speed/4.1 or page==5 and app.pageTime/Road.signalDelay
        or page==7 and (app.g.move and app.g.move.t or 1) or page==8 and 1-app.g.speed/4.6 or 0
    for i=1,6 do
        local xx=w/2-96+(i-1)*33
        self.skin:draw(v,i<step[5] and "progressGreen" or "blackSlot",xx,top+81,27,9,true)
        if i==step[5] then self.skin:draw(v,"progressGold",xx,top+81,27*max(.18,min(1,ratio)),9,true) end
    end
end

function Hud:speech(v,w,h,row)
    local app=self.game

    local current=app.voice.line
    if not current then return end
    local who,words=current.who,current.text
    local reserve=(w>=720 and not app.g.result) and 424 or 28
    local width=min(w-reserve,math.max(258,119+utf8.len(words)*17))
    local x,y=(w-width)*.5,row+2
    if app.mode==0 and not app.g.result then
        local horn=app.view.horn
        if (horn.y+.55*horn.width)/self.unit>y-11 then
            local left=(horn.x+.62*horn.width)/self.unit+6
            local right=w-211
            if right-left>290 then
                width=min(width,right-left)
                x=(left+right-width)/2
            else
                y=horn.y/self.unit-92
            end
        end
    end
    local reaction=app.voice.reaction
    local variant=who~="张教练" and "passenger" or (reaction=="点头" or app.voice.key=="finishGood") and "praise"
        or (reaction=="摇头" or app.g.alert>0) and "angry" or "coach"
    local start=variant=="angry" and 35 or 18
    local stop=variant=="praise" and 42 or 16
    local c=variant=="passenger" and mocha or variant=="praise" and mint or gold
    local baseline=y+18
    self.skin:strip(v,variant,x,y-7,width,61)
    local wiggle=0
    if reaction then
        local elapsed=app.g.time-app.g.motionAt
        wiggle=math.sin(elapsed*15)*math.max(0,1-elapsed)*4
    end
    title(v,x+start+(reaction=="摇头" and wiggle or 0),baseline+(reaction=="点头" and wiggle or 0),
        who,15,c,true,true)
    local offset=start+utf8.len(who)*15+10
    local size=min(17,(width-offset-stop)/Art.TextWidth(words,1))
    title(v,x+offset,baseline,words,size,variant=="passenger" and dark or white,true,true)
end

function Hud:icon(v,id,key,x,y,w,h,active,dim)
    local down=self.game.held[id]
    if not down then
        for _,touch in pairs(self.game.touches) do if touch==id then down=true break end end
    end
    self:zone(id,x,y,w,h)
    if active then self.skin:panel(v,"tabGold",x,y,w,h,10) end
    local pad=active and 4 or 2
    if down then pad=pad+math.min(w,h)*.05 end
    self.atlas:draw(v,key,x+pad,y+pad+(down and 2 or 0),w-2*pad,h-2*pad,down and 200 or dim)
end

function Hud:viewTabs(v,w)
    local compact=w<720
    local width=compact and min(344,w-20) or min(348,w*.36)
    local cell=width/6
    local x,y=compact and (w-width)/2 or w-width-12,compact and 72 or 12
    for i,id in ipairs(viewIds) do
        local key="view"..id
        self:icon(v,key,key,x+(i-1)*cell,y,cell,46,id==self.game.mode)
    end
    return compact and w-10 or x-10
end

function Hud:driveKeys(v,w,h)
    local g=self.game.g
    local wide=w>=720
    local bottom=h-14
    local step=wide and 83 or min(66,(w-42)/5)
    if wide and self.game.mode==0 then
        local mirror=self.game.view.mirrors[1]
        local room=bottom-(mirror.y+mirror.h/2)/self.unit
        step=min(step,max(54,(room-9)*.60))
    end
    local flash=(g.hazard or g.signal~=0) and (g.time-g.blinkAt)%.72<.43
    for i,id in ipairs({"left","right"}) do
        local x=12+step*(i-1)
        local side=i==1 and -1 or 1
        local blink=i==1 and "blinkL" or "blinkR"
        local selected=g.hazard or g.signal==side
        local lit=selected and flash
        local bh=wide and max(40,math.floor(step*.67)) or 54
        local by=bottom-step-bh-3
        self:icon(v,id,id,x,bottom-step,step,step)
        self:icon(v,blink,blink,x+(step-bh)/2,by,bh,bh,false,not lit and 153 or nil)
        if selected then
            self.skin:draw(v,lit and "progressGreen" or "blackSlot",x+step*.34,by+bh-3,step*.32,5,true)
        end
    end
    local gasW=wide and 80 or step
    local brakeW=wide and 105 or step*1.28
    local gx=w-12-gasW
    local bx=gx-7-brakeW
    local gasH=gasW*1.56
    local brakeH=brakeW*.77
    self:icon(v,"gas","gas",gx,bottom-gasH,gasW,gasH)
    self:icon(v,"brake","brake",bx,bottom-brakeH,brakeW,brakeH)
    if self.game.mode~=0 then return end
    local view=self.game.view
    local x,y=view.horn.x/self.unit,view.horn.y/self.unit
    -- The visible button stays within the padded hub. Its touch area is larger.
    local size=min(54,view.horn.width/self.unit)
    local press=self.game.touches
    local down=false
    for _,id in pairs(press) do if id=="horn" then down=true break end end
    local r=max(23,size*.58)
    self:zone("horn",x-r,y-r,2*r,2*r)
    if down then size=size*.89 end
    self.atlas:draw(v,"horn",x-size/2,y-size/2,size,size,down and 190 or nil)

    local m=view.mirrors[2]
    local hx=m.x/self.unit
    local hy=max(3,(m.y-m.h*.5)/self.unit-51)
    self:icon(v,"hazard","hazard",hx-24,hy,48,45,false,
        g.hazard and not flash and 100 or (not g.hazard and 212 or nil))

    -- A small luminous windshield readout, clear of both lane centre and mirror glass.
    local pos=view.hud
    local px,py=pos.x/self.unit,pos.y/self.unit
    local speed=math.floor(g.speed*3.6+.5)
    local hue=g.speed*3.6>g.limit+1 and {255,183,93} or {183,255,246}
    local shade={13,38,47,214}
    local factor=wide and 1 or .78
    nvgSave(v)
    nvgTranslate(v,px,py)
    nvgScale(v,factor,factor)
    local glow=nvgRadialGradient(v,0,0,10,45,nvgRGBA(3,30,44,108),nvgRGBA(3,30,44,0))
    nvgBeginPath(v)
    nvgCircle(v,0,0,54)
    nvgFillPaint(v,glow)
    nvgFill(v)
    for _,offset in ipairs({-1,1}) do
        label(v,offset,-5,tostring(speed),33,shade)
        label(v,0,-5+offset,tostring(speed),33,shade)
    end
    label(v,0,-5,tostring(speed),33,hue)
    label(v,0,19,"km/h",14,shade)
    label(v,0,18,"km/h",14,hue)
    line(v,-37,0,-25,0,hue,2)
    line(v,25,0,37,0,hue,2)
    nvgRestore(v)
end

function Hud:driving(v,w,h)
    local app=self.game
    local g=app.g
    local wide=w>=720
    local cx=w/2
    if app.mode<4 then
        for i,m in ipairs(app.view.mirrors) do
            if m.visible and (app.mode==0 or app.mode==i) then
                self:zone("view"..i,(m.x-m.w/2)/self.unit,(m.y-m.h/2)/self.unit,m.w/self.unit,m.h/self.unit)
            end
        end
    end
    if app.mode==0 then
        local p=app.view.screen
        self:zone("screen",p.x/self.unit,p.y/self.unit,p.w/self.unit,p.h/self.unit)
    end
    local right=self:viewTabs(v,w)
    self:icon(v,"pause","pause",10,8,55,55)
    local tw=wide and min(w*.17,186) or min(159,w*.35)
    self.skin:panel(v,"steel",70,10,tw,52,13)
    self:zone("pause",70,10,tw,52)
    local goal=g.goal.name.."  "..g.progress.."/"..g.goal.target
    label(v,70+tw/2,25,goal,min(16,(tw-8)/utf8.len(goal)),g.progress==g.goal.target and mint or white)
    self.atlas:progress(v,80,39,tw-20,g.distance/Road.length)

    local message,color,sub="",white,""
    local light=g.light
    local ahead=g.ahead
    local state
    local gapToBump=Road.bump-g.distance
    local merge=ahead and ahead.gap<Road.mergeNotice and
        (ahead.kind~="car" or ahead.stalled) and ahead.gap>0
    if g.blocked then message,color="前路被挡",coral
    elseif g.walker and not g.walker.done then
        local gap=g.walker.d-g.distance
        message,color=(g.walker.saved and "副刹已介入" or gap<35 and "停车让行" or "学校慢行").."  "..math.ceil(gap).." 米",gold
    elseif g.limit==Road.schoolLimit then message,color="学校慢行   "..g.limit.." km/h",gold
    elseif merge and (not light or light.d-g.distance>ahead.gap) then
        local name=(ahead.stalled or ahead.breakdown) and "故障车" or hazardNames[ahead.kind]
        message=name.."  "..math.ceil(ahead.gap).." 米"
        color=ahead.gap<20 and coral or gold
    elseif g.schoolAhead and not g.walker then
        message,color="前方学校   限速 "..Road.schoolLimit,gold
    elseif gapToBump>0 and gapToBump<=Road.bumpNotice then
        message,color="减速带  "..math.ceil(gapToBump).." 米",gold
    elseif light and light.d-g.distance<=70 then
        state=light.state
        color=state=="red" and coral or state=="yellow" and gold or mint
        message=light.remain.."秒   "..math.ceil(light.d-g.distance).."米"
    elseif ahead and ahead.gap<52 then
        message=hazardNames[ahead.kind].."  "..math.max(0,math.ceil(ahead.gap)).." 米"
        color=ahead.gap<12 and coral or gold
    else message="距终点  "..math.ceil(Road.length-g.distance).." 米" end
    if wide and app.mode==0 then
        right=min(right,app.view.mirrors[2].x/self.unit-34)
    end
    local sw=min(state and 210 or 179,right-80-tw)
    local sx=min(right-sw,max(80+tw,cx-sw/2))
    self.skin:strip(v,"status",sx,12,sw,46)
    local lamps=state and min(85,sw*.41) or 0
    if state then self.atlas:lights(v,sx+5,35-lamps*51/241,lamps,state) end
    label(v,sx+(sw+lamps)/2,35,message,min(18,(sw-lamps-8)/(utf8.len(message)*(state and .61 or .92))),color)
    self:driveKeys(v,w,h)
    local row=wide and h-60 or h-194
    self:speech(v,w,h,row)
    local sy=wide and 68 or 124
    local subX=wide and min(cx,right-136) or cx
    if g:canRetry() then
        self:button(v,"retry",subX-83,sy,166,42,"退回路段再试",true)
    elseif g.noticeUntil and g.time<g.noticeUntil then sub=g.notice
    elseif g.hintUntil and g.time<g.hintUntil then sub=g.hint
    elseif g.walker and not g.walker.done and g.walker.start then
        sub=g.walker.rider and "等骑车人通过" or "等行人通过"
    elseif gapToBump>0 and gapToBump<=Road.bumpNotice and not merge then
        sub=g.speed*3.6>20 and "松油门，降到 20 km/h" or "保持在 20 km/h 以内"
    elseif g.earnedUntil and g.time<g.earnedUntil then sub=g.progress==g.goal.target and "本课目标已达成" or "做对一次，继续保持"
    elseif g.hazard then sub="双闪已开"
    elseif not g.started and g.signal==0 and app.mode==0 then sub="本课  ·  "..g.goal.tip
    elseif g.signal~=0 and not g.move then
        sub=g.time-g.blinkAt<Road.signalDelay and "转向灯已开，稍等一下" or "确认安全后，点同侧箭头变道"
    end
    if sub=="" and merge and not g.move and not g:canRetry() and (not light or light.d-g.distance>ahead.gap) then
        sub=g.lane==0 and "减速，看镜后打灯绕行" or (g.lane>0 and "减速，先看左镜" or "减速，先看右镜")
    end
    if sub~="" then
        local warning=g.noticeUntil and g.time<g.noticeUntil
        local earned=g.earnedUntil and g.time<g.earnedUntil and not warning
        local width=min(w-32,max(144,68+Art.TextWidth(sub,15)))
        self.skin:strip(v,warning and "warning" or earned and "success" or "metalPlate",subX-width/2,sy,width,37)
        title(v,subX,sy+18,sub,15,white,false,true)
    end
end

function Hud:Render(v)
    local l=self:GetAbsoluteLayout()
    if l.w<2 or l.h<2 then return end
    self.atlas=self.atlas or Controls.new(v)
    self.skin=self.skin or Skin.new(v,self)
    local unit=min(max(1,min(graphics.width/390,graphics.height/710)),1.6,graphics.width/342,graphics.height/490)
    self.unit,self.count=unit,0
    local w,h=graphics.width/unit,graphics.height/unit
    nvgSave(v)
    nvgTranslate(v,l.x,l.y)
    nvgScale(v,l.w/w,l.h/h)
    if self.game.page or (not self.game.g.result and not self.game.paused) then self.skin.state=nil end
    if self.game.page then
        self:practice(v,w,h)
    elseif self.game.paused or self.game.g.result then
        rect(v,0,0,w,h,{9,16,32,161},0)
        if self.game.g.result then self:result(v,w,h) else self:menu(v,w,h) end
    else
        self:driving(v,w,h)
    end
    nvgRestore(v)
end

return Hud
