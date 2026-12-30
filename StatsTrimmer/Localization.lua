-- Blizzard's texts in the language chosen in the settings: the client's own strings, or a bundled language's
-- (Locales.lua), then English. The tooltips, the settings window and the class palette all show texts through
-- these.
local _, ns = ...

-- Spells whose names Blizzard gives through C_Spell.GetSpellName (not GlobalStrings): the Well Fed buff and the
-- Shaman totems shown in the preview accordion. update-locales.ps1 bundles the same spells.
local SPELL_NAME_KEYS = {
	WELL_FED = 19705,
	TOTEM_STRENGTH = 8075,
	TOTEM_PHYSICAL_DAMAGE = 8071,
	TOTEM_FROST_RESISTANCE = 8181,
	TOTEM_FIRE_DAMAGE = 8227,
	TOTEM_SEARING = 3599,
	TOTEM_MAGMA = 8190,
	TOTEM_FIRE_RESISTANCE = 8184,
	TOTEM_HP5 = 5394,
	TOTEM_MP5 = 5675,
	TOTEM_AGILITY = 8835,
	TOTEM_NATURE_RESISTANCE = 10595,
	TOTEM_RANGED_DAMAGE = 15107,
	TOTEM_WINDFURY = 8512,
}

-- Unicode-aware lowercase, so type names like "Élémentaire" or "Нежить" are found whatever their case.
-- C_Intl.FoldCase may return nothing.
local IntlFoldCase = C_Intl and C_Intl.FoldCase
function ns.FoldCase(text)
	return IntlFoldCase and IntlFoldCase(text) or text:lower()
end

local function NonEmpty(value)
	if type(value) == "string" and value ~= "" then
		return value
	end
end

-- Blizzard's texts that aren't GlobalStrings, by the name the bundled languages give them. The client gives spell
-- names through C_Spell.GetSpellName. The experience from kills, and that Rumsey Rum gets you drunk, come from
-- spell descriptions, which no API gives as words: they come from the bundled languages, or from
-- ns.CLIENT_LOCALE_STRINGS for clients whose language isn't bundled (ruRU, koKR, zhCN, zhTW).
local function ClientSpellText(name)
	local locale = GetLocale()
	local strings = ns.LOCALE_STRINGS[locale] or ns.CLIENT_LOCALE_STRINGS[locale]
	return strings and strings[name]
end

local CLIENT_TEXTS = {
	KILL_EXPERIENCE = function()
		return ClientSpellText("KILL_EXPERIENCE")
	end,
	DRUNK = function()
		return ClientSpellText("DRUNK")
	end,
	-- esES uses Blizzard's esMX HP_TEMPLATE ("%d p. de salud") even when following the client's language
	HP_TEMPLATE = function()
		local strings = GetLocale() == "esES" and ns.LOCALE_STRINGS.esMX
		return strings and strings.HP_TEMPLATE or _G.HP_TEMPLATE
	end,
}
for key, spellID in pairs(SPELL_NAME_KEYS) do
	CLIENT_TEXTS[key] = function()
		return C_Spell.GetSpellName(spellID)
	end
end

-- A Blizzard string in the client's own language (an ITEM_MOD_*_SHORT stat name, RESET...), or nil. Equip
-- lines are always recognized with these: the tooltip is in the client's language.
function ns.GetClientText(name)
	local GetText = CLIENT_TEXTS[name]
	if GetText then
		return NonEmpty(GetText())
	end
	return NonEmpty(_G[name])
end

-- The language Blizzard's texts are shown in: "CLIENT" or a bundled language (ns.ResolveLanguage)
function ns.GetLanguage()
	return ns.ResolveLanguage(ns.db and ns.db.language, GetLocale())
end

-- A Blizzard string in a language ("CLIENT" or a bundled one), or nil
function ns.GetTextIn(language, name)
	if language == "CLIENT" then
		return ns.GetClientText(name)
	end
	local strings = ns.LOCALE_STRINGS[language]
	return strings and NonEmpty(strings[name]) or nil
end

-- A Blizzard string in English, the fallback when the chosen language lacks it or names it wrongly
function ns.GetEnglishText(name)
	return GetLocale() == "enUS" and ns.GetClientText(name) or ns.GetTextIn("enUS", name)
end

-- The client's class names (WARRIOR -> "Guerrero"), read once
local clientClassNames

-- A class's name in a language ("CLIENT" or a bundled one), or nil
local function ClassNameIn(language, classFile)
	local names
	if language == "CLIENT" then
		clientClassNames = clientClassNames or LocalizedClassList(false) or {}
		names = clientClassNames
	else
		names = ns.LOCALE_CLASS_NAMES[language]
	end
	return names and NonEmpty(names[classFile])
end

-- A class's name (WARRIOR) in the language chosen in the settings, then in English, or nil
function ns.GetClassName(classFile)
	return ClassNameIn(ns.GetLanguage(), classFile)
		or ClassNameIn(GetLocale() == "enUS" and "CLIENT" or "enUS", classFile)
end

-- Lowercase for display, following the client's language rules. C_Intl.ToLower may return nothing.
local IntlToLower = C_Intl and C_Intl.ToLower
function ns.ToLower(text)
	return IntlToLower and IntlToLower(text) or text:lower()
end

-- Languages whose nouns are capitalized: their Blizzard texts keep Blizzard's capitals ("+10 Ausdauer (15 Min.)")
local KEEPS_CAPITALS = { deDE = true }

-- A Blizzard text in a language ("CLIENT" or a bundled one) as the compact lines and the color rows show it:
-- lowercased (Blizzard's own capitalization is uneven: "Daño Arcano", "golpe"), but as it is in German.
function ns.DisplayCase(text, language)
	local locale = language == "CLIENT" and GetLocale() or language
	return KEEPS_CAPITALS[locale] and text or ns.ToLower(text)
end

-- The client's stat names, as the rules recognize equip lines with them
ns.GetClientStatName = ns.TrustedNames(ns.GetClientText, ns.FoldCase)

-- Stat name getters for the compact lines, with Blizzard's names in the line's case (ns.DisplayCase). Made once
-- per language, since ns.TrustedNames reads every creature type's name.
local namesIn = {} -- language -> getter
local englishNames

-- Keys that stand alone on their own line and keep Blizzard's natural capitalization ("Banda", "Grupo")
local KEEP_CASE = { PARTY = true, RAID = true }

local function DisplayNames(GetName, language)
	return ns.TrustedNames(function(key)
		local name = GetName(key)
		return name and (KEEP_CASE[key] and name or ns.DisplayCase(name, language))
	end, ns.FoldCase)
end

-- The compact lines with Blizzard's stat names in the chosen language (or `language`, "CLIENT" or a bundled
-- one), then in English for any line that language can't name. MP5 and HP5 have no names and stay as they are.
function ns.InLanguage(lines, language)
	language = language or ns.GetLanguage()
	namesIn[language] = namesIn[language]
		or DisplayNames(function(key)
			return ns.GetTextIn(language, key)
		end, language)
	englishNames = englishNames or DisplayNames(ns.GetEnglishText, "enUS")
	return ns.LocalizeLines(ns.LocalizeLines(lines, namesIn[language]), englishNames)
end
