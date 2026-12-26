# GXA 1.3: external audio for Game Boy Advance and Game Boy ROMs

GXA (GBA eXternal Audio) lets a GBA ROM play audio tracks stored outside the
ROM, at any quality and length. Typical uses are voiced dialogue, arranged
music, and high-quality sound effects for ROM hacks and homebrew. The SNES
has MSU-1 for this; GXA does the same job for the GBA.

Game Boy and Game Boy Color ROMs reach the same registers through a small window
(§1, since 1.3). Below, "GBA" covers them too unless a section says otherwise.

A GXA ROM stays a normal GBA ROM. On hardware, and on emulators without GXA,
the registers are not there, the handshake fails, and the game runs without
the extra audio.

The key words MUST, SHOULD and MAY are used as in RFC 2119.

## 1. Registers

The registers are at `0x04FFFA00`–`0x04FFFA7F`. Real hardware has nothing in
the I/O region above `0x04000400`, and this range avoids the 64 KiB mirrors of
`0x04000800`.

Every register is 16 bits wide, and the byte order is little-endian. A ROM
MUST use 16-bit or 32-bit accesses. The result of an 8-bit access is
undefined. A 32-bit store writes the low halfword first and then the high
halfword, so storing `(1 << 16) | track` at a channel's `TRACK` selects the
track and then plays it.

### Global registers

| Offset | Name | Access | Reset value | Meaning |
|---|---|---|---|---|
| `0x00` | `ID0` | R | `0x5847` | "GX" in memory |
| `0x02` | `ID1` | R | `0x3141` | "A1" in memory |
| `0x04` | `HANDSHAKE` | RW | | After v is written, reads `v ^ 0x5847` |
| `0x06` | `VERSION` | R | `0x0103` | High byte is the major version, low byte the minor |
| `0x08` | `STATUS` | R | | Bit 0: one or more packs are loaded. Bits 8–11: the channel count (4) |
| `0x0A` | `GAMEVOL` | RW | `256` | Volume of the GBA's own sound, 0–256 (256 = unchanged) |
| `0x0C` | `DUCK` | RW | `256` | While any channel is playing, the GBA's own sound is scaled by `GAMEVOL × DUCK / 256` |
| `0x0E` | `HAS` | RW | `0` | After a track id is written, reads 1 when a loaded pack holds it, else 0. Since 1.2 |
| `0x50` | `PACKVER` | R | | 16 bytes at `0x50`–`0x5F`: the first 16 bytes of the manifest's `version`, padded with 0; all 0 without a pack. Since 1.1. With several packs: the pack holding the id last written to `HAS`, or the first pack loaded |
| `0x60` | `MUSIC` | RW | `0` | Bit n set: channel n carries music, kept at real time during fast-forward (§3). Bits 4–15 read 0. Since 1.2 |

Values above 256 written to `GAMEVOL`, `DUCK` or `VOL` read back as 256.
`0x62`–`0x7F` is reserved: it reads 0 and ignores writes. A console reset
puts every register back to its reset value and stops every channel.

### Channel registers

There are 4 channels, n = 0–3. The registers of channel n are at
`0x10 + 0x10 × n`:

| Offset | Name | Access | Reset value | Meaning |
|---|---|---|---|---|
| `+0x0` | `TRACK` | RW | `0` | The track id, 0–65535, as defined by the pack's manifest |
| `+0x2` | `CTRL` | W | | A command (see below) |
| `+0x4` | `VOL` | RW | `256` | Channel volume, 0–256 |
| `+0x6` | `FADE` | RW | `0` | The ramp time in milliseconds for the next `VOL` write; 0 means at once |
| `+0x8` | `STATE` | R | `0` | Bit 0 playing, bit 1 paused, bit 2 ended, bit 3 missing, bit 4 error |
| `+0xC` | `POS` | R | `0` | 32 bits: milliseconds played since the last play command |

`CTRL` commands:

| Value | Command | Effect |
|---|---|---|
| 1 | play | Starts `TRACK` from the beginning, once |
| 2 | loop | Starts `TRACK` from the beginning and loops it, from the manifest's `loop` frame or from 0 |
| 3 | stop | Stops the channel; `STATE` reads 0 |
| 4 | pause | Only if playing: clears playing, sets paused, and holds `POS` |
| 5 | resume | Only if paused: clears paused and sets playing |

