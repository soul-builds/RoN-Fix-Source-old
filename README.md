# RoN-Fix (source code)

Unofficial fixes for **Rise of Nations: Extended Edition** on Steam: the freeze at start-up, the crash on
quit, several match and lobby crashes, frozen players stalling a match, lobby tools for the host, and a
shorter command delay. It is a free fan project, not affiliated with or endorsed by Microsoft or the game's
developers.

**Players:** downloads, install steps and what each version changes are in
[RoN-Fix-Releases](https://github.com/soul-builds/RoN-Fix-Releases). This repository is the source code.

## How it works

RoN-Fix doesn't change the game's files on disk except the "large address aware" flag (4 GB of memory).
Instead it puts two small stand-ins next to the game and keeps the originals beside them:

| File in the game folder | Built from | What it does |
|---|---|---|
| `CrossplayNetLib.dll` | `proxy/loader.c` | Loader. Forwards everything to the game's own `CrossplayNetLib_orig.dll`, loads `ronfix-core.dll`, and runs the updater. If Windows refuses the core, or the player holds Shift at start, the game runs as the original. |
| `ronfix-core.dll` | `proxy/netproxy.c` (+ `steamlink.c`, `lobbyfix.c`, `ghostroom.c`, `turndelay.c`) | The fixes. Each checks the exact game build first and switches itself off on any other build. |
| `ronfix-update.dll` | `proxy/update.c` | Updater. Fetches the release manifest, checks its signature and every file's SHA-256, and installs only what changed. |
| `dssl.dll` | `proxy/sndproxy.c` | Sound stand-in. Fixes the crash on quit, then forwards to the game's `dssl_orig.dll`. |
| `ronfix\RoN-Fix.exe` | `setup/setup.c` | Setup and the Start menu app: install, restore the original game, unban players. |

`logserver/` is the log service: a Cloudflare Worker that receives logs from players who agreed to send them.
It replaces names and IDs with codes before anything is stored. See [PRIVACY.md](PRIVACY.md).

## Building

You need [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) (release 20261104, i686 target) and Windows
PowerShell. Set `LLVM_MINGW` to its folder, or put it in `%USERPROFILE%\Tools\llvm-mingw`.

```powershell
powershell -ExecutionPolicy Bypass -File tools\build-setup.ps1 -Release 99 -Name test -NoSign
```

This builds all four DLLs into `proxy\build\` and a complete release, setup included, into `dist\release-99\`.
The builds are reproducible: the same source gives byte-identical files.

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File tools\run-thunk-tests.ps1
```

- **What it covers:** the core, the updater (including an update over HTTP from a local server) and the log
  service. GitHub Actions runs the same on every push.
- **The setup test** (`tools\test-setup.ps1`) needs a Steam copy of the game, so it runs only on a developer PC.

## Releases

Releases are built by the [release workflow](.github/workflows/release.yml) on a GitHub-hosted runner, from
the source in this repository:

1. It builds the four DLLs, which SignPath code-signs.
2. It builds the setup around the signed DLLs, because the setup installs them, and SignPath signs the setup.
3. It lists every file's SHA-256 in the update manifest.

Every file carries version information (product "RoN-Fix", version = the release name).

The update manifest is signed with ECDSA P-256 by the maintainer, outside GitHub. The public keys are in
`proxy/update_keys.h`; the private keys are never in this repository. An installed copy only accepts files listed
in a manifest that one of those keys signed. The signed release then goes to
[RoN-Fix-Releases](https://github.com/soul-builds/RoN-Fix-Releases/releases).

## Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by
[SignPath Foundation](https://signpath.org/).

- Committers and reviewers: [soul-builds](https://github.com/soul-builds)
- Approvers: [soul-builds](https://github.com/soul-builds)
- Privacy policy: [PRIVACY.md](PRIVACY.md)

Status: applying to SignPath Foundation (November 2026). Releases up to 0.13 are not code-signed; signing starts
with the first release after the project is accepted.

## What is not here

The comments mention analysis notes (`reverse/...`). Those notes, the game's decompiled code and anything
derived from the game's data stay private, because they contain material from the game itself. This
repository holds only RoN-Fix's own code.

## Licence

RoN-Fix's own code is under the [MIT licence](LICENSE). Rise of Nations and its files belong to their owners
and are not part of this repository.
