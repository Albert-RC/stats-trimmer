-- Pure text helpers. No WoW API here, so this file can be unit tested outside the game.
local _, ns = ...

-- The tooltip wording varies per locale and per item, so a line is identified by its numbers:
-- they must be exactly the expected values (a and/or b), nothing more and nothing less. A line with a
-- percentage never matches: these values are points, and a "10%" next to a 10-point stat is something else.
function ns.NumbersMatch(text, a, b)
	if text:find("%", 1, true) then
		return false
	end

	local expected = {}
	if a then
		expected[a] = true
	end
	if b then
		expected[b] = true
	end

	local found = {}
	for number in text:gmatch("%d+") do
		local value = tonumber(number)
		if not expected[value] then
			return false
		end
		found[value] = true
	end
	for value in pairs(expected) do
		if not found[value] then
			return false
		end
	end
	return true
end

-- The percentage in a line ("1.0%", "1,0 %") as a short string ("1", "1.5").
-- nil unless it is the only number in the line. A second percentage, even the same one, is another effect that a
-- compact line for the first would hide.
local PERCENT_PATTERN = "%d+[%.,]?%d*%s*%%"

function ns.GetOnlyPercent(text)
	local rest, count = text:gsub(PERCENT_PATTERN, "")
	if count ~= 1 or rest:find("%d") then
		return nil
	end
	local percent = text:match(PERCENT_PATTERN)
	local value = tonumber((percent:match("[%d%.,]+"):gsub(",", ".")))
	return value and tostring(value)
end

-- Counts and lists every integer in `text` in order of appearance. Plural escapes ("|4Sec:Sec;") are dropped
-- first so their "4" isn't read as a number, and thousands separators ("1,200", "2.148") are joined.
function ns.ExtractNumbers(text)
	local counts, numbers = {}, {}
	for number in text:gsub("|4[^;]*;", ""):gsub("(%d)[,%.](%d%d%d)%f[%D]", "%1%2"):gmatch("%d+") do
		local value = tonumber(number)
		counts[value] = (counts[value] or 0) + 1
		table.insert(numbers, value)
	end
	return counts, numbers
end

-- The addon's own English name for each stat it shows, by the key of Blizzard's name for it: Blizzard's enUS name,
-- lowercased like the compact lines. They are the last resort, when no language has Blizzard's name (as right
-- after an update, before the client restarts and loads Locales.lua). Rules.lua, ConsumableRules.lua, TotemRules.lua
-- and the settings' samples and row labels take their English from here. Groups of weapon skills and creature types
-- have their own, made of several stats. PARTY and RAID are lowercase here for color row labels; standalone totem
-- metadata lines use ENGLISH_DETAILS' capitalized forms.
ns.ENGLISH_NAMES = {
	ITEM_MOD_ATTACK_POWER_SHORT = "attack power",
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "ranged attack power",
	ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "attack power in forms",
	ITEM_MOD_HIT_RATING_SHORT = "hit",
	ITEM_MOD_CRIT_RATING_SHORT = "critical strike",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense",
	ITEM_MOD_DODGE_RATING_SHORT = "dodge",
	ITEM_MOD_PARRY_RATING_SHORT = "parry",
	ITEM_MOD_BLOCK_RATING_SHORT = "block",
	ITEM_MOD_BLOCK_VALUE_SHORT = "block value",
	ITEM_MOD_SPELL_POWER_SHORT = "spell power",
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spell damage",
	ITEM_MOD_SPELL_HEALING_DONE_SHORT = "spell healing",
	ITEM_MOD_HIT_SPELL_RATING_SHORT = "hit (spell)",
	ITEM_MOD_CRIT_SPELL_RATING_SHORT = "critical strike (spell)",
	ITEM_MOD_SPELL_PENETRATION_SHORT = "spell piercing",
	ITEM_MOD_SPELL_RESISTANCE_ALL_SCHOOLS_SHORT = "spell resistance",
	ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "arcane damage",
	ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "fire damage",
	ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "frost damage",
	ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "holy damage",
	ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "nature damage",
	ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "shadow damage",
	HEALTH = "health",
	MANA = "mana",
	ITEM_MOD_STAMINA_SHORT = "stamina",
	ITEM_MOD_INTELLECT_SHORT = "intellect",
	ITEM_MOD_STRENGTH_SHORT = "strength",
	ITEM_MOD_AGILITY_SHORT = "agility",
	ITEM_MOD_SPIRIT_SHORT = "spirit",
	ARMOR = "armor",
	-- Not a GlobalString: the experience bonus buff's own words (Locales.lua)
	KILL_EXPERIENCE = "experience gained from kills",
	RESISTANCE2_NAME = "fire resistance",
	RESISTANCE3_NAME = "nature resistance",
	RESISTANCE4_NAME = "frost resistance",
	ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT = "physical damage",
	RANGED_DAMAGE_TOOLTIP = "ranged damage",
	ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "melee attack power",
	EXTRA_ATTACKS = "extra attacks",
	PARTY = "party",
	RAID = "raid",
}

