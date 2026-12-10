-- Problems.lua
-- v0.2~v0.5 问题表驱动核心数据：13 大类 · 142 条新手问题 + 难度阶段 D1~D6 + 12 条连锁反应 + 21 条喊话指令。
-- 方案依据：docs/GDD.md §14.2~§14.11

local Problems = {}

Problems.YELL_CMDS = {
    "刹车", "慢点", "稳住", "加点油", "打死", "回正", "回轮", "看镜子",
    "打灯", "关灯", "看路", "挂P挡", "挂空挡", "拉手刹", "松手刹",
    "抬头", "看远处", "别看手机", "安全带", "关门", "等一下", "走",
}

Problems.TIERS = {
    [1] = { tier = 1, name = "D1 新手村", mult = 1.0, maxConcurrent = 1, lead = 3.20, fake = 0.00, chain = 0.00, pileOn = 0.0 },
    [2] = { tier = 2, name = "D2 上手",   mult = 1.3, maxConcurrent = 2, lead = 2.80, fake = 0.10, chain = 0.10, pileOn = 0.0 },
    [3] = { tier = 3, name = "D3 熟练",   mult = 1.7, maxConcurrent = 2, lead = 2.40, fake = 0.15, chain = 0.20, pileOn = 1.5 },
    [4] = { tier = 4, name = "D4 老司机", mult = 2.2, maxConcurrent = 3, lead = 2.00, fake = 0.20, chain = 0.30, pileOn = 2.0 },
    [5] = { tier = 5, name = "D5 金牌",   mult = 2.8, maxConcurrent = 3, lead = 1.80, fake = 0.25, chain = 0.40, pileOn = 2.5 },
    [6] = { tier = 6, name = "D6 地狱",   mult = 3.5, maxConcurrent = 4, lead = 1.60, fake = 0.30, chain = 0.50, pileOn = 3.0 },
}

-- 12 条连锁反应（docs/GDD.md §14.7）
Problems.CHAINS = {
    coach_hard_brake = { next = { "K07", "B01" }, desc = "急刹吓到学员熄火" },
    slope_stall      = { trigger = "B01", onSlope = true, next = { "I09" }, desc = "坡道熄火引发后溜" },
    steer_over       = { next = { "G03", "K01" }, desc = "抢方向盘太猛引发甩尾手抖" },
    yell_fail        = { next = { "D01" }, desc = "喊话吓慌一脚油门" },
    mirror_unadj     = { status = "A03", amplify = { G02 = 2.0, E10 = 2.0, M04 = 2.0 } },
    phone_look       = { status = "K03", next = { "D03", "F01" } },
    sprinkler        = { trigger = "L08", next = { "J07", "J08" } },
    turtle_speed     = { trigger = "D06", next = { "L07", "K07", "D11" } },
    no_handbrake     = { trigger = "H04", next = { "M02" } },
    forgot_lights    = { trigger = "M05", crossLesson = "A05" },
    rain_wet         = { status = "L12", brakeDistMult = 1.30 },
    doit_dep         = { depAdd = 1, examMultAdd = 0.15 },
}

Problems.CAT_NAMES = {
    A = "上车准备", B = "起步操作", C = "油门与换挡", D = "直行车速",
    E = "转向转弯", F = "路口信号", G = "变道会车", H = "停车靠边",
    I = "科目二场地", J = "灯光夜间", K = "心理分心", L = "环境突发", M = "离车收尾",
}

local list = {}
local byId = {}
local byCat = {}

