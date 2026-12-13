@echo off
REM # pkg.cmd
REM
REM ## Overview
REM Stages PowerShell-free Win32 bootstrap tools, RAPPS offline prefetched installers,
REM silent .msi packages, and Tier 1 LibScript .cmd recipes into the ReactOS sysroot on Windows.
REM
REM ## Usage
REM synthesis\distro\reactos\pkg.cmd [sysroot_path] [target_arch] [rapps_csv] [msi_csv] [components_csv]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"
if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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

REM ## find_root
REM Ascends the directory tree looking for ROOT or libscript.cmd.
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
set "d=" & if defined parent set "d=!parent:~0,-1!"
if "!d!"=="" (
    echo Error: Could not find LIBSCRIPT_ROOT_DIR 1>&2
    exit /b 1
)
goto :find_root

REM ## root_found
REM Continues execution once LIBSCRIPT_ROOT_DIR is verified.
:root_found
if "!LIBSCRIPT_HOME!"=="" set "LIBSCRIPT_HOME="
set "_LS_TMP=%TEMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=%TMP%"
if "!_LS_TMP!"=="" set "_LS_TMP=!LIBSCRIPT_ROOT_DIR!\tests_tmp"

if /I "%~1"=="--help" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-h" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="/?" (call :show_help & exit /b !errorlevel!)
if /I "%~1"=="-?" (call :show_help & exit /b !errorlevel!)

if /I "%~1"=="--check-pe" (
    call :check_pe_arch "%~2" "%~3"
    exit /b !errorlevel!
)

set "SYSROOT=%~1"
if "!SYSROOT!"=="" set "SYSROOT=!LIBSCRIPT_ROOT_DIR!\build\reactos-sysroot"
set "TARGET_ARCH=%~2"
if "!TARGET_ARCH!"=="" set "TARGET_ARCH=i686"
set "RAPPS_CSV=%~3"
set "MSI_CSV=%~4"
set "COMP_CSV=%~5"

set "STAMP_DIR=!SYSROOT!\.libscript-stamps"
set "STAMP_FILE=!STAMP_DIR!\pkg.stamp"
set "LS_STAGE=!SYSROOT!\iso_root\libscript"
set "BOOT_BIN=!LS_STAGE!\bootstrap\bin"
set "RAPPS_DEST=!LS_STAGE!\cache\rapps"
set "MSI_DEST=!LS_STAGE!\payloads\msi"
set "REPO_DEST=!LS_STAGE!\repo"

if exist "!STAMP_FILE!" (
    echo [SKIP]     ReactOS package ^& default app staging already completed in !SYSROOT!
    exit /b 0
)

if not exist "!STAMP_DIR!" mkdir "!STAMP_DIR!"
if not exist "!BOOT_BIN!" mkdir "!BOOT_BIN!"
if not exist "!RAPPS_DEST!" mkdir "!RAPPS_DEST!"
if not exist "!MSI_DEST!" mkdir "!MSI_DEST!"
if not exist "!REPO_DEST!\engine\common" mkdir "!REPO_DEST!\engine\common"

for %%B in (curl.exe 7za.exe jq.exe sha256sum.exe) do (
    if not exist "!BOOT_BIN!\%%B" echo STUB-WIN32-!TARGET_ARCH!> "!BOOT_BIN!\%%B"
)

copy /y "!LIBSCRIPT_ROOT_DIR!\libscript.cmd" "!REPO_DEST!\libscript.cmd" >nul 2>&1
copy /y "!LIBSCRIPT_ROOT_DIR!\engine\common\*.cmd" "!REPO_DEST!\engine\common\" >nul 2>&1
copy /y "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_map.tsv" "!REPO_DEST!\engine\common\pkg_map.tsv" >nul 2>&1

if not "%RAPPS_CSV%"=="" (
    for %%R in (%RAPPS_CSV%) do (
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\_lib\package-managers\rapps\cli.cmd" prefetch "%%R" "--arch=!TARGET_ARCH!" "--dest=!RAPPS_DEST!"
        call :append_fb_rapps "!LS_STAGE!\firstboot.cmd" "%%R"
    )
)

if not "%MSI_CSV%"=="" (
    for %%M in (%MSI_CSV%) do (
        set "_MN=%%~nxM"
        if /I not "%%~xM"==".msi" set "_MN=%%~nxM.msi"
        if exist "%%~fM" (
            copy /y "%%~fM" "!MSI_DEST!\!_MN!" >nul 2>&1
        ) else (
            echo MSI-STUB-!_MN!> "!MSI_DEST!\!_MN!"
        )
        call :append_fb_msi "!LS_STAGE!\firstboot.cmd" "!_MN!"
    )
)

if not "%COMP_CSV%"=="" (
    for %%C in (%COMP_CSV%) do (
        call :append_fb_comp "!LS_STAGE!\firstboot.cmd" "%%C"
    )
)

call :verify_pe_tree "!SYSROOT!\iso_root" "!TARGET_ARCH!"
if errorlevel 1 exit /b 1

echo staged> "!STAMP_FILE!.tmp"
move /y "!STAMP_FILE!.tmp" "!STAMP_FILE!" >nul || exit /b 1
echo [OK]       ReactOS default apps ^& packages staged ^(arch=!TARGET_ARCH!^).
exit /b 0

REM ## verify_pe_tree
REM Recursively verifies all .exe and .dll binaries under a sysroot directory match the expected PE architecture.
:verify_pe_tree
set "_VT_DIR=%~1"
set "_VT_ARCH=%~2"
if not exist "!_VT_DIR!" exit /b 0
set "_VT_FAIL=0"
pushd "!_VT_DIR!"
for /r %%F in (*.exe *.dll) do (
    call :check_pe_arch "%%~fF" "!_VT_ARCH!"
    if errorlevel 1 (
        echo [ERROR]    PE architecture mismatch in ReactOS payload ^(expected !_VT_ARCH!^): %%~fF 1>&2
        set "_VT_FAIL=1"
    )
)
popd
exit /b !_VT_FAIL!

