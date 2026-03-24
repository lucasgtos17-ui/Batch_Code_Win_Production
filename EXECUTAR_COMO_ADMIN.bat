@echo off
title WinOptimizer Pro - Iniciando...
color 0B
setlocal EnableDelayedExpansion

:: ============================================================
:: CONFIGURAR ARQUIVO DE LOG
:: ============================================================
set "SCRIPT_DIR=%~dp0"
set "LOG_FILE=%SCRIPT_DIR%WinOptimizer_BOOT_LOG.txt"
set "PS1_FILE=%SCRIPT_DIR%WinOptimizer.ps1"

:: Criar/limpar log de boot
echo ============================================================ > "%LOG_FILE%"
echo  WinOptimizer Pro - LOG DE INICIALIZACAO >> "%LOG_FILE%"
echo  Data/Hora: %DATE% %TIME% >> "%LOG_FILE%"
echo  Computador: %COMPUTERNAME% >> "%LOG_FILE%"
echo  Usuario: %USERNAME% >> "%LOG_FILE%"
echo ============================================================ >> "%LOG_FILE%"
echo. >> "%LOG_FILE%"

call :LOG "Launcher .bat iniciado"
call :LOG "Pasta do script: %SCRIPT_DIR%"
call :LOG "Arquivo PS1: %PS1_FILE%"

echo.
echo  ==========================================
echo   WinOptimizer Pro - Verificando sistema
echo  ==========================================
echo.

:: ---- Verificar se PS1 existe ----
if not exist "%PS1_FILE%" (
    call :LOG "ERRO FATAL: WinOptimizer.ps1 nao encontrado em %SCRIPT_DIR%"
    echo  [ERRO] WinOptimizer.ps1 nao encontrado!
    echo  Certifique-se que o .bat e o .ps1 estao na mesma pasta.
    echo.
    echo  Pasta atual: %SCRIPT_DIR%
    echo.
    pause
    exit /b 1
)
call :LOG "Arquivo PS1 encontrado OK"

:: ---- Verificar versao do PowerShell ----
call :LOG "Verificando versao do PowerShell..."
for /f "tokens=*" %%i in ('powershell -Command "$PSVersionTable.PSVersion.Major" 2^>^&1') do set "PS_VER=%%i"
call :LOG "PowerShell versao principal: %PS_VER%"
echo  [INFO] PowerShell versao: %PS_VER%

if "%PS_VER%"=="" (
    call :LOG "ERRO: PowerShell nao encontrado ou nao respondeu"
    echo  [ERRO] PowerShell nao respondeu. Verifique a instalacao.
    pause
    exit /b 1
)

:: ---- Verificar se e administrador ----
call :LOG "Verificando privilegios de administrador..."
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    call :LOG "NAO e administrador - solicitando elevacao..."
    echo  [INFO] Solicitando permissao de Administrador...
    powershell -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ErrorAction Stop" 2>> "%LOG_FILE%"
    if %errorLevel% NEQ 0 (
        call :LOG "ERRO: Falha ao solicitar elevacao. ErrorLevel=%errorLevel%"
        echo  [ERRO] Nao foi possivel elevar privilegios.
        pause
    )
    exit /b
)
call :LOG "Executando como Administrador: OK"
echo  [OK] Administrador confirmado

:: ---- Desbloquear arquivo PS1 ----
call :LOG "Desbloqueando arquivo PS1 (Unblock-File)..."
powershell -Command "Unblock-File -Path '%PS1_FILE%' -ErrorAction SilentlyContinue" 2>> "%LOG_FILE%"
call :LOG "Unblock-File executado (errorlevel=%errorLevel%)"

:: ---- Verificar politica de execucao atual ----
call :LOG "Verificando ExecutionPolicy atual..."
for /f "tokens=*" %%i in ('powershell -Command "Get-ExecutionPolicy" 2^>^&1') do set "EXEC_POL=%%i"
call :LOG "ExecutionPolicy atual: %EXEC_POL%"
echo  [INFO] ExecutionPolicy: %EXEC_POL%

