-- scripts/update-locales.ps1 on spec/fixtures/locales, a few rows of Forever's tables in each language (build
-- 1.60.1.70425, and 1.60.1.70338 for itIT). scripts/test-generators.ps1 runs it, then this spec reads what it
-- wrote. The expected texts are Blizzard's, written out here.
local dir = assert(os.getenv("STATS_TRIMMER_GENERATED"), "run scripts/test-generators.ps1")
local ns = {}
assert(loadfile(dir .. "/Locales.lua"))("StatsTrimmer", ns)
local client = assert(loadfile(dir .. "/ClientStrings-ruRU.lua"))()

-- One string in every bundled language
local function InEveryLanguage(name)
	local texts = {}
	for locale, strings in pairs(ns.LOCALE_STRINGS) do
		texts[locale] = strings[name]
	end
	return texts
end

describe("update-locales.ps1", function()
	it("bundles the languages with the Latin alphabet, in menu order", function()
		assert.are.same({ "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "ptBR" }, ns.LOCALES)
	end)

	it("names the experience from kills with the bonus buff's words, without its number", function()
		assert.are.same({
			enUS = "Experience gained from kills",
			deDE = "Durch Siege erhaltene Erfahrung",
			esES = "Experiencia obtenida al matar enemigos",
			esMX = "La experiencia que ganas por eliminar enemigos",
			frFR = "Expérience gagnée en tuant des adversaires",
			-- Forever's Italian description isn't translated
			itIT = "Experience gained from kills",
			ptBR = "Experiência obtida com abates",
		}, InEveryLanguage("KILL_EXPERIENCE"))
	end)

	it("says that Rumsey Rum gets you drunk with its description's words after its last number", function()
		assert.are.same({
			enUS = "and gets you drunk to boot!",
			deDE = "und macht Euch ziemlich betrunken!",
			esES = "¡y por si fuera poco, te emborracha!",
			esMX = "y te emborracha hasta la médula!",
			frFR = "et vous rend complètement saoul !",
			itIT = "e infonde ubriachezza molesta!",
			-- Without the comma after the duration
			ptBR = "além de embebedar você.",
		}, InEveryLanguage("DRUNK"))
	end)

	it("bundles KILL_EXPERIENCE and DRUNK for non-Latin clients in CLIENT_LOCALE_STRINGS only", function()
		assert.are.same({
			ruRU = {
				KILL_EXPERIENCE = "опыта, получаемого за убийство противников",
				DRUNK = "и жуткое опьянение!",
			},
			koKR = {
				KILL_EXPERIENCE = "적을 처치하고 획득하는 경험치",
				DRUNK = "술에 취하게 만듭니다.",
			},
			zhCN = {
				KILL_EXPERIENCE = "击杀获得的经验值",
				DRUNK = "并使你酩酊大醉！",
			},
			zhTW = {
				KILL_EXPERIENCE = "擊殺獲得的經驗值",
				DRUNK = "並使你酩酊大醉！",
			},
		}, ns.CLIENT_LOCALE_STRINGS)
		for _, locale in ipairs({ "ruRU", "koKR", "zhCN", "zhTW" }) do
			assert.is_nil(ns.LOCALE_STRINGS[locale])
		end
	end)

	it("names the misc tab with Blizzard's Miscellaneous", function()
		assert.are.same({
			enUS = "Miscellaneous",
			deDE = "Verschiedenes",
			esES = "Miscelánea",
			esMX = "Miscelánea",
			frFR = "Divers",
			itIT = "Varie",
			ptBR = "Diversos",
		}, InEveryLanguage("MISCELLANEOUS"))
	end)

	it("names the totems tab and totem tooltip words from GlobalStrings", function()
		assert.are.same({
			enUS = "Totems",
			deDE = "Totems",
			esES = "Tótems",
			esMX = "Tótems",
			frFR = "Totems",
			itIT = "Totem",
			ptBR = "Totens",
		}, InEveryLanguage("UNIT_NAME_FRIENDLY_TOTEMS"))
		assert.are.same({
			"Party",
			"Raid",
			"%s yd range",
			"%d Health",
			"Fire Resistance",
			"Ranged Damage",
			"Extra Attacks",
		}, {
			ns.LOCALE_STRINGS.enUS.PARTY,
			ns.LOCALE_STRINGS.enUS.RAID,
			ns.LOCALE_STRINGS.enUS.SPELL_RANGE,
			ns.LOCALE_STRINGS.enUS.HP_TEMPLATE,
			ns.LOCALE_STRINGS.enUS.RESISTANCE2_NAME,
			ns.LOCALE_STRINGS.enUS.RANGED_DAMAGE_TOOLTIP,
			ns.LOCALE_STRINGS.enUS.EXTRA_ATTACKS,
		})
		assert.are.same({
			"Grupo",
			"Banda",
			"Alcance de %s m",
			"%d p. de salud",
			"%d p. de salud",
			"Resistencia a Fuego",
			"Daño a distancia",
			"Ataques extra",
		}, {
			ns.LOCALE_STRINGS.esES.PARTY,
			ns.LOCALE_STRINGS.esES.RAID,
			ns.LOCALE_STRINGS.esES.SPELL_RANGE,
			ns.LOCALE_STRINGS.esES.HP_TEMPLATE,
			ns.LOCALE_STRINGS.esMX.HP_TEMPLATE,
			ns.LOCALE_STRINGS.esES.RESISTANCE2_NAME,
			ns.LOCALE_STRINGS.esES.RANGED_DAMAGE_TOOLTIP,
			ns.LOCALE_STRINGS.esES.EXTRA_ATTACKS,
		})
	end)

	it("names the Well Fed buff with its spell's name", function()
		assert.are.same({
			enUS = "Well Fed",
			deDE = "Satt",
			esES = "Bien alimentado",
			esMX = "Bien alimentado",
			frFR = "Bien nourri",
			itIT = "Ben Nutrito",
			ptBR = "Bem Alimentado",
		}, InEveryLanguage("WELL_FED"))
	end)

	it("bundles the four totem element names from GlobalStrings", function()
		assert.are.same({
			"Earth Totem",
			"Fire Totem",
			"Water Totem",
			"Air Totem",
		}, {
			ns.LOCALE_STRINGS.enUS.BINDING_NAME_MULTICASTACTIONBUTTON1,
			ns.LOCALE_STRINGS.enUS.BINDING_NAME_MULTICASTACTIONBUTTON2,
			ns.LOCALE_STRINGS.enUS.BINDING_NAME_MULTICASTACTIONBUTTON3,
			ns.LOCALE_STRINGS.enUS.BINDING_NAME_MULTICASTACTIONBUTTON4,
		})
		assert.are.same({
			"Tótem de Tierra",
			"Tótem de Fuego",
			"Tótem de Agua",
			"Tótem de Aire",
		}, {
			ns.LOCALE_STRINGS.esES.BINDING_NAME_MULTICASTACTIONBUTTON1,
			ns.LOCALE_STRINGS.esES.BINDING_NAME_MULTICASTACTIONBUTTON2,
			ns.LOCALE_STRINGS.esES.BINDING_NAME_MULTICASTACTIONBUTTON3,
			ns.LOCALE_STRINGS.esES.BINDING_NAME_MULTICASTACTIONBUTTON4,
		})
		assert.are.equal("Тотем земли", client.strings.BINDING_NAME_MULTICASTACTIONBUTTON1)
		assert.are.equal("Strength of Earth Totem", ns.LOCALE_STRINGS.enUS.TOTEM_STRENGTH)
		assert.are.equal("Tótem Fuerza de la tierra", ns.LOCALE_STRINGS.esES.TOTEM_STRENGTH)
		assert.are.equal("Searing Totem", ns.LOCALE_STRINGS.enUS.TOTEM_SEARING)
		assert.are.equal("Tótem abrasador", ns.LOCALE_STRINGS.esES.TOTEM_SEARING)
		assert.are.equal("Magma Totem", ns.LOCALE_STRINGS.enUS.TOTEM_MAGMA)
		assert.are.equal("Tótem de magma", ns.LOCALE_STRINGS.esES.TOTEM_MAGMA)
		assert.is_nil(ns.LOCALE_STRINGS.itIT.TOTEM_AGILITY)
		assert.are.equal("Тотем силы земли", client.spellNames[8075])
		assert.are.equal("Опаляющий тотем", client.spellNames[3599])
		assert.are.equal("Тотем магмы", client.spellNames[8190])
	end)

	it("bundles stat names and the window's strings, not the client's others", function()
		assert.are.same({ "Stamina", "Hit", "Reset" }, {
			ns.LOCALE_STRINGS.enUS.ITEM_MOD_STAMINA_SHORT,
			ns.LOCALE_STRINGS.enUS.ITEM_MOD_HIT_RATING_SHORT,
			ns.LOCALE_STRINGS.enUS.RESET,
		})
		assert.are.equal("Colori", ns.LOCALE_STRINGS.itIT.COLORS)
		assert.is_nil(ns.LOCALE_STRINGS.enUS.ITEM_SPELL_TRIGGER_ONEQUIP)
		assert.is_nil(ns.LOCALE_STRINGS.enUS.SECONDS_ABBR)
	end)

	it("bundles the classes' male names, with none for Italian, which Forever has no names for", function()
		assert.are.same({
			WARRIOR = "Guerrero",
			PALADIN = "Paladín",
			PRIEST = "Sacerdote",
			SHAMAN = "Chamán",
			DRUID = "Druida",
			ROGUE = "Pícaro",
			MAGE = "Mago",
			WARLOCK = "Brujo",
			HUNTER = "Cazador",
		}, ns.LOCALE_CLASS_NAMES.esES)
		assert.is_nil(ns.LOCALE_CLASS_NAMES.itIT)
	end)

	describe("for the fake ruRU client", function()
		it("writes the strings the client recognizes lines with, and the language names", function()
			local strings = client.strings
			assert.are.equal("Если на персонаже:", strings.ITEM_SPELL_TRIGGER_ONEQUIP)
			assert.are.equal("Использование:", strings.ITEM_SPELL_TRIGGER_ONUSE)
			assert.are.equal("(Восстановление: %s)", strings.ITEM_COOLDOWN_TOTAL)
			assert.are.equal("%d с.", strings.SECONDS_ABBR)
			assert.are.equal("Русский", strings.LFG_LIST_LANGUAGE_RURU)
			assert.are.equal("Урон от заклинаний", strings.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT)
			assert.are.equal("Тотемы", strings.UNIT_NAME_FRIENDLY_TOTEMS)
			assert.are.equal("Группа", strings.PARTY)
			assert.are.equal("Рейд", strings.RAID)
			assert.are.equal("Радиус действия: %s м.", strings.SPELL_RANGE)
			assert.are.equal("Здоровье: %d", strings.HP_TEMPLATE)
			assert.are.equal("Сопротивление огню", strings.RESISTANCE2_NAME)
			assert.are.equal("Урон от атаки дальнего боя", strings.RANGED_DAMAGE_TOOLTIP)
			assert.are.equal("Дополнит. атаки", strings.EXTRA_ATTACKS)
			-- The client has no such text of its own
			assert.is_nil(client.strings.KILL_EXPERIENCE)
		end)

		it("writes the class names, the creature types and the Well Fed buff's name", function()
			assert.are.equal("Маг", client.classNames.MAGE)
			assert.are.same({ "Животное", "Нежить", "Механизм" }, {
				client.creatureTypes[1],
				client.creatureTypes[6],
				client.creatureTypes[9],
			})
			assert.are.equal("Сытость", client.wellFed)
		end)
	end)
end)
