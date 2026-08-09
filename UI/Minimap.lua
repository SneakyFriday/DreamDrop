-- Minimap launcher icon: left-click toggles the wishlist window, right-click
-- opens the AtlasLoot browser (MinimalBrowser.lua).
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local LDB = LibStub("LibDataBroker-1.1", true)
local LDBIcon = LibStub("LibDBIcon-1.0", true)

if not LDB or not LDBIcon then
	return
end

local dataObject = LDB:NewDataObject("DreamDrop", {
	type = "launcher",
	icon = "Interface\\COMMON\\FavoritesIcon",
	OnClick = function(_, button)
		if button == "RightButton" then
			DreamDrop:CmdBrowse()
		else
			DreamDrop:CmdWishlist()
		end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine("DreamDrop")
		tooltip:AddLine("Left-click: Toggle wishlist")
		tooltip:AddLine("Right-click: Browse AtlasLoot data")
	end,
})

DreamDrop:RegisterEvent("PLAYER_LOGIN", function()
	LDBIcon:Register("DreamDrop", dataObject, DreamDrop.db.global.minimap)
end)
