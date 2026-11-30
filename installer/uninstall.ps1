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
