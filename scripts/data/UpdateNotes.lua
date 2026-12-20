-- UpdateNotes.lua
-- 更新公告数据（按日期倒序，最新一期置于 entries[1]，条目 10~25 字极简中文）。

local UpdateNotes = {}

UpdateNotes.entries = {
    {
        date = "2026-12-20",
        title = "学员试驾 · 科目二",
        items = {
            "坐进驾驶座，试试三种倒车入库",
            "三面镜子可调，停车后能复盘轨迹",
            "张教练和后排同学陪你上车",
        },
    },
    {
        date = "2026-12-01",
        title = "全量驾校「防不胜防」正式上线",
        items = {
            "新增七位性格迥异学员与六档难度挑战",
            "新增百余种新手失误与翻车连锁反应",
            "新增科目二场地项目与夜间灯光模拟考",
            "新增抢方向盘、拉手刹、喊话指令盘等操作",
            "新增驾校口碑升级、战车改装与双端存档",
        },
    },
    {
        date = "2026-11-28",
        title = "阳光训练场试驾原型",
        items = {
            "上线王阿姨带教、副刹救场与考试系统",
        },
    },
}

function UpdateNotes.Latest()
    return UpdateNotes.entries[1]
end

function UpdateNotes.LatestId()
    local e = UpdateNotes.entries[1]
    if not e then return "" end
    local raw = (e.date or "") .. "|" .. (e.title or "") .. "|" .. table.concat(e.items or {}, "|")
    local h = 5381
    for i = 1, #raw do
        h = (h * 33 + string.byte(raw, i)) % 2147483647
    end
    return string.format("%s#%d", e.date or "", h)
end

function UpdateNotes.HasUnread(state)
    if not UpdateNotes.entries[1] then return false end
    local seen = state and state.settings and state.settings.seenUpdateNoteId or ""
    return seen ~= UpdateNotes.LatestId()
end

function UpdateNotes.MarkRead(state)
    if not state then return false end
    state.settings = state.settings or {}
    local lid = UpdateNotes.LatestId()
    if lid == "" or state.settings.seenUpdateNoteId == lid then return false end
    state.settings.seenUpdateNoteId = lid
    return true
end

return UpdateNotes
