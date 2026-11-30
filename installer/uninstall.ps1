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
    Write-Host '提示：安装时的备份位于 Rime 用户目录下的 backup-* 文件夹，可手工复制回原位置。'
    exit 1
}
