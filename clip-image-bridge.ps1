# ============================================================================
#  Claude Clip Image Bridge  --  v1.2.0
#
#  This is the ACTUAL script the installer downloads and runs. Read it before
#  trusting the tool.
#
#  What it does: watches the clipboard. When you copy an IMAGE (a Win+Shift+S
#  snip, an image from a website, or most app images), it saves a PNG and puts
#  a file reference on the clipboard ALONGSIDE everything that was already
#  there. Claude Code's Ctrl+V then reads the file; Paint, email, Word, etc.
#  still read the original image / formatting -- nothing is taken away.
#
#  It is careful in two ways:
#   - It SKIPS "live" Office/OLE objects (Excel/Word/PowerPoint embedded or
#     linked objects). Those can't be reproduced faithfully, so it leaves them
#     untouched. Snip those instead.
#   - SAFE policy: if it cannot reproduce every existing clipboard format
#     exactly, or the clipboard changes mid-rebuild, it aborts and writes
#     NOTHING -- your copy is left exactly as it was.
#
#  -RunOnce : do a single check+convert and exit (used for testing).
# ============================================================================
param([switch]$RunOnce)

$Version        = '1.2.0'
$PollMs         = 300                  # clipboard poll interval (ms)
$RetentionHours = 1                    # how long saved PNGs live
$MaxFiles       = 100                  # hard cap: keep at most this many PNGs
$MaxBytes       = 200MB                # hard cap: total size of saved PNGs
$DebounceSec    = 5                    # ignore a re-asserted identical image within this window
$MutexName      = 'ClaudeClipImageBridgeSingleton'
$ImgDir         = Join-Path $env:TEMP 'claude-clip-images'
$LogFile        = Join-Path $ImgDir 'bridge.log'

# "Live object" formats: if any are present we leave the clipboard alone.
# (NB: 'Ole Private Data' is deliberately NOT here -- Windows attaches it to
#  ordinary image clipboards too, so it is not a reliable live-object signal.)
$OleFormats = @('Embed Source', 'Link Source', 'Object Descriptor',
                'Link Source Descriptor')
# Image formats SetImage() provides; skip re-copying these in the format loop.
$BitmapFormats = @('Bitmap', 'System.Drawing.Bitmap', 'DeviceIndependentBitmap', 'Format17')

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

$script:LastSig   = $null   # signature of the last image we converted (debounce)
$script:LastSigAt = $null

function Write-Log($msg) {
    try {
        if ((Test-Path $LogFile) -and ((Get-Item $LogFile).Length -gt 256KB)) {
            $tail = Get-Content $LogFile -Tail 400
            Set-Content -Path $LogFile -Value $tail -Encoding UTF8
        }
        "$(Get-Date -Format s)  $msg" | Add-Content -LiteralPath $LogFile -Encoding UTF8
    } catch { }
}

# Prune by age, then enforce hard caps (newest kept, oldest deleted first).
function Remove-OldShots {
    $cut = (Get-Date).AddHours(-$RetentionHours)
    Get-ChildItem $ImgDir -Filter '*.png' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $cut } |
        Remove-Item -Force -ErrorAction SilentlyContinue

    $files = @(Get-ChildItem $ImgDir -Filter '*.png' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending)
    $kept = 0; $bytes = 0
    foreach ($f in $files) {
        $kept++; $bytes += $f.Length
        if ($kept -gt $MaxFiles -or $bytes -gt $MaxBytes) {
            Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue
        }
    }
}

# Convert when: an image is present, it is NOT already a file, and no live-OLE
# object is present.
function Test-IsConvertible {
    $cb = [System.Windows.Forms.Clipboard]
    if (-not $cb::ContainsImage())   { return $false }
    if ($cb::ContainsFileDropList()) { return $false }   # already a file / our own output
    $d = $cb::GetDataObject()
    foreach ($fmt in $OleFormats) { if ($d.GetDataPresent($fmt, $false)) { return $false } }
    return $true
}

# Returns $true if it converted, $false if there was nothing to do / it aborted.
# Throws only if the clipboard was briefly locked (caller retries).
function Convert-ClipboardImage {
    if (-not (Test-IsConvertible)) { return $false }
    $startSeq = [ClipSeq]::GetClipboardSequenceNumber()
    $img = [System.Windows.Forms.Clipboard]::GetImage()
    if ($null -eq $img) { Write-Log "skip: image unreadable"; return $false }   # never touch clipboard
    try {
        # Encode the PNG once (reused for the debounce signature and the file).
        $ms = New-Object System.IO.MemoryStream
        $img.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = $ms.ToArray(); $ms.Dispose()

        # Debounce: skip an identical image re-asserted within the window
        # (stops a fight-loop with apps that republish the clipboard each tick).
        $md5 = [System.Security.Cryptography.MD5]::Create()
        $sig = "$($bytes.Length):" + [BitConverter]::ToString($md5.ComputeHash($bytes))
        $md5.Dispose()
        if ($script:LastSig -eq $sig -and $script:LastSigAt -and
            (((Get-Date) - $script:LastSigAt).TotalSeconds -lt $DebounceSec)) {
            return $false
        }

        # Rebuild: the image (reliably, via SetImage) + every other existing
        # format copied faithfully. SAFE: abort on any format we can't reproduce.
        $src = [System.Windows.Forms.Clipboard]::GetDataObject()
        $new = New-Object System.Windows.Forms.DataObject
        $new.SetImage($img)
        foreach ($fmt in $src.GetFormats($false)) {
            if ($BitmapFormats -contains $fmt) { continue }   # already set via SetImage
            $val = $src.GetData($fmt, $false)
            if ($null -eq $val) { Write-Log "abort: cannot reproduce format '$fmt'"; return $false }   # SAFE: leave untouched
            $new.SetData($fmt, $val)
        }

        # Now safe to write the file (no orphan on an earlier abort).
        $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss-fff')
        $path  = Join-Path $ImgDir "shot-$stamp.png"
        [System.IO.File]::WriteAllBytes($path, $bytes)
        $files = New-Object System.Collections.Specialized.StringCollection
        [void]$files.Add($path)
        $new.SetFileDropList($files)

        # Atomic guard: if a newer copy arrived while we worked, don't clobber it.
        if ([ClipSeq]::GetClipboardSequenceNumber() -ne $startSeq) {
            Write-Log "abort: clipboard changed mid-rebuild"
            Remove-Item $path -Force -ErrorAction SilentlyContinue
            return $false
        }

        [System.Windows.Forms.Clipboard]::SetDataObject($new, $true)
        $script:LastSig = $sig; $script:LastSigAt = Get-Date
        Write-Log "converted -> $path"
        return $true
    } finally {
        $img.Dispose()
    }
}

# --- one-shot mode (for tests) ----------------------------------------------
if ($RunOnce) {
    $did = Convert-ClipboardImage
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

        if (Convert-ClipboardImage) {
            # we just rewrote the clipboard; swallow our own change
            $lastSeq = [ClipSeq]::GetClipboardSequenceNumber()
        } else {
            $lastSeq = $seq   # nothing to convert / aborted; mark this state seen
        }
        $failCount = 0
    } catch {
        Write-Log "ERR $($_.Exception.GetType().Name): $($_.Exception.Message)"
        # Clipboard was likely locked by another app. Do NOT advance $lastSeq,
        # so we retry the same clipboard next tick -- unless it keeps failing.
        if ($seq -eq $failSeq) { $failCount++ } else { $failSeq = $seq; $failCount = 1 }
        if ($failCount -ge 3) { $lastSeq = $seq; Write-Log "gave up on seq $seq" }
    }
}
