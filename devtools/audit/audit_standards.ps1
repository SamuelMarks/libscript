# ## Overview
# Audits codebase and staged files for adherence to LibScript engineering standards:
# - POSIX /bin/sh usage and canonical THIS_FILE preamble
# - Windows batch script parity (.cmd / .bat)
# - No evil eval usage
# - Idempotency patterns
# - 100% doc block coverage (## Overview and ## Usage)
#
# ## Usage
# Execute via PowerShell:
#   powershell.exe -File devtools\audit\audit_standards.ps1 [--all | --staged]

<#
.SYNOPSIS
PowerShell standards auditor for LibScript.
#>

$ErrorActionPreference = "Stop"

# ## Show-Help
# Displays help instructions for the audit script.
function Show-Help {
    Write-Host "Usage: audit_standards.ps1 [--all | --staged | <file>...]"
    Write-Host "Audits files for adherence to LibScript engineering standards."
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  --all               Audit all tracked script files in repository."
    Write-Host "  --staged            Audit git-staged files (default if no files given)."
    Write-Host "  --help, -h, /?, -?  Show this help message."
}

if ($args -contains "--help" -or $args -contains "-h" -or $args -contains "/?" -or $args -contains "-?") {
    Show-Help
    exit 0
}

$origPwd = (Get-Location).Path
$rootDir = if ($env:ROOT_DIR) { Resolve-Path $env:ROOT_DIR } else { Resolve-Path (Join-Path $PSScriptRoot '..\..') }
Set-Location $rootDir

$errorsCount = 0

# ## Log-Violation
# Logs an engineering standard failure.
function Log-Violation {
    param(
        [string]$File,
        [string]$Rule,
        [string]$Details
    )
    [Console]::Error.WriteLine("[STANDARDS VIOLATION] [$Rule] $File`: $Details")
    $script:errorsCount++
}

# ## Test-ExcludedPath
# Checks whether a path should be omitted from standards checks.
function Test-ExcludedPath {
    param([string]$Path)
    $normalized = $Path.Replace([char]92, [char]47)
    if ($normalized -match '(^|/)(\.git|gen|cache|tmp|tests_tmp|node_modules|\.vagrant|\.venv|venv|dist|build|\.angular|\.gradle)/') {
        return $true
    }
    return $false
}

# ## Find-UnquotedHeredoc
# Extracts a shell heredoc delimiter only when << occurs outside quotes and shell comments.
function Find-UnquotedHeredoc {
    param([string]$Line)
    $sq = $false
    $dq = $false
    $len = $Line.Length
    for ($i = 0; $i -lt $len; $i++) {
        $c = $Line[$i]
        if ($sq) {
            if ($c -eq [char]39) { $sq = $false }
            continue
        }
        if ($dq) {
            if ($c -eq [char]92) { $i++; continue }
            if ($c -eq [char]34) { $dq = $false }
            continue
        }
        if ($c -eq [char]35 -and ($i -eq 0 -or $Line[$i - 1] -match '[\s;|&()]')) { break }
        if ($c -eq [char]92) { $i++; continue }
        if ($c -eq [char]39) { $sq = $true; continue }
        if ($c -eq [char]34) { $dq = $true; continue }
        if (($i + 1) -lt $len -and $Line[$i] -eq [char]60 -and $Line[$i + 1] -eq [char]60) {
            if (($i + 2) -lt $len -and $Line[$i + 2] -eq [char]60) { continue }
            $rest = $Line.Substring($i + 2)
            if ($rest -match '^-?\s*(?:\\|["''])?([A-Za-z_][A-Za-z0-9_]*)') {
                return $matches[1]
            }
        }
    }
    return ""
}

