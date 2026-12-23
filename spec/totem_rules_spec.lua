-- TotemRules.lua over the generated TotemData.lua: all 12 Shaman buff totem families, dynamic talent and set
-- modifiers, HP5/MP5 rounding, non-guessing safety and localization across languages.
-- In "totem families", descriptions are Blizzard's templates with numbers filled in; the later describe blocks use
-- shortened or synthetic descriptions because TotemRules reads only the numbers.
local helpers = require("spec.helpers")
local fakes = require("spec.fakes")

local ns = helpers.LoadAddon("StatsTrimmer", { "Util.lua", "Config.lua", "TotemData.lua", "TotemRules.lua" })

-- GetTotemReplacement for a totem spell's description, as { kind, text } lines
local function Replace(text, spellID, entry)
	local lines = ns.GetTotemReplacement(text, entry or ns.TOTEMS[spellID])
	if not lines then
		return nil
	end
	local shown = {}
	for _, line in ipairs(lines) do
		table.insert(shown, { kind = line.kind, text = line.text })
	end
	return shown
end

local function L(kind, text)
	return { kind = kind, text = text }
end

local function Totem(kind, benefit, scope, yards, duration)
	local lines = { L(kind, benefit), L(nil, "5 health") }
	if scope then
		table.insert(lines, L(scope == "Raid" and "totemRaid" or "totemParty", scope))
	end
	table.insert(lines, L(nil, (yards or 30) .. " yd"))
	table.insert(lines, L(nil, duration or "5 min"))
	return lines
end

local function Windfury(ap, yards)
	return {
		L("totemWindfury", "20%: +1 extra attacks"),
		L("totemWindfury", "+" .. ap .. " melee attack power"),
		L(nil, "5 health"),
		L("totemRaid", "Raid"),
		L(nil, (yards or 30) .. " yd"),
		L(nil, "5 min"),
	}
end

