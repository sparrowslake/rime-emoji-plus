. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$template = Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'

function Test-Combo {
    param([string[]]$Modules)
    $label = if ($Modules.Count) { $Modules -join '+' } else { '(none)' }
    $text = New-SchemaContent -TemplatePath $template -Modules $Modules

    Assert-True (-not ($text -match '>>> module:')) "$label : 无起始标记残留"
    Assert-True (-not ($text -match '<<< module:')) "$label : 无结束标记残留"
    Assert-True ($text -match '(?m)^  schema_id: luna_pinyin_emoji$') "$label : schema_id"
    Assert-True ($text -match '(?m)^__include: luna_pinyin_simp\.schema:/$') "$label : 继承 simp"
    Assert-True (-not $text.Contains("`r")) "$label : 生成结果 LF 换行"

    $hasEmoji = $Modules -contains 'emoji'
    Assert-Equal $hasEmoji ($text -match 'emoji_suggestion') "$label : emoji_suggestion"
    Assert-Equal $hasEmoji ($text -match 'lua_filter@\*emoji_rank') "$label : emoji_rank"
    Assert-Equal $hasEmoji ($text -match 'engine/filters/@before 0: simplifier@emoji_suggestion') "$label : emoji filter 注入"
    $hasEnglish = $Modules -contains 'english'
    Assert-Equal $hasEnglish ($text -match '(?m)^\s+- easy_en$') "$label : easy_en 依赖"
    Assert-Equal $hasEnglish ($text -match 'lua_filter@\*en_rank') "$label : en_rank"
    Assert-Equal $hasEnglish ($text -match 'table_translator@english') "$label : english 翻译器"
    $hasSymbols = $Modules -contains 'symbols'
    Assert-Equal $hasSymbols ($text -match 'table_translator@symbols') "$label : symbols 翻译器"
    Assert-Equal $hasSymbols ($text -match '(?m)^symbols:$') "$label : symbols 配置块"
    $hasPageSize = $Modules -contains 'page_size'
    Assert-Equal $hasPageSize ($text -match '(?m)^  page_size: 6$') "$label : page_size"

    $hasAnyPatch = $hasEmoji -or $hasEnglish -or $hasSymbols
    Assert-Equal $hasAnyPatch ($text -match '(?m)^__patch:\s*$') "$label : 按需保留 __patch 块"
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
    foreach ($mods in $combos) { Test-Combo -Modules $mods }
    foreach ($mods in $combos) { Test-Combo -Modules ($mods + @('page_size')) }

    Write-Host '== 边界情况 =='
    Test-Combo -Modules @('page_size')
    Test-Combo -Modules @()
    Assert-Throws { New-SchemaContent -TemplatePath $template -Modules @('emoji', 'nope') } '未知模块名必须报错'

    $bytes = Get-FileBytes -Path $template
    Assert-True (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) '模板无 BOM'
}

function Get-CandidateTexts {
    param($Entry)
    return @($Entry.candidates | ForEach-Object { $_.text })
}

function Test-HasEmojiGlyph {
    param([string]$Text)
    return [regex]::IsMatch($Text, '[\u2600-\u27BF\uD83C-\uDBFF]')
}

