local helpers = require("spec.helpers")
local ns = helpers.LoadAddon("StatsTrimmer", { "Util.lua" })

describe("NumbersMatch", function()
	it("accepts a line with exactly the expected number", function()
		assert.is_true(ns.NumbersMatch("Equip: +4 Attack Power.", 4))
	end)

	it("rejects a line with an extra number", function()
		assert.is_false(ns.NumbersMatch("Equipar: Restaura 4 p. de maná cada 5 s.", 4))
	end)

	it("rejects a line missing an expected number", function()
		assert.is_false(ns.NumbersMatch("Equip: +4 Attack Power.", 4, 6))
	end)

	it("accepts two expected values in any order", function()
		local text = "Equipar: Aumenta hasta 30 p. la sanación realizada y hasta 10 p. el daño infligido"
		assert.is_true(ns.NumbersMatch(text, 10, 30))
	end)

	it("treats a repeated number as one value", function()
		assert.is_true(ns.NumbersMatch("Equipar: Restaura 5 p. de salud cada 5 s.", 5, 5))
	end)

	it("rejects a line without numbers", function()
		assert.is_false(ns.NumbersMatch("Equip: Allows underwater breathing.", 1))
	end)

	it("rejects a percentage, which isn't a point value", function()
		assert.is_false(ns.NumbersMatch("Equip: Increases your chance to resist Silence effects by 10%.", 10))
	end)
end)

describe("GetOnlyPercent", function()
	it("reads a dot decimal and drops a trailing .0", function()
		local text = "Equipar: Aumenta un 1.0% la probabilidad de bloquear ataques con un escudo."
		assert.are.equal("1", ns.GetOnlyPercent(text))
	end)

	it("reads a comma decimal with a space before %", function()
		assert.are.equal("1.5", ns.GetOnlyPercent("Équipé : augmente de 1,5 % vos chances de bloquer."))
	end)

	it("reads an integer percentage", function()
		assert.are.equal("2", ns.GetOnlyPercent("Equip: Increases your chance to block attacks with a shield by 2%."))
	end)

	it("returns nil without a percentage", function()
		assert.is_nil(ns.GetOnlyPercent("Equip: +4 Attack Power."))
	end)

	it("returns nil when the line has another number", function()
		assert.is_nil(ns.GetOnlyPercent("Equip: Increases your chance to block by 1% for 10 sec."))
	end)

	it("returns nil when the line has another percentage", function()
		assert.is_nil(ns.GetOnlyPercent("Equip: Improves your chance to hit by 1% and your movement speed by 8%."))
		assert.is_nil(ns.GetOnlyPercent("Équipé : augmente de 1,5 % vos chances de bloquer et de 2 % de parer."))
	end)

	it("returns nil when the line has the same percentage twice", function()
		assert.is_nil(ns.GetOnlyPercent("Equip: Improves your chance to hit by 1% and to dodge by 1%."))
		assert.is_nil(ns.GetOnlyPercent("Equipar: Aumenta un 1.0% el bloqueo y un 1.0% la parada."))
	end)
end)

describe("ExtractNumbers", function()
	it("counts and lists integers in order, stripping plural escapes and joining thousands separators", function()
		local counts, numbers =
			ns.ExtractNumbers("Restores 1,200 health and 2.148 mana over 5 |4min:min; every 5 |4sec:sec;.")
		assert.are.same({ 1200, 2148, 5, 5 }, numbers)
		assert.are.same({ [1200] = 1, [2148] = 1, [5] = 2 }, counts)
	end)
end)

describe("RoundOneDecimal", function()
	it("drops .0 for exact integers and rounds fractions to one decimal place", function()
		assert.are.equal("0", ns.RoundOneDecimal(0))
		assert.are.equal("25", ns.RoundOneDecimal(25))
		assert.are.equal("27.5", ns.RoundOneDecimal(27.5))
		assert.are.equal("146.7", ns.RoundOneDecimal(88 * 5 / 3))
		assert.are.equal("483.3", ns.RoundOneDecimal(290 * 5 / 3))
		assert.are.equal("1.1", ns.RoundOneDecimal(1.05))
		assert.are.equal("1", ns.RoundOneDecimal(1.04))
	end)
end)

