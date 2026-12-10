# ## Overview
# Option A proforma PowerShell stub for flatpak (unsupported natively on Windows).
#
# ## Usage
# Exits with status 86 on Windows hosts.

$ErrorActionPreference = "Stop"

Write-Host "flatpak is not supported natively on Windows."
exit 86
