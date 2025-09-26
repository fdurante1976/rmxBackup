# Ejemplos de Uso - rmxBackup

## Escenarios Comunes

### Backup Completo Semanal
```powershell
# Backup completo de ambos sistemas
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent
```

### Backup Solo Desktop para Testing
```powershell
# Útil cuando solo necesitas datos de escritorio
.\Backup-RCS.ps1 -TargetDrive "F:" -IncludeRCSDesktop
```

### Verificación Antes de Backup Real
```powershell
# Siempre recomendado: ver qué se va a copiar
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent -DryRun
```

### Backup Solo de Agent (Servidores)
```powershell
# Para servidores que solo ejecutan RCSAgent
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSAgent
```

## Programación con Task Scheduler

### Script de Wrapper para Tareas Automatizadas
```powershell
# Crear: backup-scheduled.ps1
param([string]$Drive = "E:")

try {
    cd "C:\Scripts\rmxBackup"
    .\Backup-RCS.ps1 -TargetDrive $Drive -IncludeRCSDesktop -IncludeRCSAgent
    Write-EventLog -LogName Application -Source "RCS Backup" -EventId 1000 -EntryType Information -Message "Backup completado exitosamente"
} 
catch {
    Write-EventLog -LogName Application -Source "RCS Backup" -EventId 9999 -EntryType Error -Message "Error en backup: $($_.Exception.Message)"
}
```

## Troubleshooting

### Error: Unidad no disponible
```powershell
# Verificar unidades disponibles
Get-WmiObject -Class Win32_LogicalDisk | Select-Object DeviceID, VolumeName, Size, FreeSpace
```

### Error: Acceso denegado
```powershell
# Ejecutar PowerShell como Administrador
# Verificar permisos en directorios RCS
```

### Backup toma mucho espacio
```powershell
# Usar DryRun para estimar tamaño
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent -DryRun

# Considerar backup por separado
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop    # Primero Desktop
.\Backup-RCS.ps1 -TargetDrive "F:" -IncludeRCSAgent      # Luego Agent en otra unidad
```