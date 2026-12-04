# What the data generators (update-consumables.ps1, update-totems.ps1 and update-locales.ps1) share. Each one
# dot-sources it: reading Forever's tables from wago.tools or from CSV files, spell effects and durations, Lua values,
# the check that a result keeps what the file it replaces had, and writing a generated file.

# Default Forever client build downloaded from wago.tools when -Build isn't given
$DefaultBuild = "1.60.1.70938"

# What a converter throws for a spell it doesn't understand: that spell keeps its original text, and the generator
# lists why
class SkipSpell : System.Exception {
	SkipSpell([string]$message) : base($message) {}
}

# Where a generator's tables come from: $from, a folder with one CSV file per table, or else wago.tools for $build
# (or a language's build in $localeBuilds), downloaded into a new temporary folder of their own, so that two runs
# don't share one. $columns lists the columns the generator reads from each table. Close-TableSource removes the
# folder.
function Open-TableSource([string]$from, [string]$build, [System.Collections.IDictionary]$columns, [hashtable]$localeBuilds = @{}) {
	$folder = $null
	if (-not $from) {
		$folder = Join-Path ([System.IO.Path]::GetTempPath()) ("StatsTrimmer-" + [System.IO.Path]::GetRandomFileName())
		New-Item -ItemType Directory -Path $folder | Out-Null
	}
	return [pscustomobject]@{ From = $from; Build = $build; LocaleBuilds = $localeBuilds; Columns = $columns; Folder = $folder }
}

function Close-TableSource($source) {
	if ($source.Folder) {
		Remove-Item -Recurse -Force $source.Folder -ErrorAction SilentlyContinue
	}
}

# The build a language's tables are downloaded for: its build in $localeBuilds, or the source's
function Get-TableBuild($source, [string]$locale) {
	if ($locale -and $source.LocaleBuilds.ContainsKey($locale)) {
		return $source.LocaleBuilds[$locale]
	}
	return $source.Build
}

# A table's rows, from the source's folder or downloaded: the English ones (<Table>.csv), or a language's
# (<Table>-<locale>.csv). Stops when it has no rows or lacks a column the generator reads.
function Read-Table($source, [string]$name, [string]$locale) {
	$label = if ($locale) { "$name ($locale)" } else { $name }
	$file = if ($locale) { "$name-$locale.csv" } else { "$name.csv" }
	if ($source.From) {
		$path = Join-Path $source.From $file
	}
	else {
		$path = Join-Path $source.Folder $file
		$language = if ($locale) { $locale } else { "enUS" }
		$url = "https://wago.tools/db2/$name/csv?build=$(Get-TableBuild $source $locale)&locale=$language"
		# A download that hangs stops the generator instead
		Invoke-WebRequest -Uri $url -OutFile $path -UseBasicParsing -TimeoutSec 300
	}
	$rows = @(Import-Csv -Path $path -Encoding utf8)
	if ($rows.Count -eq 0) {
		throw "$label has no rows"
	}
	$columns = $rows[0].PSObject.Properties.Name
	$missing = @($source.Columns[$name] | Where-Object { $columns -notcontains $_ })
	if ($missing.Count -gt 0) {
		throw "$label has no $($missing -join ', ') column"
	}
	return $rows
}

# Every spell's effects in SpellEffect, of the base difficulty: spell -> effect index ("0" for $s1) -> row
function Read-SpellEffects($source) {
	$spellEffects = @{}
	foreach ($row in Read-Table $source "SpellEffect") {
		if ($row.DifficultyID -eq "0") {
			if (-not $spellEffects.ContainsKey($row.SpellID)) {
				$spellEffects[$row.SpellID] = @{}
			}
			$spellEffects[$row.SpellID][$row.EffectIndex] = $row
		}
	}
	return $spellEffects
}

# Every spell's duration, through its SpellMisc duration index in SpellDuration: spell -> milliseconds
function Read-SpellDurations($source) {
	$durationsByIndex = @{}
	foreach ($row in Read-Table $source "SpellDuration") {
		$durationsByIndex[$row.ID] = [int]$row.Duration
	}
	$durations = @{}
	foreach ($row in Read-Table $source "SpellMisc") {
		if ($row.DifficultyID -eq "0" -and $durationsByIndex.ContainsKey($row.DurationIndex)) {
			$durations[$row.SpellID] = $durationsByIndex[$row.DurationIndex]
		}
	}
	return $durations
}

# A spell's effect by its number in a description's variables ($435s1 is spell 435's effect 1), from
# Read-SpellEffects' table. Throws SkipSpell when the spell has no such effect, or the variable no number.
function Get-Effect($spellEffects, [string]$spell, [string]$number) {
	$effects = $spellEffects[$spell]
	$effect = if ($effects -and $number) { $effects[[string]([int]$number - 1)] }
	if (-not $effect) {
		throw [SkipSpell]::new("spell $spell has no effect $number")
	}
	return $effect
}

