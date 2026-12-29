# Loaded by Install.ps1 under the same runner lock as install and repair.
$removePattern='^(?:plugins\\LeonidaExchange\.asi|mods\\LeonidaViseVodka\.dll|scripts\\leonida_exchange(?:\.luau|\\icon\.png)|LeonidaExchange\\(?:leonida_exchange\.luau|Leonida-Recover\.exe|disable-auto-recovery\.txt|lib\\lx_[a-z0-9_]+\.(?:wav|luau))|LeonidaExchange\.history(?:\.cache\\(?:0|[1-9][0-9]?|1[01][0-9]|12[0-7])\.lx6(?:\.[0-9]+\.tmp)?)?)\z'
$removePending=Join-Path $base 'uninstall-pending.json'
Assert-LXLocalPath $removePending

function Restore-LXRemoval {
    $state=Get-Content -Raw -LiteralPath $removePending -Encoding UTF8 | ConvertFrom-Json
    if ($state.id -notmatch '^[0-9a-f]{32}\z' -or !$state.files) {throw "$($ui.restore) $removePending"}
    $stage=Join-Path $base ("remove-"+$state.id)
    foreach ($entry in $state.files) {
        if ($entry.name -notmatch $removePattern -or $entry.hash -notmatch '^[a-f0-9]{64}\z') {throw $ui.package}
        $dst=Join-Path $root $entry.name
        $src=Join-Path $stage $entry.name
        if ((Get-LXDigest $dst) -eq $entry.hash) {continue}
        if ((Get-LXDigest $dst) -ne '-' -or (Get-LXDigest $src) -ne $entry.hash) {throw "$($ui.restore) $stage"}
        [IO.File]::Move($src,$dst)
    }
    [IO.File]::Move($removePending,"$stage\restored.json")
}

function Invoke-LXRemoval {
    if (Get-Process -Name 'Leonida-Recover' -ErrorAction SilentlyContinue) {throw $ui.close}
    $names=@{}
    foreach ($line in $managed.Keys) {
        $rel=$line.Substring(66)
        if ($rel -match $removePattern) {$names[$rel]=$true}
    }
    $names['LeonidaExchange\disable-auto-recovery.txt']=$true
    $cache=Join-Path $root 'LeonidaExchange.history.cache'
    if ($RemoveHistory) {
        $names['LeonidaExchange.history']=$true
        Assert-LXLocalPath $cache
        if ([IO.Directory]::Exists($cache)) {
            foreach ($item in Get-ChildItem -LiteralPath $cache -File -Force) {
                $rel='LeonidaExchange.history.cache\'+$item.Name
                if ($rel -match $removePattern) {$names[$rel]=$true}
            }
        }
    }
    $plan=@()
    $kept=@()
    foreach ($rel in ($names.Keys | Sort-Object)) {
        $file=Join-Path $root $rel
        $hash=Get-LXDigest $file
        if ($hash -eq '-') {continue}
        $history=$rel -like 'LeonidaExchange.history*'
        if ($history -and !$RemoveHistory) {continue}
        if ($history -and $rel -ne 'LeonidaExchange.history') {
            $reader=[IO.BinaryReader]::new([IO.File]::OpenRead($file))
            try {$valid=([Text.Encoding]::ASCII.GetString($reader.ReadBytes(3)) -eq 'LX6')} finally {$reader.Dispose()}
            if (!$valid) {$kept+=$rel;continue}
        } elseif (!$history -and !$managed["$hash  $rel"] -and
            !($rel -eq 'LeonidaExchange\disable-auto-recovery.txt' -and (Get-Item -LiteralPath $file).Length -eq 0)) {
            $kept+=$rel
            continue
        }
        $plan+=[pscustomobject]@{name=$rel;hash=$hash}
    }
    if ($CheckOnly) {$plan.name;return}
    if ($plan.Count) {
        $id=[guid]::NewGuid().ToString('N')
        $stage=Join-Path $base ("remove-"+$id)
        Assert-LXLocalPath $stage
        [void][IO.Directory]::CreateDirectory($stage)
        @{id=$id;files=$plan} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$stage\plan.json" -Encoding UTF8
        [IO.File]::Move("$stage\plan.json",$removePending)
        try {
            foreach ($entry in $plan) {
                $src=Join-Path $root $entry.name
                $dst=Join-Path $stage $entry.name
                Assert-LXLocalPath $dst
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
                if ((Get-LXDigest $src) -ne $entry.hash) {throw "$($ui.conflict) $src"}
                [IO.File]::Move($src,$dst)
                if ((Get-LXDigest $dst) -ne $entry.hash) {throw "$($ui.restore) $stage"}
            }
            [IO.File]::Move($removePending,"$stage\removed.json")
        } catch {
            $reason=$_.Exception.Message
            Restore-LXRemoval
            throw $reason
        }
        # After commit, only dispose of the verified, explicitly selected files.
        foreach ($entry in $plan) {
            $path=Join-Path $stage $entry.name
            if ((Get-LXDigest $path) -ne $entry.hash) {throw "$($ui.restore) $stage"}
            [IO.File]::Delete($path)
        }
        $dirs=@('LeonidaExchange\lib','LeonidaExchange','scripts\leonida_exchange')
        if ($RemoveHistory) {$dirs+='LeonidaExchange.history.cache'}
        foreach ($rel in $dirs) {
            $dir=Join-Path $root $rel
            Assert-LXLocalPath $dir
            if ([IO.Directory]::Exists($dir) -and ![IO.Directory]::GetFileSystemEntries($dir).Length) {
                [IO.Directory]::Delete($dir,$false)
            }
        }
    }
    $summary="$($ui.removeDone) $($plan.Count)" + [Environment]::NewLine + $root
    if (!$RemoveHistory) {$summary+=[Environment]::NewLine+$ui.historyKept}
    if ($kept.Count) {$summary+=[Environment]::NewLine+$ui.kept+[Environment]::NewLine+($kept -join [Environment]::NewLine)}
    Write-Host $summary
    if ($interactive) {
        $icon=if ($kept.Count) {'Warning'} else {'Information'}
        [void][Windows.Forms.MessageBox]::Show($summary,(if ($ui.code -eq 'zh_CN') {'雷奥尼达交易所'} else {'Leonida Exchange'}),'OK',$icon)
    }
}
