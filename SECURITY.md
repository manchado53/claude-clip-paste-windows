# Security Policy

## What this tool does (and doesn't)

`claude-clip-paste-windows` runs a small background PowerShell loop that watches
the Windows clipboard. When it detects a **genuine screenshot** (an image with no
text/HTML/RTF and no file already attached), it:

1. saves a PNG to `%TEMP%\claude-clip-images\`, and
2. adds that file path to the clipboard while keeping the image.

It does **not**:
- send, upload, or transmit anything anywhere (no network calls except the single
  download of the watcher script during install, from this repo's pinned tag),
- touch text copies, file copies, or images that carry rich data (browser/Word/email),
- require administrator rights, or change the registry.

## Things you should know

- **Screenshots are written to disk in plaintext** under your per-user temp folder
  and auto-deleted after ~6 hours. If you snip sensitive content, a PNG of it exists
  on disk for that window. Other standard users cannot read your temp folder, but a
  local administrator, a backup/sync agent, or malware running as you could.
- **It looks malware-shaped to antivirus**: a hidden, auto-starting script that reads
  the clipboard. That's expected; only intent separates it from a clipboard stealer.
  Read the code before trusting it.
- The installer downloads the watcher from an **immutable release tag**, not a moving
  branch, so what you audit is what runs.

## Verifying before you install

The one-liner runs `install.ps1`, which downloads `clip-image-bridge.ps1`. Both are
short and in this repo. To inspect without running:

```powershell
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.1.1/install.ps1 -OutFile install.ps1
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.1.1/clip-image-bridge.ps1 -OutFile clip-image-bridge.ps1
# read them, then run install.ps1 yourself
```

## Reporting a vulnerability

Open a GitHub issue, or for anything sensitive, use GitHub's private
"Report a vulnerability" feature on this repository.
