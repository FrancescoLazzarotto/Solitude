#!/bin/bash
# Compila la parte nativa per Linux (x86_64, glibc 2.28 = Steam Deck, Ubuntu 20.04 e successivi) e macOS (Intel + Apple Silicon), da Windows.
# Serve: rustup target add x86_64-unknown-linux-gnu x86_64-apple-darwin aarch64-apple-darwin  e  pip install ziglang cargo-zigbuild
#   bash tools/build_cross.sh [linux|mac]
set -e
cd "$(dirname "$0")/../native"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$(cygpath -m "$LOCALAPPDATA/cartografo-build/target")}"
export CARGO_ZIGBUILD_ZIG_PATH="${CARGO_ZIGBUILD_ZIG_PATH:-$(python -c 'import ziglang,os;print(os.path.join(os.path.dirname(ziglang.__file__),"zig.exe"))')}"
# I percorsi di questo computer (nome utente compreso) non devono finire nei file che si distribuiscono.
home="$(cygpath -w "$USERPROFILE")"; tgt="$(cygpath -w "$CARGO_TARGET_DIR")"; src="$(cygpath -w "$(pwd)")"; us=$'\x1f'
clean="--remap-path-prefix=$home\\.cargo=cargo${us}--remap-path-prefix=$home\\.rustup=rustup${us}--remap-path-prefix=$tgt=target${us}--remap-path-prefix=$src=src${us}-Cstrip=symbols"
export MACOSX_DEPLOYMENT_TARGET=11.0   # senza, la libreria chiede macOS 15
go() { cargo-zigbuild zigbuild --release -p carto_gd --target "$1"; }
if [ "$1" != mac ]; then
  export CARGO_ENCODED_RUSTFLAGS="$clean${us}-Clink-arg=-Wl,-soname,libcarto.so"
  go x86_64-unknown-linux-gnu.2.28
  cp "$CARGO_TARGET_DIR/x86_64-unknown-linux-gnu/release/libcarto_gd.so" ../bin/libcarto.so
fi
if [ "$1" != linux ]; then
  export CARGO_ENCODED_RUSTFLAGS="$clean${us}-Clink-arg=-Wl,-install_name,@rpath/libcarto.dylib"
  go universal2-apple-darwin
  cp "$CARGO_TARGET_DIR/universal2-apple-darwin/release/libcarto_gd.dylib" ../bin/libcarto.dylib
fi
ls -la ../bin
if grep -aqi "users[\\/]*$USERNAME" ../bin/libcarto.*; then echo "ATTENZIONE: percorsi personali nelle librerie"; exit 1; fi
