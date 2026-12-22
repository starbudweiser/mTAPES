# AI auto-edit — prompting guide

mTAPES does not need its own AI: the assistant you already use (Claude, Codex, Gemini, Cursor…) edits the take through MCP, at no extra cost.

## Fastest: one sentence

> Record a demo of my app doing X with mTAPES, then edit it for a README GIF.

The assistant records (`tapes_start`, `tapes_mark` after each action, `tapes_stop`), then edits (`tapes_summary` → `tapes_apply_plan` → `tapes_preview`) and exports (`tapes_export`).
In clients that support MCP prompts, pick **edit_demo** to load the full editing guide.

## What the assistant sees

`tapes_summary` returns the duration, every mark (time, kind, position 0–1 across the filmed image, label, `outside: true` if off the picture) and the current plan.
`frames` (1–6) or `frame_times` adds small screenshots so it can look at the screen.

## What it decides — `tapes_apply_plan`

| Section | Fields | Limits |
|---|---|---|
| `zooms` | `from_s`, `to_s`, `x`, `y`, `scale` | scale 1.1–1.8, held ≥ 4 s of film, at most 7 camera moves per minute and 60 % of the film (extra ones are dropped and reported) |
| `speeds` | `from_s`, `to_s`, `factor` | factor 0.25–16, ≥ 0.5 s, no overlap |
| `captions` | `from_s`, `to_s`, `text` | ≤ 80 characters, ≥ 0.5 s |
| `cuts` | `from_s`, `to_s` | ≥ 0.2 s; at least 1 s of film is kept; `[]` restores everything |
| `blurs` | `text` (the string to hide, found on screen and masked precisely) or `x`, `y`, `width`, `height` (0–1), optional `opaque` (solid block, for passwords and tokens), `from_s`, `to_s` | without times, the whole take; applied to every export, simple capture included |
| `cursor` | `show`, `style` (arrow, modern, hand, pen, dot, ring, crosshair, pixel), `color` (#RRGGBB), `click` (none, ring, pulse, double, spark), `halo`, `shadow`, `size_percent` | size 50–300; leave it out to keep the user's own pointer |

Times are seconds of the raw take. Omitted sections keep the current plan. Everything is validated and clamped; the reply lists `warnings` and the final `film_duration_s`. The raw take is never modified.

## Checking the edit: `tapes_preview`

It renders the finished film as one contact sheet (4–16 pictures, or at the `times` you give, in film seconds). Each picture carries its film time and its raw-take time, so the assistant can fix what it sees and look again before exporting.

Blur masks hide data in the exports only. The raw take still contains it, and so do the screenshots of `tapes_summary`.

## Rules of thumb (also in the `edit_demo` prompt)

- Show what the demo is about in the first 3 seconds, and hold the final result for 2 s.
- Cut fumbles and empty waits, and blur any email, token or name on screen.
- Stay wide by default. One close-up per phase, not per click: 1.25–1.6, 5–15 s, only when the text is too small to read.
- Speed up any stretch with no action for more than 2 s (×3–8), keeping 0.5–1 s at normal speed around actions.
- Captions: 6 words at most, from your own mark labels, 1.5–2.5 s each.
- Length: README GIF 15–45 s, release 30–90 s, short under 45 s.

## Prompts that work

- "Edit it tighter: under 30 s, speed up everything that isn't an action."
- "Zoom closer on the buttons and add a caption for each step."
- "Make a vertical short for social media."
- "Show me frames at 5 s and 12 s, then fix the zoom that misses the button."

## Sound

If `tapes_start` was called with `audio` (system, mic or both), `tapes_summary` lists the tracks (`audio`). Sound is kept in the film at normal speed only: a sped-up stretch is muted. So never speed up a part where someone speaks, and keep zooms and captions in step with the voice. GIF exports have no sound.
