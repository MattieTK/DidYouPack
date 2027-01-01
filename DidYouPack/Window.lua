-- The warning over the flight map, and the settings.
local _, ns = ...
local S = ns.Supplies
local W = {}
ns.Window = W

local WIDTH, ROW = 310, 24

local function panel(name, parent)
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        edgeSize = 16, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(.08, .065, .045, .97)
    f:SetBackdropBorderColor(.57, .44, .25, 1)
    f:EnableMouse(true)
    f.rows = {}
    return f
end

local function label(parent, template, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    if text then fs:SetText(text) end
    return fs
end

local function button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- Row i of a panel: icon and name, with room for something on the right.
local function row(parent, i, top)
    local r = parent.rows[i]
    if not r then
        r = CreateFrame("Frame", nil, parent)
        r:SetSize(WIDTH - 28, ROW)
        r:SetPoint("TOPLEFT", 14, top - (i - 1) * ROW)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT")
        r.name = label(r, "GameFontHighlight")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 7, 0)
        r.count = label(r, "GameFontHighlight")
        parent.rows[i] = r
    end
    r:Show()
    return r
end

local function amount(entry, n) return BreakUpLargeNumbers(n) .. (entry.percent and "%" or "") end

local function fill(r, entry)
    r.entry = entry
    r.icon:SetTexture(entry.icon)
    r.name:SetText(entry.name)
end

-- The warning ---------------------------------------------------------------

local function buildWarning()
    -- Covers the map and takes its clicks, so no flight can be picked until you
    -- answer. The game's own flight buttons aren't touched.
    local cover = CreateFrame("Frame", "DidYouPackCover", UIParent)
    cover:SetFrameStrata("DIALOG")
    cover:EnableMouse(true)
    cover:Hide()
    cover:SetScript("OnHide", function(self) self:Hide() end) -- or it returns with the next map
    local shade = cover:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(cover)
    shade:SetColorTexture(0, 0, 0, .6)

    local f = panel("DidYouPackWarning", cover)
    f:SetPoint("CENTER")
    local title = label(f, "GameFontNormalLarge", "Did you pack?")
    title:SetPoint("TOP", 0, -14)
    local stay = button(f, "Back to town", 105, function() CloseTaxiMap() end)
    stay:SetPoint("BOTTOMLEFT", 12, 12)
    local settings = button(f, "Settings", 70, function() W:OpenSettings() end)
    settings:SetPoint("BOTTOM", 2, 12)
    local fly = button(f, "Fly anyway", 95, function() W:FlyAnyway() end)
    fly:SetPoint("BOTTOMRIGHT", -12, 12)
    W.cover, W.warning, W.stay, W.fly = cover, f, stay, fly
end

local function signature(short)
    local keys = {}
    for i, entry in ipairs(short) do keys[i] = entry.key .. "=" .. entry.have end
    return table.concat(keys, ",")
end

-- map: the flight map on screen, if it's one we know.
function W:Warn(short, map)
    local sig = signature(short)
    -- You said to fly anyway, and nothing has changed since.
    if self.ignored == sig and GetTime() - self.ignoredAt < 300 then return end
    if not self.cover then buildWarning() end
    self.sig = sig
    self.cover:SetParent(map or UIParent)
    self.cover:SetFrameStrata("DIALOG")
    self.cover:ClearAllPoints()
    self.cover:SetAllPoints(map or UIParent)
    for i, entry in ipairs(short) do
        local r = row(self.warning, i, -42)
        fill(r, entry)
        r.count:ClearAllPoints()
        r.count:SetPoint("RIGHT")
        r.count:SetText(("|cffff6060%s|r / %s"):format(amount(entry, entry.have), amount(entry, entry.need)))
    end
    for i = #short + 1, #self.warning.rows do self.warning.rows[i]:Hide() end
    self.warning:SetSize(WIDTH, 42 + #short * ROW + 46)
    self.cover:Show()
end

function W:FlyAnyway()
    self.ignored, self.ignoredAt = self.sig, GetTime()
    self.cover:Hide()
end

function W:HideWarning() if self.cover then self.cover:Hide() end end

-- Settings ------------------------------------------------------------------

local function buildSettings()
    local f = panel("DidYouPackSettings", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG") -- over the warning
    f:SetPoint("CENTER")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    -- Changed from the warning: it may have less to say now, or nothing.
    f:SetScript("OnHide", function()
        if not (W.cover and W.cover:IsShown()) then return end
        local short = S:Short()
        if #short > 0 then W:Warn(short, W.cover:GetParent()) else W:HideWarning() end
    end)
    tinsert(UISpecialFrames, "DidYouPackSettings") -- Escape closes it
    local title = label(f, "GameFontNormalLarge", "Did You Pack?")
    title:SetPoint("TOP", 0, -14)
    local hint = label(f, "GameFontHighlightSmall", "Warn me below these amounts. 0 turns one off.")
    hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() f:Hide() end)
    local every = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    every:SetSize(24, 24)
    every:SetPoint("BOTTOMLEFT", 12, 10)
    every:SetScript("OnClick", function(self) ns.db.everywhere = self:GetChecked() and true or false end)
    local text = label(f, "GameFontHighlight", "Check at every flight master, not just in cities")
    text:SetPoint("LEFT", every, "RIGHT", 2, 0)
    W.settings, W.every = f, every
end

local function needBox(r)
    local box = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
    box:SetSize(44, 20)
    box:SetPoint("RIGHT")
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(4)
    box:SetScript("OnTextChanged", function(self, typed)
        local n = tonumber(self:GetText())
        if not typed or not n then return end
        if r.entry.percent then n = math.min(n, 100) end
        ns.db.need[r.entry.key] = n
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    -- Shows what was kept, if it was left blank or over 100%.
    box:SetScript("OnEditFocusLost", function(self) self:SetText(tostring(ns.db.need[r.entry.key] or r.entry.default)) end)
    return box
end

function W:OpenSettings()
    if not self.settings then buildSettings() end
    local list = S:List()
    for i, entry in ipairs(list) do
        local r = row(self.settings, i, -58)
        fill(r, entry)
        r.box = r.box or needBox(r)
        r.box:SetText(tostring(entry.need))
        r.count:ClearAllPoints()
        r.count:SetPoint("RIGHT", r.box, "LEFT", -12, 0)
        r.count:SetText("|cff9d9a8fhave " .. amount(entry, entry.have) .. "|r")
    end
    for i = #list + 1, #self.settings.rows do self.settings.rows[i]:Hide() end
    self.every:SetChecked(ns.db.everywhere)
    self.settings:SetSize(WIDTH, 58 + #list * ROW + 44)
    self.settings:Show()
end

function W:ToggleSettings()
    if self.settings and self.settings:IsShown() then self.settings:Hide() else self:OpenSettings() end
end
