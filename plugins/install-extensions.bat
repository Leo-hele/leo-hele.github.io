@echo off
setlocal enabledelayedexpansion
title 7FA4 extension pack
chcp 65001 >nul

echo ==== 7FA4 extension pack: auto download + install ====
echo.

rem ---------- 1. locate VS Code ----------
set "VC="
for %%p in (code.cmd) do if exist "%%~$PATH:p" set "VC=%%~$PATH:p"
if not defined VC if exist "%LOCALAPPDATA%\Programs\Microsoft VS Code\bin\code.cmd" set "VC=%LOCALAPPDATA%\Programs\Microsoft VS Code\bin\code.cmd"
if not defined VC if exist "%ProgramFiles%\Microsoft VS Code\bin\code.cmd" set "VC=%ProgramFiles%\Microsoft VS Code\bin\code.cmd"
if not defined VC (
    echo [ERROR] VS Code "code" command not found.
    echo         Install VS Code first: https://code.visualstudio.com/
    echo         Then run this script again.
    echo.
    pause
    exit /b 1
)
echo [ok] VS Code: !VC!

where curl.exe >nul 2>&1
if errorlevel 1 (
    echo [ERROR] curl.exe not found. Windows 10 1803+ ships it.
    pause
    exit /b 1
)

rem ---------- 2. pick a reachable server ----------
set "BASE=%BASE_URL%"
if not defined BASE (
    for %%u in (http://127.0.0.1:9080 https://jx.7fa4.cn:5308) do (
        if not defined BASE (
            curl.exe -fs -k -o NUL --max-time 8 "%%u/plugins/install-extensions.bat" >nul 2>&1
            if !errorlevel! equ 0 set "BASE=%%u"
        )
    )
)
if not defined BASE (
    echo [ERROR] No download server reachable.
    echo         Start the loader first, or set the server manually:
    echo             set BASE_URL=http://127.0.0.1:9080
    echo.
    pause
    exit /b 1
)
echo [ok] server: !BASE!
echo.

rem ---------- 3. download everything ----------
set "DIR=%~dp0"
set "FAILED="
for %%f in (
    "/VSCode-7fa4.vsix"
    "/plugins/cph-ng-0.7.10.vsix"
    "/plugins/cph-ng-0.7.10-vsc1.57.vsix"
    "/plugins/cpptools-linux.vsix"
    "/plugins/ms-ceintl.vscode-language-pack-zh-hans-1.54.2.vsix"
    "/Asterveil-0.2.4-chrome.zip"
    "/Asterveil-Pro-0.2.4-chrome.zip"
    "/Asterveil-0.2.4-firefox.zip"
    "/Asterveil-Pro-0.2.4-firefox.zip"
    "/plugins/Competitive-Companion.zip"
) do (
    set "URL=%%~f"
    for %%n in ("!URL!") do set "NAME=%%~nxn"
    if exist "!DIR!!NAME!" (
        echo [skip] !NAME!
    ) else (
        echo [get ] !NAME!
        curl.exe -fL -k --retry 2 --max-time 300 -o "!DIR!!NAME!" "!BASE!!URL!"
        if errorlevel 1 (
            echo   [FAIL] !NAME!
            set "FAILED=!FAILED! !NAME!"
        )
    )
)
echo.

rem ---------- 4. pick CPH NG build by VS Code version ----------
set "VSCMAJOR=0"
set "VSCMINOR=0"
for /f "tokens=1,2 delims=." %%a in ('call "!VC!" --version 2^>nul') do (
    set "VSCMAJOR=%%a"
    set "VSCMINOR=%%b"
    goto :gotver
)
:gotver
rem 1.57.x 及以下用兼容构建（engines ^1.57.0）；版本识别不出来也走兼容版
set "CPH=cph-ng-0.7.10.vsix"
set "CPH_ALT=cph-ng-0.7.10-vsc1.57.vsix"
if !VSCMAJOR! lss 1 set "CPH=!CPH_ALT!"
if !VSCMAJOR! equ 1 if !VSCMINOR! lss 97 set "CPH=!CPH_ALT!"
echo [info] VS Code !VSCMAJOR!.!VSCMINOR! -^> !CPH!
echo.

rem ---------- 5. install (never downgrade: skip what is already there) ----------
set "LIST=%TEMP%\7fa4_installed_ext.txt"
call "!VC!" --list-extensions > "!LIST!" 2>nul

call :inst "VSCode-7fa4.vsix" "7fa4.7fa4-oj"
call :inst "ms-ceintl.vscode-language-pack-zh-hans-1.54.2.vsix" "ms-ceintl.vscode-language-pack-zh-hans"
call :inst "!CPH!" "langningchen.cph-ng"
if defined INSTFAIL if /i not "!CPH!"=="!CPH_ALT!" (
    echo [retry] !CPH_ALT! ^(for VS Code 1.57^)
    set "INSTFAIL="
    call :inst "!CPH_ALT!" "langningchen.cph-ng"
)
echo.

echo ==== Done. Restart VS Code to take effect. ====
echo.
echo Downloaded but NOT auto-installed:
echo   cpptools-linux.vsix    C/C++ for Linux machines only
echo   Asterveil-*-chrome.zip  unzip -^> chrome://extensions -^> developer mode -^> load unpacked
echo   Asterveil-*-firefox.zip unzip -^> about:debugging#/runtime/this-firefox -^> temporary add-on -^> manifest.json (NOI Linux)
echo   Competitive-Companion.zip  unzip -^> same as above
echo.
if defined FAILED echo [note] download failed:!FAILED!
echo Files saved in: %DIR%
echo.
pause
exit /b 0

:inst
rem %1 = vsix file name, %2 = extension id
if not exist "!DIR!%~1" goto :eof
findstr /i /c:"%~2" "!LIST!" >nul 2>&1
if not errorlevel 1 (
    echo [skip] %~2 already installed - left untouched
    goto :eof
)
echo [inst] %~1
call "!VC!" --install-extension "!DIR!%~1" --force
if errorlevel 1 (
    echo   [warn] %~1 failed
    set "INSTFAIL=1"
)
goto :eof
