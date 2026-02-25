@echo off
setlocal

title Lucas Gustavo
echo Bem-vindo, Lucas Gustavo!

set "ftp_url=ftp://ftp2.datasus.gov.br/pub/sistemas/tup/downloads/"

where curl >nul 2>nul
if errorlevel 1 (
    echo O comando curl nao foi encontrado. Por favor, instale o curl ou adicione-o ao PATH.
    exit /b
)

curl -s "%ftp_url%" > "%TEMP%\ftp_file_list.txt"

::Filtro de arquivos por data (ano) alterar puxa tudo!!!
echo Arquivos disponiveis para download do ultimo ano:
for /f "tokens=*" %%i in ('findstr /i "2026" "%TEMP%\ftp_file_list.txt"') do (
    echo %%i
)

set /p "filename=Digite o nome do arquivo que deseja baixar (inclua a extensao .zip se aplicavel): "

set "file_url=%ftp_url%%filename%"
cd "%USERPROFILE%\Desktop"

echo Baixando %filename% para a area de trabalho...
curl -O --progress-bar "%file_url%"

if errorlevel 1 (
    echo Ocorreu um erro ao baixar o arquivo.
) else (
    echo Download concluido com sucesso!
)

del "%TEMP%\ftp_file_list.txt"

endlocal
pause