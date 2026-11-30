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

    Write-Host '== 往返：重复安装/升级后卸载，恢复最早的原始文件 =='
    $userDirRe = Join-Path $tmpRoot 'u-reinstall'
    New-Item -ItemType Directory -Path (Join-Path $userDirRe 'lua') -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $userDirRe 'lua/emoji_rank.lua'), 'USER-ORIGINAL', $utf8)
    Invoke-RimeEmojiPlusInstall -Modules @('emoji') -RimeUserDir $userDirRe -SkipDeploy -Quiet | Out-Null
    # 模拟第二次重装/升级：此时用户目录中已是第一次安装后的文件，会再生成一份新的 backup-*
    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'symbols') -RimeUserDir $userDirRe -SkipDeploy -Quiet | Out-Null
    Assert-True (@(Get-ChildItem $userDirRe -Directory -Filter 'backup-*').Count -ge 2) '两次安装产生多个备份目录'
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDirRe -SkipDeploy -Force
    Assert-Equal 'USER-ORIGINAL' (Read-TextFileUtf8 -Path (Join-Path $userDirRe 'lua/emoji_rank.lua')) '重复安装后卸载仍恢复最早的原始文件'

    Write-Host '== 往返：多方案安装后全部清理干净 =='
    $userDirMulti = Join-Path $tmpRoot 'u-multi'
    New-Item -ItemType Directory -Path $userDirMulti | Out-Null
    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'symbols') -BaseSchemas @('luna_pinyin_simp', 'luna_pinyin_fluency', 'terra_pinyin') -RimeUserDir $userDirMulti -SkipDeploy -Quiet | Out-Null
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDirMulti -SkipDeploy -Force
    Assert-True (-not (Test-Path (Join-Path $userDirMulti 'luna_pinyin_emoji.schema.yaml'))) '删除简化字增强方案'
    Assert-True (-not (Test-Path (Join-Path $userDirMulti 'luna_pinyin_fluency_emoji.schema.yaml'))) '删除语句流增强方案'
    Assert-True (-not (Test-Path (Join-Path $userDirMulti 'terra_pinyin_emoji.schema.yaml'))) '删除地球拼音增强方案'
    Assert-Equal 0 @(Get-ChildItem $userDirMulti -Force).Count '多方案目录卸载后完全清空'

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
    $thirdPartySchema = Join-Path $userDir3 'foo_emoji.schema.yaml'
    [System.IO.File]::WriteAllText($thirdPartySchema, "# third party schema`nschema:`n  schema_id: foo_emoji`n", $utf8)
    $d3 = Read-TextFileUtf8 -Path (Join-Path $userDir3 'default.custom.yaml')
    Write-TextFileNoBom -Path (Join-Path $userDir3 'default.custom.yaml') -Text (Update-SchemaListText -Text $d3 -SchemaId 'foo_emoji')
    Remove-Item -LiteralPath (Join-Path $userDir3 'rime-emoji-plus.manifest') -Force
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir3 -SkipDeploy -Force
    Assert-True (-not (Test-Path (Join-Path $userDir3 'luna_pinyin_emoji.schema.yaml'))) '无 manifest 也删除已知文件'
    Assert-True (-not (Test-Path (Join-Path $userDir3 'opencc'))) '无 manifest 也清理 opencc 目录'
    Assert-True (Test-Path -LiteralPath $thirdPartySchema) '无 manifest 不误删第三方 foo_emoji.schema.yaml'
    $newDefault = Read-TextFileUtf8 -Path (Join-Path $userDir3 'default.custom.yaml')
    Assert-True (-not $newDefault.Contains('luna_pinyin_emoji')) '无 manifest 时仍从 schema_list 移除本项目条目'
    Assert-True ($newDefault.Contains('foo_emoji')) '无 manifest 时保留第三方 foo_emoji 条目'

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
    $weaselGuard = "patch:`n  `"style/color_scheme`": dark`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir4 'weasel.custom.yaml'), $weaselGuard, $utf8)
    $evilManifest2 = "# rime-emoji-plus manifest v1`nweasel.custom.yaml`t0`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir4 'rime-emoji-plus.manifest'), $evilManifest2, $utf8)
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir4 -SkipDeploy -Force
    Assert-True (Test-Path -LiteralPath (Join-Path $userDir4 'weasel.custom.yaml')) '清单中受保护文件不得删除'
    Assert-Equal $weaselGuard (Read-TextFileUtf8 -Path (Join-Path $userDir4 'weasel.custom.yaml')) '受保护文件内容不变'

    Write-Host '== 缺失备份时失败退出且保留 manifest =='
    $userDir5 = Join-Path $tmpRoot 'u5'
    New-Item -ItemType Directory -Path (Join-Path $userDir5 'lua') -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $userDir5 'lua/emoji_rank.lua'), 'INSTALLED-CONTENT', $utf8)
    $brokenManifest = "# rime-emoji-plus manifest v1`nlua/emoji_rank.lua`t1`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir5 'rime-emoji-plus.manifest'), $brokenManifest, $utf8)
    Assert-Throws { Invoke-RimeEmojiPlusUninstall -RimeUserDir $userDir5 -SkipDeploy -Force } '缺失备份时报错'
    Assert-Equal 'INSTALLED-CONTENT' (Read-TextFileUtf8 -Path (Join-Path $userDir5 'lua/emoji_rank.lua')) '缺失备份时保留当前文件'
    Assert-True (Test-Path -LiteralPath (Join-Path $userDir5 'rime-emoji-plus.manifest')) '缺失备份时保留 manifest'

    Write-Host '== CLI 入口退出码 =='
    $cliDir = Join-Path $tmpRoot 'cli1'
    New-Item -ItemType Directory -Path $cliDir | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'installer/uninstall.ps1') -RimeUserDir $cliDir -SkipDeploy -Force
    Assert-Equal 0 $LASTEXITCODE 'uninstall.ps1 空目录退出码 0'
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'installer/uninstall.ps1') -RimeUserDir (Join-Path $tmpRoot 'no-such-dir') -SkipDeploy -Force
    Assert-Equal 1 $LASTEXITCODE 'uninstall.ps1 无效目录退出码 1'
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'uninstall'
