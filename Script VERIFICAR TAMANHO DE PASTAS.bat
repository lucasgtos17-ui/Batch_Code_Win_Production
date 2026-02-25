@echo off
title Ver Tamanho das Pastas - Relatorio v3 by Lucas
mode con: cols=120 lines=40

echo ===============================================
echo      RELATORIO DE TAMANHO DAS PASTAS WIN10,11
echo ===============================================
echo.
set /p LOCAL=Digite o caminho ou unidade que deseja analisar (ex: C:\ ou D:\Projetos): 

::Nao usar {} prompt nao le
if "%LOCAL%"=="" (
    echo.
    echo Caminho invalido! Tente novamente.
    pause
    exit /b
)

echo.
echo Analisando: %LOCAL%
echo (Aguarde... ISSO PODE DEMORAR ALGUNS MIN DEPENDO DO LOCAL)
echo.

:: Corrigido Chama PowerShell corretamente em uma única linha pulando erro de sintax invalida
:: Corrigdo para uma instrução unica encadeado sem quebras e erro no powershell
powershell -NoProfile -Command "if (Test-Path '%LOCAL%') { Write-Host 'Escaneando pastas em %LOCAL%...' -ForegroundColor Cyan; $pastas = Get-ChildItem '%LOCAL%' -Directory -ErrorAction SilentlyContinue; if ($pastas.Count -eq 0) { Write-Host 'Nenhuma subpasta encontrada.' -ForegroundColor Yellow; } else { $resultado = foreach ($p in $pastas) { $size = (Get-ChildItem $p.FullName -Recurse -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1GB; [PSCustomObject]@{Pasta=$p.FullName; Tamanho=('{0:N2} GB' -f $size)} }; $resultado | Sort-Object {[double]($_.Tamanho -replace ' GB','')} -Descending | Format-Table -AutoSize } } else { Write-Host 'Caminho invalido ou inexistente.' -ForegroundColor Red }"
::Corrigido erro de tamanho para /1GB usando Sum

echo.
echo ===============================================
echo          ANALISE FINALIZADA
echo ===============================================
pause
