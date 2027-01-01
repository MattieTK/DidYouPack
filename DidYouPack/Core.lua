local _, ns = ...
local S, W = ns.Supplies, ns.Window

-- WoW Forever only (interface 16001). Other clients have other reagents.
local interface = select(4, GetBuildInfo())
if type(interface) ~= "number" or interface < 16000 or interface >= 20000 then return end

-- Stormwind, Ironforge, Undercity, Thunder Bluff, Orgrimmar, and Rut'theran
-- Village, which is where you fly from Darnassus.
local CAPITALS = { [2] = true, [6] = true, [11] = true, [22] = true, [23] = true, [27] = true }

local function inCapital()
    if IsResting() then return true end -- all of a city is a rest area, new ones too
    local map = GetTaxiMapID and GetTaxiMapID()
    for _, node in ipairs(map and C_TaxiMap.GetAllTaxiNodes(map) or {}) do
        if node.state == Enum.FlightPathState.Current then return CAPITALS[node.nodeID] == true end
    end
    return false
end

local function shownMap()
    for _, map in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
        if map and map:IsShown() then return map end
    end
end

local open
local function check()
    if not open or not (ns.db.everywhere or inCapital()) then return end
    local short = S:Short()
    if #short > 0 then W:Warn(short, shownMap()) end
end

local on = {
    PLAYER_LOGIN = function()
        DidYouPackDB = type(DidYouPackDB) == "table" and DidYouPackDB or {}
        ns.db = DidYouPackDB
        ns.db.need = type(ns.db.need) == "table" and ns.db.need or {}
    end,
    -- The map itself opens on this event too, so look once it's up.
    TAXIMAP_OPENED = function() open = true; C_Timer.After(0, check) end,
    TAXIMAP_CLOSED = function() open = false; W:HideWarning() end,
}
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event) on[event]() end)
for event in pairs(on) do events:RegisterEvent(event) end

SLASH_DIDYOUPACK1, SLASH_DIDYOUPACK2 = "/dyp", "/didyoupack"
SlashCmdList.DIDYOUPACK = function() W:ToggleSettings() end
function DidYouPack_OnAddonCompartmentClick() W:ToggleSettings() end