describe("totem families", function()
	it("compacts Strength of Earth Totem (enUS, esES, deDE)", function()
		local en1 = "Summons a Strength of Earth Totem with 5 health at the feet of the caster.  The totem increases "
			.. "the strength of party or raid members within 30 yards by 7.  Lasts 5 min."
		local es5 = "Invoca un Tótem Fuerza de la tierra con 5 p. de salud a los pies del taumaturgo. El tótem "
			.. "aumenta 53 p. la fuerza de los miembros del grupo o banda en un radio de 30 m. Dura 5 min."
		local de5 = "Beschwört ein Totem der Erdstärke mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem erhöht "
			.. "die Stärke von Gruppen- oder Schlachtzugsmitgliedern innerhalb von 30 Metern um 53. Hält 5 Min. lang an."
		assert.are.same(Totem("totemStrength", "+7 strength", "Raid"), Replace(en1, 8075))
		assert.are.same(Totem("totemStrength", "+53 strength", "Raid"), Replace(es5, 25361))
		assert.are.same(Totem("totemStrength", "+53 strength", "Raid"), Replace(de5, 25361))
	end)

	it("compacts Grace of Air Totem (enUS, esES, deDE)", function()
		local en1 = "Summons a Grace of Air Totem with 5 health at the feet of the caster.  The totem increases the "
			.. "agility of party or raid members within 30 yards by 49.  Lasts 5 min."
		local es3 = "Invoca un Tótem Gracia del aire con 5 p. de salud a los pies del taumaturgo. El tótem aumenta "
			.. "89 p. la agilidad de los miembros del grupo o banda en un radio de 30 m. Dura 5 min."
		local de3 = "Beschwört ein Totem der luftgleichen Anmut mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem "
			.. "erhöht die Beweglichkeit von Gruppen- oder Schlachtzugsmitgliedern innerhalb von 30 Metern um 89. "
			.. "Hält 5 Min. lang an."
		assert.are.same(Totem("totemAgility", "+49 agility", "Raid"), Replace(en1, 8835))
		assert.are.same(Totem("totemAgility", "+89 agility", "Raid"), Replace(es3, 25359))
		assert.are.same(Totem("totemAgility", "+89 agility", "Raid"), Replace(de3, 25359))
	end)

	it("compacts Fire, Frost and Nature Resistance Totems (enUS, esES, deDE)", function()
		local fireEn = "Summons a Fire Resistance Totem with 5 health at the feet of the caster for 5 min that "
			.. "increases the fire resistance of party or raid members within 30 yards by 30."
		local fireEs = "Invoca un Tótem de resistencia al Fuego con 5 p. de salud a los pies del taumaturgo durante "
			.. "5 min que aumenta 60 p. la resistencia al Fuego de los miembros del grupo o banda en un radio de 30 m."
		local frostDe = "Beschwört für 5 Min. ein Totem des Frostwiderstands mit 5 Gesundheit zu Füßen des Zaubernden, "
			.. "das den Frostwiderstand von Gruppen- oder Schlachtzugsmitgliedern innerhalb von 30 Metern um 45 erhöht."
		local natureEn = "Summons a Nature Resistance Totem with 5 health at the feet of the caster for 5 min that "
			.. "increases the nature resistance of party or raid members within 30 yards by 60."
		assert.are.same(Totem("totemFireResistance", "+30 fire resistance", "Raid"), Replace(fireEn, 8184))
		assert.are.same(Totem("totemFireResistance", "+60 fire resistance", "Raid"), Replace(fireEs, 10538))
		assert.are.same(Totem("totemFrostResistance", "+45 frost resistance", "Raid"), Replace(frostDe, 10478))
		assert.are.same(Totem("totemNatureResistance", "+60 nature resistance", "Raid"), Replace(natureEn, 10601))
	end)

	it("compacts Stoneskin Totem as a physical damage reduction (enUS, esES, deDE)", function()
		local en1 = "Summons a Stoneskin Totem with 5 health at the feet of the caster.  The totem protects party "
			.. "members within 30 yards, reducing Physical damage taken by 4.  Lasts 5 min."
		local es6 = "Invoca un Tótem Piel de piedra con 5 p. de salud a los pies del taumaturgo. El tótem protege a "
			.. "los miembros del grupo en un radio de 30 m, lo que reduce 30 p. el daño físico recibido. Dura 5 min."
		local de6 = "Beschwört ein Totem der Steinhaut mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem schützt "
			.. "Gruppenmitglieder innerhalb von 30 Metern und verringert erlittenen körperlichen Schaden um 30. "
			.. "Hält 5 Min. lang an."
		assert.are.same(Totem("totemPhysicalDamage", "-4 physical damage", "Party"), Replace(en1, 8071))
		assert.are.same(Totem("totemPhysicalDamage", "-30 physical damage", "Party"), Replace(es6, 10408))
		assert.are.same(Totem("totemPhysicalDamage", "-30 physical damage", "Party"), Replace(de6, 10408))
	end)

	it("compacts Windwall Totem as a ranged damage reduction (enUS, esES, deDE)", function()
		local en1 = "Summons a Windwall Totem with 5 health at the feet of the caster.  The totem protects party "
			.. "members within 30 yards, reducing ranged damage taken by 32.  Lasts 5 min."
		local es3 = "Invoca un Tótem Muro de viento con 5 p. de salud a los pies del taumaturgo. El tótem protege a "
			.. "los miembros del grupo en un radio de 30 m, lo que reduce 64 p. el daño a distancia recibido. Dura 5 min."
		local de3 = "Beschwört ein Totem der Windmauer mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem schützt "
			.. "Gruppenmitglieder innerhalb von 30 Metern und verringert erlittenen Distanzschaden um 64. "
			.. "Hält 5 Min. lang an."
		assert.are.same(Totem("totemRangedDamage", "-32 ranged damage", "Party"), Replace(en1, 15107))
		assert.are.same(Totem("totemRangedDamage", "-64 ranged damage", "Party"), Replace(es3, 15112))
		assert.are.same(Totem("totemRangedDamage", "-64 ranged damage", "Party"), Replace(de3, 15112))
	end)

	it("compacts Healing Stream Totem as HP5 (enUS, esES, deDE)", function()
		local en1 = "Summons a Healing Stream Totem with 5 health at the feet of the caster for 5 min that heals "
			.. "group members within 30 yards for 5 every 2 seconds."
		local es5 = "Invoca un Tótem Corriente de sanación con 5 p. de salud a los pies del taumaturgo durante 5 min "
			.. "que sana 11 p. cada 2 s a los miembros del grupo en un radio de 30 m."
		local de5 = "Beschwört für 5 Min. ein Totem des heilenden Flusses mit 5 Gesundheit zu Füßen des Zaubernden, "
			.. "das Gruppenmitglieder innerhalb von 30 Metern alle 2 Sek. um 11 heilt."
		assert.are.same(Totem("totemHp5", "+12.5 HP5", "Party"), Replace(en1, 5394))
		assert.are.same(Totem("totemHp5", "+27.5 HP5", "Party"), Replace(es5, 10463))
		assert.are.same(Totem("totemHp5", "+27.5 HP5", "Party"), Replace(de5, 10463))
	end)

	it("compacts Mana Spring Totem as MP5 (enUS, esES, deDE)", function()
		local en1 = "Summons a Mana Spring Totem with 5 health at the feet of the caster for 5 min that restores "
			.. "4 mana every 2 seconds to group members within 30 yards."
		local es4 = "Invoca un Tótem Fuente de maná con 5 p. de salud a los pies del taumaturgo durante 5 min que "
			.. "restaura 10 p. de maná cada 2 s a los miembros del grupo en un radio de 30 m."
		local de4 = "Beschwört für 5 Min. ein Totem der Manaquelle mit 5 Gesundheit zu Füßen des Zaubernden, das "
			.. "Gruppenmitgliedern innerhalb von 30 Metern alle 2 Sek. 10 Mana wiederherstellt."
		assert.are.same(Totem("totemMp5", "+10 MP5", "Party"), Replace(en1, 5675))
		assert.are.same(Totem("totemMp5", "+25 MP5", "Party"), Replace(es4, 10497))
		assert.are.same(Totem("totemMp5", "+25 MP5", "Party"), Replace(de4, 10497))
	end)

	it("compacts Mana Tide Totem ranks 1 to 4, including Forever's Rank 4 (enUS, esES, deDE)", function()
		local r1En = "Summons a Mana Tide Totem with 5 health at the feet of the caster for 12 sec that restores "
			.. "88 mana every 3 seconds to group members within 30 yards."
		local r2Es = "Invoca un Tótem Marea de maná con 5 p. de salud a los pies del taumaturgo durante 12 s que "
			.. "restaura 133 p. de maná cada 3 s a los miembros del grupo en un radio de 30 m."
		local r3De = "Beschwört für 12 Sek. ein Totem der Manaflut mit 5 Gesundheit zu Füßen des Zaubernden, das "
			.. "Gruppenmitgliedern innerhalb von 30 Metern alle 3 Sek. 197 Mana wiederherstellt."
		local r4En = "Summons a Mana Tide Totem with 5 health at the feet of the caster for 12 sec that restores "
			.. "290 mana every 3 seconds to group members within 30 yards."
		assert.are.same(Totem("totemMp5", "+146.7 MP5", "Party", 30, "12 sec"), Replace(r1En, 16190))
		assert.are.same(Totem("totemMp5", "+221.7 MP5", "Party", 30, "12 sec"), Replace(r2Es, 17354))
		assert.are.same(Totem("totemMp5", "+328.3 MP5", "Party", 30, "12 sec"), Replace(r3De, 17359))
		assert.are.same(Totem("totemMp5", "+483.3 MP5", "Party", 30, "12 sec"), Replace(r4En, 1325256))
	end)

	it("compacts Flametongue Totem ranks 1 to 4 (enUS, esES, deDE)", function()
		local r1En = "Summons a Flametongue Totem with 5 health at the feet of the caster. The totem enchants all "
			.. "party or raid members' main-hand weapons with fire if they are within 30 yards. Each hit causes 6 to "
			.. "22 additional Fire damage, based on the speed of the weapon. Slower weapons cause more fire damage "
			.. "per swing. Lasts 5 min."
		local r2Es = "Invoca un Tótem Lengua de Fuego con 5 p. de salud a los pies del taumaturgo. El tótem encanta "
			.. "con fuego las armas de mano derecha de todos los miembros del grupo o banda en un radio de 30 m. Cada "
			.. "golpe inflige entre 9 y 31 p. de daño de Fuego adicional según la velocidad del arma. Dura 5 min."
		local r3De = "Beschwört ein Totem der Flammenzunge mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem "
			.. "verzaubert die Waffenhandwaffen aller Gruppen- oder Schlachtzugsmitglieder innerhalb von 30 Metern "
			.. "mit Feuer. Jeder Treffer verursacht 12 bis 43 zusätzlichen Feuerschaden. Hält 5 Min. lang an."
		local r4En = "Summons a Flametongue Totem with 5 health at the feet of the caster. The totem enchants all "
			.. "party or raid members' main-hand weapons with fire if they are within 30 yards. Each hit causes 17 to "
			.. "55 additional Fire damage, based on the speed of the weapon. Lasts 5 min."
		assert.are.same(Totem("totemFireDamage", "+6-22 fire damage", "Raid"), Replace(r1En, 8227))
		assert.are.same(Totem("totemFireDamage", "+9-31 fire damage", "Raid"), Replace(r2Es, 8249))
		assert.are.same(Totem("totemFireDamage", "+12-43 fire damage", "Raid"), Replace(r3De, 10526))
		assert.are.same(Totem("totemFireDamage", "+17-55 fire damage", "Raid"), Replace(r4En, 16387))
	end)

	it("compacts Windfury Totem ranks 1 to 3 (enUS, esES, deDE)", function()
		local r1En = "Summons a Windfury Totem with 5 health at the feet of the caster. The totem enhances the melee "
			.. "attacks of all party or raid members within 30 yards.  Each main hand hit has a 20% chance of "
			.. "granting the attacker 1 extra attack with 95 extra melee attack power. Lasts 5 min."
		local r2Es = "Invoca un Tótem Viento Furioso con 5 p. de salud a los pies del taumaturgo. El tótem mejora "
			.. "los ataques cuerpo a cuerpo de todos los miembros del grupo o banda en un radio de 30 m. Cada golpe "
			.. "tiene un 20% de probabilidad de otorgar 1 ataque extra con 179 p. de poder de ataque cuerpo a cuerpo "
			.. "extra. Dura 5 min."
		local r3De = "Beschwört ein Totem des Windzorns mit 5 Gesundheit zu Füßen des Zaubernden. Das Totem verstärkt "
			.. "die Nahkampfangriffe aller Gruppen- oder Schlachtzugsmitgliedern innerhalb von 30 Metern. Jeder Treffer "
			.. "hat eine Chance von 20%, dem Angreifer 1 zusätzlichen Angriff mit 246 zusätzlicher Nahkampfangriffskraft "
			.. "zu gewähren. Hält 5 Min. lang an."
		assert.are.same(Windfury(95), Replace(r1En, 8512))
		assert.are.same(Windfury(179), Replace(r2Es, 10613))
		assert.are.same(Windfury(246), Replace(r3De, 10614))
	end)

	it("compacts Searing Totem ranks 1 and 6 without a sign or scope (enUS, esES, deDE)", function()
		local r1Es = "Invoca un Tótem abrasador con 5 p. de salud durante 30 s que ataca repetidamente al enemigo "
			.. "que esté en un radio de 20 metros causando 9 a 11 p. de daño de Fuego."
		local r6En = "Summons a Searing Totem with 5 health at your feet for 55 sec that repeatedly attacks an enemy "
			.. "within 20 yards for 40 to 54 Fire damage."
		local r6De = "Beschwört für 55 Sek. ein Totem der Verbrennung mit 5 Gesundheit zu Euren Füßen, das wiederholt "
			.. "einen Gegner innerhalb von 20 Metern angreift und 40 bis 54 Feuerschaden verursacht."
		assert.are.same(Totem("totemFireDamage", "9-11 fire damage", nil, 20, "30 sec"), Replace(r1Es, 3599))
		assert.are.same(Totem("totemFireDamage", "40-54 fire damage", nil, 20, "55 sec"), Replace(r6En, 10438))
		assert.are.same(Totem("totemFireDamage", "40-54 fire damage", nil, 20, "55 sec"), Replace(r6De, 10438))
	end)

	it(
		"compacts Magma Totem ranks 1 and 4 with its 2 sec tick period and no sign or scope (enUS, esES, deDE)",
		function()
			local r1Es = "Invoca un Tótem de magma con 5 p. de salud que causa 20 p. de daño de Fuego a las criaturas "
				.. "que estén en un radio de 8 metros cada 2 segundos. Dura 20 s."
			local r4En = "Summons a Magma Totem with 5 health at the feet of the caster for 20 sec that causes 73 Fire "
				.. "damage to creatures within 8 yards every 2 seconds."
			local r4De = "Beschwört für 20 Sek. ein Totem der glühenden Magma mit 5 Gesundheit zu Füßen des Zaubernden, "
				.. "das Kreaturen innerhalb von 8 Metern alle 2 Sek. 73 Feuerschaden zufügt."
			assert.are.same(Totem("totemFireDamage", "20 fire damage (2 sec)", nil, 8, "20 sec"), Replace(r1Es, 8190))
			assert.are.same(Totem("totemFireDamage", "73 fire damage (2 sec)", nil, 8, "20 sec"), Replace(r4En, 10587))
			assert.are.same(Totem("totemFireDamage", "73 fire damage (2 sec)", nil, 8, "20 sec"), Replace(r4De, 10587))
		end
	)

	it("strips plural escapes and joins comma and dot thousands separators", function()
		local comma = "Summons a Healing Stream Totem with 5 health at the feet of the caster for 5 |4min:min; that "
			.. "heals group members within 30 yards for 1,200 every 2 |4sec:sec;."
		local dot = "Invoca un Tótem Corriente de sanación con 5 p. de salud durante 5 |4min:min; que sana 1.200 p. "
			.. "cada 2 |4s:s; en un radio de 30 m."
		assert.are.same(Totem("totemHp5", "+3000 HP5", "Party"), Replace(comma, 10463))
		assert.are.same(Totem("totemHp5", "+3000 HP5", "Party"), Replace(dot, 10463))
	end)
end)

