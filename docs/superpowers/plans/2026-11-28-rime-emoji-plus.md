# rime-emoji-plus 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把本机已调好的小狼毫 emoji 候选 / 英文混输 / 符号短语打包成可安装、可卸载、可发布到 GitHub 的独立项目 `rime-emoji-plus`（新方案 `luna_pinyin_emoji`，不碰用户现有配置）。

**Architecture:** `schema/luna_pinyin_emoji.schema.yaml` 是一份全功能模板，`__include: luna_pinyin_simp.schema:/` 继承上游；模块用 `# >>> module: xxx` / `# <<< module: xxx` 成对注释标记包裹，安装器纯文本删块生成最终 schema，不做 YAML 解析。PowerShell 安装器负责定位目录、备份、复制、写 manifest、改 `default.custom.yaml` 的 `schema_list`、部署与重启；卸载器按 manifest 删除或从备份恢复。自动化验证用 Python ctypes 调 `rime.dll`，在**临时用户目录**里真实部署并抓候选，不触碰真实配置。

**Tech Stack:** Windows 10/11、小狼毫 Weasel 0.16.x（librime 1.11.2 + librime-lua）、Windows PowerShell 5.1、Python 3（仅开发/测试，经 `py` 启动器）、git / GitHub CLI。

**Spec:** `docs/superpowers/specs/2026-11-28-rime-emoji-plus-design.md`

## Global Constraints

- 平台仅 Windows 小狼毫；安装器只用 PowerShell 5.1（`powershell.exe`）自带能力，不引第三方模块。
- 含中文字面量的 `.ps1` 必须是 UTF-8 **带 BOM**（PS 5.1 否则按 ANSI 解码，中文变乱码）；`.bat` 只能含 ASCII；生成给 Rime 的 YAML 必须是 UTF-8 **无 BOM**、LF 换行。
- 安装器只能写这些路径（相对 Rime 用户目录）：`luna_pinyin_emoji.schema.yaml`、`lua/{emoji_rank,en_rank,english_words}.lua`、`easy_en.dict.yaml`、`easy_en.schema.yaml`、`symbols.dict.yaml`、`symbols.schema.yaml`、`opencc/emoji{,_word,_category}.{json,txt}`、`default.custom.yaml`（仅 `schema_list` 一处追加/删除）、`rime-emoji-plus.manifest`、`backup-<yyyyMMdd-HHmmss>/`。
- 绝不修改：`weasel.custom.yaml`、`user.yaml`、`custom_phrase.txt`、任何个人词库（`*.userdb`、用户自建 `*.dict.yaml`）、用户其他 schema。
- schema 约束：`uniquifier` 永远是 `engine/filters` 最后一项；`schema/dependencies` 恒含 `stroke`；emoji 模块的 `simplifier@emoji_suggestion` 必须排在 `simplifier` **之前**（与线上实测配置一致，否则 emoji 词表匹配不到繁体输出）；模块两两独立，共 8 种组合。
- `menu/page_size` 写在 schema 内**已实测生效**（2026-11-28：临时 user dir 里放一份 `menu: page_size: 7` 的 schema，`rime.dll` 部署后 `RimeGetContext` 返回 `page_size: 7`），不需要改 `default.custom.yaml` 的全局分页。
- 每次写用户文件前先备份到 `backup-<yyyyMMdd-HHmmss>/`；任何失败打印步骤、原因与备份路径，退出码非 0，不静默降级。
- 版本号 `1.0.0`（在 schema 模板里定义，`pack.ps1` 从模板读取）。
- 许可证：本项目代码与 `data/symbols.dict.yaml` 为 MIT；`data/opencc/*`、`data/easy_en.*`、`data/english_words.lua`、`schema/luna_pinyin_emoji.schema.yaml` 按 LGPL-3.0 分发并保留上游 LICENSE 原文。
- 任何 `winget install`、`gh auth login`、建仓、push、打 tag、建 Release 的动作，执行前必须单独获得用户确认。

## File Structure

| 路径 | 职责 |
|---|---|
| `schema/luna_pinyin_emoji.schema.yaml` | 全功能模板（模块标记 + 全部配置块）；生成器的唯一输入 |
| `installer/lib.ps1` | 全部逻辑：生成器、路径探测、备份、manifest、schema_list 编辑、部署/重启、安装/卸载编排 |
| `installer/install.ps1` / `install.bat` | 安装 CLI 入口 / 双击入口 |
| `installer/uninstall.ps1` / `uninstall.bat` | 卸载 CLI 入口 / 双击入口 |
| `lua/emoji_rank.lua`、`lua/en_rank.lua` | 与线上版本逐字节一致的过滤器 |
| `data/easy_en.dict.yaml`、`data/easy_en.schema.yaml`、`data/english_words.lua` | 英文词库与闸门词表 |
| `data/symbols.dict.yaml`、`data/symbols.schema.yaml` | 符号短语字典与依赖方案（本项目原创） |
| `data/opencc/*` | emoji 词表（rime-emoji 原样） |
| `data/licenses/*` | 上游 LGPL LICENSE 原文 |
| `tools/check_schema.py` | 用 rime.dll 在临时目录部署并抓候选，输出 JSON |
| `tools/set-bom.ps1` | 给 .ps1 加 UTF-8 BOM（仅 ASCII 内容） |
| `tests/_common.ps1` | 断言与结果汇总 |
| `tests/assets.ps1` | 数据资产与编码检查 |
| `tests/smoke.ps1` | 8 组合结构测试 + 沙箱真实部署测试 |
| `tests/lib.tests.ps1` | lib.ps1 纯函数单元测试 |
| `tests/install.tests.ps1` | 安装器沙箱集成测试 |
| `tests/uninstall.tests.ps1` | 卸载往返测试 |
| `tests/docs.tests.ps1` | 文档完整性与路径引用检查 |
| `tests/pack.tests.ps1` | Release zip 内容检查 |
| `pack.ps1` | 打 Release zip（使用 `/` 分隔的 zip 条目名） |
| `README.md`、`LICENSE`、`THIRD_PARTY_NOTICES.md`、`CHANGELOG.md` | 文档与授权 |

Task 依赖顺序：1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9。每个 Task 结束时测试必须全绿再提交。

---

### Task 1: 仓库骨架、数据资产与授权文件

**Files:**
- Create: `.gitignore`、`LICENSE`、`THIRD_PARTY_NOTICES.md`、`tools/set-bom.ps1`、`tests/_common.ps1`、`tests/assets.ps1`、`data/easy_en.schema.yaml`、`data/symbols.dict.yaml`
- Copy: `lua/emoji_rank.lua`、`lua/en_rank.lua`、`data/english_words.lua`、`data/easy_en.dict.yaml`、`data/opencc/{emoji.json,emoji_word.txt,emoji_category.txt}`
- Download: `data/licenses/rime-emoji.LICENSE`、`data/licenses/rime-easy-en.LICENSE`
- Modify: `.gitattributes`

**Interfaces:**
- Consumes: 本机 `C:\Users\Sparr\AppData\Roaming\Rime` 中已实测的资产（不要改动源文件）。
- Produces: 仓库静态资产；`tests/_common.ps1` 提供 `Assert-True`、`Assert-Equal`、`Assert-Throws`、`Assert-HasBom`、`Assert-NoBom`、`Assert-AsciiOnly`、`Complete-Tests`，后续所有测试脚本依赖它们。

- [ ] **Step 1: 更新 `.gitattributes`，保证 .bat 以 CRLF 检出**

写入：

```gitattributes
# 统一 LF；Windows 批处理必须 CRLF，否则 cmd 解析 label/goto 会出错
* text=auto eol=lf
*.bat text eol=crlf
*.ps1 text eol=lf
```

- [ ] **Step 2: 写 `.gitignore`**

```gitignore
dist/
*.zip
```

- [ ] **Step 3: 写 `LICENSE`（MIT）**

```text
MIT License

Copyright (c) 2026 rime-emoji-plus contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

- [ ] **Step 4: 写 `THIRD_PARTY_NOTICES.md`**

```markdown
# 第三方代码与数据声明

本项目代码（`installer/`、`lua/`、`tools/`、`tests/`、`pack.ps1`）
与 `data/symbols.dict.yaml` 以 MIT 许可证发布，见 [LICENSE](LICENSE)。

以下内容来自 Rime 生态，按 LGPL-3.0 分发。许可证原文保存于
`data/licenses/`，与上游仓库一致，未做修改。

## rime-emoji

- 来源：https://github.com/rime/rime-emoji
- 许可证：LGPL-3.0（原文：`data/licenses/rime-emoji.LICENSE`）
- 本项目使用其中未修改的 `emoji.json`、`emoji_word.txt`、
  `emoji_category.txt`（位于 `data/opencc/`），供
  `simplifier@emoji_suggestion` 使用。**未做修改。**

## rime-easy-en

- 来源：https://github.com/BlindingDark/rime-easy-en
- 许可证：LGPL-3.0（原文：`data/licenses/rime-easy-en.LICENSE`）
- 本项目使用其英文词库，做了如下修改后分发（LGPL-3.0 §2 要求说明）：
  1. `data/easy_en.dict.yaml`：仅保留 `word == code` 的条目（约 20.6 万词），
     权重统一改为 `0`（不抢中文候选），文件头重写为 compact 说明。
  2. `data/english_words.lua`：同一词集合的换行分隔串，包装成
     `return [[ ... ]]` 供 Lua 过滤器 `require`。
  3. `data/easy_en.schema.yaml`：仅作为依赖占位（librime 部署依赖方案
     需要 `<id>.schema.yaml` 存在）。

## luna_pinyin / luna_pinyin_simp

- 来源：https://github.com/rime/rime-luna-pinyin（小狼毫自带 `data/` 内版本）
- 许可证：LGPL-3.0
- `schema/luna_pinyin_emoji.schema.yaml` 通过 `__include:
  luna_pinyin_simp.schema:/` 派生自 `luna_pinyin_simp.schema.yaml`，
  并覆盖 `switches`、`schema.dependencies`、`engine.filters`、
  `engine.translators`，新增本项目自己的配置块。

## librime / Weasel

- https://github.com/rime/librime 、https://github.com/rime/weasel
- 本项目不重新分发其二进制，仅在安装/部署时调用用户已安装的小狼毫。
```

- [ ] **Step 5: 复制本机已验证的数据资产（逐字节）**

Run:

```bash
mkdir -p lua data/opencc data/licenses
cp "/c/Users/Sparr/AppData/Roaming/Rime/lua/emoji_rank.lua" lua/emoji_rank.lua
cp "/c/Users/Sparr/AppData/Roaming/Rime/lua/en_rank.lua" lua/en_rank.lua
cp "/c/Users/Sparr/AppData/Roaming/Rime/lua/english_words.lua" data/english_words.lua
cp "/c/Users/Sparr/AppData/Roaming/Rime/easy_en.dict.yaml" data/easy_en.dict.yaml
cp "/c/Users/Sparr/AppData/Roaming/Rime/opencc/emoji.json" data/opencc/emoji.json
cp "/c/Users/Sparr/AppData/Roaming/Rime/opencc/emoji_word.txt" data/opencc/emoji_word.txt
cp "/c/Users/Sparr/AppData/Roaming/Rime/opencc/emoji_category.txt" data/opencc/emoji_category.txt
ls -l lua data data/opencc
```

Expected: `emoji_rank.lua` 2536 字节、`en_rank.lua` 3082 字节、
`english_words.lua` 1705562 字节、`easy_en.dict.yaml` 3823924 字节、
`emoji.json` 382 字节。若大小不符，停下来核对源路径，不要继续。

- [ ] **Step 6: 写 `data/easy_en.schema.yaml`（依赖占位方案）**

```yaml
# Rime schema: easy_en
# 仅作为英文词库依赖存在，不在方案选单中出现。
# 供 luna_pinyin_emoji 的 english 翻译器调用。

