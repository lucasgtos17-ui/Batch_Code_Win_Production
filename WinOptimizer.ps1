<#
.SYNOPSIS
    WinOptimizer Pro - Otimizador completo do Windows
.DESCRIPTION
    Compativel com Windows 10/11 - PowerShell 5.0+
    Log automatico em WinOptimizer_EXEC_LOG.txt
#>

# =====================================================================
# SISTEMA DE LOG - inicia ANTES de qualquer outra coisa
# =====================================================================
$global:ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $global:ScriptDir -or $global:ScriptDir -eq "") {
    $global:ScriptDir = $PSScriptRoot
}
if (-not $global:ScriptDir -or $global:ScriptDir -eq "") {
    $global:ScriptDir = (Get-Location).Path
}
$global:ExecLogPath = Join-Path $global:ScriptDir "WinOptimizer_EXEC_LOG.txt"

function Write-BootLog {
    param([string]$msg, [string]$level = "INFO")
    $ts   = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts][$level] $msg"
    try { Add-Content -Path $global:ExecLogPath -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
    Write-Host $line
}

# Cabecalho do log de execucao
$sep = "=" * 60
Add-Content -Path $global:ExecLogPath -Value "" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value $sep -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " WinOptimizer Pro - LOG DE EXECUCAO DO SCRIPT" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " Inicio: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " Computador: $env:COMPUTERNAME | Usuario: $env:USERNAME" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " PSVersion: $($PSVersionTable.PSVersion)" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " PSEdition: $($PSVersionTable.PSEdition)" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " ApartmentState: $([System.Threading.Thread]::CurrentThread.ApartmentState)" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " ScriptDir: $global:ScriptDir" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value " ExecPolicy: $(Get-ExecutionPolicy)" -ErrorAction SilentlyContinue
Add-Content -Path $global:ExecLogPath -Value $sep -ErrorAction SilentlyContinue

Write-BootLog "Script PS1 iniciado"
Write-BootLog "PSVersion: $($PSVersionTable.PSVersion)"
Write-BootLog "ApartmentState: $([System.Threading.Thread]::CurrentThread.ApartmentState)"
Write-BootLog "ScriptDir: $global:ScriptDir"
Write-BootLog "ExecLogPath: $global:ExecLogPath"

# =====================================================================
# VERIFICAR STA - Windows Forms EXIGE Single Thread Apartment
# =====================================================================
Write-BootLog "Verificando ApartmentState..."
if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    Write-BootLog "NAO esta em STA - reiniciando com -STA..." "WARN"
    $scriptPath = $MyInvocation.MyCommand.Path
    if (-not $scriptPath) { $scriptPath = $PSCommandPath }
    if (-not $scriptPath) {
        Write-BootLog "ERRO FATAL: Nao foi possivel obter o caminho do script" "ERROR"
        Read-Host "Pressione ENTER para fechar"
        exit 1
    }
    Write-BootLog "Relancando: $scriptPath"
    try {
        Start-Process powershell.exe -ArgumentList "-ExecutionPolicy Bypass -NoProfile -STA -File `"$scriptPath`"" -Verb RunAs
        exit 0
    } catch {
        Write-BootLog "ERRO ao relancar: $($_.Exception.Message)" "ERROR"
        Read-Host "Pressione ENTER para fechar"
        exit 1
    }
}
Write-BootLog "ApartmentState: STA - OK"

# =====================================================================
# VERIFICAR ADMIN
# =====================================================================
Write-BootLog "Verificando privilegios de Administrador..."
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Write-BootLog "IsAdmin: $isAdmin"

if (-not $isAdmin) {
    Write-BootLog "Nao e admin - solicitando elevacao..." "WARN"
    $scriptPath = $MyInvocation.MyCommand.Path
    if (-not $scriptPath) { $scriptPath = $PSCommandPath }
    try {
        Start-Process powershell.exe -ArgumentList "-ExecutionPolicy Bypass -NoProfile -STA -File `"$scriptPath`"" -Verb RunAs
        exit 0
    } catch {
        Write-BootLog "ERRO ao elevar: $($_.Exception.Message)" "ERROR"
        Read-Host "Pressione ENTER para fechar"
        exit 1
    }
}
Write-BootLog "Administrador: OK"

# =====================================================================
# CONFIGURACOES GLOBAIS
# =====================================================================
$ErrorActionPreference = "SilentlyContinue"
Write-BootLog "ExecutionPolicy anterior: $(Get-ExecutionPolicy -Scope Process)"
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process -Force
Write-BootLog "ExecutionPolicy definida para Bypass"

# =====================================================================
# CARREGAR ASSEMBLIES WINDOWS FORMS
# =====================================================================
Write-BootLog "Carregando assemblies Windows Forms..."
try {
    Add-Type -AssemblyName System.Windows.Forms
    Write-BootLog "System.Windows.Forms: OK"
} catch {
    Write-BootLog "Erro System.Windows.Forms: $($_.Exception.Message)" "ERROR"
    try {
        [System.Reflection.Assembly]::LoadWithPartialName("System.Windows.Forms") | Out-Null
        Write-BootLog "System.Windows.Forms carregado via LoadWithPartialName"
    } catch {
        Write-BootLog "FALHA CRITICA ao carregar Windows Forms: $($_.Exception.Message)" "FATAL"
        [System.Console]::WriteLine("ERRO FATAL: Nao foi possivel carregar Windows Forms. Verifique o log em: $global:ExecLogPath")
        Read-Host "Pressione ENTER para fechar"
        exit 1
    }
}

try {
    Add-Type -AssemblyName System.Drawing
    Write-BootLog "System.Drawing: OK"
} catch {
    Write-BootLog "Erro System.Drawing: $($_.Exception.Message)" "WARN"
    try { [System.Reflection.Assembly]::LoadWithPartialName("System.Drawing") | Out-Null } catch {}
}

# DPI awareness
Write-BootLog "Configurando DPI awareness..."
try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class WinOptDpi {
    [DllImport("shcore.dll")]
    public static extern int SetProcessDpiAwareness(int value);
}
"@ -ErrorAction SilentlyContinue
    [WinOptDpi]::SetProcessDpiAwareness(2) | Out-Null
    Write-BootLog "DPI PerMonitorV2: OK"
} catch {
    Write-BootLog "DPI awareness (ignoravel): $($_.Exception.Message)" "WARN"
}

try {
    [System.Windows.Forms.Application]::EnableVisualStyles()
    [System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)
    Write-BootLog "VisualStyles habilitado: OK"
} catch {
    Write-BootLog "Erro VisualStyles: $($_.Exception.Message)" "WARN"
}

Write-BootLog "Inicializacao concluida - carregando funcoes..."

# ===================== VARIAVEIS GLOBAIS =====================
$global:logMessages  = [System.Collections.Generic.List[string]]::new()
$global:timer        = $null
$global:BackupStore  = [System.Collections.Generic.Dictionary[string,object]]::new()
$global:UndoStack    = [System.Collections.Generic.List[hashtable]]::new()
$global:logBox       = $null

# ===================== SISTEMA DE BACKUP / UNDO =====================

function Save-RegistryBackup {
    param([string]$KeyPath, [string]$Label)
    $backupDir = Join-Path $global:ScriptDir "WinOptimizer_Backups"
    if (!(Test-Path $backupDir)) { New-Item -Path $backupDir -ItemType Directory -Force | Out-Null }
    $safe = $KeyPath -replace '[\\/:*?"<>|]','_'
    $file = Join-Path $backupDir "$safe`_$(Get-Date -Format 'yyyyMMdd_HHmmss').reg"
    try {
        $hive = $KeyPath.Split('\')[0]
        $sub  = $KeyPath.Substring($hive.Length+1)
        $hivMap = @{HKCU='HKEY_CURRENT_USER';HKLM='HKEY_LOCAL_MACHINE';
                    HKCR='HKEY_CLASSES_ROOT';HKU='HKEY_USERS'}
        $fullPath = "$($hivMap[$hive])\$sub"
        reg export "$fullPath" "$file" /y 2>&1 | Out-Null
        Write-Log "  [BACKUP] Registro: $file" "INFO"
        $global:UndoStack.Add(@{ Type='Registry'; Label=$Label; File=$file; Key=$fullPath })
        return $file
    } catch {
        Write-Log "  [BACKUP] Erro ao exportar $KeyPath : $($_.Exception.Message)" "WARN"
        return $null
    }
}

function Save-ServiceBackup {
    param([string]$ServiceName)
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($svc) {
        $startType = (Get-WmiObject Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue).StartMode
        $entry = @{ Type='Service'; Name=$ServiceName; StartType=$startType; Status=$svc.Status.ToString() }
        $global:UndoStack.Add($entry)
        $global:BackupStore["svc_$ServiceName"] = $entry
    }
}

function Save-TaskBackup {
    param([string]$TaskPath, [string]$TaskName)
    $t = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($t) {
        $entry = @{ Type='Task'; TaskPath=$TaskPath; TaskName=$TaskName; State=$t.State.ToString() }
        $global:UndoStack.Add($entry)
        $global:BackupStore["task_${TaskPath}${TaskName}"] = $entry
    }
}

function Save-FullRegistrySnapshot {
    param([string]$Label = "snapshot")
    $backupDir = Join-Path $global:ScriptDir "WinOptimizer_Backups"
    if (!(Test-Path $backupDir)) { New-Item -Path $backupDir -ItemType Directory -Force | Out-Null }
    $ts = Get-Date -Format 'yyyyMMdd_HHmmss'
    $keys = @('HKCU\Software\Microsoft\Windows\CurrentVersion',
              'HKCU\Control Panel\Desktop',
              'HKLM\SYSTEM\CurrentControlSet\Control',
              'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion',
              'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
              'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run')
    $files = @()
    foreach ($k in $keys) {
        $safe = $k -replace '[\\/:*?"<>|]','_'
        $file = Join-Path $backupDir "${safe}_${ts}.reg"
        $hivMap = @{HKCU='HKEY_CURRENT_USER';HKLM='HKEY_LOCAL_MACHINE'}
        $hive = $k.Split('\')[0]
        $sub  = $k.Substring($hive.Length+1)
        $fullPath = "$($hivMap[$hive])\$sub"
        reg export "$fullPath" "$file" /y 2>&1 | Out-Null
        $files += $file
    }
    $global:UndoStack.Add(@{ Type='FullSnapshot'; Label=$Label; Files=$files; Timestamp=$ts })
    Write-Log "  [BACKUP] Snapshot completo salvo: $ts ($($files.Count) arquivos)" "OK"
    return $ts
}

function Invoke-Undo {
    param([hashtable]$entry)
    if     ($entry.Label) { $undoDesc = $entry.Label }
    elseif ($entry.Name)  { $undoDesc = $entry.Name  }
    elseif ($entry.TaskName) { $undoDesc = $entry.TaskName }
    else   { $undoDesc = $entry.Type }
    Write-Log "Desfazendo: $($entry.Type) - $undoDesc" "INFO"
    try {
        switch ($entry.Type) {
            'Registry' {
                if ($entry.File -and (Test-Path $entry.File)) {
                    reg import "$($entry.File)" 2>&1 | Out-Null
                    Write-Log "  Registro restaurado: $($entry.File)" "OK"
                }
            }
            'FullSnapshot' {
                foreach ($f in $entry.Files) {
                    if (Test-Path $f) { reg import "$f" 2>&1 | Out-Null }
                }
                Write-Log "  Snapshot restaurado: $($entry.Timestamp)" "OK"
            }
            'Service' {
                $map = @{Auto='Automatic'; Manual='Manual'; Disabled='Disabled'; 'Auto (Delayed)'='AutomaticDelayed'}
                $st = if ($map[$entry.StartType]) { $map[$entry.StartType] } else { 'Manual' }
                Set-Service -Name $entry.Name -StartupType $st -ErrorAction SilentlyContinue
                if ($entry.Status -eq 'Running') {
                    Start-Service -Name $entry.Name -ErrorAction SilentlyContinue
                }
                Write-Log "  Servico restaurado: $($entry.Name) -> $st" "OK"
            }
            'Task' {
                if ($entry.State -ne 'Disabled') {
                    Enable-ScheduledTask -TaskPath $entry.TaskPath -TaskName $entry.TaskName -ErrorAction SilentlyContinue | Out-Null
                    Write-Log "  Tarefa restaurada: $($entry.TaskName)" "OK"
                }
            }
            'Power' {
                powercfg -setactive $entry.OldScheme 2>&1 | Out-Null
                Write-Log "  Plano de energia restaurado: $($entry.OldScheme)" "OK"
            }
        }
    } catch {
        Write-Log "  Erro ao desfazer: $($_.Exception.Message)" "WARN"
    }
}

# ===================== FUNCOES DE SISTEMA =====================

function Get-DiskType {
    $results = @{}
    try {
        $disks = Get-PhysicalDisk -ErrorAction SilentlyContinue
        foreach ($d in $disks) {
            $results[$d.FriendlyName] = $d.MediaType  # SSD, HDD, SCM, Unspecified
        }
    } catch {}
    return $results
}

function Get-DiskTemperatures {
    $temps = @()
    try {
        # Metodo 1: WMI MSStorageDriver_ATAPISmartData (pode nao funcionar em todos)
        $smartData = Get-WmiObject -Namespace root\wmi -Class MSStorageDriver_ATAPISmartData -ErrorAction SilentlyContinue
        foreach ($d in $smartData) {
            $tempAttr = $d.VendorSpecific | Select-Object -Skip 10 | Select-Object -First 1
            if ($tempAttr) { $temps += @{ Drive="Disco (SMART)"; Temp="$tempAttr C"; Type="HDD/SSD" } }
        }
    } catch {}
    try {
        # Metodo 2: Get-PhysicalDisk + CIM (Windows 10+)
        $physDisks = Get-PhysicalDisk -ErrorAction SilentlyContinue
        foreach ($pd in $physDisks) {
            try {
                $tempC = (Get-PhysicalDisk -UniqueId $pd.UniqueId | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue).Temperature
                if ($tempC -and $tempC -gt 0) {
                    $temps += @{ Drive=$pd.FriendlyName; Temp="$tempC C"; Type=$pd.MediaType }
                }
            } catch {}
        }
    } catch {}
    if ($temps.Count -eq 0) {
        # Metodo 3: OpenHardwareMonitor via WMI se instalado
        try {
            $ohm = Get-WmiObject -Namespace root\OpenHardwareMonitor -Class Sensor -ErrorAction SilentlyContinue |
                   Where-Object { $_.SensorType -eq 'Temperature' -and $_.Name -match 'HDD|SSD|Drive|Temperature' }
            foreach ($s in $ohm) {
                $temps += @{ Drive=$s.Parent; Temp="$([math]::Round($s.Value,1)) C"; Type="Sensor" }
            }
        } catch {}
    }
    return $temps
}

# Cache de info estatica (hardware) - coletada apenas 1x
$global:StaticInfoCache = $null

function Get-StaticInfo {
    if ($global:StaticInfoCache) { return $global:StaticInfoCache }
    $info = @{}
    try {
        $cpu   = Get-WmiObject Win32_Processor    | Select-Object -First 1
        $mb    = Get-WmiObject Win32_BaseBoard    | Select-Object -First 1
        $os    = Get-WmiObject Win32_OperatingSystem
        $ram   = Get-WmiObject Win32_PhysicalMemory
        $disks = Get-WmiObject Win32_DiskDrive
        $gpu   = Get-WmiObject Win32_VideoController | Select-Object -First 1

        $totalRAM = ($ram | Measure-Object -Property Capacity -Sum).Sum / 1GB

        $info.CPUName    = $cpu.Name.Trim()
        $info.CPUCores   = $cpu.NumberOfCores
        $info.CPUThreads = $cpu.NumberOfLogicalProcessors
        $info.MBMaker    = $mb.Manufacturer
        $info.MBProduct  = $mb.Product
        $info.TotalRAM   = [math]::Round($totalRAM, 2)
        $info.OSName     = $os.Caption
        $info.OSBuild    = $os.BuildNumber
        $info.GPUName    = if ($gpu) { $gpu.Name } else { "N/A" }
        $info.GPURAMmb   = if ($gpu) { [math]::Round($gpu.AdapterRAM / 1MB) } else { 0 }

        $diskTypes = Get-DiskType
        $diskInfo  = @()
        foreach ($d in $disks) {
            $size  = [math]::Round($d.Size / 1GB, 1)
            $model = $d.Model.Trim()
            $type  = "HDD"
            foreach ($k in $diskTypes.Keys) {
                if ($k -like "*$model*" -or $model -like "*$k*") { $type = $diskTypes[$k]; break }
            }
            if ($model -match 'SSD|NVMe|M.2|Flash|Solid') { $type = 'SSD' }
            $diskInfo += "$model ($size GB) [$type]"
        }
        $info.Disks     = $diskInfo -join " | "
        $info.DiskTypes = $diskTypes

        try {
            $wmiTemp = Get-WmiObject -Namespace "root/WMI" -Class MSAcpi_ThermalZoneTemperature -ErrorAction Stop
            $tempC   = [math]::Round(($wmiTemp | Select-Object -First 1).CurrentTemperature / 10 - 273.15, 1)
            $info.CPUTemp = "$tempC C"
        } catch { $info.CPUTemp = "N/D" }

        $dtemps = Get-DiskTemperatures
        $info.DiskTemps = if ($dtemps.Count -gt 0) {
            ($dtemps | ForEach-Object { "$($_.Drive): $($_.Temp)" }) -join "  |  "
        } else { "N/D (instale OpenHardwareMonitor para leitura)" }

        $global:StaticInfoCache = $info
    } catch { $info.Error = $_.Exception.Message }
    return $info
}

function Get-SystemInfo {
    return Get-StaticInfo
}

# Metricas em tempo real - compartilhadas entre Runspace e UI (thread-safe)
$global:LiveMetrics = [hashtable]::Synchronized(@{
    CPULoad           = 0.0
    FreeRAM           = 0.0
    UsedRAM           = 0.0
    DiskUsagePct      = 0.0
    DiskIOBytesPerSec = 0.0
    NetSentKB         = 0.0
    NetRecvKB         = 0.0
    NetUsagePct       = 0.0
    DiskUsageText     = "Carregando..."
    Uptime            = "--"
    Running           = $true
})

$global:MetricsRunspace = $null
$global:MetricsPSOBJ    = $null

function Start-MetricsRunspace {
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = "MTA"
    $rs.ThreadOptions  = "ReuseThread"
    $rs.Open()
    $rs.SessionStateProxy.SetVariable("LiveMetrics", $global:LiveMetrics)

    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
        # Funcao auxiliar: executa typeperf e retorna o valor numerico
        function Read-PerfCounter {
            param([string]$counter)
            try {
                $raw = & typeperf $counter -sc 1 -f CSV 2>$null | Select-Object -Last 1
                if ($raw) {
                    $val = ($raw -split ',')[-1].Trim().Trim('"')
                    $n = 0.0
                    if ([double]::TryParse($val, [System.Globalization.NumberStyles]::Any,
                                           [System.Globalization.CultureInfo]::InvariantCulture, [ref]$n)) {
                        return [math]::Round($n, 2)
                    }
                }
            } catch {}
            return 0.0
        }

        while ($LiveMetrics.Running) {
            # CPU via typeperf (funciona em qualquer Runspace sem modulo adicional)
            try {
                $cpu = Read-PerfCounter '\Processor(_Total)\% Processor Time'
                $LiveMetrics.CPULoad = [math]::Min($cpu, 100.0)
            } catch {}

            # Disco I/O via typeperf
            try {
                $dPct  = Read-PerfCounter '\PhysicalDisk(_Total)\% Disk Time'
                $dByte = Read-PerfCounter '\PhysicalDisk(_Total)\Disk Bytes/sec'
                $LiveMetrics.DiskUsagePct      = [math]::Min($dPct, 100.0)
                $LiveMetrics.DiskIOBytesPerSec = [math]::Round($dByte / 1MB, 2)
            } catch {}

            # Rede via WMI Win32_PerfFormattedData (nao precisa Get-Counter)
            try {
                $netAdapters = Get-WmiObject -Class Win32_PerfFormattedData_Tcpip_NetworkInterface -ErrorAction SilentlyContinue |
                               Where-Object { $_.BytesTotalPersec -gt 0 }
                if ($netAdapters) {
                    $sk = [math]::Round(($netAdapters | Measure-Object BytesSentPersec     -Sum).Sum / 1KB, 1)
                    $rk = [math]::Round(($netAdapters | Measure-Object BytesReceivedPersec -Sum).Sum / 1KB, 1)
                    $LiveMetrics.NetSentKB   = $sk
                    $LiveMetrics.NetRecvKB   = $rk
                    $LiveMetrics.NetUsagePct = [math]::Min([math]::Round((($sk + $rk) / 1KB / 125) * 100, 1), 100)
                }
            } catch {}

            # RAM livre + volumes + uptime via WMI
            try {
                $osObj = Get-WmiObject Win32_OperatingSystem -ErrorAction SilentlyContinue
                if ($osObj) {
                    $LiveMetrics.FreeRAM = [math]::Round($osObj.FreePhysicalMemory / 1MB, 2)
                    $up = (Get-Date) - $osObj.ConvertToDateTime($osObj.LastBootUpTime)
                    $LiveMetrics.Uptime = "$([int]$up.TotalHours)h $($up.Minutes)m"
                    $vols = Get-WmiObject Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue
                    $vt = @()
                    foreach ($v in $vols) {
                        $tot = [math]::Round($v.Size/1GB,1); $fr2 = [math]::Round($v.FreeSpace/1GB,1)
                        $us  = [math]::Round($tot-$fr2,1);  $pc  = if($tot -gt 0){[int](($us/$tot)*100)}else{0}
                        $vt += "$($v.DeviceID) $us/$tot GB ($pc%)"
                    }
                    $LiveMetrics.DiskUsageText = $vt -join "   |   "
                }
            } catch {}

            Start-Sleep -Milliseconds 800
        }
    })

    $global:MetricsRunspace = $rs
    $global:MetricsPSOBJ    = $ps
    $ps.BeginInvoke() | Out-Null
}

