# TurboSourdough

A 2D game built with [LÖVE](https://love2d.org/) 11.5 and Lua.

## Run (Linux x86_64)

```bash
./run.sh
```

No installation needed. On first launch `run.sh` extracts the bundled
`love-11.5-x86_64.AppImage` into `engine/linux-x86_64/`, then starts the game.
Later launches reuse that engine directly — no unpacking.
Targets modern x86_64 (glibc) Linux with a desktop/GPU and audio stack.
32-bit, ARM, and musl-based systems are not supported by this build.

## Versioning

`game/version.lua` holds the menu version as `"count-yy"` (push count, year).
Enable the repo hook once after clone to auto-bump it before each push:

```bash
git config core.hooksPath .githooks
```

## Project structure

- `game/` — game source (Lua)
- `run.sh` — launcher
- `love-11.5-x86_64.AppImage` — bundled LÖVE runtime
- `engine/` — extracted runtime, generated on first run (git-ignored)

## Languages

English (en), Ukrainian (ua), Polish (pl).

## License

MIT. Bundled LÖVE 11.5 is under the zlib license
(see `engine/linux-x86_64/license.txt`).
