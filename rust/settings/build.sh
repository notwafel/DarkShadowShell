#!/usr/bin/env bash
# rust/settings/build.sh: builds the Rust Settings into rust/bin (one file, nothing to install: it runs on every distro)
cd "$(dirname "$0")" || exit 1
T="$(uname -m)-unknown-linux-gnu"
RUSTFLAGS="-C target-feature=+crt-static --remap-path-prefix ${CARGO_HOME:-$HOME/.cargo}=cargo --remap-path-prefix $PWD=settings ${RUSTFLAGS:-}" cargo build --release --target "$T" "$@" || exit 1
mkdir -p ../bin && cp "target/$T/release/rice-settings-rs" "../bin/rice-settings-rs-$(uname -m)" && ls -l ../bin
