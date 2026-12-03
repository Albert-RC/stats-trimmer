-- Replacement rules for Shaman totem spell descriptions. No WoW API here: everything that comes from the game is
-- passed in, so this file can be unit tested outside the game.
--
-- A totem's spell description can change its radius (Totemic Mastery +10 yd, Tier 1 3P +10 yd) and its effect
-- value (talents, scaling). TotemData.lua records the fixed numbers the description shows, the base radius and
-- the allowed value bounds; the line is only rewritten when the remaining numbers yield one unambiguous (yards,
-- value) solution. Anything else keeps its original text.
local _, ns = ...

local CompactLine = ns.CompactLine
local StatLine = ns.StatLine
local RoundOneDecimal = ns.RoundOneDecimal
local AppendTotemLines = ns.AppendTotemLines

-- The stat keys TotemData.lua uses -> line kind, the totems tab's own. Their English names are
-- ns.ENGLISH_NAMES'; HP5 and MP5 have no name but their own.
local TOTEM_KINDS = {
	ITEM_MOD_STRENGTH_SHORT = "totemStrength",
	ITEM_MOD_AGILITY_SHORT = "totemAgility",
	RESISTANCE2_NAME = "totemFireResistance",
	RESISTANCE4_NAME = "totemFrostResistance",
	RESISTANCE3_NAME = "totemNatureResistance",
	ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT = "totemPhysicalDamage",
	RANGED_DAMAGE_TOOLTIP = "totemRangedDamage",
	HP5 = "totemHp5",
	MP5 = "totemMp5",
	ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "totemWindfury",
	ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "totemFireDamage",
}

-- The integer numbers left in `text` after consuming every fixed number in `fixed`, in order of appearance, or
-- nil if any fixed number is missing. Plural escapes ("|4Sec:Sec;") are dropped and thousands separators
-- ("1,200", "2.148") are joined first, matching ConsumableRules.lua.
local function ExtractRemaining(text, fixed)
	local counts, numbers = {}, {}
	for number in text:gsub("|4[^;]*;", ""):gsub("(%d)[,%.](%d%d%d)%f[%D]", "%1%2"):gmatch("%d+") do
		local value = tonumber(number)
		counts[value] = (counts[value] or 0) + 1
		table.insert(numbers, value)
	end
	for _, number in ipairs(fixed) do
		if (counts[number] or 0) == 0 then
			return nil
		end
		counts[number] = counts[number] - 1
	end
	local left = {}
	for _, value in ipairs(numbers) do
		if counts[value] > 0 then
			counts[value] = counts[value] - 1
			table.insert(left, value)
		end
	end
	return left
end

-- Valid radii: the totem's base radius, plus +10 yd from Totemic Mastery and/or +10 yd from Tier 1 3P
local function IsRadius(n, base)
	return n == base or n == base + 10 or n == base + 20
end

local function IsValue(n, entry)
	return (not entry.minValue or n >= entry.minValue) and (not entry.maxValue or n <= entry.maxValue)
end

-- Resolves (yards, value) from the remaining numbers without guessing: returns nil unless exactly one distinct
-- valid assignment exists.
local function Resolve(left, entry)
	if entry.value ~= nil then
		if #left == 1 and IsRadius(left[1], entry.radius) then
			return left[1], entry.value
		end
		return nil
	end

	local yards, value
	if entry.range then
		if #left ~= 3 then
			return nil
		end
		for i = 1, 3 do
			local r = left[i]
			local a, b = left[i == 1 and 2 or 1], left[i == 3 and 2 or 3]
			if IsRadius(r, entry.radius) and IsValue(a, entry) and IsValue(b, entry) then
				local formatted = math.min(a, b) .. "-" .. math.max(a, b)
				if yards and (yards ~= r or value ~= formatted) then
					return nil
				end
				yards, value = r, formatted
			end
		end
		return yards, value
	end

	if #left ~= 2 then
		return nil
	end
	for i = 1, 2 do
		local r, v = left[i], left[3 - i]
		if IsRadius(r, entry.radius) and IsValue(v, entry) then
			if yards and (yards ~= r or value ~= v) then
				return nil
			end
			yards, value = r, v
		end
	end
	return yards, value
end

-- Compact lines for a Shaman totem's spell description, or nil to keep its text. `entry` is the spell's entry
-- in ns.TOTEMS.
function ns.GetTotemReplacement(text, entry)
	local kind = TOTEM_KINDS[entry.stat]
	if not kind then
		return nil
	end
	local left = ExtractRemaining(text, entry.numbers)
	if not left then
		return nil
	end
	local yards, value = Resolve(left, entry)
	if not yards then
		return nil
	end
	if entry.perSeconds then
		value = RoundOneDecimal(value * 5 / entry.perSeconds)
	end
	local lines = {}
	if entry.procChance then
		table.insert(
			lines,
			StatLine(kind, entry.extraAttacks, "EXTRA_ATTACKS", false, { procChance = entry.procChance })
		)
	end
	local details = entry.minus and { minus = true } or nil
	if entry.stat == "HP5" or entry.stat == "MP5" then
		table.insert(lines, CompactLine(kind, value, entry.stat, nil, false, details))
	else
		table.insert(lines, StatLine(kind, value, entry.stat, false, details))
	end
	return AppendTotemLines(lines, entry.health, entry.scope, yards, entry.minutes, entry.seconds)
end
