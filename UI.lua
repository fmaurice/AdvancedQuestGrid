local _, ns = ...
local L = ns.L
local Data = ns.Data

local UI = {}
ns.UI = UI

local ROW_HEIGHT = 18
local NUM_ROWS = 24
local PAD = 12

local STATUS_COLOR = {
    available = "|cff40c040", locked = "|cffff9933", active = "|cffffd100",
    done = "|cff808080", na = "|cffb04040",
}
local FAC_COLOR = { A = "|cff4a8fe0", H = "|cffd9483b", B = "|cffb0b48a" }

-- Columns: kind = text | num | multi; get(r) = sort/display value, value(r) = filter value (defaults to get)
local COLUMNS = {
    { key = "id",       width = 52,  kind = "num",  align = "RIGHT", noFilter = true, get = function(r) return r.id end },
    { key = "name",     width = 220, kind = "text", get = function(r) return r.name end },
    { key = "zone",     width = 150, kind = "multi", search = true, menuWidth = 220,
      get = function(r) return r.zone end,           -- sort and display: name
      value = function(r) return r.zoneId end,       -- filter: zone (or category) ID
      options = function() return ns.Data:ZoneOptions() end,
      label = function(v) return ns.Data:ZoneLabel(v) end },
    { key = "type",     width = 82,  kind = "multi", get = function(r) return r.type end,
      options = { "zone", "class", "profession", "event", "special" }, label = function(v) return L.type[v] end },
    { key = "level",    width = 84,  kind = "num",  align = "RIGHT",
      get = function(r) return (r.level and r.level > 0) and r.level or nil end },  -- variable level sorts last
    { key = "reqLevel", width = 84,  kind = "num",  align = "RIGHT", get = function(r) return r.reqLevel end },
    { key = "xp",       width = 104, kind = "num",  align = "RIGHT", get = function(r) return r._xp end },
    { key = "faction",  width = 74,  kind = "multi", get = function(r) return r.fac end,
      options = { "A", "H", "B" }, label = function(v) return L.fac[v] end,
      color = function(v) return FAC_COLOR[v] end },
    { key = "status",   width = 120, kind = "multi", get = function(r) return r._status end,
      options = { "available", "locked", "active", "done", "na" },
      label = function(v) return L.status[v] end,
      color = function(v) return STATUS_COLOR[v] end,
      notLabels = true,                           -- button shows "Not impossible" when only that status is hidden
      defaultHide = { na = true } },
}
local colByKey = {}
for _, c in ipairs(COLUMNS) do colByKey[c.key] = c end
UI.columns = colByKey

local TABLE_WIDTH = 0
for _, c in ipairs(COLUMNS) do TABLE_WIDTH = TABLE_WIDTH + c.width end

local filtered = {}
local offset = 0

---------------------------------------------------------------------------
-- Filtering / sorting
---------------------------------------------------------------------------
local function db() return ns.db end

local function playerLevel()
    local lvl = tonumber(db().level or "")
    if lvl and lvl >= 1 then return lvl end
    return Data.realLevel or UnitLevel("player") or 1
end

