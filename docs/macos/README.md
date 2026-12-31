# Zero Depth on Apple Silicon

Follow the [native setup](../../native/README.md#build-and-verify-with-godot-48) to build the game's extension.
The stock 4.8 editor runs the game. Use the local Metal editor below for precompiled biome
pipelines and fixes for shader and audio leaks at exit.

Godot 4.8 hashes all 64 bits of a particle shader key, but only 47 belong to named fields.
Copies can lose the unused bits and prevent the renderer from finding the same key on release.
The [Mac patch](godot-particle-key.patch) names the remaining bits so the existing zero initialization
survives copies. Compile-time checks guard the size and representation.
See [Godot issue #125235](https://github.com/godotengine/godot/issues/125235).

The [audio shutdown patch](godot-audio-shutdown.patch) retires remaining playback objects after
the drivers stop. This handles a quit during a fade when the mixer can no longer finish it. Both
changes are guarded by `MACOS_ENABLED`.

## Build once

Use an arm64 terminal with Xcode, Git and a Python virtual environment with the project's SCons version.
Run from the repository root. The engine sources stay in a temporary directory, and the app stays in
`build/macos`. The build uses Metal without Vulkan or ANGLE. It leaves the system editor and Windows
Boost templates alone.

```bash
(
set -e
python3 -m pip install -r native/requirements.txt zstandard
engine="$(mktemp -d)/godot"
git clone --depth 1 --branch 4.8-stable https://github.com/godotengine/godot.git "$engine"
test "$(git -C "$engine" rev-parse HEAD)" = 6b1d9928daae3867beddb1110a99468b4b09cf34
git -C "$engine" apply "$PWD/docs/macos/godot-particle-key.patch"
git -C "$engine" apply "$PWD/docs/macos/godot-audio-shutdown.patch"
git -C "$engine" apply "$PWD/docs/macos/godot-metal-cache.patch"
(
    cd "$engine"
    python3 misc/scripts/install_accesskit.py
    scons -j"$(sysctl -n hw.ncpu)" platform=macos arch=arm64 target=editor \
        metal=yes vulkan=no angle=no optimize=speed_trace generate_bundle=yes
)
mkdir -p build/macos
touch build/macos/.gdignore
ditto "$engine/bin/godot_macos_editor.app" build/macos/Godot.app
codesign --verify --deep --strict build/macos/Godot.app
)
```

## Prepare shaders once on this Mac

Follow [Metal pipeline cache](metal-cache.md) to record the biome shaders and verify reuse.

## Run

Double-click [Play Zero Depth.command](../../scripts/Play%20Zero%20Depth.command) in Finder.
It uses the local app when available, falls back to the installed editor and honors an explicit
`GODOT` path. To run directly from the repository root, choose either command below.

```bash
export GODOT="$PWD/build/macos/Godot.app/Contents/MacOS/Godot"
"$GODOT" --path .          # play
"$GODOT" --editor --path . # open the editor
```

## Check shutdown

The [gameplay tour](../../scripts/shots/tour.gd) uses in-memory saves and closes from the first
floor's options menu. Run it with a temporary home directory and inspect the exit log. Godot can
return zero even when the renderer reports leaks.

```bash
HOME="$(mktemp -d)" "$GODOT" --path . --audio-driver Dummy --fixed-fps 60 \
    --windowed --resolution 1280x720 -s scripts/shots/tour.gd -- lang=en
```

Expect the tour to reach `06_options.png` and exit without shader, RID or audio resource leaks.
