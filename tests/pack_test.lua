-- Loads Did You Pack? against a small WoW mock and opens flight maps: what it
-- asks each class for, when it stops you, and what the settings change. This
-- proves wiring and sums, not native rendering, layering or taint.
local frames, methods = {}, {}
local function object(parent)
    local f = setmetatable({ parent = parent, scripts = {}, events = {}, shown = true, text = "" }, { __index = methods })
    frames[#frames + 1] = f
    return f
end
for _, name in ipairs({ "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetSize", "SetAllPoints", "ClearAllPoints",
    "SetPoint", "SetFrameStrata", "SetColorTexture", "SetAutoFocus", "SetNumeric", "SetMaxLetters", "SetClampedToScreen",
    "SetMovable", "RegisterForDrag", "StartMoving", "StopMovingOrSizing", "ClearFocus" }) do methods[name] = function() end end
function methods:CreateTexture() return object(self) end
function methods:CreateFontString() return object(self) end
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:EnableMouse(v) self.mouse = v end
function methods:SetTexture(t) self.texture = t end
function methods:SetText(t) self.text = t end
function methods:GetText() return self.text end
function methods:SetChecked(v) self.checked = v end
function methods:GetChecked() return self.checked end
function methods:SetParent(p) self.parent = p end
function methods:GetParent() return self.parent end
function methods:IsShown() return self.shown end
function methods:Show() self.shown = true end
-- Hiding a frame also runs its visible children's OnHide, as the game does.
function methods:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
    for _, f in ipairs(frames) do if f.parent == self and f.shown and f.scripts.OnHide then f.scripts.OnHide(f) end end
end
function CreateFrame(_, name, parent) local f = object(parent); if name then _G[name] = f end return f end
UIParent, SlashCmdList, UISpecialFrames, tinsert = object(), {}, {}, table.insert
function BreakUpLargeNumbers(n) return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end

local interface = 16001
function GetBuildInfo() return "1.60.1", "71619", "Dec 22 2026", interface end
local clock, timers = 1000, {}
function GetTime() return clock end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function fire(event)
    for _, f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f, event) end end
    local due = timers; timers = {}
    for _, fn in ipairs(due) do fn() end
end

INVSLOT_AMMO, INVSLOT_RANGED, INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED = 0, 18, 1, 19
Enum = { ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Bows = 2, Guns = 3, Crossbow = 18 }, FlightPathState = { Current = 0, Reachable = 1 } }
local class, spells, bags, worn, resting, node, usesAmmo, ammoNeeded
function UnitClass() return class, class end
function UnitUsesAmmo() return usesAmmo end
function IsResting() return resting end
function GetTaxiMapID() return 1 end
C_TaxiMap = { GetAllTaxiNodes = function() return { { nodeID = 99, state = 1 }, { nodeID = node, state = 0 } } end }
C_PaperDollInfo = { AmmoNeeded = function() return ammoNeeded end }
C_SpellBook = { IsSpellKnown = function(id) return spells[id] == true end }
-- Three legacy trees of one talent each; Reagent Economy is in the second.
local legacy, noTrees
Constants = { LegacyConsts = { LEGACY_TREE_PROFESSIONS_ID = 1187, LEGACY_TREE_ADVENTURE_ID = 1188, LEGACY_TREE_PROGRESSION_ID = 1189 } }
C_Traits = {
    GetConfigIDByTreeID = function(tree) if not noTrees then return tree * 10 end end,
    GetTreeNodes = function(tree) return { tree } end,
    GetNodeInfo = function(config, node) assert(config == node * 10); return { currentRank = legacy[node] or 0, entryIDs = { node } } end,
    GetEntryInfo = function(_, entry) return { definitionID = entry } end,
    GetDefinitionInfo = function(id) return { spellID = id == 1188 and 1225503 or 1225485 } end,
}
local BOW, THROWN, ARROW = 2504, 2947, 2512
local requested = {}
C_Item = {
    GetItemNameByID = function(id) return id == ARROW and "Rough Arrow" or nil end,
    RequestLoadItemDataByID = function(id) requested[id] = true end,
    GetItemIconByID = function(id) return id end,
    GetItemCount = function(id) return bags[id] or 0 end,
    GetItemInfoInstant = function(id) return id, "", "", "", 0, 2, id == BOW and 2 or 16 end,
}
function GetInventoryItemID(_, slot) return worn[slot] and worn[slot].id end
function GetInventoryItemCount(_, slot) return worn[slot] and worn[slot].count or 1 end -- 1 for an empty slot, as in game
function GetInventoryItemDurability(slot) if worn[slot] then return worn[slot].now, worn[slot].most end end

