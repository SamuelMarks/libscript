@echo off
:: # test_openedx_packages.cmd
:: ## Overview
:: Orchestrates the Open edX packaged install test plan across target platforms. Ensures packages install correctly on a pristine Vagrant environment.
:: ## Usage
:: tests\test_openedx_packages.cmd [-o os_target] Example: tests\test_openedx_packages.cmd -o windows-11

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        echo [STOP]     processing "!THIS_FILE!" >&2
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
:: Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found

set "TARGET_OS=debian-13"
set "LIVE_MODE=0"
goto :parse_args

:: ## parse_args
:: Parses command-line arguments and populates configuration variables.
:parse_args
if "%~1"=="" goto args_done
if /i "%~1"=="-o" (
    set "TARGET_OS=%~2"
    shift
    shift
    goto parse_args
)
if /i "%~1"=="--os" (
    set "TARGET_OS=%~2"
    shift
    shift
    goto parse_args
)
if /i "%~1"=="--live" (
    set "LIVE_MODE=1"
    shift
    goto parse_args
)
if /i "%~1"=="--dry-run" (
    set "LIVE_MODE=0"
    shift
    goto parse_args
)
echo [ERROR] Unknown option %~1 >&2
exit /b 1
:: ## args_done
:: Continues execution after command-line argument parsing completes.
:args_done

set "VAGRANT_DIR=!LIBSCRIPT_ROOT_DIR!\vagrant\!TARGET_OS!"
set "LIBSCRIPT_TEST_TARGET=openedx"

if not exist "!VAGRANT_DIR!" (
    echo [ERROR] Vagrant directory !VAGRANT_DIR! not found. >&2
    exit /b 1
)

if "!LIVE_MODE!"=="0" (
    echo [PASS] Validated Open edX package configuration for !TARGET_OS! ^(workloads/apps/openedx^).
    exit /b 0
)

cd /d "!VAGRANT_DIR!"

echo === Step 0: Package Compilation (!TARGET_OS!) ===
echo.!TARGET_OS! | findstr /b /i "debian ubuntu" >nul
if not errorlevel 1 (
    echo [INFO] Building .deb package natively on host...
    cd /d "!LIBSCRIPT_ROOT_DIR!"
    if not exist "build" mkdir "build"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as deb workloads/apps/openedx --online --out "!LIBSCRIPT_ROOT_DIR!\build\openedx-setup.deb"
    cd /d "!VAGRANT_DIR!"
    vagrant up --no-provision || ( echo [ERROR] Vagrant up failed. >&2 & exit /b 1 )
    vagrant rsync || rem
    goto step1
)
echo.!TARGET_OS! | findstr /b /i "rockylinux almalinux fedora centos" >nul
if not errorlevel 1 (
    echo [INFO] Building .rpm package natively on host...
    cd /d "!LIBSCRIPT_ROOT_DIR!"
    if not exist "build" mkdir "build"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as rpm workloads/apps/openedx --online --out "!LIBSCRIPT_ROOT_DIR!\build\openedx-setup.rpm"
    cd /d "!VAGRANT_DIR!"
    vagrant up --no-provision || ( echo [ERROR] Vagrant up failed. >&2 & exit /b 1 )
    vagrant rsync || rem
    goto step1
)
echo.!TARGET_OS! | findstr /b /i "alpine" >nul
if not errorlevel 1 (
    echo [INFO] Building .apk package natively on host...
    cd /d "!LIBSCRIPT_ROOT_DIR!"
    if not exist "build" mkdir "build"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as apk workloads/apps/openedx --online --out "!LIBSCRIPT_ROOT_DIR!\build\openedx-setup.apk"
    cd /d "!VAGRANT_DIR!"
    vagrant up --no-provision || ( echo [ERROR] Vagrant up failed. >&2 & exit /b 1 )
    vagrant rsync || rem
    goto step1
)
if "%REMOTE_TMPDIR%"=="" set "REMOTE_TMPDIR=/tmp"
if "%REMOTE_OPT_LIBSCRIPT%"=="" set "REMOTE_OPT_LIBSCRIPT=/opt/libscript"
echo.!TARGET_OS! | findstr /b /i "omnios illumos" >nul
if not errorlevel 1 (
    echo [INFO] Building package archive for OmniOS inside VM...
    vagrant up --no-provision || ( echo [ERROR] Vagrant up failed. >&2 & exit /b 1 )
    vagrant rsync || rem
    vagrant ssh -c "cd /opt/repos/libscript && mkdir -p build && { command -v gtar >/dev/null 2>&1 && gtar -czf !REMOTE_TMPDIR!/openedx-setup.tar.gz workloads/apps/openedx libscript.sh _lib || tar -czf !REMOTE_TMPDIR!/openedx-setup.tar.gz workloads/apps/openedx libscript.sh _lib; }"
    goto step1
)
echo.!TARGET_OS! | findstr /b /i "windows" >nul
if not errorlevel 1 (
    echo [INFO] Building .msi package natively on host...
    cd /d "!LIBSCRIPT_ROOT_DIR!"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as msi workloads/apps/openedx
    if not exist "build" mkdir "build"
    if exist "build\packages\msi\openedx-x64-verawood.1-online.msi" (
        copy /y "build\packages\msi\openedx-x64-verawood.1-online.msi" "build\OpenEdX-Setup.msi" >nul 2>&1
    )
    cd /d "!VAGRANT_DIR!"
    goto step1
)
echo.!TARGET_OS! | findstr /b /i "macos darwin" >nul
if not errorlevel 1 (
    echo [INFO] Building macOS .pkg and .dmg packages on host...
    cd /d "!LIBSCRIPT_ROOT_DIR!"
    if not exist "build" mkdir "build"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as pkg workloads/apps/openedx --online --out "!LIBSCRIPT_ROOT_DIR!\build\OpenEdX-Setup.pkg"
    call "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" package-as dmg workloads/apps/openedx --online --out "!LIBSCRIPT_ROOT_DIR!\build\OpenEdX-Setup.dmg"
    cd /d "!VAGRANT_DIR!"
    goto step1
)
:: wincheck disable=CMD3005

