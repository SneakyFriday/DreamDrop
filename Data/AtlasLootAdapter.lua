-- The ONLY file that touches AtlasLoot Classic internals directly. Everything
-- else in DreamDrop reads loot/drop-chance data exclusively through the
-- DreamDrop.Atlas interface below. The internal table layout was confirmed
-- against the installed AtlasLootClassic source and live gameplay, but every
-- access here is still guarded: if a future AtlasLoot update changes the
-- shape, IsAvailable() flips to false and DreamDrop degrades gracefully
-- instead of spamming Lua errors. If the shape needs correcting, this is the
-- only file that should need to change.
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local L = DREAMDROP_LOCALE

local Atlas = {}
DreamDrop.Atlas = Atlas

local available = false
local warned = false
local lastBuildError = nil
-- npcID -> { instanceKey = ..., bossEntry = <AtlasLoot boss table> }
local npcIndex = {}
-- instanceKey -> array of bossEntry, used only for browsing (MinimalBrowser)
local instanceIndex = {}
-- instanceKey -> {min, mid, max} from the content table's LevelRange, used to
-- sort/display instances by level in MinimalBrowser
local instanceMeta = {}

function Atlas:IsAvailable()
	return available
end

-- Background retries (PLAYER_LOGIN delay, ADDON_LOADED) were observed to
-- sometimes leave `available` false well after AtlasLoot's data was actually
-- ready (see Data/AtlasLootAdapter.lua history) - calling BuildNpcIndex again
-- on demand reliably fixes it. Throttled so repeatedly checking while
-- AtlasLoot is genuinely absent doesn't redo the traversal every call.
local lastEnsureAttempt = 0
function Atlas:EnsureAvailable()
	if not available then
		local now = GetTime()
		if now - lastEnsureAttempt > 3 then
			lastEnsureAttempt = now
			self:BuildNpcIndex()
		end
	end
	return available
end

local function WarnUnavailable(reason)
	if warned then
		return
	end
	warned = true
	DreamDrop:Print(reason)
end

-- IsAddOnLoaded/GetAddOnInfo etc. were moved to the C_AddOns namespace in a
-- recent client patch; the old globals are nil on some client builds.
local function IsAddOnLoadedCompat(name)
	if _G.C_AddOns and _G.C_AddOns.IsAddOnLoaded then
		return _G.C_AddOns.IsAddOnLoaded(name)
	end
	if _G.IsAddOnLoaded then
		return _G.IsAddOnLoaded(name)
	end
	return false
end

-- Difficulty-keyed loot lists live under dynamically-allocated keys on the
-- boss table, so every table-valued field is treated as a candidate loot
-- list rather than relying on a fixed constant name.
local function CollectItemIDsFromBossEntry(bossEntry, itemIDs)
	for key, value in pairs(bossEntry) do
		if type(value) == "table" then
			for _, entry in ipairs(value) do
				if type(entry) == "table" and type(entry[2]) == "number" then
					itemIDs[entry[2]] = true
				end
			end
		end
	end
end

-- LoadAllModules below can fire ADDON_LOADED synchronously per module, which
-- re-enters BuildNpcIndex via the ADDON_LOADED retry hook while the outer
-- call is still mid-traversal. Without this guard, the outer call resumes
-- afterwards and re-inserts into the (already fully rebuilt) instanceIndex
-- instead of a freshly-reset one, duplicating every boss entry once per
-- nested call (observed: bosses appearing 5x, one per data module).
local building = false