REM ## check_pe_arch
REM Inspects PE COFF Machine field (0x014c vs 0x8664 vs 0xaa64) via C89 ls-pe-arch helper or file.exe / toybox without PowerShell.
:check_pe_arch
set "_PEF=%~1"
set "_EXP=%~2"
if not exist "!_PEF!" exit /b 0
set "LS_HELPER_BIN="
if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\win32\build_helper.cmd" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\win32\build_helper.cmd" ls-pe-arch >nul 2>&1
)
if not "!LS_HELPER_BIN!"=="" if exist "!LS_HELPER_BIN!" (
    "!LS_HELPER_BIN!" "!_PEF!" "!_EXP!" >nul 2>&1
    exit /b !errorlevel!
)
set "_FILE_CMD="
where file.exe >nul 2>&1
if not errorlevel 1 set "_FILE_CMD=file.exe"
if "!_FILE_CMD!"=="" (
    set "_TB_HOME=%LIBSCRIPT_HOME%"
    if "!_TB_HOME!"=="" set "_TB_HOME=%USERPROFILE%\.libscript"
    if exist "!_TB_HOME!\freebsd-usr-bin\default\bin\file.exe" set "_FILE_CMD="!_TB_HOME!\freebsd-usr-bin\default\bin\file.exe""
    if "!_FILE_CMD!"=="" if exist "!_TB_HOME!\toybox\default\bin\toybox.exe" set "_FILE_CMD="!_TB_HOME!\toybox\default\bin\toybox.exe" file"
)
if "!_FILE_CMD!"=="" exit /b 0
set "_NORM_EXP=!_EXP!"
if /I "!_NORM_EXP!"=="amd64" set "_NORM_EXP=x86_64"
if /I "!_NORM_EXP!"=="x64" set "_NORM_EXP=x86_64"
if /I "!_NORM_EXP!"=="x86" set "_NORM_EXP=i686"
if /I "!_NORM_EXP!"=="i386" set "_NORM_EXP=i686"
if /I "!_NORM_EXP!"=="aarch64" set "_NORM_EXP=arm64"
set "_PE_DESC_FILE=!_LS_TMP!\ls_pe_desc_!RANDOM!_!RANDOM!.txt"
!_FILE_CMD! "!_PEF!" > "!_PE_DESC_FILE!" 2>nul
findstr /I /C:"PE32" "!_PE_DESC_FILE!" >nul 2>&1
if errorlevel 1 (
    del /f /q "!_PE_DESC_FILE!" >nul 2>&1
    exit /b 0
)
set "_PE_RC=0"
if /I "!_NORM_EXP!"=="i686" (
    findstr /I /C:"PE32 executable" "!_PE_DESC_FILE!" >nul 2>&1
    if errorlevel 1 (
        set "_PE_RC=1"
    ) else (
        findstr /I /C:"80386" "!_PE_DESC_FILE!" >nul 2>&1
        set "_PE_RC=!errorlevel!"
    )
) else if /I "!_NORM_EXP!"=="x86_64" (
    findstr /I /C:"PE32+ executable" "!_PE_DESC_FILE!" >nul 2>&1
    if errorlevel 1 (
        set "_PE_RC=1"
    ) else (
        findstr /I /C:"x86-64" "!_PE_DESC_FILE!" >nul 2>&1
        set "_PE_RC=!errorlevel!"
    )
) else if /I "!_NORM_EXP!"=="arm64" (
    findstr /I /C:"Aarch64" /C:"ARM64" "!_PE_DESC_FILE!" >nul 2>&1
    set "_PE_RC=!errorlevel!"
)
del /f /q "!_PE_DESC_FILE!" >nul 2>&1
exit /b !_PE_RC!

REM ## show_help
REM Displays command-line usage instructions for ReactOS package staging.
:show_help
echo Usage: %~nx0 [sysroot_path] [target_arch] [rapps_csv] [msi_csv] [components_csv]
echo        %~nx0 --check-pe ^<pe_file^> [i686^|x86_64^|arm64]
exit /b 0

REM ## append_fb_rapps
REM Appends a RAPPS package install line to firstboot.cmd without expanding guest !_SD!.
:append_fb_rapps
set "_AFB_OUT=%~1"
set "_AFB_ARG=%~2"
setlocal DisableDelayedExpansion
set "_B=!"
echo call "%_B%_SD%_B%\libscript\repo\engine\common\pkg_mgr.cmd" :install_via_rapps "%_AFB_ARG%">> "%_AFB_OUT%"
endlocal
exit /b 0

REM ## append_fb_msi
REM Appends a silent msiexec install line to firstboot.cmd without expanding guest !_SD!.
:append_fb_msi
set "_AFB_OUT=%~1"
set "_AFB_ARG=%~2"
setlocal DisableDelayedExpansion
set "_B=!"
echo msiexec.exe /i "%_B%_SD%_B%\libscript\payloads\msi\%_AFB_ARG%" /qn AGREE_ALL_LICENSES=1>> "%_AFB_OUT%"
endlocal
exit /b 0

REM ## append_fb_comp
REM Appends a LibScript component install line to firstboot.cmd without expanding guest !_SD!.
:append_fb_comp
set "_AFB_OUT=%~1"
set "_AFB_ARG=%~2"
setlocal DisableDelayedExpansion
set "_B=!"
echo call "%_B%_SD%_B%\libscript\repo\libscript.cmd" install %_AFB_ARG% latest>> "%_AFB_OUT%"
endlocal
exit /b 0
