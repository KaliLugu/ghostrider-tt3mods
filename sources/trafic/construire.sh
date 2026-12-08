#!/usr/bin/env bash
# Construit natif/trafic.dll du mod GhostRider (ABI ttml, format 2). Depuis n'importe où :
#   bash out/mods/ghostrider/sources/trafic/construire.sh
# Rust seul (rustup target add x86_64-pc-windows-msvc) : pas de CRT ni de compilateur C, lien par rust-lld.
set -euo pipefail
D=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$HOME/.cargo/bin:$PATH"
rm -rf "$D/target"   # une reconstruction incrementale echoue (lld n ecrit pas la bibliotheque d import)
(cd "$D" && cargo build --release)
cp "$D/target/x86_64-pc-windows-msvc/release/ghostrider_trafic.dll" "$D/../../archive/natif/trafic.dll"
ls -l "$D/../../archive/natif/trafic.dll"
