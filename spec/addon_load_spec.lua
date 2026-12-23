-- The whole addon as the client loads it. Loading every .toc file here also makes the coverage report
-- account for all of them.
local helpers = require("spec.helpers")
local fakes = require("spec.fakes")

-- Spongy Morel and Flask of the Titans on the esES client, from their spells' esES descriptions
local MOREL_LINE = "Usar: Restaura 530 p. de salud durante 24 s. Debes permanecer sentado mientras comes."
local TITANS_LINE = "Usar: Aumenta la salud máxima 1200 p. durante 2 h. Solo puedes beneficiarte del efecto de un "
	.. "frasco cada vez. Este efecto persiste en la muerte."

describe("Stats Trimmer load order", function()
	local files = helpers.TocFiles("StatsTrimmer")

	it("loads pure helpers before the rules that use them and startup last", function()
		local position = {}
		for index, file in ipairs(files) do
			position[file] = index
		end
		assert.is_true(position["Util.lua"] < position["Rules.lua"])
		assert.is_true(position["Util.lua"] < position["ConsumableRules.lua"])
		assert.is_true(position["Util.lua"] < position["TotemRules.lua"])
		assert.is_true(position["Rules.lua"] < position["ConsumableRules.lua"])
		assert.is_true(position["Config.lua"] < position["FoodData.lua"])
		assert.is_true(position["Config.lua"] < position["AlchemyData.lua"])
		assert.is_true(position["Config.lua"] < position["MiscData.lua"])
		assert.is_true(position["Config.lua"] < position["TotemData.lua"])
		assert.is_true(position["Config.lua"] < position["Core.lua"])
		assert.are.equal("Core.lua", files[#files])
	end)

	it("loads every .toc file against the WoW API and starts on ADDON_LOADED", function()
		local wow = fakes.NewWoW({ playerName = "Cheese Smuggler", realmName = "PvP" })
		local ns = helpers.StartStatsTrimmer(wow)
		assert.is_not_nil(ns.db)
		assert.is_not_nil(ns.charDb)
		assert.are.equal(ns.charDb, ns.db.characters["Cheese Smuggler - PvP"])
		assert.are.equal(3, #wow.preCalls)
		assert.is_not_nil(ns.FOODS[435])
		assert.is_not_nil(ns.ALCHEMY[17626])
		assert.is_not_nil(ns.MISC[12174])
		assert.is_not_nil(ns.TOTEMS[8075])
		assert.is_not_nil(wow.env.StatsTrimmerMinimapButton)
		assert.are.equal(1, #wow.categories)
	end)

	it("waits for PLAYER_LOGIN when the character name or realm isn't ready on ADDON_LOADED", function()
		local wow = fakes.NewWoW({ playerName = "Cheese Smuggler", realmName = false })
		wow.env.StatsTrimmerDB = {
			characters = {
				["Cheese Smuggler - PvP"] = {
					colors = { health = { r = 1, g = 0.5, b = 0 } },
				},
			},
		}
		local ns = helpers.StartStatsTrimmer(wow)
		assert.is_not_nil(ns.db)
		assert.is_nil(ns.charDb)
		-- Opening options before character settings are ready does nothing
		ns.ShowOptions()
		assert.is_nil(wow.env.StatsTrimmerOptionsFrame)

		-- A tooltip shown before PLAYER_LOGIN compacts in the fallback color, then refreshes once PLAYER_LOGIN fires
		local onUse = wow.env.Enum.TooltipDataLineType.ItemSpellTriggerOnUse
		fakes.ShowItem(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
			lines = { { leftText = MOREL_LINE, leftColor = fakes.Color(0, 1, 0), type = onUse, spellID = 435 } },
		})
		assert.are.same({ text = "+530 salud (24 s)", r = 0, g = 1, b = 0 }, wow.env.GameTooltip.lines[1])

		wow.realmName = "PvP"
		fakes.FireEvent(wow, "PLAYER_LOGIN")
		assert.are.equal(ns.db.characters["Cheese Smuggler - PvP"], ns.charDb)
		assert.are.same({ text = "+530 salud (24 s)", r = 1, g = 0.5, b = 0 }, wow.env.GameTooltip.lines[1])
		ns.ShowOptions()
		assert.is_true(wow.env.StatsTrimmerOptionsFrame:IsShown())
	end)

	it("falls back to character name alone on PLAYER_LOGIN if the realm is still empty", function()
		local wow = fakes.NewWoW({ playerName = "Solo", realmName = "" })
		local ns = helpers.StartStatsTrimmer(wow)
		assert.is_nil(ns.charDb)
		fakes.FireEvent(wow, "PLAYER_LOGIN")
		assert.are.equal(ns.db.characters["Solo"], ns.charDb)
	end)

	it("leaves charDb nil on PLAYER_LOGIN if the player name is still unavailable", function()
		local wow = fakes.NewWoW({ playerName = false, realmName = false })
		local ns = helpers.StartStatsTrimmer(wow)
		assert.is_nil(ns.charDb)
		fakes.FireEvent(wow, "PLAYER_LOGIN")
		assert.is_nil(ns.charDb)
	end)

	it(
		"keeps colors, splitSpellPower and disabledTabs separate per character while sharing account settings",
		function()
			local sharedDB = {
				language = "enUS",
				originalTextKey = "ALT",
				collapsedSections = { attack = true },
				minimap = { angle = 90 },
			}

			local druidWow = fakes.NewWoW({ playerName = "Moonkin", realmName = "PvP" })
			druidWow.env.StatsTrimmerDB = sharedDB
			local druidNs = helpers.StartStatsTrimmer(druidWow)
			druidNs.charDb.colors.spellPower = { r = 1, g = 0.49, b = 0.04 }
			druidNs.charDb.splitSpellPower = true
			druidNs.charDb.disabledTabs.totems = true

			local mageWow = fakes.NewWoW({ playerName = "Frosty", realmName = "PvP" })
			mageWow.env.StatsTrimmerDB = sharedDB
			local mageNs = helpers.StartStatsTrimmer(mageWow)
			mageNs.charDb.colors.spellPower = { r = 0.25, g = 0.78, b = 0.92 }

			assert.are.equal("enUS", mageNs.db.language)
			assert.are.equal("ALT", mageNs.db.originalTextKey)
			assert.are.same({ attack = true }, mageNs.db.collapsedSections)
			assert.are.equal(90, mageNs.db.minimap.angle)
			assert.are.same({ r = 1, g = 0.49, b = 0.04 }, sharedDB.characters["Moonkin - PvP"].colors.spellPower)
			assert.are.same({ r = 0.25, g = 0.78, b = 0.92 }, sharedDB.characters["Frosty - PvP"].colors.spellPower)
			assert.is_true(sharedDB.characters["Moonkin - PvP"].splitSpellPower)
			assert.is_false(sharedDB.characters["Frosty - PvP"].splitSpellPower)
			assert.are.same({ totems = true }, sharedDB.characters["Moonkin - PvP"].disabledTabs)
			assert.are.same({}, sharedDB.characters["Frosty - PvP"].disabledTabs)
		end
	)

	it("works without Locales.lua, which /reload doesn't load right after an update", function()
		local wow = fakes.NewWoW()
		local withoutLocales = {}
		for _, file in ipairs(files) do
			if file ~= "Locales.lua" then
				table.insert(withoutLocales, file)
			end
		end
		local ns = helpers.LoadAddon("StatsTrimmer", withoutLocales, wow.env)
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")

		-- The esES client names spell damage vs beasts wrongly, so this line needs the English names
		wow.items["item:vsbeasts"] = { ITEM_MOD_SPELL_DAMAGE_VS_BEAST_SHORT = 15 }
		local tooltip = fakes.ItemTooltip(wow, { hyperlink = "item:vsbeasts" })
		local text = "Equipar: Aumenta hasta 15 p. el daño infligido a bestias con hechizos y efectos mágicos."
		wow.preCalls[1].handler(tooltip, { leftText = text, leftColor = fakes.Color(0, 1, 0) })
		assert.are.equal("+15 spell damage vs beasts", tooltip.lines[1].text)

		ns.ShowOptions()
		assert.is_true(wow.env.StatsTrimmerOptionsFrame:IsShown())
	end)

	-- Shows Spongy Morel's and Flask of the Titans' Use lines in GameTooltip; returns the texts it shows
	local function ShowConsumables(wow)
		local onUse = wow.env.Enum.TooltipDataLineType.ItemSpellTriggerOnUse
		fakes.ShowItem(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
			lines = {
				{ leftText = MOREL_LINE, type = onUse, spellID = 435 },
				{ leftText = TITANS_LINE, type = onUse, spellID = 17626 },
			},
		})
		return { wow.env.GameTooltip.lines[1].text, wow.env.GameTooltip.lines[2].text }
	end

	-- The .toc files but these
	local function FilesBut(left)
		local kept = {}
		for _, file in ipairs(files) do
			if not left[file] then
				table.insert(kept, file)
			end
		end
		return kept
	end

	it("works without the consumable files, which /reload doesn't load right after the update adding them", function()
		local wow = fakes.NewWoW()
		local without = { ["FoodData.lua"] = true, ["AlchemyData.lua"] = true, ["ConsumableRules.lua"] = true }
		local ns = helpers.LoadAddon("StatsTrimmer", FilesBut(without), wow.env)
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")

		assert.are.same({ MOREL_LINE, TITANS_LINE }, ShowConsumables(wow))
		ns.ShowOptions()
		assert.are.equal("+530 salud (24 s)", wow.env.StatsTrimmerFoodPreviewTooltip.lines[2].text)
		assert.are.equal("+1200 salud (2 h)", wow.env.StatsTrimmerAlchemyPreviewTooltip.lines[10].text)
	end)

	it("works with 0.5.1's files after a /reload: FoodData.lua, but not the rules FoodRules.lua became", function()
		local wow = fakes.NewWoW()
		local ns = helpers.LoadAddon(
			"StatsTrimmer",
			FilesBut({ ["AlchemyData.lua"] = true, ["ConsumableRules.lua"] = true }),
			wow.env
		)
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")

		assert.is_not_nil(ns.FOODS[435])
		assert.are.same({ MOREL_LINE, TITANS_LINE }, ShowConsumables(wow))
	end)

	it("works without MiscData.lua, which /reload doesn't load right after the update adding it", function()
		local wow = fakes.NewWoW()
		local ns = helpers.LoadAddon("StatsTrimmer", FilesBut({ ["MiscData.lua"] = true }), wow.env)
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")

		-- Scroll of Agility IV's line keeps its text; food's and alchemy's are compact
		local scroll = "Usar: Aumenta la agilidad en 17 p. durante 30 min."
		local onUse = wow.env.Enum.TooltipDataLineType.ItemSpellTriggerOnUse
		fakes.ShowItem(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
			lines = { { leftText = scroll, type = onUse, spellID = 12174 } },
		})
		assert.are.equal(scroll, wow.env.GameTooltip.lines[1].text)
		assert.are.same({ "+530 salud (24 s)", "+1200 salud (2 h)" }, ShowConsumables(wow))
		ns.ShowOptions()
		assert.is_true(wow.env.StatsTrimmerOptionsFrame:IsShown())
	end)

	it("works without TotemData.lua and TotemRules.lua, which /reload doesn't load right after adding them", function()
		local wow = fakes.NewWoW()
		local without = { ["TotemData.lua"] = true, ["TotemRules.lua"] = true }
		local ns = helpers.LoadAddon("StatsTrimmer", FilesBut(without), wow.env)
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")

		local totemText = "Invoca un Tótem Fuerza de la tierra con 5 p. de salud. Aumenta 7 p. la fuerza en un "
			.. "radio de 30 m. Dura 5 min."
		fakes.ShowSpell(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
			id = 8075,
			lines = { { leftText = totemText, type = wow.env.Enum.TooltipDataLineType.SpellDescription } },
		})
		assert.are.equal(totemText, wow.env.GameTooltip.lines[1].text)
		ns.ShowOptions()
		assert.are.equal("+53 fuerza", wow.env.StatsTrimmerTotemPreviewTooltip1.lines[2].text)
	end)
end)