describe("FormatLine", function()
	it("prefixes values with +, - when minus is set, or no sign when noSign is set", function()
		assert.are.equal("+10 spell damage", ns.FormatLine(10, false, "spell damage"))
		assert.are.equal("+1% hit", ns.FormatLine(1, true, "hit"))
		assert.are.equal("-30 physical damage", ns.FormatLine(30, false, "physical damage", true))
		assert.are.equal("40-54 fire damage", ns.FormatLine("40-54", false, "fire damage", false, true))
	end)
end)

describe("FormatPrefix", function()
	it("is empty without a procChance", function()
		assert.are.equal("", ns.FormatPrefix(nil))
		assert.are.equal("", ns.FormatPrefix({ minus = true }))
	end)

	it("formats a proc chance prefix", function()
		assert.are.equal("20%: ", ns.FormatPrefix({ procChance = 20 }))
	end)
end)

describe("FormatMeta", function()
	local function Spanish(name)
		return ({
			HP_TEMPLATE = "%d p. de salud",
			PARTY = "Grupo",
			RAID = "Banda",
			SPELL_RANGE = "alcance de %s m",
			INT_SPELL_DURATION_MIN = "%d min",
			INT_SPELL_DURATION_SEC = "%d s",
		})[name]
	end

	it("formats health, scope, range and abbreviated duration with GetText", function()
		assert.are.equal("5 p. de salud", ns.FormatMeta({ health = 5 }, Spanish))
		assert.are.equal(
			"salute 5",
			ns.FormatMeta({ health = 5 }, function(name)
				return ({ HP_TEMPLATE = "salute %d" })[name]
			end)
		)
		assert.are.equal("Banda", ns.FormatMeta({ scope = "RAID" }, Spanish))
		assert.are.equal("Grupo", ns.FormatMeta({ scope = "PARTY" }, Spanish))
		assert.are.equal("30 m", ns.FormatMeta({ yards = 30 }, Spanish))
		assert.are.equal("5 min", ns.FormatMeta({ minutes = 5 }, Spanish))
		assert.are.equal("12 s", ns.FormatMeta({ seconds = 12 }, Spanish))
	end)

	it("strips a trailing dot from SPELL_RANGE's unit (frFR, ruRU)", function()
		local function French(name)
			return ({ SPELL_RANGE = "portée de %s m." })[name]
		end
		assert.are.equal("30 m", ns.FormatMeta({ yards = 30 }, French))
		local function Russian(name)
			return ({ SPELL_RANGE = "радиус действия: %s м." })[name]
		end
		assert.are.equal("30 м", ns.FormatMeta({ yards = 30 }, Russian))
	end)

	it("returns nil when a needed string is missing or has no unit", function()
		assert.is_nil(ns.FormatMeta({ health = 5 }, function() end))
		assert.is_nil(ns.FormatMeta({ scope = "RAID" }, function() end))
		assert.is_nil(ns.FormatMeta({ yards = 30 }, function() end))
		assert.is_nil(ns.FormatMeta({ yards = 30 }, function()
			return "%s"
		end))
		assert.is_nil(ns.FormatMeta({ minutes = 5 }, function() end))
		assert.is_nil(ns.FormatMeta({ seconds = 12 }, function() end))
		assert.is_nil(ns.FormatMeta({}, Spanish))
	end)
end)

