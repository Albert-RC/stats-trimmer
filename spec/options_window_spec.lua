-- OptionsWindow.lua: opening and closing, the tabs, live color editing with preview, resets, the dropdowns, the
-- spell power checkbox and the client's own texts. The fake client is esES unless a test says otherwise.
local helpers = require("spec.helpers")
local fakes = require("spec.fakes")

local GREEN = { r = 0, g = 1, b = 0 }
local GOLD = { r = 1, g = 0.82, b = 0 }

describe("Settings window", function()
	local wow, ns

	local function KindIndex(key)
		for index, kind in ipairs(ns.COLOR_KINDS) do
			if kind.key == key then
				return index
			end
		end
	end

	-- Swatches and Reset buttons are created in COLOR_KINDS order
	local function Swatch(key)
		return fakes.FindFrames(wow, { template = "ColorSwatchTemplate" })[KindIndex(key)]
	end

	local function ResetButton(key)
		return fakes.FindFrames(wow, { template = "UIPanelButtonTemplate", text = "Reiniciar" })[KindIndex(key)]
	end

	-- The tab of a kind's section
	local function KindTab(kind)
		for _, group in ipairs(ns.COLOR_GROUPS) do
			if group.key == kind.group then
				return group.tab
			end
		end
	end

	-- The 11 per-totem preview tooltips, in Earth, Fire, Water, Air order
	local function TotemTooltip(index)
		return wow.env["StatsTrimmerTotemPreviewTooltip" .. index]
	end

	-- The 4 element headers inside the totems preview scroll child (Earth, Fire, Water, Air)
	local function PreviewAccordionHeader(title)
		local container = TotemTooltip(1):GetParent()
		for _, header in
			ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate", parent = container }))
		do
			if header.Name.text == title then
				return header
			end
		end
	end

	-- The color of a kind's sample line in the preview: one line per kind, in its tab's tooltip, after the item's
	-- three lines, or the food's, the potion's or the consumable's name, or line 2 of each totem's card (and line 4
	-- of Stoneskin / Strength of Earth for totemParty / totemRaid, after the 5 salud line)
	local function PreviewColor(key)
		if key == "totemParty" then
			local line = TotemTooltip(2).lines[4]
			return { r = line.r, g = line.g, b = line.b }
		elseif key == "totemRaid" then
			local line = TotemTooltip(1).lines[4]
			return { r = line.r, g = line.g, b = line.b }
		end
		local tooltips = {
			combat = wow.env.StatsTrimmerPreviewTooltip,
			food = wow.env.StatsTrimmerFoodPreviewTooltip,
			alchemy = wow.env.StatsTrimmerAlchemyPreviewTooltip,
			misc = wow.env.StatsTrimmerMiscPreviewTooltip,
		}
		local indexes = { combat = 3, food = 1, alchemy = 1, misc = 1, totems = 0 }
		for _, kind in ipairs(ns.COLOR_KINDS) do
			local tab = KindTab(kind)
			if tab ~= "totems" or kind.sample then
				indexes[tab] = indexes[tab] + 1
			end
			if kind.key == key then
				local line = tab == "totems" and TotemTooltip(indexes.totems).lines[2]
					or tooltips[tab].lines[indexes[tab]]
				return { r = line.r, g = line.g, b = line.b }
			end
		end
	end

	local function TooltipTexts(tooltip)
		local texts = {}
		for _, line in ipairs(tooltip.lines) do
			table.insert(texts, line.text)
		end
		return texts
	end

	local function PreviewTexts()
		return TooltipTexts(wow.env.StatsTrimmerPreviewTooltip)
	end

	local function FoodPreviewTexts()
		return TooltipTexts(wow.env.StatsTrimmerFoodPreviewTooltip)
	end

	local function AlchemyPreviewTexts()
		return TooltipTexts(wow.env.StatsTrimmerAlchemyPreviewTooltip)
	end

	local function MiscPreviewTexts()
		return TooltipTexts(wow.env.StatsTrimmerMiscPreviewTooltip)
	end

	local function TotemCardTexts(index)
		return TooltipTexts(TotemTooltip(index))
	end

	-- Shows Bastón nudoso de nigromancia, with its combined spell power line, in GameTooltip
	local function ShowStaff()
		wow.items["item:staff"] = { ITEM_MOD_SPELL_POWER_SHORT = 26 }
		fakes.ShowItem(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
			hyperlink = "item:staff",
			lines = {
				{
					leftText = "Equipar: Aumenta hasta 26 p. el daño infligido y la sanación realizada con hechizos y "
						.. "efectos mágicos.",
				},
			},
		})
	end

	local function HasText(text)
		return fakes.FindFrames(wow, { text = text })[1] ~= nil
	end

	-- A tab under the window, by its title
	local function Tab(title)
		return fakes.FindFrames(wow, { template = "PanelTabButtonTemplate", text = title })[1]
	end

	-- The checkboxes above the panels, in creation order: the shown tab's, then the spell power split
	local function CompactCheckbox()
		return fakes.FindFrames(wow, { template = "UICheckButtonTemplate" })[1]
	end

	local function SplitCheckbox()
		return fakes.FindFrames(wow, { template = "UICheckButtonTemplate" })[2]
	end

	-- Clicks the second tab, food and drink, whatever the language
	local function ShowFoodTab()
		fakes.Fire(wow.env.StatsTrimmerOptionsFrame.Tabs[2], "OnClick", "LeftButton")
	end

	-- Clicks the third tab, alchemy, whatever the language
	local function ShowAlchemyTab()
		fakes.Fire(wow.env.StatsTrimmerOptionsFrame.Tabs[3], "OnClick", "LeftButton")
	end

	-- Clicks the fourth tab, misc, whatever the language
	local function ShowMiscTab()
		fakes.Fire(wow.env.StatsTrimmerOptionsFrame.Tabs[4], "OnClick", "LeftButton")
	end

	-- Clicks the fifth tab, totems, whatever the language
	local function ShowTotemsTab()
		fakes.Fire(wow.env.StatsTrimmerOptionsFrame.Tabs[5], "OnClick", "LeftButton")
	end

	-- Whether a kind's row is shown: rows sit in their section's body
	local function RowShown(key)
		return Swatch(key):GetParent():IsShown()
	end

	-- The latest radio menu offering a value: menus are built again when the language changes
	local function LatestMenu(value)
		for index = #wow.radioMenus, 1, -1 do
			for _, option in ipairs(wow.radioMenus[index].options) do
				if option[2] == value then
					return wow.radioMenus[index]
				end
			end
		end
	end

	local function KeyMenu()
		return LatestMenu("CTRL")
	end

	local function LanguageMenu()
		return LatestMenu("CLIENT")
	end

	before_each(function()
		wow = fakes.NewWoW()
		wow.env.StatsTrimmerDB = { colors = { frostDamage = { r = 0.2, g = 0.6, b = 1 } } }
		ns = helpers.StartStatsTrimmer(wow)
	end)

	describe("opening and closing", function()
		it("is created once and shown", function()
			ns.ShowOptions()
			ns.ShowOptions()
			assert.are.equal(1, #fakes.FindFrames(wow, { template = "PortraitFrameTemplate" }))
			assert.is_true(wow.env.StatsTrimmerOptionsFrame:IsShown())
		end)

		it("closes with Escape", function()
			ns.ShowOptions()
			assert.are.same({ "StatsTrimmerOptionsFrame" }, wow.env.UISpecialFrames)
		end)

		it("toggles", function()
			ns.ToggleOptions()
			assert.is_true(wow.env.StatsTrimmerOptionsFrame:IsShown())
			ns.ToggleOptions()
			assert.is_false(wow.env.StatsTrimmerOptionsFrame:IsShown())
		end)

		it("closes with its close button, hiding the preview, with the open and close sounds", function()
			ns.ShowOptions()
			ShowTotemsTab()
			assert.is_true(PreviewAccordionHeader("Tótem de Tierra"):IsShown())
			assert.is_true(TotemTooltip(1):IsShown())
			fakes.Fire(wow.env.StatsTrimmerOptionsFrame.CloseButton, "OnClick")
			assert.is_false(wow.env.StatsTrimmerOptionsFrame:IsShown())
			assert.is_false(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			assert.is_false(wow.env.StatsTrimmerFoodPreviewTooltip:IsShown())
			for _, title in ipairs({ "Tótem de Tierra", "Tótem de Fuego", "Tótem de Agua", "Tótem de Aire" }) do
				assert.is_false(PreviewAccordionHeader(title):IsShown())
			end
			for index = 1, 11 do
				assert.is_false(TotemTooltip(index):IsShown())
			end
			assert.are.same({
				wow.env.SOUNDKIT.IG_CHARACTER_INFO_OPEN,
				wow.env.SOUNDKIT.IG_CHARACTER_INFO_TAB,
				wow.env.SOUNDKIT.IG_CHARACTER_INFO_CLOSE,
			}, wow.sounds)
		end)
	end)

	describe("when opened", function()
		before_each(function()
			ns.ShowOptions()
		end)

		it("shows the saved colors in the swatches", function()
			assert.are.same({ r = 0.2, g = 0.6, b = 1 }, Swatch("frostDamage").color)
			assert.are.same(GREEN, Swatch("spellDamage").color)
		end)

		it("previews every line kind in its color, in a sample item, food, potion, consumable or totem card", function()
			assert.are.equal("Sample Item", wow.env.StatsTrimmerPreviewTooltip.lines[1].text)
			assert.are.equal("Sample Food", wow.env.StatsTrimmerFoodPreviewTooltip.lines[1].text)
			assert.are.equal("Sample Potion", wow.env.StatsTrimmerAlchemyPreviewTooltip.lines[1].text)
			assert.are.equal("Sample Consumable", wow.env.StatsTrimmerMiscPreviewTooltip.lines[1].text)
			assert.are.equal("Tótem Fuerza de la tierra", TotemTooltip(1).lines[1].text)
			for _, kind in ipairs(ns.COLOR_KINDS) do
				assert.are.same(ns.db.colors[kind.key], PreviewColor(kind.key))
			end
		end)

		it("shows the food tab's lines in a sample food, where the sample item was", function()
			ShowFoodTab()
			assert.are.same({
				"Sample Food",
				"+530 salud (24 s)",
				"+803 maná (24 s)",
				"+5% experiencia obtenida al matar enemigos",
				"+6 aguante (bien alimentado, 15 min)",
				"+6 intelecto (bien alimentado, 15 min)",
				"+6 fuerza (bien alimentado, 15 min)",
				"+6 agilidad (bien alimentado, 15 min)",
				"+6 espíritu (bien alimentado, 15 min)",
				"+150 armadura (bien alimentado, 15 min)",
			}, FoodPreviewTexts())
			local item, food = wow.env.StatsTrimmerPreviewTooltip, wow.env.StatsTrimmerFoodPreviewTooltip
			assert.is_true(food.points[1][2] == item.points[1][2])
			assert.are.same({ "TOPLEFT", "TOPLEFT", 12, -34 }, { food.points[1][1], unpack(food.points[1], 3) })
			assert.are.same({ "TOPLEFT", "TOPLEFT", 12, -34 }, { item.points[1][1], unpack(item.points[1], 3) })
			assert.are.equal("+12 daño de las sombras", PreviewTexts()[#PreviewTexts()])
		end)

		it("shows the alchemy tab's lines in a sample potion, with how long each lasts in Blizzard's words", function()
			ShowAlchemyTab()
			assert.are.same({
				"Sample Potion",
				"+25 fuerza (1 h)",
				"+25 agilidad (1 h)",
				"+18 aguante (1 h)",
				"+25 intelecto (1 h)",
				"+18 espíritu (30 min)",
				"+40 poder de ataque (30 s)",
				"+180 poder de ataque contra bestias (5 min)",
				"+2% golpe crítico (30 min)",
				"+1200 salud (2 h)",
				"+450 armadura (1 h)",
				"+25 resistencia a hechizos (2 h)",
				"+12 HP5 (1 h)",
				"+2000 maná (2 h)",
				"+150 daño con hechizos (2 h)",
				"+40 sanación con hechizos (30 min)",
				"+105 daño con hechizos contra elementales (5 min)",
				"+12 MP5 (1 h)",
				"+10 daño de fuego (30 min)",
				"+15 daño de escarcha (30 min)",
				"+40 daño sagrado (30 min)",
				"+40 daño de naturaleza (30 min)",
				"+40 daño de las sombras (30 min)",
			}, AlchemyPreviewTexts())
			local item, alchemy = wow.env.StatsTrimmerPreviewTooltip, wow.env.StatsTrimmerAlchemyPreviewTooltip
			assert.is_true(alchemy.points[1][2] == item.points[1][2])
			assert.is_true(alchemy:IsShown())
			assert.is_false(item:IsShown())
		end)

		it("shows the misc tab's lines in a sample consumable, Rumsey Rum's saying it gets you drunk", function()
			ShowMiscTab()
			assert.are.same({
				"Sample Consumable",
				"+25 fuerza (60 min)",
				"+17 agilidad (30 min)",
				"+15 aguante (15 min) ¡y por si fuera poco, te emborracha!",
				"+16 intelecto (30 min)",
				"+15 espíritu (30 min)",
				"+240 armadura (30 min)",
			}, MiscPreviewTexts())
			local item, misc = wow.env.StatsTrimmerPreviewTooltip, wow.env.StatsTrimmerMiscPreviewTooltip
			assert.is_true(misc.points[1][2] == item.points[1][2])
			assert.is_true(misc:IsShown())
			assert.is_false(item:IsShown())
			LanguageMenu().setSelected("enUS")
			assert.are.equal("+15 stamina (15 min) and gets you drunk to boot!", MiscPreviewTexts()[4])
		end)

		it("shows a per-element accordion in the totems preview with each totem as its own card", function()
			ShowTotemsTab()
			assert.are.same(
				{ "Tótem Fuerza de la tierra", "+53 fuerza", "5 p. de salud", "Banda", "30 m", "5 min" },
				TotemCardTexts(1)
			)
			assert.are.same(
				{ "Tótem piel de piedra", "-30 daño físico", "5 p. de salud", "Grupo", "30 m", "5 min" },
				TotemCardTexts(2)
			)
			assert.are.same({
				"Tótem de resistencia a la Escarcha",
				"+60 resistencia a la escarcha",
				"5 p. de salud",
				"Banda",
				"30 m",
				"5 min",
			}, TotemCardTexts(3))
			assert.are.same(
				{ "Tótem lengua de Fuego", "+17-55 daño de fuego", "5 p. de salud", "Banda", "30 m", "5 min" },
				TotemCardTexts(4)
			)
			assert.are.same({
				"Tótem de Resistencia al Fuego",
				"+60 resistencia a fuego",
				"5 p. de salud",
				"Banda",
				"30 m",
				"5 min",
			}, TotemCardTexts(5))
			assert.are.same(
				{ "Tótem Corriente de sanación", "+27.5 HP5", "5 p. de salud", "Grupo", "30 m", "5 min" },
				TotemCardTexts(6)
			)
			assert.are.same(
				{ "Tótem Fuente de maná", "+25 MP5", "5 p. de salud", "Grupo", "30 m", "5 min" },
				TotemCardTexts(7)
			)
			assert.are.same(
				{ "Tótem gracia del aire", "+89 agilidad", "5 p. de salud", "Banda", "30 m", "5 min" },
				TotemCardTexts(8)
			)
			assert.are.same({
				"Tótem de resistencia a la naturaleza",
				"+60 resistencia a naturaleza",
				"5 p. de salud",
				"Banda",
				"30 m",
				"5 min",
			}, TotemCardTexts(9))
			assert.are.same(
				{ "Tótem muro de viento", "-64 daño a distancia", "5 p. de salud", "Grupo", "30 m", "5 min" },
				TotemCardTexts(10)
			)
			assert.are.same({
				"Tótem Viento Furioso",
				"20%: +1 ataques extra",
				"+246 poder de ataque cuerpo a cuerpo",
				"5 p. de salud",
				"Banda",
				"30 m",
				"5 min",
			}, TotemCardTexts(11))

			-- Earth starts expanded (2 separate cards, 1 per row); Fire, Water and Air start collapsed
			assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			assert.is_true(PreviewAccordionHeader("Tótem de Fuego").collapsed)
			assert.is_true(PreviewAccordionHeader("Tótem de Agua").collapsed)
			assert.is_true(PreviewAccordionHeader("Tótem de Aire").collapsed)
			assert.is_true(TotemTooltip(1):IsShown() and TotemTooltip(2):IsShown())
			for index = 3, 11 do
				assert.is_false(TotemTooltip(index):IsShown())
			end
			assert.are.equal(0, TotemTooltip(1).points[1][4])
			assert.are.equal(0, TotemTooltip(2).points[1][4])
			assert.is_true(TotemTooltip(2).points[1][5] <= TotemTooltip(1).points[1][5] - TotemTooltip(1):GetHeight())

			-- Clicking Air expands Air (4 separate cards, 1 per row) while keeping Earth open, without affecting Colors
			local scrollChild = TotemTooltip(1):GetParent()
			local heightOneOpen = scrollChild:GetHeight()
			fakes.Fire(PreviewAccordionHeader("Tótem de Aire"), "OnClick", "LeftButton")
			assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			assert.is_false(PreviewAccordionHeader("Tótem de Aire").collapsed)
			assert.is_true(TotemTooltip(1):IsShown() and TotemTooltip(2):IsShown())
			for index = 8, 11 do
				assert.is_true(TotemTooltip(index):IsShown())
				assert.are.equal(0, TotemTooltip(index).points[1][4])
			end
			assert.is_true(scrollChild:GetHeight() > heightOneOpen)
			assert.is_true(RowShown("totemStrength") and RowShown("totemWindfury"))
			assert.are.same({}, ns.db.collapsedSections)

			-- Clicking an expanded header collapses only that group
			fakes.Fire(PreviewAccordionHeader("Tótem de Tierra"), "OnClick", "LeftButton")
			assert.is_true(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			assert.is_false(PreviewAccordionHeader("Tótem de Aire").collapsed)
			assert.is_false(TotemTooltip(1):IsShown())
			assert.is_true(TotemTooltip(8):IsShown())

			-- Picking a totem's color swatch opens its element in the preview without closing other open elements
			fakes.Fire(Swatch("totemFireDamage"), "OnClick")
			assert.is_false(PreviewAccordionHeader("Tótem de Fuego").collapsed)
			assert.is_false(PreviewAccordionHeader("Tótem de Aire").collapsed)
			assert.is_true(TotemTooltip(3):IsShown() and TotemTooltip(4):IsShown() and TotemTooltip(8):IsShown())
			wow.env.ColorPickerFrame:Hide()

			-- Picking totemRaid or totemParty opens Earth (which has both a Raid and a Party card) and updates live
			assert.is_true(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			fakes.Fire(Swatch("totemRaid"), "OnClick")
			assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			assert.is_true(TotemTooltip(1):IsShown() and TotemTooltip(2):IsShown())
			wow.colorPicker.rgb = { 0.1, 0.8, 0.9 }
			wow.colorPicker.info.swatchFunc()
			local cyan = { r = 0.1, g = 0.8, b = 0.9 }
			assert.are.same(cyan, PreviewColor("totemRaid"))
			assert.are.same(GOLD, PreviewColor("totemStrength"))
			local windfuryScope = TotemTooltip(11).lines[5]
			assert.are.same(cyan, { r = windfuryScope.r, g = windfuryScope.g, b = windfuryScope.b })
			wow.env.ColorPickerFrame:Hide()

			fakes.Fire(PreviewAccordionHeader("Tótem de Tierra"), "OnClick", "LeftButton")
			assert.is_true(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			fakes.Fire(Swatch("totemParty"), "OnClick")
			assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
			wow.colorPicker.rgb = { 0.9, 0.3, 0.7 }
			wow.colorPicker.info.swatchFunc()
			local pink = { r = 0.9, g = 0.3, b = 0.7 }
			assert.are.same(pink, PreviewColor("totemParty"))
			assert.are.same(GOLD, PreviewColor("totemPhysicalDamage"))
			local streamScope = TotemTooltip(6).lines[4]
			assert.are.same(pink, { r = streamScope.r, g = streamScope.g, b = streamScope.b })
			wow.env.ColorPickerFrame:Hide()

			-- Changing a totem stat's color only colors its benefit line; scope stays totemRaid/totemParty and health/range/duration stay gold
			fakes.Fire(Swatch("totemAgility"), "OnClick")
			wow.colorPicker.rgb = { 0.8, 0.1, 0.8 }
			wow.colorPicker.info.swatchFunc()
			local magenta = { r = 0.8, g = 0.1, b = 0.8 }
			local graceLines = TotemTooltip(8).lines
			assert.are.same(magenta, { r = graceLines[2].r, g = graceLines[2].g, b = graceLines[2].b })
			assert.are.same(GOLD, { r = graceLines[3].r, g = graceLines[3].g, b = graceLines[3].b })
			assert.are.same(cyan, { r = graceLines[4].r, g = graceLines[4].g, b = graceLines[4].b })
			assert.are.same(GOLD, { r = graceLines[5].r, g = graceLines[5].g, b = graceLines[5].b })
			assert.are.same(GOLD, { r = graceLines[6].r, g = graceLines[6].g, b = graceLines[6].b })
			wow.env.ColorPickerFrame:Hide()

			-- Language changes translate both accordion headers and individual totem cards
			LanguageMenu().setSelected("enUS")
			assert.is_not_nil(PreviewAccordionHeader("Earth Totem"))
			assert.is_not_nil(PreviewAccordionHeader("Air Totem"))
			assert.are.same(
				{ "Strength of Earth Totem", "+53 strength", "5 health", "Raid", "30 yd", "5 min" },
				TotemCardTexts(1)
			)
			assert.are.same(
				{ "Flametongue Totem", "+17-55 fire damage", "5 health", "Raid", "30 yd", "5 min" },
				TotemCardTexts(4)
			)
			assert.are.same({
				"Windfury Totem",
				"20%: +1 extra attacks",
				"+246 melee attack power",
				"5 health",
				"Raid",
				"30 yd",
				"5 min",
			}, TotemCardTexts(11))

			LanguageMenu().setSelected("deDE")
			assert.is_not_nil(PreviewAccordionHeader("Erdtotem"))
			assert.are.same(
				{ "Totem der Erdstärke", "+53 Stärke", "5 Gesundheit", "Schlachtzug", "30 m", "5 Min." },
				TotemCardTexts(1)
			)
			assert.are.same({
				"Totem des Windzorns",
				"20%: +1 Zusatzangriffe",
				"+246 Nahkampfangriffskraft",
				"5 Gesundheit",
				"Schlachtzug",
				"30 m",
				"5 Min.",
			}, TotemCardTexts(11))

			-- Italian falls back to English for totems absent from Forever's Italian DB
			LanguageMenu().setSelected("itIT")
			assert.are.equal("Grace of Air Totem", TotemCardTexts(8)[1])
		end)

		it("writes an hour in the singular and more in the plural, in English", function()
			LanguageMenu().setSelected("enUS")
			ShowAlchemyTab()
			local texts = AlchemyPreviewTexts()
			assert.are.equal("+25 strength (1 hour)", texts[2])
			assert.are.equal("+1200 health (2 hrs)", texts[10])
		end)
	end)

	describe("tabs", function()
		before_each(function()
			ns.ShowOptions()
		end)

		it("are combat, food and drink, alchemy, misc and totems, under the window, with Blizzard's names", function()
			local tabs = wow.env.StatsTrimmerOptionsFrame.Tabs
			assert.are.same(
				{ "Combate", "Comida y bebida", "Alquimia", "Miscelánea", "Tótems" },
				{ tabs[1].text, tabs[2].text, tabs[3].text, tabs[4].text, tabs[5].text }
			)
			assert.are.equal(5, wow.env.StatsTrimmerOptionsFrame.numTabs)
			local point, relativeTo, relativePoint, x, y = unpack(tabs[1].points[1])
			assert.is_true(relativeTo == wow.env.StatsTrimmerOptionsFrame)
			assert.are.same({ "TOPLEFT", "BOTTOMLEFT", 11, 2 }, { point, relativePoint, x, y })
			assert.are.equal("StatsTrimmerOptionsFrameTab2", tabs[2]:GetName())
			assert.are.equal("StatsTrimmerOptionsFrameTab5", tabs[5]:GetName())
		end)

		it("open on combat: its sections, the sample item and the spell power checkbox", function()
			assert.is_true(Tab("Combate").selected)
			assert.is_true(RowShown("frostDamage"))
			assert.is_false(RowShown("health"))
			assert.is_true(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			assert.is_false(wow.env.StatsTrimmerFoodPreviewTooltip:IsShown())
			assert.is_true(SplitCheckbox():IsShown())
		end)

		it("show food and drink's rows and the sample food, without the checkbox, with a click", function()
			ShowFoodTab()
			assert.is_true(Tab("Comida y bebida").selected)
			assert.is_false(Tab("Combate").selected)
			assert.is_false(RowShown("frostDamage"))
			assert.is_true(RowShown("health"))
			assert.is_false(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			assert.is_true(wow.env.StatsTrimmerFoodPreviewTooltip:IsShown())
			assert.is_false(SplitCheckbox():IsShown())
			assert.are.equal(wow.env.SOUNDKIT.IG_CHARACTER_INFO_TAB, wow.sounds[#wow.sounds])
		end)

		it("show alchemy's sections and the sample potion, without the checkbox, with a click", function()
			ShowAlchemyTab()
			assert.is_true(Tab("Alquimia").selected)
			assert.is_false(RowShown("frostDamage"))
			assert.is_false(RowShown("health"))
			assert.is_true(RowShown("alchemyHealth"))
			assert.is_true(RowShown("alchemyFrostDamage"))
			assert.is_false(wow.env.StatsTrimmerFoodPreviewTooltip:IsShown())
			assert.is_true(wow.env.StatsTrimmerAlchemyPreviewTooltip:IsShown())
			assert.is_false(SplitCheckbox():IsShown())
		end)

		it("show misc's rows and the sample consumable, without the checkbox, with a click", function()
			ShowMiscTab()
			assert.is_true(Tab("Miscelánea").selected)
			assert.is_false(RowShown("alchemyStrength"))
			assert.is_true(RowShown("miscStrength"))
			assert.is_true(RowShown("miscArmor"))
			assert.is_false(wow.env.StatsTrimmerAlchemyPreviewTooltip:IsShown())
			assert.is_true(wow.env.StatsTrimmerMiscPreviewTooltip:IsShown())
			assert.is_false(SplitCheckbox():IsShown())
		end)

		it("show totems' 13 flat color rows without color headers and the preview accordion, with a click", function()
			ShowTotemsTab()
			assert.is_true(Tab("Tótems").selected)
			assert.is_false(RowShown("miscStrength"))
			local body = Swatch("totemStrength"):GetParent()
			assert.is_true(body:IsShown())
			assert.are.equal(13, #fakes.FindFrames(wow, { template = "ColorSwatchTemplate", parent = body }))
			assert.is_true(RowShown("totemParty") and RowShown("totemRaid"))
			assert.is_false(wow.env.StatsTrimmerMiscPreviewTooltip:IsShown())
			assert.is_false(SplitCheckbox():IsShown())
			-- No headers in the Colors panel; 4 collapsible element headers in the Preview scroll child
			local previewContainer = TotemTooltip(1):GetParent()
			local previewHeaders = {}
			for _, header in ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate" })) do
				if header.parent == previewContainer then
					assert.is_true(header:IsShown())
					table.insert(previewHeaders, header.Name.text)
				else
					assert.is_false(header:IsShown())
				end
			end
			assert.are.same(
				{ "Tótem de Tierra", "Tótem de Fuego", "Tótem de Agua", "Tótem de Aire" },
				previewHeaders
			)
		end)

		it("keep the window's size", function()
			local window = wow.env.StatsTrimmerOptionsFrame
			local width, height = window:GetWidth(), window:GetHeight()
			ShowFoodTab()
			assert.are.same({ width, height }, { window:GetWidth(), window:GetHeight() })
			ShowAlchemyTab()
			assert.are.same({ width, height }, { window:GetWidth(), window:GetHeight() })
			ShowMiscTab()
			assert.are.same({ width, height }, { window:GetWidth(), window:GetHeight() })
			ShowTotemsTab()
			assert.are.same({ width, height }, { window:GetWidth(), window:GetHeight() })
		end)

		it("open on the tab left open", function()
			ShowFoodTab()
			wow.env.StatsTrimmerOptionsFrame:Hide()
			ns.ShowOptions()
			assert.is_true(Tab("Comida y bebida").selected)
			assert.is_true(RowShown("health"))
		end)

		it("follow the language", function()
			LanguageMenu().setSelected("enUS")
			local tabs = wow.env.StatsTrimmerOptionsFrame.Tabs
			assert.are.same(
				{ "Combat", "Food & Drink", "Alchemy", "Miscellaneous", "Totems" },
				{ tabs[1].text, tabs[2].text, tabs[3].text, tabs[4].text, tabs[5].text }
			)
			assert.are.equal(#"Food & Drink" * 6 + 20, tabs[2]:GetWidth())
		end)
	end)

	describe("editing a color", function()
		before_each(function()
			ns.ShowOptions()
			fakes.Fire(Swatch("frostDamage"), "OnClick")
		end)

		it("opens the color picker on the current color", function()
			local info = wow.colorPicker.info
			assert.are.same({ 0.2, 0.6, 1 }, { info.r, info.g, info.b })
		end)

		it("updates the setting, swatch and preview live while the picker moves", function()
			wow.colorPicker.rgb = { 1, 0, 0 }
			wow.colorPicker.info.swatchFunc()
			local red = { r = 1, g = 0, b = 0 }
			assert.are.same(red, ns.db.colors.frostDamage)
			assert.are.same(red, Swatch("frostDamage").color)
			assert.are.same(red, PreviewColor("frostDamage"))
		end)

		it(
			"still restores the color when cancelled after the window was closed, without showing the preview",
			function()
				wow.colorPicker.rgb = { 1, 0, 0 }
				wow.colorPicker.info.swatchFunc()
				wow.env.StatsTrimmerOptionsFrame:Hide()
				wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
				assert.are.same({ r = 0.2, g = 0.6, b = 1 }, ns.db.colors.frostDamage)
				assert.is_false(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			end
		)

		it("restores the previous color when cancelled", function()
			wow.colorPicker.rgb = { 1, 0, 0 }
			wow.colorPicker.info.swatchFunc()
			wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
			local previous = { r = 0.2, g = 0.6, b = 1 }
			assert.are.same(previous, ns.db.colors.frostDamage)
			assert.are.same(previous, Swatch("frostDamage").color)
			assert.are.same(previous, PreviewColor("frostDamage"))
		end)
	end)

	describe("resetting colors", function()
		before_each(function()
			ns.ShowOptions()
			ns.db.colors.spellDamage = { r = 1, g = 0, b = 0 }
		end)

		it("resets one kind to its default, leaving the others", function()
			fakes.Fire(ResetButton("frostDamage"), "OnClick")
			assert.are.same(GREEN, ns.db.colors.frostDamage)
			assert.are.same(GREEN, PreviewColor("frostDamage"))
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.db.colors.spellDamage)
		end)

		it("resets every kind of the shown tab only", function()
			ns.db.colors.health = { r = 1, g = 0, b = 0 }
			ns.db.colors.alchemyHealth = { r = 0, g = 0, b = 1 }
			ns.db.colors.totemStrength = { r = 1, g = 0, b = 1 }
			local resetShown = fakes.FindFrames(wow, { text = "Reset these colors" })[1]
			fakes.Fire(resetShown, "OnClick")
			for _, kind in ipairs(ns.COLOR_KINDS) do
				if KindTab(kind) == "combat" then
					assert.are.same(GREEN, ns.db.colors[kind.key])
				end
			end
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.db.colors.health)
			assert.are.same({ r = 0, g = 0, b = 1 }, ns.db.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.db.colors.totemStrength)

			ShowFoodTab()
			fakes.Fire(resetShown, "OnClick")
			assert.are.same(GREEN, ns.db.colors.health)
			assert.are.same({ r = 0, g = 0, b = 1 }, ns.db.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.db.colors.totemStrength)

			ShowAlchemyTab()
			fakes.Fire(resetShown, "OnClick")
			assert.are.same(GREEN, ns.db.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.db.colors.totemStrength)

			ns.db.colors.health = { r = 1, g = 0, b = 0 }
			ShowTotemsTab()
			fakes.Fire(resetShown, "OnClick")
			for _, kind in ipairs(ns.COLOR_KINDS) do
				if KindTab(kind) == "totems" then
					assert.are.same(GOLD, ns.db.colors[kind.key])
				end
			end
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.db.colors.health)
		end)
	end)

	describe("color sections", function()
		-- A section's header, by its title
		local function Section(title)
			for _, header in ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate" })) do
				if header.Name.text == title then
					return header
				end
			end
		end

		before_each(function()
			ns.ShowOptions()
		end)

		it("start expanded", function()
			for _, title in ipairs({ "Ataque", "Defensa", "Hechizos", "Daño extra" }) do
				assert.is_false(Section(title).collapsed)
				assert.is_true(Section(title):IsShown())
			end
			assert.is_true(RowShown("frostDamage"))
		end)

		it("collapse and expand with a click on their header, and remember it", function()
			fakes.Fire(Section("Hechizos"), "OnClick", "LeftButton")
			assert.is_true(Section("Hechizos").collapsed)
			assert.is_false(RowShown("spellDamage"))
			assert.is_true(RowShown("frostDamage"))
			assert.is_true(RowShown("attackPower"))
			assert.are.same({ spell = true }, ns.db.collapsedSections)

			fakes.Fire(Section("Hechizos"), "OnClick", "LeftButton")
			assert.is_false(Section("Hechizos").collapsed)
			assert.is_true(RowShown("spellDamage"))
			assert.are.same({}, ns.db.collapsedSections)
		end)

		it("leave a collapsed section's lines out of the preview", function()
			fakes.Fire(Section("Daño extra"), "OnClick", "LeftButton")
			local texts = PreviewTexts()
			assert.are.equal(3 + 7 + 6 + 8, #texts)
			assert.are.equal("+4 MP5", texts[#texts])
		end)

		it("have no header in a tab of their own, as the tab names them, and always show", function()
			ShowFoodTab()
			assert.is_false(Section("Comida y bebida"):IsShown())
			assert.is_true(RowShown("health"))
			assert.are.equal(10, #FoodPreviewTexts())
			-- Only sections of the combat tab hide when the food tab shows
			for _, title in ipairs({ "Ataque", "Defensa", "Hechizos", "Daño extra" }) do
				assert.is_false(Section(title):IsShown())
			end
		end)

		it("open collapsed when they were saved collapsed", function()
			wow = fakes.NewWoW()
			wow.env.StatsTrimmerDB = { collapsedSections = { spell = true } }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(Section("Hechizos").collapsed)
			assert.is_false(RowShown("spellDamage"))
			assert.is_false(Section("Ataque").collapsed)
		end)
	end)

	describe("class color palette", function()
		local BASE_HEIGHT = 210

		-- The palette is the color picker's only child the addon makes
		local function Palette()
			return fakes.FindFrames(wow, { parent = wow.env.ColorPickerFrame })[1]
		end

		local function PaletteSwatches()
			return fakes.FindFrames(wow, { template = "ColorSwatchTemplate", parent = Palette() })
		end

		before_each(function()
			ns.ShowOptions()
			fakes.Fire(Swatch("frostDamage"), "OnClick")
		end)

		it("shows Forever's class colors in the color picker, in the game's order", function()
			assert.is_true(Palette():IsShown())
			local colors = {}
			for _, swatch in ipairs(PaletteSwatches()) do
				table.insert(colors, swatch.color)
			end
			assert.are.same({
				{ r = 0.8, g = 0.6, b = 0.4 },
				{ r = 1, g = 0.6, b = 0.8 },
				{ r = 1, g = 1, b = 1 },
				{ r = 0, g = 0.4, b = 0.8 },
				{ r = 1, g = 0.4, b = 0 },
				{ r = 1, g = 1, b = 0.4 },
				{ r = 0.2, g = 0.8, b = 1 },
				{ r = 0.6, g = 0.6, b = 1 },
				{ r = 0.6, g = 0.8, b = 0.4 },
			}, colors)
		end)

		it("names each class in its color on hover", function()
			local mage = PaletteSwatches()[7]
			fakes.Fire(mage, "OnEnter")
			assert.is_true(wow.env.GameTooltip:IsShown())
			assert.are.same({ { text = "Mago", r = 0.2, g = 0.8, b = 1 } }, wow.env.GameTooltip.lines)
			fakes.Fire(mage, "OnLeave")
			assert.is_false(wow.env.GameTooltip:IsShown())
		end)

		it("names the classes in the chosen language, in English where Blizzard has none for it", function()
			LanguageMenu().setSelected("deDE")
			fakes.Fire(PaletteSwatches()[1], "OnEnter")
			assert.are.equal("Krieger", wow.env.GameTooltip.text)
			-- Forever's Italian data has no class names
			LanguageMenu().setSelected("itIT")
			fakes.Fire(PaletteSwatches()[1], "OnEnter")
			assert.are.equal("Warrior", wow.env.GameTooltip.text)
		end)

		it("sets the picker to the clicked class color, which updates the row live", function()
			fakes.Fire(PaletteSwatches()[7], "OnClick")
			local mage = { r = 0.2, g = 0.8, b = 1 }
			assert.are.same({ 0.2, 0.8, 1 }, wow.colorPicker.rgb)
			assert.are.same(mage, ns.db.colors.frostDamage)
			assert.are.same(mage, Swatch("frostDamage").color)
			assert.are.same(mage, PreviewColor("frostDamage"))
		end)

		it("leaves the previous color when the picker is cancelled", function()
			fakes.Fire(PaletteSwatches()[7], "OnClick")
			wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
			assert.are.same({ r = 0.2, g = 0.6, b = 1 }, ns.db.colors.frostDamage)
		end)

		it("makes the picker taller only while it shows", function()
			assert.is_true(wow.env.ColorPickerFrame:GetHeight() > BASE_HEIGHT)
			-- Another row opens the picker while it is still shown
			fakes.Fire(Swatch("spellDamage"), "OnClick")
			wow.env.ColorPickerFrame:Hide()
			assert.is_false(Palette():IsShown())
			assert.are.equal(BASE_HEIGHT, wow.env.ColorPickerFrame:GetHeight())
		end)

		it("stays while the picker only hides with UIParent (Alt+Z), still shown", function()
			fakes.Fire(wow.env.ColorPickerFrame, "OnHide")
			assert.is_true(Palette():IsShown())
			assert.is_true(wow.env.ColorPickerFrame:GetHeight() > BASE_HEIGHT)
		end)

		it("grows the picker once when another row opens it while it still shows", function()
			fakes.Fire(Swatch("spellDamage"), "OnClick")
			assert.is_true(Palette():IsShown())
			assert.are.equal(238, wow.env.ColorPickerFrame:GetHeight())
		end)

		it("isn't shown when another addon opens the picker", function()
			wow.env.ColorPickerFrame:Hide()
			wow.env.ColorPickerFrame:SetupColorPickerAndShow({ r = 1, g = 1, b = 1, swatchFunc = function() end })
			assert.is_false(Palette():IsShown())
			assert.are.equal(BASE_HEIGHT, wow.env.ColorPickerFrame:GetHeight())
		end)

		it("leaves for another addon's pick made while it shows, and comes back for the next row", function()
			-- The picker stays shown: no OnHide runs
			wow.env.ColorPickerFrame:SetupColorPickerAndShow({ r = 1, g = 1, b = 1, swatchFunc = function() end })
			assert.is_true(wow.env.ColorPickerFrame:IsShown())
			assert.is_false(Palette():IsShown())
			assert.are.equal(BASE_HEIGHT, wow.env.ColorPickerFrame:GetHeight())
			fakes.Fire(Swatch("spellDamage"), "OnClick")
			assert.is_true(Palette():IsShown())
			assert.are.equal(238, wow.env.ColorPickerFrame:GetHeight())
		end)

		it("is made once, however often the picker opens", function()
			wow.env.ColorPickerFrame:Hide()
			fakes.Fire(Swatch("spellDamage"), "OnClick")
			assert.is_true(Palette():IsShown())
			assert.are.equal(1, #fakes.FindFrames(wow, { parent = wow.env.ColorPickerFrame }))
			assert.are.equal(9, #PaletteSwatches())
		end)
	end)

	describe("size", function()
		local LANGUAGES = { "CLIENT", "enUS", "deDE", "esMX", "frFR", "itIT", "ptBR" }

		local function Window()
			return wow.env.StatsTrimmerOptionsFrame
		end

		local function ColorsPanel()
			return fakes.FindFrames(wow, { template = "InsetFrameTemplate" })[1]
		end

		-- The preview panel's width: the window's, without the colors panel, the window's sides (12 each) and
		-- the gap between the panels (8). All single preview tooltips need a margin of 12 on each side, and all
		-- 11 totem cards need to fit inside their scroll child (inset 6 left, 26 right for the scroll bar).
		local function PreviewFits()
			local room = Window():GetWidth() - ColorsPanel():GetWidth() - 2 * 12 - 8
			local item, food = wow.env.StatsTrimmerPreviewTooltip, wow.env.StatsTrimmerFoodPreviewTooltip
			local alchemy, misc = wow.env.StatsTrimmerAlchemyPreviewTooltip, wow.env.StatsTrimmerMiscPreviewTooltip
			local needed = math.max(item:GetWidth(), food:GetWidth(), alchemy:GetWidth(), misc:GetWidth()) + 2 * 12
			for index = 1, 11 do
				needed = math.max(needed, TotemTooltip(index):GetWidth() + 6 + 26)
			end
			return needed <= room
		end

		-- A row label's room: the colors panel's width without the scroll frame's inset (6) and scroll bar (26),
		-- the swatch and its gaps (32), and the Reset button with its gaps (10). Rows sit in their section's body.
		local function LabelsFit()
			local panelWidth = ColorsPanel():GetWidth()
			local bodies = {}
			for _, kind in ipairs(ns.COLOR_KINDS) do
				bodies[Swatch(kind.key):GetParent()] = true
			end
			for _, region in ipairs(wow.frames) do
				if region.frameType == "FontString" and bodies[region.parent] then
					local reset =
						fakes.FindFrames(wow, { template = "UIPanelButtonTemplate", parent = region.parent })[1]
					if region:GetUnboundedStringWidth() > panelWidth - 6 - 26 - 32 - 10 - reset:GetWidth() then
						return false
					end
				end
			end
			return true
		end

		before_each(function()
			ns.ShowOptions()
		end)

		it("fits the preview's longest line and every whole stat name, in every language", function()
			for _, language in ipairs(LANGUAGES) do
				LanguageMenu().setSelected(language)
				assert.is_true(PreviewFits())
				assert.is_true(LabelsFit())
			end
		end)

		it("grows for longer texts and narrows again when they go", function()
			local spanish = Window():GetWidth()
			-- The longest French line, "+105 dégâts des sorts contre les élémentaires (5 min)", is the sample
			-- potion's, which the window makes room for in every tab
			LanguageMenu().setSelected("frFR")
			local french = Window():GetWidth()
			assert.is_true(french > spanish)
			ShowFoodTab()
			assert.are.equal(french, Window():GetWidth())
			assert.is_true(PreviewFits())
			LanguageMenu().setSelected("CLIENT")
			assert.are.equal(spanish, Window():GetWidth())
		end)

		it("narrows when the section with the longest line collapses", function()
			-- Wider letters for the sample item's longest line, wider than every other tab's preview (the 2-column
			-- totems grid included)
			ns.LOCALE_STRINGS.frFR.ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT = "Dégâts des sorts magiques, arcaniques, "
				.. "élémentaires, sacrés et extrêmement puissants infligés contre absolument tous les morts-vivants"
			LanguageMenu().setSelected("frFR")
			local wide = Window():GetWidth()
			for _, header in ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate" })) do
				if header.Name.text == "Sorts" then
					fakes.Fire(header, "OnClick", "LeftButton")
				end
			end
			assert.is_true(Window():GetWidth() < wide)
			assert.is_true(PreviewFits())
		end)

		it("keeps its Spanish size with shorter texts: English, or sections collapsed", function()
			local width, height, colorsWidth = Window():GetWidth(), Window():GetHeight(), ColorsPanel():GetWidth()
			LanguageMenu().setSelected("enUS")
			assert.are.equal(width, Window():GetWidth())
			assert.are.equal(colorsWidth, ColorsPanel():GetWidth())
			LanguageMenu().setSelected("CLIENT")
			for _, header in ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate" })) do
				fakes.Fire(header, "OnClick", "LeftButton")
			end
			assert.are.equal(width, Window():GetWidth())
			assert.are.equal(height, Window():GetHeight())
			assert.are.equal(colorsWidth, ColorsPanel():GetWidth())
		end)

		it("measures its Spanish size on any client, and keeps the client's own texts", function()
			local spanishWidth = Window():GetWidth()
			wow = fakes.NewWoW({ locale = "enUS" })
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.are.equal(spanishWidth, Window():GetWidth())
			assert.is_true(HasText("attack power"))
			assert.are.equal("+4 attack power", PreviewTexts()[4])
			local resets = fakes.FindFrames(wow, { template = "UIPanelButtonTemplate", text = "Reset" })
			assert.are.equal(#ns.COLOR_KINDS, #resets)
		end)

		it("grows taller when the preview needs it, keeping it whole", function()
			wow = fakes.NewWoW()
			wow.textMetrics.lineHeight = 20
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			-- The preview panel is the window's height without 156 above it and 44 below; the tooltip starts 34
			-- below its top and keeps a margin of 12 below
			local room = Window():GetHeight() - 156 - 44
			assert.is_true(Window():GetHeight() > 690)
			assert.is_true(34 + wow.env.StatsTrimmerPreviewTooltip:GetHeight() + 12 <= room)
			-- And keeps that height, its Spanish one, with every section collapsed
			local height = Window():GetHeight()
			for _, header in ipairs(fakes.FindFrames(wow, { template = "ListHeaderThreeSliceTemplate" })) do
				fakes.Fire(header, "OnClick", "LeftButton")
			end
			assert.are.equal(height, Window():GetHeight())
		end)

		-- The frame and the tabs below it must both fit, and the screen clamp must cover every tab, which keeps them
		-- on screen when the window is dragged down. The fake doesn't clamp: the drag itself is checked in game.
		local function AssertWindowAndTabsFit()
			local window = Window()
			local bottomInset = select(4, window:GetClampRectInsets())
			local tabTop = window.Tabs[1].points[1][5]
			for _, tab in ipairs(window.Tabs) do
				assert.is_true(bottomInset <= tabTop - tab:GetHeight())
			end
			local scale = window:GetScale()
			assert.is_true((window:GetHeight() - bottomInset) * scale <= wow.env.UIParent:GetHeight() + 0.001)
			assert.is_true(window:GetWidth() * scale <= wow.env.UIParent:GetWidth() + 0.001)
		end

		it("scales down with its tabs on a screen too short for it", function()
			assert.are.equal(1, Window():GetScale())
			wow = fakes.NewWoW()
			-- A large UI scale
			wow.env.UIParent.height = 600
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(Window():GetHeight() > 600)
			AssertWindowAndTabsFit()
			ShowFoodTab()
			AssertWindowAndTabsFit()
		end)

		it("extends its screen clamp below the frame to cover its tabs", function()
			AssertWindowAndTabsFit()
		end)

		it("fits again when the UI scale or display size changes while open", function()
			for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
				for _, size in ipairs({ { 1365, 600 }, { 500, 768 }, { 1365, 768 } }) do
					wow.env.UIParent:SetSize(unpack(size))
					fakes.FireEvent(wow, event)
					AssertWindowAndTabsFit()
				end
				assert.are.equal(1, Window():GetScale())
			end
		end)
	end)

	describe("original text key dropdown", function()
		before_each(function()
			ns.ShowOptions()
		end)

		it("offers Ctrl, Alt and Shift in that order, with the client's key names", function()
			assert.are.same({ { "Control", "CTRL" }, { "Alt", "ALT" }, { "Mayús", "SHIFT" } }, KeyMenu().options)
		end)

		it("marks the saved key and saves a new choice", function()
			assert.is_true(KeyMenu().isSelected("CTRL"))
			assert.is_false(KeyMenu().isSelected("ALT"))
			KeyMenu().setSelected("ALT")
			assert.are.equal("ALT", ns.db.originalTextKey)
			assert.is_true(KeyMenu().isSelected("ALT"))
		end)
	end)

	describe("language dropdown", function()
		before_each(function()
			ns.ShowOptions()
		end)

		it("offers the client's language first, then the bundled ones, the client's by default", function()
			assert.are.same({
				{ "Español", "CLIENT" },
				{ "Inglés", "enUS" },
				{ "Alemán", "deDE" },
				{ "Español (México)", "esMX" },
				{ "Francés", "frFR" },
				{ "Italiano", "itIT" },
				{ "Portugués", "ptBR" },
			}, LanguageMenu().options)
			assert.is_true(LanguageMenu().isSelected("CLIENT"))
			assert.is_false(LanguageMenu().isSelected("enUS"))
		end)

		it("marks the client's entry when the client's own language is saved by name", function()
			ns.db.language = "esES"
			assert.is_true(LanguageMenu().isSelected("CLIENT"))
		end)

		it("shows Blizzard's names in the client's language by default, lowercased", function()
			local texts = PreviewTexts()
			assert.are.same({ "Sample Item", "Se liga al equiparlo", "+5 aguante" }, { texts[1], texts[2], texts[3] })
			assert.are.same({
				"+4 poder de ataque",
				"+6 poder de ataque contra bestias",
				"+12 poder de ataque a distancia",
				"+30 poder de ataque bajo forma",
				"+1% golpe",
				"+1% golpe crítico",
				"+7 habilidad con espadas",
				"+3 defensa",
				"+1% esquivar",
				"+1% parar",
				"+1% bloquear",
				"+15 valor de bloqueo",
				"+5 HP5",
				"+26 poder con hechizos",
				"+10 daño con hechizos",
				"+30 sanación con hechizos",
				"+20 daño con hechizos contra no-muertos",
				"+1% golpe (hechizo)",
				"+1% golpe crítico (hechizo)",
				"+10 perforación de hechizo",
				"+4 MP5",
				"+12 daño arcano",
				"+12 daño de fuego",
				"+32 daño de escarcha",
				"+12 daño sagrado",
				"+12 daño de naturaleza",
				"+12 daño de las sombras",
			}, { unpack(texts, 4) })
		end)

		it("shows the food's details with Blizzard's words, the Well Fed buff's name lowercased", function()
			LanguageMenu().setSelected("frFR")
			assert.are.same({
				"+530 vie (24 sec)",
				"+6 endurance (bien nourri, 15 min)",
			}, { FoodPreviewTexts()[2], FoodPreviewTexts()[5] })
		end)

		it("keeps Blizzard's capitals in German, in the preview and the color rows", function()
			LanguageMenu().setSelected("deDE")
			assert.are.same({
				"+530 Gesundheit (24 Sek.)",
				"+803 Mana (24 Sek.)",
				"+5% Durch Siege erhaltene Erfahrung",
				"+6 Ausdauer (Satt, 15 Min.)",
			}, { unpack(FoodPreviewTexts(), 2, 5) })
			assert.are.equal("+26 Zaubermacht", PreviewTexts()[3 + KindIndex("spellPower")])
			for _, label in ipairs({ "Zaubermacht", "Angriffskraft gegen …", "Gesundheit", "Ausdauer", "MP5" }) do
				assert.is_true(HasText(label))
			end
		end)

		it("switches every Blizzard text to the chosen language at once", function()
			LanguageMenu().setSelected("enUS")
			assert.are.equal("enUS", ns.db.language)
			assert.is_true(HasText("Colors"))
			assert.is_true(HasText("Preview"))
			assert.is_false(HasText("Colores"))
			local resets = fakes.FindFrames(wow, { template = "UIPanelButtonTemplate", text = "Reset" })
			assert.are.equal(#ns.COLOR_KINDS, #resets)
			assert.are.same(
				{ { "CTRL key", "CTRL" }, { "ALT key", "ALT" }, { "SHIFT key", "SHIFT" } },
				KeyMenu().options
			)
			for _, label in ipairs({
				"spell power",
				"spell damage",
				"spell healing",
				"MP5",
				"attack power vs …",
				"hit",
			}) do
				assert.is_true(HasText(label))
			end
			local texts = PreviewTexts()
			assert.are.same({ "Sample Item", "Binds when equipped", "+5 Stamina" }, { texts[1], texts[2], texts[3] })
			assert.are.same({
				"+4 attack power",
				"+6 attack power vs beasts",
				"+12 ranged attack power",
				"+30 attack power in forms",
				"+1% hit",
				"+1% critical strike",
				"+7 swords skill",
				"+3 defense",
				"+1% dodge",
				"+1% parry",
				"+1% block",
				"+15 block value",
				"+5 HP5",
				"+26 spell power",
				"+10 spell damage",
				"+30 spell healing",
				"+20 spell damage vs undead",
				"+1% hit (spell)",
				"+1% critical strike (spell)",
				"+10 spell piercing",
				"+4 MP5",
				"+12 arcane damage",
				"+12 fire damage",
				"+32 frost damage",
				"+12 holy damage",
				"+12 nature damage",
				"+12 shadow damage",
			}, { unpack(texts, 4) })
			assert.are.same({
				"Sample Food",
				"+530 health (24 sec)",
				"+803 mana (24 sec)",
				"+5% experience gained from kills",
				"+6 stamina (well fed, 15 min)",
				"+6 intellect (well fed, 15 min)",
				"+6 strength (well fed, 15 min)",
				"+6 agility (well fed, 15 min)",
				"+6 spirit (well fed, 15 min)",
				"+150 armor (well fed, 15 min)",
			}, FoodPreviewTexts())
		end)

		it("rebuilds a shown item tooltip so it switches language right away", function()
			ShowStaff()
			assert.are.same({ "+26 poder con hechizos" }, TooltipTexts(wow.env.GameTooltip))
			LanguageMenu().setSelected("deDE")
			assert.are.same({ "+26 Zaubermacht" }, TooltipTexts(wow.env.GameTooltip))
		end)

		it("offers only English besides the client's language on a client without the Latin alphabet", function()
			wow = fakes.NewWoW({ locale = "ruRU" })
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.are.same(
				{ { "Русский", "CLIENT" }, { "Английский", "enUS" } },
				LanguageMenu().options
			)
		end)

		it("marks the client's entry for a saved language the client's font can't show", function()
			-- Saved on another client
			wow = fakes.NewWoW({ locale = "ruRU" })
			wow.env.StatsTrimmerDB = { language = "deDE" }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(LanguageMenu().isSelected("CLIENT"))
			assert.are.equal("+26 к силе заклинаний", PreviewTexts()[3 + KindIndex("spellPower")])
		end)

		it("shows a client's own texts when its language isn't bundled, lowercased like the compact lines", function()
			wow = fakes.NewWoW({ locale = "ruRU" })
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(HasText("Сброс"))
			assert.is_true(HasText("Цвета"))
			assert.is_true(HasText("магическое лечение"))
			assert.is_true(HasText("Бой"))
			assert.is_true(HasText("Тотемы"))
			assert.are.equal("+10 урон от заклинаний", PreviewTexts()[3 + KindIndex("spellDamage")])
			assert.are.same(
				{ "Sample Food", "+530 здоровье (24 сек)" },
				{ unpack(FoodPreviewTexts(), 1, 2) }
			)
			assert.is_not_nil(PreviewAccordionHeader("Тотем земли"))
			assert.are.same({
				"Тотем силы земли",
				"+53 к силе",
				"здоровье: 5",
				"Рейд",
				"30 м",
				"5 мин",
			}, TotemCardTexts(1))
			assert.are.same({
				"Тотем неистовства ветра",
				"20%: +1 дополнит. атаки",
				"+246 к силе атаки в ближнем бою",
				"здоровье: 5",
				"Рейд",
				"30 м",
				"5 мин",
			}, TotemCardTexts(11))
		end)
	end)

	describe("tab checkbox", function()
		local MOREL_LINE = "Usar: Restaura 530 p. de salud durante 24 s. Debes permanecer sentado mientras comes."

		-- Shows Spongy Morel in GameTooltip; returns its lines' texts
		local function ShowMorel()
			fakes.ShowItem(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
				lines = {
					{
						leftText = MOREL_LINE,
						type = wow.env.Enum.TooltipDataLineType.ItemSpellTriggerOnUse,
						spellID = 435,
					},
				},
			})
		end

		it("sits under Blizzard's divider and the tab's name, which follow the tab and the language", function()
			ns.ShowOptions()
			local dividers = {}
			for _, region in ipairs(wow.frames) do
				if region.frameType == "Texture" and region.parent == wow.env.StatsTrimmerOptionsFrame then
					table.insert(dividers, region.atlas)
				end
			end
			assert.are.same({ "Options_HorizontalDivider" }, dividers)
			assert.is_true(HasText("Combate"))
			ShowAlchemyTab()
			local titles = fakes.FindFrames(wow, { text = "Alquimia" })
			-- The tab and the title above the checkbox
			assert.are.equal(2, #titles)
			LanguageMenu().setSelected("enUS")
			assert.are.equal(2, #fakes.FindFrames(wow, { text = "Alchemy" }))
		end)

		it("names each tab's lines, checked by default, in every tab", function()
			ns.ShowOptions()
			local labels = {}
			for _, Show in ipairs({ function() end, ShowFoodTab, ShowAlchemyTab, ShowMiscTab, ShowTotemsTab }) do
				Show()
				assert.is_true(CompactCheckbox():IsShown())
				assert.is_true(CompactCheckbox():GetChecked())
				table.insert(labels, CompactCheckbox().Text.text)
			end
			assert.are.same({
				"Compact equip lines",
				"Compact food and drink lines",
				"Compact flask, elixir and potion lines",
				"Compact scroll and other consumable lines",
				"Compact totem lines",
			}, labels)
		end)

		it("toggles compacting totem lines and rebuilds a shown totem tooltip", function()
			local strText = "Invoca un Tótem Fuerza de la tierra con 5 p. de salud. Aumenta 53 p. la fuerza en un "
				.. "radio de 30 m. Dura 5 min."
			fakes.ShowSpell(wow, wow.env.GameTooltip, wow.env.UIParent, "ANCHOR_NONE", {
				id = 25361,
				lines = { { leftText = strText, type = wow.env.Enum.TooltipDataLineType.SpellDescription } },
			})
			ns.ShowOptions()
			ShowTotemsTab()
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({ totems = true }, ns.db.disabledTabs)
			assert.are.same({ strText }, TooltipTexts(wow.env.GameTooltip))
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({}, ns.db.disabledTabs)
			assert.are.same(
				{ "+53 fuerza", "5 p. de salud", "Banda", "30 m", "5 min" },
				TooltipTexts(wow.env.GameTooltip)
			)
		end)

		it("keeps the tab's lines in their original text when cleared, rebuilding a shown tooltip", function()
			ShowMorel()
			ns.ShowOptions()
			ShowFoodTab()
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({ food = true }, ns.db.disabledTabs)
			assert.are.same({ MOREL_LINE }, TooltipTexts(wow.env.GameTooltip))
			-- The preview and the colors stay as they are
			assert.are.equal("+530 salud (24 s)", FoodPreviewTexts()[2])

			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({}, ns.db.disabledTabs)
			assert.are.same({ "+530 salud (24 s)" }, TooltipTexts(wow.env.GameTooltip))
		end)

		it("shows each tab's own state", function()
			ns.ShowOptions()
			ShowFoodTab()
			fakes.ClickCheckButton(CompactCheckbox())
			ShowAlchemyTab()
			assert.is_true(CompactCheckbox():GetChecked())
			ShowFoodTab()
			assert.is_false(CompactCheckbox():GetChecked())
		end)

		it("opens with the saved state", function()
			wow = fakes.NewWoW()
			wow.env.StatsTrimmerDB = { disabledTabs = { combat = true } }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_false(CompactCheckbox():GetChecked())
		end)
	end)

	describe("spell power checkbox", function()
		local Checkbox = SplitCheckbox

		local function PreviewHas(text)
			for _, shown in ipairs(PreviewTexts()) do
				if shown == text then
					return true
				end
			end
			return false
		end

		it("starts unchecked, with spell power as its own line in the preview", function()
			ns.ShowOptions()
			assert.are.equal(
				"Split spell power into spell damage and spell healing when both values are the same",
				Checkbox().Text.text
			)
			assert.is_false(Checkbox():GetChecked())
			assert.is_true(PreviewHas("+26 poder con hechizos"))
		end)

		it("splits spell power when checked, rebuilding the preview and a shown item tooltip", function()
			ShowStaff()
			ns.ShowOptions()
			fakes.ClickCheckButton(Checkbox())
			assert.is_true(ns.db.splitSpellPower)
			assert.is_false(PreviewHas("+26 poder con hechizos"))
			-- Spell damage takes spell power's place
			assert.are.equal("+10 daño con hechizos", PreviewTexts()[3 + KindIndex("spellPower")])
			assert.are.same(
				{ "+26 daño con hechizos", "+26 sanación con hechizos" },
				TooltipTexts(wow.env.GameTooltip)
			)
		end)

		it("shows spell power as its own line again when unchecked", function()
			ns.ShowOptions()
			fakes.ClickCheckButton(Checkbox())
			fakes.ClickCheckButton(Checkbox())
			assert.is_false(ns.db.splitSpellPower)
			assert.is_true(PreviewHas("+26 poder con hechizos"))
		end)

		it("shows the saved setting when opened", function()
			wow = fakes.NewWoW()
			wow.env.StatsTrimmerDB = { splitSpellPower = true }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(Checkbox():GetChecked())
			assert.is_false(PreviewHas("+26 poder con hechizos"))
		end)
	end)

	describe("texts", function()
		it("come from the client where it has them", function()
			ns.ShowOptions()
			assert.is_true(HasText("Colores"))
			assert.is_true(HasText("Vista previa"))
			local resets = fakes.FindFrames(wow, { template = "UIPanelButtonTemplate", text = "Reiniciar" })
			assert.are.equal(#ns.COLOR_KINDS, #resets)
			assert.is_true(resets[1].fitsText)
			assert.is_true(fakes.FindFrames(wow, { text = "Reset these colors" })[1].fitsText)
		end)

		it("label the color rows with Blizzard's names in lowercase, MP5 and HP5 as they are", function()
			ns.ShowOptions()
			for _, label in ipairs({
				"poder con hechizos",
				"daño con hechizos",
				"sanación con hechizos",
				"daño de escarcha",
				"MP5",
				"HP5",
				"poder de ataque",
				"poder de ataque contra …",
				"defensa",
				"bloquear",
				"golpe",
				"poder de ataque a distancia",
				"poder de ataque bajo forma",
				"golpe crítico",
				"habilidades con las armas",
				"esquivar",
				"parar",
				"valor de bloqueo",
				"daño con hechizos contra …",
				"golpe (hechizo)",
				"golpe crítico (hechizo)",
				"perforación de hechizo",
				"salud",
				"maná",
				"experiencia",
				"aguante",
				"intelecto",
				"fuerza",
				"agilidad",
				"espíritu",
				"armadura",
				"resistencia a fuego",
				"resistencia a la escarcha",
				"resistencia a naturaleza",
				"daño físico",
				"daño a distancia",
				"poder de ataque cuerpo a cuerpo",
				"grupo",
				"banda",
			}) do
				assert.is_true(HasText(label))
			end
		end)

		it("title the color sections with Blizzard's names, in the chosen language", function()
			ns.ShowOptions()
			for _, title in ipairs({ "Ataque", "Defensa", "Hechizos", "Daño extra", "Comida y bebida" }) do
				assert.is_true(HasText(title))
			end
			LanguageMenu().setSelected("enUS")
			for _, title in ipairs({ "Attack", "Defense", "Spells", "Damage extra", "Food & Drink" }) do
				assert.is_true(HasText(title))
			end
		end)

		it("come from Blizzard's English when the client lacks them", function()
			wow = fakes.NewWoW({ locale = "enUS" })
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			for _, text in ipairs({ "Colors", "Preview", "Reset", "spell damage", "MP5", "hit" }) do
				assert.is_true(HasText(text))
			end
			assert.are.same(
				{ { "CTRL key", "CTRL" }, { "ALT key", "ALT" }, { "SHIFT key", "SHIFT" } },
				KeyMenu().options
			)
			assert.are.same({ "Sample Item", "Binds when equipped", "+5 Stamina" }, { unpack(PreviewTexts(), 1, 3) })
		end)

		it("fall back to the addon's own English when Blizzard lacks them too", function()
			wow = fakes.NewWoW({ locale = "enUS" })
			ns = helpers.StartStatsTrimmer(wow)
			ns.LOCALE_STRINGS.enUS.ITEM_MOD_HIT_RATING_SHORT = nil
			ns.LOCALE_STRINGS.enUS.ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT = nil
			ns.ShowOptions()
			assert.is_true(HasText("hit"))
			assert.is_true(HasText("attack power vs type"))
			assert.are.equal("+1% hit", PreviewTexts()[3 + KindIndex("hitRating")])
		end)
	end)
end)
