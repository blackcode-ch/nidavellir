# nidavellir

Downloads of blackcode-ch's programs: tmx today, the programs around it later. The source is kept
elsewhere; this repository holds the releases, and the build of tmx's voice engine.

## Releases

| Tag | What it is |
| --- | --- |
| `tmx/vX.Y.Z` | a version of tmx |
| `tmx/latest` | the newest build of tmx's main branch, replaced on every change (a pre-release) |
| `set/vX.Y.Z` | every program at one version, for Nix: a signed binary cache per machine and the deploy tool (`foundation`) |
| `whisper-engine-vX.Y.Z` | tmx's voice engine: [whisper.cpp](https://github.com/ggml-org/whisper.cpp)'s `whisper-cli` (MIT), built here by `.github/workflows/whisper-engine.yml`; tmx downloads it by itself when voice is set up |

## Installing everything (Nix)

On macOS, Linux, or Linux in WSL2, with [Nix](https://determinate.systems/nix) installed:

```sh
curl -fsSL https://raw.githubusercontent.com/blackcode-ch/nidavellir/main/install.sh | sh              # production
curl -fsSL https://raw.githubusercontent.com/blackcode-ch/nidavellir/main/install.sh | sh -s -- staging # staging
```

It installs the set its channel names (`channels/production.json` or `channels/staging.json`, both
signed with the key below), runs the programs as services and switches to new sets by itself.
`foundation status` shows what runs.

## Installing tmx alone

Take the newest `tmx/v…` release and the file for your machine:

| Machine | File |
| --- | --- |
| macOS, Apple Silicon: the app | `tmx-desktop_<version>_darwin_arm64.app.zip` |
| Windows: the app | `tmx-desktop_<version>_windows_amd64.exe` |
| Linux, servers, or no window | `tmx_<version>_<os>_<arch>`: the one binary (daemon, CLI, MCP server) for darwin, linux or windows on amd64 or arm64 |

The apps are not notarized. The first time, on macOS: right-click the app, then Open. On Windows:
SmartScreen, then More info, then Run anyway.

Without the window, put the binary on your `PATH` as `tmx` (Linux: `~/.local/bin/tmx`, then
`chmod +x`) and run `tmx up`, which starts it and prints the address to open. `tmx skill` prints the
full setup for a server, including keeping it running.

An installed release keeps itself up to date from this repository (`tmx update`, or Settings, then
Updates). It installs only files whose signature checks out.

## Checking a download

Every release has `SHA256SUMS` and `SHA256SUMS.sig`, a base64 Ed25519 signature of `SHA256SUMS`.
The key that signs releases here:

```
iNRN/vNmVuhveWgg0QWjmJ32U+d7u9fw1mzr4cqhgmY=
```

To check by hand, with OpenSSL 3 (macOS: `brew install openssl@3`), in the folder with the downloads:

```sh
key=iNRN/vNmVuhveWgg0QWjmJ32U+d7u9fw1mzr4cqhgmY=
{ printf '302a300506032b6570032100' | xxd -r -p; printf '%s' "$key" | base64 -d; } > key.der
openssl pkey -pubin -inform DER -in key.der -out key.pem
base64 -d < SHA256SUMS.sig > sig.bin
openssl pkeyutl -verify -pubin -inkey key.pem -rawin -in SHA256SUMS -sigfile sig.bin   # Signature Verified Successfully
shasum -a 256 -c --ignore-missing SHA256SUMS                                             # Linux: sha256sum -c --ignore-missing SHA256SUMS
```
