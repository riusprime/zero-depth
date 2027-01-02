extends RefCounted
## Keep this helper independent of Main's script graph. The scene loader
## needs it before the first game resource is loaded.
const SOURCE := "user://metal/shaders-v1"
const FLAG := "rendering/rendering_device/pipeline_cache/metal_archive"


static func enabled() -> bool:
	return (
		OS.has_feature("macos")
		and not Engine.is_editor_hint()
		and DisplayServer.get_name() != "headless"
		and RenderingServer.get_current_rendering_driver_name() == "metal"
		and OS.get_environment("ZD_METAL_CACHE") != "0"
		and ProjectSettings.has_setting(FLAG)
		and ProjectSettings.get_setting_with_override(FLAG) == true
	)


## Godot needs its own shader data before it can request a Metal library.
## Restore missing entries from the prepared bundle on the scene reader,
## before loading any game materials. Godot selects its own version keys.
static func restore_shaders() -> void:
	if not enabled() or not DirAccess.dir_exists_absolute(SOURCE):
		return
	var restored := 0
	for family in DirAccess.get_directories_at(SOURCE):
		if not family.ends_with("ShaderRD"):
			continue
		for version in DirAccess.get_directories_at(SOURCE.path_join(family)):
			var relative := family.path_join(version)
			var src := SOURCE.path_join(relative)
			var dst := "user://shader_cache".path_join(relative)
			if DirAccess.make_dir_recursive_absolute(dst) != OK:
				return
			for file in DirAccess.get_files_at(src):
				if not file.ends_with(".metal.cache"):
					continue
				var target := dst.path_join(file)
				if FileAccess.file_exists(target):
					continue
				var temp := target + ".%d.tmp" % OS.get_process_id()
				if DirAccess.copy_absolute(src.path_join(file), temp) != OK:
					DirAccess.remove_absolute(temp)
					return
				if FileAccess.file_exists(target) or DirAccess.rename_absolute(temp, target) != OK:
					DirAccess.remove_absolute(temp)
					continue
				restored += 1
	if restored:
		print("Metal restored Godot shaders: ", restored)
