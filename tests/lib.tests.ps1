. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$tmpRoot = Join-Path $env:TEMP ("rep-lib-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    Write-Host '== Write-TextFileNoBom =='
    $p = Join-Path $tmpRoot 'a/b/c.txt'
    Write-TextFileNoBom -Path $p -Text "中文内容`n"
    Assert-True (Test-Path -LiteralPath $p) '自动创建父目录'
    Assert-NoBom -Path $p -Message '写入无 BOM'
    Assert-Equal "中文内容`n" (Read-TextFileUtf8 -Path $p) '内容往返一致'

    Write-Host '== Update-SchemaListText =='
    $crlf = "customization:`r`n  generator: Weasel`r`npatch:`r`n  `"menu/page_size`": 6`r`n  schema_list:`r`n    - {schema: luna_pinyin_simp}`r`n    - {schema: luna_pinyin}`r`n"
    $added = Update-SchemaListText -Text $crlf -SchemaId 'luna_pinyin_emoji'
    Assert-Equal ($crlf + "    - {schema: luna_pinyin_emoji}`r`n") $added '在末尾追加条目并保留 CRLF'
    Assert-Equal $added (Update-SchemaListText -Text $added -SchemaId 'luna_pinyin_emoji') '重复添加保持幂等'
    Assert-Equal $crlf (Update-SchemaListText -Text $added -SchemaId 'luna_pinyin_emoji' -Remove) '删除后与原文逐字节一致'
    Assert-Equal $crlf (Update-SchemaListText -Text $crlf -SchemaId 'luna_pinyin_emoji' -Remove) '删除不存在的条目返回原文'

    Assert-Equal "patch:`n  schema_list:`n    - {schema: luna_pinyin_emoji}`n" (Update-SchemaListText -Text '' -SchemaId 'luna_pinyin_emoji') '空文件生成最小 patch'

    $noList = "patch:`n  `"menu/page_size`": 6`n"
    $expectNoList = "patch:`n  schema_list:`n    - {schema: luna_pinyin_emoji}`n  `"menu/page_size`": 6`n"
    Assert-Equal $expectNoList (Update-SchemaListText -Text $noList -SchemaId 'luna_pinyin_emoji') 'patch 下无 schema_list 时新建'

    $noPatch = "# 注释`n"
    $expectNoPatch = "# 注释`n`npatch:`n  schema_list:`n    - {schema: luna_pinyin_emoji}`n"
    Assert-Equal $expectNoPatch (Update-SchemaListText -Text $noPatch -SchemaId 'luna_pinyin_emoji') '无 patch 时追加'

    Assert-Throws { Update-SchemaListText -Text "patch:`n  schema_list: []`n" -SchemaId 'x' } 'schema_list 为流式写法时报错'

    Write-Host '== Test-EmptyPatchSkeleton =='
    Assert-True (Test-EmptyPatchSkeleton -Text "patch:`n  schema_list:`n") '只剩骨架判定为真'
    Assert-True (-not (Test-EmptyPatchSkeleton -Text "patch:`n  schema_list:`n    - {schema: x}`n")) '还有条目判定为假'

    Write-Host '== 模块清单 =='
    $targets = @(Get-PlannedTargets -Modules @('emoji'))
    Assert-True ($targets -contains 'luna_pinyin_emoji.schema.yaml') '包含生成的 schema'
    Assert-True ($targets -contains 'default.custom.yaml') '包含 default.custom.yaml'
    Assert-True ($targets -contains 'lua/emoji_rank.lua') 'emoji 含 lua'
    Assert-True ($targets -contains 'opencc/emoji.json') 'emoji 含 opencc'
    Assert-True (-not ($targets -contains 'easy_en.dict.yaml')) '未选 english 不含词库'
    $enTargets = @(Get-PlannedTargets -Modules @('english'))
    Assert-True ($enTargets -contains 'lua/english_words.lua') 'english 把词表装到 lua/'
    Assert-Throws { Get-PlannedTargets -Modules @('bogus') } '未知模块报错'

    Write-Host '== 备份与 manifest =='
    $userDir = Join-Path $tmpRoot 'user'
    New-Item -ItemType Directory -Path (Join-Path $userDir 'lua') -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $userDir 'lua/emoji_rank.lua'), 'OLD', (New-Object System.Text.UTF8Encoding($false)))
    $backupDir = New-BackupDir -RimeUserDir $userDir
    Assert-True ($backupDir -match 'backup-\d{8}-\d{6}') '备份目录命名'
    Backup-RimeFiles -RimeUserDir $userDir -RelativePaths @('lua/emoji_rank.lua', 'missing.txt') -BackupDir $backupDir
    Assert-Equal 'OLD' (Read-TextFileUtf8 -Path (Join-Path $backupDir 'lua/emoji_rank.lua')) '备份内容一致'
    Assert-Equal 'lua/emoji_rank.lua' ((Read-TextFileUtf8 -Path (Join-Path $backupDir 'backup-manifest.txt')).Trim()) '备份清单只列存在的文件'

    Write-InstallManifest -RimeUserDir $userDir -Entries ([ordered]@{ 'lua/emoji_rank.lua' = $true; 'easy_en.dict.yaml' = $false })
    $m = Read-InstallManifest -RimeUserDir $userDir
    Assert-Equal $true $m['lua/emoji_rank.lua'] 'manifest 记录已存在'
    Assert-Equal $false $m['easy_en.dict.yaml'] 'manifest 记录不存在'
    Merge-InstallManifest -RimeUserDir $userDir -Entries ([ordered]@{ 'lua/emoji_rank.lua' = $false; 'symbols.dict.yaml' = $false })
    $m2 = Read-InstallManifest -RimeUserDir $userDir
    Assert-Equal $true $m2['lua/emoji_rank.lua'] '合并时保留最早的“已存在”标记'
    Assert-Equal $false $m2['symbols.dict.yaml'] '合并时新增条目'

    Assert-Equal $backupDir (Restore-FromBackup -RimeUserDir $userDir -RelativePath 'lua/emoji_rank.lua') '恢复命中最新备份'
    Assert-Equal 'OLD' (Read-TextFileUtf8 -Path (Join-Path $userDir 'lua/emoji_rank.lua')) '恢复后内容为备份内容'
    Assert-Equal $null (Restore-FromBackup -RimeUserDir $userDir -RelativePath 'nope.txt') '无备份返回 null'

    Write-Host '== 部署日志扫描 =='
    $logDir = Join-Path $tmpRoot 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $old = Join-Path $logDir 'old.log'
    [System.IO.File]::WriteAllText($old, "ERROR old`n")
    (Get-Item $old).LastWriteTime = (Get-Date).AddHours(-1)
    [System.IO.File]::WriteAllText((Join-Path $logDir 'new.log'), "INFO fine`n")
    [System.IO.File]::WriteAllText((Join-Path $logDir 'new_err.log'), "INFO x`nERROR boom`n")
    $errs = @(Get-DeployErrors -LogDir $logDir -Since (Get-Date).AddMinutes(-5))
    Assert-Equal 1 $errs.Count '只收集新日志中的 ERROR'
    Assert-True ($errs[0].Contains('new_err.log')) '错误来自新日志'

    Write-Host '== 目录探测（本机） =='
    $weasel = Find-WeaselDir
    if ($weasel) {
        Assert-True (Test-Path (Join-Path $weasel 'WeaselDeployer.exe')) "Find-WeaselDir 返回可用目录：$weasel"
    } else {
        Write-Host '  skip Find-WeaselDir：本机未安装小狼毫'
    }
    $rimeUser = Find-RimeUserDir
    if ($rimeUser) {
        Assert-True (Test-Path $rimeUser) "Find-RimeUserDir 返回可用目录：$rimeUser"
    } else {
        Write-Host '  skip Find-RimeUserDir：未找到用户目录'
    }
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'lib'
