#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$SkipGlyphs,
    [string]$InstallTo,
    [string]$Version = '1.4.2',
    [string]$OutDir
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot 'release' }

$StageName = "Leonida-Exchange-$Version-zh-CN-win64"
$StageDir = Join-Path $OutDir $StageName
$ZipPath = Join-Path $OutDir "$StageName.zip"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-LowerSha256([string]$FilePath) {
    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        throw "Missing required file: $FilePath"
    }
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $FilePath).Hash.ToLowerInvariant()
}

function Write-ManifestLf([string]$Path, [string[]]$Lines) {
    $sorted = @($Lines | Sort-Object -Unique)
    $text = ($sorted -join "`n") + "`n"
    [IO.File]::WriteAllText($Path, $text, $Utf8NoBom)
    return $sorted.Count
}

# 1. Bake CJK supplemental glyphs unless skipped.
if (-not $SkipGlyphs) {
    Write-Host '[1/5] Baking supplemental zh-CN glyphs (1-bit + 2x HD)...'
    $baker = Join-Path $RepoRoot 'tools\build_cjk_glyphs.py'
    & python $baker
    if ($LASTEXITCODE -ne 0) {
        throw "build_cjk_glyphs.py failed with exit code $LASTEXITCODE"
    }
} else {
    Write-Host '[1/5] Skipping glyph bake (-SkipGlyphs).'
}

# 2. Regenerate payload.sha256 matching exact upstream format & Install.ps1 expectations.
Write-Host '[2/5] Regenerating payload.sha256 and managed.sha256...'
$payloadEntries = New-Object System.Collections.Generic.List[string]

$fixedFiles = [ordered]@{
    'plugins\LeonidaExchange.asi'         = Join-Path $RepoRoot 'runtime\plugins\LeonidaExchange.asi'
    'LeonidaExchange\Leonida-Recover.exe' = Join-Path $RepoRoot 'tools\Leonida-Recover.exe'
    'scripts\leonida_exchange\icon.png'   = Join-Path $RepoRoot 'scripts\leonida_exchange\icon.png'
    'LeonidaExchange\leonida_exchange.luau' = Join-Path $RepoRoot 'scripts\leonida_exchange.luau'
}

foreach ($rel in $fixedFiles.Keys) {
    $hash = Get-LowerSha256 $fixedFiles[$rel]
    $payloadEntries.Add("$hash  $rel")
}

$libDir = Join-Path $RepoRoot 'scripts\lib'
$libItems = Get-ChildItem -LiteralPath $libDir -File -Filter 'lx_*' |
    Where-Object { $_.Extension -in '.luau', '.wav' } |
    Sort-Object Name

foreach ($item in $libItems) {
    $rel = 'LeonidaExchange\lib\' + $item.Name
    $hash = Get-LowerSha256 $item.FullName
    $payloadEntries.Add("$hash  $rel")
}

$payloadPath = Join-Path $RepoRoot 'payload.sha256'
$payloadCount = Write-ManifestLf $payloadPath $payloadEntries.ToArray()
Write-Host "      payload.sha256 updated: $payloadCount entries"

# 3. Merge current payload hashes into historical managed.sha256 (preserving all prior entries).
$managedPath = Join-Path $RepoRoot 'managed.sha256'
$managedSet = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $managedPath -PathType Leaf) {
    foreach ($line in [IO.File]::ReadAllLines($managedPath, $Utf8NoBom)) {
        if ($line -match '^[a-f0-9]{64}  .+$') {
            $managedSet.Add($line)
        }
    }
}
foreach ($entry in $payloadEntries) {
    $managedSet.Add($entry)
}
$managedCount = Write-ManifestLf $managedPath $managedSet.ToArray()
Write-Host "      managed.sha256 updated: $managedCount entries"

# 4. Stage clean release directory matching upstream Leonida-Exchange-1.4.2-win64.zip layout.
Write-Host "[3/5] Staging release directory: $StageDir"
if (Test-Path -LiteralPath $StageDir) {
    Remove-Item -LiteralPath $StageDir -Recurse -Force
}
[void][IO.Directory]::CreateDirectory($StageDir)

function Copy-RelFile([string]$RelPath) {
    $src = Join-Path $RepoRoot $RelPath
    if (-not (Test-Path -LiteralPath $src -PathType Leaf)) {
        throw "Missing release file: $RelPath"
    }
    $dst = Join-Path $StageDir $RelPath
    $parent = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $parent)) {
        [void][IO.Directory]::CreateDirectory($parent)
    }
    [IO.File]::Copy($src, $dst, $true)
}