-- Rounds `value` to one decimal place, dropping a trailing ".0": 25 -> "25", 27.5 -> "27.5", 483.3333 -> "483.3"
function ns.RoundOneDecimal(value)
	return (("%.1f"):format(math.floor(value * 10 + 0.5) / 10):gsub("%.0$", ""))
end

-- A compact line's text, in English or with the client's stat name: "+10 spell damage", "+1% golpe",
-- "-30 physical damage", "40-54 fire damage". Always "+" unless `minus` or `noSign` is set: the line shows what
-- the item or totem adds to the stat (or subtracts, for damage reduction totems, or deals without a sign, for
-- offensive totems), like Blizzard's item comparison. The "up to" of the original wording is how much of it each
-- spell gets, not the stat itself.
function ns.FormatLine(value, percent, name, minus, noSign)
	local sign = noSign and "" or (minus and "-" or "+")
	return ("%s%s%s %s"):format(sign, value, percent and "%" or "", name)
end

-- The words of a consumable or totem line's details in the addon's own English, by the name of Blizzard's (see
-- FormatDetails and FormatMeta): Blizzard's enUS ones. They are the last resort, when a language lacks Blizzard's.
-- PARTY and RAID stay capitalized for standalone totem metadata lines (matching KEEP_CASE in Localization.lua).
local ENGLISH_DETAILS = {
	INT_SPELL_DURATION_SEC = "%d sec",
	INT_SPELL_DURATION_MIN = "%d min",
	INT_SPELL_DURATION_HOURS = "%d |4hour:hrs;",
	WELL_FED = "well fed",
	DRUNK = "and gets you drunk to boot!",
	HP_TEMPLATE = "%d health",
	PARTY = "Party",
	RAID = "Raid",
	SPELL_RANGE = "%s yd range",
}

local function EnglishDetail(name)
	return ENGLISH_DETAILS[name]
end

-- What precedes a proc line's stat ("20%: "), or "" for lines without a proc chance
function ns.FormatPrefix(details)
	if not (details and details.procChance) then
		return ""
	end
	return ("%s%%: "):format(details.procChance)
end

-- The text with Blizzard's plural escapes in their form for `amount`: "|4hour:hrs;" is "hour" for 1 and "hrs"
-- otherwise
function ns.ResolvePlural(text, amount)
	local resolved = text:gsub("|4([^:;]*):([^:;]*)[^;]*;", function(singular, plural)
		return amount == 1 and singular or plural
	end)
	return resolved
end

-- A duration in Blizzard's format for it ("%d sec", "%d min", "%d |4hour:hrs;")
local function FormatDuration(format, amount)
	return ns.ResolvePlural((format:gsub("%%d", tostring(amount), 1)), amount)
end

-- How long a restore, consumable or totem lasts, by its unit: the detail and Blizzard's format for it
local DURATIONS = {
	{ "seconds", "INT_SPELL_DURATION_SEC" },
	{ "minutes", "INT_SPELL_DURATION_MIN" },
	{ "hours", "INT_SPELL_DURATION_HOURS" },
}

-- The formatted duration for whichever unit `fields` carries (`seconds`, `minutes`, `hours`), or nil when it
-- carries none or GetText lacks that unit's format. The second return is true when a unit was present.
local function FindDuration(fields, GetText)
	for _, duration in ipairs(DURATIONS) do
		local unit, formatName = unpack(duration)
		if fields[unit] then
			local format = GetText(formatName)
			return format and FormatDuration(format, fields[unit]), true
		end
	end
	return nil, false
end

-- Formats a distance from Blizzard's SPELL_RANGE ("%s yd range" -> "30 yd", "Alcance de %s m" -> "30 m"),
-- stripping any trailing period on the unit ("m." -> "m")
local function FormatRange(rangeFormat, yards)
	local unit = rangeFormat and rangeFormat:match("%%s%s*(%S+)")
	return unit and ("%d %s"):format(yards, (unit:gsub("%.$", "")))
end

-- Formats a standalone totem metadata line: health ("5 health"/"5 p. de salud"), scope ("Raid"/"Banda"), range
-- ("30 yd"/"30 m") or duration ("5 min", "12 sec"/"12 s"). nil when GetText lacks a word it needs.
function ns.FormatMeta(meta, GetText)
	if meta.health then
		local format = GetText("HP_TEMPLATE")
		return format and (format:gsub("%%d", tostring(meta.health), 1))
	end
	if meta.scope then
		return GetText(meta.scope)
	end
	if meta.yards then
		return FormatRange(GetText("SPELL_RANGE"), meta.yards)
	end
	return (FindDuration(meta, GetText))
end