TaxiFrame = object(UIParent)
function CloseTaxiMap() fire("TAXIMAP_CLOSED"); TaxiFrame:Hide() end

local function load()
    local ns = {}
    for line in io.lines("DidYouPack/DidYouPack.toc") do
        if line:match("%.lua$") then assert(loadfile("DidYouPack/" .. line))("DidYouPack", ns) end
    end
    return ns
end
local ns = load()
local W, S = ns.Window, ns.Supplies

local total = 0
local function test(name, fn)
    CloseTaxiMap()
    if W.settings then W.settings:Hide() end
    class, spells, bags, worn, resting, node, usesAmmo, ammoNeeded = "WARRIOR", {}, {}, {}, true, 2, false, true
    DidYouPackDB, W.ignored, legacy, noTrees = nil, nil, {}, false
    fire("PLAYER_LOGIN")
    local ok, err = pcall(fn)
    if not ok then error(name .. ": " .. tostring(err), 0) end
    total = total + 1
    print("PASS " .. name)
end
local function eq(a, b) if a ~= b then error(("got %s, expected %s"):format(tostring(a), tostring(b)), 2) end end
local function fly() TaxiFrame:Show(); fire("TAXIMAP_OPENED") end
local function stopped() return W.cover ~= nil and W.cover:IsShown() end
local function short() local t = {}; for _, e in ipairs(S:Short()) do t[#t + 1] = e.name .. " " .. e.have .. "/" .. e.need end return table.concat(t, "; ") end
local function know(...) for _, id in ipairs({ ... }) do spells[id] = true end end
local function setting(key, value)
    for _, r in ipairs(W.settings.rows) do if r.shown and r.entry.key == key then r.box:SetText(tostring(value)); r.box.scripts.OnTextChanged(r.box, true) return r end end
    error("no setting for " .. tostring(key))
end

test("says nothing when you have everything", function()
    worn[1] = { id = 1, now = 50, most = 50 }; fly(); eq(stopped(), false)
end)
test("stops you over the flight map, and blocks clicks on it", function()
    worn[1] = { id = 1, now = 49, most = 50 }; fly()
    eq(stopped(), true); eq(W.cover:GetParent(), TaxiFrame); eq(W.cover.mouse, true)
    eq(W.warning.rows[1].count.text, "|cffff6060" .. "98%|r / 100%")
end)
test("durability goes by the most worn item; one point off counts", function()
    worn[1] = { id = 1, now = 120, most = 120 }; worn[5] = { id = 2, now = 30, most = 100 }; worn[2] = { id = 3 }
    eq(short(), "Durability (most worn item) 30/100"); worn[5].now = 100; worn[1].now = 119
    eq(short(), "Durability (most worn item) 99/100")
end)
test("only asks for reagents for spells you know", function()
    class = "MAGE"; eq(short(), ""); know(130); eq(short(), "Light Feather 0/5")
    bags[17056] = 5; eq(short(), ""); eq(requested[17056], true)
end)
test("asks for the best rank's reagent, and each reagent once", function()
    class = "DRUID"; know(20484, 20739, 21849, 21850); eq(short(), "Wild Thornroot 0/10; Stranglethorn Seed 0/2")
    class, spells = "PRIEST", {}; know(21562, 21564, 27681, 27683); eq(short(), "Sacred Candle 0/10")
end)
test("Reagent Economy drops vendor reagents but not crafted ones", function()
    class = "ROGUE"; know(1856, 2094); eq(short(), "Flash Powder 0/5; Blinding Powder 0/5")
    legacy[1187], legacy[1189] = 1, 1; eq(short(), "Flash Powder 0/5; Blinding Powder 0/5") -- other legacy talents
    legacy[1188] = 1; eq(short(), "Blinding Powder 0/5")
    class, spells = "SHAMAN", {}; know(20608, 131, 546); eq(short(), ""); fly(); eq(stopped(), false)
    legacy = {}; eq(short(), "Ankh 0/2; Shiny Fish Scales 0/2; Fish Oil 0/2")
end)
test("Reagent Economy still counts as a known spell, or with no legacy trees yet", function()
    class, noTrees = "SHAMAN", true; know(20608); eq(short(), "Ankh 0/2"); know(1225503); eq(short(), "")
end)
test("with Reagent Economy, settings don't list those reagents, but ammo and repairs are still checked", function()
    class, usesAmmo = "HUNTER", true; legacy[1188] = 1
    worn[18] = { id = BOW, now = 10, most = 20 }; eq(short(), "Durability (most worn item) 50/100; Ammo (none equipped) 0/600")
    class = "SHAMAN"; know(20608); for _, e in ipairs(S:List()) do assert(e.key ~= 17030) end
end)
test("hunters need ammo for a bow, by what's in the ammo slot", function()
    class, usesAmmo = "HUNTER", true; worn[18] = { id = BOW }; eq(short(), "Ammo (none equipped) 0/600")
    worn[0] = { id = ARROW, count = 400 }; eq(short(), "Rough Arrow 400/600"); worn[0].count = 600; eq(short(), "")
end)
test("no ammo check for thrown weapons, no weapon, or when the game needs none", function()
    class, usesAmmo = "HUNTER", true; eq(short(), ""); worn[18] = { id = THROWN }; eq(short(), "")
    worn[18] = { id = BOW }; ammoNeeded = false; eq(short(), ""); ammoNeeded, usesAmmo = true, false; eq(short(), "")
end)
test("a warrior's bow isn't checked until they set an amount", function()
    usesAmmo = true; worn[18] = { id = BOW }; eq(short(), "")
    W:OpenSettings(); setting("ammo", 200); eq(short(), "Ammo (none equipped) 0/200")
end)
test("only in cities, unless you ask for everywhere", function()
    worn[1] = { id = 1, now = 1, most = 50 }; resting = false
    node = 5; fly(); eq(stopped(), false); CloseTaxiMap()
    node = 27; fly(); eq(stopped(), true); CloseTaxiMap()
    node = 5; W:OpenSettings(); W.every.checked = true; W.every.scripts.OnClick(W.every); fly(); eq(stopped(), true)
end)
test("fly anyway lets you go, and doesn't ask again until something changes", function()
    worn[1] = { id = 1, now = 40, most = 50 }; fly(); W.fly.scripts.OnClick(W.fly); eq(stopped(), false); eq(TaxiFrame:IsShown(), true)
    CloseTaxiMap(); fly(); eq(stopped(), false)
    CloseTaxiMap(); worn[1].now = 30; fly(); eq(stopped(), true); W:FlyAnyway()
    CloseTaxiMap(); clock = clock + 301; fly(); eq(stopped(), true)
end)
test("back to town closes the map, and the warning doesn't linger", function()
    worn[1] = { id = 1, now = 40, most = 50 }; fly(); W.stay.scripts.OnClick(W.stay)
    eq(TaxiFrame:IsShown(), false); eq(stopped(), false)
    fly(); TaxiFrame:Hide(); eq(stopped(), false)
end)
test("closing the map straight away never warns", function()
    worn[1] = { id = 1, now = 40, most = 50 }; TaxiFrame:Show()
    for _, f in ipairs(frames) do if f.events.TAXIMAP_OPENED then f.scripts.OnEvent(f, "TAXIMAP_OPENED") end end
    fire("TAXIMAP_CLOSED"); eq(stopped(), false)
end)
test("settings are kept, and 0 turns a check off", function()
    class = "MAGE"; know(130, 23028); SlashCmdList.DIDYOUPACK(); eq(W.settings:IsShown(), true)
    setting(17020, 40); setting(17056, 0); eq(short(), "Arcane Powder 0/40"); eq(DidYouPackDB.need[17020], 40)
    local r = setting(17020, ""); eq(DidYouPackDB.need[17020], 40); r.box.scripts.OnEditFocusLost(r.box); eq(r.box.text, "40")
    SlashCmdList.DIDYOUPACK(); eq(W.settings:IsShown(), false)
end)
test("durability can't be set above 100%", function()
    worn[1] = { id = 1, now = 50, most = 50 }; W:OpenSettings(); setting("durability", 900); eq(DidYouPackDB.need.durability, 100)
end)
test("changing settings from the warning updates it", function()
    class = "MAGE"; know(130, 23028); fly(); eq(W.warning.rows[2].shown, true)
    W:OpenSettings(); setting(17020, 0); W.settings:Hide(); eq(stopped(), true); eq(W.warning.rows[2].shown, false)
    W:OpenSettings(); setting(17056, 0); W.settings:Hide(); eq(stopped(), false)
end)
test("every reagent has a name to fall back on", function()
    for _, lines in pairs(S.REAGENTS) do for _, line in ipairs(lines) do for i = 2, #line do
        assert(S.NAMES[line[i][2]], "no name for " .. line[i][2])
    end end end
end)
test("does nothing on other clients", function()
    interface = 120100; local before = #frames; load(); eq(#frames, before)
end)
print(total .. " tests passed")
