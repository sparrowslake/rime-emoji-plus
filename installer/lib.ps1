# rime-emoji-plus installer library.
# 本文件由 install.ps1 / uninstall.ps1 dot-source；tests 也直接 dot-source 以测试纯函数。

$script:RimeEmojiPlusRepo = Split-Path -Parent $PSScriptRoot

function New-SchemaContent {
    param(
        [Parameter(Mandatory)][string]$TemplatePath,
        [string[]]$Modules,
        [string]$BaseSchemaId = 'luna_pinyin_simp',
        [string]$TargetSchemaId = 'luna_pinyin_emoji',
        [string]$TargetSchemaName = '朙月拼音·Emoji'
    )
    if (-not (Test-Path -LiteralPath $TemplatePath)) {
        throw "找不到 schema 模板：$TemplatePath"
    }
    if ($BaseSchemaId -notmatch '^[a-z0-9_]+$') { throw "非法的上游方案 ID：$BaseSchemaId" }
    if ($TargetSchemaId -notmatch '^[a-z0-9_]+$') { throw "非法的目标方案 ID：$TargetSchemaId" }

    $known = @('emoji', 'english', 'symbols', 'page_size')
    $keep = @{}
    foreach ($m in @($Modules)) {
        if (-not $m) { continue }
        if ($known -notcontains $m) { throw "未知模块：$m（可用：$($known -join ', ')）" }
        $keep[$m] = $true
    }

    $lines = [System.IO.File]::ReadAllLines($TemplatePath, [System.Text.Encoding]::UTF8)
    $out = New-Object System.Collections.Generic.List[string]
    $open = $null
    $skip = $false
    foreach ($line in $lines) {
        if ($line -match '^\s*#\s*>>>\s*module:\s*([a-z0-9_]+)\s*$') {
            $name = $Matches[1]
            if ($known -notcontains $name) { throw "模板中有未知模块标记：$name" }
            if ($open) { throw "模块标记嵌套：$name 位于 $open 内" }
            $open = $name
            $skip = -not $keep.ContainsKey($name)
            continue
        }
        if ($line -match '^\s*#\s*<<<\s*module:\s*([a-z0-9_]+)\s*$') {
            $name = $Matches[1]
            if (-not $open) { throw "多余的结束标记：$name" }
            if ($open -ne $name) { throw "模块标记不匹配：结束 $name，当前块 $open" }
            $open = $null
            $skip = $false
            continue
        }
        if ($skip) { continue }
        if ($line -match '^__include:\s*luna_pinyin_simp\.schema:/\s*$') {
            $line = "__include: ${BaseSchemaId}.schema:/"
        } elseif ($line -match '^(\s*)schema_id:\s*luna_pinyin_emoji\s*$') {
            $line = "$($Matches[1])schema_id: $TargetSchemaId"
        } elseif ($line -match '^(\s*)name:\s*朙月拼音·Emoji\s*$') {
            $line = "$($Matches[1])name: $TargetSchemaName"
        }
        $out.Add($line)
    }
    if ($open) { throw "模块块未闭合：$open" }

    # 若 __patch: 下没有任何补丁项（例如只选了 page_size 或空模块），移除空 __patch: 键
    for ($i = 0; $i -lt $out.Count; $i++) {
        if ($out[$i] -match '^__patch:\s*$') {
            $hasPatchItem = $false
            for ($j = $i + 1; $j -lt $out.Count; $j++) {
                if ($out[$j].Trim() -eq '') { continue }
                if ($out[$j] -match '^\s+-(\s|$)') { $hasPatchItem = $true }
                break
            }
            if (-not $hasPatchItem) {
                $out.RemoveAt($i)
                if ($i -lt $out.Count -and $out[$i].Trim() -eq '') { $out.RemoveAt($i) }
            }
            break
        }
    }

    return (($out -join "`n") + "`n")
}

function Write-TextFileNoBom {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text
    )
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Read-TextFileUtf8 {
    param([Parameter(Mandatory)][string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Find-WeaselDir {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($key in @('HKCU:\Software\Rime\Weasel', 'HKLM:\SOFTWARE\Rime\Weasel', 'HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel')) {
        $item = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if (-not $item) { continue }
        foreach ($name in @('WeaselRoot', 'InstallDir')) {
            $value = $item.$name
            if ($value) { $candidates.Add([string]$value) }
        }
    }
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $base -or -not (Test-Path $base)) { continue }
        foreach ($scanRoot in @($base, (Join-Path $base 'Rime'))) {
            if (-not (Test-Path -LiteralPath $scanRoot)) { continue }
            Get-ChildItem -Path $scanRoot -Directory -Filter 'weasel-*' -ErrorAction SilentlyContinue |
                Sort-Object Name -Descending |
                ForEach-Object { $candidates.Add($_.FullName) }
        }
    }
    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir 'rime.dll')) { return $dir }
    }
    return $null
}

function Find-RimeUserDir {
    $item = Get-ItemProperty -Path 'HKCU:\Software\Rime\Weasel' -ErrorAction SilentlyContinue
    if ($item -and $item.RimeUserDir) {
        $dir = [string]$item.RimeUserDir
        if ($dir -and (Test-Path $dir)) { return $dir }
    }
    $default = Join-Path $env:APPDATA 'Rime'
    if (Test-Path $default) { return $default }
    return $null
}

$script:ModuleFiles = @{
    emoji = @(
        [pscustomobject]@{ Source = 'lua/emoji_rank.lua'; Target = 'lua/emoji_rank.lua' },
        [pscustomobject]@{ Source = 'data/opencc/emoji.json'; Target = 'opencc/emoji.json' },
        [pscustomobject]@{ Source = 'data/opencc/emoji_word.txt'; Target = 'opencc/emoji_word.txt' },
        [pscustomobject]@{ Source = 'data/opencc/emoji_category.txt'; Target = 'opencc/emoji_category.txt' }
    )
    english = @(
        [pscustomobject]@{ Source = 'lua/en_rank.lua'; Target = 'lua/en_rank.lua' },
        [pscustomobject]@{ Source = 'data/english_words.lua'; Target = 'lua/english_words.lua' },
        [pscustomobject]@{ Source = 'data/easy_en.dict.yaml'; Target = 'easy_en.dict.yaml' },
        [pscustomobject]@{ Source = 'data/easy_en.schema.yaml'; Target = 'easy_en.schema.yaml' }
    )
    symbols = @(
        [pscustomobject]@{ Source = 'data/symbols.dict.yaml'; Target = 'symbols.dict.yaml' },
        [pscustomobject]@{ Source = 'data/symbols.schema.yaml'; Target = 'symbols.schema.yaml' }
    )
    page_size = @()
}

