#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Script de backup para sistemas RCS (RCSDesktop y RCSAgent)
.DESCRIPTION
    Crea una copia de seguridad selectiva de directorios RCS en una unidad extraíble,
    aplicando reglas específicas de filtrado y limpieza según el tipo de contenido.
.PARAMETER TargetDrive
    Letra de la unidad de destino (ej: E:, F:, etc.)
.PARAMETER IncludeRCSDesktop
    Incluir backup de RCSDesktop
.PARAMETER IncludeRCSAgent
    Incluir backup de RCSAgent
.EXAMPLE
    .\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent
#>

param(
    [Parameter(Mandatory=$true)]
    [ValidatePattern("^[A-Z]:$")]
    [string]$TargetDrive,
    
    [switch]$IncludeRCSDesktop,
    [switch]$IncludeRCSAgent,
    [switch]$DryRun
)

# Configuración global
$ErrorActionPreference = "Stop"
$VerbosePreference = "Continue"

# Obtener fecha actual y mes anterior
$CurrentDate = Get-Date
$CurrentYear = $CurrentDate.Year
$CurrentMonth = $CurrentDate.Month.ToString("00")
$BackupTimestamp = $CurrentDate.ToString("yyyyMMdd_HHmmss")

# Crear directorio de destino principal
$BackupRoot = Join-Path $TargetDrive "RCS_Backup_$BackupTimestamp"

function Write-BackupLog {
    param([string]$Message, [string]$Type = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$Timestamp] [$Type] $Message" -ForegroundColor $(
        switch($Type) {
            "ERROR" { "Red" }
            "WARNING" { "Yellow" }
            "SUCCESS" { "Green" }
            default { "White" }
        }
    )
}

function Test-PathExists {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        Write-BackupLog "Directorio no encontrado: $Path" "WARNING"
        return $false
    }
    return $true
}

function Copy-WithExclusions {
    param(
        [string]$Source,
        [string]$Destination,
        [string[]]$ExcludeDirectories = @(),
        [string[]]$ExcludeFiles = @()
    )
    
    if (-not (Test-PathExists $Source)) { return }
    
    Write-BackupLog "Copiando: $Source -> $Destination"
    
    if ($DryRun) {
        Write-BackupLog "DRY RUN: Se copiaría $Source" "INFO"
        return
    }
    
    try {
        $RobocopyArgs = @($Source, $Destination, "/E", "/COPY:DAT", "/R:3", "/W:10")
        
        if ($ExcludeDirectories.Count -gt 0) {
            $RobocopyArgs += "/XD"
            $RobocopyArgs += $ExcludeDirectories
        }
        
        if ($ExcludeFiles.Count -gt 0) {
            $RobocopyArgs += "/XF"
            $RobocopyArgs += $ExcludeFiles
        }
        
        $Result = & robocopy @RobocopyArgs
        $ExitCode = $LASTEXITCODE
        
        if ($ExitCode -le 3) {
            Write-BackupLog "Copia exitosa: $Source" "SUCCESS"
        } else {
            Write-BackupLog "Error en copia: $Source (Exit Code: $ExitCode)" "ERROR"
        }
    }
    catch {
        Write-BackupLog "Error copiando $Source : $($_.Exception.Message)" "ERROR"
    }
}

