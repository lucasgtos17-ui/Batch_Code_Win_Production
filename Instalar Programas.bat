@echo off
setlocal enabledelayedexpansion

:: Definindo o título da janela do console
title Instalacao de Programas - Autor: Lucas

:: Exibindo o nome do autor
echo Autor: Lucas Versao: V2.3 - Windows 10+ Apenas
echo.

echo Verificando se o winget esta instalado...

:: Verifica se o winget esta disponível
where winget >nul 2>nul
if %errorlevel% neq 0 (
    echo winget nao esta instalado. Por favor, instale o App Installer pela Microsoft Store.
    echo Acesse: https://www.microsoft.com/store/productId/9NBLGGH4N4FQ
    pause
    exit /b
)

echo winget esta instalado. Continuando com a instalacao dos programas...

:: Baixar o Snappy Driver Installer
set "SDI_URL=https://sdi-tool.org/releases/SDI_R2408.zip"
set "SDI_PATH=C:\Program Files\Snappy Driver Installer"
set "SDI_ZIP=%USERPROFILE%\AppData\Local\Temp\SDI_R2408.zip"

echo Baixando o Snappy Driver Installer...
powershell -Command "Invoke-WebRequest -Uri '%SDI_URL%' -OutFile '%SDI_ZIP%'"

:: Verificar se o download foi bem-sucedido
if not exist "%SDI_ZIP%" (
    echo Falha ao baixar o Snappy Driver Installer.
    pause
    exit /b
)

:: Verificar se o arquivo ZIP é válido
powershell -Command "if ((Get-Item '%SDI_ZIP%').length -eq 0) { throw 'Arquivo ZIP esta vazio ou corrompido.' }"

echo Extraindo o Snappy Driver Installer...
mkdir "%SDI_PATH%" 2>nul

:: Tentar extrair o arquivo ZIP
powershell -Command "Expand-Archive -Path '%SDI_ZIP%' -DestinationPath '%SDI_PATH%' -Force"

:: Verificar se a extracao foi bem-sucedida
if errorlevel 1 (
    echo Falha ao extrair o Snappy Driver Installer. O arquivo pode estar corrompido.
    pause
    exit /b
)

:: Verificar se o executável foi extraído corretamente
if exist "%SDI_PATH%\SDI_R2408.exe" (
    echo Snappy Driver Installer extraido com sucesso.
) else (
    echo O arquivo executável não foi encontrado apos a extracao.
    pause
    exit /b
)

:: Exibir menu de opções
echo.
echo Escolha os programas que deseja instalar:
echo 1. Google Chrome
echo 2. AnyDesk
echo 3. Microsoft Office 2024
echo 4. Adobe Reader
echo 5. Wise Disk Cleaner
echo 6. Wise Registry Cleaner
echo 7. Wise Uninstaller
echo 8. WinRAR x64
echo 9. Power BI Desktop
echo 10. FxSound
echo 11. Opera GX
echo 12. Kaspersky Free
echo 13. Executar script do Activated
echo 14. Executar script do Massgrave
echo 0. Instalar todos os programas
echo.

set /p choice="Digite os numeros dos programas que deseja instalar (separados por espaco): "

:: Se o usuário escolher 0, instalar todos os programas
if "!choice!"=="0" (
    set choice=1 2 3 4 5 6 7 8 9 10 11 12 13 14
)

:: Loop para instalar os programas escolhidos
for %%i in (%choice%) do (
    if %%i==1 (
        echo Instalando Google Chrome...
        winget install --id=Google.Chrome --source=winget
    ) else if %%i==2 (
        echo Instalando AnyDesk...
        winget install --id=AnyDesk.AnyDesk --source=winget
    ) else if %%i==3 (
        echo Instalando Microsoft Office 2024...
        start "" "https://c2rsetup.officeapps.live.com/c2r/download.aspx?ProductreleaseID=O365ProPlusRetail&platform=x64&language=en-us&version=O16GA"
    ) else if %%i==4 (
        echo Instalando Adobe Reader...
        winget install --id=Adobe.Acrobat.Reader.64-bit --source=winget
    ) else if %%i==5 (
        echo Instalando Wise Disk Cleaner...
        winget install --id=WiseCleaner.WiseDiskCleaner --source=winget
    ) else if %%i==6 (
        echo Instalando Wise Registry Cleaner...
        winget install --id=WiseCleaner.WiseRegistryCleaner --source=winget
    ) else if %%i==7 (
        echo Instalando Wise Uninstaller...
        winget install --id=WiseCleaner.WiseUninstaller --source=winget
    ) else if %%i==8 (
        echo Instalando WinRAR x64...
        winget install --id=Rarlab.WinRAR --source=winget
    ) else if %%i==9 (
        echo Instalando Power BI Desktop...
        winget install --id=Microsoft.PowerBIDesktop --source=winget
    ) else if %%i==10 (
        echo Instalando FxSound...
        winget install --id=FxSound.FxSound --source=winget
    ) else if %%i==11 (
        echo Instalando Opera GX...
        winget install --id=Opera.OperaGX --source=winget
    ) else if %%i==12 (
        echo Instalando Kaspersky Free...
        winget install --id=Kaspersky.KasperskyFree --source=winget
    ) else if %%i==13 (
        echo Executando script do Activated...
        powershell -Command "irm https://get.activated.win | iex"
    ) else if %%i==14 (
        echo Executando script do Massgrave...
        powershell -Command "irm https://massgrave.dev/get | iex"
    ) else (
        echo Opção inválida: %%i
    )
)

echo Todos os programas escolhidos foram instalados. Agora, atualizando os drivers...

:: Executar Snappy Driver Installer
start "" "%SDI_PATH%\SDI_R2408.exe" update

echo Atualizacao de drivers iniciada. Siga as instrucoes na interface do Snappy Driver Installer.
pause