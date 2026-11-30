local ADDON, ns = ...
local L = ns.L
local Data, UI = ns.Data, ns.UI

local CONTRACT = 4  -- Enum.classKeys (contract 4), factionRaceMasks / raceMaskById (contract 3)

local DEFAULTS = {
    filters = { statusHide = { na = true } },
    sort = { { key = "level", dir = 1 }, { key = "name", dir = 1 } },
}

local function applyDefaults(t, d)
    for k, v in pairs(d) do
        if t[k] == nil then
            if type(v) == "table" then t[k] = {}; applyDefaults(t[k], v) else t[k] = v end
        end
    end
end

local events = CreateFrame("Frame")
local refreshPending = false

local function scheduleRefresh()
    if refreshPending or not UI:IsShown() or not Data.rows then return end
    refreshPending = true
    C_Timer.After(0.5, function()
        refreshPending = false
        if UI:IsShown() then
            Data:RefreshAll()
            UI:Recompute()
        end
    end)
end

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        AdvancedQuestGridDB = AdvancedQuestGridDB or {}
        applyDefaults(AdvancedQuestGridDB, DEFAULTS)
        ns.db = AdvancedQuestGridDB
    elseif event == "PLAYER_LOGIN" then
        local okButton, err = pcall(ns.Minimap.Init, ns.Minimap)
        if not okButton then print("|cffff5555Advanced Quest Grid (minimap): " .. tostring(err) .. "|r") end
        local ok, message = false, "LibQuestieDB not found"
        if LibQuestieDB and LibQuestieDB.RequireContract then
            ok, message = LibQuestieDB.RequireContract(CONTRACT)
        end
        if not ok then
            print("|cffff5555" .. string.format(L.noQuestieDB, tostring(message)) .. "|r")
            return
        end
        ns.ready = true
        for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP" }) do
            pcall(events.RegisterEvent, events, e)
        end
    else
        scheduleRefresh()
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

SLASH_ADVANCEDQUESTGRID1 = "/aqg"
SLASH_ADVANCEDQUESTGRID2 = "/questgrid"
SlashCmdList.ADVANCEDQUESTGRID = function(msg)
    local cmd = string.match(string.lower(msg or ""), "^%s*(.-)%s*$")
    if cmd == "minimap" then
        ns.Minimap:Toggle()
        return
    end
    if not ns.ready then
        print("|cffff5555" .. string.format(L.noQuestieDB, "not ready") .. "|r")
        return
    end
    UI:Toggle()
end

-- Entry in the minimap addon compartment menu, when the client has one
function AdvancedQuestGrid_OnAddonCompartmentClick()
    SlashCmdList.ADVANCEDQUESTGRID()
end
