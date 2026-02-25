@echo 
REM Script para adicionar variáveis de ambiente no Windows

REM Ativa a expansão tardia de variáveis
setlocal enabledelayedexpansion

REM Caminhos a serem adicionados
set "path1=C:\Smart\Pb6dk"
set "path2=C:\Smart\Pb12dk"
set "path3=C:\Smart\PB19DKR3"

REM Nome da variável de ambiente a ser modificada (geralmente "Path" ou "PATH")
set "variableName=Path"

REM Escopo: 'user' para usuário atual, 'machine' para sistema (requer admin)
set "scope=machine"

REM Verifica se o script está rodando como administrador (se necessário)
if "%scope%"=="machine" (
  net session >nul 2>&1
  if %errorLevel% neq 0 (
    echo Este script precisa ser executado como administrador.
    pause
    exit /b 1
  )
)

REM Funcao para adicionar o path
:AddPath
REM Parametro %1 é o path a ser adicionado
  set "newPath=%~1"

  REM Verifica se o path existe
  if not exist "%newPath%\" (
      echo O caminho "!newPath!" não existe. Verifique o caminho.
      goto :eof
  )

  REM Obtem o valor atual da variavel de ambiente
  if "%scope%"=="user" (
     for /f "tokens=2* delims= " %%a in ('reg query "HKCU\Environment" /v "%variableName%" 2^>nul') do (
        set "currentPath=%%b"
     )
  ) else (
    for /f "tokens=2* delims= " %%a in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v "%variableName%" 2^>nul') do (
       set "currentPath=%%b"
    )
  )

  REM Verifica se o path já existe na variável de ambiente
  echo !currentPath! | find /i "!newPath!" >nul
  if %errorlevel% equ 0 (
    echo O caminho "!newPath!" já existe na variável de ambiente "!variableName!".
    goto :eof
  )

  REM Adiciona o novo path
  if "!currentPath!"=="" (
      set "updatedPath=!newPath!"
  ) else (
      set "updatedPath=!currentPath!;%%newPath!"
  )

  REM Remove ponto e vírgula duplicados ou no final (versão simplificada)
  set "updatedPath=!updatedPath:;;=;!"
  if "!updatedPath:~0,1!"==";" set "updatedPath=!updatedPath:~1!"
  if "!updatedPath:~-1!"==";" set "updatedPath=!updatedPath:~0,-1!"


  REM Define a variável de ambiente
  if "%scope%"=="user" (
      reg add "HKCU\Environment" /v "%variableName%" /t REG_EXPAND_SZ /d "!updatedPath!" /f
      echo Variável de ambiente "!variableName!" do usuário atualizada com sucesso.
  ) else (
      reg add "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v "%variableName%" /t REG_EXPAND_SZ /d "!updatedPath!" /f
      echo Variável de ambiente "!variableName!" do sistema atualizada com sucesso.
  )

  REM Envia uma mensagem para atualizar o explorer (necessário para variáveis de sistema)
  if "%scope%"=="machine" (
      echo Enviando mensagem para atualizar Explorer...
      set BROADCAST=0x1A
      powershell -Command "([System.Runtime.InteropServices.Marshal]::StringToHGlobalUni('Environment') | Out-Null); [System.ComponentModel.ComponentResourceManager]::new([System.Windows.Forms.Form]).GetObject('Environment'); [System.IntPtr]::Size; [Microsoft.Win32.UnsafeNativeMethods]::SendMessageTimeout(-1, 0x%BROADCAST%, 0, ([System.Runtime.InteropServices.Marshal]::StringToHGlobalUni('Environment')), 0, 1000)"
      echo Mensagem enviada.
  )

goto :eof

REM Adiciona os paths chamando a função
call :AddPath "%path1%"
call :AddPath "%path2%"
call :AddPath "%path3%"

echo.
echo Script finalizado.
echo Abra um novo prompt de comando ou PowerShell para que as alterações entrem em vigor.
pause
exit /b 0