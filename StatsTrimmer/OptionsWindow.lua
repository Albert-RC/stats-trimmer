-- Settings window, built from Blizzard templates: original-text key, language and minimap button visibility, then
-- a tab for items' lines (combat), one for food's, one for potions', elixirs' and flasks' (alchemy), one for
-- scrolls' and other consumables' (misc) and one for Shaman totems' (totems, SETTINGS_TABS). Each tab has a
-- checkbox that turns its lines on and off, a color per line kind, in collapsible sections, and a live preview
-- that is a real GameTooltip: a sample item, food, potion, consumable or totem. The combat tab also has the spell
-- power split. The color picker it opens gets a palette of Blizzard's class colors (ClassPalette.lua). Blizzard's
-- own texts (key names, RESET, COLORS, tab, stat and class names...) follow the language setting and switch on
-- the spot; the addon's own phrases are in English.
local _, ns = ...

-- The window sizes itself to its texts, which depend on the language and the open sections (FitWindow). Its
-- panels grow for longer texts, but never get smaller than with this language's texts and every section of every
-- tab open, so switching tabs doesn't resize it. The window never gets smaller than this either.
local REFERENCE_LANGUAGE = "esES"
local MIN_WIDTH, MIN_HEIGHT = 600, 690
-- Room above and below the two panels, at the window's sides and between the panels. The window's own rows start
-- right of the portrait, with their dropdowns this far from their labels.
local TOP_HEIGHT, BOTTOM_HEIGHT, SIDE_MARGIN, PANEL_GAP = 204, 44, 12, 8
-- The shown tab's settings, below the window's own and a divider: the tab's name, then its checkboxes,
-- CHECKBOX_SIZE high and CHECKBOX_GAP apart. They start TAB_SETTINGS_LEFT in from the window's side, like the panels'
-- headers; a checkbox's box sits CHECKBOX_INSET in from its left.
local DIVIDER_TOP, TAB_TITLE_TOP, TAB_CHECKBOXES_TOP, TAB_SETTINGS_LEFT = 112, 124, 140, 12
local CHECKBOX_SIZE, CHECKBOX_GAP, CHECKBOX_INSET = 26, 2, 4
local TOP_ROWS_LEFT, DROPDOWN_GAP = 70, 10
-- A color row: the swatch this far from the row's left, the label this far from the swatch and from the Reset
-- button, and the Reset button this far from the row's right. ROW_LEFT and ROW_RIGHT are the room around the
-- label, which FitWindow adds to the longest one.
local SWATCH_LEFT, SWATCH_SIZE, LABEL_GAP_LEFT, LABEL_GAP_RIGHT, RESET_RIGHT = 8, 16, 8, 6, 4
local ROW_LEFT = SWATCH_LEFT + SWATCH_SIZE + LABEL_GAP_LEFT
local ROW_RIGHT = LABEL_GAP_RIGHT + RESET_RIGHT
-- The scroll frame's insets in the panels, and room on the right for the scroll bar
local SCROLL_LEFT, SCROLL_TOP, SCROLL_BOTTOM, SCROLL_BAR_SPACE = 6, 32, 6, 26
-- Panel header offsets, top rows vertical spacing, and dropdown widths
local HEADER_LEFT, HEADER_TOP = 12, 10
local KEY_ROW_TOP, HELP_GAP, LANGUAGE_GAP = 38, 8, 14
local KEY_DROPDOWN_WIDTH, LANGUAGE_DROPDOWN_WIDTH, MINIMAP_CHECKBOX_GAP = 110, 160, 24
-- The preview tooltip's offset below its panel's top, its margin inside the panel, and its frame level lift
local PREVIEW_TOP, PREVIEW_MARGIN, PREVIEW_LEVEL_OFFSET = 34, 12, 10
-- The first tab's offset from the window's bottom left, as Blizzard's inspect window has it
local TAB_LEFT, TAB_TOP = 11, 2
-- Color rows: the swatch (16px) and the Reset button share each row's vertical center. Section headers are
-- ListHeaderThreeSliceTemplate's height.
local ROW_HEIGHT, SECTION_HEADER_HEIGHT, SECTION_GAP = 24, 26, 6
-- Reset buttons' height and the "Reset these colors" button's height and bottom offset; widths follow their text
local RESET_HEIGHT, RESET_ALL_HEIGHT, RESET_ALL_BOTTOM = 20, 22, 14
-- Room around a button's text when it is sized to fit a translated label
local BUTTON_TEXT_PADDING = 24
-- Single-tooltip preview tabs, in tab order: key, global tooltip name and sample title
local SINGLE_PREVIEWS = {
	{ tab = "combat", frameName = "StatsTrimmerPreviewTooltip", title = "Sample Item" },
	{ tab = "food", frameName = "StatsTrimmerFoodPreviewTooltip", title = "Sample Food" },
	{ tab = "alchemy", frameName = "StatsTrimmerAlchemyPreviewTooltip", title = "Sample Potion" },
	{ tab = "misc", frameName = "StatsTrimmerMiscPreviewTooltip", title = "Sample Consumable" },
}
local frame, previewPanel, keyDropdown, minimapCheckbox, tabTitle, compactCheckbox, splitCheckbox
local colorsPanel, colorRows, totemScrollFrame, totemScrollChild
local swatches = {} -- kind key -> ColorSwatchTemplate button
local rowParts = {} -- { kind, label, reset } of every color row, to size the colors panel
local topRows = {} -- the labels and dropdown of the rows above the panels, to size the window
local sections = {} -- { group, header, body }, in COLOR_GROUPS order
local translated = {} -- { widget, GetValue, Fit }: texts set again when the language changes
local previewTooltips = {} -- single-tooltip SETTINGS_TABS key -> its preview tooltip
local totemGroups = {} -- { element, header, cards = { { kind, tooltip } } }, in TOTEM_ELEMENTS order
local totemElementByKey = {} -- totem kind key -> TOTEM_ELEMENTS key
-- Expanded elements in the totems preview (independent of the colors panel; multiple may be open at once)
local expandedTotemElements = { earth = true }

