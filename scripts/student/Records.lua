local Records={}
local defaultPath="saves/jiaxiao-student-practice.json"
local keys={"seat","left","center","right"}

function Records.load(path)
    path=path or defaultPath
    local p={seat=0,left=0,center=0,right=0,sound=true,cues=true,best={},roadBest={},completed={}}
    if not fileSystem:FileExists(path) then return p end
    local f=File(path,FILE_READ)
    if not f:IsOpen() then return p end
    local raw=f:ReadString()
    f:Close()
    local ok,data=pcall(cjson.decode,raw)
    if not ok or type(data)~="table" then return p end
    p.guided=data.guided==true
    p.roadGuided=data.roadGuided==true
    p.roadTrained=data.roadTrained==true
    if type(data.completed)=="table" then
        for i=1,3 do
            local k=tostring(i)
            if data.completed[k]==true then p.completed[k]=true end
        end
    end
    if type(data.roadBest)=="table" then
        for i=1,3 do
            local k=tostring(i)
            local n=data.roadBest[k]
            if type(n)=="number" and n>=0 and n<=100 then p.roadBest[k]=math.floor(n) end
        end
    end
    p.sound=data.sound~=false
    p.cues=data.cues~=false
    for _,key in ipairs(keys) do
        if type(data[key])=="number" then p[key]=math.max(-3,math.min(3,math.floor(data[key]))) end
    end
    if type(data.best)=="table" then
        for i=1,3 do
            local k=tostring(i)
            local n=data.best[k]
            if type(n)=="number" and n>0 and n<1e5 then p.best[k]=n end
        end
    end
    return p
end

function Records.save(p,path)
    path=path or defaultPath
    if not fileSystem:DirExists("saves") then fileSystem:CreateDir("saves") end
    local f=File(path,FILE_WRITE)
    if not f:IsOpen() then return false end
    local ok=f:WriteString(cjson.encode(p))
    f:Close()
    return ok
end
return Records
