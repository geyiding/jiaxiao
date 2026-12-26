local lines=require("student/RoadLines")
local list={}
for _,group in pairs(lines) do
    for _,row in ipairs(group) do list[#list+1]=row end
end
V.atFrame(6,function() V.assert(#list==245,"Road recordings") end)
for frame=7,55 do
    V.atFrame(frame,function()
        for j=1,5 do
            local row=list[(frame-7)*5+j]
            local sound=cache:GetResource("Sound","audio/coach/"..row.id..".ogg")
            V.assert(sound and sound:GetFrequency()==24000 and math.abs(sound.length-row.duration)<.025,row.id)
        end
    end)
end
