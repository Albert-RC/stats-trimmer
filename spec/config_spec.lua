local helpers = require("spec.helpers")

local function LoadConfig()
	return helpers.LoadAddon("StatsTrimmer", { "Util.lua", "Config.lua", "Locales.lua" })
end

describe("DEFAULTS", function()
	local ns = LoadConfig()

	it("has a default color for every line kind (green for items/consumables, Blizzard gold for totems)", function()
		local totemKinds = {
			totemStrength = true,
			totemPhysicalDamage = true,
			totemFrostResistance = true,
			totemFireDamage = true,
			totemFireResistance = true,
			totemHp5 = true,
			totemMp5 = true,
			totemAgility = true,
			totemNatureResistance = true,
			totemRangedDamage = true,
			totemWindfury = true,
			totemParty = true,
			totemRaid = true,
		}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			local expected = totemKinds[kind.key] and { r = 1, g = 0.82, b = 0 } or { r = 0, g = 1, b = 0 }
			assert.are.same({ kind.key, expected }, { kind.key, ns.DEFAULTS.colors[kind.key] })
		end
	end)

	it("has unique kind keys, so every kind gets its own row in the window", function()
		local seen = {}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			assert.is_nil(seen[kind.key])
			seen[kind.key] = true
		end
	end)

	it("hands out a fresh default color each time", function()
		local first = ns.GetDefaultColor("spellDamage")
		first.r = 1
		assert.are.same({ r = 0, g = 1, b = 0 }, ns.GetDefaultColor("spellDamage"))
	end)

	it("covers every colored kind the rules actually produce, with no orphan color rows", function()
		local full = helpers.LoadAddon("StatsTrimmer", {
			"Util.lua",
			"Config.lua",
			"FoodData.lua",
			"AlchemyData.lua",
			"MiscData.lua",
			"TotemData.lua",
			"Rules.lua",
			"ConsumableRules.lua",
			"TotemRules.lua",
		})
		local produced = {}
		local function Record(lines)
			assert.is_not_nil(lines)
			for _, line in ipairs(lines) do
				if line.kind then
					produced[line.kind] = true
				end
			end
		end

		-- Every equip rule (point stats, spell power/damage/healing, schools, regen, vs creature, weapon skills, ratings)
		local equipContext = {
			equipPrefix = "Equip:",
			GetCreatureTypeName = function()
				return "Beast"
			end,
			GetStatName = function()
				return nil
			end,
			FoldCase = string.lower,
		}
		local equipCases = {
			{ "Equip: +26 spell power.", { ITEM_MOD_SPELL_POWER_SHORT = 26 } },
			{
				"Equip: +10 spell damage and +30 healing.",
				{ ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 10, ITEM_MOD_SPELL_HEALING_DONE_SHORT = 30 },
			},
			{ "Equip: +4 MP5 every 5 sec.", { ITEM_MOD_MANA_REGENERATION_SHORT = 4 } },
			{ "Equip: +5 HP5 every 5 sec.", { ITEM_MOD_HEALTH_REGEN_SHORT = 5 } },
			{ "Equip: +4 attack power.", { ITEM_MOD_ATTACK_POWER_SHORT = 4 } },
			{ "Equip: +6 attack power vs beasts.", { ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT = 6 } },
			{ "Equip: +20 spell damage vs undead.", { ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT = 20 } },
			{ "Equip: +3 defense.", { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 3 } },
			{ "Equip: +12 ranged attack power.", { ITEM_MOD_RANGED_ATTACK_POWER_SHORT = 12 } },
			{ "Equip: +30 feral attack power.", { ITEM_MOD_FERAL_ATTACK_POWER_SHORT = 30 } },
			{ "Equip: +15 block value.", { ITEM_MOD_BLOCK_VALUE_SHORT = 15 } },
			{ "Equip: +10 spell penetration.", { ITEM_MOD_SPELL_PENETRATION_SHORT = 10 } },
			{ "Equip: +7 swords.", { ITEM_MOD_SWORDS_SHORT = 7 } },
			{ "Equip: +1% block.", { ITEM_MOD_BLOCK_RATING_SHORT = 5 } },
			{ "Equip: +1% hit.", { ITEM_MOD_HIT_RATING_SHORT = 10 } },
			{ "Equip: +1% crit.", { ITEM_MOD_CRIT_RATING_SHORT = 14 } },
			{ "Equip: +1% spell hit.", { ITEM_MOD_HIT_SPELL_RATING_SHORT = 8 } },
			{ "Equip: +1% spell crit.", { ITEM_MOD_CRIT_SPELL_RATING_SHORT = 14 } },
			{ "Equip: +1% dodge.", { ITEM_MOD_DODGE_RATING_SHORT = 12 } },
			{ "Equip: +1% parry.", { ITEM_MOD_PARRY_RATING_SHORT = 12 } },
			{ "Equip: +12 arcane.", { ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = 12 } },
			{ "Equip: +12 fire.", { ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 12 } },
			{ "Equip: +32 frost.", { ITEM_MOD_FROST_DAMAGE_DONE_SHORT = 32 } },
			{ "Equip: +12 holy.", { ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = 12 } },
			{ "Equip: +12 nature.", { ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = 12 } },
			{ "Equip: +12 shadow.", { ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = 12 } },
		}
		for _, case in ipairs(equipCases) do
			equipContext.lines = { { leftText = case[1] } }
			Record(full.GetReplacement(case[1], case[2], equipContext))
		end

		-- Every generated food, alchemy, misc and totem entry
		local useContext = { usePrefix = "Use:" }
		for _, entry in pairs(full.FOODS) do
			local numbers = { unpack(entry.numbers) }
			for _, line in ipairs(entry.lines) do
				if line.amount then
					table.insert(numbers, line.amount)
				end
			end
			if entry.experience then
				table.insert(numbers, entry.experience)
			end
			Record(full.GetFoodReplacement("Use: " .. table.concat(numbers, " "), entry, useContext))
		end
		for _, entry in pairs(full.ALCHEMY) do
			Record(full.GetAlchemyReplacement("Use: " .. table.concat(entry.numbers, " "), entry, useContext))
		end
		for _, entry in pairs(full.MISC) do
			Record(full.GetMiscReplacement("Use: " .. table.concat(entry.numbers, " "), entry, useContext))
		end
		for _, entry in pairs(full.TOTEMS) do
			local numbers = { unpack(entry.numbers) }
			if not entry.fixedRadius then
				table.insert(numbers, entry.radius)
			end
			if entry.range then
				table.insert(numbers, entry.minValue)
				table.insert(numbers, entry.maxValue or (entry.minValue + 2))
			elseif entry.value == nil then
				table.insert(numbers, entry.minValue)
			end
			Record(full.GetTotemReplacement(table.concat(numbers, " "), entry))
		end

		local configured = {}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			configured[kind.key] = true
			assert.is_not_nil(ns.DEFAULTS.colors[kind.key])
		end
		assert.are.same(configured, produced)
	end)

	it("returns nil from GetSampleLine for kinds without a sample (totemParty, totemRaid)", function()
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if #ns.GetKindSamples(kind) == 0 then
				assert.is_nil(ns.GetSampleLine(kind))
				assert.are.same({}, ns.GetSampleLines(kind))
			end
		end
	end)

	it("returns all three Fire damage totem samples for totemFireDamage", function()
		local fireKind
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if kind.key == "totemFireDamage" then
				fireKind = kind
				break
			end
		end
		local samples = ns.GetKindSamples(fireKind)
		assert.are.equal(3, #samples)
		local lines = {}
		for _, sample in ipairs(samples) do
			table.insert(lines, ns.GetSampleLine(fireKind, sample).text)
		end
		assert.are.same({ "+17-55 fire damage", "40-54 fire damage", "73 fire damage (2 sec)" }, lines)
	end)
end)

describe("color sections", function()
	local ns = LoadConfig()

	-- The kinds of each section, in COLOR_KINDS order
	local function Sections()
		local sections = {}
		for _, group in ipairs(ns.COLOR_GROUPS) do
			local keys = {}
			for _, kind in ipairs(ns.COLOR_KINDS) do
				if kind.group == group.key then
					table.insert(keys, kind.key)
				end
			end
			table.insert(sections, { group.key, keys })
		end
		return sections
	end

	it(
		"are attack, defense, spells, spell schools, food, alchemy's, misc and totems, with MP5 among spells and HP5 in defense",
		function()
			assert.are.same({
				{
					"attack",
					{
						"attackPower",
						"attackPowerVs",
						"rangedAttackPower",
						"feralAttackPower",
						"hitRating",
						"critRating",
						"weaponSkill",
					},
				},
				{ "defense", { "defense", "dodgeRating", "parryRating", "blockRating", "blockValue", "hp5" } },
				{
					"spell",
					{
						"spellPower",
						"spellDamage",
						"spellHealing",
						"spellDamageVs",
						"spellHitRating",
						"spellCritRating",
						"spellPenetration",
						"mp5",
					},
				},
				{
					"school",
					{ "arcaneDamage", "fireDamage", "frostDamage", "holyDamage", "natureDamage", "shadowDamage" },
				},
				{
					"food",
					{
						"health",
						"mana",
						"experience",
						"stamina",
						"intellect",
						"strength",
						"agility",
						"spirit",
						"armor",
					},
				},
				{
					"alchemyAttributes",
					{ "alchemyStrength", "alchemyAgility", "alchemyStamina", "alchemyIntellect", "alchemySpirit" },
				},
				{ "alchemyAttack", { "alchemyAttackPower", "alchemyAttackPowerVs", "alchemyCritRating" } },
				{ "alchemyDefense", { "alchemyHealth", "alchemyArmor", "alchemySpellResistance", "alchemyHp5" } },
				{
					"alchemySpell",
					{
						"alchemyMana",
						"alchemySpellDamage",
						"alchemySpellHealing",
						"alchemySpellDamageVs",
						"alchemyMp5",
					},
				},
				{
					"alchemySchool",
					{
						"alchemyFireDamage",
						"alchemyFrostDamage",
						"alchemyHolyDamage",
						"alchemyNatureDamage",
						"alchemyShadowDamage",
					},
				},
				{
					"misc",
					{ "miscStrength", "miscAgility", "miscStamina", "miscIntellect", "miscSpirit", "miscArmor" },
				},
				{
					"totems",
					{
						"totemStrength",
						"totemPhysicalDamage",
						"totemFrostResistance",
						"totemFireDamage",
						"totemFireResistance",
						"totemHp5",
						"totemMp5",
						"totemAgility",
						"totemNatureResistance",
						"totemRangedDamage",
						"totemWindfury",
						"totemParty",
						"totemRaid",
					},
				},
			}, Sections())
		end
	)

	it("are in the combat tab, but food and drink, alchemy's, misc and totems, which have tabs of their own", function()
		local tabs = {}
		for _, group in ipairs(ns.COLOR_GROUPS) do
			table.insert(tabs, group.tab)
		end
		assert.are.same({
			"combat",
			"combat",
			"combat",
			"combat",
			"food",
			"alchemy",
			"alchemy",
			"alchemy",
			"alchemy",
			"alchemy",
			"misc",
			"totems",
		}, tabs)
	end)

	it("collapse only when they share their tab", function()
		for _, key in ipairs({ "attack", "defense", "spell", "school" }) do
			assert.is_true(ns.IsCollapsible(key))
		end
		for _, key in ipairs({ "alchemyAttributes", "alchemyAttack", "alchemyDefense", "alchemySpell", "alchemySchool" }) do
			assert.is_true(ns.IsCollapsible(key))
		end
		assert.is_false(ns.IsCollapsible("food"))
		assert.is_false(ns.IsCollapsible("misc"))
		assert.is_false(ns.IsCollapsible("totems"))
		assert.is_false(ns.IsCollapsible("unknown"))
	end)

	it("hold every kind, listed section by section so the preview follows the window's order", function()
		local ordered = {}
		for _, section in ipairs(Sections()) do
			for _, key in ipairs(section[2]) do
				table.insert(ordered, key)
			end
		end
		local keys = {}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			table.insert(keys, kind.key)
		end
		assert.are.same(keys, ordered)
	end)

	it("are titled with Blizzard's names, spell schools as its damage plus extra, alchemy's like combat's", function()
		local titles = {}
		for _, group in ipairs(ns.COLOR_GROUPS) do
			table.insert(titles, { group.labelGlobal, group.labelSuffix })
		end
		assert.are.same({
			{ "STAT_CATEGORY_ATTACK" },
			{ "STAT_CATEGORY_DEFENSE" },
			{ "SPELLS" },
			{ "DAMAGE", " extra" },
			{ "MINIMAP_TRACKING_VENDOR_FOOD" },
			{ "STAT_CATEGORY_ATTRIBUTES" },
			{ "STAT_CATEGORY_ATTACK" },
			{ "STAT_CATEGORY_DEFENSE" },
			{ "SPELLS" },
			{ "DAMAGE", " extra" },
			{ "MISCELLANEOUS" },
			{ "UNIT_NAME_FRIENDLY_TOTEMS" },
		}, titles)
	end)
end)

describe("sample lines", function()
	local ns = LoadConfig()

	local function Kind(key)
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if kind.key == key then
				return kind
			end
		end
	end

	it("are compact lines the client's language can rebuild", function()
		assert.are.same({
			kind = "hitRating",
			text = "+1% hit",
			value = 1,
			percent = true,
			name = "hit",
			stats = { "ITEM_MOD_HIT_RATING_SHORT" },
		}, ns.GetSampleLine(Kind("hitRating")))
	end)

	it("leave MP5 and HP5 without stat names, so they never change language", function()
		assert.is_nil(ns.GetSampleLine(Kind("mp5")).stats)
		assert.are.equal("+4 MP5", ns.GetSampleLine(Kind("mp5")).text)
		assert.is_nil(ns.GetSampleLine(Kind("hp5")).stats)
	end)

	it("can use another stat than the row label's", function()
		local line = ns.GetSampleLine(Kind("attackPowerVs"))
		assert.are.equal("+6 attack power vs beasts", line.text)
		assert.are.same({ "ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT" }, line.stats)
	end)

	it("show food lines with their details", function()
		assert.are.equal("+530 health (24 sec)", ns.GetSampleLine(Kind("health")).text)
		assert.are.equal("+5% experience gained from kills", ns.GetSampleLine(Kind("experience")).text)
		local stamina = ns.GetSampleLine(Kind("stamina"))
		assert.are.equal("+6 stamina (well fed, 15 min)", stamina.text)
		assert.are.same({ wellFedMinutes = 15 }, stamina.details)
	end)

	it("show totem lines with minus, HP5/MP5 and damage range details", function()
		local physical = ns.GetSampleLine(Kind("totemPhysicalDamage"))
		assert.are.equal("-30 physical damage", physical.text)
		assert.is_true(physical.details.minus)

		local hp5 = ns.GetSampleLine(Kind("totemHp5"))
		assert.is_nil(hp5.stats)
		assert.are.equal("+27.5 HP5", hp5.text)

		local mp5 = ns.GetSampleLine(Kind("totemMp5"))
		assert.is_nil(mp5.stats)
		assert.are.equal("+25 MP5", mp5.text)

		local windfury = ns.GetSampleLine(Kind("totemWindfury"))
		assert.are.equal("+246 melee attack power", windfury.text)

		local flametongue = ns.GetSampleLine(Kind("totemFireDamage"))
		assert.are.equal("+17-55 fire damage", flametongue.text)
	end)

	it(
		"return all lines per kind via GetSampleLines (1 for items/consumables, 5-6 for totems, 0 for scope kinds)",
		function()
			local function KindsAndTexts(lines)
				local out = {}
				for _, line in ipairs(lines) do
					table.insert(out, { line.kind, line.text })
				end
				return out
			end

			assert.are.same({ { "hitRating", "+1% hit" } }, KindsAndTexts(ns.GetSampleLines(Kind("hitRating"))))
			assert.are.same({}, ns.GetSampleLines(Kind("totemParty")))
			assert.are.same({}, ns.GetSampleLines(Kind("totemRaid")))
			assert.are.same({
				{ "totemStrength", "+53 strength" },
				{ nil, "5 health" },
				{ "totemRaid", "Raid" },
				{ nil, "30 yd" },
				{ nil, "5 min" },
			}, KindsAndTexts(ns.GetSampleLines(Kind("totemStrength"))))
			assert.are.same({
				{ "totemPhysicalDamage", "-30 physical damage" },
				{ nil, "5 health" },
				{ "totemParty", "Party" },
				{ nil, "30 yd" },
				{ nil, "5 min" },
			}, KindsAndTexts(ns.GetSampleLines(Kind("totemPhysicalDamage"))))
			assert.are.same({
				{ "totemWindfury", "20%: +1 extra attacks" },
				{ "totemWindfury", "+246 melee attack power" },
				{ nil, "5 health" },
				{ "totemRaid", "Raid" },
				{ nil, "30 yd" },
				{ nil, "5 min" },
			}, KindsAndTexts(ns.GetSampleLines(Kind("totemWindfury"))))
		end
	)
end)

describe("languages", function()
	local ns = LoadConfig()

	it("offers every bundled language on a client with the Latin alphabet", function()
		local all = { "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "ptBR" }
		assert.are.same(all, ns.GetOfferedLanguages("esES"))
		assert.are.same(all, ns.GetOfferedLanguages("enUS"))
	end)

	it("offers only English on a client whose font may lack accented letters", function()
		assert.are.same({ "enUS" }, ns.GetOfferedLanguages("ruRU"))
		assert.are.same({ "enUS" }, ns.GetOfferedLanguages("zhCN"))
	end)

	it("show a saved language the client offers", function()
		assert.are.equal("deDE", ns.ResolveLanguage("deDE", "esES"))
		assert.are.equal("enUS", ns.ResolveLanguage("enUS", "koKR"))
	end)

	it("show the client's own for its language saved by name, or nothing saved", function()
		assert.are.equal("CLIENT", ns.ResolveLanguage("esES", "esES"))
		assert.are.equal("CLIENT", ns.ResolveLanguage("CLIENT", "esES"))
		assert.are.equal("CLIENT", ns.ResolveLanguage(nil, "esES"))
	end)

	it("show the client's own for a saved language its font can't show", function()
		assert.are.equal("CLIENT", ns.ResolveLanguage("deDE", "ruRU"))
	end)
end)

describe("original text key labels", function()
	local ns = LoadConfig()

	it("name the client's own text for each key", function()
		local globals = {}
		for _, option in ipairs(ns.ORIGINAL_TEXT_KEYS) do
			table.insert(globals, option.labelGlobal)
		end
		assert.are.same({ "CTRL_KEY", "ALT_KEY", "SHIFT_KEY" }, globals)
	end)
end)

describe("IsOriginalTextEventKey", function()
	local ns = LoadConfig()

	it("matches both sides of the chosen modifier", function()
		assert.is_true(ns.IsOriginalTextEventKey("CTRL", "LCTRL"))
		assert.is_true(ns.IsOriginalTextEventKey("CTRL", "RCTRL"))
	end)

	it("ignores other modifiers", function()
		assert.is_false(ns.IsOriginalTextEventKey("CTRL", "LSHIFT"))
		assert.is_false(ns.IsOriginalTextEventKey("ALT", "RCTRL"))
	end)

	it("ignores an unknown setting", function()
		assert.is_false(ns.IsOriginalTextEventKey("F13", "LCTRL"))
	end)

	it("lists both sides for every option", function()
		for _, option in ipairs(ns.ORIGINAL_TEXT_KEYS) do
			assert.are.same({ "L" .. option.key, "R" .. option.key }, option.eventKeys)
		end
	end)
end)

describe("LoadSettings", function()
	local ns

	before_each(function()
		ns = LoadConfig()
	end)

	it("returns the defaults when nothing is saved, with Blizzard gold for totems", function()
		local settings = ns.LoadSettings(nil)
		assert.are.equal("CTRL", settings.originalTextKey)
		assert.are.equal("CLIENT", settings.language)
		assert.is_false(settings.splitSpellPower)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.frostDamage)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.spellPower)
		assert.are.same({ r = 1, g = 0.82, b = 0 }, settings.colors.totemStrength)
		assert.are.same({ r = 1, g = 0.82, b = 0 }, settings.colors.totemRaid)
		assert.are.same({}, settings.collapsedSections)
		assert.are.equal(200, settings.minimap.angle)
	end)

	it("starts fresh when saved settings or colors aren't a table", function()
		local fromString = ns.LoadSettings("corrupt")
		assert.are.equal("CTRL", fromString.originalTextKey)
		assert.are.same({ r = 1, g = 0.82, b = 0 }, fromString.colors.totemParty)

		local badColors = ns.LoadSettings({ colors = "red" })
		assert.are.same({ r = 0, g = 1, b = 0 }, badColors.colors.spellDamage)
		assert.are.same({ r = 1, g = 0.82, b = 0 }, badColors.colors.totemWindfury)
	end)

	it("keeps saved values and fills the missing ones", function()
		local saved = {
			originalTextKey = "ALT",
			language = "deDE",
			splitSpellPower = true,
			colors = { frostDamage = { r = 0.2, g = 0.6, b = 1 } },
			collapsedSections = { spell = true, defense = true },
			minimap = { angle = 45 },
		}
		local settings = ns.LoadSettings(saved)
		assert.are.equal(saved, settings)
		assert.are.equal("ALT", settings.originalTextKey)
		assert.are.equal("deDE", settings.language)
		assert.is_true(settings.splitSpellPower)
		assert.are.same({ r = 0.2, g = 0.6, b = 1 }, settings.colors.frostDamage)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.spellDamage)
		assert.are.same({ spell = true, defense = true }, settings.collapsedSections)
		assert.are.equal(45, settings.minimap.angle)
	end)

	it("keeps only collapsed sections that exist and can collapse, marked true", function()
		local settings = ns.LoadSettings({
			collapsedSections = { spell = true, regen = true, attack = 1, defense = false, food = true, totems = true },
		})
		assert.are.same({ spell = true }, settings.collapsedSections)
		assert.are.same({}, ns.LoadSettings({ collapsedSections = "spell" }).collapsedSections)
	end)

	it("doesn't share color tables with the defaults", function()
		local settings = ns.LoadSettings(nil)
		settings.colors.spellDamage.r = 1
		assert.are.same({ r = 0, g = 1, b = 0 }, ns.DEFAULTS.colors.spellDamage)
		assert.is_false(settings.colors.spellDamage == settings.colors.spellHealing)
	end)

	it("replaces invalid values with defaults", function()
		local settings = ns.LoadSettings({
			originalTextKey = "F13",
			language = "KLINGON",
			splitSpellPower = "yes",
			colors = {
				spellDamage = { r = 2, g = 0, b = 0 },
				spellHealing = { r = -0.1, g = 0, b = 0 },
				mp5 = { r = 0, g = 1 },
				hp5 = "red",
				totemStrength = { r = 0, g = 2, b = 0 },
			},
			minimap = "left",
		})
		assert.are.equal("CTRL", settings.originalTextKey)
		assert.are.equal("CLIENT", settings.language)
		assert.is_false(settings.splitSpellPower)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.spellDamage)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.spellHealing)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.mp5)
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.hp5)
		assert.are.same({ r = 1, g = 0.82, b = 0 }, settings.colors.totemStrength)
		assert.are.equal(200, settings.minimap.angle)
		assert.are.equal("CLIENT", ns.LoadSettings({ language = 123 }).language)
		assert.are.equal(200, ns.LoadSettings({ minimap = { angle = "90" } }).minimap.angle)
	end)

	it("replaces numbers that aren't finite with defaults", function()
		local nan = 0 / 0
		local settings = ns.LoadSettings({
			colors = { spellDamage = { r = nan, g = 0, b = 0 } },
			minimap = { angle = nan },
		})
		assert.are.same({ r = 0, g = 1, b = 0 }, settings.colors.spellDamage)
		assert.are.equal(200, settings.minimap.angle)
		assert.are.equal(200, ns.LoadSettings({ minimap = { angle = math.huge } }).minimap.angle)
		assert.are.equal(200, ns.LoadSettings({ minimap = { angle = -math.huge } }).minimap.angle)
	end)
	it("drops obsolete color keys while keeping unknown top-level keys", function()
		local settings = ns.LoadSettings({
			colors = { spellDamage = { r = 0.5, g = 0.5, b = 0.5 }, removedKind = { r = 1, g = 0, b = 0 } },
			customExtra = "keep",
		})
		assert.is_nil(settings.colors.removedKind)
		assert.are.same({ r = 0.5, g = 0.5, b = 0.5 }, settings.colors.spellDamage)
		assert.are.equal("keep", settings.customExtra)
	end)
