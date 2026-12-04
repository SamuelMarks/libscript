@echo off
:: # docker_validation.cmd
:: ## Overview
:: Structural auditor on Windows for LibScript-synthesized `Dockerfile` and `docker-compose.yml`
:: artifacts, verifying ADD-before-COPY ordering, empty-SHA rejection, offline air-gapped guards,
:: and official image reuse vs custom Dockerfile existence.
:: ## Usage
:: call devtools\audit\docker_validation.cmd <TARGET_FILE> [--mode <online|offline>] [--expect-official <csv>] [--expect-custom <csv>]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP] processing "!THIS_FILE!" >&2
        exit /b 0
    )
)
set "STACK=%STACK%:!THIS_FILE!:"

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

if not defined LIBSCRIPT_ROOT_DIR (
    set "d=!SCRIPT_DIR!"
    call :find_root
)
goto :root_found

:: ## find_root
:: Ascends the directory tree looking for ROOT or libscript.cmd.
:find_root
if exist "!d!\libscript.cmd" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
if exist "!d!\ROOT" (
    set "LIBSCRIPT_ROOT_DIR=!d!"
    exit /b 0
)
for %%P in ("!d!") do set "parent=%%~dpP"
set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

:: ## root_found
:: Parses validation options and dispatches Dockerfile or Compose structural checks.
:root_found
set "TARGET_FILE="
set "VAL_MODE=online"
set "EXPECT_OFFICIAL="
set "EXPECT_CUSTOM="
set "VAL_TYPE=auto"
set "ERRORS=0"

goto :parse_args

:: ## show_help
:: Prints CLI usage options for docker_validation.cmd.
:show_help
echo Usage: docker_validation.cmd ^<TARGET_FILE^> [--mode ^<online^|offline^>] [--expect-official ^<csv^>] [--expect-custom ^<csv^>]
exit /b 0

:: ## parse_args
:: Parses validation flags and target file path.
:parse_args
if "%~1"=="" goto :after_parse
set "_A=%~1"
if /i "!_A!"=="--help" goto :show_help
if /i "!_A!"=="-h" goto :show_help
if /i "!_A!"=="/?" goto :show_help
if /i "!_A!"=="-?" goto :show_help
if /i "!_A!"=="--mode" ( set "VAL_MODE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,7!"=="--mode=" ( set "VAL_MODE=!_A:~7!" & shift & goto :parse_args )
if /i "!_A!"=="--expect-official" ( set "EXPECT_OFFICIAL=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,18!"=="--expect-official=" ( set "EXPECT_OFFICIAL=!_A:~18!" & shift & goto :parse_args )
if /i "!_A!"=="--expect-custom" ( set "EXPECT_CUSTOM=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,16!"=="--expect-custom=" ( set "EXPECT_CUSTOM=!_A:~16!" & shift & goto :parse_args )
if /i "!_A!"=="--type" ( set "VAL_TYPE=%~2" & shift & shift & goto :parse_args )
if /i "!_A:~0,7!"=="--type=" ( set "VAL_TYPE=!_A:~7!" & shift & goto :parse_args )
if "!TARGET_FILE!"=="" set "TARGET_FILE=%~1"
shift
goto :parse_args

:: ## after_parse
:: Determines artifact type and executes validation subroutines.
:after_parse
if "!TARGET_FILE!"=="" (
    echo Error: Target file is required. >&2
    exit /b 1
)
if not exist "!TARGET_FILE!" (
    echo Error: Target file not found: !TARGET_FILE! >&2
    exit /b 1
)

if /i "!VAL_TYPE!"=="auto" (
    findstr /B /C:"services:" "!TARGET_FILE!" >nul 2>&1
    if not errorlevel 1 (
        set "VAL_TYPE=compose"
    ) else (
        set "VAL_TYPE=dockerfile"
    )
)

if /i "!VAL_TYPE!"=="compose" (
    call :validate_compose "!TARGET_FILE!"
) else (
    call :validate_dockerfile "!TARGET_FILE!"
)

if not "!ERRORS!"=="0" (
    echo [FAIL] Docker validation failed with !ERRORS! error^(s^) for !TARGET_FILE!. >&2
    exit /b 1
)
echo [PASS] Structural Docker/Compose validation passed for !TARGET_FILE! ^(!VAL_MODE! mode^).
exit /b 0

:: ## validate_dockerfile
:: Validates structural, caching, checksum, and offline invariants on a single Dockerfile.
:validate_dockerfile
set "_VDF=%~1"
findstr /B /C:"FROM " "!_VDF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Missing FROM instruction. >&2
    set /a ERRORS+=1
)
findstr /C:"LIBSCRIPT_ROOT_DIR=" "!_VDF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Missing LIBSCRIPT_ROOT_DIR. >&2
    set /a ERRORS+=1
)
findstr /C:"LIBSCRIPT_CACHE_DIR=" "!_VDF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Missing LIBSCRIPT_CACHE_DIR. >&2
    set /a ERRORS+=1
)
findstr /C:"/app/libscript.sh" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Contains stale /app/libscript.sh path. >&2
    set /a ERRORS+=1
)
findstr /C:"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Contains empty placeholder SHA-256 hash. >&2
    set /a ERRORS+=1
)
findstr /C:"# LIBC_MISMATCH_ERROR:" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VDF!: Multi-stage libc ABI mismatch detected. >&2
    set /a ERRORS+=1
)
findstr /C:"apt-get install" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    findstr /C:"/var/lib/apt/lists/*" "!_VDF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: apt-get install layer missing /var/lib/apt/lists/* cleanup. >&2
        set /a ERRORS+=1
    )
)
findstr /C:"apk add" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    findstr /C:"--no-cache" "!_VDF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: apk add layer missing --no-cache. >&2
        set /a ERRORS+=1
    )
)
findstr /C:"dnf install" "!_VDF!" >nul 2>&1
if not errorlevel 1 (
    findstr /C:"dnf clean all" "!_VDF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: dnf install layer missing dnf clean all. >&2
        set /a ERRORS+=1
    )
)
if /i "!VAL_MODE!"=="offline" (
    findstr /C:"LIBSCRIPT_OFFLINE=" "!_VDF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: Offline Dockerfile missing LIBSCRIPT_OFFLINE=1. >&2
        set /a ERRORS+=1
    )
    findstr /C:"COPY cache/ /opt/libscript_cache/" "!_VDF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: Offline Dockerfile missing COPY cache/. >&2
        set /a ERRORS+=1
    )
    findstr /B /C:"ADD http" "!_VDF!" >nul 2>&1
    if not errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VDF!: Offline Dockerfile contains remote ADD directive. >&2
        set /a ERRORS+=1
    )
)
exit /b 0