schema:
  schema_id: easy_en
  name: Easy English
  version: "0.2-compact"

engine:
  processors:
    - ascii_composer
    - speller
    - punctuator
    - selector
    - navigator
    - express_editor
  segmentors:
    - ascii_segmentor
    - matcher
    - abc_segmentor
    - fallback_segmentor
  translators:
    - table_translator
  filters:
    - uniquifier

speller:
  alphabet: "abcdefghijklmnopqrstuvwxyz"
  delimiter: " "

translator:
  dictionary: easy_en
  enable_completion: false
  enable_sentence: false
  enable_user_dict: false
```

- [ ] **Step 7: 写 `data/symbols.dict.yaml`**

`text<TAB>code<TAB>weight`，三列之间必须是真实制表符：

```yaml
# Rime dictionary
# encoding: utf-8
#
# rime-emoji-plus 符号短语
# 输入编码（英文名）直接得到符号；由 table_translator@symbols 使用。
---
name: symbols
version: "1.0"
sort: original
use_preset_vocabulary: false
columns:
  - text
  - code
  - weight
...
α	alpha	100
β	beta	100
γ	gamma	100
δ	delta	100
θ	theta	100
λ	lambda	100
μ	micro	100
°	deg	100
℃	degc	100
±	pm	100
≈	approx	100
√	sqrt	100
→	arrow	100
×	times	100
```

- [ ] **Step 8: 下载上游 LICENSE 原文并校验**

Run:

```bash
mkdir -p data/licenses
curl -fsSL --ssl-no-revoke -x http://127.0.0.1:7897 -o data/licenses/rime-emoji.LICENSE \
  https://raw.githubusercontent.com/rime/rime-emoji/master/LICENSE
curl -fsSL --ssl-no-revoke -x http://127.0.0.1:7897 -o data/licenses/rime-easy-en.LICENSE \
  https://raw.githubusercontent.com/BlindingDark/rime-easy-en/master/LICENSE
grep -c "GNU LESSER GENERAL PUBLIC LICENSE" data/licenses/rime-emoji.LICENSE data/licenses/rime-easy-en.LICENSE
grep -c "Version 3" data/licenses/rime-emoji.LICENSE data/licenses/rime-easy-en.LICENSE
ls -l data/licenses
```

Expected: 两个文件各命中 `GNU LESSER GENERAL PUBLIC LICENSE` 与 `Version 3`，
大小各约 7.6 KB（LGPL-3.0 原文引用 GPLv3，正文本身很短）。
若代理不可用，去掉 `-x` 重试一次；仍失败则停下报告，不要伪造许可证文本。
注意上游仓库归属：emoji 词表是 `rime/rime-emoji`，英文词库是
`BlindingDark/rime-easy-en`（`rime/rime-easy-en` 不存在，返回 404）。

- [ ] **Step 9: 写 `tools/set-bom.ps1`（保持纯 ASCII）**

```powershell
# Add UTF-8 BOM to the given files (Windows PowerShell 5.1 needs it for CJK literals).
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Paths
)
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
foreach ($p in $Paths) {
    $full = (Resolve-Path -LiteralPath $p).Path
    $text = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
    [System.IO.File]::WriteAllText($full, $text, $utf8Bom)
    Write-Host "bom: $p"
}
```

- [ ] **Step 10: 写 `tests/_common.ps1`**

```powershell
$script:Checks = 0
$script:Failures = 0

function Assert-True {
    param([Parameter(Mandatory)][bool]$Condition, [Parameter(Mandatory)][string]$Message)
    $script:Checks++
    if ($Condition) {
        Write-Host "  ok   $Message"
    } else {
        $script:Failures++
        Write-Host "  FAIL $Message" -ForegroundColor Red
    }
}

function Assert-Equal {
    param(
        [Parameter(Mandatory)][AllowNull()]$Expected,
        [Parameter(Mandatory)][AllowNull()]$Actual,
        [Parameter(Mandatory)][string]$Message
    )
    $script:Checks++
    if ($Expected -eq $Actual) {
        Write-Host "  ok   $Message"
    } else {
        $script:Failures++
        Write-Host "  FAIL $Message" -ForegroundColor Red
        Write-Host "       期望: $Expected"
        Write-Host "       实际: $Actual"
    }
}

function Assert-Throws {
    param([Parameter(Mandatory)][scriptblock]$Action, [Parameter(Mandatory)][string]$Message)
    $script:Checks++
    try {
        & $Action | Out-Null
        $script:Failures++
        Write-Host "  FAIL $Message（没有抛出异常）" -ForegroundColor Red
    } catch {
        Write-Host "  ok   $Message"
    }
}

function Get-FileBytes {
    param([Parameter(Mandatory)][string]$Path)
    return [System.IO.File]::ReadAllBytes($Path)
}

function Assert-HasBom {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Message)
    $b = Get-FileBytes -Path $Path
    Assert-True ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) $Message
}

function Assert-NoBom {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Message)
    $b = Get-FileBytes -Path $Path
    Assert-True (-not ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)) $Message
}

function Assert-AsciiOnly {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Message)
    $b = Get-FileBytes -Path $Path
    $bad = 0
    foreach ($x in $b) { if ($x -gt 0x7F) { $bad++ } }
    Assert-True ($bad -eq 0) $Message
}

function Complete-Tests {
    param([Parameter(Mandatory)][string]$Name)
    Write-Host ''
    if ($script:Failures -gt 0) {
        Write-Host "$Name : $($script:Failures) 项失败 / 共 $($script:Checks) 项" -ForegroundColor Red
        exit 1
    }
    Write-Host "$Name : 全部通过（$($script:Checks) 项）" -ForegroundColor Green
    exit 0
}
```

- [ ] **Step 11: 写 `tests/assets.ps1`**

```powershell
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
$symEntries = @($symText -split "`n" | Where-Object { $_ -match '^[^\t#]+\t[a-z]+\t\d+$' })
Assert-Equal 14 $symEntries.Count 'symbols.dict.yaml 恰好 14 个词条'
Assert-True ($symText.Contains("α`talpha`t100")) 'symbols 含 α alpha'
Assert-True ($symText.Contains("℃`tdegc`t100")) 'symbols 含 ℃ degc'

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
```

- [ ] **Step 12: 给两个测试脚本加 BOM 并运行**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 tests/_common.ps1 tests/assets.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/assets.ps1
```

Expected: 末尾输出 `assets : 全部通过（…）`，退出码 0。
若报 `easy_en 所有词条权重均为 0` 失败，检查是否有非 `0` 权重的残留行并报告。

- [ ] **Step 13: 提交**

```bash
git add .gitattributes .gitignore LICENSE THIRD_PARTY_NOTICES.md lua data tools/set-bom.ps1 tests/_common.ps1 tests/assets.ps1
git commit -m "chore: add repo skeleton, data assets and licenses"
```

---

### Task 2: schema 模板与模块生成器

**Files:**
- Create: `schema/luna_pinyin_emoji.schema.yaml`、`installer/lib.ps1`、`tests/smoke.ps1`

**Interfaces:**
- Consumes: 模板文件路径。
- Produces:
  - `New-SchemaContent -TemplatePath <string> -Modules <string[]>` → `string`（LF 换行、无 BOM、未选模块的标记块连同标记行一起删除；模块名未知/标记不配对时 `throw`）
  - `$script:RimeEmojiPlusRepo`（lib.ps1 顶层计算的项目根目录）
  - `tests/smoke.ps1` 里的 `Test-Structural`（Task 5 会追加 `Test-Deploy` 并调用）

- [ ] **Step 1: 先写 `tests/smoke.ps1`（此时会失败）**

```powershell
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
```

- [ ] **Step 2: 运行确认失败**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1`
Expected: 报错（`installer/lib.ps1` 或模板不存在），退出码非 0。

- [ ] **Step 3: 写模板 `schema/luna_pinyin_emoji.schema.yaml`**

注意三处：`simplifier@emoji_suggestion` 在 `simplifier` **之前**；emoji 的两段过滤器用两个独立标记块；`page_size` 单独一块。

```yaml
# Rime schema
# encoding: utf-8
#
# rime-emoji-plus
# 朙月拼音（简化字）+ emoji 候选 + 英文混输 + 符号短语
#
# 本文件是全功能模板：安装器删除未选模块的 `# >>> module: xxx` 到
# `# <<< module: xxx` 整块（含标记行）后写入用户目录。
# 直接原样复制到用户目录也能工作（等于全选）。

__include: luna_pinyin_simp.schema:/

schema:
  schema_id: luna_pinyin_emoji
  name: 朙月拼音·Emoji
  version: "1.0.0"
  author:
    - rime-emoji-plus contributors
  description: |
    朙月拼音·简化字 + emoji 候选 + 英文混输 + 符号短语
  dependencies:
    - stroke
    # >>> module: english
    - easy_en
    # <<< module: english

switches:
  - { name: ascii_mode, reset: 0, states: [ 中文, 西文 ] }
  - { name: full_shape, states: [ 半角, 全角 ] }
  # >>> module: emoji
  - { name: emoji_suggestion, reset: 1, states: [ "🈚︎", "🈶️" ] }
  # <<< module: emoji
  - { name: zh_simp, reset: 1, states: [ 漢字, 汉字 ] }
  - { name: ascii_punct, states: [ 。，, ．， ] }

engine:
  filters:
    # >>> module: emoji
    - simplifier@emoji_suggestion
    # <<< module: emoji
    - simplifier
    # >>> module: emoji
    - lua_filter@*emoji_rank
    # <<< module: emoji
    # >>> module: english
    - lua_filter@*en_rank
    # <<< module: english
    - uniquifier
  translators:
    - punct_translator
    - table_translator@custom_phrase
    - reverse_lookup_translator
    - script_translator
    # >>> module: english
    - table_translator@english
    # <<< module: english
    # >>> module: symbols
    - table_translator@symbols
    # <<< module: symbols

# >>> module: emoji
emoji_suggestion:
  opencc_config: emoji.json
  option_name: emoji_suggestion
  tips: none
  inherit_comment: false
# <<< module: emoji

# >>> module: english
english:
  dictionary: easy_en
  enable_completion: false
  enable_sentence: false
  enable_user_dict: false
