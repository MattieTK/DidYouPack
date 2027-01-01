-- What this character should be carrying, and how much of it there is.
local _, ns = ...
local S = {}
ns.Supplies = S

-- Each line: how many to carry, then { spell, reagent } from lowest rank to
-- highest. Only the best one you know counts, so a druid with Rebirth rank 5
-- isn't asked for rank 1's seeds.
local REAGENTS = {
    MAGE = {
        { 10, { 23028, 17020 } }, -- Arcane Brilliance: Arcane Powder
        { 2, { 3561, 17031 }, { 3562, 17031 }, { 3563, 17031 }, { 3565, 17031 }, { 3566, 17031 }, { 3567, 17031 } }, -- Teleports
        { 2, { 10059, 17032 }, { 11416, 17032 }, { 11417, 17032 }, { 11418, 17032 }, { 11419, 17032 }, { 11420, 17032 } }, -- Portals
        { 5, { 130, 17056 } }, -- Slow Fall: Light Feather
    },
    PRIEST = {
        { 10, { 21562, 17028 }, { 21564, 17029 } }, -- Prayer of Fortitude: Holy, then Sacred Candle
        { 10, { 27681, 17029 } }, -- Prayer of Spirit
        { 10, { 27683, 17029 } }, -- Prayer of Shadow Protection
        { 5, { 1706, 17056 } }, -- Levitate: Light Feather
    },
    PALADIN = {
        -- Greater Blessings: Symbol of Kings
        { 20, { 25782, 21177 }, { 25916, 21177 }, { 25894, 21177 }, { 25918, 21177 }, { 25890, 21177 }, { 25895, 21177 }, { 25898, 21177 }, { 25899, 21177 } },
        { 1, { 19752, 17033 } }, -- Divine Intervention: Symbol of Divinity
    },
    DRUID = {
        { 10, { 21849, 17021 }, { 21850, 17026 } }, -- Gift of the Wild: Wild Berries, then Wild Thornroot
        { 2, { 20484, 17034 }, { 20739, 17035 }, { 20742, 17036 }, { 20747, 17037 }, { 20748, 17038 } }, -- Rebirth: seeds
    },
    SHAMAN = {
        { 2, { 20608, 17030 } }, -- Reincarnation: Ankh
        { 2, { 131, 17057 } }, -- Water Breathing: Shiny Fish Scales
        { 2, { 546, 17058 } }, -- Water Walking: Fish Oil
    },
    WARLOCK = {
        { 1, { 1122, 5565 } }, -- Inferno: Infernal Stone
        { 1, { 18540, 16583 } }, -- Ritual of Doom: Demonic Figurine
    },
    ROGUE = {
        { 5, { 1856, 5140 }, { 1857, 5140 } }, -- Vanish: Flash Powder
        { 5, { 2094, 5530 }, crafted = true }, -- Blind: Blinding Powder
    },
}
S.REAGENTS = REAGENTS

-- Until the game has loaded the item, and in place of a blank.
local NAMES = {
    [17020] = "Arcane Powder", [17031] = "Rune of Teleportation", [17032] = "Rune of Portals", [17056] = "Light Feather",
    [17028] = "Holy Candle", [17029] = "Sacred Candle", [21177] = "Symbol of Kings", [17033] = "Symbol of Divinity",
    [17021] = "Wild Berries", [17026] = "Wild Thornroot", [17034] = "Maple Seed", [17035] = "Stranglethorn Seed",
    [17036] = "Ashwood Seed", [17037] = "Hornbeam Seed", [17038] = "Ironwood Seed", [17030] = "Ankh",
    [17057] = "Shiny Fish Scales", [17058] = "Fish Oil", [5565] = "Infernal Stone", [16583] = "Demonic Figurine",
    [5140] = "Flash Powder", [5530] = "Blinding Powder",
}
S.NAMES = NAMES

-- Legacy talent: class abilities need no reagents that merchants sell.
local REAGENT_ECONOMY = 1225503
local AMMO_ICON, REPAIR_ICON = "Interface\\Icons\\INV_Ammo_Arrow_02", "Interface\\Icons\\Trade_BlackSmithing"