function Copy-RelDir([string]$RelDir) {
    $srcDir = Join-Path $RepoRoot $RelDir
    if (-not (Test-Path -LiteralPath $srcDir -PathType Container)) {
        throw "Missing release directory: $RelDir"
    }
    foreach ($file in Get-ChildItem -LiteralPath $srcDir -Recurse -File) {
        $rel = $file.FullName.Substring($RepoRoot.Length + 1)
        Copy-RelFile $rel
    }
}

$rootFiles = @(
    'CHANGELOG.md',
    'Diagnose.cmd',
    'Diagnose.ps1',
    'diagnostics.psv',
    'Install.cmd',
    'Install.ps1',
    'languages.psv',
    'LICENSE',
    'LICENSE-MIT',
    'managed.sha256',
    'payload.sha256',
    'README.md',
    'Recover.cmd',
    'signals.json',
    'Uninstall.cmd',
    'Uninstall.ps1'
)
foreach ($rf in $rootFiles) { Copy-RelFile $rf }

Copy-RelDir 'docs'
Copy-RelDir 'hook'
Copy-RelDir 'i18n\licenses'
Copy-RelDir 'native'
Copy-RelDir 'runtime'
Copy-RelDir 'scripts'

foreach ($toolRel in 'tools\Leonida-Recover.exe', 'tools\recover.luau', 'tools\recover.py') {
    Copy-RelFile $toolRel
}

$stagedFiles = @(Get-ChildItem -LiteralPath $StageDir -Recurse -File)
Write-Host "      Staged $($stagedFiles.Count) files into $StageDir"

# 5. Create ZIP matching upstream Leonida-Exchange-1.4.2-win64.zip (top-level folder 'Leonida-Exchange/').
Write-Host "[4/5] Creating release archive: $ZipPath"
if (Test-Path -LiteralPath $ZipPath) {
    Remove-Item -LiteralPath $ZipPath -Force
}
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipStream = [IO.File]::Open($ZipPath, [IO.FileMode]::Create)
try {
    $archive = New-Object System.IO.Compression.ZipArchive($zipStream, [IO.Compression.ZipArchiveMode]::Create, $false)
    try {
        foreach ($file in $stagedFiles) {
            $rel = $file.FullName.Substring($StageDir.Length + 1).Replace('\', '/')
            $entryName = "Leonida-Exchange/$rel"
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entryName, [IO.Compression.CompressionLevel]::Optimal)
        }
    } finally {
        $archive.Dispose()
    }
} finally {
    $zipStream.Dispose()
}
$zipInfo = Get-Item -LiteralPath $ZipPath
$zipSha = Get-LowerSha256 $ZipPath
Write-Host ("      ZIP built: {0:N2} MB  SHA-256={1}" -f ($zipInfo.Length / 1MB), $zipSha)

# 6. Optional clean install into target runner directory/exe via built release's Install.ps1.
if ($InstallTo) {
    Write-Host "[5/5] Installing built release into: $InstallTo"
    $runnerExe = $InstallTo
    if (Test-Path -LiteralPath $InstallTo -PathType Container) {
        $candidates = @('vodka-continued.exe', 'vodka.exe', 'game_scarlett_master.exe')
        $found = $null
        foreach ($cand in $candidates) {
            $p = Join-Path $InstallTo $cand
            if (Test-Path -LiteralPath $p -PathType Leaf) { $found = $p; break }
        }
        if (-not $found) {
            throw "Could not find runner executable inside directory: $InstallTo"
        }
        $runnerExe = $found
    }
    if (-not (Test-Path -LiteralPath $runnerExe -PathType Leaf)) {
        throw "Runner executable not found: $runnerExe"
    }
    $installer = Join-Path $StageDir 'Install.ps1'
    & "$PSHOME\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $installer -Runner $runnerExe -Language zh_CN
    if ($LASTEXITCODE -ne 0) {
        throw "Install.ps1 failed with exit code $LASTEXITCODE"
    }
    Write-Host '      Running post-install diagnostics (-Diagnose -Language zh_CN)...'
    & "$PSHOME\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $installer -Diagnose -Runner $runnerExe -Language zh_CN
    if ($LASTEXITCODE -ne 0) {
        throw "Install.ps1 -Diagnose failed with exit code $LASTEXITCODE"
    }
} else {
    Write-Host '[5/5] No -InstallTo specified; release build complete.'
}
