#!/usr/bin/env bash
# Run the Elune taint checks against the Blizzard UI inside a Forever simulator image.
# Usage: bash tools/check-taint.sh <image>   (CI passes the cached headless image ID)
set -euo pipefail
cd "$(dirname "$0")/.."
image=${1:?Pass the Forever simulator image}
version=4.0
sha256=223aea3eb6f8cbbf7b8849d4375dc450fd80a81971c67ca0e52ce0422ae4cb40
work=$(mktemp -d) container=
trap 'rm -rf "$work"; [ -z "$container" ] || docker rm "$container" > /dev/null' EXIT

curl -fsSLo "$work/elune.tar.xz" \
    "https://github.com/Meorawr/elune/releases/download/v$version/elune-$version-linux-x86_64.tar.xz"
echo "$sha256  $work/elune.tar.xz" | sha256sum -c --quiet
tar -xJf "$work/elune.tar.xz" -C "$work"
elune="$work/elune-$version-linux-x86_64/bin/lua5.1"
export LD_LIBRARY_PATH="$work/elune-$version-linux-x86_64/lib"

container=$(docker create "$image")
docker cp -q "$container:/root/.cache/wow-ui-sim/blizzard-ui/wowforever/AddOns" "$work/AddOns"

"$elune" tools/check-escape-taint.lua "$work/AddOns"
"$elune" tools/check-gamepad-menu-taint.lua "$work/AddOns"
"$elune" tools/check-gamepad-menu-taint.lua "$work/AddOns" transition