-- How long a restore takes or a consumable lasts, " (24 sec)", or a Well Fed buff, " (well fed, 15 min)", or "" for
-- details without one. nil when GetText lacks a word it needs.
local function FormatLength(details, GetText)
	if details.wellFedMinutes then
		local name, minutes = GetText("WELL_FED"), GetText("INT_SPELL_DURATION_MIN")
		if not (name and minutes) then
			return nil
		end
		return (" (%s, %s)"):format(name, FormatDuration(minutes, details.wellFedMinutes))
	end
	local duration, hasUnit = FindDuration(details, GetText)
	if hasUnit then
		return duration and (" (%s)"):format(duration)
	end
	return ""
end

-- What follows a consumable line's stat name: "/s" for a rate (`perSecond`), then how long a Well Fed buff lasts
-- (`wellFedMinutes`), " (well fed, 15 min)", or how long a restore takes or a potion, elixir, flask or scroll lasts
-- (`seconds`, `minutes` or `hours`), " (24 sec)", " (2 hrs)", then, for Rumsey Rum (`drunk`), that it gets you
-- drunk, " and gets you drunk to boot!". GetText(name) gives the words: Blizzard's INT_SPELL_DURATION_SEC,
-- INT_SPELL_DURATION_MIN, INT_SPELL_DURATION_HOURS, WELL_FED, the buff's name, and DRUNK, Rumsey Rum's. "" without
-- details, nil when GetText lacks a word they need. "/s" reads the same in every language, like MP5.
function ns.FormatDetails(details, GetText)
	if not details then
		return ""
	end
	local length = FormatLength(details, GetText)
	if not length then
		return nil
	end
	local text = (details.perSecond and "/s" or "") .. length
	if details.drunk then
		local drunk = GetText("DRUNK")
		return drunk and text .. " " .. drunk
	end
	return text
end

-- Assembles a compact line's text from its value, name and already-formatted details (" (24 s)" or "").
-- Used by both ns.CompactLine (English details) and ns.LocalizeLines (localized details).
function ns.BuildLineText(value, percent, name, details, detailsText)
	return ns.FormatPrefix(details)
		.. ns.FormatLine(value, percent, name, details and details.minus, details and details.noSign)
		.. detailsText
end

-- A compact line. `text` is the English line; `value`, `percent`, `details` and the stat keys in `stats` let
-- ns.LocalizeLines rebuild it with Blizzard's names. Without `stats`, `name` reads the same in every language
-- (MP5, HP5) and only `details` are translated. `details` are a consumable or proc line's (see FormatPrefix and
-- FormatDetails). `kind` picks its color (ns.COLOR_KINDS); unknown kinds keep the original line color.
function ns.CompactLine(kind, value, name, stats, percent, details)
	return {
		kind = kind,
		text = ns.BuildLineText(value, percent, name, details, ns.FormatDetails(details, EnglishDetail)),
		value = value,
		percent = percent,
		name = name,
		stats = stats,
		details = details,
	}
end

-- Stats whose name reads the same in every language (no GlobalString to translate)
local FIXED_NAMES = { HP5 = true, MP5 = true }

-- A compact line for one stat (`key`), named with the addon's English for it (ENGLISH_NAMES), or its own
-- untranslated name (HP5, MP5)
function ns.StatLine(kind, value, key, percent, details)
	if FIXED_NAMES[key] then
		return ns.CompactLine(kind, value, key, nil, percent, details)
	end
	return ns.CompactLine(kind, value, ns.ENGLISH_NAMES[key], { key }, percent, details)
end

-- A standalone totem metadata line ("5 health", "Raid", "30 yd", "5 min"), localized by ns.LocalizeLines
function ns.MetaLine(kind, meta)
	return {
		kind = kind,
		text = ns.FormatMeta(meta, EnglishDetail),
		meta = meta,
	}
end

-- Appends a totem's health, optional scope (colored with totemRaid / totemParty for buff totems; omitted for
-- offensive totems), range and duration as separate lines; health, range and duration keep Blizzard's default
-- spell color (kind = nil).
function ns.AppendTotemLines(lines, health, scope, yards, minutes, seconds)
	table.insert(lines, ns.MetaLine(nil, { health = health }))
	if scope then
		local scopeKind = scope == "RAID" and "totemRaid" or "totemParty"
		table.insert(lines, ns.MetaLine(scopeKind, { scope = scope }))
	end
	table.insert(lines, ns.MetaLine(nil, { yards = yards }))
	table.insert(lines, ns.MetaLine(nil, { minutes = minutes, seconds = seconds }))
	return lines
end

-- Builds all lines of a totem tooltip: optional Windfury proc line, the benefit line, then health, scope, range
-- and duration. Shared by TotemRules.lua (live tooltips) and Config.lua (settings preview cards).
function ns.BuildTotemLines(kind, benefitLine, totem, yards)
	local lines = {}
	if totem.procChance then
		table.insert(
			lines,
			ns.StatLine(kind, totem.extraAttacks, "EXTRA_ATTACKS", false, { procChance = totem.procChance })
		)
	end
	table.insert(lines, benefitLine)
	return ns.AppendTotemLines(lines, totem.health, totem.scope, yards, totem.minutes, totem.seconds)
end