# <<< module: english

# >>> module: symbols
symbols:
  dictionary: symbols
  enable_completion: false
  enable_sentence: false
  enable_user_dict: false
  initial_quality: 1
# <<< module: symbols

# >>> module: page_size
menu:
  page_size: 6
# <<< module: page_size
```

- [ ] **Step 4: 写 `installer/lib.ps1` 的生成器部分**

```powershell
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
    $skip = $null
    foreach ($line in $lines) {
        if ($line -match '^\s*#\s*>>>\s*module:\s*([a-z0-9_]+)\s*$') {
            $name = $Matches[1]
            if ($known -notcontains $name) { throw "模板中有未知模块标记：$name" }
            if ($skip) { throw "模块标记嵌套：$name 位于 $skip 内" }
            if (-not $keep.ContainsKey($name)) { $skip = $name }
            continue
        }
        if ($line -match '^\s*#\s*<<<\s*module:\s*([a-z0-9_]+)\s*$') {
            $name = $Matches[1]
            if ($skip -eq $name) { $skip = $null; continue }
            if ($skip) { throw "模块标记不匹配：结束 $name，当前块 $skip" }
            throw "多余的结束标记：$name"
        }
        if ($skip) { continue }
        $out.Add($line)
    }
    if ($skip) { throw "模块块未闭合：$skip" }
    return (($out -join "`n") + "`n")
}
```

- [ ] **Step 5: 给脚本加 BOM 并运行结构测试**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 installer/lib.ps1 tests/smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
```

Expected: `smoke/structural : 全部通过（…）`。计数参考：8 组合 × 17 项 + 边界 36 项。

- [ ] **Step 6: 人工查看两个极端生成结果**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -Command ". ./installer/lib.ps1; New-SchemaContent -TemplatePath ./schema/luna_pinyin_emoji.schema.yaml -Modules @('emoji','english','symbols','page_size') | Select-String 'filters:' -Context 0,7; New-SchemaContent -TemplatePath ./schema/luna_pinyin_emoji.schema.yaml -Modules @() | Select-String 'filters:' -Context 0,3"
```

Expected：全选时 filters 依次为 `simplifier@emoji_suggestion`、`simplifier`、`lua_filter@*emoji_rank`、`lua_filter@*en_rank`、`uniquifier`；不选时只有 `simplifier`、`uniquifier`。

- [ ] **Step 7: 提交**

```bash
git add schema/luna_pinyin_emoji.schema.yaml installer/lib.ps1 tests/smoke.ps1
git commit -m "feat: add schema template and module generator"
```

---

### Task 3: 安装基础设施（路径、备份、清单、schema_list、部署、重启）

**Files:**
- Modify: `installer/lib.ps1`（末尾追加）
- Create: `tests/lib.tests.ps1`

**Interfaces:**
- Consumes: 无。
- Produces（后续 Task 4/6 与测试依赖，签名固定）:
  - `Write-TextFileNoBom -Path -Text`
  - `Read-TextFileUtf8 -Path` → `string`
  - `Find-WeaselDir` → `string|null`（目录内含 `WeaselDeployer.exe`）
  - `Find-RimeUserDir` → `string|null`
  - `$script:ModuleFiles`：`@{ emoji|english|symbols|page_size = @([pscustomobject]@{Source;Target}) }`
  - `Get-ModuleFileMap -Modules` → `pscustomobject[]`
  - `Get-PlannedTargets -Modules` → `string[]`（含 `luna_pinyin_emoji.schema.yaml` 与 `default.custom.yaml`）
  - `New-BackupDir -RimeUserDir` → `string`
  - `Backup-RimeFiles -RimeUserDir -RelativePaths -BackupDir`
  - `Write-InstallManifest -RimeUserDir -Entries <OrderedDictionary>`、`Read-InstallManifest -RimeUserDir` → OrderedDictionary、`Merge-InstallManifest -RimeUserDir -Entries`
  - `Restore-FromBackup -RimeUserDir -RelativePath` → `string|null`
  - `Update-SchemaListText -Text -SchemaId [-Remove]` → `string`
  - `Test-EmptyPatchSkeleton -Text` → `bool`
  - `Get-DeployErrors -LogDir -Since` → `string[]`
  - `Invoke-WeaselDeploy -WeaselDir`（失败 `throw`）
  - `Restart-Weasel -WeaselDir`

- [ ] **Step 1: 写 `tests/lib.tests.ps1`（此时失败）**

```powershell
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
```

- [ ] **Step 2: 运行确认失败**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/lib.tests.ps1`
Expected: 报 `Test-EmptyPatchSkeleton`（或更早）不存在，退出码非 0。

- [ ] **Step 3: 在 `installer/lib.ps1` 末尾追加实现**

```powershell
function Write-TextFileNoBom {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text
    )
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Read-TextFileUtf8 {
    param([Parameter(Mandatory)][string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Find-WeaselDir {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($key in @('HKCU:\Software\Rime\Weasel', 'HKLM:\SOFTWARE\Rime\Weasel', 'HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel')) {
        $item = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if (-not $item) { continue }
        foreach ($name in @('WeaselRoot', 'InstallDir')) {
            $value = $item.$name
            if ($value) { $candidates.Add([string]$value) }
        }
    }
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $base -or -not (Test-Path $base)) { continue }
        Get-ChildItem -Path $base -Directory -Filter 'weasel-*' -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            ForEach-Object { $candidates.Add($_.FullName) }
    }
    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir 'WeaselDeployer.exe')) { return $dir }
    }
    return $null
}

function Find-RimeUserDir {
    $item = Get-ItemProperty -Path 'HKCU:\Software\Rime\Weasel' -ErrorAction SilentlyContinue
    if ($item -and $item.RimeUserDir) {
        $dir = [string]$item.RimeUserDir
        if ($dir -and (Test-Path $dir)) { return $dir }
    }
    $default = Join-Path $env:APPDATA 'Rime'
    if (Test-Path $default) { return $default }
    return $null
}

$script:ModuleFiles = @{
    emoji = @(
        [pscustomobject]@{ Source = 'lua/emoji_rank.lua'; Target = 'lua/emoji_rank.lua' },
        [pscustomobject]@{ Source = 'data/opencc/emoji.json'; Target = 'opencc/emoji.json' },
        [pscustomobject]@{ Source = 'data/opencc/emoji_word.txt'; Target = 'opencc/emoji_word.txt' },
        [pscustomobject]@{ Source = 'data/opencc/emoji_category.txt'; Target = 'opencc/emoji_category.txt' }
    )
    english = @(
        [pscustomobject]@{ Source = 'lua/en_rank.lua'; Target = 'lua/en_rank.lua' },
        [pscustomobject]@{ Source = 'data/english_words.lua'; Target = 'lua/english_words.lua' },
        [pscustomobject]@{ Source = 'data/easy_en.dict.yaml'; Target = 'easy_en.dict.yaml' },
        [pscustomobject]@{ Source = 'data/easy_en.schema.yaml'; Target = 'easy_en.schema.yaml' }
    )
    symbols = @(
        [pscustomobject]@{ Source = 'data/symbols.dict.yaml'; Target = 'symbols.dict.yaml' }
    )
    page_size = @()
}

function Get-ModuleFileMap {
    param([string[]]$Modules)
    $result = @()
    foreach ($m in @($Modules)) {
        if (-not $m) { continue }
        if (-not $script:ModuleFiles.ContainsKey($m)) { throw "未知模块：$m" }
        $result += $script:ModuleFiles[$m]
    }
    return $result
}

function Get-PlannedTargets {
    param([string[]]$Modules)
    $targets = @('luna_pinyin_emoji.schema.yaml', 'default.custom.yaml')
    foreach ($f in (Get-ModuleFileMap -Modules $Modules)) { $targets += $f.Target }
    return ($targets | Select-Object -Unique)
}

function New-BackupDir {
    param([Parameter(Mandatory)][string]$RimeUserDir)
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $baseName = "backup-$stamp"
    $path = Join-Path $RimeUserDir $baseName
    $i = 1
    while (Test-Path -LiteralPath $path) {
        $path = Join-Path $RimeUserDir "$baseName-$i"
        $i++
    }
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    return $path
}

function Backup-RimeFiles {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string[]]$RelativePaths,
        [Parameter(Mandatory)][string]$BackupDir
    )
    $names = @()
    foreach ($rel in $RelativePaths) {
        $src = Join-Path $RimeUserDir $rel
        if (-not (Test-Path -LiteralPath $src)) { continue }
        $dst = Join-Path $BackupDir $rel
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        $names += $rel
    }
    $text = ($names -join "`n")
    if ($names.Count -gt 0) { $text += "`n" }
    Write-TextFileNoBom -Path (Join-Path $BackupDir 'backup-manifest.txt') -Text $text
}

function Write-InstallManifest {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][System.Collections.Specialized.OrderedDictionary]$Entries
    )
    $lines = @('# rime-emoji-plus manifest v1')
    foreach ($key in $Entries.Keys) {
        $flag = if ($Entries[$key]) { '1' } else { '0' }
        $lines += "$key`t$flag"
    }
    Write-TextFileNoBom -Path (Join-Path $RimeUserDir 'rime-emoji-plus.manifest') -Text (($lines -join "`n") + "`n")
}

function Read-InstallManifest {
    param([Parameter(Mandatory)][string]$RimeUserDir)
    $result = [ordered]@{}
    $path = Join-Path $RimeUserDir 'rime-emoji-plus.manifest'
    if (-not (Test-Path -LiteralPath $path)) { return $result }
    foreach ($line in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        $parts = $line -split "`t"
        if ($parts.Count -ne 2) { continue }
        $result[$parts[0]] = ($parts[1] -eq '1')
    }
    return $result
}

function Merge-InstallManifest {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][System.Collections.Specialized.OrderedDictionary]$Entries
    )
    $existing = Read-InstallManifest -RimeUserDir $RimeUserDir
    $merged = [ordered]@{}
    foreach ($k in $existing.Keys) { $merged[$k] = $existing[$k] }
    foreach ($k in $Entries.Keys) {
        if (-not $merged.Contains($k)) { $merged[$k] = $Entries[$k] }
    }
    Write-InstallManifest -RimeUserDir $RimeUserDir -Entries $merged
}

function Restore-FromBackup {
    param(
        [Parameter(Mandatory)][string]$RimeUserDir,
        [Parameter(Mandatory)][string]$RelativePath
    )
    $dirs = @(Get-ChildItem -Path $RimeUserDir -Directory -Filter 'backup-*' -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending)
    foreach ($d in $dirs) {
        $src = Join-Path $d.FullName $RelativePath
        if (Test-Path -LiteralPath $src) {
            $dst = Join-Path $RimeUserDir $RelativePath
            $dstDir = Split-Path -Parent $dst
            if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
            Copy-Item -LiteralPath $src -Destination $dst -Force
            return $d.FullName
        }
    }
    return $null
}

