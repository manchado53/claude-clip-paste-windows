# Claude Clip Paste (Windows)

**v1.2.0** · Copy an image — a screenshot **or an image from a website** — and `Ctrl+V` it straight into Claude Code.

On Windows, pasting a copied image into Claude Code does nothing — the picture
silently vanishes. This is a known, still-open problem
([anthropics/claude-code#26679](https://github.com/anthropics/claude-code/issues/26679),
[#22068](https://github.com/anthropics/claude-code/issues/22068)). This tiny tool fixes it.

```
Before:  copy image  ->  Ctrl+V  ->  nothing happens   :(
After:   copy image  ->  Ctrl+V  ->  image pasted       :)
```

---

## Install

One line in **PowerShell** (pinned to an immutable release tag):

```powershell
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/install.ps1 | iex
```

It starts immediately and auto-starts at every login. No admin needed.

**Use it:** copy any image (`Win+Shift+S` snip, or "Copy image" on a website),
wait ~1 second, then `Ctrl+V` in Claude Code.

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
irm https://raw.githubusercontent.com/manchado53/claude-clip-paste-windows/v1.2.0/uninstall.ps1 | iex
```

Stops the watcher, removes auto-start, deletes the files, screenshots, and log.

---

## Why the image vanishes

The clipboard holds several formats at once:

```
   [ Clipboard ]
      |-- "image"  -> raw pixels    (Paint reads this)
      |-- "files"  -> list of paths (Claude Code reads this)
      |-- "text"   -> words
```

A copied image fills the **image** box (and maybe text/HTML). Claude Code on
Windows looks in the **files** box, finds it empty, and pastes nothing.

## How the fix works

A tiny PowerShell loop watches the clipboard. When you copy an image, it:

```
1. saves the pixels to a PNG on disk
2. adds that file path to the "files" box
3. keeps everything that was already on the clipboard (image, text, HTML, ...)
```

So the clipboard ends up with the file Claude Code needs **plus** everything it
had before:

```
   [ Clipboard ]
      |-- "image" -> pixels     OK  Paint still works
      |-- "files" -> shot.png   OK  Claude Code works
      |-- "text"/"HTML" (if any) -> kept, so rich paste elsewhere still works
```

It checks the clipboard's change-counter every 300 ms, so cost is negligible.

### What it converts — and what it leaves alone

```
Win+Shift+S snip ............ converted (file added, image kept)         ✅
Image copied from a website
  (image + HTML/text) ....... converted; HTML/text PRESERVED so paste
                              into email/Word stays formatted            ✅
Most app images ............. converted                                  ✅
Live Office/OLE objects
  (Excel/Word/PowerPoint
   embedded/linked objects) . LEFT ALONE — these can't be reproduced
                              safely, so snip them instead               ⏭
Copied text / copied file ... untouched                                  ⏭
```

It is **SAFE by design**: if it cannot reproduce every existing clipboard format
exactly, or the clipboard changes mid-rebuild, it aborts and writes nothing —
your copy is left exactly as it was.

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
not literally every machine. (Some exotic image formats it can't read are left
alone — so "any image" means "any image Windows can hand it as a bitmap.")

## Troubleshooting

- **Nothing pastes:** check it's running (`bridge.log` above). Wait ~1s after copying. Try `Alt+V`.
- **A website image didn't convert:** check `bridge.log`; if it logged `abort: ...`
  it left your copy untouched on purpose. Snipping it always works.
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

%TEMP%\claude-clip-images\    saved images + bridge.log (PNGs auto-deleted after ~1 hour)
```

No registry changes. No admin. Only one small download (the watcher script).

## Security note

This watches your clipboard and, **for every image you copy**, writes a PNG to
`%TEMP%\claude-clip-images\`. Be aware: if you copy something sensitive (a
screenshot of a password, a private document), a plaintext PNG of it sits in your
per-user temp folder for up to ~1 hour before auto-deletion (capped in count and
size). Nothing is ever uploaded or sent anywhere — all code is in this repo, in
plain text. See [SECURITY.md](SECURITY.md).

## License

MIT — see [LICENSE](LICENSE).