$script:DefaultModules = @('emoji', 'english', 'symbols')

$script:BuiltinBaseSchemas = @(
    [pscustomobject]@{ BaseId = 'luna_pinyin_simp';    TargetId = 'luna_pinyin_emoji';         DisplayName = '朙月拼音·简化字'; TargetName = '朙月拼音·Emoji';         Recommended = $true  },
    [pscustomobject]@{ BaseId = 'luna_pinyin';         TargetId = 'luna_pinyin_trad_emoji';    DisplayName = '朙月拼音（繁体）'; TargetName = '朙月拼音·繁体·Emoji';    Recommended = $false },
    [pscustomobject]@{ BaseId = 'luna_pinyin_tw';      TargetId = 'luna_pinyin_tw_emoji';      DisplayName = '朙月拼音·臺灣正體'; TargetName = '朙月拼音·臺灣正體·Emoji'; Recommended = $false },
    [pscustomobject]@{ BaseId = 'luna_pinyin_fluency'; TargetId = 'luna_pinyin_fluency_emoji'; DisplayName = '朙月拼音·语句流'; TargetName = '朙月拼音·语句流·Emoji';  Recommended = $false },
    [pscustomobject]@{ BaseId = 'luna_quanpin';        TargetId = 'luna_quanpin_emoji';        DisplayName = '朙月全拼';       TargetName = '朙月全拼·Emoji';         Recommended = $false },
    [pscustomobject]@{ BaseId = 'terra_pinyin';        TargetId = 'terra_pinyin_emoji';        DisplayName = '地球拼音';       TargetName = '地球拼音·Emoji';         Recommended = $false }
)

function Get-SchemaDisplayName {
    param(
        [Parameter(Mandatory)][string]$SchemaPath,
        [Parameter(Mandatory)][string]$Fallback
    )
    if (-not (Test-Path -LiteralPath $SchemaPath)) { return $Fallback }
    $inSchema = $false
    foreach ($line in [System.IO.File]::ReadAllLines($SchemaPath, [System.Text.Encoding]::UTF8)) {
        if ($line -match '^schema:\s*$') { $inSchema = $true; continue }
        if ($inSchema) {
            if ($line -match '^\S') { break }
            if ($line -match '^\s+name:\s*(.+?)\s*$') {
                $val = $Matches[1].Trim().Trim('"').Trim("'")
                if ($val) { return $val }
            }
        }
    }
    return $Fallback
}

function Get-AvailableBaseSchemas {
    param(
        [string]$WeaselDir,
        [string]$RimeUserDir
    )
    $searchDirs = @()
    if ($WeaselDir) {
        $shared = Join-Path $WeaselDir 'data'
        if (Test-Path -LiteralPath $shared) { $searchDirs += $shared }
    }
    if ($RimeUserDir -and (Test-Path -LiteralPath $RimeUserDir)) {
        $searchDirs += $RimeUserDir
    }

    $result = New-Object System.Collections.Generic.List[object]
    $seen = @{}

    foreach ($b in $script:BuiltinBaseSchemas) {
        $found = ($searchDirs.Count -eq 0)
        foreach ($d in $searchDirs) {
            if (Test-Path -LiteralPath (Join-Path $d "$($b.BaseId).schema.yaml")) { $found = $true; break }
        }
        if ($found) {
            $result.Add($b)
            $seen[$b.BaseId] = $true
        }
    }

    # 自动探测本机已安装的双拼方案（double_pinyin*.schema.yaml）
    foreach ($d in $searchDirs) {
        $files = @(Get-ChildItem -Path $d -Filter 'double_pinyin*.schema.yaml' -File -ErrorAction SilentlyContinue | Sort-Object Name)
        foreach ($f in $files) {
            $baseId = $f.Name -replace '\.schema\.yaml$', ''
            if ($baseId -like '*_emoji' -or $seen.ContainsKey($baseId)) { continue }
            if ($baseId -notmatch '^[a-z0-9_]+$') { continue }
            $disp = Get-SchemaDisplayName -SchemaPath $f.FullName -Fallback $baseId
            $result.Add([pscustomobject]@{
                BaseId      = $baseId
                TargetId    = "${baseId}_emoji"
                DisplayName = $disp
                TargetName  = "${disp}·Emoji"
                Recommended = $false
            })
            $seen[$baseId] = $true
        }
    }

    if ($result.Count -eq 0) {
        $result.Add($script:BuiltinBaseSchemas[0])
    }
    return $result.ToArray()
}

function Resolve-BaseSchemaInfo {
    param(
        [Parameter(Mandatory)][string]$BaseSchemaId,
        [string]$WeaselDir,
        [string]$RimeUserDir,
        [switch]$RequireExists
    )
    if ($BaseSchemaId -notmatch '^[a-z0-9_]+$') { throw "非法的上游方案 ID：$BaseSchemaId" }
    if ($BaseSchemaId -like '*_emoji') { throw "不能以增强方案作为上游方案：$BaseSchemaId" }

    $schemaFile = $null
    foreach ($d in @($RimeUserDir, $(if ($WeaselDir) { Join-Path $WeaselDir 'data' }))) {
        if ($d -and (Test-Path -LiteralPath (Join-Path $d "${BaseSchemaId}.schema.yaml"))) {
            $schemaFile = Join-Path $d "${BaseSchemaId}.schema.yaml"
            break
        }
    }

    foreach ($b in $script:BuiltinBaseSchemas) {
        if ($b.BaseId -eq $BaseSchemaId) {
            if ($RequireExists -and -not $schemaFile) {
                throw "找不到上游方案：${BaseSchemaId}.schema.yaml（该方案未安装，请确认其存在于小狼毫 data 或用户目录）"
            }
            return $b
        }
    }

    if (-not $schemaFile) {
        throw "找不到上游方案：${BaseSchemaId}.schema.yaml（该方案未安装，请确认其存在于小狼毫 data 或用户目录）"
    }
    $disp = Get-SchemaDisplayName -SchemaPath $schemaFile -Fallback $BaseSchemaId
    return [pscustomobject]@{
        BaseId      = $BaseSchemaId
        TargetId    = "${BaseSchemaId}_emoji"
        DisplayName = $disp
        TargetName  = "${disp}·Emoji"
        Recommended = $false
    }
}

function Get-ModuleFileMap {
    param([string[]]$Modules)
    $result = @()
    foreach ($m in @($Modules)) {
        if (-not $m) { continue }
        if (-not $script:ModuleFiles.ContainsKey($m)) { throw "未知模块：$m" }
        $result += $script:ModuleFiles[$m]
    }
    return $result
}

