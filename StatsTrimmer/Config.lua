-- Settings model: line kinds, defaults and loading of the saved table. No WoW API here, so this file
-- can be unit tested outside the game.
local _, ns = ...

ns.ICON = "Interface\\Icons\\inv_magicalfishpet"

-- Modifier keys that can be held to see the original tooltip text, in menu order. `labelGlobal` names the
-- client's own text for the key ("Mayús" on esES), `label` is the fallback. `eventKeys` are the names
-- MODIFIER_STATE_CHANGED reports for each side of the keyboard.
ns.ORIGINAL_TEXT_KEYS = {
	{ key = "CTRL", labelGlobal = "CTRL_KEY", label = "Ctrl", eventKeys = { "LCTRL", "RCTRL" } },
	{ key = "ALT", labelGlobal = "ALT_KEY", label = "Alt", eventKeys = { "LALT", "RALT" } },
	{ key = "SHIFT", labelGlobal = "SHIFT_KEY", label = "Shift", eventKeys = { "LSHIFT", "RSHIFT" } },
}

-- True when a MODIFIER_STATE_CHANGED key ("LCTRL") belongs to the configured key ("CTRL")
function ns.IsOriginalTextEventKey(settingKey, eventKey)
	for _, option in ipairs(ns.ORIGINAL_TEXT_KEYS) do
		if option.key == settingKey then
			for _, candidate in ipairs(option.eventKeys) do
				if candidate == eventKey then
					return true
				end
			end
		end
	end
	return false
end

-- Blizzard's strings in the bundled languages, filled by Locales.lua. /reload doesn't load files new in the
-- .toc, so right after an update the addon runs without them until the client restarts: with the client's
-- own strings and the addon's English.
ns.LOCALES = {}
ns.LOCALE_STRINGS = {}
ns.CLIENT_LOCALE_STRINGS = {}
ns.LOCALE_CLASS_NAMES = {}
-- What each food's, potion's, elixir's, flask's, scroll's and other consumable's Use line and each Shaman
-- totem's spell description shows, filled by FoodData.lua, AlchemyData.lua, MiscData.lua and TotemData.lua.
-- Without them, as right after the update that added them, those lines keep their original text.
ns.FOODS = {}
ns.ALCHEMY = {}
ns.MISC = {}
ns.TOTEMS = {}

-- The bundled languages a client can show, in menu order: all of them on a client with the Latin alphabet,
-- only English on the others (Cyrillic, Korean and Chinese fonts may lack accented letters)
function ns.GetOfferedLanguages(clientLocale)
	return ns.LOCALE_STRINGS[clientLocale] and ns.LOCALES or { "enUS" }
end

-- The language Blizzard's texts are shown in for the saved setting: a bundled language the client offers,
-- or "CLIENT" for the client's own. The client's language saved by name, or one its font can't show (saved
-- on another client), counts as "CLIENT" but stays saved for when the client changes back.
function ns.ResolveLanguage(saved, clientLocale)
	if saved ~= clientLocale then
		for _, locale in ipairs(ns.GetOfferedLanguages(clientLocale)) do
			if locale == saved then
				return locale
			end
		end
	end
	return "CLIENT"
end

