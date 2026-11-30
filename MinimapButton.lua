local _, ns = ...
local L = ns.L

-- Minimap button. Uses LibDBIcon (shipped with Questie and many other addons) when available,
-- so minimap button collectors can manage it; otherwise falls back to a built-in button.
local Minimap_ = {}
ns.Minimap = Minimap_

local NAME = "AdvancedQuestGrid"
local ICON = "Interface\\AddOns\\AdvancedQuestGrid\\media\\icon"

local function onClick()
    SlashCmdList.ADVANCEDQUESTGRID("")
end

local function fillTooltip(tt)
    tt:AddLine(L.title, 1, 0.82, 0)
    tt:AddLine(L.minimap.click, 1, 1, 1)
    tt:AddLine(L.minimap.drag, 1, 1, 1)
    tt:AddLine(L.minimap.hide, 0.6, 0.6, 0.6)
end

---------------------------------------------------------------------------
-- Built-in button (when LibDBIcon is not available)
---------------------------------------------------------------------------
local button

local function updatePosition()
    local angle = math.rad(ns.db.minimap.minimapPos or 220)
    local radius = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
    ns.db.minimap.minimapPos = math.deg(atan2(py - my, px - mx)) % 360
    updatePosition()
end

local function createOwnButton()
    button = CreateFrame("Button", "AdvancedQuestGridMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- trim the gold frame inside the round button
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", onClick)
    button:SetScript("OnDragStart", function(s) s:SetScript("OnUpdate", onDragUpdate) end)
    button:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
        fillTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    updatePosition()
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
local LDBIcon

function Minimap_:Init()
    ns.db.minimap = ns.db.minimap or {}
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
    if LDB and LDBIcon then
        local obj = LDB:NewDataObject(NAME, {
            type = "launcher",
            text = L.title,
            icon = ICON,
            OnClick = onClick,
            OnTooltipShow = fillTooltip,
        })
        LDBIcon:Register(NAME, obj, ns.db.minimap)   -- stores position and visibility in ns.db.minimap
    else
        LDBIcon = nil
        createOwnButton()
        button:SetShown(not ns.db.minimap.hide)
    end
end

function Minimap_:Toggle()
    local hide = not ns.db.minimap.hide
    ns.db.minimap.hide = hide
    if LDBIcon then
        if hide then LDBIcon:Hide(NAME) else LDBIcon:Show(NAME) end
    elseif button then
        button:SetShown(not hide)
    end
    print(L.title .. " : " .. (hide and L.minimap.hidden or L.minimap.shown))
end