local function known(spell) return C_SpellBook.IsSpellKnown(spell) == true end

-- Whether this character has put a point in Reagent Economy. Legacy talents
-- aren't class spells, so look through the legacy trees for it.
local function hasReagentEconomy()
    if known(REAGENT_ECONOMY) then return true end
    local L = Constants.LegacyConsts
    for _, tree in ipairs({ L.LEGACY_TREE_PROFESSIONS_ID, L.LEGACY_TREE_ADVENTURE_ID, L.LEGACY_TREE_PROGRESSION_ID }) do
        local config = C_Traits.GetConfigIDByTreeID(tree)
        for _, node in ipairs(config and C_Traits.GetTreeNodes(tree) or {}) do
            local info = C_Traits.GetNodeInfo(config, node)
            if info and info.currentRank > 0 then
                for _, entry in ipairs(info.entryIDs) do
                    local entryInfo = C_Traits.GetEntryInfo(config, entry)
                    local talent = entryInfo and entryInfo.definitionID and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
                    if talent and talent.spellID == REAGENT_ECONOMY then return true end
                end
            end
        end
    end
    return false
end

local function itemName(id)
    local name = C_Item.GetItemNameByID(id)
    if not name then C_Item.RequestLoadItemDataByID(id) end
    return name or NAMES[id]
end

local function addReagents(list, class)
    local economy = hasReagentEconomy()
    local seen = {}
    for _, line in ipairs(REAGENTS[class] or {}) do
        local item
        if line.crafted or not economy then
            for i = 2, #line do if known(line[i][1]) then item = line[i][2] end end
        end
        if item and not seen[item] then
            seen[item] = true
            list[#list + 1] = { key = item, name = itemName(item), icon = C_Item.GetItemIconByID(item),
                have = C_Item.GetItemCount(item), default = line[1] }
        end
    end
end

-- Arrows or bullets, for a bow, crossbow or gun.
local function addAmmo(list, class)
    if C_PaperDollInfo.AmmoNeeded() == false or not UnitUsesAmmo("player") then return end
    local weapon = GetInventoryItemID("player", INVSLOT_RANGED)
    if not weapon then return end
    local kind, sub = select(6, C_Item.GetItemInfoInstant(weapon))
    local W = Enum.ItemWeaponSubclass
    if kind ~= Enum.ItemClass.Weapon or not (sub == W.Bows or sub == W.Guns or sub == W.Crossbow) then return end
    -- The ammo slot counts every stack you carry of what's in it. An empty slot
    -- can still report 1, so ask what's in it first.
    local ammo = GetInventoryItemID("player", INVSLOT_AMMO)
    list[#list + 1] = { key = "ammo", name = ammo and C_Item.GetItemNameByID(ammo) or (ammo and "Ammo" or "Ammo (none equipped)"),
        icon = ammo and C_Item.GetItemIconByID(ammo) or AMMO_ICON,
        have = ammo and GetInventoryItemCount("player", INVSLOT_AMMO) or 0,
        default = class == "HUNTER" and 600 or 0 } -- others only shoot to pull
end

-- Your most worn item, so 100% means everything is fully repaired.
local function addDurability(list)
    local worst
    for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
        local now, most = GetInventoryItemDurability(slot)
        if now and most and most > 0 then
            local percent = math.floor(now / most * 100)
            if not worst or percent < worst then worst = percent end
        end
    end
    if worst then
        list[#list + 1] = { key = "durability", name = "Durability (most worn item)", icon = REPAIR_ICON, have = worst, default = 100, percent = true }
    end
end

-- Everything that applies to you right now, with what you have and need.
-- need is 0 for anything you've turned off.
function S:List()
    local _, class = UnitClass("player")
    local list = {}
    addDurability(list)
    addAmmo(list, class)
    addReagents(list, class)
    for _, entry in ipairs(list) do entry.need = ns.db.need[entry.key] or entry.default end
    return list
end

function S:Short()
    local short = {}
    for _, entry in ipairs(self:List()) do
        if entry.have < entry.need then short[#short + 1] = entry end
    end
    return short
end