:: Tentar alterar politica
powershell -Command "Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope CurrentUser -Force" 2>> "%LOG_FILE%"
powershell -Command "Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process -Force" 2>> "%LOG_FILE%"
call :LOG "ExecutionPolicy alterada para Bypass"

:: ---- Verificar antivirus/bloqueio ----
call :LOG "Verificando Zone.Identifier (bloqueio de download)..."
for /f "tokens=*" %%i in ('powershell -Command "Get-Item -Path '%PS1_FILE%' -Stream Zone.Identifier -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Stream" 2^>^&1') do set "ZONE=%%i"
call :LOG "Zone.Identifier: %ZONE%"

:: ---- Coletar info do sistema para o log ----
call :LOG "--- INFORMACOES DO SISTEMA ---"
for /f "tokens=*" %%i in ('powershell -Command "(Get-WmiObject Win32_OperatingSystem).Caption" 2^>^&1') do call :LOG "SO: %%i"
for /f "tokens=*" %%i in ('powershell -Command "(Get-WmiObject Win32_OperatingSystem).BuildNumber" 2^>^&1') do call :LOG "Build: %%i"
for /f "tokens=*" %%i in ('powershell -Command "[System.Environment]::Is64BitOperatingSystem" 2^>^&1') do call :LOG "64bit: %%i"
for /f "tokens=*" %%i in ('powershell -Command "(Get-WmiObject Win32_ComputerSystem).TotalPhysicalMemory/1GB" 2^>^&1') do call :LOG "RAM total: %%i GB"
call :LOG "--- FIM INFO DO SISTEMA ---"

:: ---- Executar o script PS1 com log de erro completo ----
echo.
echo  [OK] Iniciando WinOptimizer Pro...
echo  [INFO] Log sendo gravado em: WinOptimizer_BOOT_LOG.txt
echo.
call :LOG "========================================="
call :LOG "EXECUTANDO WinOptimizer.ps1..."
call :LOG "========================================="

:: Executar capturando stderr para o log
powershell.exe -ExecutionPolicy Bypass -NoLogo -NoProfile -STA -File "%PS1_FILE%" 2>> "%LOG_FILE%"
set "EXIT_CODE=%errorLevel%"

call :LOG "Script PS1 encerrado. Exit code: %EXIT_CODE%"
echo. >> "%LOG_FILE%"

if %EXIT_CODE% NEQ 0 (
    call :LOG "FALHA - Tentando metodo alternativo (STA explicito)..."
    echo  [WARN] Tentativa 1 falhou (exit %EXIT_CODE%). Tentando alternativa...
    echo. >> "%LOG_FILE%"

    powershell.exe -ExecutionPolicy Bypass -NoLogo -NoProfile -STA -Command ^
        "& { $ErrorActionPreference='Continue'; try { & '%PS1_FILE%' } catch { $_ | Out-File -Append '%LOG_FILE%' } }" 2>> "%LOG_FILE%"
    set "EXIT_CODE2=%errorLevel%"
    call :LOG "Metodo alternativo exit code: %EXIT_CODE2%"

    if %EXIT_CODE2% NEQ 0 (
        call :LOG "AMBOS os metodos falharam."
        echo.
        echo  ===========================================================
        echo   ERRO: O script nao iniciou. Exit codes: %EXIT_CODE% / %EXIT_CODE2%
        echo  ===========================================================
        echo.
        echo  O arquivo de log foi salvo em:
        echo  %LOG_FILE%
        echo.
        echo  Abrir o log agora? (S/N)
        set /p "OPEN_LOG="
        if /i "!OPEN_LOG!"=="S" notepad "%LOG_FILE%"
        if /i "!OPEN_LOG!"=="s" notepad "%LOG_FILE%"
        echo.
        pause
    )
) else (
    call :LOG "Script encerrado normalmente."
)

echo. >> "%LOG_FILE%"
echo ============================================================ >> "%LOG_FILE%"
echo  Sessao encerrada: %DATE% %TIME% >> "%LOG_FILE%"
echo ============================================================ >> "%LOG_FILE%"
goto :EOF

:: ---- Funcao de log ----
:LOG
echo [%TIME%] %~1 >> "%LOG_FILE%"
goto :EOF
