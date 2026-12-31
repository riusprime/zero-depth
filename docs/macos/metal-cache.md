# Metal pipeline cache for Zero Depth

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

After importing the project, double-click [Prepare Mac Shaders.command](../../scripts/Prepare%20Mac%20Shaders.command).
The recorder uses the GPU and can take several minutes. It renders all eight biomes and the
final arena with the default TAA settings, using the existing transition checks and a private
home directory. It only installs shader data after all routes succeed. Re-run it after changing
the GPU, macOS, engine or game materials. Keep the device-specific cache out of exports and Git.

The [Metal patch](godot-metal-cache.patch) reads the game's
`rendering/rendering_device/pipeline_cache/metal_archive.macos` feature override.
The local editor uses the archive automatically when running the game, including through F5.
The editor UI and project manager skip it. The stock editor ignores this setting.
The archive lives at `~/Library/Application Support/Zero Depth 090 Boost/metal/biomes.metallib`.
Game launches read it without writing to it. Missing variants compile normally.

The same feature override selects Godot's lazy Metal library loading, including on the
first run before an archive exists. This defers compiling shader libraries until a pipeline
uses them. Set `GODOT_MTL_SHADER_LOAD_STRATEGY=immediate` to compare against archive-only
behavior. With no override, the editor keeps its usual library loading behavior.

To check a launch, look for `Metal archive loaded` in the output. For diagnostic hit and miss
counts at shutdown, launch the game with `ZD_METAL_PROBE=1`. This probes each
pipeline and retries misses normally. Use `ZD_METAL_CACHE=0`
to disable both changes for one launch without deleting the archive.
