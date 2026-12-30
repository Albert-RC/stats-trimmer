# Changelog

## v0.9.1 (2026-12-30)

- Food's kill experience bonus (`+5% опыта, получаемого за убийство противников`) and Rumsey Rum / Gordok Green Grog's drunk phrase (`+10 к выносливости (15 мин) и жуткое опьянение!`) now show in the client's language on Russian, Korean and Chinese clients instead of falling back to English.

## v0.9.0 (2026-12-23)

- Searing Totem (`40-54 fire damage`, `5 health`, `20 yd`, `55 sec`) and Magma Totem (`73 fire damage (2 sec)`, `5 health`, `8 yd`, `20 sec`) get compact lines too, covering all 14 totem families (56 spells on build 1.60.1.70938) with Call of Flame and Spell Power scaling preserved. Both share the existing Fire damage color row in the Totems tab, with their own preview cards under Fire Totem (13 cards total).
- Compact tooltip lines no longer inherit Blizzard's narrow paragraph wrapping, so tooltips widen to keep lines like `+246 poder de ataque cuerpo a cuerpo` on a single line.
- Colors, the per-tab compact checkboxes and the "Split spell power" setting are now saved **per character** (inside `StatsTrimmerDB`), so different characters can use their own colors and tab settings (for example, orange spell power on a Balance Druid and blue on a Mage). The original-text key, language, collapsed color sections and minimap button settings stay account-wide.
- Existing characters automatically inherit your previously saved colors, tab checkboxes and spell power split on their first login, then diverge independently when changed.
- New account-wide "Show minimap button" checkbox in the settings window (on by default): clear it to hide the minimap icon (settings remain reachable through **Options > AddOns > Stats Trimmer**).

## v0.8.0 (2026-12-04)

