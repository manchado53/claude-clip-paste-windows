# ============================================================================
#  Claude Clip Paste (Windows) - UNINSTALLER  v1.2.0
#  Stops the watcher, removes auto-start, and deletes the installed files.
#
#  Run (one line in PowerShell):
#    irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/uninstall.ps1 | iex
# ============================================================================

function Say($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }
Say "Claude Clip Paste - uninstalling..." 'Cyan'

$left = @()

# 1. Stop any running watcher (match the script file, never this process)
$procs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*clip-image-bridge.ps1*' })
foreach ($p in $procs) {
    try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop; Say "  stopped watcher (PID $($p.ProcessId))" 'DarkGray' }
    catch { $left += "process $($p.ProcessId)" }
}

# 2. Remove auto-start entry
$startupVbs = Join-Path ([Environment]::GetFolderPath('Startup')) 'ClaudeClipImageBridge.vbs'
if (Test-Path $startupVbs) {
    Remove-Item $startupVbs -Force -ErrorAction SilentlyContinue
    if (Test-Path $startupVbs) { $left += $startupVbs } else { Say "  removed auto-start" 'DarkGray' }
}

# 3. Remove installed folder
$dir = Join-Path $env:LOCALAPPDATA 'ClaudeClipImageBridge'
if (Test-Path $dir) {
    Start-Sleep -Milliseconds 300   # let the killed process release file handles
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path $dir) { $left += $dir } else { Say "  removed $dir" 'DarkGray' }
}

# 4. Remove saved screenshots + log
$imgDir = Join-Path $env:TEMP 'claude-clip-images'
if (Test-Path $imgDir) {
    Remove-Item $imgDir -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path $imgDir) { $left += $imgDir } else { Say "  removed saved screenshots + log" 'DarkGray' }
}

Say ""
if ($left.Count -eq 0) {
    Say "Done. Clipboard is back to normal." 'Green'
} else {
    Say "Mostly done, but these could not be removed (close apps using them and retry):" 'Yellow'
    $left | ForEach-Object { Say "  $_" 'Yellow' }
}
