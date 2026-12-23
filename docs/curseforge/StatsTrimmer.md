# Stats Trimmer

Item tooltips spell out their bonuses as full sentences. Stats Trimmer trims those green **Equip:** lines down to short stat lines, so you can compare gear at a glance, and does the same for the **Use:** lines of food and drink, flasks, elixirs, potions, scrolls and other consumables, as well as Shaman totem tooltips.

```
Equip: Increases damage and healing done by magical spells and effects by up to 2.
```

becomes

```
+2 spell power
```

Each line shows what the item adds, as in the game's own item comparison. The original "up to" is about how much of that bonus each spell gets, not the bonus itself.

## Features

- **Compact stat lines** in item tooltips: bags, character pane, chat links and comparison tooltips.
- **Compact food and drink lines:** what a food restores and how long it takes, its Well Fed buff, and the experience bonus.
- **Compact flask, elixir and potion lines:** what each one adds and how long it lasts.
- **Compact scroll and other consumable lines:** stat scrolls, the Blasted Lands' R.O.I.D.S. and the like, and Rumsey Rum, which still says it gets you drunk.
- **Compact Shaman totem tooltips:** benefit or damage, totem health, target (Party/Raid), range and duration on separate lines, with talent and Spell Power bonuses preserved.
- **Any client language.** Lines are recognized through the game's own data, not English text. The compact lines use the game's own stat names, in your client's language or another one you pick.
- **Original text on demand.** Hold **Ctrl** over an item or totem to see the original lines. You can switch the key to Alt or Shift.
- **Your colors, per character.** Pick a color for each kind of line, or one of the game's class colors, saved separately for each character and shown live in a preview tooltip. Item and consumable lines start in the usual equip green, and totems start in Blizzard's spell yellow, so nothing changes until you want it to.
- **Minimap button** that you can drag around the minimap. MinimapButtonButton collects it automatically.
- **Lightweight.** No libraries and nothing to set up.

## What it rewrites

In English (the game's own names; other languages use the game's names in that language):

- Spell power: `+26 spell power`, or `+26 spell damage` and `+26 spell healing` if you split it in the settings
- Spell damage and healing: `+10 spell damage`, `+30 spell healing`
- Single-school spell damage: `+32 frost damage` (arcane, fire, frost, holy, nature and shadow)
- Spell damage against a creature type: `+20 spell damage vs undead`
- Mana and health regeneration: `+4 MP5`, `+5 HP5`
- Attack power: `+4 attack power`, and against a creature type: `+6 attack power vs beasts`
- Ranged attack power, feral attack power, block value and spell penetration
- Defense: `+3 defense`
- Weapon skills: `+7 swords skill`
- Percentage bonuses: `+1% block`, `+1% hit`, plus crit, spell hit, spell crit, dodge and parry

And for food and drink:

- What it restores: `+530 health (24 sec)`, `+803 mana (24 sec)`, or a percentage every second: `+2% health/s (25 sec)`
- Its Well Fed buff: `+10 attack power (well fed, 15 min)`, and the bonus to the experience from kills when the game shows it: `+5% experience gained from kills`
- Foods whose text says something else keep it as it is: alcohol, fishing and herbalism buffs, buffs that only work in one zone, and a few special foods.

And for flasks, elixirs and potions:

- What it adds and how long it lasts: `+1200 health (2 hrs)`, `+150 spell damage (2 hrs)`, `+25 agility (30 min)` and `+2% critical strike (30 min)`, `+12 HP5 (1 hour)`, `+80 attack power (30 sec)`, `+180 attack power vs beasts (5 min)`, `+25 spell resistance (3 min)`
- Primary stats, health, mana, armor, spell resistance, attack power, crit, spell damage, a spell school's damage, healing, and health and mana every 5 seconds
- The cooldown every elixir and flask (3 seconds) or every potion (2 minutes) shares is left out.
- Healing and mana potions, bandages, and anything whose text says something else (invisibility, water breathing, the Natural flasks' bonus in Hyjal's zones, rage) keep it as it is.

And for scrolls and other consumables:

- Stat scrolls (`+17 agility (30 min)`), the Blasted Lands' consumables (`+25 strength (60 min)`), and Rumsey Rum / Gordok Green Grog (`+10 stamina (15 min) and gets you drunk to boot!`, in the game's own words)
- The 1 second cooldown scrolls share is left out; any other cooldown keeps the original text.

And for Shaman totems:

- All 12 buff totem families across the four elements (Strength of Earth, Stoneskin, Fire/Frost/Nature Resistance, Flametongue, Healing Stream, Mana Spring, Mana Tide, Grace of Air, Windwall and Windfury), plus Searing Totem and Magma Totem
- Each detail on its own line: benefit or damage (`+53 strength`, `-30 physical damage`, `+27.5 HP5`, `+483.3 MP5`, `+17-55 fire damage`, `40-54 fire damage`, `73 fire damage (2 sec)`, or `20%: +1 extra attacks` and `+246 melee attack power`), totem health (`5 health`), target (`Party` or `Raid`, for buff totems), range (`30 yd`, `20 yd`, `8 yd`) and duration (`5 min`, `55 sec`, `20 sec`, `12 sec`)
- Utility totems and Fire Nova Totem (Tremor, Grounding, Earthbind, Stoneclaw, Poison/Disease Cleansing, Sentry, etc.) keep their original text.

## Settings

Click the minimap button, or go to **Options > AddOns > Stats Trimmer**.

- **Show original text while holding:** Ctrl (default), Alt or Shift. Keep in mind that Shift also compares items.
- **Language:** your client's language (default), or English, German, Spanish, Mexican Spanish, French, Italian or Portuguese, without restarting the game. Russian, Korean and Chinese clients offer only English besides their own, since their fonts may lack accented letters. It changes the compact lines (`+10 spell damage`, `+10 daño con hechizos`…) and the game's texts in this window. MP5 and HP5 read the same in every language.
- **Show minimap button:** on by default, saved account-wide. Clear it to hide the minimap icon; you can still open the settings from **Options > AddOns > Stats Trimmer**.

The rest is saved per character in five tabs, **Combat** for items' lines, **Food & Drink** for food's, **Alchemy** for flasks', elixirs' and potions', **Miscellaneous** for scrolls and other consumables, and **Totems** for Shaman totems:

- **Compact equip lines**, **Compact food and drink lines**, **Compact flask, elixir and potion lines**, **Compact scroll and other consumable lines**, **Compact totem lines:** on by default, one in each tab. Clear one to keep those lines in the game's own text, for example if you only want the food lines compacted.
- **Split spell power into spell damage and spell healing when both values are the same** (Combat): off by default. Spell power that adds damage and healing shows as one line, `+26 spell power`, like the game's item comparison; with this on, it shows as `+26 spell damage` and `+26 spell healing`.
- **Colors:** a row for each kind of line. In Combat they are grouped in Attack, Defense, Spells and Damage extra (the spell schools) sections that you can collapse (a warrior can hide the spell ones, for example), and in Alchemy in Attributes, Attack, Defense, Spells and Damage extra. Totems start in Blizzard's spell yellow and also let you color Party and Raid separately, while health, range and duration keep Blizzard's default yellow. Each row has a color swatch and a Reset button; "Reset these colors" resets the tab's. The color picker shows the game's class colors under the color wheel: hover one to see its class, click it to use it.
- **Preview:** a sample item, food, potion, consumable, or collapsible Earth/Fire/Water/Air totem cards that update as you pick colors.

## When in doubt, it leaves the line alone

Stats Trimmer only rewrites a line when its numbers match one of the item's real stat values and no other stat could own that line. A food's, flask's, elixir's or potion's line is only rewritten when it shows exactly the numbers the game's data gives for it. When two stats could, it keeps the original text instead of guessing. For example, an item with the same amount of attack power and ranged attack power, or with two percentage bonuses (say, hit and crit), keeps those lines as they are. So does a line whose number also shows up in another equip effect of the item.

Hold Ctrl to check the original text at any time.

## Languages

Built and tested on a Spanish (esES) client. Line detection uses the game's own localized text and item data, so other languages should work too. If a line isn't rewritten on your client, please report it.

The settings window uses the game's own texts where it has them (key names, buttons, stat names), so most of it follows your client's language. The rest is in English.

## Reporting a problem

Please include:

- your client language;
- the item name, or a link to it;
- the exact tooltip line (hold Ctrl to see the original text);
- for Lua errors, the BugSack stack trace.

## Compatibility

Made for **WoW: Forever**. Other game versions are not supported.

- Item tooltips that other addons show, such as AtlasLoot's or DungeonJournal's, get the compact lines too.
- Holding Ctrl keeps the lines other addons add to a tooltip, such as AtlasLoot's drop rate.
- Addons that read an item's text through a hidden tooltip get the original text, which is what they expect.
- Text that another addon writes on its own isn't rewritten, only the game's item and spell tooltips are. For example, GearQuest's window shows item texts it stores itself.