function Copy-LastMonthOnly {
    param(
        [string]$Source,
        [string]$Destination,
        [switch]$CreateEmptyStructure = $false
    )
    
    $LastMonthPath = Join-Path $Source "$CurrentYear\$CurrentMonth"
    $DestinationWithStructure = Join-Path $Destination "$CurrentYear\$CurrentMonth"
    
    if (Test-PathExists $LastMonthPath) {
        # Crear estructura de destino manteniendo YYYY\MM
        Copy-WithExclusions $LastMonthPath $DestinationWithStructure
    } else {
        Write-BackupLog "No se encontró el directorio del mes actual: $LastMonthPath" "WARNING"
        
        # Si se requiere crear estructura vacía (para linkProcess)
        if ($CreateEmptyStructure) {
            Write-BackupLog "Creando estructura de directorios vacía: $DestinationWithStructure" "INFO"
            if (-not $DryRun) {
                New-Item -Path $DestinationWithStructure -ItemType Directory -Force | Out-Null
            }
        }
        
        # Intentar encontrar el último mes disponible
        $YearPath = Join-Path $Source $CurrentYear
        if (Test-Path $YearPath) {
            $LatestMonth = Get-ChildItem $YearPath | Where-Object { $_.PSIsContainer } | 
                         Sort-Object Name | Select-Object -Last 1
            if ($LatestMonth) {
                $LatestMonthPath = $LatestMonth.FullName
                # Extraer año y mes del path encontrado
                $YearFromPath = Split-Path (Split-Path $LatestMonthPath -Parent) -Leaf
                $MonthFromPath = Split-Path $LatestMonthPath -Leaf
                $DestinationWithStructure = Join-Path $Destination "$YearFromPath\$MonthFromPath"
                Write-BackupLog "Usando último mes disponible: $LatestMonthPath -> $DestinationWithStructure" "INFO"
                Copy-WithExclusions $LatestMonthPath $DestinationWithStructure
            }
        } elseif ($CreateEmptyStructure) {
            # Si no existe ni el año, crear estructura vacía completa
            Write-BackupLog "No existe directorio de año $CurrentYear, creando estructura vacía" "WARNING"
            # La estructura ya se creó arriba
        }
    }
}

function Copy-Latest10Files {
    param(
        [string]$Source,
        [string]$Destination
    )
    
    if (-not (Test-PathExists $Source)) { return }
    
    Write-BackupLog "Copiando últimos 10 archivos de: $Source"
    
    if ($DryRun) {
        Write-BackupLog "DRY RUN: Se copiarían los últimos 10 archivos de $Source" "INFO"
        return
    }
    
    try {
        New-Item -Path $Destination -ItemType Directory -Force | Out-Null
        
        $LatestFiles = Get-ChildItem $Source -File | 
                      Sort-Object LastWriteTime -Descending | 
                      Select-Object -First 10
        
        foreach ($File in $LatestFiles) {
            Copy-Item $File.FullName -Destination $Destination -Force
        }
        
        Write-BackupLog "Copiados $($LatestFiles.Count) archivos más recientes" "SUCCESS"
    }
    catch {
        Write-BackupLog "Error copiando archivos recientes: $($_.Exception.Message)" "ERROR"
    }
}