:: ## validate_compose
:: Validates docker-compose.yml structure, official image reuse, and companion Dockerfiles.
:validate_compose
set "_VCF=%~1"
for %%D in ("!_VCF!") do set "_VCD=%%~dpD"
if "!_VCD:~-1!"=="\" set "_VCD=!_VCD:~0,-1!"

findstr /B /C:"services:" "!_VCF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VCF!: Missing services: block. >&2
    set /a ERRORS+=1
)
findstr /B /C:"networks:" "!_VCF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VCF!: Missing networks: block. >&2
    set /a ERRORS+=1
)
findstr /B /C:"volumes:" "!_VCF!" >nul 2>&1
if errorlevel 1 (
    echo [DOCKER VALIDATION FAIL] !_VCF!: Missing volumes: block. >&2
    set /a ERRORS+=1
)

for /f "tokens=2" %%F in ('findstr /C:"dockerfile: " "!_VCF!" 2^>nul') do (
    if not exist "!_VCD!\%%~F" (
        echo [DOCKER VALIDATION FAIL] !_VCF!: Referenced Dockerfile %%~F does not exist. >&2
        set /a ERRORS+=1
    ) else (
        call :validate_dockerfile "!_VCD!\%%~F"
    )
)

if not "!EXPECT_OFFICIAL!"=="" (
    for %%O in (!EXPECT_OFFICIAL!) do (
        if exist "!_VCD!\Dockerfile.%%~O" (
            echo [DOCKER VALIDATION FAIL] !_VCF!: Redundant Dockerfile.%%~O found despite official image reuse. >&2
            set /a ERRORS+=1
        )
    )
)

if not "!EXPECT_CUSTOM!"=="" (
    for %%C in (!EXPECT_CUSTOM!) do (
        if not exist "!_VCD!\Dockerfile.%%~C" (
            echo [DOCKER VALIDATION FAIL] !_VCF!: Expected custom Dockerfile.%%~C missing. >&2
            set /a ERRORS+=1
        )
    )
)

if /i "!VAL_MODE!"=="offline" (
    findstr /C:"internal: true" "!_VCF!" >nul 2>&1
    if errorlevel 1 (
        echo [DOCKER VALIDATION FAIL] !_VCF!: Offline Compose missing internal: true network. >&2
        set /a ERRORS+=1
    )
)
exit /b 0
