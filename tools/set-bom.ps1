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
