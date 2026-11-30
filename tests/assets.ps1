. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot

Write-Host '== 必需文件与大小 =='
$required = @(
    @{ Path = 'LICENSE'; MinBytes = 1000 },
    @{ Path = 'THIRD_PARTY_NOTICES.md'; MinBytes = 500 },
    @{ Path = 'lua/emoji_rank.lua'; MinBytes = 2000 },
    @{ Path = 'lua/en_rank.lua'; MinBytes = 2500 },
    @{ Path = 'data/easy_en.dict.yaml'; MinBytes = 3000000 },
    @{ Path = 'data/english_words.lua'; MinBytes = 1500000 },
    @{ Path = 'data/easy_en.schema.yaml'; MinBytes = 300 },
    @{ Path = 'data/symbols.dict.yaml'; MinBytes = 300 },
    @{ Path = 'data/symbols.schema.yaml'; MinBytes = 300 },
    @{ Path = 'data/opencc/emoji.json'; MinBytes = 200 },
    @{ Path = 'data/opencc/emoji_word.txt'; MinBytes = 100000 },
    @{ Path = 'data/opencc/emoji_category.txt'; MinBytes = 10000 },
    @{ Path = 'data/licenses/rime-emoji.LICENSE'; MinBytes = 5000 },
    @{ Path = 'data/licenses/rime-easy-en.LICENSE'; MinBytes = 5000 }
)
foreach ($f in $required) {
    $p = Join-Path $repo $f.Path
    Assert-True (Test-Path -LiteralPath $p) "存在 $($f.Path)"
    if (Test-Path -LiteralPath $p) {
        $len = (Get-Item -LiteralPath $p).Length
        Assert-True ($len -ge $f.MinBytes) "$($f.Path) 大小 $len ≥ $($f.MinBytes)"
    }
}

Write-Host '== 词库内容 =='
$dictLines = [System.IO.File]::ReadAllLines((Join-Path $repo 'data/easy_en.dict.yaml'), [System.Text.Encoding]::UTF8)
$entries = @($dictLines | Where-Object { $_ -match '^\S+\t\S+\t0$' })
Assert-True ($entries.Count -ge 200000) "easy_en 词条数 $($entries.Count) ≥ 200000"
Assert-True (@($dictLines | Where-Object { $_ -match '^\S+\t\S+\t(?!0$)\S+$' }).Count -eq 0) 'easy_en 所有词条权重均为 0'

$symText = [System.IO.File]::ReadAllText((Join-Path $repo 'data/symbols.dict.yaml'), [System.Text.Encoding]::UTF8)
$symEntries = @($symText -split "`r?`n" | Where-Object { $_ -match '^[^\t#]+\t[a-z]+\t\d+$' })
Assert-Equal 31 $symEntries.Count 'symbols.dict.yaml 恰好 31 个词条'
Assert-True ($symText.Contains("α`talpha`t100")) 'symbols 含 α alpha'
Assert-True ($symText.Contains("℃`tdegc`t100")) 'symbols 含 ℃ degc'
Assert-True ($symText.Contains("≠`tneq`t100")) 'symbols 含 ≠ neq'
Assert-True ($symText.Contains("✓`tcheckmark`t100")) 'symbols 含 ✓ checkmark'
Assert-True ($symText.Contains("✗`txmark`t100")) 'symbols 含 ✗ xmark'

$blob = [System.IO.File]::ReadAllText((Join-Path $repo 'data/english_words.lua'), [System.Text.Encoding]::UTF8)
Assert-True ($blob.StartsWith("return [[`n")) 'english_words.lua 以 return [[ 开头'
Assert-True ($blob.TrimEnd().EndsWith(']]')) 'english_words.lua 以 ]] 结尾'
Assert-True ($blob.Contains("`nhello`n")) 'english_words.lua 含 hello'

Write-Host '== 许可证 =='
foreach ($name in @('rime-emoji', 'rime-easy-en')) {
    $t = [System.IO.File]::ReadAllText((Join-Path $repo "data/licenses/$name.LICENSE"), [System.Text.Encoding]::UTF8)
    Assert-True ($t.Contains('GNU LESSER GENERAL PUBLIC LICENSE')) "$name LICENSE 是 LGPL"
    Assert-True ($t.Contains('Version 3')) "$name LICENSE 为第 3 版"
}

Write-Host '== 编码 =='
Assert-NoBom -Path (Join-Path $repo 'data/symbols.dict.yaml') -Message 'symbols.dict.yaml 无 BOM'
Assert-NoBom -Path (Join-Path $repo 'data/easy_en.schema.yaml') -Message 'easy_en.schema.yaml 无 BOM'
Assert-NoBom -Path (Join-Path $repo 'data/symbols.schema.yaml') -Message 'symbols.schema.yaml 无 BOM'
$ps1Dirs = @('installer', 'tests', 'tools')
$ps1Files = @()
foreach ($d in $ps1Dirs) {
    $dir = Join-Path $repo $d
    if (Test-Path $dir) { $ps1Files += @(Get-ChildItem -Path $dir -Filter '*.ps1' -File) }
}
$rootPack = Join-Path $repo 'pack.ps1'
if (Test-Path $rootPack) { $ps1Files += @(Get-Item $rootPack) }
foreach ($f in $ps1Files) {
    if ($f.Name -eq 'set-bom.ps1') { continue }
    Assert-HasBom -Path $f.FullName -Message "$($f.Name) 带 UTF-8 BOM"
}
$batDir = Join-Path $repo 'installer'
if (Test-Path $batDir) {
    foreach ($f in @(Get-ChildItem -Path $batDir -Filter '*.bat' -File)) {
        Assert-AsciiOnly -Path $f.FullName -Message "$($f.Name) 仅含 ASCII"
    }
}

Complete-Tests 'assets'
