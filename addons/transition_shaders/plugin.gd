@tool
extends EditorPlugin
## Export only the intermediate shader code recorded by the isolated Windows
## playthrough. No device-specific pipeline caches or player files are used.

var _baker: EditorExportPlugin


func _enter_tree() -> void:
	_baker = ProceduralShaders.new()
	add_export_plugin(_baker)


func _exit_tree() -> void:
	remove_export_plugin(_baker)


class ProceduralShaders:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "ProceduralShaders"

	func _export_begin(
		features: PackedStringArray, _debug: bool, _path: String, _flags: int
	) -> void:
		if not features.has("windows") or OS.get_environment("ZERO_DEPTH_RECORD_SHADERS") == "1":
			return
		if OS.get_environment("ZERO_DEPTH_BAKED_POSES") == "1":
			_add_poses()
		var engine := str(Engine.get_version_info()["hash"])
		var path := "res://addons/transition_shaders/vulkan-%s.zip" % engine
		if not FileAccess.file_exists(path):
			print("No matching shader recording for this editor. Runtime compilation enabled.")
			return
		var archive := ZIPReader.new()
		if archive.open(path) != OK:
			push_error("Cannot read the shader recording " + path)
			return
		var pattern := RegEx.create_from_string(
			"^[A-Za-z0-9_]+ShaderRD/[0-9a-f]{64}/[0-9a-f]{40}[.]vulkan[.]cache$"
		)
		var entries := 0
		for file in archive.get_files():
			if pattern.search(file) == null:
				push_error("Unexpected entry in shader recording " + file)
				continue
			var bytes := archive.read_file(file)
			if bytes.slice(0, 4).get_string_from_ascii() != "GDSC":
				push_error("Invalid precompiled shader in " + file)
				continue
			add_file("res://.godot/shader_cache/" + file, bytes, false)
			entries += 1
		archive.close()
		print("Bundled %d precompiled Vulkan shader groups" % entries)

	func _add_poses() -> void:
		var root := "res://build/pose-tables/"
		var keys := FileAccess.get_file_as_string(root + "index.txt").split("\n", false)
		for key in keys:
			if key.is_valid_identifier():
				var bytes := FileAccess.get_file_as_bytes(root + key + ".rows")
				add_file("res://.godot/zero_depth/poses/" + key + ".rows", bytes, false)
		print("Bundled %d enemy pose tables" % keys.size())