function Test-Deploy {
    $weasel = Find-WeaselDir
    if (-not $weasel) { Write-Host '== 沙箱部署：跳过（未找到小狼毫） =='; return }
    $rimeDll = Join-Path $weasel 'rime.dll'
    $shared = Join-Path $weasel 'data'
    if (-not (Test-Path -LiteralPath $rimeDll)) { Write-Host "== 沙箱部署：跳过（缺少 $rimeDll） =="; return }
    $py = Get-Command py -ErrorAction SilentlyContinue
    if (-not $py) { $py = Get-Command python -ErrorAction SilentlyContinue }
    if (-not $py) { throw '部署测试需要 Python 3（py 或 python）' }
    $pyArgs = @()
    if ($py.Name -eq 'py.exe' -or $py.Name -eq 'py') { $pyArgs = @('-3') }

    $cases = @(
        @{ Name = 'all'; Modules = @('emoji', 'english', 'symbols', 'page_size'); English = $true; Emoji = $true; Symbols = $true; PageSize = 6; HeIndex = 5 },
        @{ Name = 'default'; Modules = @('emoji', 'english', 'symbols'); English = $true; Emoji = $true; Symbols = $true; PageSize = 5; HeIndex = 4 },
        @{ Name = 'emoji-only'; Modules = @('emoji', 'page_size'); English = $false; Emoji = $true; Symbols = $false; PageSize = 6; HeIndex = 0 }
    )
    foreach ($case in $cases) {
        Write-Host "== 沙箱部署：$($case.Name) =="
        $tmp = Join-Path $env:TEMP ("rep-deploy-" + $case.Name)
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        New-Item -ItemType Directory -Path $tmp | Out-Null
        Invoke-RimeEmojiPlusInstall -Modules $case.Modules -RimeUserDir $tmp -SkipDeploy -Quiet | Out-Null

        $outJson = Join-Path $tmp 'check.json'
        $pyCli = @('--rime-dll', $rimeDll, '--shared-dir', $shared, '--user-dir', $tmp,
            '--input', 'kafei', '--input', 'hun', '--input', 'hello', '--input', 'he',
            '--input', 'zhegeyaowudeyaodaihenzhongyao', '--out', $outJson)
        if ($case.Symbols) { $pyCli += @('--input', 'alpha', '--input', 'neq', '--input', 'leq', '--input', 'checkmark', '--input', 'xmark') }
        if ($case.Emoji) { $pyCli += @('--emoji-off-input', 'kafei') }
        # 原生程序写 stderr 时，EAP=Stop 会把管道中的 stderr 当成终止错误；仅在此处作用域内降为 Continue。
        $pyExit = & {
            $ErrorActionPreference = 'Continue'
            & $py.Source @pyArgs (Join-Path $repo 'tools/check_schema.py') @pyCli
            return $LASTEXITCODE
        }
        Assert-Equal 0 $pyExit "$($case.Name) : check_schema.py 退出码"

        $r = Get-Content -Raw -Encoding UTF8 $outJson | ConvertFrom-Json
        Assert-True $r.deploy_ok "$($case.Name) : 部署成功"
        Assert-True $r.schema_selected "$($case.Name) : 选中方案"
        Assert-Equal 'luna_pinyin_emoji' $r.current_schema "$($case.Name) : 当前方案"
        Assert-Equal $case.PageSize $r.page_size "$($case.Name) : page_size = $($case.PageSize)"
        Assert-Equal 0 @($r.log_errors).Count "$($case.Name) : 部署日志无 ERROR"
        Assert-True (Test-Path (Join-Path $tmp 'build/luna_pinyin_emoji.schema.yaml')) "$($case.Name) : 生成 build 产物"

        $kafei = Get-CandidateTexts $r.inputs.kafei
        Assert-True ($kafei.Count -ge 1 -and $kafei[0].Contains('咖啡')) "$($case.Name) : kafei 首选含咖啡"
        if ($case.Emoji) {
            Assert-True (@($kafei | Select-Object -First 3 | Where-Object { Test-HasEmojiGlyph $_ }).Count -gt 0) "$($case.Name) : kafei 前 3 个候选有 emoji"
        } else {
            Assert-True (-not (Test-HasEmojiGlyph ($kafei -join ''))) "$($case.Name) : 无 emoji 模块时 kafei 不带 emoji"
        }

        $hun = Get-CandidateTexts $r.inputs.hun
        Assert-True (-not (Test-HasEmojiGlyph ($hun -join ''))) "$($case.Name) : hun 无 emoji"

        $hello = Get-CandidateTexts $r.inputs.hello
        if ($case.English) {
            Assert-Equal 'hello' $hello[0] "$($case.Name) : hello 首选"
            $he = Get-CandidateTexts $r.inputs.he
            Assert-True (-not ($he[0] -match '^[A-Za-z]+$')) "$($case.Name) : he 首选不是英文"
            Assert-Equal 'he' $he[$case.HeIndex] "$($case.Name) : he 位于第 $($case.HeIndex + 1) 位"
        } else {
            Assert-True (-not ($hello -contains 'hello')) "$($case.Name) : 无 english 模块时没有 hello 候选"
        }

        if ($case.Symbols) {
            $alpha = Get-CandidateTexts $r.inputs.alpha
            Assert-Equal 'α' $alpha[0] "$($case.Name) : alpha 首选 α"
            $neq = Get-CandidateTexts $r.inputs.neq
            Assert-Equal '≠' $neq[0] "$($case.Name) : neq 首选 ≠"
            $leq = Get-CandidateTexts $r.inputs.leq
            Assert-Equal '≤' $leq[0] "$($case.Name) : leq 首选 ≤"
            # ✓ (U+2713) 与 ✗ (U+2717) 落在 emoji_rank 的 UTF-8 区间内，验证不被 emoji_rank 误杀
            $checkmark = Get-CandidateTexts $r.inputs.checkmark
            Assert-Equal '✓' $checkmark[0] "$($case.Name) : checkmark 首选 ✓（不被 emoji_rank 误杀）"
            $xmark = Get-CandidateTexts $r.inputs.xmark
            Assert-Equal '✗' $xmark[0] "$($case.Name) : xmark 首选 ✗（不被 emoji_rank 误杀）"
        }

        $long = $r.inputs.zhegeyaowudeyaodaihenzhongyao
        $longTop = (Get-CandidateTexts $long)[0]
        Assert-True ($longTop.Length -ge 8) "$($case.Name) : 长句首选长度 ≥ 8（实际 '$longTop'）"
        $slow = @(@($long.timings_ms) | Select-Object -Skip 1 | Where-Object { $_ -ge 100 })
        Assert-Equal 0 $slow.Count "$($case.Name) : 长句每键 < 100ms（最慢 $(($long.timings_ms | Measure-Object -Maximum).Maximum)ms）"

        if ($case.Emoji) {
            $off = Get-CandidateTexts $r.emoji_off.kafei
            Assert-True (-not (Test-HasEmojiGlyph ($off -join ''))) "$($case.Name) : 关闭 emoji_suggestion 后无 emoji"
        }
    }

    Write-Host '== 多输入模式沙箱部署（繁体 / 语句流 / 地球拼音） =='
    $multiTmp = Join-Path $env:TEMP 'rep-deploy-multi'
    if (Test-Path -LiteralPath $multiTmp) { Remove-Item -LiteralPath $multiTmp -Recurse -Force }
    New-Item -ItemType Directory -Path $multiTmp | Out-Null
    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'english', 'symbols') `
        -BaseSchemas @('luna_pinyin', 'luna_pinyin_fluency', 'terra_pinyin') `
        -RimeUserDir $multiTmp -WeaselDir $weasel -SkipDeploy -Quiet | Out-Null

    foreach ($sid in @('luna_pinyin_trad_emoji', 'luna_pinyin_fluency_emoji', 'terra_pinyin_emoji')) {
        $outJson = Join-Path $multiTmp "$sid.json"
        $pyCli = @('--rime-dll', $rimeDll, '--shared-dir', $shared, '--user-dir', $multiTmp,
            '--schema', $sid, '--input', 'kafei', '--input', 'hello', '--input', 'alpha', '--input', 'checkmark', '--out', $outJson)
        $pyExit = & {
            $ErrorActionPreference = 'Continue'
            & $py.Source @pyArgs (Join-Path $repo 'tools/check_schema.py') @pyCli
            return $LASTEXITCODE
        }
        Assert-Equal 0 $pyExit "$sid : check_schema.py 退出码"
        $rm = Get-Content -Raw -Encoding UTF8 $outJson | ConvertFrom-Json
        Assert-True $rm.deploy_ok "$sid : 部署成功"
        Assert-True $rm.schema_selected "$sid : 选中方案"
        Assert-Equal $sid $rm.current_schema "$sid : 当前方案"
        Assert-Equal 0 @($rm.log_errors).Count "$sid : 部署日志无 ERROR"
        $mkafei = Get-CandidateTexts $rm.inputs.kafei
        Assert-True ($mkafei.Count -ge 1 -and $mkafei[0].Contains('咖啡')) "$sid : kafei 首选含咖啡"
        Assert-True (@($mkafei | Select-Object -First 3 | Where-Object { Test-HasEmojiGlyph $_ }).Count -gt 0) "$sid : kafei 前 3 个候选有 emoji"
        Assert-Equal 'hello' (Get-CandidateTexts $rm.inputs.hello)[0] "$sid : hello 首选"
        Assert-Equal 'α' (Get-CandidateTexts $rm.inputs.alpha)[0] "$sid : alpha 首选 α"
        Assert-Equal '✓' (Get-CandidateTexts $rm.inputs.checkmark)[0] "$sid : checkmark 首选 ✓"
    }
}

