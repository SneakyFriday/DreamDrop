-- Integration with AtlasLoot Classic's own item-row UI: attaches a small
-- wishlist-toggle icon to each row it renders. Hooks AtlasLoot.Button.Proto's
-- SetContentTable (Button/Button.lua), the function AtlasLoot itself uses to
-- populate every item button - verified directly against the installed
-- AtlasLootClassic source. After it runs, the item id for the primary slot is
-- at button.__atlaslootinfo.type[2] (when type[1] == "Item"), and for the
-- secondary slot (dual-item rows) at button.secButton via
-- button.__atlaslootinfo.secType[2].
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local ICON_TEXTURE = "Interface\\COMMON\\FavoritesIcon"

local function UpdateIconState(icon, itemID)
	if DreamDrop.Wishlist:Has(itemID) then
		icon:SetVertexColor(1, 0.82, 0, 1)
	else
		icon:SetVertexColor(0.5, 0.5, 0.5, 0.6)
	end
end

local function AttachWishlistIcon(button, itemID)
	if not button or not itemID then
		return
	end

	if not button.dreamDropIcon then
		local icon = button:CreateTexture(nil, "OVERLAY")
		icon:SetSize(14, 14)
		icon:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
		icon:SetTexture(ICON_TEXTURE)

		local clickArea = CreateFrame("Button", nil, button)
		clickArea:SetSize(16, 16)
		clickArea:SetPoint("CENTER", icon, "CENTER", 0, 0)
		clickArea:SetScript("OnClick", function(self)
			local id = self.itemID
			if id then
				DreamDrop.Wishlist:Toggle(id)
				UpdateIconState(icon, id)
			end
		end)

		button.dreamDropIcon = icon
		button.dreamDropClickArea = clickArea
	end

	button.dreamDropIcon:Show()
	button.dreamDropClickArea.itemID = itemID
	button.dreamDropClickArea:Show()
	UpdateIconState(button.dreamDropIcon, itemID)
end

local function GetTypeItemID(atlaslootinfo, key)
	local typeInfo = atlaslootinfo and atlaslootinfo[key]
	if type(typeInfo) == "table" and typeInfo[1] == "Item" and type(typeInfo[2]) == "number" then
		return typeInfo[2]
	end
	return nil
end

local hookInstalled = false

local function TryInstallHook()
	if hookInstalled or not (_G.AtlasLoot and AtlasLoot.Button and AtlasLoot.Button.Proto) then
		return
	end

	hooksecurefunc(AtlasLoot.Button.Proto, "SetContentTable", function(button)
		local itemID = GetTypeItemID(button.__atlaslootinfo, "type")
		if itemID then
			AttachWishlistIcon(button, itemID)
		end

		local secItemID = GetTypeItemID(button.__atlaslootinfo, "secType")
		if secItemID and button.secButton then
			AttachWishlistIcon(button.secButton, secItemID)
		end
	end)
	hookInstalled = true
	DreamDrop:Print("AtlasLoot item-row hook installed.")
end

function DreamDrop:CmdDebugHooks()
	if not _G.AtlasLoot then
		self:Print("AtlasLoot not loaded.")
		return
	end
	if type(AtlasLoot.Button) ~= "table" then
		self:Print("AtlasLoot.Button not found - AtlasLoot's internal layout differs from what DreamDrop expects.")
		return
	end
	self:Print("AtlasLoot.Button members:")
	for key, value in pairs(AtlasLoot.Button) do
		print(("  %s (%s)"):format(tostring(key), type(value)))
	end
end

DreamDrop:RegisterEvent("PLAYER_LOGIN", function()
	C_Timer.After(1, TryInstallHook)
end)
