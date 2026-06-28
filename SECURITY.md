# Security Policy

## What this tool does (and doesn't)

`claude-clip-paste-windows` runs a small background PowerShell loop that watches
the Windows clipboard. When you copy an **image** (a screenshot, a website image,
most app images), it:

1. saves a PNG to `%TEMP%\claude-clip-images\`, and
2. adds that file path to the clipboard **while preserving everything else that
   was already on it** (the image, and any text/HTML/RTF).

It does **not**:
- send, upload, or transmit anything anywhere (no network calls except the single
  download of the watcher script during install, from this repo's pinned tag),
- touch text-only copies or file copies,
- convert "live" Office/OLE objects (Excel/Word/PowerPoint embedded or linked
  objects) — it detects and **skips** those, leaving them untouched,
- require administrator rights, or change the registry.

It is **SAFE by design**: if it cannot reproduce every existing clipboard format
exactly, or the clipboard changes while it works, it aborts and writes nothing.

## Things you should know

- **Every copied image is written to disk in plaintext** under your per-user temp
  folder and auto-deleted after ~1 hour (also capped by file count and total size).
  This is a broader surface than just screenshots: if you copy any sensitive image,
  a PNG of it exists on disk for that window. Other standard users cannot read your
  temp folder, but a local administrator, a backup/sync agent, or malware running as
  you could.
- **It looks malware-shaped to antivirus**: a hidden, auto-starting script that reads
  the clipboard and saves images. That's expected; only intent separates it from a
  clipboard stealer. Read the code before trusting it.
- The installer downloads the watcher from an **immutable release tag**, not a moving
  branch, so what you audit is what runs.
- If you want the older, narrower behavior (convert **only** deliberate `Win+Shift+S`
  snips, never web/app images), install the pinned `v1.1.1` tag instead.

## Verifying before you install

The one-liner runs `install.ps1`, which downloads `clip-image-bridge.ps1`. Both are
short and in this repo. To inspect without running:

```powershell
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/install.ps1 -OutFile install.ps1
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/clip-image-bridge.ps1 -OutFile clip-image-bridge.ps1
# read them, then run install.ps1 yourself
```

## Reporting a vulnerability

Open a GitHub issue, or for anything sensitive, use GitHub's private
"Report a vulnerability" feature on this repository.