function Get-PlannedTargets {
    param(
        [string[]]$Modules,
        [string[]]$TargetSchemaIds = @('luna_pinyin_emoji')
    )
    $targets = @()
    foreach ($sid in @($TargetSchemaIds)) {
        if ($sid) { $targets += "${sid}.schema.yaml" }
    }
    if ($targets.Count -eq 0) { $targets += 'luna_pinyin_emoji.schema.yaml' }
    $targets += 'default.custom.yaml'
    foreach ($f in (Get-ModuleFileMap -Modules $Modules)) { $targets += $f.Target }
    return ($targets | Select-Object -Unique)
}

function New-BackupDir {
    param([Parameter(Mandatory)][string]$RimeUserDir)
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $baseName = "backup-$stamp"
    $path = Join-Path $RimeUserDir $baseName
    $i = 1
    while (Test-Path -LiteralPath $path) {
        $path = Join-Path $RimeUserDir "$baseName-$i"
        $i++
    }
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    return $path
}

function Backup-RimeFiles {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string[]]$RelativePaths,
        [Parameter(Mandatory)][string]$BackupDir
    )
    $names = @()
    foreach ($rel in $RelativePaths) {
        $src = Join-Path $RimeUserDir $rel
        if (-not (Test-Path -LiteralPath $src)) { continue }
        $dst = Join-Path $BackupDir $rel
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        $names += $rel
    }
    $text = ($names -join "`n")
    if ($names.Count -gt 0) { $text += "`n" }
    Write-TextFileNoBom -Path (Join-Path $BackupDir 'backup-manifest.txt') -Text $text
}

function Write-InstallManifest {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][System.Collections.Specialized.OrderedDictionary]$Entries
    )
    $lines = @('# rime-emoji-plus manifest v1')
    foreach ($key in $Entries.Keys) {
        $flag = if ($Entries[$key]) { '1' } else { '0' }
        $lines += "$key`t$flag"
    }
    Write-TextFileNoBom -Path (Join-Path $RimeUserDir 'rime-emoji-plus.manifest') -Text (($lines -join "`n") + "`n")
}

function Read-InstallManifest {
    param([Parameter(Mandatory)][string]$RimeUserDir)
    $result = [ordered]@{}
    $path = Join-Path $RimeUserDir 'rime-emoji-plus.manifest'
    if (-not (Test-Path -LiteralPath $path)) { return $result }
    foreach ($line in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        $parts = $line -split "`t"
        if ($parts.Count -ne 2) { continue }
        $result[$parts[0]] = ($parts[1] -eq '1')
    }
    return $result
}

function Merge-InstallManifest {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][System.Collections.Specialized.OrderedDictionary]$Entries
    )
    $existing = Read-InstallManifest -RimeUserDir $RimeUserDir
    $merged = [ordered]@{}
    foreach ($k in $existing.Keys) { $merged[$k] = $existing[$k] }
    foreach ($k in $Entries.Keys) {
        if (-not $merged.Contains($k)) { $merged[$k] = $Entries[$k] }
    }
    Write-InstallManifest -RimeUserDir $RimeUserDir -Entries $merged
}

function Restore-FromBackup {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string]$RelativePath
    )
    # 按备份目录名升序查找，优先恢复最早一次安装前的原始文件，
    # 避免重装/升级产生的后续备份覆盖掉用户的最初版本。
    $dirs = @(Get-ChildItem -Path $RimeUserDir -Directory -Filter 'backup-*' -ErrorAction SilentlyContinue |
        Sort-Object Name)
    foreach ($d in $dirs) {
        $src = Join-Path $d.FullName $RelativePath
        if (Test-Path -LiteralPath $src) {
            $dst = Join-Path $RimeUserDir $RelativePath
            $dstDir = Split-Path -Parent $dst
            if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
            Copy-Item -LiteralPath $src -Destination $dst -Force
            return $d.FullName
        }
    }
    return $null
}

function Update-SchemaListText {
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory)][string]$SchemaId,
        [switch]$Remove
    )
    $entry = "- {schema: $SchemaId}"
    $entryPattern = '^\s*-\s*\{\s*schema:\s*' + [regex]::Escape($SchemaId) + '\s*\}\s*$'

    if ($Text.Length -eq 0) {
        if ($Remove) { return '' }
        return "patch:`n  schema_list/+:`n    $entry`n"
    }

    $nl = if ($Text -match "`r`n") { "`r`n" } else { "`n" }
    $trailing = $Text.EndsWith("`n")
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.AddRange([string[]]($Text -split "`r?`n"))
    if ($trailing) { $lines.RemoveAt($lines.Count - 1) }

    $existing = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $entryPattern) { $existing = $i; break }
    }

    if ($Remove) {
        if ($existing -lt 0) { return $Text }
        $lines.RemoveAt($existing)
        # 若删除后 schema_list/+: 块已无任何条目，顺带清理该空键以便干净还原
        for ($j = $existing - 1; $j -ge 0; $j--) {
            if ($lines[$j].Trim() -eq '') { continue }
            if ($lines[$j] -match '^(\s*)(?:schema_list/\+|"schema_list/\+"|''schema_list/\+''):\s*(#.*)?$') {
                $keyIndent = $Matches[1].Length
                $hasItems = $false
                for ($k = $j + 1; $k -lt $lines.Count; $k++) {
                    if ($lines[$k].Trim() -eq '') { continue }
                    if ($lines[$k] -match '^(\s*)-(\s|$)' -and $Matches[1].Length -ge $keyIndent) { $hasItems = $true }
                    break
                }
                if (-not $hasItems) { $lines.RemoveAt($j) }
            }
            break
        }
        $out = ($lines -join $nl)
        if ($trailing) { $out += $nl }
        return $out
    }
    if ($existing -ge 0) { return $Text }

    $patchAt = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^patch:\s*(#.*)?$') { $patchAt = $i; break }
        if ($lines[$i] -match '^patch:\s*\S') {
            throw "patch 不是块写法（$($lines[$i].Trim())），请改为块写法后再运行"
        }
    }
    if ($patchAt -lt 0) {
        $lines.Add('')
        $lines.Add('patch:')
        $lines.Add('  schema_list/+:')
        $lines.Add("    $entry")
    } else {
        $listAt = -1
        $listIndent = $null
        for ($i = $patchAt + 1; $i -lt $lines.Count; $i++) {
            $line = $lines[$i]
            if ($line.Trim() -eq '') { continue }
            if ($line -match '^(\s*)\S' -and $Matches[1].Length -eq 0) { break }
            if ($null -eq $listIndent) { $listIndent = $Matches[1] }
            if ($line -match '^(\s*)(?:schema_list(?:/\+)?|"schema_list/\+"|''schema_list/\+''):\s*(#.*)?$') {
                $listAt = $i
                $listIndent = $Matches[1]
                break
            }
            if ($line -match '^\s*(?:schema_list(?:/\+)?|"schema_list/\+"|''schema_list/\+''):') {
                throw "schema_list 不是块序列写法（$($line.Trim())）"
            }
        }
        if ($null -eq $listIndent) { $listIndent = '  ' }
        if ($listAt -lt 0) {
            $lines.Insert($patchAt + 1, ($listIndent + 'schema_list/+:'))
            $lines.Insert($patchAt + 2, ($listIndent + "  $entry"))
        } else {
            $itemIndent = $null
            $lastItem = $listAt
            for ($i = $listAt + 1; $i -lt $lines.Count; $i++) {
                $line = $lines[$i]
                if ($line.Trim() -eq '') { continue }
                if ($line -match '^(\s*)-(\s|$)') {
                    if ($Matches[1].Length -lt $listIndent.Length) { break }
                    if ($null -eq $itemIndent) { $itemIndent = $Matches[1] }
                    $lastItem = $i
                    continue
                }
                if ($line -match '^(\s*)\S' -and $Matches[1].Length -gt $listIndent.Length) { continue }
                break
            }
            if ($null -eq $itemIndent) { $itemIndent = $listIndent + '  ' }
            $lines.Insert($lastItem + 1, ($itemIndent + $entry))
        }
    }

    $out = ($lines -join $nl)
    if ($trailing) { $out += $nl }
    return $out
}

