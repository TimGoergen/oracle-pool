# Run Oracle Pool's verification gates.
#
#   powershell -File tools\run_gates.ps1
#   pwsh tools\run_gates.ps1
#
# Judges strictly by EXIT CODE (never by scraping output). Runs the headless
# unit test runner followed by a real project boot check.

param(
    [string]$Godot = "D:\Downloads\Godot_v4.5.1-stable_win64\Godot_v4.5.1-stable_win64_console.exe"
)

$ErrorActionPreference = "Continue"
$repo = Split-Path -Parent $PSScriptRoot
$game = Join-Path $repo "game"

if (-not (Test-Path $Godot)) {
    Write-Host "Godot not found at $Godot" -ForegroundColor Red
    Write-Host "Pass -Godot <path> to override." -ForegroundColor Yellow
    exit 2
}

$failed = @()

Write-Host ""
Write-Host "Unit Tests" -ForegroundColor Cyan
$testOutput = & $Godot --headless --path $game --script res://tests/test_runner.gd 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "  test_runner            PASS" -ForegroundColor Green
    $testOutput | Where-Object { $_ -match "^\[PASS\]|\[BENCH\]|Summary:" } | ForEach-Object {
        Write-Host "      $_" -ForegroundColor DarkGray
    }
} else {
    Write-Host "  test_runner            FAIL" -ForegroundColor Red
    $testOutput | Select-Object -Last 30 | ForEach-Object { Write-Host "      $_" -ForegroundColor DarkGray }
    $failed += "test_runner"
}

Write-Host ""
Write-Host "Boot" -ForegroundColor Cyan
$bootOutput = & $Godot --headless --path $game --quit-after 90 2>&1
$bootErrors = $bootOutput | Where-Object {
    $_ -match "SCRIPT ERROR|Parse Error|Failed to load|Failed to instantiate"
}
if ($bootErrors -or $LASTEXITCODE -ne 0) {
    Write-Host "  boot                   FAIL" -ForegroundColor Red
    $bootErrors | Select-Object -First 15 | ForEach-Object { Write-Host "      $_" -ForegroundColor DarkGray }
    $failed += "boot"
} else {
    Write-Host "  boot                   PASS" -ForegroundColor Green
}

Write-Host ""
if ($failed.Count -eq 0) {
    Write-Host "All green." -ForegroundColor Green
    exit 0
}
Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red
exit 1
