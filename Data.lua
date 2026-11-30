local _, ns = ...
local L = ns.L

-- Builds the quest list from QuestieDB and computes each quest's status for the current character.
local Data = {}
ns.Data = Data

Data.rows = nil        -- { row, ... }
Data.completed = {}    -- [questId] = true
Data.inLog = {}        -- [questId] = true

local SORT_KIND = {}
for _, id in ipairs({ -61, -81, -82, -141, -161, -162, -261, -262, -263 }) do SORT_KIND[id] = "class" end
for _, id in ipairs({ -24, -101, -121, -181, -182, -201, -264, -304, -324 }) do SORT_KIND[id] = "profession" end
for _, id in ipairs({ -21, -22, -41, -364, -366, -369, -370, -374, -375, -376, -378 }) do SORT_KIND[id] = "event" end

local QUEST_KEYS = {
    "name", "questLevel", "requiredLevel", "requiredRaces", "requiredClasses", "zoneOrSort",
    "startedBy", "finishedBy", "objectivesText", "preQuestGroup", "preQuestSingle", "exclusiveTo",
    "nextQuestInChain", "specialFlags", "requiredMaxLevel",
}

---------------------------------------------------------------------------
-- Bit masks can exceed 32 bits: bit.band is 32-bit only, so test bits arithmetically
---------------------------------------------------------------------------
local function hasBit(mask, bitValue)
    return math.floor(mask / bitValue) % 2 == 1
end

local function masksIntersect(a, b)
    if not a or not b or a == 0 or b == 0 then return false end
    local p = 1
    while p <= a and p <= b do
        if hasBit(a, p) and hasBit(b, p) then return true end
        p = p * 2
    end
    return false
end
Data.masksIntersect = masksIntersect

---------------------------------------------------------------------------
-- Zones
---------------------------------------------------------------------------
local subToParent
local function loadZoneParents()
    subToParent = {}
    local zoneDB = LibQuestieDB.Support and LibQuestieDB.Support.Get("ZoneDB")
    local private = zoneDB and zoneDB.private
    if not private then return end
    for _, key in ipairs({ "subZoneToParentZone", "subZoneToParentZoneOverride" }) do
        local v = private[key]
        if type(v) == "string" then
            local fn = loadstring(v)
            local ok, t = false, nil
            if fn then ok, t = pcall(fn) end
            v = ok and t or nil
        end
        if type(v) == "table" then
            for sub, parent in pairs(v) do subToParent[sub] = parent end
        end
    end
end

local zoneNameCache = {}
local function zoneName(id)
    if not id or id == 0 then return L.unknownZone end
    if id < 0 then return L.sorts[id] or ("#" .. -id) end
    local name = zoneNameCache[id]
    if not name then
        local info = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)
        name = (type(info) == "string" and info ~= "" and info) or ("#" .. id)
        zoneNameCache[id] = name
    end
    return name
end