function Test-EmptyPatchSkeleton {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text)
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line.Trim() -eq '') { continue }
        if ($line -match '^\s*(patch|schema_list(?:/\+)?|"schema_list/\+"|''schema_list/\+''):\s*$') { continue }
        return $false
    }
    return $true
}

function Read-AppendedText {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][long]$Offset
    )
    $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        if ($Offset -gt $fs.Length) { $Offset = 0 }
        [void]$fs.Seek($Offset, [System.IO.SeekOrigin]::Begin)
        $reader = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
        return $reader.ReadToEnd()
    } finally {
        $fs.Dispose()
    }
}

function Get-DeployErrors {
    param(
        [Parameter(Mandatory)][string]$LogDir,
        [Parameter(Mandatory)][datetime]$Since,
        [hashtable]$Offsets
    )
    $errors = @()
    if (-not (Test-Path $LogDir)) { return $errors }
    $logs = @(Get-ChildItem -Path $LogDir -Filter '*.log' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $Since })
    foreach ($log in $logs) {
        $offset = if ($Offsets -and $Offsets.ContainsKey($log.FullName)) { [long]$Offsets[$log.FullName] } else { 0 }
        $text = Read-AppendedText -Path $log.FullName -Offset $offset
        $lineNo = 0
        foreach ($line in ($text -split "`r?`n")) {
            $lineNo++
            if ($line -match '^E\d{8}\s|ERROR') {
                $errors += "$($log.Name):${lineNo}: $($line.Trim())"
            }
        }
    }
    return $errors
}

$script:RimeNativeSource = @'
using System;
using System.Runtime.InteropServices;

namespace RimeEmojiPlus
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RimeTraits
    {
        public int data_size;
        public IntPtr shared_data_dir;
        public IntPtr user_data_dir;
        public IntPtr distribution_name;
        public IntPtr distribution_code_name;
        public IntPtr distribution_version;
        public IntPtr app_name;
        public IntPtr modules;
        public int min_log_level;
        public IntPtr log_dir;
        public IntPtr prebuilt_data_dir;
        public IntPtr staging_dir;
    }

    public static class Native
    {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        public static extern IntPtr LoadLibraryEx(string lpFileName, IntPtr hFile, uint dwFlags);

        [DllImport("rime.dll", CallingConvention = CallingConvention.Cdecl)]
        public static extern void RimeSetup(ref RimeTraits traits);

        [DllImport("rime.dll", CallingConvention = CallingConvention.Cdecl)]
        public static extern void RimeInitialize(ref RimeTraits traits);

        [DllImport("rime.dll", CallingConvention = CallingConvention.Cdecl)]
        public static extern void RimeFinalize();

        [DllImport("rime.dll", CallingConvention = CallingConvention.Cdecl)]
        public static extern int RimeStartMaintenance(int fullCheck);

        [DllImport("rime.dll", CallingConvention = CallingConvention.Cdecl)]
        public static extern void RimeJoinMaintenanceThread();
    }
}
'@

function New-Utf8Pointer {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    $ptr = [System.Runtime.InteropServices.Marshal]::AllocHGlobal($bytes.Length + 1)
    if ($bytes.Length -gt 0) {
        [System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $ptr, $bytes.Length)
    }
    [System.Runtime.InteropServices.Marshal]::WriteByte($ptr, $bytes.Length, 0)
    return $ptr
}

