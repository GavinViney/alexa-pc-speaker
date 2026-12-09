# alexa-pc-speaker — project notes

## Overview

PowerShell installer that builds [spotifyd](https://github.com/Spotifyd/spotifyd) from source on Windows and wires it as a Scheduled Task, so a Windows PC appears as a Spotify Connect endpoint that Alexa can address by name. No Amazon software on the machine.

Opened 2026-12-09 on NeoHomeBase bench session.

## Shape

- `setup.ps1` — idempotent installer (Rust via rustup if missing → clone spotifyd → cargo build → write config → register task → start)
- `uninstall.ps1` — reverse (task + binary + config + cache; leaves Rust + build clone alone)
- `spotifyd.toml.template` — commented config template with sensible defaults
- `bin/` — built binary (gitignored)
- `build/` — spotifyd clone (gitignored)
- `cache/` — encrypted Spotify credentials (gitignored)

## Design notes

- **No wrapping binary.** We don't try to re-package or fork spotifyd — just build the upstream and wrap it. Keeps upstream updates easy.
- **Rust from official rustup.** No bundled toolchain, no unofficial binary. Matches [[feedback_restore_point]] and the trust-the-source principle.
- **Hidden scheduled task, interactive user context.** Not a Windows Service (would need admin + audio session complications). Runs at logon as the user, same audio session as everything else.
- **Rodio backend.** Native Windows audio via WASAPI. Alternatives (ALSA, PulseAudio) are Linux-only.

## Known limits (be honest in README)

- Spotify Premium required (Spotify Connect gates on it)
- Spotify-only — no general audio routing
- LAN zeroconf (Avahi/Bonjour) doesn't work on Windows librespot; auth is credential-based instead. Functionally identical for Alexa use case.
- First-build ~30-40 min; subsequent builds are fast due to cargo cache.

## Status

Repo scaffolded 2026-12-09. Scripts written but not yet run on any host. Dogfood install pending on NeoHomeBase (Gavin's main PC). First public repo push pending.

## Conventions

- indigo-nx open-source pattern: MIT licence, README-first, honest-limits section, publishable build-log on blog
- Match naming to spoken intent — device_name must be phonetically clean for Alexa recognition
