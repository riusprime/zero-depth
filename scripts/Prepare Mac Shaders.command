#!/bin/bash
# Record the same biome routes as prepare_windows_shaders.ps1 using Metal.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "This recorder requires macOS." >&2; exit 1; }
editor="${GODOT:-$PWD/build/macos/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$editor" ]] || ! LC_ALL=C grep -aq ZD_METAL_CAPTURE "$editor"; then
	echo "Build the Mac editor with the Metal archive patch first. See docs/macos/metal-cache.md." >&2
	exit 1
fi
if [[ ! -f "native/bin/zd_native.macos.template_debug.$(uname -m).dylib" || ! -f native/zd_native.gdextension ]]; then
	echo "Build the Mac extension first. See native/README.md." >&2
	exit 1
fi

if ! xcrun --sdk macosx metal --version >/dev/null 2>&1; then
	echo "Install the Metal compiler with xcodebuild -downloadComponent MetalToolchain" >&2
	exit 1
fi

# Only shader files leave the disposable home. Keep the last working archive
# available to the game until the recorder has exited successfully.
relative="Library/Application Support/Zero Depth 090 Boost"
player="$HOME/$relative"
mkdir -p build/macos
touch build/macos/.gdignore
job="$(mktemp -d "$PWD/build/macos/precompile.XXXXXXXX")"
profile="$job/home/$relative"
mkdir -p "$profile/metal"
echo "Preparing Metal shaders. The first run may take several minutes."
echo "Temporary logs in $job"

# Capture the MSL actually used, then build the archive from the compiled
# libraries. Loading the old source-based archive can give different variants.
libraries="$profile/metal/libraries-v1"
mkdir -p "$libraries"
record_route() {
	local log="$job/$1.log"
	HOME="$job/home" ZERO_DEPTH_RECORD_SHADERS=1 GODOT_MTL_SHADER_LOAD_STRATEGY=lazy \
		timeout -k 10 1200 "$editor" --path "$PWD" --audio-driver Dummy \
		--windowed --position -10000,-10000 --resolution 1280x720 --fixed-fps 60 \
		-s scripts/macos/record_biomes.gd -- --seed=12151695 --hero=gun \
		--floors=6 --boost-graphics 2>&1 | tee "$log" | \
		awk '/^(BEGIN |FLOOR |METAL forgotten-|Metal archive |Metal libraries |ERROR|SCRIPT ERROR)/ {print; fflush()}'
	if ! grep -q '^TRACE DONE$' "$log" || ! grep -q '^BIOMES DONE$' "$log" ||
		! grep -q '^METAL forgotten-bound$' "$log" ||
		! grep -q '^BOOST TAA true$' "$log" || grep -Eq '^(ERROR|SCRIPT ERROR)' "$log" ||
		[[ $(awk '/^FLOOR / {seen[$3]=1} END {print length(seen)}' "$log") -lt 9 ]]; then
		echo "Incomplete shader recording. See $log" >&2
		exit 1
	fi
}

echo "Capturing Metal shader sources"
ZD_METAL_CAPTURE=1 ZD_METAL_RECORD= record_route capture
# Different startup timing can expose extra variants. A miss records its
# source, so only those new stages need compiling before a fresh recording.
for attempt in 1 2 3; do
	timeout -k 10 1200 python3 scripts/macos/compile_libraries.py "$libraries"
	echo "Recording pipelines with precompiled libraries (pass $attempt)"
	archive="$job/biomes-$attempt.metallib"
	log="$job/biomes-$attempt.log"
	ZD_METAL_CAPTURE=0 ZD_METAL_RECORD="$archive" record_route "biomes-$attempt"
	if [[ ! -s "$archive" ]] || ! grep -q '^Metal archive recorded: ' "$log"; then
		echo "Failed to write Metal archive. See $log" >&2
		exit 1
	fi
	if grep -Eq '^Metal libraries binary=[1-9][0-9]* source=0$' "$log"; then
		break
	fi
done
if ! grep -Eq '^Metal libraries binary=[1-9][0-9]* source=0$' "$log"; then
	echo "Incomplete binary coverage. Keeping the previous cache. See $log" >&2
	exit 1
fi
mkdir -p "$player/metal/libraries-v1" "$player/shader_cache" "$player/metal/shaders-v1"
# Keep the Godot input to the Metal stage available after a runtime cache clear.
rsync -a --include='*/' --include='*.metal.cache' --exclude='*' "$profile/shader_cache/" "$player/metal/shaders-v1/"
rsync -a --include='*.metallib' --exclude='*' "$libraries/" "$player/metal/libraries-v1/"
rsync -a --ignore-existing "$profile/shader_cache/" "$player/shader_cache/"
stage="$(mktemp "$player/metal/.biomes.XXXXXXXX")"
cp "$archive" "$stage"
mv -f "$stage" "$player/metal/biomes.metallib"
echo "Metal shaders ready for the next game launch."
rm -rf -- "$job"
