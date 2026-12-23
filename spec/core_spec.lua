-- Core.lua: startup once the client has loaded the saved settings
local helpers = require("spec.helpers")
local fakes = require("spec.fakes")

describe("ADDON_LOADED", function()
	local wow, ns

	before_each(function()
		wow = fakes.NewWoW()
		ns = helpers.LoadAddon("StatsTrimmer", helpers.TocFiles("StatsTrimmer"), wow.env)
	end)

	it("ignores other addons", function()
		fakes.FireEvent(wow, "ADDON_LOADED", "Questie")
		assert.is_nil(ns.db)
		assert.are.equal(0, #wow.categories)
	end)

	it("starts with the defaults on a first run", function()
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")
		assert.are.equal("CTRL", ns.db.originalTextKey)
		assert.are.equal(ns.db.characters["Hero - PvP"], ns.charDb)
		assert.are.same({ r = 0, g = 1, b = 0 }, ns.charDb.colors.spellDamage)
	end)

	it("keeps the saved settings in the table the client saves and seeds per-character settings", function()
		wow.env.StatsTrimmerDB = { originalTextKey = "ALT", colors = { frostDamage = { r = 0.2, g = 0.6, b = 1 } } }
		local saved = wow.env.StatsTrimmerDB
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")
		assert.are.equal(saved, ns.db)
		assert.are.equal(saved, wow.env.StatsTrimmerDB)
		assert.are.equal(saved.characters["Hero - PvP"], ns.charDb)
		assert.are.equal("ALT", ns.db.originalTextKey)
		assert.are.same({ r = 0.2, g = 0.6, b = 1 }, ns.charDb.colors.frostDamage)
		assert.are.same({ r = 0, g = 1, b = 0 }, ns.charDb.colors.spellDamage)
	end)

	it("places the minimap button, applies its saved visibility and adds the Options entry", function()
		wow.env.StatsTrimmerDB = { minimap = { show = false } }
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")
		assert.are.equal(1, #wow.env.StatsTrimmerMinimapButton.points)
		assert.is_false(wow.env.StatsTrimmerMinimapButton:IsShown())
		assert.are.equal(1, #wow.categories)
	end)

	it("only starts once, and unregisters PLAYER_LOGIN once character settings load", function()
		wow.realmName = nil
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")
		fakes.FireEvent(wow, "ADDON_LOADED", "StatsTrimmer")
		assert.are.equal(1, #wow.categories)
		assert.is_nil(ns.charDb)

		wow.realmName = "PvP"
		fakes.FireEvent(wow, "PLAYER_LOGIN")
		local firstChar = ns.charDb
		assert.are.equal(ns.db.characters["Hero - PvP"], firstChar)

		-- A second PLAYER_LOGIN does nothing because the event was unregistered
		wow.playerName = "Other"
		fakes.FireEvent(wow, "PLAYER_LOGIN")
		assert.are.equal(firstChar, ns.charDb)
		assert.is_nil(ns.db.characters["Other - PvP"])
	end)
end)
