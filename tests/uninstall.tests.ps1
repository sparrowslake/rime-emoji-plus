. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$tmpRoot = Join-Path $env:TEMP ("rep-uninst-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)

try {
    Write-Host '== 往返：预置文件恢复 =='
    $userDir = Join-Path $tmpRoot 'u1'
    New-Item -ItemType Directory -Path (Join-Path $userDir 'lua') -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $userDir 'lua/emoji_rank.lua'), 'OLD-EMOJI-RANK', $utf8)
    $original = "customization:`r`n  generator: test`r`npatch:`r`n  schema_list:`r`n    - {schema: luna_pinyin_simp}`r`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir 'default.custom.yaml'), $original, $utf8)
    $weaselText = "patch:`r`n  `"style/color_scheme`": dark`r`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir 'weasel.custom.yaml'), $weaselText, $utf8)
    $phraseText = "test`tphrase`t100`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir 'custom_phrase.txt'), $phraseText, $utf8)

    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'english', 'symbols', 'page_size') -RimeUserDir $userDir -SkipDeploy -Quiet | Out-Null
    Assert-True ((Read-TextFileUtf8 -Path (Join-Path $userDir 'lua/emoji_rank.lua')) -ne 'OLD-EMOJI-RANK') '安装覆盖旧文件'
    $manifest = Read-InstallManifest -RimeUserDir $userDir
    Assert-Equal $true $manifest['lua/emoji_rank.lua'] 'manifest：安装前已存在'

    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir -SkipDeploy -Force
    Assert-Equal 'OLD-EMOJI-RANK' (Read-TextFileUtf8 -Path (Join-Path $userDir 'lua/emoji_rank.lua')) '恢复原有 emoji_rank.lua'
    Assert-True (-not (Test-Path (Join-Path $userDir 'lua/en_rank.lua'))) '删除新增 en_rank.lua'
    Assert-True (-not (Test-Path (Join-Path $userDir 'easy_en.dict.yaml'))) '删除词库'
    Assert-True (-not (Test-Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml'))) '删除生成的 schema'
    Assert-True (-not (Test-Path (Join-Path $userDir 'symbols.schema.yaml'))) '删除 symbols 依赖方案'
    Assert-Equal $original (Read-TextFileUtf8 -Path (Join-Path $userDir 'default.custom.yaml')) 'default.custom.yaml 逐字节还原'
    Assert-Equal $weaselText (Read-TextFileUtf8 -Path (Join-Path $userDir 'weasel.custom.yaml')) '未动 weasel.custom.yaml'
    Assert-Equal $phraseText (Read-TextFileUtf8 -Path (Join-Path $userDir 'custom_phrase.txt')) '未动 custom_phrase.txt'
    Assert-True (-not (Test-Path (Join-Path $userDir 'rime-emoji-plus.manifest'))) '删除 manifest'
    Assert-True (@(Get-ChildItem $userDir -Directory -Filter 'backup-*').Count -ge 1) '保留备份目录'

    Write-Host '== 往返：全新目录（自动新建的 default.custom.yaml 应被删除） =='
    $userDir2 = Join-Path $tmpRoot 'u2'
    New-Item -ItemType Directory -Path $userDir2 | Out-Null
    Invoke-RimeEmojiPlusInstall -Modules @('emoji') -RimeUserDir $userDir2 -SkipDeploy -Quiet | Out-Null
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir2 -SkipDeploy -Force
    Assert-True (-not (Test-Path (Join-Path $userDir2 'default.custom.yaml'))) '删除安装时新建的 default.custom.yaml'
    Assert-Equal 0 @(Get-ChildItem $userDir2 -Force).Count '目录清空（含 lua/、opencc/）'

    Write-Host '== 无 manifest 回退 =='
    $userDir3 = Join-Path $tmpRoot 'u3'
    New-Item -ItemType Directory -Path $userDir3 | Out-Null
    Invoke-RimeEmojiPlusInstall -Modules @('emoji') -RimeUserDir $userDir3 -SkipDeploy -Quiet | Out-Null
    Remove-Item -LiteralPath (Join-Path $userDir3 'rime-emoji-plus.manifest') -Force
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir3 -SkipDeploy -Force
    Assert-True (-not (Test-Path (Join-Path $userDir3 'luna_pinyin_emoji.schema.yaml'))) '无 manifest 也删除已知文件'
    Assert-True (-not (Test-Path (Join-Path $userDir3 'opencc'))) '无 manifest 也清理 opencc 目录'
    $newDefault = Read-TextFileUtf8 -Path (Join-Path $userDir3 'default.custom.yaml')
    Assert-True (-not $newDefault.Contains('luna_pinyin_emoji')) '无 manifest 时仍从 schema_list 移除条目'

    Write-Host '== manifest 路径越界防护 =='
    $userDir4 = Join-Path $tmpRoot 'u4'
    New-Item -ItemType Directory -Path $userDir4 | Out-Null
    $escapeTarget = Join-Path $tmpRoot 'escape.txt'
    [System.IO.File]::WriteAllText($escapeTarget, 'KEEP', $utf8)
    $evilManifest = "# rime-emoji-plus manifest v1`n../escape.txt`t0`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir4 'rime-emoji-plus.manifest'), $evilManifest, $utf8)
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir4 -SkipDeploy -Force
    Assert-True (Test-Path -LiteralPath $escapeTarget) '清单越界条目不得删除外部文件'
    Assert-Equal 'KEEP' (Read-TextFileUtf8 -Path $escapeTarget) '外部文件内容不变'
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'uninstall'
