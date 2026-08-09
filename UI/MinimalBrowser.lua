-- Fallback wishlist browser built directly against the AtlasLoot data
-- adapter (not against AtlasLoot's UI code), so it works even if
-- AtlasLootHook.lua fails to find a valid hook point in the installed
-- AtlasLoot version. Simple drill-down: instances -> bosses -> items.
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")
local Media = DreamDrop.Media

local WIDTH, HEIGHT = 320, 400
local ROW_HEIGHT = 22

local frame = CreateFrame("Frame", "DreamDropBrowser", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, HEIGHT)
frame:SetPoint("CENTER")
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
title:SetText("DreamDrop Browser")

local backButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
backButton:SetSize(60, 20)
backButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -8)
backButton:SetText("Back")
backButton:Hide()

local scrollFrame = CreateFrame("ScrollFrame", "DreamDropBrowserScroll", frame, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -36)
scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 12)

local content = CreateFrame("Frame", nil, scrollFrame)
content:SetSize(WIDTH - 50, 1)
scrollFrame:SetScrollChild(content)

local rowPool = {}
local navStack = {}

local function AcquireRow(index)
	local row = rowPool[index]
	if row then
		return row
	end

	row = CreateFrame("Button", nil, content)
	row:SetSize(WIDTH - 50, ROW_HEIGHT)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)

	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWidth(WIDTH - 110)

	row.star = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.star:SetPoint("RIGHT", row, "RIGHT", -4, 0)

	row:SetScript("OnEnter", function(self)
		if self.itemID then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(self.itemID)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	rowPool[index] = row
	return row
end

local function ClearRows()
	for _, row in ipairs(rowPool) do
		row:Hide()
		row:SetScript("OnClick", nil)
		row.itemID = nil
		row.icon:SetTexture(nil)
		row.text:SetTextColor(1, 1, 1)
		row.star:SetText("")
	end
end

local function LayoutRows(count)
	content:SetHeight(math.max(count * ROW_HEIGHT, 1))
end

local ShowInstances, ShowBosses, ShowItems

function ShowInstances()
	ClearRows()
	backButton:Hide()
	title:SetText("DreamDrop Browser - Instances")

	local keys = DreamDrop.Atlas:GetAllInstanceKeys()
	for i, key in ipairs(keys) do
		local row = AcquireRow(i)
		local levelRange = DreamDrop.Atlas:GetInstanceLevelRange(key)
		if levelRange then
			row.text:SetText(("%s |cff808080(%d-%d)|r"):format(key, levelRange[1], levelRange[3]))
		else
			row.text:SetText(key)
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
		row:SetScript("OnClick", function()
			table.insert(navStack, ShowInstances)
			ShowBosses(key)
		end)
		row:Show()
	end
	LayoutRows(#keys)
end

function ShowBosses(instanceKey)
	ClearRows()
	backButton:Show()
	title:SetText("DreamDrop Browser - " .. instanceKey)

	local bosses = DreamDrop.Atlas:GetBossesForInstance(instanceKey)
	for i, bossEntry in ipairs(bosses) do
		local row = AcquireRow(i)
		row.text:SetText(bossEntry.name or "Unknown Boss")
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
		row:SetScript("OnClick", function()
			table.insert(navStack, function()
				ShowBosses(instanceKey)
			end)
			ShowItems(instanceKey, bossEntry)
		end)
		row:Show()
	end
	LayoutRows(#bosses)
end

function ShowItems(instanceKey, bossEntry)
	ClearRows()
	backButton:Show()
	title:SetText("DreamDrop Browser - " .. (bossEntry.name or "Boss"))

	local itemIDs = DreamDrop.Atlas:GetLootForBoss(instanceKey, bossEntry)
	for i, itemID in ipairs(itemIDs) do
		local row = AcquireRow(i)
		local name, icon, quality = DreamDrop.Atlas:GetItemDisplayInfo(itemID)
		local r, g, b = Media.GetQualityRGB(quality)

		row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		row.text:SetText(name or ("Item #" .. itemID))
		row.text:SetTextColor(r, g, b)
		row.itemID = itemID
		row.star:SetText(DreamDrop.Wishlist:Has(itemID) and "|cffffd100*|r" or "|cff808080*|r")

		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
		row:SetScript("OnClick", function()
			DreamDrop.Wishlist:Toggle(itemID)
			row.star:SetText(DreamDrop.Wishlist:Has(itemID) and "|cffffd100*|r" or "|cff808080*|r")
		end)
		row:Show()
	end
	LayoutRows(#itemIDs)
end

backButton:SetScript("OnClick", function()
	local prev = table.remove(navStack)
	if prev then
		prev()
	else
		ShowInstances()
	end
end)

function DreamDrop:CmdBrowse()
	if not (self.Atlas and self.Atlas:EnsureAvailable()) then
		self:Print("AtlasLoot Classic data not available - cannot browse. Use '/dreamdrop add <itemID>' instead.")
		return
	end
	navStack = {}
	ShowInstances()
	frame:Show()
end