# ## Audit-File
# Performs standard validation checks on a single file.
function Audit-File {
    param(
        [string]$FilePath,
        [bool]$ExplicitTarget = $false
    )

    $inRepo = $false
    $rootPrefix = $rootDir.Path.TrimEnd('\', '/')
    if ($FilePath.StartsWith("$rootPrefix\", [System.StringComparison]::OrdinalIgnoreCase) -or $FilePath.StartsWith("$rootPrefix/", [System.StringComparison]::OrdinalIgnoreCase)) {
        $FilePath = $FilePath.Substring($rootPrefix.Length + 1)
        $inRepo = $true
    } elseif (-not [System.IO.Path]::IsPathRooted($FilePath)) {
        if ($FilePath.StartsWith(".\") -or $FilePath.StartsWith("./")) {
            $FilePath = $FilePath.Substring(2)
        }
        $inRepo = $true
    }

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return
    }

    if ($FilePath.Replace([char]92, [char]47) -match '(^|/)\.git/') {
        return
    }

    if (-not $ExplicitTarget -and $inRepo -and (Test-ExcludedPath $FilePath)) {
        return
    }

    $ext = [System.IO.Path]::GetExtension($FilePath).TrimStart('.').ToLowerInvariant()
    if ($FilePath.Replace([char]92, [char]47) -match '(^|/)\.githooks/pre-commit$') {
        $ext = "sh"
    }
    $lines = Get-Content -Path $FilePath -TotalCount 65 -ErrorAction SilentlyContinue

    if (-not $lines) {
        return
    }

    $headerText = $lines -join "`n"

    # 1. POSIX /bin/sh and THIS_FILE dance for shell scripts
    if ($ext -eq "sh") {
        $rawShBytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $FilePath).Path)
        if ([Array]::IndexOf($rawShBytes, [byte]13) -ge 0) {
            Log-Violation -File $FilePath -Rule "POSIX_EOL_LF" -Details "Literal carriage return (CRLF) detected in POSIX shell script; enforce LF line endings."
        }
        $firstLine = $lines[0]
        if ($firstLine -match "bash|zsh|ksh") {
            Log-Violation -File $FilePath -Rule "POSIX_SHEBANG" -Details "Non-POSIX shebang found: '$firstLine'. LibScript requires '#!/bin/sh'."
        } elseif (-not ($firstLine.StartsWith("#!/bin/sh"))) {
            if ($FilePath -notmatch "(\.tpl|docker|test|docs-web-template)") {
                Log-Violation -File $FilePath -Rule "POSIX_SHEBANG" -Details "Missing '#!/bin/sh' shebang on line 1."
            }
        }

        # Check for multiple shebangs, raw package managers, raw network fetches, and unnecessary double quotes outside of heredocs
        $inHeredoc = $false
        $delim = ""
        $shebangLines = @()
        $rawFetchLines = @()
        $rawPkgLines = @()
        $rawDaemonLines = @()
        $rawSyncLines = @()
        $rawVenvLines = @()
        $rawPrivLines = @()
        $rawEnvsubstLines = @()
        $rawUuidLines = @()
        $rawHwLines = @()
        $extVmLines = @()
        $rawUnameLines = @()
        $unnecessaryDqLines = @()
        $sc2015Lines = @()
        $evalLines = @()
        $dashReturnProbeLines = @()
        $allowFetchNext = $false
        $allowPkgNext = $false
        $allowDaemonNext = $false
        $allowSyncNext = $false
        $allowVenvNext = $false
        $allowPrivNext = $false
        $allowEnvsubstNext = $false
        $allowUuidNext = $false
        $allowHwNext = $false
        $allowExtVmNext = $false
        $allowUnameNext = $false
        $lineNum = 1
        foreach ($ln in (Get-Content -Path $FilePath -ErrorAction SilentlyContinue)) {
            $trimmed = $ln.Trim()
            if ($inHeredoc) {
                if ($trimmed -eq $delim) {
                    $inHeredoc = $false
                    $delim = ""
                }
                $lineNum++
                continue
            }
            $hdCandidate = Find-UnquotedHeredoc -Line $ln
            if ($hdCandidate -ne "") {
                $inHeredoc = $true
                $delim = $hdCandidate
            }
            if ($trimmed.StartsWith("#!")) {
                $shebangLines += $lineNum
            }
            if ($ln -match '^\s*#') {
                $allowFetchNext = ($ln -match 'libscript-allow-raw-(fetch|curl)')
                $allowPkgNext = ($ln -match 'libscript-allow-raw-pkg')
                $allowDaemonNext = ($ln -match 'libscript-allow-raw-daemon')
                $allowSyncNext = ($ln -match 'libscript-allow-raw-sync')
                $allowVenvNext = ($ln -match 'libscript-allow-raw-venv')
                $allowPrivNext = ($ln -match 'libscript-allow-raw-priv')
                $allowEnvsubstNext = ($ln -match 'libscript-allow-raw-envsubst')
                $allowUuidNext = ($ln -match 'libscript-allow-raw-uuid')
                $allowHwNext = ($ln -match 'libscript-allow-raw-hw')
                $allowExtVmNext = ($ln -match 'libscript-allow-ext-vm')
                $allowUnameNext = ($ln -match 'libscript-allow-raw-uname')
            } else {
                if (-not $allowFetchNext -and $ln -notmatch 'libscript-allow-raw-(fetch|curl)' -and $ln -match '(^|[\s;|&(])(curl(\.exe)?\s+(--(silent|location|fail|output)|-[a-zA-Z0-9#-]*[sSfLOo])|wget(\.exe)?\s+(--(quiet|output-document)|-[a-zA-Z0-9-]*[qO])|aria2c\s+-[dox])(\s|$)' -and $ln -notmatch '(127\.0\.0\.1|localhost|--unix-socket|--cacert|-w\s+"%\{http_code\}")' -and ($ln -notmatch '--connect-timeout' -or $ln -match 'https://')) {
                    $rawFetchLines += $lineNum
                }
                if (-not $allowPkgNext -and $ln -notmatch 'libscript-allow-raw-pkg' -and $ln -match '(^|[\s;|&])(priv\s+|sudo\s+)?(apt-get\s+(install|remove|purge|update)|apt\s+(install|remove|purge)|apk\s+(add|del|update)|dnf\s+(install|remove|groupinstall)|yum\s+(install|remove|groupinstall)|pacman\s+(-S|-R|-Rns|-Syu)|zypper\s+(install|in|remove|rm)|brew\s+(install|uninstall|tap|services)|port\s+(install|uninstall)|pkg\s+(install|delete|add)|xbps-install|xbps-remove|emerge\s|swupd\s+bundle-add|winget\s+(install|uninstall|upgrade)|choco\s+(install|uninstall|upgrade)|scoop\s+(install|uninstall|update)|vcpkg\s+(install|remove)|conan\s+install|nix\s+profile\s+install|nix-env\s+-i|guix\s+(install|package)|spack\s+(install|uninstall)|npm\s+install\s+-g|composer\s+global\s+require)(\s|$)' -and $ln -notmatch '--root') {
                    $rawPkgLines += $lineNum
                }
                if (-not $allowDaemonNext -and $ln -notmatch 'libscript-allow-raw-daemon' -and $ln -match '(^|[\s;|&(])(priv\s+|sudo\s+)?(systemctl\s+(start|stop|restart|reload|reload-or-restart|daemon-reload|enable|disable|status|is-active)|launchctl\s+(load|unload|start|stop|kickstart|bootstrap|bootout)|rc-service\s+|rc-update\s+(add|del)|svcadm\s+(enable|disable|restart|refresh)|svccfg\s+(import|delete)|sc\.exe\s+(start|stop|create|delete|config|query|description)|sc\s+(start|stop|create|delete|config|query|description)|net\s+(start|stop)\s+|service\s+[A-Za-z0-9_$"''-]+\s+(start|stop|restart|reload|status|onestatus)|update-rc\.d\s+|chkconfig\s+|s6-svc\s+|dinitctl\s+|sysrc\s+[A-Za-z0-9_$"''-]*_enable|journalctl\s+-u\s+)([\s;|&)]|$)') {
                    $rawDaemonLines += $lineNum
                }
                if (-not $allowSyncNext -and $ln -notmatch 'libscript-allow-raw-sync' -and $ln -match '(^|[\s;|&(])(rsync\s+-[a-zA-Z0-9-]*.*:|scp\s+(-[a-zA-Z0-9]+\s+)*[^\s|;&]+)\s+' -and $ln -notmatch '(gcloud\s+(compute|storage)|vagrant\s+rsync|cli\.(sh|cmd)[\s"]*scp|log_(info|warn|error)|--version|command\s+-v)') {
                    $rawSyncLines += $lineNum
                }
                if (-not $allowVenvNext -and $ln -notmatch 'libscript-allow-raw-venv' -and $ln -match '(^|[\s;|&(])(priv([_a-z]*)\s+([A-Za-z0-9_$"''-]+\s+)?)?([A-Za-z0-9_$"''/.-]*python[0-9.]*\s+-m\s+venv|uv\s+venv|virtualenv\s+)') {
                    $rawVenvLines += $lineNum
                }
                if (-not $allowPrivNext -and $ln -notmatch 'libscript-allow-raw-priv' -and $ln -match '(^|[\s;|&(])sudo\s+((-n\s+)?-u\s+[A-Za-z0-9_$-]+\s+|-n\s+[A-Za-z0-9_/.-]+|[A-Za-z0-9_/.-]+)' -and $ln -notmatch '(command\s+-v\s+sudo|sudo\s+(-V|--version|-n\s+true)|node\s+exec|vagrant\s+ssh|^\s*(echo|printf)\s)') {
                    $rawPrivLines += $lineNum
                }
                if (-not $allowEnvsubstNext -and $ln -notmatch 'libscript-allow-raw-envsubst' -and $ln -match '(^|[\s;|&(])(\$\(command\s+-v\s+envsubst\)|envsubst)([\s<>]|$)' -and $ln -notmatch '(envsubst_safe|command\s+-v\s+envsubst\s+>)') {
                    $rawEnvsubstLines += $lineNum
                }
                if (-not $allowUuidNext -and $ln -notmatch 'libscript-allow-raw-uuid' -and $ln -match '(^|[\s;|&(])(uuidgen(\s|$)|cat\s+/proc/sys/kernel/random/uuid)') {
                    $rawUuidLines += $lineNum
                }
                if (-not $allowHwNext -and $ln -notmatch 'libscript-allow-raw-hw' -and $ln -match '\$\(nproc([\s\)]|$)|\$\(sysctl\s+-n\s+hw\.(ncpu|memsize|physmem)') {
                    $rawHwLines += $lineNum
                }
                if (-not $allowExtVmNext -and $ln -notmatch 'libscript-allow-ext-vm' -and $ln -match '(^|[\s;|&(])(rustup\s+toolchain\s+install|nvm\s+install|pyenv\s+install|rbenv\s+install|sdk\s+install|volta\s+install)(\s|$)') {
                    $extVmLines += $lineNum
                }
                if (-not $allowExtVmNext -and $ln -notmatch 'libscript-allow-ext-vm' -and $ln -match '(^|[\s;|&(])(mise(\.exe)?\s+(install|use|x|exec)|fnm(\.exe)?\s+(install|use|exec))(\s|$)' -and $FilePath -notmatch '(devtools|tests)[\\/]') {
                    Log-Violation -File $FilePath -Rule "DISALLOWED_VERSION_MANAGER" -Details "Disallowed mise/fnm invocation found at line $lineNum (use LibScript native version management)."
                }
                if (-not $allowUnameNext -and $ln -notmatch 'libscript-allow-raw-uname' -and $ln -match '(\$\(uname([\s\)]|$)|(^|[\s;|&(])uname(\s+-[a-zA-Z]+)?([\s;|&)]|$))' -and $ln -notmatch '(vagrant\s+ssh|^\s*(echo|printf)\s|^\s*for\s+[A-Za-z_][A-Za-z0-9_]*\s+in\s)') {
                    $rawUnameLines += $lineNum
                }
                if ($ln -match '^\s*(export\s+)?[A-Za-z_][A-Za-z0-9_]*="[A-Za-z0-9_./:@+-]+"\s*$' -or $ln -match '^\s*(log_(info|warn|error)|printf\s+''%s\\n''|echo)\s+"[^$`\\''"]+"(\s*>&2)?\s*$' -or $ln -match '^\s*libscript_depends(\s+"[A-Za-z0-9_.-]+")+(\s*\|\|\s*true)?\s*$') {
                    $unnecessaryDqLines += $lineNum
                }
                if ($ln -match '^\s*(\[[^\]]+\](\s*&&\s*\[[^\]]+\])*|command\s+-v\s+[^|;]+)\s*&&\s*[^\[{|;&][^|;&]*(\|\s*[^|;&]+)*\|\|\s*(true|:)([\s;]|$)' -or $ln -match '\$\(\s*cd\s+[^|;&]+&&\s*[^|;&]+(\|\s*[^|;&]+)*\|\|\s*(true|:)\s*\)') {
                    $sc2015Lines += $lineNum
                }
                if ($ln -match '^[ \t]*eval([ \t]|$)' -or $ln -match '(;|\|\||&&|\||\$\()[ \t]*eval([ \t]|$)') {
                    $evalLines += $lineNum
                }
                if ($ln -match 'if\s+!\s*\(\s*return\s+0\b' -or ($lineNum -gt 35 -and $ln -match '^\s*if\s+\(\s*return\s+0\b' -and $ln -notmatch ';\s*then\s+return(\s+\d+)?\s*;\s*else\s+exit(\s+\d+)?\s*;\s*fi')) {
                    $dashReturnProbeLines += $lineNum
                }
                $allowFetchNext = $false
                $allowPkgNext = $false
                $allowDaemonNext = $false
                $allowSyncNext = $false
                $allowVenvNext = $false
                $allowPrivNext = $false
                $allowEnvsubstNext = $false
                $allowUuidNext = $false
                $allowHwNext = $false
                $allowExtVmNext = $false
                $allowUnameNext = $false
            }
            $lineNum++
        }
        if ($shebangLines.Count -gt 1) {
            $joinedLines = $shebangLines -join ", "
            Log-Violation -File $FilePath -Rule "DUPLICATE_SHEBANG" -Details "Multiple shebangs detected outside of heredocs at lines: $joinedLines."
        }

        if ($FilePath -notmatch "(Dockerfile|\.tpl|dockerfiles-ssh|docker/)") {
            $nonCommentHeader = ($lines | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
            if ($nonCommentHeader -notmatch 'set -feu') {
                Log-Violation -File $FilePath -Rule "SET_FEU_SAFETY" -Details "Missing 'set -feu' in first 40 lines."
            }
            if ($nonCommentHeader -notmatch 'THIS_FILE=') {
                Log-Violation -File $FilePath -Rule "THIS_FILE_DANCE" -Details "Missing canonical 'THIS_FILE=' resolution in first 40 lines."
            }
            if ($nonCommentHeader -notmatch 'STACK') {
                Log-Violation -File $FilePath -Rule "RECURSION_GUARD" -Details "Missing 'STACK' recursion guard in first 40 lines."
            }
            if ($nonCommentHeader -notmatch 'LIBSCRIPT_ROOT_DIR') {
                Log-Violation -File $FilePath -Rule "ROOT_DIR_RESOLUTION" -Details "Missing 'LIBSCRIPT_ROOT_DIR' resolution in header."
            }
            if ($headerText -notmatch '# shellcheck disable=SC2296') {
                Log-Violation -File $FilePath -Rule "ZSH_SHELLCHECK_TAG" -Details "Missing '# shellcheck disable=SC2296' in ZSH_VERSION header block."
            }
        }

        # 2. Windows batch parity (.cmd or .bat)
        if ($FilePath -notmatch "(dockerfiles-ssh/|\.tpl|Vagrantfile)") {
            $cmdFile = [System.IO.Path]::ChangeExtension($FilePath, ".cmd")
            $batFile = [System.IO.Path]::ChangeExtension($FilePath, ".bat")
            if (-not (Test-Path $cmdFile) -and -not (Test-Path $batFile)) {
                Log-Violation -File $FilePath -Rule "WINDOWS_PARITY" -Details "Missing Windows batch equivalent file ('$cmdFile')."
            }
        }
    }

    if ($ext -eq "ps1") {
        $shFile = [System.IO.Path]::ChangeExtension($FilePath, ".sh")
        $cmdFile = [System.IO.Path]::ChangeExtension($FilePath, ".cmd")
        if (-not (Test-Path $shFile)) {
            Log-Violation -File $FilePath -Rule "POSIX_PARITY" -Details "Missing POSIX shell equivalent file ('$shFile')."
        }
        if (-not (Test-Path $cmdFile)) {
            Log-Violation -File $FilePath -Rule "WINDOWS_PARITY" -Details "Missing Windows batch equivalent file ('$cmdFile')."
        }
        $psTokens = $null
        $psErrors = $null
        $psAst = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $FilePath).Path, [ref]$psTokens, [ref]$psErrors)
        if ($psErrors -and $psErrors.Count -gt 0) {
            foreach ($pe in $psErrors) {
                Log-Violation -File $FilePath -Rule "PS1_SYNTAX" -Details "Line $($pe.Extent.StartLineNumber): $($pe.Message)"
            }
        }
        if ($psAst) {
            $cmdNodes = $psAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)
            foreach ($cn in $cmdNodes) {
                $cName = $cn.GetCommandName()
                if ($cName -in @("if", "else", "elseif", "switch", "foreach", "for", "while", "do", "try", "catch", "finally", "return", "throw", "trap", "function", "filter", "workflow", "class", "enum")) {
                    Log-Violation -File $FilePath -Rule "PS1_SYNTAX" -Details "Line $($cn.Extent.StartLineNumber): Keyword '$cName' invoked as command (use `$($cName ...) subexpression)."
                }
                foreach ($ce in $cn.CommandElements) {
                    if ($ce -is [System.Management.Automation.Language.CommandParameterAst]) {
                        if ($ce.ParameterName -in @("and", "or", "xor", "eq", "ne", "gt", "ge", "lt", "le", "match", "notmatch", "like", "notlike")) {
                            Log-Violation -File $FilePath -Rule "PS1_SYNTAX" -Details "Line $($ce.Extent.StartLineNumber): Operator '-$($ce.ParameterName)' parsed as command parameter on '$cName' (wrap '$cName ...' in parentheses)."
                        }
                    }
                }
            }
        }
        if ($FilePath -notmatch '(audit_standards|doc_coverage|update_results|generate_html_docs)\.ps1$') {
            for ($li = 0; $li -lt $lines.Count; $li++) {
                if ($lines[$li] -notmatch '^\s*#' -and $lines[$li] -match '\\"') {
                    Log-Violation -File $FilePath -Rule "PS1_SYNTAX" -Details "Line $($li + 1): C-style backslash quote escape found in PowerShell script."
                }
            }
        }
    }

    # Batch script header verification and reverse POSIX parity
    if ($ext -eq "cmd" -or $ext -eq "bat") {
        $shFile = [System.IO.Path]::ChangeExtension($FilePath, ".sh")
        if (-not (Test-Path $shFile)) {
            Log-Violation -File $FilePath -Rule "POSIX_PARITY" -Details "Missing POSIX shell equivalent file ('$shFile')."
        }
        $rawBatchBytes = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $FilePath).Path)
        if ($rawBatchBytes -match "`r(?!`n)") {
            Log-Violation -File $FilePath -Rule "BATCH_EOL_CRLF" -Details "Double CR (\r\r\n) or lone CR byte found in batch script."
        }
        if ($lines[0].Trim() -notmatch '^@echo off$') {
            Log-Violation -File $FilePath -Rule "BATCH_ECHO_OFF" -Details "Missing '@echo off' on line 1."
        }
        $top25 = ($lines | Select-Object -First 25 | Where-Object { $_ -notmatch '(?i)^\s*(::|rem(\s|$))' }) -join "`n"
        if ($top25 -notmatch '(?im)^\s*setlocal\s+EnableDelayedExpansion') {
            Log-Violation -File $FilePath -Rule "BATCH_DELAYED_EXPANSION" -Details "Missing 'setlocal EnableDelayedExpansion' in first 25 lines."
        }
        if ($top25 -notmatch 'THIS_FILE=%~f0') {
            Log-Violation -File $FilePath -Rule "BATCH_THIS_FILE" -Details "Missing 'set `"THIS_FILE=%~f0`"' in first 25 lines."
        }
        if ($top25 -notmatch 'echo "[%!]STACK[%!]" \| findstr /I /C:":') {
            Log-Violation -File $FilePath -Rule "BATCH_STACK_GUARD" -Details "Missing quoted case-insensitive STACK guard in first 25 lines."
        }
    }

    # 3. Idempotency checks
    $allContent = Get-Content -Path $FilePath -Raw -ErrorAction SilentlyContinue
    $normPath = $FilePath.Replace([char]92, [char]47)
    if ($ext -eq "sh") {
        if ($normPath -notmatch '(^|/)devtools/audit/(audit_posix|audit_standards)\.sh$') {
            $hasUnguardedMkdir = $false
            $hasUnguardedLn = $false
            $hasUnzipNoO = $false
            $hasActionDollar0 = $false
            $hasBareLsHome = $false
            foreach ($sLine in ($allContent -split "`r?`n")) {
                if ($sLine -match '^\s*#') { continue }
                if ($sLine -match '(^|[\s;|&(])mkdir[ \t]+[^-\r\n]' -and $sLine -notmatch '(?i)(lock|while|if[ \t]+!|if[ \t]+not[ \t]+exist|vagrant[ \t]+ssh)') {
                    $hasUnguardedMkdir = $true
                }
                if ($sLine -match '(^|[\s;|&(])ln[ \t]+-s[ \t]+[^-\r\n]') {
                    $hasUnguardedLn = $true
                }
                if ($sLine -match '(^|[\s;|&(])unzip[ \t]+-q[ \t]+' -and $sLine -notmatch '[ \t]-[a-zA-Z]*o([ \t]|$)' -and $normPath -notmatch 'scaffold\.sh$') {
                    $hasUnzipNoO = $true
                }
                if ($sLine -match 'ACTION=.?install.?[ \t]+"\$0"' -and $normPath -notmatch 'scaffold\.sh$') {
                    $hasActionDollar0 = $true
                }
                if ($sLine -match '\$\{LIBSCRIPT_HOME:-\$(\{HOME\}|HOME)/') {
                    $hasBareLsHome = $true
                }
            }
            if ($hasUnguardedMkdir) {
                Log-Violation -File $FilePath -Rule "IDEMPOTENCY" -Details "Unguarded 'mkdir' found without '-p'. Use 'mkdir -p' for idempotency."
            }
            if ($hasUnguardedLn) {
                Log-Violation -File $FilePath -Rule "IDEMPOTENCY" -Details "Unguarded 'ln -s' found without '-f'. Use 'ln -sf' for idempotency."
            }
            if ($hasUnzipNoO) {
                Log-Violation -File $FilePath -Rule "IDEMPOTENCY" -Details "Non-idempotent 'unzip -q' without '-o' overwrite flag."
            }
            if ($hasActionDollar0) {
                Log-Violation -File $FilePath -Rule "THIS_FILE_DANCE" -Details "Self-re-invocation via `$0 instead of STACK='' ... `"`${THIS_FILE}`"."
            }
            if ($hasBareLsHome) {
                Log-Violation -File $FilePath -Rule "SET_FEU_SAFETY" -Details "Unguarded `${LIBSCRIPT_HOME:-`$HOME/...} under set -feu; use `${HOME:-/root}."
            }
        }
        $lastScriptNameLine = -10
        $shLineIdx = 0
        foreach ($sLine in ($allContent -split "`r?`n")) {
            $shLineIdx++
            if ($sLine -match '^\s*#') { continue }
            if ($sLine -match 'SCRIPT_NAME=') { $lastScriptNameLine = $shLineIdx }
            if ($sLine -match '(^|[\s;|&()])\.\s+["'']?(\$\{?SCRIPT_DIR\}?|\$\{?LIBSCRIPT_ROOT_DIR\}?|\$\{?REPO_ROOT\}?)/[^\s"'';]+\.sh["'']?([\s;|&)]|$)') {
                if (($shLineIdx - $lastScriptNameLine) -gt 4 -and $sLine -notmatch 'SCRIPT_NAME') {
                    Log-Violation -File $FilePath -Rule "UNGUARDED_SOURCE_SH" -Details "Sourcing LibScript .sh file at line $shLineIdx without setting SCRIPT_NAME first."
                }
            }
        }
    } elseif ($ext -eq "cmd" -or $ext -eq "bat") {
        foreach ($cLine in ($allContent -split "`r?`n")) {
            if ($cLine -notmatch '^(?i)\s*(::|rem(\s|$)|echo([\s.]|$))' -and ($cLine -match '^(?i)\s*(mkdir|md)\s+' -or $cLine -match '(?i)(&|&&|\|\||\selse)\s+(mkdir|md)\s+[^-\r\n]') -and $cLine -notmatch '(?i)(if\s+not\s+exist|2>nul)') {
                Log-Violation -File $FilePath -Rule "IDEMPOTENCY" -Details "Unguarded 'mkdir' in batch script. Wrap with 'if not exist <dir> mkdir <dir>'."
                break
            }
        }
        if ($allContent -match 'SCRIPT_DIR[%!][^\\/"\s\)]') {
            Log-Violation -File $FilePath -Rule "BATCH_SCRIPT_DIR_SEPARATOR" -Details "Missing backslash separator after SCRIPT_DIR."
        }
        if ($allContent -match 'SCRIPT_DIR:~-1%"=="\\\\"') {
            Log-Violation -File $FilePath -Rule "BATCH_SCRIPT_DIR_STRIP" -Details "Corrupted SCRIPT_DIR:~-1 double-backslash check."
        }
        if ($allContent -match '(?mi)^[ \t]*exit[ \t]+[0-9]+[ \t]*$') {
            Log-Violation -File $FilePath -Rule "BATCH_HYGIENE" -Details "Bare exit without /b found in batch script."
        }
        if ($allContent -match '(?mi)^[ \t]+endlocal[ \t]*&&?[ \t]*(\(|set[ \t])') {
            Log-Violation -File $FilePath -Rule "BATCH_ENDLOCAL_DELAYED" -Details "Indented endlocal & (...) inside parenthesized block expands %VAR% before block executes."
        }
        if ($allContent -match '(?mi)^[ \t]*(if|else|\)\s*else|for)\b[^\r\n]*\([ \t]*\r?\n[ \t]*\)[ \t]*(\r?\n|$)') {
            Log-Violation -File $FilePath -Rule "EMPTY_BATCH_BLOCK" -Details "Empty compound parenthesis block '( )' causes fatal cmd.exe syntax error."
        }
        $delExpActive = $false
        $chainedIf = @{}
        $lineIdx = 0
        foreach ($bLine in ($allContent -split "`r?`n")) {
            $lineIdx++
            if ($bLine -match '(?i)^\s*setlocal\s+EnableDelayedExpansion(\s|$)') {
                $delExpActive = $true
            } elseif ($bLine -match '(?i)^\s*setlocal\s+DisableDelayedExpansion(\s|$)') {
                $delExpActive = $false
            }
            $ind = ($bLine -replace '^(\s*).*$', '$1').Length
            if ($bLine -match '(?i)^\s*\)\s*else(\s|$)' -and $chainedIf.ContainsKey($ind)) {
                Log-Violation -File $FilePath -Rule "BATCH_CHAINED_IF_ELSE" -Details "Chained 'if ... if ... ( ... ) else ( ... )' at line $($chainedIf[$ind])->$lineIdx skips else when outer if is false."
                $chainedIf.Remove($ind)
            } elseif ($bLine -match '^\s*\)\s*$') {
                $chainedIf.Remove($ind)
            }
            if ($bLine -match '(?i)^\s*(\)\s*else\s+)?if\s+.*\s+if\s+.*\(\s*$' -and $bLine -notmatch '(?i)powershell|python|jq|sqlite3') {
                $chainedIf[$ind] = $lineIdx
            }
            if ($bLine -notmatch '(?i)^\s*(::|rem(\s|$))' -and $bLine -match '(?i)(^|[\s(&])for\s+/r\s+[^%]*![a-z0-9_]+!') {
                Log-Violation -File $FilePath -Rule "BATCH_FOR_R_DELAYED" -Details "FOR /R root path uses !VAR! delayed expansion at line $lineIdx (parsed before !VAR! in cmd.exe; use pushd + FOR /R + popd)."
            }
            if ($bLine -notmatch '(?i)^\s*(::|rem(\s|$)|echo([\s.]|$))' -and $bLine -notmatch '(?i)(^|[\s(&])for\s+/f\s' -and $bLine -notmatch '(?i)findstr\s+.*\/c:' -and $bLine.Contains('2^>nul ^|')) {
                Log-Violation -File $FilePath -Rule "BATCH_ESCAPED_PIPE" -Details "Escaped redirection/pipe (2^>nul ^|) outside FOR /F at line $lineIdx passes literal arguments to command."
            }
            if ($bLine -notmatch '(?i)^\s*(::|rem(\s|$)|echo([\s.]|$))' -and $bLine -match '(?i)(^|[\s(&])for\s+/f\s+"[^"]*delims=[^"]* [^"]+"') {
                Log-Violation -File $FilePath -Rule "BATCH_FOR_F_SPACE_DELIM" -Details "FOR /F delims= contains non-trailing space at line $lineIdx (cmd.exe terminates delims= at space unless space is final option character)."
            }
            if ($bLine -notmatch '(?i)^\s*(::|rem(\s|$)|echo([\s.]|$))' -and $bLine -match '(?i)(^|[\s(&])for\s+/f\s+("[^"]*"\s+)?%%?[a-z]\s+in\s*\(\s*["''];' -and $bLine -notmatch '(?i)for\s+/f\s+"[^"]*(eol=|delims=[^";]*;)') {
                Log-Violation -File $FilePath -Rule "BATCH_FOR_F_EOL_SEMICOLON" -Details "FOR /F iterates over semicolon-prefixed string without eol= override at line $lineIdx (cmd.exe FOR /F defaults to eol=; and silently skips the entire string)."
            }
            if ($bLine -notmatch '(?i)^\s*(::|rem(\s|$)|echo([\s.]|$))' -and $bLine -match '(?i)(^|[\s&(])(call\s+)?(mise(\.exe)?\s+(install|use|x|exec)|fnm(\.exe)?\s+(install|use|exec))(\s|$)' -and $FilePath -notmatch '(devtools|tests)[\\/]') {
                Log-Violation -File $FilePath -Rule "DISALLOWED_VERSION_MANAGER" -Details "Disallowed mise/fnm invocation found in batch script at line $lineIdx."
            }
            if ($delExpActive -and $bLine.Contains('^^!') -and $bLine -notmatch '(?i)^\s*(::|rem(\s|$))') {
                $inQ = $false
                for ($qi = 0; $qi -lt $bLine.Length; $qi++) {
                    $qc = $bLine[$qi]
                    if (-not $inQ) {
                        if ($qc -eq [char]94) { $qi++; continue }
                        if ($qc -eq [char]34) { $inQ = $true }
                    } else {
                        if ($qc -eq [char]34) { $inQ = $false }
                        elseif (($qi + 2) -lt $bLine.Length -and $bLine.Substring($qi, 3) -eq '^^!') {
                            Log-Violation -File $FilePath -Rule "BATCH_QUOTED_DOUBLE_CARET_BANG" -Details "Double-caret '^^!' inside double quotes at line $lineIdx under EnableDelayedExpansion (cmd.exe Pass 1 preserves '^^' inside quotes so Pass 2 unescapes '!'; use single '^!' inside quotes)."
                            break
                        }
                    }
                }
            }
        }
    }

    # 4. Ban eval and dash-unsafe return probe checks
    if ($ext -eq "sh") {
        if ($evalLines.Count -gt 0) {
            Log-Violation -File $FilePath -Rule "BAN_EVAL" -Details "Disallowed use of 'eval' found at lines: $($evalLines -join ', ')."
        }
        if ($dashReturnProbeLines.Count -gt 0 -and $normPath -notmatch 'audit_standards\.sh$') {
            Log-Violation -File $FilePath -Rule "DASH_UNSAFE_RETURN_PROBE" -Details "Unsafe negated (return 0) CLI probe found at lines: $($dashReturnProbeLines -join ', ') (top-level return 0 succeeds in POSIX dash; track SCRIPT_NAME/BASH_SOURCE/ZSH_VERSION instead)."
        }
    } elseif ($ext -eq "ps1") {
        if ($allContent -match '(?mi)^[ \t]*(Invoke-Expression|iex)\b|;[ \t]*(Invoke-Expression|iex)\b') {
            Log-Violation -File $FilePath -Rule "BAN_EVAL" -Details "Disallowed use of 'Invoke-Expression' found."
        }
    }

    # 5. 100% Doc coverage (## Overview and ## Usage)
    if ($ext -eq "sh" -or $ext -eq "cmd" -or $ext -eq "bat" -or $ext -eq "ps1") {
        if ($headerText -notmatch '## Overview') {
            Log-Violation -File $FilePath -Rule "DOC_OVERVIEW" -Details "Missing doc block '## Overview' in first 30 lines."
        }
        if ($headerText -notmatch '## Usage') {
            Log-Violation -File $FilePath -Rule "DOC_USAGE" -Details "Missing doc block '## Usage' in first 30 lines."
        }
        if ($allContent -match '(?mi)^(#|::|rem)\s*Performs the .* operation and updates component state\.') {
            Log-Violation -File $FilePath -Rule "DOC_PLACEHOLDER" -Details "Auto-generated placeholder docstring found."
        }
    }

    # 6. Option A Hard Fail Proforma check (Exit code 86)
    $fileName = [System.IO.Path]::GetFileName($FilePath)
    if ($fileName -match '^(mount_target_vfs|umount_target_vfs|runner|provision_disk|format_fs|live_freebsd|live_illumos|live_reactos|live_linux|coinstall_dual_os|install_freebsd|install_illumos|install_reactos|install_linux|multiboot_orchestrator|grub_multiboot|alpine-systemctl|setup_debian|setup_alpine|setup_freebsd|setup_macos|setup_rhel|setup_illumos|setup_linux)\.(cmd|ps1)$') {
        $content = Get-Content -Path $FilePath -Raw
        if ($ext -eq "cmd" -and $content -notmatch 'exit /b 86') {
            Log-Violation -File $FilePath -Rule "OPTION_A_PROFORMA" -Details "Option A proforma script must exit with status 86."
        } elseif ($ext -eq "ps1" -and $content -notmatch 'exit 86') {
            Log-Violation -File $FilePath -Rule "OPTION_A_PROFORMA" -Details "Option A proforma script must exit with status 86."
        }
    }

    # 7. Remote Safety Mandate (NEVER execute git push)
    if ($ext -eq "sh" -or $ext -eq "cmd" -or $ext -eq "bat" -or $ext -eq "ps1") {
        $pushMatch = Select-String -Path $FilePath -Pattern '^\s*(call\s+)?git\s+push\b' -Quiet
        if ($pushMatch) {
            Log-Violation -File $FilePath -Rule "REMOTE_SAFETY" -Details "Strict safety violation: found 'git push' invocation."
        }
    }

    # 8. Recipe Boundary Check for leaf packages (_lib/<category>/<component>/) and RTOS kernel recipes
    $normPath = $FilePath.Replace([char]92, [char]47)
    if ($normPath -match '^_lib/kernel/(zephyr|freertos)/.+\.sh$') {
        $boundaryMatch = Select-String -Path $FilePath -Pattern '^\s*(sudo\s+)?(mount|umount|losetup|fdisk|sfdisk|parted|mkfs(\.[a-z0-9]+)?|cryptsetup)\s' -Quiet
        if ($boundaryMatch) {
            Log-Violation -File $FilePath -Rule "RECIPE_BOUNDARY" -Details "RTOS kernel recipe directly invokes host mount/partition primitive."
        }
        $venvLeakMatch = Select-String -Path $FilePath -Pattern 'python3?\s+-m\s+venv\s+(/tmp|~/|\$HOME/|\./\.venv)' -Quiet
        if ($venvLeakMatch) {
            Log-Violation -File $FilePath -Rule "RTOS_VENV_LEAK" -Details "RTOS kernel recipe creates Python venv outside LIBSCRIPT_HOME."
        }
    } elseif ($normPath -match '^_lib/[^/]+/[^/]+/.+\.sh$' -and $normPath -notmatch '^(_lib/(kernel|bootloaders|[^/]+/_common)|synthesis/disk|engine/common|infrastructure/(resources|providers))/') {
        $boundaryMatch = Select-String -Path $FilePath -Pattern '^\s*(sudo\s+)?(mount|umount|losetup|fdisk|sfdisk|parted|mkfs(\.[a-z0-9]+)?|cryptsetup)\s' -Quiet
        if ($boundaryMatch) {
            Log-Violation -File $FilePath -Rule "RECIPE_BOUNDARY" -Details "Tier 1 leaf recipe directly invokes kernel/storage primitive."
        }
    }

    # 8c. Enforce Zero-Dependency Substrate in core orchestration
    if ($normPath -match '^(engine/common|synthesis|infrastructure|cli|_lib/(init-systems|databases))/.*\.sh$') {
        $interpMatch = Select-String -Path $FilePath -Pattern '(^\s*|\$\()(python3?\s+(-c|-\s*<<|<<)|node\s+(-e|-\s*<<|<<)|perl\s+(-e|-\s*<<|<<)|ruby\s+(-e|-\s*<<|<<))|libscript-allow-interp' -Quiet
        if ($interpMatch) {
            Log-Violation -File $FilePath -Rule "ZERO_DEP_SUBSTRATE" -Details "Core orchestration script invokes external interpreter inline."
        }
    }

    # 8d. Ban hardcoded user/project paths in core substrate (_lib/ and cli/)
    if ($normPath -match '^(_lib|cli)/') {
        $leakMatch = Select-String -Path $FilePath -Pattern '(pulse_query|pulse-query|hospital-dashboard-platform|hospital_dashboard_platform|t1d_analytics|t1d-analytics|T1D_|/mnt/data/t1d|/Volumes/TOSHIBA_EXT|e4s2024|E4S2024|/opt/conda/envs|/home/azureuser|C:\\Users\\vagrant|\.volta/bin)' -Quiet
        if ($leakMatch) {
            Log-Violation -File $FilePath -Rule "NO_HARDCODED_USER_PATHS" -Details "Hardcoded user/project path or .volta reference in substrate."
        }
    }

    # 8e. Ban commented-out libscript_depends in recipe setup scripts
    if ($normPath -match '^_lib/[^/]+/[^/]+/setup.*\.sh$') {
        $commentedDepMatch = Select-String -Path $FilePath -Pattern '^\s*#\s*#\s*libscript_depends' -Quiet
        if ($commentedDepMatch) {
            Log-Violation -File $FilePath -Rule "COMMENTED_DEPENDS" -Details "Commented-out '# # libscript_depends' found in recipe setup script."
        }
    }

    # 8f. Ban non-POSIX sort -V and bare sed -i in .sh scripts
    if ($ext -eq "sh" -and $normPath -notmatch '(^|/)devtools/audit/(audit_posix|audit_standards)\.sh$' -and $normPath -notmatch '\.tpl$') {
        $nonPosixFlagMatch = Select-String -Path $FilePath -Pattern '^\s*[^#]*\b(sort\s+-V|sed\s+-i)' -Quiet
        if ($nonPosixFlagMatch) {
            Log-Violation -File $FilePath -Rule "NON_POSIX_TOOL_FLAG" -Details "Non-POSIX sort -V or sed -i detected."
        }
        if ($unnecessaryDqLines.Count -gt 0) {
            Log-Violation -File $FilePath -Rule "UNNECESSARY_DOUBLE_QUOTES" -Details "Double quotes used where single quotes suffice."
        }
        if ($sc2015Lines.Count -gt 0) {
            Log-Violation -File $FilePath -Rule "SC2015_AND_OR" -Details "SC2015-prone A && B || true chain detected (use explicit if ...; then ... || true; fi)."
        }
    }

    if ($normPath -match '^_lib/[^/]+/[^/]+-suite/' -or $normPath -match '^_lib/[^/]+/[^/]+/suites/') {
        Log-Violation -File $FilePath -Rule "EXP_IN_LIB" -Details "Empirical campaign suites belong in experiments/<suite-id>/, not inside _lib/."
    }

    # 8g. Raw Network Fetch & Raw Package Manager Audit
    if ($normPath -notmatch '(^|/)(devtools|tests|docker)/') {
        if ($ext -eq "sh") {
            if ($normPath -notmatch '((engine/common/(pkg_mgr|daemonize)|_lib/utilities/(curl|wget|aria2)/test|workloads/apps/.*/(test_harness|health.*|service))\.sh$|(^|/)docker/|synthesis/docker/|synthesis/formats/docker)') {
                if ($rawFetchLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_NETWORK_FETCH" -Details "Raw curl/wget/aria2c network call found (delegate to libscript_download or libscript_fetch_stdout)."
                }
            }
            if ($normPath -notmatch '(engine/common/(pkg_mgr|service|variant_resolver)\.sh|_lib/package-managers/|synthesis/distro/linux/|synthesis/linux/|(^|/)docker/|synthesis/docker/|synthesis/formats/docker)') {
                if ($rawPkgLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_PACKAGE_MANAGER" -Details "Raw package manager usage found (delegate to pkg_mgr.sh / libscript_depends)."
                }
            }
            if ($normPath -notmatch '(engine/common/(service|service_install|logs_service|os_info|daemonize)\.sh|_lib/init-systems/|workloads/schedulers/|\.tpl$)') {
                if ($rawDaemonLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_DAEMON_MANAGER" -Details "Raw init/daemon manager usage found (delegate to engine/common/service.sh or service_install.sh)."
                }
            }
            if ($normPath -notmatch '(engine/common/remote_sync\.sh|_lib/utilities/(rsync|openssh)/|synthesis/(msi|macos|linux)/|vagrant/)') {
                if ($rawSyncLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_REMOTE_SYNC" -Details "Raw rsync/scp call found (delegate to engine/common/remote_sync.sh)."
                }
            }
            if ($normPath -notmatch 'engine/common/python_env\.sh$') {
                if ($rawVenvLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_PYTHON_VENV" -Details "Explicit Python venv creation found (delegate to engine/common/python_env.sh)."
                }
            }
            if ($normPath -notmatch '(engine/common/priv\.sh|_lib/base-system/sudo/|vagrant/|synthesis/(msi|macos|linux)/|infrastructure/cli_actions/|^cli/)') {
                if ($rawPrivLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_PRIV_ESCALATION" -Details "Raw sudo invocation found (delegate to priv / priv_as from engine/common/priv.sh)."
                }
            }
            if ($normPath -notmatch 'engine/common/envsubst_safe\.sh$') {
                if ($rawEnvsubstLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_ENVSUBST" -Details "Raw envsubst invocation found (delegate to envsubst_safe from engine/common/envsubst_safe.sh)."
                }
            }
            if ($normPath -notmatch 'engine/common/uuid_gen\.sh$') {
                if ($rawUuidLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_UUID_GEN" -Details "Non-deterministic UUID generation found (delegate to engine/common/uuid_gen.sh)."
                }
            }
            if ($normPath -notmatch '(engine/common/(hw_tune|source_builder)\.sh|synthesis/(msi|macos|linux)/)') {
                if ($rawHwLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_HW_DETECT" -Details "Raw hardware core/RAM query found (delegate to engine/common/hw_tune.sh)."
                }
            }
            if ($normPath -notmatch '(engine/common/versioning\.sh|_lib/package-managers/|_lib/languages/rust/)') {
                if ($extVmLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "EXTERNAL_VERSION_MANAGER" -Details "Direct third-party version manager invocation found (delegate to LibScript native components)."
                }
            }
            if ($normPath -notmatch '(engine/common/os_info\.sh|vagrant/)') {
                if ($rawUnameLines.Count -gt 0) {
                    Log-Violation -File $FilePath -Rule "RAW_UNAME" -Details "Raw uname invocation found (use pre-evaluated UNAME, UNAME_LOWER, ARCH, or KERNEL_RELEASE from engine/common/os_info.sh)."
                }
            }
            if ($normPath -notmatch '(infrastructure/providers/gcp|infrastructure/resources/core/tags\.sh$|engine/common/tfrc_guard\.sh$)') {
                $rawTpuSh = Select-String -Path $FilePath -Pattern '^\s*[^#]*gcloud\s+compute\s+tpus\s+tpu-vm' | Where-Object { $_.Line -notmatch '(echo\s|printf\s|libscript-allow-raw-tpu)' }
                if ($rawTpuSh) {
                    Log-Violation -File $FilePath -Rule "RAW_GCLOUD_TPU" -Details "Ad-hoc gcloud compute tpus tpu-vm call found (delegate to infrastructure/providers/gcp-tpu-vm)."
                }
            }
        } elseif ($ext -eq "cmd" -or $ext -eq "bat") {
            if ($normPath -notmatch '(engine/common/(pkg_mgr|daemonize)|_lib/utilities/(curl|wget|aria2)/test|synthesis/formats/docker.*|synthesis/docker/.*)\.cmd$') {
                $rawFetchCmd = Select-String -Path $FilePath -Pattern '(Invoke-WebRequest|Invoke-RestMethod|Net\.WebClient|\.DownloadFile\(|\.DownloadString\(|[\s"]iwr\s|[\s"]irm\s|certutil\s+-urlcache|curl(\.exe)?\s+(--(silent|location|fail|output)|-[a-zA-Z0-9]*[sSfLOo]))' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s|echo\s)' -and $_.Line -notmatch '(127\.0\.0\.1|localhost|--cacert|libscript-allow-raw-(fetch|curl))' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-(fetch|curl)') }
                if ($rawFetchCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_NETWORK_FETCH" -Details "Raw network call in batch script (delegate to pkg_mgr.cmd)."
                }
            }
            if ($normPath -notmatch '(engine/common/(pkg_mgr|variant_resolver)\.cmd|_lib/package-managers/|synthesis/linux/)') {
                $rawPkgCmd = Select-String -Path $FilePath -Pattern '\b(winget\s+(install|uninstall|upgrade)|choco\s+(install|uninstall|upgrade)|scoop\s+(install|uninstall|update))\b' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s|echo\s)' -and $_.Line -notmatch 'libscript-allow-raw-pkg' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-pkg') }
                if ($rawPkgCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_PACKAGE_MANAGER" -Details "Raw winget/choco/scoop call in batch script (delegate to pkg_mgr.cmd)."
                }
            }
            if ($normPath -notmatch '(engine/common/(service|service_install|daemonize)\.cmd|_lib/init-systems/|workloads/schedulers/)') {
                $rawDaemonCmd = Select-String -Path $FilePath -Pattern '(^|[\s&(|])(sc\.exe\s+(start|stop|create|delete|config|query|description)|sc\s+(start|stop|create|delete|config|query|description)|net\s+(start|stop)\s+|systemctl\s+(start|stop|restart|reload|daemon-reload|enable|disable|status|is-active)|rc-service\s+|service\s+[A-Za-z0-9_$"''-]+\s+(start|stop|restart|reload|status))(\s|$)' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s|echo\s)' -and $_.Line -notmatch 'libscript-allow-raw-daemon' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-daemon') }
                if ($rawDaemonCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_DAEMON_MANAGER" -Details "Raw service/daemon manager call in batch script (delegate to engine\common\service.cmd or service_install.cmd)."
                }
            }
            if ($normPath -notmatch '(engine/common/remote_sync\.cmd|_lib/utilities/(rsync|openssh)/|synthesis/(msi|macos)/|vagrant/)') {
                $rawSyncCmd = Select-String -Path $FilePath -Pattern '(^|[\s&(|])(rsync\s+-[A-Za-z0-9-]+.*:|scp\s+(-[A-Za-z0-9]+\s+)*[^\s|&]+)\s+' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s|echo\s)' -and $_.Line -notmatch '(gcloud\s+(compute|storage)|vagrant\s+rsync|cli\.(sh|cmd)[\s"]*scp|:log_error|--version|libscript-allow-raw-sync)' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-sync') }
                if ($rawSyncCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_REMOTE_SYNC" -Details "Raw rsync/scp call in batch script (delegate to engine\common\remote_sync.cmd)."
                }
            }
            if ($normPath -notmatch 'engine/common/python_env\.cmd$') {
                $rawVenvCmd = Select-String -Path $FilePath -Pattern '(^|[\s&(|])([A-Za-z0-9_$"%!\\/.:-]*python[0-9.]*(\.exe)?["!]?\s+-m\s+venv|uv(\.exe)?\s+venv|virtualenv\s+)' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s|echo\s)' -and $_.Line -notmatch 'libscript-allow-raw-venv' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-venv') }
                if ($rawVenvCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_PYTHON_VENV" -Details "Explicit Python venv creation in batch script (delegate to engine\common\python_env.cmd)."
                }
            }
            if ($normPath -notmatch 'engine/common/uuid_gen\.cmd$') {
                $rawUuidCmd = Select-String -Path $FilePath -Pattern 'Guid\]::NewGuid\s*\(' -Context 1,0 | Where-Object { $_.Line -notmatch '^\s*(::|rem\s)' -and $_.Line -notmatch 'libscript-allow-raw-uuid' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-uuid') }
                if ($rawUuidCmd) {
                    Log-Violation -File $FilePath -Rule "RAW_UUID_GEN" -Details "Non-deterministic Guid::NewGuid() in batch script (delegate to engine\common\uuid_gen.cmd)."
                }
            }
        } elseif ($ext -eq "ps1") {
            $bannedVmPs1 = Select-String -Path $FilePath -Pattern '^\s*[^#]*\b(mise(\.exe)?\s+(install|use|x|exec)|fnm(\.exe)?\s+(install|use|exec))\b'
            if ($bannedVmPs1) {
                Log-Violation -File $FilePath -Rule "DISALLOWED_VERSION_MANAGER" -Details "Disallowed mise/fnm invocation found in PowerShell script."
            }
            if ($normPath -notmatch 'engine/common/pkg_mgr\.ps1$') {
                $rawFetchPs1 = Select-String -Path $FilePath -Pattern '^\s*[^#]*(Invoke-WebRequest|Invoke-RestMethod|\biwr\b|\birm\b|Start-BitsTransfer|Net\.WebClient)' -Context 1,0 | Where-Object { $_.Line -notmatch '(127\.0\.0\.1|localhost|libscript-allow-raw-(fetch|curl))' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-(fetch|curl)') }
                if ($rawFetchPs1) {
                    Log-Violation -File $FilePath -Rule "RAW_NETWORK_FETCH" -Details "Raw Invoke-WebRequest/Invoke-RestMethod found (delegate to pkg_mgr.ps1)."
                }
            }
            if ($normPath -notmatch '(engine/common/pkg_mgr\.ps1|_lib/package-managers/)') {
                $rawPkgPs1 = Select-String -Path $FilePath -Pattern '^\s*[^#]*\b(winget\s+(install|uninstall|upgrade)|choco\s+(install|uninstall|upgrade)|scoop\s+(install|uninstall|update))\b' -Context 1,0 | Where-Object { $_.Line -notmatch 'libscript-allow-raw-pkg' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-pkg') }
                if ($rawPkgPs1) {
                    Log-Violation -File $FilePath -Rule "RAW_PACKAGE_MANAGER" -Details "Raw winget/choco/scoop call in PowerShell script (delegate to pkg_mgr.ps1)."
                }
            }
            if ($normPath -notmatch '(engine/common/(service|service_install|daemonize)\.ps1|_lib/init-systems/)') {
                $rawDaemonPs1 = Select-String -Path $FilePath -Pattern '^\s*[^#]*\b(Start-Service|Stop-Service|Restart-Service|Set-Service|New-Service|sc\.exe\s+(start|stop|create|delete|config|query|description)|net\s+(start|stop))\b' -Context 1,0 | Where-Object { $_.Line -notmatch 'libscript-allow-raw-daemon' -and (($_.Context.PreContext -join '') -notmatch 'libscript-allow-raw-daemon') }
                if ($rawDaemonPs1) {
                    Log-Violation -File $FilePath -Rule "RAW_DAEMON_MANAGER" -Details "Raw Windows service cmdlet or sc.exe invocation found (delegate to service.ps1 or service_install.ps1)."
                }
            }
        }
    }
}