function Stop-MetricsRunspace {
    try {
        $global:LiveMetrics.Running = $false
        Start-Sleep -Milliseconds 300
        if ($global:MetricsPSOBJ)    { $global:MetricsPSOBJ.Stop(); $global:MetricsPSOBJ.Dispose() }
        if ($global:MetricsRunspace) { $global:MetricsRunspace.Close(); $global:MetricsRunspace.Dispose() }
    } catch {}
}




function Write-Log {
    param([string]$msg, [string]$level = "INFO")
    $timestamp = Get-Date -Format "HH:mm:ss"
    $line = "[$timestamp] [$level] $msg"
    $global:logMessages.Add($line)
    $logPath = Join-Path $global:ScriptDir "WinOptimizer_EXEC_LOG.txt"
    try { Add-Content -Path $logPath -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
    if ($global:logBox -and !$global:logBox.IsDisposed -and $global:logBox.IsHandleCreated) {
        try {
            $global:logBox.Invoke([Action]{
                $color = switch ($level) {
                    "OK"   { [System.Drawing.Color]::FromArgb(0,220,100) }
                    "WARN" { [System.Drawing.Color]::Orange }
                    "ERROR"{ [System.Drawing.Color]::Tomato }
                    default{ [System.Drawing.Color]::FromArgb(0,220,80) }
                }
                $global:logBox.SelectionStart  = $global:logBox.TextLength
                $global:logBox.SelectionLength = 0
                $global:logBox.SelectionColor  = $color
                $global:logBox.AppendText($line + "`r`n")
                $global:logBox.ScrollToCaret()
            })
        } catch {}
    }
}

# ===================== FUNCOES DE OTIMIZACAO =====================

function Clear-TempFiles {
    Write-Log "=== Limpeza de arquivos temporarios ===" "INFO"
    Save-FullRegistrySnapshot -Label "Pre-Limpeza"
    $paths = @(
        $env:TEMP, $env:TMP,
        "C:\Windows\Temp",
        "C:\Windows\Prefetch",
        "$env:LOCALAPPDATA\Microsoft\Windows\INetCache",
        "$env:LOCALAPPDATA\Microsoft\Windows\Temporary Internet Files",
        "C:\Windows\SoftwareDistribution\Download",
        "$env:LOCALAPPDATA\Temp",
        "$env:APPDATA\Microsoft\Windows\Recent",
        "C:\Windows\Logs\CBS",
        "$env:LOCALAPPDATA\CrashDumps"
    )
    $total = 0
    foreach ($p in $paths) {
        if (Test-Path $p) {
            try {
                $items = Get-ChildItem -Path $p -Recurse -Force -ErrorAction SilentlyContinue
                $size  = ($items | Where-Object { !$_.PSIsContainer } |
                          Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
                $total += $size
                Remove-Item -Path "$p\*" -Recurse -Force -ErrorAction SilentlyContinue
                Write-Log "  Limpo: $p  ($([math]::Round($size/1MB,1)) MB)" "OK"
            } catch { Write-Log "  Erro: $p -> $($_.Exception.Message)" "WARN" }
        }
    }
    try { ipconfig /flushdns 2>&1 | Out-Null; Write-Log "  Cache DNS limpo" "OK" } catch {}
    Write-Log "Limpeza concluida! Liberado: $([math]::Round($total/1MB,1)) MB" "OK"
    return [math]::Round($total/1MB,1)
}

function Clear-WindowsUpdates {
    Write-Log "=== Limpeza de arquivos de atualizacoes ===" "INFO"
    try {
        Stop-Service -Name wuauserv,bits -Force -ErrorAction SilentlyContinue
        $dlPath = "C:\Windows\SoftwareDistribution\Download"
        if (Test-Path $dlPath) {
            $size = (Get-ChildItem $dlPath -Recurse -Force -ErrorAction SilentlyContinue |
                     Measure-Object -Property Length -Sum).Sum
            Remove-Item "$dlPath\*" -Recurse -Force -ErrorAction SilentlyContinue
            Write-Log "  SoftwareDistribution\Download limpo ($([math]::Round($size/1MB,1)) MB)" "OK"
        }
        Start-Service -Name wuauserv,bits -ErrorAction SilentlyContinue
        Write-Log "  Executando DISM /StartComponentCleanup..." "INFO"
        $r = Start-Process "dism.exe" -ArgumentList "/Online /Cleanup-Image /StartComponentCleanup" -Wait -PassThru -WindowStyle Hidden
        Write-Log "  DISM limpeza: exit $($r.ExitCode)" "OK"
    } catch { Write-Log "Erro: $($_.Exception.Message)" "WARN" }
}

function Optimize-Registry {
    Write-Log "=== Otimizacao de registro ===" "INFO"
    # Backup antes
    Save-RegistryBackup "HKCU\Control Panel\Desktop"             "Pre-Otimizacao-Desktop"
    Save-RegistryBackup "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" "Pre-VisualEffects"
    Save-RegistryBackup "HKLM\SYSTEM\CurrentControlSet\Control"  "Pre-Control"

    $perfPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
    if (!(Test-Path $perfPath)) { New-Item $perfPath -Force | Out-Null }
    Set-ItemProperty $perfPath -Name "VisualFXSetting" -Value 2 -ErrorAction SilentlyContinue
    Set-ItemProperty "HKCU:\Control Panel\Desktop" -Name "MenuShowDelay" -Value "0" -ErrorAction SilentlyContinue
    Set-ItemProperty "HKCU:\Control Panel\Desktop\WindowMetrics" -Name "MinAnimate" -Value "0" -ErrorAction SilentlyContinue
    Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control" -Name "WaitToKillServiceTimeout" -Value "2000" -ErrorAction SilentlyContinue
    Set-ItemProperty "HKCU:\Control Panel\Desktop" -Name "WaitToKillAppTimeout" -Value "2000" -ErrorAction SilentlyContinue
    Set-ItemProperty "HKCU:\Control Panel\Desktop" -Name "HungAppTimeout" -Value "1000" -ErrorAction SilentlyContinue
    Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting" -Name "Disabled" -Value 1 -ErrorAction SilentlyContinue
    Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" -Name "NtfsDisableLastAccessUpdate" -Value 1 -ErrorAction SilentlyContinue
    Set-ItemProperty "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" -Name "SoftLandingEnabled" -Value 0 -ErrorAction SilentlyContinue
    Set-ItemProperty "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -Value 0 -ErrorAction SilentlyContinue
    $cortPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
    if (!(Test-Path $cortPath)) { New-Item $cortPath -Force | Out-Null }
    Set-ItemProperty $cortPath -Name "AllowCortana" -Value 0 -ErrorAction SilentlyContinue
    try { powercfg -h off 2>&1 | Out-Null; Write-Log "  Hibernacao desativada" "OK" } catch {}
    Write-Log "Registro otimizado!" "OK"
}

function Clean-RegistryInvalid {
    Write-Log "=== Limpeza de entradas de registro invalidas ===" "INFO"
    $removedCount = 0
    Save-FullRegistrySnapshot -Label "Pre-LimpezaRegistro"

    # 1) Atalhos invalidos no Desktop e menu Iniciar
    Write-Log "  Verificando atalhos invalidos..." "INFO"
    $lnkPaths = @(
        [System.Environment]::GetFolderPath('Desktop'),
        [System.Environment]::GetFolderPath('CommonDesktopDirectory'),
        [System.Environment]::GetFolderPath('StartMenu'),
        [System.Environment]::GetFolderPath('CommonStartMenu'),
        (Join-Path $env:APPDATA    'Microsoft\Windows\Start Menu'),
        (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu')
    )
    foreach ($lnkPath in $lnkPaths) {
        if (!$lnkPath -or !(Test-Path $lnkPath)) { continue }
        Get-ChildItem $lnkPath -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $shell  = New-Object -ComObject WScript.Shell
                $lnk    = $shell.CreateShortcut($_.FullName)
                $target = $lnk.TargetPath
                if ($target -and $target -ne '' -and !(Test-Path $target -ErrorAction SilentlyContinue)) {
                    Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
                    Write-Log "    Atalho removido: $($_.Name)" "OK"
                    $removedCount++
                }
                [System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) | Out-Null
            } catch {}
        }
    }

    # 2) Residuos de programas desinstalados (chaves Uninstall com InstallLocation invalido)
    Write-Log "  Verificando residuos de desinstalacao..." "INFO"
    $uninstPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    foreach ($upath in $uninstPaths) {
        if (!(Test-Path $upath)) { continue }
        Get-ChildItem $upath -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $props       = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
                $installLoc  = $props.InstallLocation
                $displayName = $props.DisplayName
                if ($installLoc -and ($installLoc.Trim() -ne '') -and
                    ($installLoc -match '^[A-Za-z]:\\') -and
                    !(Test-Path $installLoc -ErrorAction SilentlyContinue)) {
                    Write-Log "    Residuo: $displayName ($installLoc)" "OK"
                    Remove-Item $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
                    $removedCount++
                }
            } catch {}
        }
    }

    # 3) Entradas Run/RunOnce apontando para executaveis inexistentes
    Write-Log "  Verificando chaves Run/RunOnce invalidas..." "INFO"
    $runPaths = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
    )
    foreach ($rp in $runPaths) {
        if (!(Test-Path $rp)) { continue }
        $props = Get-ItemProperty $rp -ErrorAction SilentlyContinue
        if (!$props) { continue }
        $props.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object {
            try {
                $rawVal  = [string]$_.Value
                $rawVal  = $rawVal.Trim('"').Trim("'")
                $exePath = ($rawVal -split ' ')[0].Trim('"').Trim("'")
                if ($exePath -match '^[A-Za-z]:\\' -and !(Test-Path $exePath -ErrorAction SilentlyContinue)) {
                    Remove-ItemProperty -Path $rp -Name $_.Name -ErrorAction SilentlyContinue
                    Write-Log "    Run invalido removido: $($_.Name)" "OK"
                    $removedCount++
                }
            } catch {}
        }
    }

    # 4) MRU - historico de documentos e pesquisas recentes
    Write-Log "  Limpando listas MRU..." "INFO"
    $mruPaths = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RecentDocs',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\TypedPaths',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\WordWheelQuery'
    )
    foreach ($mp in $mruPaths) {
        if (Test-Path $mp) {
            try {
                Remove-Item $mp -Recurse -Force -ErrorAction SilentlyContinue
                Write-Log "    MRU limpo: $mp" "OK"
                $removedCount++
            } catch {}
        }
    }

    # 5) Associacoes de arquivo orfas (UserChoice -> ProgId inexistente)
    Write-Log "  Verificando associacoes de arquivo invalidas..." "INFO"
    $orphanCount = 0
    $fileExtsPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts'
    if (Test-Path $fileExtsPath) {
        Get-ChildItem $fileExtsPath -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                # PSPath tem formato provider::path - concatenar diretamente funciona no Test-Path
                $userChoicePath = ($_.PSPath + '\UserChoice')
                if (Test-Path $userChoicePath) {
                    $progId = (Get-ItemProperty $userChoicePath -Name ProgId -ErrorAction SilentlyContinue).ProgId
                    if ($progId) {
                        $p1 = ('HKCU:\Software\Classes\' + $progId)
                        $p2 = ('HKLM:\SOFTWARE\Classes\' + $progId)
                        if (!(Test-Path $p1) -and !(Test-Path $p2)) { $orphanCount++ }
                    }
                }
            } catch {}
        }
    }

    Write-Log "Limpeza de registro concluida!" "OK"
    Write-Log "  Entradas removidas: $removedCount" "OK"
    Write-Log "  Associacoes orfas detectadas: $orphanCount" "INFO"
}


