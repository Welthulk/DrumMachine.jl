@echo off
rem Starts the DrumMachine GUI on Windows from the project directory (counterpart of start_drum.sh).
rem   start_drum.bat              start (with build\drummachine.so, if present; asks to build it if not)
rem   start_drum.bat --build      build sysimage for faster startup (takes a few minutes), then start
rem   start_drum.bat --no-image   start without sysimage (no questions)
rem   start_drum.bat --player     only the setup player (for the stage), always with --prio
rem   start_drum.bat --prio       high process priority
rem   start_drum.bat --help       list the options; options can be combined
setlocal EnableExtensions
chcp 65001 >nul
cd /d "%~dp0" || exit /b 1

set "img=build\drummachine.so"
set "build=0"
set "noimage=0"
set "prio=0"
set "args="

where julia >nul 2>nul
if errorlevel 1 (
    echo Julia wurde nicht gefunden. Installation: winget install --name Julia --id 9NJNWW8PVKMN -e -s msstore
    echo Danach ein neues Fenster öffnen und start_drum.bat erneut aufrufen.
    pause
    exit /b 1
)

:parse
if "%~1"=="" goto parsed
if /i "%~1"=="-h" goto usage
if /i "%~1"=="--help" goto usage
if /i "%~1"=="--build" (
    set "build=1"
) else if /i "%~1"=="--no-image" (
    set "noimage=1"
) else if /i "%~1"=="--prio" (
    set "prio=1"
) else if /i "%~1"=="--player" (
    set "prio=1"
    set "args=%args% --player"
) else (
    set "args=%args% %1"
)
shift
goto parse

:usage
echo Aufruf: start_drum.bat [Optionen]
echo.
echo   (ohne)        Start mit Sysimage build\drummachine.so, falls vorhanden und aktuell;
echo                 fehlt es oder ist es veraltet, wird gefragt, ob es gebaut werden soll
echo   --build       Sysimage neu bauen (einige Minuten), danach starten
echo   --no-image    ohne Sysimage starten, keine Rückfragen (langsamerer Start)
echo   --player      nur den Setup-Player starten (für die Bühne), immer mit --prio
echo   --prio        hohe Priorität für das Programm
echo   -h, --help    diese Hilfe
echo.
echo Optionen lassen sich kombinieren, z. B. start_drum.bat --no-image --player
exit /b 0

:parsed
set "launch="
if "%prio%"=="1" (
    set "launch=start "" /b /wait /high"
    echo Hohe Priorität.
)

if "%noimage%"=="1" (
    echo Start ohne Sysimage ^(--no-image^).
    goto run_plain
)

if "%build%"=="1" (
    call :build_image
    goto check
)
if not exist "%img%" (
    echo Kein Sysimage gefunden ^(%img%^). Ohne Image dauert jeder Start deutlich länger.
    call :ask "Jetzt einmalig bauen (einige Minuten)?" && call :build_image
    goto check
)
call :image_current && goto check
echo Sysimage gefunden, aber veraltet: Julia oder Pakete wurden seit dem Bau geändert.
call :ask "Neu bauen (einige Minuten)?" || (
    echo Start ohne Image ^(neu bauen mit start_drum.bat --build^).
    goto run_plain
)
call :build_image

:check
call :image_current || (
    echo Start ohne Sysimage.
    goto run_plain
)
for %%F in ("%img%") do echo Sysimage gefunden: %img% ^(%%~tF^)
%launch% julia -t auto --project=. --sysimage="%img%" run.jl%args%
exit /b %errorlevel%

:run_plain
%launch% julia -t auto --project=. run.jl%args%
exit /b %errorlevel%

rem ---- subroutines ----

:image_current
julia --project=. --startup-file=no tools\image_key.jl
exit /b %errorlevel%

:build_image
echo Baue Sysimage %img% (dauert einige Minuten) …
julia -t auto --project=. tools\build_sysimage.jl
if errorlevel 1 (
    echo Sysimage konnte nicht gebaut werden, Start ohne Image.
    exit /b 1
)
echo Sysimage fertig.
exit /b 0

:ask
set "answer=n"
set /p "answer=%~1 [j/N] "
if /i "%answer:~0,1%"=="j" exit /b 0
if /i "%answer:~0,1%"=="y" exit /b 0
exit /b 1
