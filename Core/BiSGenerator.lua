-- Generates an approximate "best available item per equip slot, at your
-- current level" list into the "bis" wishlist (see Core/Wishlist.lua),
-- scored using Data/StatWeights.lua's per-class/spec stat priority tiers.
-- See StatWeights.lua for the known accuracy gaps (hit cap, weapon skill).
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local BiSGenerator = {}
DreamDrop.BiSGenerator = BiSGenerator

local EXCLUDED_SLOTS = {
	INVTYPE_BAG = true,
	INVTYPE_TABARD = true,
	INVTYPE_BODY = true,
	INVTYPE_AMMO = true,
}

local generating = false

local function SumStat(stats, keys)
	local total = 0
	for _, key in ipairs(keys) do
		total = total + (stats[key] or 0)
	end
	return total
end

local function ScoreItem(itemID, priorities)
	local stats = GetItemStats(("item:%d"):format(itemID))
	if not stats then
		return nil
	end
	local score = {}
	for tierIndex, tierKeys in ipairs(priorities) do
		score[tierIndex] = SumStat(stats, tierKeys)
	end
	return score
end

local function IsBetter(scoreA, scoreB)
	for i = 1, #scoreA do
		if scoreA[i] ~= scoreB[i] then
			return scoreA[i] > scoreB[i]
		end
	end
	return false
end

local function IsUsableType(class, classID, subclassID)
	if classID == 4 then
		local allowed = DreamDrop.StatWeights.ARMOR_TYPES[class]
		return not allowed or allowed[subclassID] == true
	elseif classID == 2 then
		local allowed = DreamDrop.StatWeights.WEAPON_TYPES[class]
		return not allowed or allowed[subclassID] == true
	end
	return true
end

local function CollectCandidateItemIDs(playerLevel)
	local seen = {}
	local itemIDs = {}
	for _, instanceKey in ipairs(DreamDrop.Atlas:GetAllInstanceKeys()) do
		local levelRange = DreamDrop.Atlas:GetInstanceLevelRange(instanceKey)
		if not levelRange or levelRange[1] <= playerLevel then
			for _, bossEntry in ipairs(DreamDrop.Atlas:GetBossesForInstance(instanceKey)) do
				for _, itemID in ipairs(DreamDrop.Atlas:GetLootForBoss(instanceKey, bossEntry)) do
					if not seen[itemID] then
						seen[itemID] = true
						itemIDs[#itemIDs + 1] = itemID
					end
				end
			end
		end
	end
	return itemIDs
end

local function FinishGeneration(itemIDs, class, priorities, playerLevel, onDone)
	local bestPerSlot = {}
	local unresolved = 0

	for _, itemID in ipairs(itemIDs) do
		local name, _, _, _, reqLevel, _, _, _, equipSlot, _, _, classID, subclassID = GetItemInfo(itemID)
		if not name then
			unresolved = unresolved + 1
		elseif equipSlot and equipSlot ~= "" and not EXCLUDED_SLOTS[equipSlot]
			and (reqLevel or 0) <= playerLevel
			and IsUsableType(class, classID, subclassID) then
			local score = ScoreItem(itemID, priorities)
			if score then
				local current = bestPerSlot[equipSlot]
				if not current or IsBetter(score, current.score) then
					bestPerSlot[equipSlot] = { itemID = itemID, score = score }
				end
			else
				unresolved = unresolved + 1
			end
		end
	end

	local resultItemIDs = {}
	for _, entry in pairs(bestPerSlot) do
		resultItemIDs[#resultItemIDs + 1] = entry.itemID
	end

	onDone(resultItemIDs, unresolved)
end

-- Calls GetItemInfo on every candidate (which also triggers an async server
-- fetch for anything not yet cached), waits for GET_ITEM_INFO_RECEIVED on
-- whatever came back nil, then scores everything. Capped at 15s so a couple
-- of stuck items can't hang generation forever.
local function ResolveAndGenerate(itemIDs, class, priorities, playerLevel, onDone)
	local pending = {}
	local pendingCount = 0
	for _, itemID in ipairs(itemIDs) do
		if not GetItemInfo(itemID) then
			pending[itemID] = true
			pendingCount = pendingCount + 1
		end
	end

	if pendingCount == 0 then
		FinishGeneration(itemIDs, class, priorities, playerLevel, onDone)
		return
	end

	local watcher = CreateFrame("Frame")
	local timeoutTimer

	local function Finish()
		watcher:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
		if timeoutTimer then
			timeoutTimer:Cancel()
		end
		FinishGeneration(itemIDs, class, priorities, playerLevel, onDone)
	end

	watcher:SetScript("OnEvent", function(_, _, itemID)
		if pending[itemID] then
			pending[itemID] = nil
			pendingCount = pendingCount - 1
			if pendingCount <= 0 then
				Finish()
			end
		end
	end)
	watcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")

	timeoutTimer = C_Timer.NewTimer(15, Finish)
end

-- Regenerates the "bis" wishlist for the player's current class/spec/level.
-- Prints why and returns false immediately if unsupported or already
-- running; otherwise runs asynchronously and prints a summary when done.
function BiSGenerator:Generate()
	if generating then
		DreamDrop:Print("BiS generation already in progress.")
		return false
	end

	local _, class = UnitClass("player")
	local spec = "COMBAT" -- only supported class/spec for now
	local priorities = DreamDrop.StatWeights:Get(class, spec)
	if not priorities then
		DreamDrop:Print("BiS generation isn't implemented for your class/spec yet - currently only Rogue Combat.")
		return false
	end

	if not (DreamDrop.Atlas and DreamDrop.Atlas:EnsureAvailable()) then
		DreamDrop:Print("AtlasLoot Classic data not available - cannot generate a BiS list.")
		return false
	end

	local playerLevel = UnitLevel("player")
	local itemIDs = CollectCandidateItemIDs(playerLevel)
	if #itemIDs == 0 then
		DreamDrop:Print("No candidate items found for your level.")
		return false
	end

	generating = true
	DreamDrop:Print(("Generating BiS list for level %d (Rogue Combat) from %d candidate item(s), this can take a few seconds..."):format(playerLevel, #itemIDs))

	ResolveAndGenerate(itemIDs, class, priorities, playerLevel, function(resultItemIDs, unresolved)
		generating = false
		DreamDrop.Wishlist:SetList("bis", resultItemIDs)
		local suffix = unresolved > 0 and (" (%d item(s) could not be resolved and were skipped)"):format(unresolved) or ""
		DreamDrop:Print(("BiS list generated: %d item(s) across equip slots%s."):format(#resultItemIDs, suffix))
		if DreamDrop.WishlistWindow and DreamDrop.WishlistWindow:IsShown() then
			DreamDrop.WishlistWindow:Refresh()
		end
	end)

	return true
end