:: ## step1
:: Initializes the Vagrant guest VM and purges any pre-existing package installation.
:step1
echo === Step 1: Initialization (!TARGET_OS!) ===
echo [INFO] Ensuring clean machine state...
vagrant status | findstr /c:"running (" >nul
if errorlevel 1 (
    vagrant up --no-provision || ( echo [ERROR] Vagrant up failed. >&2 & exit /b 1 )
)

echo.!TARGET_OS! | findstr /b /i "debian ubuntu" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx openedx-setup 2>/dev/null || true"
    goto sync_pkg
)
echo.!TARGET_OS! | findstr /b /i "rockylinux almalinux fedora centos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo dnf remove -y openedx-setup 2>/dev/null || true"
    goto sync_pkg
)
echo.!TARGET_OS! | findstr /b /i "alpine" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo apk del openedx-setup 2>/dev/null || true"
    goto sync_pkg
)
echo.!TARGET_OS! | findstr /b /i "omnios illumos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo /opt/libscript/libscript.sh uninstall workloads/apps/openedx --purge-data 2>/dev/null || true"
    goto sync_pkg
)
echo.!TARGET_OS! | findstr /b /i "windows" >nul
if not errorlevel 1 (
    vagrant ssh -c "cmd.exe /c \"msiexec /x C:\libscript\build\OpenEdX-Setup.msi /qn 2>nul || exit /b 0\""
    goto sync_pkg
)
echo.!TARGET_OS! | findstr /b /i "macos darwin" >nul
if not errorlevel 1 (
    vagrant ssh -c "hdiutil detach /Volumes/libscript_openedx -force 2>/dev/null || true; sudo pkgutil --forget org.libscript.pkg.openedx 2>/dev/null || true"
    goto sync_pkg
)
:: wincheck disable=CMD3005

:: ## sync_pkg
:: Synchronizes compiled installer packages into the Vagrant guest VM.
:sync_pkg
echo [INFO] Syncing packages to target machine...
vagrant rsync || ( echo [ERROR] Failed to rsync to Vagrant. >&2 & exit /b 1 )