function Update-SchemaListText {
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory)][string]$SchemaId,
        [switch]$Remove
    )
    $entry = "- {schema: $SchemaId}"
    $entryPattern = '^\s*-\s*\{\s*schema:\s*' + [regex]::Escape($SchemaId) + '\s*\}\s*$'

    if ($Text.Length -eq 0) {
        if ($Remove) { return '' }
        return "patch:`n  schema_list:`n    $entry`n"
    }

    $nl = if ($Text -match "`r`n") { "`r`n" } else { "`n" }
    $trailing = $Text.EndsWith("`n")
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.AddRange([string[]]($Text -split "`r?`n"))
    if ($trailing) { $lines.RemoveAt($lines.Count - 1) }

    $existing = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $entryPattern) { $existing = $i; break }
    }

    if ($Remove) {
        if ($existing -lt 0) { return $Text }
        $lines.RemoveAt($existing)
        $out = ($lines -join $nl)
        if ($trailing) { $out += $nl }
        return $out
    }
    if ($existing -ge 0) { return $Text }

    $patchAt = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^patch:\s*(#.*)?$') { $patchAt = $i; break }
    }
    if ($patchAt -lt 0) {
        $lines.Add('')
        $lines.Add('patch:')
        $lines.Add('  schema_list:')
        $lines.Add("    $entry")
    } else {
        $listAt = -1
        $listIndent = '  '
        for ($i = $patchAt + 1; $i -lt $lines.Count; $i++) {
            $line = $lines[$i]
            if ($line.Trim() -eq '') { continue }
            if ($line -match '^(\s*)\S' -and $Matches[1].Length -eq 0) { break }
            if ($line -match '^(\s*)schema_list:\s*(#.*)?$') {
                $listAt = $i
                $listIndent = $Matches[1]
                break
            }
            if ($line -match '^\s*schema_list:') {
                throw "schema_list 不是块序列写法（$($line.Trim())）"
            }
        }
        if ($listAt -lt 0) {
            $lines.Insert($patchAt + 1, ($listIndent + 'schema_list:'))
            $lines.Insert($patchAt + 2, ($listIndent + "  $entry"))
        } else {
            $itemIndent = $null
            $lastItem = $listAt
            for ($i = $listAt + 1; $i -lt $lines.Count; $i++) {
                $line = $lines[$i]
                if ($line.Trim() -eq '') { continue }
                if ($line -match '^(\s*)-(\s|$)') {
                    if ($Matches[1].Length -le $listIndent.Length) { break }
                    if ($null -eq $itemIndent) { $itemIndent = $Matches[1] }
                    $lastItem = $i
                    continue
                }
                if ($line -match '^(\s*)\S' -and $Matches[1].Length -gt $listIndent.Length) { continue }
                break
            }
            if ($null -eq $itemIndent) { $itemIndent = $listIndent + '  ' }
            $lines.Insert($lastItem + 1, ($itemIndent + $entry))
        }
    }

    $out = ($lines -join $nl)
    if ($trailing) { $out += $nl }
    return $out
}

function Test-EmptyPatchSkeleton {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text)
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line.Trim() -eq '') { continue }
        if ($line -match '^\s*(patch|schema_list):\s*$') { continue }
        return $false
    }
    return $true
}

function Get-DeployErrors {
    param(
        [Parameter(Mandatory)][string]$LogDir,
        [Parameter(Mandatory)][datetime]$Since
    )
    $errors = @()
    if (-not (Test-Path $LogDir)) { return $errors }
    $logs = @(Get-ChildItem -Path $LogDir -Filter '*.log' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $Since })
    foreach ($log in $logs) {
        foreach ($hit in @(Select-String -Path $log.FullName -Pattern 'ERROR' -ErrorAction SilentlyContinue)) {
            $errors += "$($log.Name):$($hit.LineNumber): $($hit.Line.Trim())"
        }
    }
    return $errors
}

function Invoke-WeaselDeploy {
    param([Parameter(Mandatory)][string]$WeaselDir)
    $deployer = Join-Path $WeaselDir 'WeaselDeployer.exe'
    if (-not (Test-Path -LiteralPath $deployer)) { throw "找不到 $deployer" }
    $since = (Get-Date).AddSeconds(-2)
    $proc = Start-Process -FilePath $deployer -ArgumentList '/deploy' -WorkingDirectory $WeaselDir -Wait -PassThru
    if ($proc.ExitCode -ne 0) { throw "WeaselDeployer.exe /deploy 退出码 $($proc.ExitCode)" }
    $logDir = Join-Path $env:TEMP 'rime.weasel'
    $errors = @(Get-DeployErrors -LogDir $logDir -Since $since)
    if ($errors.Count -gt 0) {
        throw ("部署日志出现 ERROR：`n" + (($errors | Select-Object -First 5) -join "`n"))
    }
}

function Restart-Weasel {
    param([Parameter(Mandatory)][string]$WeaselDir)
    $stop = Join-Path $WeaselDir 'stop_service.bat'
    if (Test-Path -LiteralPath $stop) { & $stop | Out-Null }
    Start-Sleep -Milliseconds 500
    $start = Join-Path $WeaselDir 'start_service.bat'
    if (-not (Test-Path -LiteralPath $start)) { throw "找不到 $start" }
    Start-Process -FilePath $start -WorkingDirectory $WeaselDir -WindowStyle Hidden | Out-Null
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        if (Get-Process -Name 'WeaselServer' -ErrorAction SilentlyContinue) { return }
    }
    throw 'WeaselServer.exe 未能在 5 秒内启动'
}
```

- [ ] **Step 4: 加 BOM 并运行**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 installer/lib.ps1 tests/lib.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/lib.tests.ps1
```

Expected: `lib : 全部通过（…）`。本机 `Find-WeaselDir` 应返回 `E:\Software\weasel-0.16.3`（`InstallDir` 指向 `E:\Software`，不含 deployer，会自动落到 `WeaselRoot`）。

- [ ] **Step 5: 提交**

```bash
git add installer/lib.ps1 tests/lib.tests.ps1
git commit -m "feat: add installer infrastructure helpers"
```

---

### Task 4: 安装流程与入口脚本

**Files:**
- Modify: `installer/lib.ps1`（末尾追加）
- Create: `installer/install.ps1`、`installer/install.bat`、`tests/install.tests.ps1`

**Interfaces:**
- Consumes: Task 2/3 的全部函数。
- Produces:
  - `Read-ModuleSelection` → `string[]`
  - `Invoke-RimeEmojiPlusInstall -Modules <string[]> -RimeUserDir <string> -WeaselDir <string> -SkipDeploy -Quiet` → `pscustomobject`（`Modules`/`RimeUserDir`/`SchemaPath`/`BackupDir`/`ManifestPath`）；`-Modules` 未给出且 `-Quiet` 时 `throw`
  - `install.ps1` 退出码：0 成功，1 失败；`install.bat` 双击入口

- [ ] **Step 1: 写 `tests/install.tests.ps1`（此时失败）**

```powershell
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
    Assert-Equal "patch:`n  schema_list:`n    - {schema: luna_pinyin_emoji}`n" (Read-TextFileUtf8 -Path (Join-Path $userDir2 'default.custom.yaml')) '新建最小 default.custom.yaml'

    Write-Host '== 参数校验 =='
    Assert-Throws { Invoke-RimeEmojiPlusInstall -RimeUserDir $userDir2 -SkipDeploy -Quiet } '静默模式缺 -Modules 报错'
    Assert-Throws { Invoke-RimeEmojiPlusInstall -Modules @('bogus') -RimeUserDir $userDir2 -SkipDeploy -Quiet } '未知模块报错'

    Write-Host '== CLI 入口 =='
    $cliDir = Join-Path $tmpRoot 'user3'
    New-Item -ItemType Directory -Path $cliDir | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'installer/install.ps1') -Modules emoji -RimeUserDir $cliDir -SkipDeploy -Quiet
    Assert-Equal 0 $LASTEXITCODE 'install.ps1 退出码 0'
    Assert-True (Test-Path (Join-Path $cliDir 'luna_pinyin_emoji.schema.yaml')) 'CLI 安装完成'
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'install'
```

- [ ] **Step 2: 运行确认失败**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/install.tests.ps1`
Expected: `Invoke-RimeEmojiPlusInstall` 不存在，退出码非 0。

- [ ] **Step 3: 在 `installer/lib.ps1` 末尾追加安装编排**

