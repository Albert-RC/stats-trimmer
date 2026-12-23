-- Game-facing glue: reads the item or spell behind a tooltip line and swaps equip lines, the Use lines of food,
-- potions, elixirs, flasks, scrolls and other consumables, and Shaman totem spell descriptions for compact ones,
-- in the chosen language (Localization.lua)
local _, ns = ...

-- Localized "Equip:" and "Use:" prefixes, provided by the client in every locale
local EQUIP_PREFIX = ITEM_SPELL_TRIGGER_ONEQUIP
local USE_PREFIX = ITEM_SPELL_TRIGGER_ONUSE

-- Link and data lines of the item whose tooltip data is being processed. Mirrors TooltipUtil.GetDisplayedItem,
-- but reads the info being processed instead of the primary one, so appended infos are handled too.
local function GetProcessingItem(tooltip)
	local info = tooltip:GetProcessingTooltipInfo()
	local data = info and info.tooltipData
	if not data or data.type ~= Enum.TooltipDataType.Item then
		return nil
	end
	local link = data.guid and C_Item.GetItemLinkByGUID(data.guid) or data.hyperlink
	return link, data.lines
end

-- Spell ID of the spell or active totem whose tooltip data is being processed. Talent tooltips (GetTraitEntry)
-- are skipped: they keep Blizzard's text so the addon never needs to rebuild Blizzard's talent UI.
local function GetProcessingSpellID(tooltip)
	local info = tooltip:GetProcessingTooltipInfo()
	local data = info and info.tooltipData
	if not data or info.getterName == "GetTraitEntry" then
		return nil
	end
	if data.type == Enum.TooltipDataType.Spell then
		return data.id
	end
	if data.type == Enum.TooltipDataType.Totem then
		local slot = info.getterArgs and info.getterArgs[1]
		if type(slot) == "number" then
			return (select(7, GetTotemInfo(slot)))
		end
	end
end

local function GetCreatureTypeName(id)
	local info = C_CreatureInfo.GetCreatureTypeInfo(id)
	return info and info.name
end

-- Tooltip text can be a secret value, which addon code can't compare or search. The type check comes
-- first so issecretvalue only ever gets a string.
local function IsReadable(text)
	return type(text) == "string" and not issecretvalue(text)
end

-- The item's data lines whose text the rules can read
local function GetReadableLines(lines)
	local readable = {}
	for _, line in ipairs(lines) do
		if IsReadable(line.leftText) then
			table.insert(readable, { leftText = line.leftText })
		end
	end
	return readable
end

local KEY_DOWN_CHECKS = {
	CTRL = IsControlKeyDown,
	ALT = IsAltKeyDown,
	SHIFT = IsShiftKeyDown,
}

-- True while the user holds the key chosen to see the original tooltip text
local function IsShowingOriginal()
	local isKeyDown = ns.db and KEY_DOWN_CHECKS[ns.db.originalTextKey]
	return isKeyDown and isKeyDown() or false
end

-- Blizzard's item tooltips: hovered items, chat links and their comparisons. The player always sees them,
-- even the default-anchored ones, which are owned by UIParent with no anchor like a scanning tooltip.
local PLAYER_TOOLTIPS = {}
for _, name in ipairs({
	"GameTooltip",
	"ItemRefTooltip",
	"ShoppingTooltip1",
	"ShoppingTooltip2",
	"ItemRefShoppingTooltip1",
	"ItemRefShoppingTooltip2",
}) do
	if _G[name] then
		PLAYER_TOOLTIPS[_G[name]] = true
	end
end

-- True for a tooltip another addon fills only to read the item's text: it has no owner, or UIParent or
-- WorldFrame with no anchor. It keeps the original text, which is what that addon expects to read. The
-- tooltips other addons show are owned by the hovered button or row (AtlasLoot, the Dungeon Journal).
local function IsScanningTooltip(tooltip)
	if PLAYER_TOOLTIPS[tooltip] then
		return false
	end
	local owner = tooltip:GetOwner()
	return not owner or ((owner == UIParent or owner == WorldFrame) and tooltip:GetAnchorType() == "ANCHOR_NONE")
end

-- Other addons' own tooltips that showed equip or consumable lines (AtlasLoot's, with its useGameTooltip setting
-- off), so the original-text key rebuilds them too. Blizzard's comparison tooltips follow their main tooltip instead.
local addonTooltips = setmetatable({}, { __mode = "k" })

-- The content (primary info) each tooltip showed such lines in. Not only items show them: a recipe's spell
-- tooltip has the crafted item's lines too (AtlasLoot's SetSpellByID). RefreshData rebuilds the same info, and
-- SetX makes a new one, so a tooltip still shows those lines while its primary info is the one remembered.
local replaceableInfos = setmetatable({}, { __mode = "k" })

