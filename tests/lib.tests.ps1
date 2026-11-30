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

    Assert-Equal "patch:`n  schema_list/+:`n    - {schema: luna_pinyin_emoji}`n" (Update-SchemaListText -Text '' -SchemaId 'luna_pinyin_emoji') '空文件生成最小追加 patch（schema_list/+）'

    $noList = "patch:`n  `"menu/page_size`": 6`n"
    $expectNoList = "patch:`n  schema_list/+:`n    - {schema: luna_pinyin_emoji}`n  `"menu/page_size`": 6`n"
    Assert-Equal $expectNoList (Update-SchemaListText -Text $noList -SchemaId 'luna_pinyin_emoji') 'patch 下无 schema_list 时新建 schema_list/+'
    Assert-Equal $noList (Update-SchemaListText -Text $expectNoList -SchemaId 'luna_pinyin_emoji' -Remove) '删除 schema_list/+ 中唯一条目后还原原文'

    $sameIndent = "patch:`n  schema_list:`n  - {schema: luna_pinyin}`n"
    $expectSame = "patch:`n  schema_list:`n  - {schema: luna_pinyin}`n  - {schema: luna_pinyin_emoji}`n"
    Assert-Equal $expectSame (Update-SchemaListText -Text $sameIndent -SchemaId 'luna_pinyin_emoji') '同级序列缩进样式：追加'
    Assert-Equal $sameIndent (Update-SchemaListText -Text $expectSame -SchemaId 'luna_pinyin_emoji' -Remove) '同级序列缩进样式：删除还原'

    $patchFour = "patch:`n    `"menu/page_size`": 6`n"
    $expectFour = "patch:`n    schema_list/+:`n      - {schema: luna_pinyin_emoji}`n    `"menu/page_size`": 6`n"
    Assert-Equal $expectFour (Update-SchemaListText -Text $patchFour -SchemaId 'luna_pinyin_emoji') 'patch 子项 4 空格缩进：新建 schema_list/+ 使用同级缩进'

    $noPatch = "# 注释`n"
    $expectNoPatch = "# 注释`n`npatch:`n  schema_list/+:`n    - {schema: luna_pinyin_emoji}`n"
    Assert-Equal $expectNoPatch (Update-SchemaListText -Text $noPatch -SchemaId 'luna_pinyin_emoji') '无 patch 时追加 schema_list/+'

    $existingPlus = "patch:`n  schema_list/+:`n    - {schema: other}`n"
    $expectPlus = "patch:`n  schema_list/+:`n    - {schema: other}`n    - {schema: luna_pinyin_emoji}`n"
    Assert-Equal $expectPlus (Update-SchemaListText -Text $existingPlus -SchemaId 'luna_pinyin_emoji') '已有 schema_list/+ 时追加到末尾'
    Assert-Equal $existingPlus (Update-SchemaListText -Text $expectPlus -SchemaId 'luna_pinyin_emoji' -Remove) '已有 schema_list/+ 删除时保留其他条目'

    Assert-Throws { Update-SchemaListText -Text "patch:`n  schema_list: []`n" -SchemaId 'x' } 'schema_list 为流式写法时报错'
    Assert-Throws { Update-SchemaListText -Text "patch:`n  schema_list/+: []`n" -SchemaId 'x' } 'schema_list/+ 为流式写法时报错'

    Write-Host '== Test-EmptyPatchSkeleton =='
    Assert-True (Test-EmptyPatchSkeleton -Text "patch:`n  schema_list:`n") '只剩骨架判定为真'
    Assert-True (Test-EmptyPatchSkeleton -Text "patch:`n  schema_list/+:`n") '只剩 schema_list/+ 骨架判定为真'
    Assert-True (Test-EmptyPatchSkeleton -Text "patch:`n") '只剩 patch 骨架判定为真'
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

    Write-Host '== 多方案探测与模板生成 =='
    $scanDir = Join-Path $tmpRoot 'scan'
    New-Item -ItemType Directory -Path $scanDir -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $scanDir 'double_pinyin_flypy.schema.yaml'), "schema:`n  schema_id: double_pinyin_flypy`n  name: 小鹤双拼`n", (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText((Join-Path $scanDir 'luna_pinyin_simp.schema.yaml'), "schema:`n  schema_id: luna_pinyin_simp`n  name: 朙月拼音·简化字`n", (New-Object System.Text.UTF8Encoding($false)))
    $avail = @(Get-AvailableBaseSchemas -RimeUserDir $scanDir)
    Assert-True ((@($avail | ForEach-Object { $_.BaseId })) -contains 'luna_pinyin_simp') '探测到内置简化字方案'
    $flypy = @($avail | Where-Object { $_.BaseId -eq 'double_pinyin_flypy' })
    Assert-Equal 1 $flypy.Count '自动探测到用户目录的双拼方案'
    Assert-Equal 'double_pinyin_flypy_emoji' $flypy[0].TargetId '双拼目标 schema_id'
    Assert-Equal '小鹤双拼·Emoji' $flypy[0].TargetName '双拼目标名称'
    $trad = Resolve-BaseSchemaInfo -BaseSchemaId 'luna_pinyin'
    Assert-Equal 'luna_pinyin_trad_emoji' $trad.TargetId '繁体方案 ID 避开与简化字冲突'
    $emptyWeasel = Join-Path $tmpRoot 'empty-weasel'
    New-Item -ItemType Directory -Path (Join-Path $emptyWeasel 'data') -Force | Out-Null
    Assert-Throws { Resolve-BaseSchemaInfo -BaseSchemaId 'terra_pinyin' -WeaselDir $emptyWeasel -RimeUserDir $scanDir -RequireExists } '显式校验时缺失内置方案必须报错'
    $foundSimp = Resolve-BaseSchemaInfo -BaseSchemaId 'luna_pinyin_simp' -WeaselDir $emptyWeasel -RimeUserDir $scanDir -RequireExists
    Assert-Equal 'luna_pinyin_emoji' $foundSimp.TargetId '显式校验时存在于用户目录的内置方案通过'
    $flypyText = New-SchemaContent -TemplatePath (Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml') `
        -Modules @('emoji') -BaseSchemaId 'double_pinyin_flypy' -TargetSchemaId 'double_pinyin_flypy_emoji' -TargetSchemaName '小鹤双拼·Emoji'
    Assert-True ($flypyText -match '(?m)^__include: double_pinyin_flypy\.schema:/$') '模板替换 __include'
    Assert-True ($flypyText -match '(?m)^  schema_id: double_pinyin_flypy_emoji$') '模板替换 schema_id'
    Assert-True ($flypyText -match '(?m)^  name: 小鹤双拼·Emoji$') '模板替换 name'

    Write-Host '== 默认模块选择 =='
    Assert-Equal 3 $script:DefaultModules.Count '默认选 3 个模块'
    foreach ($m in @('emoji', 'english', 'symbols')) {
        Assert-True ($script:DefaultModules -contains $m) "默认包含 $m"
    }
    Assert-True (-not ($script:DefaultModules -contains 'page_size')) 'page_size 默认不安装'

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

    $backupDir2 = New-BackupDir -RimeUserDir $userDir
    [System.IO.File]::WriteAllText((Join-Path $userDir 'lua/emoji_rank.lua'), 'NEW-INSTALLED', (New-Object System.Text.UTF8Encoding($false)))
    Backup-RimeFiles -RimeUserDir $userDir -RelativePaths @('lua/emoji_rank.lua') -BackupDir $backupDir2
    Assert-Equal $backupDir (Restore-FromBackup -RimeUserDir $userDir -RelativePath 'lua/emoji_rank.lua') '恢复优先命中最早备份'
    Assert-Equal 'OLD' (Read-TextFileUtf8 -Path (Join-Path $userDir 'lua/emoji_rank.lua')) '恢复后内容为最早的原始备份内容'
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
        Assert-True (Test-Path (Join-Path $weasel 'rime.dll')) "Find-WeaselDir 返回可用目录：$weasel"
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

Write-Host '== 部署日志扫描 =='
$dl = Join-Path $env:TEMP ('rep-deploy-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $dl | Out-Null
try {
    $logPath = Join-Path $dl 'rime.weasel.test.INFO.log'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($logPath, "ERROR legacy failure`nI20261128 11:00:00.000000 1 engine.cc:1] ok`n", $utf8)
    $all = @(Get-DeployErrors -LogDir $dl -Since (Get-Date).AddMinutes(-1))
    Assert-Equal 1 $all.Count '无偏移时旧 ERROR 行可见（兼容行为）'
    $offsets = @{}
    $offsets[$logPath] = [long](Get-Item -LiteralPath $logPath).Length
    $none = @(Get-DeployErrors -LogDir $dl -Since (Get-Date).AddMinutes(-1) -Offsets $offsets)
    Assert-Equal 0 $none.Count '有偏移时不扫描历史内容'
    [System.IO.File]::AppendAllText($logPath, "E20261128 11:16:13.526852 15352 engine.cc:400] boom`nI20261128 11:16:14.000000 15352 engine.cc:401] fine`n", $utf8)
    $fresh = @(Get-DeployErrors -LogDir $dl -Since (Get-Date).AddMinutes(-1) -Offsets $offsets)
    Assert-Equal 1 $fresh.Count 'glog E 行被识别为部署错误'
    Assert-True ($fresh[0] -match 'boom') '错误内容含具体消息'
} finally { Remove-Item -LiteralPath $dl -Recurse -Force }

Write-Host '== 重启判定 =='
$t0 = Get-Date
$old = [pscustomobject]@{ Id = 100; StartTime = $t0.AddMinutes(-5) }
$new = [pscustomobject]@{ Id = 200; StartTime = $t0 }
Assert-True (Test-WeaselRestarted -BeforeIds @(100) -Processes @($new) -Since $t0) '新 PID 视为已重启'
Assert-True (-not (Test-WeaselRestarted -BeforeIds @(100) -Processes @($old) -Since $t0)) '旧 PID 旧启动时间视为未重启'
Assert-True (-not (Test-WeaselRestarted -BeforeIds @(100) -Processes @() -Since $t0)) '无进程视为未重启'
Assert-True (Test-WeaselRestarted -BeforeIds @(100) -Processes @([pscustomobject]@{ Id = 100; StartTime = $t0.AddSeconds(1) }) -Since $t0) 'PID 复用但启动时间更新视为已重启'

Write-Host '== patch 流式写法防护 =='
Assert-Throws { Update-SchemaListText -Text "patch: {}`n" -SchemaId 'luna_pinyin_emoji' } 'patch: {} 必须报错'

Write-Host '== Complete-Tests 空检查防护 =='
$ct = Join-Path $env:TEMP ('rep-ct-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $ct | Out-Null
try {
    $commonPath = Join-Path $repo 'tests/_common.ps1'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $probe0 = Join-Path $ct 'probe0.ps1'
    [System.IO.File]::WriteAllText($probe0, (". '" + $commonPath + "'`nComplete-Tests 'probe-zero'`n"), $utf8)
    $out0 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $probe0 2>&1 | Out-String)
    Assert-Equal 1 $LASTEXITCODE '0 项检查时退出码 1'
    Assert-True ($out0 -match 'probe-zero') '0 项检查时有提示'
    $probe1 = Join-Path $ct 'probe1.ps1'
    [System.IO.File]::WriteAllText($probe1, (". '" + $commonPath + "'`nAssert-True `$true 'x'`nComplete-Tests 'probe-one'`n"), $utf8)
    $null = (& powershell -NoProfile -ExecutionPolicy Bypass -File $probe1 2>&1 | Out-String)
    Assert-Equal 0 $LASTEXITCODE '有检查且通过时退出码 0'
    $probe2 = Join-Path $ct 'probe2.ps1'
    $p2 = ". '" + $commonPath + "'`nAssert-Throws { This-Cmd-Does-Not-Exist-12345 } 'missing-cmd-probe'`nComplete-Tests 'probe-cmd'`n"
    [System.IO.File]::WriteAllText($probe2, $p2, $utf8)
    $out2 = & {
        # 5.1 下子进程 stderr 经 2>&1 会变成 NativeCommandError，被全局 Stop 当成终止错误；
        # 只对这条捕获语句局部放宽，不改动 _common.ps1 的立即失败设置
        $ErrorActionPreference = 'Continue'
        & powershell -NoProfile -ExecutionPolicy Bypass -File $probe2 2>&1 | Out-String
    }
    Assert-Equal 1 $LASTEXITCODE '断言块内命令不存在时退出码 1'
    Assert-True (-not ($out2 -match 'ok   missing-cmd-probe')) '命令不存在不得记为通过'
} finally { Remove-Item -LiteralPath $ct -Recurse -Force }

Complete-Tests 'lib'
