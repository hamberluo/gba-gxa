# Changelog

The spec and the tools are versioned separately. Spec versions follow SPEC.md §7:
minor versions only add registers or commands.

## Unreleased

### Spec 1.3

- Game Boy and Game Boy Color ROMs: the registers through a window at `$FF60`–`$FF63`, and `code`, `title` and `version` read from their header. `VERSION` reads `0x0103`.
- A title in the header ends at its first NUL (GBA too); the frontends already read it so.

### Tools

- The conformance ROM accepts any 1.x from 1.2 on; it wanted exactly 1.2.
- `check_spec.py` knows the Game Boy window.

## 1.2.3 (2026-12-31)

### Tools 1.2.3

- `gxa_pack.py` writes the manifest without indents: GoGBA refuses one over 1 MiB.

## 1.2.2 (2026-12-11)

### Tools 1.2.2

- `gxa.h`: `gxa_set_music()`; `asm/gxa.s`: `gxa_set_music`. The binary hook names channel 0 in `MUSIC`; the homebrew example names its music channel.
- The conformance ROM checks `MUSIC` (case 11). Its rows are 12 px, so every case and the white done row fit on screen (since 1.2.0 the done row was drawn below it).
- `check_spec.py` knows `MUSIC`. The binary-hook test checks `MUSIC`.

## 1.2.1 (2026-12-09)

### Spec 1.2

- `MUSIC` (`0x60`): a bit per channel that carries music. While fast-forwarding, an emulator that keeps music at real time may run those channels at 1x on its own clock; voices and jingles stay on the game's time. The reserved range is now `0x62`–`0x7F`. `VERSION` still reads `0x0102`.

### Tools 1.2.1

- `gxa.h`: `GXA_MUSIC`.

## 1.2.0 (2026-12-09)

### Spec 1.2

- Several packs per game, one per kind of audio (voice in `game.gxa`, music in `game.music.gxa`, any `game.*.gxa` loaded beside the ROM). Their track ids must not overlap.
- `HAS` (`0x0E`): write a track id, read 1 when a loaded pack holds it. With several packs, `PACKVER` reads the pack holding the id last written to `HAS`. `VERSION` reads `0x0102`.

### Tools 1.2.0

- `gxa.h`: `gxa_has()`. The conformance ROM checks `HAS` (case 10); `check_spec.py` knows `HAS`.
- `gxa_pack.py`: writes Vorbis a second at a time (libsndfile crashed on long stereo files).

## 1.1 (2026-11-24)

### Spec 1.1

- `PACKVER` (`0x50`–`0x5F`): the pack's manifest `version`, so a ROM can show which pack is loaded. `VERSION` reads `0x0101`.

### Tools 1.1

- `gxa.h`: `gxa_pack_version()`. The conformance ROM checks `PACKVER`.

## 1.0 (2026-11-13)

### Spec 1.0

- Registers, detection, playback, packs, frontends and conformance (SPEC.md).

### Tools 1.0

- `include/gxa.h`: the registers and calls in one C89 header.
- `asm/gxa.s`: `gxa_has_pack`, `gxa_play_track`, `gxa_stop` for binary hacks (armips or GNU as).
- `tools/m4a_locate.py`: finds an m4a game's song functions and writes armips defines for the hook.
- `examples/binary-hook`: an armips hook that plays mapped m4a songs from a pack and mutes the original.
- `examples/homebrew-bgm`: a small ROM that hands its music to GXA, with fallback.
- `tools/gxa_pack.py` (reproducible packs), `gxa_info.py`, `check_spec.py`, `gba_header.py`, `check_docs.py`.
- Conformance ROM and pack (`test-rom/`), built on `gxa.h`.
- Guides (English and Chinese), `AGENTS.md`, `llms.txt`, issue templates, CI.
