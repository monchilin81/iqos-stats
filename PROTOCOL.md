# IQOS ILUMA USB protocol (read-only)

Checked on an IQOS ILUMA ONE (USB `2759:0003`, firmware with history records of versions `0x0b` and `0x10`).

## Transport

- Vendor-defined HID (usage page `0xFF00`).
- **Report `0x3F`**, 63 bytes: `<len> <frame without the leading 00>`, zero-padded to the end.
- **Report `0x40`**, for long responses: `<len+1> <seq> <data>`. Bit 7 of `seq` marks the first chunk, and `seq & 0x7f == 0` marks the last one. Join the chunks in order.
- A `3F 01 00` report is an idle report and can be ignored.
- **ILUMA i** ("THS 3.0 - IQOS 4.0I - C1502", same VID/PID): report `0x3F` is only **31 bytes** (32 with the ID) and there is no report `0x40`. Sending 63 bytes fails. Use the size from the HID descriptor.
  - Classic reads work (serial, firmware, counters at `C9 02 21`: u32 at @0 = lifetime heat-ups). Status `C0 01 60` and lock `C0 00 04` answer with the error bit.
  - The extended history reads get **no answer at all**, so there is no per-session history over USB.
  - When the device is asleep, output reports time out. Wake it (button) and plug it in again.

## Frames

- **Classic:** `net hdr reg crc8`, where `crc8` = CRC-8 (polynomial 0x07, initial value 0) over `hdr reg`.
  - `net`: `C0` device, `C9` second processor.
  - Header bits: `0x80` response, `0x40` **write (never sent)**, `0x20` error, `0x10` extended.
- **Extended:** `C0 10 <body…> crc16`, with CRC-16 (polynomial 0x755B, initial value 0) over the body, little-endian.

## Reads used

Offsets refer to the reassembled response `[net, hdr, reg, data…, crc]`.

| What | Send | Response |
|---|---|---|
| Serial number | `C0 00 03 09` | ASCII in `data` |
| Firmware | `C0 00 00 00` | raw |
| Counters | `C9 02 21 CD` | u32 at @0: lifetime heat-ups · u32 at @6: usage counter (about 2.35 per second) · u32 at @10: lifetime puffs |
| Status | `C0 01 60 32` | `data[2]` ≈ battery % · `data[3]` ≈ °C (approximate) |
| Charging | `C0 01 20 F5` | `data[0] == 1` |
| History metadata | `C0 10 02 01 01 75 D6` | number of records = u24 at `resp[9..11]` |
| Record *i* | `C0 10 07 01 02 00 01 <i u24 LE> <crc16>` | see below |

## History record (reassembled `resp`, starts with `C0 90 LL`)

- `resp[7..9]` = index. `resp[11]` = record version. Total length = `LL + 5`.
- **v0x0b:** time (u32, seconds since 2010-01-01 UTC) at `resp[13]`. N puffs = `(LL − 69) / 2`. The puffs sit right before the CRC-16.
- **v0x10:** time at `resp[17]`. N = `(LL − 110) / 2`. The puffs sit before 5 bytes + CRC-16.
- The byte just before the puffs equals N.
- Each puff is 2 bytes, and the first one is the time since the start in units of 2 s.

Checked: the sum of puffs in the history matches the device's lifetime counter to within 0.015 %.