function Optimize-StorageByType {
    Write-Log "=== Otimizacao especifica por tipo de disco ===" "INFO"
    $diskTypes = Get-DiskType
    $volumes   = Get-WmiObject Win32_LogicalDisk | Where-Object { $_.DriveType -eq 3 }

    foreach ($vol in $volumes) {
        $drive  = $vol.DeviceID
        $letter = $drive.TrimEnd(':')
        Write-Log "  Analisando disco $drive ..." "INFO"

        # Detectar tipo
        $mediaType = "HDD"
        try {
            $partition = Get-Partition -DriveLetter $letter -ErrorAction SilentlyContinue
            if ($partition) {
                $disk = Get-Disk -Number $partition.DiskNumber -ErrorAction SilentlyContinue
                if ($disk) {
                    $pd = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq $disk.Number } -ErrorAction SilentlyContinue
                    if ($pd) { $mediaType = $pd.MediaType }
                }
            }
        } catch {}
        # Fallback: checar por nome nos diskTypes
        foreach ($k in $diskTypes.Keys) {
            if ($diskTypes[$k] -match 'SSD') { $mediaType = 'SSD'; break }
        }

        Write-Log "  Disco $drive detectado como: $mediaType" "INFO"

        if ($mediaType -match 'SSD|Solid') {
            Write-Log "  [SSD] Aplicando otimizacoes para SSD..." "INFO"

            # Verificar TRIM
            $trimStatus = fsutil behavior query DisableDeleteNotify 2>&1
            Write-Log "    TRIM status: $trimStatus" "INFO"
            fsutil behavior set DisableDeleteNotify 0 2>&1 | Out-Null
            Write-Log "    TRIM ativado (DisableDeleteNotify=0)" "OK"

            # Desativar desfragmentacao agendada para SSD
            try {
                $schedTask = Get-ScheduledTask -TaskName "ScheduledDefrag" -TaskPath "\Microsoft\Windows\Defrag\" -ErrorAction SilentlyContinue
                if ($schedTask -and $schedTask.State -ne 'Disabled') {
                    Save-TaskBackup "\Microsoft\Windows\Defrag\" "ScheduledDefrag"
                    Disable-ScheduledTask -TaskPath "\Microsoft\Windows\Defrag\" -TaskName "ScheduledDefrag" -ErrorAction SilentlyContinue | Out-Null
                    Write-Log "    Desfragmentacao agendada DESATIVADA (ruim para SSD)" "OK"
                }
            } catch {}

            # Executar Optimize-Volume (TRIM/retrim) em vez de defrag
            try {
                Write-Log "    Executando TRIM/Retrim em $drive ..." "INFO"
                Optimize-Volume -DriveLetter $letter -ReTrim -Verbose 2>&1 | Out-Null
                Write-Log "    TRIM executado em $drive" "OK"
            } catch { Write-Log "    Optimize-Volume: $($_.Exception.Message)" "WARN" }

            # Desativar Superfetch/SysMain para SSD (nao necessario)
            $sysMain = Get-Service -Name SysMain -ErrorAction SilentlyContinue
            if ($sysMain -and $sysMain.Status -eq 'Running') {
                Save-ServiceBackup "SysMain"
                Stop-Service SysMain -Force -ErrorAction SilentlyContinue
                Set-Service  SysMain -StartupType Disabled -ErrorAction SilentlyContinue
                Write-Log "    SysMain (SuperFetch) desativado (desnecessario em SSD)" "OK"
            }

            # Ajustar prefetch para SSD
            Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" -Name "EnablePrefetcher" -Value 0 -ErrorAction SilentlyContinue
            Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" -Name "EnableBootTrace" -Value 0 -ErrorAction SilentlyContinue
            Write-Log "    Prefetch desativado (melhor para SSD)" "OK"

            # Write cache
            try {
                $disk = Get-WmiObject -Class Win32_DiskDrive | Where-Object { $_.MediaType -match 'SSD|Solid' } | Select-Object -First 1
                if (!$disk) { $disk = Get-WmiObject -Class Win32_DiskDrive | Select-Object -First 1 }
                $diskPerf = Get-WmiObject -Class Win32_DiskDriveToDiskPartition | Where-Object { $_.Antecedent -like "*$($disk.DeviceID.Replace('\','\\'))*" } | Select-Object -First 1
                Write-Log "    Cache de escrita: verificado" "INFO"
            } catch {}

        } else {
            Write-Log "  [HDD] Aplicando otimizacoes para HDD..." "INFO"

            # Desfragmentar (apenas HDD)
            $freeGB = [math]::Round($vol.FreeSpace/1GB, 1)
            $totalGB = [math]::Round($vol.Size/1GB, 1)
            $fragPct = 100 - [math]::Round(($freeGB/$totalGB)*100)
            Write-Log "    Disco ${drive} $fragPct pct de uso" "INFO"

            try {
                Write-Log "    Iniciando analise de fragmentacao em $drive ..." "INFO"
                $result = Start-Process "defrag.exe" -ArgumentList "$drive /A /U" -Wait -PassThru -WindowStyle Hidden
                Write-Log "    Analise concluida (exit: $($result.ExitCode))" "OK"
            } catch { Write-Log "    defrag: $($_.Exception.Message)" "WARN" }

            # Ativar Superfetch para HDD (benefico)
            $sysMain = Get-Service -Name SysMain -ErrorAction SilentlyContinue
            if ($sysMain -and $sysMain.Status -ne 'Running') {
                Set-Service SysMain -StartupType Automatic -ErrorAction SilentlyContinue
                Start-Service SysMain -ErrorAction SilentlyContinue
                Write-Log "    SysMain (SuperFetch) ATIVADO (util para HDD)" "OK"
            }

            # Ativar prefetch para HDD
            Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" -Name "EnablePrefetcher" -Value 3 -ErrorAction SilentlyContinue
            Write-Log "    Prefetch ativado para HDD" "OK"

            # Verificar erros de disco
            Write-Log "    Dica: Use CHKDSK para verificar erros no HDD" "INFO"
        }
    }
    Write-Log "Otimizacao por tipo de disco concluida!" "OK"
}

function Set-PowerOptimization {
    Write-Log "=== Configuracao de energia ===" "INFO"
    # Backup do plano atual
    $currentScheme = (powercfg -getactivescheme) -replace '.*GUID: ([a-f0-9-]+).*','$1'
    $global:UndoStack.Add(@{ Type='Power'; Label='PlanoEnergia'; OldScheme=$currentScheme })
    Write-Log "  Plano atual salvo: $currentScheme" "INFO"

    powercfg -setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>&1 | Out-Null
    Write-Log "  Plano Alto Desempenho ativado" "OK"
    powercfg -setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>&1 | Out-Null
    powercfg -setacvalueindex SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0 2>&1 | Out-Null
    powercfg -setactive SCHEME_CURRENT 2>&1 | Out-Null
    Write-Log "Otimizacao de energia concluida!" "OK"
}

function Optimize-RAM {
    Write-Log "=== Otimizacao de RAM ===" "INFO"
    $totalRAMGB = (Get-WmiObject Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum).Sum / 1GB
    Write-Log "  RAM total detectada: $([math]::Round($totalRAMGB,1)) GB" "INFO"

    if ($totalRAMGB -lt 8) {
        Write-Log "  RAM < 8GB: Ativando Memory Compression..." "INFO"
        try { Enable-MMAgent -MemoryCompression -ErrorAction Stop; Write-Log "  Memory Compression ATIVADA" "OK" }
        catch { Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "EnableCompressedMemory" -Value 1 -ErrorAction SilentlyContinue }
    } else {
        Write-Log "  RAM >= 8GB: Desativando Memory Compression (nao necessaria)..." "INFO"
        try { Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue } catch {}
    }

    $pagingPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"
    Set-ItemProperty $pagingPath -Name "ClearPageFileAtShutdown" -Value 0 -ErrorAction SilentlyContinue
    Set-ItemProperty $pagingPath -Name "LargeSystemCache"        -Value 0 -ErrorAction SilentlyContinue
    Write-Log "  Parametros de paginacao ajustados" "OK"
    Write-Log "Otimizacao de RAM concluida!" "OK"
}

function Disable-UselessServices {
    Write-Log "=== Desativando servicos desnecessarios ===" "INFO"
    $services = @(
        @{Name="DiagTrack";        Desc="Telemetria"},
        @{Name="dmwappushservice"; Desc="WAP Push"},
        @{Name="WMPNetworkSvc";    Desc="Windows Media Player Network"},
        @{Name="Fax";              Desc="Fax"},
        @{Name="XblAuthManager";   Desc="Xbox Live Auth"},
        @{Name="XblGameSave";      Desc="Xbox Live Game Save"},
        @{Name="XboxNetApiSvc";    Desc="Xbox Network"},
        @{Name="XboxGipSvc";       Desc="Xbox Accessory"},
        @{Name="RemoteRegistry";   Desc="Registro Remoto"},
        @{Name="RetailDemo";       Desc="Modo Demonstracao"},
        @{Name="WerSvc";           Desc="Relatorio de Erros"},
        @{Name="wisvc";            Desc="Windows Insider"},
        @{Name="icssvc";           Desc="Ponto Acesso Movel"},
        @{Name="MapsBroker";       Desc="Mapas"},
        @{Name="lfsvc";            Desc="Localizacao"},
        @{Name="WSearch";          Desc="Windows Search"},
        @{Name="PcaSvc";           Desc="Compatibilidade de Programas"}
    )
    foreach ($svc in $services) {
        $s = Get-Service -Name $svc.Name -ErrorAction SilentlyContinue
        if ($s) {
            Save-ServiceBackup $svc.Name
            Stop-Service -Name $svc.Name -Force -ErrorAction SilentlyContinue
            Set-Service  -Name $svc.Name -StartupType Disabled -ErrorAction SilentlyContinue
            Write-Log "  DESATIVADO: $($svc.Desc) ($($svc.Name))" "OK"
        }
    }
    Write-Log "Servicos desativados!" "OK"
}