local function splitTerms(s)
    local t = {}
    for w in string.gmatch(string.lower(s or ""), "%S+") do t[#t + 1] = w end
    return t
end

local function textMatches(value, terms)
    local v = string.lower(value or "")
    for _, t in ipairs(terms) do
        if string.sub(t, 1, 1) == "-" and #t > 1 then
            if string.find(v, string.sub(t, 2), 1, true) then return false end
        elseif not string.find(v, t, 1, true) then
            return false
        end
    end
    return true
end

-- Checkbox filters: filters[<column>.."Hide"] = { [value] = true } for each hidden value
local function copy(t) local o = {}; for k, v in pairs(t or {}) do o[k] = v end; return o end
local function hideSet(c)
    local f, k = db().filters, c.key .. "Hide"
    if type(f[k]) ~= "table" then f[k] = copy(c.defaultHide) end
    return f[k]
end

function UI:Recompute()
    local rows = Data.rows
    if not rows then return end
    local f = db().filters
    local level = playerLevel()
    local searchTerms = splitTerms(f.search)
    local textTerms = {}
    for _, c in ipairs(COLUMNS) do
        if c.kind == "text" and f[c.key] and f[c.key] ~= "" then textTerms[c.key] = splitTerms(f[c.key]) end
    end

    local hides = {}
    for _, c in ipairs(COLUMNS) do if c.kind == "multi" then hides[c.key] = hideSet(c) end end
    wipe(filtered)
    for _, r in ipairs(rows) do
        r._status = Data:Status(r, level)
        r._xp = Data:EffectiveXp(r, level)
        local ok = #searchTerms == 0 or textMatches(r.search, searchTerms)
        if ok then
            for _, c in ipairs(COLUMNS) do
                if c.kind == "text" then
                    if textTerms[c.key] and not textMatches(c.get(r), textTerms[c.key]) then ok = false end
                elseif c.kind == "num" then
                    local mn, mx = tonumber(f[c.key .. "Min"] or ""), tonumber(f[c.key .. "Max"] or "")
                    if mn or mx then
                        local v = c.get(r)
                        if not v or (mn and v < mn) or (mx and v > mx) then ok = false end
                    end
                elseif c.kind == "multi" then
                    if hides[c.key][(c.value or c.get)(r)] then ok = false end
                end
                if not ok then break end
            end
        end
        if ok then filtered[#filtered + 1] = r end
    end

    local sort = db().sort
    table.sort(filtered, function(a, b)
        for _, s in ipairs(sort) do
            local c = colByKey[s.key]
            if c then
                local va, vb = c.get(a), c.get(b)
                if s.key == "type" then va, vb = L.type[va], L.type[vb]
                elseif s.key == "faction" then va, vb = L.fac[va], L.fac[vb] end
                if va ~= vb then
                    if va == nil then return false end      -- empty values always last
                    if vb == nil then return true end
                    if type(va) == "string" then va, vb = string.lower(va), string.lower(vb) end
                    if s.dir > 0 then return va < vb else return va > vb end
                end
            end
        end
        return a.id < b.id
    end)

    local maxOffset = math.max(0, #filtered - NUM_ROWS)
    if offset > maxOffset then offset = maxOffset end
    self:Render()
end

---------------------------------------------------------------------------
-- Widget helpers
---------------------------------------------------------------------------
local function fmtNumber(n)
    if not n then return "" end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local debounceToken = 0
local function scheduleRecompute()
    debounceToken = debounceToken + 1
    local token = debounceToken
    C_Timer.After(0.15, function()
        if token == debounceToken then offset = 0; UI:Recompute() end
    end)
end

local function makeEditBox(parent, width, numeric)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width, 18)
    e:SetAutoFocus(false)
    e:SetFontObject("GameFontHighlightSmall")
    if numeric then e:SetNumeric(true); e:SetMaxLetters(6) end
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    return e
end

-- Small custom dropdown menu (avoids menu APIs that differ between clients).
-- build(query) -> items : { { text =, onClick =, checked = fn|nil, keepOpen = bool, separator = bool }, ... }
-- Scrolls with the mouse wheel past MENU_ROWS lines; optional search box.
local popup
local ITEM_H, SEP_H, MENU_ROWS = 16, 7, 22

local function newMenuButton()
    local b = CreateFrame("Button", nil, popup)
    b:SetHeight(ITEM_H)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetWordWrap(false)
    b.box = b:CreateTexture(nil, "ARTWORK")
    b.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 4, 0)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.check:SetSize(14, 14)
    b.check:SetPoint("LEFT", 4, 0)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetColorTexture(1, 1, 1, 0.15)
    b.line:SetHeight(1)
    b.line:SetPoint("LEFT", 4, 0)
    b.line:SetPoint("RIGHT", -4, 0)
    return b
end

local function layoutPopup()
    local items = popup.build(popup.query or "")
    popup.items = items
    local hasChecks = false
    for _, it in ipairs(items) do if it.checked then hasChecks = true end end
    local maxScroll = math.max(0, #items - MENU_ROWS)
    popup.scroll = math.min(math.max(popup.scroll or 0, 0), maxScroll)

    local top = popup.searchBox:IsShown() and -28 or -4
    local width, y = popup.minWidth or 150, top
    local n = 0
    for i = popup.scroll + 1, math.min(#items, popup.scroll + MENU_ROWS) do
        local it = items[i]
        n = n + 1
        local b = popup.buttons[n]
        if not b then b = newMenuButton(); popup.buttons[n] = b end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4, y)
        b:SetPoint("RIGHT", maxScroll > 0 and -12 or -4, 0)
        if it.separator then
            b:SetHeight(SEP_H)
            b.text:SetText("")
            b.box:Hide(); b.check:Hide(); b.line:Show()
            b:EnableMouse(false)
            y = y - SEP_H
        else
            b:SetHeight(ITEM_H)
            b:EnableMouse(true)
            b.line:Hide()
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", hasChecks and 22 or 6, 0)
            b.text:SetText(it.text)
            b.box:SetShown(it.checked ~= nil)
            b.check:SetShown(it.checked ~= nil and it.checked() or false)
            b:SetScript("OnClick", function()
                if not it.keepOpen then popup:Hide() end
                it.onClick()
                if it.keepOpen and popup:IsShown() then layoutPopup() end
            end)
            width = math.max(width, b.text:GetStringWidth() + (hasChecks and 34 or 20) + (maxScroll > 0 and 8 or 0))
            y = y - ITEM_H
        end
        b:Show()
    end
    for i = n + 1, #popup.buttons do popup.buttons[i]:Hide() end
    popup.minWidth = width            -- width never shrinks while scrolling
    popup:SetSize(width, -y + 4)

    -- Scroll indicator
    local bar = popup.bar
    if maxScroll > 0 then
        local trackH = -y + top - 4
        local h = math.max(12, trackH * MENU_ROWS / #items)
        bar:SetHeight(h)
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", -5, top - (trackH - h) * popup.scroll / maxScroll)
        bar:Show()
    else
        bar:Hide()
    end
end

local function openMenu(anchor, build, opts)
    if not popup then
        popup = CreateFrame("Frame", nil, UI.frame, "BackdropTemplate")
        popup:SetFrameStrata("DIALOG")
        popup:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        popup:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
        popup.buttons = {}
        popup:EnableMouseWheel(true)
        popup:SetScript("OnMouseWheel", function(_, delta)
            popup.scroll = (popup.scroll or 0) - delta * 3
            layoutPopup()
        end)
        popup.bar = popup:CreateTexture(nil, "OVERLAY")
        popup.bar:SetColorTexture(1, 0.82, 0, 0.5)
        popup.bar:SetWidth(4)
        local sb = makeEditBox(popup, 140, false)
        sb:SetPoint("TOPLEFT", 12, -6)
        sb:SetPoint("RIGHT", -8, 0)
        sb:SetScript("OnTextChanged", function(s, user)
            if user then popup.query = string.lower(s:GetText()); popup.scroll = 0; layoutPopup() end
        end)
        sb.placeholder = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sb.placeholder:SetPoint("LEFT", sb, "LEFT", 2, 0)
        sb.placeholder:SetText(L.menuSearch)
        sb:HookScript("OnTextChanged", function(s) sb.placeholder:SetShown(s:GetText() == "") end)
        popup.searchBox = sb
    end
    if popup:IsShown() and popup.anchor == anchor then popup:Hide(); return end
    popup.anchor = anchor
    popup.build = build
    popup.query, popup.scroll, popup.minWidth = "", 0, (opts and opts.width) or 150
    popup.searchBox:SetText("")
    popup.searchBox.placeholder:Show()
    popup.searchBox:SetShown(opts and opts.search or false)
    layoutPopup()
    popup:ClearAllPoints()
    popup:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    if anchor:GetLeft() and anchor:GetLeft() < 400 then
        popup:ClearAllPoints()
        popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    end
    popup:Show()
end

-- Values offered by a checkbox filter (fixed list or computed from the data)
local function optionsOf(c)
    if type(c.options) == "function" then return c.options() end
    return c.options
end

-- Label of a checkbox filter button, based on hidden values
function UI:MultiLabel(c)
    local hide, options = hideSet(c), optionsOf(c)
    local shown, hidden = {}, {}
    for _, v in ipairs(options) do
        if hide[v] then hidden[#hidden + 1] = v else shown[#shown + 1] = v end
    end
    if #hidden == 0 then return L.any end
    if #shown == 0 then return L.none end
    if #shown == 1 then return c.label(shown[1]) end
    if #hidden == 1 and c.notLabels and L.statusNot[hidden[1]] then return L.statusNot[hidden[1]] end
    return string.format(L.multiCount, #shown, #options)
end

-- Checkbox menu (stays open): "Show all", "Hide all", then one checkbox per value.
-- With a search query, the list and both actions only apply to matching values.
function UI:MultiMenuItems(c, onChange, query)
    query = query or ""
    local matching = {}
    for _, v in ipairs(optionsOf(c)) do
        if query == "" or string.find(string.lower(c.label(v)), query, 1, true) then matching[#matching + 1] = v end
    end
    local function toggle(v) local hide = hideSet(c); hide[v] = not hide[v] or nil; onChange() end
    local function setAll(hidden)
        local hide = hideSet(c)
        for _, v in ipairs(matching) do hide[v] = hidden or nil end
        onChange()
    end
    local items = {
        { text = L.showAll, keepOpen = true, onClick = function() setAll(false) end },
        { text = L.hideAll, keepOpen = true, onClick = function() setAll(true) end },
        { separator = true },
    }
    for _, v in ipairs(matching) do
        local color = c.color and c.color(v)
        items[#items + 1] = {
            text = color and (color .. c.label(v) .. "|r") or c.label(v), keepOpen = true,
            checked = function() return not hideSet(c)[v] end,
            onClick = function() toggle(v) end,
        }
    end
    return items
end

---------------------------------------------------------------------------
-- Main window
---------------------------------------------------------------------------
function UI:Create()
    if self.frame then return end
    local f = CreateFrame("Frame", "AdvancedQuestGridFrame", UIParent, "BackdropTemplate")
    self.frame = f
    f:SetSize(TABLE_WIDTH + PAD * 2 + 16, 118 + NUM_ROWS * ROW_HEIGHT + 34)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local point, _, relPoint, x, y = s:GetPoint()
        db().point = { point, relPoint, x, y }
    end)
    local p = db().point
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER") end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
    f:SetBackdropColor(0.07, 0.06, 0.05, 0.96)
    f:Hide()
    tinsert(UISpecialFrames, "AdvancedQuestGridFrame")
    f:SetScript("OnHide", function() if popup then popup:Hide() end end)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD + 4, -14)
    title:SetText(L.title)

    self.countText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.countText:SetPoint("LEFT", title, "RIGHT", 16, 0)

    -- Toolbar: search, level, reset
    local fl = db().filters
    local search = makeEditBox(f, 330, false)
    search:SetPoint("TOPLEFT", PAD + 8, -40)
    search:SetText(fl.search or "")
    search:SetScript("OnTextChanged", function(s, user) if user then fl.search = s:GetText(); scheduleRecompute() end end)
    self.search = search
    local searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchLabel:SetPoint("LEFT", search, "LEFT", 2, 0)
    searchLabel:SetText(L.search)
    local function updatePlaceholder() searchLabel:SetShown(search:GetText() == "" and not search:HasFocus()) end
    search:HookScript("OnEditFocusGained", updatePlaceholder)
    search:HookScript("OnEditFocusLost", updatePlaceholder)
    search:HookScript("OnTextChanged", updatePlaceholder)
    updatePlaceholder()

    local lvlLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lvlLabel:SetPoint("LEFT", search, "RIGHT", 18, 0)
    lvlLabel:SetText(L.myLevel)
    local lvl = makeEditBox(f, 34, true)
    lvl:SetMaxLetters(2)
    lvl:SetPoint("LEFT", lvlLabel, "RIGHT", 8, 0)
    lvl:SetText(db().level or "")
    lvl:SetScript("OnTextChanged", function(s, user) if user then db().level = s:GetText(); scheduleRecompute() end end)
    lvl:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_BOTTOM"); GameTooltip:SetText(L.myLevelTip, 1, 1, 1, 1, true); GameTooltip:Show()
    end)
    lvl:SetScript("OnLeave", GameTooltip_Hide)
    self.levelBox = lvl

    local reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    reset:SetSize(110, 22)
    reset:SetPoint("TOPRIGHT", -PAD - 24, -38)
    reset:SetText(L.reset)
    reset:SetScript("OnClick", function() UI:ResetFilters() end)

    -- Headers and filters
    local x = PAD + 4
    self.headers, self.filterWidgets = {}, {}
    for _, c in ipairs(COLUMNS) do
        local h = CreateFrame("Button", nil, f)
        h:SetSize(c.width, 20)
        h:SetPoint("TOPLEFT", x, -68)
        h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        -- Sort arrow: game texture (the game font has no ▲▼ glyphs)
        h.arrow = h:CreateTexture(nil, "OVERLAY")
        h.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
        h.arrow:SetSize(9, 8)
        h.arrow:Hide()
        if c.align == "RIGHT" then
            h.text:SetPoint("RIGHT", -4, 0)
            h.arrow:SetPoint("RIGHT", h.text, "LEFT", -2, 0)
        else
            h.text:SetPoint("LEFT", 4, 0)
            h.arrow:SetPoint("LEFT", h.text, "RIGHT", 2, 0)
        end
        h:SetScript("OnClick", function() UI:ToggleSort(c.key, IsShiftKeyDown()) end)
        self.headers[c.key] = h

        local fy = -90
        if c.noFilter then
            -- no filter for this column
        elseif c.kind == "text" then
            local e = makeEditBox(f, c.width - 10, false)
            e:SetPoint("TOPLEFT", x + 6, fy)
            e:SetText(fl[c.key] or "")
            e:SetScript("OnTextChanged", function(s, user) if user then fl[c.key] = s:GetText(); scheduleRecompute() end end)
            self.filterWidgets[c.key] = { e }
        elseif c.kind == "num" then
            local w = math.floor((c.width - 12) / 2)
            local mn = makeEditBox(f, w - 4, true)
            mn:SetPoint("TOPLEFT", x + 6, fy)
            local mx = makeEditBox(f, w - 4, true)
            mx:SetPoint("LEFT", mn, "RIGHT", 8, 0)
            for _, pair in ipairs({ { mn, "Min" }, { mx, "Max" } }) do
                local box, suffix = pair[1], pair[2]
                box:SetText(fl[c.key .. suffix] or "")
                box:SetScript("OnTextChanged", function(s, user)
                    if user then fl[c.key .. suffix] = s:GetText(); scheduleRecompute() end
                end)
            end
            self.filterWidgets[c.key] = { mn, mx }
        elseif c.kind == "multi" then
            local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
            b:SetSize(c.width - 4, 20)
            b:SetPoint("TOPLEFT", x + 2, fy + 1)
            b:SetNormalFontObject("GameFontHighlightSmall")
            b.refreshLabel = function() b:SetText(UI:MultiLabel(c)) end
            b.refreshLabel()
            local function changed()
                b.refreshLabel()
                offset = 0
                UI:Recompute()
            end
            b:SetScript("OnClick", function(s)
                openMenu(s, function(query) return UI:MultiMenuItems(c, changed, query) end,
                    { search = c.search, width = c.menuWidth })
            end)
            self.filterWidgets[c.key] = { b }
        end
        x = x + c.width
    end

    -- Rows
    local list = CreateFrame("Frame", nil, f)
    list:SetPoint("TOPLEFT", PAD + 4, -116)
    list:SetSize(TABLE_WIDTH, NUM_ROWS * ROW_HEIGHT)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) UI:Scroll(-delta * 3) end)
    self.list = list

    self.rows = {}
    for i = 1, NUM_ROWS do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(TABLE_WIDTH, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        if i % 2 == 0 then
            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.03)
        end
        row.cells = {}
        local cx = 0
        for _, c in ipairs(COLUMNS) do
            local fs = row:CreateFontString(nil, "OVERLAY", c.key == "name" and "GameFontNormalSmall" or "GameFontHighlightSmall")
            fs:SetPoint("LEFT", cx + 4, 0)
            fs:SetWidth(c.width - 8)
            fs:SetJustifyH(c.align or "LEFT")
            fs:SetWordWrap(false)
            row.cells[c.key] = fs
            cx = cx + c.width
        end
        row:SetScript("OnEnter", function(s) if s.data then UI:ShowTooltip(s, s.data) end end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        self.rows[i] = row
    end

    -- Scroll bar
    local slider = CreateFrame("Slider", nil, f, "BackdropTemplate")
    slider:SetOrientation("VERTICAL")
    slider:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, 0)
    slider:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 4, 0)
    slider:SetWidth(12)
    slider:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    slider:SetBackdropColor(1, 1, 1, 0.05)
    slider:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    slider:SetMinMaxValues(0, 0)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:SetValue(0)
    slider:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        if value ~= offset then offset = value; UI:Render(true) end
    end)
    self.slider = slider

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", PAD + 6, 14)
    hint:SetText(L.hint)

    self:UpdateHeaders()
