# rmxBackup - Copilot Instructions

## Project Overview
**rmxBackup** is a specialized backup utility for RCS (Remote Control System) environments. It creates selective backups of `RCSDesktop` and `RCSAgent` directories with intelligent filtering rules that preserve only essential data while excluding temporary files and maintaining only recent logs/archives.

## Architecture & Core Concepts

### Backup Strategy
- **Selective copying**: Different rules per directory type (logs, archives, temp files)
- **Time-based filtering**: Keeps only last month of logs/archives by default
- **Space optimization**: Excludes update files, keeps only latest archives
- **Robocopy integration**: Uses Windows Robocopy for reliable file operations

### Key Components
- `Backup-RCS.ps1`: Main PowerShell script with all backup logic
- **RCSDesktop backup**: Handles desktop application data with linkProcess filtering
- **RCSAgent backup**: Handles agent data with extensive dispo/* directory filtering

## Development Setup

### Prerequisites
```powershell
# Requires PowerShell 5.1+ and Robocopy (included in Windows)
# No additional dependencies needed
```

### Getting Started
```powershell
git clone https://github.com/fdurante1976/rmxBackup.git
cd rmxBackup

# Test run (no actual copying)
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent -DryRun

# Actual backup
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -IncludeRCSAgent
```

## Key Patterns & Conventions

### Directory Filtering Rules
1. **Logs**: Only current month from `\logs\YYYY\MM\` structure
2. **Archives**: Last month of files from `ARCHIVE/` and `DONE/` folders
3. **Updates**: Exclude all except `ToInstall/` folders
4. **Process dirs**: Copy structure only (empty directories)
5. **Recent files**: Keep only latest 10 files for `archiveOffData`

### Function Naming
- `Backup-[ComponentName]`: Main backup functions for each RCS component
- `Copy-[FilterType]`: Specialized copy functions (WithExclusions, LastMonthOnly, etc.)
- `Test-PathExists`: Validation functions

### Error Handling
- Use `Write-BackupLog` for consistent logging with timestamps and color coding
- Graceful handling of missing directories (warnings, not errors)
- Robocopy exit codes interpretation (0-3 = success, >3 = error)

## Common Tasks

### Adding New Backup Rules
```powershell
# Template for new filtered copy operations
function Copy-NewFilterType {
    param([string]$Source, [string]$Destination)
    # Add validation, filtering logic, and robocopy call
}
```

### Extending for New RCS Components
1. Add new `Backup-[Component]` function following existing pattern
2. Add component parameter to main script
3. Update exclusion lists and filtering rules as needed

### Testing Changes
```powershell
# Always use -DryRun first to validate logic
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSDesktop -DryRun

# Test individual components
.\Backup-RCS.ps1 -TargetDrive "E:" -IncludeRCSAgent
```

## Integration Points

### Robocopy Parameters
- `/E`: Copy subdirectories including empty ones
- `/COPY:DAT`: Copy Data, Attributes, Timestamps
- `/R:3 /W:10`: Retry 3 times, wait 10 seconds between retries
- `/XD` and `/XF`: Exclude directories and files

### Time-based Logic
- `$CurrentDate.AddMonths(-1)`: Last month calculation
- `YYYY\MM` path structure for log organization
- `LastWriteTime` for file age determination

---

*When extending this tool, maintain the existing pattern of selective copying with clear filtering rules. Always test with -DryRun first.*