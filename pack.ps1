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