function Atlas:BuildNpcIndex()
	if building then
		return
	end
	building = true

	npcIndex = {}
	instanceIndex = {}
	instanceMeta = {}
	available = false

	if not (_G.AtlasLoot and IsAddOnLoadedCompat("AtlasLootClassic")) then
		WarnUnavailable(L.ATLAS_MISSING)
		building = false
		return
	end

	-- The actual loot data (Dungeons & Raids, Crafting, Factions, ...) lives in
	-- separate LoadOnDemand addons that AtlasLoot only loads when its own UI
	-- browses to them; ItemDB.Storage is empty until they load. LoadAddOn is
	-- synchronous outside combat, so this makes Storage populated by the time
	-- the traversal below runs. Safe to call before AtlasLoot's own Loader.Init
	-- has run - it just queues the load for after Init in that case.
	if AtlasLoot.Loader and AtlasLoot.Loader.LoadAllModules then
		AtlasLoot.Loader:LoadAllModules(true)
	end

	local ok, err = pcall(function()
		local storage = AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage
		assert(type(storage) == "table", "ItemDB.Storage missing")

		local foundAny = false
		for _, instanceGroup in pairs(storage) do
			if type(instanceGroup) == "table" then
				for instanceKey, instanceData in pairs(instanceGroup) do
					if type(instanceData) == "table" and type(instanceData.items) == "table" then
						if not instanceMeta[instanceKey] and type(instanceData.LevelRange) == "table" then
							instanceMeta[instanceKey] = instanceData.LevelRange
						end
						for _, bossEntry in pairs(instanceData.items) do
							if type(bossEntry) == "table" and type(bossEntry.npcID) == "number" then
								npcIndex[bossEntry.npcID] = {
									instanceKey = instanceKey,
									bossEntry = bossEntry,
								}
								instanceIndex[instanceKey] = instanceIndex[instanceKey] or {}
								table.insert(instanceIndex[instanceKey], bossEntry)
								foundAny = true
							end
						end
					end
				end
			end
		end
		assert(foundAny, "no boss entries with npcID found")
	end)

	if ok then
		available = true
		lastBuildError = nil
	else
		npcIndex = {}
		instanceIndex = {}
		instanceMeta = {}
		lastBuildError = err
		WarnUnavailable(L.ATLAS_NOT_FOUND)
	end

	building = false
end

