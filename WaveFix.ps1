#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Check', 'Verify', 'Install', 'Restore')]
    [string]$Action = 'Check',
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\waveterm'),
    [ValidateRange(0, 3600)]
    [int]$WaitSeconds = 0
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$stock = '6FE263178C65F709B06351CC4D6F49066F834939775E74E2552F4052545D9D29'
$fixed = '629851C9BC34E1A0EC7DA63D2F57155959E843790313929CF95E0136FB20855F'
$exeHash = '2DEE45241E3F656F56B79B7CF641FE6E6737C787A4D21E45B0F2030596BE6DCD'
$root = (Get-Item -LiteralPath $InstallDir).FullName
$exe = Join-Path $root 'Wave.exe'
$archive = Join-Path $root 'resources\app.asar'
$backup = "$archive.0.14.5-3658.original"

function Assert-FileDigest([string]$Path, [string]$Expected) {
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash -ne $Expected) {
        throw "SHA256 mismatch for $Path. Check version and integrity."
    }
}

function Test-WaveActive {
    foreach ($app in Get-Process -Name 'Wave','wavesrv*' -ErrorAction SilentlyContinue) {
        if ($app.HasExited) { continue }
        $location = $app.Path
        if (!$location -or $location.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

function New-FixedArchive([string]$Destination) {
    # Offsets refer to the stock archive. Only seven edits touch JS, the rest update ASAR metadata.
    $edits = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'wave-0.14.5-x64.json') -Raw | ConvertFrom-Json
    $bytes = [IO.File]::ReadAllBytes($archive)
    $utf8 = [Text.Encoding]::UTF8
    $stream = [IO.File]::Open($Destination, 'CreateNew', 'Write', 'None')
    try {
        $start = 0
        foreach ($edit in $edits) {
            $pos = [int]$edit.offset
            $count = $utf8.GetByteCount($edit.before)
            if ($pos -lt $start -or $utf8.GetString($bytes, $pos, $count) -cne $edit.before) {
                throw "Unexpected ASAR data at offset $pos."
            }
            $stream.Write($bytes, $start, ($pos - $start))
            $replacement = $utf8.GetBytes($edit.after)
            $stream.Write($replacement, 0, $replacement.Length)
            $start = $pos + $count
        }
        $stream.Write($bytes, $start, ($bytes.Length - $start))
        $stream.Flush($true)
    } finally {
        $stream.Dispose()
    }
    Assert-FileDigest $Destination $fixed
}

Write-Output "Wave $((Get-Item -LiteralPath $exe).VersionInfo.FileVersion) at $root"
Assert-FileDigest $exe $exeHash
$current = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
Write-Output "app.asar SHA256 $current"
if ($current -eq $fixed) {
    Write-Output 'Both fixes already installed.'
} elseif ($current -eq $stock) {
    Write-Output 'Stock Wave 0.14.5 x64 detected.'
} else {
    throw 'Unknown app.asar. Stop and compare 3658.patch with the installed version.'
}
$active = Test-WaveActive
Write-Output "Wave active: $active"
Write-Output "Backup: $backup (exists: $(Test-Path -LiteralPath $backup))"
if ($Action -eq 'Check') { return }
if (($Action -eq 'Restore' -and $current -eq $stock) -or
    ($Action -ne 'Restore' -and $current -eq $fixed)) {
    Write-Output 'Already at target SHA256. No changes.'
    return
}

$folder = Split-Path -Parent $archive
if ($Action -eq 'Verify') {
    $folder = [IO.Path]::GetTempPath()
} else {
    $deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
    if ($active) { Write-Output 'Save work and fully exit Wave before replacement.' }
    while (Test-WaveActive) {
        if ([DateTime]::UtcNow -ge $deadline) { throw 'Wave is running. Retry after exit.' }
        Start-Sleep -Milliseconds 500
    }
}
$stage = Join-Path $folder ([IO.Path]::GetRandomFileName())
$undo = "$stage.undo"
try {
    if ($Action -eq 'Restore') {
        Assert-FileDigest $backup $stock
        [IO.File]::Copy($backup, $stage)
        $want = $stock
    } else {
        New-FixedArchive $stage
        $want = $fixed
        if ($Action -eq 'Verify') {
            Write-Output "Verified temporary build SHA256 $want. Installation unchanged."
            return
        }
        if (!(Test-Path -LiteralPath $backup)) {
            [IO.File]::Copy($archive, $backup)
        }
        Assert-FileDigest $backup $stock
    }
    Assert-FileDigest $stage $want
    Assert-FileDigest $exe $exeHash
    Assert-FileDigest $archive $current
    if (Test-WaveActive) { throw 'Wave restarted. Retry after exit.' }
    [IO.File]::Replace($stage, $archive, $undo)
    try {
        Assert-FileDigest $archive $want
        Assert-FileDigest $undo $current
    } catch {
        [IO.File]::Replace($undo, $archive, $stage)
        throw
    }
    [IO.File]::Delete($undo)
    Write-Output "$Action completed. Verified SHA256 $want"
} finally {
    [IO.File]::Delete($stage)
}
