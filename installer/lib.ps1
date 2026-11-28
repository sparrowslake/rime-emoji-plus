# rime-emoji-plus installer library.
# 本文件由 install.ps1 / uninstall.ps1 dot-source；tests 也直接 dot-source 以测试纯函数。

$script:RimeEmojiPlusRepo = Split-Path -Parent $PSScriptRoot

function New-SchemaContent {
    param(
        [Parameter(Mandatory)][string]$TemplatePath,
        [string[]]$Modules
    )
    if (-not (Test-Path -LiteralPath $TemplatePath)) {
        throw "找不到 schema 模板：$TemplatePath"
    }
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
        $out.Add($line)
    }
    if ($open) { throw "模块块未闭合：$open" }
    return (($out -join "`n") + "`n")
}
