# ============================================================================
#  Claude Clip Image Bridge  --  v1.1.0
#
#  This is the ACTUAL script the installer downloads and runs. Read it before
#  trusting the tool.
#
#  What it does: watches the clipboard. When a GENUINE screenshot lands (an
#  image with no text/HTML/RTF and no file already attached -- i.e. a fresh
#  Win+Shift+S snip), it saves a PNG and puts BOTH the image AND that file
#  path on the clipboard. Claude Code's Ctrl+V then reads the file, while
#  Paint and other apps still read the image.
#
#  It deliberately IGNORES images that arrive with rich data (copied from a
#  browser, Word, Excel, email...), so it never clobbers rich-paste elsewhere.
#
#  -RunOnce : do a single check+convert and exit (used for testing).
# ============================================================================
param([switch]$RunOnce)

$Version        = '1.1.0'
$PollMs         = 300                  # clipboard poll interval
$RetentionHours = 6                    # how long saved PNGs live
$MutexName      = 'ClaudeClipImageBridgeSingleton'
$ImgDir         = Join-Path $env:TEMP 'claude-clip-images'
$LogFile        = Join-Path $ImgDir 'bridge.log'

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

New-Item -ItemType Directory -Force -Path $ImgDir | Out-Null

function Write-Log($msg) {
    try {
        if ((Test-Path $LogFile) -and ((Get-Item $LogFile).Length -gt 256KB)) {
            $tail = Get-Content $LogFile -Tail 400
            Set-Content -Path $LogFile -Value $tail -Encoding UTF8
        }
        "$(Get-Date -Format s)  $msg" | Add-Content -LiteralPath $LogFile -Encoding UTF8
    } catch { }
}

function Remove-OldShots {
    Get-ChildItem $ImgDir -Filter '*.png' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddHours(-$RetentionHours) } |
        Remove-Item -Force -ErrorAction SilentlyContinue
}

# True only for a real screenshot: an image is present, but none of the rich
# formats that real apps attach, and it is not already a copied file.
function Test-IsScreenshot {
    $cb = [System.Windows.Forms.Clipboard]
    if (-not $cb::ContainsImage())        { return $false }
    if ($cb::ContainsFileDropList())      { return $false }
    if ($cb::ContainsText())              { return $false }
    $d = $cb::GetDataObject()
    foreach ($fmt in @('HTML Format', 'Rich Text Format', 'System.String', 'UnicodeText', 'Text')) {
        if ($d.GetDataPresent($fmt)) { return $false }
    }
    return $true
}

# Returns $true if it converted a screenshot, $false if there was nothing to do.
# Throws if the clipboard was briefly locked (caller retries).
function Convert-Screenshot {
    if (-not (Test-IsScreenshot)) { return $false }
    $img = [System.Windows.Forms.Clipboard]::GetImage()
    if ($null -eq $img) { return $false }
    try {
        $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss-fff')
        $path  = Join-Path $ImgDir "shot-$stamp.png"
        $img.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)

        $data  = New-Object System.Windows.Forms.DataObject
        $data.SetImage($img)
        $files = New-Object System.Collections.Specialized.StringCollection
        [void]$files.Add($path)
        $data.SetFileDropList($files)
        [System.Windows.Forms.Clipboard]::SetDataObject($data, $true)

        Write-Log "converted -> $path"
        return $true
    } finally {
        $img.Dispose()
    }
}

# --- one-shot mode (for tests) ----------------------------------------------
if ($RunOnce) {
    $did = Convert-Screenshot
    Write-Output "Converted: $did"
    return
}

# --- single-instance guard --------------------------------------------------
$singleton = New-Object System.Threading.Mutex($false, $MutexName)
try { $owned = $singleton.WaitOne(0) }
catch [System.Threading.AbandonedMutexException] { $owned = $true }
if (-not $owned) { return }   # another watcher already runs

Write-Log "watcher started (v$Version, poll ${PollMs}ms, retain ${RetentionHours}h)"
Remove-OldShots

$lastSeq   = [ClipSeq]::GetClipboardSequenceNumber()
$failSeq   = 0
$failCount = 0
$tick      = 0

while ($true) {
    Start-Sleep -Milliseconds $PollMs
    $tick++
    if (($tick % 600) -eq 0) { Remove-OldShots }   # prune ~every few minutes

    try {
        $seq = [ClipSeq]::GetClipboardSequenceNumber()
        if ($seq -eq $lastSeq) { continue }

        if (Convert-Screenshot) {
            # we just rewrote the clipboard; swallow our own change
            $lastSeq = [ClipSeq]::GetClipboardSequenceNumber()
        } else {
            $lastSeq = $seq   # nothing to convert; mark this state seen
        }
    } catch {
        Write-Log "ERR $($_.Exception.GetType().Name): $($_.Exception.Message)"
        # Clipboard was likely locked by another app. Do NOT advance $lastSeq,
        # so we retry the same clipboard next tick -- unless it keeps failing.
        if ($seq -eq $failSeq) { $failCount++ } else { $failSeq = $seq; $failCount = 1 }
        if ($failCount -ge 3) { $lastSeq = $seq; Write-Log "gave up on seq $seq" }
    }
}
