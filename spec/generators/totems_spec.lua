-- scripts/update-totems.ps1 on spec/fixtures/totems, a few rows of Forever's spell tables (build 1.60.1.70938).
-- scripts/test-generators.ps1 runs it, then this spec reads what it wrote. The expected entries are worked out here
-- from the fixtures' descriptions and effects, not copied from TotemData.lua.
local dir = assert(os.getenv("STATS_TRIMMER_GENERATED"), "run scripts/test-generators.ps1")
local ns = {}
assert(loadfile(dir .. "/TotemData.lua"))("StatsTrimmer", ns)

-- The spell IDs of a data table, in order
local function Spells(data)
	local spells = {}
	for spellID in pairs(data) do
		table.insert(spells, spellID)
	end
	table.sort(spells)
	return spells
end

describe("update-totems.ps1", function()
	it("writes raid stat auras with Enhancing Totems +15% bounds (Strength of Earth and Grace of Air)", function()
		-- Strength of Earth: effect 65 (raid), aura 29 misc 0 (Strength) of 7, 30 yd, 5 min; ceil(7 * 1.15) = 9
		assert.are.same({
			stat = "ITEM_MOD_STRENGTH_SHORT",
			scope = "RAID",
			numbers = { 5, 5 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 7,
			maxValue = 9,
		}, ns.TOTEMS[8075])
		-- Grace of Air: effect 65 (raid), aura 29 misc 1 (Agility) of 49, 30 yd, 5 min; ceil(49 * 1.15) = 57
		assert.are.same({
			stat = "ITEM_MOD_AGILITY_SHORT",
			scope = "RAID",
			numbers = { 5, 5 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 49,
			maxValue = 57,
		}, ns.TOTEMS[8835])
	end)

	it("writes fixed resistance auras without talent bounds (Fire, Nature and Frost Resistance)", function()
		-- Effect 65 (raid), aura 22 misc 4 (Fire), 8 (Nature) and 16 (Frost) of 30, 30 yd, 5 min
		assert.are.same({
			stat = "RESISTANCE2_NAME",
			scope = "RAID",
			numbers = { 5, 5, 30 },
			health = 5,
			radius = 30,
			minutes = 5,
			value = 30,
		}, ns.TOTEMS[8184])
		assert.are.same({
			stat = "RESISTANCE3_NAME",
			scope = "RAID",
			numbers = { 5, 5, 30 },
			health = 5,
			radius = 30,
			minutes = 5,
			value = 30,
		}, ns.TOTEMS[10595])
		assert.are.same({
			stat = "RESISTANCE4_NAME",
			scope = "RAID",
			numbers = { 5, 5, 30 },
			health = 5,
			radius = 30,
			minutes = 5,
			value = 30,
		}, ns.TOTEMS[8181])
	end)

	it(
		"writes party damage-taken reductions as minus with Guardian Totems +20% bounds (Stoneskin and Windwall)",
		function()
			-- Stoneskin: effect 35 (party), aura 14 of -4 -> abs 4, ceil(4 * 1.20) = 5
			assert.are.same({
				stat = "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT",
				scope = "PARTY",
				numbers = { 5, 5 },
				health = 5,
				radius = 30,
				minutes = 5,
				minValue = 4,
				maxValue = 5,
				minus = true,
			}, ns.TOTEMS[8071])
			-- Windwall: effect 35 (party), aura 113 of -32 -> abs 32, ceil(32 * 1.20) = 39
			assert.are.same({
				stat = "RANGED_DAMAGE_TOOLTIP",
				scope = "PARTY",
				numbers = { 5, 5 },
				health = 5,
				radius = 30,
				minutes = 5,
				minValue = 32,
				maxValue = 39,
				minus = true,
			}, ns.TOTEMS[15107])
		end
	)

	it("writes Healing Stream with perSeconds and no maxValue because Spell Power scales it", function()
		-- Effect 35 (party), aura 8 of 5 every 2000ms, 30 yd, 5 min
		assert.are.same({
			stat = "HP5",
			scope = "PARTY",
			numbers = { 5, 5, 2 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 5,
			perSeconds = 2,
		}, ns.TOTEMS[5394])
	end)

	it("writes periodic mana totems with Restorative Totems +25% bounds (Mana Spring and Mana Tide)", function()
		-- Mana Spring: effect 35, aura 24 of 4 every 2s, 5 min; ceil(4 * 1.25) = 5
		assert.are.same({
			stat = "MP5",
			scope = "PARTY",
			numbers = { 5, 5, 2 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 4,
			maxValue = 5,
			perSeconds = 2,
		}, ns.TOTEMS[5675])
		-- Mana Tide R1: effect 35, aura 24 of 88 every 3s, 13000ms with ${$d-1} = 12 sec; ceil(88 * 1.25) = 110
		assert.are.same({
			stat = "MP5",
			scope = "PARTY",
			numbers = { 5, 12, 3 },
			health = 5,
			radius = 30,
			seconds = 12,
			minValue = 88,
			maxValue = 110,
			perSeconds = 3,
		}, ns.TOTEMS[16190])
		-- Mana Tide R4 (Forever): effect 35, aura 24 of 290 every 3s, 13000ms with ${$d-1} = 12 sec; ceil(290 * 1.25) = 363
		assert.are.same({
			stat = "MP5",
			scope = "PARTY",
			numbers = { 5, 12, 3 },
			health = 5,
			radius = 30,
			seconds = 12,
			minValue = 290,
			maxValue = 363,
			perSeconds = 3,
		}, ns.TOTEMS[1325256])
	end)

	it("writes Flametongue's speed-scaled Fire damage range using SpellDescriptionVariables (1.12x)", function()
		-- Proc spell 8253 (Effect 3, base 548): floor(548/77 - 1) = 6, ceil(548/25 * 1.12) = 25
		assert.are.same({
			stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
			scope = "RAID",
			numbers = { 5, 5 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 6,
			maxValue = 25,
			range = true,
		}, ns.TOTEMS[8227])
	end)

	it("writes Windfury's proc chance, extra attack and AP bounds using SpellDescriptionVariables (1.30x)", function()
		-- Proc spell 8516 (Aura 99 AP 95, Effect 19 extra attack 1): 20% chance, ceil(95 * 1.30) = 124
		assert.are.same({
			stat = "ITEM_MOD_MELEE_ATTACK_POWER_SHORT",
			scope = "RAID",
			numbers = { 5, 5, 20, 1 },
			health = 5,
			radius = 30,
			minutes = 5,
			minValue = 95,
			maxValue = 124,
			procChance = 20,
			extraAttacks = 1,
		}, ns.TOTEMS[8512])
	end)

	it("writes Searing Totem with range, noSign, fixedRadius and no maxValue because Spell Power scales it", function()
		-- Attack spell 3606 (Effect 2, base 10, variance 0.2, SchoolMask 4 Fire, RangeIndex 3 -> 20 yd), 30 sec
		assert.are.same({
			stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
			numbers = { 5, 30, 20 },
			health = 5,
			radius = 20,
			fixedRadius = true,
			seconds = 30,
			minValue = 9,
			range = true,
			noSign = true,
		}, ns.TOTEMS[3599])
	end)

	it(
		"writes Magma Totem with tickSeconds, noSign, fixedRadius and no maxValue because Spell Power scales it",
		function()
			-- Damage spell 8187 (Effect 2, base 20, radius 8 yd, SchoolMask 4 Fire), tick spell 8188 (2000ms), 20 sec
			assert.are.same({
				stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
				numbers = { 5, 20, 8, 2 },
				health = 5,
				radius = 8,
				fixedRadius = true,
				seconds = 20,
				minValue = 20,
				tickSeconds = 2,
				noSign = true,
			}, ns.TOTEMS[8190])
		end
	)

	it("leaves out utility and non-Shaman spells", function()
		-- Not 8143 (Tremor Totem) or 10015 (Blacksmith Hammer)
		assert.are.same(
			{ 3599, 5394, 5675, 8071, 8075, 8181, 8184, 8190, 8227, 8512, 8835, 10595, 15107, 16190, 1325256 },
			Spells(ns.TOTEMS)
		)
	end)
end)
