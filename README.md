# rmxBackup

Script de backup especializado para sistemas RCS (Remote Control System) que crea copias de seguridad selectivas e inteligentes.

## Características

- ✅ **Backup selectivo** de RCSDesktop y RCSAgent
- ✅ **Filtrado inteligente** por tipos de archivo y fechas
- ✅ **Optimización de espacio** - solo datos esenciales
- ✅ **Logs organizados** - solo último mes de logs
- ✅ **Archivos recientes** - mantiene solo las últimas versiones
- ✅ **Modo DryRun** para pruebas seguras

## Uso Rápido

```powershell
# Backup completo en unidad E:
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent

# Solo RCSDesktop con preview
.\Backup-RCS.ps1 -TargetDrive "F:" -IncludeRCSDesktop -DryRun

# Solo RCSAgent
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSAgent
```

## Reglas de Filtrado

### RCSDesktop
- **autoUpdate**: Solo carpeta `ToInstall`
- **logs**: Último mes únicamente (`YYYY\MM`)
- **linkProcess**: Último mes disponible
- **archiveOffData**: Últimos 10 archivos
- **Directorios proceso**: Solo estructura (vacíos)

### RCSAgent  
- **autoUpdate**: Solo carpeta `ToInstall`
- **logs**: Último mes únicamente
- **dispo/***: Solo archivos del último mes en carpetas `ARCHIVE`
- **Receptions/StockInbound/StockManagement**: Solo último mes en carpetas `DONE`

## Parámetros

- `-TargetDrive`: Unidad de destino (ej: "E:", "F:")
- `-IncludeRCSDesktop`: Incluir backup de RCSDesktop
- `-IncludeRCSAgent`: Incluir backup de RCSAgent  
- `-DryRun`: Modo prueba (no copia archivos)

## Estructura de Salida

```
E:\RCS_Backup_20250926_143022\
├── RCSDesktop\
│   ├── autoUpdate\version\ToInstall\
│   ├── logs\2025\09\
│   ├── AppData\linkProcess\2025\09\
│   └── ...
└── RCSAgent\
    ├── autoUpdate\version\ToInstall\
    ├── logs\2025\09\
    ├── AppData\dispo\Telegram30\ARCHIVE\
    └── ...
```

## Requisitos

- Windows PowerShell 5.1+
- Robocopy (incluido en Windows)
- Permisos de lectura en directorios RCS
- Espacio disponible en unidad de destino