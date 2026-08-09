-- Standalone window for viewing/managing the wishlist itself (as opposed to
-- MinimalBrowser.lua, which browses AtlasLoot data to add items to it).
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")
local Media = DreamDrop.Media

local WIDTH, HEIGHT = 300, 360
local ROW_HEIGHT = 24

local frame = CreateFrame("Frame", "DreamDropWishlist", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, HEIGHT)
frame:SetPoint("CENTER", 200, 0)
frame:SetBackdrop(Media.PANEL_BACKDROP)
frame:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
frame:SetBackdropBorderColor(0.6, 0.5, 0.2, 0.9)
frame:SetFrameStrata("DIALOG")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:Hide()

local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", frame, "TOP", 0, -10)
title:SetText("DreamDrop Wishlist")

local scrollFrame = CreateFrame("ScrollFrame", "DreamDropWishlistScroll", frame, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -36)
scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 12)

local content = CreateFrame("Frame", nil, scrollFrame)
content:SetSize(WIDTH - 50, 1)
scrollFrame:SetScrollChild(content)

local emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
emptyText:SetPoint("TOP", frame, "TOP", 0, -60)
emptyText:SetText("Your wishlist is empty.")
emptyText:Hide()

local rowPool = {}

local WishlistWindow = {}
DreamDrop.WishlistWindow = WishlistWindow

local function AcquireRow(index)
	local row = rowPool[index]
	if row then
		return row
	end

	row = CreateFrame("Frame", nil, content)
	row:SetSize(WIDTH - 50, ROW_HEIGHT)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)

	row.hoverArea = CreateFrame("Button", nil, row)
	row.hoverArea:SetAllPoints(row.icon)
	row.hoverArea:SetScript("OnEnter", function(self)
		if row.itemID then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(row.itemID)
			GameTooltip:Show()
		end
	end)
	row.hoverArea:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWidth(WIDTH - 50 - 18 - 30)

	row.removeButton = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.removeButton:SetSize(20, 20)
	row.removeButton:SetPoint("RIGHT", row, "RIGHT", 2, 0)

	rowPool[index] = row
	return row
end

function WishlistWindow:Refresh()
	local items = DreamDrop.Wishlist:GetAll()

	for i, itemID in ipairs(items) do
		local row = AcquireRow(i)
		local name, icon, quality = DreamDrop.Atlas:GetItemDisplayInfo(itemID)
		local r, g, b = Media.GetQualityRGB(quality)

		row.itemID = itemID
		row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		row.name:SetText(name or ("Item #" .. itemID))
		row.name:SetTextColor(r, g, b)

		row.removeButton:SetScript("OnClick", function()
			DreamDrop.Wishlist:Remove(itemID)
			WishlistWindow:Refresh()
		end)

		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
		row:Show()
	end

	for i = #items + 1, #rowPool do
		rowPool[i]:Hide()
	end

	content:SetHeight(math.max(#items * ROW_HEIGHT, 1))
	emptyText:SetShown(#items == 0)
end

function WishlistWindow:Toggle()
	if frame:IsShown() then
		frame:Hide()
	else
		self:Refresh()
		frame:Show()
	end
end

function WishlistWindow:IsShown()
	return frame:IsShown()
end

function DreamDrop:CmdWishlist()
	DreamDrop.WishlistWindow:Toggle()
end
