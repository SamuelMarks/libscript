# ## Overview
# Option A proforma PowerShell stub for emerge (unsupported natively on Windows).
#
# ## Usage
# Exits with status 86 on Windows hosts.

$ErrorActionPreference = "Stop"

Write-Host "emerge is not supported natively on Windows."
exit 86
