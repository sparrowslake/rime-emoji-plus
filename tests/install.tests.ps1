. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$tmpRoot = Join-Path $env:TEMP ("rep-install-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    Write-Host '== 预置 default.custom.yaml 的安装 =='
    $userDir = Join-Path $tmpRoot 'user1'
    New-Item -ItemType Directory -Path $userDir | Out-Null
    $original = "customization:`r`n  generator: Weasel`r`npatch:`r`n  `"menu/page_size`": 6`r`n  schema_list:`r`n    - {schema: luna_pinyin_simp}`r`n    - {schema: luna_pinyin}`r`n"
    [System.IO.File]::WriteAllText((Join-Path $userDir 'default.custom.yaml'), $original, (New-Object System.Text.UTF8Encoding($false)))

    $r = Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'english', 'symbols', 'page_size') -RimeUserDir $userDir -SkipDeploy -Quiet

    Assert-True (Test-Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml')) '生成 schema'
    Assert-True (Test-Path (Join-Path $userDir 'lua/emoji_rank.lua')) '复制 emoji_rank'
    Assert-True (Test-Path (Join-Path $userDir 'lua/english_words.lua')) '词表装到 lua/'
    Assert-True (Test-Path (Join-Path $userDir 'easy_en.dict.yaml')) '复制词库'
    Assert-True (Test-Path (Join-Path $userDir 'opencc/emoji_word.txt')) '复制 opencc'
    Assert-True (Test-Path (Join-Path $userDir 'symbols.dict.yaml')) '复制符号字典'
    Assert-True ($null -ne $r.BackupDir) '有旧文件时创建备份目录'
    Assert-True (Test-Path (Join-Path $r.BackupDir 'default.custom.yaml')) '备份 default.custom.yaml'

    $schema = Read-TextFileUtf8 -Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml')
    Assert-True (-not ($schema -match 'module:')) 'schema 无模块标记'
    Assert-NoBom -Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml') -Message 'schema 无 BOM'

    $expectedDefault = $original + "    - {schema: luna_pinyin_emoji}`r`n"
    Assert-Equal $expectedDefault (Read-TextFileUtf8 -Path (Join-Path $userDir 'default.custom.yaml')) 'schema_list 追加且保留 CRLF'

    $manifest = Read-InstallManifest -RimeUserDir $userDir
    Assert-Equal $true $manifest['default.custom.yaml'] 'manifest 标记 default.custom.yaml 原本存在'
    Assert-Equal $false $manifest['lua/emoji_rank.lua'] 'manifest 标记新文件'
    Assert-True ($manifest.Contains('easy_en.dict.yaml')) 'manifest 记录词库'

    Write-Host '== 幂等：重复安装 =='
    $schemaBefore = Read-TextFileUtf8 -Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml')
    $defaultBefore = Read-TextFileUtf8 -Path (Join-Path $userDir 'default.custom.yaml')
    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'english', 'symbols', 'page_size') -RimeUserDir $userDir -SkipDeploy -Quiet | Out-Null
    Assert-Equal $schemaBefore (Read-TextFileUtf8 -Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml')) '重复安装 schema 不变'
    Assert-Equal $defaultBefore (Read-TextFileUtf8 -Path (Join-Path $userDir 'default.custom.yaml')) '重复安装不重复追加条目'
    $manifest2 = Read-InstallManifest -RimeUserDir $userDir
    Assert-Equal $false $manifest2['lua/emoji_rank.lua'] '重复安装不覆盖最早的“原本不存在”标记'

    Write-Host '== 缩减模块 =='
    Invoke-RimeEmojiPlusInstall -Modules @('emoji') -RimeUserDir $userDir -SkipDeploy -Quiet | Out-Null
    $schema2 = Read-TextFileUtf8 -Path (Join-Path $userDir 'luna_pinyin_emoji.schema.yaml')
    Assert-True (-not ($schema2 -match 'en_rank')) '取消 english 后 schema 不再含 en_rank'
    Assert-True ($schema2 -match 'emoji_rank') 'emoji 仍在'
    $manifest3 = Read-InstallManifest -RimeUserDir $userDir
    Assert-True ($manifest3.Contains('easy_en.dict.yaml')) 'manifest 保留历史文件记录（交给卸载清理）'

    Write-Host '== 空目录安装 =='
    $userDir2 = Join-Path $tmpRoot 'user2'
    New-Item -ItemType Directory -Path $userDir2 | Out-Null
    $r2 = Invoke-RimeEmojiPlusInstall -Modules @('emoji') -RimeUserDir $userDir2 -SkipDeploy -Quiet
    Assert-Equal $null $r2.BackupDir '全新目录不创建备份'
    Assert-Equal "patch:`n  schema_list/+:`n    - {schema: luna_pinyin_emoji}`n" (Read-TextFileUtf8 -Path (Join-Path $userDir2 'default.custom.yaml')) '新建最小 default.custom.yaml（schema_list/+）'

    Write-Host '== 多输入模式安装 =='
    $multiDir = Join-Path $tmpRoot 'user-multi'
    New-Item -ItemType Directory -Path $multiDir | Out-Null
    $rm = Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'symbols') -BaseSchemas @('luna_pinyin_simp', 'terra_pinyin') -RimeUserDir $multiDir -SkipDeploy -Quiet
    Assert-Equal 2 $rm.SchemaIds.Count '生成 2 个方案'
    Assert-True (Test-Path (Join-Path $multiDir 'luna_pinyin_emoji.schema.yaml')) '生成简化字增强方案'
    Assert-True (Test-Path (Join-Path $multiDir 'terra_pinyin_emoji.schema.yaml')) '生成地球拼音增强方案'
    $multiDef = Read-TextFileUtf8 -Path (Join-Path $multiDir 'default.custom.yaml')
    Assert-True ($multiDef.Contains('luna_pinyin_emoji') -and $multiDef.Contains('terra_pinyin_emoji')) 'default.custom.yaml 同时注册两个方案'

    Write-Host '== 参数校验 =='
    Assert-Throws { Invoke-RimeEmojiPlusInstall -RimeUserDir $userDir2 -SkipDeploy -Quiet } '静默模式缺 -Modules 报错'
    Assert-Throws { Invoke-RimeEmojiPlusInstall -Modules @('bogus') -RimeUserDir $userDir2 -SkipDeploy -Quiet } '未知模块报错'

    Write-Host '== CLI 入口 =='
    $cliDir = Join-Path $tmpRoot 'user3'
    New-Item -ItemType Directory -Path $cliDir | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'installer/install.ps1') -Modules emoji -RimeUserDir $cliDir -SkipDeploy -Quiet
    Assert-Equal 0 $LASTEXITCODE 'install.ps1 退出码 0'
    Assert-True (Test-Path (Join-Path $cliDir 'luna_pinyin_emoji.schema.yaml')) 'CLI 安装完成'

    $cliDir2 = Join-Path $tmpRoot 'user4'
    New-Item -ItemType Directory -Path $cliDir2 | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'installer/install.ps1') -Modules emoji,english -RimeUserDir $cliDir2 -SkipDeploy -Quiet
    Assert-Equal 0 $LASTEXITCODE '逗号分隔 -Modules 退出码 0'
    Assert-True (Test-Path (Join-Path $cliDir2 'easy_en.dict.yaml')) '逗号分隔 -Modules 安装了 english'
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'install'