-- The tab shown: the first one when the window opens for the first time, then the one left open
local selectedTab = 1

-- The section and tab of each kind, to leave collapsed sections out of the preview and fill each tab's preview
local kindGroups, kindTabs = {}, {}
for _, group in ipairs(ns.COLOR_GROUPS) do
	for _, kind in ipairs(ns.COLOR_KINDS) do
		if kind.group == group.key then
			kindGroups[kind.key] = kind.group
			kindTabs[kind.key] = group.tab
		end
	end
end

local function SelectedTabKey()
	return ns.SETTINGS_TABS[selectedTab].key
end

-- A Blizzard text in the chosen language (or in `language`, a bundled one), then in English, then the
-- addon's fallback
local function Text(globalName, fallback, language)
	return ns.GetTextIn(language or ns.GetLanguage(), globalName) or ns.GetEnglishText(globalName) or fallback
end

-- A Blizzard name in the chosen language (or `language`) in the compact lines' case (ns.DisplayCase), then in
-- English, lowercased, or nil
local function DisplayName(globalName, language)
	language = language or ns.GetLanguage()
	local text = ns.GetTextIn(language, globalName)
	if text then
		return ns.DisplayCase(text, language)
	end
	text = ns.GetEnglishText(globalName)
	return text and ns.ToLower(text)
end

-- A color row's label, in the compact lines' case, in the chosen language or `language`. MP5 and HP5 read the
-- same in every language. "Attack power vs type" has no Blizzard name of its own: it is a vs stat's name without
-- its creature type.
local function RowLabel(kind, language)
	if kind.typeStat then
		local name = DisplayName(kind.typeStat, language)
		local stem = name and name:match("^(.-%S)%s+%S+$")
		return stem and stem .. " …" or ns.ToLower(kind.label)
	elseif kind.stat then
		return DisplayName(kind.stat, language) or ns.ToLower(ns.ENGLISH_NAMES[kind.stat] or kind.label)
	end
	return kind.label
end

-- Remembers how to fill a widget's text; ApplyText fills it. `Fit(widget, text)` sets a text that sizes its
-- widget (a button's or a tab's).
local function Translate(widget, GetValue, Fit)
	table.insert(translated, { widget = widget, GetValue = GetValue, Fit = Fit })
end

-- Sizes a button to its text and padding. UIPanelButtonTemplate's buttons get narrower too
-- (fitTextCanWidthDecrease), so they take no width of their own.
local function FitButton(button, text)
	button.fitTextWidthPadding = BUTTON_TEXT_PADDING
	button:SetTextToFit(text)
end

-- Sizes a tab to its text, as Blizzard's tabs do when shown
local function FitTab(tab, text)
	tab:SetText(text)
	PanelTemplates_TabResize(tab)
end

-- Fills a translated text in the current language
local function ApplyText(entry)
	if entry.Fit then
		entry.Fit(entry.widget, entry.GetValue())
	else
		entry.widget:SetText(entry.GetValue())
	end
end

local function IsCollapsed(groupKey)
	return ns.db.collapsedSections[groupKey] == true
end

-- The preview's compact lines in each language ("CLIENT" or a bundled one), made once: the color picker
-- refreshes the preview on every change
local sampleLines = {}

local function GetSampleLines(language)
	if not sampleLines[language] then
		local lines = {}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			for _, sample in ipairs(ns.GetKindSamples(kind)) do
				for _, line in ipairs(ns.InLanguage(ns.GetSampleLines(kind, sample), language)) do
					table.insert(lines, { kind = line.kind, text = line.text, owner = kind.key, sample = sample })
				end
			end
		end
		sampleLines[language] = lines
	end
	return sampleLines[language]
end