function Invoke-RimeMaintenance {
    param(
        [Parameter(Mandatory)][string]$WeaselDir,
        [Parameter(Mandatory)][string]$RimeUserDir
    )
    $rimeDll = Join-Path $WeaselDir 'rime.dll'
    if (-not (Test-Path -LiteralPath $rimeDll)) { throw "找不到 $rimeDll" }
    $sharedDir = Join-Path $WeaselDir 'data'
    if (-not (Test-Path -LiteralPath $sharedDir)) { throw "找不到小狼毫共享数据目录：$sharedDir" }
    if ($script:RimeMaintenanceUsed) {
        throw '本进程已执行过一次 Rime 维护部署（rime.dll 无法在同一进程内重复初始化），请重新运行安装器或卸载器。'
    }
    if (-not ('RimeEmojiPlus.Native' -as [type])) {
        Add-Type -TypeDefinition $script:RimeNativeSource -ErrorAction Stop
    }
    $handle = [RimeEmojiPlus.Native]::LoadLibraryEx($rimeDll, [IntPtr]::Zero, 0x00000008)
    if ($handle -eq [IntPtr]::Zero) {
        $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
        throw "无法加载 $rimeDll（Win32 错误 $code）"
    }

    $logDir = Join-Path $env:TEMP 'rime-emoji-plus'
    if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $since = (Get-Date).AddSeconds(-2)
    $offsets = @{}
    foreach ($f in @(Get-ChildItem -Path $logDir -Filter '*.log' -ErrorAction SilentlyContinue)) {
        $offsets[$f.FullName] = [long]$f.Length
    }

    $ptrs = New-Object System.Collections.Generic.List[IntPtr]
    $initialized = $false
    $maintenanceStarted = $false
    try {
        foreach ($value in @($sharedDir, $RimeUserDir, 'Weasel', 'rime.weasel', '0.16.3', 'rime.emojiplus.install', $logDir)) {
            $ptrs.Add((New-Utf8Pointer -Text $value))
        }

        $traits = New-Object RimeEmojiPlus.RimeTraits
        $traits.data_size = [System.Runtime.InteropServices.Marshal]::SizeOf([type][RimeEmojiPlus.RimeTraits]) - 4
        $traits.shared_data_dir = $ptrs[0]
        $traits.user_data_dir = $ptrs[1]
        $traits.distribution_name = $ptrs[2]
        $traits.distribution_code_name = $ptrs[3]
        $traits.distribution_version = $ptrs[4]
        $traits.app_name = $ptrs[5]
        $traits.min_log_level = 1
        $traits.log_dir = $ptrs[6]

        [RimeEmojiPlus.Native]::RimeSetup([ref]$traits)
        $script:RimeMaintenanceUsed = $true
        [RimeEmojiPlus.Native]::RimeInitialize([ref]$traits)
        $initialized = $true
        $maintenanceStarted = ([RimeEmojiPlus.Native]::RimeStartMaintenance(1) -ne 0)
        if (-not $maintenanceStarted) { throw 'RimeStartMaintenance 返回失败（维护未能启动）' }
        [RimeEmojiPlus.Native]::RimeJoinMaintenanceThread()
        $maintenanceStarted = $false
    } finally {
        if ($maintenanceStarted) {
            try { [RimeEmojiPlus.Native]::RimeJoinMaintenanceThread() } catch { }
        }
        if ($initialized) {
            try { [RimeEmojiPlus.Native]::RimeFinalize() } catch { }
        }
        foreach ($p in $ptrs) { [System.Runtime.InteropServices.Marshal]::FreeHGlobal($p) }
    }

    # glog 在 RimeFinalize 前不释放日志文件句柄，必须在收尾后再扫描
    $errors = @(Get-DeployErrors -LogDir $logDir -Since $since -Offsets $offsets)
    if ($errors.Count -gt 0) {
        throw ("维护日志出现错误：`n" + (($errors | Select-Object -First 5) -join "`n"))
    }
}

function Test-SchemaInBuildDefault {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string]$SchemaId
    )
    $path = Join-Path $RimeUserDir 'build/default.yaml'
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    $text = Read-TextFileUtf8 -Path $path
    return [bool]($text -match ('(?m)^\s*-\s*schema:\s*' + [regex]::Escape($SchemaId) + '\s*$'))
}

function Assert-SchemaDeployed {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string]$SchemaId
    )
    $problems = @()
    if (-not (Test-Path -LiteralPath (Join-Path $RimeUserDir "build/${SchemaId}.schema.yaml"))) {
        $problems += "缺少 build/${SchemaId}.schema.yaml"
    }
    if (-not (Test-SchemaInBuildDefault -RimeUserDir $RimeUserDir -SchemaId $SchemaId)) {
        $problems += "build/default.yaml 的 schema_list 未包含 $SchemaId"
    }
    if ($problems.Count -gt 0) {
        throw ("部署未生效：`n  " + ($problems -join "`n  ") + "`n可删除用户目录下的 build 文件夹后重新运行安装器。")
    }
}

function Assert-SchemaRemoved {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string]$SchemaId
    )
    $problems = @()
    if (Test-SchemaInBuildDefault -RimeUserDir $RimeUserDir -SchemaId $SchemaId) {
        $problems += "build/default.yaml 的 schema_list 仍包含 $SchemaId"
    }
    $left = @(Get-ChildItem -Path (Join-Path $RimeUserDir 'build') -Filter "${SchemaId}.*" -File -ErrorAction SilentlyContinue)
    if ($left.Count -gt 0) { $problems += "build 目录仍有 ${SchemaId}.* 产物" }
    if ($problems.Count -gt 0) {
        throw ("卸载后方案仍残留在 build 中：`n  " + ($problems -join "`n  ") + "`n可删除用户目录下的 build 文件夹后重新运行卸载器。")
    }
}

function Test-WeaselRestarted {
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][int[]]$BeforeIds,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Processes,
        [Parameter(Mandatory)][datetime]$Since
    )
    foreach ($p in $Processes) {
        if ($BeforeIds -notcontains [int]$p.Id) { return $true }
        $startTime = $null
        try { $startTime = $p.StartTime } catch { continue }
        if ($startTime -gt $Since) { return $true }
    }
    return $false
}

function Stop-WeaselServer {
    param([Parameter(Mandatory)][string]$WeaselDir)
    $before = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue | ForEach-Object { [int]$_.Id })
    if ($before.Count -eq 0) { return }
    # 直接调 exe：经 PowerShell 调用 stop_service.bat 时 %~dp0 展开不可靠，会报“找不到 weaselserver.exe”
    $exe = Join-Path $WeaselDir 'WeaselServer.exe'
    if (Test-Path -LiteralPath $exe) {
        $cmd = 'cd /d "' + $WeaselDir.TrimEnd('\') + '" && WeaselServer.exe /q'
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { cmd.exe /c $cmd 2>&1 | Out-Null } finally { $ErrorActionPreference = $prevEap }
        for ($i = 0; $i -lt 12; $i++) {
            $alive = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue |
                Where-Object { $before -contains [int]$_.Id })
            if ($alive.Count -eq 0) { return }
            Start-Sleep -Milliseconds 250
        }
    }
    $alive = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue | Where-Object { $before -contains [int]$_.Id })
    if ($alive.Count -gt 0) {
        $alive | Stop-Process -Force -ErrorAction SilentlyContinue
        for ($i = 0; $i -lt 12; $i++) {
            $still = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue |
                Where-Object { $before -contains [int]$_.Id })
            if ($still.Count -eq 0) { return }
            Start-Sleep -Milliseconds 250
        }
        throw '无法停止 WeaselServer，为避免文件被占用，部署中止'
    }
}

function Start-WeaselServer {
    param([Parameter(Mandatory)][string]$WeaselDir)
    $before = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue | ForEach-Object { [int]$_.Id })
    $since = Get-Date
    $exe = Join-Path $WeaselDir 'WeaselServer.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw "找不到 $exe" }
    Start-Process -FilePath $exe -WorkingDirectory $WeaselDir -WindowStyle Hidden | Out-Null
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        $procs = @(Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue)
        if (Test-WeaselRestarted -BeforeIds $before -Processes $procs -Since $since) { return }
    }
    throw 'WeaselServer.exe 未能在 5 秒内启动'
}

