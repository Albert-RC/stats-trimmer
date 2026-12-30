# Development guide

Stats Trimmer is an addon for Blizzard's official **WoW: Forever** client (`## Interface: 16001`, Lua 5.1). Forever runs on the modern addon framework: its API matches neither 1.12-era vanilla tutorials nor Retail, so knowledge from either is unreliable here.

All code, comments, in-game strings and docs are written in English.

## What it does

It rewrites the verbose green **Equip:** lines of item tooltips into compact ones:

```
Equip: Increases damage and healing done by magical spells and effects by up to 2.
```

becomes

```
+2 spell power
```

or, with the spell power split setting, two lines: `+2 spell damage` and `+2 spell healing`.

It also rewrites the **Use:** line of food and drink:

```
Use: Restores 530 health over 24 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 10 Attack Power for 15 min. Additionally, experience gained from kills is increased by 5%. (1 Sec Cooldown)
```

becomes

```
+530 health (24 sec)
+10 attack power (well fed, 15 min)
+5% experience gained from kills
```

and the **Use:** line of flasks, elixirs and potions:

```
Use: Increases the player's maximum health by 1,200 for 2 hrs. You can only have the effect of one flask at a time. This effect persists through death.
```

becomes

```
+1200 health (2 hrs)
```

and the **Use:** line of scrolls and other consumables (R.O.I.D.S., Rumsey Rum):

```
Use: Increases Stamina by 10 for 15 min and gets you drunk to boot!
```

becomes

```
+10 stamina (15 min) and gets you drunk to boot!
```

and the description of Shaman totem spells (the 12 buff totem families plus Searing Totem and Magma Totem):

```
Summons a Strength of Earth Totem with 5 health at the feet of the caster.  The totem increases the strength of party or raid members within 30 yards by 53.  Lasts 5 min.
```

becomes

```
+53 strength
5 health
Raid
30 yd
5 min
```

- Every stat line starts with `+` (or `-` for damage-reduction totems, and no sign for offensive damage totems like `40-54 fire damage` and `73 fire damage (2 sec)`): it shows what the item or totem adds to the stat, like Blizzard's item comparison. Windfury's proc line adds a chance prefix (`20%: +1 extra attacks`), and totem metadata lines (`5 health`, `Raid`, `30 yd`, `5 min`) stand on their own. The original "up to" describes spell coefficients (how much of the bonus each spell gets), not the stat itself.
- The original line must be recognized in **every client locale**, so nothing may match English text only.
- The compact lines use Blizzard's own stat names, in lowercase, in the language chosen in the addon (the client's by default): `+10 daño con hechizos` on esES, `+10 spell damage` in English. German keeps Blizzard's capitals, as its nouns are capitalized: `+10 Zauberschaden`. MP5 and HP5 read the same in every language. See [Localization](#localization).

## Repository layout