describe("dynamic modifiers", function()
	it("accepts Enhancing Totems (+8% and +15%) on Strength of Earth and Grace of Air", function()
		local str8 = "Summons a Strength of Earth Totem with 5 health within 30 yards by 57. Lasts 5 min."
		local str15 = "Summons a Strength of Earth Totem with 5 health within 30 yards by 61. Lasts 5 min."
		local agi8 = "Summons a Grace of Air Totem with 5 health within 30 yards by 96. Lasts 5 min."
		local agi15 = "Summons a Grace of Air Totem with 5 health within 30 yards by 103. Lasts 5 min."
		assert.are.same(Totem("totemStrength", "+57 strength", "Raid"), Replace(str8, 25361))
		assert.are.same(Totem("totemStrength", "+61 strength", "Raid"), Replace(str15, 25361))
		assert.are.same(Totem("totemAgility", "+96 agility", "Raid"), Replace(agi8, 25359))
		assert.are.same(Totem("totemAgility", "+103 agility", "Raid"), Replace(agi15, 25359))
	end)

	it("accepts Guardian Totems (+10% and +20%) on Stoneskin and Windwall", function()
		local skin10 = "Summons a Stoneskin Totem with 5 health within 30 yards reducing damage by 33. Lasts 5 min."
		local skin20 = "Summons a Stoneskin Totem with 5 health within 30 yards reducing damage by 36. Lasts 5 min."
		local wall10 = "Summons a Windwall Totem with 5 health within 30 yards reducing damage by 70. Lasts 5 min."
		local wall20 = "Summons a Windwall Totem with 5 health within 30 yards reducing damage by 77. Lasts 5 min."
		assert.are.same(Totem("totemPhysicalDamage", "-33 physical damage", "Party"), Replace(skin10, 10408))
		assert.are.same(Totem("totemPhysicalDamage", "-36 physical damage", "Party"), Replace(skin20, 10408))
		assert.are.same(Totem("totemRangedDamage", "-70 ranged damage", "Party"), Replace(wall10, 15112))
		assert.are.same(Totem("totemRangedDamage", "-77 ranged damage", "Party"), Replace(wall20, 15112))
	end)

	it("accepts Restorative Totems (+25%) and Spell Power scaling on Healing Stream", function()
		local spring25 = "Summons a Mana Spring Totem with 5 health for 5 min, 13 mana every 2 seconds within 30 yards."
		local tide25 = "Summons a Mana Tide Totem with 5 health for 12 sec, 363 mana every 3 seconds within 30 yards."
		local streamSP = "Summons a Healing Stream Totem with 5 health for 5 min, 75 every 2 seconds within 30 yards."
		assert.are.same(Totem("totemMp5", "+32.5 MP5", "Party"), Replace(spring25, 10497))
		assert.are.same(Totem("totemMp5", "+605 MP5", "Party", 30, "12 sec"), Replace(tide25, 1325256))
		assert.are.same(Totem("totemHp5", "+187.5 HP5", "Party"), Replace(streamSP, 10463))
	end)

	it("accepts Improved Weapon Totems (+12% Flametongue, +30% Windfury)", function()
		local ft12 = "Summons a Flametongue Totem with 5 health within 30 yards. 19 to 62 Fire damage. Lasts 5 min."
		local wf30 = "Summons a Windfury Totem with 5 health within 30 yards. 20% chance for 1 extra attack with "
			.. "320 melee attack power. Lasts 5 min."
		assert.are.same(Totem("totemFireDamage", "+19-62 fire damage", "Raid"), Replace(ft12, 16387))
		assert.are.same(Windfury(320), Replace(wf30, 10614))
	end)

	it("accepts Totemic Mastery (40 yd) and Tier 1 3P (50 yd) radii", function()
		local str40 = "Summons a Strength of Earth Totem with 5 health within 40 yards by 53. Lasts 5 min."
		local str50 = "Summons a Strength of Earth Totem with 5 health within 50 yards by 53. Lasts 5 min."
		local res40 = "Summons a Fire Resistance Totem with 5 health for 5 min within 40 yards by 60."
		local res50 = "Summons a Fire Resistance Totem with 5 health for 5 min within 50 yards by 60."
		local resR1_40 = "Summons a Fire Resistance Totem with 5 health for 5 min within 40 yards by 30."
		local resR1_50 = "Summons a Fire Resistance Totem with 5 health for 5 min within 50 yards by 30."
		local ft50 = "Summons a Flametongue Totem with 5 health within 50 yards. 17 to 55 Fire damage. Lasts 5 min."
		assert.are.same(Totem("totemStrength", "+53 strength", "Raid", 40), Replace(str40, 25361))
		assert.are.same(Totem("totemStrength", "+53 strength", "Raid", 50), Replace(str50, 25361))
		assert.are.same(Totem("totemFireResistance", "+60 fire resistance", "Raid", 40), Replace(res40, 10538))
		assert.are.same(Totem("totemFireResistance", "+60 fire resistance", "Raid", 50), Replace(res50, 10538))
		-- Fixed value (30) equals base radius (30), with radius raised by talents/set
		assert.are.same(Totem("totemFireResistance", "+30 fire resistance", "Raid", 40), Replace(resR1_40, 8184))
		assert.are.same(Totem("totemFireResistance", "+30 fire resistance", "Raid", 50), Replace(resR1_50, 8184))
		assert.are.same(Totem("totemFireDamage", "+17-55 fire damage", "Raid", 50), Replace(ft50, 16387))
	end)

	it("accepts Call of Flame and Spell Power scaling on Searing and Magma Totems", function()
		local searingSp = "5 health, 55 sec, 20 yards, 75 to 92 Fire damage."
		local magmaSp = "5 health, 20 sec, 8 yards, 128 Fire damage every 2 seconds."
		assert.are.same(Totem("totemFireDamage", "75-92 fire damage", nil, 20, "55 sec"), Replace(searingSp, 10438))
		assert.are.same(Totem("totemFireDamage", "128 fire damage (2 sec)", nil, 8, "20 sec"), Replace(magmaSp, 10587))
	end)
end)