-- True for a tooltip of Blizzard's own UI (EmbeddedItemTooltip, the UI widgets' item tooltips): Blizzard's
-- secure code set its global name. Running its owner's OnEnter from addon code would taint it.
local function IsBlizzardTooltip(tooltip)
	local name = tooltip:GetName()
	return name ~= nil and issecurevariable(name)
end

-- True when a line (with `prefix`, if given) of a settings tab's kind (`tabKey`) may be replaced: its text can be
-- read and the player sees the tooltip. Remembers the tooltips that show such lines, and what in, which the
-- original-text key rebuilds; while it is held, or while the tab's checkbox is cleared, nothing is replaced.
local function CanReplace(tooltip, text, prefix, tabKey)
	if not IsReadable(text) or (prefix and text:sub(1, #prefix) ~= prefix) or IsScanningTooltip(tooltip) then
		return false
	end
	replaceableInfos[tooltip] = tooltip:GetPrimaryTooltipInfo()
	if not PLAYER_TOOLTIPS[tooltip] and not IsBlizzardTooltip(tooltip) then
		addonTooltips[tooltip] = true
	end
	return not IsShowingOriginal() and (ns.charDb == nil or ns.IsCompacting(ns.charDb, tabKey))
end

-- Adds the compact lines in the chosen language. Each line uses the color the user picked for its kind; the
-- original line color is the fallback. Wrap stays off (do not forward lineData.wrapText, which Blizzard sets on
-- verbose paragraphs): compact lines widen the tooltip to fit on one line instead of wrapping.
local function AddCompactLines(tooltip, lineData, lines)
	local colors = ns.charDb and ns.charDb.colors or {}
	local fallback = lineData.leftColor or NORMAL_FONT_COLOR
	for _, line in ipairs(ns.InLanguage(lines)) do
		local color = colors[line.kind]
		if color then
			tooltip:AddLine(line.text, color.r, color.g, color.b)
		else
			local r, g, b = fallback:GetRGB()
			tooltip:AddLine(line.text, r, g, b)
		end
	end
end

-- Line pre-calls: returning true keeps the original line out of the tooltip
local function ReplaceEquipLine(tooltip, lineData)
	local text = lineData.leftText
	if not CanReplace(tooltip, text, EQUIP_PREFIX, "combat") then
		return false
	end

	local link, itemLines = GetProcessingItem(tooltip)
	local stats = link and C_Item.GetItemStats(link)
	if not stats then
		return false
	end
	local context = {
		lines = GetReadableLines(itemLines),
		equipPrefix = EQUIP_PREFIX,
		GetCreatureTypeName = GetCreatureTypeName,
		GetStatName = ns.GetClientStatName,
		FoldCase = ns.FoldCase,
		splitSpellPower = ns.charDb and ns.charDb.splitSpellPower,
	}
	local lines = ns.GetReplacement(text, stats, context)
	if not lines then
		return false
	end
	AddCompactLines(tooltip, lineData, lines)
	return true
end

-- Each settings tab of consumables: its data (spell ID -> entry) and the rules for its Use lines, in order
local USE_TABS = {
	{ key = "food", data = "FOODS", replacement = "GetFoodReplacement" },
	{ key = "alchemy", data = "ALCHEMY", replacement = "GetAlchemyReplacement" },
	{ key = "misc", data = "MISC", replacement = "GetMiscReplacement" },
}

-- A consumable's Use line: its spell's ID says which food (ns.FOODS), potion, elixir or flask (ns.ALCHEMY), or
-- scroll or other consumable (ns.MISC) it is
local function ReplaceUseLine(tooltip, lineData)
	local spellID = lineData.spellID
	if type(spellID) ~= "number" or issecretvalue(spellID) then
		return false
	end
	local tab, entry
	for _, candidate in ipairs(USE_TABS) do
		entry = ns[candidate.data][spellID]
		if entry then
			tab = candidate
			break
		end
	end
	-- ConsumableRules.lua is new in the .toc (it was FoodRules.lua): right after the update, /reload runs with
	-- FoodData.lua but without it until the client restarts
	local text = lineData.leftText
	if not tab or not ns[tab.replacement] or not CanReplace(tooltip, text, USE_PREFIX, tab.key) then
		return false
	end

	local context = {
		usePrefix = USE_PREFIX,
		cooldownFormat = ns.GetClientText("ITEM_COOLDOWN_TOTAL"),
		secondsFormat = ns.GetClientText("SECONDS_ABBR"),
		minutesFormat = ns.GetClientText("MINUTES_ABBR"),
	}
	local lines = ns[tab.replacement](text, entry, context)
	if not lines then
		return false
	end
	AddCompactLines(tooltip, lineData, lines)
	return true
end

-- A Shaman totem's spell description, in spell, action bar, totem bar, trainer, link and active-totem tooltips
local function ReplaceSpellLine(tooltip, lineData)
	local spellID = GetProcessingSpellID(tooltip)
	if type(spellID) ~= "number" or issecretvalue(spellID) then
		return false
	end
	local entry = ns.TOTEMS[spellID]
	local text = lineData.leftText
	-- TotemRules.lua is new in the .toc: right after the update, /reload runs without it until the client restarts
	if not entry or not ns.GetTotemReplacement or not CanReplace(tooltip, text, nil, "totems") then
		return false
	end
	local lines = ns.GetTotemReplacement(text, entry)
	if not lines then
		return false
	end
	AddCompactLines(tooltip, lineData, lines)
	return true
end

-- In Forever, equip lines arrive with type None, not ItemSpellTriggerOnEquip. Use lines arrive as
-- ItemSpellTriggerOnUse, with their spell's ID, and spell descriptions arrive as SpellDescription.
TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.None, ReplaceEquipLine)
TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.ItemSpellTriggerOnUse, ReplaceUseLine)
TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.SpellDescription, ReplaceSpellLine)