-- Returns instance keys sorted by level range (ascending, unknown last),
-- falling back to alphabetical for ties/unknowns, for browsing.
function Atlas:GetAllInstanceKeys()
	if not available then
		return {}
	end
	local keys = {}
	for instanceKey in pairs(instanceIndex) do
		keys[#keys + 1] = instanceKey
	end
	table.sort(keys, function(a, b)
		local levelA, levelB = instanceMeta[a], instanceMeta[b]
		for i = 1, 3 do
			local valueA = (levelA and levelA[i]) or math.huge
			local valueB = (levelB and levelB[i]) or math.huge
			if valueA ~= valueB then
				return valueA < valueB
			end
		end
		return a < b
	end)
	return keys
end

-- Returns the {min, mid, max} LevelRange for an instance key, or nil if
-- unknown.
function Atlas:GetInstanceLevelRange(instanceKey)
	return instanceKey and instanceMeta[instanceKey]
end

-- Returns the array of boss entries registered under the given instance key.
function Atlas:GetBossesForInstance(instanceKey)
	if not available or not instanceKey then
		return {}
	end
	return instanceIndex[instanceKey] or {}
end

-- Returns the {instanceKey, bossEntry} pair for a given creature npcID, or nil.
function Atlas:GetBossesForNPC(npcID)
	if not available or not npcID then
		return nil
	end
	return npcIndex[npcID]
end

-- Returns an array of itemIDs droppable by the given boss entry, deduplicated.
function Atlas:GetLootForBoss(instanceKey, bossEntry)
	if not available or type(bossEntry) ~= "table" then
		return {}
	end
	local itemIDs = {}
	local ok = pcall(CollectItemIDsFromBossEntry, bossEntry, itemIDs)
	if not ok then
		return {}
	end
	local result = {}
	for itemID in pairs(itemIDs) do
		result[#result + 1] = itemID
	end
	table.sort(result)
	return result
end

-- Returns a percent number (e.g. 34) or nil if unknown.
function Atlas:GetDropChance(npcID, itemID)
	if not available or not npcID or not itemID then
		return nil
	end
	local dr = AtlasLoot.Data and AtlasLoot.Data.Droprate
	if not dr or not dr.GetData then
		return nil
	end
	local ok, percent = pcall(function()
		return dr:GetData(npcID, itemID)
	end)
	if ok and type(percent) == "number" then
		return percent
	end
	return nil
end

-- Returns name, icon, quality via the standard WoW item API (not AtlasLoot).
function Atlas:GetItemDisplayInfo(itemID)
	local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
	return name, icon, quality
end

function Atlas:OnDebugCommand(rest)
	local npcID = tonumber(rest)
	if not npcID then
		DreamDrop:Print("Usage: /dreamdrop debug <npcID>")
		return
	end
	if not self:EnsureAvailable() then
		DreamDrop:Print("AtlasLoot adapter not available.")
		return
	end
	local entry = self:GetBossesForNPC(npcID)
	if not entry then
		DreamDrop:Print(("No boss found for npcID %d."):format(npcID))
		return
	end
	local loot = self:GetLootForBoss(entry.instanceKey, entry.bossEntry)
	DreamDrop:Print(("Boss '%s' (npcID %d) in '%s' drops %d item(s):"):format(
		tostring(entry.bossEntry.name), npcID, tostring(entry.instanceKey), #loot))
	for _, itemID in ipairs(loot) do
		local chance = self:GetDropChance(npcID, itemID)
		local link = select(2, GetItemInfo(itemID))
		print(("  %s - %s%%"):format(link or ("item:" .. itemID), chance and tostring(chance) or "?"))
	end
end

-- Prints AtlasLoot's own load state so a failed BuildNpcIndex can be
-- diagnosed without guessing: /dreamdrop debug storage
function Atlas:OnDebugStorage()
	if not _G.AtlasLoot then
		DreamDrop:Print("_G.AtlasLoot not found.")
		return
	end
	-- Re-run so the report reflects current state without needing a /reload.
	self:BuildNpcIndex()
	DreamDrop:Print(("AtlasLootClassic loaded: %s"):format(tostring(IsAddOnLoadedCompat("AtlasLootClassic"))))
	DreamDrop:Print(("Atlas:IsAvailable(): %s"):format(tostring(available)))
	if lastBuildError then
		DreamDrop:Print(("Last BuildNpcIndex error: %s"):format(tostring(lastBuildError)))
	end

	local moduleNames = {
		"AtlasLootClassic_DungeonsAndRaids",
		"AtlasLootClassic_Crafting",
		"AtlasLootClassic_Factions",
		"AtlasLootClassic_PvP",
		"AtlasLootClassic_Collections",
	}
	for _, name in ipairs(moduleNames) do
		DreamDrop:Print(("  %s loaded: %s"):format(name, tostring(IsAddOnLoadedCompat(name))))
	end

	local storage = AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage
	if type(storage) ~= "table" then
		DreamDrop:Print("AtlasLoot.ItemDB.Storage missing.")
		return
	end
	local count = 0
	for addonName in pairs(storage) do
		count = count + 1
		DreamDrop:Print(("  Storage key: %s"):format(tostring(addonName)))
	end
	DreamDrop:Print(("Storage top-level key count: %d"):format(count))
end

-- Loading AtlasLoot's LoadOnDemand data modules right at PLAYER_LOGIN was
-- observed to be too early - ItemDB.Storage was still empty even though the
-- modules were enabled. A short delay (matching UI/AtlasLootHook.lua's
-- working C_Timer.After(1, ...) pattern) lets AtlasLoot's own init settle
-- first. ADDON_LOADED is also watched as a safety net in case a data module
-- finishes loading even later (e.g. it was queued behind combat lockdown).
DreamDrop:RegisterEvent("PLAYER_LOGIN", function()
	C_Timer.After(1, function()
		Atlas:BuildNpcIndex()
	end)
end)

DreamDrop:RegisterEvent("ADDON_LOADED", function(_, addonName)
	if not available and type(addonName) == "string" and addonName:match("^AtlasLootClassic_") then
		Atlas:BuildNpcIndex()
	end
end)