function Test-NativeDeploy {
    $weasel = Find-WeaselDir
    if (-not $weasel) { Write-Host '== PowerShell 维护部署：跳过（未找到小狼毫） =='; return }
    Write-Host '== PowerShell 维护部署（不经过 Python） =='
    $tmp = Join-Path $env:TEMP 'rep-native-deploy'
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    New-Item -ItemType Directory -Path $tmp | Out-Null
    Invoke-RimeEmojiPlusInstall -Modules @('emoji', 'english', 'symbols') -RimeUserDir $tmp -SkipDeploy -Quiet | Out-Null

    Assert-Throws { Assert-SchemaDeployed -RimeUserDir $tmp -SchemaId 'luna_pinyin_emoji' } '未部署时校验必须失败'
    Invoke-RimeMaintenance -WeaselDir $weasel -RimeUserDir $tmp
    Assert-True (Test-SchemaInBuildDefault -RimeUserDir $tmp -SchemaId 'luna_pinyin_emoji') '维护后 build/default.yaml 含新方案'
    Assert-True (Test-SchemaInBuildDefault -RimeUserDir $tmp -SchemaId 'luna_pinyin_simp') '维护后 build/default.yaml 保留原有默认方案（schema_list/+ 不覆盖）'
    Assert-True (Test-Path (Join-Path $tmp 'build/luna_pinyin_emoji.schema.yaml')) '维护后生成 build schema'
    Assert-SchemaDeployed -RimeUserDir $tmp -SchemaId 'luna_pinyin_emoji'
}

Test-Structural
Test-Deploy
Test-NativeDeploy
Complete-Tests 'smoke'
