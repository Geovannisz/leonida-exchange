#Requires -Version 5.1
[CmdletBinding()]
param([string]$Runner, [switch]$ScriptOnly, [switch]$ConfirmReplacement, [switch]$CheckOnly, [switch]$ListRunners, [switch]$AutoRepair, [switch]$Uninstall, [switch]$RemoveHistory, [switch]$Diagnose, [switch]$Drop,
      [ValidatePattern('^[a-fA-F0-9]{32}$')][string]$Rollback,[string]$Language, [string[]]$SearchRoot, [ValidateRange(1,300)][int]$SearchSeconds = 6)
if ($Rollback -and (!$Runner -or $Uninstall -or $CheckOnly -or $Drop -or $ScriptOnly -or $Diagnose -or $ListRunners)) {throw 'Install.ps1 -Runner <EXE> -Rollback <ID>'}
if ($Drop -and $Runner -and [IO.Directory]::Exists($Runner)) {$SearchRoot=@($Runner); $Runner=$null}
$interactive = (!$Runner -or $Drop) -and !$ListRunners -and !$CheckOnly
if ($interactive) {Add-Type -AssemblyName System.Windows.Forms}
$languages = @(Import-Csv -LiteralPath "$PSScriptRoot\languages.psv" -Delimiter '|' -Encoding UTF8)
function Get-LXLanguage([string]$code) {
    $code=$code.Replace('-','_')
    switch -Regex ($code) {
        '^pt_PT' {$code='pt_PT';break}
        '^pt' {$code='pt_BR';break}
        '^es(_ES|$)' {$code='es_ES';break}
        '^es' {$code='es_MX';break}
        '^zh_(TW|HK|MO|Hant)' {$code='zh_TW';break}
        '^zh' {$code='zh_CN';break}
        default {$code=$code.Split('_')[0]}
    }
    foreach ($row in $languages) {if ($row.code -eq $code) {return $row}}
    return $languages[0]
}
function Get-LXBrand([string]$code) {
    if ($code -eq 'zh_CN') {return '雷奥尼达交易所'}
    return 'Leonida Exchange'
}
if (!$Language) {$Language=if ($interactive) {[Globalization.CultureInfo]::CurrentUICulture.Name} else {'en'}}
$ui=Get-LXLanguage $Language
if ($Drop -and $Runner -and $Uninstall -and $interactive -and [Windows.Forms.MessageBox]::Show("$($ui.removePick)"+[Environment]::NewLine+$Runner,$ui.uninstall,'OKCancel','Warning','Button2') -ne 'OK') {return}
if ($Diagnose) {$Uninstall=$false; $AutoRepair=$false}
if ($Uninstall) {$AutoRepair=$false; $ScriptOnly=$false}
trap {
    if (!$interactive) {throw $_}
    Add-Type -AssemblyName System.Windows.Forms
    $message = $_.Exception.Message + [Environment]::NewLine + $ui.retry
    if ($_.Exception.GetBaseException() -is [IO.IOException] -or $_.Exception.GetBaseException() -is [UnauthorizedAccessException]) {$message=$ui.access+[Environment]::NewLine+$message}
    if ($Uninstall) {$message=$ui.removeError+[Environment]::NewLine+$_.Exception.Message}
    $choice = [Windows.Forms.MessageBox]::Show($message, "$(Get-LXBrand $ui.code) 1.4.2", 'RetryCancel', 'Warning')
    if ($choice -eq 'Retry') { $PSBoundParameters['Language']=$ui.code; & $PSCommandPath @PSBoundParameters; return }
    Write-Host $message
    exit 1
}
$ErrorActionPreference = 'Stop'
if (!$Uninstall -and !$Diagnose -and !$ListRunners) {
if (![Environment]::Is64BitProcess) { throw $ui.system }
foreach ($lib in 'd3d12.dll','dxgi.dll','d3dcompiler_47.dll','xinput9_1_0.dll','xinput1_4.dll','bcrypt.dll') {
    if (!(Test-Path -LiteralPath (Join-Path ([Environment]::SystemDirectory) $lib))) {
        throw "$($ui.system) $lib"
    }
}
}
# Classic layouts follow VISE 1.2.1. Native wrappers follow the VISE 1.2.1 process scanner.
$pattern='^(cointosser|suspect-native|beer|cnf|inevitable|fidelity-hustler|pengvin|vibox|yotikz|dagorhir|off-record|ghostx-engine|shadder-v10-engine|vcrr|jhx|legend|viking-engine|sludgemu|jbox|larp|cnf-larp|aura|scarlett|thanos|kittygasm|dilih|jaxe|sousa|vodka|gimzzy|gimmzy|minixs|minivi|darner|victory|oceandrive|revictory|nvictory|whiskey|vesper|foxhound|xmem|flint-vi|justcity|kestrel-next|revive-runtime|darlinglucia|clancy|kovak|vice-tay|bandaid|ctavi|fatality|leila|leonida|palmline|port|ravana|sixmoon|vivid|xcl|ditto|vice|tequila|anachronic|lmb|larpmorebetter|coroq|kelvaroq|hustler)[a-z0-9_. -]*\.exe$'
$excludeName='^tequila-native|^(coroq|kelvaroq)-(engine|cli)|launcher|setup|install|^unins|updat|crash|helper|fixer|server|editor|config|report|debugger|tool|backup|wrapper|^vc_redist|^build-script-|^game_|^(gta6|gtavi|ignition|xsemu|revive|dxc|cargo|rustc)\.exe$|[._ -](old|bak|copy|test)([._ -]|$)'
$excludeDir='^(Windows|PerfLogs|System Volume Information|node_modules|WindowsApps|ProgramData|AppData|\.git|\.cache|\.fingerprint|incremental|deps|build|out|cache[s]?|temp|old|previous|archive|.*backup.*|OneDrive.*|LeonidaTest.*|plugins|mods|scripts|saves|logs|shaders|assets|debug|installer[s]?|updates?|crash.*|webview.*|VISE-Runner-Bundle-.*)$'
function Test-LXRunnerName($name) {
    return ($name -match $pattern -and $name -notmatch $excludeName)
}
function Test-LXSafePath([string]$path) {
    if ($path -notmatch '^[a-z]:\\') {return $false}
    try {
        while ($path) {
            if ([IO.File]::GetAttributes($path) -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)) {return $false}
            $path=[IO.Path]::GetDirectoryName($path)
        }
        return $true
    } catch {return $false}
}
function Read-LXConfig([string]$path) {
    try {
        $file=[IO.FileInfo]::new($path)
        if ($file.Exists -and $file.Length -le 2MB -and (Test-LXSafePath $path)) {
            return ([IO.File]::ReadAllText($path) | ConvertFrom-Json -ErrorAction Stop)
        }
    } catch {Write-Verbose "Skipped configuration: $path"}
}
function Test-LXRawData([string]$dir) {
    return [IO.File]::Exists("$dir\game_scarlett_master.exe") -or [IO.Directory]::EnumerateFiles($dir,'*.rpf').GetEnumerator().MoveNext()
}
# The outer executable prepares assets. Only the HUSTLER2 process imports the Darner runtime.
function Test-LXDarner($f) {
    return ($f.Name -eq 'darner.exe' -and $f.Directory.Name -eq 'native')
}
function Resolve-LXDarner($file) {
    if ($file.Name -ne 'darner.exe' -or (Test-LXDarner $file)) {return $file}
    if (!(Test-LXSafePath $file.FullName)) {throw $ui.invalid}
    if (Test-LXRawData $file.DirectoryName) {
        $target=Join-Path $file.DirectoryName 'native\darner.exe'
        if (!(Test-LXSafePath $target)) {throw $ui.darner}
        return (Get-Item -LiteralPath $target)
    }
    return $file
}
# VISE Manager v1.2.1 runners.rs. Resolve the payload separately from the GUI.
function Get-LXFamily($f) {
    $d=$f.DirectoryName
    if ($f.Name -match '^(cointosser|larpsandwich|fidelity-hustler)') {return 'HUSTLER2'}
    if ($f.Name -eq 'suspect-native.exe') {return 'Suspect Native'}
    if ($f.Name -eq 'beer.exe' -and $f.Directory.Name -eq 'bin') {return 'Beer'}
    if (Test-LXDarner $f) {return 'Darner Native'}
    if ($f.Name -match '^tequila(?!-native|-launcher).*\.exe$') {return 'Tequila'}
    if ($f.Name -match '^(kelvaroq|coroq)(-launcher)?\.exe$') {
        if ($Matches[1] -eq 'coroq') {return 'Coroq'}
        return 'Kelvaroq'
    }
    if ($f.Name -in 'larp.exe','hustler.exe' -and $f.Directory.Name -eq 'bin' -and [IO.File]::Exists("$d\..\Anachronic.exe")) {return 'Anachronic'}
    if ($f.Name -match '^(lmb|larpmorebetter|larp).*\.exe$') {
        if ($f.Name -match '^(lmb|larpmorebetter)' -or $d -match '\\(lmb|larp[ -]?more[ -]?better)[^\\]*(\\bin)?$') {return 'LMB'}
        foreach ($marker in 'larp-launcher.exe','lmb.toml','lmb_native.dll','larp_native.dll','larpmorebetter_native.dll','lmb_game.dll','larp_game.dll','moonshot-setup.json','larp-manifest.json') {
            if ([IO.File]::Exists("$d\$marker")) {return 'LMB'}
        }
        if ([IO.File]::Exists("$d\larp_runtime.dll") -and [IO.File]::Exists("$d\larp_hal.dll")) {return 'LMB'}
    }
}
function Resolve-LXPort($f) {
    $d=$f.DirectoryName
    $targets=switch -Regex ($f.Name) {
        '^beer-launcher\.exe$' {'bin\beer.exe'}
        '^tequila-launcher(-x64)?\.exe$' {'tequila.exe'}
        '^tequila-native.*\.exe$' {'..\tequila.exe'}
        '^anachronic\.exe$' {'bin\larp.exe';'bin\hustler.exe'}
        '^larp-launcher\.exe$' {'larp.exe';'lmb.exe';'bin\larp.exe'}
        '^hustler\.exe$' {if ($f.Directory.Name -eq 'bin' -and [IO.File]::Exists("$d\..\Anachronic.exe")) {'larp.exe'}}
        '^larp\.exe$' {if ($f.Directory.Name -eq 'bin' -and ![IO.File]::Exists("$d\..\Anachronic.exe") -and [IO.File]::Exists("$d\..\larp-launcher.exe")) {'..\larp.exe';'..\lmb.exe'}}
        '^(kelvaroq|coroq)(-launcher|-cli|-engine)\.exe$' {"$($Matches[1]).exe";if ($f.Directory.Name -eq 'native') {"..\$($Matches[1]).exe"}}
    }
    foreach ($t in $targets) {
        $path=[IO.Path]::GetFullPath("$d\$t")
        if ([IO.File]::Exists($path) -and (Test-LXSafePath $path)) {return Get-Item -LiteralPath $path}
    }
    return $f
}
function Test-LXCandidate($f) {
    if (!$f -or $f.DirectoryName -match '\\(deps|out|build|incremental|\.fingerprint|cache[s]?|backups?)(\\|$)' -or $f.Extension -ne '.exe' -or ($f.Name -match $excludeName -and $f.Name -ne "kelvaroq-launcher.exe") -or $f.Length -lt 8192 -or
        !(Test-LXSafePath $f.FullName)) {return $false}
    $r=$null
    try {
        $dir=$f.DirectoryName
        $kind=Get-LXFamily $f
        if ($f.Name -eq 'Anachronic.exe' -or ($f.Name -eq 'hustler.exe' -and !$kind)) {return $false}
        if ((!$kind -or $kind -eq 'Darner Native') -and ((Test-LXRawData $dir) -or ($f.Directory.Name -eq 'bin' -and (Test-LXRawData $f.Directory.Parent.FullName)))) {return $false}
        # Future / renamed forks need an unambiguous runtime layout as well as both signatures.
        if (!$kind -and !(Test-LXRunnerName $f.Name)) {
            if ($dir -notmatch '\\sources\\[^\\]+\\target\\(x86_64-pc-windows-msvc\\)?(release|diag|fast|dist)$' -and
                ![IO.File]::Exists("$dir\vise-bundle.json") -and ![IO.File]::Exists("$dir\larp.toml") -and
                ![IO.File]::Exists("$dir\config.toml") -and ![IO.File]::Exists("$dir\.larp-root") -and
                ![IO.File]::Exists("$dir\victory.toml") -and
                !($f.Directory.Name -eq 'bin' -and [IO.File]::Exists("$dir\..\config.toml"))) {return $false}
            if (@($f.Directory.GetFiles('*.exe') | Where-Object {$_.Name -notmatch $excludeName}).Count -ne 1) {return $false}
        }
        $r=[IO.BinaryReader]::new([IO.File]::Open($f.FullName,'Open','Read','ReadWrite'))
        if ($r.ReadUInt16() -ne 0x5a4d) {return $false}
        $r.BaseStream.Position=60
        $offset=[long]$r.ReadUInt32()
        if ($offset -lt 64 -or $offset+26 -gt $f.Length) {return $false}
        $r.BaseStream.Position=$offset
        if ($r.ReadUInt32() -ne 0x4550 -or $r.ReadUInt16() -ne 0x8664) {return $false}
        $count=$r.ReadUInt16()
        $r.BaseStream.Position=$offset+20
        $size=$r.ReadUInt16()
        $table=$offset+24+$size
        if ($count -lt 1 -or $count -gt 96 -or $size -lt 112 -or $table+40*$count -gt $f.Length -or
            ($r.ReadUInt16() -band 0x2002) -ne 2 -or $r.ReadUInt16() -ne 0x20b) {return $false}
        $native=Test-LXDarner $f
        $wrapper=$code=$false
        $ranges=[Collections.Generic.List[object]]::new()
        for ($i=0;$i -lt $count;$i++) {
            $r.BaseStream.Position=$table+40*$i
            $section=[Text.Encoding]::ASCII.GetString($r.ReadBytes(8)).TrimEnd([char]0)
            $r.BaseStream.Position+=8
            $len=[long]$r.ReadUInt32()
            $start=[long]$r.ReadUInt32()
            if (!$len) {continue}
            if ($start -lt $table+40*$count -or $start+$len -gt $f.Length) {return $false}
            if ($section -eq '.pcdata' -and (!$kind -or $native -or $kind -eq 'HUSTLER2')) {
                # size_of_image at offset 48 per VISE 1.2.1 process_scanner.cpp.
                # Expected original PE size comes from profiles/1.0.2.1.json.
                if ((!$native -and $kind -ne 'HUSTLER2') -or $len -lt 52) {return $false}
                $r.BaseStream.Position=$start
                $pc=$r.ReadBytes([Math]::Min([long]65536,$len))
                if ($pc.Length -lt 52) {return $false}
                $text=[Text.Encoding]::ASCII.GetString($pc)
                if ($kind -eq 'HUSTLER2') {
                    $wrapper=$text.StartsWith('HUSTLER2') -and [BitConverter]::ToUInt32($pc,48) -eq 184995840
                    continue
                }
                $wrapper=($text.StartsWith('HUSTLER2') -and [BitConverter]::ToUInt32($pc,48) -eq 184995840 -and
                    $text.Contains("darner_start`0") -and $text.Contains("darner_native.dll`0"))
            }
            if ($section -eq '.pctext') {$code=$true}
            if ($section -notin '.rdata','.data','.idata','.rodata') {continue}
            # ReVictory embeds large resources before its runtime strings. Read both ends.
            $window=[Math]::Min([long]8MB,$len)
            $ranges.Add(@(($start+$len-$window),$window))
            if ($window -lt $len) {$ranges.Add(@($start,([Math]::Min([long]8MB,$len-$window+64))))}
        }
        if ($kind -eq 'HUSTLER2' -and $wrapper -and $code) {return $true}
        if ($native) {
            if (!$wrapper -or !$code) {return $false}
            foreach ($item in "$dir\darner_native.dll",($f.Directory.Parent.FullName+'\game_scarlett_master.exe')) {
                if (!(Test-LXSafePath $item) -or ![IO.File]::Exists($item) -or [IO.FileInfo]::new($item).Length -lt 8192) {return $false}
            }
            return $true
        }
        if ($kind -eq 'Suspect Native') {
            foreach ($dll in 'suspect_native.dll','darner_native.dll') {
                $item=Join-Path $dir "native\$dll"
                if ([IO.File]::Exists($item) -and (Test-LXSafePath $item) -and [IO.FileInfo]::new($item).Length -ge 8192) {return $true}
            }
            return $false
        }
        if ($kind -in 'Coroq','Kelvaroq','Anachronic') {return $true}
        if ($kind -eq 'Tequila' -and ($f.Name -eq 'tequila.exe' -or [IO.File]::Exists("$dir\tequila-launcher.exe"))) {return $true}
        if ($kind -eq 'LMB') {return $true}
        if ($f.Name -eq 'darner-native.exe') {return $false}
        if ($f.Length -le 8MB) {$ranges.Clear();$ranges.Add(@(0,$f.Length))}
        $game=$engine=$jaxe=$graphics=$false
        $remaining=32MB
        foreach ($span in $ranges) {
            $r.BaseStream.Position=$span[0]
            $left=[Math]::Min([int]$span[1],$remaining)
            $tail=''
            while ($left -gt 0) {
                $bytes=$r.ReadBytes([Math]::Min(1MB,[int]$left))
                if (!$bytes.Length) {return $false}
                $text=$tail+[Text.Encoding]::ASCII.GetString($bytes)
                $game=$game -or $text.Contains('XGameRuntime')
                $engine=$engine -or ($kind -eq 'Beer' -and $text.Contains('beer_hle')) -or $text.Contains('LARP_') -or $text.Contains('game_scarlett') -or $text.Contains('larp_hle')
                $jaxe=$jaxe -or $text.Contains('JAXE_FILE_PHYSICAL_DIR')
                $graphics=$graphics -or $text.Contains('XGCreateTextureComputer')
                if ($game -and ($engine -or ($jaxe -and $graphics))) {return $true}
                $tail=$text.Substring([Math]::Max(0,$text.Length-64))
                $remaining-=$bytes.Length
                $left-=$bytes.Length
            }
        }
    } catch {Write-Verbose "Skipped $($f.FullName): $_"}
    finally {if ($r) {$r.Dispose()}}
    return $false
}
function Find-LXRunner($progressForm=$null) {
    $family=$pattern.Replace('[a-z0-9_. -]*\.exe$','')+'|^(cnf|app\..*(vodka|tequila)|cgbj|sandbar|slaktarnvi|whiplash|smoothlarp|delusion|project.*(kovak|revive)|revive|mandy|hitman-v7|longroad|kilo-nvidia|cool_fox|oldwolf|razda4a|americas[ -]?launcher|ignition|xsemu|vilauncher|mini(xs|vi)[ -]?launcher|gta[ ._-]?(vi|6)|grand theft auto|bogdy|runners?|ports?)'
    $layout='^(app|bin|native|engine|runtime|target|x86_64-pc-windows-msvc|release|diag|dist|fast|launcher|versions|sources|builds|ports|runners|game|v?\d+(\.\d+){1,3})$'
    $containers='^(sources|builds|versions|ports|runners|target|Ignition|Larp-?Launcher|Games|Jogos|Spiele|Jeux|Emulators|Modding|common|XboxGames)$'
    $queue=[Collections.Queue]::new()
    $seen=@{}; $files=@{}; $selected=@{}; $running=@{}; $packages=@{}
    $local=@([IO.DriveInfo]::GetDrives() | Where-Object {$_.DriveType -in 'Fixed','Removable' -and $_.IsReady} | ForEach-Object {$_.Name})
    function Add-LXFolder([string]$path,[int]$depth=0,[int]$rank=4) {
        if ($path -notmatch '^[a-z]:[\\/]') {return}
        try {
            $path=[IO.DirectoryInfo]::new($path).FullName
            if ($local -notcontains $path.Substring(0,3) -or $seen[$path] -or $queue.Count -ge 4096) {return}
            if (![IO.Directory]::Exists($path)) {return}
            $seen[$path]=$true
            $queue.Enqueue(@($path,$depth,$rank))
        } catch {Write-Verbose "Invalid directory: $path"}
    }
    function Add-LXBeerPath([string]$path) {
        if ($path -notmatch '^[a-z]:\\.+\\(beer-launcher|beer)\.exe$') {return}
        try {
            $bin=[IO.Path]::GetDirectoryName($path)
            if ($path -match '\\beer-launcher\.exe$') {$bin=[IO.Path]::Combine($bin,'bin')}
            if ([IO.Path]::GetFileName($bin) -ne 'bin' -or $local -notcontains $bin.Substring(0,3)) {return}
            if ((Test-LXSafePath $bin) -and [IO.File]::Exists("$bin\beer.exe")) {Add-LXFolder $bin}
        } catch {Write-Verbose 'Skipped invalid Beer location'}
    }
    $recentDarner=$null
    if (!$SearchRoot -and $env:LOCALAPPDATA) {
        $logs=Join-Path $env:LOCALAPPDATA 'darner\logs'
        $recentLogs=Get-ChildItem -LiteralPath $logs -Filter 'darner-play-*.log' -File -ErrorAction SilentlyContinue | Where-Object {$_.Name -notmatch '-native\.log$'} | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 5
        foreach ($log in $recentLogs) {
            try {
                foreach ($line in Get-Content -LiteralPath $log.FullName -TotalCount 64 -Encoding UTF8) {
                    if ($line -match '^native\s+([a-z]:\\[^:*?"<>|]+\\native\\darner\.exe)\s*$') {
                        $candidate=[IO.Path]::GetFullPath($Matches[1])
                        if ($local -contains $candidate.Substring(0,3) -and (Test-LXSafePath $candidate) -and [IO.File]::Exists($candidate)) {
                            $recentDarner=$candidate
                            Add-LXFolder ([IO.Path]::GetDirectoryName($candidate))
                            break
                        }
                    }
                }
                if ($recentDarner) {break}
            } catch {Write-Verbose 'Skipping Darner log'}
        }
    }
    if ($SearchRoot) {
        foreach ($location in $SearchRoot) {
            $folder=Get-Item -LiteralPath $location
            if (!$folder.PSIsContainer) {throw $ui.folder}
            Add-LXFolder $folder.FullName 5 5
        }
    } else {
        # Portable copies may be outside any library. Only use Beer paths as
        # discovery hints. Test-LXCandidate still validates the actual payload.
        foreach ($key in 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Store',
                         'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache') {
            $history=Get-Item -LiteralPath $key -ErrorAction SilentlyContinue
            if (!$history) {continue}
            try {
                foreach ($value in $history.GetValueNames()) {
                    if ($value -match '^([a-z]:\\.+\\beer(?:-launcher)?\.exe)(?:\.(?:FriendlyAppName|ApplicationCompany))?$') {
                        Add-LXBeerPath $Matches[1]
                    }
                }
            } catch {Write-Verbose 'Beer discovery hints unavailable'}
            finally {$history.Close()}
        }
        foreach ($base in @($env:LOCALAPPDATA,$env:APPDATA)) {
            foreach ($app in (Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object Name -Match 'vodka|tequila' | Select-Object -ExpandProperty Name)) {
                $cfg=Read-LXConfig "$base\$app\launcher-config.json"
                $path=@($cfg.paths.larpExe,$cfg.paths.larp_exe,$cfg.paths.vodkaExe,$cfg.paths.vodka_exe,$cfg.larpExe,$cfg.vodkaExe) | Where-Object {$_ -is [string] -and $_} | Select-Object -First 1
                if ($path -is [string] -and $path -match '^[a-z]:[\\/].*[\\/](vodka|tequila)[^\\/]*\.exe$') {
                    try {
                        $path=[IO.Path]::GetFullPath($path)
                        $selected[$path]=$true
                        Add-LXFolder ([IO.Path]::GetDirectoryName($path))
                    } catch {Write-Verbose 'Invalid Vodka path'}
                }
            }
            foreach ($app in 'AmericasLauncher','VIctoryBogdy\launcher','VODKA','Tequila','XSEmu','Ignition','VILauncher','ViceLauncher','MiniXSLauncher','LarpLauncher','Larp-Launcher') {Add-LXFolder "$base\$app"}
        }
        foreach ($process in [Diagnostics.Process]::GetProcesses()) {
            try {
                if ($process.ProcessName -eq 'beer-launcher') {Add-LXBeerPath $process.MainModule.FileName; continue}
                if (($process.ProcessName+'.exe') -notmatch $pattern -or $process.ProcessName -match $excludeName) {continue}
                $path=$process.MainModule.FileName
                if ($path) {$running[$path]=$true; Add-LXFolder ([IO.Path]::GetDirectoryName($path))}
            } catch {continue} finally {$process.Dispose()}
        }
        Add-LXFolder $env:XSEMU_RUNNERS_DIR 1 5
        foreach ($key in 'HKCU:\Software','HKLM:\Software','HKLM:\Software\WOW6432Node') {
            foreach ($entry in Get-ItemProperty "$key\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue) {
                if ($entry.DisplayName -match $family) {Add-LXFolder $entry.InstallLocation 0 5}
            }
        }
        foreach ($base in $env:LOCALAPPDATA,$env:APPDATA,$env:ProgramFiles,[Environment]::GetFolderPath('ProgramFilesX86'),"$env:LOCALAPPDATA\Programs","$env:APPDATA\Programs") {Add-LXFolder $base}
        foreach ($drive in $local) {
            Add-LXFolder $drive
            foreach ($library in 'Games','SteamLibrary\steamapps\common','XboxGames','Jogos','Jeux','Spiele','Emulators','Modding') {
                Add-LXFolder "$drive$library" 1 5
            }
        }
        foreach ($base in [Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('MyDocuments'),"$HOME\Downloads",[IO.Path]::GetDirectoryName($PSScriptRoot)) {Add-LXFolder $base 0 6}
    }
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $nextRefresh=0
    while ($queue.Count) {
        if ($progressForm -and $clock.ElapsedMilliseconds -ge $nextRefresh) {
            $nextRefresh=$clock.ElapsedMilliseconds+100
            $progressForm.Text="$(Get-LXBrand $ui.code)   |   $($ui.scan)   $($files.Count)"
            [Windows.Forms.Application]::DoEvents()
            if ($progressForm.Tag -or !$progressForm.Visible) {break}
        }
        if ($clock.Elapsed.TotalSeconds -ge $SearchSeconds -or $seen.Count -ge 4096) {
            $script:limited=$true; if (!$progressForm) {Write-Warning $ui.limited}
            break
        }
        $dir,$depth,$rank=$queue.Dequeue()
        if (!(Test-LXSafePath $dir)) {continue}
        $folder=[IO.DirectoryInfo]::new($dir)
        if ($folder.Name -match $excludeDir -and !$SearchRoot) {continue}
        try {
            $children=$folder.GetDirectories()
            $executables=$folder.GetFiles('*.exe')
        } catch {continue}
        switch -Regex ($folder.Name) {
            '^AmericasLauncher$' {
                $config=Read-LXConfig "$dir\config.json"
                $custom=$config.CustomRunnersDir
                foreach ($base in @($dir,$custom)) {
                    if ($base -isnot [string] -or $base -notmatch '^[a-z]:[\\/]') {continue}
                    $id=$config.SelectedRunnerId
                    if ($id -is [string] -and $id -match '^[a-z0-9_. -]+$' -and $id -notmatch '^\.+$') {
                        $packages["$base\sources\$id"]=$true
                    }
                    Add-LXFolder "$base\sources" 1
                }
            }
            '^launcher$' {
                if ($folder.Parent.Name -eq 'VIctoryBogdy') {
                    $tag=(Read-LXConfig "$dir\config.json").selected
                    if ($tag -is [string] -and $tag -match '^v?\d+(\.\d+){1,3}([-+][\w.-]+)?$') {
                        $packages["$dir\versions\$tag"]=$true
                        Add-LXFolder "$dir\versions\$tag"
                    }
                }
            }
            '^VILauncher$' {Add-LXFolder (Read-LXConfig "$dir\settings.json").install_dir 1 5}
            '^ViceLauncher$' {Add-LXFolder (Read-LXConfig "$dir\settings.json").WorkspaceRoot 1 5}
        }
        foreach ($child in $children) {
            if ($child.Name -match $excludeDir -or ($child.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline -bor [IO.FileAttributes]::System))) {continue}
            if ([IO.File]::Exists("$($child.FullName)\beer-launcher.exe")) {
                Add-LXBeerPath "$($child.FullName)\beer-launcher.exe"
            }
            if ($child.Name -match $family -or $child.Name -match $layout -or $folder.Name -match $containers -or $depth -gt 0) {
                Add-LXFolder $child.FullName ([Math]::Max(0,$depth-1)) $rank
            }
        }
        foreach ($f in $executables) {
            if ($f.Name -eq 'beer-launcher.exe') {Add-LXBeerPath $f.FullName; continue}
            if ($f.Name -notmatch $pattern -and $dir -notmatch '\\sources\\|\\bin$' -and ![IO.File]::Exists("$dir\vise-bundle.json")) {continue}
            $resolved=Resolve-LXPort $f
            if ($resolved.FullName -ne $f.FullName -or !(Test-LXCandidate $f)) {continue}
            $kind=Get-LXFamily $f
            $installDir=if ($kind -in 'Coroq','Kelvaroq') {"$dir\VISE-Hook"} elseif ($kind -eq "Suspect Native") {"$dir\native"} else {$dir}
            $version=(Read-LXConfig "$installDir\vise-bundle.json").version
            if ($version -notmatch '^v?\d+\.\d+\.\d+$') {$version=''} else {$version="VISE $version"}
            $installed=Test-LXInstalled $installDir
            $port=$f.BaseName
            if ($dir -match '\\VIctoryBogdy\\launcher\\versions\\([^\\]+)') {$port="VIctory Bogdy $($Matches[1])"}
            elseif ($dir -match '\\revictory([\\._ -]|$)') {$port='ReVictory'}
            elseif ($dir -match '\\vodka-rdna([\\._ -]|$)') {$port='Vodka RDNA'}
            elseif ($port -eq 'vodka') {$port='Vodka'}
            elseif (Test-LXDarner $f) {$port='Darner Native'}
            elseif ($port -eq 'jaxe') {$port='Jaxe'}
            if ($kind) {$port=$kind}
            $v=$f.VersionInfo.ProductVersion
            if ($v -match '^v?\d+\.\d+(\.\d+){0,2}$' -and $port -notmatch '\d+\.\d+') {$port+=" $v"}
            $files[$f.FullName]=[pscustomobject]@{InstallRoot=$installDir;Path=$f.FullName;Rank=$rank;Version=$version;Port=$port;Installed=$installed;Experimental=($port -match '^(CoinTosser|Suspect|Beer|Jaxe|ReVictory|Darner Native)' -or $f.Name -notmatch $pattern)}
        }
    }
    # Resolve selections after traversal. A config may be visited after a sibling runtime.
    foreach ($entry in $files.Values) {
        if ($entry.Installed) {$entry.Rank=3}
        if ($running[$entry.Path]) {$entry.Rank=2}
        if ($selected[$entry.Path]) {$entry.Rank=1}
        foreach ($base in $packages.Keys) {
            if ($entry.Path.StartsWith("$base\",[StringComparison]::OrdinalIgnoreCase)) {
                $inPackage=@($files.Values | Where-Object {$_.Path.StartsWith("$base\",[StringComparison]::OrdinalIgnoreCase)})
                if ($inPackage.Count -eq 1) {$entry.Rank=1}
            }
        }
    }
    if ($recentDarner -and $files.ContainsKey($recentDarner)) {$files[$recentDarner].Rank=0}
    $files.Values | Sort-Object Rank,Path
}
function Get-LXState($entry,$strings) {
    $states=@()
    if ($entry.Rank -le 1) {$states+=$strings.selected}
    if ($entry.Rank -eq 2) {$states+=$strings.running}
    if ($entry.Installed) {$states+=$strings.installed}
    if (!$states.Count) {$states+=$strings.found}
    if ($entry.Experimental) {$states+=$strings.experimental}
    $states -join ' / '
}
function Format-LXRunner($entry,$strings) {
    $state=Get-LXState $entry $strings
    $ver=if ($entry.Version) {$entry.Version} else {"VISE $($strings.unknown)"}
    "$($entry.Port)  |  $state  |  $ver  |  $($entry.Path)"
}
$removalHashes=Get-Content -LiteralPath "$PSScriptRoot\managed.sha256"
function Test-LXInstalled($dir) {
    $pendingRemoval=Read-LXConfig "$dir\Leonida-backups\uninstall-pending.json"
    if ($pendingRemoval.id -match '^[a-f0-9]{32}$') {
        foreach ($record in $pendingRemoval.files) {
            if ($record.name -notin 'plugins\LeonidaExchange.asi','LeonidaExchange\leonida_exchange.luau','scripts\leonida_exchange.luau','LeonidaExchange\Leonida-Recover.exe') {continue}
            $staged="$dir\Leonida-backups\remove-$($pendingRemoval.id)\$($record.name)"
            if ($removalHashes -contains "$($record.hash)  $($record.name)" -and (Test-LXSafePath $staged) -and
                (Get-FileHash -LiteralPath $staged -ErrorAction SilentlyContinue).Hash -eq $record.hash) {return $true}
        }
    }
    foreach ($rel in 'plugins\LeonidaExchange.asi','LeonidaExchange\leonida_exchange.luau','scripts\leonida_exchange.luau','LeonidaExchange\Leonida-Recover.exe') {
        $path=Join-Path $dir $rel
        if (![IO.File]::Exists($path)) {continue}
        try {
            $item=Get-Item -LiteralPath $path -ErrorAction Stop
            if (!(Test-LXSafePath $path) -or $item.Length -gt 128MB -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {continue}
            $hash=(Get-FileHash -LiteralPath $path -ErrorAction Stop).Hash
            if ($removalHashes -contains "$hash  $rel") {return $true}
        } catch {continue}
    }
    return $false
}
if ($PSScriptRoot -match '\\Temp[^\\]*_.*\.zip(\\|$)') {throw $ui.package}
if ($ListRunners) { Find-LXRunner | Where-Object {!$Uninstall -or ($_.Installed)} | ForEach-Object {Format-LXRunner $_ $ui}; return }
if (!$Runner) {
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.Application]::EnableVisualStyles()
    while (!$Runner) {
        Write-Host $ui.scan
        $script:limited=$false
        $found = @()
        $form = New-Object Windows.Forms.Form
        $form.Text = "$(Get-LXBrand $ui.code) 1.4.2"
        $form.StartPosition = 'CenterScreen'
        $form.Font = [Drawing.Font]::new('Segoe UI',9)
        $form.ClientSize = New-Object Drawing.Size(920,528)
        $form.FormBorderStyle = 'FixedDialog'
        $form.MaximizeBox = $false
        $form.BackColor=[Drawing.Color]::FromArgb(23,30,46)
        $form.ForeColor=[Drawing.Color]::FromArgb(231,238,251)
        $mint=[Drawing.Color]::FromArgb(156,226,216)
        $panel=[Drawing.Color]::FromArgb(37,48,69)
        $titleFont=[Drawing.Font]::new('Segoe UI Semibold',15)
        $rowFont=[Drawing.Font]::new('Segoe UI Semibold',11)
        $brand=New-Object Windows.Forms.Label
        $brand.SetBounds(80,12,336,36)
        $brand.Font=$titleFont
        $brand.Text=Get-LXBrand $ui.code
        $badge=New-Object Windows.Forms.Label
        $badge.SetBounds(82,46,336,22)
        $badge.ForeColor=$mint
        $badge.Text=if ($ui.code -eq 'zh_CN') {'1.4.2     /     交易台      /      VISE 1.2.1'} else {'1.4.2     /     TRADING DESK      /      VISE 1.2.1'}
        $logo=New-Object Windows.Forms.PictureBox
        $logo.SetBounds(18,14,50,50)
        $logo.SizeMode='Zoom'
        $picture=Join-Path $PSScriptRoot 'scripts\leonida_exchange\icon.png'
        if (Test-Path -LiteralPath $picture) {$logo.Image=[Drawing.Image]::FromFile($picture)}
        $support=New-Object Windows.Forms.Button
        $support.SetBounds(425,19,249,36)
        $support.FlatStyle='Flat'
        $support.FlatAppearance.BorderSize=0
        $support.BackColor=$panel
        $support.ForeColor=$mint
        $support.Text=$ui.support
        $support.Add_Click({
            $url='https://fluxer.com/channels/1574511353316511744/1582249230783741953'
            try {Start-Process -FilePath $url -ErrorAction Stop}
            catch {[void][Windows.Forms.MessageBox]::Show($url,$support.Text)}
        })
        $form.Controls.AddRange(@($brand,$badge,$logo,$support))
        $form.Add_Disposed({if ($logo.Image) {$logo.Image.Dispose()};$rowFont.Dispose();$titleFont.Dispose()})
        $label = New-Object Windows.Forms.Label
        $label.SetBounds(18,80,884,44)
        $languageBox = New-Object Windows.Forms.ComboBox
        $languageBox.DropDownStyle='DropDownList'
        $languageBox.SetBounds(692,24,210,28)
        $languageBox.FlatStyle="Standard"
        $languageBox.BackColor=[Drawing.Color]::FromArgb(231,238,251)
        $languageBox.ForeColor=$form.BackColor
        $languageBox.Items.AddRange([object[]]$languages.name)
        $languageBox.SelectedItem=$ui.name
        $list = New-Object Windows.Forms.ListBox
        $list.SetBounds(18,126,884,320)
        $list.BorderStyle='None'
        $list.BackColor=$panel
        $list.ForeColor=$form.ForeColor
        $list.DrawMode='OwnerDrawFixed'
        $list.ItemHeight=64
        $list.Add_DrawItem({
            param($sender,$ev)
            if ($ev.Index -lt 0 -or $ev.Index -ge $found.Count) {return}
            $row=$found[$ev.Index]
            $active=($ev.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0
            $tint=if ($active) {$mint} else {$form.ForeColor}
            $bg=if ($active) {[Drawing.Color]::FromArgb(43,73,87)} else {$panel}
            $brush=[Drawing.SolidBrush]::new($bg)
            $y=$ev.Bounds.Y
            $width=$sender.ClientSize.Width
            try {
                $ev.Graphics.FillRectangle($brush,0,$y,$width,63)
                if ($active) {$brush.Color=$mint;$ev.Graphics.FillRectangle($brush,0,$y,4,63)}
            } finally {$brush.Dispose()}
            $strings=$languages[$languageBox.SelectedIndex]
            $state=Get-LXState $row $strings
            $version=if ($row.Version -like 'VISE *') {$row.Version} else {"VISE $($strings.unknown)"}
            if (!$Uninstall -and $row.Version -match '^VISE v?(\d{1,5}\.\d{1,5}\.\d{1,5})$' -and [version]$Matches[1] -lt [version]'1.2.1') {$version+=' -> 1.2.1'}
            $runtimeLabel=$version
            if ($row.LX) {$version="LX $($row.LX)     /     $version"
                if (!$Uninstall -and $row.LX -match '^\d{1,4}\.\d{1,4}\.\d{1,4}$' -and [version]$row.LX -lt [version]'1.4.2') {$version="LX $($row.LX)  ->  1.4.2     /     $runtimeLabel"}}
            $flags=[Windows.Forms.TextFormatFlags]'NoPrefix,SingleLine,VerticalCenter,EndEllipsis'
            [Windows.Forms.TextRenderer]::DrawText($ev.Graphics,$row.Port,$rowFont,[Drawing.Rectangle]::new(14,$y+3,280,30),$tint,$flags)
            [Windows.Forms.TextRenderer]::DrawText($ev.Graphics,$state,$sender.Font,[Drawing.Rectangle]::new(300,$y+4,220,28),$tint,$flags)
            [Windows.Forms.TextRenderer]::DrawText($ev.Graphics,$version,$sender.Font,[Drawing.Rectangle]::new(520,$y+4,($width-540),28),$mint,($flags -bor [Windows.Forms.TextFormatFlags]::Right))
            [Windows.Forms.TextRenderer]::DrawText($ev.Graphics,$row.Path,$sender.Font,[Drawing.Rectangle]::new(14,$y+31,($width-30),26),[Drawing.Color]::FromArgb(192,205,227),[Windows.Forms.TextFormatFlags]'NoPrefix,SingleLine,VerticalCenter,PathEllipsis')
            $ev.DrawFocusRectangle()
        })
        $tip=New-Object Windows.Forms.ToolTip
        $form.Add_Disposed({$tip.Dispose()})
        $list.Add_MouseMove({param($sender,$ev)
            $idx=$sender.IndexFromPoint($ev.Location)
            if ($idx -ge 0 -and $idx -lt $found.Count -and $tip.GetToolTip($sender) -ne $found[$idx].Path) {$tip.SetToolTip($sender,$found[$idx].Path)}
        })
        $list.HorizontalScrollbar = $false
        $list.IntegralHeight=$false
        $form.Controls.AddRange(@($label,$list,$languageBox))
        $buttons=@{}
        foreach ($spec in @(@('browse',18,'Retry',154),@('folder',182,'Yes',205),@('cancel',490,'Cancel',144),@('install',644,'OK',258))) {
            $button = New-Object Windows.Forms.Button
            $button.SetBounds($spec[1],466,$spec[3],38)
            $button.FlatStyle='Flat'
            $button.FlatAppearance.BorderSize=0
            $button.BackColor=$panel
            if ($spec[0] -eq 'install') {$button.BackColor=$mint;$button.ForeColor=$form.BackColor}
            $button.DialogResult = $spec[2]
            $buttons[$spec[0]]=$button
            $form.Controls.Add($button)
        }
        $form.CancelButton=$buttons.cancel
        $buttons.install.Enabled=$false
        $buttons.browse.Visible=$false
        $buttons.folder.Visible=$false
        $buttons.cancel.SetBounds(644,466,258,38)
        $buttons.install.Visible=$false
        $buttons.cancel.Text=$ui.stop
        $buttons.cancel.DialogResult='None'
        $buttons.cancel.Add_Click({$form.Tag='stop'})
        $label.Text=$ui.scan
        $list.Visible=$false
        $bar=New-Object Windows.Forms.ProgressBar
        $bar.Style='Marquee'
        $bar.SetBounds(18,126,884,8)
        $form.Controls.Add($bar)
        $form.ClientSize=New-Object Drawing.Size(920,208)
        $buttons.cancel.Top=150
        $languageBox.Visible=$false
        if ($interactive) {$form.Show(); $form.Refresh()}
        if ($interactive) {$found=@(Find-LXRunner $form)} else {$found=@(Find-LXRunner)}
        if ($Uninstall) {
            $found=@($found | Where-Object {$_.Installed})

        }
        if ($interactive -and !$form.Visible) {$form.Dispose(); return}
        $form.Hide()
        $form.Text="$(Get-LXBrand $ui.code) 1.4.2"
        $buttons.cancel.SetBounds(490,466,144,38)
        $buttons.install.Visible=$true
        $buttons.cancel.DialogResult='Cancel'
        $buttons.install.Enabled=($found.Count -eq 1)
        $buttons.browse.Visible=$true
        $buttons.folder.Visible=$true
        $languageBox.Visible=$true
        $bar.Dispose()
        $form.ClientSize=New-Object Drawing.Size(920,528)
        foreach ($entry in $found) {
            $lx=$null
            $main=[IO.Path]::Combine($entry.InstallRoot,'LeonidaExchange\leonida_exchange.luau')
            if ((Test-LXSafePath $main) -and (Test-Path -LiteralPath $main -PathType Leaf)) {
                try {
                    $header=Get-Content -LiteralPath $main -TotalCount 40 -ErrorAction Stop
                    $lx=[regex]::Match(($header -join ' '),'local VERSION\s*=\s*"(\d+\.\d+\.\d+)"').Groups[1].Value
                } catch {Write-Verbose 'Cannot read installed LX version'}
            }
            Add-Member -InputObject $entry -NotePropertyName LX -NotePropertyValue $lx
        }
        $height=64*[Math]::Max(1,[Math]::Min(5,$found.Count))
        $extra=if ($AutoRepair -or $Uninstall) {42} else {0}
        $form.ClientSize=[Drawing.Size]::new(920,(208+$height+$extra))
        $repairBox=New-Object Windows.Forms.CheckBox
        $repairBox.SetBounds(18,(130+$height),884,40)
        $repairBox.Checked=if ($Uninstall) {[bool]$RemoveHistory} else {[bool]$AutoRepair}
        $repairBox.Visible=($Uninstall -or $AutoRepair)
        $form.Controls.Add($repairBox)
        $list.Height=$height
        foreach ($btn in $buttons.Values) {$btn.Top=146+$height+$extra}
        $list.Visible=$true
        $list.Add_SelectedIndexChanged({$buttons.install.Enabled=($list.SelectedIndex -ge 0)})
        $form.AcceptButton=if ($Uninstall) {$buttons.cancel} else {$buttons.install}
        $refreshText={
            $strings=$languages[$languageBox.SelectedIndex]
            $curBrand=Get-LXBrand $strings.code
            $brand.Text=$curBrand
            $badge.Text=if ($strings.code -eq 'zh_CN') {'1.4.2     /     交易台      /      VISE 1.2.1'} else {'1.4.2     /     TRADING DESK      /      VISE 1.2.1'}
            $form.Text="$curBrand 1.4.2"
            $support.Text=$strings.support
            $repairBox.Text=$strings.autoRepair
            $label.Text=if ($found.Count) {$strings.pick} else {$strings.empty}
            if ($script:limited) {$label.Text+=[Environment]::NewLine+$strings.limited}
            foreach ($key in $buttons.Keys) {$buttons[$key].Text=$strings.$key}
            if ($Diagnose) {$buttons.install.Text=$strings.diagnose}
            if ($Uninstall) {
                $form.Text="$curBrand  |  $($strings.uninstall)"
                $buttons.install.Text=$strings.uninstall
                $repairBox.Text=$strings.deleteHistory
                if ($found.Count) {$label.Text=$strings.removePick}
            }
            $index=$list.SelectedIndex
            if ($found.Count -eq 1 -or ($index -lt 0 -and $found.Count -gt 0 -and $found[0].Rank -eq 0)) {$index=0}
            $list.AccessibleName=$label.Text
            $list.BeginUpdate()
            $list.Items.Clear()
            foreach ($entry in $found) {[void]$list.Items.Add((Format-LXRunner $entry $strings))}
            if ($index -ge 0) {$list.SelectedIndex=$index}
            $list.EndUpdate()
            $list.Invalidate()
        }
        $languageBox.Add_SelectedIndexChanged($refreshText)
        & $refreshText
        $choice = $form.ShowDialog()
        if ($Uninstall) {$RemoveHistory=$repairBox.Checked} else {$AutoRepair=$repairBox.Checked}
        $ui=$languages[$languageBox.SelectedIndex]
        if ($choice -eq 'OK') {
            if ($list.SelectedIndex -lt 0) {throw $ui.pick}
            $Runner = $found[$list.SelectedIndex].Path
            if (!(Test-LXCandidate (Get-Item -LiteralPath $Runner))) {throw $ui.invalid} }
        $form.Dispose()
        if ($choice -eq 'Yes') {
            $picker=New-Object Windows.Forms.FolderBrowserDialog
            $picker.Description=$ui.folder
            $picker.ShowNewFolderButton=$false
            if ($picker.ShowDialog() -eq 'OK') {$SearchRoot=@($picker.SelectedPath); $SearchSeconds=30}
            $picker.Dispose()
            continue
        }
        if ($choice -eq 'Retry') {break}
        if ($choice -ne 'OK') {return}
    }
}


if (!$Runner) {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = $ui.exe
    $dialog.Filter = 'EXE (*.exe)|*.exe'
    if ($dialog.ShowDialog() -ne 'OK') { return }
    $Runner = $dialog.FileName
    if ($Uninstall) {
        $option=if ($RemoveHistory) {$ui.deleteHistory} else {$ui.historyKept}
        $prompt=if ($ui.code -eq 'zh_CN') {"$($ui.uninstall) 雷奥尼达交易所？"} else {"$($ui.uninstall) Leonida Exchange?"}
        $prompt+=[Environment]::NewLine+$Runner+[Environment]::NewLine+$option
        if ([Windows.Forms.MessageBox]::Show($prompt,$ui.uninstall,'OKCancel','Warning','Button2') -ne 'OK') {return}
    }
}
$exe = Get-Item -LiteralPath $Runner
if ($exe.PSIsContainer) {
    $SearchRoot=@($exe.FullName)
    $script:limited=$false
    $options=@(Find-LXRunner)
    if ($script:limited -or $options.Count -ne 1 -or !(($options[0].Path).StartsWith($exe.FullName.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase))) {throw $ui.exe}
    $exe=Get-Item -LiteralPath $options[0].Path
}
$exe=Resolve-LXDarner (Resolve-LXPort $exe)
$familyName=Get-LXFamily $exe
$isHook=$familyName -in "Coroq","Kelvaroq"
$isDarner=Test-LXDarner $exe
if (!(Test-LXCandidate $exe)) {
    if ($isDarner) {throw $ui.darner}
    throw "$($ui.invalid) $($exe.Name)"
}
$runtimeDir="$PSScriptRoot\runtime"
$runtimeVersion='1.2.1'
if ($Diagnose) {
    . "$PSScriptRoot\Diagnose.ps1"
    Show-LXReport $exe.FullName $ui.code $true
    return
}
$root = $exe.DirectoryName
if ($familyName -eq 'Suspect Native') {$root=Join-Path $root 'native'}
if ($isHook) {
    $root=Join-Path $root 'VISE-Hook'
    if ((Test-Path -LiteralPath $root) -and !(Test-LXSafePath $root)) {throw $ui.conflict}
    if ([IO.File]::Exists("$root\xinput1_4.dll")) {throw $ui.conflict}
}
if ($Uninstall -and !(Test-LXInstalled $root)) {
    Write-Host "$($ui.removeDone) 0"
    Write-Host $ui.historyKept
    return
}
if ($root -eq $PSScriptRoot) { throw $ui.package }
if (!$CheckOnly -and (Get-Process -Name $exe.BaseName -ErrorAction SilentlyContinue | Where-Object { !$_.Path -or $_.Path -eq $exe.FullName -or $isDarner })) {
    throw $ui.close
}
$entryFile=if ($isHook) {'vise_kelvaroq_hook.dll'} else {'xinput1_4.dll'}
if ($isHook -and !$CheckOnly) {[void][IO.Directory]::CreateDirectory($root)}
if ([IO.Directory]::Exists($root) -and ([IO.File]::GetAttributes($root) -band [IO.FileAttributes]::ReparsePoint)) {throw $ui.conflict}
$preserveRuntime = $false
function Assert-LXRuntime($bundle) {
    if ($bundle.schema -ne 'vise.bundle_manifest.v1' -or $bundle.platform -ne 'windows-x64' -or
        $bundle.core_library -ne 'vise_core.dll' -or ($isHook -and $bundle.entry_hook -ne $entryFile) -or (!$isHook -and $bundle.entry_proxy -ne $entryFile) -or
        $bundle.target_build -ne '1.0.2.1' -or $bundle.abi -notmatch '^1\.\d+$') {
        throw "$($ui.conflict) VISE $($bundle.version) / $root"
    }
    foreach ($rel in 'vise_core.dll',$entryFile,'profiles\1.0.2.1.json','profiles\natives.1.0.2.1.json') {
        $path=Join-Path $root $rel
        Assert-LXLocalPath $path
        $file=Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
        if (!$file -or $file.PSIsContainer -or !$file.Length -or $file.Length -gt 128MB) {throw "$($ui.conflict) $path"}
        if ($rel -like '*.json') {
            $profile=Get-Content -Raw -LiteralPath $path -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if (!$profile -or $profile.build -ne '1.0.2.1') {throw "$($ui.conflict) $path"}
            continue
        }
        $bytes=[IO.File]::ReadAllBytes($path)
        if ($bytes.Length -lt 256 -or [BitConverter]::ToUInt16($bytes,0) -ne 0x5a4d) {throw "$($ui.conflict) $path"}
        $pe=[BitConverter]::ToInt32($bytes,60)
        if ($pe -lt 64 -or $pe -gt $bytes.Length-128 -or [BitConverter]::ToUInt32($bytes,$pe) -ne 17744 -or
            [BitConverter]::ToUInt16($bytes,$pe+4) -ne 0x8664 -or [BitConverter]::ToUInt16($bytes,$pe+24) -ne 523) {
            throw "$($ui.conflict) $path"
        }
        # Preflight only. The plugin resolves exports and checks the host and GameUI tables at load.
        if ($rel -eq 'vise_core.dll' -and ![Text.Encoding]::ASCII.GetString($bytes).Contains('vise_core_get_gameui_api')) {
            throw "$($ui.conflict) $path / GameUI"
        }
    }
}
function Assert-LXLocalPath([string]$file) {
    while ($file -and $file -ne $root) {
        try {
            if ([IO.File]::GetAttributes($file) -band [IO.FileAttributes]::ReparsePoint) {
                throw "$($ui.conflict) Link or junction: $file"
            }
        } catch [IO.FileNotFoundException],[IO.DirectoryNotFoundException] {}
        $file=[IO.Path]::GetDirectoryName($file)
    }
}
function Get-LXDigest([string]$path) {
    Assert-LXLocalPath $path
    if ([IO.Directory]::Exists($path)) {throw "$($ui.conflict) Expected file, found directory: $path"}
    if (![IO.File]::Exists($path)) {return '-'}
    $digest=(Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash
    if (!$digest) {throw "Unreadable file: $path. Close the game and check permissions."}
    return $digest
}
$base=Join-Path $root 'Leonida-backups'
Assert-LXLocalPath $base
$pending=Join-Path $base 'pending-132.json'
# Only paths owned by the installer may appear in a recovery journal.
$allowed='^(?:LeonidaExchange\\Leonida-Recover\.exe|plugins\\(?:LeonidaExchange|vise-(?:luau|mnk|vfs|textures|menu))\.asi|vise_kelvaroq_hook\.dll|vise_core\.dll|ViceHook\.dll|vise\.ini|vise-bundle\.json|xinput1_4(?:_orig)?\.dll|profiles\\(?:natives\.)?1\.0\.2\.1\.json|mods\\LeonidaViseVodka\.dll|(?:scripts|LeonidaExchange)\\leonida_exchange\.luau|scripts\\leonida_exchange\\icon\.png|LeonidaExchange\\lib\\lx_[a-z0-9_]+\.(?:wav|luau))$'
function Undo-LXInstall {
    Assert-LXLocalPath $pending
    $journal=Get-Content -Raw -LiteralPath $pending -Encoding UTF8 | ConvertFrom-Json
    if ($journal.id -notmatch '^[a-f0-9]{32}$' -or !$journal.files) {throw "Invalid journal: $pending. Inspect $base."}
    $folder=Join-Path $base $journal.id
    $errors=@()
    foreach ($record in $journal.files) {
        try {
            $name=[string]$record.name
            if ($name -notmatch $allowed -or $record.before -notmatch '^(-|[a-f0-9]{64})$' -or $record.after -notmatch '^(-|[a-f0-9]{64})$') {throw 'Invalid journal entry'}
            $dst=Join-Path $root $name
            $current=Get-LXDigest $dst
            if ($current -eq $record.before) {continue}
            if ($current -ne $record.after) {throw "File changed outside installation: $dst"}
            if ($record.before -eq '-') {
                [IO.File]::Move($dst,(Join-Path $folder ([guid]::NewGuid().ToString('N')+'.discard')))
            } else {
                $bak=Join-Path $folder $name
                if ((Get-LXDigest $bak) -ne $record.before) {throw "Backup mismatch: $bak"}
                $tmp=Join-Path $folder ([guid]::NewGuid().ToString('N')+'.restore')
                [IO.File]::Copy($bak,$tmp)
                if ($current -eq '-') {[IO.File]::Move($tmp,$dst)}
                else {[IO.File]::Replace($tmp,$dst,($tmp+'.discard'))}
            }
            if ((Get-LXDigest $dst) -ne $record.before) {throw "Restore mismatch: $dst"}
        } catch {$errors+=$_.Exception.Message}
    }
    if ($errors.Count) {throw "$($ui.restore) $folder / $($errors -join ', ')"}
    [IO.File]::Move($pending,"$folder\rolled-back.json")
    Write-Host "$($ui.rolledBack) / $folder"
}
# Lock before recovery and planning. CheckOnly never creates directories or a lock.
$lock=$null
try {
if (!$CheckOnly) {
    try {
        [void][IO.Directory]::CreateDirectory($base)
        $lock=[IO.FileStream]::new("$base\install-132.lock",[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,4096,[IO.FileOptions]::DeleteOnClose)
    } catch {throw "$($ui.access) $base"}
}
Assert-LXLocalPath $pending
if (Test-Path -LiteralPath $pending) {
    if ($CheckOnly -or $ScriptOnly) {throw "Interrupted installation: $pending. Close the game and run the full installer again."}
    Undo-LXInstall
    if ($Rollback) {return}
}
if ($Rollback) {
    # The original journal remains the recovery point if rollback is interrupted.
    $recordPath=Join-Path "$base\$Rollback" 'committed.json'
    if (!(Test-LXSafePath $recordPath) -or [IO.FileInfo]::new($recordPath).Length -gt 1MB) {throw $ui.restore}
    $receipt=Get-Content -LiteralPath $recordPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($receipt.id -ne $Rollback -or !$receipt.files) {throw $ui.restore}
    $seen=@{}
    foreach ($file in $receipt.files) {
        $n=[string]$file.name
        if ($seen[$n] -or $n -notmatch $allowed -or $file.before -notmatch '^(-|[a-f0-9]{64})$' -or
            $file.after -notmatch '^(-|[a-f0-9]{64})$' -or (Get-LXDigest "$root\$n") -ne $file.after -or
            ($file.before -ne '-' -and (Get-LXDigest "$base\$Rollback\$n") -ne $file.before)) {throw "$($ui.restore) / $n"}
        $seen[$n]=$true
    }
    [IO.File]::Move($recordPath,$pending)
    Undo-LXInstall
    return
}
# SHA-256 scoped by destination path. Includes published LX 0.5.2/0.6.0 runtimes, VISE 0.8.0,
# 0.9.0/1/5/7 plus historical Leonida packages through 1.4.0.
$managed=@{}
foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\managed.sha256") {
    if ($line -notmatch '^([a-f0-9]{64})  (.+)$') {throw $ui.package}
    $managed[$line]=$true
}
if ($Uninstall -or (Test-Path -LiteralPath "$base\uninstall-pending.json")) {
    . "$PSScriptRoot\Uninstall.ps1"
    if (Test-Path -LiteralPath $removePending) {
        if ($CheckOnly) {throw "$($ui.restore) $removePending"}
        Restore-LXRemoval
    }
    if ($Uninstall) {Invoke-LXRemoval;return}
}
$checks = @{}
foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\runtime\SHA256SUMS.txt") {
    if ($line -notmatch '^([a-fA-F0-9]{64})  (.+)$') { throw $ui.package }
    $checks[$Matches[2]] = $Matches[1]
}
$hookChecks=@{}
if ($isHook) {
    foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\hook\SHA256SUMS.txt") {
        if ($line -notmatch '^([a-fA-F0-9]{64})  (.+)$') {throw $ui.package}
        $hookChecks[$Matches[2]]=$true
        $checks[$Matches[2]]=$Matches[1]
    }
}
$manifest = Join-Path $root 'vise-bundle.json'
$manifestHash=Get-LXDigest $manifest
$old=$null
if ($manifestHash -ne '-') {
    try {$old=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json}
    catch {Write-Warning (if ($ui.code -eq 'zh_CN') {"JSON 无效：$manifest。如需修复需要明确确认。"} else {"Invalid JSON: $manifest. Repair needs explicit confirmation."})}
    if ($old.version -match '^v?\d+\.\d+\.\d+' -and $old.version -notmatch '^v?\d{1,5}\.\d{1,5}\.\d{1,5}$') {
        throw "$($ui.conflict) vise-bundle.json"
    }
    if ($old.version -match '^v?\d{1,5}\.\d{1,5}\.\d{1,5}$') {
        $oldVer=[version]($old.version -replace '^v','')
        $customRuntime=$false
        if ($oldVer -eq [version]$runtimeVersion) {
            foreach ($rtRel in 'vise_core.dll',$entryFile,'profiles\1.0.2.1.json','profiles\natives.1.0.2.1.json') {
                $rtHash=Get-LXDigest (Join-Path $root $rtRel)
                if ($rtHash -ne '-' -and $rtHash -ne $checks[$rtRel] -and !$managed["$rtHash  $rtRel"]) {
                    $customRuntime=$true
                    break
                }
            }
        }
        if ($oldVer -gt [version]$runtimeVersion -or $customRuntime) {
            Assert-LXRuntime $old
            $preserveRuntime=$true
        }
    }
}
$proxy097='BD1106B3AB66C4A902D23BD49E8696B08C7A7633D85D8511D309F87137323D6D'
$proxy098='08359304FA3D924B9D0A73D32F9C16EBE27B3843F3F2A52A190901F6AC3A843E'
$proxy099='54A4B5DF1BF8E7281E8DF4CC08E755647B2871C6DCFEB6893CB3820EF15CA37C'
$optional=@()
$fullBundle=$false
if (!$preserveRuntime) {
    foreach ($name in 'ViceHook.dll','plugins\vise-mnk.asi','plugins\vise-vfs.asi','plugins\vise-menu.asi','plugins\vise-textures.asi') {
        $digest=Get-LXDigest (Join-Path $root $name)
        if ($digest -eq '-') {continue}
        if (!$managed["$digest  $name"]) {
            Write-Warning (if ($ui.code -eq 'zh_CN') {"保留自定义组件：$name。请确认其与 VISE $runtimeVersion 的兼容性。"} else {"Preserving custom component: $name. Verify its compatibility with VISE $runtimeVersion."})
            continue
        }
        $optional+=$name
    }
    $fullBundle=($optional.Count -eq 5)
    $activeProxy=Get-LXDigest "$root\xinput1_4.dll"
    if ($activeProxy -eq '-') {
        foreach ($loader in 'xinput1_4_orig.dll','xinput1_4.dll.off','xinput1_4.dll.disabled') {
            if (Test-Path -LiteralPath "$root\$loader") {throw "$($ui.conflict) $loader indicates a chained or disabled loader. Keep it intact. Use a separate runner with VISE $runtimeVersion."}
        }
    }
}
foreach ($loader in 'dinput8.dll','dsound.dll','version.dll','winmm.dll','dxgi.dll','xinput1_3.dll','xinput1_4_orig.dll') {
    if (Test-Path -LiteralPath "$root\$loader") {Write-Warning (if ($ui.code -eq 'zh_CN') {"已保留额外代理文件：$loader。启动前请检查是否存在重复加载器。"} else {"Extra proxy candidate preserved: $loader. Check for duplicate loaders before starting."})}
}
$files = [ordered]@{}
# VISE 1.2.1 explicitly chains a foreign sibling named xinput1_4_orig.dll.
$viceLoader='118992078BB644060FD297623C893E78AB029435E34517CE58F728CAA1951933'
$chainVice=(!$preserveRuntime -and $activeProxy -eq $viceLoader)
if ($chainVice) {
    $chain='xinput1_4_orig.dll'
    $prior=Get-LXDigest (Join-Path $root $chain)
    if ($prior -notin '-',$viceLoader -or (Get-LXDigest "$root\mods\ViceHook.dll") -eq '-') {
        throw "$($ui.conflict) $root\$chain / mods\ViceHook.dll. Keep both loaders intact. Repair ViceHook in a separate runner."
    }
    if ($ScriptOnly) {throw $ui.full}
    if ($prior -eq '-') {$files[$chain]=Join-Path $root 'xinput1_4.dll'}
    Write-Host 'VISE xinput1_4.dll -> ViceHook xinput1_4_orig.dll'
}
foreach ($rel in @('plugins\LeonidaExchange.asi','vise_core.dll','vise-luau.asi','profiles\1.0.2.1.json','profiles\natives.1.0.2.1.json','vise.ini','vise-bundle.json','xinput1_4.dll') + $optional) {
    if ($isHook -and $rel -eq 'xinput1_4.dll') {$rel='vise_kelvaroq_hook.dll'}
    if ($preserveRuntime -and $rel -ne 'plugins\LeonidaExchange.asi') {continue}
    $target = if ($rel -eq 'vise-luau.asi') { 'plugins\vise-luau.asi' } else { $rel }
    $dst = Join-Path $root $target
    $digest=Get-LXDigest $dst
    if ($rel -eq 'vise-bundle.json') {
        if ($old.schema -eq 'vise.bundle_manifest.v1' -and $old.abi -match '^1\.\d+$' -and ($old.version -replace '^v','') -eq $runtimeVersion -and $old.target_build -eq '1.0.2.1' -and (($isHook -and $old.entry_hook -eq $entryFile) -or (!$isHook -and $old.entry_proxy -eq $entryFile)) -and $old.core_library -eq 'vise_core.dll' -and $old.platform -eq 'windows-x64') {continue}
        if ($fullBundle) {$rel='official.json'}
    }
    $src = if ($rel -eq 'plugins\LeonidaExchange.asi') {Join-Path "$PSScriptRoot\runtime" $rel} elseif ($hookChecks[$rel]) {Join-Path "$PSScriptRoot\hook" $rel} else {Join-Path $runtimeDir $rel}
    if ((Get-FileHash -LiteralPath $src).Hash -ne $checks[$rel]) { throw "$($ui.package) $rel" }
    if ($digest -ne '-') {
        if ($rel -eq 'vise.ini' -or $digest -eq $checks[$rel]) {continue}
        if ($target -eq 'plugins\vise-luau.asi' -and !$managed["$digest  $target"] -and
            (Get-LXDigest "$root\vise_core.dll") -eq $checks['vise_core.dll']) {
            Write-Warning (if ($ui.code -eq 'zh_CN') {"已保留自定义 Luau 插件：$dst。请在 vise.log 中检查插件兼容性。"} else {"Custom Luau plugin preserved: $dst. Check plugin compatibility in vise.log."})
            continue
        }
        if ($chainVice -and $target -eq 'xinput1_4.dll' -and $digest -eq $viceLoader) {
            $files[$target]=$src
            continue
        }
        if ($target -notin 'plugins\LeonidaExchange.asi','vise-bundle.json' -and !$managed["$digest  $target"]) {
            throw "$($ui.conflict) $dst | Unknown component SHA256 $digest. Keep this file. Use a separate runner or repair VISE with its original installer before retrying."
        }
    }
    if ($ScriptOnly) { throw "$($ui.full) $target" }
    $files[$target] = $src
}
foreach ($item in Get-ChildItem -LiteralPath "$PSScriptRoot\scripts\lib" -File -Filter 'lx_*' | Where-Object { $_.Extension -in '.luau','.wav' }) {
    $files['LeonidaExchange\lib\'+$item.Name] = $item.FullName
}
if (!$files.Contains('LeonidaExchange\lib\lx_market.luau')) { throw $ui.package }
foreach ($rel in 'scripts\leonida_exchange\icon.png','scripts\leonida_exchange.luau') {
    $target = if ($rel -eq 'scripts\leonida_exchange.luau') { 'LeonidaExchange\leonida_exchange.luau' } else { $rel }
    $files[$target] = Join-Path $PSScriptRoot $rel
}
# VODKA 0.8.0 build 7fc1ea06e380 uses System32 XInput on the tested installation.
$rel='mods\LeonidaViseVodka.dll'
$existingHash=Get-LXDigest (Join-Path $root $rel)
$needsAdapter=$exe.Name -eq 'vodka.exe' -and (Get-LXDigest $exe.FullName) -eq '833DF1D51AF9DB949B906F35FCC8F1EF8FB3BC53429C75BC137A3B8993B09BE9'
if ($existingHash -ne '-' -and !$managed["$existingHash  $rel"]) {
    throw "$($ui.conflict) $root\$rel. Unknown adapter. Move it outside mods and retry."
}
if ($needsAdapter) {
    if ($preserveRuntime -and (Get-LXDigest "$root\xinput1_4.dll") -notin $proxy097,$proxy098,$proxy099,$checks['xinput1_4.dll']) {
        throw "$($ui.conflict) Use a separate runner with the bundled VISE proxy."
    }
    $src=Join-Path "$PSScriptRoot\runtime" $rel
    if ((Get-FileHash -LiteralPath $src).Hash -ne $checks[$rel]) {throw $ui.package}
    if ($ScriptOnly -and $existingHash -ne $checks[$rel]) {throw $ui.full}
    $files[$rel]=$src
} elseif ($existingHash -ne '-') {
    if ($ScriptOnly) {throw $ui.full}
    $files[$rel]=$null
}
$helper=Join-Path $PSScriptRoot 'tools\Leonida-Recover.exe'
$workerHash='076CC5181E7A1E911EA10B25DB31DF7ADC153CEC3FB68D003839841C63D5DAAA'
if ((Get-FileHash -LiteralPath $helper).Hash -ne $workerHash) {throw $ui.package}
$files['LeonidaExchange\Leonida-Recover.exe']=$helper
$payloadHashes=@{}
foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\payload.sha256") {
    if ($line -notmatch '^([a-f0-9]{64})  (.+)$' -or ($Matches[2] -ne 'plugins\LeonidaExchange.asi' -and !$files.Contains($Matches[2]))) {throw $ui.package}
    $payloadHashes[$Matches[2]]=$Matches[1]
}
$plan = @()
$unknown=@()
$legacy='scripts\leonida_exchange.luau'
if ((Get-LXDigest (Join-Path $root $legacy)) -ne '-') {
    if (!(Select-String -LiteralPath (Join-Path $root $legacy) -SimpleMatch 'Leonida Exchange 0.1' -Quiet)) {
        throw "$($ui.conflict) $legacy. Move the unrelated script to a separate folder before installing."
    }
    $files[$legacy]=$null
}
# Retire only exact, unmodified preview assets through the normal backup plan.
foreach ($leaf in 'lx_names_zh_CN.luau','lx_glyphs_zh_CN_hd.luau') {
    $retired="LeonidaExchange\lib\$leaf"
    $priorHash=Get-LXDigest (Join-Path $root $retired)
    if (!$files.Contains($retired) -and $managed["$priorHash  $retired"]) {$files[$retired]=$null}
}
foreach ($rel in $files.Keys) {
    if ($rel -notmatch $allowed) {throw "$($ui.package) $rel"}
    $dst=Join-Path $root $rel
    $before=Get-LXDigest $dst
    $after=if ($null -eq $files[$rel]) {'-'} else {(Get-FileHash -LiteralPath $files[$rel]).Hash}
    if ($chainVice -and (($rel -eq 'xinput1_4.dll' -and $before -ne $viceLoader) -or
        ($rel -eq $chain -and ($before -ne '-' -or $after -ne $viceLoader)))) {throw $ui.conflict}
    if ($rel -match '^(LeonidaExchange\\|scripts\\leonida_exchange\\icon\.png$|plugins\\LeonidaExchange\.asi$)' -and $after -ne '-' -and $payloadHashes[$rel] -ne $after) {
        throw "$($ui.package) $rel"
    }
    if ($before -eq $after) {continue}
    if ($before -ne '-' -and !$managed["$before  $rel"] -and !($chainVice -and $rel -eq 'xinput1_4.dll' -and $before -eq $viceLoader)) {
        if ($rel -notmatch '^(LeonidaExchange\\|scripts\\|plugins\\LeonidaExchange\.asi$|vise-bundle\.json$|mods\\LeonidaViseVodka\.dll$)') {
            throw "$($ui.conflict) $dst. File changed during planning. Retry."
        }
        $unknown+=$rel
    }
    $plan+=[pscustomobject]@{name=$rel;before=$before;after=$after}
    Write-Verbose "$rel $before -> $after"
}
$brandName=Get-LXBrand $ui.code
if ($preserveRuntime) {Write-Host "$brandName 1.4.2 | VISE $($old.version) | GameUI v1 / ABI 1.11+"}
else {Write-Host "$brandName 1.4.2 | VISE $runtimeVersion"}
Write-Host "$($exe.FullName) | $($plan.Count)"
if ($unknown.Count) {
    $message="$($ui.replace) $root`n$($unknown -join [Environment]::NewLine)"
    if ($interactive -and !$ConfirmReplacement) {
        if ([Windows.Forms.MessageBox]::Show($message,"$brandName 1.4.2",'YesNo','Warning','Button2') -ne 'Yes') {return}
    } elseif (!$ConfirmReplacement) {
        throw "$($ui.conflict) $message`nReview these paths. To approve, run Install.ps1 -Runner `"$($exe.FullName)`" -ConfirmReplacement"
    }
    Write-Warning (if ($ui.code -eq 'zh_CN') {"已确认备份并替换：$($unknown -join ', ')"} else {"Approved backup and replacement: $($unknown -join ', ')"})
}
if ($CheckOnly) { return }
# Include stage, backups and room for the largest restore. Never clear read-only flags on shared files.
[long]$required=2MB
[long]$largest=0
foreach ($record in $plan) {
    $dst=Join-Path $root $record.name
    if ($record.before -ne '-') {
        $item=[IO.FileInfo]::new($dst)
        $required+=$item.Length
        $largest=[Math]::Max($largest,$item.Length)
        if ($item.IsReadOnly) {throw "$($ui.access) $dst"}
        try {[IO.File]::Open($dst,'Open','ReadWrite','None').Dispose()}
        catch {throw "$($ui.access) $dst"}
    }
    if ($record.after -ne '-') {$required+=[IO.FileInfo]::new($files[$record.name]).Length}
}
if ($plan.Count -and [IO.DriveInfo]::new([IO.Path]::GetPathRoot($root)).AvailableFreeSpace -lt ($required+$largest)) {throw $ui.space}
$id=[guid]::NewGuid().ToString('N')
$backup=Join-Path $base $id
if ($plan.Count) {
    [void][IO.Directory]::CreateDirectory($backup)
    foreach ($record in $plan) {
        $rel=$record.name
        $dst=Join-Path $root $rel
        $bak=Join-Path $backup $rel
        if ($record.before -ne '-') {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($bak))
            [IO.File]::Copy($dst,$bak)
            if ((Get-LXDigest $bak) -ne $record.before) {throw "$($ui.backup) / SHA-256: $rel"}
        }
        if ($record.after -ne '-') {
            $stage=Join-Path "$backup\stage" $rel
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($stage))
            [IO.File]::Copy($files[$rel],$stage)
            if ((Get-LXDigest $stage) -ne $record.after) {throw "$($ui.package) / SHA-256: $rel"}
        }
    }
    @{id=$id;files=$plan} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$backup\plan.json" -Encoding UTF8
    [IO.File]::Move("$backup\plan.json",$pending)
    try {
        foreach ($record in $plan) {
            $rel=$record.name
            $dst=Join-Path $root $rel
            Assert-LXLocalPath $dst
            $stage=Join-Path "$backup\stage" $rel
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
            if ((Get-LXDigest $dst) -ne $record.before) {throw "File changed during install: $dst"}
            if ($record.after -eq '-') {[IO.File]::Move($dst,(Join-Path $backup ([guid]::NewGuid().ToString('N')+'.archived')))}
            elseif ($record.before -eq '-') {[IO.File]::Move($stage,$dst)}
            else {[IO.File]::Replace($stage,$dst,"$stage.previous")}
            if ((Get-LXDigest $dst) -ne $record.after) {throw "SHA-256: $rel"}
        }
        [IO.File]::Move($pending,"$backup\committed.json")
    } catch {
        $failure=$_.Exception.Message
        Undo-LXInstall
        throw "$($ui.access) $failure"
    }
}
$result=if ($plan.Count) {$ui.done} else {$ui.current}
$summary = "$result. $($ui.count): $($plan.Count)" + [Environment]::NewLine + $root
if (Test-Path -LiteralPath $backup) {$summary += [Environment]::NewLine + "$($ui.backup): $backup"}
$manualHint=$true
if ($AutoRepair -and !$ScriptOnly -and $exe.Name -match '^vodka(?:[-_.].*)?\.exe$') {
    try {
        $worker=Join-Path $root 'LeonidaExchange\Leonida-Recover.exe'
        Assert-LXLocalPath $worker
        if ((Get-LXDigest $worker) -ne $workerHash) {throw $ui.package}
        $report=(& $worker --after-install $root | Out-String).Trim()
        if ($LASTEXITCODE -ne 0) {Write-Verbose $report;throw $ui.retry}
        if ($report -match '^(\d+) (\d+) (\d+)( busy)?$') {
            $summary += [Environment]::NewLine + "$($ui.repaired): $($Matches[1])   $($ui.charts): $($Matches[2])   $($ui.skipped): $($Matches[3])"
            $manualHint=([int]$Matches[3] -gt 0 -and !$Matches[4])
            if ($Matches[4]) {$summary += [Environment]::NewLine + $ui.busy}
            if ($report -ne '0 0 0') {$summary += [Environment]::NewLine + "$HOME\Leonida-Recovery"}
        } elseif ($report -notin 'disabled','none') {throw $ui.package}
    } catch {
        Write-Verbose $_.Exception.Message
        $summary += [Environment]::NewLine + "$($ui.skipped): $($ui.retry)"
    }
}
try {
    . "$PSScriptRoot\Diagnose.ps1"
    $summary += [Environment]::NewLine + (Show-LXReport $exe.FullName $ui.code $false)
} catch {Write-Verbose $_.Exception.Message; $summary += [Environment]::NewLine + 'Diagnose.cmd'}
if ($isHook) {$summary += [Environment]::NewLine + "$familyName / Mods > Script hooks > $root\vise_kelvaroq_hook.dll"}
elseif ($isDarner) {$summary += [Environment]::NewLine + $ui.darnerTest}
elseif ($familyName -eq 'Tequila') {$summary += [Environment]::NewLine + 'Tequila / Story Save API offline? Check vise.log (save blob). Try the standard renderer. VISE #508.'}
elseif ($manualHint) {$summary += [Environment]::NewLine + $ui.recovery}
Write-Host $summary
if ($interactive) {[void][Windows.Forms.MessageBox]::Show($summary,"$brandName 1.4.2",'OK','Information')}

} finally {if ($lock) {$lock.Dispose()}}
