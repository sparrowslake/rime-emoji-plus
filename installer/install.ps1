#Requires -Version 5.1
param(
    [string[]]$Modules,
    [string[]]$BaseSchemas,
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
    if ($PSBoundParameters.ContainsKey('BaseSchemas')) { $invoke['BaseSchemas'] = $BaseSchemas }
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
