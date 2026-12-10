@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul
title Minha Lista - servidor local
rem ============================================================
rem  Minha Lista - iniciar.bat (padrao unico dos apps locais)
rem  Uso:  iniciar.bat              producao otimizada: build so se faltar + start, sem testes
rem        iniciar.bat build       forca o rebuild antes de iniciar
rem        iniciar.bat --so-checks  roda as verificacoes disponiveis e sai
rem ============================================================
cd /d "%~dp0"

set "APP_NOME=Minha Lista"
set "PORTA=3000"
set "PORTA_MAXIMA=3010"
set "SLUG=minha-lista"

echo ============================================================
echo   %APP_NOME%
echo ============================================================
echo.

where node >nul 2>&1
if errorlevel 1 (
  echo  [ERRO] Node.js nao encontrado. Instale a versao 20.9 ou mais nova em https://nodejs.org
  pause
  exit /b 1
)
where npm >nul 2>&1
if errorlevel 1 (
  echo  [ERRO] npm nao encontrado. Reinstale o Node.js em https://nodejs.org
  pause
  exit /b 1
)
for /f %%v in ('node -p "parseInt(process.versions.node)"') do set "NODE_MAJOR=%%v"
if %NODE_MAJOR% lss 20 (
  echo  [ERRO] Node.js %NODE_MAJOR% antigo demais. Instale a versao 20.9 ou mais nova.
  pause
  exit /b 1
)
for /f "delims=" %%v in ('node -v') do set "NODE_VERSAO=%%v"
echo  [ok] Node.js !NODE_VERSAO!

rem ---------- Dependencias: instala se faltar ou se o package.json mudou ----------
set "INSTALAR=0"
if not exist "node_modules\next\package.json" set "INSTALAR=1"
if not exist "node_modules\.package-lock.json" set "INSTALAR=1"
if "%INSTALAR%"=="0" (
  for /f %%r in ('powershell -NoProfile -Command "if ((Get-Item package.json).LastWriteTime -gt (Get-Item node_modules\.package-lock.json).LastWriteTime) { 1 } else { 0 }"') do set "INSTALAR=%%r"
)
if "%INSTALAR%"=="1" (
  echo  [..] Instalando dependencias...
  call npm install
  if errorlevel 1 (
    echo  [ERRO] Falha no npm install.
    pause
    exit /b 1
  )
)
echo  [ok] Dependencias instaladas

rem ---------- Ambiente (.env.local obrigatorio: Supabase) ----------
if not exist ".env.local" (
  echo  [ERRO] .env.local nao encontrado.
  echo         Copie .env.example para .env.local e preencha as chaves do Supabase.
  pause
  exit /b 1
)
echo  [ok] Ambiente (.env.local)

if /i "%~1"=="--so-checks" goto checks

rem ---------- Build: so se faltar; `iniciar.bat build` forca ----------
set "PRECISA_BUILD=0"
if /i "%~1"=="build" set "PRECISA_BUILD=1"
if not exist ".next\BUILD_ID" set "PRECISA_BUILD=1"
if "%PRECISA_BUILD%"=="1" (
  echo  [..] Gerando build de producao...
  call npm run build
  if errorlevel 1 (
    echo  [ERRO] Falha no build.
    pause
    exit /b 1
  )
) else (
  echo  [ok] Build existente reutilizado ^(iniciar.bat build forca rebuild^)
)

rem ---------- Porta livre entre 3000 e 3010 ----------
:procurar_porta
netstat -ano | findstr /r /c:":%PORTA% .*LISTENING" >nul
if not errorlevel 1 (
  echo  [aviso] Porta %PORTA% ocupada, tentando a proxima...
  set /a PORTA+=1
  if %PORTA% gtr %PORTA_MAXIMA% (
    echo  [ERRO] Nenhuma porta livre entre 3000 e %PORTA_MAXIMA%.
    pause
    exit /b 1
  )
  goto procurar_porta
)

echo.
echo  Iniciando em http://localhost:%PORTA%  (Ctrl+C para parar)
echo.
start "" /min cmd /c "timeout /t 6 /nobreak >nul && start http://localhost:%PORTA%"
call npm run start -- -p %PORTA%
exit /b %errorlevel%

rem ---------- Checks: iniciar.bat --so-checks ----------
:checks
echo.
echo  Rodando verificacoes...
set "FALHAS=0"
call :verificar "Tipos (TypeScript)" typecheck
call :verificar "Qualidade (ESLint)" lint
call :verificar "Testes (Vitest)" test

echo.
echo  ------------------- Resumo -------------------
echo   Tipos (TypeScript) .......... !R_typecheck!
echo   Qualidade (ESLint) .......... !R_lint!
echo   Testes (Vitest) ............. !R_test!
echo  ----------------------------------------------
exit /b !FALHAS!

rem ---------- Sub-rotina: roda um script do npm e guarda OK/FALHOU ----------
:verificar
set "LOG=%TEMP%\%SLUG%-%~2.log"
<nul set /p "=  - %~1... "
call npm run %~2 > "%LOG%" 2>&1
if errorlevel 1 (
  set "R_%~2=FALHOU  (ver %LOG%)"
  set /a FALHAS+=1
  echo FALHOU
) else (
  set "R_%~2=OK"
  echo OK
)
exit /b 0
