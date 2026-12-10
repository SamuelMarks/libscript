# ## Overview
# Option A proforma PowerShell stub for opam (unsupported natively on Windows).
#
# ## Usage
# Exits with status 86 on Windows hosts.

$ErrorActionPreference = "Stop"

Write-Host "opam is not supported natively on Windows."
exit 86