### On the Game Boy

Since 1.3. A Game Boy or Game Boy Color ROM reaches the registers above through four I/O
addresses that real hardware leaves unused (they read `0xFF`):

| Address | Access | Meaning |
|---|---|---|
| `$FF60` | RW | The offset of a register above. Bits 0 and 7 are ignored |
| `$FF61` | RW | Read: the register's low byte. Written: held for the next write of `$FF62` |
| `$FF62` | RW | Read: the register's high byte. Written: stores it and the held low byte in the register at once |
| `$FF63` | R | Reserved, reads `0xFF` |

- `$FF60` has no fixed value at reset: write it before the first access.
- The held byte cannot be read back. Code that an interrupt can cut into, where the interrupt
  handler uses GXA too, MUST turn interrupts off around each access.
- `VERSION` is `0x0103` or more wherever this window answers.

## 2. Detection

```c
#define GXA ((volatile uint16_t *) 0x04FFFA00)

GXA[2] = 0x1234;                        // HANDSHAKE
bool gxa = GXA[2] == (0x1234 ^ 0x5847);
bool pack = gxa && (GXA[4] & 1);        // STATUS: a pack for this ROM is loaded
```

On the Game Boy, write `$04` to `$FF60`, `$34` to `$FF61` and `$12` to `$FF62`; `$FF61` then reads `$73`
and `$FF62` reads `$4A`.

Without GXA, a read returns whatever value the bus last held (open bus), so
the transformed value cannot match by accident. An implementation MUST answer
the handshake even when no pack is loaded; `STATUS` bit 0 then reads 0.

A ROM SHOULD treat "no GXA" and "no pack" the same way: it carries on without
the extra audio.

## 3. Playback

- **Starting a track.** A play or loop command for a track that the pack does
  not hold, or any play command while no pack is loaded, sets
  `STATE = missing | ended` at once. A track that cannot be decoded sets
  `error | ended`. A ROM that waits for ended therefore never hangs.
- **Ending.** When a play (not a loop) reaches the end of its track, `STATE`
  becomes `ended` and stays that way until the next command. `POS` keeps its
  final value.
- **Time.** Channels advance in emulated time, on the same clock as the GBA's
  own sound. Fast-forward, slow motion, pause, rewind and savestates therefore
  affect GXA exactly as they affect the game. One exception: while the
  emulator fast-forwards and keeps music at real time (as GoGBA does for a
  game's own music), it MAY run the channels in `MUSIC` at 1x on its own
  clock instead; they then advance and end by that clock. Set `MUSIC` for
  background music only: a voice or a jingle timed to the picture belongs
  to the game's time. An implementation SHOULD set
  ended within 20 ms of the track's length; the reference implementation is
  exact to one output sample.
- **Volume ramps.** A `VOL` write ramps linearly from the current volume to the
  new one over `FADE` milliseconds. When a ramp to 0 finishes, the channel
  stops and reads ended.
- **Mixing.** The output is the GBA's own sound, scaled by the game volume,
  plus every playing channel at its volume and its track's gain.
- **Muted output.** While the emulator mutes its sound (for example during
  fast-forward), channels MUST still advance and end on time. Decoding them
  MAY be skipped.

## 4. Packs

A pack is a zip file with the extension `.gxa`.

- Every entry MUST be stored, not compressed. The audio is already
  compressed, and stored entries can be read in place.
- `manifest.json` sits at the root.
- Audio files are Ogg Vorbis, mono or stereo, at any sample rate.

```json
{
  "spec": 1,
  "title": "Langrisser II voice",
  "author": "...",
  "version": "1.0",
  "license": "...",
  "match": [
    { "sha1": "0123456789abcdef0123456789abcdef01234567" },
    { "code": "ZL2J", "title": "LANGRISSER2", "version": [1, 4] }
  ],
  "tracks": {
    "1": { "file": "voice/0001.ogg" },
    "2": { "file": "bgm/title.ogg", "loop": 441000, "gain": -3 }
  }
}
```

- `spec` MUST be 1.
- `version` (optional): the pack's own version, as text. A ROM can show it
  from `PACKVER`, which holds its first 16 bytes.
- `tracks` maps a decimal track id (0–65535) to an object:
  - `file`: the entry's path inside the zip.
  - `loop` (optional): the sample frame, in the file's own rate, that a loop
    command returns to.
  - `gain` (optional): a gain in dB applied to the track.
- `match` lists the ROMs the pack is for; any one rule is enough:
  - `sha1`: the SHA-1 of the whole ROM file.
  - `code` + `title`: the game code at `0xAC` and the title at `0xA0`.
    The title ends at its first NUL; trailing spaces are ignored. In a Game Boy ROM (one with
    `CE ED 66 66` at `0x104`), the code is the 4 bytes at `0x13F` and the title the 11 bytes at `0x134`.
  - `version` (optional, with `code` + `title`): the header's version byte at
    `0xBC` (`0x14C` in a Game Boy ROM), as a number (that version and later) or `[min, max]`, 0–255.

A pack matches fully by `sha1`, or by `code` + `title` with the ROM's version
in the rule's `version`. When it matches only by header (no `version`, or one
outside it), the ROM may be a different version than the one the pack was
made for. A frontend SHOULD tell the player so, and MAY still load it.

