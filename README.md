# ArrowVortex Autosave

Autosave for [ArrowVortex](https://github.com/uvcat7/ArrowVortex), the StepMania `.sm`/`.ssc` chart editor.

> **Unofficial add-on.** This project is not part of ArrowVortex and is not affiliated with or endorsed by its author or maintainers. It doesn't include or redistribute ArrowVortex: you need your own copy. "ArrowVortex" and "StepMania" are used only to say what this works with.

ArrowVortex has no autosave, so a crash can wipe out a whole charting session. This adds autosave without rebuilding ArrowVortex. A small PowerShell launcher starts your normal `ArrowVortex.exe` and presses **Ctrl+S** for you when the chart has had unsaved changes for a while.

It works with the 2017-02-25 release and newer builds. It runs on Windows only.

## Install

1. Copy `ArrowVortex-Autosave.ps1` and `Install-Shortcut.ps1` into your ArrowVortex folder, next to `ArrowVortex.exe`.
2. Run the installer once:

   ```powershell
   powershell -NoProfile -File .\Install-Shortcut.ps1
   ```

   This creates an **ArrowVortex (Autosave)** shortcut on your Desktop and in the ArrowVortex folder.

3. Start ArrowVortex from that shortcut from now on. Autosave is on whenever you start it this way. You can also drag a chart or audio file onto the shortcut to open it.

If you'd rather keep the scripts somewhere else, point the installer at the exe:

```powershell
powershell -NoProfile -File .\Install-Shortcut.ps1 -ExePath "D:\Games\ArrowVortex\ArrowVortex.exe"
```

## How it works

ArrowVortex adds a `*` to its window title when there are unsaved changes. Once the `*` has been there for **2 minutes**, the launcher presses Ctrl+S, but only at a safe moment:

- ArrowVortex is the window in front, so the keypress can never land in another app.
- You haven't touched the keyboard or mouse for **3 seconds**.
- No mouse button or modifier key is held down, so it never saves in the middle of a drag.

After pressing Ctrl+S, the launcher checks that the `*` went away:

- **Saved:** the save is logged to `ArrowVortex-Autosave.log`, which sits next to the script.
- **Nothing happened** (for example, a text box had focus): it tries again 15 seconds later.
- **A Save As dialog opened:** it cancels the dialog and waits until you save that chart yourself once.

The launcher exits on its own when ArrowVortex closes.

### Your original file is kept

The first time ArrowVortex saves after you open a chart, it renames the original file to `<chart>.sm.old` (or `.ssc.old`). Your version from before the session is always kept, even after autosave overwrites the chart.

### New charts

A chart started from an audio file is saved next to that audio file, as `<audio name>.sm`, without a dialog. ArrowVortex does this itself, so new charts are autosaved too.

## Options

Add these to the end of the shortcut's **Target** field, or pass them when running the script directly:

| Option | Default | Meaning |
|---|---|---|
| `-IntervalSeconds 60` | `120` | How long changes can stay unsaved before an autosave (minimum 10). |
| `-IdleSeconds 5` | `3` | How long you must be idle before it presses Ctrl+S. |
| `-ExePath "...\ArrowVortex.exe"` | the exe next to the script | Which ArrowVortex to start. |
| `"path\to\chart.sm"` | none | A chart or audio file to open on start. |

If ArrowVortex is already running, the launcher attaches to it instead of starting a second copy.

## Built-in autosave (C++ patch)

`cpp-patch/arrowvortex-autosave.patch` adds autosave inside ArrowVortex itself. It's meant for the current source at [uvcat7/ArrowVortex](https://github.com/uvcat7/ArrowVortex) (made against commit `5b63ff7`). Unlike the launcher, it never overwrites your chart:

- Every 2 minutes after an edit, it writes a recovery copy to an `autosave/` folder inside the song folder. StepMania ignores that folder.
- It leaves the real file, the undo history and the `*` unsaved mark alone.
- It writes to a temporary file first, so a crash mid-write can't destroy the previous autosave.
- It waits until you finish a drag or stop typing in a text box.
- When you open a chart that has a newer autosave, it shows a notice.
- You can change `autosave` and `autosaveIntervalSeconds` in `settings.txt`.

**The patch has not been compiled or tested yet.** To try it:

```powershell
git clone https://github.com/uvcat7/ArrowVortex.git
cd ArrowVortex
git apply path\to\arrowvortex-autosave.patch
```

Then build it as described in that repo's `BUILDING.md`. On Windows 11 with **Smart App Control** turned on, self-compiled programs are blocked: the build fails while it builds ffmpeg's helper tools, and the finished exe would be blocked too. That's why the launcher exists.

## Credits

ArrowVortex was created by Bram "Fietsemaker" van de Wetering and is maintained as open source by volunteer developers at [uvcat7/ArrowVortex](https://github.com/uvcat7/ArrowVortex). Its full credits are in that repository's `CREDITS` file. The C++ patch modifies their code: everything in it except the added autosave lines is theirs.

## License

Copyright (C) 2026 Watemelon Industries

This repository is licensed under the **GNU General Public License v3.0 or later** (GPL-3.0-or-later), the same license as ArrowVortex. The full text is in [`LICENSE`](LICENSE).

- **Launcher scripts** (`ArrowVortex-Autosave.ps1`, `Install-Shortcut.ps1`): original work in this repo, licensed GPL-3.0-or-later.
- **C++ patch** (`cpp-patch/`): a modification of ArrowVortex, so it falls under ArrowVortex's GPL-3.0-or-later. The patch file starts with a notice saying what was changed, when, and from which upstream version.
- **ArrowVortex itself** is not included here. Its source and license are at [uvcat7/ArrowVortex](https://github.com/uvcat7/ArrowVortex).

If you share a build of ArrowVortex with the patch applied, the GPL requires you to make the complete source of that build available under the same license. That's easiest by sharing it as a fork of the upstream repo.

This software comes with no warranty, as stated in the GPL. Keep your own backups of charts you care about.
