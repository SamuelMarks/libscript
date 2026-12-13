@echo off
REM # env_base.cmd
REM ## Overview
REM Foundational environment initialization module for LibScript components on Windows. Resolves the component
REM package name, active version, and idempotently prepends isolated `libscript` or `winget`/`choco`/`scoop` FHS binary directories to `PATH`.
REM ## Usage
REM call "%LIBSCRIPT_ROOT_DIR%\engine\common\env_base.cmd" [dir] [version] [extra_path]

setlocal EnableDelayedExpansion
set "CALLER_FILE=!THIS_FILE!"
set "_EB_CALLER_DIR=!CALLER_SCRIPT_DIR!"
if "!_EB_CALLER_DIR!"=="" set "_EB_CALLER_DIR=!EB_CALLER_SCRIPT_DIR!"
if "!_EB_CALLER_DIR!"=="" set "_EB_CALLER_DIR=!SCRIPT_DIR!"

set "THIS_FILE=%~f0"

if defined STACK (
    echo "%STACK%" | findstr /I /C:":%THIS_FILE%:" >nul 2>&1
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
if "!CALLER_SCRIPT_DIR!"=="" set "CALLER_SCRIPT_DIR="
if "!EB_CALLER_SCRIPT_DIR!"=="" set "EB_CALLER_SCRIPT_DIR="
if "!LIBSCRIPT_DEBUG!"=="" set "LIBSCRIPT_DEBUG="
if "!IS_MSDOS!"=="" set "IS_MSDOS="
if "!LIBSCRIPT_DOS_83!"=="" set "LIBSCRIPT_DOS_83="
if "!PACKAGE_NAME!"=="" set "PACKAGE_NAME="
if "!LIBSCRIPT_VERSION!"=="" set "LIBSCRIPT_VERSION="
if "!LIBSCRIPT_CLI_VARIANT!"=="" set "LIBSCRIPT_CLI_VARIANT="
if "!LIBSCRIPT_VARIANT!"=="" set "LIBSCRIPT_VARIANT="
if "!LIBSCRIPT_DEFAULT_INSTALL_METHOD!"=="" set "LIBSCRIPT_DEFAULT_INSTALL_METHOD="
if "!LIBSCRIPT_GLOBAL_INSTALL_METHOD!"=="" set "LIBSCRIPT_GLOBAL_INSTALL_METHOD="
if "!LIBSCRIPT_DATA_DIR!"=="" set "LIBSCRIPT_DATA_DIR="
if "%LIBSCRIPT_HOME%"=="" (
    if "%IS_MSDOS%"=="1" (
        set "LIBSCRIPT_HOME=C:\LIBSCRIP"
    ) else if "%LIBSCRIPT_DOS_83%"=="1" (
        set "LIBSCRIPT_HOME=C:\LIBSCRIP"
    ) else (
        set "LIBSCRIPT_HOME=%USERPROFILE%\.libscript"
    )
)
set "_EB_PKG=%~1"
if not "!_EB_PKG!"=="" if exist "!_EB_PKG!" (
    for %%D in ("!_EB_PKG!") do set "_EB_PKG=%%~nxD"
)
if "!_EB_PKG!"=="" set "_EB_PKG=%PACKAGE_NAME%"
if "!_EB_PKG!"=="" if not "!_EB_CALLER_DIR!"=="" (
    set "_EB_DIR=!_EB_CALLER_DIR!"
    if "!_EB_DIR:~-1!"=="\" set "_EB_DIR=!_EB_DIR:~0,-1!"
    for %%N in ("!_EB_DIR!") do set "_EB_PKG=%%~nxN"
)
if "!_EB_PKG!"=="" if not "!CALLER_FILE!"=="" (
    for %%D in ("!CALLER_FILE!") do set "_EB_DIR=%%~dpD"
    if defined _EB_DIR if "!_EB_DIR:~-1!"=="\" set "_EB_DIR=!_EB_DIR:~0,-1!"
    for %%N in ("!_EB_DIR!") do set "_EB_PKG=%%~nxN"
)
set "_EB_VER=%~2"
set "_EB_PKG_UP="
if not "!_EB_PKG!"=="" (
    set "_EB_PKG_UP=!_EB_PKG:-=_!"
    for %%U in (A B C D E F G H I J K L M N O P Q R S T U V W X Y Z) do set "_EB_PKG_UP=!_EB_PKG_UP:%%U=%%U!"
    if /i "!_EB_PKG_UP!"=="7ZIP" set "_EB_PKG_UP=SEVENZIP"
    if "!_EB_VER!"=="" (
        REM wincheck disable=CMD2012
        for %%V in ("!_EB_PKG_UP!_VERSION") do set "_EB_VER=!%%~V!"
    )
)
if "!_EB_VER!"=="" set "_EB_VER=%LIBSCRIPT_VERSION%"
if "!_EB_VER!"=="" set "_EB_VER=latest"

set "_NEW_PATH=!PATH!"
if not "!_EB_PKG!"=="" if /i not "!_EB_PKG!"=="_common" if /i not "!_EB_PKG!"=="_noop" (
    set "_EB_PREFER_DISTRO=0"
    for %%M in (distro system os-native official) do (
        if /i "%LIBSCRIPT_CLI_VARIANT%"=="%%M" set "_EB_PREFER_DISTRO=1"
        if /i "%LIBSCRIPT_VARIANT%"=="%%M" set "_EB_PREFER_DISTRO=1"
        if /i "%LIBSCRIPT_DEFAULT_INSTALL_METHOD%"=="%%M" set "_EB_PREFER_DISTRO=1"
        if /i "%LIBSCRIPT_GLOBAL_INSTALL_METHOD%"=="%%M" set "_EB_PREFER_DISTRO=1"
        REM wincheck disable=CMD2012
        for %%V in ("!_EB_PKG_UP!_VARIANT") do if /i "!%%~V!"=="%%M" set "_EB_PREFER_DISTRO=1"
    )
    set "DOS83_COMP=!_EB_PKG!"
    if exist "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" (
        set "_EB_D83_ST=!STACK!"
        set "STACK="
        call "!LIBSCRIPT_ROOT_DIR!\engine\common\dos_83.cmd" :libscript_dos83_comp "!_EB_PKG!" >nul 2>&1
        set "STACK=!_EB_D83_ST!"
    )
    set "_EB_RCPT=!LIBSCRIPT_DATA_DIR!"
    if "!_EB_RCPT!"=="" set "_EB_RCPT=!LIBSCRIPT_HOME!\data"
    if exist "!_EB_RCPT!\receipts\!_EB_PKG!\install_receipt.json" (
        findstr /I /R /C:".variant.[ 	]*:[ 	]*.distro[^-a-zA-Z0-9_]" "!_EB_RCPT!\receipts\!_EB_PKG!\install_receipt.json" >nul 2>&1
        if not errorlevel 1 set "_EB_PREFER_DISTRO=1"
    ) else if exist "!LIBSCRIPT_HOME!\DATA\RECEIPTS\!DOS83_COMP!\RECEIPT.JSN" (
        findstr /I /R /C:".variant.[ 	]*:[ 	]*.distro[^-a-zA-Z0-9_]" "!LIBSCRIPT_HOME!\DATA\RECEIPTS\!DOS83_COMP!\RECEIPT.JSN" >nul 2>&1
        if not errorlevel 1 set "_EB_PREFER_DISTRO=1"
    )

    set "_EB_ADDED=0"
    if "!_EB_PREFER_DISTRO!"=="1" (
        call :discover_win_distro_paths "!_EB_PKG!" "!_EB_VER!"
        set "_EB_ADDED=1"
    )

    if "!_EB_ADDED!"=="0" (
        set "_EB_ACT_VER="
        if exist "!LIBSCRIPT_HOME!\!DOS83_COMP!\ACTIVE.VER" set /p _EB_ACT_VER=<"!LIBSCRIPT_HOME!\!DOS83_COMP!\ACTIVE.VER"
        for %%C in ("!LIBSCRIPT_HOME!\!DOS83_COMP!\!_EB_VER!\bin" "!LIBSCRIPT_HOME!\!DOS83_COMP!\!_EB_ACT_VER!\bin" "!LIBSCRIPT_HOME!\!DOS83_COMP!\default\bin" "!LIBSCRIPT_HOME!\!_EB_PKG!\!_EB_VER!\bin" "!LIBSCRIPT_HOME!\!_EB_PKG!\v!_EB_VER!\bin" "!LIBSCRIPT_HOME!\!_EB_PKG!\default\bin" "!LIBSCRIPT_HOME!\!_EB_PKG!\latest\bin") do (
            set "_CAND=%%~C"
            if exist "!_CAND!" (
                if "!_EB_ADDED!"=="0" (
                    call :prepend_path "!_CAND!"
                    set "_EB_ADDED=1"
                )
            )
        )
    )
    if "!_EB_ADDED!"=="0" if exist "!LIBSCRIPT_HOME!\!_EB_PKG!" (
        set "_EB_FALLBACK="
        for /d %%S in ("!LIBSCRIPT_HOME!\!_EB_PKG!\*") do (
            if exist "%%~fS\bin" set "_EB_FALLBACK=%%~fS\bin"
        )
        if not "!_EB_FALLBACK!"=="" (
            call :prepend_path "!_EB_FALLBACK!"
            set "_EB_ADDED=1"
        )
    )
)
if not "%~3"=="" (
    call :prepend_path "%~3"
)
goto :_env_base_export

REM ## _eb_path_contains
REM Returns 0 if semicolon-delimited path list (%~1) already contains entry (%~2).
:_eb_path_contains
echo ";%~1;" | findstr /I /C:";%~2;" >nul 2>&1
exit /b !errorlevel!

REM ## prepend_path
REM Prepends directory (%1) to _NEW_PATH if it exists and is not already present.
:prepend_path
set "_PP_D=%~1"
if "!_PP_D!"=="" exit /b 0
if not exist "!_PP_D!" exit /b 0
call :_eb_path_contains "!_NEW_PATH!" "!_PP_D!"
if errorlevel 1 set "_NEW_PATH=!_PP_D!;!_NEW_PATH!"
exit /b 0

REM ## discover_win_distro_paths
REM Probes WinGet, Chocolatey, Scoop, Program Files, and LocalAppData paths for component (%1, %2).
:discover_win_distro_paths
set "_DW_PKG=%~1"
set "_DW_VER=%~2"
set "_DW_MAJ="
if defined _DW_VER (
    for /f "tokens=1 delims=." %%M in ("!_DW_VER:v=!") do set "_DW_MAJ=%%M"
)
if /i "!_DW_PKG!"=="nodejs" (
    call :prepend_path "%ProgramFiles%\nodejs"
    call :prepend_path "%USERPROFILE%\scoop\apps\nodejs-lts\current\bin"
    call :prepend_path "%USERPROFILE%\scoop\apps\nodejs\current\bin"
)
if /i "!_DW_PKG!"=="postgres" (
    if exist "%ProgramFiles%\PostgreSQL\!_DW_MAJ!\bin" call :prepend_path "%ProgramFiles%\PostgreSQL\!_DW_MAJ!\bin"
    for /d %%G in ("%ProgramFiles%\PostgreSQL\*") do (
        if exist "%%~fG\bin" call :prepend_path "%%~fG\bin"
    )
    call :prepend_path "%USERPROFILE%\scoop\apps\postgresql\current\bin"
)
if /i "!_DW_PKG!"=="mysql" (
    for /d %%G in ("%ProgramFiles%\MySQL\MySQL Server *") do (
        if exist "%%~fG\bin" call :prepend_path "%%~fG\bin"
    )
    call :prepend_path "%USERPROFILE%\scoop\apps\mysql\current\bin"
)
if /i "!_DW_PKG!"=="mariadb" (
    for /d %%G in ("%ProgramFiles%\MariaDB *") do (
        if exist "%%~fG\bin" call :prepend_path "%%~fG\bin"
    )
    call :prepend_path "%USERPROFILE%\scoop\apps\mariadb\current\bin"
)
if /i "!_DW_PKG!"=="redis" (
    call :prepend_path "%ProgramFiles%\Redis"
    call :prepend_path "%ProgramFiles%\Memurai"
    call :prepend_path "%USERPROFILE%\scoop\apps\redis\current"
)
if /i "!_DW_PKG!"=="rabbitmq" (
    for /d %%G in ("%ProgramFiles%\RabbitMQ Server\rabbitmq_server-*") do (
        if exist "%%~fG\sbin" call :prepend_path "%%~fG\sbin"
    )
)
if /i "!_DW_PKG!"=="rust" (
    call :prepend_path "%USERPROFILE%\.cargo\bin"
)
call :prepend_path "%ProgramFiles%\!_DW_PKG!\bin"
call :prepend_path "%ProgramFiles%\!_DW_PKG!"
call :prepend_path "%ProgramFiles(x86)%\!_DW_PKG!\bin"
call :prepend_path "%ProgramFiles(x86)%\!_DW_PKG!"
call :prepend_path "%LOCALAPPDATA%\Programs\!_DW_PKG!\bin"
call :prepend_path "%LOCALAPPDATA%\Programs\!_DW_PKG!"
call :prepend_path "%USERPROFILE%\scoop\apps\!_DW_PKG!\current\bin"
call :prepend_path "%USERPROFILE%\scoop\apps\!_DW_PKG!\current"
call :prepend_path "%ProgramFiles%\LLVM\bin"
call :prepend_path "%ProgramFiles%\Go\bin"
call :prepend_path "%ProgramFiles%\dotnet"
call :prepend_path "%ProgramData%\chocolatey\bin"
call :prepend_path "%USERPROFILE%\scoop\shims"
for /d %%P in ("C:\Python*" "%ProgramFiles%\Python*" "%LOCALAPPDATA%\Programs\Python\Python*") do (
    if exist "%%~fP\Scripts" call :prepend_path "%%~fP\Scripts"
    if exist "%%~fP\python.exe" call :prepend_path "%%~fP"
)
for /d %%T in ("C:\tools\*") do (
    if exist "%%~fT\bin" (
        call :prepend_path "%%~fT\bin"
    ) else (
        call :prepend_path "%%~fT"
    )
)
exit /b 0

REM ## _env_base_export
REM Exports resolved LIBSCRIPT_ROOT_DIR, LIBSCRIPT_HOME, and PATH to the caller scope.
:_env_base_export
endlocal & set "LIBSCRIPT_ROOT_DIR=%LIBSCRIPT_ROOT_DIR%" & set "LIBSCRIPT_HOME=%LIBSCRIPT_HOME%" & set "PATH=%_NEW_PATH%"
exit /b 0