-- 字段简表：
-- id, cat, name, phase, base, ch, leadBoost, fake, fixes, yellCmd, wrongCmds,
-- result, fatal, exam, deduct, chain, tier, subject, line
local function P(id, name, phase, base, ch, fixes, yellCmd, wrongCmds, result, fatal, exam, deduct, chain, tier, subject, line, opts)
    opts = opts or {}
    local cat = id:sub(1, 1)
    local hidden = (ch == "dash" or ch == "mirror")
    local row = {
        id = id,
        cat = cat,
        name = name,
        phase = phase,
        base = base,
        tell = {
            ch = ch,
            ch2 = opts.ch2,
            lead = opts.lead or 1.0,
            hidden = hidden,
        },
        fake = opts.fake or 0.15,
        fixes = fixes,
        yellCmd = yellCmd,
        wrongCmds = wrongCmds,
        result = result,
        fatal = fatal,
        exam = exam,
        deduct = deduct,
        chain = chain or {},
        tier = tier,
        subject = subject,
        line = line,
        switchId = opts.switchId,
        pointTarget = opts.pointTarget,
        isStatus = opts.isStatus or false,
        examOnly = tier == 99,
    }
    list[#list + 1] = row
    byId[id] = row
    byCat[cat] = byCat[cat] or {}
    byCat[cat][#byCat[cat] + 1] = row
end

-- ===========================================================================
-- A. 上车与起步前（10 条）
-- ===========================================================================
P("A01","忘系安全带","prestart",0.35,"dash",{"yell","doit"},"安全带",{"走","打灯"},"tension",false,"fail",100,{},1,"both","急啥直接走吧",{switchId="seatbelt",ch2="voice"})
P("A02","座椅没调","prestart",0.22,"hand",{"point","yell"},"刹车",{"打死","关灯"},"debuff",false,"deduct5",5,{},2,"both","够得着就行",{pointTarget="dash",ch2="foot"})
P("A03","后视镜没调","prestart",0.24,"mirror",{"yell","point","doit"},"看镜子",{"打灯","走"},"debuff",false,"deduct5",5,{"G02","E10","M04"},2,"both","照自己多清楚",{switchId="mirror",pointTarget="mirror"})
P("A04","车门没关严","prestart",0.18,"dash",{"yell","doit"},"关门",{"走","拉手刹"},"tension",false,"fail",100,{},2,"both","风咋呼呼的",{switchId="door",ch2="voice"})
P("A05","挂着D挡点火","prestart",0.16,"dash",{"brake","yell","doit"},"挂P挡",{"走","加点油"},"lurch",true,"fail",100,{},3,"both","直接拧钥匙喽",{switchId="gear"})
P("A06","点火不松钥匙","prestart",0.18,"voice",{"yell"},"松手刹",{"加点油","走"},"damage",false,"deduct10",10,{},2,"both","咔咔咋还响",{ch2="dash"})
P("A07","点火没踩刹车","prestart",0.18,"foot",{"yell"},"刹车",{"走","加点油"},"stall",false,"deduct10",10,{},3,"both","一抖灭了？")
P("A08","起步不看镜","prestart",0.22,"face",{"point","yell"},"看镜子",{"走","加点油"},"scrape",true,"fail",100,{"L07"},2,"sub3","前面没人就行",{pointTarget="mirror"})
P("A09","穿拖鞋练车","prestart",0.12,"foot",{"yell"},"慢点",{"加点油","走"},"debuff",false,"fail",100,{},3,"both","凉快嘛教练")
P("A10","手机放仪表台","prestart",0.25,"dash",{"doit","yell"},"别看手机",{"打灯","看镜子"},"debuff",false,"none",0,{"K03"},2,"both","放这方便看",{switchId="phone"})

-- ===========================================================================
-- B. 起步（10 条）
-- ===========================================================================
P("B01","起步猛地一蹿","start",0.34,"foot",{"yell","calm"},"慢点",{"加点油","走"},"stall",false,"deduct10",10,{"I09"},1,"both","车咋蹿一下！",{ch2="dash"})
P("B02","起步闯动","start",0.30,"dash",{"brake","yell"},"慢点",{"加点油","走"},"lurch",true,"deduct10",10,{},1,"both","车咋一窜一窜",{ch2="foot"})
P("B03","不松手刹起步","start",0.34,"dash",{"yell","doit","handbrake"},"松手刹",{"加点油","拉手刹"},"stall",false,"fail",100,{},1,"both","这车咋没劲？",{switchId="handbrake",ch2="voice"})
P("B04","起步不打灯","start",0.32,"dash",{"yell","doit"},"打灯",{"关灯","走"},"violation",false,"deduct10",10,{},1,"sub3","忘了忘了！",{switchId="blinker"})
P("B05","打错方向灯","start",0.22,"dash",{"yell","doit"},"打灯",{"关灯","打死"},"violation",false,"deduct10",10,{},2,"sub3","左右反了吗",{switchId="blinker"})
P("B06","灯未满三秒起步","start",0.20,"dash",{"yell","brake"},"等一下",{"走","加点油"},"violation",false,"fail",100,{},3,"sub3","我这就走咯")
P("B07","起步方向打太大","start",0.22,"hand",{"steer","yell"},"回正",{"打死","走"},"swerve",true,"none",0,{},2,"both","哎呀往边上冲")
P("B08","挂成倒挡起步","start",0.16,"dash",{"brake","yell","doit"},"挂空挡",{"走","加点油"},"crash",true,"fail",100,{},4,"both","咋往后退呢！",{switchId="gear",ch2="mirror"})
P("B09","起步磨蹭超时","start",0.22,"face",{"yell","calm"},"走",{"刹车","等一下"},"timeout",false,"fail",100,{},2,"both","我再准备一下",{ch2="voice"})
P("B10","起步油门踩太狠","start",0.16,"foot",{"yell","brake"},"慢点",{"走","加点油"},"lurch",true,"deduct10",10,{},4,"both","发动机咋嚎呢",{ch2="dash"})

-- ===========================================================================
-- C. 油门与换挡（10 条，自动挡语境）
-- ===========================================================================
P("C01","换挡低头看挡","shift",0.24,"face",{"yell","steer"},"抬头",{"走","打死"},"drift",true,"fail",100,{"D03"},2,"sub3","一挡在哪来着")
P("C02","挂错挡","shift",0.20,"dash",{"yell","doit"},"慢点",{"走","打死"},"lurch",false,"deduct10",10,{},3,"sub3","咋猛一顿呢",{switchId="gear",ch2="voice"})
P("C03","换挡太猛","shift",0.20,"voice",{"yell"},"慢点",{"走","加点油"},"damage",false,"deduct10",10,{},3,"sub3","咔啦啦咋回事")
P("C04","低速高挡拖挡","shift",0.18,"dash",{"yell"},"慢点",{"刹车","刹车"},"damage",false,"none",0,{},3,"both","有点糊味啊",{ch2="road"})
P("C05","低速挂高挡","shift",0.22,"dash",{"yell"},"慢点",{"走","关灯"},"stall",false,"deduct10",10,{},2,"sub3","车咋直抖啊",{ch2="voice"})
P("C06","空挡滑行","shift",0.16,"dash",{"yell"},"刹车",{"走","加点油"},"violation",false,"fail",100,{},4,"sub3","省油滑一会儿")
P("C07","左脚搭在刹车下","shift",0.18,"foot",{"yell"},"刹车",{"走"},"debuff",false,"deduct10",10,{},3,"sub3","搁着顺脚嘛")
P("C08","换挡带歪方向","shift",0.18,"hand",{"yell","steer"},"回正",{"打死","回轮"},"drift",false,"none",0,{},3,"sub3","右手忙带偏了")
P("C09","找不到挡乱拨","shift",0.22,"hand",{"doit","yell"},"慢点",{"走","打灯"},"stall",false,"none",0,{},2,"sub3","这挡咋卡住了",{switchId="gear",ch2="dash"})
P("C10","减速不降挡","shift",0.18,"dash",{"yell"},"慢点",{"走","关灯"},"stall",false,"deduct10",10,{},3,"sub3","憋熄火了？")

-- ===========================================================================
-- D. 直行与车速（12 条）
-- ===========================================================================
P("D01","油门当刹车","cruise",0.45,"foot",{"brake","yell"},"刹车",{"加点油","打死"},"crash",true,"fail",100,{},1,"both","哎呀哪个是刹车",{ch2="road"})
P("D02","吓懵脚悬空","cruise",0.30,"foot",{"brake","yell"},"刹车",{"慢点","走"},"crash",true,"fail",100,{},1,"both","啊啊啊啊不动了",{ch2="face"})
P("D03","方向跑偏压线","cruise",0.32,"hand",{"steer","yell"},"回正",{"打死","加点油"},"drift",true,"fail",100,{},1,"both","车咋自己往边去",{ch2="road"})
P("D04","方向盘画龙","cruise",0.25,"hand",{"calm","yell","steer"},"看远处",{"打死","加点油"},"swerve",true,"fail",100,{},2,"sub3","左右太稳了吧")
P("D05","车速过快","cruise",0.26,"dash",{"brake","yell"},"慢点",{"加点油","走"},"crash",true,"fail",100,{},2,"sub3","风驰电掣真爽")
P("D06","龟速行驶","cruise",0.26,"dash",{"yell"},"加点油",{"刹车","等一下"},"tension",false,"deduct10",10,{"L07","K07","D11"},2,"sub3","慢点安全第一",{ch2="mirror"})
P("D07","跟车太近","cruise",0.22,"road",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"deduct10",10,{},3,"sub3","贴近点防插队")
P("D08","盯着引擎盖","cruise",0.20,"face",{"yell","point"},"看远处",{"刹车","看镜子"},"debuff",false,"none",0,{},3,"both","我看车头挺直",{pointTarget="road"})
P("D09","双手离方向盘","cruise",0.16,"hand",{"steer","yell"},"抬头",{"别看手机","走"},"drift",true,"fail",100,{},3,"both","理一下刘海儿")
P("D10","单手开车","cruise",0.24,"hand",{"yell"},"回正",{"别看手机","打灯"},"debuff",false,"deduct10",10,{},2,"sub3","单手多帅啊")
P("D11","无故急刹","cruise",0.18,"foot",{"calm","yell"},"别看手机",{"刹车","拉手刹"},"rear_hit",true,"deduct10",10,{},4,"sub3","吓我一跳踩一脚",{ch2="mirror"})
P("D12","下坡不控速","cruise",0.20,"dash",{"brake","yell"},"慢点",{"加点油","挂空挡"},"crash",true,"none",0,{},3,"both","溜得真快呀",{ch2="road"})

-- ===========================================================================
-- E. 转向与转弯（12 条）
-- ===========================================================================
P("E01","转弯前不减速","turn",0.30,"dash",{"brake","yell"},"慢点",{"加点油","打死"},"crash",true,"fail",100,{},1,"both","弯还远着呢",{ch2="road"})
P("E02","方向打早内切","turn",0.24,"hand",{"steer","yell"},"回轮",{"打死","加点油"},"scrape",true,"fail",100,{},2,"both","早点拐省事")
P("E03","方向打晚外冲","turn",0.24,"hand",{"steer","yell"},"打死",{"回正","走"},"crash",true,"fail",100,{},2,"both","咋还没拐过去")
P("E04","方向打反","turn",0.20,"hand",{"steer","yell"},"回正",{"打死","加点油"},"crash",true,"fail",100,{},3,"both","左是哪边来着",{ch2="voice"})
P("E05","回轮太慢","turn",0.22,"hand",{"steer","yell"},"回轮",{"打死","走"},"drift",true,"none",0,{},2,"both","转完还在拐？")
P("E06","回轮过头","turn",0.18,"hand",{"yell","steer"},"回正",{"打死","回轮"},"swerve",false,"deduct10",10,{},3,"both","哎哟歪到那边了")
P("E07","转弯不打灯","turn",0.32,"dash",{"yell","doit"},"打灯",{"关灯","走"},"violation",false,"fail",100,{},1,"sub3","拐个弯还要打灯",{switchId="blinker"})
P("E08","忘关转向灯","turn",0.25,"dash",{"yell","doit"},"关灯",{"打灯","走"},"violation",false,"deduct10",10,{},2,"sub3","嗒嗒嗒挺好听",{switchId="blinker",ch2="voice"})
P("E09","双臂交叉打结","turn",0.15,"hand",{"yell","steer"},"回轮",{"打死","刹车"},"drift",true,"none",0,{},4,"both","胳膊拧麻花了！")
P("E10","右转不看右后","turn",0.22,"mirror",{"brake","yell","point"},"看镜子",{"走","加点油"},"crash",true,"fail",100,{},3,"sub3","右边没看直接拐",{pointTarget="mirror"})
P("E11","掉头位置不对","turn",0.16,"road",{"yell","brake"},"等一下",{"打死","走"},"violation",false,"fail",100,{},4,"sub3","就在这掉头吧")
P("E12","掉头不让行","turn",0.16,"mirror",{"brake","yell"},"等一下",{"走","加点油"},"crash",true,"fail",100,{},4,"sub3","让啥我先掉")

-- ===========================================================================
-- F. 路口与信号灯（13 条）
-- ===========================================================================
P("F01","没看灯闯红灯","junction",0.34,"face",{"brake","yell"},"刹车",{"走","加点油"},"crash",true,"fail",100,{},1,"sub3","啥时候变红了？",{ch2="road"})
P("F02","黄灯犹豫","junction",0.24,"foot",{"yell","brake"},"刹车",{"等一下","打灯"},"violation",false,"deduct10",10,{},2,"sub3","过还是不过呢")
P("F03","黄灯抢行","junction",0.22,"foot",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"fail",100,{},3,"sub3","最后两秒冲过去")
P("F04","看错信号灯","junction",0.18,"face",{"yell","brake"},"等一下",{"走","加点油"},"crash",true,"fail",100,{},4,"sub3","那边绿了走啊！")
P("F05","停离线太远","junction",0.22,"road",{"yell"},"走",{"刹车","拉手刹"},"violation",false,"deduct10",10,{},2,"sub3","离八米挺安全")
P("F06","越过停止线","junction",0.25,"road",{"brake","yell"},"刹车",{"加点油","走"},"violation",false,"fail",100,{},2,"sub3","踩过白线了？")
P("F07","过路口不减速","junction",0.26,"dash",{"brake","yell"},"慢点",{"加点油","走"},"crash",true,"fail",100,{},2,"sub3","绿灯不用减速吧")
P("F08","斑马线不让行人","junction",0.32,"road",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"fail",100,{},1,"sub3","行人走得真慢")
P("F09","左转不让直行","junction",0.22,"road",{"brake","yell"},"等一下",{"走","加点油"},"crash",true,"fail",100,{},3,"sub3","我转我的怕啥")
P("F10","绿灯发呆不走","junction",0.24,"mirror",{"yell","point"},"走",{"刹车","拉手刹"},"tension",false,"deduct10",10,{},2,"sub3","嗯？绿灯了吗",{ch2="face",pointTarget="road"})
P("F11","右转忽略非机动","junction",0.22,"mirror",{"brake","yell","point"},"看镜子",{"走","加点油"},"crash",true,"fail",100,{},3,"sub3","哪冒出个电动车",{pointTarget="mirror"})
P("F12","学校区不减速","junction",0.22,"road",{"brake","yell"},"慢点",{"加点油","走"},"violation",false,"fail",100,{},3,"sub3","学校门口开快点")
P("F13","红灯右转未停","junction",0.18,"road",{"brake","yell"},"等一下",{"走","打死"},"crash",true,"fail",100,{},4,"sub3","右转不是不用等")

-- ===========================================================================
-- G. 变道、超车、会车（10 条）
-- ===========================================================================
P("G01","变道不打灯","lane",0.26,"dash",{"yell","doit"},"打灯",{"关灯","走"},"violation",false,"fail",100,{},2,"sub3","拐过去就行嘛",{switchId="blinker",ch2="hand"})
P("G02","变道不看镜","lane",0.26,"face",{"brake","yell","steer","point"},"看镜子",{"走","加点油"},"crash",true,"fail",100,{},2,"sub3","旁边有车吗？",{ch2="mirror",pointTarget="mirror"})
P("G03","变道打太猛","lane",0.22,"hand",{"steer","yell"},"慢点",{"打死","加点油"},"swerve",true,"deduct10",10,{},3,"sub3","一把拽过去！")
P("G04","连续变两道","lane",0.18,"hand",{"steer","yell"},"回正",{"打死","走"},"violation",false,"fail",100,{},4,"sub3","直接插最左道")
P("G05","实线变道","lane",0.22,"road",{"steer","yell"},"回正",{"打死","走"},"violation",false,"fail",100,{},3,"sub3","实线不能压吗")
P("G06","骑线行驶","lane",0.24,"road",{"steer","yell"},"回正",{"打死","走"},"drift",false,"deduct10",10,{},2,"sub3","我占两条道最宽")
P("G07","从右侧超车","lane",0.18,"road",{"yell","brake"},"慢点",{"加点油","打死"},"violation",false,"fail",100,{},4,"sub3","右边空着超过去")
P("G08","会车不靠右","lane",0.22,"road",{"brake","yell","steer"},"慢点",{"加点油","打死"},"scrape",true,"deduct10",10,{},3,"sub3","他让我我就过")
P("G09","被超车赌气飙","lane",0.16,"foot",{"brake","yell"},"慢点",{"加点油","走"},"crash",true,"fail",100,{},4,"sub3","敢超我？追上他！",{ch2="face"})
P("G10","见后车就慌","lane",0.22,"mirror",{"calm"},"看镜子",{"刹车","打死"},"tension",false,"none",0,{"D04"},3,"sub3","后面那车贴好近",{ch2="face"})

-- ===========================================================================
-- H. 停车与靠边（8 条）
-- ===========================================================================
P("H01","靠边停太远","park",0.26,"road",{"steer","yell"},"回轮",{"拉手刹","关灯"},"violation",false,"deduct10",10,{},2,"sub3","停路中间下车多好")
P("H02","靠边蹭马路牙","park",0.26,"road",{"brake","yell","steer"},"回正",{"打死","加点油"},"scrape",true,"fail",100,{},2,"sub3","咯吱咋响了？",{ch2="voice"})
P("H03","靠边不打右灯","park",0.32,"dash",{"yell","doit"},"打灯",{"关灯","拉手刹"},"violation",false,"fail",100,{},1,"sub3","靠边还要打灯啊",{switchId="blinker"})
P("H04","停车不拉手刹","park",0.34,"dash",{"handbrake","yell"},"拉手刹",{"松手刹","走"},"rollback",false,"deduct10",10,{"M02"},1,"both","停好直接松脚吧")
P("H05","停车踩着油门","park",0.24,"dash",{"yell","brake"},"刹车",{"走","松手刹"},"lurch",false,"deduct10",10,{},2,"both","咋往前蹿一下",{ch2="foot"})
P("H06","一脚急刹停车","park",0.24,"foot",{"yell"},"慢点",{"刹车","加点油"},"tea_spill",false,"deduct10",10,{},2,"both","保温杯晃飞了！")
P("H07","停禁停区域","park",0.20,"road",{"yell","brake"},"走",{"拉手刹","关门"},"violation",false,"fail",100,{},3,"sub3","黄网格看着挺宽")
P("H08","停车车身歪斜","park",0.22,"road",{"yell","steer"},"回正",{"打死","拉手刹"},"violation",false,"deduct10",10,{},2,"sub3","斜着停一样稳")

-- ===========================================================================
-- I. 科目二场地项目（11 条，正俯视）
-- ===========================================================================
P("I01","倒库方向打早","sub2",0.32,"hand",{"steer","yell"},"回轮",{"打死","加点油"},"scrape",true,"fail",100,{},2,"sub2","看着点位就打死了",{ch2="mirror"})
P("I02","倒库方向打晚","sub2",0.30,"mirror",{"steer","yell"},"打死",{"回正","走"},"drift",true,"fail",100,{},2,"sub2","哎呀库角过了！")
P("I03","看错后视镜点","sub2",0.22,"face",{"point","yell"},"看镜子",{"打死","走"},"drift",true,"fail",100,{},3,"sub2","看反镜子了…",{pointTarget="mirror"})
P("I04","倒库停超两秒","sub2",0.22,"face",{"yell"},"走",{"刹车","等一下"},"timeout",false,"fail",100,{},3,"sub2","我琢磨一下方向",{ch2="dash"})
P("I05","倒库未入库","sub2",0.25,"road",{"steer","yell"},"打死",{"拉手刹","走"},"violation",false,"fail",100,{},2,"sub2","车屁股还露外头")
P("I06","侧方轮胎压线","sub2",0.26,"road",{"yell","steer"},"回正",{"打死","走"},"violation",false,"deduct10",10,{},2,"sub2","压线了吗没感觉")
P("I07","侧方车身出线","sub2",0.22,"road",{"yell","steer"},"回轮",{"打死","拉手刹"},"violation",false,"fail",100,{},3,"sub2","车头撅出去了！")
P("I08","坡道停车不准","sub2",0.28,"road",{"brake","yell"},"刹车",{"加点油","走"},"violation",false,"deduct10",10,{},2,"sub2","离标线差老远")
P("I09","坡道起步后溜","sub2",0.32,"dash",{"brake","yell","handbrake"},"拉手刹",{"松手刹","加点油"},"crash",true,"fail",100,{},2,"sub2","往后溜了往后溜了！",{ch2="mirror"})
P("I10","S弯直角轧线","sub2",0.26,"road",{"yell","steer"},"回轮",{"打死","加点油"},"violation",false,"fail",100,{},2,"sub2","后轮蹭黄线啦")
P("I11","背错考场点位","sub2",0.18,"voice",{"yell"},"看镜子",{"打死","走"},"drift",false,"fail",100,{},4,"sub2","我在网上背的点")

-- ===========================================================================
-- J. 灯光与夜间（9 条）
-- ===========================================================================
P("J01","夜间不开大灯","night",0.28,"dash",{"yell","doit"},"打灯",{"关灯","走"},"debuff",false,"fail",100,{},3,"sub3","天黑咋啥也看不清",{switchId="lights",ch2="road"})
P("J02","会车使用远光","night",0.26,"dash",{"yell","doit"},"关灯",{"打灯","加点油"},"violation",false,"fail",100,{},3,"sub3","对面闪我干嘛呀",{switchId="lights",ch2="road"})
P("J03","灯光模拟听错","night",0.24,"voice",{"yell","doit"},"关灯",{"打灯","拉手刹"},"violation",false,"fail",100,{},3,"sub3","考官刚才说啥灯",{switchId="lights"})
P("J04","雾天不开雾灯","night",0.20,"road",{"yell","doit"},"打灯",{"关灯","走"},"debuff",false,"fail",100,{},4,"sub3","白茫茫一片啥呀",{switchId="lights"})
P("J05","超车未闪远近光","night",0.20,"dash",{"yell","doit"},"打灯",{"关灯","走"},"violation",false,"fail",100,{},4,"sub3","超车还要闪灯？",{switchId="lights"})
P("J06","过路口用远光","night",0.18,"dash",{"yell","doit"},"关灯",{"打灯","走"},"violation",false,"fail",100,{},4,"sub3","亮堂点好过路口",{switchId="lights"})
P("J07","下雨不开雨刮","night",0.24,"road",{"doit","yell"},"打灯",{"关灯","刹车"},"debuff",false,"none",0,{},3,"sub3","玻璃糊成水帘洞",{switchId="wiper"})
P("J08","雨刮当转向灯","night",0.30,"road",{"yell","doit"},"打灯",{"关灯","拉手刹"},"violation",false,"fail",100,{},2,"both","哎雨刮咋自己刷",{switchId="blinker",ch2="voice"})
P("J09","灯光操作超时","night",0.22,"voice",{"yell","doit"},"打灯",{"等一下","走"},"timeout",false,"fail",100,{},3,"sub3","开关到底在哪边！",{switchId="lights"})

-- ===========================================================================
-- K. 心理与注意力（14 条）
-- ===========================================================================
P("K01","紧张手抖","cruise",0.28,"hand",{"calm"},"看远处",{"刹车","打死"},"debuff",false,"none",0,{"D04"},1,"both","手咋一直哆嗦",{isStatus=true,ch2="face"})
P("K02","哼歌走神","cruise",0.32,"face",{"yell","point"},"抬头",{"走","刹车"},"debuff",false,"none",0,{},1,"both","最炫民族风~",{isStatus=true,ch2="voice",pointTarget="road"})
P("K03","开车看手机","cruise",0.26,"hand",{"yell","doit"},"别看手机",{"走","打灯"},"debuff",false,"fail",100,{"D03","F01"},2,"both","我看眼导航消息",{isStatus=true,switchId="phone",ch2="face"})
P("K04","低头找口红","cruise",0.18,"face",{"yell","steer"},"抬头",{"刹车","看镜子"},"drift",true,"fail",100,{},3,"both","哎呀口红滚哪去了",{isStatus=true})
P("K05","转头跟你聊天","cruise",0.24,"face",{"yell"},"看远处",{"看镜子","走"},"debuff",false,"none",0,{},2,"both","教练你结婚没呀",{isStatus=true,ch2="voice"})
P("K06","过度自信不听话","cruise",0.20,"face",{"calm"},"慢点",{"走","加点油"},"debuff",false,"none",0,{},3,"both","阿姨心里有数！",{isStatus=true,ch2="voice"})
P("K07","一听喇叭就慌","cruise",0.25,"mirror",{"calm"},"看远处",{"刹车","走"},"tension",false,"none",0,{"D11"},2,"both","后面老按喇叭咋办",{ch2="voice"})
P("K08","被考官吓到","exam_only",0.35,"voice",{"calm"},"慢点",{"走","刹车"},"tension",false,"none",0,{},99,"both","考官说你确定？",{ch2="face"})
P("K09","慌得双脚齐踩","cruise",0.16,"foot",{"brake","calm"},"刹车",{"加点油","走"},"lurch",true,"deduct10",10,{},4,"both","两只脚一起踩死啦")
P("K10","打喷嚏闭眼","cruise",0.18,"voice",{"brake","yell","steer"},"刹车",{"走","打死"},"drift",true,"none",0,{},3,"both","阿——嚏！！",{ch2="face"})
P("K11","脚突然抽筋","cruise",0.14,"foot",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"none",0,{},4,"both","哎哟哎哟脚抽筋！",{ch2="voice"})
P("K12","夜间犯困哈欠","night",0.16,"face",{"yell","doit"},"抬头",{"走","刹车"},"debuff",false,"none",0,{},4,"sub3","好困啊哈欠…",{isStatus=true,switchId="visor"})
P("K13","夕阳太阳晃眼","cruise",0.20,"road",{"yell","doit"},"看远处",{"关灯","刹车"},"debuff",false,"none",0,{},3,"both","太阳晃得睁不开眼",{isStatus=true,switchId="visor",ch2="face"})
P("K14","后座家长瞎指挥","cruise",0.16,"voice",{"yell"},"抬头",{"打死","走"},"tension",false,"none",0,{},4,"both","妈说往左往左！")

-- ===========================================================================
-- L. 环境突发（14 条）
-- ===========================================================================
P("L01","公交车鬼探头","hazard",0.24,"road",{"brake","yell"},"刹车",{"加点油","打死"},"crash",true,"fail",100,{},3,"sub3","公交后突然冒出人！")
P("L02","电动车逆行","hazard",0.26,"road",{"brake","yell","steer"},"刹车",{"加点油","走"},"crash",true,"none",0,{},2,"sub3","这电动车咋逆行！")
P("L03","大鹅横穿训练场","hazard",0.36,"road",{"brake","yell"},"刹车",{"加点油","打死"},"crash",true,"fail",100,{},1,"both","大鹅挡路啦嘎！")
P("L04","广场舞占道","hazard",0.22,"road",{"brake","yell"},"等一下",{"加点油","走"},"crash",true,"none",0,{},2,"sub3","小苹果扭进道里了",{ch2="voice"})
P("L05","碰瓷大爷蠢蠢欲动","hazard",0.18,"road",{"brake","yell"},"刹车",{"加点油","走"},"fine",true,"none",0,{},3,"sub3","大爷盯着咱车过来啦")
P("L06","前车急刹","hazard",0.26,"road",{"brake","yell"},"刹车",{"加点油","打死"},"crash",true,"fail",100,{},2,"sub3","前车尾灯突然全亮！")
P("L07","后车贴近鸣笛","hazard",0.24,"mirror",{"calm"},"看镜子",{"刹车","加点油"},"tension",false,"none",0,{"K07"},2,"sub3","后车狂闪灯催促！")
P("L08","洒水车迎面水雾","hazard",0.20,"voice",{"yell","doit"},"打灯",{"关灯","刹车"},"debuff",false,"none",0,{"J07","J08"},3,"sub3","兰花草洒水车来了",{switchId="wiper",ch2="road"})
P("L09","施工临时改道","hazard",0.22,"road",{"brake","yell","steer"},"慢点",{"加点油","走"},"crash",true,"fail",100,{},3,"sub3","前面修路围起来了")
P("L10","救护车鸣笛让行","hazard",0.16,"mirror",{"yell","steer"},"回轮",{"加点油","刹车"},"violation",false,"fail",100,{},4,"sub3","后面救护车快让行！",{ch2="voice"})
P("L11","皮球滚出路边","hazard",0.22,"road",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"fail",100,{},3,"sub3","路边滚出个皮球！")
P("L12","突然下大雨","hazard",0.20,"road",{"yell","doit"},"慢点",{"加点油","走"},"debuff",false,"none",0,{},3,"both","下大雨路面滑了！",{isStatus=true,switchId="wiper"})
P("L13","隔壁教练车失控","hazard",0.16,"road",{"brake","yell","steer"},"刹车",{"加点油","走"},"crash",true,"none",0,{},4,"both","隔壁车蛇形冲过来啦")
P("L14","送考家长冲进场","exam_only",0.30,"road",{"brake","yell"},"刹车",{"加点油","走"},"crash",true,"fail",100,{},99,"both","闺女喝口水再考！")

-- ===========================================================================
-- M. 离车与收尾（9 条）
-- ===========================================================================
P("M01","熄火前不挂空挡","exit",0.25,"dash",{"brake","yell","doit"},"挂空挡",{"松手刹","关门"},"lurch",false,"deduct10",10,{},2,"both","还挂一挡就拧钥匙",{switchId="gear"})
P("M02","下车前不拉手刹","exit",0.34,"dash",{"handbrake","yell"},"拉手刹",{"松手刹","关门"},"rollback",true,"fail",100,{},1,"both","车咋自己溜跑啦！")
P("M03","下车忘记熄火","exit",0.28,"voice",{"yell"},"关灯",{"走","加点油"},"violation",false,"deduct5",5,{},1,"both","发动机还突突响着呢")
P("M04","开门不回头看","exit",0.26,"mirror",{"yell","brake"},"等一下",{"关门","走"},"crash",true,"fail",100,{},2,"sub3","后面电动车冲来啦！",{ch2="hand"})
P("M05","下车忘关大灯","exit",0.22,"dash",{"yell","doit"},"关灯",{"打灯","拉手刹"},"cross_battery",false,"none",0,{"A05"},2,"both","大灯亮一宿要亏电",{switchId="lights"})
P("M06","下车忘拔钥匙","exit",0.25,"dash",{"yell"},"挂空挡",{"走","拉手刹"},"minor",false,"none",0,{},1,"both","钥匙还插着呢")
P("M07","车未停稳解安全带","exit",0.22,"dash",{"yell","brake"},"等一下",{"安全带","走"},"lurch",false,"fail",100,{},3,"both","还没停稳解啥带子",{ch2="hand"})
P("M08","考完太激动猛踩油","exam_only",0.35,"face",{"brake","yell"},"刹车",{"走","加点油"},"crash",true,"fail",100,{},99,"both","稳过咯哈哈——！！",{ch2="foot"})
P("M09","锁车把你反锁里头","exit",0.18,"voice",{"calm"},"等一下",{"关门","走"},"comedy",false,"none",0,{},2,"both","嘀！教练咋还在里头")

Problems.LIST = list
Problems.BY_ID = byId
Problems.BY_CAT = byCat

return Problems
