#!/bin/bash
# Record the same biome routes as prepare_windows_shaders.ps1 using Metal.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "This recorder requires macOS." >&2; exit 1; }
editor="${GODOT:-$PWD/build/macos/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$editor" ]] || ! LC_ALL=C grep -aq ZD_METAL_RECORD "$editor"; then
	echo "Build the Mac editor with the Metal archive patch first. See docs/macos/metal-cache.md." >&2
	exit 1
fi
if [[ ! -f "native/bin/zd_native.macos.template_debug.$(uname -m).dylib" || ! -f native/zd_native.gdextension ]]; then
	echo "Build the Mac extension first. See native/README.md." >&2
	exit 1
fi

# Only shader files leave the disposable home. Keep the last working archive
# available to the game until all four renderer runs have exited successfully.
relative="Library/Application Support/Zero Depth 090 Boost"
player="$HOME/$relative"
mkdir -p build/macos
touch build/macos/.gdignore
job="$(mktemp -d "$PWD/build/macos/precompile.XXXXXXXX")"
profile="$job/home/$relative"
mkdir -p "$profile/metal"
archive="$profile/metal/biomes.metallib"
echo "Preparing Metal shaders. The first run may take several minutes."
echo "Temporary logs in $job"

record_route() {
	local hero="$1" seed="$2" floors="$3" log="$job/$1.log"
	echo "Recording $hero, $floors floors"
	HOME="$job/home" ZERO_DEPTH_RECORD_SHADERS=1 ZD_METAL_RECORD="$job/next.metallib" \
		timeout -k 10 1200 "$editor" --path "$PWD" --audio-driver Dummy \
		--windowed --position -10000,-10000 --resolution 1280x720 --fixed-fps 60 \
		-s scripts/checks/transition_frames.gd -- --seed="$seed" --hero="$hero" \
		--floors="$floors" --boost-graphics 2>&1 | tee "$log" | \
		awk '/^(BEGIN |FLOOR |Metal archive |ERROR|SCRIPT ERROR)/ {print; fflush()}'
	if [[ ! -s "$job/next.metallib" ]] || ! grep -q '^TRACE DONE$' "$log" ||
		! grep -q "^FLOOR $floors " "$log" || ! grep -q '^BOOST TAA true$' "$log" ||
		! grep -q '^Metal archive recorded: ' "$log" || grep -Eq '^(ERROR|SCRIPT ERROR)' "$log" ||
		{ [[ -f "$archive" ]] && ! grep -q '^Metal archive loaded: ' "$log"; }; then
		echo "Incomplete shader recording. See $log" >&2
		exit 1
	fi
	mv "$job/next.metallib" "$archive"
}

record_route gun 12151695 6
record_route summoner 19 6
record_route engineer 20261006 5
record_route blade 525 1

if [[ $(awk '/^FLOOR / {seen[$3]=1} END {print length(seen)}' "$job"/*.log) -lt 9 ]]; then
	echo "Missing biome or final arena. Keeping the previous cache." >&2
	exit 1
fi
mkdir -p "$player/metal" "$player/shader_cache"
rsync -a --ignore-existing "$profile/shader_cache/" "$player/shader_cache/"
stage="$(mktemp "$player/metal/.biomes.XXXXXXXX")"
cp "$archive" "$stage"
mv -f "$stage" "$player/metal/biomes.metallib"
echo "Metal shaders ready for the next game launch."
rm -rf -- "$job"
