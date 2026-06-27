# ============================================================================
#  Claude Clip Paste (Windows) - INSTALLER
#  https://github.com/YOUR_GITHUB_USERNAME/claude-clip-paste-windows
#
#  Lets you snip a screenshot (Win+Shift+S) and paste it straight into
#  Claude Code with Ctrl+V. It does this by watching the clipboard: when a
#  raw image lands, it saves a PNG and ALSO puts that file on the clipboard
#  (keeping the image too). Claude Code reads the file; Paint still reads the
#  image. No admin. No external downloads. Pure Windows.
#
#  Install (one line in PowerShell):
#    irm https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/claude-clip-paste-windows/main/install.ps1 | iex
# ============================================================================

$ErrorActionPreference = 'Stop'

function Say($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }

Say "Claude Clip Paste - installing..." 'Cyan'

# --- 1. Sanity checks --------------------------------------------------------
if ($env:OS -ne 'Windows_NT') {
    throw "This tool is Windows-only (it uses the Windows clipboard + WSH)."
}
try {
    Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
} catch {
    throw "This machine lacks the GUI assemblies (System.Drawing / WinForms). " +
          "Likely a Server Core or headless install - not supported."
}

# --- 2. The watcher script (embedded so a one-line install works) ------------
$bridge = @'
# Claude Clip Image Bridge  --  watches the clipboard and turns raw
# screenshots into a file-on-clipboard so Claude Code (Ctrl+V) can read them,
# while keeping the image so Paint/Slack/etc still work.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ClipSeq {
    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();
}
"@

# Single-instance guard: only one watcher may run. An abandoned lock (previous
# watcher was killed) means we are free to take over, so treat it as success.
$singleton = New-Object System.Threading.Mutex($false, 'ClaudeClipImageBridgeSingleton')
try { $owned = $singleton.WaitOne(0) }
catch [System.Threading.AbandonedMutexException] { $owned = $true }
if (-not $owned) { exit }

$imgDir = Join-Path $env:TEMP 'claude-clip-images'
New-Item -ItemType Directory -Force -Path $imgDir | Out-Null

# Prune PNGs older than a day so it never piles up
Get-ChildItem $imgDir -Filter '*.png' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } |
    Remove-Item -Force -ErrorAction SilentlyContinue

$lastSeq = [ClipSeq]::GetClipboardSequenceNumber()

while ($true) {
    Start-Sleep -Milliseconds 400
    try {
        $seq = [ClipSeq]::GetClipboardSequenceNumber()
        if ($seq -eq $lastSeq) { continue }
        $lastSeq = $seq

        # Only act on a raw image that is NOT already a file copy
        if ([System.Windows.Forms.Clipboard]::ContainsImage() -and
            -not [System.Windows.Forms.Clipboard]::ContainsFileDropList()) {

            $img = [System.Windows.Forms.Clipboard]::GetImage()
            if ($null -eq $img) { continue }

            $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss-fff')
            $path  = Join-Path $imgDir "shot-$stamp.png"
            $img.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)

            # Put BOTH the image and the file on the clipboard
            $data  = New-Object System.Windows.Forms.DataObject
            $data.SetImage($img)
            $files = New-Object System.Collections.Specialized.StringCollection
            [void]$files.Add($path)
            $data.SetFileDropList($files)
            [System.Windows.Forms.Clipboard]::SetDataObject($data, $true)

            # Swallow our own change so we do not loop
            $lastSeq = [ClipSeq]::GetClipboardSequenceNumber()
        }
    } catch {
        # Clipboard briefly locked by another app; ignore and retry
    }
}
'@

# --- 3. Lay down the files ---------------------------------------------------
$dir = Join-Path $env:LOCALAPPDATA 'ClaudeClipImageBridge'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$bridgePath = Join-Path $dir 'clip-image-bridge.ps1'
Set-Content -Path $bridgePath -Value $bridge -Encoding UTF8
Say "  wrote $bridgePath" 'DarkGray'

# Hidden launcher (.vbs) with the real path baked in at install time
$psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$vbs = @"
' Launches the clipboard image bridge hidden (no console window), STA apartment.
Set sh = CreateObject("WScript.Shell")
ps = "$bridgePath"
sh.Run "$psExe -NoProfile -ExecutionPolicy Bypass -Sta -WindowStyle Hidden -File """ & ps & """", 0, False
"@
$vbsPath = Join-Path $dir 'start-bridge.vbs'
Set-Content -Path $vbsPath -Value $vbs -Encoding ASCII
Say "  wrote $vbsPath" 'DarkGray'

# --- 4. Auto-start at login (copy launcher into the Startup folder) ----------
$startup = [Environment]::GetFolderPath('Startup')
$startupVbs = Join-Path $startup 'ClaudeClipImageBridge.vbs'
Copy-Item $vbsPath -Destination $startupVbs -Force
Say "  registered auto-start: $startupVbs" 'DarkGray'

# --- 5. Stop any old instance, then start fresh ------------------------------
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*clip-image-bridge*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

& (Join-Path $env:WINDIR 'System32\wscript.exe') $vbsPath
Start-Sleep -Milliseconds 900

$running = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*clip-image-bridge*' }

Say ""
if ($running) {
    Say "Installed and running. " 'Green'
    Say "Now: snip with Win+Shift+S, wait ~1 second, then Ctrl+V in Claude Code." 'White'
    Say "(If Ctrl+V does nothing, your Claude Code build may use Alt+V instead.)" 'DarkGray'
} else {
    Say "Files installed, but the watcher did not start." 'Yellow'
    Say "Your machine may block Windows Script Host (.vbs). Start it by hand:" 'Yellow'
    Say "  powershell -Sta -WindowStyle Hidden -File `"$bridgePath`"" 'Gray'
}
