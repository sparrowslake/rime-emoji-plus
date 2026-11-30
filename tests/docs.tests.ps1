. "$PSScriptRoot/_common.ps1"
$repo = Split-Path -Parent $PSScriptRoot
. "$repo/installer/lib.ps1"

$readme = Read-TextFileUtf8 -Path (Join-Path $repo 'README.md')
foreach ($heading in @('## 功能', '## 安装', '## 使用', '## 模块', '## 常见问题', '## 授权')) {
    Assert-True ($readme.Contains($heading)) "README 含小节「$heading」"
}
foreach ($needle in @('install.bat', 'uninstall.bat', 'luna_pinyin_emoji', 'MIT', 'LGPL-3.0')) {
    Assert-True ($readme.Contains($needle)) "README 提及 $needle"
}

$changelog = Read-TextFileUtf8 -Path (Join-Path $repo 'CHANGELOG.md')
Assert-True ($changelog -match '(?m)^## 1\.1\.0') 'CHANGELOG 含 1.1.0'
Assert-True ($changelog -match '(?m)^## 1\.0\.1') 'CHANGELOG 含 1.0.1'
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