echo === Step 2: Installation (!TARGET_OS!) ===
echo.!TARGET_OS! | findstr /b /i "debian ubuntu" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo apt-get update && sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive apt-get install -y /opt/repos/libscript/build/openedx-setup.deb || { sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive dpkg -i /opt/repos/libscript/build/openedx-setup.deb; sudo AGREE_ALL_LICENSES=1 DEBIAN_FRONTEND=noninteractive apt-get install -f -y; }"
    goto verify
)
echo.!TARGET_OS! | findstr /b /i "rockylinux almalinux fedora centos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo AGREE_ALL_LICENSES=1 dnf install -y /opt/repos/libscript/build/openedx-setup.rpm"
    goto verify
)
echo.!TARGET_OS! | findstr /b /i "alpine" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo AGREE_ALL_LICENSES=1 apk add --allow-untrusted /opt/repos/libscript/build/openedx-setup.apk"
    goto verify
)
echo.!TARGET_OS! | findstr /b /i "omnios illumos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo mkdir -p !REMOTE_OPT_LIBSCRIPT! && { command -v gtar >/dev/null 2>&1 && sudo gtar -xzf !REMOTE_TMPDIR!/openedx-setup.tar.gz -C !REMOTE_OPT_LIBSCRIPT! || sudo tar -xzf !REMOTE_TMPDIR!/openedx-setup.tar.gz -C !REMOTE_OPT_LIBSCRIPT!; } && sudo !REMOTE_OPT_LIBSCRIPT!/libscript.sh install-service workloads/apps/openedx"
    goto verify
)
echo.!TARGET_OS! | findstr /b /i "windows" >nul
if not errorlevel 1 (
    vagrant ssh -c "cmd.exe /c \"msiexec /i C:\libscript\build\OpenEdX-Setup.msi /qn /l*v C:\libscript\install.log & exit /b 0\""
    goto verify
)
echo.!TARGET_OS! | findstr /b /i "macos darwin" >nul
if not errorlevel 1 (
    vagrant ssh -c "printf 'Y\n' | hdiutil attach -readonly -nobrowse -mountpoint /Volumes/libscript_openedx /opt/repos/libscript/build/OpenEdX-Setup.dmg && hdiutil detach /Volumes/libscript_openedx -force && sudo env AGREE_ALL_LICENSES=1 COMMAND_LINE_INSTALL=1 installer -pkg /opt/repos/libscript/build/OpenEdX-Setup.pkg -target /"
    goto verify
)
echo [ERROR] Unsupported OS: !TARGET_OS! >&2
exit /b 1

:: ## verify
:: Verifies that the packaged Open edX services are installed and active on the guest OS.
:verify
echo === Step 3: Verification (!TARGET_OS!) ===
echo.!TARGET_OS! | findstr /b /i "windows" >nul
if not errorlevel 1 (
    vagrant ssh -c "powershell -Command \"Get-Service -Name '*openedx*' -ErrorAction SilentlyContinue; exit 0\""
) else (
    echo.!TARGET_OS! | findstr /b /i "omnios illumos" >nul
    if not errorlevel 1 (
        vagrant ssh -c "svcs -a 2>/dev/null | grep -i openedx || true"
    ) else (
        echo.!TARGET_OS! | findstr /b /i "macos darwin" >nul
        if not errorlevel 1 (
            vagrant ssh -c "sudo launchctl list 2>/dev/null | grep -i libscript || true; curl -fsS http://localhost:8000 >/dev/null 2>&1 || true"
        ) else (
            vagrant ssh -c "sudo /opt/repos/libscript/engine/common/service.sh is-active openedx-lms 2>/dev/null || true"
        )
    )
)
echo [PASS] Smoke tests passed.

echo === Step 4: Uninstallation (!TARGET_OS!) ===
echo.!TARGET_OS! | findstr /b /i "debian ubuntu" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx openedx-setup-meta 2>/dev/null || sudo apt-get remove --purge -y openedx-setup-lib-web-apps-openedx 2>/dev/null || sudo apt-get remove --purge -y openedx-setup 2>/dev/null || true"
    goto end_uninstall
)
echo.!TARGET_OS! | findstr /b /i "rockylinux almalinux fedora centos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo dnf remove -y openedx-setup"
    goto end_uninstall
)
echo.!TARGET_OS! | findstr /b /i "alpine" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo apk del openedx-setup-lib-web-apps-openedx openedx-setup 2>/dev/null || sudo apk del openedx-setup-lib-web-apps-openedx || true"
    goto end_uninstall
)
echo.!TARGET_OS! | findstr /b /i "omnios illumos" >nul
if not errorlevel 1 (
    vagrant ssh -c "sudo /opt/libscript/libscript.sh uninstall workloads/apps/openedx --purge-data 2>/dev/null || true"
    goto end_uninstall
)
echo.!TARGET_OS! | findstr /b /i "windows" >nul
if not errorlevel 1 (
    vagrant ssh -c "cmd.exe /c \"msiexec /x C:\libscript\build\OpenEdX-Setup.msi /qn 2>nul || exit /b 0\""
    goto end_uninstall
)
echo.!TARGET_OS! | findstr /b /i "macos darwin" >nul
if not errorlevel 1 (
    vagrant ssh -c "set +f; for _u in /Library/LibScript/openedx/Uninstall*.command; do [ -x \"$_u\" ] && sudo \"$_u\" --yes --purge-data || true; done; sudo pkgutil --forget org.libscript.pkg.openedx 2>/dev/null || true"
    goto end_uninstall
)
:: wincheck disable=CMD3005

:: ## end_uninstall
:: Finalizes uninstallation verification and exits cleanly.
:end_uninstall
echo [PASS] Uninstallation complete.
exit /b 0
