. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot

$outDir = Join-Path $env:TEMP ("rep-pack-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'pack.ps1') -Version '1.0.1' -OutDir $outDir
    Assert-Equal 0 $LASTEXITCODE 'pack.ps1 退出码 0'
    $zip = Join-Path $outDir 'rime-emoji-plus-v1.0.1.zip'
    Assert-True (Test-Path -LiteralPath $zip) '生成 zip'

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $names = @($archive.Entries | ForEach-Object { $_.FullName })
        $dictEntry = $archive.GetEntry('rime-emoji-plus/data/easy_en.dict.yaml')
        Assert-True ($null -ne $dictEntry) 'zip 含 easy_en.dict.yaml'
        $dictSrc = (Get-Item -LiteralPath (Join-Path $repo 'data/easy_en.dict.yaml')).Length
        Assert-Equal $dictSrc $dictEntry.Length '词库条目未压缩大小与源文件一致'
    } finally {
        $archive.Dispose()
    }

    $must = @(
        'rime-emoji-plus/README.md',
        'rime-emoji-plus/LICENSE',
        'rime-emoji-plus/THIRD_PARTY_NOTICES.md',
        'rime-emoji-plus/CHANGELOG.md',
        'rime-emoji-plus/installer/install.bat',
        'rime-emoji-plus/installer/install.ps1',
        'rime-emoji-plus/installer/uninstall.bat',
        'rime-emoji-plus/installer/uninstall.ps1',
        'rime-emoji-plus/installer/lib.ps1',
        'rime-emoji-plus/schema/luna_pinyin_emoji.schema.yaml',
        'rime-emoji-plus/lua/emoji_rank.lua',
        'rime-emoji-plus/lua/en_rank.lua',
        'rime-emoji-plus/data/easy_en.dict.yaml',
        'rime-emoji-plus/data/easy_en.schema.yaml',
        'rime-emoji-plus/data/english_words.lua',
        'rime-emoji-plus/data/symbols.dict.yaml',
        'rime-emoji-plus/data/symbols.schema.yaml',
        'rime-emoji-plus/data/opencc/emoji.json',
        'rime-emoji-plus/data/opencc/emoji_word.txt',
        'rime-emoji-plus/data/opencc/emoji_category.txt',
        'rime-emoji-plus/data/licenses/rime-emoji.LICENSE',
        'rime-emoji-plus/data/licenses/rime-easy-en.LICENSE'
    )
    foreach ($m in $must) { Assert-True ($names -contains $m) "zip 含 $m" }

    Assert-Equal 0 @($names | Where-Object { $_ -like 'rime-emoji-plus/tests/*' }).Count 'zip 不含 tests'
    Assert-Equal 0 @($names | Where-Object { $_ -like 'rime-emoji-plus/tools/*' }).Count 'zip 不含 tools'
    Assert-Equal 0 @($names | Where-Object { $_ -like '*/.git*' }).Count 'zip 不含 git 元数据'
    Assert-True ((Get-Item -LiteralPath $zip).Length -gt 1000000) 'zip 大于 1MB（文本词库压缩比高）'

    $outDir2 = Join-Path $outDir 'default-version'
    New-Item -ItemType Directory -Path $outDir2 -Force | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'pack.ps1') -OutDir $outDir2
    Assert-Equal 0 $LASTEXITCODE 'pack.ps1（不带 -Version）退出码 0'
    $templateText = [System.IO.File]::ReadAllText((Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'), [System.Text.Encoding]::UTF8)
    $versionMatch = [regex]::Match($templateText, '(?m)^\s*version:\s*"([^"]+)"')
    Assert-True $versionMatch.Success 'schema 模板含版本号'
    $templateVersion = $versionMatch.Groups[1].Value
    Assert-True (Test-Path -LiteralPath (Join-Path $outDir2 "rime-emoji-plus-v$templateVersion.zip")) "从 schema 模板读取版本号 $templateVersion"
} finally {
    Remove-Item -LiteralPath $outDir -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'pack'
