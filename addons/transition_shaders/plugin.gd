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

	const PROFILE := "application/config/custom_user_dir_name"
	var _profile: Variant

	func _get_name() -> String:
		return "ProceduralShaders"

	func _export_begin(
		features: PackedStringArray, _debug: bool, _path: String, _flags: int
	) -> void:
		if not features.has("windows") or OS.get_environment("ZERO_DEPTH_RECORD_SHADERS") == "1":
			return
		# This is an in-memory export setting. Never save the editor project
		# or change the directory for a normal Boost export.
		if OS.get_environment("ZERO_DEPTH_ART_PREVIEW") == "1" and features.has("zd_parallel"):
			_profile = ProjectSettings.get_setting(PROFILE)
			ProjectSettings.set_setting(PROFILE, "Zero Depth Studio Preview 4.8 Tuned")
			print("Art preview profile selected (Zero Depth Studio Preview 4.8 Tuned)")
		if OS.get_environment("ZERO_DEPTH_BAKED_POSES") == "1":
			_add_poses()
		var engine := str(Engine.get_version_info()["hash"])
		var prefix := "res://addons/transition_shaders/vulkan-%s" % engine
		var shared := prefix + ".zip"
		if not FileAccess.file_exists(shared):
			print("No matching shader recording for this editor. Runtime compilation enabled.")
			return
		var included := {}
		_add_groups(shared, included)
		var art := prefix + "-art.zip"
		if FileAccess.file_exists(art):
			_add_groups(art, included)
		print("Bundled %d precompiled Vulkan shader groups" % included.size())

	func _export_end() -> void:
		if _profile != null:
			ProjectSettings.set_setting(PROFILE, _profile)
			_profile = null

	## Optional additional materials from the art build. Keep the original archive
	## reusable. A later full recording takes priority for any overlapping entries.
	func _add_groups(path: String, included: Dictionary) -> void:
		var archive := ZIPReader.new()
		if archive.open(path) != OK:
			push_error("Cannot read the shader recording " + path)
			return
		var pattern := RegEx.create_from_string(
			"^[A-Za-z0-9_]+ShaderRD/[0-9a-f]{64}/[0-9a-f]{40}[.]vulkan[.]cache$"
		)
		for file in archive.get_files():
			if included.has(file):
				continue
			if pattern.search(file) == null:
				push_error("Unexpected entry in shader recording " + file)
				continue
			var bytes := archive.read_file(file)
			if bytes.slice(0, 4).get_string_from_ascii() != "GDSC":
				push_error("Invalid precompiled shader in " + file)
				continue
			add_file("res://.godot/shader_cache/" + file, bytes, false)
			included[file] = true
		archive.close()

	func _add_poses() -> void:
		var root := "res://build/pose-tables/"
		var keys := FileAccess.get_file_as_string(root + "index.txt").replace("\r", "").split(
			"\n", false
		)
		for key in keys:
			if not key.is_valid_identifier():
				push_error("Invalid baked pose key " + key)
				return
			var bytes := FileAccess.get_file_as_bytes(root + key + ".rows")
			if bytes.is_empty():
				push_error("Missing baked pose table " + key)
				return
			add_file("res://.godot/zero_depth/poses/" + key + ".rows", bytes, false)
		print("Bundled %d enemy pose tables" % keys.size())
