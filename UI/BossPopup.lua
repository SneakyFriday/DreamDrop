local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")
local Media = DreamDrop.Media

local WIDTH = 280
local PADDING = 10
local HEADER_HEIGHT = 40
local ROW_HEIGHT = 26
local ICON_SIZE = 22

local frame = CreateFrame("Frame", "DreamDropBossPopup", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, HEADER_HEIGHT)
frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
frame:SetBackdrop(Media.PANEL_BACKDROP)
frame:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
frame:SetBackdropBorderColor(0.6, 0.5, 0.2, 0.9)
frame:SetFrameStrata("HIGH")
frame:SetAlpha(0)
frame:Hide()

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", frame, "TOP", 0, -8)

local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
subtitle:SetPoint("TOP", title, "BOTTOM", 0, -2)
subtitle:SetText("Wishlisted Drops")

local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)

local rows = {}

local function AcquireRow(index)
	local row = rows[index]
	if row then
		return row
	end

	row = CreateFrame("Button", nil, frame)
	row:SetSize(WIDTH - PADDING * 2, ROW_HEIGHT)

	row.iconBorder = row:CreateTexture(nil, "BACKGROUND")
	row.iconBorder:SetSize(ICON_SIZE + 4, ICON_SIZE + 4)
	row.iconBorder:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.iconBorder:SetColorTexture(1, 1, 1, 1)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON_SIZE, ICON_SIZE)
	row.icon:SetPoint("CENTER", row.iconBorder, "CENTER", 0, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.name:SetPoint("LEFT", row.iconBorder, "RIGHT", 8, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWidth(WIDTH - PADDING * 2 - ICON_SIZE - 70)

	row.chance = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.chance:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.chance:SetJustifyH("RIGHT")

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

	rows[index] = row
	return row
end

local hideTimer

local BossPopup = {}
DreamDrop.BossPopup = BossPopup

function BossPopup:Hide()
	if hideTimer then
		hideTimer:Cancel()
		hideTimer = nil
	end
	if frame:IsShown() then
		UIFrameFadeOut(frame, 0.3, frame:GetAlpha(), 0)
	end
end

function BossPopup:Show(bossName, items)
	if not items or #items == 0 then
		return
	end

	title:SetText(bossName or "Unknown Boss")

	for i, item in ipairs(items) do
		local row = AcquireRow(i)
		row.itemID = item.itemID

		row.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

		local r, g, b = Media.GetQualityRGB(item.quality)
		row.iconBorder:SetColorTexture(r, g, b, 1)
		row.name:SetText(item.name or ("Item #" .. item.itemID))
		row.name:SetTextColor(r, g, b)

		if item.chance then
			row.chance:SetText(string.format("%d%%", item.chance))
		else
			row.chance:SetText("?")
		end

		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -(HEADER_HEIGHT + (i - 1) * ROW_HEIGHT))
		row:Show()
	end

	for i = #items + 1, #rows do
		rows[i]:Hide()
	end

	frame:SetHeight(HEADER_HEIGHT + #items * ROW_HEIGHT + 12)
	frame:Show()
	UIFrameFadeIn(frame, 0.3, frame:GetAlpha(), 1)

	local duration = (DreamDrop.db and DreamDrop.db.global.settings.popupDuration) or 12
	if hideTimer then
		hideTimer:Cancel()
	end
	hideTimer = C_Timer.NewTimer(duration, function()
		BossPopup:Hide()
	end)
end
