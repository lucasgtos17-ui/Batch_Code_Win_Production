@echo off
title Gerenciador de Firewall UniFi - by LucasV1.6
color 0A

:MENU
cls
echo ==============================================
echo         GERENCIADOR DE FIREWALL - UNIFI
echo ==============================================
echo.
echo [1] Criar regras do UniFi no firewall
echo [2] Verificar regras existentes
echo [0] Sair
echo.
set /p opcao=Escolha uma opcao: 

if "%opcao%"=="1" goto CRIAR
if "%opcao%"=="2" goto VERIFICAR
if "%opcao%"=="0" exit
goto MENU

:CRIAR
cls
echo ==============================================
echo CRIANDO REGRAS DO FIREWALL PARA UNIFI...
echo ==============================================
echo.

:: Porta 8080 - TCP (Adoption / Inform)
netsh advfirewall firewall add rule name="UniFi 8080 TCP" dir=in action=allow protocol=TCP localport=8080

:: Porta 8443 - TCP (Interface Web do Controlador)
netsh advfirewall firewall add rule name="UniFi 8443 TCP" dir=in action=allow protocol=TCP localport=8443

:: Porta 3478 - UDP (STUN)
netsh advfirewall firewall add rule name="UniFi 3478 UDP" dir=in action=allow protocol=UDP localport=3478

:: Porta 10001 - UDP (Descoberta de Dispositivos)
netsh advfirewall firewall add rule name="UniFi 10001 UDP" dir=in action=allow protocol=UDP localport=10001

:: Porta 22 - TCP (SSH)
netsh advfirewall firewall add rule name="UniFi 22 TCP SSH" dir=in action=allow protocol=TCP localport=22

:: Porta 1900 - UDP (Discovery via SSDP)
netsh advfirewall firewall add rule name="UniFi 1900 UDP SSDP" dir=in action=allow protocol=UDP localport=1900

:: Porta 27117 - TCP (Banco de dados interno do UniFi Controller)
netsh advfirewall firewall add rule name="UniFi 27117 TCP DB" dir=in action=allow protocol=TCP localport=27117

echo.
echo ✅ Todas as regras do UniFi foram criadas com sucesso! Chamaaa!
echo.
pause
goto MENU

:VERIFICAR
cls
echo ==============================================
echo VERIFICANDO REGRAS DO FIREWALL PARA UNIFI...
echo ==============================================
echo.

netsh advfirewall firewall show rule name=all | find /I "UniFi" > nul

if %errorlevel%==0 (
    echo ✅ Regras encontradas:
    echo.
    netsh advfirewall firewall show rule name=all | find /I "UniFi"
    echo.
    echo ==============================================
    echo Todas as regras do UniFi foram encontradas com sucesso.
) else (
    echo ⚠️  Nenhuma regra do UniFi foi encontrada no Firewall!
    echo Execute a opcao [1] para cria-las.
)

echo.
pause
goto MENU
