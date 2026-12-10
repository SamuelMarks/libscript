# ## Overview
# Option A proforma PowerShell stub for pkg (unsupported natively on Windows).
#
# ## Usage
# Exits with status 86 on Windows hosts.

$ErrorActionPreference = "Stop"

Write-Host "pkg is not supported natively on Windows."
exit 86