- `StatsTrimmer/`: the addon. Only this folder reaches the game. Its name, the `.toc` base name and the folder name in `Interface\AddOns` must match exactly.
- `spec/`: unit tests (`*_spec.lua`), the test runner, helpers and the fake WoW API. `spec/generators/` has the generators' specs and `spec/fixtures/` their CSV fixtures and the fake ruRU client's strings.
- `scripts/`: `test.ps1`, `coverage.ps1`, `test-generators.ps1`, `test-release.sh`, `package.ps1`, `publish-release.sh`, and the data generators `update-locales.ps1`, `update-consumables.ps1` and `update-totems.ps1`. The generators dot-source `GeneratorCommon.ps1`, the code they share: reading the tables (downloaded into a temporary folder of their own, or from `-From`), spell effects and durations, Lua values, the check that a result keeps what the file it replaces had, and writing a generated file (UTF-8 without BOM, LF, StyLua).
- `docs/`: this guide, the CurseForge description (`docs/curseforge/StatsTrimmer.md`) and code reviews (`REVIEW-<date>.md`, each with the commit it reviewed).
- `.github/workflows/`: CI and releases (see [CI and releases](#ci-and-releases)).
- Root tooling: `.luacheckrc`, `.luacov`, `stylua.toml`, `.vscode/`.

## Setup

1. Link the addon folder into the Forever client with a directory junction (in `cmd`), so edits reach the game directly:

   ```bat
   mklink /J "<WoW>\_forever_\Interface\AddOns\StatsTrimmer" "<repo>\StatsTrimmer"
   ```

   `rmdir "<WoW>\_forever_\Interface\AddOns\StatsTrimmer"` removes the link without touching the code. Forever moved from `_classic_beta_` to `_forever_` with build 1.60.1.70938 (November 2026), with its own `Interface` and `WTF`: a junction in `_classic_beta_` no longer reaches the game. Other folders under `<WoW>` (`_retail_`, `_classic_era_`, …) are different game versions.
2. Tools:
   - [StyLua](https://github.com/JohnnyMorganz/StyLua), for formatting.
   - [Luacheck](https://github.com/lunarmodules/luacheck), for static analysis.
   - LuaJIT 2.1 (`winget install --id DEVCOM.LuaJIT -e`), to run the tests.
   - [LuaCov](https://github.com/lunarmodules/luacov) 0.17.0 (pure Lua) for coverage. Copy its `src/` folder to `%LOCALAPPDATA%\Programs\luacov`, or pass another one with `coverage.ps1 -LuaCov <folder>`.
3. VS Code extensions: `sumneko.lua`, `ketho.wow-api`, `JohnnyMorganz.stylua` (see `.vscode/extensions.json`).
4. In game: [BugSack](https://github.com/funkydude/BugSack) and !BugGrabber capture Lua errors.

## Commands

```
stylua --check .        # format check (stylua . to fix)
luacheck .              # static analysis; luacheck <file> for one file
./scripts/test.ps1      # unit tests (spec/*_spec.lua)
./scripts/coverage.ps1  # tests under LuaCov; fails if hand-written StatsTrimmer/ line coverage < 95%
./scripts/test-generators.ps1  # the generators on spec/fixtures, no network
bash scripts/test-release.sh   # publish-release.sh against stand-ins for git and gh
./scripts/package.ps1   # release zip and notes for the .toc version, in .release/
luajit spec/runner.lua spec/rules_spec.lua   # a single spec file
```

Workflow: edit, run the checks above, then test in game.
- `/reload` picks up edits to existing Lua files.
- A full client restart is needed for a new addon, files added to or renamed in the `.toc`, and `.toc` metadata changes.
- Debugging: BugSack (`/bugsack`), `/console scriptErrors 1`, `/etrace`, `/fstack`, `/run print(GetBuildInfo())`.

## Architecture

SavedVariables: `StatsTrimmerDB`, available as `ns.db` after `ADDON_LOADED`. Per-character settings (`colors`, `splitSpellPower` and `disabledTabs`) live inside `StatsTrimmerDB.characters["Name - Realm"]`, available as `ns.charDb` once the character's name and realm are known (on `ADDON_LOADED`, or on `PLAYER_LOGIN` if either isn't ready yet). User decision (2026-12-22): store per-character settings inside the account-wide `StatsTrimmerDB` rather than `SavedVariablesPerCharacter`, so future features can copy colors between characters without another migration; keep `originalTextKey`, `language`, `collapsedSections` and `minimap` account-wide; seed each character's first login from any legacy top-level `colors`, `splitSpellPower` and `disabledTabs` without deleting the legacy fields. Files share state through the addon namespace (`local _, ns = ...`, functions exported as `ns.Name`), never through globals. Pure files (no WoW API) are kept apart so they can be unit tested.

The `.toc` loads these files in order:

- `Util.lua`: pure text helpers.
  - `NumbersMatch(text, a, b)` checks that a line's numbers are exactly `{a, b}` and that the line has no percentage.
  - `GetOnlyPercent(text)` reads a lone percentage: the line's only number, and its only percentage.
  - `ExtractNumbers(text)` counts and lists every integer in order after dropping plural escapes (`|4Sec:Sec;`) and joining thousands separators (`1,200`, `2.148`), shared by `ConsumableRules.lua` and `TotemRules.lua`.
  - `RoundOneDecimal(value)` rounds a rate to one decimal place, dropping a trailing `.0` (`27.5`, `483.3`, `25`).
  - `FormatLine(value, percent, name, minus, noSign)` writes a compact line's text (`+10 spell damage`, `+1% golpe`, `-30 physical damage`, `40-54 fire damage`).
  - `FormatPrefix(details)` writes a proc line's prefix (`20%: `) when `procChance` is set.
  - `BuildLineText(value, percent, name, details, detailsText)` assembles prefix, formatted value/name and formatted details, shared by `CompactLine` and `LocalizeLines`.
  - `FormatMeta(meta, GetText)` writes a standalone totem metadata line: health (`5 health`/`5 p. de salud` from `HP_TEMPLATE`, using Blizzard's esMX string for esES as well), scope (`Raid`/`Banda`, `Party`/`Grupo`), range (`30 yd`/`30 m` from `SPELL_RANGE`, stripping any trailing dot), or duration (`5 min`, `12 sec`/`12 s` from `INT_SPELL_DURATION_MIN`/`SEC`).
  - `FormatDetails(details, GetText)` writes what follows a consumable line's stat name: `/s` for a rate, then ` (well fed, 15 min)`, or how long it takes or lasts in its unit, ` (24 sec)`, ` (30 min)`, ` (2 hrs)`, with the words `GetText` gives (see [Food and drink](#food-and-drink) and [Potions, elixirs and flasks](#potions-elixirs-and-flasks)).
  - `ResolvePlural(text, amount)` writes Blizzard's plural escapes in their form for an amount: `"%d |4hour:hrs;"` gives "1 hour" and "2 hrs".
  - `CompactLine(kind, value, name, stats, percent, details)` builds a compact line (see `Rules.lua` below), `StatLine(kind, value, key, percent, details)` one for a single stat named with `ns.ENGLISH_NAMES` (or its untranslated name for `HP5`/`MP5`), `MetaLine(kind, meta)` a standalone totem metadata line, `AppendTotemLines(lines, health, scope, yards, minutes, seconds)` appends health (`kind = nil`), optional scope (`totemRaid` / `totemParty` when `scope` is set), and uncolored range and duration lines (`kind = nil`), and `BuildTotemLines(kind, benefitLine, totem, yards)` assembles an optional Windfury proc line, the benefit line and its metadata lines (shared by `TotemRules.lua` and `Config.lua`). A line without `stats` (MP5, HP5) keeps `name` in every language; only its details are translated.
  - `ns.ENGLISH_NAMES`: the addon's own English for each stat it shows, by the key of Blizzard's name: Blizzard's enUS name, lowercased (`+1% hit`, `+1% critical strike`, `+60 attack power in forms`). The compact lines show it when no language has Blizzard's name, as right after an update. Rules, consumable rules, totem rules, samples and row labels take their English from here; groups of weapon skills and creature types build theirs.
- `Config.lua`: pure settings model.
  - `ns.SETTINGS_TABS`: the window's five tabs, in order, each `{ key, labelGlobal, label, compactLabel, spellPowerSplit }`: combat (`COMBAT`, "Combate"), food and drink (`MINIMAP_TRACKING_VENDOR_FOOD`, "Comida y bebida"), alchemy (`ALCHEMY`, "Alquimia"), misc (`MISCELLANEOUS`, "Miscelánea") and totems (`UNIT_NAME_FRIENDLY_TOTEMS`, "Tótems"). `compactLabel` is the addon's text for the tab's checkbox ("Compact equip lines", "Compact food and drink lines", "Compact flask, elixir and potion lines", "Compact scroll and other consumable lines", "Compact totem lines"). `spellPowerSplit` marks the tab with the spell power split.
  - `ns.IsCompacting(settings, tabKey)`: whether a tab's lines are compacted in the tooltips. Each tab's checkbox turns them on and off (`disabledTabs`, SETTINGS_TABS key -> true while cleared); they are on by default. User decision (2026-10-18): a cleared tab only leaves its lines in the tooltips as they are; its colors and preview stay editable.
  - `ns.COLOR_GROUPS`: the window's twelve color sections, in order, each `{ key, tab, labelGlobal, label, labelSuffix }`: attack (`STAT_CATEGORY_ATTACK`), defense (`STAT_CATEGORY_DEFENSE`), spells (`SPELLS`) and spell schools in the combat tab; food and drink in its own; in the alchemy tab, attributes (`STAT_CATEGORY_ATTRIBUTES`, "Atributos") and the combat tab's four again (`alchemyAttributes`, `alchemyAttack`, `alchemyDefense`, `alchemySpell`, `alchemySchool`); misc in its own (`MISCELLANEOUS`); and totems in its own (`UNIT_NAME_FRIENDLY_TOTEMS`). Blizzard has no name for spell schools, so that title is `DAMAGE` plus the addon's " extra": "Daño extra", "Damage extra".
  - `ns.IsCollapsible(groupKey)`: a section collapses when it shares its tab with others. The only section of a tab has no header: the tab names it.
  - `ns.TOTEM_ELEMENTS`: the four totem element groups for the totems preview accordion (`earth`, `fire`, `water`, `air`), titled with `BINDING_NAME_MULTICASTACTIONBUTTON1..4`, each listing its totem kinds.
  - `ns.COLOR_KINDS`: 77 line kinds, listed section by section, each `{ key, group, label, stat, sample | samples }`. `group` is its section; `stat` names the client's text for the row label, with its `ns.ENGLISH_NAMES` name as the English fallback, or `label` for kinds Blizzard has no single name for (vs type, weapon skills, MP5, HP5, experience); `sample` (or `samples` when several preview cards share a color, as `totemFireDamage` does for Flametongue, Searing and Magma Totems) describes the preview line(s), which `ns.GetKindSamples(kind)`, `ns.GetSampleLine(kind[, sample])` (returning `nil` when a kind has no sample) and `ns.GetSampleLines(kind[, sample])` build (`details` for a consumable or proc/minus/noSign/tick line's; totem kinds return their full 4–6 preview lines, scope kinds `totemParty`/`totemRaid` return `{}`), with its stat's English name unless it gives one.
    - Attack: attack power, attack power vs type, ranged attack power, feral attack power, hit, crit and weapon skills.
    - Defense: defense, dodge, parry, block (%), block value and HP5.
    - Spells: spell power, spell damage, spell healing, spell damage vs type, spell hit, spell crit, spell penetration and MP5.
    - Spell schools: arcane, fire, frost, holy, nature and shadow damage.
    - Food and drink: health, mana, experience, and the stats only Well Fed buffs give: stamina, intellect, strength, agility, spirit and armor. Well Fed attack power, spell damage, healing and crit use their kinds above.
    - Alchemy, kinds of its own (`alchemy*`), for flasks, elixirs and potions: strength, agility, stamina, intellect and spirit (attributes); attack power, attack power vs type and crit (attack); health, armor, spell resistance and HP5 (defense); mana, spell damage, spell healing, spell damage vs type and MP5 (spells); fire, frost, holy, nature and shadow damage. No potion, elixir or flask adds arcane damage alone, so it has no row.
    - Misc, kinds of its own (`misc*`), for scrolls and other consumables: strength, agility, stamina, intellect, spirit and armor, the only stats they add. The stamina sample is Rumsey Rum's, which says it gets you drunk.
    - Totems, kinds of its own (`totem*`), defaulting to Blizzard's spell yellow/gold (`{ r = 1, g = 0.82, b = 0 }`): strength, physical damage, frost resistance, fire damage, fire resistance, HP5, MP5, agility, nature resistance, ranged damage, melee attack power (Windfury), plus `totemParty` ("party" / "grupo") and `totemRaid` ("raid" / "banda") to color target scope separately.
  - `ns.ORIGINAL_TEXT_KEYS`: Ctrl, Alt, Shift, with the client's text for each (`labelGlobal`).
  - The language setting is `language`: `CLIENT` (the default) or a bundled language.
  - `splitSpellPower` (false by default) shows combined spell power as spell damage and spell healing lines instead of its own line.
  - `ns.GetOfferedLanguages(clientLocale)`: the bundled languages a client's font can show. `ns.ResolveLanguage(saved, clientLocale)`: the language the texts are actually shown in (see [Localization](#localization)).
  - Empty `ns.LOCALES`, `ns.LOCALE_STRINGS`, `ns.CLIENT_LOCALE_STRINGS` and `ns.LOCALE_CLASS_NAMES`, which `Locales.lua` replaces, and empty `ns.FOODS`, `ns.ALCHEMY`, `ns.MISC` and `ns.TOTEMS`, which `FoodData.lua`, `AlchemyData.lua`, `MiscData.lua` and `TotemData.lua` replace.
  - `ns.DEFAULTS`: every item and consumable color starts as equip green, every totem color starts as Blizzard spell yellow/gold (`SPELL_GOLD`), the key defaults to Ctrl, the language to the client's, spell power isn't split, no color section is collapsed (`collapsedSections`, COLOR_GROUPS key -> true) and no tab is turned off (`disabledTabs`).
  - `ns.GetCharacterKey(name, realm, allowNameOnly)`: builds `"Name - Realm"` (handling Forever's two-word character names) when both are non-empty strings, returning `nil` before `PLAYER_LOGIN` if the realm isn't known yet, and falling back to `name` alone when `allowNameOnly` is set.
  - `ns.LoadSettings(saved)`: completes and validates the account-wide saved table in place (known key and language, collapsed sections that can collapse, a finite minimap angle and boolean `minimap.show`, and a `characters` table), leaving legacy top-level per-character keys (`colors`, `splitSpellPower`, `disabledTabs`) untouched as read-only seeds without creating them on fresh installs.
  - `ns.LoadCharacterSettings(settings, charKey)`: completes and validates `settings.characters[charKey]` in place (boolean `splitSpellPower`, known `disabledTabs` marked true, colors in 0–1 with obsolete color keys removed). When a character has no entry yet, it creates independent copies seeded from any valid legacy top-level `colors`, `splitSpellPower` and `disabledTabs`, falling back to `ns.DEFAULTS`.
- `Locales.lua`: generated by `scripts/update-locales.ps1` (see [Localization](#localization)). Blizzard's strings in each bundled language: `ns.LOCALES` (menu order), `ns.LOCALE_STRINGS[locale][name]`, `ns.CLIENT_LOCALE_STRINGS[locale][name]` (`KILL_EXPERIENCE` and `DRUNK` for non-Latin clients: `ruRU`, `koKR`, `zhCN`, `zhTW`), and the class names, `ns.LOCALE_CLASS_NAMES[locale][classFile]`.
- `FoodData.lua`, `AlchemyData.lua` and `MiscData.lua`: generated by `scripts/update-consumables.ps1`. `ns.FOODS[spellID]`, `ns.ALCHEMY[spellID]` and `ns.MISC[spellID]`: what each food's, each potion's, elixir's and flask's, and each scroll's and other consumable's Use line shows (see [Food and drink](#food-and-drink), [Potions, elixirs and flasks](#potions-elixirs-and-flasks) and [Scrolls and other consumables](#scrolls-and-other-consumables)).
- `TotemData.lua`: generated by `scripts/update-totems.ps1`. `ns.TOTEMS[spellID]`: each Shaman totem spell's metadata and valid dynamic value bounds (see [Shaman totems](#shaman-totems)).
- `Rules.lua`: pure. Turns the item's stats into claims and decides which equip lines to rewrite (see [Rules](#rules)).
  - `ns.GetReplacement(text, stats, context)` returns a list of compact lines, `{}` to remove the line, or `nil` to keep it.
  - A compact line is `{ kind, text, value, percent, stats }`. `text` is the English line, `kind` is a `COLOR_KINDS` key (the 6 magic schools are listed explicitly in `SCHOOL_KINDS`, while any other `*_DAMAGE_DONE_SHORT` stat besides `SPELL` claims its number without rendering) and `stats` lists the `ITEM_MOD_*_SHORT` keys it shows.
  - `ns.TrustedNames(GetStatName, FoldCase)` makes a stat name getter that leaves out untrusted vs names (see [Creature types](#creature-types)). `context.GetStatName` is one of these, over the client's names.
  - `ns.LocalizeLines(lines, GetText)` rebuilds the lines with the names of a `TrustedNames` getter, consumable details, proc/minus prefixes and standalone totem metadata lines included.
  - `ns.ParseVsStat(key)` splits an `ITEM_MOD_<stat>_VS_<TYPE>_SHORT` key into its stat and creature type, and `ns.GetVsEnglishName(key)` is the addon's English for it: `+180 attack power vs beasts`.
- `ConsumableRules.lua`: pure. `ns.GetFoodReplacement(text, food, context)`, `ns.GetAlchemyReplacement(text, entry, context)` and `ns.GetMiscReplacement(text, entry, context)` return the compact lines of a food's, a potion's, elixir's or flask's, or a scroll's or other consumable's Use line, or `nil` to keep it (see [Food and drink](#food-and-drink), [Potions, elixirs and flasks](#potions-elixirs-and-flasks) and [Scrolls and other consumables](#scrolls-and-other-consumables)). All match the line the same way; they differ in the line kinds and the shared cooldowns.
- `TotemRules.lua`: pure. `ns.GetTotemReplacement(text, entry)` returns the compact lines of a Shaman totem spell's description, or `nil` to keep it (see [Shaman totems](#shaman-totems)).
- `Localization.lua`: Blizzard's texts in the chosen language, for the tooltips, the window and the palette (see [Localization](#localization)).
  - `ns.GetClientText(name)` reads the client's own strings (for recognition), `ns.GetTextIn(language, name)` a string in a given language (`CLIENT` or a bundled one) and `ns.GetEnglishText(name)` one in English. `ns.GetClassName(classFile)` is a class's name in the chosen language, then in English.
  - Some texts aren't GlobalStrings. `WELL_FED` and the 13 totem card titles (`TOTEM_*`) come from `C_Spell.GetSpellName` on the client's language (`SPELL_NAME_KEYS`). `KILL_EXPERIENCE`, the experience from kills, and `DRUNK`, what Rumsey Rum's line says at its end, come from spell descriptions, which no API gives as words: the client's come from `ns.LOCALE_STRINGS` for bundled Latin languages or `ns.CLIENT_LOCALE_STRINGS` for non-Latin clients (`ruRU`, `koKR`, `zhCN`, `zhTW`).
  - `ns.GetLanguage()` is the language the texts are shown in (`ns.ResolveLanguage` for this client).
  - `ns.InLanguage(lines[, language])` gives the compact lines Blizzard's names in the chosen language (or `language`), in `ns.DisplayCase` (keeping `PARTY` and `RAID` in Blizzard's natural capitalization via `KEEP_CASE`). Its name getters are made once per language.
  - `ns.DisplayCase(text, language)` is a Blizzard text in a language as the compact lines and the color rows show it: lowercased, but as it is in German (see [Compact lines](#compact-lines)).
  - `ns.ToLower(text)` is the display lowercase, `ns.FoldCase(text)` the case fold creature types are searched with, and `ns.GetClientStatName` the `TrustedNames` getter over the client's names that recognition uses.
- `Tooltip.lua`: the WoW API side. It registers the line pre-calls, for equip lines (`None`), for consumables' Use lines (`ItemSpellTriggerOnUse`) and for Shaman totem spell descriptions (`SpellDescription`), and checks their prefix or spell ID (reading `GetTotemInfo` for active `TooltipDataType.Totem` tooltips, and skipping `GetTraitEntry` talent tooltips). It reads the item and its stats (or the line's food, potion, elixir, flask, scroll, other consumable or totem), builds `context`, gives the lines the chosen language's names (`ns.InLanguage`) and colors each line with `line.kind and ns.charDb.colors[line.kind]`, falling back to the original line color (`lineData.leftColor` or `NORMAL_FONT_COLOR`) without forwarding `lineData.wrapText` (so the tooltip widens to fit compact lines on one line instead of wrapping to Blizzard's paragraph width). A line of a turned off tab keeps its text. It skips tooltips other addons only fill to read an item (see [Other addons' tooltips](#other-addons-tooltips)) and handles the "show original text" key.
  - `ns.RefreshTooltips()` rebuilds the shown item, recipe and totem tooltips (see ["Show original text" key](#show-original-text-key)): leaves `GameTooltip` alone when its owner has `UpdateTooltip` or it shows an active totem (`TotemButtonMixin:OnUpdate`), and calls `RefreshData()` (or the owner's `OnEnter` when another addon added lines) on the rest.
- `ClassPalette.lua`: the class color palette of the color picker (see the settings window below). `ns.ShowClassPalette()` shows it, right after Stats Trimmer sets up the picker.
- `OptionsWindow.lua`: the settings window. `ns.ShowOptions()` opens it, `ns.ToggleOptions()` toggles it.
  - Rows: the original text key, the language and the "Show minimap button" checkbox (`ns.db.minimap.show`), for every tab; then a divider and the shown tab's settings: its name (Blizzard's, as on the tab), its checkbox and, in the combat tab, the spell power split; then the shown tab's colors and preview. Changing the language sets every Blizzard text in the window again, with no `/reload`.
  - The divider is the `Options_HorizontalDivider` atlas across the window, the one Blizzard's Options window draws under its title (`Blizzard_SettingsList.xml`, loaded in Forever) and its AddOns list stretches the same way. Forever has no divider template: `HorizontalDividerTemplate` is the Mainline action bar's. User decision (2026-10-18): the tab's settings have a title and no frame, under that divider, so they don't read as settings of the whole window.
  - The tab's checkbox: one for every tab, which takes the shown tab's `compactLabel` and state. Changing it saves `disabledTabs` and rebuilds the shown item and totem tooltips. The window makes room for the longest label, so switching tabs doesn't resize it.
  - Tabs: `PanelTabButtonTemplate` buttons under the window (`$parentTab1` to `$parentTab5`), as in Blizzard's inspect window, with `PanelTemplates_SetNumTabs`, `PanelTemplates_SetTab` and `PanelTemplates_TabResize`, and the tab sound. Combat holds the item sections, the sample item and the spell power split checkbox; food and drink holds its rows and the sample food; alchemy holds its sections and the sample potion; misc holds its rows and the sample consumable; totems holds its 13 flat color rows (11 totems plus Party and Raid) and its scrollable per-element preview. The window opens on the tab left open, the first one after a `/reload`.
  - The split checkbox: changing it rebuilds the preview and the shown item tooltips; while it is on, the preview leaves out the spell power sample line, which would look like the spell damage and healing ones.
  - The color rows sit in a `ScrollFrameTemplate` inside the colors panel, in one section per `COLOR_GROUPS` entry; `LayoutSections` stacks the shown tab's sections, hides the other tab's and sizes the scroll child. Each row has its swatch, label and Reset button. "Reset these colors" resets the shown tab's colors.
  - A section that shares its tab has a `ListHeaderThreeSliceTemplate` header (Blizzard's collapsible header, as in the currency window) titled with Blizzard's name for it. A click collapses or expands it (`SetClickHandler`, `UpdateCollapsedState`). Collapsed sections are saved in `ns.db.collapsedSections` and left out of the preview. Food and drink, misc and totems, each alone in their tab, have no header in the colors panel and always show.
  - `ColorPickerFrame:SetupColorPickerAndShow`: `swatchFunc` updates the color live and `cancelFunc` restores the previous one.
  - The color picker gets a palette of class colors when the window opens it: Forever's classes in the game's order (`CLASS_SORT_ORDER`), as `ColorSwatchTemplate` swatches in a row under the color wheel, each naming its class in its color (`C_ClassColor.GetClassColor`) on hover.
    - A click calls `ColorPickerFrame.Content.ColorPicker:SetColorRGB`, which runs `swatchFunc` like any change in the picker, so OK and Cancel work as usual.
    - The palette is a child of `ColorPickerFrame`: the picker cancels and hides on any click outside itself (`GLOBAL_MOUSE_DOWN` and `DoesAncestryIncludeAny`).
    - The picker (331×210 without opacity) has no room for it, so it grows by `PALETTE_HEIGHT` while the palette shows and gets its own height back when the pick ends: on `OnHide` while no longer shown (hiding with UIParent, Alt+Z, keeps both), and on every `SetupColorPickerAndShow` (`hooksecurefunc`). Another addon can set up the picker while it still shows, and Blizzard's setup then only calls `Show()`, so no `OnHide` runs (checked in the `forever` branch's `Blizzard_ColorPickerFrame`). Stats Trimmer's own picks show the palette again right after their setup; other addons' picks never show it.
  - Built from Blizzard templates, and Blizzard's divider atlas: `PortraitFrameTemplate`, `PanelTabButtonTemplate`, `InsetFrameTemplate`, `ScrollFrameTemplate`, `ListHeaderThreeSliceTemplate`, `WowStyle1DropdownTemplate` with `MenuUtil.CreateRadioMenu`, `ColorSwatchTemplate`, `UIPanelButtonTemplate`, `UICheckButtonTemplate`.
  - The preview is real `GameTooltipTemplate` tooltips filled with `AddLine`, in the same place: a sample item (`StatsTrimmerPreviewTooltip`) in the combat tab, a sample food (`StatsTrimmerFoodPreviewTooltip`) in the food tab, a sample potion (`StatsTrimmerAlchemyPreviewTooltip`) in the alchemy tab, a sample consumable (`StatsTrimmerMiscPreviewTooltip`) in the misc tab, and in the totems tab a `ScrollFrameTemplate` (`totemScrollFrame`) holding four independently collapsible element groups (Earth, Fire, Water, Air via `ListHeaderThreeSliceTemplate`) with one `GameTooltipTemplate` card per totem sample (`StatsTrimmerTotemPreviewTooltip1..13`, 1 per row, Earth open by default; Flametongue, Searing and Magma Totems all share the `totemFireDamage` color row under Fire). Expanding or collapsing element groups doesn't close other groups or affect the colors panel; clicking a totem swatch opens its element (Earth for Party/Raid) so the change is visible live. Lines without a `kind` (health, range and duration) keep `NORMAL_FONT_COLOR`. Full refreshes fill and measure every tab (hiding the other tabs') so switching tabs doesn't resize the window; live color changes and totem accordion toggles only rebuild the shown tab's visible tooltips (and expanded totem cards).
  - The window is strata HIGH, so the color picker (DIALOG) stays above it.
  - `FitWindow` sizes the window to its texts after opening and after every language, split, section or tab change (a color change only refills the preview): the colors panel to its longest row label in any tab (`GetUnboundedStringWidth`) plus the swatch and Reset button, and the window to that panel, the largest preview tooltip with its margins, the rows above the panels and the preview's height. Every tab counts, so switching tabs doesn't resize the window. The panels grow for longer texts, but never get smaller than with Spanish texts and every section open (`REFERENCE_LANGUAGE`): those sizes are measured once, on the window's own labels, Reset button and preview, which then get the chosen language's texts back before anything is drawn. The window is never smaller than 600×690 either. A screen too small for it (a large UI scale) gets it scaled down, tabs included (`SetScale`): their height below the frame counts towards the required height and extends the bottom screen boundary (`SetClampRectInsets`), so dragging the window cannot hide them either. `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED` fit the shown window again; a hidden window fits when reopened.
- `MinimapButton.lua`: `StatsTrimmerMinimapButton`, a child of `Minimap` with Blizzard's minimap button textures.
  - It saves its angle in `ns.db.minimap.angle` and visibility in `ns.db.minimap.show` (`ns.UpdateMinimapButtonVisibility`), and follows the minimap's edge when the minimap is resized.
  - MinimapButtonButton collects it with no library: it takes `Minimap` children whose global name contains `MinimapButton`, scanning on `PLAYER_LOGIN` and when its own button is clicked. Once the button has been reparented, dragging and resizes no longer move it.
- `SettingsCategory.lua`: an Options > AddOns canvas with a button that opens the window.
- `Core.lua`: on `ADDON_LOADED` it loads the account-wide settings (`ns.db`), loads the current character's settings (`ns.charDb`, deferring to `PLAYER_LOGIN` and refreshing shown tooltips if `UnitName("player")` or `GetRealmName()` isn't ready yet), places and shows or hides the minimap button and registers the Options category.

UI rule: use Blizzard templates wherever possible; don't hand-roll frames or backdrops.

### Tooltip mechanism

Verified against the `forever` branch of [wow-ui-source](https://github.com/Gethe/wow-ui-source) (builds 1.60.1.70291, 1.60.1.70338, 1.60.1.70425, 1.60.1.70938 and 1.60.1.71139):

- Item tooltips are data-driven. `Blizzard_GameTooltip` only ships the Mainline variant, where `GameTooltipTemplate` uses `GameTooltipDataMixin` and `ShoppingTooltipTemplate` uses `TooltipDataHandlerMixin`.
- `TooltipDataProcessor.AddLinePreCall(lineType, func(tooltip, lineData))`: if `func` returns `true`, the original line is not added (`TooltipDataHandlerMixin:ProcessLineData` in `Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua`). Addon callbacks run insecurely through an attribute delegate, but they can still consume the line.
- Pre-calls run for **every** tooltip that processes data, shown or not (see [Other addons' tooltips](#other-addons-tooltips)).
- Blizzard runs the insecure pre-calls in registration order, each through `securecallfunction`:
  - the first one that returns `true` consumes the line, and the later ones don't see it;
  - an error goes to the error handler (BugSack), and the line keeps its original text;
  - a consumed line gets no line post-calls and no `lineData.lineIndex`.
- Inside a line pre-call, `tooltip:GetProcessingTooltipInfo()` is the info being processed (appended infos included). `TooltipUtil.GetDisplayedItem` reads the primary one instead.
- Tooltip line text can be a **secret value** in this framework (Blizzard's comment in `GameTooltip.lua` mentions world cursor tooltips with secret line text). Addon code can't compare or search secrets, so the pre-call skips any line whose text fails `type(text) == "string" and not issecretvalue(text)`, and never passes secret item lines to the rules.

The equip `lineData` only has `type`, `leftText`, `leftColor` (green) and `wrapText`: there is no spell ID or other args (confirmed in game). That is why lines are matched by their numbers.

Use lines are different (seen in a `C_TooltipInfo.GetBagItem` dump on 2026-10-15): their type is `ItemSpellTriggerOnUse` (44) and their `lineData` has the item spell's `spellID`, so the second pre-call is registered on that type. The spell ID says whether it is a food's (`ns.FOODS`), a potion's, elixir's or flask's (`ns.ALCHEMY`), or a scroll's or other consumable's (`ns.MISC`).

Shaman totem spell descriptions have type `SpellDescription` (34, checked in game on build 1.60.1.71139): `tooltipData.type` is `Spell` (1) with `tooltipData.id == spellID` (for SpellBook, ActionBar, Totem Bar, Trainer and `ItemRefTooltip`; `GetTraitEntry` talent tooltips are skipped), or `Totem` (18) where `GetTotemInfo(slot)` gives the active totem's spell ID. The third pre-call is registered on `SpellDescription`.

### Other addons' tooltips

Checked on 2026-10-13 with the addons installed in the Forever client: AtlasLoot Forever 1.60.1, DungeonJournal (`ForeverDungeonJournal`) 1.6.3 and GearQuest Forever 0.5.5-beta.

- Addons show items through the same data path (`SetHyperlink`, `SetItemByID`, `SetInventoryItem`), so their tooltips get the compact lines with no special handling:
  - AtlasLoot uses `GameTooltip` by default (its `useGameTooltip` setting), or its own `AtlasLootTooltip` owned by the hovered button, and Blizzard's comparison tooltips. It shows recipes (its Crafting module) with `SetSpellByID`: a spell tooltip, which has the crafted item's lines too, so their Use line gets its compact lines (seen in game on 2026-10-18);
  - DungeonJournal uses `GameTooltip`, and its own comparison tooltips owned by the hovered row with `ANCHOR_NONE`.
- Addons also fill hidden tooltips only to read an item's text (all three do): `SetOwner(UIParent, "ANCHOR_NONE")`, then `SetHyperlink`.
  - `IsScanningTooltip` leaves the original text in those, which is what such addons expect to read: a tooltip with no owner, or owned by `UIParent` or `WorldFrame` with `ANCHOR_NONE`.
  - Blizzard's item tooltips (`GameTooltip`, `ItemRefTooltip`, `ShoppingTooltip1/2`, `ItemRefShoppingTooltip1/2`) are never skipped: default-anchored ones are owned by `UIParent` with `ANCHOR_NONE` too.
  - Addons that read items through `C_TooltipInfo` (DungeonJournal does too) get the data without the pre-calls, so they always see the original text.
- Addons add lines in two ways, and only one survives a rebuild (`RefreshData` → `RebuildFromTooltipInfo` processes the tooltip's infos again):
  - tooltip post-calls (`TooltipDataProcessor.AddTooltipPostCall`) run again: GearQuest's score line on bag items stays;
  - lines added with `AddLine` after `SetX` are lost: AtlasLoot's drop rate and item ID, and DungeonJournal's source, disappeared when the original-text key rebuilt `GameTooltip` (seen in game). GearQuest does the same in its own window: its score line comes after the data there.
- All three fill `GameTooltip` from the `OnEnter` script of the hovered button or row, and none defines `UpdateTooltip`, so Blizzard doesn't rebuild their tooltips by itself.
- GearQuest's own window shows the game's tooltip only for items it has no stored text for. For the rest (about 2,400 to 3,700 items per class, in `GearQuestForever_<CLASS>\AuditTips.lua`) it writes text copied from Wowhead Forever, in English, with `AddLine`. No item data is behind those lines, so the pre-call never sees them and the original-text key has nothing to switch. Left as it is on purpose (user decision, 2026-10-13): it is GearQuest's text, not the game's.

### "Show original text" key

- While the chosen modifier is down (`IsControlKeyDown` / `IsAltKeyDown` / `IsShiftKeyDown`), the pre-calls don't replace anything. They never mutate `lineData`, so no original text needs to be stored.
- On `MODIFIER_STATE_CHANGED` for that key, shown tooltips with replaceable lines are rebuilt so they switch at once: `GameTooltip`, `ItemRefTooltip`, and other addons' own tooltips that showed equip, consumable or totem lines (the pre-calls remember them; Blizzard's comparison tooltips follow their main tooltip instead).
  - A tooltip of another type is rebuilt too while it shows the content the pre-calls saw such lines in: a recipe's or totem's spell tooltip. The pre-calls remember its primary info (`GetPrimaryTooltipInfo`), which `RefreshData` keeps and any `SetX` replaces (`TooltipDataHandlerMixin` in the `forever` branch), so a spell tooltip without those lines is left alone. `ns.IsOriginalTextEventKey` maps `LCTRL`/`RCTRL` to `CTRL`, and so on.
  - `hooksecurefunc` on their `ProcessInfo` (which every `SetX` calls) records `NumLines()` after each build, other addons' post-calls included.
  - `GameTooltip` whose owner defines `UpdateTooltip` (Blizzard's bag, character, action bar and totem bar buttons) is left alone: Blizzard's secure `GameTooltip_OnUpdate` calls `owner:UpdateTooltip()` every 0.2 s. Active totem tooltips (`TooltipDataType.Totem`) are left alone too: `TotemButtonMixin:OnUpdate` calls `GameTooltip:SetTotem(slot)` every frame. Calling `RefreshDataNextUpdate()` from addon code would taint `GameTooltip.updateTooltipTimer` and `shouldRefreshData`, tainting subsequent `GameTooltip_OnUpdate` ticks, so it is never called.
  - Talent tooltips (`GetTraitEntry`) are skipped by the pre-call altogether (user decision, 2026-12-03): they keep Blizzard's text so Stats Trimmer never needs to call `TalentDisplayMixin:SetTooltipInternal()` or risk tainting `Blizzard_SharedTalentUI`.
  - Any other tooltip with only its data lines (SpellBook, Trainer, recipes, `ItemRefTooltip`, and items whose owner has no `UpdateTooltip`) is rebuilt from its data with `RefreshData()`. Comparison tooltips follow their main tooltip.
  - A tooltip with more lines has some another addon added with `AddLine`, which `RefreshData()` would lose (see [Other addons' tooltips](#other-addons-tooltips)). Its owner rebuilds it instead, with `ExecuteFrameScript(owner, "OnEnter")`, as when the mouse enters it again. That needs an owner under the mouse with an `OnEnter` script, not protected and without `UpdateTooltip`. Other addons' own tooltips always go this way (only `GameTooltip` and `ItemRefTooltip` record their line count), and an owner is run once even when it shows several of them.
  - Blizzard's other item tooltips (`EmbeddedItemTooltip`, the UI widgets' `UIWidgetBaseItemEmbeddedTooltipN`) aren't rebuilt: their owners can be Blizzard widgets with an `OnEnter` script, which addon code must not run. The pre-call leaves out any tooltip whose global name is secure (`issecurevariable(name)`), i.e. set by Blizzard's code; addons' named and unnamed tooltips are kept. `issecurevariable` doesn't appear in Forever's UI source: it was checked in game on 2026-10-15 (`/dump issecurevariable("EmbeddedItemTooltip")` prints true), and MinimapButtonButton and Leatrix Plus use it in Forever.
  - Anything else switches the next time it is built.
- Taint risks to watch, since both run from addon code:
  - `RefreshData`: writes `shouldRefreshData = false` and runs `RebuildFromTooltipInfo()`, without touching `updateTooltipTimer`. Blizzard notes that tainted tooltip state can show no lines for secret data. Because `GameTooltip` owners with `UpdateTooltip` and active totems are left to Blizzard's secure update, `RefreshData` only runs on SpellBook, Trainer, recipes, `ItemRefTooltip` and owners without `UpdateTooltip`. If unit or NPC tooltips ever come up empty, stop calling `RefreshData` on `GameTooltip`.
  - `ExecuteFrameScript` runs the owner's `OnEnter` as addon code. That is harmless for another addon's frame, but would taint a Blizzard frame's handler. Blizzard's item buttons have `UpdateTooltip` or don't add lines after the data, so they shouldn't get there; if one does and errors or blocked actions follow hovering it, narrow `CanEnterAgain`.

## Rules

### How a line is matched

`C_Item.GetItemStats(link)` gives the item's stat values in every locale (keys like `ITEM_MOD_SPELL_DAMAGE_DONE_SHORT`). The tooltip text varies per locale and item, so a line is matched to stats by its numbers only.

1. Each entry of `ns.Rules` turns the item's stats into **claims** (`claims(stats, context, Add)`). A claim is a stat, or a group of stats, that can own equip lines. It has:
   - `numbers`, the numbers its line shows; or `percent`, for a line with a lone percentage;
   - `size`, how many lines it owns;
   - optional creature type info;
   - `Render(text)`, which returns the compact lines.

   A claim without `Render` (an unknown creature type, a rating missing from `PERCENT_RATINGS`) still counts as an owner, so it keeps other stats from taking its line.
2. Every equip line of the item (lines starting with the localized `ITEM_SPELL_TRIGGER_ONEQUIP`) is matched against every claim.
3. A line is rewritten only if **exactly one claim** can own it **and** that claim matches exactly `size` lines. Anything else keeps the original text: guessing between two stats with the same number would show a wrong line.

The order of `ns.Rules` doesn't matter.

Consequences, all pinned by tests in `spec/rules_spec.lua`:
- Two stats with the same value (MP5 and HP5, attack power and ranged attack power, two schools, defense and block value) leave both lines untouched.
- A stat whose number also appears in an unrelated equip line ("stealth level by 1" next to +1 attack power) leaves both untouched.
- `NumbersMatch` uses sets: MP5 expects `{value, 5}`, so MP5 5 is `{5}`, and MP5 5 next to attack power 5 leaves both untouched.
- A line with a percentage never matches a point stat ("resist Silence by 10%" next to 10 spell damage).
- A line with more than one percentage ("hit by 1% and movement speed by 8%"), even the same one twice, is left untouched: a compact line for the first would hide the second.

### Creature types

`ITEM_MOD_<STAT>_VS_<TYPE>_SHORT` (attack power and spell damage) can share its number with a plain line. *Nudillos de hueso* has "+6 p. de poder de ataque." and "+6 p. de poder de ataque contra bestias." with `ATTACK_POWER=6` and `ATTACK_POWER_VS_BEAST=6`.

- Words naming the creature type tell them apart. A creature claim has two search terms, both folded with `C_Intl.FoldCase` (Unicode-aware lowercase: "Élémentaire" → "élémentaire") and searched as plain text:
  - the client's type name, `C_CreatureInfo.GetCreatureTypeInfo(1).name` ("Bestia" on esES);
  - the last word of the client's name for the stat itself, `ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT` ("Poder de ataque contra **bestias**"). It is usually the form the tooltip uses, even in locales that decline the type name (ruRU).
- A creature claim is **located** in the lines it matches that contain one of its terms. Once located, it leaves its other lines, and a line where some claim is located keeps only the located claims. Only equip lines are searched: the item name can mention a type too.
- If no term is found, the claim isn't located. Its line is then rewritten only if no other stat shares its number.
- The client's vs names aren't always right: esES names spell damage vs beasts "Daño con hechizos contra **mecánicos**" and vs mechanicals "…contra **humanoides**". The attack power names (the vs stat seen on items) are the reference:
  - an attack power vs name is trusted when no other type's name ends in the same word;
  - a spell damage vs name only when it ends like the attack power name for its type.

  Words are compared folded, so ptBR "Mortos-vivos" and "Mortos-Vivos" agree. `ns.TrustedNames` checks the vs names once, when its getter is made.

  Untrusted names are neither search terms nor shown (see [Localization](#localization)).
- One line naming several types for the same stat ("…when fighting Undead and Demons") becomes `+150 attack power vs undead/demons`, in the order the line names them.
- Creature type IDs on esES: 1 Bestia, 2 Dragonante, 3 Demonio, 4 Elemental, 5 Gigante, 6 No-muerto, 7 Humanoide, 8 Alimaña, 9 Mecánico, 10 Sin especificar, 11 Tótem, 12 Mascota mansa, 14 Mascota salvaje.
- Keys seen in game: `VS_BEAST` and `VS_ELEMENTAL` (an item with `ATTACK_POWER=4`, `ATTACK_POWER_VS_ELEMENTAL=6`, `MINING=2`). `VS_CREATURE_TYPES` also lists DRAGONKIN, DEMON, GIANT, UNDEAD, HUMANOID and MECHANICAL by analogy; those keys are unverified.

### Data tables

A new stat of an existing shape is a new entry in one of these tables in `Rules.lua`:

- `POINT_STATS`: the line shows exactly the value.
  - Defense (`ITEM_MOD_DEFENSE_SKILL_RATING_SHORT=3`, seen in game) shows plain skill points ("Increased Defense +3.") despite the `RATING` in its key, so it renders as `+3 defense`.
  - Ranged attack power, feral attack power, block value and spell penetration have not been seen yet.
- `WEAPON_SKILLS`: `+7 swords skill`. Skills with the same value form one group claim. Edgemaster's Handguards (axes/daggers/swords +7, one line each) gets its compact lines on the first line, one per skill (`+7 axes skill`, `+7 daggers skill`, `+7 swords skill`), and the other lines are removed (`{}`). If the line count doesn't match the skill count, the lines are left untouched.
- `PERCENT_RATINGS`: ratings shown as a percentage. The rating isn't the shown number, so the claim is on the line with a lone percentage and the value is read from its text: `+1% hit`, `+1% block`.
  - Seen in game: block (*Espejo de Rath'mael*, "Aumenta un 1.0% la probabilidad de bloquear…", `ITEM_MOD_BLOCK_RATING_SHORT=5`) and hit (`ITEM_MOD_HIT_RATING_SHORT=4`).
  - Added from Classic knowledge: crit, spell crit, spell hit, dodge and parry.
  - The decimal is a dot even on esES, but `,` and a space before `%` are accepted. `+1% block` has no trailing `.0`.
  - 5 block rating = 1% is a single data point and is not relied on.
  - Two percentage ratings on one item (e.g. hit and crit) leave both lines untouched. Skill ratings (`*_SKILL_RATING_SHORT`, defense) are points, not percentages.
- `VS_STATS` and `VS_CREATURE_TYPES`: the vs-creature stats and types. `+20 spell damage vs undead` hasn't been seen in game yet.

Other rules: combined spell power, spell damage and/or healing, MP5, HP5, attack power and single-school damage.

Adding a case:
- Add the table entry or a rule in `ns.Rules`, plus a test in `spec/rules_spec.lua` with the real in-game text and `GetItemStats` output (esES, and enUS when known).
- A new line kind also needs an entry in `ns.COLOR_KINDS`, in its section. Ask which section when it isn't obvious.
- A new stat needs its English name in `ns.ENGLISH_NAMES` (`Util.lua`): Blizzard's enUS name, lowercased. `spec/util_spec.lua` checks it against the bundled enUS strings.

### In-game findings

Checked on esES with *Cosedora*, whose tooltip says "Equipar: Aumenta hasta 30 p. la sanación realizada y hasta 10 p. el daño infligido con todos los hechizos y efectos mágicos.":

- **Equip lines have type `None` (0), not `ItemSpellTriggerOnEquip` (45).** The type can't be used to find them; the pre-call is registered on `Enum.TooltipDataLineType.None`.
- The line text starts with the localized global `ITEM_SPELL_TRIGGER_ONEQUIP` ("Equipar:" on esES). That is the locale-independent way to detect equip lines.
- The rest of the text does **not** match the GlobalStrings templates `ITEM_MOD_SPELL_POWER`, `ITEM_MOD_SPELL_DAMAGE_DONE` or `ITEM_MOD_SPELL_HEALING_DONE`. It comes from the item's spell description and varies in wording, so don't build patterns from those templates.
- `GetItemStats` gives `ITEM_MOD_SPELL_DAMAGE_DONE_SHORT=10` and `ITEM_MOD_SPELL_HEALING_DONE_SHORT=30`. Damage and healing can differ, so the numbers always come from there.

Other items:
- A combined line ("Aumenta hasta 26 p. el daño infligido y la sanación realizada…", *Bastón nudoso de nigromancia*) is a single stat, `ITEM_MOD_SPELL_POWER_SHORT=26`, with no separate damage/healing keys. It shows as one line, `+26 spell power` (`+26 poder con hechizos`), like Blizzard's item comparison, which lists it as a single "poder con hechizos" stat (checked in game). With the `splitSpellPower` setting it counts as both and shows as the same two lines as separate damage and healing: `+26 spell damage` and `+26 spell healing`. Items with separate keys (*Cosedora*) always get their two lines.
- Single-school damage ("…con hechizos y efectos de escarcha") is `ITEM_MOD_FROST_DAMAGE_DONE_SHORT=32` and renders as `+32 frost damage`. Any `ITEM_MOD_<SCHOOL>_DAMAGE_DONE_SHORT` key is matched; only FROST has been seen in game so far.
- Mana regen ("Equipar: Restaura 4 p. de maná cada 5 s.") is `ITEM_MOD_MANA_REGENERATION_SHORT=4` and renders as `+4 MP5`, the community abbreviation.
- Health regen ("Equipar: Restaura 5 p. de salud cada 5 s.") is `ITEM_MOD_HEALTH_REGEN_SHORT=5` and renders as `+5 HP5`.
- Attack power is `ITEM_MOD_ATTACK_POWER_SHORT=4` and renders as `+4 attack power`.

### All stat keys the client knows

No API lists them; they're GlobalStrings named like the `GetItemStats` keys. To regenerate the list:

1. In game: `/run local t={} for k,v in pairs(_G) do if type(k)=="string" and k:find("^ITEM_MOD_") then t[k]=v end end StatsTrimmerDB.statKeys=t`
2. `/reload`.
3. Read `WTF\Account\<account>\SavedVariables\StatsTrimmer.lua`.
4. Remove it afterwards with `/run StatsTrimmerDB.statKeys=nil`.

On 2026-10-09 the client had 148 `_SHORT` keys. Classic-relevant ones not handled:
- professions (`ALCHEMY`, `MINING`, …), on purpose;
- the `_MELEE`/`_RANGED` rating variants;
- `ARMOR_PENETRATION_RATING`;
- the aliases `HEALTH_REGENERATION` and `POWER_REGEN0`.

Retail-only keys (haste, mastery, versatility, `CR_*`, crafting stats, PvP, resilience) are present but not expected on Forever items. The long templates (`ITEM_MOD_X`) always say "%s p.", even for stats that item lines show as a percentage, so they don't tell points from percentages.

### Known limits

- Lines are matched by numbers only, so a line that more than one stat could own keeps its original text (see above).
- Creature type recognition outside esES has only been checked in the specs, with made-up lines (and, for ruRU, the client's real strings).
- A tooltip another addon shows with no owner, or owned by `UIParent` or `WorldFrame` with `ANCHOR_NONE`, keeps the original text, like a scanning tooltip. An addon that builds its shown tooltip by copying lines from a scanning tooltip gets the original text too (GearQuest has such code for random-suffix items, unused in 0.5.5-beta).
- Replaced lines get no line post-calls or `lineIndex`, and if another addon also consumes equip lines with a line pre-call, the one registered first wins. None of the addons checked on 2026-10-13 uses line callbacks.
- Text another addon writes itself with `AddLine` isn't rewritten: only lines that come from the game's item data are. GearQuest's window is the case seen so far (see [Other addons' tooltips](#other-addons-tooltips)).
- Every equip line of a tooltip builds the item's claims and matches all its equip lines again, so the work grows with the square of their number. Measured on 2026-10-16 in LuaJIT's interpreter (faster than the client's Lua, so an order of magnitude only), with a native case fold: 0.04 ms per tooltip with 3 equip lines, 0.19 ms with 6, 0.6 ms with 9. Items rarely have more than 5, so nothing is cached: a cache per `ProcessInfo` would have to be invalidated when `RefreshData` reuses the same info.

## Food and drink

Food and drink, potions, elixirs and flasks (see [Potions, elixirs and flasks](#potions-elixirs-and-flasks)), and scrolls and other consumables (see [Scrolls and other consumables](#scrolls-and-other-consumables)) are handled: bandages and the rest keep their text.

### What the client gives

Checked on 2026-10-15 with a dump of the bag items with a Use spell (`C_TooltipInfo.GetBagItem`, `C_Item.GetItemSpell`, `C_Spell.GetSpellDescription`, `C_Item.GetItemInfoInstant`), on an enUS client:

- Food and drink are class 0, subclass 5 (Consumable, Food & Drink).
- The Use line is its spell's description after `ITEM_SPELL_TRIGGER_ONUSE` ("Use:", "Usar:"), and has the spell's ID (see [Tooltip mechanism](#tooltip-mechanism)). Its wording and the order of its numbers vary per language: deDE puts the duration first ("Stellt im Verlauf von 24 Sek. 530 Punkt(e) Gesundheit wieder her").
- A food with a cooldown has it at the end of the line, from `ITEM_COOLDOWN_TOTAL` with a plural escape: "(1 |4Sec:Sec; Cooldown)". Most foods share a 1 second one. Its duration in seconds is `SECONDS_ABBR` ("%d |4Sec:Sec;", "%d |4s:s;" on esES, "%d |4Sek.:Sek.;" on deDE in the GlobalStrings of build 1.60.1.70338, and the esES one checked in game on 2026-10-16); minutes and hours are `MINUTES_ABBR` and `HOURS_ABBR` ("%d |4Min:Min;", "%d |4Hr:Hr;").
- `C_Spell.GetAuraStatChanges(spellID)` returns 0 and no power changes for food spells: there is no API for what a food restores.
- The client computes that amount in its own way: Spongy Morel restores 530 health over 24 s, where its 115 base points every 5 s would make 552; Melon Juice restored 803 mana on build 1.60.1.70338.
- Since build 1.60.1.70425, drinks describe theirs as a formula, "Restores ${($s1/5)*$d} mana over $d.": Melon Juice's 174 base points every 5 seconds for 24 seconds make 835.2. The client shows it rounded, 835, so the line becomes `+835 maná (24 s)` (checked in game on 2026-10-16).
- Forever's well fed foods are new spells. Their description includes the base food's (`$@spelldesc435`) and ends with the experience bonus spell's (1243969), "Additionally, experience gained from kills is increased by 5%.", which only some players see (`$?pc142418[...]`). Some of them aren't translated: esES clients see their well fed part in English.

### FoodData.lua

`scripts/update-consumables.ps1 [-Build <build>] [-From <folder>] [-FoodOutput <file>] [-AlchemyOutput <file>] [-MiscOutput <file>] [-AcceptRemovals]` generates it, and `AlchemyData.lua` (see [Potions, elixirs and flasks](#potions-elixirs-and-flasks)) and `MiscData.lua` (see [Scrolls and other consumables](#scrolls-and-other-consumables)), from Forever's Item, ItemSparse, ItemEffect, ItemXItemEffect, Spell, SpellEffect, SpellMisc and SpellDuration tables on wago.tools. It reads each food's English description to learn which numbers the line shows and what each one is:

- `$d` is a duration, `$s1` an effect's base points, `$t2` its period, `$o1` its total: a percentage total for health and mana percentage auras (20, 21), and for health and mana regeneration (84, 85) an amount the client computes, which only the line gives. A formula (`${($430s1/5)*$430d}`) with one base points variable of a regeneration effect is such an amount too.
- `ns.FOODS[spellID]` is `{ numbers, lines, experience }`: the numbers the line shows besides the amounts and the experience bonus; the compact lines (a stat key, a `value` or an `amount` with its base points, and their details); and the bonus, when the line can end with it.
- It understands restores of health and/or mana over time (points, a total percentage or a percentage per second) and Well Fed buffs of stamina, intellect, strength, agility, spirit, armor, attack power, spell damage, healing and crit, one or two stats.
- It leaves out, with their original text: alcohol and joke foods with no numbers, instant restores, Fishing and Herbalism buffs (professions aren't handled), movement speed in one zone, Enriched Manna Biscuit (its text for inside Naxxramas), Bobbing Apple (a well fed buff with no number) and a few others. The script lists them.

It works in three steps, and writes nothing when one fails:

1. Reads the tables, downloaded for `-Build` or from `-From`, a folder with one `<Table>.csv` each (`spec/fixtures/consumables` in the specs). Each must have rows and the columns the script reads, and every food's effects and spells must be in their tables: a partial download would otherwise leave foods out silently.
2. Converts every food spell, or says why it keeps its original text. A Use spell in neither Spell nor SpellEffect doesn't exist in the build (Rage Potion's 6614): its item keeps its text. One with effects but no Spell row means a partial download, and stops the script.
3. Compares each result with the file it replaces (`-FoodOutput`, `-AlchemyOutput`, `-MiscOutput`) and lists the spells added and removed. No file is written unless all can be. An empty result is refused, and so are removals unless `-AcceptRemovals` says they are expected. On build 1.60.1.70425 that caught the drinks' new formula, which the script didn't understand yet.

**Run it again when the client build changes**, read what it adds and removes, and commit the new file. On build 1.60.1.70425 it described the same 82 food spells as on 1.60.1.70338; build 1.60.1.70938 adds Morning Glory Dew, so it describes 83 and leaves out 35. `spec/consumable_rules_spec.lua` lists the 83, so losing one fails the tests.

### Matching a Use line

`ns.GetFoodReplacement(text, food, context)` (`ConsumableRules.lua`):

1. Takes the Use prefix off, and the cooldown when it is the shared 1 second one: the client's `ITEM_COOLDOWN_TOTAL` around its `SECONDS_ABBR` with 1, "(1 |4Sec:Sec; Cooldown)", also accepted with the escape resolved ("1 Sec"). Its number alone can't tell: "1 |4Min:Min;" is a minute. Any other cooldown keeps the original text, as the compact lines would hide it: a longer one, 1 of another unit, or any cooldown on a client without `SECONDS_ABBR`. The duration has no parentheses, so the match can't start at an earlier one in the line (deDE's "Punkt(e)").
2. Counts the line's numbers, without plural escapes and with a thousands separator ("2,148", "2.148") inside the number. Whether the client adds separators is unverified: no food seen so far restores 1000 or more.
3. Takes the food's `numbers`. Every one must be there; what is left must be one number per amount, plus the experience bonus when the line shows it.
4. The larger amount goes to the larger base points, as the client computes every amount of a food the same way. Two amounts with the same base points must be the same number.

Anything else keeps the original text.

The compact lines, in English and on esES:

| Line | English | esES |
|---|---|---|
| Restore | `+530 health (24 sec)` | `+530 salud (24 s)` |
| Percentage per second | `+2% health/s (25 sec)` | `+2% salud/s (25 s)` |
| Well Fed | `+10 attack power (well fed, 15 min)` | `+10 poder de ataque (bien alimentado, 15 min)` |
| Experience (from kills only) | `+5% experience gained from kills` | `+5% experiencia obtenida al matar enemigos` |

- "Must remain seated while eating", the 10 seconds of eating and the shared cooldown are left out.
- A Well Fed buff of two stats with one number ("6 Stamina and Spirit") is two lines.
- `/s` reads the same in every language, like MP5. The rest are Blizzard's words (see [Localization](#localization)).

## Potions, elixirs and flasks

User decision (2026-10-18): flasks, elixirs and potions that add a stat for a while, in a tab of their own, Alchemy. Healing and mana potions (instant restores, whose amount may show as a range), bandages, and anything else keep their text for now.

### What the client gives

From Forever's tables of build 1.60.1.70425 (wago.tools), not yet checked in game:

- Potions, elixirs and flasks are class 0, subclasses 1, 2 and 3. Their Use line is their spell's description, like food's, with the spell's ID.
- Their descriptions name the stat ("Increases Agility by $s1 and chance to get a critical hit by $s2%. Lasts for $d.") and every number is a literal one from the spell data: no amount the client computes.
- `$d` runs from 30 seconds (Forever's Frenzy, Spellblasting and Mender's potions) to 2 hours (flasks). Seen in game, in an Alchemy recipe's tooltip, on an enUS client: "Increases the player's maximum health by 1,200 for 2 hrs." So the client writes hours, and a thousands separator in English.
- ItemEffect gives elixirs and flasks a 3 second category cooldown (category 2593), and Classic potions 2 minutes (category 4). Forever's new potions have none there. Whether the item tooltip shows them, as "(3 |4Sec:Sec; Cooldown)" and "(2 |4Min:Min; Cooldown)", is unverified.

### AlchemyData.lua

`scripts/update-consumables.ps1` generates it with `FoodData.lua`. It reads each English description sentence by sentence:

- "Increases <stats> by [up to] $sN[%] [and <stat> by $sN%] for $d." (or ". Lasts [for] $d."), "Drink to increase …", "Drink to gain $s1 <stat> [and $s2 <stat>]", "Regenerate / Drink to restore $s1 health [and $s2 mana] every 5 sec" (HP5 and MP5, with the 5 among the numbers) and "<stat> by $s1 against <creature type>" (`ITEM_MOD_<stat>_VS_<TYPE>_SHORT`).
- The words name the stat (`$alchemyStats`: the primary stats, maximum health and mana, armor, resistance to all schools, attack power, spell damage, a school's spell damage, healing and crit), and the spell must have an effect with the matching aura and misc value and the line's base points: 29 for the primary stats, 34 maximum health, 418 maximum mana, 674 armor, 22 (misc 126) resistances, 99 attack power, 13 spell damage (misc 126, or the school's mask), 135 healing, 290 crit, 161 HP5, 85 MP5, 102 and 180 against a creature type (misc: the type's bit). Two stats of one value ("Intellect and Spirit by $s1") are two lines.
- What every flask says is dropped: "You can only have the effect of one flask at a time." and "This effect persists through death[ and stacks with all other resistance spells and items]."
- The duration is in seconds under a minute, minutes under an hour, hours from there; one that isn't a whole number of its unit (Lesser Stoneshield Potion's 90 seconds) keeps the text.
- `ns.ALCHEMY[spellID]` is `{ numbers, lines }`: every number the line shows, and the compact lines, each `{ stat, value, percent, seconds | minutes | hours }`.
- It leaves out, with their original text: instant restores, Rage potions ("20 to 40"), absorbs, invisibility, detection, water breathing and walking, size changes (Giant Growth, Firewater), physical damage (Elixir of Minor Force), movement and swim speed, Gift of Arthas, and the four Natural flasks, whose bonus only works in Mount Hyjal, Hyjal Summit and the Barrow Deeps. The script lists them.

On build 1.60.1.70938 it describes 85 spells and leaves out 101: the 93 of build 1.60.1.70425 and Forever's eight new Elixirs of Endless..., whose percentage stacks. That build also halved the Elixir of Wisdom's spell (3166), now 3 Intellect for 30 minutes. `spec/consumable_rules_spec.lua` lists the 85.

### Matching a Use line

`ns.GetAlchemyReplacement(text, entry, context)` matches like food's (see [Matching a Use line](#matching-a-use-line)), with every number known beforehand. The shared cooldowns it drops are 3 seconds (`SECONDS_ABBR`) and 2 minutes (`MINUTES_ABBR`, which the context gives as `minutesFormat`), with the plural escape or with it resolved ("2 Min"). Any other cooldown, or one in a unit the client has no text for, keeps the original text.

| Line | English | esES |
|---|---|---|
| Flask | `+1200 health (2 hrs)` | `+1200 salud (2 h)` |
| One hour | `+18 intellect (1 hour)` | `+18 intelecto (1 h)` |
| Stat and crit | `+25 agility (30 min)`, `+2% critical strike (30 min)` | `+25 agilidad (30 min)`, `+2% golpe crítico (30 min)` |
| Regeneration | `+12 HP5 (1 hour)` | `+12 HP5 (1 h)` |
| Potion | `+80 attack power (30 sec)` | `+80 poder de ataque (30 s)` |
| Creature type | `+180 attack power vs beasts (5 min)` | `+180 poder de ataque contra bestias (5 min)` |
| Resistances | `+25 spell resistance (3 min)` | `+25 resistencia a hechizos (3 min)` |

The duration is Blizzard's `INT_SPELL_DURATION_SEC`, `INT_SPELL_DURATION_MIN` or `INT_SPELL_DURATION_HOURS` ("%d |4hour:hrs;", "%d |4h:h;" on esES), with its plural escape resolved for the number.

## Scrolls and other consumables

User decision (2026-11-17): the Use lines of scrolls and other consumables that add a stat for a while, read like Alchemy's, in a fourth tab, Misc, named with Blizzard's `MISCELLANEOUS` ("Miscelánea"), with its own color rows and no section header. Rumsey Rum and Gordok Green Grog get you drunk, which their compact line says at its end in Blizzard's words.

### What the client gives

From Forever's tables of build 1.60.1.70938 (wago.tools), not yet checked in game:

- Scrolls are class 0, subclass 4; other consumables (the Blasted Lands' R.O.I.D.S. and the like, Rumsey Rum, Gordok Green Grog, Call of the Raptor) subclass 8. Rumsey Rum Black Label is food and drink (5).
- Their descriptions read like elixirs': "Increases the target's Agility by $s1 for $d." The Blasted Lands' write their duration as a number: "Increases Strength by $s1 when consumed. Effect lasts for 60 minutes." Rumsey Rum's ends "for $d and gets you drunk to boot!", and the Grog's adds "Green means it's good!".
- ItemEffect gives scrolls a 1 second cooldown, and the Blasted Lands' an hour of category cooldown (category 103). Whether the tooltip shows them is unverified; the rum has none.

### MiscData.lua

`scripts/update-consumables.ps1` generates it with `FoodData.lua` and `AlchemyData.lua`, reading each description like a potion's, with three more sentences:

- "the target's <stat>" names the stat like "your <stat>";
- "Increases <stat> by $s1 when consumed. Effect lasts for N minutes.", where the spell must last N minutes;
- "Increases <stat> by $s1 for $d and gets you drunk to boot[.!]", which marks the last line `drunk`, and "Green means it's good!", dropped.

It takes:

- the Use spells of subclasses 4 and 8, but those a food, potion, elixir or flask uses too, which stay theirs (Oil of Olaf's is Elixir of Minor Defense's, `ALCHEMY`);
- food and drink spells the food rules don't understand but these do (Rumsey Rum Black Label);
- only spells of an item with a name, whose stats have a misc color row (`$miscStats`: the primary stats and armor).

`ns.MISC[spellID]` is `{ numbers, lines }`, like `ns.ALCHEMY`'s, the last line with `drunk = true` for the rum. On build 1.60.1.70938 it describes 36 spells: the 24 stat scrolls (I to IV), the five Blasted Lands' consumables, five rums and the Grog, and Call of the Raptor. `spec/consumable_rules_spec.lua` lists them. The script lists the 817 it leaves out, most of them no stat buff at all.

### Matching a Use line

`ns.GetMiscReplacement(text, entry, context)` matches like the others. The only shared cooldown it drops is 1 second (`SECONDS_ABBR`), the scrolls'. The Blasted Lands' hour is worth knowing: a line that shows it keeps its text.

| Line | English | esES |
|---|---|---|
| Scroll | `+17 agility (30 min)` | `+17 agilidad (30 min)` |
| Blasted Lands | `+25 strength (60 min)` | `+25 fuerza (60 min)` |
| Rumsey Rum | `+10 stamina (15 min) and gets you drunk to boot!` | `+10 aguante (15 min) ¡y por si fuera poco, te emborracha!` |

What follows the rum's duration is `DRUNK` (see [Localization](#localization)), lowercased like the rest of the line (German keeps its capitals: "macht Euch ziemlich betrunken!"). A language without it sends the line to the English pass whole.

## Shaman totems

User decision (2026-12-03): compact tooltips for the 12 Shaman buff totem families (46 spells on build 1.60.1.70938, including Forever's Mana Tide Rank 4, spell 1325256), in a fifth tab, **Totems** (`UNIT_NAME_FRIENDLY_TOTEMS`, "Tótems").
User decision (2026-12-04): include Searing Totem (Ranks 1–6) and Magma Totem (Ranks 1–4) as well — 14 families, 56 spells total — without a `+` sign on offensive damage lines (`40-54 fire damage`, `73 fire damage (2 sec)`), keeping Magma Totem's per-tick damage + `(2 sec)` period rather than converting to DPS, and sharing the existing Fire damage color row (`totemFireDamage`) with their own preview cards under Fire Totem. Utility totems and Fire Nova Totem (13 skipped spells: Fire Nova, Poison/Disease Cleansing, Tremor, Grounding, Earthbind, Stoneclaw, Sentry, Decoy, Calls and Recall) keep their original text.

### What the client gives

Verified in game on build 1.60.1.71139 (and Forever's DB2 tables of build 1.60.1.70938):

- Spell tooltips from SpellBook (`GetSpellBookItem`), ActionBar (`GetAction`), Totem Bar (`MultiCastActionBarFrame`), Trainer (`GetTrainerService`) and chat links (`ItemRefTooltip`) emit the totem's description as `Enum.TooltipDataLineType.SpellDescription` (34), with `tooltipData.type == Spell` (1) and `tooltipData.id == spellID`. Talent tooltips (`GetTraitEntry`) are skipped on purpose (user decision, 2026-12-03) so they keep Blizzard's full text and avoid tainting `Blizzard_SharedTalentUI`.
- Active totems (`TooltipDataType.Totem`, 18) carry the slot in `tooltipInfo.getterArgs[1]`; `GetTotemInfo(slot)` returns the spell ID as its 7th value.
- `C_Spell.GetSpellDescription` returns `""` on the referenced aura spells (`8076`, `5672`, etc.), whose text lives in `AuraDescription_lang`, so dynamic values (talents like Enhancing Totems, Guardian Totems, Restorative Totems, Improved Weapon Totems, Call of Flame, Totemic Mastery, Tier 1 3-piece bonus and Spell Power scaling on Healing Stream, Searing and Magma Totems) are read directly from the resolved `lineData.leftText`.

### TotemData.lua

`scripts/update-totems.ps1 [-Build <build>] [-From <folder>] [-Output <file>] [-AcceptRemovals]` generates `StatsTrimmer/TotemData.lua` from Forever's `SpellTotems`, `SpellName`, `Spell`, `SpellEffect`, `SpellMisc`, `SpellDuration`, `SpellRadius`, `SpellRange`, `SpellDescriptionVariables` and `SpellXDescriptionVariables` tables on wago.tools.

- It resolves 56 totem spells across 14 families: Strength of Earth (5), Stoneskin (6), Frost Resistance (3), Flametongue (4), Searing (6), Magma (4), Fire Resistance (3), Healing Stream (5), Mana Spring (4), Mana Tide (4), Grace of Air (3), Nature Resistance (3), Windwall (3) and Windfury (3).
- Each `ns.TOTEMS[spellID]` entry stores `{ stat, scope, numbers, health, radius, fixedRadius, minutes | seconds, value | minValue/maxValue, perSeconds, tickSeconds, procChance, extraAttacks, minus, range, noSign }` — the fixed numbers the description always shows (e.g. totem health `5`, duration `5`, `12`, `20`, `30..55`, tick period `2` or `3`, Windfury's `20%` and `1`, and the fixed range/radius `20` or `8` for Searing/Magma), the totem's health points (`5`), the base radius (`30`, `20`, or `8`), and the exact `[minValue, maxValue]` bounds (unbounded `maxValue` for Healing Stream, Searing and Magma, which scale with Spell Power; Searing's `minValue` comes from `EffectBasePointsF` and `Variance`, and Searing/Magma's school comes from `SpellMisc.SchoolMask`).
- Like the other generators, it checks required tables/columns and refuses empty results or unexpected spell removals unless `-AcceptRemovals` is passed.

### Matching a totem description

`ns.GetTotemReplacement(text, entry)` (`TotemRules.lua`):

1. Extracts every number from the description (stripping plural escapes and joining thousands separators) and removes the entry's fixed `numbers`; if any fixed number is missing, keeps the original text.
2. For offensive totems (`fixedRadius = true`), the radius is already checked among `numbers` (Totemic Mastery only increases beneficial totem radius), so the remaining numbers are strictly the damage value (1 for Magma, 2 for Searing's `lo-hi` range), checked against `>= minValue` (`lo <= hi` for ranges). For buff totems, resolves the remaining numbers against the allowed radii (`radius`, `radius + 10` for Totemic Mastery or Tier 1 3P, `radius + 20` with both — Tier 1 isn't out yet on Forever, so its 3P bonus is unverified in game) and the entry's `[minValue, maxValue]` bounds. If zero or more than one valid assignment exists (for example, Healing Stream with `{30, 40}` where radius and tick heal could be swapped), it keeps the original text instead of guessing.
3. Emits each benefit or damage line and metadata piece on its own line:

| Totem | English | esES |
|---|---|---|
| Strength of Earth R5 | `+53 strength` / `5 health` / `Raid` / `30 yd` / `5 min` | `+53 fuerza` / `5 p. de salud` / `Banda` / `30 m` / `5 min` |
| Stoneskin R6 | `-30 physical damage` / `5 health` / `Party` / `30 yd` / `5 min` | `-30 daño físico` / `5 p. de salud` / `Grupo` / `30 m` / `5 min` |
| Healing Stream R5 | `+27.5 HP5` / `5 health` / `Party` / `30 yd` / `5 min` | `+27.5 HP5` / `5 p. de salud` / `Grupo` / `30 m` / `5 min` |
| Mana Tide R4 | `+483.3 MP5` / `5 health` / `Party` / `30 yd` / `12 sec` | `+483.3 MP5` / `5 p. de salud` / `Grupo` / `30 m` / `12 s` |
| Flametongue R4 | `+17-55 fire damage` / `5 health` / `Raid` / `30 yd` / `5 min` | `+17-55 daño de fuego` / `5 p. de salud` / `Banda` / `30 m` / `5 min` |
| Searing R6 | `40-54 fire damage` / `5 health` / `20 yd` / `55 sec` | `40-54 daño de fuego` / `5 p. de salud` / `20 m` / `55 s` |
| Magma R4 | `73 fire damage (2 sec)` / `5 health` / `8 yd` / `20 sec` | `73 daño de fuego (2 s)` / `5 p. de salud` / `8 m` / `20 s` |
| Windfury R3 | `20%: +1 extra attacks` / `+246 melee attack power` / `5 health` / `Raid` / `30 yd` / `5 min` | `20%: +1 ataques extra` / `+246 poder de ataque cuerpo a cuerpo` / `5 p. de salud` / `Banda` / `30 m` / `5 min` |

- Benefit/damage line(s) take the totem stat's color (`ns.db.colors[kind]`, with Flametongue, Searing and Magma sharing `totemFireDamage`), `Party`/`Raid` (buff totems only) take `totemParty`/`totemRaid`, and health, range and duration have `kind = nil` so they stay Blizzard's default spell gold (`NORMAL_FONT_COLOR` / `lineData.leftColor`).

## Localization

Stats Trimmer has no translations of its own: everything it shows in a language other than English is one of Blizzard's own strings.

### The Language setting

`ns.db.language` is `CLIENT` (default) or one of the bundled languages. It covers everything that comes from Blizzard: the compact lines, the color row labels and the window's Blizzard texts. Changing it in the window applies at once: the window's texts, the preview and the shown item tooltips are rebuilt.

The client only loads its own language's strings, so the other languages are bundled:
- `StatsTrimmer/Locales.lua` holds the strings of **enUS, deDE, esES, esMX, frFR, itIT and ptBR**: every `ITEM_MOD_*_SHORT` stat name, the few interface strings the window uses, the words of consumable lines (`HEALTH`, `MANA`, `COMBAT_XP_GAIN`, `ARMOR`, `INT_SPELL_DURATION_SEC`, `INT_SPELL_DURATION_MIN`, `INT_SPELL_DURATION_HOURS`), the alchemy tab's names (`ALCHEMY`, `STAT_CATEGORY_ATTRIBUTES`), the misc tab's (`MISCELLANEOUS`), the totems tab's (`UNIT_NAME_FRIENDLY_TOTEMS`, `PARTY`, `RAID`, `SPELL_RANGE`, `HP_TEMPLATE` — with esES using Blizzard's esMX `"%d p. de salud"`, `BINDING_NAME_MULTICASTACTIONBUTTON1..4`, `RESISTANCE2/3/4_NAME`, `RANGED_DAMAGE_TOOLTIP`, `EXTRA_ATTACKS` and the 13 `TOTEM_*` spell names), the Well Fed buff's name as `WELL_FED`, the experience from kills as `KILL_EXPERIENCE`, what Rumsey Rum's line says at its end as `DRUNK`, and the male names of Forever's 9 classes.
- It is generated by `./scripts/update-locales.ps1 [-Build <build>] [-LocaleBuilds @{ <locale> = <build> }] [-From <folder>]` from Forever's `GlobalStrings`, `ChrClasses`, `SpellName` and `Spell` on wago.tools (`https://wago.tools/db2/GlobalStrings/csv?build=<build>&locale=<locale>`, and the same for the others). For build 1.60.1.70338 the GlobalStrings match the client exactly (checked against an in-game dump); for 1.60.1.70425, `SECONDS_ABBR`, `ITEM_COOLDOWN_TOTAL`, `STAT_CATEGORY_WEAPON_SKILLS` and `ITEM_MOD_MANA_REGENERATION_SHORT` were checked in game on 2026-10-16.
  - It writes nothing when a table lacks rows or a column it reads, a language lacks a string the addon shows (or has fewer than `-MinimumStatNames` stat names), a language's texts are all the English ones, or a string the file had would go, unless `-AcceptRemovals` says that is expected.
  - Since build 1.60.1.70374, wago.tools gives the English texts for itIT. Its texts come from 1.60.1.70338, the last build with Italian ones (`-LocaleBuilds`, which the file's header names).
  - It also writes `spec/fixtures/ClientStrings-ruRU.lua`, a ruRU client's strings, class names, creature type names (`CreatureType`) and Well Fed name, for the fake ruRU client of the specs.
  - `ChrClasses`' `Name_male_lang` matches `LocalizedClassList(false)`.
  - `WELL_FED` is spell 19705's name, the same spell the client is asked for.
  - `KILL_EXPERIENCE` is the aura description of the experience bonus (spell 1243969) without its number and verb/preposition: "Experience gained from kills increased by $w1%." gives "Experience gained from kills", "Experiencia obtenida al matar enemigos aumentada un $w1%." gives "Experiencia obtenida al matar enemigos", "Durch Siege erhaltene Erfahrung um $w1% erhöht." gives "Durch Siege erhaltene Erfahrung", and ruRU's "Повышает количество опыта, получаемого за убийство противников, на $w1%." gives "опыта, получаемого за убийство противников". The bonus only counts for kills, and Blizzard has no shorter string that says so. Check the result in every language when the build changes. itIT's is in English, as its description isn't translated.
  - `DRUNK` is Rumsey Rum's description (spell 20875) after its last variable, without the punctuation (or Korean's duration postposition "동안") that ends the duration: "Increases Stamina by $s1 for $d and gets you drunk to boot!" gives "and gets you drunk to boot!", "Aumenta el aguante en $s1 p. durante $d ¡y por si fuera poco, te emborracha!" gives "¡y por si fuera poco, te emborracha!", and ruRU's "Повышение выносливости на $s1 ед. на $d. и жуткое опьянение!" gives "и жуткое опьянение!". ptBR's "$d, além de embebedar você." gives "além de embebedar você.". The Grog's own words differ ("füllt Euch bis oben hin ab!") but say the same. Blizzard has no shorter string for being drunk: only chat messages like "You feel drunk. Woah!". Check the result in every language when the build changes.
  - Non-Latin client locales (`ruRU`, `koKR`, `zhCN`, `zhTW`) get every other string straight from the game, so `Locales.lua` bundles only `KILL_EXPERIENCE` and `DRUNK` for them in `ns.CLIENT_LOCALE_STRINGS` (kept separate from `ns.LOCALE_STRINGS` so the language dropdown still offers only English besides their own).
- Forever's itIT data has no class names, so Italian shows the English ones, lacks `SpellName` rows for five Classic-only totems (`TOTEM_FROST_RESISTANCE`, `TOTEM_FIRE_RESISTANCE`, `TOTEM_AGILITY`, `TOTEM_NATURE_RESISTANCE`, `TOTEM_RANGED_DAMAGE`, which fall back to English), and a few of its strings are in English too ("Weapon Skills").
- **Run the script again when the client build changes**, and commit the new file.
- These are Blizzard's texts, not covered by the addon's MIT license.
- `/reload` doesn't load a file new in the `.toc`, so right after the update that added `Locales.lua` the addon runs without it until the client restarts. `Config.lua` starts both tables empty: the texts are the client's and the English fallback is the addon's own (`ns.ENGLISH_NAMES`), with no Lua errors. The same goes for `FoodData.lua`: with `ns.FOODS` empty, food's Use lines keep their text until the restart. 0.6.0 added `AlchemyData.lua` and renamed `FoodRules.lua` to `ConsumableRules.lua`, so a `/reload` right after it loads `FoodData.lua` without the rules: `Tooltip.lua` then leaves every Use line as it is (`ns.GetFoodReplacement` is missing), and `ns.ALCHEMY` stays empty. `MiscData.lua`, new in the `.toc` after 0.6.0, is the same: until the restart, `ns.MISC` stays empty and scrolls and other consumables keep their text. `TotemData.lua` and `TotemRules.lua` are the same: until the restart, `ns.TOTEMS` stays empty and `ns.GetTotemReplacement` is missing, so totem descriptions keep their text. `Localization.lua` and `ClassPalette.lua` (0.5.1) have no such fallback: until the restart, tooltips and the color picker give Lua errors.

Which languages the dropdown offers depends on the client's font (`ns.GetOfferedLanguages`):
- clients with the Latin alphabet: their own language plus every bundled one;
- ruRU, koKR, zhCN and zhTW clients: their own language (from the game, not bundled) and English. A Latin font can't show Cyrillic, Korean or Chinese, and those fonts may lack accented letters.
- enGB isn't a bundled language, so an enGB client gets the same as a ruRU one: its own (English) and enUS. Not handled on purpose.
- Language names come from `LocaleUtil.GetLocaleDisplayName` (`LFG_LIST_LANGUAGE_*`), in the client's language: «Inglés», «Alemán»…

SavedVariables are per account, so a language chosen on one client can be loaded on another. `ns.ResolveLanguage` shows the client's own language when the saved one is the client's language, or one the client doesn't offer. The saved value isn't changed, so it applies again when the client changes back.

Text lookup:
- `ns.GetTextIn(language, name)`: the client's strings (`_G`) when `language` is `CLIENT`, otherwise the bundled table. The chosen language is `ns.GetLanguage()`.
- `ns.GetEnglishText(name)`: the client's strings on an enUS client, otherwise the bundled `enUS`.
- `ns.GetClientText(name)`: always the client's strings. Equip lines are recognized with these, since the tooltip is in the client's language.

### Compact lines

`ns.InLanguage` runs `ns.LocalizeLines` twice: with the chosen language's names, then with English names for any line still left.
- The names are lowercased with `C_Intl.ToLower` (display lowercase that follows the client's language rules; `string.lower` if it returns nothing). Blizzard's own capitalization is uneven ("Daño Arcano", "golpe").
- German keeps Blizzard's capitals (`ns.DisplayCase`), in the names, the details and the color row labels: German nouns are capitalized, and lowercasing them is wrong (`+10 Ausdauer (15 Min.)`, not `+10 ausdauer (15 min.)`). User decision (2026-11-17, issue #13). It applies to German chosen in the addon, and to the client's language on a deDE client. Two names then start with a capital that mid-line German wouldn't have, as Blizzard writes them: `+1% Kritischer Trefferwert`, `+5% Durch Siege erhaltene Erfahrung`. Its English fallback is lowercased like any other.
- A line naming several stats becomes one line per stat: a group of weapon skills, or several creature types on one line.
- MP5 and HP5 lines have no stat names, so they read `+4 MP5` and `+5 HP5` in every language.
- Consumable lines' details use Blizzard's words too, in the names' case: `INT_SPELL_DURATION_SEC` ("%d s"), `INT_SPELL_DURATION_MIN`, `INT_SPELL_DURATION_HOURS` (its plural escape resolved: "1 hour", "2 hrs", "2 Stunden"), `WELL_FED` and `DRUNK`. A line lacking one of them goes to the English pass whole. `/s` is the same in every language. MP5 and HP5 lines keep their name and get only their duration translated: `+12 HP5 (1 h)`.
- The experience bonus is named `KILL_EXPERIENCE`, not `COMBAT_XP_GAIN` ("Experience"): it only counts for kills. Its color row is still labelled with `COMBAT_XP_GAIN`.
- A name is skipped when it is missing or untrusted (see [Creature types](#creature-types)), and the line goes to the next pass. The addon's own English (`ns.ENGLISH_NAMES`, `+10 spell damage`) is only the last resort.

On esES that gives `+10 daño con hechizos`, `+1% golpe`, `+6 poder de ataque contra bestias`, `+10 poder de ataque (bien alimentado, 15 min)`; in English `+10 spell damage`, `+1% hit`, `+6 attack power vs beasts`, `+10 attack power (well fed, 15 min)`.

Blizzard's data has mistakes that fall back to English:
- esES spell damage vs beasts says "…contra mecánicos" and vs mechanicals "…contra humanoides";
- deDE uses two words for beasts ("Wildtiere", "Bestien"), so spell damage vs beasts isn't trusted either;

### Interface

| Where | Blizzard string |
|---|---|
| Original text key options | `CTRL_KEY`, `ALT_KEY`, `SHIFT_KEY` ("Control", "Alt", "Mayús" on esES) |
| Headers | `COLORS`, `PREVIEW` |
| Reset buttons | `RESET` |
| Preview | `ITEM_BIND_ON_EQUIP`, `ITEM_MOD_STAMINA_SHORT` |
| Tabs | `COMBAT`, `MINIMAP_TRACKING_VENDOR_FOOD`, `ALCHEMY`, `MISCELLANEOUS`, `UNIT_NAME_FRIENDLY_TOTEMS` ("Combate", "Comida y bebida", "Alquimia", "Miscelánea", "Tótems" on esES) |
| Color section titles | `STAT_CATEGORY_ATTACK`, `STAT_CATEGORY_DEFENSE`, `SPELLS`, and `DAMAGE` followed by the addon's " extra" ("Ataque", "Defensa", "Hechizos", "Daño extra" on esES); in the alchemy tab, `STAT_CATEGORY_ATTRIBUTES` ("Atributos") first |
| Totem preview groups & cards | `BINDING_NAME_MULTICASTACTIONBUTTON1..4` ("Tótem de Tierra", "Tótem de Fuego", "Tótem de Agua", "Tótem de Aire") and the 13 `TOTEM_*` spell names |
| Color row labels | each kind's `stat`, lowercased (as it is in German). MP5 and HP5 read "MP5" and "HP5". "Attack power vs type" is `ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT` without its last word: "poder de ataque contra …"; "spell damage vs type" is `ITEM_MOD_SPELL_DAMAGE_VS_UNDEAD_SHORT` the same way. Weapon skills are `STAT_CATEGORY_WEAPON_SKILLS`. Food and drink: `HEALTH`, `MANA`, `COMBAT_XP_GAIN`, the primary stats' `ITEM_MOD_*_SHORT` and `ARMOR`. Alchemy: the same, and `ITEM_MOD_SPELL_RESISTANCE_ALL_SCHOOLS_SHORT`. Misc: the primary stats' and `ARMOR`. Totems: strength, physical damage, frost/fire/nature resistance, fire damage, HP5, MP5, agility, ranged damage, melee attack power, `PARTY` ("grupo") and `RAID` ("banda") |
| Class color palette | the class names on hover: `LocalizedClassList(false)` on the client's language (Forever has no `LOCALIZED_CLASS_NAMES_MALE`), `ns.LOCALE_CLASS_NAMES` on the others |
| Language options | `LocaleUtil.GetLocaleDisplayName` |

Each falls back to Blizzard's English, then to the addon's English. The rest are the addon's own phrases and stay in English: the row titles, the help text, the tabs' and the spell power checkboxes, "Reset these colors", "Sample Item", "Sample Food", "Sample Potion", "Sample Consumable", the minimap tooltip and the Options panel.

Translated text can be longer, so:
- buttons are sized to their text plus a padding with `SetTextToFit` (`UIButtonFitToTextBehaviorMixin`, part of `UIPanelButtonTemplate`, which lets them get narrower too: `fitTextCanWidthDecrease`);
- row labels sit between the swatch and the Reset button without wrapping, and `FitWindow` widens the colors panel to the longest one, so none is cut off;
- the preview's longest line varies too, so the window widens to the largest of the preview tooltips, which take turns in the same place. In frFR it is the sample potion's "+105 dégâts des sorts contre les élémentaires (5 min)", longer than the sample food's "+5% expérience gagnée en tuant des adversaires" and the sample item's "+20 dégâts des sorts contre les morts-vivants". Clients in other languages use their own texts, which can't be measured beforehand.

### Testing another language

Choosing another language in the addon covers most checks. Switching the game text language in Battle.net (Forever's game settings) downloads that language's texts and fonts, which is still needed to check creature type recognition in that language (Nudillos-style items).

`/dump` shows any client string, e.g. `/dump ITEM_MOD_ATTACK_POWER_VS_BEAST_SHORT`.

## Tests

Unit tests run on LuaJIT 2.1 (Lua 5.1 compatible) through `spec/runner.lua`, a minimal busted-compatible runner, so specs also run under real busted.

- The runner supports `describe`, `it`, `before_each`, `assert.are.same/equal/near` and `assert.is_nil/is_not_nil/is_true/is_false`. Only use those.
- Each spec file starts with a clean set of `describe` blocks, defers running tests until the whole `describe` block is built (so `before_each` works anywhere in it), reports stack traces on failure, and fails if a file runs 0 tests.
- `spec/helpers.lua` `LoadAddon(name, files, env)` loads addon files with `(addonName, ns)` like the client does. Without `env`, only pure files can be loaded.
- Game-facing files are tested against `spec/fakes.lua` (`fakes.NewWoW()`). Its environment exposes only WoW's Lua 5.1 globals (no `io`, `os`, `require` or `debug`, matching the client's sandbox), and it is a fake WoW API that records scripts, hooks, events, tooltip lines, colors, positions, the color picker, the radio menus, check button states, Settings registrations, secret texts and `ExecuteFrameScript` calls. Its line pre-calls run for their line type, like the client's (a line without `type` is a None line), and `C_Spell.GetSpellName` reads `wow.spellNames`. Its class colors (`fakes.CLASS_COLORS`) are made exact in hex. Its `ColorPickerFrame` is a frame like Blizzard's: setting it up or changing `Content.ColorPicker`'s color runs `swatchFunc`, and hiding it runs its `OnHide` hooks. Blizzard's tooltips (`EmbeddedItemTooltip` too) have secure global names for `issecurevariable`; frames the addon or the specs create don't.
  - The default world is an esES client whose globals are the bundled esES strings (`fakes.LocaleStrings("esES")`, which match the client exactly) and the client strings Locales.lua doesn't bundle (`fakes.ES_CLIENT_STRINGS`: the Equip and Use prefixes, `ITEM_COOLDOWN_TOTAL`, `SECONDS_ABBR`, `MINUTES_ABBR`). `fakes.NewWoW({ locale = "enUS" })` has only the prefixes, which exercises the fallbacks. `fakes.NewWoW({ locale = "ruRU" })` is a client whose language isn't bundled, with a ruRU client's real strings, class and creature type names (`fakes.ClientStrings("ruRU")`, from `spec/fixtures/ClientStrings-ruRU.lua`).
  - `fakes.FoldCase` stands in for `C_Intl.FoldCase` and `C_Intl.ToLower` for the letters the specs use: ASCII, É and the Cyrillic alphabet.
  - Load into it with `helpers.LoadAddon(name, files, wow.env)` or `helpers.StartStatsTrimmer(wow)`, which loads the full `.toc` and fires `ADDON_LOADED`.
  - Drive it with `fakes.Fire(frame, script)`, `fakes.ClickCheckButton(button)` (which toggles the button before `OnClick`, like the client) and `fakes.FireEvent(wow, event, ...)`.
  - Text is measured with `fakes.TEXT_METRICS` (6 per character, 14 per tooltip line, 20 of tooltip padding), which a world can change in `wow.textMetrics`. `UIParent` is 1365×768.
  - Tooltips: `fakes.ItemTooltip(wow, data)` is another addon's tooltip in the middle of processing, for calling the pre-call directly. `fakes.ShowItem(wow, tooltip, owner, anchorType, data)` fills one like the client: `SetOwner`, then `ProcessInfo`, which runs the registered line pre-calls and the tooltip post-calls other addons add (`TooltipDataProcessor.AddTooltipPostCall`, `wow.postCalls`), and shows it. `fakes.AppendItem(wow, tooltip, data)` appends an item's data like Blizzard's comparison tooltips. Like Blizzard's, `ProcessInfo` keeps the tooltip's infos and `RefreshData` processes them again (`TooltipDataHandlerMixin:RebuildFromTooltipInfo`), losing lines added with `AddLine` after them; `refreshCount` counts the rebuilds. So the specs check what a rebuilt tooltip shows: the compact text, the original while the key is held, and the compact text again.
  - Frame methods the specs don't care about are listed explicitly as no-ops. Any other missing method fails, so a misspelled WoW method is caught.
- Every `.toc` file must be loaded by some spec, otherwise LuaCov silently leaves it out. `spec/addon_load_spec.lua` loads the whole `.toc`.
- Test observable behavior: the lines and colors shown, saved settings, positions, what opens or closes. Don't test calls like `SetSize`; layout isn't asserted, except the window's size contract: the preview and every row label fit, in every language, and the scaled window and tabs fit within the screen bounds.
- Expected values (labels, names) are written in the spec, not copied from the code's tables, so typos are caught.
- When adding tests, check that they catch a real bug: change the code on purpose, see the right test fail, restore.

Coverage uses LuaCov, configured in `.luacov` (only `^StatsTrimmer/`). It runs with `luajit -joff`, because JIT-compiled code skips line hooks. The generated files (`Locales.lua`, `FoodData.lua`, `AlchemyData.lua`, `MiscData.lua`, `TotemData.lua`: their first line says "Generated by") are mostly data, which any spec that loads them covers whole, so `coverage.ps1` reports them apart and requires 95% of the hand-written code. On 2026-12-04 it was 100% of 1748 hand-written lines and of 970 generated ones, with 534 tests.

The generators are tested on CSV fixtures, a few real rows of each table (`spec/fixtures/consumables`, `spec/fixtures/totems`, `spec/fixtures/locales`, from build 1.60.1.70425, 1.60.1.70938 for the scrolls, other consumables, Rumsey Rum and Shaman totems, and 1.60.1.70338 for itIT), with no network: `test-generators.ps1` runs them, `spec/generators/*_spec.lua` check what they wrote against expected values written in the specs, and it checks what they refuse to write (a missing column or row, tables that don't agree, a language that is all English, removals), that a relative `-Output` is taken from the current location, and that a generator stops when StyLua fails. `test-release.sh` runs `publish-release.sh` against stand-ins for `git` and `gh`, from every state a failed release can leave.

The tests cover the logic. Game-facing behavior still has to be checked in game, and so do two things the specs only check as numbers: dragging the settings window to the screen's bottom edge (the fake doesn't clamp), and what a scaled window looks like.

## CI and releases

GitHub Actions, in `.github/workflows/`:

- `ci.yml` runs on every pull request, and by hand from the Actions tab:
  - `stylua --check .` (StyLua 2.5.2) and `luacheck .` (Luacheck 1.2.0);
  - `test.ps1`, `coverage.ps1`, `test-generators.ps1` and `test-release.sh` on Ubuntu's LuaJIT 2.1 with LuaCov 0.17.0;
  - `package.ps1`. The zip it builds is attached to the run as an artifact, to try a pull request in game.
- `release.yml` runs on every push to `main`, i.e. every merged pull request. It runs the same checks, then `publish-release.sh` publishes the GitHub release of the `.toc` version unless it is already released:
  - the tag `v<version>`, on the merged commit;
  - `StatsTrimmer-v<version>.zip`: the `StatsTrimmer` folder, with `LICENSE` inside it;
  - as notes, that version's CHANGELOG section plus the installation steps.

  The tag, the release and its zip are checked one by one. A new version is made as a draft with its zip, checked, then published, which makes the tag. A run that failed halfway is completed by running it again: a draft without a tag is replaced, and a tag on this commit gets whatever its release lacks. A version released from an earlier commit is left alone, so a push that doesn't change `## Version` publishes nothing; if that release is incomplete, the run fails, to be fixed by hand.

To release a version, in its pull request:

1. Set `## Version: X.Y.Z` in `StatsTrimmer/StatsTrimmer.toc`.
2. Rename `## Unreleased` in `CHANGELOG.md` to `## vX.Y.Z (<date>)`.
3. Merge it.

The `.toc` version must always have a CHANGELOG section: `package.ps1` fails without one, so the pull request's CI catches it before the merge.

`package.ps1` builds the same files locally, in `.release/` (gitignored), from the committed files: it refuses changes to `StatsTrimmer/`, `CHANGELOG.md` or `LICENSE` that aren't committed, as the version, the notes and the zip would come from different states. It then checks the zip: only the `StatsTrimmer` folder, whose `.toc` has the version and loads files that are there, and `LICENSE`. When StyLua or Luacheck are updated locally, update their versions in `ci.yml` too.

## WoW API rules

- Verify every WoW API function, event, widget method, template and CVar before using it. Check it against the `forever` branch of [wow-ui-source](https://github.com/Gethe/wow-ui-source), starting with `Interface/AddOns/Blizzard_APIDocumentationGenerated/`.
- To search Blizzard's code, use a shallow clone (~34 MB): `git clone --depth 1 --single-branch --branch forever https://github.com/Gethe/wow-ui-source.git`. Check that `version.txt` matches the client build.
- Many Blizzard addons have `Mainline/`, `Classic/` and `Camelot/` subfolders; `Camelot/` holds Forever-specific code. Read the `.toc` to see which file actually loads for game type `camelot`. For example, the Addon Compartment is `mainline` only, so it doesn't exist in Forever.
- GlobalStrings (e.g. `ITEM_SPELL_TRIGGER_ONEQUIP`) are not in that repo. Check them in game with `/dump`.
- The `ketho.wow-api` annotations cover Retail/Classic in general. They are not proof that an API exists in Forever.
- Protected actions are blocked in combat (`InCombatLockdown()`). The restricted list is in `RestrictedActionsDocumentation.lua` on that branch.
- Forever addons worth reading: ForeverQuestTint, ForeverDungeonJournal, TalentsForeverBook. Multi-version addons use the `_Camelot` `.toc` suffix for Forever (e.g. `Prat-3.0_Camelot.toc`). Inside a single `.toc`, Forever-only files can be gated with `[AllowLoadGameType camelot]` (see BugSack's `.toc`).

## Code conventions

What the code already does, so new code reads like the rest. Where a file breaks one of these, follow the convention, not the exception.

### Formatting and linting

- Formatting is owned by `stylua.toml`: tabs, double quotes, 120 columns, LF.
- Luacheck runs with `std = "lua51"` and explicit globals. When code reads a new WoW global, add it to `read_globals` in `.luacheckrc`. Globals the addon writes go in `globals` (SavedVariables, `SLASH_*`, `SlashCmdList`).
- The AddOns list groups addons by the exact localized `## Category` value. Always add the `Category-<locale>` variants (see `StatsTrimmer.toc`), or the addon ends up in a separate English-named group on non-English clients.
- Get the addon name from `local addonName = ...`. SavedVariables are only populated once `ADDON_LOADED` fires for that addon, so initialize them there.

### Lua

- Each file has one job and opens with a comment that says what it is. A pure file also says why: "No WoW API here: everything that comes from the game is passed in, so this file can be unit tested outside the game." Then `local _, ns = ...` (`local addonName, ns = ...` only where the name is used, as in `Core.lua`).
- Files share state only through `ns`. The only globals the addon writes are its SavedVariables and the frames that need a name.
- Names:
  - exported functions are `ns.PascalCase` (`ns.GetTotemReplacement`), exported data tables `ns.UPPER_SNAKE` (`ns.COLOR_KINDS`);
  - a file's constants and lookup tables are `UPPER_SNAKE` (`TOTEM_KINDS`, `KEY_DOWN_CHECKS`). Related numbers go on one line, under a comment that says what each is: `local ROW_HEIGHT, SECTION_HEADER_HEIGHT, SECTION_GAP = 24, 26, 6`;
  - local functions are `PascalCase` (`ExtractRemaining`, `CanReplace`), and so are parameters that hold a function (`GetText`, `FoldCase`, `Add`);
  - local variables, a file's state, table fields and saved settings are `camelCase` (`selectedTab`, `wellFedMinutes`, `disabledTabs`);
  - line kinds, settings tabs and color sections are `camelCase` string keys (`spellDamage`, `alchemyAttack`, `totemHp5`), the same key wherever it is used;
  - a Blizzard text and the addon's English for it go in pairs: `labelGlobal` and `label`, `titleGlobal` and `title`;
  - only frames that need a global name get one, starting with `StatsTrimmer` (`StatsTrimmerOptionsFrame`, `$parentTab1`); the rest are anonymous.
- A file that calls `ns` helpers often keeps them in locals at its top (`local StatLine = ns.StatLine`). Those helpers come from files earlier in the `.toc`.
- Rules never guess. They return `nil` to keep the original line, `{}` to remove it, or the compact lines. Any doubt (two possible owners, a missing number, a cooldown they don't know) is `nil`.
- Nothing is matched by English text: recognition uses the client's strings and the numbers (see [How a line is matched](#how-a-line-is-matched)).
- Line pre-calls return `false` early on anything unexpected, `true` only after adding their lines, and never change `lineData`. Game-facing code checks `ns.db`, which is nil until `ADDON_LOADED`; the window's code runs after it, so it doesn't check.
- Code that needs a file new in the `.toc` checks that its functions exist (`not ns.GetTotemReplacement`): `/reload` runs without that file until the client restarts (see [The Language setting](#the-language-setting)).
- Blizzard's functions are hooked (`hooksecurefunc`, `HookScript`), never replaced, and each hook is installed once. Tables keyed by other addons' frames are weak-keyed: `setmetatable({}, { __mode = "k" })`.
- The window is built from Blizzard templates and atlases (see `OptionsWindow.lua` in [Architecture](#architecture)). Widths come from the texts (`SetTextToFit`, `GetUnboundedStringWidth`), and layout numbers are named constants at the top of the file.
- Generated files start with `-- Generated by scripts/<name>.ps1 …` and "Don't edit it by hand": change the generator and run it again. `coverage.ps1` counts them apart by that first line.
- Comments are English sentences above each function, table and constant that isn't obvious. They say what it is and why, with real examples in quotes (`"+10 spell damage"`, `"(1 |4Sec:Sec; Cooldown)"`). No LuaDoc annotations and no TODOs. A change that makes a comment wrong fixes it.

### Specs

The rules in [Tests](#tests) apply. Besides:

- A spec is named after the file it tests, `spec/<file>_spec.lua` in snake case (`totem_rules_spec.lua` for `TotemRules.lua`); `addon_load_spec.lua` loads the whole `.toc`. The generators' specs are in `spec/generators/`.
- A spec file opens with what it tests and where its texts come from: "Real cases seen in-game on an esES client", or that a text is made up.
- `describe` names the subject and `it` finishes the sentence: `describe("food lines that keep their text")`, `it("when its cooldown is 1 of a longer unit")`. One scenario per `it`.
- Game-facing specs build a fresh world in `before_each` (`wow = fakes.NewWoW()`, `ns = helpers.StartStatsTrimmer(wow)`). Saved settings go in `wow.env.StatsTrimmerDB` before it starts.
- Expected lines are written out, in esES with the game's real text when it is known, through a small helper: `L("health", "+530 health (24 sec)")`. A loop over cases puts the case in what it compares, so a failure says which one: `assert.are.same({ spellID, true }, { spellID, lines ~= nil })`.

### Scripts

- PowerShell 7. A script opens with a comment that says what it does, with a `Usage:` line, then a typed `param()` block whose defaults come from `$PSScriptRoot`, then `$ErrorActionPreference = "Stop"`.
- Functions use approved Verb-Noun names (`Read-Table`, `ConvertTo-LuaString`, `Resolve-Duration`); variables are `camelCase`.
- Errors are `throw` with a full sentence that says what was left untouched: "…so $Output is left as it is".
- Generators read and check everything before writing anything, compare their result with the file it replaces, and refuse an empty result or removals unless `-AcceptRemovals` says they are expected. They write UTF-8 without BOM, with LF, then format the file with StyLua when it is installed.
- Bash scripts use small `snake_case` functions and `set -euo pipefail` (`test-release.sh` leaves out `-e` so it can count failures).
- `test-generators.ps1` and `test-release.sh` print `ok    <name>` or `FAIL  <name>` per case and exit with 1 when any failed.

### Docs and changelog

- This guide changes in the same change as the code it describes: the file's bullet in [Architecture](#architecture), the feature's section and any count it gives.
- A choice the user made is written "User decision (YYYY-MM-DD): …".
- Plain English sentences. Examples in English and esES, with the game's real texts.
- Every change players can see goes in `CHANGELOG.md` under `## Unreleased`, in the same pull request: what changes, with an example line. When the `.toc` gains or renames a file, it says to restart the game instead of using `/reload`. `README.md` and `docs/curseforge/StatsTrimmer.md` follow the same changes.

### A new kind of line

How the Misc and Totems tabs were added, in order:

1. The data: a generator in `scripts/update-*.ps1`, its fixtures (`spec/fixtures/<name>/`), its spec (`spec/generators/`) and its cases in `test-generators.ps1`. Running it writes `StatsTrimmer/<Name>Data.lua`.
2. The rules, in a pure file with its spec.
3. The `.toc`, with both new files, and the check for `/reload` above.
4. `Config.lua`: the tab in `ns.SETTINGS_TABS`, its color sections, its kinds with their samples, and their default colors. New stats get their English in `ns.ENGLISH_NAMES` (`Util.lua`). New Blizzard strings go in `update-locales.ps1`, which then writes `Locales.lua` again.
5. `Tooltip.lua`: the pre-call. New WoW globals go in `.luacheckrc`, and new APIs in `spec/fakes.lua`.
6. `OptionsWindow.lua`: the preview.
7. The specs that load the whole addon: `addon_load_spec.lua`, `config_spec.lua`, `tooltip_spec.lua` and `options_window_spec.lua`.
8. This guide, `CHANGELOG.md`, `README.md` and the CurseForge description.

## Commits

Format `type(scope): message`, in English.

- `type` is one of `feat`, `fix`, `chore`.
- `scope` is always present. It is free-form and names what the change touches, e.g. `ui`, `tooltip`, `rules`, `luacheck`.

Example: `fix(tooltip): match spell power line on esES client`.

Each change has its branch from `main`: `feat/<topic>`, `fix/<topic>`, `chore/<topic>`, or `release/vX.Y.Z` for a release (see [CI and releases](#ci-and-releases)). Its pull request is squash-merged into `main`. Its title becomes `main`'s commit, with the pull request's number: a sentence that says what changes for players, "Compact scroll and other consumable lines, in a Misc tab (v0.7.0)", or, for a pull request of one fix or chore, its commit's `type(scope): message`.