-- Fills one single-tooltip preview (`spec` from SINGLE_PREVIEWS) with its header and its tab's sample lines.
-- Returns the preview panel width it needs (including side margins) and its tooltip height.
local function FillSinglePreview(spec, language, everything, lines)
	local tooltip = previewTooltips[spec.tab]
	tooltip:SetOwner(previewPanel, "ANCHOR_NONE")
	tooltip:ClearAllPoints()
	tooltip:SetPoint("TOPLEFT", previewPanel, "TOPLEFT", PREVIEW_MARGIN, -PREVIEW_TOP)
	if spec.tab == "combat" then
		tooltip:AddLine(spec.title, 0.12, 1, 0)
		tooltip:AddLine(Text("ITEM_BIND_ON_EQUIP", "Binds when equipped", language), 1, 1, 1)
		tooltip:AddLine(ns.FormatLine(5, false, Text("ITEM_MOD_STAMINA_SHORT", "Stamina", language)), 1, 1, 1)
	else
		tooltip:AddLine(spec.title, 1, 1, 1)
	end
	for _, line in ipairs(lines) do
		if kindTabs[line.owner] == spec.tab then
			local hidden = (ns.charDb.splitSpellPower and line.kind == "spellPower")
				or IsCollapsed(kindGroups[line.owner])
			if everything or not hidden then
				local color = ns.charDb.colors[line.kind]
				tooltip:AddLine(line.text, color.r, color.g, color.b)
			end
		end
	end
	-- A GameTooltip takes its size when shown
	tooltip:Show()
	local width, height = tooltip:GetWidth() + 2 * PREVIEW_MARGIN, tooltip:GetHeight()
	tooltip:SetShown(spec.tab == SelectedTabKey())
	return width, height
end

-- Fills the totem preview cards: all of them when `allCards`, or only expanded elements' on a live update
local function FillTotemCards(language, lines, allCards)
	local activeCards = {}
	for _, group in ipairs(totemGroups) do
		if allCards or expandedTotemElements[group.element.key] then
			for _, card in ipairs(group.cards) do
				local sample = card.sample
				card.tooltip:SetOwner(totemScrollChild, "ANCHOR_NONE")
				card.tooltip:AddLine(Text(sample.titleGlobal, sample.title, language), 1, 1, 1)
				activeCards[sample] = card.tooltip
			end
		end
	end
	for _, line in ipairs(lines) do
		local target = activeCards[line.sample]
		if target then
			local color = line.kind and ns.charDb.colors[line.kind] or NORMAL_FONT_COLOR
			target:AddLine(line.text, color.r, color.g, color.b)
		end
	end
end

-- Lays out the totems preview sections inside `totemScrollChild`: 4 element headers (Earth, Fire, Water, Air),
-- each toggled independently, with each expanded element's totems shown one per row as separate tooltips.
-- When `measureAll`, measures every card's width (plus scroll bar room); height scrolls inside `totemScrollFrame`
-- without growing the window.
local function LayoutTotemGroups(shown, measureAll)
	local width = 0
	if measureAll then
		for _, group in ipairs(totemGroups) do
			for _, card in ipairs(group.cards) do
				card.tooltip:Show()
				width = math.max(width, card.tooltip:GetWidth())
			end
		end
	end

	local y = 0
	for index, group in ipairs(totemGroups) do
		local expanded = expandedTotemElements[group.element.key] == true
		if index > 1 then
			y = y - SECTION_GAP
		end
		group.header:ClearAllPoints()
		group.header:SetPoint("TOPLEFT", totemScrollChild, "TOPLEFT", 0, y)
		group.header:SetPoint("TOPRIGHT", totemScrollChild, "TOPRIGHT", 0, y)
		group.header:UpdateCollapsedState(not expanded)
		group.header:SetShown(shown)
		y = y - SECTION_HEADER_HEIGHT
		for _, card in ipairs(group.cards) do
			if expanded then
				card.tooltip:Show()
				y = y - SECTION_GAP
				card.tooltip:ClearAllPoints()
				card.tooltip:SetPoint("TOPLEFT", totemScrollChild, "TOPLEFT", 0, y)
				y = y - card.tooltip:GetHeight()
			end
			card.tooltip:SetShown(shown and expanded)
		end
	end
	totemScrollChild:SetHeight(-y)
	totemScrollFrame:SetShown(shown)
	return width + SCROLL_LEFT + SCROLL_BAR_SPACE, 0
end

