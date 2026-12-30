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

	local PREVIEW_TOOLTIPS = {
		combat = "StatsTrimmerPreviewTooltip",
		food = "StatsTrimmerFoodPreviewTooltip",
		alchemy = "StatsTrimmerAlchemyPreviewTooltip",
		misc = "StatsTrimmerMiscPreviewTooltip",
	}

	local TAB_INDEX = { combat = 1, food = 2, alchemy = 3, misc = 4, totems = 5 }

	local function PreviewTooltip(tab)
		return wow.env[PREVIEW_TOOLTIPS[tab or "combat"]]
	end

	local function TooltipTexts(tooltip)
		local texts = {}
		for _, line in ipairs(tooltip.lines) do
			table.insert(texts, line.text)
		end
		return texts
	end

	local function PreviewTexts(tab)
		return TooltipTexts(PreviewTooltip(tab))
	end

	local function TotemCardTexts(index)
		return TooltipTexts(TotemTooltip(index))
	end

	-- The color of one line in a tooltip, as { r, g, b }
	local function LineColor(tooltip, index)
		local line = tooltip.lines[index]
		return { r = line.r, g = line.g, b = line.b }
	end

	-- The color of a kind's sample line in the preview
	local function PreviewColor(key)
		if key == "totemParty" then
			return LineColor(TotemTooltip(2), 4)
		elseif key == "totemRaid" then
			return LineColor(TotemTooltip(1), 4)
		end
		local indexes = { combat = 3, food = 1, alchemy = 1, misc = 1, totems = 0 }
		for _, kind in ipairs(ns.COLOR_KINDS) do
			local tab = KindTab(kind)
			local firstTotem = indexes.totems + 1
			if tab == "totems" then
				indexes.totems = indexes.totems + #ns.GetKindSamples(kind)
			else
				indexes[tab] = indexes[tab] + 1
			end
			if kind.key == key then
				return tab == "totems" and LineColor(TotemTooltip(firstTotem), 2)
					or LineColor(PreviewTooltip(tab), indexes[tab])
			end
		end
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

	-- The checkboxes above the panels, identified by their role
	local function MinimapCheckbox()
		for _, box in ipairs(fakes.FindFrames(wow, { template = "UICheckButtonTemplate" })) do
			if box.Text.text == "Show minimap button" then
				return box
			end
		end
	end

	local function SplitCheckbox()
		for _, box in ipairs(fakes.FindFrames(wow, { template = "UICheckButtonTemplate" })) do
			if box.Text.text and box.Text.text:find("Split spell power") then
				return box
			end
		end
	end

	local function CompactCheckbox()
		local minimap, split = MinimapCheckbox(), SplitCheckbox()
		for _, box in ipairs(fakes.FindFrames(wow, { template = "UICheckButtonTemplate" })) do
			if box ~= minimap and box ~= split then
				return box
			end
		end
	end

	-- Clicks a tab by key ("combat", "food", "alchemy", "misc", "totems"), whatever the language
	local function ShowTab(tabKey)
		fakes.Fire(wow.env.StatsTrimmerOptionsFrame.Tabs[TAB_INDEX[tabKey]], "OnClick", "LeftButton")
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
			ShowTab("totems")
			assert.is_true(PreviewAccordionHeader("Tótem de Tierra"):IsShown())
			assert.is_true(TotemTooltip(1):IsShown())
			fakes.Fire(wow.env.StatsTrimmerOptionsFrame.CloseButton, "OnClick")
			assert.is_false(wow.env.StatsTrimmerOptionsFrame:IsShown())
			assert.is_false(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			assert.is_false(wow.env.StatsTrimmerFoodPreviewTooltip:IsShown())
			for _, title in ipairs({ "Tótem de Tierra", "Tótem de Fuego", "Tótem de Agua", "Tótem de Aire" }) do
				assert.is_false(PreviewAccordionHeader(title):IsShown())
			end
			for index = 1, 13 do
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

		it("previews every line kind in its own distinct color at its expected position", function()
			-- Give every one of the 77 kinds a unique color so an off-by-one line index can't match by accident
			local expectedColors = {}
			local orderedKinds = {
				combat = {
					"attackPower",
					"attackPowerVs",
					"rangedAttackPower",
					"feralAttackPower",
					"hitRating",
					"critRating",
					"weaponSkill",
					"defense",
					"dodgeRating",
					"parryRating",
					"blockRating",
					"blockValue",
					"hp5",
					"spellPower",
					"spellDamage",
					"spellHealing",
					"spellDamageVs",
					"spellHitRating",
					"spellCritRating",
					"spellPenetration",
					"mp5",
					"arcaneDamage",
					"fireDamage",
					"frostDamage",
					"holyDamage",
					"natureDamage",
					"shadowDamage",
				},
				food = {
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
				alchemy = {
					"alchemyStrength",
					"alchemyAgility",
					"alchemyStamina",
					"alchemyIntellect",
					"alchemySpirit",
					"alchemyAttackPower",
					"alchemyAttackPowerVs",
					"alchemyCritRating",
					"alchemyHealth",
					"alchemyArmor",
					"alchemySpellResistance",
					"alchemyHp5",
					"alchemyMana",
					"alchemySpellDamage",
					"alchemySpellHealing",
					"alchemySpellDamageVs",
					"alchemyMp5",
					"alchemyFireDamage",
					"alchemyFrostDamage",
					"alchemyHolyDamage",
					"alchemyNatureDamage",
					"alchemyShadowDamage",
				},
				misc = {
					"miscStrength",
					"miscAgility",
					"miscStamina",
					"miscIntellect",
					"miscSpirit",
					"miscArmor",
				},
				totems = {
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
			}
			local index = 0
			for _, tab in ipairs({ "combat", "food", "alchemy", "misc", "totems" }) do
				for _, key in ipairs(orderedKinds[tab]) do
					index = index + 1
					expectedColors[key] = {
						r = (index % 10) / 10,
						g = math.floor(index / 10) / 10,
						b = ((index * 3) % 10) / 10,
					}
				end
			end
			wow = fakes.NewWoW()
			wow.env.StatsTrimmerDB = { colors = expectedColors }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()

			assert.are.equal("Sample Item", PreviewTooltip("combat").lines[1].text)
			assert.are.equal("Sample Food", PreviewTooltip("food").lines[1].text)
			assert.are.equal("Sample Potion", PreviewTooltip("alchemy").lines[1].text)
			assert.are.equal("Sample Consumable", PreviewTooltip("misc").lines[1].text)
			assert.are.equal("Tótem Fuerza de la tierra", TotemTooltip(1).lines[1].text)

			for pos, key in ipairs(orderedKinds.combat) do
				assert.are.same({ key, expectedColors[key] }, { key, LineColor(PreviewTooltip("combat"), 3 + pos) })
			end
			for pos, key in ipairs(orderedKinds.food) do
				assert.are.same({ key, expectedColors[key] }, { key, LineColor(PreviewTooltip("food"), 1 + pos) })
			end
			for pos, key in ipairs(orderedKinds.alchemy) do
				assert.are.same({ key, expectedColors[key] }, { key, LineColor(PreviewTooltip("alchemy"), 1 + pos) })
			end
			for pos, key in ipairs(orderedKinds.misc) do
				assert.are.same({ key, expectedColors[key] }, { key, LineColor(PreviewTooltip("misc"), 1 + pos) })
			end
			local totemCardKinds = {
				"totemStrength",
				"totemPhysicalDamage",
				"totemFrostResistance",
				"totemFireDamage",
				"totemFireDamage",
				"totemFireDamage",
				"totemFireResistance",
				"totemHp5",
				"totemMp5",
				"totemAgility",
				"totemNatureResistance",
				"totemRangedDamage",
				"totemWindfury",
			}
			for card, key in ipairs(totemCardKinds) do
				assert.are.same({ key, expectedColors[key] }, { key, LineColor(TotemTooltip(card), 2) })
			end
			assert.are.same(expectedColors.totemWindfury, LineColor(TotemTooltip(13), 3))
			assert.are.same(expectedColors.totemRaid, LineColor(TotemTooltip(1), 4))
			assert.are.same(expectedColors.totemParty, LineColor(TotemTooltip(2), 4))
		end)

		it("shows the food tab's lines in a sample food, in the same preview panel as the sample item", function()
			ShowTab("food")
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
			}, PreviewTexts("food"))
			assert.is_true(PreviewTooltip("food"):GetParent() == PreviewTooltip("combat"):GetParent())
			assert.are.equal("+12 daño de las sombras", PreviewTexts("combat")[#PreviewTexts("combat")])
		end)

		it("shows the alchemy tab's lines in a sample potion, with how long each lasts in Blizzard's words", function()
			ShowTab("alchemy")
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
			}, PreviewTexts("alchemy"))
			assert.is_true(PreviewTooltip("alchemy"):GetParent() == PreviewTooltip("combat"):GetParent())
			assert.is_true(PreviewTooltip("alchemy"):IsShown())
			assert.is_false(PreviewTooltip("combat"):IsShown())
		end)

		it("shows the misc tab's lines in a sample consumable, Rumsey Rum's saying it gets you drunk", function()
			ShowTab("misc")
			assert.are.same({
				"Sample Consumable",
				"+25 fuerza (60 min)",
				"+17 agilidad (30 min)",
				"+15 aguante (15 min) ¡y por si fuera poco, te emborracha!",
				"+16 intelecto (30 min)",
				"+15 espíritu (30 min)",
				"+240 armadura (30 min)",
			}, PreviewTexts("misc"))
			assert.is_true(PreviewTooltip("misc"):GetParent() == PreviewTooltip("combat"):GetParent())
			assert.is_true(PreviewTooltip("misc"):IsShown())
			assert.is_false(PreviewTooltip("combat"):IsShown())
			LanguageMenu().setSelected("enUS")
			assert.are.equal("+15 stamina (15 min) and gets you drunk to boot!", PreviewTexts("misc")[4])
		end)

		describe("totems preview", function()
			before_each(function()
				ShowTab("totems")
			end)

			it("shows all 13 totem cards with their titles, benefits, health, scope, range and duration", function()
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
				assert.are.same(
					{ "Tótem abrasador", "40-54 daño de fuego", "5 p. de salud", "20 m", "55 s" },
					TotemCardTexts(5)
				)
				assert.are.same(
					{ "Tótem de magma", "73 daño de fuego (2 s)", "5 p. de salud", "8 m", "20 s" },
					TotemCardTexts(6)
				)
				assert.are.same({
					"Tótem de Resistencia al Fuego",
					"+60 resistencia a fuego",
					"5 p. de salud",
					"Banda",
					"30 m",
					"5 min",
				}, TotemCardTexts(7))
				assert.are.same(
					{ "Tótem Corriente de sanación", "+27.5 HP5", "5 p. de salud", "Grupo", "30 m", "5 min" },
					TotemCardTexts(8)
				)
				assert.are.same(
					{ "Tótem Fuente de maná", "+25 MP5", "5 p. de salud", "Grupo", "30 m", "5 min" },
					TotemCardTexts(9)
				)
				assert.are.same(
					{ "Tótem gracia del aire", "+89 agilidad", "5 p. de salud", "Banda", "30 m", "5 min" },
					TotemCardTexts(10)
				)
				assert.are.same({
					"Tótem de resistencia a la naturaleza",
					"+60 resistencia a naturaleza",
					"5 p. de salud",
					"Banda",
					"30 m",
					"5 min",
				}, TotemCardTexts(11))
				assert.are.same(
					{ "Tótem muro de viento", "-64 daño a distancia", "5 p. de salud", "Grupo", "30 m", "5 min" },
					TotemCardTexts(12)
				)
				assert.are.same({
					"Tótem Viento Furioso",
					"20%: +1 ataques extra",
					"+246 poder de ataque cuerpo a cuerpo",
					"5 p. de salud",
					"Banda",
					"30 m",
					"5 min",
				}, TotemCardTexts(13))
			end)

			it("starts with Earth expanded and Fire, Water and Air collapsed", function()
				assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				assert.is_true(PreviewAccordionHeader("Tótem de Fuego").collapsed)
				assert.is_true(PreviewAccordionHeader("Tótem de Agua").collapsed)
				assert.is_true(PreviewAccordionHeader("Tótem de Aire").collapsed)
				assert.is_true(TotemTooltip(1):IsShown() and TotemTooltip(2):IsShown())
				for index = 3, 13 do
					assert.is_false(TotemTooltip(index):IsShown())
				end
			end)

			it("expands and collapses element groups independently without affecting Colors", function()
				local scrollChild = TotemTooltip(1):GetParent()
				local heightOneOpen = scrollChild:GetHeight()
				fakes.Fire(PreviewAccordionHeader("Tótem de Aire"), "OnClick", "LeftButton")
				assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				assert.is_false(PreviewAccordionHeader("Tótem de Aire").collapsed)
				assert.is_true(TotemTooltip(1):IsShown() and TotemTooltip(2):IsShown())
				for index = 10, 13 do
					assert.is_true(TotemTooltip(index):IsShown())
				end
				assert.is_true(scrollChild:GetHeight() > heightOneOpen)
				assert.is_true(RowShown("totemStrength") and RowShown("totemWindfury"))
				assert.are.same({}, ns.db.collapsedSections)

				fakes.Fire(PreviewAccordionHeader("Tótem de Tierra"), "OnClick", "LeftButton")
				assert.is_true(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				assert.is_false(PreviewAccordionHeader("Tótem de Aire").collapsed)
				assert.is_false(TotemTooltip(1):IsShown())
				assert.is_true(TotemTooltip(10):IsShown())
			end)

			it("opens a totem's element group when its swatch is clicked and updates shared cards live", function()
				fakes.Fire(Swatch("totemFireDamage"), "OnClick")
				assert.is_false(PreviewAccordionHeader("Tótem de Fuego").collapsed)
				assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				for index = 3, 6 do
					assert.is_true(TotemTooltip(index):IsShown())
				end
				wow.colorPicker.rgb = { 1, 0.3, 0.1 }
				wow.colorPicker.info.swatchFunc()
				local orange = { r = 1, g = 0.3, b = 0.1 }
				assert.are.same(GOLD, LineColor(TotemTooltip(3), 2))
				for index = 4, 6 do
					assert.are.same(orange, LineColor(TotemTooltip(index), 2))
					assert.are.same(GOLD, LineColor(TotemTooltip(index), 3))
				end
				wow.env.ColorPickerFrame:Hide()
			end)

			it("opens Earth and updates Party and Raid scope colors live across expanded totem cards", function()
				fakes.Fire(PreviewAccordionHeader("Tótem de Tierra"), "OnClick", "LeftButton")
				assert.is_true(PreviewAccordionHeader("Tótem de Tierra").collapsed)

				fakes.Fire(Swatch("totemRaid"), "OnClick")
				assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				wow.colorPicker.rgb = { 0.1, 0.8, 0.9 }
				wow.colorPicker.info.swatchFunc()
				local cyan = { r = 0.1, g = 0.8, b = 0.9 }
				assert.are.same(cyan, PreviewColor("totemRaid"))
				assert.are.same(GOLD, PreviewColor("totemStrength"))
				-- Collapsed Air cards aren't rebuilt on every picker move, and pick up the color when expanded
				assert.are.same(GOLD, LineColor(TotemTooltip(13), 5))
				fakes.Fire(PreviewAccordionHeader("Tótem de Aire"), "OnClick", "LeftButton")
				assert.are.same(cyan, LineColor(TotemTooltip(13), 5))
				wow.env.ColorPickerFrame:Hide()

				fakes.Fire(PreviewAccordionHeader("Tótem de Tierra"), "OnClick", "LeftButton")
				fakes.Fire(Swatch("totemParty"), "OnClick")
				assert.is_false(PreviewAccordionHeader("Tótem de Tierra").collapsed)
				wow.colorPicker.rgb = { 0.9, 0.3, 0.7 }
				wow.colorPicker.info.swatchFunc()
				local pink = { r = 0.9, g = 0.3, b = 0.7 }
				assert.are.same(pink, PreviewColor("totemParty"))
				assert.are.same(GOLD, PreviewColor("totemPhysicalDamage"))
				assert.are.same(GOLD, LineColor(TotemTooltip(8), 4))
				fakes.Fire(PreviewAccordionHeader("Tótem de Agua"), "OnClick", "LeftButton")
				assert.are.same(pink, LineColor(TotemTooltip(8), 4))
				wow.env.ColorPickerFrame:Hide()
			end)

			it("colors only the benefit line for a totem stat, keeping health, range and duration gold", function()
				fakes.Fire(Swatch("totemAgility"), "OnClick")
				wow.colorPicker.rgb = { 0.8, 0.1, 0.8 }
				wow.colorPicker.info.swatchFunc()
				local magenta = { r = 0.8, g = 0.1, b = 0.8 }
				assert.are.same(magenta, LineColor(TotemTooltip(10), 2))
				assert.are.same(GOLD, LineColor(TotemTooltip(10), 3))
				assert.are.same(GOLD, LineColor(TotemTooltip(10), 4))
				assert.are.same(GOLD, LineColor(TotemTooltip(10), 5))
				assert.are.same(GOLD, LineColor(TotemTooltip(10), 6))
				wow.env.ColorPickerFrame:Hide()
			end)

			it("translates accordion headers and totem cards into English", function()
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
				assert.are.same(
					{ "Searing Totem", "40-54 fire damage", "5 health", "20 yd", "55 sec" },
					TotemCardTexts(5)
				)
				assert.are.same(
					{ "Magma Totem", "73 fire damage (2 sec)", "5 health", "8 yd", "20 sec" },
					TotemCardTexts(6)
				)
				assert.are.same({
					"Windfury Totem",
					"20%: +1 extra attacks",
					"+246 melee attack power",
					"5 health",
					"Raid",
					"30 yd",
					"5 min",
				}, TotemCardTexts(13))
			end)

			it("keeps Blizzard's capitals on accordion headers and totem cards in German", function()
				LanguageMenu().setSelected("deDE")
				assert.is_not_nil(PreviewAccordionHeader("Erdtotem"))
				assert.are.same(
					{ "Totem der Erdstärke", "+53 Stärke", "5 Gesundheit", "Schlachtzug", "30 m", "5 Min." },
					TotemCardTexts(1)
				)
				assert.are.same(
					{ "Totem der glühenden Magma", "73 Feuerschaden (2 Sek.)", "5 Gesundheit", "8 m", "20 Sek." },
					TotemCardTexts(6)
				)
				assert.are.same({
					"Totem des Windzorns",
					"20%: +1 Zusatzangriffe",
					"+246 Nahkampfangriffskraft",
					"5 Gesundheit",
					"Schlachtzug",
					"30 m",
					"5 Min.",
				}, TotemCardTexts(13))
			end)

			it("falls back to English titles in Italian for totems absent from Forever's Italian DB", function()
				LanguageMenu().setSelected("itIT")
				assert.are.equal("Grace of Air Totem", TotemCardTexts(10)[1])
			end)
		end)

		it("writes an hour in the singular and more in the plural, in English", function()
			LanguageMenu().setSelected("enUS")
			ShowTab("alchemy")
			local texts = PreviewTexts("alchemy")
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
			local point, relativeTo, relativePoint = unpack(tabs[1].points[1])
			assert.is_true(relativeTo == wow.env.StatsTrimmerOptionsFrame)
			assert.are.same({ "TOPLEFT", "BOTTOMLEFT" }, { point, relativePoint })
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
			ShowTab("food")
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
			ShowTab("alchemy")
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
			ShowTab("misc")
			assert.is_true(Tab("Miscelánea").selected)
			assert.is_false(RowShown("alchemyStrength"))
			assert.is_true(RowShown("miscStrength"))
			assert.is_true(RowShown("miscArmor"))
			assert.is_false(wow.env.StatsTrimmerAlchemyPreviewTooltip:IsShown())
			assert.is_true(wow.env.StatsTrimmerMiscPreviewTooltip:IsShown())
			assert.is_false(SplitCheckbox():IsShown())
		end)

		it("show totems' 13 flat color rows without color headers and the preview accordion, with a click", function()
			ShowTab("totems")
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
			for _, tab in ipairs({ "food", "alchemy", "misc", "totems" }) do
				ShowTab(tab)
				assert.are.same({ width, height }, { window:GetWidth(), window:GetHeight() })
			end
		end)

		it("open on the tab left open", function()
			ShowTab("food")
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

		it(
			"updates the setting, swatch and preview live while the picker moves, without touching hidden tabs",
			function()
				-- Sentinel on hidden tabs' tooltips: a live color move must not clear or rebuild them
				local foodLines = wow.env.StatsTrimmerFoodPreviewTooltip.lines
				local totemLines = TotemTooltip(1).lines
				wow.colorPicker.rgb = { 1, 0, 0 }
				wow.colorPicker.info.swatchFunc()
				local red = { r = 1, g = 0, b = 0 }
				assert.are.same(red, ns.charDb.colors.frostDamage)
				assert.are.same(red, Swatch("frostDamage").color)
				assert.are.same(red, PreviewColor("frostDamage"))
				assert.are.equal(foodLines, wow.env.StatsTrimmerFoodPreviewTooltip.lines)
				assert.are.equal(totemLines, TotemTooltip(1).lines)
			end
		)

		it(
			"still restores the color when cancelled after the window was closed, without showing the preview",
			function()
				wow.colorPicker.rgb = { 1, 0, 0 }
				wow.colorPicker.info.swatchFunc()
				wow.env.StatsTrimmerOptionsFrame:Hide()
				wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
				assert.are.same({ r = 0.2, g = 0.6, b = 1 }, ns.charDb.colors.frostDamage)
				assert.is_false(wow.env.StatsTrimmerPreviewTooltip:IsShown())
			end
		)

		it("restores the previous color when cancelled", function()
			wow.colorPicker.rgb = { 1, 0, 0 }
			wow.colorPicker.info.swatchFunc()
			wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
			local previous = { r = 0.2, g = 0.6, b = 1 }
			assert.are.same(previous, ns.charDb.colors.frostDamage)
			assert.are.same(previous, Swatch("frostDamage").color)
			assert.are.same(previous, PreviewColor("frostDamage"))
		end)

		it("shows and edits only the active character's colors without touching other characters", function()
			local orange = { r = 1, g = 0.49, b = 0.04 }
			local blue = { r = 0.25, g = 0.78, b = 0.92 }
			wow = fakes.NewWoW({ playerName = "Moonkin", realmName = "PvP" })
			wow.env.StatsTrimmerDB = {
				characters = {
					["Moonkin - PvP"] = { colors = { spellPower = { r = 1, g = 0.49, b = 0.04 } } },
					["Frosty - PvP"] = { colors = { spellPower = { r = 0.25, g = 0.78, b = 0.92 } } },
				},
			}
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.are.same(orange, Swatch("spellPower").color)
			assert.are.same(orange, PreviewColor("spellPower"))

			fakes.Fire(Swatch("spellPower"), "OnClick")
			wow.colorPicker.rgb = { 0.8, 0.2, 0.5 }
			wow.colorPicker.info.swatchFunc()
			assert.are.same(
				{ r = 0.8, g = 0.2, b = 0.5 },
				wow.env.StatsTrimmerDB.characters["Moonkin - PvP"].colors.spellPower
			)
			assert.are.same(blue, wow.env.StatsTrimmerDB.characters["Frosty - PvP"].colors.spellPower)
		end)
	end)

	describe("resetting colors", function()
		before_each(function()
			ns.ShowOptions()
			ns.charDb.colors.spellDamage = { r = 1, g = 0, b = 0 }
		end)

		it("resets one kind to its default, leaving the others", function()
			fakes.Fire(ResetButton("frostDamage"), "OnClick")
			assert.are.same(GREEN, ns.charDb.colors.frostDamage)
			assert.are.same(GREEN, PreviewColor("frostDamage"))
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.charDb.colors.spellDamage)
		end)

		it("resets every kind of the shown tab only", function()
			ns.charDb.colors.health = { r = 1, g = 0, b = 0 }
			ns.charDb.colors.alchemyHealth = { r = 0, g = 0, b = 1 }
			ns.charDb.colors.totemStrength = { r = 1, g = 0, b = 1 }
			local resetShown = fakes.FindFrames(wow, { text = "Reset these colors" })[1]
			fakes.Fire(resetShown, "OnClick")
			for _, kind in ipairs(ns.COLOR_KINDS) do
				if KindTab(kind) == "combat" then
					assert.are.same(GREEN, ns.charDb.colors[kind.key])
				end
			end
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.charDb.colors.health)
			assert.are.same({ r = 0, g = 0, b = 1 }, ns.charDb.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.charDb.colors.totemStrength)

			ShowTab("food")
			fakes.Fire(resetShown, "OnClick")
			assert.are.same(GREEN, ns.charDb.colors.health)
			assert.are.same({ r = 0, g = 0, b = 1 }, ns.charDb.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.charDb.colors.totemStrength)

			ShowTab("alchemy")
			fakes.Fire(resetShown, "OnClick")
			assert.are.same(GREEN, ns.charDb.colors.alchemyHealth)
			assert.are.same({ r = 1, g = 0, b = 1 }, ns.charDb.colors.totemStrength)

			ns.charDb.colors.health = { r = 1, g = 0, b = 0 }
			ShowTab("totems")
			fakes.Fire(resetShown, "OnClick")
			for _, kind in ipairs(ns.COLOR_KINDS) do
				if KindTab(kind) == "totems" then
					assert.are.same(GOLD, ns.charDb.colors[kind.key])
				end
			end
			assert.are.same({ r = 1, g = 0, b = 0 }, ns.charDb.colors.health)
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
			ShowTab("food")
			assert.is_false(Section("Comida y bebida"):IsShown())
			assert.is_true(RowShown("health"))
			assert.are.equal(10, #PreviewTexts("food"))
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
			assert.are.same(mage, ns.charDb.colors.frostDamage)
			assert.are.same(mage, Swatch("frostDamage").color)
			assert.are.same(mage, PreviewColor("frostDamage"))
		end)

		it("leaves the previous color when the picker is cancelled", function()
			fakes.Fire(PaletteSwatches()[7], "OnClick")
			wow.colorPicker.info.cancelFunc({ r = 0.2, g = 0.6, b = 1 })
			assert.are.same({ r = 0.2, g = 0.6, b = 1 }, ns.charDb.colors.frostDamage)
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
		-- 13 totem cards need to fit inside their scroll child (inset 6 left, 26 right for the scroll bar).
		local function PreviewFits()
			local room = Window():GetWidth() - ColorsPanel():GetWidth() - 2 * 12 - 8
			local item, food = wow.env.StatsTrimmerPreviewTooltip, wow.env.StatsTrimmerFoodPreviewTooltip
			local alchemy, misc = wow.env.StatsTrimmerAlchemyPreviewTooltip, wow.env.StatsTrimmerMiscPreviewTooltip
			local needed = math.max(item:GetWidth(), food:GetWidth(), alchemy:GetWidth(), misc:GetWidth()) + 2 * 12
			for index = 1, 13 do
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
			ShowTab("food")
			assert.are.equal(french, Window():GetWidth())
			assert.is_true(PreviewFits())
			LanguageMenu().setSelected("CLIENT")
			assert.are.equal(spanish, Window():GetWidth())
		end)

		it("narrows when the section with the longest line collapses", function()
			-- Wider letters for the sample item's longest line, wider than every other tab's preview (the totems
			-- cards included)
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
			-- The preview panel is the window's height without 204 above it and 44 below; the tooltip starts 34
			-- below its top and keeps a margin of 12 below
			local room = Window():GetHeight() - 204 - 44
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
			ShowTab("food")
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
			}, { PreviewTexts("food")[2], PreviewTexts("food")[5] })
		end)

		it("keeps Blizzard's capitals in German, in the preview and the color rows", function()
			LanguageMenu().setSelected("deDE")
			assert.are.same({
				"+530 Gesundheit (24 Sek.)",
				"+803 Mana (24 Sek.)",
				"+5% Durch Siege erhaltene Erfahrung",
				"+6 Ausdauer (Satt, 15 Min.)",
			}, { unpack(PreviewTexts("food"), 2, 5) })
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
			}, PreviewTexts("food"))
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
			assert.are.same({
				"Sample Food",
				"+530 здоровье (24 сек)",
				"+803 мана (24 сек)",
				"+5% опыта, получаемого за убийство противников",
			}, { unpack(PreviewTexts("food"), 1, 4) })
			assert.are.equal(
				"+15 к выносливости (15 мин) и жуткое опьянение!",
				PreviewTexts("misc")[4]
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
			}, TotemCardTexts(13))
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
			-- The tab and the title above the checkbox
			assert.are.equal(2, #fakes.FindFrames(wow, { text = "Combate" }))
			ShowTab("alchemy")
			assert.are.equal(2, #fakes.FindFrames(wow, { text = "Alquimia" }))
			LanguageMenu().setSelected("enUS")
			assert.are.equal(2, #fakes.FindFrames(wow, { text = "Alchemy" }))
		end)

		it("names each tab's lines, checked by default, in every tab", function()
			ns.ShowOptions()
			local labels = {}
			for _, tab in ipairs({ "combat", "food", "alchemy", "misc", "totems" }) do
				ShowTab(tab)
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
			ShowTab("totems")
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({ totems = true }, ns.charDb.disabledTabs)
			assert.are.same({ strText }, TooltipTexts(wow.env.GameTooltip))
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({}, ns.charDb.disabledTabs)
			assert.are.same(
				{ "+53 fuerza", "5 p. de salud", "Banda", "30 m", "5 min" },
				TooltipTexts(wow.env.GameTooltip)
			)
		end)

		it("keeps the tab's lines in their original text when cleared, rebuilding a shown tooltip", function()
			ShowMorel()
			ns.ShowOptions()
			ShowTab("food")
			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({ food = true }, ns.charDb.disabledTabs)
			assert.are.same({ MOREL_LINE }, TooltipTexts(wow.env.GameTooltip))
			-- The preview and the colors stay as they are
			assert.are.equal("+530 salud (24 s)", PreviewTexts("food")[2])

			fakes.ClickCheckButton(CompactCheckbox())
			assert.are.same({}, ns.charDb.disabledTabs)
			assert.are.same({ "+530 salud (24 s)" }, TooltipTexts(wow.env.GameTooltip))
		end)

		it("shows each tab's own state", function()
			ns.ShowOptions()
			ShowTab("food")
			fakes.ClickCheckButton(CompactCheckbox())
			ShowTab("alchemy")
			assert.is_true(CompactCheckbox():GetChecked())
			ShowTab("food")
			assert.is_false(CompactCheckbox():GetChecked())
		end)

		it("opens with the saved per-character state", function()
			wow = fakes.NewWoW({ playerName = "Druid", realmName = "PvP" })
			wow.env.StatsTrimmerDB = {
				characters = {
					["Druid - PvP"] = { disabledTabs = { combat = true } },
					["Mage - PvP"] = { disabledTabs = {} },
				},
			}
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
			assert.is_true(ns.charDb.splitSpellPower)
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
			assert.is_false(ns.charDb.splitSpellPower)
			assert.is_true(PreviewHas("+26 poder con hechizos"))
		end)

		it("shows the saved per-character setting when opened", function()
			wow = fakes.NewWoW({ playerName = "Druid", realmName = "PvP" })
			wow.env.StatsTrimmerDB = {
				characters = {
					["Druid - PvP"] = { splitSpellPower = true },
					["Mage - PvP"] = { splitSpellPower = false },
				},
			}
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_true(Checkbox():GetChecked())
			assert.is_false(PreviewHas("+26 poder con hechizos"))
		end)
	end)

	describe("minimap button checkbox", function()
		it("starts checked and stays shown across every tab", function()
			ns.ShowOptions()
			assert.is_true(MinimapCheckbox():IsShown())
			assert.is_true(MinimapCheckbox():GetChecked())
			for _, tab in ipairs(ns.SETTINGS_TABS) do
				ShowTab(tab.key)
				assert.is_true(MinimapCheckbox():IsShown())
			end
		end)

		it("hides and shows the minimap button and saves the account-wide setting", function()
			ns.ShowOptions()
			fakes.ClickCheckButton(MinimapCheckbox())
			assert.is_false(ns.db.minimap.show)
			assert.is_false(wow.env.StatsTrimmerMinimapButton:IsShown())

			fakes.ClickCheckButton(MinimapCheckbox())
			assert.is_true(ns.db.minimap.show)
			assert.is_true(wow.env.StatsTrimmerMinimapButton:IsShown())
		end)

		it("opens with the saved hidden state", function()
			wow = fakes.NewWoW()
			wow.env.StatsTrimmerDB = { minimap = { show = false } }
			ns = helpers.StartStatsTrimmer(wow)
			ns.ShowOptions()
			assert.is_false(MinimapCheckbox():GetChecked())
			assert.is_false(wow.env.StatsTrimmerMinimapButton:IsShown())
		end)

		it("stays inside the window bounds alongside the language dropdown", function()
			ns.ShowOptions()
			local windowWidth = wow.env.StatsTrimmerOptionsFrame:GetWidth()
			local box = MinimapCheckbox()
			local languageDropdown = box.points[1][2]
			local languageLabel = languageDropdown.points[1][2]
			local rowWidth = 70
				+ languageLabel:GetUnboundedStringWidth()
				+ 10
				+ languageDropdown:GetWidth()
				+ 24
				+ box:GetWidth()
				+ box.Text:GetUnboundedStringWidth()
				+ 12
			assert.is_true(rowWidth <= windowWidth)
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
