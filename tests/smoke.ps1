. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$template = Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'

function Get-FilterItems {
    param([Parameter(Mandatory)][string]$Text)
    $lines = $Text -split "`n"
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^  filters:\s*$') { $start = $i; break }
    }
    if ($start -lt 0) { throw '找不到 engine/filters' }
    $items = @()
    for ($i = $start + 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^    - (\S+)\s*$') { $items += $Matches[1]; continue }
        break
    }
    return $items
}

function Test-Combo {
    param([string[]]$Modules)
    $label = if ($Modules.Count) { $Modules -join '+' } else { '(none)' }
    $text = New-SchemaContent -TemplatePath $template -Modules $Modules

    Assert-True (-not ($text -match '>>> module:')) "$label : 无起始标记残留"
    Assert-True (-not ($text -match '<<< module:')) "$label : 无结束标记残留"
    Assert-True ($text -match '(?m)^  schema_id: luna_pinyin_emoji$') "$label : schema_id"
    Assert-True ($text -match '(?m)^    - stroke$') "$label : 保留 stroke 依赖"
    Assert-True ($text -match '(?m)^__include: luna_pinyin_simp\.schema:/$') "$label : 继承 simp"
    Assert-True (-not $text.Contains("`r")) "$label : 生成结果 LF 换行"

    $hasEmoji = $Modules -contains 'emoji'
    Assert-Equal $hasEmoji ($text -match 'emoji_suggestion') "$label : emoji_suggestion"
    Assert-Equal $hasEmoji ($text -match 'lua_filter@\*emoji_rank') "$label : emoji_rank"
    $hasEnglish = $Modules -contains 'english'
    Assert-Equal $hasEnglish ($text -match '(?m)^    - easy_en$') "$label : easy_en 依赖"
    Assert-Equal $hasEnglish ($text -match 'lua_filter@\*en_rank') "$label : en_rank"
    Assert-Equal $hasEnglish ($text -match 'table_translator@english') "$label : english 翻译器"
    $hasSymbols = $Modules -contains 'symbols'
    Assert-Equal $hasSymbols ($text -match 'table_translator@symbols') "$label : symbols 翻译器"
    Assert-Equal $hasSymbols ($text -match '(?m)^symbols:$') "$label : symbols 配置块"
    $hasPageSize = $Modules -contains 'page_size'
    Assert-Equal $hasPageSize ($text -match '(?m)^  page_size: 6$') "$label : page_size"

    $filters = @(Get-FilterItems $text)
    Assert-True ($filters.Count -ge 2) "$label : filters 至少 2 项"
    Assert-Equal 'uniquifier' $filters[$filters.Count - 1] "$label : uniquifier 最后"
    $expected = 2
    if ($hasEmoji) { $expected += 2 }
    if ($hasEnglish) { $expected += 1 }
    Assert-Equal $expected $filters.Count "$label : filters 数量"
}

function Test-Structural {
    Write-Host '== 8 种模块组合 =='
    $combos = @()
    foreach ($mask in 0..7) {
        $mods = @()
        if ($mask -band 1) { $mods += 'emoji' }
        if ($mask -band 2) { $mods += 'english' }
        if ($mask -band 4) { $mods += 'symbols' }
        $combos += , $mods
    }
    foreach ($mods in $combos) { Test-Combo -Modules ($mods + @('page_size')) }

    Write-Host '== 边界情况 =='
    Test-Combo -Modules @('page_size')
    Test-Combo -Modules @()
    Assert-Throws { New-SchemaContent -TemplatePath $template -Modules @('emoji', 'nope') } '未知模块名必须报错'

    $bytes = Get-FileBytes -Path $template
    Assert-True (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) '模板无 BOM'
}

Test-Structural
Complete-Tests 'smoke/structural'