---------------------------------------------------------------------------
-- Row building
---------------------------------------------------------------------------
local function npcNames(list)
    if type(list) ~= "table" then return "" end
    local out = {}
    for _, npcId in ipairs(list) do
        local n = NpcDB.name(npcId)
        if n then out[#out + 1] = n end
    end
    return table.concat(out, ", ")
end

function Data:Build()
    if self.rows then return self.rows end
    loadZoneParents()
    local xpSupport = LibQuestieDB.Support.Get("QuestXP")
    local xpDB = xpSupport and xpSupport.db or {}
    local facMasks = LibQuestieDB.Enum.factionRaceMasks or {}
    local allianceMask, hordeMask = facMasks.Alliance or 0, facMasks.Horde or 0

    local rows = {}
    for _, id in ipairs(QuestDB.GetAllIds()) do
        local v = QuestDB.GetAll(id, QUEST_KEYS)
        if v and v[1] then
            local zs = v[6] or 0
            local zone, sub, kind = zs, 0, "special"
            if zs > 0 then
                kind = "zone"
                local parent = subToParent[zs]
                if parent and parent ~= zs then zone, sub = parent, zs end
            elseif zs < 0 then
                kind = SORT_KIND[zs] or "special"
            end

            local races = v[4] or 0
            local fac = "B"
            if races ~= 0 then
                local a, h = masksIntersect(races, allianceMask), masksIntersect(races, hordeMask)
                if a and not h then fac = "A" elseif h and not a then fac = "H" end
            end

            local startedBy, finishedBy = v[7], v[8]
            local giver = npcNames(startedBy and startedBy[1])
            local fromItem = startedBy and startedBy[3] and #startedBy[3] > 0
            local objective = type(v[9]) == "table" and table.concat(v[9], " ") or ""
            local xpEntry = xpDB[id]

            local row = {
                id = id,
                name = v[1],
                level = v[2],
                reqLevel = v[3],
                races = races,
                classes = v[5] or 0,
                zoneId = zone,
                zone = zoneName(zone),
                subzone = sub ~= 0 and zoneName(sub) or nil,
                type = kind,
                typeLabel = L.type[kind],
                fac = fac,
                facLabel = L.fac[fac],
                xp = type(xpEntry) == "table" and xpEntry[2] or nil,
                giver = giver ~= "" and giver or (fromItem and L.tip.item or ""),
                ender = npcNames(finishedBy and finishedBy[1]),
                objective = objective,
                preGroup = v[10], preSingle = v[11], exclusiveTo = v[12],
                nextInChain = v[13],
                repeatable = v[14] and v[14] % 2 == 1 or false,
                maxLevel = v[15],
            }
            row.search = string.lower(table.concat({
                id, row.name, row.zone, row.subzone or "", row.giver, row.ender, row.objective,
            }, " "))
            rows[#rows + 1] = row
        end
    end
    self.rows = rows
    return rows
end

---------------------------------------------------------------------------
-- Character state
---------------------------------------------------------------------------
local function isCompleted(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(id)
    elseif IsQuestFlaggedCompleted then
        return IsQuestFlaggedCompleted(id)
    end
    return false
end

function Data:RefreshCompleted()
    wipe(self.completed)
    local ids = C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs and C_QuestLog.GetAllCompletedQuestIDs()
    if type(ids) == "table" and #ids > 0 then
        for _, id in ipairs(ids) do self.completed[id] = true end
    elseif GetQuestsCompleted then
        local t = {}
        GetQuestsCompleted(t)
        for id in pairs(t) do self.completed[id] = true end
    elseif self.rows then
        for _, r in ipairs(self.rows) do
            if isCompleted(r.id) then self.completed[r.id] = true end
        end
    end
end

function Data:RefreshQuestLog()
    wipe(self.inLog)
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local n = C_QuestLog.GetNumQuestLogEntries()
        for i = 1, n do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then self.inLog[info.questID] = true end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        local n = GetNumQuestLogEntries()
        for i = 1, n do
            local _, _, _, isHeader, _, _, _, questId = GetQuestLogTitle(i)
            if not isHeader and questId then self.inLog[questId] = true end
        end
    end
end

function Data:RefreshPlayer()
    local _, classToken = UnitClass("player")
    local _, _, raceId = UnitRace("player")
    local classKeys = LibQuestieDB.Enum.classKeys or {}
    local raceMasks = LibQuestieDB.Enum.raceMaskById or {}
    self.classMask = classKeys[classToken] or 0
    self.raceMask = raceMasks[raceId] or 0
    self.realLevel = UnitLevel("player") or 1
    self.maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
end

function Data:RefreshAll()
    self:RefreshPlayer()
    self:RefreshCompleted()
    self:RefreshQuestLog()
end

---------------------------------------------------------------------------
-- Status and XP
---------------------------------------------------------------------------
local function anyCompleted(list, completed)
    if type(list) ~= "table" then return false end
    for _, id in ipairs(list) do if completed[id] then return true end end
    return false
end

local function allCompleted(list, completed)
    if type(list) ~= "table" then return true end
    for _, id in ipairs(list) do if not completed[id] then return false end end
    return true
end

-- Returns "done" | "active" | "na" | "locked" | "available"
function Data:Status(r, level)
    local c = self.completed
    if c[r.id] then return "done" end
    if self.inLog[r.id] then return "active" end
    if r.races ~= 0 and self.raceMask ~= 0 and not masksIntersect(r.races, self.raceMask) then return "na" end
    if r.classes ~= 0 and self.classMask ~= 0 and not masksIntersect(r.classes, self.classMask) then return "na" end
    if r.maxLevel and r.maxLevel > 0 and level > r.maxLevel then return "na" end
    if anyCompleted(r.exclusiveTo, c) then return "na" end
    if r.nextInChain and r.nextInChain ~= 0 and c[r.nextInChain] then return "na" end
    if (r.reqLevel or 0) > level then return "locked" end
    if not allCompleted(r.preGroup, c) then return "locked" end
    if type(r.preSingle) == "table" and #r.preSingle > 0 and not anyCompleted(r.preSingle, c) then return "locked" end
    return "available"
end

-- Classic XP reduction by level difference (approximation, rounded to 5)
function Data:EffectiveXp(r, level)
    if not r.xp then return nil end
    if level >= (self.maxLevel or 60) then return 0 end
    if not r.level or r.level <= 0 then return r.xp end
    local diff = level - r.level
    local pct
    if diff <= 5 then return r.xp
    elseif diff == 6 then pct = 0.8
    elseif diff == 7 then pct = 0.6
    elseif diff == 8 then pct = 0.4
    elseif diff == 9 then pct = 0.2
    else pct = 0.1 end
    return math.max(5, math.floor(r.xp * pct / 5 + 0.5) * 5)
end

---------------------------------------------------------------------------
-- Zone list for the Zone filter: IDs sorted by name, real zones before categories
---------------------------------------------------------------------------
local zoneOptions, zoneLabels
function Data:ZoneOptions()
    if zoneOptions then return zoneOptions end
    if not self.rows then return {} end
    zoneOptions, zoneLabels = {}, {}
    for _, r in ipairs(self.rows) do
        if not zoneLabels[r.zoneId] then
            zoneLabels[r.zoneId] = r.zone
            zoneOptions[#zoneOptions + 1] = r.zoneId
        end
    end
    table.sort(zoneOptions, function(a, b)
        if (a > 0) ~= (b > 0) then return a > 0 end       -- real zones first
        local la, lb = string.lower(zoneLabels[a]), string.lower(zoneLabels[b])
        if la ~= lb then return la < lb end
        return a < b
    end)
    return zoneOptions
end

function Data:ZoneLabel(id)
    if not zoneLabels then self:ZoneOptions() end
    return (zoneLabels and zoneLabels[id]) or zoneName(id)
end
