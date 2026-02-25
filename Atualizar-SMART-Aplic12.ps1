$Origem = "C:\SMART\Aplic12"
$LogBase = "C:\SMART\Logs"

$IPs = @(
"192.168.150.8","192.168.150.10","192.168.150.50","192.168.150.52",
"192.168.150.53","192.168.150.54","192.168.150.55","192.168.150.56",
"192.168.150.57","192.168.150.59","192.168.150.60","192.168.150.61",
"192.168.150.62","192.168.150.63","192.168.150.64","192.168.150.65",
"192.168.150.67","192.168.150.69","192.168.150.70","192.168.150.71",
"192.168.150.73","192.168.150.74","192.168.150.77","192.168.150.79",
"192.168.150.82","192.168.150.84","192.168.150.87","192.168.150.88",
"192.168.150.90","192.168.150.92","192.168.150.94","192.168.150.98",
"192.168.150.104","192.168.150.105","192.168.150.114","192.168.150.115",
"192.168.150.152","192.168.150.153","192.168.150.164","192.168.150.185",
"192.168.150.192","192.168.150.199"
)

if (!(Test-Path $LogBase)) {
    New-Item -ItemType Directory -Path $LogBase | Out-Null
}

$Log = "$LogBase\Atualizacao_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

function Log {
    param ($Msg)
    $Linha = "$(Get-Date -Format 'HH:mm:ss') | $Msg"
    Write-Host $Linha
    Add-Content $Log $Linha
}

$Arquivos = Get-ChildItem $Origem -Filter *.exe -File

foreach ($IP in $IPs) {

    Log "Verificando $IP"

    if (Test-Connection $IP -Count 1 -Quiet) {

        $Destino = "\\$IP\C$\SMART\Aplic12"

        if (!(Test-Path $Destino)) {
            New-Item -ItemType Directory -Path $Destino -Force | Out-Null
            Log "Pasta criada em $IP"
        }

        foreach ($Arquivo in $Arquivos) {
            Log "Copiando $($Arquivo.Name) -> $IP"
            Copy-Item $Arquivo.FullName (Join-Path $Destino $Arquivo.Name) -Force
        }

        Log "Finalizado $IP"
    }
    else {
        Log "$IP offline"
    }
}