### Several packs

A game MAY have several packs, each holding its own kind of audio (voice,
music). Their track ids MUST NOT overlap: a frontend refuses a pack that
shares an id with one already loaded. A ROM asks `HAS` which tracks are
there and offers each kind only when its pack is loaded.

### Updating a game

When the game's content changes, its author re-releases the whole pack;
players import the new one in place of the old one of the same kind.

- Track ids are the game's: once a released ROM plays an id, the id keeps its
  meaning. New audio takes new ids; audio that changes meaning (a rewritten
  line) takes a new id, and its old id is never reused.
- A ROM release bumps the header's version byte. A pack that still fits the
  new ROM names it in `version` (`"version": 1` covers every later one); a
  pack for the new content names the versions it was made for.
- A newer ROM with an older pack plays what the pack holds: the tracks it
  lacks read missing, and the ROM carries on as without GXA for those.

`tools/gxa_pack.py` builds a pack from a directory. It encodes WAV and
FLAC files, checks every rule above, and writes stored entries.

## 5. Frontends

- Loading packs is the frontend's job. As a convention, packs named like
  the ROM (`game.gba` → `game.gxa`, `game.music.gxa`, any `game.*.gxa`) and
  placed beside it SHOULD be loaded automatically.
- GXA's state (registers and channel positions) SHOULD be saved with the
  machine's state.
  - When a state is loaded while other packs are loaded, or none, its
    playing channels read ended.
  - A state saved without GXA state resets GXA (all channels stopped, every
    register at its reset value).
- During link play, only the first instance SHOULD provide GXA. The others
  fail the handshake.

## 6. Conformance

`test-rom/gxa-conformance.gba` and its pack `gxa-conformance.gxa` check:
- the handshake and `STATUS`;
- that a one-second play ends on time;
- missing tracks;
- loops;
- pause and resume;
- volume readback;
- the 32-bit store order;
- `PACKVER`;
- `HAS` and `MUSIC` (since 1.2).

Each case draws a row: green on pass, red on fail. A white row at the bottom
means the run is done. Automated runs read the result block at `0x02000100`:
- `+0x0`: "GXAR";
- `+0x4`: one bit per passed case;
- `+0x8`: 1 when done;
- `+0xC`: the number of cases.

## 7. Versions

Minor versions add registers or commands without changing existing ones. A
ROM that checks `VERSION`'s high byte for 1 keeps working.

- 1.1 adds `PACKVER`. Read it only when `VERSION` is `0x0101` or more: a 1.0
  emulator reads 0 there, the same as no pack.
- 1.2 adds `HAS`, `MUSIC` and several packs per game. Read `HAS` only when `VERSION`
  is `0x0102` or more: an older emulator reads 0 there, the same as a
  missing track.
- 1.3 adds the Game Boy window. The GBA registers are unchanged.