# ## Test-GitAttributesEol
# Verifies via git check-attr and git ls-files --eol that tracked scripts resolve to expected line endings without index/worktree CR corruption.
function Test-GitAttributesEol {
    if (-not (Get-Command git -ErrorAction SilentlyContinue) -or -not (Test-Path -LiteralPath ".git")) {
        return
    }
    $insideGit = git rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -ne 0 -or $insideGit -ne "true") {
        return
    }
    $trackedScripts = @(git ls-files --cached --others --exclude-standard "*.sh" "*.ps1" "*.cmd" "*.bat" ".githooks/pre-commit" 2>$null)
    if ($trackedScripts.Count -eq 0) {
        return
    }
    $attrOut = $trackedScripts | git check-attr --stdin eol 2>$null
    foreach ($line in $attrOut) {
        if ($line -match '^(.+?): eol: (.+)$') {
            $p = $matches[1]
            $v = $matches[2].Trim()
            if ($p -match '\.(cmd|bat)$') {
                if ($v -ne "crlf") {
                    Log-Violation -File $p -Rule "GITATTRIBUTES_EOL" -Details "Expected git attribute eol=crlf for Windows Batch script, found eol=$v"
                }
            } else {
                if ($v -ne "lf") {
                    Log-Violation -File $p -Rule "GITATTRIBUTES_EOL" -Details "Expected git attribute eol=lf for script, found eol=$v"
                }
            }
        }
    }
    $eolOut = @(git ls-files --eol "*.sh" "*.ps1" "*.cmd" "*.bat" ".githooks/pre-commit" 2>$null)
    foreach ($eLine in $eolOut) {
        $parts = $eLine -split "`t", 2
        if ($parts.Count -eq 2) {
            $meta = ($parts[0].Trim() -split '\s+')
            $p = $parts[1]
            if ($meta.Count -ge 2) {
                $iEol = $meta[0]
                $wEol = $meta[1]
                if ($wEol -eq "w/-text") {
                    Log-Violation -File $p -Rule "GITATTRIBUTES_EOL" -Details "Working-tree script contains lone CR or binary bytes (w/-text)"
                } elseif ($iEol -eq "i/mixed" -or $iEol -eq "i/crlf") {
                    git diff --quiet -- $p 2>$null
                    if ($LASTEXITCODE -eq 0) {
                        Log-Violation -File $p -Rule "GITATTRIBUTES_EOL" -Details "Git index blob has unnormalized line endings ($iEol); renormalize to i/lf"
                    }
                }
            }
        }
    }
}

