# Claude Clip Image Bridge  (readable standalone copy)
#
# The installer embeds this same script. This file is here so you can read it
# before trusting it. It watches the clipboard; when a raw screenshot lands
# (image, but no file), it saves a PNG and puts BOTH the image AND the file
# path on the clipboard. Claude Code's Ctrl+V reads the file; Paint and other
# apps still read the image. Nothing else on the clipboard is touched.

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