-- Tabs of the settings window, in order: items' lines, food's lines, potions', elixirs' and flasks' lines,
-- scrolls' and other consumables' lines (Blizzard's "Miscellaneous"), and Shaman totems' lines.
-- `labelGlobal` names Blizzard's text for the tab, `label` is the fallback. `compactLabel` is the addon's text for the
-- checkbox that turns the tab's lines on and off. `spellPowerSplit` marks the tab that also holds the spell power
-- split.
ns.SETTINGS_TABS = {
	{
		key = "combat",
		labelGlobal = "COMBAT",
		label = "Combat",
		compactLabel = "Compact equip lines",
		spellPowerSplit = true,
	},
	{
		key = "food",
		labelGlobal = "MINIMAP_TRACKING_VENDOR_FOOD",
		label = "Food & Drink",
		compactLabel = "Compact food and drink lines",
	},
	{
		key = "alchemy",
		labelGlobal = "ALCHEMY",
		label = "Alchemy",
		compactLabel = "Compact flask, elixir and potion lines",
	},
	{
		key = "misc",
		labelGlobal = "MISCELLANEOUS",
		label = "Miscellaneous",
		compactLabel = "Compact scroll and other consumable lines",
	},
	{
		key = "totems",
		labelGlobal = "UNIT_NAME_FRIENDLY_TOTEMS",
		label = "Totems",
		compactLabel = "Compact totem lines",
	},
}

-- True when a tab's lines are compacted in the tooltips, as they are unless its checkbox was cleared
function ns.IsCompacting(settings, tabKey)
	return not settings.disabledTabs[tabKey]
end

-- Sections of the color rows in the settings window, in order, each in a tab (`tab`, a SETTINGS_TABS key).
-- `labelGlobal` names Blizzard's text for the section title (its character pane categories, the minimap's
-- tracking of food vendors), `label` is the fallback and `labelSuffix` is added after either: Blizzard has no
-- name for spell schools, so that section is its "Damage" plus " extra". The alchemy tab has the primary stats'
-- section, then the combat tab's. The misc and totems tabs each have one section, which the tab's name titles.
ns.COLOR_GROUPS = {
	{ key = "attack", tab = "combat", labelGlobal = "STAT_CATEGORY_ATTACK", label = "Attack" },
	{ key = "defense", tab = "combat", labelGlobal = "STAT_CATEGORY_DEFENSE", label = "Defense" },
	{ key = "spell", tab = "combat", labelGlobal = "SPELLS", label = "Spells" },
	{ key = "school", tab = "combat", labelGlobal = "DAMAGE", label = "Damage", labelSuffix = " extra" },
	{ key = "food", tab = "food", labelGlobal = "MINIMAP_TRACKING_VENDOR_FOOD", label = "Food & Drink" },
	{ key = "alchemyAttributes", tab = "alchemy", labelGlobal = "STAT_CATEGORY_ATTRIBUTES", label = "Attributes" },
	{ key = "alchemyAttack", tab = "alchemy", labelGlobal = "STAT_CATEGORY_ATTACK", label = "Attack" },
	{ key = "alchemyDefense", tab = "alchemy", labelGlobal = "STAT_CATEGORY_DEFENSE", label = "Defense" },
	{ key = "alchemySpell", tab = "alchemy", labelGlobal = "SPELLS", label = "Spells" },
	{ key = "alchemySchool", tab = "alchemy", labelGlobal = "DAMAGE", label = "Damage", labelSuffix = " extra" },
	{ key = "misc", tab = "misc", labelGlobal = "MISCELLANEOUS", label = "Miscellaneous" },
	{ key = "totems", tab = "totems", labelGlobal = "UNIT_NAME_FRIENDLY_TOTEMS", label = "Totems" },
}

-- Totem element families shown as an accordion in the totems preview panel, in Earth, Fire, Water, Air order
ns.TOTEM_ELEMENTS = {
	{ key = "earth", labelGlobal = "BINDING_NAME_MULTICASTACTIONBUTTON1", label = "Earth Totem" },
	{ key = "fire", labelGlobal = "BINDING_NAME_MULTICASTACTIONBUTTON2", label = "Fire Totem" },
	{ key = "water", labelGlobal = "BINDING_NAME_MULTICASTACTIONBUTTON3", label = "Water Totem" },
	{ key = "air", labelGlobal = "BINDING_NAME_MULTICASTACTIONBUTTON4", label = "Air Totem" },
}

-- True for a section with a header that collapses it: one of several in its tab. The only section of a tab has
-- the tab's name already, and its rows always show.
function ns.IsCollapsible(groupKey)
	local tab, count = nil, {}
	for _, group in ipairs(ns.COLOR_GROUPS) do
		count[group.tab] = (count[group.tab] or 0) + 1
		if group.key == groupKey then
			tab = group.tab
		end
	end
	return tab ~= nil and count[tab] > 1
end