function Invoke-RimeDeploy {
    param(
        [Parameter(Mandatory)][string]$WeaselDir,
        [Parameter(Mandatory)][string]$RimeUserDir,
        [string]$SchemaId,
        [string[]]$SchemaIds,
        [switch]$ExpectAbsent,
        [switch]$Quiet
    )
    $ids = @()
    if ($SchemaIds) { $ids += $SchemaIds }
    if ($SchemaId) { $ids += $SchemaId }
    $ids = @($ids | Where-Object { $_ } | Select-Object -Unique)
    if ($ids.Count -eq 0) { $ids = @('luna_pinyin_emoji') }

    if (-not $Quiet) { Write-Host '正在停止小狼毫服务……' }
    Stop-WeaselServer -WeaselDir $WeaselDir
    try {
        if (-not $Quiet) { Write-Host '正在重建方案（rime.dll 维护模式）……' }
        Invoke-RimeMaintenance -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir
        foreach ($sid in $ids) {
            if ($ExpectAbsent) {
                Assert-SchemaRemoved -RimeUserDir $RimeUserDir -SchemaId $sid
            } else {
                Assert-SchemaDeployed -RimeUserDir $RimeUserDir -SchemaId $sid
            }
        }
    } finally {
        if (-not $Quiet) { Write-Host '正在启动小狼毫服务……' }
        Start-WeaselServer -WeaselDir $WeaselDir
    }
}

function Read-BaseSchemaSelection {
    param([Parameter(Mandatory)][object[]]$AvailableSchemas)
    while ($true) {
        Write-Host ''
        Write-Host '请选择要增强的输入方案（逗号分隔，可多选，直接回车 = 1）：'
        for ($i = 0; $i -lt $AvailableSchemas.Count; $i++) {
            $s = $AvailableSchemas[$i]
            $tag = if ($s.Recommended) { '，推荐' } else { '' }
            Write-Host "  $($i + 1)) $($s.DisplayName)（生成「$($s.TargetName)」$tag）"
        }
        $raw = Read-Host '选择'
        if ([string]::IsNullOrWhiteSpace($raw)) { return @($AvailableSchemas[0]) }
        $selected = @()
        $bad = $false
        foreach ($token in ($raw -split '[,，\s]+')) {
            if ($token -eq '') { continue }
            $idx = 0
            if ([int]::TryParse($token, [ref]$idx) -and $idx -ge 1 -and $idx -le $AvailableSchemas.Count) {
                $selected += $AvailableSchemas[$idx - 1]
            } else {
                $bad = $true
            }
        }
        if (-not $bad -and $selected.Count -gt 0) {
            $dedup = @()
            $seen = @{}
            foreach ($s in $selected) {
                if (-not $seen.ContainsKey($s.BaseId)) {
                    $dedup += $s
                    $seen[$s.BaseId] = $true
                }
            }
            return @($dedup)
        }
        Write-Host "输入无效，请输入 1-$($AvailableSchemas.Count) 之间的数字，用逗号分隔。" -ForegroundColor Yellow
    }
}

function Read-ModuleSelection {
    while ($true) {
        Write-Host ''
        Write-Host '请选择要安装的功能（逗号分隔，直接回车 = 安装 1-3）：'
        Write-Host '  1) emoji 候选（推荐）'
        Write-Host '  2) 英文单词混输（推荐）'
        Write-Host '  3) 符号短语 α/℃/≈/≠/✓（推荐）'
        Write-Host '  4) 每页 6 个候选（可选，不选则沿用你原有的每页候选数）'
        $raw = Read-Host '选择'
        if ([string]::IsNullOrWhiteSpace($raw)) { return @($script:DefaultModules) }
        $map = @{ '1' = 'emoji'; '2' = 'english'; '3' = 'symbols'; '4' = 'page_size' }
        $selected = @()
        $bad = $false
        foreach ($token in ($raw -split '[,，\s]+')) {
            if ($token -eq '') { continue }
            if ($map.ContainsKey($token)) { $selected += $map[$token] }
            else { $bad = $true }
        }
        if (-not $bad -and $selected.Count -gt 0) { return @($selected | Select-Object -Unique) }
        Write-Host '输入无效，请输入 1-4 之间的数字，用逗号分隔。' -ForegroundColor Yellow
    }
}

