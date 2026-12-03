# Generates StatsTrimmer/TotemData.lua: what each Shaman buff totem's spell tooltip shows, taken from Forever's spell
# tables on wago.tools. Run it again when the client build changes.
# Usage: ./scripts/update-totems.ps1 [-Build 1.60.1.70938] [-From <folder>] [-Output <file>] [-AcceptRemovals]
#
# A totem spell only summons a creature; its stat, radius, tick period and proc effects live on separate spells
# referenced by its description ($8076s1, $8076a1, $5672t1, ...). Talents and set bonuses change the stat value and
# radius the client fills in at runtime, so the addon recognizes a totem tooltip by its fixed numbers and reads the
# live stat value (and radius) from the line within the talent-scaled bounds recorded here.
#
# It works in three steps:
# 1. Reads the tables: downloads them for -Build, or reads them from -From, a folder with one <Table>.csv each
#    (spec/fixtures/totems for the specs). Every table must have rows and the columns the script reads, and every
#    Shaman totem spell and its referenced spells must be in their tables, or the script stops: a partial download
#    would otherwise leave totems out silently.
# 2. Converts every stat/buff totem spell, or lists why each other totem keeps its original text.
# 3. Compares the result with the file it replaces (-Output, TotemData.lua by default) and writes it. Nothing is
#    written when no totem could be converted, or when it lacks spells the file had, unless -AcceptRemovals says
#    that is expected.
param(
	[string]$Build = "1.60.1.70938",
	[string]$From,
	[string]$Output = (Join-Path (Split-Path -Parent $PSScriptRoot) "StatsTrimmer/TotemData.lua"),
	[switch]$AcceptRemovals
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$downloads = Join-Path ([System.IO.Path]::GetTempPath()) "StatsTrimmer-TotemData"

# The tables the script reads, with the columns it reads from each
$tableColumns = [ordered]@{
	SpellTotems = @("SpellID", "RequiredTotemCategoryID_0", "RequiredTotemCategoryID_1")
	SpellName = @("ID", "Name_lang")
	Spell = @("ID", "NameSubtext_lang", "Description_lang")
	SpellEffect = @("SpellID", "EffectIndex", "DifficultyID", "Effect", "EffectBasePointsF", "EffectAura", "EffectAuraPeriod", "EffectMiscValue_0", "EffectRadiusIndex_0", "EffectRadiusIndex_1")
	SpellMisc = @("SpellID", "DifficultyID", "DurationIndex")
	SpellDuration = @("ID", "Duration")
	SpellRadius = @("ID", "Radius")
	SpellDescriptionVariables = @("ID", "Variables")
	SpellXDescriptionVariables = @("SpellID", "SpellDescriptionVariablesID")
}

# Shaman elemental totem categories in TotemCategory.db2: Earth (2), Air (3), Fire (4), Water (5)
$shamanTotemCategories = @("2", "3", "4", "5")

# Area aura Effect -> scope shown in the compact line
$effectScopes = @{
	"35" = "PARTY" # SPELL_EFFECT_APPLY_AREA_AURA_PARTY
	"65" = "RAID"  # SPELL_EFFECT_APPLY_AREA_AURA_RAID
}

# Aura 29 (MOD_STAT) misc value -> GlobalString stat key
$statMiscKeys = @{
	"0" = "ITEM_MOD_STRENGTH_SHORT"
	"1" = "ITEM_MOD_AGILITY_SHORT"
}

# Aura 22 (MOD_RESISTANCE) school mask -> GlobalString resistance key
$resistanceMiscKeys = @{
	"4" = "RESISTANCE2_NAME"  # Fire
	"8" = "RESISTANCE3_NAME"  # Nature
	"16" = "RESISTANCE4_NAME" # Frost
}

# Forever talent multipliers for non-variable totems (Improved Weapon Totems comes from SpellDescriptionVariables):
#   Enhancing Totems:   +15% on Strength of Earth and Grace of Air
#   Guardian Totems:    +20% on Stoneskin and Windwall
#   Restorative Totems: +25% on Mana Spring and Mana Tide
$enhancingMultiplier = 1.15
$guardianMultiplier = 1.20
$restorativeMultiplier = 1.25

class SkipSpell : System.Exception {
	SkipSpell([string]$message) : base($message) {}
}

# A table's rows, downloaded or from -From. Stops when it has no rows or lacks a column the script reads.
function Read-Table([string]$name) {
	if ($From) {
		$file = Join-Path $From "$name.csv"
	}
	else {
		$file = Join-Path $downloads "$name.csv"
		$url = "https://wago.tools/db2/$name/csv?build=$Build&locale=enUS"
		Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
	}
	$rows = @(Import-Csv -Path $file -Encoding utf8)
	if ($rows.Count -eq 0) {
		throw "$name has no rows"
	}
	$columns = $rows[0].PSObject.Properties.Name
	$missing = @($tableColumns[$name] | Where-Object { $columns -notcontains $_ })
	if ($missing.Count -gt 0) {
		throw "$name has no $($missing -join ', ') column"
	}
	return $rows
}

function ConvertTo-LuaString([string]$text) {
	$escaped = $text.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n')
	return '"' + $escaped + '"'
}

function ConvertTo-LuaValue($value) {
	if ($value -is [bool]) {
		return $value.ToString().ToLower()
	}
	if ($value -is [string]) {
		return ConvertTo-LuaString $value
	}
	return [string]$value
}

# 1. The tables
if (-not $From) {
	New-Item -ItemType Directory -Force -Path $downloads | Out-Null
}
try {
	$totemSpells = [System.Collections.Generic.List[string]]::new()
	$seenTotems = @{}
	foreach ($row in Read-Table "SpellTotems") {
		if (($shamanTotemCategories -contains $row.RequiredTotemCategoryID_0 -or $shamanTotemCategories -contains $row.RequiredTotemCategoryID_1) -and -not $seenTotems.ContainsKey($row.SpellID)) {
			$seenTotems[$row.SpellID] = $true
			$totemSpells.Add($row.SpellID)
		}
	}

	$spellNames = @{}
	foreach ($row in Read-Table "SpellName") {
		$spellNames[$row.ID] = $row.Name_lang
	}

	$descriptions = @{}
	$subtexts = @{}
	foreach ($row in Read-Table "Spell") {
		$descriptions[$row.ID] = $row.Description_lang
		$subtexts[$row.ID] = $row.NameSubtext_lang
	}

	$spellEffects = @{} # spell -> effect index -> row
	foreach ($row in Read-Table "SpellEffect") {
		if ($row.DifficultyID -eq "0") {
			if (-not $spellEffects.ContainsKey($row.SpellID)) {
				$spellEffects[$row.SpellID] = @{}
			}
			$spellEffects[$row.SpellID][$row.EffectIndex] = $row
		}
	}

	$durationsByIndex = @{}
	foreach ($row in Read-Table "SpellDuration") {
		$durationsByIndex[$row.ID] = [int]$row.Duration
	}
	$durations = @{} # spell -> milliseconds
	foreach ($row in Read-Table "SpellMisc") {
		if ($row.DifficultyID -eq "0" -and $durationsByIndex.ContainsKey($row.DurationIndex)) {
			$durations[$row.SpellID] = $durationsByIndex[$row.DurationIndex]
		}
	}

	$radiiByIndex = @{}
	foreach ($row in Read-Table "SpellRadius") {
		$radiiByIndex[$row.ID] = [double]$row.Radius
	}

	$descVarsById = @{}
	foreach ($row in Read-Table "SpellDescriptionVariables") {
		$descVarsById[$row.ID] = $row.Variables
	}
	$spellDescVars = @{}
	foreach ($row in Read-Table "SpellXDescriptionVariables") {
		if ($descVarsById.ContainsKey($row.SpellDescriptionVariablesID)) {
			$spellDescVars[$row.SpellID] = $descVarsById[$row.SpellDescriptionVariablesID]
		}
	}
}
finally {
	if (-not $From) {
		Remove-Item -Recurse -Force $downloads -ErrorAction SilentlyContinue
	}
}

$problems = @()
if ($totemSpells.Count -eq 0) {
	$problems += "SpellTotems has no Shaman totem spells"
}
$missingSpellRows = @($totemSpells | Where-Object { -not $descriptions.ContainsKey($_) } | Sort-Object { [int]$_ })
if ($missingSpellRows.Count -gt 0) {
	$problems += "Spell lacks totem spells $($missingSpellRows -join ', ')"
}
$missingTotemEffects = @($totemSpells | Where-Object { -not $spellEffects.ContainsKey($_) } | Sort-Object { [int]$_ })
if ($missingTotemEffects.Count -gt 0) {
	$problems += "SpellEffect lacks totem spells $($missingTotemEffects -join ', ')"
}
$missingRefEffects = [System.Collections.Generic.HashSet[string]]::new()
foreach ($spell in $totemSpells) {
	$desc = $descriptions[$spell]
	if (-not $desc) {
		continue
	}
	foreach ($match in [regex]::Matches($desc, '\$(\d+)[asmtMrdo]')) {
		$ref = $match.Groups[1].Value
		if (-not $spellEffects.ContainsKey($ref)) {
			$null = $missingRefEffects.Add($ref)
		}
	}
}
if ($missingRefEffects.Count -gt 0) {
	$sortedRefs = @($missingRefEffects | Sort-Object { [int]$_ })
	$problems += "SpellEffect lacks referenced spells $($sortedRefs -join ', ')"
}
if ($problems.Count -gt 0) {
	throw "The tables don't agree, so $Output is left as it is: $($problems -join '. ')"
}

function Get-Effect([string]$spell, [int]$oneBasedIndex) {
	$effects = $spellEffects[$spell]
	$effect = if ($effects) { $effects[[string]($oneBasedIndex - 1)] }
	if (-not $effect) {
		throw [SkipSpell]::new("spell $spell has no effect $oneBasedIndex")
	}
	return $effect
}

function Get-BasePoints($effect) {
	$points = [double]$effect.EffectBasePointsF
	if ($points -ne [math]::Floor($points)) {
		throw [SkipSpell]::new("spell $($effect.SpellID) has fractional base points")
	}
	return [int]$points
}

function Get-EffectRadius($effect) {
	foreach ($idx in @($effect.EffectRadiusIndex_0, $effect.EffectRadiusIndex_1)) {
		if ($idx -and $idx -ne "0" -and $radiiByIndex.ContainsKey($idx)) {
			$radius = $radiiByIndex[$idx]
			if ($radius -gt 0 -and $radius -eq [math]::Floor($radius)) {
				return [int]$radius
			}
		}
	}
	throw [SkipSpell]::new("spell $($effect.SpellID) has no integer radius")
}

# The totem's duration in minutes or seconds, as the client writes it for $d or ${$d-1}
function Resolve-TotemDuration([string]$spell, [string]$text) {
	$ms = $durations[$spell]
	if (-not $ms -or $ms -le 0) {
		throw [SkipSpell]::new("spell $spell has no duration")
	}
	if ($text.Contains('${$d-1}')) {
		$seconds = ($ms / 1000) - 1
		if ($seconds -le 0 -or $seconds -ne [math]::Floor($seconds) -or $seconds -ge 60) {
			throw [SkipSpell]::new("spell $spell lasts $ms ms with `${`$d-1}")
		}
		return @{ token = '${$d-1}'; unit = "seconds"; number = [int]$seconds }
	}
	if ($text -match '\$d\b') {
		if ($ms -lt 60000 -and $ms % 1000 -eq 0) {
			return @{ token = '$d'; unit = "seconds"; number = [int]($ms / 1000) }
		}
		if ($ms -ge 60000 -and $ms -lt 3600000 -and $ms % 60000 -eq 0) {
			return @{ token = '$d'; unit = "minutes"; number = [int]($ms / 60000) }
		}
		throw [SkipSpell]::new("spell $spell lasts $ms ms")
	}
	throw [SkipSpell]::new("description has no duration token")
}

# Highest numeric multiplier in a spell's SpellDescriptionVariables (e.g. 1.12 for Flametongue, 1.30 for Windfury)
function Get-MaxMultiplier([string]$spell) {
	$vars = $spellDescVars[$spell]
	if (-not $vars) {
		throw [SkipSpell]::new("spell $spell has no SpellDescriptionVariables")
	}
	$max = 1.0
	foreach ($match in [regex]::Matches($vars, '\$\{(\d+(?:\.\d+)?)\}')) {
		$val = [double]$match.Groups[1].Value
		if ($val -gt $max) {
			$max = $val
		}
	}
	if ($max -le 1.0) {
		throw [SkipSpell]::new("spell $spell has no multiplier > 1 in SpellDescriptionVariables")
	}
	return $max
}

# Checks that no unrecognized variable tokens or literal digits remain in the description after stripping the
# understood ones, so a reworked totem spell with an extra effect keeps its original text safely.
function Assert-NoExtraTokens([string]$residual) {
	if ($residual -match '\$' -or $residual -match '\d') {
		throw [SkipSpell]::new("unrecognized token or number left in description: $residual")
	}
}

# 2. Converts one Shaman totem spell into its TotemData entry, or throws SkipSpell with why it keeps its text
function Convert-Totem([string]$spell) {
	$summon = Get-Effect $spell 1
	if ($summon.Effect -ne "28") {
		throw [SkipSpell]::new("not a summon totem spell (effect $($summon.Effect))")
	}
	$health = Get-BasePoints $summon

	$text = $descriptions[$spell]
	if (-not $text) {
		throw [SkipSpell]::new("no description")
	}
	$text = ($text -replace '\s+', ' ').Trim()
	if ($text -notmatch '\$s1\b') {
		throw [SkipSpell]::new("description has no `$s1 health token")
	}
	$duration = Resolve-TotemDuration $spell $text

	$radiusMatches = @([regex]::Matches($text, '\$(\d+)a1\b'))
	if ($radiusMatches.Count -ne 1) {
		throw [SkipSpell]::new("no area aura radius reference (`$<id>a1)")
	}
	$auraSpell = $radiusMatches[0].Groups[1].Value
	$auraEffect = Get-Effect $auraSpell 1
	$scope = $effectScopes[$auraEffect.Effect]
	if (-not $scope) {
		throw [SkipSpell]::new("not a party or raid buff aura (effect $($auraEffect.Effect))")
	}
	$radius = Get-EffectRadius $auraEffect

	# Strip the tokens common to every buff totem (health, duration, radius)
	$residual = $text.Replace($duration.token, "")
	$residual = [regex]::Replace($residual, '\$s1\b', '')
	$residual = [regex]::Replace($residual, "\`$$auraSpell" + 'a1\b', '')

	$entry = [ordered]@{}
	switch ($auraEffect.EffectAura) {
		"29" {
			# MOD_STAT: Strength of Earth (0), Grace of Air (1)
			$stat = $statMiscKeys[$auraEffect.EffectMiscValue_0]
			if (-not $stat) {
				throw [SkipSpell]::new("unsupported stat misc $($auraEffect.EffectMiscValue_0)")
			}
			$token = "\`$$auraSpell" + 's1\b'
			if ($residual -notmatch $token) {
				throw [SkipSpell]::new("description lacks `$$auraSpell`s1")
			}
			Assert-NoExtraTokens ([regex]::Replace($residual, $token, ''))
			$base = Get-BasePoints $auraEffect
			$entry.stat = $stat
			$entry.scope = $scope
			$entry.numbers = @($health, $duration.number)
			$entry.radius = $radius
			$entry[$duration.unit] = $duration.number
			$entry.minValue = $base
			$entry.maxValue = [int][math]::Ceiling($base * $enhancingMultiplier)
		}
		"22" {
			# MOD_RESISTANCE: Fire (4), Nature (8), Frost (16)
			$stat = $resistanceMiscKeys[$auraEffect.EffectMiscValue_0]
			if (-not $stat) {
				throw [SkipSpell]::new("unsupported resistance school $($auraEffect.EffectMiscValue_0)")
			}
			$token = "\`$$auraSpell" + 's1\b'
			if ($residual -notmatch $token) {
				throw [SkipSpell]::new("description lacks `$$auraSpell`s1")
			}
			Assert-NoExtraTokens ([regex]::Replace($residual, $token, ''))
			$base = Get-BasePoints $auraEffect
			$entry.stat = $stat
			$entry.scope = $scope
			$entry.numbers = @($health, $duration.number, $base)
			$entry.radius = $radius
			$entry[$duration.unit] = $duration.number
			$entry.value = $base
		}
		{ $_ -in @("14", "113") } {
			# MOD_DAMAGE_TAKEN (14, Stoneskin) and MOD_RANGED_DAMAGE_TAKEN (113, Windwall)
			$stat = if ($auraEffect.EffectAura -eq "14") { "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT" } else { "RANGED_DAMAGE_TOOLTIP" }
			$token = "\`$$auraSpell" + 's1\b'
			if ($residual -notmatch $token) {
				throw [SkipSpell]::new("description lacks `$$auraSpell`s1")
			}
			Assert-NoExtraTokens ([regex]::Replace($residual, $token, ''))
			$base = [math]::Abs((Get-BasePoints $auraEffect))
			$entry.stat = $stat
			$entry.scope = $scope
			$entry.numbers = @($health, $duration.number)
			$entry.radius = $radius
			$entry[$duration.unit] = $duration.number
			$entry.minValue = $base
			$entry.maxValue = [int][math]::Ceiling($base * $guardianMultiplier)
			$entry.minus = $true
		}
		{ $_ -in @("8", "24") } {
			# PERIODIC_HEAL (8, Healing Stream) and PERIODIC_ENERGIZE (24, Mana Spring / Mana Tide)
			$periodMs = [int]$auraEffect.EffectAuraPeriod
			if ($periodMs -le 0 -or $periodMs % 1000 -ne 0) {
				throw [SkipSpell]::new("aura spell $auraSpell has period $periodMs ms")
			}
			$perSeconds = [int]($periodMs / 1000)
			$sToken = "\`$$auraSpell" + 's1\b'
			$tToken = "\`$$auraSpell" + 't1\b'
			if ($residual -notmatch $sToken -or $residual -notmatch $tToken) {
				throw [SkipSpell]::new("description lacks `$$auraSpell`s1 or `$$auraSpell`t1")
			}
			$residual = [regex]::Replace($residual, $sToken, '')
			$residual = [regex]::Replace($residual, $tToken, '')
			Assert-NoExtraTokens $residual
			$base = Get-BasePoints $auraEffect
			$entry.stat = if ($auraEffect.EffectAura -eq "8") { "HP5" } else { "MP5" }
			$entry.scope = $scope
			$entry.numbers = @($health, $duration.number, $perSeconds)
			$entry.radius = $radius
			$entry[$duration.unit] = $duration.number
			$entry.minValue = $base
			if ($auraEffect.EffectAura -eq "24") {
				$entry.maxValue = [int][math]::Ceiling($base * $restorativeMultiplier)
			}
			$entry.perSeconds = $perSeconds
		}
		"42" {
			# PROC_TRIGGER_SPELL: Flametongue and Windfury
			$procSpell = [string](Get-BasePoints $auraEffect)
			if (-not $spellEffects.ContainsKey($procSpell)) {
				throw [SkipSpell]::new("proc spell $procSpell missing from SpellEffect")
			}
			$mult = Get-MaxMultiplier $spell
			$proc0 = Get-Effect $procSpell 1
			if ($proc0.Effect -eq "3") {
				# Flametongue: Dummy proc spell, formula ${$procSpell m1/77*$<mult>-1} to ${$procSpell M1/25*$<mult>}
				$pattern = '\$\{\$' + $procSpell + 'm1/(\d+)\*\$<mult>-(\d+)\}\s+to\s+\$\{\$' + $procSpell + 'M1/(\d+)\*\$<mult>\}'
				if ($residual -notmatch $pattern) {
					throw [SkipSpell]::new("Flametongue formula not matched in description")
				}
				$minDiv, $minSub, $maxDiv = [int]$Matches[1], [int]$Matches[2], [int]$Matches[3]
				Assert-NoExtraTokens ([regex]::Replace($residual, $pattern, ''))
				$bp = [double](Get-BasePoints $proc0)
				$entry.stat = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT"
				$entry.scope = $scope
				$entry.numbers = @($health, $duration.number)
				$entry.radius = $radius
				$entry[$duration.unit] = $duration.number
				$entry.minValue = [int][math]::Floor($bp / $minDiv - $minSub)
				$entry.maxValue = [int][math]::Ceiling($bp / $maxDiv * $mult)
				$entry.range = $true
			}
			elseif ($proc0.EffectAura -eq "99") {
				# Windfury: Aura 99 (Mod Attack Power) + Effect 19 (Extra Attacks)
				$proc1 = Get-Effect $procSpell 2
				if ($proc1.Effect -ne "19") {
					throw [SkipSpell]::new("proc spell $procSpell effect 2 is not extra attacks (effect $($proc1.Effect))")
				}
				if ($residual -notmatch '(\d+)% chance') {
					throw [SkipSpell]::new("Windfury description lacks proc chance")
				}
				$procChance = [int]$Matches[1]
				$extraToken = "\`$$procSpell" + 's2\b'
				$apToken = '\$\{\$' + $procSpell + 'm1\*\$<mult>\}'
				if ($residual -notmatch $extraToken -or $residual -notmatch $apToken) {
					throw [SkipSpell]::new("Windfury description lacks extra attack or AP token")
				}
				$residual = [regex]::Replace($residual, '(\d+)% chance', 'chance')
				$residual = [regex]::Replace($residual, $extraToken, '')
				$residual = [regex]::Replace($residual, $apToken, '')
				Assert-NoExtraTokens $residual
				$baseAP = Get-BasePoints $proc0
				$extraAttacks = Get-BasePoints $proc1
				$entry.stat = "ITEM_MOD_MELEE_ATTACK_POWER_SHORT"
				$entry.scope = $scope
				$entry.numbers = @($health, $duration.number, $procChance, $extraAttacks)
				$entry.radius = $radius
				$entry[$duration.unit] = $duration.number
				$entry.minValue = $baseAP
				$entry.maxValue = [int][math]::Ceiling($baseAP * $mult)
				$entry.procChance = $procChance
				$entry.extraAttacks = $extraAttacks
			}
			else {
				throw [SkipSpell]::new("unsupported proc spell $procSpell (effect $($proc0.Effect), aura $($proc0.EffectAura))")
			}
		}
		default {
			throw [SkipSpell]::new("unsupported area aura $($auraEffect.EffectAura)")
		}
	}

	return $entry
}

$converted = [System.Collections.Generic.List[object]]::new()
$skipped = [ordered]@{}
foreach ($spell in ($totemSpells | Sort-Object { [int]$_ })) {
	$name = $spellNames[$spell]
	$subtext = $subtexts[$spell]
	$label = if ($name -and $subtext) { "$name ($subtext)" } elseif ($name) { $name } else { "Spell $spell" }
	try {
		$converted.Add([ordered]@{ spell = $spell; label = $label; data = Convert-Totem $spell })
	}
	catch [SkipSpell] {
		$skipped[$spell] = "($label): $($_.Exception.Message)"
	}
}

# 3. Compared with the file it replaces, then written
if ($converted.Count -eq 0) {
	throw "No totem spell could be converted, so $Output is left as it is"
}
$previous = @()
if (Test-Path $Output) {
	$previous = @(Select-String -Path $Output -Pattern '^\s*\[(\d+)\] = \{' | ForEach-Object { $_.Matches[0].Groups[1].Value })
}
$current = @($converted | ForEach-Object { $_.spell })
$removed = @($previous | Where-Object { $current -notcontains $_ })
foreach ($spell in @($current | Where-Object { $previous -notcontains $_ })) {
	Write-Output "  added totem $spell"
}
foreach ($spell in $removed) {
	$reason = if ($skipped.Contains($spell)) { $skipped[$spell] } else { "(no longer a Shaman totem spell)" }
	Write-Output "  removed totem $spell $reason"
}
if ($removed.Count -gt 0 -and -not $AcceptRemovals) {
	throw "$($removed.Count) totem spells would be removed, so $Output is left as it is. Run again with -AcceptRemovals if that is expected."
}

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add("-- Generated by scripts/update-totems.ps1 from the spell tables of build $Build")
$lines.Add("-- (https://wago.tools/db2). Don't edit it by hand: run the script again.")
$lines.Add("local _, ns = ...")
$lines.Add("")
$lines.Add("-- Shaman totem spell (the spellID of its tooltip) -> what its description shows:")
$lines.Add("--   stat          GlobalString key for the stat name, or `"HP5`" / `"MP5`"")
$lines.Add("--   scope         `"PARTY`" or `"RAID`" (from the area aura's Effect 35 or 65)")
$lines.Add("--   numbers       fixed numbers the description shows (health, duration, and any fixed stat, period or proc numbers)")
$lines.Add("--   radius        base area radius in yards (talents and set bonuses may raise it in the tooltip)")
$lines.Add("--   minutes       duration in minutes, or seconds when under a minute")
$lines.Add("--   value         fixed stat value, when talents don't change it")
$lines.Add("--   minValue      lowest stat value the tooltip can show (unbuffed); maxValue is the highest (nil when Spell Power scales it)")
$lines.Add("--   minus         true for damage-taken reductions")
$lines.Add("--   perSeconds    tick period in seconds for periodic health/mana totems")
$lines.Add("--   range         true for Flametongue's weapon-speed damage range (`"X to Y`")")
$lines.Add("--   procChance    proc chance percentage for Windfury")
$lines.Add("--   extraAttacks  extra attacks granted by Windfury")
$lines.Add("ns.TOTEMS = {")
foreach ($item in $converted) {
	$data = $item.data
	$lines.Add("`t-- $($item.label)")
	$fields = [System.Collections.Generic.List[string]]::new()
	foreach ($key in $data.Keys) {
		$val = $data[$key]
		if ($null -eq $val -or ($val -is [bool] -and -not $val)) {
			continue
		}
		if ($key -eq "numbers") {
			$fields.Add("numbers = { " + ($val -join ", ") + " }")
		}
		else {
			$fields.Add("$key = $(ConvertTo-LuaValue $val)")
		}
	}
	$lines.Add("`t[$($item.spell)] = { " + ($fields -join ", ") + " },")
}
$lines.Add("}")

[System.IO.File]::WriteAllText($Output, ($lines -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
if (Get-Command stylua -ErrorAction SilentlyContinue) {
	stylua --config-path (Join-Path $root "stylua.toml") $Output
}
Write-Output ("{0} totem spells, {1} left with their original text:" -f $converted.Count, $skipped.Count)
foreach ($spell in $skipped.Keys) {
	Write-Output "  $spell $($skipped[$spell])"
}
Write-Output "Wrote $Output"
