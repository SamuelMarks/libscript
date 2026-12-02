@echo off
:: # extract.cmd
:: ## Overview
:: Unified Tier 0 (T0) Windows Batch archive and native OS installer extraction library supporting
:: `.zip`, `.7z`, `.tar.*`, Windows Installer (`.msi`), macOS Flat Packages (`.pkg`), and Apple Disk Images (`.dmg`).
:: ## Usage
:: call "%LIBSCRIPT_ROOT_DIR%\engine\common\extract.cmd" [:libscript_extract_archive] "<archive>" "<dest_dir>" [strip_components] [url_or_hint]

setlocal EnableDelayedExpansion
set "THIS_FILE=%~f0"

if defined STACK (
    echo "!STACK!" | findstr /I /C:":!THIS_FILE!:" >nul 2>&1
    if not errorlevel 1 (
        if "%LIBSCRIPT_DEBUG%"=="1" echo [STOP] processing "!THIS_FILE!" >&2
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

if "%~1"=="" exit /b 0
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help
if /i "%~1"=="/?" goto :show_help
if /i "%~1"==":libscript_extract_archive" shift
if /i "%~1"==":libscript_extract_pkg" (
    shift
    call :libscript_extract_pkg "%~1" "%~2"
    exit /b !errorlevel!
)
if /i "%~1"==":libscript_extract_dmg" (
    shift
    call :libscript_extract_dmg "%~1" "%~2"
    exit /b !errorlevel!
)
if /i "%~1"==":libscript_extract_msi" (
    shift
    call :libscript_extract_msi "%~1" "%~2"
    exit /b !errorlevel!
)
call :libscript_extract_archive "%~1" "%~2" "%~3" "%~4"
exit /b !errorlevel!

:: ## show_help
:: Prints CLI usage instructions for extract.cmd.
:show_help
echo Usage: extract.cmd ^<archive^> ^<dest_dir^> [strip_components] [url_or_hint]
exit /b 0

:: ## resolve_7z
:: Resolves 7za or 7z from PATH or isolated LIBSCRIPT_HOME directories into _EXT_7Z.
:resolve_7z
set "_EXT_7Z="
set "_ext_home=%LIBSCRIPT_HOME%"
if "!_ext_home!"=="" set "_ext_home=%USERPROFILE%\.libscript"
where 7za >nul 2>&1
if not errorlevel 1 (
    set "_EXT_7Z=7za"
    exit /b 0
)
where 7z >nul 2>&1
if not errorlevel 1 (
    set "_EXT_7Z=7z"
    exit /b 0
)
if exist "!_ext_home!\bin\7za.exe" (
    set "_EXT_7Z=!_ext_home!\bin\7za.exe"
    exit /b 0
)
if exist "!_ext_home!\7zip\default\bin\7za.exe" (
    set "_EXT_7Z=!_ext_home!\7zip\default\bin\7za.exe"
    exit /b 0
)
if exist "!_ext_home!\7zip\default\bin\7z.exe" (
    set "_EXT_7Z=!_ext_home!\7zip\default\bin\7z.exe"
    exit /b 0
)
exit /b 1

:: ## detect_format
:: Infers archive or installer format from hint or archive filename into _EXT_FMT.
:detect_format
set "_EXT_FMT=unknown"
for %%R in ("%~2" "%~1") do (
    set "_ref=%%~R"
    if not "!_ref!"=="" (
        for /f "tokens=1 delims=?#" %%C in ("!_ref!") do set "_clean=%%~C"
        if "!_EXT_FMT!"=="unknown" (
            if /i "!_clean:~-7!"==".tar.gz" set "_EXT_FMT=tar.gz"
            if /i "!_clean:~-4!"==".tgz" set "_EXT_FMT=tar.gz"
            if /i "!_clean:~-7!"==".tar.xz" set "_EXT_FMT=tar.xz"
            if /i "!_clean:~-4!"==".txz" set "_EXT_FMT=tar.xz"
            if /i "!_clean:~-8!"==".tar.bz2" set "_EXT_FMT=tar.bz2"
            if /i "!_clean:~-5!"==".tbz2" set "_EXT_FMT=tar.bz2"
            if /i "!_clean:~-8!"==".tar.zst" set "_EXT_FMT=tar.zst"
            if /i "!_clean:~-4!"==".tar" set "_EXT_FMT=tar"
            if /i "!_clean:~-4!"==".zip" set "_EXT_FMT=zip"
            if /i "!_clean:~-3!"==".7z" set "_EXT_FMT=7z"
            if /i "!_clean:~-4!"==".pkg" set "_EXT_FMT=pkg"
            if /i "!_clean:~-5!"==".mpkg" set "_EXT_FMT=pkg"
            if /i "!_clean:~-4!"==".dmg" set "_EXT_FMT=dmg"
            if /i "!_clean:~-4!"==".msi" set "_EXT_FMT=msi"
        )
    )
)
exit /b 0

:: ## libscript_extract_msi
:: Extracts an MSI database on Windows via msiextract or msiexec /a or 7z.
:libscript_extract_msi
set "_lem_arc=%~f1"
set "_lem_dest=%~f2"
if not exist "!_lem_dest!" mkdir "!_lem_dest!"
set "_ext_home=%LIBSCRIPT_HOME%"
if "!_ext_home!"=="" set "_ext_home=%USERPROFILE%\.libscript"
where msiextract >nul 2>&1
if not errorlevel 1 (
    msiextract -C "!_lem_dest!" "!_lem_arc!" >nul 2>&1
    if not errorlevel 1 exit /b 0
)
if exist "!_ext_home!\msi-rs\default\bin\msiextract.exe" (
    "!_ext_home!\msi-rs\default\bin\msiextract.exe" -C "!_lem_dest!" "!_lem_arc!" >nul 2>&1
    if not errorlevel 1 exit /b 0
)
where msiexec.exe >nul 2>&1
if not errorlevel 1 (
    msiexec.exe /a "!_lem_arc!" /qn TARGETDIR="!_lem_dest!" >nul 2>&1
    if not errorlevel 1 exit /b 0
)
call :resolve_7z
if defined _EXT_7Z (
    "!_EXT_7Z!" x -y -o"!_lem_dest!" "!_lem_arc!" >nul 2>&1
    if not errorlevel 1 exit /b 0
)
echo [ERROR] Unable to extract .msi package !_lem_arc! 1>&2
exit /b 1

:: ## libscript_extract_pkg
:: Extracts a macOS Flat Package (.pkg) on Windows via xar + bsdtar/tar or 7z.
:libscript_extract_pkg
set "_lep_arc=%~f1"
set "_lep_dest=%~f2"
if not exist "!_lep_dest!" mkdir "!_lep_dest!"
set "_lep_work=%TEMP%\ls_ext_pkg_!RANDOM!_!RANDOM!"
if not exist "!_lep_work!" mkdir "!_lep_work!"
set "_ext_home=%LIBSCRIPT_HOME%"
if "!_ext_home!"=="" set "_ext_home=%USERPROFILE%\.libscript"

set "_xar_bin="
where xar >nul 2>&1
if not errorlevel 1 set "_xar_bin=xar"
if "!_xar_bin!"=="" if exist "!_ext_home!\xar\default\bin\xar.exe" set "_xar_bin=!_ext_home!\xar\default\bin\xar.exe"
if defined _xar_bin (
    pushd "!_lep_work!"
    "!_xar_bin!" -xf "!_lep_arc!" >nul 2>&1
    popd
) else (
    call :resolve_7z
    if defined _EXT_7Z (
        "!_EXT_7Z!" x -y -o"!_lep_work!" "!_lep_arc!" >nul 2>&1
    )
)

if exist "!_lep_work!\Payload" (
    tar -xf "!_lep_work!\Payload" -C "!_lep_dest!" 2>nul
)
for /d %%P in ("!_lep_work!\*.pkg") do (
    if exist "%%~fP\Payload" (
        tar -xf "%%~fP\Payload" -C "!_lep_dest!" 2>nul
    )
)
for /d %%A in ("!_lep_dest!\*.app") do (
    if exist "%%~fA\Contents\MacOS" (
        if not exist "!_lep_dest!\bin" mkdir "!_lep_dest!\bin"
        xcopy /E /I /Y "%%~fA\Contents\MacOS\*" "!_lep_dest!\bin\" >nul 2>&1
    )
)
if exist "!_lep_work!" rmdir /s /q "!_lep_work!" >nul 2>&1
exit /b 0

:: ## libscript_extract_dmg
:: Extracts an Apple Disk Image (.dmg) on Windows via libdmg-hfsplus (dmg + hfsplus) or 7z.
:libscript_extract_dmg
set "_led_arc=%~f1"
set "_led_dest=%~f2"
if not exist "!_led_dest!" mkdir "!_led_dest!"
set "_led_work=%TEMP%\ls_ext_dmg_!RANDOM!_!RANDOM!"
if not exist "!_led_work!" mkdir "!_led_work!"
set "_ext_home=%LIBSCRIPT_HOME%"
if "!_ext_home!"=="" set "_ext_home=%USERPROFILE%\.libscript"

set "_dmg_bin="
set "_hfs_bin="
where dmg >nul 2>&1
if not errorlevel 1 set "_dmg_bin=dmg"
if "!_dmg_bin!"=="" if exist "!_ext_home!\libdmg-hfsplus\default\bin\dmg.exe" set "_dmg_bin=!_ext_home!\libdmg-hfsplus\default\bin\dmg.exe"
where hfsplus >nul 2>&1
if not errorlevel 1 set "_hfs_bin=hfsplus"
if "!_hfs_bin!"=="" if exist "!_ext_home!\libdmg-hfsplus\default\bin\hfsplus.exe" set "_hfs_bin=!_ext_home!\libdmg-hfsplus\default\bin\hfsplus.exe"

if defined _dmg_bin if defined _hfs_bin (
    "!_dmg_bin!" extract "!_led_arc!" "!_led_work!\raw.hfs" >nul 2>&1
    if exist "!_led_work!\raw.hfs" (
        "!_hfs_bin!" "!_led_work!\raw.hfs" extractall / "!_led_dest!" >nul 2>&1
        if exist "!_led_work!" rmdir /s /q "!_led_work!" >nul 2>&1
        exit /b 0
    )
)

call :resolve_7z
if defined _EXT_7Z (
    "!_EXT_7Z!" x -y -o"!_led_work!\ext" "!_led_arc!" >nul 2>&1
    for %%H in ("!_led_work!\ext\*.hfs" "!_led_work!\ext\*.hfsx" "!_led_work!\ext\*.iso") do (
        if exist "%%~fH" (
            "!_EXT_7Z!" x -y -o"!_led_dest!" "%%~fH" >nul 2>&1
        )
    )
    xcopy /E /I /Y "!_led_work!\ext\*" "!_led_dest!\" >nul 2>&1
    for %%K in ("!_led_work!\ext\*.pkg") do (
        if exist "%%~fK" call :libscript_extract_pkg "%%~fK" "!_led_dest!"
    )
    if exist "!_led_work!" rmdir /s /q "!_led_work!" >nul 2>&1
    exit /b 0
)

if exist "!_led_work!" rmdir /s /q "!_led_work!" >nul 2>&1
echo [ERROR] Unable to extract .dmg image !_led_arc! 1>&2
exit /b 1

:: ## libscript_extract_archive
:: Unified dispatcher extracting .zip, .7z, .tar.*, .msi, .pkg, or .dmg archives into dest_dir.
:libscript_extract_archive
set "_lea_arc=%~1"
set "_lea_dest=%~2"
set "_lea_strip=%~3"
set "_lea_hint=%~4"
if "!_lea_strip!"=="" set "_lea_strip=0"
if "!_lea_arc!"=="" (
    echo [ERROR] Usage: extract.cmd ^<archive^> ^<dest_dir^> [strip_components] [url_or_hint] 1>&2
    exit /b 1
)
if not exist "!_lea_arc!" (
    echo [ERROR] Archive path does not exist: !_lea_arc! 1>&2
    exit /b 1
)
if not exist "!_lea_dest!" mkdir "!_lea_dest!"

call :detect_format "!_lea_arc!" "!_lea_hint!"
if "!_EXT_FMT!"=="msi" (
    call :libscript_extract_msi "!_lea_arc!" "!_lea_dest!"
    exit /b !errorlevel!
)
if "!_EXT_FMT!"=="pkg" (
    call :libscript_extract_pkg "!_lea_arc!" "!_lea_dest!"
    exit /b !errorlevel!
)
if "!_EXT_FMT!"=="dmg" (
    call :libscript_extract_dmg "!_lea_arc!" "!_lea_dest!"
    exit /b !errorlevel!
)
if "!_EXT_FMT!"=="zip" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!_lea_arc!" "!_lea_dest!"
    exit /b !errorlevel!
)
if "!_EXT_FMT!"=="7z" (
    call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!_lea_arc!" "!_lea_dest!"
    exit /b !errorlevel!
)
where tar >nul 2>&1
if not errorlevel 1 (
    if not "!_lea_strip!"=="0" (
        tar -xf "!_lea_arc!" -C "!_lea_dest!" --strip-components=!_lea_strip! 2>nul
        if not errorlevel 1 exit /b 0
    )
    tar -xf "!_lea_arc!" -C "!_lea_dest!" 2>nul
    if not errorlevel 1 exit /b 0
)
call "!LIBSCRIPT_ROOT_DIR!\engine\common\pkg_mgr.cmd" :libscript_extract_archive "!_lea_arc!" "!_lea_dest!"
exit /b !errorlevel!
