local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

-- Classic GUID format: "Creature-0-<serverID>-<instanceID>-<zoneUID>-<npcID>-<spawnUID>".
-- AtlasLoot's own target-scan code parses GUIDs the same way but never wires
-- the result up to anything, so DreamDrop replicates the parsing itself.
local function GetNpcIDFromGUID(guid)
	if not guid then
		return nil
	end
	local unitType, _, _, _, _, npcID = strsplit("-", guid)
	if unitType ~= "Creature" and unitType ~= "Vehicle" then
		return nil
	end
	return tonumber(npcID)
end

local function OnTargetChanged()
	if not (DreamDrop.Atlas and DreamDrop.Atlas:EnsureAvailable()) then
		return
	end
	if not (DreamDrop.db and DreamDrop.db.global.settings.popupEnabled) then
		return
	end
	if not UnitExists("target") or UnitIsPlayer("target") then
		return
	end

	local npcID = GetNpcIDFromGUID(UnitGUID("target"))
	if not npcID then
		return
	end

	local entry = DreamDrop.Atlas:GetBossesForNPC(npcID)
	if not entry then
		return
	end

	local lootItemIDs = DreamDrop.Atlas:GetLootForBoss(entry.instanceKey, entry.bossEntry)
	local matched = {}
	for _, itemID in ipairs(lootItemIDs) do
		if DreamDrop.Wishlist:Has(itemID) then
			local name, icon, quality = DreamDrop.Atlas:GetItemDisplayInfo(itemID)
			matched[#matched + 1] = {
				itemID = itemID,
				name = name,
				icon = icon,
				quality = quality,
				chance = DreamDrop.Atlas:GetDropChance(npcID, itemID),
			}
		end
	end

	if #matched > 0 and DreamDrop.BossPopup then
		DreamDrop.BossPopup:Show(entry.bossEntry.name, matched)
	end
end

DreamDrop:RegisterEvent("PLAYER_TARGET_CHANGED", OnTargetChanged)
