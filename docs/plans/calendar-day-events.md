# Plan: calendar day events

Status: planned, not started. Written 2026-11-20.

Goal: selecting a day in the island's calendar (`CalendarView.qml`) shows a
list of that day's events underneath the grid, instead of the grid being
purely decorative.

## What we have today

`modules/user/closs/island/CalendarView.qml` is a month grid only: it reads
`Time.now` for "today" and has no event source, no day selection state, and
no list area. `cellMouse` (the `MouseArea` on each day cell) is hovered but
never wired to a click handler.

There is no calendar backend anywhere in this config yet — no `khal`,
`vdirsyncer`, `gcalcli`, or local `.ics` file. This has to be picked before
anything else here is buildable.

## Open question: event source

- **Local `.ics` files** (e.g. synced by `vdirsyncer` from Google/Fastmail/
  iCloud CalDAV into `~/.calendars/`), read with `khal` as a CLI backend
  (`khal list <date> <date> -a <calendar> -f '{start-time}|{title}'` or
  similar machine-parsable format). Works offline, no extra daemon beyond
  a periodic `vdirsyncer sync` timer.
- **`gcalcli`** direct to Google Calendar. Simpler setup, no local cache,
  needs network for every query, OAuth token management.
- Recommendation: `vdirsyncer` + `khal`, since it mirrors the read-only
  pattern already used for other services (shell out to a CLI, parse
  stdout) and keeps the shell itself free of any calendar-specific auth
  logic.

## Shape of the change

1. **Backend module** (new `modules/user/calendar.nix`): installs
   `vdirsyncer` + `khal`, a `systemd.user.timers` sync job, and the
   `vdirsyncer`/`khal` config files (account details go through
   `sops-nix`, not plain Nix, since they'll hold CalDAV credentials).
2. **`services/Calendar.qml`** (new): a singleton that shells out to
   `khal list` for a given date range (like `Brightness`/`Armoury` already
   do with `Process` + `StdioCollector`), caches a `{ "yyyy-MM-dd": [...] }`
   map, and exposes `eventsFor(date): var[]`. Re-run the query when the
   visible month changes (`CalendarView.offset`) rather than on every
   click.
3. **`CalendarView.qml` changes**:
   - Add `property date selected: Time.now` and wire `cellMouse.onClicked`
     to set it.
   - Give the selected cell its own highlight ring (distinct from the
     `today` fill, so "today" and "selected" can both be visually true at
     once).
   - Grow `implicitHeight` and add an event list below the grid (reuse
     `ListRow`/`Card` from `components/`), bound to
     `Calendar.eventsFor(root.selected)`.
   - Empty state: "Nothing scheduled" (same tone as `ControlView`'s "All
     caught up").
4. **Resting-pill indicator (optional, later)**: a small dot/glyph on the
   rest view when there's an event starting soon, same slot mechanism the
   pomodoro timer and media pill use (see `RestView.qml`'s `glyphs` array).

## Files this will touch

- `modules/user/calendar.nix` (new): vdirsyncer/khal packages, sync timer,
  sops-managed account config
- `modules/user/closs/services/Calendar.qml` (new)
- `modules/user/closs/island/CalendarView.qml`: selection state, event list
- `users/chaka/home.nix`: import the new module