```powershell
function Read-ModuleSelection {
    while ($true) {
        Write-Host ''
        Write-Host '请选择要安装的功能（逗号分隔，直接回车 = 全装）：'
        Write-Host '  1) emoji 候选（推荐）'
        Write-Host '  2) 英文单词混输（推荐）'
        Write-Host '  3) 符号短语 α/℃/≈（推荐）'
        Write-Host '  4) 候选数 6（推荐）'
        $raw = Read-Host '选择'
        if ([string]::IsNullOrWhiteSpace($raw)) { return @('emoji', 'english', 'symbols', 'page_size') }
        $map = @{ '1' = 'emoji'; '2' = 'english'; '3' = 'symbols'; '4' = 'page_size' }
        $selected = @()
        $bad = $false
        foreach ($token in ($raw -split '[,，\s]+')) {
            if ($token -eq '') { continue }
            if ($map.ContainsKey($token)) { $selected += $map[$token] }
            else { $bad = $true }
        }
        if (-not $bad -and $selected.Count -gt 0) { return @($selected | Select-Object -Unique) }
        Write-Host '输入无效，请输入 1-4 之间的数字，用逗号分隔。' -ForegroundColor Yellow
    }
}

function Invoke-RimeEmojiPlusInstall {
    param(
        [string[]]$Modules,
        [string]$RimeUserDir,
        [string]$WeaselDir,
        [switch]$SkipDeploy,
        [switch]$Quiet
    )
    $repo = $script:RimeEmojiPlusRepo

    if (-not $PSBoundParameters.ContainsKey('Modules')) {
        if ($Quiet) { throw '静默模式下必须用 -Modules 指定模块' }
        $Modules = @(Read-ModuleSelection)
    }
    $Modules = @($Modules | Where-Object { $_ } | Select-Object -Unique)
    if ($Modules.Count -eq 0) { throw '未选择任何功能模块' }
    foreach ($m in $Modules) {
        if (-not $script:ModuleFiles.ContainsKey($m)) { throw "未知模块：$m" }
    }

    if (-not $RimeUserDir) { $RimeUserDir = Find-RimeUserDir }
    if (-not $RimeUserDir) {
        throw '找不到 Rime 用户目录（%APPDATA%\Rime）。请先启动一次小狼毫完成初始化，再重新运行安装。'
    }
    if (-not (Test-Path -LiteralPath $RimeUserDir)) {
        New-Item -ItemType Directory -Path $RimeUserDir -Force | Out-Null
    }

    if (-not $SkipDeploy -and -not $WeaselDir) { $WeaselDir = Find-WeaselDir }
    if (-not $SkipDeploy -and -not $WeaselDir -and -not $Quiet) {
        Write-Host '未能自动找到小狼毫安装目录（应包含 WeaselDeployer.exe）。' -ForegroundColor Yellow
        $entered = Read-Host '请输入安装目录，例如 E:\Software\weasel-0.16.3'
        if ($entered) { $WeaselDir = $entered.Trim().Trim('"') }
    }
    if (-not $SkipDeploy) {
        if (-not $WeaselDir -or -not (Test-Path -LiteralPath (Join-Path $WeaselDir 'WeaselDeployer.exe'))) {
            throw "小狼毫安装目录无效（需包含 WeaselDeployer.exe）：$WeaselDir"
        }
    }

    $probe = Join-Path $RimeUserDir '.rime-emoji-plus-write-test'
    [System.IO.File]::WriteAllText($probe, 'ok')
    Remove-Item -LiteralPath $probe -Force
    $drive = (Get-Item -LiteralPath $RimeUserDir).PSDrive
    if ($drive -and $drive.Free -lt 20MB) {
        throw "用户目录所在磁盘剩余空间不足 20 MB（当前 $([math]::Round($drive.Free / 1MB)) MB）"
    }

    $targets = @(Get-PlannedTargets -Modules $Modules)
    $preexisting = [ordered]@{}
    foreach ($t in $targets) { $preexisting[$t] = Test-Path -LiteralPath (Join-Path $RimeUserDir $t) }

    $backupDir = $null
    if (@($targets | Where-Object { $preexisting[$_] }).Count -gt 0) {
        $backupDir = New-BackupDir -RimeUserDir $RimeUserDir
        Backup-RimeFiles -RimeUserDir $RimeUserDir -RelativePaths $targets -BackupDir $backupDir
        if (-not $Quiet) { Write-Host "已备份到：$backupDir" }
    }

    try {
        $templatePath = Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'
        $schemaText = New-SchemaContent -TemplatePath $templatePath -Modules $Modules
        Write-TextFileNoBom -Path (Join-Path $RimeUserDir 'luna_pinyin_emoji.schema.yaml') -Text $schemaText

        foreach ($f in (Get-ModuleFileMap -Modules $Modules)) {
            $src = Join-Path $repo $f.Source
            if (-not (Test-Path -LiteralPath $src)) { throw "仓库缺少文件：$($f.Source)" }
            Copy-Item -LiteralPath $src -Destination (Join-Path $RimeUserDir $f.Target) -Force
        }

        Merge-InstallManifest -RimeUserDir $RimeUserDir -Entries $preexisting

        $defaultPath = Join-Path $RimeUserDir 'default.custom.yaml'
        $oldText = if (Test-Path -LiteralPath $defaultPath) { Read-TextFileUtf8 -Path $defaultPath } else { '' }
        try {
            $newText = Update-SchemaListText -Text $oldText -SchemaId 'luna_pinyin_emoji'
        } catch {
            throw ("无法自动修改 default.custom.yaml：$($_.Exception.Message)`n请手工在 patch/schema_list 下加入：    - {schema: luna_pinyin_emoji}")
        }
        if ($newText -ne $oldText) { Write-TextFileNoBom -Path $defaultPath -Text $newText }

        if (-not $SkipDeploy) {
            if (-not $Quiet) { Write-Host '正在部署（WeaselDeployer）……' }
            Invoke-WeaselDeploy -WeaselDir $WeaselDir
            Restart-Weasel -WeaselDir $WeaselDir
        }
    } catch {
        if ($backupDir) { $_.Exception.Data['BackupDir'] = $backupDir }
        throw
    }

    if (-not $Quiet) {
        Write-Host ''
        Write-Host '安装完成。' -ForegroundColor Green
        Write-Host '按 F4 或 Ctrl+` 打开方案选单，选择「朙月拼音·Emoji」。'
    }
    return [pscustomobject]@{
        Modules      = $Modules
        RimeUserDir  = $RimeUserDir
        SchemaPath   = (Join-Path $RimeUserDir 'luna_pinyin_emoji.schema.yaml')
        BackupDir    = $backupDir
        ManifestPath = (Join-Path $RimeUserDir 'rime-emoji-plus.manifest')
    }
}
```

- [ ] **Step 4: 写 `installer/install.ps1`**

```powershell
#Requires -Version 5.1
param(
    [string[]]$Modules,
    [string]$RimeUserDir,
    [string]$WeaselDir,
    [switch]$SkipDeploy,
    [switch]$Quiet
)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

try {
    $invoke = @{ RimeUserDir = $RimeUserDir; WeaselDir = $WeaselDir }
    if ($PSBoundParameters.ContainsKey('Modules')) { $invoke['Modules'] = $Modules }
    if ($SkipDeploy) { $invoke['SkipDeploy'] = $true }
    if ($Quiet) { $invoke['Quiet'] = $true }
    $result = Invoke-RimeEmojiPlusInstall @invoke
    exit 0
} catch {
    Write-Host ''
    Write-Host "安装失败：$($_.Exception.Message)" -ForegroundColor Red
    if ($_.Exception.Data['BackupDir']) {
        Write-Host "已备份到：$($_.Exception.Data['BackupDir'])"
        Write-Host '可把备份目录内的文件复制回 Rime 用户目录以恢复原状。'
    }
    exit 1
}
```

- [ ] **Step 5: 写 `installer/install.bat`（纯 ASCII）**

```bat
@echo off
chcp 65001 >nul
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
```

- [ ] **Step 6: 加 BOM 并运行测试**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 installer/lib.ps1 installer/install.ps1 tests/install.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/install.tests.ps1
```

Expected: `install : 全部通过（…）`，退出码 0。
若 `install.ps1 退出码 0` 失败，检查是否把 `[Console]::OutputEncoding` 或 BOM 漏了。

- [ ] **Step 7: 提交**

```bash
git add installer/lib.ps1 installer/install.ps1 installer/install.bat tests/install.tests.ps1
git commit -m "feat: add install entrypoint with sandbox test"
```

---

### Task 5: 沙箱真实部署验证（rime.dll + 临时用户目录）

**Files:**
- Create: `tools/check_schema.py`
- Modify: `tests/smoke.ps1`（追加 `Test-Deploy` 并在结束前调用）

**Interfaces:**
- Consumes: `Invoke-RimeEmojiPlusInstall`（Task 4）、`Find-WeaselDir`（Task 3）。
- Produces: `tools/check_schema.py` CLI（参数 `--rime-dll --shared-dir --user-dir [--schema] [--input ...] [--emoji-off-input ...] [--out]`），输出 JSON 字段：`deploy_ok`、`schema_selected`、`current_schema`、`page_size`、`inputs{<text>:{candidates[{text,comment}],timings_ms[]}}`、`emoji_off{...}`、`log_errors[]`。

- [ ] **Step 1: 确认 Python 启动器可用**

Run: `py -3 --version`
Expected: 输出 `Python 3.x.x`。如果 `py` 不存在，改用 `python` 并相应调整 smoke 的参数（记录在提交信息里）。

- [ ] **Step 2: 写 `tools/check_schema.py`**

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在临时用户目录里部署 Rime schema 并抓取候选，输出 JSON。

