-- Replacement rules for Shaman totem spell descriptions. No WoW API here: everything that comes from the game is
-- passed in, so this file can be unit tested outside the game.
--
-- A totem's spell description can change its radius (Totemic Mastery +10 yd, Tier 1 3P +10 yd) and its effect
-- value (talents, scaling). TotemData.lua records the fixed numbers the description shows, the base radius and
-- the allowed value bounds; the line is only rewritten when the remaining numbers yield one unambiguous (yards,
-- value) solution. Anything else keeps its original text.
local _, ns = ...

local ExtractNumbers = ns.ExtractNumbers
local StatLine = ns.StatLine
local RoundOneDecimal = ns.RoundOneDecimal
local BuildTotemLines = ns.BuildTotemLines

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
-- nil if any fixed number is missing.
local function ExtractRemaining(text, fixed)
	local counts, numbers = ExtractNumbers(text)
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
	if entry.fixedRadius then
		if entry.range then
			if #left == 2 and IsValue(left[1], entry) and IsValue(left[2], entry) then
				return entry.radius, math.min(left[1], left[2]) .. "-" .. math.max(left[1], left[2])
			end
			return nil
		end
		if #left == 1 and IsValue(left[1], entry) then
			return entry.radius, left[1]
		end
		return nil
	end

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
	local details
	if entry.minus or entry.noSign or entry.tickSeconds then
		details = { minus = entry.minus, noSign = entry.noSign, seconds = entry.tickSeconds }
	end
	local benefit = StatLine(kind, value, entry.stat, false, details)
	return BuildTotemLines(kind, benefit, entry, yards)
end