describe("FormatDetails", function()
	-- Blizzard's esES words, as Locales.lua bundles them
	local function Spanish(name)
		return ({
			INT_SPELL_DURATION_SEC = "%d s",
			INT_SPELL_DURATION_MIN = "%d min",
			WELL_FED = "bien alimentado",
		})[name]
	end

	it("is empty without details", function()
		assert.are.equal("", ns.FormatDetails(nil, Spanish))
	end)

	it("adds how long a restore takes", function()
		assert.are.equal(" (24 s)", ns.FormatDetails({ seconds = 24 }, Spanish))
	end)

	it("adds the Well Fed buff's name and how long it lasts", function()
		assert.are.equal(" (bien alimentado, 15 min)", ns.FormatDetails({ wellFedMinutes = 15 }, Spanish))
	end)

	it("marks a rate with /s, the same in every language", function()
		assert.are.equal("/s (25 s)", ns.FormatDetails({ perSecond = true, seconds = 25 }, Spanish))
		assert.are.equal("/s", ns.FormatDetails({ perSecond = true }, Spanish))
	end)

	it("fills in the number wherever the language puts it", function()
		local function Words(name)
			return ({ INT_SPELL_DURATION_SEC = "%d Sek." })[name]
		end
		assert.are.equal(" (24 Sek.)", ns.FormatDetails({ seconds = 24 }, Words))
	end)

	it("returns nil when a word is missing", function()
		local function NoWellFed(name)
			return name ~= "WELL_FED" and Spanish(name) or nil
		end
		assert.is_nil(ns.FormatDetails({ wellFedMinutes = 15 }, NoWellFed))
		assert.is_nil(ns.FormatDetails({ seconds = 24 }, function() end))
		assert.is_nil(ns.FormatDetails({ hours = 2 }, Spanish))
	end)

	it("adds how long a potion, elixir or flask lasts, in its unit, with the plural for more than one", function()
		-- Blizzard's enUS words
		local function English(name)
			return ({ INT_SPELL_DURATION_MIN = "%d min", INT_SPELL_DURATION_HOURS = "%d |4hour:hrs;" })[name]
		end
		assert.are.equal(" (30 min)", ns.FormatDetails({ minutes = 30 }, English))
		assert.are.equal(" (1 hour)", ns.FormatDetails({ hours = 1 }, English))
		assert.are.equal(" (2 hrs)", ns.FormatDetails({ hours = 2 }, English))
	end)

	it("says that Rumsey Rum gets you drunk, in Blizzard's words, after how long it lasts", function()
		local function Words(name)
			return name == "DRUNK" and "¡y por si fuera poco, te emborracha!" or Spanish(name)
		end
		assert.are.equal(
			" (15 min) ¡y por si fuera poco, te emborracha!",
			ns.FormatDetails({ minutes = 15, drunk = true }, Words)
		)
		assert.is_nil(ns.FormatDetails({ minutes = 15, drunk = true }, Spanish))
	end)
end)

describe("ResolvePlural", function()
	it("takes the singular for one and the plural otherwise", function()
		assert.are.equal("1 Stunde", ns.ResolvePlural("1 |4Stunde:Stunden;", 1))
		assert.are.equal("2 Stunden", ns.ResolvePlural("2 |4Stunde:Stunden;", 2))
		assert.are.equal("0 Stunden", ns.ResolvePlural("0 |4Stunde:Stunden;", 0))
	end)

	it("leaves a text without escapes as it is", function()
		assert.are.equal("2 h", ns.ResolvePlural("2 h", 2))
	end)
end)

describe("ENGLISH_NAMES", function()
	it("are Blizzard's enUS names, lowercased", function()
		local fakes = require("spec.fakes")
		local english = fakes.LocaleStrings("enUS")
		for key, name in pairs(ns.ENGLISH_NAMES) do
			assert.are.same({ key, english[key] and english[key]:lower() }, { key, name })
		end
	end)

	it("name ratings without the word rating", function()
		assert.are.equal("+1% hit", ns.StatLine("hitRating", 1, "ITEM_MOD_HIT_RATING_SHORT", true).text)
		assert.are.equal("+1% critical strike", ns.StatLine("critRating", 1, "ITEM_MOD_CRIT_RATING_SHORT", true).text)
	end)
end)

describe("StatLine and BuildLineText", function()
	it("handles untranslated fixed names (HP5, MP5) without stat keys", function()
		local hp5 = ns.StatLine("hp5", 5, "HP5")
		assert.are.same({ kind = "hp5", text = "+5 HP5", value = 5, name = "HP5" }, hp5)
		local mp5 = ns.StatLine("alchemyMp5", 10, "MP5", false, { minutes = 30 })
		assert.are.equal("+10 MP5 (30 min)", mp5.text)
		assert.is_nil(mp5.stats)
	end)

	it("assembles prefix, sign, percentage, name and formatted details", function()
		assert.are.equal("+10 spell damage", ns.BuildLineText(10, false, "spell damage", nil, ""))
		assert.are.equal("-30 physical damage", ns.BuildLineText(30, false, "physical damage", { minus = true }, ""))
		assert.are.equal("20%: +1 extra attacks", ns.BuildLineText(1, false, "extra attacks", { procChance = 20 }, ""))
		assert.are.equal("+530 health (24 s)", ns.BuildLineText(530, false, "health", nil, " (24 s)"))
	end)
end)

