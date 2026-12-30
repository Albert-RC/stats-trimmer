# Generates StatsTrimmer/Locales.lua: the client strings Stats Trimmer shows, in every language it offers,
# taken from Forever's GlobalStrings, ChrClasses, SpellName and Spell on wago.tools. Run it again when the client
# build changes.
# It also generates spec/fixtures/ClientStrings-ruRU.lua, the strings of a client whose language Stats Trimmer
# doesn't bundle, for the fake ruRU client of the specs (with CreatureType too).
# Usage: ./scripts/update-locales.ps1 [-Build 1.60.1.70938] [-LocaleBuilds @{ itIT = "1.60.1.70338" }]
#        [-From <folder>] [-Output <file>] [-Fixture <file>] [-MinimumStatNames 100] [-AcceptRemovals]
#
# The tables are downloaded for -Build, or for a language's build in -LocaleBuilds, or read from -From, a folder
# with one <Table>-<locale>.csv each (spec/fixtures/locales for the specs). Every table must have rows and the
# columns the script reads. Each language must have at least -MinimumStatNames stat names and every other string,
# not all of them the same as English, and keep every string the file it replaces (-Output, Locales.lua by
# default) had for it, unless -AcceptRemovals says that is expected. Nothing is written otherwise.
#
# Since build 1.60.1.70374, wago.tools gives the English texts for itIT: its texts come from 1.60.1.70338, the
# last build with Italian ones, through -LocaleBuilds.
param(
	[string]$Build,
	[hashtable]$LocaleBuilds = @{ itIT = "1.60.1.70338" },
	[string]$From,
	[string]$Output = (Join-Path (Split-Path -Parent $PSScriptRoot) "StatsTrimmer/Locales.lua"),
	[string]$Fixture = (Join-Path (Split-Path -Parent $PSScriptRoot) "spec/fixtures/ClientStrings-ruRU.lua"),
	[int]$MinimumStatNames = 100,
	[switch]$AcceptRemovals
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "GeneratorCommon.ps1")
if (-not $Build) {
	$Build = $DefaultBuild
}

