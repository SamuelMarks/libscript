# ## Overview
# Option A proforma PowerShell stub for dnf (unsupported natively on Windows).
#
# ## Usage
# Exits with status 86 on Windows hosts.

$ErrorActionPreference = "Stop"

Write-Host "dnf is not supported natively on Windows."
exit 86