-- How many lines each tooltip had right after its data was processed, other addons' tooltip post-calls
-- included. Rebuilding from the data only runs those again: lines added later with AddLine would be lost.
local processedLineCounts = {}

local function RecordProcessedLines(tooltip)
	processedLineCounts[tooltip] = tooltip:NumLines()
end

-- True for another addon's frame under the mouse that shows its tooltip from OnEnter, so running it again
-- rebuilds the whole tooltip. Blizzard's item buttons with UpdateTooltip rebuild theirs by themselves every
-- 0.2 s, and protected frames aren't run from addon code.
local function CanEnterAgain(owner)
	return owner ~= nil
		and not owner.UpdateTooltip
		and not owner:IsProtected()
		and owner:IsMouseOver()
		and owner:GetScript("OnEnter") ~= nil
end

-- True for a tooltip of an item, or one still showing the content the pre-calls saw replaceable lines in (a
-- recipe's or totem's spell tooltip)
local function ShowsReplaceableLines(tooltip)
	if tooltip:IsTooltipType(Enum.TooltipDataType.Item) then
		return true
	end
	local info = replaceableInfos[tooltip]
	return info ~= nil and info == tooltip:GetPrimaryTooltipInfo()
end

-- Rebuilds a shown item, recipe or totem tooltip so it switches between original and compact text at once:
-- - GameTooltip whose owner has UpdateTooltip (action bar, totem bar, bag and character buttons) is left alone:
--   Blizzard's secure GameTooltip_OnUpdate calls UpdateTooltip every 0.2 s. Active totem tooltips (TotemFrame)
--   are left alone too: TotemButtonMixin:OnUpdate calls SetTotem every frame. Leaving both alone avoids tainting
--   GameTooltip's update state.
-- - from its data (RefreshData), when nothing was added after it (SpellBook, Trainer, recipes, ItemRefTooltip,
--   other items). That re-runs the line pre-calls on the original data (they never change it); comparison
--   tooltips follow their main tooltip.
-- - by its owner, as when the mouse enters it again, when another addon added lines after the data
--   (AtlasLoot's drop rate, DungeonJournal's source): only that addon can add them again.
-- Otherwise it is left as it is, and switches the next time it is built. `entered` holds the owners already
-- run: an addon's main and comparison tooltips can share one, which rebuilds both.
local function RefreshTooltip(tooltip, entered)
	if not (tooltip:IsShown() and ShowsReplaceableLines(tooltip)) then
		return
	end
	local owner = tooltip:GetOwner()
	if
		tooltip == GameTooltip
		and ((owner and owner.UpdateTooltip) or tooltip:IsTooltipType(Enum.TooltipDataType.Totem))
	then
		return
	end
	if tooltip:NumLines() == processedLineCounts[tooltip] then
		tooltip:RefreshData()
	elseif not entered[owner] and CanEnterAgain(owner) then
		entered[owner] = true
		ExecuteFrameScript(owner, "OnEnter")
	end
end

-- Rebuilds the shown item, recipe and totem tooltips, e.g. after a setting changed what their lines look like
function ns.RefreshTooltips()
	local entered = {}
	RefreshTooltip(GameTooltip, entered)
	RefreshTooltip(ItemRefTooltip, entered)
	-- Listed first: an owner run here can show a tooltip new to addonTooltips, which pairs can't take
	local tooltips = {}
	for tooltip in pairs(addonTooltips) do
		table.insert(tooltips, tooltip)
	end
	for _, tooltip in ipairs(tooltips) do
		RefreshTooltip(tooltip, entered)
	end
end

hooksecurefunc(GameTooltip, "ProcessInfo", RecordProcessedLines)
hooksecurefunc(ItemRefTooltip, "ProcessInfo", RecordProcessedLines)

local modifierWatcher = CreateFrame("Frame")
modifierWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
modifierWatcher:SetScript("OnEvent", function(_, _, key)
	if ns.db and ns.IsOriginalTextEventKey(ns.db.originalTextKey, key) then
		ns.RefreshTooltips()
	end
end)
