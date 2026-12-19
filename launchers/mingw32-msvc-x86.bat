@echo off
rem x86 build: cross tools x64_x86 (host x64, target x86)
rem Edit the two paths below if Visual Studio / Git SDK are installed elsewhere.
set "VS_ROOT=C:\Program Files\Microsoft Visual Studio\18\Community"
set "SDK_ROOT=C:\git-sdk-64"

rem Make the MSVC environment visible inside the bash window
set MSYS2_PATH_TYPE=inherit

call "%VS_ROOT%\VC\Auxiliary\Build\vcvarsamd64_x86.bat" 
if errorlevel 1 (
    echo Failed to initialize the MSVC environment. Check VS_ROOT.
    pause
    exit /b 1
)

start "" "%SDK_ROOT%\mingw32.exe"
