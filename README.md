# Claude Clip Paste (Windows)

**v1.1.0** · Snip a screenshot, then `Ctrl+V` it straight into Claude Code. No saving files by hand.

On Windows, pasting a fresh `Win+Shift+S` screenshot into Claude Code does nothing —
the picture silently vanishes. This is a known, still-open problem
([anthropics/claude-code#26679](https://github.com/anthropics/claude-code/issues/26679),
[#22068](https://github.com/anthropics/claude-code/issues/22068)). This tiny tool fixes it.

```
Before:  Win+Shift+S  ->  Ctrl+V  ->  nothing happens   :(
After:   Win+Shift+S  ->  Ctrl+V  ->  image pasted       :)
```

---

## Install

One line in **PowerShell** (pinned to an immutable release tag):

```powershell
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.1.0/install.ps1 | iex
```

It starts immediately and auto-starts at every login. No admin needed.

**Use it:** snip with `Win+Shift+S`, wait ~1 second, then `Ctrl+V` in Claude Code.

> If `Ctrl+V` does nothing, your Claude Code build may use **`Alt+V`** for paste — try that.

### Want to read before you run? (recommended)

The one-liner runs [`install.ps1`](install.ps1), which downloads [`clip-image-bridge.ps1`](clip-image-bridge.ps1)
— **the exact file that runs in the background.** Read both first; they are short and have no network calls beyond that one download.

## Is it running?

```powershell
Get-Content "$env:TEMP\claude-clip-images\bridge.log" -Tail 5
```

You'll see a `watcher started ...` line and a `converted -> ...` line each time it acts.

## Update

Re-run the install line with a newer tag. It stops the old watcher, replaces the
files, and starts the new one. Safe to run repeatedly.

## Uninstall

```powershell
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.1.0/uninstall.ps1 | iex
```

Stops the watcher, removes auto-start, deletes the files, screenshots, and log.

---

## Why the screenshot vanishes

The clipboard holds several formats at once:

```
   [ Clipboard ]
      |-- "image"  -> raw pixels    (Paint reads this)
      |-- "files"  -> list of paths (Claude Code reads this)
      |-- "text"   -> words
```

A `Win+Shift+S` snip fills only the **image** box. Claude Code on Windows looks
in the **files** box, finds it empty, and pastes nothing.

## How the fix works

A tiny PowerShell loop watches the clipboard. When it sees a **genuine
screenshot** — an image with no text/HTML/RTF and no file already attached — it:

```
1. saves the pixels to a PNG on disk
2. puts that file path in the "files" box
3. keeps the original image in the "image" box
```

So the clipboard ends up with **both**:

```
   [ Clipboard ]
      |-- "image"  -> pixels     OK  Paint still works
      |-- "files"  -> shot.png   OK  Claude Code works
```

It checks the clipboard's change-counter every 300 ms, so cost is negligible.

### What it touches — and what it leaves alone

```
Win+Shift+S snip ........... converted (file added, image kept)   ✅
Image copied from a browser
  / Word / email (has text
  or HTML attached) ........ LEFT ALONE — rich paste stays intact  ✅
Copied text ................ untouched
Copied file ................ untouched
```

That last point matters: earlier versions rewrote the clipboard on **every**
image copy and could strip the HTML/rich data. v1.1.0 only acts on true snips.

---

## Will this work for me?

| Setup | Works? |
|---|---|
| Windows 10 / 11, normal desktop | **Yes** |
| Windows Terminal / VS Code terminal / PowerShell console | Yes |
| You launch the installer with PowerShell 7 (`pwsh`) | Yes — the watcher itself always runs under Windows PowerShell (STA) |
| Mac / Linux | No (Windows-only) |
| Locked-down corporate PC that blocks scripts or Windows Script Host | No |
| Server Core / headless / SSH-only (no GUI) | No |
| Very old Claude Code where paste is `Alt+V` | Use `Alt+V` |

It is honest about its limits: it targets the **common Windows desktop user**,
not literally every machine.

## Troubleshooting

- **Nothing pastes:** check it's running (`bridge.log` above). Wait ~1s after snipping. Try `Alt+V`.
- **Antivirus / Defender blocked it:** a hidden auto-start script that watches the
  clipboard looks malware-shaped, so AV may quarantine the `.vbs`. Allow it, or run
  the watcher manually for the session:
  `powershell -Sta -WindowStyle Hidden -File "$env:LOCALAPPDATA\ClaudeClipImageBridge\clip-image-bridge.ps1"`
- **Found a bug?** [Open an issue](https://github.com/manchado53/claude-clip-paste-windows/issues).

---

## What gets installed

```
%LOCALAPPDATA%\ClaudeClipImageBridge\
    clip-image-bridge.ps1     the watcher (downloaded from the pinned tag)
    start-bridge.vbs          runs it hidden (no console window)

Startup folder\ClaudeClipImageBridge.vbs   auto-start at login

%TEMP%\claude-clip-images\    saved screenshots + bridge.log (PNGs auto-deleted after ~6 hours)
```

No registry changes. No admin. Only one small download (the watcher script).

## Security note

This watches your clipboard and, **for screenshots only**, writes a PNG to
`%TEMP%\claude-clip-images\`. Be aware: if you snip something sensitive (a
password, a private document), a plaintext PNG of it sits in your per-user temp
folder for up to ~6 hours before auto-deletion. Nothing is ever uploaded or sent
anywhere — all code is in this repo, in plain text. See [SECURITY.md](SECURITY.md).

## License

MIT — see [LICENSE](LICENSE).
