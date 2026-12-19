param(
    [Parameter(Mandatory)][string]$ExportFile
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $ExportFile)) {
    Write-Output "Export file not found: $ExportFile"
    exit 1
}

$aggregateDir = Join-Path $env:USERPROFILE '.claude\router-data'
$aggregateFile = Join-Path $aggregateDir 'aggregate.jsonl'
[System.IO.Directory]::CreateDirectory($aggregateDir) | Out-Null

$bytes = [System.Text.Encoding]::UTF8.GetBytes((Resolve-Path $ExportFile).Path)
$hash = ([System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
$sourceHash = $hash.Substring(0, 12)

$records = Get-Content -LiteralPath $ExportFile
$imported = 0
foreach ($line in $records) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $obj = $line | ConvertFrom-Json
    $obj | Add-Member -NotePropertyName 'source_hash' -NotePropertyValue $sourceHash -Force
    $tagged = $obj | ConvertTo-Json -Depth 6 -Compress
    [System.IO.File]::AppendAllText($aggregateFile, $tagged + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
    $imported++
}

Write-Output "Imported $imported records from $ExportFile (source: $sourceHash)"
Write-Output "Aggregate file: $aggregateFile"
