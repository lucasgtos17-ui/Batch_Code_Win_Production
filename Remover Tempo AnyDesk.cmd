@echo off&mode 80,25&title AnyDesk ID RESET LUCAS
IF not "%1"=="am_admin" (powershell start -verb runas '%0' am_admin & exit /B)
IF not exist "C:\Program Files (x86)\AnyDesk\AnyDesk.exe" echo [-] Anydesk is not installed&timeout /t 99999 /nobreak>NUL
IF not exist "C:\ProgramData\AnyDesk\service.conf" echo [-] Open AnyDesk and try again&timeout /t 99999 /nobreak>NUL
IF not exist "C:\ProgramData\AnyDesk\system.conf" echo [-] Open AnyDesk and try again&timeout /t 99999 /nobreak>NUL
tasklist /fi "ImageName eq AnyDesk.exe" /FO csv 2>NUL | find /I "AnyDesk.exe">NUL 2>&1
IF "%ERRORLEVEL%"=="0" taskkill /F /T /IM AnyDesk.exe>NUL 2>&1
echo [*] Fechando AnyDesk
<"C:\ProgramData\AnyDesk\system.conf" find "ad.anynet.id=">"%temp%anydesk.txt"
echo [*] Deletando Arquivos Temp
for /F "delims=" %%x in ("%temp%anydesk.txt") do set anydesk=%%x
set /P anycode=<%anydesk%
powershell -Command "(gc C:\ProgramData\AnyDesk\system.conf) -replace '%anycode%', '' | Out-File -encoding ASCII C:\ProgramData\AnyDesk\system.conf"
echo [*] Removendo Codigo Antigo
taskkill /F /T /IM AnyDesk.exe>NUL 2>&1
del /F /Q "C:\ProgramData\AnyDesk\system.conf">NUL 2>&1
del /F /Q "C:\ProgramData\AnyDesk\service.conf">NUL 2>&1
del /F /Q "%anydesk%">NUL 2>&1
echo [*] Limpando Cacher
echo [+] Sucesso Reset AnyDesk ID&start C:\"Program Files (x86)"\AnyDesk\AnyDesk.exe&timeout /t 10 /nobreak>NUL&exit /B