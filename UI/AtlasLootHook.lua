-- Best-effort integration with AtlasLoot Classic's own item-row UI: attaches a
-- small wishlist-toggle icon to each row it renders. The exact function
-- AtlasLoot uses to build/update a row was not verified against a live
-- client (see Data/AtlasLootAdapter.lua header), so this module tries a short
-- list of plausible hook points and degrades to a one-time chat notice
-- (pointing at '/dreamdrop debug hooks' and the MinimalBrowser fallback) if
-- none of them exist in the installed version.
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

local function ExtractItemID(button)
	if type(button) ~= "table" then
		return nil
	end
	if type(button.itemID) == "number" then
		return button.itemID
	end
	if type(button.args) == "table" then
		if type(button.args.id) == "number" then
			return button.args.id
		end
		if type(button.args.itemID) == "number" then
			return button.args.itemID
		end
	end
	if type(button.item) == "table" and type(button.item.id) == "number" then
		return button.item.id
	end
	return nil
end

-- Candidates are evaluated lazily (functions, not direct table refs) since
-- AtlasLoot globals may not exist yet when this file first loads.
local HOOK_CANDIDATES = {
	function()
		return AtlasLoot.Button, "Update"
	end,
	function()
		return AtlasLoot.Button, "SetItem"
	end,
	function()
		return _G, "AtlasLoot_Buttons_Item_OnShow"
	end,
}

local hookInstalled = false

local function TryInstallHook()
	if hookInstalled or not _G.AtlasLoot then
		return
	end

	for _, candidate in ipairs(HOOK_CANDIDATES) do
		local ok, parent, funcName = pcall(candidate)
		if ok and type(parent) == "table" and type(funcName) == "string" and type(parent[funcName]) == "function" then
			hooksecurefunc(parent, funcName, function(button, ...)
				local itemID = ExtractItemID(button)
				if itemID then
					AttachWishlistIcon(button, itemID)
				end
			end)
			hookInstalled = true
			DreamDrop:Print(("AtlasLoot item-row hook installed (%s)."):format(funcName))
			return
		end
	end

	DreamDrop:Print("Could not find a known AtlasLoot item-row hook point. Try '/dreamdrop debug hooks' to inspect AtlasLoot.Button, or use '/dreamdrop add <itemID>' / '/dreamdrop browse' instead.")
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