-- Fills the preview tooltips, in the chosen language or `language`: the single-tooltip tabs and the collapsible
-- element groups of separate totem tooltips. Only the shown tab's preview shows. When `onlyShown` (a live color
-- pick or totem accordion toggle), only the shown tab's visible tooltips are rebuilt. Otherwise every tab is filled
-- and measured (leaving out collapsed sections and split spell power unless `everything`), returning the needed
-- preview panel width and content height so switching tabs doesn't resize the window.
local function FillPreview(language, everything, onlyShown)
	local lines = GetSampleLines(language or ns.GetLanguage())
	local activeTab = SelectedTabKey()
	if onlyShown then
		if activeTab == "totems" then
			FillTotemCards(language, lines, false)
			LayoutTotemGroups(true, false)
		else
			for _, spec in ipairs(SINGLE_PREVIEWS) do
				if spec.tab == activeTab then
					FillSinglePreview(spec, language, false, lines)
					break
				end
			end
		end
		return
	end

	local width, height = 0, 0
	for _, spec in ipairs(SINGLE_PREVIEWS) do
		local tabWidth, tabHeight = FillSinglePreview(spec, language, everything, lines)
		width = math.max(width, tabWidth)
		height = math.max(height, tabHeight)
	end
	FillTotemCards(language, lines, true)
	local totemsWidth, totemsHeight = LayoutTotemGroups(activeTab == "totems", true)
	return math.max(width, totemsWidth), math.max(height, totemsHeight)
end

-- The sizes with REFERENCE_LANGUAGE's texts and every section of every tab open, below which the panels never
-- shrink:
-- { rowsWidth, previewWidth, previewHeight }. Measured once, on the window's own labels, Reset button and
-- preview, which get the chosen language's texts back before anything is drawn.
local reference

local function MeasureReference()
	local labelWidth = 0
	for _, row in ipairs(rowParts) do
		row.label:SetText(RowLabel(row.kind, REFERENCE_LANGUAGE))
		labelWidth = math.max(labelWidth, row.label:GetUnboundedStringWidth())
		row.label:SetText(RowLabel(row.kind))
	end
	local reset = rowParts[1].reset
	FitButton(reset, Text("RESET", "Reset", REFERENCE_LANGUAGE))
	local resetWidth = reset:GetWidth()
	FitButton(reset, Text("RESET", "Reset"))

	local previewWidth, previewHeight = FillPreview(REFERENCE_LANGUAGE, true)
	reference = {
		rowsWidth = ROW_LEFT + labelWidth + ROW_RIGHT + resetWidth,
		previewWidth = previewWidth,
		previewHeight = previewHeight,
	}
end

-- Sizes the window to what it shows: the colors panel to its longest row in any tab, so no stat name is cut
-- off, and the window to that panel, the preview (`previewPanelWidth` and `previewContentHeight`, from
-- FillPreview), the rows above them and the preview's height. The panels keep at least their reference size.
local function FitWindow(previewPanelWidth, previewContentHeight)
	local labelWidth, resetWidth = 0, 0
	for _, row in ipairs(rowParts) do
		labelWidth = math.max(labelWidth, row.label:GetUnboundedStringWidth())
		resetWidth = math.max(resetWidth, row.reset:GetWidth())
	end
	local rowsWidth = math.max(reference.rowsWidth, ROW_LEFT + labelWidth + ROW_RIGHT + resetWidth)
	local colorsWidth = SCROLL_LEFT + rowsWidth + SCROLL_BAR_SPACE
	colorRows:SetWidth(rowsWidth)
	colorsPanel:SetWidth(colorsWidth)

	-- The tab's checkbox with the longest of its labels, so switching tabs doesn't resize the window
	local compactWidth = 0
	for _, tab in ipairs(ns.SETTINGS_TABS) do
		compactCheckbox.Text:SetText(tab.compactLabel)
		compactWidth = math.max(compactWidth, compactCheckbox.Text:GetUnboundedStringWidth())
	end
	compactCheckbox.Text:SetText(ns.SETTINGS_TABS[selectedTab].compactLabel)
	local widestTopRow = math.max(
		topRows.keyLabel:GetUnboundedStringWidth() + DROPDOWN_GAP + keyDropdown:GetWidth(),
		topRows.languageLabel:GetUnboundedStringWidth()
			+ DROPDOWN_GAP
			+ topRows.languageDropdown:GetWidth()
			+ MINIMAP_CHECKBOX_GAP
			+ minimapCheckbox:GetWidth()
			+ minimapCheckbox.Text:GetUnboundedStringWidth(),
		topRows.help:GetUnboundedStringWidth(),
		compactCheckbox:GetWidth() + compactWidth,
		splitCheckbox:GetWidth() + splitCheckbox.Text:GetUnboundedStringWidth()
	)
	local topRowsWidth = TOP_ROWS_LEFT + widestTopRow + SIDE_MARGIN
	local previewWidth = math.max(reference.previewWidth, previewPanelWidth)
	local panelsWidth = 2 * SIDE_MARGIN + colorsWidth + PANEL_GAP + previewWidth
	local previewHeight = PREVIEW_TOP + math.max(reference.previewHeight, previewContentHeight) + PREVIEW_MARGIN
	local width = math.max(MIN_WIDTH, topRowsWidth, panelsWidth)
	local height = math.max(MIN_HEIGHT, TOP_HEIGHT + previewHeight + BOTTOM_HEIGHT)
	local actualPreviewWidth = width - 2 * SIDE_MARGIN - colorsWidth - PANEL_GAP
	totemScrollChild:SetWidth(actualPreviewWidth - SCROLL_LEFT - SCROLL_BAR_SPACE)
	frame:SetSize(width, height)
	-- The tabs extend below the frame. Include them in both the scale and the screen bounds, so they stay
	-- visible on a small screen (a large UI scale) and when the window is dragged to the bottom edge.
	local tabsBelow = 0
	for _, tab in ipairs(frame.Tabs) do
		tabsBelow = math.max(tabsBelow, tab:GetHeight() - TAB_TOP)
	end
	frame:SetClampRectInsets(0, 0, 0, -tabsBelow)
	frame:SetScale(math.min(1, UIParent:GetWidth() / width, UIParent:GetHeight() / (height + tabsBelow)))