# Languages with the Latin alphabet, which every client's font can show. Other clients get their own
# language from the game itself, except the two spell-description phrases bundled in ns.CLIENT_LOCALE_STRINGS.
$locales = @("enUS", "deDE", "esES", "esMX", "frFR", "itIT", "ptBR")
# Non-Latin client locales: only KILL_EXPERIENCE and DRUNK are bundled, since no client API gives them as words
$clientOnlyLocales = @("ruRU", "koKR", "zhCN", "zhTW")
# Interface texts and the words of consumable and totem lines, besides every ITEM_MOD_*_SHORT stat name
$uiKeys = @(
	"CTRL_KEY", "ALT_KEY", "SHIFT_KEY", "RESET", "PREVIEW", "COLORS", "ITEM_BIND_ON_EQUIP",
	"STAT_CATEGORY_ATTACK", "STAT_CATEGORY_DEFENSE", "SPELLS", "STAT_CATEGORY_WEAPON_SKILLS", "DAMAGE", "COMBAT",
	"MINIMAP_TRACKING_VENDOR_FOOD", "HEALTH", "MANA", "COMBAT_XP_GAIN", "ARMOR",
	"ALCHEMY", "STAT_CATEGORY_ATTRIBUTES", "MISCELLANEOUS",
	"UNIT_NAME_FRIENDLY_TOTEMS", "PARTY", "RAID", "SPELL_RANGE", "HP_TEMPLATE",
	"BINDING_NAME_MULTICASTACTIONBUTTON1", "BINDING_NAME_MULTICASTACTIONBUTTON2",
	"BINDING_NAME_MULTICASTACTIONBUTTON3", "BINDING_NAME_MULTICASTACTIONBUTTON4",
	"RESISTANCE2_NAME", "RESISTANCE3_NAME", "RESISTANCE4_NAME", "RANGED_DAMAGE_TOOLTIP", "EXTRA_ATTACKS",
	"INT_SPELL_DURATION_SEC", "INT_SPELL_DURATION_MIN", "INT_SPELL_DURATION_HOURS"
)
# Texts that aren't GlobalStrings, bundled from these spells' names (the same spells Localization.lua asks the
# client for): the Well Fed buff and the Shaman totems shown in the preview accordion
$spellNameKeys = [ordered]@{
	WELL_FED = "19705"
	TOTEM_STRENGTH = "8075"
	TOTEM_PHYSICAL_DAMAGE = "8071"
	TOTEM_FROST_RESISTANCE = "8181"
	TOTEM_FIRE_DAMAGE = "8227"
	TOTEM_SEARING = "3599"
	TOTEM_MAGMA = "8190"
	TOTEM_FIRE_RESISTANCE = "8184"
	TOTEM_HP5 = "5394"
	TOTEM_MP5 = "5675"
	TOTEM_AGILITY = "8835"
	TOTEM_NATURE_RESISTANCE = "10595"
	TOTEM_RANGED_DAMAGE = "15107"
	TOTEM_WINDFURY = "8512"
}
# Nor is the experience Forever's Well Fed buffs add, which only counts for kills. It is bundled as
# KILL_EXPERIENCE, from this spell's aura description without its number and the two words before it:
# "Experience gained from kills increased by $w1%." -> "Experience gained from kills", "Durch Siege erhaltene
# Erfahrung um $w1% erhöht." -> "Durch Siege erhaltene Erfahrung".
$experienceSpell = "1243969"
# Nor is what Rumsey Rum and Gordok Green Grog add at the end of their line, that they get you drunk. It is bundled
# as DRUNK, from this spell's (Rumsey Rum's) description after its last number: "Increases Stamina by $s1 for $d and
# gets you drunk to boot!" -> "and gets you drunk to boot!", "Aumenta el aguante en $s1 p. durante $d ¡y por si fuera
# poco, te emborracha!" -> "¡y por si fuera poco, te emborracha!". Their own text may differ (the Grog's is), but
# says the same.
$drunkSpell = "20875"
# Forever's classes (CLASS_SORT_ORDER in the game): their male names, as LocalizedClassList(false) gives them
$classes = @("WARRIOR", "PALADIN", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE", "WARLOCK", "HUNTER")

# The fixture's language, and the strings its client has that the bundled languages don't need: the prefixes and
# cooldown texts recognition uses, and the language names of the language menu (LocaleUtil.GetLocaleDisplayName)
$fixtureLocale = "ruRU"
$clientKeys = @("ITEM_SPELL_TRIGGER_ONEQUIP", "ITEM_SPELL_TRIGGER_ONUSE", "ITEM_COOLDOWN_TOTAL", "SECONDS_ABBR", "MINUTES_ABBR")
$languageKeys = @($locales + $fixtureLocale | ForEach-Object { "LFG_LIST_LANGUAGE_" + $_.ToUpper() })
# Creature types the rules know (Rules.lua's VS_CREATURE_TYPES), by ID
$creatureTypes = @(1, 2, 3, 4, 5, 6, 7, 9)

# The tables the script reads, with the columns it reads from each
$tableColumns = @{
	GlobalStrings = @("BaseTag", "TagText_lang")
	ChrClasses = @("Filename", "Name_male_lang")
	SpellName = @("ID", "Name_lang")
	Spell = @("ID", "Description_lang", "AuraDescription_lang")
	CreatureType = @("ID", "Name_lang")
}

# A language's male class names (WARRIOR -> "Guerrero"), of the classes that have one
function Get-ClassNames([string]$locale) {
	$names = [ordered]@{}
	$rows = Read-Table $tables "ChrClasses" $locale
	foreach ($class in $classes) {
		$row = $rows | Where-Object { $_.Filename -eq $class } | Select-Object -First 1
		if ($row -and $row.Name_male_lang) {
			$names[$class] = $row.Name_male_lang
		}
	}
	return $names
}

# A language's GlobalStrings with one of these names (or an ITEM_MOD_*_SHORT stat name, with -Stats)
function Get-GlobalStrings([string]$locale, [string[]]$keys, [switch]$Stats) {
	$strings = @{}
	foreach ($row in Read-Table $tables "GlobalStrings" $locale) {
		if (($Stats -and $row.BaseTag -match '^ITEM_MOD_.+_SHORT$') -or $keys -contains $row.BaseTag) {
			$strings[$row.BaseTag] = $row.TagText_lang
		}
	}
	return $strings
}

# A language's spell names for these spell IDs (id -> name)
function Get-SpellNames([string]$locale, [string[]]$ids) {
	$wanted = @{}
	foreach ($id in $ids) {
		$wanted[$id] = $true
	}
	$names = @{}
	foreach ($row in Read-Table $tables "SpellName" $locale) {
		if ($wanted.ContainsKey($row.ID) -and $row.Name_lang) {
			$names[$row.ID] = $row.Name_lang
		}
	}
	return $names
}

# KILL_EXPERIENCE and DRUNK from Spell's localized descriptions for $locale (only the ones that match)
function Get-SpellTexts([string]$locale) {
	$texts = @{}
	$spellRows = Read-Table $tables "Spell" $locale
	$experience = $spellRows | Where-Object { $_.ID -eq $experienceSpell } | Select-Object -First 1
	if ($experience -and $experience.AuraDescription_lang) {
		$aura = ($experience.AuraDescription_lang -replace '\s+', ' ').Trim().TrimEnd('.', '。').Trim()
		# ruRU starts with the verb ("Повышает количество ..., на $w1%"); zhCN/zhTW have no spaces ("...提高$w1%");
		# the Latin locales and koKR end with two words around "$w1%" ("increased by", "um erhöht", "만큼 증가")
		if ($aura -match '^Повышает количество (.+),\s*на \$w1%$' -or $aura -match '^(.+)提高\$w1%$') {
			$texts["KILL_EXPERIENCE"] = $Matches[1]
		}
		else {
			$without = ($aura -replace '\$w1\s*%', '' -replace '\s+', ' ').Trim()
			if ($without -match '^(.+\S) \S+ \S+$') {
				$texts["KILL_EXPERIENCE"] = $Matches[1]
			}
		}
	}
	$drunk = $spellRows | Where-Object { $_.ID -eq $drunkSpell } | Select-Object -First 1
	# What follows its last variable, without the punctuation that ends the duration ("$d.", "$d,", "$d，") or
	# Korean's duration postposition ("$d 동안 ")
	if ($drunk -and ($drunk.Description_lang -replace '\s+', ' ') -match '^.*\$[a-z]\d*[\s.,，]*(?:동안\s+)?(\S.*?)\s*$') {
		$texts["DRUNK"] = $Matches[1]
	}
	return $texts
}

# The strings each language had in the file this run replaces, as "<locale> <name>" ("deDE RESET")
function Get-PreviousStrings([string]$file) {
	if (-not (Test-Path -LiteralPath $file)) {
		return
	}
	$inStrings = $false
	$locale = $null
	foreach ($line in Get-Content -LiteralPath $file -Encoding utf8) {
		if ($line -match '^ns\.(LOCALE_STRINGS|CLIENT_LOCALE_STRINGS) = \{$') {
			$inStrings = $true
			$locale = $null
		}
		elseif ($line -match '^\}$') {
			$inStrings = $false
			$locale = $null
		}
		elseif ($inStrings -and $line -match '^\t(\w+) = \{$') {
			$locale = $Matches[1]
		}
		elseif ($inStrings -and $locale -and $line -match '^\t\t(\w+) = ') {
			"$locale $($Matches[1])"
		}
	}
}

# Lua table lines for strings: `<indent><name> = "<text>",`, sorted by name
function ConvertTo-LuaFields($strings, [string]$indent) {
	foreach ($key in ($strings.Keys | Sort-Object -CaseSensitive)) {
		"$indent$key = $(ConvertTo-LuaString $strings[$key]),"
	}
}

$tables = Open-TableSource $From $Build $tableColumns $LocaleBuilds
try {
	$stringsByLocale = [ordered]@{}
	$clientStringsByLocale = [ordered]@{}
	$classesByLocale = [ordered]@{}
	foreach ($locale in $locales) {
		$names = Get-ClassNames $locale
		# Forever's itIT data has no class names: that language shows the English ones
		$missingClasses = @($classes | Where-Object { -not $names.Contains($_) })
		if ($missingClasses.Count -gt 0) {
			if ($locale -eq "enUS") {
				throw "enUS is missing class names: $($missingClasses -join ', ')"
			}
			Write-Warning "$locale has no class names for $($missingClasses -join ', '); it will show the English ones"
		}
		if ($names.Count -gt 0) {
			$classesByLocale[$locale] = $names
		}

		$strings = Get-GlobalStrings $locale $uiKeys -Stats
		$spellNames = Get-SpellNames $locale @($spellNameKeys.Values)
		foreach ($key in $spellNameKeys.Keys) {
			$spellName = $spellNames[$spellNameKeys[$key]]
			if ($spellName) {
				$strings[$key] = $spellName
			}
		}
		foreach ($entry in (Get-SpellTexts $locale).GetEnumerator()) {
			$strings[$entry.Key] = $entry.Value
		}

		$statCount = @($strings.Keys | Where-Object { $_ -like "ITEM_MOD_*" }).Count
		# Totems removed before Italian WoW launched have no itIT spell name: that language shows the English ones
		$totemKeys = @($spellNameKeys.Keys | Where-Object { $_ -like "TOTEM_*" })
		$missingTotems = @($totemKeys | Where-Object { -not $strings.ContainsKey($_) })
		if ($missingTotems.Count -gt 0 -and $locale -ne "enUS") {
			Write-Warning "$locale has no spell names for $($missingTotems -join ', '); it will show the English ones"
		}
		$requiredKeys = @($uiKeys) + @("WELL_FED", "KILL_EXPERIENCE", "DRUNK")
		if ($locale -eq "enUS") {
			$requiredKeys += $totemKeys
		}
		$missing = @($requiredKeys | Where-Object { -not $strings.ContainsKey($_) })
		if ($statCount -lt $MinimumStatNames -or $missing.Count -gt 0) {
			throw "$locale looks incomplete: $statCount stat names, missing $($missing -join ', ')"
		}
		Write-Output ("{0}: {1} stat names" -f $locale, $statCount)
		$stringsByLocale[$locale] = $strings
	}

	foreach ($locale in $clientOnlyLocales) {
		$texts = Get-SpellTexts $locale
		$missing = @("KILL_EXPERIENCE", "DRUNK" | Where-Object { -not $texts.ContainsKey($_) })
		if ($missing.Count -gt 0) {
			throw "$locale looks incomplete: missing $($missing -join ', ')"
		}
		$clientStringsByLocale[$locale] = $texts
	}

	# A language whose every text is the English one isn't that language: wago.tools gave English instead.
	# Checked after every locale is loaded so this doesn't depend on enUS coming first in $locales.
	$english = $stringsByLocale["enUS"]
	foreach ($group in $stringsByLocale, $clientStringsByLocale) {
		foreach ($locale in $group.Keys) {
			if ($locale -ne "enUS") {
				$strings = $group[$locale]
				$own = @($strings.Keys | Where-Object { $strings[$_] -cne $english[$_] })
				if ($own.Count -eq 0) {
					$source = if ($From) { $From } else { "build $(Get-TableBuild $tables $locale)" }
					throw ("$locale's texts are all the English ones in $source`: take them from an earlier build with " +
						"-LocaleBuilds @{ $locale = '<build>' }")
				}
			}
		}
	}

	# esES uses Blizzard's esMX HP_TEMPLATE ("%d p. de salud") instead of esES's "%d salud"
	$stringsByLocale["esES"]["HP_TEMPLATE"] = $stringsByLocale["esMX"]["HP_TEMPLATE"]

	$fixtureStrings = $null
	if ($Fixture) {
		$fixtureStrings = Get-GlobalStrings $fixtureLocale ($uiKeys + $clientKeys + $languageKeys) -Stats
		$missing = @(($uiKeys + $clientKeys) | Where-Object { -not $fixtureStrings.ContainsKey($_) })
		if ($missing.Count -gt 0) {
			throw "$fixtureLocale looks incomplete: missing $($missing -join ', ')"
		}
		$fixtureClasses = Get-ClassNames $fixtureLocale
		$fixtureSpellNames = Get-SpellNames $fixtureLocale @($spellNameKeys.Values)
		$fixtureWellFed = $fixtureSpellNames[$spellNameKeys["WELL_FED"]]
		# String keys: an ordered dictionary takes an integer as a position
		$fixtureTypes = [ordered]@{}
		$typeRows = Read-Table $tables "CreatureType" $fixtureLocale
		foreach ($id in $creatureTypes) {
			$row = $typeRows | Where-Object { $_.ID -eq [string]$id } | Select-Object -First 1
			if ($row -and $row.Name_lang) {
				$fixtureTypes["$id"] = $row.Name_lang
			}
		}
	}
}
finally {
	Close-TableSource $tables
}

# Strings each language gains and loses, against the file this run replaces
$current = foreach ($group in $stringsByLocale, $clientStringsByLocale) {
	foreach ($locale in $group.Keys) {
		foreach ($key in ($group[$locale].Keys | Sort-Object -CaseSensitive)) {
			"$locale $key"
		}
	}
}
$removals = @{
	Previous = Get-PreviousStrings $Output
	Current = $current
	Entries = "strings"
	Kept = "$Output is left as it is"
	AcceptRemovals = $AcceptRemovals
}
Assert-NoRemovals @removals

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add("-- Generated by scripts/update-locales.ps1 from the GlobalStrings, ChrClasses, SpellName and Spell of build")
$lines.Add("-- $Build (https://wago.tools/db2). Don't edit it by hand: run the script again.")
foreach ($locale in (($locales + $clientOnlyLocales) | Where-Object { $LocaleBuilds.ContainsKey($_) })) {
	$lines.Add("-- $locale's texts are those of build $($LocaleBuilds[$locale]).")
}
$lines.Add("-- These are Blizzard's texts, not covered by the addon's license.")
$lines.Add("local _, ns = ...")
$lines.Add("")
$lines.Add("-- Languages in menu order")
$lines.Add("ns.LOCALES = { " + (($locales | ForEach-Object { '"' + $_ + '"' }) -join ", ") + " }")
$lines.Add("")
$lines.Add("ns.LOCALE_STRINGS = {")
foreach ($locale in $stringsByLocale.Keys) {
	$lines.Add("`t$locale = {")
	$lines.AddRange([string[]]@(ConvertTo-LuaFields $stringsByLocale[$locale] "`t`t"))
	$lines.Add("`t},")
}
$lines.Add("}")
$lines.Add("")
$lines.Add("-- Texts from spell descriptions (no client API gives them as words) for clients whose language isn't bundled")
$lines.Add("ns.CLIENT_LOCALE_STRINGS = {")
foreach ($locale in $clientStringsByLocale.Keys) {
	$lines.Add("`t$locale = {")
	$lines.AddRange([string[]]@(ConvertTo-LuaFields $clientStringsByLocale[$locale] "`t`t"))
	$lines.Add("`t},")
}
$lines.Add("}")
$lines.Add("")
$lines.Add("-- Class file name (WARRIOR) -> male class name")
$lines.Add("ns.LOCALE_CLASS_NAMES = {")
foreach ($locale in $classesByLocale.Keys) {
	$lines.Add("`t$locale = {")
	foreach ($class in $classesByLocale[$locale].Keys) {
		$lines.Add("`t`t$class = $(ConvertTo-LuaString $classesByLocale[$locale][$class]),")
	}
	$lines.Add("`t},")
}
$lines.Add("}")
Write-GeneratedFile $Output $lines

if ($Fixture) {
	$lines = [System.Collections.Generic.List[string]]::new()
	$lines.Add("-- Generated by scripts/update-locales.ps1 from the GlobalStrings, ChrClasses, SpellName and CreatureType of")
	$lines.Add("-- build $Build (https://wago.tools/db2). Don't edit it by hand: run the script again.")
	$lines.Add("-- The strings of a $fixtureLocale client, whose language Stats Trimmer doesn't bundle: spec/fakes.lua's fake")
	$lines.Add("-- $fixtureLocale client has them. These are Blizzard's texts, not covered by the addon's license.")
	$lines.Add("return {")
	$lines.Add("`t-- GlobalStrings")
	$lines.Add("`tstrings = {")
	$lines.AddRange([string[]]@(ConvertTo-LuaFields $fixtureStrings "`t`t"))
	$lines.Add("`t},")
	$lines.Add("`t-- LocalizedClassList(false)")
	$lines.Add("`tclassNames = {")
	foreach ($class in $fixtureClasses.Keys) {
		$lines.Add("`t`t$class = $(ConvertTo-LuaString $fixtureClasses[$class]),")
	}
	$lines.Add("`t},")
	$lines.Add("`t-- C_CreatureInfo.GetCreatureTypeInfo(id).name")
	$lines.Add("`tcreatureTypes = {")
	foreach ($id in $fixtureTypes.Keys) {
		$lines.Add("`t`t[$id] = $(ConvertTo-LuaString $fixtureTypes[$id]),")
	}
	$lines.Add("`t},")
	$lines.Add("`t-- C_Spell.GetSpellName(19705), the Well Fed buff's name")
	$lines.Add("`twellFed = $(ConvertTo-LuaString $fixtureWellFed),")
	$lines.Add("`t-- C_Spell.GetSpellName(spellID), the Shaman totems' names for the preview accordion")
	$lines.Add("`tspellNames = {")
	foreach ($id in ($spellNameKeys.Values | Sort-Object { [int]$_ })) {
		if ($fixtureSpellNames.ContainsKey($id)) {
			$lines.Add("`t`t[$id] = $(ConvertTo-LuaString $fixtureSpellNames[$id]),")
		}
	}
	$lines.Add("`t},")
	$lines.Add("}")
	New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Fixture) | Out-Null
	Write-GeneratedFile $Fixture $lines
}