# An effect's base points, which a description shows as a whole number. Throws SkipSpell for a fractional one.
function Get-BasePoints($effect) {
	$points = [double]$effect.EffectBasePointsF
	if ($points -ne [math]::Floor($points)) {
		throw [SkipSpell]::new("spell $($effect.SpellID) has fractional base points")
	}
	return [int]$points
}

function ConvertTo-LuaString([string]$text) {
	$escaped = $text.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n')
	return '"' + $escaped + '"'
}

# A value as Lua writes it: true or false, a quoted string, a table for a dictionary (ConvertTo-LuaTable) or a list
# ("{ 5, 10 }"), or a number
function ConvertTo-LuaValue($value) {
	if ($value -is [bool]) {
		return $value.ToString().ToLower()
	}
	if ($value -is [string]) {
		return ConvertTo-LuaString $value
	}
	if ($value -is [System.Collections.IDictionary]) {
		return ConvertTo-LuaTable $value
	}
	if ($value -is [System.Collections.IList]) {
		$items = foreach ($item in $value) {
			ConvertTo-LuaValue $item
		}
		return "{ " + ($items -join ", ") + " }"
	}
	return [string]$value
}

# A dictionary as a Lua table, in its order: "{ stat = "HEALTH", value = 5 }". Unset and false fields are left out.
function ConvertTo-LuaTable($entries) {
	$fields = foreach ($key in $entries.Keys) {
		$field = $entries[$key]
		if ($null -ne $field -and -not ($field -is [bool] -and -not $field)) {
			"$key = $(ConvertTo-LuaValue $field)"
		}
	}
	return "{ " + ($fields -join ", ") + " }"
}

# The spells a generated file has (its "[8075] = {" lines), or none when it doesn't exist yet
function Get-GeneratedSpells([string]$file) {
	if (-not (Test-Path -LiteralPath $file)) {
		return @()
	}
	return @(Select-String -LiteralPath $file -Pattern '^\s*\[(\d+)\] = \{' | ForEach-Object { $_.Matches[0].Groups[1].Value })
}

# Lists what a result adds to the file it replaces and what it removes from it ("  added totem 8075", "  removed
# totem 8075 (Strength of Earth Totem): <why>"), and stops when it removes anything, unless -AcceptRemovals says that
# is expected.
#   Label    what an entry is in those lines ("totem"), or nothing
#   Entries  what the entries are in the stop ("totem spells")
#   Reasons  why an entry went, when the generator knows (entry -> why); Gone says why the others did
#   Kept     what the stop leaves untouched ("$Output is left as it is")
function Assert-NoRemovals {
	param(
		[string[]]$Previous,
		[string[]]$Current,
		[string]$Label,
		[string]$Entries,
		[System.Collections.IDictionary]$Reasons = @{},
		[string]$Gone,
		[string]$Kept,
		[switch]$AcceptRemovals
	)
	# A file that doesn't exist yet has no entries: $null, not one empty entry
	$Previous = @($Previous | Where-Object { $_ })
	$Current = @($Current | Where-Object { $_ })
	$prefix = if ($Label) { "$Label " } else { "" }
	$before = [System.Collections.Generic.HashSet[string]]::new($Previous)
	$after = [System.Collections.Generic.HashSet[string]]::new($Current)
	foreach ($entry in @($Current | Where-Object { -not $before.Contains($_) })) {
		Write-Output "  added $prefix$entry"
	}
	$removed = @($Previous | Where-Object { -not $after.Contains($_) })
	foreach ($entry in $removed) {
		$reason = if ($Reasons.Contains($entry)) { " " + $Reasons[$entry] } elseif ($Gone) { " $Gone" } else { "" }
		Write-Output "  removed $prefix$entry$reason"
	}
	if ($removed.Count -gt 0 -and -not $AcceptRemovals) {
		throw "$($removed.Count) $Entries would be removed, so $Kept. Run again with -AcceptRemovals if that is expected."
	}
}

# Writes a generated Lua file, in UTF-8 without BOM and with LF line ends, formats it with StyLua when it is
# installed, and says so. A relative path is taken from the current location, as PowerShell commands take it.
function Write-GeneratedFile([string]$path, [string[]]$lines) {
	$fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)
	[System.IO.File]::WriteAllText($fullPath, ($lines -join "`n") + "`n", [System.Text.UTF8Encoding]::new($false))
	if (Get-Command stylua -ErrorAction SilentlyContinue) {
		stylua --config-path (Join-Path (Split-Path -Parent $PSScriptRoot) "stylua.toml") $fullPath
		if ($LASTEXITCODE -ne 0) {
			throw "StyLua couldn't format $path (exit code $LASTEXITCODE): it is written, but not formatted"
		}
	}
	Write-Output "Wrote $path"
}