end

-- The preview shows the sections that are open, and the window fits it. A color change or totem accordion toggle
-- keeps every size (`keepSize`) and only rebuilds the shown tab's visible preview: the color picker changes the
-- color on every move.
local function RefreshPreview(keepSize)
	if not (previewPanel and frame:IsShown()) then
		return
	end
	if not reference then
		MeasureReference()
	end
	if keepSize then
		FillPreview(nil, false, true)
	else
		local panelWidth, contentHeight = FillPreview()
		FitWindow(panelWidth, contentHeight)
	end
end

local function RefreshSwatches()
	for kindKey, swatch in pairs(swatches) do
		local color = ns.charDb.colors[kindKey]
		swatch:SetColorRGB(color.r, color.g, color.b)
	end
end

local function ApplyColor(kindKey, r, g, b)
	local color = ns.charDb.colors[kindKey]
	color.r, color.g, color.b = r, g, b
	swatches[kindKey]:SetColorRGB(r, g, b)
end

local function SetColor(kindKey, r, g, b)
	ApplyColor(kindKey, r, g, b)
	RefreshPreview(true)
end

-- swatchFunc runs on every change in the picker, which is what makes the preview live
local function OpenColorPicker(kindKey)
	local element = totemElementByKey[kindKey]
	if element and not expandedTotemElements[element] then
		expandedTotemElements[element] = true
		RefreshPreview(true)
	end
	local color = ns.charDb.colors[kindKey]
	ColorPickerFrame:SetupColorPickerAndShow({
		r = color.r,
		g = color.g,
		b = color.b,
		swatchFunc = function()
			SetColor(kindKey, ColorPickerFrame:GetColorRGB())
		end,
		cancelFunc = function(previous)
			SetColor(kindKey, previous.r, previous.g, previous.b)
		end,
	})
	ns.ShowClassPalette()
end

local function ResetColor(kindKey)
	local default = ns.GetDefaultColor(kindKey)
	SetColor(kindKey, default.r, default.g, default.b)
end

local function CreateHeader(parent, globalName, fallback)
	local header = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	header:SetPoint("TOPLEFT", HEADER_LEFT, -HEADER_TOP)
	Translate(header, function()
		return Text(globalName, fallback)
	end)
end

-- A collapsible section header built from Blizzard's three-slice header template
local function CreateSectionHeader(parent, OnClick, GetLabel)
	local header = CreateFrame("Button", nil, parent, "ListHeaderThreeSliceTemplate")
	header:SetHeight(SECTION_HEADER_HEIGHT)
	header:SetClickHandler(OnClick)
	Translate(header.Name, GetLabel)
	return header
end

-- Keeps a preview tooltip in the window's strata (below the DIALOG color picker) and above its inset panel
local function StylePreviewTooltip(tooltip, panel)
	tooltip:SetFrameStrata(frame:GetFrameStrata())
	tooltip:SetFrameLevel(panel:GetFrameLevel() + PREVIEW_LEVEL_OFFSET)
end

local function CreateColorRow(parent, kind, y)
	local center = y - ROW_HEIGHT / 2
	local swatch = CreateFrame("Button", nil, parent, "ColorSwatchTemplate")
	swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
	swatch:SetPoint("LEFT", parent, "TOPLEFT", SWATCH_LEFT, center)
	swatch:SetScript("OnClick", function()
		OpenColorPicker(kind.key)
	end)
	swatches[kind.key] = swatch

	local reset = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	reset:SetHeight(RESET_HEIGHT)
	reset:SetPoint("RIGHT", parent, "TOPRIGHT", -RESET_RIGHT, center)
	Translate(reset, function()
		return Text("RESET", "Reset")
	end, FitButton)
	reset:SetScript("OnClick", function()
		ResetColor(kind.key)
	end)

	-- Between the swatch and the button. FitWindow makes room for the longest name, so none is cut off.
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", swatch, "RIGHT", LABEL_GAP_LEFT, 0)
	label:SetPoint("RIGHT", reset, "LEFT", -LABEL_GAP_RIGHT, 0)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	Translate(label, function()
		return RowLabel(kind)
	end)
	table.insert(rowParts, { kind = kind, label = label, reset = reset })
