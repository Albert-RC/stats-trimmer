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
	[string]$Build,
	[string]$From,
	[string]$Output = (Join-Path (Split-Path -Parent $PSScriptRoot) "StatsTrimmer/TotemData.lua"),
	[switch]$AcceptRemovals
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "GeneratorCommon.ps1")
if (-not $Build) {
	$Build = $DefaultBuild
}

# The tables the script reads, with the columns it reads from each
$tableColumns = [ordered]@{
	SpellTotems = @("SpellID", "RequiredTotemCategoryID_0", "RequiredTotemCategoryID_1")
	SpellName = @("ID", "Name_lang")
	Spell = @("ID", "NameSubtext_lang", "Description_lang")
	SpellEffect = @("SpellID", "EffectIndex", "DifficultyID", "Effect", "EffectBasePointsF", "Variance", "EffectAura", "EffectAuraPeriod", "EffectMiscValue_0", "EffectRadiusIndex_0", "EffectRadiusIndex_1")
	SpellMisc = @("SpellID", "DifficultyID", "DurationIndex", "RangeIndex", "SchoolMask")
	SpellDuration = @("ID", "Duration")
	SpellRadius = @("ID", "Radius")
	SpellRange = @("ID", "RangeMax_0")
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

# Offensive damage totem (Effect 2) SchoolMask -> GlobalString damage key
$damageSchoolKeys = @{
	"4" = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT" # Fire (Searing, Magma)
}

# Forever talent multipliers for non-variable totems (Improved Weapon Totems comes from SpellDescriptionVariables):
#   Enhancing Totems:   +15% on Strength of Earth and Grace of Air
#   Guardian Totems:    +20% on Stoneskin and Windwall
#   Restorative Totems: +25% on Mana Spring and Mana Tide
$enhancingMultiplier = 1.15
$guardianMultiplier = 1.20
$restorativeMultiplier = 1.25

# 1. The tables
$tables = Open-TableSource $From $Build $tableColumns
try {
	$totemSpells = [System.Collections.Generic.List[string]]::new()
	$seenTotems = @{}
	foreach ($row in Read-Table $tables "SpellTotems") {
		if (($shamanTotemCategories -contains $row.RequiredTotemCategoryID_0 -or $shamanTotemCategories -contains $row.RequiredTotemCategoryID_1) -and -not $seenTotems.ContainsKey($row.SpellID)) {
			$seenTotems[$row.SpellID] = $true
			$totemSpells.Add($row.SpellID)
		}
	}

	$spellNames = @{}
	foreach ($row in Read-Table $tables "SpellName") {
		$spellNames[$row.ID] = $row.Name_lang
	}

	$descriptions = @{}
	$subtexts = @{}
	foreach ($row in Read-Table $tables "Spell") {
		$descriptions[$row.ID] = $row.Description_lang
		$subtexts[$row.ID] = $row.NameSubtext_lang
	}

	$spellEffects = Read-SpellEffects $tables

	$durationsByIndex = @{}
	foreach ($row in Read-Table $tables "SpellDuration") {
		$durationsByIndex[$row.ID] = [int]$row.Duration
	}
	$rangesByIndex = @{}
	foreach ($row in Read-Table $tables "SpellRange") {
		$rangesByIndex[$row.ID] = [double]$row.RangeMax_0
	}
	$durations = @{}
	$spellRanges = @{}
	$spellSchools = @{}
	foreach ($row in Read-Table $tables "SpellMisc") {
		if ($row.DifficultyID -eq "0") {
			if ($durationsByIndex.ContainsKey($row.DurationIndex)) {
				$durations[$row.SpellID] = $durationsByIndex[$row.DurationIndex]
			}
			if ($rangesByIndex.ContainsKey($row.RangeIndex)) {
				$spellRanges[$row.SpellID] = $rangesByIndex[$row.RangeIndex]
			}
			$spellSchools[$row.SpellID] = $row.SchoolMask
		}
	}

	$radiiByIndex = @{}
	foreach ($row in Read-Table $tables "SpellRadius") {
		$radiiByIndex[$row.ID] = [double]$row.Radius
	}

	$descriptionVariablesById = @{}
	foreach ($row in Read-Table $tables "SpellDescriptionVariables") {
		$descriptionVariablesById[$row.ID] = $row.Variables
	}
	$spellDescriptionVariables = @{}
	foreach ($row in Read-Table $tables "SpellXDescriptionVariables") {
		if ($descriptionVariablesById.ContainsKey($row.SpellDescriptionVariablesID)) {
			$spellDescriptionVariables[$row.SpellID] = $descriptionVariablesById[$row.SpellDescriptionVariablesID]
		}
	}
}
finally {
	Close-TableSource $tables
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
$missingReferences = [System.Collections.Generic.HashSet[string]]::new()
foreach ($spell in $totemSpells) {
	$description = $descriptions[$spell]
	if (-not $description) {
		continue
	}
	foreach ($match in [regex]::Matches($description, '\$(\d+)[asmtMrdo]')) {
		$reference = $match.Groups[1].Value
		if (-not $spellEffects.ContainsKey($reference)) {
			$null = $missingReferences.Add($reference)
		}
	}
}
if ($missingReferences.Count -gt 0) {
	$sortedReferences = @($missingReferences | Sort-Object { [int]$_ })
	$problems += "SpellEffect lacks referenced spells $($sortedReferences -join ', ')"
}
if ($problems.Count -gt 0) {
	throw "The tables don't agree, so $Output is left as it is: $($problems -join '. ')"
}

function Get-EffectRadius($effect) {
	foreach ($index in @($effect.EffectRadiusIndex_0, $effect.EffectRadiusIndex_1)) {
		if ($index -and $index -ne "0" -and $radiiByIndex.ContainsKey($index)) {
			$radius = $radiiByIndex[$index]
			if ($radius -gt 0 -and $radius -eq [math]::Floor($radius)) {
				return [int]$radius
			}
		}
	}
	throw [SkipSpell]::new("spell $($effect.SpellID) has no integer radius")
}

function Get-SpellRange([string]$spell) {
	if ($spellRanges.ContainsKey($spell)) {
		$range = $spellRanges[$spell]
		if ($range -gt 0 -and $range -eq [math]::Floor($range)) {
			return [int]$range
		}
	}
	throw [SkipSpell]::new("spell $spell has no integer range")
}

function Get-DamageSchoolStat([string]$spell) {
	$school = $spellSchools[$spell]
	$stat = if ($school) { $damageSchoolKeys[$school] } else { $null }
	if (-not $stat) {
		throw [SkipSpell]::new("unsupported damage school $school on spell $spell")
	}
	return $stat
}

# The totem's duration in minutes or seconds, as the client writes it for $d or ${$d-1}
function Resolve-TotemDuration([string]$spell, [string]$text) {
	$milliseconds = $durations[$spell]
	if (-not $milliseconds -or $milliseconds -le 0) {
		throw [SkipSpell]::new("spell $spell has no duration")
	}
	if ($text.Contains('${$d-1}')) {
		$seconds = ($milliseconds / 1000) - 1
		if ($seconds -le 0 -or $seconds -ne [math]::Floor($seconds) -or $seconds -ge 60) {
			throw [SkipSpell]::new("spell $spell lasts $milliseconds ms with `${`$d-1}")
		}
		return @{ token = '${$d-1}'; unit = "seconds"; number = [int]$seconds }
	}
	if ($text -match '\$d\b') {
		if ($milliseconds -lt 60000 -and $milliseconds % 1000 -eq 0) {
			return @{ token = '$d'; unit = "seconds"; number = [int]($milliseconds / 1000) }
		}
		if ($milliseconds -ge 60000 -and $milliseconds -lt 3600000 -and $milliseconds % 60000 -eq 0) {
			return @{ token = '$d'; unit = "minutes"; number = [int]($milliseconds / 60000) }
		}
		throw [SkipSpell]::new("spell $spell lasts $milliseconds ms")
	}
	throw [SkipSpell]::new("description has no duration token")
}

# Highest numeric multiplier in a spell's SpellDescriptionVariables (e.g. 1.12 for Flametongue, 1.30 for Windfury)
function Get-MaxMultiplier([string]$spell) {
	$variables = $spellDescriptionVariables[$spell]
	if (-not $variables) {
		throw [SkipSpell]::new("spell $spell has no SpellDescriptionVariables")
	}
	$max = 1.0
	foreach ($match in [regex]::Matches($variables, '\$\{(\d+(?:\.\d+)?)\}')) {
		$multiplier = [double]$match.Groups[1].Value
		if ($multiplier -gt $max) {
			$max = $multiplier
		}
	}
	if ($max -le 1.0) {
		throw [SkipSpell]::new("spell $spell has no multiplier > 1 in SpellDescriptionVariables")
	}
	return $max
}

# The highest value a multiplier gives, rounded up. The product is rounded to a few decimals first, which it has
# exactly (whole base points or a division by 25, times a multiplier with two decimals), as its binary float may be
# just over: 25 * 1.12 is 28.000000000000004, whose ceiling would be 29.
function Get-ScaledMaximum([double]$value) {
	return [int][math]::Ceiling([math]::Round($value, 6))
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
	$summon = Get-Effect $spellEffects $spell 1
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

	# Strip the tokens common to every totem (health and duration)
	$baseResidual = $text.Replace($duration.token, "")
	$baseResidual = [regex]::Replace($baseResidual, '\$s1\b', '')

	$radiusMatches = @([regex]::Matches($baseResidual, '\$(\d+)a1\b'))
	if ($radiusMatches.Count -eq 0) {
		# Single-target offensive fire totem (Searing Totem): range $<id>r and damage $<id>s1
		$rangeMatches = @([regex]::Matches($baseResidual, '\$(\d+)r\b'))
		if ($rangeMatches.Count -ne 1) {
			throw [SkipSpell]::new("no area aura radius reference (`$<id>a1) or attack range (`$<id>r)")
		}
		$attackSpell = $rangeMatches[0].Groups[1].Value
		$attackEffect = Get-Effect $spellEffects $attackSpell 1
		if ($attackEffect.Effect -ne "2") {
			throw [SkipSpell]::new("not a school damage attack (effect $($attackEffect.Effect))")
		}
		$stat = Get-DamageSchoolStat $attackSpell
		$range = Get-SpellRange $attackSpell
		$damageToken = "\`$$attackSpell" + 's1\b'
		if ($baseResidual -notmatch $damageToken) {
			throw [SkipSpell]::new("description lacks `$$attackSpell" + "s1")
		}
		$rest = [regex]::Replace($baseResidual, "\`$$attackSpell" + 'r\b', '')
		$rest = [regex]::Replace($rest, $damageToken, '')
		Assert-NoExtraTokens $rest

		$base = Get-BasePoints $attackEffect
		$variance = [double]$attackEffect.Variance
		if ($variance -le 0) {
			throw [SkipSpell]::new("attack spell $attackSpell has no damage variance")
		}
		$minDamage = [int][math]::Floor([math]::Round($base * (1.0 - $variance / 2.0), 6))
		$entry = [ordered]@{
			stat = $stat
			numbers = @($health, $duration.number, $range)
			health = $health
			radius = $range
			fixedRadius = $true
		}
		$entry[$duration.unit] = $duration.number
		$entry.minValue = $minDamage
		$entry.range = $true
		$entry.noSign = $true
		return $entry
	}
	if ($radiusMatches.Count -ne 1) {
		throw [SkipSpell]::new("multiple area aura radius references (`$<id>a1)")
	}
	$auraSpell = $radiusMatches[0].Groups[1].Value
	$auraEffect = Get-Effect $spellEffects $auraSpell 1
	$residual = [regex]::Replace($baseResidual, "\`$$auraSpell" + 'a1\b', '')

	# Periodic AoE offensive fire totem (Magma Totem): Effect 2 damage $<id>s1 with radius $<id>a1 and tick $<tickId>t1
	if ($auraEffect.Effect -eq "2") {
		$stat = Get-DamageSchoolStat $auraSpell
		$radius = Get-EffectRadius $auraEffect
		$tickMatches = @([regex]::Matches($residual, '\$(\d+)t1\b'))
		if ($tickMatches.Count -ne 1) {
			throw [SkipSpell]::new("periodic damage totem lacks tick period (`$<id>t1)")
		}
		$tickSpell = $tickMatches[0].Groups[1].Value
		$tickEffect = Get-Effect $spellEffects $tickSpell 1
		$periodMilliseconds = [int]$tickEffect.EffectAuraPeriod
		if ($periodMilliseconds -le 0 -or $periodMilliseconds % 1000 -ne 0) {
			throw [SkipSpell]::new("tick spell $tickSpell has period $periodMilliseconds ms")
		}
		$tickSeconds = [int]($periodMilliseconds / 1000)
		$damageToken = "\`$$auraSpell" + 's1\b'
		if ($residual -notmatch $damageToken) {
			throw [SkipSpell]::new("description lacks `$$auraSpell" + "s1")
		}
		$rest = [regex]::Replace($residual, $damageToken, '')
		$rest = [regex]::Replace($rest, "\`$$tickSpell" + 't1\b', '')
		Assert-NoExtraTokens $rest

		$base = Get-BasePoints $auraEffect
		$entry = [ordered]@{
			stat = $stat
			numbers = @($health, $duration.number, $radius, $tickSeconds)
			health = $health
			radius = $radius
			fixedRadius = $true
		}
		$entry[$duration.unit] = $duration.number
		$entry.minValue = $base
		$entry.tickSeconds = $tickSeconds
		$entry.noSign = $true
		return $entry
	}

	$scope = $effectScopes[$auraEffect.Effect]
	if (-not $scope) {
		throw [SkipSpell]::new("not a party or raid buff aura (effect $($auraEffect.Effect))")
	}
	$radius = Get-EffectRadius $auraEffect

	# Checks that what is left of the description is these variables of the aura spell ("s1" for $8076s1) and
	# nothing else
	function Assert-AuraVariables([string[]]$variables) {
		$tokens = @($variables | ForEach-Object { "\`$$auraSpell$_\b" })
		if (@($tokens | Where-Object { $residual -notmatch $_ }).Count -gt 0) {
			throw [SkipSpell]::new("description lacks " + (@($variables | ForEach-Object { "`$$auraSpell$_" }) -join " or "))
		}
		$rest = $residual
		foreach ($token in $tokens) {
			$rest = [regex]::Replace($rest, $token, '')
		}
		Assert-NoExtraTokens $rest
	}
	# The fields every entry starts with: the stat, the scope, the numbers the description shows (health, duration
	# and these others), the totem's health, the radius and the duration
	function New-TotemEntry([string]$stat, [int[]]$numbers = @()) {
		$entry = [ordered]@{ stat = $stat; scope = $scope; numbers = @($health, $duration.number) + $numbers; health = $health; radius = $radius }
		$entry[$duration.unit] = $duration.number
		return $entry
	}

	switch ($auraEffect.EffectAura) {
		"29" {
			# MOD_STAT: Strength of Earth (0), Grace of Air (1)
			$stat = $statMiscKeys[$auraEffect.EffectMiscValue_0]
			if (-not $stat) {
				throw [SkipSpell]::new("unsupported stat misc $($auraEffect.EffectMiscValue_0)")
			}
			Assert-AuraVariables "s1"
			$base = Get-BasePoints $auraEffect
			$entry = New-TotemEntry $stat
			$entry.minValue = $base
			$entry.maxValue = Get-ScaledMaximum ($base * $enhancingMultiplier)
		}
		"22" {
			# MOD_RESISTANCE: Fire (4), Nature (8), Frost (16)
			$stat = $resistanceMiscKeys[$auraEffect.EffectMiscValue_0]
			if (-not $stat) {
				throw [SkipSpell]::new("unsupported resistance school $($auraEffect.EffectMiscValue_0)")
			}
			Assert-AuraVariables "s1"
			$base = Get-BasePoints $auraEffect
			$entry = New-TotemEntry $stat $base
			$entry.value = $base
		}
		{ $_ -in @("14", "113") } {
			# MOD_DAMAGE_TAKEN (14, Stoneskin) and MOD_RANGED_DAMAGE_TAKEN (113, Windwall)
			$stat = if ($auraEffect.EffectAura -eq "14") { "ITEM_MOD_PHYSICAL_DAMAGE_DONE_SHORT" } else { "RANGED_DAMAGE_TOOLTIP" }
			Assert-AuraVariables "s1"
			$base = [math]::Abs((Get-BasePoints $auraEffect))
			$entry = New-TotemEntry $stat
			$entry.minValue = $base
			$entry.maxValue = Get-ScaledMaximum ($base * $guardianMultiplier)
			$entry.minus = $true
		}
		{ $_ -in @("8", "24") } {
			# PERIODIC_HEAL (8, Healing Stream) and PERIODIC_ENERGIZE (24, Mana Spring / Mana Tide)
			$periodMilliseconds = [int]$auraEffect.EffectAuraPeriod
			if ($periodMilliseconds -le 0 -or $periodMilliseconds % 1000 -ne 0) {
				throw [SkipSpell]::new("aura spell $auraSpell has period $periodMilliseconds ms")
			}
			$perSeconds = [int]($periodMilliseconds / 1000)
			Assert-AuraVariables "s1", "t1"
			$base = Get-BasePoints $auraEffect
			$entry = New-TotemEntry $(if ($auraEffect.EffectAura -eq "8") { "HP5" } else { "MP5" }) $perSeconds
			$entry.minValue = $base
			if ($auraEffect.EffectAura -eq "24") {
				$entry.maxValue = Get-ScaledMaximum ($base * $restorativeMultiplier)
			}
			$entry.perSeconds = $perSeconds
		}
		"42" {
			# PROC_TRIGGER_SPELL: Flametongue and Windfury
			$procSpell = [string](Get-BasePoints $auraEffect)
			if (-not $spellEffects.ContainsKey($procSpell)) {
				throw [SkipSpell]::new("proc spell $procSpell missing from SpellEffect")
			}
			$multiplier = Get-MaxMultiplier $spell
			$procEffect = Get-Effect $spellEffects $procSpell 1
			if ($procEffect.Effect -eq "3") {
				# Flametongue: Dummy proc spell, formula ${$procSpell m1/77*$<mult>-1} to ${$procSpell M1/25*$<mult>}
				$pattern = '\$\{\$' + $procSpell + 'm1/(\d+)\*\$<mult>-(\d+)\}\s+to\s+\$\{\$' + $procSpell + 'M1/(\d+)\*\$<mult>\}'
				if ($residual -notmatch $pattern) {
					throw [SkipSpell]::new("Flametongue formula not matched in description")
				}
				$minDivisor, $minSubtrahend, $maxDivisor = [int]$Matches[1], [int]$Matches[2], [int]$Matches[3]
				Assert-NoExtraTokens ([regex]::Replace($residual, $pattern, ''))
				$basePoints = [double](Get-BasePoints $procEffect)
				$entry = New-TotemEntry "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT"
				$entry.minValue = [int][math]::Floor($basePoints / $minDivisor - $minSubtrahend)
				$entry.maxValue = Get-ScaledMaximum ($basePoints / $maxDivisor * $multiplier)
				$entry.range = $true
			}
			elseif ($procEffect.EffectAura -eq "99") {
				# Windfury: Aura 99 (Mod Attack Power) + Effect 19 (Extra Attacks)
				$extraAttacksEffect = Get-Effect $spellEffects $procSpell 2
				if ($extraAttacksEffect.Effect -ne "19") {
					throw [SkipSpell]::new("proc spell $procSpell effect 2 is not extra attacks (effect $($extraAttacksEffect.Effect))")
				}
				if ($residual -notmatch '(\d+)% chance') {
					throw [SkipSpell]::new("Windfury description lacks proc chance")
				}
				$procChance = [int]$Matches[1]
				$extraAttacksToken = "\`$$procSpell" + 's2\b'
				$attackPowerToken = '\$\{\$' + $procSpell + 'm1\*\$<mult>\}'
				if ($residual -notmatch $extraAttacksToken -or $residual -notmatch $attackPowerToken) {
					throw [SkipSpell]::new("Windfury description lacks extra attack or AP token")
				}
				$rest = [regex]::Replace($residual, '(\d+)% chance', 'chance')
				$rest = [regex]::Replace($rest, $extraAttacksToken, '')
				$rest = [regex]::Replace($rest, $attackPowerToken, '')
				Assert-NoExtraTokens $rest
				$attackPower = Get-BasePoints $procEffect
				$extraAttacks = Get-BasePoints $extraAttacksEffect
				$entry = New-TotemEntry "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" $procChance, $extraAttacks
				$entry.minValue = $attackPower
				$entry.maxValue = Get-ScaledMaximum ($attackPower * $multiplier)
				$entry.procChance = $procChance
				$entry.extraAttacks = $extraAttacks
			}
			else {
				throw [SkipSpell]::new("unsupported proc spell $procSpell (effect $($procEffect.Effect), aura $($procEffect.EffectAura))")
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
$removals = @{
	Previous = Get-GeneratedSpells $Output
	Current = @($converted | ForEach-Object { $_.spell })
	Label = "totem"
	Entries = "totem spells"
	Reasons = $skipped
	Gone = "(no longer a Shaman totem spell)"
	Kept = "$Output is left as it is"
	AcceptRemovals = $AcceptRemovals
}
Assert-NoRemovals @removals

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add("-- Generated by scripts/update-totems.ps1 from the spell tables of build $Build")
$lines.Add("-- (https://wago.tools/db2). Don't edit it by hand: run the script again.")
$lines.Add("local _, ns = ...")
$lines.Add("")
$lines.Add("-- Shaman totem spell (the spellID of its tooltip) -> what its description shows:")
$lines.Add("--   stat          GlobalString key for the stat name, or `"HP5`" / `"MP5`"")
$lines.Add("--   scope         `"PARTY`" or `"RAID`" for buff totems (from area aura Effect 35 or 65), omitted for offensive totems")
$lines.Add("--   numbers       fixed numbers the description shows (health, duration, and any fixed stat, radius, period or proc numbers)")
$lines.Add("--   health        totem health points (from the summon effect's base points)")
$lines.Add("--   radius        base area radius or attack range in yards (fixed when fixedRadius is set; buff totems may raise it)")
$lines.Add("--   fixedRadius   true when radius is a fixed number in numbers (offensive totems)")
$lines.Add("--   minutes       duration in minutes, or seconds when under a minute")
$lines.Add("--   value         fixed stat value, when talents don't change it")
$lines.Add("--   minValue      lowest stat/damage value the tooltip can show (unbuffed); maxValue is the highest (nil when Spell Power scales it)")
$lines.Add("--   minus         true for damage-taken reductions")
$lines.Add('--   noSign        true for offensive damage lines shown without "+"')
$lines.Add("--   perSeconds    tick period in seconds for periodic health/mana totems (converted to HP5/MP5)")
$lines.Add("--   tickSeconds   tick period in seconds kept as `" (N sec)`" for periodic damage totems (Magma)")
$lines.Add("--   range         true for `"X to Y`" damage ranges (Flametongue, Searing)")
$lines.Add("--   procChance    proc chance percentage for Windfury")
$lines.Add("--   extraAttacks  extra attacks granted by Windfury")
$lines.Add("ns.TOTEMS = {")
foreach ($item in $converted) {
	$lines.Add("`t-- $($item.label)")
	$lines.Add("`t[$($item.spell)] = $(ConvertTo-LuaTable $item.data),")
}
$lines.Add("}")

Write-Output ("{0} totem spells, {1} left with their original text:" -f $converted.Count, $skipped.Count)
foreach ($spell in $skipped.Keys) {
	Write-Output "  $spell $($skipped[$spell])"
}
Write-GeneratedFile $Output $lines
