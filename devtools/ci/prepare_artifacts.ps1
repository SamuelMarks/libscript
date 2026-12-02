# ## Overview
# Validates generated installer artifact packages and produces cryptographic
# SHA256 checksums (.sha256) using PowerShell.
#
# ## Usage
# .\devtools\ci\prepare_artifacts.ps1 <artifact_path> [artifact_path...]

<#
.SYNOPSIS
Validates artifact files and produces companion .sha256 checksum files.
#>

$ErrorActionPreference = "Stop"

# ## Show-Help
# Displays usage instructions and supported command-line options.
function Show-Help {
    Write-Host "Usage: prepare_artifacts.ps1 <artifact_path> [artifact_path...]"
    Write-Host "Validates artifact files and produces companion .sha256 checksum files."
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  --help, -h, /?, -?  Show this help message."
}

if ($args -contains "--help" -or $args -contains "-h" -or $args -contains "/?" -or $args -contains "-?") {
    Show-Help
    exit 0
}

if ($args.Count -lt 1) {
    Write-Error "No artifact paths specified."
    Show-Help
    exit 1
}

# ## Prepare-SingleArtifact
# Verifies target artifact file exists and produces companion .sha256 file.
function Prepare-SingleArtifact {
    param(
        [string]$ArtifactPath
    )

    if (-not (Test-Path -LiteralPath $ArtifactPath)) {
        Write-Error "Artifact not found: $ArtifactPath"
        return $false
    }

    $item = Get-Item -LiteralPath $ArtifactPath
    if ($item.Length -eq 0 -or $item.Length -lt 1024) {
        Write-Error "[FAIL] Artifact file is empty or abnormally small ($($item.Length) bytes < 1 KB): $ArtifactPath"
        return $false
    }
    if ($item.Name -match '(?i)offline.*\.(msi|pkg|dmg)$' -and $item.Length -lt 1048576) {
        Write-Error "[FAIL] Offline installer artifact is abnormally small ($($item.Length) bytes < 1 MB): $ArtifactPath"
        return $false
    }
    if ($item.Extension -match '(?i)^\.(pkg|dmg)$') {
        $ValCmd = Join-Path (Split-Path -Parent $PSScriptRoot) "audit\pkg_dmg_validation.cmd"
        if (Test-Path -LiteralPath $ValCmd) {
            & $ValCmd $ArtifactPath
            if ($LASTEXITCODE -ne 0) {
                return $false
            }
        }
    }
    if ($item.Extension -match '(?i)^\.(deb|rpm|apk)$') {
        $ValLinuxCmd = Join-Path (Split-Path -Parent $PSScriptRoot) "audit\linux_pkg_validation.cmd"
        if (Test-Path -LiteralPath $ValLinuxCmd) {
            & $ValLinuxCmd $ArtifactPath
            if ($LASTEXITCODE -ne 0) {
                return $false
            }
        }
    }

    $hash = (Get-FileHash -LiteralPath $ArtifactPath -Algorithm SHA256).Hash.ToLower()
    $fileName = $item.Name
    $shaPath = "$ArtifactPath.sha256"

    "$hash  $fileName" | Out-File -FilePath $shaPath -Encoding ascii
    Write-Host "Successfully generated: $fileName ($($item.Length) bytes)"
    Write-Host "SHA256 for $($fileName): $hash"
    return $true
}

$hasErrors = $false
foreach ($arg in $args) {
    $ok = Prepare-SingleArtifact -ArtifactPath $arg
    if (-not $ok) {
        $hasErrors = $true
    }
}

if ($hasErrors) {
    exit 1
}
exit 0