end

-- Stacks the shown tab's sections: each header under the previous section's rows, or under its header when
-- that section is collapsed. The only section of a tab has no header (ns.IsCollapsible). Other tabs' sections
-- hide. The scroll child takes their height.
local function LayoutSections()
	local height, above = 0, nil
	-- Anchors a region under the previous one, `gap` below it, or at the top
	local function Stack(region, gap)
		region:ClearAllPoints()
		if above then
			region:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
			region:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -gap)
			height = height + gap
		else
			region:SetPoint("TOPLEFT")
			region:SetPoint("TOPRIGHT")
		end
		above = region
	end

	for _, section in ipairs(sections) do
		local shown = section.group.tab == SelectedTabKey()
		local titled = shown and ns.IsCollapsible(section.group.key)
		local collapsed = IsCollapsed(section.group.key)
		section.header:SetShown(titled)
		section.header:UpdateCollapsedState(collapsed)
		section.body:SetShown(shown and not collapsed)
		if titled then
			Stack(section.header, SECTION_GAP)
			height = height + SECTION_HEADER_HEIGHT
		end
		if shown and not collapsed then
			Stack(section.body, 0)
			height = height + section.bodyHeight
		end
	end
	colorRows:SetHeight(height)
end

local function ToggleSection(groupKey)
	ns.db.collapsedSections[groupKey] = not IsCollapsed(groupKey) or nil
	LayoutSections()
	RefreshPreview()
end

-- A section: a header titled with Blizzard's name for it, which collapses and expands it, over its kinds'
-- rows in COLOR_KINDS order
local function CreateColorSection(group)
	local header = CreateSectionHeader(colorRows, function()
		ToggleSection(group.key)
	end, function()
		return Text(group.labelGlobal, group.label) .. (group.labelSuffix or "")
	end)

	-- LayoutSections places it
	local body = CreateFrame("Frame", nil, colorRows)
	local y = 0
	for _, kind in ipairs(ns.COLOR_KINDS) do
		if kind.group == group.key then
			CreateColorRow(body, kind, y)
			y = y - ROW_HEIGHT
		end
	end
	body:SetHeight(-y)
	table.insert(sections, { group = group, header = header, body = body, bodyHeight = -y })
end

-- A label and a dropdown whose options are { text, value } radio entries
local function CreateDropdownRow(text, width)
	local label = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetText(text)

	local dropdown = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(width)
	dropdown:SetPoint("LEFT", label, "RIGHT", DROPDOWN_GAP, 0)
	return label, dropdown
end

-- The key options are Blizzard's key names, so the menu is built again when the language changes
local function SetupKeyMenu()
	local options = {}
	for _, option in ipairs(ns.ORIGINAL_TEXT_KEYS) do
		table.insert(options, { Text(option.labelGlobal, option.label), option.key })
	end
	MenuUtil.CreateRadioMenu(keyDropdown, function(key)
		return ns.db.originalTextKey == key
	end, function(key)
		ns.db.originalTextKey = key
	end, unpack(options))
end

local function CreateOriginalTextRow()
	local label
	label, keyDropdown = CreateDropdownRow("Show original text while holding", KEY_DROPDOWN_WIDTH)
	label:SetPoint("TOPLEFT", TOP_ROWS_LEFT, -KEY_ROW_TOP)

	local help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -HELP_GAP)
	help:SetText("Hold the key over an item to see its original text. Shift also compares items.")
	topRows.keyLabel, topRows.help = label, help
	return help
end

-- The client's language first, then the bundled ones its font can show (ns.GetOfferedLanguages)
local function LanguageOptions()
	local client = GetLocale()
	local options = { { LocaleUtil.GetLocaleDisplayName(client), "CLIENT" } }
	for _, locale in ipairs(ns.GetOfferedLanguages(client)) do
		if locale ~= client then
			table.insert(options, { LocaleUtil.GetLocaleDisplayName(locale), locale })
		end
	end
	return options
end

local function SetLanguage(language)
	ns.db.language = language
	for _, entry in ipairs(translated) do
		ApplyText(entry)
	end
	SetupKeyMenu()
	RefreshPreview()
	ns.RefreshTooltips()
end

-- A checkbox, with the addon's own English
local function CreateCheckbox()
	local checkbox = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	checkbox:SetSize(CHECKBOX_SIZE, CHECKBOX_SIZE)
	checkbox.Text:SetFontObject("GameFontNormal")
	return checkbox
end

local function CreateLanguageRow(above)
	local label, dropdown = CreateDropdownRow("Language", LANGUAGE_DROPDOWN_WIDTH)
	label:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -LANGUAGE_GAP)
	topRows.languageLabel, topRows.languageDropdown = label, dropdown
	MenuUtil.CreateRadioMenu(dropdown, function(language)
		return ns.GetLanguage() == language
	end, SetLanguage, unpack(LanguageOptions()))

	minimapCheckbox = CreateCheckbox()
	minimapCheckbox:SetPoint("LEFT", dropdown, "RIGHT", MINIMAP_CHECKBOX_GAP, 0)
	minimapCheckbox.Text:SetText("Show minimap button")
	minimapCheckbox:SetScript("OnClick", function(checkbox)
		ns.db.minimap.show = checkbox:GetChecked()
		ns.UpdateMinimapButtonVisibility()
	end)
	return label
