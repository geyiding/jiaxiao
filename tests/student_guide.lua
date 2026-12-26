local app=require("student/Game")
app.beginGuide()
V.atFrame(8,function() V.assert(app.page==1 and app.g.time==0,"Intro blocks driving") end)
