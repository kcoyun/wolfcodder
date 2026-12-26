@echo off
rem Kullanim: baslat.bat [proje-klasoru]
set "PROJE=%~f1"
if "%~1"=="" set "PROJE=%CD%"
cd /d "%~dp0"
where bun >nul 2>nul
if errorlevel 1 (echo Bun bulunamadi. Kurmak icin: npm i -g bun@1.4.4 & pause & exit /b 1)
if not exist node_modules call bun install --ignore-scripts
if errorlevel 1 (pause & exit /b 1)
call bun run --cwd packages/cli src/index.ts "%PROJE%"
if errorlevel 1 pause