end

-- Shows the selected tab's settings: its name, its checkbox's label and state, and the spell power split in the
-- combat tab
local function ShowTabSettings()
	local tab = ns.SETTINGS_TABS[selectedTab]
	tabTitle:SetText(Text(tab.labelGlobal, tab.label))
	compactCheckbox.Text:SetText(tab.compactLabel)
	compactCheckbox:SetChecked(ns.IsCompacting(ns.charDb, tab.key))
	splitCheckbox:SetChecked(ns.charDb.splitSpellPower)
	splitCheckbox:SetShown(tab.spellPowerSplit == true)
end

-- The shown tab's settings, under the window's own: Blizzard's divider from its Options window across the window,
-- then the tab's name over its checkboxes. Whether its lines are compacted in the tooltips, and in the combat tab
-- the spell power split (its own line, the default, or spell damage and healing lines). ShowTabSettings gives
-- them the tab's name, labels and states.
local function CreateTabSettings()
	local divider = frame:CreateTexture(nil, "ARTWORK")
	divider:SetAtlas("Options_HorizontalDivider", true)
	divider:SetPoint("TOPLEFT", SIDE_MARGIN, -DIVIDER_TOP)
	divider:SetPoint("TOPRIGHT", -SIDE_MARGIN, -DIVIDER_TOP)

	tabTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	tabTitle:SetPoint("TOPLEFT", SIDE_MARGIN + TAB_SETTINGS_LEFT, -TAB_TITLE_TOP)
	Translate(tabTitle, function()
		local tab = ns.SETTINGS_TABS[selectedTab]
		return Text(tab.labelGlobal, tab.label)
	end)

	compactCheckbox = CreateCheckbox()
	compactCheckbox:SetPoint("TOPLEFT", SIDE_MARGIN + TAB_SETTINGS_LEFT - CHECKBOX_INSET, -TAB_CHECKBOXES_TOP)
	-- The click has already toggled the box
	compactCheckbox:SetScript("OnClick", function(checkbox)
		ns.charDb.disabledTabs[ns.SETTINGS_TABS[selectedTab].key] = not checkbox:GetChecked() or nil
		ns.RefreshTooltips()
	end)

	splitCheckbox = CreateCheckbox()
	splitCheckbox:SetPoint("TOPLEFT", compactCheckbox, "BOTTOMLEFT", 0, -CHECKBOX_GAP)
	splitCheckbox.Text:SetText("Split spell power into spell damage and spell healing when both values are the same")
	splitCheckbox:SetScript("OnClick", function(checkbox)
		ns.charDb.splitSpellPower = checkbox:GetChecked()
		RefreshPreview()
		ns.RefreshTooltips()
	end)
end

-- The color sections scroll inside the panel: they are taller than the window. FitWindow sets its width.
local function CreateColorsPanel()
	colorsPanel = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
	colorsPanel:SetPoint("TOPLEFT", SIDE_MARGIN, -TOP_HEIGHT)
	colorsPanel:SetPoint("BOTTOMLEFT", SIDE_MARGIN, BOTTOM_HEIGHT)
	CreateHeader(colorsPanel, "COLORS", "Colors")

	local scrollFrame = CreateFrame("ScrollFrame", nil, colorsPanel, "ScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", SCROLL_LEFT, -SCROLL_TOP)
	scrollFrame:SetPoint("BOTTOMRIGHT", -SCROLL_BAR_SPACE, SCROLL_BOTTOM)
	colorRows = CreateFrame("Frame", nil, scrollFrame)
	for _, group in ipairs(ns.COLOR_GROUPS) do
		CreateColorSection(group)
	end
	scrollFrame:SetScrollChild(colorRows)

	-- Only the shown tab's colors
	local resetShown = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	resetShown:SetHeight(RESET_ALL_HEIGHT)
	resetShown:SetPoint("BOTTOMLEFT", SIDE_MARGIN, RESET_ALL_BOTTOM)
	Translate(resetShown, function()
		return "Reset these colors"
	end, FitButton)
	resetShown:SetScript("OnClick", function()
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if kindTabs[kind.key] == SelectedTabKey() then
				local default = ns.GetDefaultColor(kind.key)
				ApplyColor(kind.key, default.r, default.g, default.b)
			end
		end
		RefreshPreview(true)
	end)
end

