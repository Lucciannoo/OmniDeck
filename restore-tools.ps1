[CmdletBinding(DefaultParameterSetName='Archive')]
param(
    [Parameter(Mandatory=$true, ParameterSetName='Archive', Position=0)][string]$Archive,
    [Parameter(Mandatory=$true, ParameterSetName='Installed')][switch]$Installed,
    [Parameter(Mandatory=$true, ParameterSetName='Download')][switch]$Download
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Join-Path $PSScriptRoot 'tools'
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
[void][System.IO.Directory]::CreateDirectory($stage)
try {
    $zip = $null
    if ($Download) {
        # Only the allowlisted tools and runtime are restored, never the upstream app.
        $Archive = Join-Path $stage 'runtime.zip'
        $url = 'https://github.com/noqter/QUANT/releases/download/v1.26.0/QUANT-1.26.0-Windows-x64.zip'
        curl.exe --fail --silent --show-error --location --retry 2 --output $Archive $url
        if ($LASTEXITCODE -ne 0) {throw 'Failed to download the runtime archive.'}
        if ((Get-FileHash -LiteralPath $Archive).Hash -ne '54803666785312f40fde3a0e9451b9b988e8b4bde785c15583e18433b43708f3') {
            throw 'Unexpected runtime archive checksum.'
        }
    }
    if ($Installed) {
        $source = Join-Path $env:LOCALAPPDATA 'Programs\OmniDeck'
        if (!(Test-Path -LiteralPath $source -PathType Container)) {
            $source = Join-Path $env:LOCALAPPDATA 'Programs\QUANT'
        }
        if (!(Test-Path -LiteralPath $source -PathType Container)) {throw 'No matching installation. Use -Download.'}
    } else {
        $zip = [System.IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $Archive).FullName)
    }
    $files = @{}
    try {
        foreach ($line in Get-Content -LiteralPath (Join-Path $PSScriptRoot 'tools.sha256'),(Join-Path $PSScriptRoot 'runtime.sha256')) {
            if ($line -notmatch '^([0-9a-f]{64})  ([a-z0-9_-]+\.(dll|exe|onnx))$') { throw 'Invalid manifest' }
            $name = $Matches[2]
            $hash = $Matches[1]
            $isRuntime = $name -in @('msvcp140.dll','msvcp140_1.dll','vcruntime140.dll','vcruntime140_1.dll')
            $relative = if ($isRuntime) { $name } else { "tools/$name" }
            $files[$name] = Join-Path $PSScriptRoot $relative
            $target = Join-Path $stage $name
            if ($Installed) {
                [System.IO.File]::Copy((Join-Path $source $relative),$target)
            } else {
                $entry = $zip.GetEntry("OmniDeck/$relative")
                if (!$entry) { $entry = $zip.GetEntry("QUANT/$relative") }
                if (!$entry -or $entry.Length -gt 200MB) {throw "Missing or invalid $name"}
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target)
            }
            if ((Get-FileHash -LiteralPath $target).Hash -ne $hash) {throw "Hash mismatch: $name"}
        }
    } finally { if ($zip) { $zip.Dispose() } }
    [void][System.IO.Directory]::CreateDirectory($root)
    foreach ($name in $files.Keys) {
        $dest = $files[$name]
        if (Test-Path -LiteralPath $dest) {
            if ((Get-FileHash -LiteralPath $dest).Hash -ne (Get-FileHash -LiteralPath (Join-Path $stage $name)).Hash) {
                throw "Existing file differs. Back it up first: $dest"
            }
        }
    }
    foreach ($name in $files.Keys) {
        $dest = $files[$name]
        if (!(Test-Path -LiteralPath $dest)) { [System.IO.File]::Copy((Join-Path $stage $name),$dest) }
    }
    Write-Output "OmniDeck runtime verified ($($files.Count) files)."
} finally {
    foreach ($item in Get-ChildItem -LiteralPath $stage -File) { Remove-Item -LiteralPath $item.FullName }
    [System.IO.Directory]::Delete($stage)
}