end

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
function UI:UpdateHeaders()
    local sort = db().sort
    for _, c in ipairs(COLUMNS) do
        local h = self.headers[c.key]
        local label, dir = L.col[c.key], nil
        for i, s in ipairs(sort) do
            if s.key == c.key then
                dir = s.dir
                if #sort > 1 then label = label .. " " .. i end   -- sort rank
            end
        end
        h.text:SetText(label)
        if dir then
            -- UI-SortArrow points down; flipped texture coordinates point up
            if dir > 0 then h.arrow:SetTexCoord(0, 0.5625, 1, 0) else h.arrow:SetTexCoord(0, 0.5625, 0, 1) end
            h.arrow:Show()
        else
            h.arrow:Hide()
        end
    end
end

function UI:Render(fromSlider)
    if not self.frame then return end
    for i, row in ipairs(self.rows) do
        local r = filtered[offset + i]
        row.data = r
        if r then
            local c = row.cells
            c.id:SetText(r.id)
            c.name:SetText(r.name)
            c.zone:SetText(r.zone)
            c.type:SetText(r.typeLabel)
            c.level:SetText((r.level and r.level > 0) and r.level or "|cff808080var|r")
            c.reqLevel:SetText(r.reqLevel or "")
            c.xp:SetText(r._xp and fmtNumber(r._xp) or "|cff808080—|r")
            c.faction:SetText(FAC_COLOR[r.fac] .. r.facLabel .. "|r")
            c.status:SetText(STATUS_COLOR[r._status] .. L.status[r._status] .. "|r")
            row:Show()
        else
            row:Hide()
        end
    end
    local maxOffset = math.max(0, #filtered - NUM_ROWS)
    self.slider:SetMinMaxValues(0, maxOffset)
    if not fromSlider then self.slider:SetValue(offset) end
    self.slider:SetShown(maxOffset > 0)

    local totalXp = 0
    for _, r in ipairs(filtered) do totalXp = totalXp + (r._xp or 0) end
    self.countText:SetText(string.format(L.count, fmtNumber(#filtered), fmtNumber(#Data.rows), fmtNumber(totalXp)))
end

function UI:Scroll(delta)
    local maxOffset = math.max(0, #filtered - NUM_ROWS)
    offset = math.min(maxOffset, math.max(0, offset + delta))
    self:Render()
end

function UI:ToggleSort(key, secondary)
    local sort = db().sort
    local idx
    for i, s in ipairs(sort) do if s.key == key then idx = i end end
    if secondary then
        if not idx then table.insert(sort, { key = key, dir = 1 })
        elseif sort[idx].dir > 0 then sort[idx].dir = -1
        else table.remove(sort, idx) end
    else
        local dir = (idx == 1 and sort[1].dir > 0) and -1 or 1
        wipe(sort)
        sort[1] = { key = key, dir = dir }
    end
    self:UpdateHeaders()
    offset = 0
    self:Recompute()
end

function UI:ResetFilters()
    wipe(db().filters)
    db().filters.statusHide = { na = true }   -- default: hide impossible quests
    db().level = nil
    db().sort = { { key = "level", dir = 1 }, { key = "name", dir = 1 } }
    self.search:SetText("")
    self.levelBox:SetText("")
    for key, widgets in pairs(self.filterWidgets) do
        local w = widgets[1]
        if w.refreshLabel then w.refreshLabel() else for _, e in ipairs(widgets) do e:SetText("") end end
    end
    self:UpdateHeaders()
    offset = 0
    self:Recompute()
end

function UI:ShowTooltip(owner, r)
    local T = L.tip
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(r.name, 1, 0.82, 0)
    GameTooltip:AddLine(string.format("%s%s|r  ·  %s", STATUS_COLOR[r._status], L.status[r._status], L.statusTip[r._status] or ""), 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    if r.objective ~= "" then
        GameTooltip:AddLine(T.objective, 1, 0.82, 0)
        GameTooltip:AddLine(r.objective, 1, 1, 1, true)
    end
    if r.giver ~= "" then GameTooltip:AddDoubleLine(T.giver, r.giver, 1, 0.82, 0, 1, 1, 1) end
    if r.ender ~= "" then GameTooltip:AddDoubleLine(T.ender, r.ender, 1, 0.82, 0, 1, 1, 1) end
    GameTooltip:AddDoubleLine(T.zone, r.zone .. (r.subzone and (" · " .. r.subzone) or ""), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine(string.format(T.level, (r.level and r.level > 0) and r.level or T.varLevel, r.reqLevel or "?"), 0.8, 0.8, 0.8)
    if r.xp then
        GameTooltip:AddLine(string.format(T.xp, fmtNumber(r.xp), fmtNumber(r._xp)), 0.8, 0.8, 0.8)
    end
    local pre = {}
    for _, list in ipairs({ r.preGroup, r.preSingle }) do
        if type(list) == "table" then
            for _, id in ipairs(list) do
                local done = Data.completed[id]
                pre[#pre + 1] = (done and "|cff40c040" or "|cffff9933") .. (QuestDB.name(id) or ("#" .. id)) .. "|r"
            end
        end
    end
    if #pre > 0 then GameTooltip:AddLine(T.prereq .. " : " .. table.concat(pre, ", "), 1, 1, 1, true) end
    GameTooltip:AddLine("ID " .. r.id, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

function UI:Toggle()
    self:Create()
    if self.frame:IsShown() then self.frame:Hide(); return end
    self.frame:Show()
    if not Data.rows then
        self.countText:SetText(L.loading)
        C_Timer.After(0.05, function()
            Data:Build()
            Data:RefreshAll()
            UI:Recompute()
        end)
    else
        Data:RefreshAll()
        self:Recompute()
    end
end

function UI:IsShown()
    return self.frame and self.frame:IsShown()
end
