@echo off
setlocal enabledelayedexpansion
set "FOUND="
for /f "delims=" %%D in ('dir /b /ad /o-d "%LOCALAPPDATA%\Roblox\Versions\version-*" 2^>nul') do (
    if not defined FOUND (
        if exist "%LOCALAPPDATA%\Roblox\Versions\%%D\StudioMCP.exe" (
            set "FOUND=%LOCALAPPDATA%\Roblox\Versions\%%D\StudioMCP.exe"
        )
    )
)
if not defined FOUND (
    echo StudioMCP.exe not found under %LOCALAPPDATA%\Roblox\Versions >&2
    exit /b 1
)
"%FOUND%" %*