- Shaman buff totem tooltips get compact lines too, covering all 12 buff totem families (46 spells on build 1.60.1.70938, including Forever's Mana Tide Totem Rank 4) across SpellBook, ActionBar, Totem Bar, Trainer, chat links and active totems: Strength of Earth (`+53 strength`), Stoneskin (`-30 physical damage`), Fire/Frost/Nature Resistance (`+60 fire resistance`), Flametongue (`+17-55 fire damage`), Healing Stream (`+27.5 HP5`), Mana Spring (`+25 MP5`), Mana Tide (`+483.3 MP5`), Grace of Air (`+89 agility`), Windwall (`-64 ranged damage`) and Windfury (`20%: +1 extra attacks` and `+246 melee attack power`). Each detail sits on its own line: benefit, totem health (`5 health`, `5 p. de salud` on Spanish clients), target (`Party` or `Raid`), range (`30 yd`) and duration (`5 min`, `12 sec`). Talent, set bonus and Spell Power scaling are preserved, and offensive, utility and talent-tree totems keep their original text.
- The settings window has a fifth tab, Totems, with its own checkbox ("Compact totem lines"), 13 color rows (defaulting to Blizzard's spell yellow, including Party and Raid separately while health, range and duration keep the default yellow) and a scrollable preview with collapsible Earth, Fire, Water and Air totem cards.
- Holding the original-text key leaves `GameTooltip` owners that define `UpdateTooltip` (action bars, totem bar, bags and character pane) and active totems to Blizzard's own periodic refresh instead of calling `RefreshDataNextUpdate()`, avoiding tainting `GameTooltip`'s update state.
- After updating, restart the game instead of using `/reload`: the new files (`TotemData.lua` and `TotemRules.lua`) are only loaded on a restart.

## v0.7.1 (2026-11-17)

- German keeps the game's capitals, as German nouns are capitalized: `+10 Ausdauer (15 Min.)` instead of `+10 ausdauer (15 min.)`, in the tooltips, the preview and the color rows. Other languages stay in lowercase.

## v0.7.0 (2026-11-17)

- Food, drink, flask, elixir and potion data come from the game's new build, 1.60.1.70938: Morning Glory Dew gets compact lines, and the Elixir of Wisdom, now +3 intellect for 30 minutes, gets them again. The new Elixirs of Endless... keep their original text.
- Scrolls and other consumables get compact lines too, in a new Miscellaneous tab of the settings window with its own checkbox, "Compact scroll and other consumable lines", its own colors and a sample consumable. Scroll of Agility IV shows `+17 agility (30 min)`, R.O.I.D.S. `+25 strength (60 min)`, and Rumsey Rum `+10 stamina (15 min) and gets you drunk to boot!`, in the game's own words in the chosen language: `+10 aguante (15 min) ¡y por si fuera poco, te emborracha!`.
- The 1 second cooldown scrolls share is left out. Any other cooldown keeps the original text.
- After updating, restart the game instead of using `/reload`: the new file is only loaded on a restart.
- WoW: Forever now installs in `World of Warcraft\_forever_`: install the addon in `_forever_\Interface\AddOns`, not `_classic_beta_`.

## v0.6.0 (2026-10-18)

- Flasks, elixirs and potions get compact lines too. `Use: Increases the player's maximum health by 1,200 for 2 hrs. You can only have the effect of one flask at a time. This effect persists through death.` becomes `+1200 health (2 hrs)`, and Elixir of the Mongoose shows `+25 agility (30 min)` and `+2% critical strike (30 min)`.
- That covers flasks of health, mana, spell damage and resistances, elixirs of the primary stats, armor, health, spell damage, a spell school, healing, health or mana every 5 seconds (`+12 HP5 (1 hour)`) and crit, and potions of attack power, spell damage, healing, armor, resistances and attack power or spell damage against a creature type. Durations and stat names are the game's own, in the chosen language: `+1200 salud (2 h)`.
- The cooldown every elixir and flask shares (3 seconds) and every potion shares (2 minutes) is left out. Any other cooldown keeps the original text.
- Healing and mana potions, bandages, and anything whose text says something else (invisibility, water breathing, the Natural flasks' bonus in Hyjal's zones, rage) keep their original text.
- Holding Ctrl switches recipe tooltips at once too, such as AtlasLoot's alchemy and cooking recipes, which show the crafted item's lines. Before, they only switched when the mouse moved to another recipe.
- Each tab of the settings window has a checkbox to turn its lines on and off: "Compact equip lines", "Compact food and drink lines" and "Compact flask, elixir and potion lines". A cleared one leaves those lines in the game's own text; its colors stay as they are. The tab's settings sit under a divider and the tab's name, apart from the settings of the whole window.
- The settings window has a third tab, Alchemy, with its own color rows in collapsible Attributes, Attack, Defense, Spells and Damage extra sections, and a sample potion.
- After updating, restart the game instead of using `/reload`: the new files are only loaded on a restart.

## v0.5.1 (2026-10-16)

- An equip line with more than one percentage, such as a hit bonus next to a movement speed bonus, keeps its original text instead of losing the second one.
- Food whose cooldown is a minute or an hour keeps its original text, which shows it. Only the 1 second cooldown foods share is left out.
- The class colors no longer stay in the color picker, with it taller than usual, when another addon opens the picker while Stats Trimmer's pick is still open.
- The settings window keeps its tabs on screen at large UI scales, including when dragged to the bottom edge, and adjusts when the UI scale or display size changes.
- The game's texts are those of its current build, 1.60.1.70425. Italian keeps those of 1.60.1.70338, the last build with Italian texts available.
- When the game has no name for a stat, the addon's own English matches the game's: `+1% hit`, `+1% critical strike`.
- After updating, restart the game instead of using `/reload`: the new files are only loaded on a restart.

## v0.5.0 (2026-10-15)

- Food and drink get compact lines too. `Use: Restores 530 health over 24 sec. Must remain seated while eating.` becomes `+530 health (24 sec)`, and a drink `+803 mana (24 sec)`.
- Well Fed buffs show as the stat they give and how long it lasts, `+10 attack power (well fed, 15 min)`, plus `+5% experience gained from kills` when the game shows that bonus. Foods that restore a percentage every second read `+2% health/s (25 sec)`.
- Durations, "well fed" and the stat names are the game's own, in the chosen language: `+530 salud (24 s)`, `+10 poder de ataque (bien alimentado, 15 min)`.
- The settings window has two tabs, named with the game's own words: Combat, with the item sections, the sample item and the spell power setting, and Food & Drink, with rows for health, mana, experience and the stats only Well Fed buffs give (stamina, intellect, strength, agility, spirit and armor), and a sample food. Well Fed attack power, spell damage, healing and crit use their rows in Combat.
- "Reset all colors" is now "Reset these colors": it resets the open tab's colors only.
- Foods whose text says something else keep it as it is: alcohol, fishing and herbalism buffs, buffs that only work in one zone, and a few special foods.
- After updating, restart the game instead of using `/reload`: the new files are only loaded on a restart.

## v0.4.0 (2026-10-14)

- Every kind of compact line has its own color row now, including crit, spell hit, spell crit, dodge, parry, block value, weapon skills, spell damage against a creature type, ranged and feral attack power, and spell penetration.
- The color rows are grouped in Attack, Defense, Spells and Damage extra (the spell schools) sections, titled with the game's own names, and scroll inside the settings window. Click a section's title to collapse or expand it; the preview leaves out collapsed sections, and they stay collapsed next time.
- The settings window sizes itself to its texts in the chosen language: stat names are no longer cut off, and the preview always fits. It grows for languages with longer texts, but never gets smaller than its size in Spanish with every section open. On a screen too small for it (a large UI scale) it is scaled down to fit.
- The color picker shows the colors of the game's classes under the color wheel: hover one to see its class, in the chosen language, and click it to use it.
- The spell power setting says when it applies: "Split spell power into spell damage and spell healing when both values are the same".
- Holding Ctrl also switches other addons' own item tooltips at once, such as AtlasLoot's when it doesn't use the game's tooltip.

## v0.3.1 (2026-10-13)

- Holding Ctrl no longer removes the lines other addons add to an item tooltip, such as AtlasLoot's drop rate or DungeonJournal's source.
- Hidden tooltips that other addons use to read an item's text keep the original text, which is what those addons expect.

## v0.3.0 (2026-10-11)

- Every compact line starts with `+`, like the game's own item comparison: `+10 spell damage` instead of `≤10 spell damage`. The original "up to" is about how much of the bonus each spell gets, not the bonus itself.
- Spell power that adds damage and healing shows as one line, `+26 spell power`, like the game's item comparison, with its own color row. Items with separate damage and healing still get both lines.
- New "Split spell power into spell damage and spell healing" setting, off by default: with it on, spell power shows as `+26 spell damage` and `+26 spell healing`, as in v0.2.0.

## v0.2.0 (2026-10-11)

- The compact lines use the game's own stat names, in lowercase: `≤10 spell damage`, `+1% hit`; `≤10 daño con hechizos` on a Spanish client. MP5 and HP5 stay as they are.
- Spell power that adds damage and healing shows as `≤26 spell damage` and `≤26 spell healing`, like items with separate damage and healing.
- New "Language" setting: your client's language (default) or English, German, Spanish, Mexican Spanish, French, Italian or Portuguese. It changes at once, with no restart.
- The settings window uses the game's own texts in the chosen language: key names, headers, Reset buttons, the color rows and the preview.
- Lines against a creature type are recognized in more languages: capitals like "É" or "Ж" are matched whatever their case, and declined forms through the game's own stat names.
- Some clients name a few "vs creature" stats wrongly (the Spanish client calls spell damage vs beasts "…contra mecánicos"); those names are neither used to recognize lines nor shown.
- After updating, restart the game instead of using `/reload`: the new language data is only loaded on a restart.

## v0.1.0 (2026-10-10)

First release.

- Compact equip lines in item tooltips (bags, character pane, chat links and comparison tooltips), on any client language:
  - spell damage and healing: `≤10 spell power`, `≤30 healing power`;
  - single-school spell damage: `≤32 frost damage`;
  - attack power and spell damage against a creature type: `+6 attack power vs beasts`;
  - mana and health regeneration: `+4 MP5`, `+5 HP5`;
  - attack power, ranged and feral attack power, block value, spell penetration and defense;
  - weapon skills, with one line for several skills of the same value: `+7 axes/daggers/swords skill`;
  - percentage bonuses: block, hit, crit, spell hit, spell crit, dodge and parry, e.g. `+1% block rating`.
- Lines that more than one stat could own keep their original text.
- Hold Ctrl (or Alt, or Shift) to see the original text.
- Settings window with a color per kind of line and a live preview, opened from the minimap button or Options > AddOns > Stats Trimmer.