function Invoke-RimeEmojiPlusInstall {
    param(
        [string[]]$Modules,
        [string[]]$BaseSchemas,
        [string]$RimeUserDir,
        [string]$WeaselDir,
        [switch]$SkipDeploy,
        [switch]$Quiet
    )
    $repo = $script:RimeEmojiPlusRepo

    if (-not $RimeUserDir) { $RimeUserDir = Find-RimeUserDir }
    if (-not $RimeUserDir) {
        throw '找不到 Rime 用户目录（%APPDATA%\Rime）。请先启动一次小狼毫完成初始化，再重新运行安装。'
    }
    if (-not (Test-Path -LiteralPath $RimeUserDir)) {
        New-Item -ItemType Directory -Path $RimeUserDir -Force | Out-Null
    }

    if (-not $WeaselDir) { $WeaselDir = Find-WeaselDir }
    if (-not $SkipDeploy -and -not $WeaselDir -and -not $Quiet) {
        Write-Host '未能自动找到小狼毫安装目录（应包含 rime.dll）。' -ForegroundColor Yellow
        $entered = Read-Host '请输入小狼毫安装目录，例如 "C:\Program Files\Rime\weasel-0.16.3"'
        if ($entered) { $WeaselDir = $entered.Trim().Trim('"') }
    }
    if (-not $SkipDeploy) {
        if (-not $WeaselDir -or -not (Test-Path -LiteralPath (Join-Path $WeaselDir 'rime.dll'))) {
            throw "小狼毫安装目录无效（需包含 rime.dll）：$WeaselDir"
        }
    }

    $selectedSchemas = @()
    if (-not $PSBoundParameters.ContainsKey('BaseSchemas')) {
        if ($Quiet) {
            $selectedSchemas = @(Resolve-BaseSchemaInfo -BaseSchemaId 'luna_pinyin_simp' -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir)
        } else {
            $avail = @(Get-AvailableBaseSchemas -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir)
            $selectedSchemas = @(Read-BaseSchemaSelection -AvailableSchemas $avail)
        }
    } else {
        $baseIds = @($BaseSchemas |
            ForEach-Object { [string]$_ -split '[,，]' } |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ } |
            Select-Object -Unique)
        if ($baseIds.Count -eq 0) { throw '未指定任何上游输入方案' }
        $requireExists = (-not $SkipDeploy) -or ($WeaselDir -and (Test-Path -LiteralPath (Join-Path $WeaselDir 'data')))
        foreach ($bid in $baseIds) {
            $selectedSchemas += (Resolve-BaseSchemaInfo -BaseSchemaId $bid -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir -RequireExists:$requireExists)
        }
    }

    if (-not $PSBoundParameters.ContainsKey('Modules')) {
        if ($Quiet) { throw '静默模式下必须用 -Modules 指定模块' }
        $Modules = @(Read-ModuleSelection)
    }
    $Modules = @($Modules |
        ForEach-Object { [string]$_ -split '[,，]' } |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ } |
        Select-Object -Unique)
    if ($Modules.Count -eq 0) { throw '未选择任何功能模块' }
    foreach ($m in $Modules) {
        if (-not $script:ModuleFiles.ContainsKey($m)) { throw "未知模块：$m" }
    }

    $probe = Join-Path $RimeUserDir '.rime-emoji-plus-write-test'
    [System.IO.File]::WriteAllText($probe, 'ok')
    Remove-Item -LiteralPath $probe -Force
    $drive = (Get-Item -LiteralPath $RimeUserDir).PSDrive
    if ($drive -and $drive.Free -lt 20MB) {
        throw "用户目录所在磁盘剩余空间不足 20 MB（当前 $([math]::Round($drive.Free / 1MB)) MB）"
    }

    $targetSchemaIds = @($selectedSchemas | ForEach-Object { $_.TargetId })
    $targets = @(Get-PlannedTargets -Modules $Modules -TargetSchemaIds $targetSchemaIds)
    $preexisting = [ordered]@{}
    foreach ($t in $targets) { $preexisting[$t] = Test-Path -LiteralPath (Join-Path $RimeUserDir $t) }

    $backupDir = $null
    if (@($targets | Where-Object { $preexisting[$_] }).Count -gt 0) {
        $backupDir = New-BackupDir -RimeUserDir $RimeUserDir
        Backup-RimeFiles -RimeUserDir $RimeUserDir -RelativePaths $targets -BackupDir $backupDir
        if (-not $Quiet) { Write-Host "已备份到：$backupDir" }
    }

    $schemaPaths = @()
    try {
        $templatePath = Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'
        foreach ($s in $selectedSchemas) {
            $schemaText = New-SchemaContent -TemplatePath $templatePath -Modules $Modules `
                -BaseSchemaId $s.BaseId -TargetSchemaId $s.TargetId -TargetSchemaName $s.TargetName
            $schemaPath = Join-Path $RimeUserDir "$($s.TargetId).schema.yaml"
            Write-TextFileNoBom -Path $schemaPath -Text $schemaText
            $schemaPaths += $schemaPath
        }

        foreach ($f in (Get-ModuleFileMap -Modules $Modules)) {
            $src = Join-Path $repo $f.Source
            if (-not (Test-Path -LiteralPath $src)) { throw "仓库缺少文件：$($f.Source)" }
            $dst = Join-Path $RimeUserDir $f.Target
            $dstDir = Split-Path -Parent $dst
            if ($dstDir -and -not (Test-Path -LiteralPath $dstDir)) {
                New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
            }
            Copy-Item -LiteralPath $src -Destination $dst -Force
        }

        Merge-InstallManifest -RimeUserDir $RimeUserDir -Entries $preexisting

        $defaultPath = Join-Path $RimeUserDir 'default.custom.yaml'
        $oldText = if (Test-Path -LiteralPath $defaultPath) { Read-TextFileUtf8 -Path $defaultPath } else { '' }
        $newText = $oldText
        foreach ($sid in $targetSchemaIds) {
            try {
                $newText = Update-SchemaListText -Text $newText -SchemaId $sid
            } catch {
                throw ("无法自动修改 default.custom.yaml：$($_.Exception.Message)`n请手工在 patch/schema_list 下加入：    - {schema: $sid}")
            }
        }
        if ($newText -ne $oldText) { Write-TextFileNoBom -Path $defaultPath -Text $newText }

        if (-not $SkipDeploy) {
            Invoke-RimeDeploy -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir -SchemaIds $targetSchemaIds -Quiet:$Quiet
        }
    } catch {
        if ($backupDir) { $_.Exception.Data['BackupDir'] = $backupDir }
        throw
    }

    if (-not $Quiet) {
        $names = ($selectedSchemas | ForEach-Object { "「$($_.TargetName)」" }) -join '、'
        Write-Host ''
        Write-Host '安装完成。' -ForegroundColor Green
        Write-Host "按 F4 或 Ctrl+` 打开方案选单，选择 $names。"
    }
    return [pscustomobject]@{
        Modules      = $Modules
        BaseSchemas  = @($selectedSchemas | ForEach-Object { $_.BaseId })
        SchemaIds    = $targetSchemaIds
        RimeUserDir  = $RimeUserDir
        SchemaPath   = $schemaPaths[0]
        SchemaPaths  = $schemaPaths
        BackupDir    = $backupDir
        ManifestPath = (Join-Path $RimeUserDir 'rime-emoji-plus.manifest')
    }
}

function Test-SafeRelativePath {
    param([Parameter(Mandatory)][string]$Path)
    if ([System.IO.Path]::IsPathRooted($Path)) { return $false }
    foreach ($part in ($Path -split '[\/]')) {
        if ($part -eq '..') { return $false }
    }
    return $true
}

$script:KnownStaticFiles = @(
    'lua/emoji_rank.lua',
    'lua/en_rank.lua',
    'lua/english_words.lua',
    'easy_en.dict.yaml',
    'easy_en.schema.yaml',
    'symbols.dict.yaml',
    'symbols.schema.yaml',
    'opencc/emoji.json',
    'opencc/emoji_word.txt',
    'opencc/emoji_category.txt'
)

function Test-KnownPackageFile {
    param([Parameter(Mandatory)][string]$RelativePath)
    if ($script:KnownStaticFiles -contains $RelativePath) { return $true }
    if ($RelativePath -match '^[a-z0-9_]+_emoji\.schema\.yaml$') { return $true }
    return $false
}

function Test-OwnedEmojiSchema {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $lines = [System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8)
    $limit = [math]::Min($lines.Count, 12)
    for ($i = 0; $i -lt $limit; $i++) {
        if ($lines[$i] -match '^\s*#\s*rime-emoji-plus\b') { return $true }
    }
    return $false
}