end)

describe("settings tabs", function()
	local ns = LoadConfig()

	it(
		"are combat, food and drink, alchemy, misc and totems, named with Blizzard's texts, the spell power split in combat",
		function()
			local tabs = {}
			for _, tab in ipairs(ns.SETTINGS_TABS) do
				table.insert(tabs, { tab.key, tab.labelGlobal, tab.spellPowerSplit })
			end
			assert.are.same({
				{ "combat", "COMBAT", true },
				{ "food", "MINIMAP_TRACKING_VENDOR_FOOD" },
				{ "alchemy", "ALCHEMY" },
				{ "misc", "MISCELLANEOUS" },
				{ "totems", "UNIT_NAME_FRIENDLY_TOTEMS" },
			}, tabs)
		end
	)

	it("each compact their lines by default, and keep their original text when disabled", function()
		local settings = ns.LoadSettings(nil)
		for _, tab in ipairs(ns.SETTINGS_TABS) do
			assert.is_true(ns.IsCompacting(settings, tab.key))
		end
		settings.disabledTabs.food = true
		settings.disabledTabs.totems = true
		assert.is_false(ns.IsCompacting(settings, "food"))
		assert.is_false(ns.IsCompacting(settings, "totems"))
		assert.is_true(ns.IsCompacting(settings, "alchemy"))
	end)

	it("keep only known tabs marked disabled when the settings load", function()
		local settings = ns.LoadSettings({ disabledTabs = { food = true, totems = true, alchemy = 1, removed = true } })
		assert.are.same({ food = true, totems = true }, settings.disabledTabs)
		assert.are.same({}, ns.LoadSettings({ disabledTabs = "food" }).disabledTabs)
	end)

	it("name what their checkbox turns on and off", function()
		local labels = {}
		for _, tab in ipairs(ns.SETTINGS_TABS) do
			table.insert(labels, tab.compactLabel)
		end
		assert.are.same({
			"Compact equip lines",
			"Compact food and drink lines",
			"Compact flask, elixir and potion lines",
			"Compact scroll and other consumable lines",
			"Compact totem lines",
		}, labels)
	end)

	it("each hold some section", function()
		for _, tab in ipairs(ns.SETTINGS_TABS) do
			local count = 0
			for _, group in ipairs(ns.COLOR_GROUPS) do
				count = count + (group.tab == tab.key and 1 or 0)
			end
			assert.is_true(count > 0)
		end
	end)
end)
