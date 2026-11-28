# 未处理错误立即终止测试脚本，避免部分检查甚至 0 项检查仍显示全绿
$ErrorActionPreference = 'Stop'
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
        if ($_.Exception -is [System.Management.Automation.CommandNotFoundException]) { throw }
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
    if ($script:Checks -eq 0) {
        Write-Host "$Name : 没有执行任何检查（0 项）" -ForegroundColor Red
        exit 1
    }
    if ($script:Failures -gt 0) {
        Write-Host "$Name : $($script:Failures) 项失败 / 共 $($script:Checks) 项" -ForegroundColor Red
        exit 1
    }
    Write-Host "$Name : 全部通过（$($script:Checks) 项）" -ForegroundColor Green
    exit 0
}
