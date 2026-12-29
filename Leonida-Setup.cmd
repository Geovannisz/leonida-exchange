@echo off
chcp 65001 >nul
setlocal
set "PSModulePath="
set "LX_SELF=%~f0"
set "LX_TARGET=%~1"
set "LX_CHECK=%~2"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%PS%" -NoProfile -STA -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; $src=[IO.File]::ReadAllText($env:LX_SELF,[Text.Encoding]::UTF8); & ([scriptblock]::Create($src.Substring($src.LastIndexOf('# LX-BEGIN')+10)))"
set "result=%errorlevel%"
if not defined LX_TARGET pause
exit /b %result%
# LX-BEGIN
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zh = [Globalization.CultureInfo]::CurrentUICulture.Name -match '^zh(-CN|-SG|-Hans)?$'
$repo = 'Geovannisz/leonida-exchange'
$dir = Join-Path ([IO.Path]::GetTempPath()) ('Leonida-' + [guid]::NewGuid().ToString('N'))
try {
    Write-Host (if ($zh) {'雷奥尼达交易所 | 正在检查最新稳定版本...'} else {'Leonida Exchange | Checking the latest stable release...'})
    try {
        $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{'User-Agent'='LeonidaExchange-Setup'}
    } catch {
        $release = Invoke-RestMethod "https://raw.githubusercontent.com/$repo/main/stable.json" -UseBasicParsing
    }
    if ($release.draft -or $release.prerelease -or $release.tag_name -notmatch '^v([0-9]+\.[0-9]+\.[0-9]+)$') {throw (if ($zh) {'发布版本标签异常。'} else {'Unexpected release tag.'})}
    $version = $Matches[1]
    $name = "Leonida-Exchange-$version-win64.zip"
    $file = @($release.assets | Where-Object name -eq $name)
    if ($file.Count -ne 1 -or $file[0].digest -notmatch '^sha256:[a-f0-9]{64}$') {throw (if ($zh) {'缺少安装包或 SHA-256 校验值，请稍后重试。'} else {'Missing package or SHA-256. Try again later.'})}
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    $zip = Join-Path $dir $name
    Write-Host (if ($zh) {"正在下载 $name..."} else {"Downloading $name..."})
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -UseBasicParsing "https://github.com/$repo/releases/download/v$version/$name" -OutFile $zip
    $algorithm = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($zip)
    try { $hash = [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','') }
    finally { $stream.Dispose(); $algorithm.Dispose() }
    if ('sha256:' + $hash -ne $file[0].digest) {throw (if ($zh) {'安装包校验失败。'} else {'Package verification failed.'})}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$dir)
    $setup = Join-Path $dir 'Leonida-Exchange\Install.ps1'
    $options = @("-AutoRepair")
    if ($env:LX_TARGET) { $options += @('-Runner',$env:LX_TARGET) }
    if ($env:LX_CHECK -eq '-CheckOnly') { $options += '-CheckOnly' }
    & "$PSHOME\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File $setup @options
    if ($LASTEXITCODE) {throw (if ($zh) {'安装程序未能完成，请查看上方错误信息。'} else {'Setup could not finish. See the message above.'})}
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host (if ($zh) {"离线安装包 ZIP：https://github.com/$repo/releases/latest"} else {"Offline ZIP: https://github.com/$repo/releases/latest"})
    exit 1
} finally {
    if ((Test-Path -LiteralPath $dir) -and (Split-Path $dir -Leaf) -match '^Leonida-[0-9a-f]{32}$' -and
        [IO.Path]::GetDirectoryName($dir) -eq [IO.Path]::GetTempPath().TrimEnd('\')) {
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
}
