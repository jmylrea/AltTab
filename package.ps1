Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$addonRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$tocPath = Join-Path $addonRoot "AltTab.toc"
$version = "0.1.0"
if (Test-Path $tocPath) {
    $m = Select-String -Path $tocPath -Pattern "^##\s*Version:\s*(.+)$" | Select-Object -First 1
    if ($m) { $version = $m.Matches[0].Groups[1].Value.Trim() }
}

$outDir = Join-Path $addonRoot "Releases"
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$zipPath = Join-Path $outDir ("AltTab-" + $version + ".zip")
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

$includeFiles = @(
    "AltTab.toc",
    "Bindings.xml",
    "LICENSE",
    "README.md",
    "Core.lua",
    "Theme.lua",
    "Scanner.lua",
    "Tooltip.lua",
    "UI/Shell.lua",
    "UI/PageOverview.lua",
    "UI/PageCharacters.lua",
    "UI/PageEquipment.lua",
    "UI/PageReputations.lua",
    "UI/PageMilestones.lua",
    "UI/PageAttune.lua",
    "UI/PageFishTab.lua",
    "UI/PageSearch.lua",
    "UI/PageLockouts.lua",
    "UI/PageSettings.lua"
)

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($rel in $includeFiles) {
        $fullPath = Join-Path $addonRoot ($rel -replace "/", "\")
        if (-not (Test-Path $fullPath)) {
            throw "Missing expected addon file: $rel"
        }
        $entryName = "AltTab/" + $rel
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $fullPath, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $zip.Dispose()
}

Write-Output "Created clean CurseForge archive: $zipPath"
$verify = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    Write-Output ("Entries (" + $verify.Entries.Count + "):")
    foreach ($e in $verify.Entries) {
        Write-Output ("  " + $e.FullName)
    }
} finally {
    $verify.Dispose()
}