# Determine target files
$targetFiles = @()
$isExplicitMode = $false
if ($args -contains "--all") {
    Test-GitAttributesEol
    if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath ".git")) {
        $targetFiles = git ls-files --cached --others --exclude-standard "*.sh" "*.cmd" "*.bat" "*.ps1" ".githooks/pre-commit"
    } else {
        $rootFull = (Get-Location).Path
        $targetFiles = Get-ChildItem -Path $rootFull -Include "*.sh", "*.cmd", "*.bat", "*.ps1" -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
            $_.FullName.Substring($rootFull.Length).TrimStart([char]92, [char]47)
        } | Where-Object {
            ($_ -replace '\\', '/') -notmatch '^(\.git|build|dist|gen|cache|tmp|tests_tmp|node_modules|vagrant)/'
        }
        if (Test-Path -LiteralPath ".githooks/pre-commit" -PathType Leaf) {
            $targetFiles += ".githooks/pre-commit"
        }
    }
} elseif ($args -contains "--staged" -or $args.Count -eq 0) {
    $targetFiles = git diff --no-ext-diff --cached --name-only --diff-filter=ACM
    if ($targetFiles | Where-Object { $_ -match '(\.gitattributes|\.githooks/pre-commit)$' }) {
        Test-GitAttributesEol
    }
} else {
    $isExplicitMode = $true
    $targetFiles = $args
    if ($targetFiles | Where-Object { $_ -match '(\.gitattributes|\.githooks[\\/]pre-commit)$' }) {
        Test-GitAttributesEol
    }
}

if (-not $targetFiles) {
    Write-Host "[AUDIT] No matching files to audit."
    exit 0
}

foreach ($target in $targetFiles) {
    if ($target) {
        if ($isExplicitMode -and (-not [System.IO.Path]::IsPathRooted($target))) {
            $candOrig = Join-Path $origPwd $target
            if (Test-Path -LiteralPath $candOrig -PathType Leaf) {
                Audit-File -FilePath $candOrig -ExplicitTarget $true
                continue
            }
        }
        if (Test-Path -LiteralPath $target -PathType Leaf) {
            Audit-File -FilePath $target -ExplicitTarget $isExplicitMode
        } elseif (-not [System.IO.Path]::IsPathRooted($target)) {
            $candOrig = Join-Path $origPwd $target
            if (Test-Path -LiteralPath $candOrig -PathType Leaf) {
                Audit-File -FilePath $candOrig -ExplicitTarget $isExplicitMode
            }
        }
    }
}

if ($errorsCount -gt 0) {
    [Console]::Error.WriteLine("[AUDIT] $errorsCount standards violation(s) found.")
    exit 1
}

Write-Host "[AUDIT] All inspected files adhere to LibScript engineering standards."
exit 0
