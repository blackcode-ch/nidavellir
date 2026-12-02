#!/bin/sh
# Sets a machine up with foundation: tmx and the programs around it, installed with Nix as one set
# and kept up to date from a channel (production by default, or staging).
#
#   curl -fsSL https://raw.githubusercontent.com/blackcode-ch/nidavellir/main/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/blackcode-ch/nidavellir/main/install.sh | sh -s -- staging
#
# It downloads the deploy tool the channel names, checks its SHA-256 and runs `foundation setup`,
# which checks the channel's signature, has Nix trust the sets' signing key (sudo asks once),
# installs the set, starts its programs as services of this user and switches to new sets by
# itself every hour. Needs Nix: macOS, Linux, or Linux in WSL2 on Windows.
set -eu

channel=${1:-production}
case $channel in
  production | staging) ;;
  *) echo "usage: install.sh [production|staging]" >&2; exit 2 ;;
esac
repo=blackcode-ch/nidavellir

if ! command -v nix >/dev/null 2>&1 && [ -r /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
  # shellcheck disable=SC1091 # Nix's own, on the machine
  . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
fi
if ! command -v nix >/dev/null 2>&1; then
  echo "Nix is not installed. Install it, open a new terminal and run this again:" >&2
  echo "  curl -fsSL https://install.determinate.systems/nix | sh -s -- install" >&2
  exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://raw.githubusercontent.com/$repo/main/channels/$channel.json" -o "$tmp/channel.json"

# The channel's deploy tool for this machine (Nix reads the JSON: nothing else is needed for it).
# shellcheck disable=SC2016 # Nix's ${...}, not the shell's
line=$(F="$tmp/channel.json" nix --extra-experimental-features nix-command eval --impure --raw --expr '
  let
    m = builtins.fromJSON (builtins.fromJSON (builtins.readFile (builtins.getEnv "F"))).manifest;
    s = m.sets.${builtins.currentSystem} or (throw "the ${m.channel} channel has no set for ${builtins.currentSystem}");
  in "${s.tool} ${s.tool_sha256} ${m.version}"')
# shellcheck disable=SC2086 # split on purpose: url, sha256, version
set -- $line
echo "foundation $3 ($channel)"
curl -fL --progress-bar "$1" -o "$tmp/foundation"
if command -v sha256sum >/dev/null 2>&1; then
  got=$(sha256sum "$tmp/foundation" | cut -d' ' -f1)
else
  got=$(shasum -a 256 "$tmp/foundation" | cut -d' ' -f1)
fi
[ "$got" = "$2" ] || { echo "the download's SHA-256 is $got, the channel says $2" >&2; exit 1; }
chmod +x "$tmp/foundation"

# setup may ask for the sudo password: give it the terminal, also under curl | sh.
if [ -r /dev/tty ] && (: < /dev/tty) 2>/dev/null; then
  "$tmp/foundation" setup -channel "$channel" < /dev/tty
else
  "$tmp/foundation" setup -channel "$channel"
fi

bin="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles/foundation/bin"
echo
echo "Done. The programs are in $bin; to run them by name, add it to your PATH:"
echo "  export PATH=\"$bin:\$PATH\""
echo "foundation status shows what runs; foundation help, the rest."
