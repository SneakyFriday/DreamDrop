local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local Wishlist = {}
DreamDrop.Wishlist = Wishlist

function Wishlist:Add(itemID)
	DreamDrop.db.global.wishlist[itemID] = true
end

function Wishlist:Remove(itemID)
	DreamDrop.db.global.wishlist[itemID] = nil
end

-- Returns true if the item is now on the wishlist, false if it was just removed.
function Wishlist:Toggle(itemID)
	if self:Has(itemID) then
		self:Remove(itemID)
		return false
	end
	self:Add(itemID)
	return true
end

function Wishlist:Has(itemID)
	return DreamDrop.db.global.wishlist[itemID] == true
end

function Wishlist:GetAll()
	local items = {}
	for itemID in pairs(DreamDrop.db.global.wishlist) do
		items[#items + 1] = itemID
	end
	table.sort(items)
	return items
end
