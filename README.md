# Claude Clip Paste (Windows)

**Snip a screenshot, then `Ctrl+V` it straight into Claude Code.** No saving files by hand.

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

One line in **PowerShell**:

```powershell
irm https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/claude-clip-paste-windows/main/install.ps1 | iex
```

That's it. It starts immediately and auto-starts at every login. No admin needed.

**Use it:** snip with `Win+Shift+S`, wait ~1 second, then `Ctrl+V` in Claude Code.

> If `Ctrl+V` does nothing, your Claude Code build may use **`Alt+V`** for paste — try that.

## Uninstall

```powershell
irm https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/claude-clip-paste-windows/main/uninstall.ps1 | iex
```

Stops the watcher, removes auto-start, deletes everything. Clipboard back to normal.

---

## Why the screenshot vanishes

The clipboard is not one box — it holds several formats at once:

```
   [ Clipboard ]
      |-- "image"  -> raw pixels    (Paint reads this)
      |-- "files"  -> list of paths (Claude Code reads this)
      |-- "text"   -> words
```

A `Win+Shift+S` snip fills only the **image** box. Claude Code on Windows looks
in the **files** box, finds it empty, and pastes nothing.

## How the fix works

A tiny PowerShell loop watches the clipboard. When a raw image lands with no
file attached, it:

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

Everyone wins, and normal text/file copies are never touched.

It checks the clipboard's change-counter every 400 ms, so cost is negligible.

---

## Will this work for me?

| Setup | Works? |
|---|---|
| Windows 10 / 11, normal desktop | **Yes** |
| Windows Terminal / VS Code terminal / PowerShell console | Yes |
| Mac / Linux | No (Windows-only) |
| Locked-down corporate PC that blocks scripts or Windows Script Host | No |
| Server Core / headless / SSH-only (no GUI) | No |
| Very old Claude Code where paste is `Alt+V` | Use `Alt+V` |

It is honest about its limits: it targets the **common Windows desktop user**,
not literally every machine.

---

## What gets installed

```
%LOCALAPPDATA%\ClaudeClipImageBridge\
    clip-image-bridge.ps1     the watcher loop
    start-bridge.vbs          runs it hidden (no console window)

Startup folder\ClaudeClipImageBridge.vbs   auto-start at login

%TEMP%\claude-clip-images\    saved PNGs (auto-deleted after 1 day)
```

No registry changes. No admin. No external downloads — the installer carries
the watcher inside it. Read [`clip-image-bridge.ps1`](clip-image-bridge.ps1)
before trusting it; it is ~40 lines.

## Security note

This watches your clipboard and writes screenshots to `%TEMP%`. It only ever
**adds** a file reference next to an image you copied — it never uploads,
sends, or reads anything else. All code is in this repo, plain text.

## License

MIT — see [LICENSE](LICENSE).