local function CreatePreviewPanel()
	previewPanel = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
	previewPanel:SetPoint("TOPLEFT", colorsPanel, "TOPRIGHT", PANEL_GAP, 0)
	previewPanel:SetPoint("BOTTOMRIGHT", -SIDE_MARGIN, BOTTOM_HEIGHT)
	CreateHeader(previewPanel, "PREVIEW", "Preview")

	for _, spec in ipairs(SINGLE_PREVIEWS) do
		local tooltip = CreateFrame("GameTooltip", spec.frameName, previewPanel, "GameTooltipTemplate")
		StylePreviewTooltip(tooltip, previewPanel)
		previewTooltips[spec.tab] = tooltip
	end

	totemScrollFrame = CreateFrame("ScrollFrame", nil, previewPanel, "ScrollFrameTemplate")
	totemScrollFrame:SetPoint("TOPLEFT", SCROLL_LEFT, -PREVIEW_TOP)
	totemScrollFrame:SetPoint("BOTTOMRIGHT", -SCROLL_BAR_SPACE, SCROLL_BOTTOM)
	totemScrollChild = CreateFrame("Frame", nil, totemScrollFrame)
	totemScrollFrame:SetScrollChild(totemScrollChild)
	local totemIndex = 0
	for _, element in ipairs(ns.TOTEM_ELEMENTS) do
		local header = CreateSectionHeader(totemScrollChild, function()
			expandedTotemElements[element.key] = not expandedTotemElements[element.key] or nil
			RefreshPreview(true)
		end, function()
			return Text(element.labelGlobal, element.label)
		end)
		local cards = {}
		for _, kind in ipairs(ns.COLOR_KINDS) do
			if kind.element == element.key then
				totemElementByKey[kind.key] = element.key
				for _, sample in ipairs(ns.GetKindSamples(kind)) do
					totemIndex = totemIndex + 1
					local tooltip = CreateFrame(
						"GameTooltip",
						"StatsTrimmerTotemPreviewTooltip" .. totemIndex,
						totemScrollChild,
						"GameTooltipTemplate"
					)
					StylePreviewTooltip(tooltip, previewPanel)
					table.insert(cards, { kind = kind, sample = sample, tooltip = tooltip })
				end
			end
		end
		table.insert(totemGroups, { element = element, header = header, cards = cards })
	end
end

-- Shows the selected tab: its tab button, its settings, its sections and its preview
local function ShowSelectedTab()
	PanelTemplates_SetTab(frame, selectedTab)
	ShowTabSettings()
	LayoutSections()
	RefreshPreview()
end

-- Blizzard's tabs under the window, as in its inspect window: one per SETTINGS_TABS entry, named with Blizzard's
-- text for it
local function CreateTabs()
	for index, tab in ipairs(ns.SETTINGS_TABS) do
		local button = CreateFrame("Button", "$parentTab" .. index, frame, "PanelTabButtonTemplate")
		button:SetID(index)
		Translate(button, function()
			return Text(tab.labelGlobal, tab.label)
		end, FitTab)
		button:SetScript("OnClick", function(self)
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			selectedTab = self:GetID()
			ShowSelectedTab()
		end)
		if index == 1 then
			button:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", TAB_LEFT, TAB_TOP)
		end
	end
	-- Anchors each tab after the previous one
	PanelTemplates_SetNumTabs(frame, #ns.SETTINGS_TABS)
end

local function CreateWindow()
	frame = CreateFrame("Frame", "StatsTrimmerOptionsFrame", UIParent, "PortraitFrameTemplate")
	frame:Hide()
	frame:SetSize(MIN_WIDTH, MIN_HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetTitle("Stats Trimmer")
	frame:SetPortraitToAsset(ns.ICON)
	-- Plain Hide: this window isn't managed by the UI panel system
	frame.CloseButton:SetScript("OnClick", function()
		frame:Hide()
	end)
	tinsert(UISpecialFrames, frame:GetName())

	CreateLanguageRow(CreateOriginalTextRow())
	CreateColorsPanel()
	CreatePreviewPanel()
	CreateTabSettings()
	CreateTabs()
	for _, entry in ipairs(translated) do
		ApplyText(entry)
	end
	SetupKeyMenu()

	frame:SetScript("OnShow", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		minimapCheckbox:SetChecked(ns.db.minimap.show)
		RefreshSwatches()
		ShowSelectedTab()
	end)
	frame:SetScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
		for _, tooltip in pairs(previewTooltips) do
			tooltip:Hide()
		end
		totemScrollFrame:Hide()
		for _, group in ipairs(totemGroups) do
			group.header:Hide()
			for _, card in ipairs(group.cards) do
				card.tooltip:Hide()
			end
		end
	end)
	frame:RegisterEvent("UI_SCALE_CHANGED")
	frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
	frame:SetScript("OnEvent", function()
		RefreshPreview()
	end)
end

function ns.ShowOptions()
	if not ns.db or not ns.charDb then
		return
	end
	if not frame then
		CreateWindow()
	end
	frame:Show()
	frame:Raise()
end

function ns.ToggleOptions()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		ns.ShowOptions()
	end
end