-- Every kind of replacement line, in settings order, grouped by section (`group`, a COLOR_GROUPS key).
-- `stat` is the key of Blizzard's name for the row label (in the chosen language), with ns.ENGLISH_NAMES' as
-- the English fallback, or `label` for a kind Blizzard has no single name for; a kind without `stat` or
-- `typeStat` always shows `label`. `element` groups totem kinds into the preview accordion (`TOTEM_ELEMENTS`).
-- `sample` is optional (scope-only totem kinds have none, as they show inside every totem card): { value[, English
-- name], percent = ..., stat = ..., details = ..., titleGlobal = ..., title = ..., totem = ... }, where its own
-- `stat` overrides the kind's, the name is ns.ENGLISH_NAMES' for its stat unless given, `details` are a consumable
-- or totem line's (ns.FormatDetails / ns.FormatPrefix), and `titleGlobal`/`title`/`totem` describe a totem preview
-- card. Food lines also use the attack power, spell damage, spell healing and crit kinds, for those Well Fed buffs.
-- Potions', elixirs' and flasks' lines have kinds of their own, in their own tab, and so do scrolls' and other
-- consumables' and Shaman totems'.
ns.COLOR_KINDS = {
	{
		key = "attackPower",
		group = "attack",
		stat = "ITEM_MOD_ATTACK_POWER_SHORT",
		sample = { 4 },
	},
	{
		-- Blizzard only names this per creature type: the label is typeStat's name without its last word,
		-- the type ("poder de ataque contra …")
		key = "attackPowerVs",
		group = "attack",
		label = "Attack power vs type",
		typeStat = "ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT",
		sample = { 6, "attack power vs beasts", stat = "ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT" },
	},
	{
		key = "rangedAttackPower",
		group = "attack",
		stat = "ITEM_MOD_RANGED_ATTACK_POWER_SHORT",
		sample = { 12 },
	},
	{
		key = "feralAttackPower",
		group = "attack",
		stat = "ITEM_MOD_FERAL_ATTACK_POWER_SHORT",
		sample = { 30 },
	},
	{
		key = "hitRating",
		group = "attack",
		stat = "ITEM_MOD_HIT_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "critRating",
		group = "attack",
		stat = "ITEM_MOD_CRIT_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		-- One row for every weapon skill, under Blizzard's name for them all
		key = "weaponSkill",
		group = "attack",
		label = "Weapon skills",
		stat = "STAT_CATEGORY_WEAPON_SKILLS",
		sample = { 7, "swords skill", stat = "ITEM_MOD_SWORDS_SHORT" },
	},
	{
		key = "defense",
		group = "defense",
		stat = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT",
		sample = { 3 },
	},
	{
		key = "dodgeRating",
		group = "defense",
		stat = "ITEM_MOD_DODGE_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "parryRating",
		group = "defense",
		stat = "ITEM_MOD_PARRY_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "blockRating",
		group = "defense",
		stat = "ITEM_MOD_BLOCK_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "blockValue",
		group = "defense",
		stat = "ITEM_MOD_BLOCK_VALUE_SHORT",
		sample = { 15 },
	},
	{
		-- MP5 and HP5 read the same in every language
		key = "hp5",
		group = "defense",
		label = "HP5",
		sample = { 5, "HP5" },
	},
	{
		-- A single stat that adds damage and healing; split into the next two when splitSpellPower is set
		key = "spellPower",
		group = "spell",
		stat = "ITEM_MOD_SPELL_POWER_SHORT",
		sample = { 26 },
	},
	{
		key = "spellDamage",
		group = "spell",
		stat = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
		sample = { 10 },
	},
	{
		key = "spellHealing",
		group = "spell",
		stat = "ITEM_MOD_SPELL_HEALING_DONE_SHORT",
		sample = { 30 },
	},
	{
		-- Like attack power vs type. Undead, because some clients name spell damage vs beasts wrongly.
		key = "spellDamageVs",
		group = "spell",
		label = "Spell damage vs type",
		typeStat = "ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT",
		sample = { 20, "spell damage vs undead", stat = "ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT" },
	},
	{
		key = "spellHitRating",
		group = "spell",
		stat = "ITEM_MOD_HIT_SPELL_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "spellCritRating",
		group = "spell",
		stat = "ITEM_MOD_CRIT_SPELL_RATING_SHORT",
		sample = { 1, percent = true },
	},
	{
		key = "spellPenetration",
		group = "spell",
		stat = "ITEM_MOD_SPELL_PENETRATION_SHORT",
		sample = { 10 },
	},
	{
		key = "mp5",
		group = "spell",
		label = "MP5",
		sample = { 4, "MP5" },
	},
	{
		key = "arcaneDamage",
		group = "school",
		stat = "ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT",
		sample = { 12 },
	},
	{
		key = "fireDamage",
		group = "school",
		stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
		sample = { 12 },
	},
	{
		key = "frostDamage",
		group = "school",
		stat = "ITEM_MOD_FROST_DAMAGE_DONE_SHORT",
		sample = { 32 },
	},
	{
		key = "holyDamage",
		group = "school",
		stat = "ITEM_MOD_HOLY_DAMAGE_DONE_SHORT",
		sample = { 12 },
	},
	{
		key = "natureDamage",
		group = "school",
		stat = "ITEM_MOD_NATURE_DAMAGE_DONE_SHORT",
		sample = { 12 },
	},
	{
		key = "shadowDamage",
		group = "school",
		stat = "ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT",
		sample = { 12 },
	},
	{
		key = "health",
		group = "food",
		stat = "HEALTH",
		sample = { 530, details = { seconds = 24 } },
	},
	{
		key = "mana",
		group = "food",
		stat = "MANA",
		sample = { 803, details = { seconds = 24 } },
	},
	{
		-- The bonus Forever's Well Fed buffs add for some players, to the experience from kills only
		key = "experience",
		group = "food",
		label = "Experience",
		stat = "COMBAT_XP_GAIN",
		sample = { 5, percent = true, stat = "KILL_EXPERIENCE" },
	},
	{
		-- Primary stats and armor only come from Well Fed buffs: on items they are white lines
		key = "stamina",
		group = "food",
		stat = "ITEM_MOD_STAMINA_SHORT",
		sample = { 6, details = { wellFedMinutes = 15 } },
	},
	{
		key = "intellect",
		group = "food",
		stat = "ITEM_MOD_INTELLECT_SHORT",
		sample = { 6, details = { wellFedMinutes = 15 } },
	},
	{
		key = "strength",
		group = "food",
		stat = "ITEM_MOD_STRENGTH_SHORT",
		sample = { 6, details = { wellFedMinutes = 15 } },
	},
	{
		key = "agility",
		group = "food",
		stat = "ITEM_MOD_AGILITY_SHORT",
		sample = { 6, details = { wellFedMinutes = 15 } },
	},
	{
		key = "spirit",
		group = "food",
		stat = "ITEM_MOD_SPIRIT_SHORT",
		sample = { 6, details = { wellFedMinutes = 15 } },
	},
	{
		key = "armor",
		group = "food",
		stat = "ARMOR",
		sample = { 150, details = { wellFedMinutes = 15 } },
	},
	{
		key = "alchemyStrength",
		group = "alchemyAttributes",
		stat = "ITEM_MOD_STRENGTH_SHORT",
		sample = { 25, details = { hours = 1 } },
	},
	{
		key = "alchemyAgility",
		group = "alchemyAttributes",
		stat = "ITEM_MOD_AGILITY_SHORT",
		sample = { 25, details = { hours = 1 } },
	},
	{
		key = "alchemyStamina",
		group = "alchemyAttributes",
		stat = "ITEM_MOD_STAMINA_SHORT",
		sample = { 18, details = { hours = 1 } },
	},
	{
		key = "alchemyIntellect",
		group = "alchemyAttributes",
		stat = "ITEM_MOD_INTELLECT_SHORT",
		sample = { 25, details = { hours = 1 } },
	},
	{
		key = "alchemySpirit",
		group = "alchemyAttributes",
		stat = "ITEM_MOD_SPIRIT_SHORT",
		sample = { 18, details = { minutes = 30 } },
	},
	{
		key = "alchemyAttackPower",
		group = "alchemyAttack",
		stat = "ITEM_MOD_ATTACK_POWER_SHORT",
		sample = { 40, details = { seconds = 30 } },
	},
	{
		key = "alchemyAttackPowerVs",
		group = "alchemyAttack",
		label = "Attack power vs type",
		typeStat = "ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT",
		sample = {
			180,
			"attack power vs beasts",
			stat = "ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT",
			details = { minutes = 5 },
		},
	},
	{
		key = "alchemyCritRating",
		group = "alchemyAttack",
		stat = "ITEM_MOD_CRIT_RATING_SHORT",
		sample = { 2, percent = true, details = { minutes = 30 } },
	},
	{
		key = "alchemyHealth",
		group = "alchemyDefense",
		stat = "HEALTH",
		sample = { 1200, details = { hours = 2 } },
	},
	{
		key = "alchemyArmor",
		group = "alchemyDefense",
		stat = "ARMOR",
		sample = { 450, details = { hours = 1 } },
	},
	{
		key = "alchemySpellResistance",
		group = "alchemyDefense",
		stat = "ITEM_MOD_SPELL_RESISTANCE_ALL_SCHOOLS_SHORT",
		sample = { 25, details = { hours = 2 } },
	},
	{
		key = "alchemyHp5",
		group = "alchemyDefense",
		label = "HP5",
		sample = { 12, "HP5", details = { hours = 1 } },
	},
	{
		key = "alchemyMana",
		group = "alchemySpell",
		stat = "MANA",
		sample = { 2000, details = { hours = 2 } },
	},
	{
		key = "alchemySpellDamage",
		group = "alchemySpell",
		stat = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
		sample = { 150, details = { hours = 2 } },
	},
	{
		key = "alchemySpellHealing",
		group = "alchemySpell",
		stat = "ITEM_MOD_SPELL_HEALING_DONE_SHORT",
		sample = { 40, details = { minutes = 30 } },
	},
	{
		-- Labelled like the combat tab's row; the sample is Potion of Elemental Purging's
		key = "alchemySpellDamageVs",
		group = "alchemySpell",
		label = "Spell damage vs type",
		typeStat = "ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT",
		sample = {
			105,
			"spell damage vs elementals",
			stat = "ITEM_MOD_SPELL_DAMAGE_VS_ELEMENTAL_SHORT",
			details = { minutes = 5 },
		},
	},
	{
		key = "alchemyMp5",
		group = "alchemySpell",
		label = "MP5",
		sample = { 12, "MP5", details = { hours = 1 } },
	},
	{
		key = "alchemyFireDamage",
		group = "alchemySchool",
		stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
		sample = { 10, details = { minutes = 30 } },
	},
	{
		key = "alchemyFrostDamage",
		group = "alchemySchool",
		stat = "ITEM_MOD_FROST_DAMAGE_DONE_SHORT",
		sample = { 15, details = { minutes = 30 } },
	},
	{
		key = "alchemyHolyDamage",
		group = "alchemySchool",
		stat = "ITEM_MOD_HOLY_DAMAGE_DONE_SHORT",
		sample = { 40, details = { minutes = 30 } },
	},
	{
		key = "alchemyNatureDamage",
		group = "alchemySchool",
		stat = "ITEM_MOD_NATURE_DAMAGE_DONE_SHORT",
		sample = { 40, details = { minutes = 30 } },
	},
	{
		key = "alchemyShadowDamage",
		group = "alchemySchool",
		stat = "ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT",
		sample = { 40, details = { minutes = 30 } },
	},
	-- Scrolls (Scroll of Agility IV), the Blasted Lands' consumables (R.O.I.D.S.) and Rumsey Rum
	{
		key = "miscStrength",
		group = "misc",
		stat = "ITEM_MOD_STRENGTH_SHORT",
		sample = { 25, details = { minutes = 60 } },
	},
	{
		key = "miscAgility",
		group = "misc",
		stat = "ITEM_MOD_AGILITY_SHORT",
		sample = { 17, details = { minutes = 30 } },
	},
	{
		key = "miscStamina",
		group = "misc",
		stat = "ITEM_MOD_STAMINA_SHORT",
		sample = { 15, details = { minutes = 15, drunk = true } },
	},
	{
		key = "miscIntellect",
		group = "misc",
		stat = "ITEM_MOD_INTELLECT_SHORT",
		sample = { 16, details = { minutes = 30 } },
	},
	{
		key = "miscSpirit",
		group = "misc",
		stat = "ITEM_MOD_SPIRIT_SHORT",
		sample = { 15, details = { minutes = 30 } },
	},
	{
		key = "miscArmor",
		group = "misc",
		stat = "ARMOR",
		sample = { 240, details = { minutes = 30 } },
	},
	-- Shaman totems (one flat list in Colors; grouped by `element` in the preview panel)
	{
		key = "totemStrength",
		group = "totems",
		element = "earth",
		stat = "ITEM_MOD_STRENGTH_SHORT",
		sample = {
			53,
			titleGlobal = "TOTEM_STRENGTH",
			title = "Strength of Earth Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemPhysicalDamage",
		group = "totems",
		element = "earth",
		stat = "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT",
		sample = {
			30,
			titleGlobal = "TOTEM_PHYSICAL_DAMAGE",
			title = "Stoneskin Totem",
			details = { minus = true },
			totem = { health = 5, scope = "PARTY", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemFrostResistance",
		group = "totems",
		element = "fire",
		stat = "RESISTANCE4_NAME",
		sample = {
			60,
			titleGlobal = "TOTEM_FROST_RESISTANCE",
			title = "Frost Resistance Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemFireDamage",
		group = "totems",
		element = "fire",
		stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
		samples = {
			{
				"17-55",
				titleGlobal = "TOTEM_FIRE_DAMAGE",
				title = "Flametongue Totem",
				totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
			},
			{
				"40-54",
				titleGlobal = "TOTEM_SEARING",
				title = "Searing Totem",
				details = { noSign = true },
				totem = { health = 5, yards = 20, seconds = 55 },
			},
			{
				73,
				titleGlobal = "TOTEM_MAGMA",
				title = "Magma Totem",
				details = { noSign = true, seconds = 2 },
				totem = { health = 5, yards = 8, seconds = 20 },
			},
		},
	},
	{
		key = "totemFireResistance",
		group = "totems",
		element = "water",
		stat = "RESISTANCE2_NAME",
		sample = {
			60,
			titleGlobal = "TOTEM_FIRE_RESISTANCE",
			title = "Fire Resistance Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemHp5",
		group = "totems",
		element = "water",
		label = "HP5",
		sample = {
			"27.5",
			"HP5",
			titleGlobal = "TOTEM_HP5",
			title = "Healing Stream Totem",
			totem = { health = 5, scope = "PARTY", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemMp5",
		group = "totems",
		element = "water",
		label = "MP5",
		sample = {
			25,
			"MP5",
			titleGlobal = "TOTEM_MP5",
			title = "Mana Spring Totem",
			totem = { health = 5, scope = "PARTY", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemAgility",
		group = "totems",
		element = "air",
		stat = "ITEM_MOD_AGILITY_SHORT",
		sample = {
			89,
			titleGlobal = "TOTEM_AGILITY",
			title = "Grace of Air Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemNatureResistance",
		group = "totems",
		element = "air",
		stat = "RESISTANCE3_NAME",
		sample = {
			60,
			titleGlobal = "TOTEM_NATURE_RESISTANCE",
			title = "Nature Resistance Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemRangedDamage",
		group = "totems",
		element = "air",
		stat = "RANGED_DAMAGE_TOOLTIP",
		sample = {
			64,
			titleGlobal = "TOTEM_RANGED_DAMAGE",
			title = "Windwall Totem",
			details = { minus = true },
			totem = { health = 5, scope = "PARTY", yards = 30, minutes = 5 },
		},
	},
	{
		key = "totemWindfury",
		group = "totems",
		element = "air",
		stat = "ITEM_MOD_MELEE_ATTACK_POWER_SHORT",
		sample = {
			246,
			titleGlobal = "TOTEM_WINDFURY",
			title = "Windfury Totem",
			totem = { health = 5, scope = "RAID", yards = 30, minutes = 5, procChance = 20, extraAttacks = 1 },
		},
	},
	-- Target scope lines ("Party" / "Raid") shown inside every totem's preview card
	{
		key = "totemParty",
		group = "totems",
		element = "earth",
		stat = "PARTY",
	},
	{
		key = "totemRaid",
		group = "totems",
		element = "earth",
		stat = "RAID",
	},
}

-- Every preview sample table for a kind: empty for scope-only totem kinds, one for most kinds, or several when
-- multiple totem cards share one color row (totemFireDamage: Flametongue, Searing and Magma)
function ns.GetKindSamples(kind)
	if kind.samples then
		return kind.samples
	end
	return kind.sample and { kind.sample } or {}
end

-- The preview's compact line for a kind (or one of its `samples`), in the same shape the rules produce, so
-- ns.LocalizeLines can turn it into the chosen language, or nil for a kind without a sample (totemParty,
-- totemRaid). A kind without a stat (MP5, HP5) keeps its name in every language.
function ns.GetSampleLine(kind, sample)
	sample = sample or ns.GetKindSamples(kind)[1]
	if not sample then
		return nil
	end
	local value, name = unpack(sample)
	local stat = sample.stat or kind.stat
	name = name or ns.ENGLISH_NAMES[stat]
	return ns.CompactLine(kind.key, value, name, stat and { stat }, sample.percent, sample.details)
end

-- All preview lines for a kind (or one of its `samples`): one for items and consumables, benefit lines +
-- health/[scope/]range/duration for totems, or empty for scope-only color kinds shown inside the totem cards
function ns.GetSampleLines(kind, sample)
	sample = sample or ns.GetKindSamples(kind)[1]
	local line = ns.GetSampleLine(kind, sample)
	if not line then
		return {}
	end
	local totem = sample.totem
	if not totem then
		return { line }
	end
	return ns.BuildTotemLines(kind.key, line, totem, totem.yards)
end

-- Same green as the game's own equip/use lines, and same yellow/gold (NORMAL_FONT_COLOR) as Blizzard's spell
-- descriptions, so nothing changes color until the user picks one
local EQUIP_GREEN = { r = 0, g = 1, b = 0 }
local SPELL_GOLD = { r = 1, g = 0.82, b = 0 }

ns.DEFAULTS = {
	originalTextKey = "CTRL",
	-- "CLIENT" follows the client's language; otherwise a key of ns.LOCALE_STRINGS (Locales.lua)
	language = "CLIENT",
	-- Show spell power as spell damage and spell healing lines instead of its own line
	splitSpellPower = false,
	colors = {},
	-- Color sections collapsed in the settings window: COLOR_GROUPS key -> true
	collapsedSections = {},
	-- Tabs whose lines keep their original text in the tooltips: SETTINGS_TABS key -> true
	disabledTabs = {},
	minimap = { angle = 200, show = true },
}
local groupTabs = {}
for _, group in ipairs(ns.COLOR_GROUPS) do
	groupTabs[group.key] = group.tab
end
for _, kind in ipairs(ns.COLOR_KINDS) do
	local tab = assert(groupTabs[kind.group], ("unknown color group %s"):format(tostring(kind.group)))
	ns.DEFAULTS.colors[kind.key] = tab == "totems" and SPELL_GOLD or EQUIP_GREEN
end

local function IsColor(value)
	if type(value) ~= "table" then
		return false
	end
	for _, channel in ipairs({ "r", "g", "b" }) do
		-- Written so that nan, which fails every comparison, is rejected too
		local number = value[channel]
		if type(number) ~= "number" or not (number >= 0 and number <= 1) then
			return false
		end
	end
	return true
end

-- A number the button can be placed at: not nan or infinite
local function IsAngle(value)
	return type(value) == "number" and value > -math.huge and value < math.huge
end

local function IsLanguage(value)
	return value == "CLIENT" or (type(value) == "string" and ns.LOCALE_STRINGS[value] ~= nil)
end

-- True when an entry of the list (ORIGINAL_TEXT_KEYS, SETTINGS_TABS) has this key
local function HasKey(list, value)
	for _, entry in ipairs(list) do
		if entry.key == value then
			return true
		end
	end
	return false
end

-- A fresh copy of a color table so callers never mutate a shared default or legacy seed
local function CopyColor(color)
	return { r = color.r, g = color.g, b = color.b }
end

-- A fresh copy of a kind's default color, never the shared default table
function ns.GetDefaultColor(kindKey)
	return CopyColor(ns.DEFAULTS.colors[kindKey])
end

-- SavedVariables key for a character ("Name - Realm"), or nil until both are known. On PLAYER_LOGIN
-- (`allowNameOnly`), falls back to the character name alone if the client still reports no realm.
function ns.GetCharacterKey(name, realm, allowNameOnly)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	if type(realm) == "string" and realm ~= "" then
		return name .. " - " .. realm
	end
	return allowNameOnly and name or nil
end

-- Completes the account-wide saved settings table in place and returns it: missing or invalid values get a copy of
-- their default, valid saved values are kept. Legacy top-level per-character keys (colors, splitSpellPower,
-- disabledTabs) are left untouched as read-only seeds for characters logging in for the first time.
function ns.LoadSettings(saved)
	local settings = type(saved) == "table" and saved or {}

	if not HasKey(ns.ORIGINAL_TEXT_KEYS, settings.originalTextKey) then
		settings.originalTextKey = ns.DEFAULTS.originalTextKey
	end
	if not IsLanguage(settings.language) then
		settings.language = ns.DEFAULTS.language
	end

	-- Only sections that still exist and can collapse, marked true
	if type(settings.collapsedSections) ~= "table" then
		settings.collapsedSections = {}
	end
	for key, value in pairs(settings.collapsedSections) do
		if value ~= true or not ns.IsCollapsible(key) then
			settings.collapsedSections[key] = nil
		end
	end

	if type(settings.minimap) ~= "table" then
		settings.minimap = {}
	end
	if not IsAngle(settings.minimap.angle) then
		settings.minimap.angle = ns.DEFAULTS.minimap.angle
	end
	if type(settings.minimap.show) ~= "boolean" then
		settings.minimap.show = ns.DEFAULTS.minimap.show
	end

	if type(settings.characters) ~= "table" then
		settings.characters = {}
	end

	return settings
end

-- Completes and returns a character's saved settings (colors, splitSpellPower and disabledTabs) inside
-- `settings.characters[charKey]`. A character with no entry yet inherits any valid legacy account-wide values
-- as independent copies, falling back to ns.DEFAULTS.
function ns.LoadCharacterSettings(settings, charKey)
	if type(settings.characters) ~= "table" then
		settings.characters = {}
	end

	local existing = settings.characters[charKey]
	if type(existing) == "table" then
		if type(existing.splitSpellPower) ~= "boolean" then
			existing.splitSpellPower = ns.DEFAULTS.splitSpellPower
		end

		-- Only tabs that exist, marked true
		if type(existing.disabledTabs) ~= "table" then
			existing.disabledTabs = {}
		end
		for key, value in pairs(existing.disabledTabs) do
			if value ~= true or not HasKey(ns.SETTINGS_TABS, key) then
				existing.disabledTabs[key] = nil
			end
		end

		if type(existing.colors) ~= "table" then
			existing.colors = {}
		end
		for key in pairs(existing.colors) do
			if not ns.DEFAULTS.colors[key] then
				existing.colors[key] = nil
			end
		end
		for kindKey in pairs(ns.DEFAULTS.colors) do
			if not IsColor(existing.colors[kindKey]) then
				existing.colors[kindKey] = ns.GetDefaultColor(kindKey)
			end
		end

		return existing
	end

	local char = {
		splitSpellPower = type(settings.splitSpellPower) == "boolean" and settings.splitSpellPower
			or ns.DEFAULTS.splitSpellPower,
		disabledTabs = {},
		colors = {},
	}
	if type(settings.disabledTabs) == "table" then
		for key, value in pairs(settings.disabledTabs) do
			if value == true and HasKey(ns.SETTINGS_TABS, key) then
				char.disabledTabs[key] = true
			end
		end
	end
	local legacyColors = type(settings.colors) == "table" and settings.colors or nil
	for kindKey in pairs(ns.DEFAULTS.colors) do
		if legacyColors and IsColor(legacyColors[kindKey]) then
			char.colors[kindKey] = CopyColor(legacyColors[kindKey])
		else
			char.colors[kindKey] = ns.GetDefaultColor(kindKey)
		end
	end

	settings.characters[charKey] = char
	return char
end
