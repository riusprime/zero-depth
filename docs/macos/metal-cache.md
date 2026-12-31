# Metal shader libraries and pipeline cache for Zero Depth

Use a native Apple Silicon build of Godot 4.8 stable (commit
`6b1d9928daae3867beddb1110a99468b4b09cf34`) with [the driver patch](godot-metal-cache.patch)
and the game's matching Mac debug extension. Apply the patch from the repository root before
building the editor with Metal enabled.

```bash
git -C "$engine" apply "$PWD/docs/macos/godot-metal-cache.patch"
```

The recorder expects the editor at `build/macos/Godot.app/Contents/MacOS/Godot`.
Set `GODOT` to use another patched executable. Use the same binary for recording and play.

## Prepare shaders once on this Mac

Preparation requires Python 3 and the Xcode Metal compiler. Check it with
`xcrun --sdk macosx metal --version`. If Xcode reports a missing component, install it with
`xcodebuild -downloadComponent MetalToolchain`. Playing with prepared libraries does not
require the offline compiler.

After importing the project, double-click [Prepare Mac Shaders.command](../../scripts/Prepare%20Mac%20Shaders.command).
The recorder uses the GPU and can take several minutes. It renders all eight biomes and the
final arena with default TAA settings in a private home directory. The first pass captures
the Metal source and compile options used by each shader stage. The [compiler](../../scripts/macos/compile_libraries.py)
builds the libraries in parallel. The recorder then uses those libraries to build a matching
pipeline archive. If timing changes expose additional stages, the tool compiles just those
stages and records a fresh archive. It allows up to three recording attempts and installs
only after a complete route with zero source fallbacks. Re-run after changing the GPU,
macOS, engine or game materials.
Keep the device-specific cache out of exports and Git.

The [Metal patch](godot-metal-cache.patch) reads the game's
`rendering/rendering_device/pipeline_cache/metal_archive.macos` feature override.
The local editor uses the archive automatically when running the game, including through F5.
The editor UI and project manager skip it. The stock editor ignores this setting.
Under `~/Library/Application Support/Zero Depth 090 Boost/metal/`, `biomes.metallib`
is the pipeline archive. The separate `libraries-v1/` directory holds shader libraries
keyed by source digest, Metal language version, position invariance and logging.
Game launches read these files without modifying them. Missing or rejected libraries fall
back to source compilation. At shutdown, `Metal libraries binary=… source=…` reports
the number of lazy loads served by each path, separately from pipeline hits.

The same feature override selects Godot's lazy Metal library loading, including on the
first run before an archive exists. This defers compiling shader libraries until a pipeline
uses them. An explicit `GODOT_MTL_SHADER_LOAD_STRATEGY=immediate` bypasses lazy loading
and its binary lookup. The editor keeps its usual library loading behavior.

To check a launch, look for `Metal archive loaded` in the output. For diagnostic hit and miss
counts at shutdown, launch the game with `ZD_METAL_PROBE=1`. This probes each
pipeline and retries misses normally. Use `ZD_METAL_CACHE=0`
to disable the archive, library lookup and automatic lazy loading for one launch without
deleting anything.
