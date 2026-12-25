# mTAPES user guide

Version 1.3.1 · macOS 15 or later, Apple Silicon · DESKTOP MAC TOOLKIT

## Install

1. Download `mTAPES-<version>-macOS-arm64.zip` from the [Releases page](https://github.com/starbudweiser/mTAPES/releases/latest).
2. Unzip it, drag `mTAPES.app` to Applications and open it. Its icon appears in the menu bar.
3. Grant Screen Recording (System Settings, Privacy & Security, Screen Recording).

The setup assistant (**Setup assistant…** in the menu) offers three choices:

- **Simple**: you record, mTAPES does the rest.
- **Advanced · AI**: an AI records for you. This choice turns AI control on.
- **Both**: you start in Simple mode, with AI control off.

Switch mode at the top of the main window.

![Main window in Advanced mode](img/advanced-en.png)

## Record

Choose what to film:

- **The whole screen**: the main display.
- **A window**: filmed even if another window covers it.
- **A zone**: draw a rectangle at least 32 points on each side (Esc cancels). The zone is forgotten when you quit the app.

Turn on **Mac sound** and **Microphone** if needed (source and input level). Advanced mode has **Wide colour (Display P3)**; leave it off for the web and GIFs.

Start and stop with the button, the menu or ⌥⌘R. The take stops by itself, and is kept, if the Mac sleeps, the screen locks or its resolution changes. Quitting during a take finishes it properly. With less than 2 GB free, no take starts.

## Get a film

| Button | Result |
|---|---|
| README GIF | `readme.gif`, about 960 px, aimed at 9.5 MB, no sound |
| Release MP4 1080p | `release_1080p.mp4`, 1920 × 1080 |
| Short MP4 9:16 | `short_9x16.mp4`, 1080 × 1920 |
| Simple capture | `capture.mp4`, original size, no zoom, speed-up or frame |

Takes are `.tape` packages in `~/Movies/mTAPES`; exports go to their `exports` folder. The raw take is never modified.

With the **Simple capture** switch on before recording, stopping gives you a single MP4 file in `~/Movies/mTAPES`.

The GIF is lighter when `ffmpeg` is installed (Homebrew). Without it the file is heavier and its size is not guaranteed.

The automatic edit keeps the camera wide and moves closer only when text would be too small. It plays waits longer than 3 seconds four times faster, smooths the pointer, frames the picture and uses the labels announced by an AI as captions.

## Edit (Advanced mode)

**Takes library…**: filter (by hand or AI), search, details, exports, **Show in Finder**, **Move to Trash**.

![Takes library with demo data](img/library-en.png)

Below the details, **Edit**:

- **Preview** of the edited film.
- **Zooms**: start, end, scale (1.1 to 3), centre x and y (0 to 1).
- **Speed-ups**: factor from 0.25 to 16.
- **Cuts**: parts removed.
- **Blur masks**: draw the rectangle on the picture and it tightens around the text. **Solid mask** for a password or token.
- **Captions**: up to 80 characters.
- **Pointer** and **Sound** (sound is kept at normal speed only).
- **Recompute automatically** redoes zooms, speed-ups and captions, including the ones you made by hand. Cuts, masks, sound settings and your chosen pointer are kept.

The **Pointer…** menu sets the pointer of your next films: shape, colour, size, click effect, halo, shadow.

## Record with an AI

1. In Advanced mode, tick **Allow AI control** in the menu (the icon shows “IA”).
2. In **AI control…**, click **Connect** (Claude Code, Claude Desktop, Cursor, Codex, Gemini CLI). Your configuration is backed up. By hand: `claude mcp add mtapes -- "/Applications/mTAPES.app/Contents/MacOS/mtapes-cli" mcp`.
3. Restart the client. On its first request, allow its name in the menu. Nothing is recorded before that.

Clients without a command line can use the local HTTP server (`http://127.0.0.1:47321/mcp`, token required). The 11 `tapes_*` tools list targets, record, announce actions, edit, check and export; see [PROMPTING.md](../PROMPTING.md).

The AI can ask for pictures of the take in order to edit it: they go to its service. Before recording, take off the screen anything it must not see, because a mask applies to the film and not to pictures of the raw take.

## Updates

A daily check on GitHub, signature verification, installation outside any take or export. Settings in **Check for Updates…**.

## Troubleshooting and limits

- **Permission needed**: tick mTAPES in the settings, then **Check again**.
- **No more frames**: restore the minimised window, or stop the take; what was filmed is kept.
- A click shorter than about 8 ms can be missed.
- A window that grows after the start is cropped to its initial size.
- No HDR video: an HDR screen is filmed in SDR.

MIT License, © 2026 Starbudweiser. Provided as is, without warranty.