describe("HP5 and MP5 rounding", function()
	it("drops .0 for exact integers and rounds to one decimal for halves and repeating fractions", function()
		-- 10 / 2 * 5 = 25 (exact integer)
		assert.are.same(
			Totem("totemMp5", "+25 MP5", "Party"),
			Replace("5 health, 5 min, 10 mana every 2 seconds within 30 yards.", 10497)
		)
		-- 11 / 2 * 5 = 27.5 (.5)
		assert.are.same(
			Totem("totemHp5", "+27.5 HP5", "Party"),
			Replace("5 health, 5 min, 11 health every 2 seconds within 30 yards.", 10463)
		)
		-- 290 / 3 * 5 = 483.333... -> 483.3
		assert.are.same(
			Totem("totemMp5", "+483.3 MP5", "Party", 30, "12 sec"),
			Replace("5 health, 12 sec, 290 mana every 3 seconds within 30 yards.", 1325256)
		)
		-- 88 / 3 * 5 = 146.666... -> 146.7
		assert.are.same(
			Totem("totemMp5", "+146.7 MP5", "Party", 30, "12 sec"),
			Replace("5 health, 12 sec, 88 mana every 3 seconds within 30 yards.", 16190)
		)
	end)
end)

-- Explicit synthetic entries keep boundary and ambiguity checks decoupled from future TotemData.lua balance changes
describe("non-guessing safety", function()
	local BOUNDED = {
		stat = "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT",
		scope = "PARTY",
		numbers = { 5, 5 },
		health = 5,
		radius = 30,
		minutes = 5,
		minValue = 30,
		maxValue = 36,
		minus = true,
	}
	local UNBOUNDED_HP5 = {
		stat = "HP5",
		scope = "PARTY",
		numbers = { 5, 5, 2 },
		health = 5,
		radius = 30,
		minutes = 5,
		minValue = 11,
		perSeconds = 2,
	}
	local MANA_TIDE = {
		stat = "MP5",
		scope = "PARTY",
		numbers = { 5, 12, 3 },
		health = 5,
		radius = 30,
		seconds = 12,
		minValue = 88,
		maxValue = 110,
		perSeconds = 3,
	}
	local RANGE = {
		stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
		scope = "RAID",
		numbers = { 5, 5 },
		health = 5,
		radius = 30,
		minutes = 5,
		minValue = 12,
		maxValue = 48,
		range = true,
	}
	local STRENGTH = {
		stat = "ITEM_MOD_STRENGTH_SHORT",
		scope = "RAID",
		numbers = { 5, 5 },
		health = 5,
		radius = 30,
		minutes = 5,
		minValue = 53,
		maxValue = 61,
	}
	local FIXED = {
		stat = "RESISTANCE2_NAME",
		scope = "RAID",
		numbers = { 5, 5, 60 },
		health = 5,
		radius = 30,
		minutes = 5,
		value = 60,
	}
	local WINDFURY = {
		stat = "ITEM_MOD_MELEE_ATTACK_POWER_SHORT",
		scope = "RAID",
		numbers = { 5, 5, 20, 1 },
		health = 5,
		radius = 30,
		minutes = 5,
		minValue = 246,
		maxValue = 320,
		procChance = 20,
		extraAttacks = 1,
	}

	it("resolves a bounded totem when both radius and value are 30", function()
		local text = "Summons a Stoneskin Totem with 5 health within 30 yards, reducing damage by 30. Lasts 5 min."
		assert.are.same(Totem("totemPhysicalDamage", "-30 physical damage", "Party"), Replace(text, nil, BOUNDED))
	end)

	it("resolves a bounded totem with 40 yd and 30 damage because 40 exceeds maxValue (36)", function()
		local text = "Summons a Stoneskin Totem with 5 health within 40 yards, reducing damage by 30. Lasts 5 min."
		assert.are.same(Totem("totemPhysicalDamage", "-30 physical damage", "Party", 40), Replace(text, nil, BOUNDED))
	end)

	it("keeps an unbounded totem's original text when radius and tick value could be swapped ({30, 40})", function()
		-- No maxValue, so both (30 yd, 40 heal) and (40 yd, 30 heal) are valid
		local text = "Summons a Healing Stream Totem with 5 health for 5 min within 30 yards for 40 every 2 seconds."
		assert.is_nil(Replace(text, nil, UNBOUNDED_HP5))
	end)

	it("resolves an unbounded totem when radius and tick value are both 40 ({40, 40})", function()
		local text = "Summons a Healing Stream Totem with 5 health for 5 min within 40 yards for 40 every 2 seconds."
		assert.are.same(Totem("totemHp5", "+100 HP5", "Party", 40), Replace(text, nil, UNBOUNDED_HP5))
	end)

	it("keeps a range totem's original text when radius and damage bounds are ambiguous or count is wrong", function()
		-- minValue=12, maxValue=48: {30, 40, 20} has two valid assignments: (30 yd, 20-40) and (40 yd, 20-30)
		local ambiguous = "Summons a Flametongue Totem with 5 health within 30 yards, 20 to 40 damage. Lasts 5 min."
		assert.is_nil(Replace(ambiguous, nil, RANGE))
		-- Two remaining numbers instead of three
		local tooFew = "Summons a Flametongue Totem with 5 health within 30 yards, 20 damage. Lasts 5 min."
		assert.is_nil(Replace(tooFew, nil, RANGE))
		-- Four remaining numbers instead of three
		local tooMany =
			"Summons a Flametongue Totem with 5 health within 30 yards, 12 to 43 plus 10 damage. Lasts 5 min."
		assert.is_nil(Replace(tooMany, nil, RANGE))
	end)

	it("resolves a range totem when radius equals one endpoint and no other valid radius exists", function()
		-- minValue=12, maxValue=48: {30, 30, 48} only yields (30 yd, 30-48)
		local text = "Summons a Flametongue Totem with 5 health within 30 yards, 30 to 48 damage. Lasts 5 min."
		assert.are.same(Totem("totemFireDamage", "+30-48 fire damage", "Raid"), Replace(text, nil, RANGE))
	end)

	it("keeps the text when a fixed number is missing", function()
		local wrongDuration = "Summons a Strength of Earth Totem with 5 health within 30 yards by 53. Lasts 2 min."
		local missingHealth = "Summons a Strength of Earth Totem within 30 yards by 53. Lasts 5 min."
		assert.is_nil(Replace(wrongDuration, nil, STRENGTH))
		assert.is_nil(Replace(missingHealth, nil, STRENGTH))
	end)

	it("keeps Windfury's text when the fixed 20% proc chance or 1 extra attack is missing or changed", function()
		local missingChance =
			"Summons a Windfury Totem with 5 health within 30 yards. Grants 1 extra attack with 246 AP. Lasts 5 min."
		local changedChance = "Summons a Windfury Totem with 5 health within 30 yards. 25% chance for 1 extra attack "
			.. "with 246 AP. Lasts 5 min."
		local missingAttacks = "Summons a Windfury Totem with 5 health within 30 yards. 20% chance for extra attack "
			.. "with 246 AP. Lasts 5 min."
		local changedAttacks = "Summons a Windfury Totem with 5 health within 30 yards. 20% chance for 2 extra attacks "
			.. "with 246 AP. Lasts 5 min."
		assert.is_nil(Replace(missingChance, nil, WINDFURY))
		assert.is_nil(Replace(changedChance, nil, WINDFURY))
		assert.is_nil(Replace(missingAttacks, nil, WINDFURY))
		assert.is_nil(Replace(changedAttacks, nil, WINDFURY))
	end)

	it("keeps a periodic totem's text when the tick period is missing or changed", function()
		local missingPeriod2 = "Summons a Healing Stream Totem with 5 health for 5 min within 30 yards for 11 health."
		local changedPeriod2 =
			"Summons a Healing Stream Totem with 5 health for 5 min within 30 yards for 11 every 4 seconds."
		local missingPeriod3 = "Summons a Mana Tide Totem with 5 health for 12 sec within 30 yards for 88 mana."
		local changedPeriod3 =
			"Summons a Mana Tide Totem with 5 health for 12 sec within 30 yards for 88 every 4 seconds."
		assert.is_nil(Replace(missingPeriod2, nil, UNBOUNDED_HP5))
		assert.is_nil(Replace(changedPeriod2, nil, UNBOUNDED_HP5))
		assert.is_nil(Replace(missingPeriod3, nil, MANA_TIDE))
		assert.is_nil(Replace(changedPeriod3, nil, MANA_TIDE))
	end)

	it("keeps the text when the stat value is out of bounds or number count is wrong", function()
		local tooLow = "Summons a Strength of Earth Totem with 5 health within 30 yards by 52. Lasts 5 min."
		local tooHigh = "Summons a Strength of Earth Totem with 5 health within 30 yards by 62. Lasts 5 min."
		local extraNumber = "Summons a Strength of Earth Totem with 5 health within 30 yards by 53 and 10. Lasts 5 min."
		local missingValue = "Summons a Strength of Earth Totem with 5 health within 30 yards. Lasts 5 min."
		assert.is_nil(Replace(tooLow, nil, STRENGTH))
		assert.is_nil(Replace(tooHigh, nil, STRENGTH))
		assert.is_nil(Replace(extraNumber, nil, STRENGTH))
		assert.is_nil(Replace(missingValue, nil, STRENGTH))
	end)

	it("keeps the text when the radius isn't base, base+10 or base+20", function()
		local radius25 = "Summons a Strength of Earth Totem with 5 health within 25 yards by 53. Lasts 5 min."
		local radius60 = "Summons a Strength of Earth Totem with 5 health within 60 yards by 53. Lasts 5 min."
		local fixedRadius25 = "Summons a Fire Resistance Totem with 5 health for 5 min within 25 yards by 60."
		local fixedRadius60 = "Summons a Fire Resistance Totem with 5 health for 5 min within 60 yards by 60."
		local fixedExtra = "Summons a Fire Resistance Totem with 5 health for 5 min within 30 yards by 60 and 10."
		assert.is_nil(Replace(radius25, nil, STRENGTH))
		assert.is_nil(Replace(radius60, nil, STRENGTH))
		assert.is_nil(Replace(fixedRadius25, nil, FIXED))
		assert.is_nil(Replace(fixedRadius60, nil, FIXED))
		assert.is_nil(Replace(fixedExtra, nil, FIXED))
	end)

	it("keeps the text when an entry has a stat no rule knows", function()
		local custom = {
			stat = "ITEM_MOD_SPIRIT_SHORT",
			scope = "PARTY",
			numbers = { 5, 5 },
			radius = 30,
			minutes = 5,
			value = 10,
		}
		assert.is_nil(Replace("5 health, 5 min, 30 yards, 10 spirit.", nil, custom))
	end)

	it(
		"keeps offensive fire totems' text when fixed numbers are missing, count is wrong or damage is below minValue",
		function()
			local searing = {
				stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
				numbers = { 5, 30, 20 },
				health = 5,
				radius = 20,
				fixedRadius = true,
				seconds = 30,
				minValue = 9,
				range = true,
				noSign = true,
			}
			local magma = {
				stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT",
				numbers = { 5, 20, 8, 2 },
				health = 5,
				radius = 8,
				fixedRadius = true,
				seconds = 20,
				minValue = 20,
				tickSeconds = 2,
				noSign = true,
			}
			assert.is_nil(Replace("5 health, 30 sec, 25 yards, 9 to 11 damage.", nil, searing))
			assert.is_nil(Replace("5 health, 30 sec, 20 yards, 10 damage.", nil, searing))
			assert.is_nil(Replace("5 health, 30 sec, 20 yards, 9 to 11 and 12 damage.", nil, searing))
			assert.is_nil(Replace("5 health, 30 sec, 20 yards, 8 to 11 damage.", nil, searing))

			assert.is_nil(Replace("5 health, 20 sec, 10 yards, 20 damage every 2 sec.", nil, magma))
			assert.is_nil(Replace("5 health, 20 sec, 8 yards, 20 damage every 3 sec.", nil, magma))
			assert.is_nil(Replace("5 health, 20 sec, 8 yards, 20 and 30 damage every 2 sec.", nil, magma))
			assert.is_nil(Replace("5 health, 20 sec, 8 yards, 19 damage every 2 sec.", nil, magma))
		end
	)
end)

