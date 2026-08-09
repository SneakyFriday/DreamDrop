local ADDON_NAME, ns = ...

local DreamDrop = LibStub("AceAddon-3.0"):NewAddon("DreamDrop", "AceEvent-3.0", "AceConsole-3.0")
_G.DreamDrop = DreamDrop
ns.addon = DreamDrop

local L = DREAMDROP_LOCALE

local defaults = {
	global = {
		schemaVersion = 2,
		wishlists = {
			manual = {},
		},
		settings = {
			popupDuration = 12,
			popupEnabled = true,
			minPercentToShow = 0,
		},
		minimap = {
			hide = false,
		},
	},
}

local function ParseItemID(str)
	local id = tonumber(str)
	if not id or id <= 0 or id ~= math.floor(id) then
		return nil
	end
	return id
end

function DreamDrop:OnInitialize()
	self.db = LibStub("AceDB-3.0"):New("DreamDropDB", defaults, true)

	-- schemaVersion 1 -> 2: single flat `wishlist` table became `wishlists`,
	-- a set of named lists (the pre-existing one keeps working as "manual").
	if (self.db.global.schemaVersion or 1) < 2 then
		if type(self.db.global.wishlist) == "table" then
			self.db.global.wishlists = self.db.global.wishlists or {}
			self.db.global.wishlists.manual = self.db.global.wishlist
		end
		self.db.global.wishlist = nil
		self.db.global.schemaVersion = 2
	end

	self:RegisterChatCommand("dreamdrop", "OnChatCommand")
	self:RegisterChatCommand("dd", "OnChatCommand")
end

function DreamDrop:OnEnable()
	self:Print(L.ADDON_LOADED)
end

function DreamDrop:OnChatCommand(input)
	local cmd, rest = self:GetArgs(input, 2)
	cmd = cmd and cmd:lower() or ""

	if cmd == "add" then
		self:CmdAdd(rest)
	elseif cmd == "remove" or cmd == "rm" then
		self:CmdRemove(rest)
	elseif cmd == "list" then
		self:CmdList()
	elseif cmd == "browse" or cmd == "show" then
		self:CmdBrowse()
	elseif cmd == "wishlist" or cmd == "wl" then
		self:CmdWishlist()
	elseif cmd == "bis" then
		if self.BiSGenerator then
			self.BiSGenerator:Generate()
		else
			self:Print("BiS generation not available.")
		end
	elseif cmd == "debug" then
		self:CmdDebug(rest)
	else
		self:Print(L.USAGE)
	end
end

function DreamDrop:CmdAdd(rest)
	local itemID = ParseItemID(rest)
	if not itemID then
		self:Print(L.NEED_ITEM_ID)
		return
	end
	if self.Wishlist:Has(itemID) then
		self:Print(L.ALREADY_ADDED:format(itemID))
	else
		self.Wishlist:Add(itemID)
		self:Print(L.ADDED:format(itemID))
	end
end

function DreamDrop:CmdRemove(rest)
	local itemID = ParseItemID(rest)
	if not itemID then
		self:Print(L.NEED_ITEM_ID)
		return
	end
	if self.Wishlist:Has(itemID) then
		self.Wishlist:Remove(itemID)
		self:Print(L.REMOVED:format(itemID))
	else
		self:Print(L.NOT_ON_LIST:format(itemID))
	end
end

function DreamDrop:CmdList()
	local items = self.Wishlist:GetAll()
	if #items == 0 then
		self:Print(L.LIST_EMPTY)
		return
	end
	self:Print(L.LIST_HEADER:format(#items))
	for _, itemID in ipairs(items) do
		local link = select(2, GetItemInfo(itemID))
		print("  " .. (link or ("item:" .. itemID)))
	end
end

function DreamDrop:CmdDebug(rest)
	rest = rest or ""
	if rest:match("^hooks") then
		if self.CmdDebugHooks then
			self:CmdDebugHooks()
		else
			self:Print("Debug hooks command not available.")
		end
		return
	end
	if rest:match("^storage") then
		if self.Atlas and self.Atlas.OnDebugStorage then
			self.Atlas:OnDebugStorage()
		else
			self:Print("Debug storage command not available.")
		end
		return
	end
	if self.Atlas and self.Atlas.OnDebugCommand then
		self.Atlas:OnDebugCommand(rest)
	else
		self:Print("Debug commands not available.")
	end
end