function Invoke-RimeEmojiPlusUninstall {
    param(
        [string]$RimeUserDir,
        [string]$WeaselDir,
        [switch]$SkipDeploy,
        [switch]$Force
    )
    if (-not $RimeUserDir) { $RimeUserDir = Find-RimeUserDir }
    if (-not $RimeUserDir -or -not (Test-Path -LiteralPath $RimeUserDir)) { throw '找不到 Rime 用户目录' }
    if (-not $SkipDeploy -and -not $WeaselDir) { $WeaselDir = Find-WeaselDir }
    if (-not $SkipDeploy -and -not $WeaselDir) { throw '找不到小狼毫安装目录（需包含 rime.dll）' }

    $manifest = Read-InstallManifest -RimeUserDir $RimeUserDir
    $failedRestores = @()
    $removedSchemaIds = New-Object System.Collections.Generic.List[string]

    if ($manifest.Count -eq 0) {
        $present = @($script:KnownStaticFiles | Where-Object { Test-Path -LiteralPath (Join-Path $RimeUserDir $_) })
        $emojiSchemas = @(Get-ChildItem -Path $RimeUserDir -Filter '*_emoji.schema.yaml' -File -ErrorAction SilentlyContinue |
            Where-Object { ($_.Name -match '^[a-z0-9_]+_emoji\.schema\.yaml$') -and (Test-OwnedEmojiSchema -Path $_.FullName) } |
            ForEach-Object { $_.Name })
        $present = @($emojiSchemas + $present | Select-Object -Unique)
        foreach ($sf in $emojiSchemas) { $removedSchemaIds.Add(($sf -replace '\.schema\.yaml$', '')) }

        if ($present.Count -eq 0) {
            Write-Host '没有找到 rime-emoji-plus 的安装记录，也没有本项目文件。'
        } else {
            Write-Host '未找到安装清单，将删除以下本项目文件：'
            foreach ($p in $present) { Write-Host "  $p" }
            if (-not $Force) {
                $answer = Read-Host '确认删除？输入 yes 继续'
                if ($answer -ne 'yes') { Write-Host '已取消。'; return }
            }
            foreach ($p in $present) { Remove-Item -LiteralPath (Join-Path $RimeUserDir $p) -Force }
        }
    } else {
        foreach ($rel in @($manifest.Keys)) {
            if ($rel -eq 'default.custom.yaml') { continue }
            if (-not (Test-SafeRelativePath -Path $rel)) {
                Write-Host "警告：安装清单包含越界路径，已跳过：$rel" -ForegroundColor Yellow
                continue
            }
            if (-not (Test-KnownPackageFile -RelativePath $rel)) {
                Write-Host "警告：安装清单包含未知条目，已跳过：$rel" -ForegroundColor Yellow
                continue
            }
            if ($rel -match '^([a-z0-9_]+_emoji)\.schema\.yaml$') {
                $removedSchemaIds.Add($Matches[1])
            }
            $path = Join-Path $RimeUserDir $rel
            if ($manifest[$rel]) {
                $restored = Restore-FromBackup -RimeUserDir $RimeUserDir -RelativePath $rel
                if ($restored) { Write-Host "已恢复：$rel（来自 $(Split-Path -Leaf $restored)）" }
                else { $failedRestores += $rel; Write-Host "警告：找不到 $rel 的备份。" -ForegroundColor Yellow }
            } elseif (Test-Path -LiteralPath $path) {
                Remove-Item -LiteralPath $path -Force
                Write-Host "已删除：$rel"
            }
        }
    }

    if ($failedRestores.Count -gt 0) {
        $availableBackups = @(Get-ChildItem -Path $RimeUserDir -Directory -Filter 'backup-*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
        $backupHint = if ($availableBackups.Count -gt 0) { $availableBackups -join '、' } else { '无' }
        throw ("卸载未完成：以下文件安装前已存在，但 backup-* 中找不到备份，无法恢复：`n  " + ($failedRestores -join "`n  ") + "`n这些文件未被删除。可用备份目录：$backupHint`n请手工恢复上述文件后再删除 rime-emoji-plus.manifest，或把原文件放入任一 backup-* 目录的对应路径后重新运行卸载。")
    }

    $schemaIdsToClean = @($removedSchemaIds | Select-Object -Unique)
    if ($schemaIdsToClean.Count -eq 0) { $schemaIdsToClean = @('luna_pinyin_emoji') }

    $defaultPath = Join-Path $RimeUserDir 'default.custom.yaml'
    if (Test-Path -LiteralPath $defaultPath) {
        $text = Read-TextFileUtf8 -Path $defaultPath
        $newText = $text
        foreach ($sid in $schemaIdsToClean) {
            $newText = Update-SchemaListText -Text $newText -SchemaId $sid -Remove
        }
        if ($newText -ne $text) { Write-TextFileNoBom -Path $defaultPath -Text $newText }
        if ($manifest.Contains('default.custom.yaml') -and -not $manifest['default.custom.yaml'] -and (Test-EmptyPatchSkeleton -Text $newText)) {
            Remove-Item -LiteralPath $defaultPath -Force
            Write-Host '已删除安装时新建的 default.custom.yaml'
        }
    }

    foreach ($dirName in @('lua', 'opencc')) {
        $dir = Join-Path $RimeUserDir $dirName
        if ((Test-Path -LiteralPath $dir) -and -not (Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $dir -Force
        }
    }
    $buildDir = Join-Path $RimeUserDir 'build'
    if (Test-Path -LiteralPath $buildDir) {
        foreach ($sid in $schemaIdsToClean) {
            Get-ChildItem -Path $buildDir -Filter "${sid}.*" -File -ErrorAction SilentlyContinue | Remove-Item -Force
        }
        Get-ChildItem -Path $buildDir -Filter 'symbols.*' -File -ErrorAction SilentlyContinue | Remove-Item -Force
        Get-ChildItem -Path $buildDir -Filter 'easy_en.*' -File -ErrorAction SilentlyContinue | Remove-Item -Force
    }
    $manifestPath = Join-Path $RimeUserDir 'rime-emoji-plus.manifest'
    if (Test-Path -LiteralPath $manifestPath) { Remove-Item -LiteralPath $manifestPath -Force }

    if (-not $SkipDeploy) {
        Invoke-RimeDeploy -WeaselDir $WeaselDir -RimeUserDir $RimeUserDir -SchemaIds $schemaIdsToClean -ExpectAbsent
    }
    $backupDirs = @(Get-ChildItem -Path $RimeUserDir -Directory -Filter 'backup-*' -ErrorAction SilentlyContinue)
    if ($backupDirs.Count -gt 0) {
        Write-Host '卸载完成。backup-* 目录已保留，确认无误后可手工删除。' -ForegroundColor Green
    } else {
        Write-Host '卸载完成。' -ForegroundColor Green
    }
}
