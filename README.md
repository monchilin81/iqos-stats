# My TEREAs: stats for your IQOS ILUMA

**English** · [Español](README.es.md)

Plug your IQOS ILUMA into your computer with its USB-C cable and find out how much you really smoke. The device keeps a history of every TEREA inside it: when it started, how many puffs you took and the exact second of each one. This page reads that history and shows it to you.

**👉 Try it here:** https://monchilin81.github.io/iqos-stats/ (Chrome or Edge on a computer)

## What you get

- TEREAs per day, week and month, with a date filter.
- **Money spent**: in total, per month and per year, plus what you'd spend in a year at your current pace. You enter the price of a box.
- **Your habits**:
  - what time of day you smoke and which weekdays the most
  - when your first and last TEREA of the day usually are
  - how often you chain them back to back
  - puffs per TEREA and how often you take a puff
- A calendar of the last year, day by day.
- **Wrapped**: your year in TEREAs as story-style screens, with equivalents ("that's X coffees…") and an image to share.
- Several IQOS devices together: connect them one after another and they add up.
- Download your data as CSV.
- English or Spanish: it follows your browser's language, and the ES/EN button switches it.

## Privacy and safety

- **Everything happens in your browser.** There is no server: your data is only stored on your computer (localStorage).
- **Read-only.** The page only sends read queries. The code blocks any write command, so it can't change settings, lock the device or touch the firmware.

## How to use it

1. Open the page in **Chrome or Edge** on a computer. Safari and Firefox don't support WebHID.
2. Plug in the IQOS with the USB-C cable.
3. Click **Connect IQOS** and pick it from the list.
4. Wait while it reads the history. About 7,000 sessions take roughly 15 minutes the first time. After that it only reads the new ones.

## Models

- **IQOS ILUMA ONE**: tested, full history.
- **IQOS ILUMA i** (shows up as "THS 3.0 - IQOS 4.0I"): tested. Over USB it only shares its lifetime TEREA count, not the session history, so it appears in its own "without history" card. If it says it isn't responding, it's probably asleep: unplug it, press the button and plug it back in.
- ILUMA and ILUMA PRIME use the same protocol according to other projects, but I haven't been able to check them.

If you try it with another model, open an issue and let me know how it went.

## macOS extra: update automatically when you plug it in

The `mac/` folder installs a small program that, every time you plug an IQOS into your Mac, reads what's new and rebuilds your dashboard at `~/Library/Application Support/IQOS-Estadisticas/datos/dashboard.html`. It needs the Xcode Command Line Tools.

```sh
sh mac/install.sh
```

## How it works

Over USB, the IQOS ILUMA shows up as an HID device. Queries go out in report `0x3F`: `3F <length> <frame>`. Long responses come back split across report `0x40`. There are two kinds of frame:

- **Classic:** `net header register CRC8`.
- **Extended:** used for the history, with a CRC-16.

The details are in [`PROTOCOL.md`](PROTOCOL.md).

## Credits

Other people documented the protocol first, and this project builds on their work:

- [nikopol666/iqos-monitor](https://github.com/nikopol666/iqos-monitor) (MIT): records, history and puff timings.
- [tiritfurkan/iqos-bar](https://github.com/tiritfurkan/iqos-bar) (MIT): USB format and counters.
- [SabriEzzine/iqos-scope](https://github.com/SabriEzzine/iqos-scope): WebHID.
- [hauntedfail/iqos](https://github.com/hauntedfail/iqos): SCP protocol over Bluetooth.

## Disclaimer

Personal, unofficial project with no connection to Philip Morris International. IQOS, ILUMA and TEREA are trademarks of their respective owners. Use it at your own risk.
