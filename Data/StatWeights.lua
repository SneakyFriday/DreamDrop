-- Per-class/spec stat priorities used by Core/BiSGenerator.lua, transcribed
-- from Wowhead's Classic Rogue DPS attribute guide (Combat section, as
-- pasted by the user, 2026-08-09). Ordered tiers, not made-up numeric
-- weights: items are compared tier by tier (lexicographic) - the first tier
-- where two items differ decides the winner. Multiple GetItemStats() keys
-- within one tier are summed (e.g. the guide weighs Strength and Attack
-- Power equally, so they're one tier).
--
-- Known gaps (both call sites and callers should treat these as
-- approximations, not a true optimal BiS calc):
-- * Hit Rating is always weighted highest here. The guide notes it stops
--   being the top priority once you're past the ability hit cap (9% at
--   level 60, lower earlier) - DreamDrop has no way to read your current
--   hit chance, so it can't detect that.
-- * Weapon Skill (also called out in the guide as very strong, especially
--   for Sword rogues) isn't modeled - it's weapon-subtype-specific and too
--   rare on non-weapon gear to meaningfully rank armor/trinkets by it.
local ADDON_NAME, ns = ...
local DreamDrop = LibStub("AceAddon-3.0"):GetAddon("DreamDrop")

local StatWeights = {}
DreamDrop.StatWeights = StatWeights

StatWeights.PRIORITIES = {
	ROGUE = {
		COMBAT = {
			{ "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT" },
			{ "ITEM_MOD_AGILITY_SHORT" },
			{ "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_STRENGTH_SHORT" },
			{ "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT" },
		},
	},
}

-- Armor subclassID allow-list (classID 4), cumulative by each class's max
-- proficiency (any class can wear weaker armor than its cap, e.g. a Warrior
-- can still equip Cloth). 0 = Generic (rings, necks, cloaks, trinkets -
-- everyone can wear these), 1 = Cloth, 2 = Leather, 3 = Mail, 4 = Plate,
-- 6 = Shield, 7 = Libram, 8 = Idol, 9 = Totem (class-specific relics).
-- Mechanical facts (armor proficiency per class), not spec-dependent, so
-- listed for every class even though only Rogue Combat has stat priorities
-- (Data/StatWeights.lua) to actually use it yet.
StatWeights.ARMOR_TYPES = {
	MAGE = { [0] = true, [1] = true },
	PRIEST = { [0] = true, [1] = true },
	WARLOCK = { [0] = true, [1] = true },
	ROGUE = { [0] = true, [1] = true, [2] = true },
	DRUID = { [0] = true, [1] = true, [2] = true, [8] = true },
	HUNTER = { [0] = true, [1] = true, [2] = true, [3] = true },
	SHAMAN = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [9] = true },
	PALADIN = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [6] = true, [7] = true },
	WARRIOR = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [6] = true },
}

-- Weapon subclassID allow-list (classID 2): Bow(2), Gun(3), Mace1H(4),
-- Sword1H(7), FistWeapon(13), Dagger(15), Thrown(16), Crossbow(18).
-- Excludes Axes (Rogues have no Axe skill in Classic), 2H weapons (no 2H
-- proficiency - Rogue combat revolves around dual-wielding 1H weapons),
-- Polearm/Staff/Wand/FishingPole. Best-effort from general Classic class
-- weapon proficiency knowledge, not cross-checked item by item - flag it if
-- something clearly wrong (e.g. a Polearm) shows up in a generated list.
StatWeights.WEAPON_TYPES = {
	ROGUE = { [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true, [18] = true },
}

function StatWeights:Get(class, spec)
	local byClass = self.PRIORITIES[class]
	return byClass and byClass[spec]
end