function Copy-EmptyDirectories {
    param(
        [string[]]$Directories,
        [string]$DestinationRoot
    )
    
    foreach ($Dir in $Directories) {
        if (Test-PathExists $Dir) {
            $RelativePath = $Dir.Replace("C:\", "")
            $DestPath = Join-Path $DestinationRoot $RelativePath
            
            Write-BackupLog "Creando directorio vacío: $DestPath"
            
            if (-not $DryRun) {
                New-Item -Path $DestPath -ItemType Directory -Force | Out-Null
            }
        }
    }
}

function Copy-WithArchiveFilter {
    param(
        [string]$Source,
        [string]$Destination,
        [string]$ArchiveFolderName = "ARCHIVE"
    )
    
    if (-not (Test-PathExists $Source)) { return }
    
    Write-BackupLog "Procesando con filtro de archivo: $Source"
    
    $DestinationDir = Split-Path $Destination -Parent
    if (-not $DryRun) {
        New-Item -Path $DestinationDir -ItemType Directory -Force | Out-Null
    }
    
    # Copiar solo la carpeta ARCHIVE (o DONE) con archivos del último mes
    $ArchivePath = Join-Path $Source $ArchiveFolderName
    if (Test-Path $ArchivePath) {
        $ArchiveDestination = Join-Path $Destination $ArchiveFolderName
        
        if (-not $DryRun) {
            New-Item -Path $ArchiveDestination -ItemType Directory -Force | Out-Null
            
            # Obtener archivos del último mes
            $LastMonthFiles = Get-ChildItem $ArchivePath -File | 
                             Where-Object { $_.LastWriteTime -ge $CurrentDate.AddMonths(-1) }
            
            foreach ($File in $LastMonthFiles) {
                Copy-Item $File.FullName -Destination $ArchiveDestination -Force
            }
            
            Write-BackupLog "Copiados $($LastMonthFiles.Count) archivos del último mes desde $ArchivePath" "SUCCESS"
        } else {
            Write-BackupLog "DRY RUN: Se procesarían archivos del último mes en $ArchivePath" "INFO"
        }
    }
}

# Función principal de backup para RCSDesktop
function Backup-RCSDesktop {
    Write-BackupLog "=== Iniciando backup de RCSDesktop ===" "INFO"
    
    $SourceRoot = "C:\RCSDesktop"
    $DestRoot = Join-Path $BackupRoot "RCSDesktop"
    
    if (-not (Test-PathExists $SourceRoot)) {
        Write-BackupLog "RCSDesktop no encontrado en $SourceRoot" "ERROR"
        return
    }
    
    # 1. autoUpdate\version - excluir todo excepto ToInstall
    $AutoUpdateDest = Join-Path $DestRoot "autoUpdate\version\ToInstall"
    $ToInstallPath = Join-Path $SourceRoot "autoUpdate\version\ToInstall"
    if (Test-Path $ToInstallPath) {
        Copy-WithExclusions $ToInstallPath $AutoUpdateDest
    }
    
    # 2. logs - solo último mes
    $LogsDest = Join-Path $DestRoot "logs"
    Copy-LastMonthOnly (Join-Path $SourceRoot "logs") $LogsDest
    
    # 3. AppData\linkProcess - solo último mes (crear estructura si no existe)
    $LinkProcessDest = Join-Path $DestRoot "AppData\linkProcess"
    Copy-LastMonthOnly (Join-Path $SourceRoot "AppData\linkProcess") $LinkProcessDest -CreateEmptyStructure
    
    # 4. Directorios vacíos
    $EmptyDirs = @(
        "C:\RCSDesktop\AppData\linkProcess_forced",
        "C:\RCSDesktop\AppData\linkProcess_forcedID", 
        "C:\RCSDesktop\AppData\linkProcessID"
    )
    Copy-EmptyDirectories $EmptyDirs $DestRoot
    
    # 5. archiveOffData - últimos 10 archivos
    $ArchiveOffDataDest = Join-Path $DestRoot "AppData\archiveOffData"
    Copy-Latest10Files (Join-Path $SourceRoot "AppData\archiveOffData") $ArchiveOffDataDest
    
    # 6. Resto de directorios - copia completa
    $StandardDirs = Get-ChildItem $SourceRoot -Directory | 
                   Where-Object { $_.Name -notin @("autoUpdate", "logs", "AppData") }
    
    foreach ($Dir in $StandardDirs) {
        $Dest = Join-Path $DestRoot $Dir.Name
        Copy-WithExclusions $Dir.FullName $Dest
    }
    
    # AppData - directorios restantes
    $AppDataPath = Join-Path $SourceRoot "AppData"
    if (Test-Path $AppDataPath) {
        $AppDataDirs = Get-ChildItem $AppDataPath -Directory | 
                      Where-Object { $_.Name -notin @("linkProcess", "linkProcess_forced", "linkProcess_forcedID", "linkProcessID", "archiveOffData") }
        
        foreach ($Dir in $AppDataDirs) {
            $Dest = Join-Path $DestRoot "AppData\$($Dir.Name)"
            Copy-WithExclusions $Dir.FullName $Dest
        }
    }
    
    Write-BackupLog "=== Backup de RCSDesktop completado ===" "SUCCESS"
}

# Función principal de backup para RCSAgent
function Backup-RCSAgent {
    Write-BackupLog "=== Iniciando backup de RCSAgent ===" "INFO"
    
    $SourceRoot = "C:\RCSAgent"
    $DestRoot = Join-Path $BackupRoot "RCSAgent"
    
    if (-not (Test-PathExists $SourceRoot)) {
        Write-BackupLog "RCSAgent no encontrado en $SourceRoot" "ERROR"
        return
    }
    
    # 1. autoUpdate\version - excluir todo excepto ToInstall
    $ToInstallPath = Join-Path $SourceRoot "autoUpdate\version\ToInstall"
    if (Test-Path $ToInstallPath) {
        $AutoUpdateDest = Join-Path $DestRoot "autoUpdate\version\ToInstall"
        Copy-WithExclusions $ToInstallPath $AutoUpdateDest
    }
    
    # 2. logs - solo último mes
    $LogsDest = Join-Path $DestRoot "logs"
    Copy-LastMonthOnly (Join-Path $SourceRoot "logs") $LogsDest
    
    # 3-12. Directorios dispo con filtro ARCHIVE
    $DispoConfigs = @(
        "Telegram30", "Telegram50", "Telegram60", "processNotification",
        "productionCancellation", "productionDN", "physicalInventory",
        "consumptions", "batchProtocol", "uom"
    )
    
    foreach ($Config in $DispoConfigs) {
        $SourcePath = Join-Path $SourceRoot "AppData\dispo\$Config"
        $DestPath = Join-Path $DestRoot "AppData\dispo\$Config"
        Copy-WithArchiveFilter $SourcePath $DestPath "ARCHIVE"
    }
    
    # 13-15. Directorios con filtro DONE
    $DoneConfigs = @("Receptions", "StockInbound", "StockManagement")
    
    foreach ($Config in $DoneConfigs) {
        $SourcePath = Join-Path $SourceRoot $Config
        $DestPath = Join-Path $DestRoot $Config
        Copy-WithArchiveFilter $SourcePath $DestPath "DONE"
    }
    
    # Resto de directorios - copia completa
    $ExcludedDirs = @("autoUpdate", "logs", "AppData", "Receptions", "StockInbound", "StockManagement")
    $StandardDirs = Get-ChildItem $SourceRoot -Directory | 
                   Where-Object { $_.Name -notin $ExcludedDirs }
    
    foreach ($Dir in $StandardDirs) {
        $Dest = Join-Path $DestRoot $Dir.Name
        Copy-WithExclusions $Dir.FullName $Dest
    }
    
    # AppData - directorios restantes (excluyendo dispo)
    $AppDataPath = Join-Path $SourceRoot "AppData"
    if (Test-Path $AppDataPath) {
        $AppDataDirs = Get-ChildItem $AppDataPath -Directory | 
                      Where-Object { $_.Name -ne "dispo" }
        
        foreach ($Dir in $AppDataDirs) {
            $Dest = Join-Path $DestRoot "AppData\$($Dir.Name)"
            Copy-WithExclusions $Dir.FullName $Dest
        }
    }
    
    Write-BackupLog "=== Backup de RCSAgent completado ===" "SUCCESS"
}

# Función principal
function Main {
    Write-BackupLog "=== INICIANDO BACKUP RCS ===" "INFO"
    Write-BackupLog "Destino: $BackupRoot" "INFO"
    Write-BackupLog "Modo DryRun: $DryRun" "INFO"
    
    # Verificar unidad de destino
    if (-not (Test-Path $TargetDrive)) {
        Write-BackupLog "La unidad de destino $TargetDrive no está disponible" "ERROR"
        exit 1
    }
    
    # Crear directorio de backup principal
    if (-not $DryRun) {
        try {
            New-Item -Path $BackupRoot -ItemType Directory -Force | Out-Null
            Write-BackupLog "Directorio de backup creado: $BackupRoot" "SUCCESS"
        }
        catch {
            Write-BackupLog "Error creando directorio de backup: $($_.Exception.Message)" "ERROR"
            exit 1
        }
    }
    
    # Ejecutar backups según parámetros
    if ($IncludeRCSDesktop) {
        Backup-RCSDesktop
    }
    
    if ($IncludeRCSAgent) {
        Backup-RCSAgent
    }
    
    if (-not $IncludeRCSDesktop -and -not $IncludeRCSAgent) {
        Write-BackupLog "Debe especificar al menos -IncludeRCSDesktop o -IncludeRCSAgent" "ERROR"
        exit 1
    }
    
    Write-BackupLog "=== BACKUP COMPLETADO ===" "SUCCESS"
    Write-BackupLog "Backup guardado en: $BackupRoot" "INFO"
}

# Ejecutar script principal
Main