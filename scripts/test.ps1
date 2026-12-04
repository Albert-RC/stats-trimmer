# Runs the unit tests in spec/ with LuaJIT (Lua 5.1 compatible) and the busted-style runner.
# Usage: ./scripts/test.ps1
$ErrorActionPreference = "Stop"
if (-not (Get-Command luajit -ErrorAction SilentlyContinue)) {
	throw "luajit isn't on PATH: install LuaJIT 2.1 (see docs/DEVELOPMENT.md)"
}
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
	$specs = Get-ChildItem spec -Filter *_spec.lua | ForEach-Object { "spec/$($_.Name)" }
	luajit spec/runner.lua @specs
	exit $LASTEXITCODE
}
finally {
	Pop-Location
}