function Disable-UselessTasks {
    Write-Log "=== Desativando tarefas agendadas ===" "INFO"
    $tasks = @(
        @{P="\Microsoft\Windows\Application Experience\";  N="Microsoft Compatibility Appraiser"},
        @{P="\Microsoft\Windows\Application Experience\";  N="ProgramDataUpdater"},
        @{P="\Microsoft\Windows\Customer Experience Improvement Program\"; N="Consolidator"},
        @{P="\Microsoft\Windows\Customer Experience Improvement Program\"; N="UsbCeip"},
        @{P="\Microsoft\Windows\DiskDiagnostic\";          N="Microsoft-Windows-DiskDiagnosticDataCollector"},
        @{P="\Microsoft\Windows\Feedback\Siuf\";           N="DmClient"},
        @{P="\Microsoft\Windows\Feedback\Siuf\";           N="DmClientOnScenarioDownload"},
        @{P="\Microsoft\Windows\NetTrace\";                N="GatherNetworkInfo"},
        @{P="\Microsoft\Windows\Windows Error Reporting\"; N="QueueReporting"},
        @{P="\Microsoft\Windows\WindowsUpdate\";           N="Automatic App Update"},
        @{P="\Microsoft\Windows\Speech\";                  N="SpeechModelDownloadTask"},
        @{P="\Microsoft\XblGameSave\";                     N="XblGameSaveTask"},
        @{P="\Microsoft\Windows\Windows Defender\";        N="Windows Defender Cache Maintenance"},
        @{P="\Microsoft\Windows\Windows Defender\";        N="Windows Defender Cleanup"},
        @{P="\Microsoft\Windows\Windows Defender\";        N="Windows Defender Scheduled Scan"},
        @{P="\Microsoft\Windows\Windows Defender\";        N="Windows Defender Verification"}
    )
    foreach ($t in $tasks) {
        try {
            $task = Get-ScheduledTask -TaskPath $t.P -TaskName $t.N -ErrorAction SilentlyContinue
            if ($task) {
                Save-TaskBackup $t.P $t.N
                Disable-ScheduledTask -TaskPath $t.P -TaskName $t.N -ErrorAction SilentlyContinue | Out-Null
                Write-Log "  Desativada: $($t.N)" "OK"
            }
        } catch {}
    }
    Write-Log "Tarefas desativadas!" "OK"
}

function Optimize-Defender {
    Write-Log "=== Otimizando Windows Defender ===" "INFO"
    try {
        Set-MpPreference -ScanScheduleDay 8 -ErrorAction SilentlyContinue
        Set-MpPreference -RemediationScheduleDay 8 -ErrorAction SilentlyContinue
        Set-MpPreference -SignatureScheduleDay 8 -ErrorAction SilentlyContinue
        Set-MpPreference -ScanAvgCPULoadFactor 5 -ErrorAction SilentlyContinue
        Set-MpPreference -EnableLowCpuPriority $true -ErrorAction SilentlyContinue
        Set-MpPreference -DisableCatchupFullScan $true -ErrorAction SilentlyContinue
        Set-MpPreference -DisableCatchupQuickScan $true -ErrorAction SilentlyContinue
        Write-Log "  CPU max: 5%, scans agendados desativados, prioridade baixa" "OK"
    } catch { Write-Log "Erro Defender: $($_.Exception.Message)" "WARN" }
    Write-Log "Defender otimizado!" "OK"
}

function Optimize-Network {
    Write-Log "=== Otimizando rede ===" "INFO"
    try {
        Save-RegistryBackup "HKLM\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters" "Pre-DNS"
        Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters" -Name "CacheHashTableBucketSize" -Value 1 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters" -Name "MaxCacheEntryTtlLimit" -Value 64000 -Type DWord -ErrorAction SilentlyContinue
        netsh int tcp set global autotuninglevel=normal 2>&1 | Out-Null
        netsh int tcp set global chimney=enabled 2>&1 | Out-Null
        netsh int tcp set global rss=enabled 2>&1 | Out-Null
        netsh int tcp set global ecncapability=enabled 2>&1 | Out-Null
        netsh int tcp set global timestamps=disabled 2>&1 | Out-Null
        $adapters = Get-ChildItem "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces" -ErrorAction SilentlyContinue
        foreach ($a in $adapters) {
            Set-ItemProperty $a.PSPath -Name "TcpAckFrequency" -Value 1 -Type DWord -ErrorAction SilentlyContinue
            Set-ItemProperty $a.PSPath -Name "TCPNoDelay"      -Value 1 -Type DWord -ErrorAction SilentlyContinue
        }
        Write-Log "  TCP, DNS, Nagle, RSS otimizados" "OK"
    } catch { Write-Log "Erro rede: $($_.Exception.Message)" "WARN" }
    Write-Log "Rede otimizada!" "OK"
}

function Optimize-Office {
    Write-Log "=== Otimizando Microsoft Office ===" "INFO"
    $found = $false
    foreach ($ver in @('16.0','15.0','14.0','13.0')) {
        $key = "HKCU:\Software\Microsoft\Office\$ver\Common"
        if (Test-Path $key) {
            $found = $true
            Save-RegistryBackup "HKCU\Software\Microsoft\Office\$ver" "Pre-Office-$ver"
            if (!(Test-Path "$key\Graphics")) { New-Item "$key\Graphics" -Force | Out-Null }
            Set-ItemProperty "$key\Graphics" -Name "DisableAnimations"          -Value 1 -ErrorAction SilentlyContinue
            Set-ItemProperty "$key\Graphics" -Name "DisableHardwareAcceleration" -Value 1 -ErrorAction SilentlyContinue
            Set-ItemProperty "$key\Graphics" -Name "DisableTransitions"          -Value 1 -ErrorAction SilentlyContinue
            if (!(Test-Path "$key\Privacy")) { New-Item "$key\Privacy" -Force | Out-Null }
            Set-ItemProperty "$key\Privacy" -Name "ControllerConnectedServicesEnabled" -Value 0 -ErrorAction SilentlyContinue
            Write-Log "  Office $ver otimizado" "OK"
        }
    }
    if (!$found) { Write-Log "  Office nao encontrado" "WARN" }
    Write-Log "Office otimizado!" "OK"
}

function Get-UWPApps {
    $apps = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch "Microsoft\.Windows\.|Microsoft\.Net\.|Microsoft\.VCLibs\.|Microsoft\.UI\.|Microsoft\.Direct\.|windows\.immersive" -and $_.IsFramework -eq $false } |
            Select-Object Name, PackageFullName, Publisher |
            Sort-Object Name
    return $apps
}

function Remove-SelectedApps {
    param([string[]]$AppNames)
    foreach ($name in $AppNames) {
        try {
            Get-AppxPackage -AllUsers -Name $name -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $name } |
                Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
            Write-Log "  Removido: $name" "OK"
        } catch { Write-Log "  Erro ao remover $name : $($_.Exception.Message)" "WARN" }
    }
}

function Invoke-SFC {
    Write-Log "=== SFC /scannow ===" "INFO"
    Write-Log "  Aguarde, isso pode levar 10-20 minutos..." "INFO"
    try {
        Start-Process "sfc.exe" -ArgumentList "/scannow" -Wait -WindowStyle Normal -Verb RunAs
        Write-Log "  SFC concluido. Verifique C:\Windows\Logs\CBS\CBS.log" "OK"
    } catch { Start-Process "cmd.exe" -ArgumentList "/c sfc /scannow & pause" -Verb RunAs }
}

function Invoke-DISM {
    Write-Log "=== DISM RestoreHealth ===" "INFO"
    Write-Log "  Etapa 1: CheckHealth..." "INFO"
    Start-Process "dism.exe" -ArgumentList "/Online /Cleanup-Image /CheckHealth"   -Wait -WindowStyle Hidden
    Write-Log "  Etapa 2: ScanHealth..." "INFO"
    Start-Process "dism.exe" -ArgumentList "/Online /Cleanup-Image /ScanHealth"    -Wait -WindowStyle Hidden
    Write-Log "  Etapa 3: RestoreHealth (pode demorar)..." "INFO"
    $r = Start-Process "dism.exe" -ArgumentList "/Online /Cleanup-Image /RestoreHealth" -Wait -PassThru -WindowStyle Hidden
    Write-Log "  DISM concluido (exit: $($r.ExitCode))" "OK"
}

function Invoke-DiskCheck {
    Write-Log "=== Agendando CHKDSK ===" "INFO"
    Start-Process "cmd.exe" -ArgumentList "/c echo Y | chkdsk C: /f /r & pause" -Verb RunAs -WindowStyle Normal
    Write-Log "  CHKDSK agendado para proximo boot" "OK"
}

function Optimize-Startup {
    Write-Log "=== Otimizando inicializacao ===" "INFO"
    Save-RegistryBackup "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" "Pre-Startup-Run"
    try { bcdedit /timeout 5 2>&1 | Out-Null; Write-Log "  Boot timeout: 5s" "OK" } catch {}
    Write-Log "Inicializacao otimizada!" "OK"
}

function Run-AllOptimizations {
    Write-Log "==========================================" "INFO"
    Write-Log " OTIMIZACAO COMPLETA INICIADA" "INFO"
    Write-Log "==========================================" "INFO"
    Save-FullRegistrySnapshot -Label "Pre-OtimizacaoCompleta"
    Clear-TempFiles
    Clear-WindowsUpdates
    Optimize-Registry
    Clean-RegistryInvalid
    Optimize-StorageByType
    Set-PowerOptimization
    Optimize-RAM
    Disable-UselessServices
    Disable-UselessTasks
    Optimize-Defender
    Optimize-Network
    Optimize-Office
    Optimize-Startup
    Write-Log "==========================================" "OK"
    Write-Log " OTIMIZACAO COMPLETA FINALIZADA!" "OK"
    Write-Log " Backups salvos em: WinOptimizer_Backups\" "INFO"
    Write-Log " Reinicie o computador para aplicar todas as mudancas." "INFO"
    Write-Log "==========================================" "OK"
}

# ===================== INTERFACE GRAFICA =====================

function New-StyledButton {
    param($text, $x, $y, $w=220, $h=55, $color='#19284a')
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text      = $text
    $btn.Location  = New-Object System.Drawing.Point($x, $y)
    $btn.Size      = New-Object System.Drawing.Size($w, $h)
    $btn.BackColor = [System.Drawing.ColorTranslator]::FromHtml($color)
    $btn.ForeColor = [System.Drawing.Color]::White
    $btn.FlatStyle = "Flat"
    $btn.Font      = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0, 100, 200)
    $btn.FlatAppearance.BorderSize  = 1
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $btn.Add_MouseEnter({ $this.BackColor = [System.Drawing.Color]::FromArgb(0, 90, 170) })
    $btn.Add_MouseLeave({
        try { $this.BackColor = [System.Drawing.ColorTranslator]::FromHtml('#19284a') } catch {}
    })
    return $btn
}

function Build-GUI {
    $form = New-Object System.Windows.Forms.Form
    $form.Text            = "WinOptimizer Pro  -  Windows 10/11"
    $form.Size            = New-Object System.Drawing.Size(1120, 800)
    $form.StartPosition   = "CenterScreen"
    $form.BackColor       = [System.Drawing.Color]::FromArgb(13, 13, 23)
    $form.ForeColor       = [System.Drawing.Color]::White
    $form.Font            = New-Object System.Drawing.Font("Segoe UI", 9)
    $form.FormBorderStyle = "FixedSingle"
    $form.MaximizeBox     = $false
    $form.Icon            = [System.Drawing.SystemIcons]::Shield

    # ---- HEADER ----
    $header = New-Object System.Windows.Forms.Panel
    $header.Size      = New-Object System.Drawing.Size(1120, 58)
    $header.Location  = New-Object System.Drawing.Point(0, 0)
    $header.BackColor = [System.Drawing.Color]::FromArgb(18, 18, 32)
    $form.Controls.Add($header)

    $titleLabel = New-Object System.Windows.Forms.Label
    $titleLabel.Text      = "  WinOptimizer Pro"
    $titleLabel.Font      = New-Object System.Drawing.Font("Segoe UI", 17, [System.Drawing.FontStyle]::Bold)
    $titleLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 190, 255)
    $titleLabel.Location  = New-Object System.Drawing.Point(10, 8)
    $titleLabel.AutoSize  = $true
    $header.Controls.Add($titleLabel)

    $subLabel = New-Object System.Windows.Forms.Label
    $subLabel.Text      = "Otimizador completo Windows 10/11  |  Backup automatico em cada operacao"
    $subLabel.Font      = New-Object System.Drawing.Font("Segoe UI", 8)
    $subLabel.ForeColor = [System.Drawing.Color]::FromArgb(100, 160, 210)
    $subLabel.Location  = New-Object System.Drawing.Point(15, 38)
    $subLabel.AutoSize  = $true
    $header.Controls.Add($subLabel)

    $adminLabel = New-Object System.Windows.Forms.Label
    $adminLabel.Text      = "[OK] Administrador"
    $adminLabel.Font      = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
    $adminLabel.ForeColor = [System.Drawing.Color]::FromArgb(0, 210, 90)
    $adminLabel.Location  = New-Object System.Drawing.Point(850, 20)
    $adminLabel.AutoSize  = $true
    $header.Controls.Add($adminLabel)

    # ---- TAB CONTROL ----
    $global:tabs = New-Object System.Windows.Forms.TabControl
    $global:tabs.Location  = New-Object System.Drawing.Point(4, 62)
    $global:tabs.Size      = New-Object System.Drawing.Size(1108, 695)
    $global:tabs.BackColor = [System.Drawing.Color]::FromArgb(13, 13, 23)
    $global:tabs.ForeColor = [System.Drawing.Color]::White
    $global:tabs.DrawMode  = [System.Windows.Forms.TabDrawMode]::OwnerDrawFixed
    $global:tabs.ItemSize  = New-Object System.Drawing.Size(118, 28)
    $global:tabs.Add_DrawItem({
        param($s, $e)
        $g   = $e.Graphics
        $tab = $s.TabPages[$e.Index]
        $sel = ($e.Index -eq $s.SelectedIndex)
        $bgC = if ($sel) { [System.Drawing.Color]::FromArgb(0,130,210) } else { [System.Drawing.Color]::FromArgb(22,22,40) }
        $g.FillRectangle((New-Object System.Drawing.SolidBrush($bgC)), $e.Bounds)
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment     = [System.Drawing.StringAlignment]::Center
        $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
        $fnt = if ($sel) { New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold) } else { New-Object System.Drawing.Font("Segoe UI",8) }
        $g.DrawString($tab.Text, $fnt, [System.Drawing.Brushes]::White, [System.Drawing.RectangleF]$e.Bounds, $sf)
    })
    $form.Controls.Add($global:tabs)

    $BG1 = [System.Drawing.Color]::FromArgb(13,13,23)
    $BG2 = [System.Drawing.Color]::FromArgb(20,20,36)
    $BG3 = [System.Drawing.Color]::FromArgb(24,28,48)
    $ACC = [System.Drawing.Color]::FromArgb(0,140,220)

    # ==============================
    # TAB 1: INFORMACOES DO SISTEMA
    # ==============================
    $tabInfo = New-Object System.Windows.Forms.TabPage
    $tabInfo.Text      = "Sistema"
    $tabInfo.BackColor = $BG1
    $global:tabs.Controls.Add($tabInfo)

    function Add-InfoGroup {
        param($parent, $title, $x, $y, $w, $h)
        $grp = New-Object System.Windows.Forms.GroupBox
        $grp.Text      = "  $title"
        $grp.Location  = New-Object System.Drawing.Point($x, $y)
        $grp.Size      = New-Object System.Drawing.Size($w, $h)
        $grp.ForeColor = [System.Drawing.Color]::FromArgb(0,170,255)
        $grp.BackColor = $BG2
        $grp.Font      = New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold)
        $parent.Controls.Add($grp)
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Location  = New-Object System.Drawing.Point(8,17)
        $lbl.Size      = New-Object System.Drawing.Size(($w-16),($h-24))
        $lbl.ForeColor = [System.Drawing.Color]::FromArgb(190,215,240)
        $lbl.Font      = New-Object System.Drawing.Font("Consolas",8.5)
        $grp.Controls.Add($lbl)
        return $lbl
    }

    $script:lblCPU   = Add-InfoGroup $tabInfo "CPU / Processador"     8    8   540 75
    $script:lblRAM   = Add-InfoGroup $tabInfo "Memoria RAM"           558  8   530 75
    $script:lblMB    = Add-InfoGroup $tabInfo "Placa Mae / SO"        8    90  540 68
    $script:lblGPU   = Add-InfoGroup $tabInfo "GPU"                   558  90  530 68
    $script:lblDisks = Add-InfoGroup $tabInfo "Armazenamento (SSD/HDD + Temperatura)" 8 165 1080 75
    $script:lblDiskU = Add-InfoGroup $tabInfo "Uso dos Volumes"       8    247 1080 58
    $script:lblUpt   = Add-InfoGroup $tabInfo "Uptime"                8    312 300  50

    # Barras CPU e RAM
    function Add-Bar {
        param($parent,$label,$x,$y)
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text = $label; $lbl.Location = New-Object System.Drawing.Point($x,$y)
        $lbl.Size = New-Object System.Drawing.Size(40,18); $lbl.ForeColor = [System.Drawing.Color]::FromArgb(160,200,240)
        $lbl.Font = New-Object System.Drawing.Font("Segoe UI",8)
        $parent.Controls.Add($lbl)
        $bar = New-Object System.Windows.Forms.ProgressBar
        $bar.Location = New-Object System.Drawing.Point(($x+42),$y); $bar.Size = New-Object System.Drawing.Size(380,18)
        $bar.Maximum  = 100; $bar.Style = "Continuous"
        $parent.Controls.Add($bar)
        $pct = New-Object System.Windows.Forms.Label
        $pct.Location  = New-Object System.Drawing.Point(($x+428),$y); $pct.AutoSize = $true
        $pct.ForeColor = [System.Drawing.Color]::Yellow
        $pct.Font      = New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold)
        $parent.Controls.Add($pct)
        return $bar,$pct
    }
    # --- Barras de uso em tempo real: CPU, RAM, Disco, Rede ---
    # Funcao auxiliar: cria label + progressbar + label de valor na mesma linha
    # Coluna A (x=8): CPU e Disco | Coluna B (x=560): RAM e Rede
    function Add-MetricBar {
        param($parent, $label, $color, $x, $y)
        $W_LBL = 55   # largura do label (CPU:, RAM:, etc)
        $W_VAL = 200  # largura do valor textual
        $W_BAR = 1080 - $x - $W_LBL - $W_VAL - 20  # barra ocupa o restante

        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text      = $label
        $lbl.Location  = New-Object System.Drawing.Point($x, ($y+2))
        $lbl.Size      = New-Object System.Drawing.Size($W_LBL, 20)
        $lbl.ForeColor = [System.Drawing.Color]::FromArgb(160,200,240)
        $lbl.Font      = New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold)
        $parent.Controls.Add($lbl)

        $bar = New-Object System.Windows.Forms.ProgressBar
        $bar.Location  = New-Object System.Drawing.Point(($x + $W_LBL), $y)
        $bar.Size      = New-Object System.Drawing.Size($W_BAR, 20)
        $bar.Maximum   = 100
        $bar.Style     = "Continuous"
        $bar.ForeColor = $color
        $parent.Controls.Add($bar)

        $val = New-Object System.Windows.Forms.Label
        $val.Location  = New-Object System.Drawing.Point(($x + $W_LBL + $W_BAR + 4), ($y+2))
        $val.Size      = New-Object System.Drawing.Size($W_VAL, 20)
        $val.ForeColor = [System.Drawing.Color]::Yellow
        $val.Font      = New-Object System.Drawing.Font("Consolas",8,[System.Drawing.FontStyle]::Bold)
        $parent.Controls.Add($val)

        return $bar,$val
    }

    # 4 barras em coluna unica - largura total disponivel
    # Add-MetricBar: label(55) + barra(adaptavel) + valor(160)
    $script:cpuBar,  $script:cpuVal  = Add-MetricBar $tabInfo "CPU:"    ([System.Drawing.Color]::FromArgb(0,200,100))  8 366
    $script:ramBar,  $script:ramVal  = Add-MetricBar $tabInfo "RAM:"    ([System.Drawing.Color]::FromArgb(0,160,255))  8 390
    $script:diskBar, $script:diskVal = Add-MetricBar $tabInfo "Disco:"  ([System.Drawing.Color]::FromArgb(255,160,0))  8 414
    $script:netBar,  $script:netVal  = Add-MetricBar $tabInfo "Rede:"   ([System.Drawing.Color]::FromArgb(200,80,255)) 8 438

    # Disco types badge
    $script:lblDiskType = New-Object System.Windows.Forms.Label
    $script:lblDiskType.Location  = New-Object System.Drawing.Point(8, 462)
    $script:lblDiskType.Size      = New-Object System.Drawing.Size(700, 20)
    $script:lblDiskType.ForeColor = [System.Drawing.Color]::FromArgb(0,210,120)
    $script:lblDiskType.Font      = New-Object System.Drawing.Font("Consolas",8.5)
    $tabInfo.Controls.Add($script:lblDiskType)

    $script:lblDiskTempInfo = New-Object System.Windows.Forms.Label
    $script:lblDiskTempInfo.Location  = New-Object System.Drawing.Point(8, 480)
    $script:lblDiskTempInfo.Size      = New-Object System.Drawing.Size(1080, 20)
    $script:lblDiskTempInfo.ForeColor = [System.Drawing.Color]::FromArgb(255,180,50)
    $script:lblDiskTempInfo.Font      = New-Object System.Drawing.Font("Consolas",8.5)
    $tabInfo.Controls.Add($script:lblDiskTempInfo)

    $btnRefresh = New-StyledButton "Atualizar Agora" 8 500 160 28 '#005a9e'
    $btnRefresh.Add_Click({ Update-SystemInfo })
    $tabInfo.Controls.Add($btnRefresh)

    $script:lblUpdateStatus = New-Object System.Windows.Forms.Label
    $script:lblUpdateStatus.Location  = New-Object System.Drawing.Point(178, 504)
    $script:lblUpdateStatus.AutoSize  = $true
    $script:lblUpdateStatus.ForeColor = [System.Drawing.Color]::FromArgb(80,120,160)
    $script:lblUpdateStatus.Font      = New-Object System.Drawing.Font("Segoe UI",7.5)
    $script:lblUpdateStatus.Text      = "Atualiza a cada 2 segundos"
    $tabInfo.Controls.Add($script:lblUpdateStatus)

    function Update-SystemInfo {
        # Ler info estatica (cache, sem WMI) e metricas live (Runspace background)
        $si  = Get-StaticInfo
        $lm  = $global:LiveMetrics
        if (!$si -or !$si.CPUName) { return }

        # Info estatica
        $script:lblCPU.Text   = "$($si.CPUName)   |   Cores: $($si.CPUCores)   Threads: $($si.CPUThreads)   Temp: $($si.CPUTemp)"
        $script:lblMB.Text    = "$($si.MBMaker) $($si.MBProduct)   |   $($si.OSName) (Build $($si.OSBuild))"
        $script:lblGPU.Text   = "$($si.GPUName)   $($si.GPURAMmb) MB VRAM"
        $script:lblDisks.Text = $si.Disks
        $script:lblDiskTempInfo.Text = "Temp. Disco: $($si.DiskTemps)"

        $diskTypesText = ""
        if ($si.DiskTypes) {
            $ssds = ($si.DiskTypes.GetEnumerator() | Where-Object { $_.Value -match 'SSD' } | ForEach-Object { $_.Key }) -join ", "
            $hdds = ($si.DiskTypes.GetEnumerator() | Where-Object { $_.Value -notmatch 'SSD' } | ForEach-Object { $_.Key }) -join ", "
            if ($ssds) { $diskTypesText += "[SSD] $ssds   " }
            if ($hdds) { $diskTypesText += "[HDD] $hdds" }
        }
        $script:lblDiskType.Text = $diskTypesText

        # Info dinamica (do Runspace - nao bloqueia UI)
        $freeRAM  = $lm.FreeRAM
        $usedRAM  = [math]::Round($si.TotalRAM - $freeRAM, 2)
        if ($usedRAM -lt 0) { $usedRAM = 0 }

        $script:lblRAM.Text   = "Total: $($si.TotalRAM) GB   |   Em uso: $usedRAM GB   |   Livre: $freeRAM GB"
        $script:lblDiskU.Text = $lm.DiskUsageText
        $script:lblUpt.Text   = "Online ha: $($lm.Uptime)"

        # Barra CPU
        $cpuLoad = [int][math]::Max(0, [math]::Min(100, $lm.CPULoad))
        $script:cpuBar.Value = $cpuLoad
        $script:cpuVal.Text  = "$cpuLoad%"
        $script:cpuBar.ForeColor = if ($cpuLoad -gt 85) { [System.Drawing.Color]::Tomato } `
                                   elseif ($cpuLoad -gt 60) { [System.Drawing.Color]::Orange } `
                                   else { [System.Drawing.Color]::FromArgb(0,200,100) }

        # Barra RAM
        $ramPct = if ($si.TotalRAM -gt 0) { [int](($usedRAM / $si.TotalRAM)*100) } else { 0 }
        $ramPct = [int][math]::Max(0, [math]::Min(100, $ramPct))
        $script:ramBar.Value = $ramPct
        $script:ramVal.Text  = "$ramPct%  ($usedRAM/$($si.TotalRAM) GB)"
        $script:ramBar.ForeColor = if ($ramPct -gt 85) { [System.Drawing.Color]::Tomato } `
                                   elseif ($ramPct -gt 70) { [System.Drawing.Color]::Orange } `
                                   else { [System.Drawing.Color]::FromArgb(0,160,255) }

        # Barra Disco
        $diskPct = [int][math]::Max(0, [math]::Min(100, $lm.DiskUsagePct))
        $script:diskBar.Value = $diskPct
        $diskMBs = $lm.DiskIOBytesPerSec
        $script:diskVal.Text  = "$diskPct%  ($diskMBs MB/s)"
        $script:diskBar.ForeColor = if ($diskPct -gt 90) { [System.Drawing.Color]::Tomato } `
                                    elseif ($diskPct -gt 60) { [System.Drawing.Color]::Orange } `
                                    else { [System.Drawing.Color]::FromArgb(255,160,0) }

        # Barra Rede
        $netPct = [int][math]::Max(0, [math]::Min(100, $lm.NetUsagePct))
        $script:netBar.Value = $netPct
        $sKB = $lm.NetSentKB; $rKB = $lm.NetRecvKB
        $sentStr = if ($sKB -ge 1024) { "$([math]::Round($sKB/1024,1)) MB/s" } else { "$sKB KB/s" }
        $recvStr = if ($rKB -ge 1024) { "$([math]::Round($rKB/1024,1)) MB/s" } else { "$rKB KB/s" }
        $script:netVal.Text  = "E:$sentStr R:$recvStr"
        $script:netBar.ForeColor = if ($netPct -gt 80) { [System.Drawing.Color]::Tomato } `
                                   else { [System.Drawing.Color]::FromArgb(200,80,255) }

        $script:lblUpdateStatus.Text = "Ultima atualizacao: $(Get-Date -Format 'HH:mm:ss')"
    }

    # Timer apenas atualiza a UI com dados ja coletados pelo Runspace - leve e rapido
    $global:timer = New-Object System.Windows.Forms.Timer
    $global:timer.Interval = 1500
    $global:timer.Add_Tick({ Update-SystemInfo })

    # ==============================
    # TAB 2: OTIMIZAR
    # ==============================
    $tabOpt = New-Object System.Windows.Forms.TabPage
    $tabOpt.Text      = "Otimizar"
    $tabOpt.BackColor = $BG1
    $global:tabs.Controls.Add($tabOpt)

    # Botao COMPLETO
    $btnAll = New-Object System.Windows.Forms.Button
    $btnAll.Text      = "   OTIMIZACAO COMPLETA (todas as funcoes)"
    $btnAll.Location  = New-Object System.Drawing.Point(8, 8)
    $btnAll.Size      = New-Object System.Drawing.Size(1080, 48)
    $btnAll.BackColor = [System.Drawing.Color]::FromArgb(0,110,190)
    $btnAll.ForeColor = [System.Drawing.Color]::White
    $btnAll.FlatStyle = "Flat"
    $btnAll.Font      = New-Object System.Drawing.Font("Segoe UI",12,[System.Drawing.FontStyle]::Bold)
    $btnAll.Cursor    = [System.Windows.Forms.Cursors]::Hand
    $btnAll.Add_MouseEnter({ $this.BackColor = [System.Drawing.Color]::FromArgb(0,150,230) })
    $btnAll.Add_MouseLeave({ $this.BackColor = [System.Drawing.Color]::FromArgb(0,110,190) })
    $btnAll.Add_Click({
        $global:tabs.SelectedIndex = 9
        [System.Windows.Forms.Application]::DoEvents()
        $btnAll.BackColor = [System.Drawing.Color]::FromArgb(0,90,150)
        [System.Windows.Forms.Application]::DoEvents()
        try {
            Run-AllOptimizations
            $btnAll.BackColor = [System.Drawing.Color]::FromArgb(0,100,50)
            $btnAll.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0,220,80)
            $btnAll.FlatAppearance.BorderSize  = 3
        } catch {
            $btnAll.BackColor = [System.Drawing.Color]::FromArgb(100,20,20)
            $btnAll.FlatAppearance.BorderColor = [System.Drawing.Color]::Tomato
            $btnAll.FlatAppearance.BorderSize  = 3
        }
    })
    $tabOpt.Controls.Add($btnAll)

    $sepLbl = New-Object System.Windows.Forms.Label
    $sepLbl.Text = "ou execute individualmente:"
    $sepLbl.Location = New-Object System.Drawing.Point(8, 62)
    $sepLbl.AutoSize = $true
    $sepLbl.ForeColor = [System.Drawing.Color]::FromArgb(90,120,160)
    $tabOpt.Controls.Add($sepLbl)

    function New-OptBtn {
        param($parent, $text, $desc, $x, $y, [scriptblock]$action)
        $btn = New-StyledButton $text $x $y 230 52
        $clickAction = {
            $global:tabs.SelectedIndex = 9
            [System.Windows.Forms.Application]::DoEvents()
            # Feedback visual: amarelo durante execucao
            $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::Yellow
            $btn.FlatAppearance.BorderSize  = 2
            [System.Windows.Forms.Application]::DoEvents()
            try {
                $action.Invoke()
                # Verde = sucesso
                $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0, 220, 80)
                $btn.FlatAppearance.BorderSize  = 2
            } catch {
                # Vermelho = erro
                $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::Tomato
                $btn.FlatAppearance.BorderSize  = 2
            }
        }.GetNewClosure()
        $btn.Add_Click($clickAction)
        $parent.Controls.Add($btn)
        $dl = New-Object System.Windows.Forms.Label
        $dl.Text = $desc; $dl.Location = New-Object System.Drawing.Point($x,($y+54))
        $dl.Size = New-Object System.Drawing.Size(230,22); $dl.ForeColor = [System.Drawing.Color]::FromArgb(100,140,180)
        $dl.Font = New-Object System.Drawing.Font("Segoe UI",7.5)
        $parent.Controls.Add($dl)
    }

    $c1=8; $c2=248; $c3=488; $c4=728
    $r1=78; $r2=160; $r3=242; $r4=324

    New-OptBtn $tabOpt "Limpar Temp/Cache"          "TEMP, Prefetch, DNS, Logs..."    $c1 $r1 { Clear-TempFiles }
    New-OptBtn $tabOpt "Limpar Updates Baixados"     "SoftwareDistribution + DISM"     $c2 $r1 { Clear-WindowsUpdates }
    New-OptBtn $tabOpt "Otimizar Registro"           "Performance, delays, animacoes"  $c3 $r1 { Optimize-Registry }
    New-OptBtn $tabOpt "Limpar Registro Invalido"    "Atalhos, residuos, MRU, Run..."  $c4 $r1 { Clean-RegistryInvalid }

    New-OptBtn $tabOpt "Otimizar Disco (SSD/HDD)"   "TRIM p/ SSD, Defrag p/ HDD"     $c1 $r2 { Optimize-StorageByType }
    New-OptBtn $tabOpt "Energia / CPU"               "Plano alto desempenho"           $c2 $r2 { Set-PowerOptimization }
    New-OptBtn $tabOpt "Otimizar RAM"                "Compactacao inteligente"         $c3 $r2 { Optimize-RAM }
    New-OptBtn $tabOpt "Servicos Inuteis"            "Desativa ~17 servicos"           $c4 $r2 { Disable-UselessServices }

    New-OptBtn $tabOpt "Tarefas Agendadas"           "Telemetria, Xbox, Defender..."   $c1 $r3 { Disable-UselessTasks }
    New-OptBtn $tabOpt "Otimizar Defender"           "Reduz scans/consumo RAM/HD"      $c2 $r3 { Optimize-Defender }
    New-OptBtn $tabOpt "Otimizar Internet"           "TCP, DNS, Nagle, RSS..."         $c3 $r3 { Optimize-Network }
    New-OptBtn $tabOpt "Otimizar Office"             "Menos RAM, sem telemetria"       $c4 $r3 { Optimize-Office }

    # ==============================
    # TAB 3: DISCO (SSD/HDD)
    # ==============================
    $tabDisk = New-Object System.Windows.Forms.TabPage
    $tabDisk.Text      = "Disco"
    $tabDisk.BackColor = $BG1
    $global:tabs.Controls.Add($tabDisk)

    $diskInfoPanel = New-Object System.Windows.Forms.Panel
    $diskInfoPanel.Location  = New-Object System.Drawing.Point(8,8)
    $diskInfoPanel.Size      = New-Object System.Drawing.Size(1080,200)
    $diskInfoPanel.BackColor = $BG2
    $tabDisk.Controls.Add($diskInfoPanel)

    $diskTitleLbl = New-Object System.Windows.Forms.Label
    $diskTitleLbl.Text      = "Informacoes de Disco e Temperatura"
    $diskTitleLbl.Location  = New-Object System.Drawing.Point(8,6)
    $diskTitleLbl.Font      = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    $diskTitleLbl.ForeColor = [System.Drawing.Color]::FromArgb(0,180,255)
    $diskTitleLbl.AutoSize  = $true
    $diskInfoPanel.Controls.Add($diskTitleLbl)

    $script:diskDetailBox = New-Object System.Windows.Forms.RichTextBox
    $script:diskDetailBox.Location   = New-Object System.Drawing.Point(8,28)
    $script:diskDetailBox.Size       = New-Object System.Drawing.Size(1064,162)
    $script:diskDetailBox.BackColor  = [System.Drawing.Color]::FromArgb(10,14,10)
    $script:diskDetailBox.ForeColor  = [System.Drawing.Color]::FromArgb(0,220,80)
    $script:diskDetailBox.Font       = New-Object System.Drawing.Font("Consolas",9)
    $script:diskDetailBox.ReadOnly   = $true
    $script:diskDetailBox.ScrollBars = "Vertical"
    $diskInfoPanel.Controls.Add($script:diskDetailBox)

    $btnScanDisks = New-StyledButton "Escanear Discos" 8 216 200 36 '#005a9e'
    $btnScanDisks.Add_Click({
        $script:diskDetailBox.Clear()
        $script:diskDetailBox.AppendText("Escaneando discos...`r`n`r`n")
        [System.Windows.Forms.Application]::DoEvents()

        # Volumes
        $vols = Get-WmiObject Win32_LogicalDisk | Where-Object { $_.DriveType -eq 3 }
        foreach ($v in $vols) {
            $total = [math]::Round($v.Size/1GB,1); $free = [math]::Round($v.FreeSpace/1GB,1)
            $used  = [math]::Round($total-$free,1); $pct = if ($total -gt 0) { [int](($used/$total)*100) } else {0}
            $script:diskDetailBox.AppendText("Volume: $($v.DeviceID)   Total: $total GB   Usado: $used GB   Livre: $free GB   ($pct%)`r`n")
        }
        $script:diskDetailBox.AppendText("`r`n")

        # Tipos fisicos
        try {
            $physDisks = Get-PhysicalDisk -ErrorAction SilentlyContinue
            foreach ($pd in $physDisks) {
                $sizeGB = [math]::Round($pd.Size/1GB,1)
                $script:diskDetailBox.AppendText("Disco: $($pd.FriendlyName)   Tipo: $($pd.MediaType)   $sizeGB GB   Bus: $($pd.BusType)`r`n")

                # Temperatura
                try {
                    $temp = (Get-PhysicalDisk -UniqueId $pd.UniqueId | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue).Temperature
                    if ($temp -and $temp -gt 0) {
                        $tempColor = if ($temp -gt 50) { "ATENCAO" } elseif ($temp -gt 40) { "OK" } else { "Otimo" }
                        $script:diskDetailBox.AppendText("  Temperatura: $temp C  [$tempColor]`r`n")
                    } else {
                        $script:diskDetailBox.AppendText("  Temperatura: N/D (driver nao suporta leitura direta)`r`n")
                    }
                } catch {
                    $script:diskDetailBox.AppendText("  Temperatura: N/D`r`n")
                }
                # Health
                try {
                    $rel = Get-PhysicalDisk -UniqueId $pd.UniqueId | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
                    if ($rel) {
                        $script:diskDetailBox.AppendText("  Leituras: $($rel.ReadErrorsTotal)  Escritas: $($rel.WriteErrorsTotal)  Horas: $($rel.PowerOnHours)h`r`n")
                    }
                } catch {}

                $trimStr = if ($pd.MediaType -match 'SSD') { "TRIM ativo" } else { "Desfragmentacao recomendada" }
                $script:diskDetailBox.AppendText("  Recomendacao: $trimStr`r`n`r`n")
            }
        } catch {
            $script:diskDetailBox.AppendText("Erro ao ler discos fisicos: $($_.Exception.Message)`r`n")
        }

        # OpenHardwareMonitor
        try {
            $ohmSensors = Get-WmiObject -Namespace root\OpenHardwareMonitor -Class Sensor -ErrorAction Stop |
                          Where-Object { $_.SensorType -eq 'Temperature' }
            if ($ohmSensors) {
                $script:diskDetailBox.AppendText("--- OpenHardwareMonitor ---`r`n")
                foreach ($s in $ohmSensors) {
                    $script:diskDetailBox.AppendText("  $($s.Parent)  /  $($s.Name): $([math]::Round($s.Value,1)) C`r`n")
                }
            }
        } catch {}

        $script:diskDetailBox.AppendText("`r`nDica: Para leitura avancada de temperatura instale CrystalDiskInfo ou OpenHardwareMonitor.")
    })
    $tabDisk.Controls.Add($btnScanDisks)

    $btnOptDisk = New-StyledButton "Otimizar (SSD=TRIM / HDD=Defrag)" 220 216 300 36 '#003d6e'
    $btnOptDisk.Add_Click({
        $global:tabs.SelectedIndex = 9
        [System.Windows.Forms.Application]::DoEvents()
        Optimize-StorageByType
    })
    $tabDisk.Controls.Add($btnOptDisk)

    $btnScanDisks.PerformClick()

    # ==============================
    # TAB 4: REPARO
    # ==============================
    $tabRepair = New-Object System.Windows.Forms.TabPage
    $tabRepair.Text      = "Reparo"
    $tabRepair.BackColor = $BG1
    $global:tabs.Controls.Add($tabRepair)

    function New-RepairBtn {
        param($parent, $text, $desc, $x, $y, [scriptblock]$action)
        $box = New-Object System.Windows.Forms.GroupBox
        $box.Location  = New-Object System.Drawing.Point($x,$y)
        $box.Size      = New-Object System.Drawing.Size(510,110)
        $box.BackColor = $BG2; $box.ForeColor = $ACC; $box.Text = ""
        $parent.Controls.Add($box)
        $btn = New-Object System.Windows.Forms.Button
        $btn.Text = $text; $btn.Location = New-Object System.Drawing.Point(8,10)
        $btn.Size = New-Object System.Drawing.Size(494,50)
        $btn.BackColor = [System.Drawing.Color]::FromArgb(22,45,90)
        $btn.ForeColor = [System.Drawing.Color]::White; $btn.FlatStyle = "Flat"
        $btn.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
        $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
        $clickAction = {
            $global:tabs.SelectedIndex = 9
            [System.Windows.Forms.Application]::DoEvents()
            $btn.BackColor = [System.Drawing.Color]::FromArgb(60,50,10)
            [System.Windows.Forms.Application]::DoEvents()
            try {
                $action.Invoke()
                $btn.BackColor = [System.Drawing.Color]::FromArgb(10,50,20)
                $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0,220,80)
                $btn.FlatAppearance.BorderSize  = 2
            } catch {
                $btn.BackColor = [System.Drawing.Color]::FromArgb(60,10,10)
                $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::Tomato
                $btn.FlatAppearance.BorderSize  = 2
            }
        }.GetNewClosure()
        $btn.Add_Click($clickAction)
        $box.Controls.Add($btn)
        $dl = New-Object System.Windows.Forms.Label
        $dl.Text = $desc; $dl.Location = New-Object System.Drawing.Point(8,64)
        $dl.Size = New-Object System.Drawing.Size(494,38)
        $dl.ForeColor = [System.Drawing.Color]::FromArgb(140,170,200)
        $dl.Font = New-Object System.Drawing.Font("Segoe UI",8)
        $box.Controls.Add($dl)
    }

    New-RepairBtn $tabRepair "SFC /scannow" "Verifica e repara arquivos de sistema corrompidos. 10-20 min." 8 8 { Invoke-SFC }
    New-RepairBtn $tabRepair "DISM RestoreHealth" "Repara imagem Windows via Windows Update. Requer internet." 530 8 { Invoke-DISM }
    New-RepairBtn $tabRepair "CHKDSK C: /f /r" "Agenda verificacao de erros no disco. Executa no proximo boot." 8 128 { Invoke-DiskCheck }
    New-RepairBtn $tabRepair "SFC + DISM Completo" "Executa DISM e depois SFC em sequencia." 530 128 {
        Write-Log "=== REPARO COMPLETO ===" "INFO"
        Invoke-DISM; Invoke-SFC
        Write-Log "=== REPARO CONCLUIDO ===" "OK"
    }

    $netGrp = New-Object System.Windows.Forms.GroupBox
    $netGrp.Text = "  Reparo de Rede"; $netGrp.Location = New-Object System.Drawing.Point(8,255)
    $netGrp.Size = New-Object System.Drawing.Size(1080,100); $netGrp.BackColor = $BG2
    $netGrp.ForeColor = $ACC; $netGrp.Font = New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold)
    $tabRepair.Controls.Add($netGrp)

    $btnNetReset = New-StyledButton "Reset Rede (winsock+ip+tcp)" 8 20 280 45
    $btnNetReset.Add_Click({
        $global:tabs.SelectedIndex = 9; [System.Windows.Forms.Application]::DoEvents()
        Write-Log "Resetando rede..." "INFO"
        netsh winsock reset 2>&1|Out-Null; netsh int ip reset 2>&1|Out-Null
        netsh int tcp reset 2>&1|Out-Null; ipconfig /release 2>&1|Out-Null
        ipconfig /renew 2>&1|Out-Null; ipconfig /flushdns 2>&1|Out-Null
        Write-Log "Rede resetada! Reinicie." "OK"
    })
    $netGrp.Controls.Add($btnNetReset)

    $btnNetDiag = New-StyledButton "Diagnostico de Rede Windows" 300 20 280 45
    $btnNetDiag.Add_Click({ Start-Process "msdt.exe" -ArgumentList "/id NetworkDiagnosticsNetworkAdapter" })
    $netGrp.Controls.Add($btnNetDiag)

    # ==============================
    # TAB 5: REGISTRO (LIMPEZA)
    # ==============================
    $tabReg = New-Object System.Windows.Forms.TabPage
    $tabReg.Text      = "Registro"
    $tabReg.BackColor = $BG1
    $global:tabs.Controls.Add($tabReg)

    $regWarnLbl = New-Object System.Windows.Forms.Label
    $regWarnLbl.Text      = "BACKUP automatico e criado antes de qualquer limpeza de registro em: WinOptimizer_Backups\"
    $regWarnLbl.Location  = New-Object System.Drawing.Point(8,8)
    $regWarnLbl.Size      = New-Object System.Drawing.Size(1070,22)
    $regWarnLbl.ForeColor = [System.Drawing.Color]::FromArgb(0,210,90)
    $regWarnLbl.Font      = New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold)
    $tabReg.Controls.Add($regWarnLbl)

    function New-RegBtn { param($text,$desc,$x,$y,[scriptblock]$action)
        $b = New-StyledButton $text $x $y 340 50
        $clickAction = {
            $global:tabs.SelectedIndex = 9
            [System.Windows.Forms.Application]::DoEvents()
            $b.FlatAppearance.BorderColor = [System.Drawing.Color]::Yellow
            $b.FlatAppearance.BorderSize  = 2
            [System.Windows.Forms.Application]::DoEvents()
            try {
                $action.Invoke()
                $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0,220,80)
                $b.FlatAppearance.BorderSize  = 2
            } catch {
                $b.FlatAppearance.BorderColor = [System.Drawing.Color]::Tomato
                $b.FlatAppearance.BorderSize  = 2
            }
        }.GetNewClosure()
        $b.Add_Click($clickAction)
        $tabReg.Controls.Add($b)
        $d = New-Object System.Windows.Forms.Label
        $d.Text=$desc; $d.Location=New-Object System.Drawing.Point($x,($y+52))
        $d.Size=New-Object System.Drawing.Size(340,20); $d.ForeColor=[System.Drawing.Color]::FromArgb(100,140,180)
        $d.Font=New-Object System.Drawing.Font("Segoe UI",7.5)
        $tabReg.Controls.Add($d)
    }

    New-RegBtn "Otimizar Registro (Performance)" "Delays, animacoes, telemetria, erros" 8 35 { Optimize-Registry }
    New-RegBtn "Limpar Registro Invalido"        "Atalhos mortos, residuos, MRU, Run invalido" 360 35 { Clean-RegistryInvalid }
    New-RegBtn "Limpar Historico / MRU"          "Documentos recentes, pesquisas, paths" 8 115 {
        Write-Log "Limpando historico MRU..." "INFO"
        @("HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RecentDocs",
          "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU",
          "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\TypedPaths",
          "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\WordWheelQuery") |
        ForEach-Object { if (Test-Path $_) { Remove-Item $_ -Recurse -Force -ErrorAction SilentlyContinue; Write-Log "  Limpo: $_" "OK" } }
        Write-Log "Historico limpo!" "OK"
    }
    New-RegBtn "Backup Manual do Registro" "Exporta chaves principais para .reg" 360 115 {
        $ts = Save-FullRegistrySnapshot -Label "BackupManual"
        [System.Windows.Forms.MessageBox]::Show("Backup salvo em WinOptimizer_Backups\`nTimestamp: $ts","Backup OK","OK","Information") | Out-Null
    }

    # Botao abrir pasta de backups
    $btnOpenBackup = New-StyledButton "Abrir Pasta de Backups" 8 195 250 36 '#2a3a00'
    $btnOpenBackup.Add_Click({
        $backupDir = Join-Path $global:ScriptDir "WinOptimizer_Backups"
        if (!(Test-Path $backupDir)) { New-Item $backupDir -ItemType Directory -Force | Out-Null }
        Start-Process explorer.exe $backupDir
    })
    $tabReg.Controls.Add($btnOpenBackup)

    # ==============================
    # TAB 6: DESFAZER (UNDO)
    # ==============================
    $tabUndo = New-Object System.Windows.Forms.TabPage
    $tabUndo.Text      = "Desfazer"
    $tabUndo.BackColor = $BG1
    $global:tabs.Controls.Add($tabUndo)

    $undoTopLbl = New-Object System.Windows.Forms.Label
    $undoTopLbl.Text      = "Historico de operacoes - selecione e desfaca individualmente ou use 'Desfazer Tudo'"
    $undoTopLbl.Location  = New-Object System.Drawing.Point(8,8)
    $undoTopLbl.AutoSize  = $true
    $undoTopLbl.ForeColor = [System.Drawing.Color]::FromArgb(160,200,240)
    $tabUndo.Controls.Add($undoTopLbl)

    $script:undoListBox = New-Object System.Windows.Forms.ListBox
    $script:undoListBox.Location      = New-Object System.Drawing.Point(8,32)
    $script:undoListBox.Size          = New-Object System.Drawing.Size(1080,500)
    $script:undoListBox.BackColor     = [System.Drawing.Color]::FromArgb(14,18,32)
    $script:undoListBox.ForeColor     = [System.Drawing.Color]::FromArgb(190,215,245)
    $script:undoListBox.Font          = New-Object System.Drawing.Font("Consolas",9)
    $script:undoListBox.SelectionMode = "One"
    $tabUndo.Controls.Add($script:undoListBox)

    $btnRefreshUndo = New-StyledButton "Atualizar Lista" 8 542 180 32 '#005a9e'
    $btnRefreshUndo.Add_Click({
        $script:undoListBox.Items.Clear()
        $idx = 0
        foreach ($entry in $global:UndoStack) {
            $lbl = switch ($entry.Type) {
                'Registry'     { "[$idx] [REG]     $($entry.Label)  |  $($entry.Key)" }
                'FullSnapshot' { "[$idx] [SNAPSHOT] $($entry.Label)  |  $($entry.Timestamp)  |  $($entry.Files.Count) arquivos" }
                'Service'      { "[$idx] [SERVICE]  $($entry.Name)  ->  era: $($entry.StartType) / $($entry.Status)" }
                'Task'         { "[$idx] [TASK]     $($entry.TaskName)  era: $($entry.State)" }
                'Power'        { "[$idx] [POWER]    Plano anterior: $($entry.OldScheme)" }
                default        { "[$idx] [$($entry.Type)] $($entry.Label)" }
            }
            $script:undoListBox.Items.Add($lbl) | Out-Null
            $idx++
        }
        if ($script:undoListBox.Items.Count -eq 0) {
            $script:undoListBox.Items.Add("Nenhuma operacao registrada ainda.") | Out-Null
        }
    })
    $tabUndo.Controls.Add($btnRefreshUndo)

    $btnUndoSel = New-StyledButton "Desfazer Selecionado" 200 542 200 32 '#6e2000'
    $btnUndoSel.Add_Click({
        $selIdx = $script:undoListBox.SelectedIndex
        if ($selIdx -ge 0 -and $selIdx -lt $global:UndoStack.Count) {
            $entry = $global:UndoStack[$selIdx]
            $global:tabs.SelectedIndex = 9; [System.Windows.Forms.Application]::DoEvents()
            Invoke-Undo -entry $entry
            $global:UndoStack.RemoveAt($selIdx)
            $btnRefreshUndo.PerformClick()
        } else {
            [System.Windows.Forms.MessageBox]::Show("Selecione uma operacao da lista.","Desfazer","OK","Information")|Out-Null
        }
    })
    $tabUndo.Controls.Add($btnUndoSel)

    $btnUndoAll = New-StyledButton "Desfazer TUDO" 415 542 180 32 '#8b0000'
    $btnUndoAll.Add_Click({
        if ($global:UndoStack.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show("Nada para desfazer.","Desfazer","OK","Information")|Out-Null
            return
        }
        $r = [System.Windows.Forms.MessageBox]::Show("Desfazer TODAS as $($global:UndoStack.Count) operacoes?`nIsso restaura backups de registro e configuracoes.","Confirmar","YesNo","Warning")
        if ($r -eq "Yes") {
            $global:tabs.SelectedIndex = 9; [System.Windows.Forms.Application]::DoEvents()
            for ($i = $global:UndoStack.Count-1; $i -ge 0; $i--) {
                Invoke-Undo -entry $global:UndoStack[$i]
            }
            $global:UndoStack.Clear()
            $btnRefreshUndo.PerformClick()
            Write-Log "Todas as operacoes foram desfeitas!" "OK"
        }
    })
    $tabUndo.Controls.Add($btnUndoAll)

    $btnOpenBackup2 = New-StyledButton "Abrir Pasta Backups" 608 542 200 32 '#1a3a00'
    $btnOpenBackup2.Add_Click({
        $bd = Join-Path $global:ScriptDir "WinOptimizer_Backups"
        if (!(Test-Path $bd)) { New-Item $bd -ItemType Directory -Force | Out-Null }
        Start-Process explorer.exe $bd
    })
    $tabUndo.Controls.Add($btnOpenBackup2)

    $btnRefreshUndo.PerformClick()

    # ==============================
    # TAB 7: APPS UWP
    # ==============================
    $tabApps = New-Object System.Windows.Forms.TabPage
    $tabApps.Text      = "Apps"
    $tabApps.BackColor = $BG1
    $global:tabs.Controls.Add($tabApps)

    $appsTopLbl = New-Object System.Windows.Forms.Label
    $appsTopLbl.Text      = "Apps UWP instalados. Selecione os que deseja REMOVER (apps essenciais do Windows nao aparecem aqui)"
    $appsTopLbl.Location  = New-Object System.Drawing.Point(8,8)
    $appsTopLbl.AutoSize  = $true
    $appsTopLbl.ForeColor = [System.Drawing.Color]::FromArgb(190,200,220)
    $tabApps.Controls.Add($appsTopLbl)

    $appsWarnLbl = New-Object System.Windows.Forms.Label
    $appsWarnLbl.Text      = "ATENCAO: remocao e permanente. Alguns podem ser reinstalados pela Microsoft Store."
    $appsWarnLbl.Location  = New-Object System.Drawing.Point(8,26)
    $appsWarnLbl.AutoSize  = $true
    $appsWarnLbl.ForeColor = [System.Drawing.Color]::Orange
    $tabApps.Controls.Add($appsWarnLbl)

    $script:appsListBox = New-Object System.Windows.Forms.CheckedListBox
    $script:appsListBox.Location     = New-Object System.Drawing.Point(8,50)
    $script:appsListBox.Size         = New-Object System.Drawing.Size(1080,530)
    $script:appsListBox.BackColor    = [System.Drawing.Color]::FromArgb(14,18,32)
    $script:appsListBox.ForeColor    = [System.Drawing.Color]::FromArgb(190,215,245)
    $script:appsListBox.Font         = New-Object System.Drawing.Font("Consolas",9)
    $script:appsListBox.CheckOnClick = $true
    $tabApps.Controls.Add($script:appsListBox)

    $script:appsStatusLbl = New-Object System.Windows.Forms.Label
    $script:appsStatusLbl.Text      = "Clique em 'Carregar Apps' para listar"
    $script:appsStatusLbl.Location  = New-Object System.Drawing.Point(8,588)
    $script:appsStatusLbl.AutoSize  = $true
    $script:appsStatusLbl.ForeColor = [System.Drawing.Color]::FromArgb(100,160,210)
    $tabApps.Controls.Add($script:appsStatusLbl)

    $btnLoadApps = New-StyledButton "Carregar Apps" 8 608 160 34 '#005a9e'
    $btnLoadApps.Add_Click({
        $script:appsListBox.Items.Clear()
        $script:appsStatusLbl.Text = "Carregando apps..."
        $btnLoadApps.Enabled = $false
        [System.Windows.Forms.Application]::DoEvents()

        # Usar Runspace com variavel compartilhada para resultado
        $sharedResult = [hashtable]::Synchronized(@{ Done = $false; Items = @() })

        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = "MTA"
        $rs.ThreadOptions  = "ReuseThread"
        $rs.Open()
        $rs.SessionStateProxy.SetVariable('sharedResult', $sharedResult)

        $ps = [System.Management.Automation.PowerShell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript({
            try {
                $apps = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue |
                    Where-Object {
                        $_.Name -notmatch 'Microsoft\.Windows\.|Microsoft\.Net\.|Microsoft\.VCLibs\.|Microsoft\.UI\.|Microsoft\.Direct\.|windows\.immersive' -and
                        $_.IsFramework -eq $false
                    } |
                    Select-Object -ExpandProperty Name |
                    Sort-Object
                $sharedResult.Items = $apps
            } catch {
                $sharedResult.Items = @()
            }
            $sharedResult.Done = $true
        })
        $ps.BeginInvoke() | Out-Null

        # Aguardar conclusao com DoEvents para UI responder
        $timeout = [datetime]::Now.AddSeconds(30)
        while (-not $sharedResult.Done -and [datetime]::Now -lt $timeout) {
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 150
        }

        # Cleanup
        try { $ps.Stop(); $ps.Dispose() } catch {}
        try { $rs.Close(); $rs.Dispose() } catch {}

        # Popular lista
        $script:appsListBox.BeginUpdate()
        foreach ($a in $sharedResult.Items) {
            $script:appsListBox.Items.Add($a) | Out-Null
        }
        $script:appsListBox.EndUpdate()
        $script:appsStatusLbl.Text = "$($sharedResult.Items.Count) apps encontrados"
        $btnLoadApps.Enabled = $true
    })
    $tabApps.Controls.Add($btnLoadApps)

    $btnSelAll = New-StyledButton "Marcar Todos" 178 608 130 34 '#2a2a40'
    $btnSelAll.Add_Click({ for($i=0;$i -lt $script:appsListBox.Items.Count;$i++){$script:appsListBox.SetItemChecked($i,$true)} })
    $tabApps.Controls.Add($btnSelAll)

    $btnDeselAll = New-StyledButton "Desmarcar" 318 608 130 34 '#2a2a40'
    $btnDeselAll.Add_Click({ for($i=0;$i -lt $script:appsListBox.Items.Count;$i++){$script:appsListBox.SetItemChecked($i,$false)} })
    $tabApps.Controls.Add($btnDeselAll)

    $btnRemoveApps = New-StyledButton "REMOVER SELECIONADOS" 800 608 280 34 '#8b0000'
    $btnRemoveApps.Add_Click({
        $sel = $script:appsListBox.CheckedItems
        if ($sel.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show("Nenhum app selecionado.","Apps","OK","Information")|Out-Null; return }
        $r   = [System.Windows.Forms.MessageBox]::Show("Remover $($sel.Count) app(s)?`nAcao permanente!","Confirmar","YesNo","Warning")
        if ($r -eq "Yes") {
            $global:tabs.SelectedIndex = 9; [System.Windows.Forms.Application]::DoEvents()
            Remove-SelectedApps -AppNames $sel
            $btnLoadApps.PerformClick()
        }
    })
    $tabApps.Controls.Add($btnRemoveApps)

    # ==============================
    # TAB 8: SERVICOS (async)
    # ==============================
    $tabSvcs = New-Object System.Windows.Forms.TabPage
    $tabSvcs.Text      = "Servicos"
    $tabSvcs.BackColor = $BG1
    $global:tabs.Controls.Add($tabSvcs)

    $svcsStatusLbl = New-Object System.Windows.Forms.Label
    $svcsStatusLbl.Text     = "Clique em 'Carregar' para listar servicos"
    $svcsStatusLbl.Location = New-Object System.Drawing.Point(8,8)
    $svcsStatusLbl.AutoSize = $true
    $svcsStatusLbl.ForeColor= [System.Drawing.Color]::FromArgb(100,160,210)
    $tabSvcs.Controls.Add($svcsStatusLbl)

    $svcsGrid = New-Object System.Windows.Forms.DataGridView
    $svcsGrid.Location  = New-Object System.Drawing.Point(8,30)
    $svcsGrid.Size      = New-Object System.Drawing.Size(1080,560)
    $svcsGrid.BackgroundColor = [System.Drawing.Color]::FromArgb(14,18,32)
    $svcsGrid.ForeColor = [System.Drawing.Color]::FromArgb(190,215,245)
    $svcsGrid.GridColor = [System.Drawing.Color]::FromArgb(35,45,75)
    $svcsGrid.ColumnHeadersDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(0,80,150)
    $svcsGrid.ColumnHeadersDefaultCellStyle.ForeColor = [System.Drawing.Color]::White
    $svcsGrid.DefaultCellStyle.BackColor    = [System.Drawing.Color]::FromArgb(14,18,32)
    $svcsGrid.DefaultCellStyle.ForeColor    = [System.Drawing.Color]::FromArgb(190,215,245)
    $svcsGrid.AlternatingRowsDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(20,24,42)
    $svcsGrid.ReadOnly           = $true
    $svcsGrid.AllowUserToAddRows = $false
    $svcsGrid.SelectionMode      = "FullRowSelect"
    $svcsGrid.AutoSizeColumnsMode= "Fill"
    $svcsGrid.RowHeadersVisible  = $false
    $svcsGrid.VirtualMode        = $false
    $tabSvcs.Controls.Add($svcsGrid)

    $btnLoadSvcs = New-StyledButton "Carregar Servicos" 8 600 180 32 '#005a9e'
    $btnLoadSvcs.Add_Click({
        $svcsStatusLbl.Text = "Carregando servicos..."
        [System.Windows.Forms.Application]::DoEvents()
        $svcsGrid.Rows.Clear(); $svcsGrid.Columns.Clear()
        $svcsGrid.Columns.Add("Nome","Nome") | Out-Null
        $svcsGrid.Columns.Add("Descricao","Descricao") | Out-Null
        $svcsGrid.Columns.Add("Status","Status") | Out-Null
        $svcsGrid.Columns.Add("Inicio","Inicializacao") | Out-Null
        $svcsGrid.SuspendLayout()
        $svcs = Get-Service | Sort-Object Status,DisplayName
        foreach ($s in $svcs) {
            $rowIdx = $svcsGrid.Rows.Add($s.Name, $s.DisplayName, $s.Status, $s.StartType)
            $c = if ($s.Status -eq "Running") { [System.Drawing.Color]::FromArgb(0,200,80) } else { [System.Drawing.Color]::FromArgb(120,120,140) }
            $svcsGrid.Rows[$rowIdx].Cells["Status"].Style.ForeColor = $c
        }
        $svcsGrid.ResumeLayout()
        $svcsStatusLbl.Text = "$($svcs.Count) servicos carregados"
    })
    $tabSvcs.Controls.Add($btnLoadSvcs)

    $btnStopSvc = New-StyledButton "Parar Selecionado" 200 600 180 32 '#6e0000'
    $btnStopSvc.Add_Click({
        if ($svcsGrid.SelectedRows.Count -gt 0) {
            $n = $svcsGrid.SelectedRows[0].Cells["Nome"].Value
            Save-ServiceBackup $n
            Stop-Service $n -Force -ErrorAction SilentlyContinue
            Write-Log "Servico parado: $n" "OK"
            $btnLoadSvcs.PerformClick()
        }
    })
    $tabSvcs.Controls.Add($btnStopSvc)

    $btnDisSvc = New-StyledButton "Desativar Selecionado" 392 600 200 32 '#5a2000'
    $btnDisSvc.Add_Click({
        if ($svcsGrid.SelectedRows.Count -gt 0) {
            $n = $svcsGrid.SelectedRows[0].Cells["Nome"].Value
            $r = [System.Windows.Forms.MessageBox]::Show("Desativar '$n'?","Confirmar","YesNo","Warning")
            if ($r -eq "Yes") {
                Save-ServiceBackup $n
                Set-Service $n -StartupType Disabled -ErrorAction SilentlyContinue
                Stop-Service $n -Force -ErrorAction SilentlyContinue
                Write-Log "Servico desativado: $n" "OK"
                $btnLoadSvcs.PerformClick()
            }
        }
    })
    $tabSvcs.Controls.Add($btnDisSvc)

    $btnRestoreSvc = New-StyledButton "Restaurar (Undo)" 605 600 180 32 '#1a3a00'
    $btnRestoreSvc.Add_Click({
        if ($svcsGrid.SelectedRows.Count -gt 0) {
            $n = $svcsGrid.SelectedRows[0].Cells["Nome"].Value
            $entry = $global:BackupStore["svc_$n"]
            if ($entry) { Invoke-Undo -entry $entry; $btnLoadSvcs.PerformClick() }
            else { [System.Windows.Forms.MessageBox]::Show("Sem backup para '$n' nesta sessao.","Undo","OK","Information")|Out-Null }
        }
    })
    $tabSvcs.Controls.Add($btnRestoreSvc)

    # ==============================
    # TAB 9: TAREFAS (async)
    # ==============================
    $tabTasks = New-Object System.Windows.Forms.TabPage
    $tabTasks.Text      = "Tarefas"
    $tabTasks.BackColor = $BG1
    $global:tabs.Controls.Add($tabTasks)

    $taskStatusLbl = New-Object System.Windows.Forms.Label
    $taskStatusLbl.Text     = "Clique em 'Carregar' para listar tarefas"
    $taskStatusLbl.Location = New-Object System.Drawing.Point(8,8)
    $taskStatusLbl.AutoSize = $true
    $taskStatusLbl.ForeColor= [System.Drawing.Color]::FromArgb(100,160,210)
    $tabTasks.Controls.Add($taskStatusLbl)

    $taskGrid = New-Object System.Windows.Forms.DataGridView
    $taskGrid.Location  = New-Object System.Drawing.Point(8,30)
    $taskGrid.Size      = New-Object System.Drawing.Size(1080,560)
    $taskGrid.BackgroundColor = [System.Drawing.Color]::FromArgb(14,18,32)
    $taskGrid.ForeColor = [System.Drawing.Color]::FromArgb(190,215,245)
    $taskGrid.GridColor = [System.Drawing.Color]::FromArgb(35,45,75)
    $taskGrid.ColumnHeadersDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(0,80,150)
    $taskGrid.ColumnHeadersDefaultCellStyle.ForeColor = [System.Drawing.Color]::White
    $taskGrid.DefaultCellStyle.BackColor    = [System.Drawing.Color]::FromArgb(14,18,32)
    $taskGrid.DefaultCellStyle.ForeColor    = [System.Drawing.Color]::FromArgb(190,215,245)
    $taskGrid.AlternatingRowsDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(20,24,42)
    $taskGrid.ReadOnly           = $true
    $taskGrid.AllowUserToAddRows = $false
    $taskGrid.SelectionMode      = "FullRowSelect"
    $taskGrid.AutoSizeColumnsMode= "Fill"
    $taskGrid.RowHeadersVisible  = $false
    $tabTasks.Controls.Add($taskGrid)

    $btnLoadTasks = New-StyledButton "Carregar Tarefas" 8 600 180 32 '#005a9e'
    $btnLoadTasks.Add_Click({
        $taskStatusLbl.Text = "Carregando tarefas..."
        [System.Windows.Forms.Application]::DoEvents()
        $taskGrid.Rows.Clear(); $taskGrid.Columns.Clear()
        $taskGrid.Columns.Add("Nome","Nome") | Out-Null
        $taskGrid.Columns.Add("Caminho","Caminho") | Out-Null
        $taskGrid.Columns.Add("Estado","Estado") | Out-Null
        $taskGrid.SuspendLayout()
        # Filtrar apenas tarefas de terceiros e Microsoft relevantes (mais rapido)
        $tasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -like "\Microsoft\*" -or $_.TaskPath -like "\*" } | Sort-Object State,TaskName | Select-Object -First 300
        foreach ($t in $tasks) {
            $rowIdx = $taskGrid.Rows.Add($t.TaskName, $t.TaskPath, $t.State)
            $c = if ($t.State -eq "Ready") { [System.Drawing.Color]::FromArgb(0,200,80) } else { [System.Drawing.Color]::FromArgb(120,120,140) }
            $taskGrid.Rows[$rowIdx].Cells["Estado"].Style.ForeColor = $c
        }
        $taskGrid.ResumeLayout()
        $taskStatusLbl.Text = "$($tasks.Count) tarefas carregadas"
    })
    $tabTasks.Controls.Add($btnLoadTasks)

    $btnDisTask = New-StyledButton "Desativar Selecionada" 200 600 220 32 '#5a2000'
    $btnDisTask.Add_Click({
        if ($taskGrid.SelectedRows.Count -gt 0) {
            $tName = $taskGrid.SelectedRows[0].Cells["Nome"].Value
            $tPath = $taskGrid.SelectedRows[0].Cells["Caminho"].Value
            try {
                Save-TaskBackup $tPath $tName
                Disable-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction Stop | Out-Null
                Write-Log "Tarefa desativada: $tName" "OK"
                $btnLoadTasks.PerformClick()
            } catch { Write-Log "Erro: $($_.Exception.Message)" "WARN" }
        }
    })
    $tabTasks.Controls.Add($btnDisTask)

    $btnEnTask = New-StyledButton "Reativar Selecionada" 432 600 200 32 '#1a3a00'
    $btnEnTask.Add_Click({
        if ($taskGrid.SelectedRows.Count -gt 0) {
            $tName = $taskGrid.SelectedRows[0].Cells["Nome"].Value
            $tPath = $taskGrid.SelectedRows[0].Cells["Caminho"].Value
            try {
                Enable-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction Stop | Out-Null
                Write-Log "Tarefa reativada: $tName" "OK"
                $btnLoadTasks.PerformClick()
            } catch { Write-Log "Erro: $($_.Exception.Message)" "WARN" }
        }
    })
    $tabTasks.Controls.Add($btnEnTask)

    # ==============================
    # TAB 10: LOG
    # ==============================
    $tabLog = New-Object System.Windows.Forms.TabPage
    $tabLog.Text      = "Log"
    $tabLog.BackColor = $BG1
    $global:tabs.Controls.Add($tabLog)

    $global:logBox = New-Object System.Windows.Forms.RichTextBox
    $global:logBox.Location   = New-Object System.Drawing.Point(5,5)
    $global:logBox.Size       = New-Object System.Drawing.Size(1090,622)
    $global:logBox.BackColor  = [System.Drawing.Color]::FromArgb(8,12,8)
    $global:logBox.ForeColor  = [System.Drawing.Color]::FromArgb(0,220,80)
    $global:logBox.Font       = New-Object System.Drawing.Font("Consolas",8.5)
    $global:logBox.ReadOnly   = $true
    $global:logBox.ScrollBars = "Vertical"
    $tabLog.Controls.Add($global:logBox)

    $btnClearLog = New-StyledButton "Limpar Log" 5 634 120 32 '#2a2a2a'
    $btnClearLog.Add_Click({ $global:logBox.Clear(); $global:logMessages.Clear() })
    $tabLog.Controls.Add($btnClearLog)

    $btnSaveLog = New-StyledButton "Salvar Log" 134 634 120 32 '#004a80'
    $btnSaveLog.Add_Click({
        $p = "$env:USERPROFILE\Desktop\WinOptimizer_Log_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
        $global:logMessages | Set-Content -Path $p -Encoding UTF8
        [System.Windows.Forms.MessageBox]::Show("Log salvo em: $p","OK","OK","Information")|Out-Null
    })
    $tabLog.Controls.Add($btnSaveLog)

    $btnOpenLog = New-StyledButton "Abrir Log Atual" 263 634 150 32 '#003a60'
    $btnOpenLog.Add_Click({
        $lp = Join-Path $global:ScriptDir "WinOptimizer_EXEC_LOG.txt"
        if (Test-Path $lp) { Start-Process notepad.exe $lp }
    })
    $tabLog.Controls.Add($btnOpenLog)

    # ---- Mensagem inicial no log (no evento Shown - garante que handle existe) ----
    $form.Add_Shown({
        # Iniciar Runspace de metricas em background (nao bloqueia UI)
        Start-MetricsRunspace
        # Iniciar timer de UI (so atualiza controles com dados ja coletados)
        $global:timer.Start()
        # Primeira atualizacao de info estatica (WMI rapido - dados de hardware)
        $si = Get-StaticInfo
        if ($si.CPUName) {
            $script:lblCPU.Text   = "$($si.CPUName)   |   Cores: $($si.CPUCores)   Threads: $($si.CPUThreads)   Temp: $($si.CPUTemp)"
            $script:lblMB.Text    = "$($si.MBMaker) $($si.MBProduct)   |   $($si.OSName) (Build $($si.OSBuild))"
            $script:lblGPU.Text   = "$($si.GPUName)   $($si.GPURAMmb) MB VRAM"
            $script:lblDisks.Text = $si.Disks
        }
        Write-Log "WinOptimizer Pro iniciado!" "OK"
        Write-Log "Computador: $env:COMPUTERNAME  |  Usuario: $env:USERNAME" "INFO"
        Write-Log "Backups serao salvos em: $(Join-Path $global:ScriptDir 'WinOptimizer_Backups\')" "INFO"
        Write-Log "Pronto. Metricas coletadas em background - UI sempre responsiva." "INFO"
    })

    # ---- Fechar ----
    $form.Add_FormClosing({
        if ($global:timer) { $global:timer.Stop(); $global:timer.Dispose() }
        Stop-MetricsRunspace
    })

    [System.Windows.Forms.Application]::Run($form)
}
# =====================================================================
# PONTO DE ENTRADA PRINCIPAL - com tratamento de erro e log
# =====================================================================
Write-BootLog "Iniciando Build-GUI..."

try {
    Build-GUI
    Write-BootLog "Build-GUI encerrado normalmente"
} catch {
    $errMsg = $_.Exception.Message
    $errLine = $_.InvocationInfo.ScriptLineNumber
    $errScript = $_.InvocationInfo.ScriptName
    Write-BootLog "ERRO CRITICO em Build-GUI (linha $errLine): $errMsg" "FATAL"
    Write-BootLog "Script: $errScript" "FATAL"
    Write-BootLog "Stack: $($_.ScriptStackTrace)" "FATAL"
    Add-Content -Path $global:ExecLogPath -Value "STACK TRACE COMPLETO:" -ErrorAction SilentlyContinue
    Add-Content -Path $global:ExecLogPath -Value ($_ | Format-List * | Out-String) -ErrorAction SilentlyContinue

    try {
        [System.Windows.Forms.MessageBox]::Show(
            "Erro critico ao iniciar a interface:`n`n$errMsg`n`nLinha: $errLine`n`nLog salvo em:`n$global:ExecLogPath",
            "WinOptimizer - Erro Fatal",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
    } catch {
        Write-Host ""
        Write-Host "ERRO FATAL: $errMsg" -ForegroundColor Red
        Write-Host "Linha: $errLine" -ForegroundColor Red
        Write-Host "Log em: $global:ExecLogPath" -ForegroundColor Yellow
        Read-Host "Pressione ENTER para fechar"
    }
}

Write-BootLog "Script PS1 finalizado em $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Content -Path $global:ExecLogPath -Value ("=" * 60) -ErrorAction SilentlyContinue