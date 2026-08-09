local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local Wishlist = {}
DreamDrop.Wishlist = Wishlist

local DEFAULT_LIST = "manual"

-- All existing callers omit listName and transparently keep operating on the
-- "manual" list; BiSGenerator is the only thing that targets the "bis" list.
local function GetList(listName)
	local lists = DreamDrop.db.global.wishlists
	listName = listName or DEFAULT_LIST
	lists[listName] = lists[listName] or {}
	return lists[listName]
end

function Wishlist:Add(itemID, listName)
	GetList(listName)[itemID] = true
end

function Wishlist:Remove(itemID, listName)
	GetList(listName)[itemID] = nil
end

-- Returns true if the item is now on the list, false if it was just removed.
function Wishlist:Toggle(itemID, listName)
	local list = GetList(listName)
	if list[itemID] then
		list[itemID] = nil
		return false
	end
	list[itemID] = true
	return true
end

function Wishlist:Has(itemID, listName)
	return GetList(listName)[itemID] == true
end

function Wishlist:GetAll(listName)
	local items = {}
	for itemID in pairs(GetList(listName)) do
		items[#items + 1] = itemID
	end
	table.sort(items)
	return items
end

-- Replaces a list's entire contents (used by BiSGenerator to publish a fresh
-- BiS result, rather than merging with whatever was there before).
function Wishlist:SetList(listName, itemIDs)
	local list = {}
	for _, itemID in ipairs(itemIDs) do
		list[itemID] = true
	end
	DreamDrop.db.global.wishlists[listName] = list
end
