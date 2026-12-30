# Dot-sourced by Install.ps1. Never export raw log lines, paths or untrusted names.
function Show-LXReport([string]$Path,[string]$Lang,[bool]$Display) {
    $rows=Import-Csv -LiteralPath "$PSScriptRoot\diagnostics.psv" -Encoding UTF8 -Delimiter '|'
    $t=$rows | Where-Object code -eq $Lang
    if (!$t) {$t=$rows[0]}
    $brand=if ($t.code -eq 'zh_CN') {'雷奥尼达交易所 1.4.2'} else {'Leonida Exchange 1.4.2'}
    $baseDir=[IO.Path]::GetDirectoryName($Path)
    $lines=[Collections.Generic.List[string]]::new()
    $lines.Add($brand)
    $stamp=[datetime]::MinValue
    $good=$true
    function LocalFile($name) {
        $f=Join-Path $baseDir $name
        for ($p=$f; $p; $p=[IO.Path]::GetDirectoryName($p)) {
            try { $attrs=[IO.File]::GetAttributes($p) }
            catch [IO.FileNotFoundException],[IO.DirectoryNotFoundException] {return}
            if ($attrs -band 1024) {return}
        }
        Get-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    }
    $hashes=@{}
    $family=Get-LXFamily (Get-Item -LiteralPath $Path)
    if ($family -eq 'Suspect Native') {$baseDir=Join-Path $baseDir 'native'}
    $bundle='runtime'
    $proxy='xinput1_4.dll'
    if ($family -in 'Coroq','Kelvaroq') {
        $baseDir=Join-Path $baseDir 'VISE-Hook'
        $proxy='vise_kelvaroq_hook.dll'
        foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\hook\SHA256SUMS.txt") {
            $h,$n=$line -split '  ',2
            $hashes[$n]=$h
        }
    }
    if ([IO.Path]::GetFileName($Path) -eq 'darner.exe' -and [IO.Path]::GetFileName($baseDir) -eq 'native') {
        $lines.Add("Darner Native / native\darner.exe")
        if (!(LocalFile 'darner_native.dll')) {$lines.Add("$($t.missing) / darner_native.dll");$good=$false}
    }
    foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\$bundle\SHA256SUMS.txt") {
        $h,$n=$line -split '  ',2
        $hashes[$n]=$h
    }
    $targets=@(Get-Content -LiteralPath "$PSScriptRoot\payload.sha256")
    $modCount=$targets.Count
    foreach ($n in 'vise_core.dll',$proxy,'profiles\1.0.2.1.json','profiles\natives.1.0.2.1.json') {
        $targets+=($hashes[$n]+'  '+$n)
    }
    $index=0
    foreach ($line in $targets) {
        $index++
        $h,$n=$line -split '  ',2
        $f=LocalFile $n
        if (!$f) {$lines.Add("$($t.missing) / $n");$good=$false;continue}
        foreach ($date in $f.LastWriteTimeUtc,$f.CreationTimeUtc) {if ($date -gt $stamp -and $date -le [datetime]::UtcNow) {$stamp=$date}}
        $actual=if (!$f.PSIsContainer -and $f.Length -le 128MB) {(Get-FileHash -LiteralPath $f.FullName -ErrorAction SilentlyContinue).Hash}
        if ($actual -ne $h) {
            $lines.Add("$($t.changed) / $n")
            if ($index -le $modCount) {$good=$false}
            if ($n -eq 'xinput1_4.dll' -and $actual -eq '118992078BB644060FD297623C893E78AB029435E34517CE58F728CAA1951933') {$lines.Add("$($t.check) / ViceHook -> Install.cmd")}
        }
    }
    if ($good) {$lines.Add("LX / $($t.ok)")}
    $manifest=LocalFile 'vise-bundle.json'
    if ($manifest -and $manifest.Length -lt 1MB) {
        try {
            $info=Get-Content -LiteralPath $manifest.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($info.version -match '^v?\d{1,5}\.\d{1,5}\.\d{1,5}$') {$lines.Add("VISE $($info.version)")}
            if ($info.target_build -ne '1.0.2.1') {$lines.Add("$($t.check) / 1.0.2.1")}
        } catch {$lines.Add("$($t.check) / vise-bundle.json")}
    }
    foreach ($n in 'scripts\leonida_exchange.luau','LeonidaExchange.asi','mods\LeonidaExchange.asi','mods\LeonidaExchange.dll') {
        if (LocalFile $n) {$lines.Add("$($t.duplicate) / $n")}
    }
    $extra=0
    foreach ($n in 'dinput8.dll','dxgi.dll','version.dll','winmm.dll','dsound.dll','xinput1_3.dll','xinput1_4_orig.dll','ViceHook.dll','mods\ViceHook.dll','mods\Kerosene','plugins\vise-menu.asi','mods\LeonidaViseVodka.dll') {
        if (LocalFile $n) {$lines.Add("$($t.present) / $n");$extra++}
    }
    foreach ($dir in 'mods','plugins','asi') {
        $folder=LocalFile $dir
        if (!$folder -or !$folder.PSIsContainer) {continue}
        $mods=@(Get-ChildItem -LiteralPath $folder.FullName -File -ErrorAction SilentlyContinue | Where-Object Extension -in '.asi','.dll')
        if ($mods.Name -match 'cop.?blips') {$lines.Add("$($t.present) / Cop Blips");$extra++}
        if ($mods.Name -match 'kerosene') {$lines.Add("$($t.present) / Kerosene");$extra++}
        if ($dir -ne 'plugins' -and $mods.Name -match '\.asi$') {$lines.Add("$($t.check) / $dir\*.asi");$extra++}
    }
    if ($extra) {$lines.Add($t.test)}
    $log=LocalFile 'vise.log'
    $text=''
    if (!$log) {$lines.Add("$($t.missing) / vise.log")}
    elseif ($log.LastWriteTimeUtc -lt $stamp -or $log.LastWriteTimeUtc -lt [datetime]::UtcNow.AddDays(-7)) {$lines.Add("$($t.stale) / vise.log")}
    else {
        $stream=[IO.File]::Open($log.FullName,'Open','Read','ReadWrite, Delete')
        try {
            if ($stream.Length -gt 4MB) {$lines.Add($t.incomplete);$stream.Position=$stream.Length-4MB}
            $reader=[IO.StreamReader]::new($stream)
            $text=$reader.ReadToEnd()
        } finally {$stream.Dispose()}
        $last=$text.LastIndexOf('vise_core bootstrap started')
        if ($last -ge 0) {$text=$text.Substring($last)}
        if ($text -match '(?im)^vise_core bootstrap started[^\r\n]*root=([^\r\n]+)' -and $Matches[1].Trim().TrimEnd('\') -ne $baseDir.TrimEnd('\')) {
            $lines.Add($t.foreign);$text=''
        } elseif ($last -lt 0) {$lines.Add($t.incomplete);$text=''}
    }
    $rules=Get-Content -Raw -Encoding UTF8 -LiteralPath "$PSScriptRoot\signals.json" | ConvertFrom-Json
    foreach ($rule in $rules.PSObject.Properties) {
        if ($text -notmatch $rule.Value) {continue}
        $name=$rule.Name
        if ($name -eq 'HUD' -and $text -match 'public GameUI v1') {
            $lines.Add("$($t.loaded) / GameUI v1")
            continue
        }
        if ($name -eq 'VISE story save API' -and $text.LastIndexOf('[LX] story save API ready') -gt [regex]::Matches($text,$rule.Value,'IgnoreCase')[-1].Index) {continue}
        if ($name -eq 'grid'   -and $text.LastIndexOf('native tile registered') -gt [regex]::Matches($text,$rule.Value,'IgnoreCase')[-1].Index) {continue}
        $label=if ($name -in 'VISE','LX','tile','phone') {$t.loaded} else {$t.check}
        $lines.Add("$label / $name")
    }
    if ($text -notmatch $rules.LX) {
        if ($text -match $rules.VISE) {$lines.Add("$($t.check) / plugins\LeonidaExchange.asi")}
        $lines.Add($t.pending)
    }
    if ([regex]::Matches($text,$rules.LX).Count -gt 1) {$lines.Add("$($t.duplicate) / LX")}
    if ($text -match $rules.LX -and $text -notmatch $rules.tile) {$lines.Add("$($t.check) / grid")}
    if ($extra -or !$good -or !$text) {$lines.Add('Diagnose.cmd')}
    if (!$good -or ($text -and $text -notmatch $rules.phone)) {$lines.Add($t.advice)}
    $report=$lines -join [Environment]::NewLine
    if ($Display -and $interactive) {
        Add-Type -AssemblyName System.Windows.Forms
        $form=New-Object Windows.Forms.Form
        $form.Text=$brand
        $form.Size=New-Object Drawing.Size(660,490)
        $form.StartPosition='CenterScreen'
        $box=New-Object Windows.Forms.TextBox
        $box.Multiline=$true;$box.ReadOnly=$true;$box.ScrollBars='Vertical';$box.Dock='Fill';$box.Text=$report
        $button=New-Object Windows.Forms.Button
        $button.Dock='Bottom';$button.Height=40;$button.Text=$t.export
        $button.Add_Click({
            $save=New-Object Windows.Forms.SaveFileDialog
            $save.Filter='TXT|*.txt';$save.FileName='Leonida-report.txt'
            try {if ($save.ShowDialog() -eq 'OK') {[IO.File]::WriteAllText($save.FileName,$report)}} finally {$save.Dispose()}
        })
        $form.Controls.Add($box);$form.Controls.Add($button)
        try {[void]$form.ShowDialog()} finally {$form.Dispose()}
    }
    return $report
}
