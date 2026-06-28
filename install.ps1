# ============================================================================
#  Claude Clip Paste (Windows) - INSTALLER  v1.2.0
#  https://github.com/manchado53/claude-clip-paste-windows
#
#  Downloads the watcher (clip-image-bridge.ps1 - the SAME file you can read in
#  the repo), installs it under %LOCALAPPDATA%, starts it hidden, and registers
#  it to auto-start at login. No admin. No registry. Reads only the clipboard.
#
#  v1.2.0: converts ANY copied image (snips, website images, most app images),
#  not just snips. It saves a PNG of each to %TEMP% for ~1h, and skips live
#  Office/OLE objects. See README / SECURITY.md.
#
#  Install (one line in PowerShell):
#    irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/install.ps1 | iex
# ============================================================================

$ErrorActionPreference = 'Stop'
$Ref = 'v1.2.0'   # pinned ref the watcher is fetched from (immutable tag)

function Say($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }

Say "Claude Clip Paste $Ref - installing..." 'Cyan'

# --- 1. Sanity checks --------------------------------------------------------
if ($env:OS -ne 'Windows_NT') { throw "Windows-only (uses the Windows clipboard + WSH)." }
try {
    Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
} catch {
    throw "Missing GUI assemblies (System.Drawing / WinForms) - likely Server Core / headless. Not supported."
}

# --- 2. Download the watcher (single source of truth, pinned to $Ref) --------
$dir = Join-Path $env:LOCALAPPDATA 'ClaudeClipImageBridge'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$bridgePath = Join-Path $dir 'clip-image-bridge.ps1'
$bridgeUrl  = "https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/$Ref/clip-image-bridge.ps1"

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $bridgeUrl -OutFile $bridgePath -UseBasicParsing
} catch {
    throw "Could not download the watcher from $bridgeUrl`n$($_.Exception.Message)"
}
Say "  downloaded watcher -> $bridgePath" 'DarkGray'

# --- 3. Hidden launcher (.vbs), real path baked in, Unicode-safe -------------
$psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$vbs = @"
' Launches the clipboard image bridge hidden (no console window), STA apartment.
Set sh = CreateObject("WScript.Shell")
ps = "$bridgePath"
sh.Run "$psExe -NoProfile -ExecutionPolicy Bypass -Sta -WindowStyle Hidden -File """ & ps & """", 0, False
"@
$vbsPath = Join-Path $dir 'start-bridge.vbs'
# Unicode (UTF-16) so non-English usernames in the path survive (ASCII mangles them)
Set-Content -Path $vbsPath -Value $vbs -Encoding Unicode
Say "  wrote launcher -> $vbsPath" 'DarkGray'

# --- 4. Auto-start at login --------------------------------------------------
$startupVbs = Join-Path ([Environment]::GetFolderPath('Startup')) 'ClaudeClipImageBridge.vbs'
Copy-Item $vbsPath -Destination $startupVbs -Force
Say "  registered auto-start" 'DarkGray'

# --- 5. Stop any old instance and WAIT for it to actually exit ---------------
function Get-Watchers {
    @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*clip-image-bridge.ps1*' })
}
$old = Get-Watchers
$old | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
$oldIds = $old.ProcessId
for ($i = 0; $i -lt 15 -and (Get-Watchers | Where-Object { $_.ProcessId -in $oldIds }); $i++) {
    Start-Sleep -Milliseconds 200
}

# --- 6. Start fresh and verify the NEW process is alive ----------------------
& (Join-Path $env:WINDIR 'System32\wscript.exe') $vbsPath
Start-Sleep -Milliseconds 1000
$now = Get-Watchers | Where-Object { $_.ProcessId -notin $oldIds }

Say ""
if ($now) {
    Say "Installed and running ($Ref)." 'Green'
    Say "Now: copy any image (snip with Win+Shift+S, or copy from a website), wait" 'White'
    Say "~1 second, then Ctrl+V in Claude Code." 'White'
    Say "Note: this version saves a PNG of each copied image to %TEMP% for ~1h." 'DarkGray'
    Say "(If Ctrl+V does nothing, your Claude Code build may use Alt+V instead.)" 'DarkGray'
    Say "Check status later: Get-Content `"$env:TEMP\claude-clip-images\bridge.log`" -Tail 5" 'DarkGray'
} else {
    Say "Files installed, but the watcher did not start." 'Yellow'
    Say "Windows Script Host (.vbs) may be blocked. Start it by hand:" 'Yellow'
    Say "  powershell -Sta -WindowStyle Hidden -File `"$bridgePath`"" 'Gray'
}
