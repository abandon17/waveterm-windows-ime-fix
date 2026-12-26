#Requires -Version 5.1
param(
    [Parameter(Mandatory)][string]$StockArchive,
    [string]$WaveExe = (Join-Path $env:LOCALAPPDATA 'Programs\waveterm\Wave.exe')
)
$ErrorActionPreference = 'Stop'
$tool = Join-Path $PSScriptRoot 'WaveFix.ps1'
$scratch = Join-Path ([IO.Path]::GetTempPath()) ("wave-3658-" + [guid]::NewGuid())
$archive = Join-Path $scratch 'resources\app.asar'
$backup = "$archive.0.14.5-3658.original"
$stock = '6FE263178C65F709B06351CC4D6F49066F834939775E74E2552F4052545D9D29'
$fixed = '629851C9BC34E1A0EC7DA63D2F57155959E843790313929CF95E0136FB20855F'

function Confirm-Digest($file, $expected) {
    if ((Get-FileHash -LiteralPath $file).Hash -ne $expected) { throw "Unexpected contents of $file" }
}
function Confirm-Rejected($action, $pattern) {
    try {
        & $tool -Action $action -InstallDir $scratch
    } catch {
        if ($_.Exception.Message -like $pattern) { return }
        throw
    }
    throw "Expected rejection for $action"
}

Confirm-Digest $StockArchive $stock
New-Item -ItemType Directory -Path $scratch | Out-Null
try {
    New-Item -ItemType Directory -Path (Join-Path $scratch 'resources') | Out-Null
    Copy-Item -LiteralPath $WaveExe -Destination (Join-Path $scratch 'Wave.exe')
    Copy-Item -LiteralPath $StockArchive -Destination $archive
    & $tool -Action Verify -InstallDir $scratch
    Confirm-Digest $archive $stock
    if (Test-Path -LiteralPath $backup) { throw 'Verify wrote a backup' }
    foreach ($action in 'Install','Install') {
        & $tool -Action $action -InstallDir $scratch
        Confirm-Digest $archive $fixed
        Confirm-Digest $backup $stock
    }
    [IO.File]::WriteAllText($backup, 'broken')
    Confirm-Rejected Restore 'SHA256 mismatch*'
    Confirm-Digest $archive $fixed
    Copy-Item -LiteralPath $StockArchive -Destination $backup -Force
    foreach ($action in 'Restore','Restore') {
        & $tool -Action $action -InstallDir $scratch
        Confirm-Digest $archive $stock
    }
    [IO.File]::WriteAllText($archive, 'unknown')
    Confirm-Rejected Install 'Unknown app.asar*'
    Confirm-Rejected Restore 'Unknown app.asar*'
    if ([IO.File]::ReadAllText($archive) -ne 'unknown') { throw 'Unknown archive overwritten' }
    [IO.File]::WriteAllText((Join-Path $scratch 'Wave.exe'), 'new version')
    Confirm-Rejected Install 'SHA256 mismatch*'
    Write-Output 'PASS'
} finally {
    if ((Get-Item -LiteralPath $scratch).FullName -eq [IO.Path]::GetFullPath($scratch)) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}