只读 --shared-dir；所有写入都在 --user-dir 内。断言留给调用方（tests/smoke.ps1）。
RimeTraits 布局与 data_size 填充方式在 Weasel 0.16.3 / librime 1.11.2 上实测可用。
"""
import argparse
import ctypes
import json
import os
import time
from ctypes import POINTER, Structure, byref, c_char_p, c_int, c_size_t, c_void_p

Bool = c_int
RimeSessionId = c_size_t


class RimeTraits(Structure):
    _fields_ = [
        ("data_size", c_int),
        ("shared_data_dir", c_char_p),
        ("user_data_dir", c_char_p),
        ("distribution_name", c_char_p),
        ("distribution_code_name", c_char_p),
        ("distribution_version", c_char_p),
        ("app_name", c_char_p),
        ("modules", POINTER(c_char_p)),
        ("min_log_level", c_int),
        ("log_dir", c_char_p),
        ("prebuilt_data_dir", c_char_p),
        ("staging_dir", c_char_p),
    ]


class RimeComposition(Structure):
    _fields_ = [
        ("length", c_int),
        ("cursor_pos", c_int),
        ("sel_start", c_int),
        ("sel_end", c_int),
        ("preedit", c_char_p),
    ]


class RimeCandidate(Structure):
    _fields_ = [
        ("text", c_char_p),
        ("comment", c_char_p),
        ("reserved", c_void_p),
    ]


class RimeMenu(Structure):
    _fields_ = [
        ("page_size", c_int),
        ("page_no", c_int),
        ("is_last_page", Bool),
        ("highlighted_candidate_index", c_int),
        ("num_candidates", c_int),
        ("candidates", POINTER(RimeCandidate)),
        ("select_keys", c_char_p),
    ]


class RimeContext(Structure):
    _fields_ = [
        ("data_size", c_int),
        ("composition", RimeComposition),
        ("menu", RimeMenu),
        ("commit_text_preview", c_char_p),
        ("select_labels", POINTER(c_char_p)),
    ]


def load_lib(dll_path):
    lib = ctypes.CDLL(dll_path)
    lib.RimeSetup.argtypes = [POINTER(RimeTraits)]
    lib.RimeInitialize.argtypes = [POINTER(RimeTraits)]
    lib.RimeFinalize.argtypes = []
    lib.RimeStartMaintenance.argtypes = [Bool]
    lib.RimeStartMaintenance.restype = Bool
    lib.RimeJoinMaintenanceThread.argtypes = []
    lib.RimeCreateSession.argtypes = []
    lib.RimeCreateSession.restype = RimeSessionId
    lib.RimeDestroySession.argtypes = [RimeSessionId]
    lib.RimeSelectSchema.argtypes = [RimeSessionId, c_char_p]
    lib.RimeSelectSchema.restype = Bool
    lib.RimeGetCurrentSchema.argtypes = [RimeSessionId, c_char_p, c_int]
    lib.RimeGetCurrentSchema.restype = Bool
    lib.RimeSimulateKeySequence.argtypes = [RimeSessionId, c_char_p]
    lib.RimeSimulateKeySequence.restype = Bool
    lib.RimeGetContext.argtypes = [RimeSessionId, POINTER(RimeContext)]
    lib.RimeGetContext.restype = Bool
    lib.RimeFreeContext.argtypes = [POINTER(RimeContext)]
    lib.RimeClearComposition.argtypes = [RimeSessionId]
    lib.RimeSetOption.argtypes = [RimeSessionId, c_char_p, Bool]
    lib.RimeSetOption.restype = Bool
    return lib


def read_menu(lib, sid):
    ctx = RimeContext()
    ctx.data_size = ctypes.sizeof(RimeContext) - 4
    if not lib.RimeGetContext(sid, byref(ctx)):
        raise RuntimeError("RimeGetContext 失败")
    try:
        candidates = []
        for i in range(ctx.menu.num_candidates):
            c = ctx.menu.candidates[i]
            candidates.append({
                "text": (c.text or b"").decode("utf-8", "replace"),
                "comment": (c.comment or b"").decode("utf-8", "replace"),
            })
        return {
            "page_size": ctx.menu.page_size,
            "page_no": ctx.menu.page_no,
            "candidates": candidates,
        }
    finally:
        lib.RimeFreeContext(byref(ctx))


def type_text(lib, sid, text):
    timings = []
    menu = {"page_size": 0, "candidates": []}
    for ch in text:
        started = time.perf_counter()
        if not lib.RimeSimulateKeySequence(sid, ch.encode("utf-8")):
            raise RuntimeError("SimulateKeySequence 失败: %r" % text)
        menu = read_menu(lib, sid)
        timings.append(round((time.perf_counter() - started) * 1000, 2))
    return menu, timings


def collect_log_errors(log_dir):
    errors = []
    if not os.path.isdir(log_dir):
        return errors
    for name in sorted(os.listdir(log_dir)):
        if not name.endswith(".log"):
            continue
        path = os.path.join(log_dir, name)
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            for lineno, line in enumerate(handle, 1):
                if "ERROR" in line:
                    errors.append("%s:%d: %s" % (name, lineno, line.strip()))
    return errors


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--rime-dll", required=True)
    parser.add_argument("--shared-dir", required=True)
    parser.add_argument("--user-dir", required=True)
    parser.add_argument("--schema", default="luna_pinyin_emoji")
    parser.add_argument("--input", action="append", default=[])
    parser.add_argument("--emoji-off-input", action="append", default=[])
    parser.add_argument("--out", default=None)
    args = parser.parse_args()

    log_dir = os.path.join(args.user_dir, "log")
    os.makedirs(log_dir, exist_ok=True)

    lib = load_lib(args.rime_dll)
    traits = RimeTraits()
    traits.data_size = ctypes.sizeof(RimeTraits) - 4
    traits.shared_data_dir = args.shared_dir.encode("utf-8")
    traits.user_data_dir = args.user_dir.encode("utf-8")
    traits.distribution_name = b"Weasel"
    traits.distribution_code_name = b"rime.weasel"
    traits.distribution_version = b"0.16.3"
    traits.app_name = b"rime.emojiplus.check"
    traits.min_log_level = 1
    traits.log_dir = log_dir.encode("utf-8")

    result = {
        "deploy_ok": False,
        "schema_selected": False,
        "current_schema": "",
        "page_size": None,
        "inputs": {},
        "emoji_off": {},
        "log_errors": [],
    }

    lib.RimeSetup(byref(traits))
    lib.RimeInitialize(byref(traits))
    session = 0
    try:
        result["deploy_ok"] = bool(lib.RimeStartMaintenance(True))
        lib.RimeJoinMaintenanceThread()
        session = lib.RimeCreateSession()
        if not session:
            raise RuntimeError("RimeCreateSession 失败")
        result["schema_selected"] = bool(lib.RimeSelectSchema(session, args.schema.encode("utf-8")))
        buf = ctypes.create_string_buffer(256)
        if lib.RimeGetCurrentSchema(session, buf, len(buf)):
            result["current_schema"] = buf.value.decode("utf-8", "replace")

        for text in args.input:
            menu, timings = type_text(lib, session, text)
            result["inputs"][text] = {"candidates": menu["candidates"], "timings_ms": timings}
            result["page_size"] = menu["page_size"]
            lib.RimeClearComposition(session)

        if args.emoji_off_input:
            lib.RimeSetOption(session, b"emoji_suggestion", 0)
            for text in args.emoji_off_input:
                lib.RimeClearComposition(session)
                menu, timings = type_text(lib, session, text)
                result["emoji_off"][text] = {"candidates": menu["candidates"], "timings_ms": timings}
            lib.RimeSetOption(session, b"emoji_suggestion", 1)

        result["log_errors"] = collect_log_errors(log_dir)
    finally:
        if session:
            lib.RimeDestroySession(session)
        lib.RimeFinalize()

    payload = json.dumps(result, ensure_ascii=False, indent=2)
    if args.out:
        with open(args.out, "w", encoding="utf-8") as handle:
            handle.write(payload + "\n")
    else:
        print(payload)


if __name__ == "__main__":
    main()
```

- [ ] **Step 3: 手工跑一次，确认部署与候选符合预期**

Run:

```bash
TMPD="$TEMP/rep-check-manual"
rm -rf "$TMPD" && mkdir -p "$TMPD"
powershell -NoProfile -ExecutionPolicy Bypass -File installer/install.ps1 -Modules emoji,english,symbols,page_size -RimeUserDir "$TMPD" -SkipDeploy -Quiet
py -3 tools/check_schema.py --rime-dll "E:/Software/weasel-0.16.3/rime.dll" --shared-dir "E:/Software/weasel-0.16.3/data" --user-dir "$TMPD" --input kafei --input hun --input hello --input he --input alpha --input zhegeyaowudeyaodaihenzhongyao --emoji-off-input kafei
```

Expected（关键字段）:
- `deploy_ok: true`、`schema_selected: true`、`current_schema: luna_pinyin_emoji`
- `page_size: 6`
- `kafei` 首选含 `咖啡`，前 3 个候选中出现 `☕`
- `hun` 前 6 个候选无 emoji
- `hello` 首选 `hello`
- `he` 首选为中文，第 6 个（下标 5）为 `he`
- `alpha` 首选 `α`
- 长句首选长度 ≥ 8，`timings_ms` 第 2 个之后都 < 100
- `emoji_off.kafei` 无 `☕`
- `log_errors: []`

如果 `page_size` 不是 6：这是回归，先查三处 —— 生成的 schema 里 `menu:` 是否为 2 空格缩进且紧跟 `page_size: 6`；安装是否真的写入了该 schema；临时 user dir 里是否还有别的 `default.custom.yaml` 覆盖。schema 内设定 `menu/page_size` 已单独实测生效（见 Global Constraints），不要改成全局 patch 绕过。

- [ ] **Step 4: 在 `tests/smoke.ps1` 追加部署测试**

在 `Test-Structural` 函数之后、`Test-Structural` 调用之前插入：

```powershell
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
    $pyArgs = if ($py.Name -eq 'py.exe' -or $py.Name -eq 'py') { @('-3') } else { @() }

    $cases = @(
        @{ Name = 'all'; Modules = @('emoji', 'english', 'symbols', 'page_size'); English = $true; Emoji = $true; Symbols = $true },
        @{ Name = 'emoji-only'; Modules = @('emoji', 'page_size'); English = $false; Emoji = $true; Symbols = $false }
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
        if ($case.Symbols) { $pyCli += @('--input', 'alpha') }
        if ($case.Emoji) { $pyCli += @('--emoji-off-input', 'kafei') }
        & $py.Source @pyArgs (Join-Path $repo 'tools/check_schema.py') @pyCli
        Assert-Equal 0 $LASTEXITCODE "$($case.Name) : check_schema.py 退出码"

        $r = Get-Content -Raw -Encoding UTF8 $outJson | ConvertFrom-Json
        Assert-True $r.deploy_ok "$($case.Name) : 部署成功"
        Assert-True $r.schema_selected "$($case.Name) : 选中方案"
        Assert-Equal 'luna_pinyin_emoji' $r.current_schema "$($case.Name) : 当前方案"
        Assert-Equal 6 $r.page_size "$($case.Name) : page_size = 6"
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
            Assert-Equal 'he' $he[5] "$($case.Name) : he 位于第 6 位"
        } else {
            Assert-True (-not ($hello -contains 'hello')) "$($case.Name) : 无 english 模块时没有 hello 候选"
        }

        if ($case.Symbols) {
            $alpha = Get-CandidateTexts $r.inputs.alpha
            Assert-Equal 'α' $alpha[0] "$($case.Name) : alpha 首选 α"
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
}
```

并把文件末尾改成：

```powershell
Test-Structural
Test-Deploy
Complete-Tests 'smoke'
```

注意：`$args`、`$input` 是 PowerShell 自动变量，上面代码已经避开（用 `$pyCli`）；新增代码不要用这两个名字。

- [ ] **Step 5: 加 BOM 并跑 smoke**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 tests/smoke.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
```

Expected: `smoke : 全部通过（…）`。
若 `he 位于第 6 位` 失败：打印该 case 的候选数组，确认 `en_rank` 是否把英文提到第 6 位（`page_size` 是否为 6、`english_words.lua` 是否装到 `lua/`）。
若 `kafei 首选含咖啡` 失败：确认模板里 `simplifier@emoji_suggestion` 在 `simplifier` 之前、`opencc/` 三个文件都在。

- [ ] **Step 6: 提交**

```bash
git add tools/check_schema.py tests/smoke.ps1
git commit -m "test: verify generated schemas by sandbox deploy"
```

---

### Task 6: 卸载器与安装/卸载往返测试

**Files:**
- Modify: `installer/lib.ps1`（末尾追加）
- Create: `installer/uninstall.ps1`、`installer/uninstall.bat`、`tests/uninstall.tests.ps1`

**Interfaces:**
- Consumes: Task 3/4 的全部函数与 manifest 格式。
- Produces: `Invoke-RimeEmojiPlusUninstall -RimeUserDir -WeaselDir -SkipDeploy -Force`（无返回值）；`uninstall.ps1` 退出码 0/1；`uninstall.bat` 双击入口。

- [ ] **Step 1: 写 `tests/uninstall.tests.ps1`（此时失败）**

```powershell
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
} finally {
    Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'uninstall'
```

- [ ] **Step 2: 运行确认失败**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/uninstall.tests.ps1`
Expected: `Invoke-RimeEmojiPlusUninstall` 不存在，退出码非 0。

- [ ] **Step 3: 在 `installer/lib.ps1` 末尾追加卸载逻辑**

```powershell
function Invoke-RimeEmojiPlusUninstall {
    param(
        [string]$RimeUserDir,
        [string]$WeaselDir,
        [switch]$SkipDeploy,
        [switch]$Force
    )
    if (-not $RimeUserDir) { $RimeUserDir = Find-RimeUserDir }
    if (-not $RimeUserDir -or -not (Test-Path -LiteralPath $RimeUserDir)) { throw '找不到 Rime 用户目录' }
    if (-not $SkipDeploy -and -not $WeaselDir) { $WeaselDir = Find-WeaselDir }
    if (-not $SkipDeploy -and -not $WeaselDir) { throw '找不到小狼毫安装目录（需包含 WeaselDeployer.exe）' }

    $manifest = Read-InstallManifest -RimeUserDir $RimeUserDir
    $knownFiles = @(
        'luna_pinyin_emoji.schema.yaml',
        'lua/emoji_rank.lua',
        'lua/en_rank.lua',
        'lua/english_words.lua',
        'easy_en.dict.yaml',
        'easy_en.schema.yaml',
        'symbols.dict.yaml',
        'opencc/emoji.json',
        'opencc/emoji_word.txt',
        'opencc/emoji_category.txt'
    )

    if ($manifest.Count -eq 0) {
        $present = @($knownFiles | Where-Object { Test-Path -LiteralPath (Join-Path $RimeUserDir $_) })
        if ($present.Count -eq 0) {
            Write-Host '没有找到 rime-emoji-plus 的安装记录，也没有本项目文件。'
        } else {
            Write-Host '未找到安装清单，将删除以下本项目文件：'
            foreach ($p in $present) { Write-Host "  $p" }
            if (-not $Force) {
                $answer = Read-Host '确认删除？输入 yes 继续'
                if ($answer -ne 'yes') { Write-Host '已取消。'; return }
            }
            foreach ($p in $present) { Remove-Item -LiteralPath (Join-Path $RimeUserDir $p) -Force }
        }
    } else {
        foreach ($rel in @($manifest.Keys)) {
            if ($rel -eq 'default.custom.yaml') { continue }
            $path = Join-Path $RimeUserDir $rel
            if ($manifest[$rel]) {
                $restored = Restore-FromBackup -RimeUserDir $RimeUserDir -RelativePath $rel
                if ($restored) { Write-Host "已恢复：$rel（来自 $(Split-Path -Leaf $restored)）" }
                else { Write-Host "警告：找不到 $rel 的备份，保留当前文件。" -ForegroundColor Yellow }
            } elseif (Test-Path -LiteralPath $path) {
                Remove-Item -LiteralPath $path -Force
                Write-Host "已删除：$rel"
            }
        }
    }

    $defaultPath = Join-Path $RimeUserDir 'default.custom.yaml'
    if (Test-Path -LiteralPath $defaultPath) {
        $text = Read-TextFileUtf8 -Path $defaultPath
        $newText = Update-SchemaListText -Text $text -SchemaId 'luna_pinyin_emoji' -Remove
        if ($newText -ne $text) { Write-TextFileNoBom -Path $defaultPath -Text $newText }
        if ($manifest.Contains('default.custom.yaml') -and -not $manifest['default.custom.yaml'] -and (Test-EmptyPatchSkeleton -Text $newText)) {
            Remove-Item -LiteralPath $defaultPath -Force
            Write-Host '已删除安装时新建的 default.custom.yaml'
        }
    }

    foreach ($dirName in @('lua', 'opencc')) {
        $dir = Join-Path $RimeUserDir $dirName
        if ((Test-Path -LiteralPath $dir) -and -not (Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $dir -Force
        }
    }
    $buildDir = Join-Path $RimeUserDir 'build'
    if (Test-Path -LiteralPath $buildDir) {
        Get-ChildItem -Path $buildDir -Filter 'luna_pinyin_emoji.*' -File -ErrorAction SilentlyContinue | Remove-Item -Force
        Get-ChildItem -Path $buildDir -Filter 'symbols.*' -File -ErrorAction SilentlyContinue | Remove-Item -Force
    }
    $manifestPath = Join-Path $RimeUserDir 'rime-emoji-plus.manifest'
    if (Test-Path -LiteralPath $manifestPath) { Remove-Item -LiteralPath $manifestPath -Force }

    if (-not $SkipDeploy) {
        Invoke-WeaselDeploy -WeaselDir $WeaselDir
        Restart-Weasel -WeaselDir $WeaselDir
    }
    Write-Host '卸载完成。backup-* 目录已保留，确认无误后可手工删除。' -ForegroundColor Green
}
```

- [ ] **Step 4: 写 `installer/uninstall.ps1`**

```powershell
#Requires -Version 5.1
param(
    [string]$RimeUserDir,
    [string]$WeaselDir,
    [switch]$SkipDeploy,
    [switch]$Force
)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

try {
    Invoke-RimeEmojiPlusUninstall -RimeUserDir $RimeUserDir -WeaselDir $WeaselDir -SkipDeploy:$SkipDeploy -Force:$Force
    exit 0
} catch {
    Write-Host ''
    Write-Host "卸载失败：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
```

- [ ] **Step 5: 写 `installer/uninstall.bat`（纯 ASCII）**

```bat
@echo off
chcp 65001 >nul
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
```

- [ ] **Step 6: 加 BOM 并跑测试**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 installer/lib.ps1 installer/uninstall.ps1 tests/uninstall.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/uninstall.tests.ps1
```

Expected: `uninstall : 全部通过（…）`。

- [ ] **Step 7: 提交**

```bash
git add installer/lib.ps1 installer/uninstall.ps1 installer/uninstall.bat tests/uninstall.tests.ps1
git commit -m "feat: add uninstaller with roundtrip test"
```

---

### Task 7: README、CHANGELOG 与文档检查

**Files:**
- Create: `README.md`、`CHANGELOG.md`、`tests/docs.tests.ps1`

**Interfaces:**
- Consumes: Task 5 的实际候选输出（用于候选示例表）。
- Produces: 中文 README（功能、安装、卸载、使用、FAQ、授权），`tests/docs.tests.ps1`。

- [ ] **Step 1: 先取一份真实候选输出**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1 2>&1 | head -5
TMPD="$TEMP/rep-readme"
rm -rf "$TMPD" && mkdir -p "$TMPD"
powershell -NoProfile -ExecutionPolicy Bypass -File installer/install.ps1 -Modules emoji,english,symbols,page_size -RimeUserDir "$TMPD" -SkipDeploy -Quiet
py -3 tools/check_schema.py --rime-dll "E:/Software/weasel-0.16.3/rime.dll" --shared-dir "E:/Software/weasel-0.16.3/data" --user-dir "$TMPD" --input kafei --input he --input hello --input alpha --out "$TMPD/readme.json"
py -3 -c "import json,io; d=json.load(io.open(r'$TMPD/readme.json',encoding='utf-8')); [print(k, '|', '、'.join(c['text'] for c in v['candidates'])) for k,v in d['inputs'].items()]"
```

把输出记下来，用于下一步的候选示例表。若与下表的“预期”不一致，以实际输出为准修改表内容。

- [ ] **Step 2: 写 `README.md`**

````markdown
# rime-emoji-plus

给 Windows 小狼毫（Weasel）的一键增强包：**emoji 候选**、**英文单词混输**、
**符号短语**，以及 6 个候选的翻页宽度。安装为独立方案
「朙月拼音·Emoji」（`luna_pinyin_emoji`），不修改你现有的任何方案、
词库或 `custom_phrase.txt`。

## 功能

| 输入 | 效果 |
|---|---|
| `kafei` | 咖啡 ☕️ 紧随首选；`hun` 这类单字词不会乱加 emoji |
| `hello` | `hello` 直接作为首选；`he` 打中文时 `he` 在候选第 6 位，不抢首选 |
| `alpha` | α 首选（还有 ℃、≈、±、√、→、× 等，见下） |
| 长句 | 首选中文长句，每键输入开销与页大小成正比（实测 < 20 ms） |

emoji 候选只在**首选是多字词**时出现，且可以用方案开关
`emoji_suggestion` 随时关掉（F4 菜单里切换）。

### 符号短语编码

`alpha`→α、`beta`→β、`gamma`→γ、`delta`→δ、`theta`→θ、`lambda`→λ、
`micro`→μ、`deg`→°、`degc`→℃、`pm`→±、`approx`→≈、`sqrt`→√、
`arrow`→→、`times`→×

## 安装

1. 打开 [Releases](https://github.com/sparrowslake/rime-emoji-plus/releases)
   下载最新的 `rime-emoji-plus-v1.0.0.zip`（GitHub 用户名如与链接不符，以
   Release 页面为准）。
2. 解压到任意目录（例如 `D:\rime-emoji-plus`）。
3. 双击 `installer\install.bat`，按提示选择功能（直接回车 = 全装）。
4. 安装器会备份、复制文件、部署并重启小狼毫。
5. 按 **F4** 或 **Ctrl+`** 打开方案选单，选择「朙月拼音·Emoji」。

要求：Windows 10/11 + 小狼毫 0.16.x（自带 librime-lua）。

卸载：双击 `installer\uninstall.bat`。安装前已存在的同名文件会从
`Rime\backup-*` 恢复；`backup-*` 目录会保留，确认无误后可手工删除。

## 使用

- 方案切换：F4 / Ctrl+`。
- emoji 开关：F4 菜单里勾选 `emoji_suggestion`，或使用方案开关快捷键。
- 候选数是 6；想改：编辑 `%APPDATA%\Rime\luna_pinyin_emoji.schema.yaml`
  里的 `menu/page_size` 后重新部署，或卸载后重装时取消「候选数 6」。

## 模块

安装时可选，两两独立：

- **emoji**：`lua/emoji_rank.lua` + `data/opencc/emoji.json`
  （同目录还有 `emoji_word.txt`、`emoji_category.txt`）
- **english**：`lua/en_rank.lua` + `data/english_words.lua`
  （安装到用户目录的 `lua/`）+ `data/easy_en.dict.yaml` +
  `data/easy_en.schema.yaml`
- **symbols**：`data/symbols.dict.yaml`（符号短语，独立翻译器，
  不影响你自己的 `custom_phrase.txt`）
- **page_size**：schema 内 `menu/page_size: 6`

## 常见问题

**emoji 显示成黑白或方块？** Windows 10+ 自带 Segoe UI Emoji；若系统
字体缺失，可安装 Noto Color Emoji。

**英文候选不出来？** 确认安装时选了 english 模块，并在
`%APPDATA%\Rime\build\` 里能看到 `easy_en.*` 编译产物；然后重新部署。

**我自己改过上游 `luna_pinyin` 方案怎么办？** 本方案用
`__include: luna_pinyin_simp.schema:/` 继承你机器上的上游方案，
所以会跟随你的上游改动；如遇异常，先恢复官方 `luna_pinyin` /
`luna_pinyin_simp` 方案。

**卸载后方案列表里还有？** 卸载器会删除 `default.custom.yaml` 里的
`luna_pinyin_emoji` 条目；若你手工改过该文件导致删除失败，按提示
手工删掉那一行即可。

## 开发与测试

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/assets.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/lib.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/install.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/uninstall.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/smoke.ps1
```

`tests/smoke.ps1` 会用 `tools/check_schema.py` 在**临时用户目录**里
调用 `rime.dll` 真实部署并抓候选（需要 Python 3，小狼毫已安装），
不会碰你的真实配置。

## 授权

本项目代码与 `data/symbols.dict.yaml`：MIT（见 `LICENSE`）。
`data/opencc/emoji.json`、`data/opencc/emoji_word.txt`、
`data/opencc/emoji_category.txt`、`data/easy_en.dict.yaml`、
`data/easy_en.schema.yaml`、`data/english_words.lua`、
`schema/luna_pinyin_emoji.schema.yaml`：LGPL-3.0，来源与修改说明见
`THIRD_PARTY_NOTICES.md`。

## 致谢

[rime-emoji](https://github.com/rime/rime-emoji)、
[rime-easy-en](https://github.com/BlindingDark/rime-easy-en)、
[Rime](https://rime.im/)、
[Weasel](https://github.com/rime/weasel)。
````

- [ ] **Step 3: 写 `CHANGELOG.md`**

```markdown
# 更新记录

## 1.0.0 (2026-11-28)

首个公开发布。

- emoji 候选：只给首选多字词附 emoji（`kafei` → 咖啡 ☕️），
  方案内可开关。
- 英文混输：本地 easy_en 词库 + `en_rank` 过滤器，英文候选落在
  第一页末位（`hello` 首选，`he` 不抢中文首选）。
- 符号短语：`alpha` → α 等 14 个符号，独立翻译器，
  不影响用户自己的 `custom_phrase.txt`。
- 候选数 6（可关闭）。
- Windows 小狼毫一键安装 / 卸载，安装前自动备份，按清单精确恢复。
- 两个 Lua 过滤器为惰性流式实现，长句输入每键 < 20 ms。
```

- [ ] **Step 4: 写 `tests/docs.tests.ps1`**

```powershell
. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot

$readme = Read-TextFileUtf8 -Path (Join-Path $repo 'README.md')
foreach ($heading in @('## 功能', '## 安装', '## 使用', '## 模块', '## 常见问题', '## 授权')) {
    Assert-True ($readme.Contains($heading)) "README 含小节「$heading」"
}
foreach ($needle in @('install.bat', 'uninstall.bat', 'luna_pinyin_emoji', 'MIT', 'LGPL-3.0')) {
    Assert-True ($readme.Contains($needle)) "README 提及 $needle"
}

$changelog = Read-TextFileUtf8 -Path (Join-Path $repo 'CHANGELOG.md')
Assert-True ($changelog -match '(?m)^## 1\.0\.0') 'CHANGELOG 含 1.0.0'

$third = Read-TextFileUtf8 -Path (Join-Path $repo 'THIRD_PARTY_NOTICES.md')
foreach ($url in @('https://github.com/rime/rime-emoji', 'https://github.com/BlindingDark/rime-easy-en')) {
    Assert-True ($third.Contains($url)) "THIRD_PARTY 含来源 $url"
}
foreach ($lic in @('data/licenses/rime-emoji.LICENSE', 'data/licenses/rime-easy-en.LICENSE')) {
    Assert-True ($third.Contains($lic)) "THIRD_PARTY 指向 $lic"
}

$paths = [regex]::Matches($readme, '`((?:installer|lua|data|schema|tests|tools)/[A-Za-z0-9_./-]+)`') |
    ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
foreach ($p in $paths) {
    Assert-True (Test-Path -LiteralPath (Join-Path $repo $p)) "README 提到的路径存在：$p"
}

Complete-Tests 'docs'
```

- [ ] **Step 5: 加 BOM 并跑测试**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 tests/docs.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/docs.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/assets.ps1
```

Expected: `docs : 全部通过`；`assets` 仍全绿（新增的 README 不影响）。

- [ ] **Step 6: 提交**

```bash
git add README.md CHANGELOG.md tests/docs.tests.ps1
git commit -m "docs: add README and changelog"
```

---

### Task 8: Release 打包

**Files:**
- Create: `pack.ps1`、`tests/pack.tests.ps1`

**Interfaces:**
- Consumes: 仓库静态内容、schema 模板里的 `version`。
- Produces: `pack.ps1 [-Version <string>] [-OutDir <string>]` → `dist/rime-emoji-plus-v<version>.zip`（zip 内顶层目录 `rime-emoji-plus/`，条目名用 `/`）。

- [ ] **Step 1: 写 `tests/pack.tests.ps1`（此时失败）**

```powershell
. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot

$outDir = Join-Path $env:TEMP ("rep-pack-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'pack.ps1') -Version '1.0.0' -OutDir $outDir
    Assert-Equal 0 $LASTEXITCODE 'pack.ps1 退出码 0'
    $zip = Join-Path $outDir 'rime-emoji-plus-v1.0.0.zip'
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
        'rime-emoji-plus/data/opencc/emoji.json',
        'rime-emoji-plus/data/licenses/rime-emoji.LICENSE'
    )
    foreach ($m in $must) { Assert-True ($names -contains $m) "zip 含 $m" }

    Assert-Equal 0 @($names | Where-Object { $_ -like 'rime-emoji-plus/tests/*' }).Count 'zip 不含 tests'
    Assert-Equal 0 @($names | Where-Object { $_ -like 'rime-emoji-plus/tools/*' }).Count 'zip 不含 tools'
    Assert-Equal 0 @($names | Where-Object { $_ -like '*/.git*' }).Count 'zip 不含 git 元数据'
    Assert-True ((Get-Item -LiteralPath $zip).Length -gt 1000000) 'zip 大于 1MB（文本词库压缩比高）'
} finally {
    Remove-Item -LiteralPath $outDir -Recurse -Force -ErrorAction SilentlyContinue
}

Complete-Tests 'pack'
```

- [ ] **Step 2: 运行确认失败**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tests/pack.tests.ps1`
Expected: `pack.ps1` 不存在或退出码非 0。

- [ ] **Step 3: 写 `pack.ps1`**

```powershell
#Requires -Version 5.1
param(
    [string]$Version,
    [string]$OutDir
)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

$template = Join-Path $repo 'schema/luna_pinyin_emoji.schema.yaml'
if (-not $Version) {
    $templateText = [System.IO.File]::ReadAllText($template, [System.Text.Encoding]::UTF8)
    if ($templateText -match '(?m)^\s*version:\s*"([^"]+)"') { $Version = $Matches[1] }
    else { throw '无法从 schema 模板读取版本号，请用 -Version 指定' }
}
if (-not $OutDir) { $OutDir = Join-Path $repo 'dist' }
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

$stage = Join-Path $env:TEMP ("rep-pack-stage-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$root = Join-Path $stage 'rime-emoji-plus'
New-Item -ItemType Directory -Path $root -Force | Out-Null
try {
    foreach ($dirName in @('installer', 'schema', 'lua', 'data')) {
        Copy-Item -Path (Join-Path $repo $dirName) -Destination $root -Recurse -Force
    }
    foreach ($fileName in @('README.md', 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'CHANGELOG.md')) {
        Copy-Item -Path (Join-Path $repo $fileName) -Destination $root -Force
    }

    $zip = Join-Path $OutDir "rime-emoji-plus-v$Version.zip"
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }

    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $stream = [System.IO.File]::Open($zip, [System.IO.FileMode]::Create)
    try {
        $archive = New-Object System.IO.Compression.ZipArchive($stream, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($file in @(Get-ChildItem -Path $root -Recurse -File)) {
                $rel = $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
                $entry = $archive.CreateEntry($rel, [System.IO.Compression.CompressionLevel]::Optimal)
                $entryStream = $entry.Open()
                try {
                    $fileStream = [System.IO.File]::OpenRead($file.FullName)
                    try { $fileStream.CopyTo($entryStream) } finally { $fileStream.Dispose() }
                } finally {
                    $entryStream.Dispose()
                }
            }
        } finally {
            $archive.Dispose()
        }
    } finally {
        $stream.Dispose()
    }
    Write-Host "已生成：$zip"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}
```

- [ ] **Step 4: 加 BOM 并跑打包测试**

Run:

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File tools/set-bom.ps1 pack.ps1 tests/pack.tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests/pack.tests.ps1
```

Expected: `pack : 全部通过（…）`；zip 实测约 1.6 MB（词库文本压缩比约 4:1）。

- [ ] **Step 5: 跑一遍全部测试**

Run:

```bash
for t in assets lib.tests install.tests uninstall.tests smoke docs.tests pack.tests; do echo "=== $t ==="; powershell -NoProfile -ExecutionPolicy Bypass -File "tests/$t.ps1" || echo "!!! $t FAILED"; done
```

Expected: 每个脚本末尾都是「全部通过」。若 `smoke` 因本机 Weasel 正在运行导致代理端口/userdb 差异而波动，确认失败项是否仅限候选位置断言；结构测试必须全绿。

- [ ] **Step 6: 提交**

```bash
git add pack.ps1 tests/pack.tests.ps1
git commit -m "build: add release packaging"
```

---

### Task 9: 发布到 GitHub（每步单独确认）

**Files:**
- 无新增代码；可能修改 `README.md` 的 Release 链接。

**Interfaces:**
- Consumes: `dist/rime-emoji-plus-v1.0.0.zip`、`CHANGELOG.md`、仓库 git 历史。
- Produces: GitHub 公开仓库 + `v1.0.0` Release（含 zip）。

- [ ] **Step 1: 只读检查（可直接执行）**

Run:

```bash
git config user.name; git config user.email
command -v gh || echo 'gh: 未安装'
git status --short
git log --oneline -5
```

Expected: 身份为 `sparrowslake <sparrowslake@gmail.com>`；工作区干净；最近提交是本计划的 8 个实现提交。

- [ ] **Step 2: 【需要用户确认】安装 GitHub CLI**

Run:

```bash
winget install --id GitHub.cli -e --accept-source-agreements --accept-package-agreements
```

装完后开新终端或 `export PATH="$PATH:/c/Program Files/GitHub CLI"`，`gh --version` 应输出 2.x。

- [ ] **Step 3: 【需要用户确认】登录 GitHub**

Run:

```bash
export HTTPS_PROXY=http://127.0.0.1:7897
gh auth login --hostname github.com --git-protocol https --web
gh auth status
```

Expected: `Logged in to github.com account <login>`。把 `<login>` 记下来。

- [ ] **Step 4: 核对 README 里的仓库链接**

Run:

```bash
gh api user -q .login
```

若输出不是 `sparrowslake`，把 `README.md` 里的
`https://github.com/sparrowslake/rime-emoji-plus/releases` 改成实际登录名，
然后：

```bash
git add README.md
git commit -m "docs: fix release link"
```

- [ ] **Step 5: 【需要用户确认】创建公开仓库并推送**

Run:

```bash
gh repo create rime-emoji-plus --public --source . --remote origin --push
```

Expected: 输出仓库 URL，`git remote -v` 显示 `origin`。

- [ ] **Step 6: 【需要用户确认】打 tag 并创建 Release**

Run:

```bash
git tag v1.0.0
git push origin v1.0.0
gh release create v1.0.0 "dist/rime-emoji-plus-v1.0.0.zip" --title "rime-emoji-plus v1.0.0" --notes-file CHANGELOG.md
```

- [ ] **Step 7: 验证 Release**

Run:

```bash
gh release view v1.0.0 --json url,assets -q '.url, (.assets[].name + " " + (.size|tostring))'
```

Expected: 输出 Release URL 与 `rime-emoji-plus-v1.0.0.zip` 及其大小（> 1000000）。

- [ ] **Step 8: 收尾清单（需要用户配合）**

- 在真机上按 README 的「安装」步骤跑一遍 `install.bat`，按 spec §7.2 手工验收表逐项确认（`kafei` / `hun` / `alpha` / `hello` / `he` / 长句 / 关闭 emoji 后）。
- 如需截图：截取 `kafei`、`he`、`alpha` 三个候选窗口，提交到 `docs/screenshots/` 并在 README 顶部引用（可选，不阻塞 1.0.0 发布）。
- 告诉用户 Release 地址，确认 zipped 包能下载安装后即完成。
