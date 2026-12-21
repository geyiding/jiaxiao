local UI=require("urhox-libs/UI")
local Art=require("game/Art")
local Practice=require("student/Practice")
local Hud=UI.Widget:Extend("StudentHud")
local min,max=math.min,math.max
local ink={18,32,42,247}
local white={249,251,252}
local gold={255,206,56}
local grey={180,201,212}
local slate={51,73,87}
local mint={101,234,206}
local coral={255,124,91}
local views={"左镜","内镜","前方","右镜","副驾","回头"}
local viewIds={1,2,0,3,4,5}
local guideSteps={
    {"01  先认按钮","右下看挡位，R 是倒车；点换挡，再轻点油门。","左下两颗方向键控制车头，刹车随时能停。"},
    {"02  看镜子也看路","点左右外镜，确认车身两边的线；看完点前方回来。","中控屏倒挡影像能看车尾，点屏幕切换俯视图。"},
    {"03  入库别着急","倒车入库时先直退，等看清库角再打方向。","轮到回正就慢慢回，车尾进线就踩刹车停稳。"},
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
local function arrow(v,x,y,s)
    line(v,x-5*s,y-10,x+5*s,y,white,4)
    line(v,x+5*s,y,x-5*s,y+10,white,4)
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

function Hud:button(v,id,x,y,w,h,str,active)
    self:zone(id,x,y,w,h)
    rect(v,x,y,w,h,active and gold or slate)
    label(v,x+w/2,y+h/2,str,15,active and ink or white)
end

function Hud:menu(v,w,h)
    local app=self.game
    local a=min(w-28,374)
    local x,y=(w-a)*.5,(h-457)*.5
    rect(v,x,y,a,457,ink,8)
    label(v,x+17,y+27,"练车暂停",21,white,true)
    self:button(v,"cues",x+a-199,y+9,88,40,app.prefs.cues and "口令 开" or "口令 关",false)
    self:button(v,"sound",x+a-104,y+9,88,40,app.prefs.sound and "声音 开" or "声音 关",false)
    local cw=(a-40)/3
    for i,str in ipairs(Practice.lessons) do
        local xx=x+14+(i-1)*(cw+6)
        self:button(v,"lesson"..i,xx,y+62,cw,47,str,i==app.g.lesson)
        local t=app.prefs.best[tostring(i)]
        label(v,xx+cw/2,y+125,t and string.format("最佳 %.1f 秒",t) or "待通过",12,t and mint or grey)
    end
    line(v,x+16,y+144,x+a-16,y+144,slate,1)
    for i,pair in ipairs(controls) do
        local key,yy=pair[1],y+152+(i-1)*51
        local value=app.prefs[key]
        label(v,x+19,yy+22,pair[2],15,white,true)
        self:button(v,key.."-",x+a-190,yy,46,44,"-",false)
        self:button(v,key.."+",x+a-62,yy,46,44,"+",false)
        for k=-3,3 do rect(v,x+a-105+k*9,yy+15,5,14,k==value and gold or slate,2) end
    end
    label(v,x+16,y+372,app.saveFailed and "调整仅本局有效" or "向阳驾校 · 练习场",13,app.saveFailed and coral or grey,true)
    self:button(v,"guide",x+a-120,y+352,106,35,"重看教学",false)
    self:button(v,"reset",x+14,y+392,(a-35)*.43,49,"重练",false)
    self:button(v,"pause",x+21+(a-35)*.43,y+392,(a-35)*.57,49,"继续练习",true)
end

function Hud:result(v,w,h)
    local g=self.game.g
    local r=g.result
    local a=min(w-28,374)
    local x,y=(w-a)/2,(h-414)/2
    rect(v,x,y,a,414,ink,8)
    label(v,w/2,y+32,r.title,26,r.pass and mint or coral)
    label(v,w/2,y+64,r.reason,16,white)
    local sc=min((a-44)/22,11)
    local cx,cy=w/2,y+207
    rect(v,x+14,y+89,a-28,191,slate)
    for _,l in ipairs(Practice.lines) do
        rect(v,cx+(l[1]-l[3]/2)*sc,cy+(l[2]-l[4]/2)*sc,max(1.6,l[3]*sc),max(1.6,l[4]*sc),
            l[5]==g.info.hit and coral or gold,0)
    end
    for i=2,#g.path do
        local p,q=g.path[i-1],g.path[i]
        line(v,cx+p[1]*sc,cy+p[2]*sc,cx+q[1]*sc,cy+q[2]*sc,mint,3)
    end
    nvgSave(v)
    nvgTranslate(v,cx+g.x*sc,cy+g.z*sc)
    nvgRotate(v,-g.yaw)
    rect(v,-.87*sc,-3.46*sc,1.74*sc,4.4*sc,white,3)
    rect(v,-.72*sc,-2.48*sc,1.44*sc,.83*sc,ink,1)
    rect(v,-.72*sc,-.1*sc,1.44*sc,.5*sc,ink,1)
    nvgRestore(v)
    if g.info.hit then
        for _,l in ipairs(Practice.lines) do
            if l[5]==g.info.hit then
                local dx,dz=l[3]>l[4] and l[3]*sc/2 or 0,l[4]>l[3] and l[4]*sc/2 or 0
                local px,pz=cx+l[1]*sc,cy+l[2]*sc
                line(v,px-dx,pz-dz,px+dx,pz+dz,coral,4)
            end
        end
    end
    local stats=string.format("%.1f 秒     %.1f 米     换挡 %d 次",g.time,g.distance,g.shifts)
    if r.pass then
        local i=g.info
        stats=string.format("左 %.0f cm    右 %.0f cm    车尾 %.0f cm",i.left*100,i.right*100,i.depth*100)
    end
    label(v,cx,y+303,stats,15,white)
    local t=self.game.prefs.best[tostring(g.lesson)]
    local best=self.game.saveFailed and "本局成绩未保存" or (t and string.format("个人最佳 %.1f 秒",t) or "尚未通过")
    local record=r.pass and string.format("本次 %.1f 秒    换挡 %d 次    ",g.time,g.shifts) or (Practice.lessons[g.lesson].."   ")
    label(v,cx,y+330,record..best,13,grey)
    self:button(v,"reset",x+14,y+351,(a-35)*.5,48,"再练一次",not r.pass)
    self:button(v,"next",cx+3.5,y+351,(a-35)*.5,48,"下一项",r.pass)
end

function Hud:speech(v,w,h,row)
    local app=self.game
    if app.page then
        local page=app.page
        local width=min(w-38,420)
        local height=min(h-32,325)
        local x,y=(w-width)*.5,(h-height)*.5
        local progress=app.pageTime or 0
        local t=min(1,progress/.24)
        nvgSave(v)
        nvgGlobalAlpha(v,t)
        rect(v,0,0,w,h,{5,12,19,205},0)
        nvgTranslate(v,w*.5,h*.5)
        nvgScale(v,.88+.12*t,.88+.12*t)
        nvgTranslate(v,-w*.5,-h*.5)
        rect(v,x,y,width,height,ink,15)
        rect(v,x,y,width,8,gold,4)
        label(v,w*.5,y+36,"上车先别急，我说三句",23,white)
        label(v,w*.5,y+67,string.format("新手教学  %d / 3",page),13,mint)
        local steps=guideSteps[page]
        for i,text in ipairs(steps) do
            rect(v,x+20,y+91+(i-1)*54,width-40,45,slate,8)
            label(v,x+34,y+113+(i-1)*54,text,15,white,true)
        end
        for i=1,3 do rect(v,w*.5+(i-2)*20,y+251,11,5,i==page and gold or {89,109,118},3) end
        self:button(v,"skip",x+18,y+height-57,95,40,"先跳过",false)
        if page>1 then self:button(v,"back",x+126,y+height-57,88,40,"上一步",false) end
        self:button(v,"advance",x+width-145,y+height-57,127,40,page==3 and "开始练车" or "下一步",true)
        nvgRestore(v)
        return
    end
    local current=app.voice.line
    if not current or app.voice.clock>app.voice.ends+.75 then return end
    local who,words=current.who,current.text
    local width=min(w-28,84+utf8.len(words)*16)
    local x,y=(w-width)*.5,row+2
    rect(v,x,y,width,40,{8,16,22,211},6)
    label(v,x+12,y+20,who,15,app.g.alert>0 and coral or gold,true)
    label(v,x+68,y+20,words,min(16,(width-78)/utf8.len(words)),white,true)
end

function Hud:viewTabs(v,w,h)
    local width=min(336,w*.37)
    local x=w-width-12
    local y=12
    rect(v,x,y,width,42,{18,32,42,220},7)
    for i,name in ipairs(views) do
        local id=viewIds[i]
        local cell=width/6
        if id==self.game.mode then rect(v,x+(i-1)*cell+2,y+3,cell-4,36,gold,4) end
        label(v,x+(i-.5)*cell,y+21,name,14,id==self.game.mode and ink or white)
        self:zone("view"..id,x+(i-1)*cell,y,cell,42)
    end
end

function Hud:driving(v,w,h)
    local app=self.game
    local g,held=app.g,app.held
    local wide=w/h>=1.25
    local bottom=h-18
    if app.mode<4 then
        for i,m in ipairs(app.view.mirrors) do
            if m.visible and (app.mode==0 or app.mode==i) then
                self:zone("view"..i,(m.x-m.w/2)/self.unit,(m.y-m.h/2)/self.unit,m.w/self.unit,m.h/self.unit)
            end
        end
    end
    rect(v,12,12,143,42,ink)
    rect(v,12,12,40,42,gold)
    label(v,32,33,"0"..g.lesson,19,ink)
    label(v,93,33,Practice.lessons[g.lesson],15,white)
    line(v,130,31,135,36,white,2)
    line(v,135,36,140,31,white,2)
    self:zone("pause",10,10,146,46)
    rect(v,163,12,42,42,ink)
    rect(v,177,25,5,16,white,1)
    rect(v,186,25,5,16,white,1)
    self:zone("pause",162,10,45,46)
    local cx=w/2
    local row=wide and bottom-44 or bottom-135
    if app.mode==0 then
        local p=app.view.screen
        self:zone("screen",p.x/self.unit,p.y/self.unit,p.w/self.unit,p.h/self.unit)
    end
    self:speech(v,w,h,row)
    self:viewTabs(v,w,h)

    local keyWidth=wide and 72 or min(60,(w-112)/4)
    for i,id in ipairs({"left","right"}) do
        local x=12+(keyWidth+6)*(i-1)
        rect(v,x,bottom-64,keyWidth,64,ink)
        rect(v,x,bottom-65,keyWidth,61,held[id] and {30,143,145} or slate)
        arrow(v,x+keyWidth/2,bottom-34,i==1 and -1 or 1)
        self:zone(id,x,bottom-65,keyWidth,65)
    end
    for i,id in ipairs({"brake","gas"}) do
        local x=w-12-keyWidth-(2-i)*(keyWidth+6)
        local height=(i==1 and 67 or 82)-(held[id] and 6 or 0)
        rect(v,x,bottom-height,keyWidth,height,ink)
        rect(v,x,bottom-height,keyWidth,height-4,i==2 and gold or (held[id] and coral or slate))
        for k=1,4 do
            rect(v,x+keyWidth*.21,bottom-height+5+k*5,keyWidth*.58,2,i==2 and {166,118,15} or grey,1)
        end
        label(v,x+keyWidth/2,bottom-22,i==2 and "油门" or "刹车",16,i==2 and ink or white)
        self:zone(id,x,bottom-83,keyWidth,84)
    end
    local gx=wide and w-209 or cx
    local gy=bottom-75
    rect(v,gx-37,gy,74,75,ink)
    label(v,gx,gy+16,string.format("%.1f",math.abs(g.speed)*3.6),17,white)
    label(v,gx,gy+32,"km/h",11,grey)
    rect(v,gx-31,gy+44,62,25,gold,4)
    label(v,gx,gy+56,g.gear<0 and "R  倒挡" or "D  前进",13,ink)
    self:zone("shift",gx-37,gy,74,76)
    local hornY=wide and bottom-119 or h*.45
    self:button(v,"horn",12,hornY,50,44,"喇叭",false)
end

function Hud:Render(v)
    local l=self:GetAbsoluteLayout()
    if l.w<2 or l.h<2 then return end
    local unit=min(max(1,min(graphics.width/390,graphics.height/710)),1.6,graphics.width/342,graphics.height/490)
    self.unit,self.count=unit,0
    local w,h=graphics.width/unit,graphics.height/unit
    nvgSave(v)
    nvgTranslate(v,l.x,l.y)
    nvgScale(v,l.w/w,l.h/h)
    if self.game.paused or self.game.g.result then
        rect(v,0,0,w,h,{6,14,21,149},0)
        if self.game.g.result then self:result(v,w,h) else self:menu(v,w,h) end
    else
        self:driving(v,w,h)
    end
    nvgRestore(v)
end

return Hud
