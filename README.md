# alexa-pc-speaker

> Turn a Windows PC into a Spotify Connect endpoint that Alexa can address by name.
> No Alexa app on the PC. No Amazon software. Just a daemon and a scheduled task.

## ⚠ Known blocker — read before investing time

As of December 2026, on dogfood on a confirmed Spotify Premium account:

- The installer builds spotifyd cleanly and the daemon registers as a Spotify Connect device.
- The device **appears** in the Spotify Connect menu and **accepts** play commands.
- Spotify's **audio-key service refuses to return AES decryption keys**, so no audio actually plays. Log shows `error audio key 0 1` → `Service unavailable { audio key error }` on every track.
- Re-running `spotifyd authenticate` with a cleared cache does not help, and Spotify starts rate-limiting the device.
- We tested [go-librespot](https://github.com/devgianlu/go-librespot) as a second, independent Spotify Connect client (different OAuth client_id, different language, different maintainer). **Same audio-key denial.** The failure is not client-side.

This pattern is reported across multiple librespot-based projects through 2025 and 2026 without a published fix:
- [librespot #1236](https://github.com/librespot-org/librespot/issues/1236) — same error since 2023
- [Mopidy August 2026](https://discourse.mopidy.com/t/mopidy-spotify-not-working-gstreamer-no-resource-found/6324) — Login5 INVALID_CREDENTIALS pattern
- [Spotizerr October 2025](https://lavaforge.org/spotizerr/spotizerr/issues/16) — audio key code 1
- [Music Assistant thread](https://community.home-assistant.io/t/music-assistant-no-audio-librespot/919204)

Most likely cause: Spotify is tightening audio-key endpoint entitlement checks against open-source Connect clients (i.e. device attestation / signed-binary verification). Register works, play commands work, decryption keys don't.

This repo stays public and MIT because (a) the installer is real and correct for what it does, (b) the code is a useful reference if Spotify's policy changes, and (c) landing here with a search query deserves a clear "don't spend hours on this" instead of silence.

Full build log and diagnostic walk-through: [Turn your PC into an Alexa speaker without the app](https://www.indigo-nx.com/journal/turn-your-pc-into-an-alexa-speaker-without-the-app-2026-12-09).

## What this is

A small open-source installer that builds and configures [spotifyd](https://github.com/Spotifyd/spotifyd) as a Spotify Connect receiver on Windows, then wires it into Task Scheduler so it starts at logon. The PC shows up in your Spotify device list, and — because Alexa can play Spotify by device name — you can say:

> *"Alexa, play [song] on Bench PC"*

and the audio comes out of the PC's speakers. No Amazon-branded software runs on the machine.

## What it isn't

- **Not** an Alexa Voice Service (AVS) client. The PC doesn't listen for "Alexa."
- **Not** a Bluetooth bridge. Audio travels Spotify → PC over Wi-Fi, not Echo → PC over Bluetooth.
- **Not** a general audio-routing tool. Alexa addresses the PC *through Spotify*. Non-Spotify Alexa audio (podcasts via Amazon Music, Audible books, her voice replies) does not route here.

## Requirements

- Windows 10 or 11
- Spotify Premium (Spotify Connect is Premium-only)
- About 2 GB of disk for the Rust toolchain on first install
- An Alexa account with Spotify linked (one-time, in the Alexa app)

## How it works

1. `setup.ps1` installs the Rust toolchain if missing (via official `rustup-init`)
2. Clones [Spotifyd/spotifyd](https://github.com/Spotifyd/spotifyd) and builds the Windows binary
3. Copies the binary to `bin/spotifyd.exe`
4. Writes a `spotifyd.toml` config from your answers (device name, bitrate, cache dir)
5. Registers a Windows Task Scheduler entry that runs spotifyd at user logon, hidden window
6. Starts the task

First-time install is 30–40 minutes (mostly the cargo build). Subsequent rebuilds cache well.

## Install

```powershell
.\setup.ps1
```

Interactive by default (prompts for device name). Non-interactive:

```powershell
.\setup.ps1 -DeviceName "Bench"
```

### One-time Spotify authentication

spotifyd 0.4.x no longer accepts username/password in the config — Spotify deprecated that auth path. You log in once via an OAuth flow:

```powershell
Stop-ScheduledTask -TaskName "alexa-pc-speaker"
.\bin\spotifyd.exe authenticate --config-path .\spotifyd.toml
Start-ScheduledTask -TaskName "alexa-pc-speaker"
```

Subcommand comes before its options — clap parser requires this order, `spotifyd --config-path X authenticate` is rejected.

The authenticate step prints a URL and a code — open the URL, enter the code, approve. Credentials get cached (encrypted) in `./cache/`, and the daemon uses them on every subsequent start.

## Uninstall

```powershell
.\uninstall.ps1
```

Removes the scheduled task and the binary. Leaves the Rust toolchain alone — you likely want it for other things.

## Device name

Pick something speakable. Alexa's voice recognition does better with short, phonetically clean names:

- "Bench" or "Studio" — single word, clear
- "Workshop PC" — two words, clear
- Avoid special characters, numbers, punctuation

Change later by editing `spotifyd.toml` and restarting the task.

## Audio output

By default spotifyd uses the Windows system default playback device. If you want it pinned to a specific output (e.g., your monitor speakers vs. a USB DAC), set `device` in `spotifyd.toml`. The template has the syntax.

## Honest limits

- **Spotify only.** Non-Spotify Alexa audio routes nowhere.
- **Spotify Premium required.** Spotify Connect gates on Premium — spotifyd is not a workaround.
- **LAN zeroconf discovery doesn't work on Windows librespot.** Authentication is credential-based, so the PC shows in Spotify's cloud device list rather than appearing via mDNS. Functionally identical for this use case; worth knowing if you're troubleshooting.
- **Rust toolchain footprint.** ~2 GB on disk the first time. Reusable for other Rust projects.

## Why this exists

Alexa can address Spotify Connect devices by name. Any PC can be a Spotify Connect device if it runs spotifyd. The two facts don't meet because spotifyd ships no official Windows binary and the setup involves a Rust toolchain, a config file, and a scheduled task. This installer closes the gap in one command.

Written because [indigo-nx.com](https://www.indigo-nx.com) needed it and there wasn't a packaged Windows version. Published under MIT because someone else will need the same thing.

## License

MIT — see `LICENSE`.

## Credits

- [Spotifyd](https://github.com/Spotifyd/spotifyd) — the daemon itself
- [librespot](https://github.com/librespot-org/librespot) — the Spotify Connect library spotifyd uses
- Not affiliated with Amazon, Spotify, or the Spotifyd project. This is just an installer around their work.
