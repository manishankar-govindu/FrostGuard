$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$repoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Join-Path $repoRoot "backend"
$zipPath = Join-Path $repoRoot "frostguard-lambda.zip"

$fileNames = @(
    "lambda_function.py",
    "detector.py",
    "rules.py"
)

if (Test-Path $zipPath) {
    Remove-Item $zipPath -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($name in $fileNames) {
        $src = Join-Path $backendDir $name
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $src, $name) | Out-Null
    }
}
finally {
    $zip.Dispose()
}

$readZip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    Write-Host "Contents of frostguard-lambda.zip:"
    $readZip.Entries | ForEach-Object { Write-Host " - $($_.FullName) ($($_.Length) bytes)" }
}
finally {
    $readZip.Dispose()
}
