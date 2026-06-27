# ============================================================================
#  Claude Clip Paste (Windows) - UNINSTALLER
#  Stops the watcher, removes auto-start, and deletes the installed files.
#
#  Run (one line in PowerShell):
#    irm https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/claude-clip-paste-windows/main/uninstall.ps1 | iex
# ============================================================================

$ErrorActionPreference = 'SilentlyContinue'
function Say($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }

Say "Claude Clip Paste - uninstalling..." 'Cyan'

# 1. Stop any running watcher
$procs = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*clip-image-bridge*' }
foreach ($p in $procs) {
    Stop-Process -Id $p.ProcessId -Force
    Say "  stopped watcher (PID $($p.ProcessId))" 'DarkGray'
}

# 2. Remove auto-start entry
$startupVbs = Join-Path ([Environment]::GetFolderPath('Startup')) 'ClaudeClipImageBridge.vbs'
if (Test-Path $startupVbs) { Remove-Item $startupVbs -Force; Say "  removed auto-start" 'DarkGray' }

# 3. Remove installed folder
$dir = Join-Path $env:LOCALAPPDATA 'ClaudeClipImageBridge'
if (Test-Path $dir) { Remove-Item $dir -Recurse -Force; Say "  removed $dir" 'DarkGray' }

# 4. Optional: clear saved screenshots
$imgDir = Join-Path $env:TEMP 'claude-clip-images'
if (Test-Path $imgDir) { Remove-Item $imgDir -Recurse -Force; Say "  removed saved screenshots" 'DarkGray' }

Say ""
Say "Done. Clipboard is back to normal." 'Green'