describe("totem data", function()
	it("describes all 56 Shaman buff and offensive fire totem spells, so losing one shows up", function()
		local expected = {
			3599,
			5394,
			5675,
			6363,
			6364,
			6365,
			6375,
			6377,
			8071,
			8075,
			8154,
			8155,
			8160,
			8161,
			8181,
			8184,
			8190,
			8227,
			8249,
			8512,
			8835,
			10406,
			10407,
			10408,
			10437,
			10438,
			10442,
			10462,
			10463,
			10478,
			10479,
			10495,
			10496,
			10497,
			10526,
			10537,
			10538,
			10585,
			10586,
			10587,
			10595,
			10600,
			10601,
			10613,
			10614,
			10627,
			15107,
			15111,
			15112,
			16190,
			16387,
			17354,
			17359,
			25359,
			25361,
			1325256,
		}
		local spells = {}
		for spellID in pairs(ns.TOTEMS) do
			table.insert(spells, spellID)
		end
		table.sort(spells)
		assert.are.equal(56, #spells)
		assert.are.same(expected, spells)
	end)

	it("leaves out utility totems", function()
		-- Earthbind, Stoneclaw, Sentry, Tremor, Poison/Disease Cleansing, Grounding, Decoy
		for _, spellID in ipairs({ 2484, 5730, 6495, 8143, 8166, 8170, 8177, 425874 }) do
			assert.is_nil(ns.TOTEMS[spellID])
		end
	end)

	it("renders every totem whose text shows its numbers, in kinds of the totems tab", function()
		local totemGroups, kinds = {}, {}
		for _, group in ipairs(ns.COLOR_GROUPS) do
			if group.tab == "totems" then
				totemGroups[group.key] = true
			end
		end
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if totemGroups[kind.group] then
				kinds[kind.key] = true
			end
		end
		for spellID, entry in pairs(ns.TOTEMS) do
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
			local lines = ns.GetTotemReplacement(table.concat(numbers, " "), entry)
			assert.are.same({ spellID, true }, { spellID, lines ~= nil })
			assert.are.same({ spellID, lines[1].kind, true }, { spellID, lines[1].kind, kinds[lines[1].kind] })
			for _, line in ipairs(lines) do
				assert.are.same(
					{ spellID, line.kind, true },
					{ spellID, line.kind, line.kind == nil or kinds[line.kind] }
				)
			end
		end
	end)
end)

describe("totem lines in each language", function()
	local function LoadLocalization(locale)
		local wow = fakes.NewWoW({ locale = locale })
		local loaded = helpers.LoadAddon("StatsTrimmer", {
			"Util.lua",
			"Config.lua",
			"Locales.lua",
			"TotemData.lua",
			"Rules.lua",
			"TotemRules.lua",
			"Localization.lua",
		}, wow.env)
		loaded.db = loaded.LoadSettings(nil)
		return loaded, wow
	end

	local function Localized(loaded, spellID, text, language)
		local lines = loaded.GetTotemReplacement(text, loaded.TOTEMS[spellID])
		local texts = {}
		for _, line in ipairs(loaded.InLanguage(lines, language)) do
			table.insert(texts, line.text)
		end
		return texts
	end

	local STR_TEXT = "5 health, 30 yards, 53 strength, 5 min."
	local SKIN_TEXT = "5 health, 30 yards, 30 physical damage, 5 min."
	local STREAM_TEXT = "5 health, 5 min, 30 yards, 11 every 2 seconds."
	local TIDE_TEXT = "5 health, 12 sec, 30 yards, 290 every 3 seconds."
	local WF_TEXT = "5 health, 30 yards, 20% chance, 1 extra attack, 246 melee attack power, 5 min."
	local FT_TEXT = "5 health, 30 yards, 17 to 55 Fire damage, 5 min."
	local SEARING_TEXT = "5 health, 55 sec, 20 yards, 40 to 54 Fire damage."
	local MAGMA_TEXT = "5 health, 20 sec, 8 yards, 73 Fire damage every 2 seconds."

	it("translates totem lines into esES (client and explicit)", function()
		local loaded = LoadLocalization("esES")
		assert.are.same(
			{ "+53 fuerza", "5 p. de salud", "Banda", "30 m", "5 min" },
			Localized(loaded, 25361, STR_TEXT, "CLIENT")
		)
		assert.are.same(
			{ "+53 fuerza", "5 p. de salud", "Banda", "30 m", "5 min" },
			Localized(loaded, 25361, STR_TEXT, "esES")
		)
		assert.are.same(
			{ "-30 daño físico", "5 p. de salud", "Grupo", "30 m", "5 min" },
			Localized(loaded, 10408, SKIN_TEXT, "esES")
		)
		assert.are.same(
			{ "+27.5 HP5", "5 p. de salud", "Grupo", "30 m", "5 min" },
			Localized(loaded, 10463, STREAM_TEXT, "esES")
		)
		assert.are.same(
			{ "+483.3 MP5", "5 p. de salud", "Grupo", "30 m", "12 s" },
			Localized(loaded, 1325256, TIDE_TEXT, "esES")
		)
		assert.are.same({
			"20%: +1 ataques extra",
			"+246 poder de ataque cuerpo a cuerpo",
			"5 p. de salud",
			"Banda",
			"30 m",
			"5 min",
		}, Localized(loaded, 10614, WF_TEXT, "esES"))
		assert.are.same(
			{ "+17-55 daño de fuego", "5 p. de salud", "Banda", "30 m", "5 min" },
			Localized(loaded, 16387, FT_TEXT, "esES")
		)
		assert.are.same(
			{ "40-54 daño de fuego", "5 p. de salud", "20 m", "55 s" },
			Localized(loaded, 10438, SEARING_TEXT, "esES")
		)
		assert.are.same(
			{ "73 daño de fuego (2 s)", "5 p. de salud", "8 m", "20 s" },
			Localized(loaded, 10587, MAGMA_TEXT, "esES")
		)
	end)

	it("translates totem lines into enUS", function()
		local loaded = LoadLocalization("esES")
		assert.are.same(
			{ "+53 strength", "5 health", "Raid", "30 yd", "5 min" },
			Localized(loaded, 25361, STR_TEXT, "enUS")
		)
		assert.are.same({
			"20%: +1 extra attacks",
			"+246 melee attack power",
			"5 health",
			"Raid",
			"30 yd",
			"5 min",
		}, Localized(loaded, 10614, WF_TEXT, "enUS"))
		assert.are.same(
			{ "40-54 fire damage", "5 health", "20 yd", "55 sec" },
			Localized(loaded, 10438, SEARING_TEXT, "enUS")
		)
		assert.are.same(
			{ "73 fire damage (2 sec)", "5 health", "8 yd", "20 sec" },
			Localized(loaded, 10587, MAGMA_TEXT, "enUS")
		)
	end)

	it("translates totem lines into deDE, keeping Blizzard's capitals", function()
		local loaded = LoadLocalization("esES")
		assert.are.same(
			{ "+53 Stärke", "5 Gesundheit", "Schlachtzug", "30 m", "5 Min." },
			Localized(loaded, 25361, STR_TEXT, "deDE")
		)
		assert.are.same(
			{ "-30 Körperlicher Schaden", "5 Gesundheit", "Gruppe", "30 m", "5 Min." },
			Localized(loaded, 10408, SKIN_TEXT, "deDE")
		)
		assert.are.same({
			"20%: +1 Zusatzangriffe",
			"+246 Nahkampfangriffskraft",
			"5 Gesundheit",
			"Schlachtzug",
			"30 m",
			"5 Min.",
		}, Localized(loaded, 10614, WF_TEXT, "deDE"))
		assert.are.same(
			{ "73 Feuerschaden (2 Sek.)", "5 Gesundheit", "8 m", "20 Sek." },
			Localized(loaded, 10587, MAGMA_TEXT, "deDE")
		)
	end)

	it("translates totem lines into frFR, stripping SPELL_RANGE's trailing dot", function()
		local loaded = LoadLocalization("esES")
		-- frFR SPELL_RANGE is "portée de %s m." -> trailing dot stripped; HP_TEMPLATE is "%d points de vie"
		assert.are.same(
			{ "+53 force", "5 points de vie", "Raid", "30 m", "5 min" },
			Localized(loaded, 25361, STR_TEXT, "frFR")
		)
		assert.are.same({
			"20%: +1 attaques suppl.",
			"+246 puissance d'attaque en mêlée",
			"5 points de vie",
			"Raid",
			"30 m",
			"5 min",
		}, Localized(loaded, 10614, WF_TEXT, "frFR"))
	end)

	it("translates totem lines into ruRU using the client's own strings", function()
		local loaded = LoadLocalization("ruRU")
		-- ruRU SPELL_RANGE is "Радиус действия: %s м." -> trailing dot stripped; HP_TEMPLATE is "Здоровье: %d"
		assert.are.same(
			{ "+53 к силе", "здоровье: 5", "Рейд", "30 м", "5 мин" },
			Localized(loaded, 25361, STR_TEXT, "CLIENT")
		)
		assert.are.same(
			{ "-30 физический урон", "здоровье: 5", "Группа", "30 м", "5 мин" },
			Localized(loaded, 10408, SKIN_TEXT, "CLIENT")
		)
		assert.are.same({
			"20%: +1 дополнит. атаки",
			"+246 к силе атаки в ближнем бою",
			"здоровье: 5",
			"Рейд",
			"30 м",
			"5 мин",
		}, Localized(loaded, 10614, WF_TEXT, "CLIENT"))
	end)

	describe("per-line English fallback when a locale string is missing", function()
		local function LocalizedWithout(language, key, spellID, text)
			local loaded = LoadLocalization("esES")
			loaded.LOCALE_STRINGS[language][key] = nil
			return Localized(loaded, spellID, text, language)
		end

		it("falls back for HP_TEMPLATE", function()
			assert.are.same(
				{ "+53 fuerza", "5 health", "Banda", "30 m", "5 min" },
				LocalizedWithout("esES", "HP_TEMPLATE", 25361, STR_TEXT)
			)
		end)

		it("falls back for SPELL_RANGE", function()
			assert.are.same(
				{ "+53 fuerza", "5 p. de salud", "Banda", "30 yd", "5 min" },
				LocalizedWithout("esES", "SPELL_RANGE", 25361, STR_TEXT)
			)
		end)

		it("falls back for RAID", function()
			assert.are.same(
				{ "+53 fuerza", "5 p. de salud", "Raid", "30 m", "5 min" },
				LocalizedWithout("esES", "RAID", 25361, STR_TEXT)
			)
		end)

		it("falls back for INT_SPELL_DURATION_MIN", function()
			assert.are.same(
				{ "+53 Stärke", "5 Gesundheit", "Schlachtzug", "30 m", "5 min" },
				LocalizedWithout("deDE", "INT_SPELL_DURATION_MIN", 25361, STR_TEXT)
			)
		end)

		it("falls back for INT_SPELL_DURATION_SEC", function()
			assert.are.same(
				{ "+483.3 MP5", "5 p. de salud", "Grupo", "30 m", "12 sec" },
				LocalizedWithout("esES", "INT_SPELL_DURATION_SEC", 1325256, TIDE_TEXT)
			)
		end)

		it("falls back for EXTRA_ATTACKS", function()
			assert.are.same({
				"20%: +1 extra attacks",
				"+246 poder de ataque cuerpo a cuerpo",
				"5 p. de salud",
				"Banda",
				"30 m",
				"5 min",
			}, LocalizedWithout("esES", "EXTRA_ATTACKS", 10614, WF_TEXT))
		end)
	end)
end)