describe("CompactLine", function()
	it("writes the English line, with consumable and proc/minus details", function()
		assert.are.equal("+4 attack power", ns.CompactLine("attackPower", 4, "attack power").text)
		assert.are.equal(
			"+530 health (24 sec)",
			ns.CompactLine("health", 530, "health", nil, nil, { seconds = 24 }).text
		)
		local wellFed = ns.CompactLine("stamina", 6, "stamina", nil, nil, { wellFedMinutes = 15 })
		assert.are.equal("+6 stamina (well fed, 15 min)", wellFed.text)
		local rate = ns.CompactLine("health", 2, "health", nil, true, { perSecond = true, seconds = 25 })
		assert.are.equal("+2% health/s (25 sec)", rate.text)
		assert.are.equal("+1200 health (2 hrs)", ns.CompactLine("health", 1200, "health", nil, nil, { hours = 2 }).text)
		local stoneskin = ns.CompactLine(
			"totemPhysicalDamage",
			30,
			"physical damage",
			{ "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT" },
			false,
			{ minus = true }
		)
		assert.are.equal("-30 physical damage", stoneskin.text)
		local windfuryProc = ns.CompactLine(
			"totemWindfury",
			1,
			"extra attacks",
			{ "EXTRA_ATTACKS" },
			false,
			{ procChance = 20 }
		)
		assert.are.equal("20%: +1 extra attacks", windfuryProc.text)
	end)
end)

describe("MetaLine and AppendTotemLines", function()
	it("creates standalone totem metadata lines in English", function()
		assert.are.same({ text = "5 health", meta = { health = 5 } }, ns.MetaLine(nil, { health = 5 }))
		assert.are.same(
			{ kind = "totemRaid", text = "Raid", meta = { scope = "RAID" } },
			ns.MetaLine("totemRaid", { scope = "RAID" })
		)
		assert.are.same(
			{ kind = "totemParty", text = "Party", meta = { scope = "PARTY" } },
			ns.MetaLine("totemParty", { scope = "PARTY" })
		)
		assert.are.same({ text = "30 yd", meta = { yards = 30 } }, ns.MetaLine(nil, { yards = 30 }))
		assert.are.same({ text = "5 min", meta = { minutes = 5 } }, ns.MetaLine(nil, { minutes = 5 }))
		assert.are.same({ text = "12 sec", meta = { seconds = 12 } }, ns.MetaLine(nil, { seconds = 12 }))
	end)

	it("appends health, scope with totemRaid / totemParty, range and duration (kind = nil for non-scope)", function()
		local raidLines = ns.AppendTotemLines({}, 5, "RAID", 30, 5, nil)
		assert.are.same({
			{ text = "5 health", meta = { health = 5 } },
			{ kind = "totemRaid", text = "Raid", meta = { scope = "RAID" } },
			{ text = "30 yd", meta = { yards = 30 } },
			{ text = "5 min", meta = { minutes = 5 } },
		}, raidLines)

		local partyLines = ns.AppendTotemLines({}, 5, "PARTY", 40, nil, 12)
		assert.are.same({
			{ text = "5 health", meta = { health = 5 } },
			{ kind = "totemParty", text = "Party", meta = { scope = "PARTY" } },
			{ text = "40 yd", meta = { yards = 40 } },
			{ text = "12 sec", meta = { seconds = 12 } },
		}, partyLines)

		local offensiveLines = ns.AppendTotemLines({}, 5, nil, 20, nil, 55)
		assert.are.same({
			{ text = "5 health", meta = { health = 5 } },
			{ text = "20 yd", meta = { yards = 20 } },
			{ text = "55 sec", meta = { seconds = 55 } },
		}, offensiveLines)
	end)

	it("builds all totem lines with an optional Windfury proc line", function()
		local plain = ns.BuildTotemLines(
			"totemStrength",
			ns.StatLine("totemStrength", 53, "ITEM_MOD_STRENGTH_SHORT"),
			{ health = 5, scope = "RAID", minutes = 5 },
			30
		)
		assert.are.equal(5, #plain)
		assert.are.equal("+53 strength", plain[1].text)
		assert.are.equal("30 yd", plain[4].text)

		local windfury = ns.BuildTotemLines(
			"totemWindfury",
			ns.StatLine("totemWindfury", 246, "ITEM_MOD_MELEE_ATTACK_POWER_SHORT"),
			{ health = 5, scope = "RAID", minutes = 5, procChance = 20, extraAttacks = 1 },
			40
		)
		assert.are.equal(6, #windfury)
		assert.are.equal("20%: +1 extra attacks", windfury[1].text)
		assert.are.equal("+246 melee attack power", windfury[2].text)
		assert.are.equal("40 yd", windfury[5].text)
	end)
end)
