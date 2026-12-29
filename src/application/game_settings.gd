class_name GameSettings
extends RefCounted
## Options the player sets once and keeps, stored in the profile's "settings" section and applied to the engine.
## Adapted from Deathventory's GameSettings: language through TranslationServer, no key table (InputRemap owns
## bindings). Display changes are skipped when headless, so tests never resize a window.

const BUSES: Array[String] = ["Master", "Music", "Effects", "Ambience", "SFX", "UI", "BossDoor"]
## Where each bus sends: world sounds (SFX, ducked under boss telegraphs) and menus/alerts (UI) both
## sit under Effects, so the Effects volume covers them; the biome loops have their own Ambience volume.
const BUS_SENDS := {
	"Music": "Master",
	"Effects": "Master",
	"Ambience": "Master",
	"SFX": "Effects",
	"UI": "Effects",
	"BossDoor": "Effects"
}
const FRAME_CAPS: Array[String] = ["30", "60", "120", "144", "off"]
const LANGUAGES: Array[String] = ["en", "es"]
## v0.3.0 O + AU: the volumes the Options screen shows (0-100), applied to these buses when they exist. Sound
## effects move Effects, which carries both the world sounds (SFX) and the menu/alert sounds (UI).
const VOLUME_BUSES := {
	"audio/master": "Master",
	"audio/music": "Music",
	"audio/sfx": "Effects",
	"audio/ambience": "Ambience"
}
const WINDOW_MODES: Array[String] = ["windowed", "fullscreen"]
const RENDER_SCALES: Array[String] = ["50", "67", "75", "85", "100"]
const COLOUR_MODES: Array[String] = ["off", "protanopia", "deuteranopia", "tritanopia"]
## The attack effects' density (ViewPrefs.effects_density, AttackFormView).
const EFFECTS_DENSITIES: Array[String] = ["low", "medium", "high"]
## N8, accessibility: the interface scale (%): every menu, the HUD and their text grow or shrink with it
## (the window's content scale; the 3D view is not scaled). Layouts are built for 1920×1080 at 100; 110 is the most the
## pick panel takes at 1280×720 (at 125 its column overflows the 864 px it is given: v0.7.5 evidence/SMALL_THINGS.md).
const UI_SCALES: Array[String] = ["90", "100", "110"]
## The keys whose change is the window or the 3D view: applied together, once, after the rest.
const DISPLAY_KEYS: Array[String] = ["window_mode", "render_scale", "resolution", "upscaler"]
## Starting values; the shipped look stays the default.
const DEFAULTS := {
	"audio/master": 80,
	"audio/music": 65,
	"audio/sfx": 80,
	"audio/ambience": 60,
	"window_mode": "windowed",
	"render_scale": "100",
	"resolution": "native",  # GraphicsSettings.RESOLUTIONS
	"upscaler": "bilinear",  # GraphicsSettings.UPSCALERS
	"shadows": "high",  # GraphicsSettings.SHADOW_LEVELS
	"ambient_occlusion": "on",
	"glow": "on",
	"anti_aliasing": "off",  # GraphicsSettings.ANTI_ALIASING
	"texture_filtering": "4x",  # GraphicsSettings.TEXTURE_FILTERS
	"reduced_motion": "off",
	"colour_mode": "off",
	"captions": "off",
	"vsync": "on",
	"shake": "on",
	"show_fps": "off",  # FpsCounter
	"aim_assist": "on",  # AimAssist: the aim bends a little toward an enemy
	"outline": "off",
	"lighting": "high",
	"effects_density": "high",
	"frame_cap": "off",
	"language": "en",
	"hints": "on",  # The first-run hints (HintStore)
	"boss_hints": "on",  # The boss hint arrow (MechanicHints)
	"ui_scale": "100",  # UI_SCALES
	"hit_stop": "on",  # The Blade's hit-stop, a look only (read by the view)
	"enemy_shadows": "proxy",  # ViewPrefs.enemy_shadows ("proxy" or "blob"), a look only
	"enemy_vat": "on",  # ViewPrefs.enemy_vat ("on" / "off"), a look only (on: owner, 2026-11-06)
}


## The separate Windows build starts at the tested native quality settings.
## An existing profile, even a profile with no overrides, owns its choices.
static func prepare_first_run(profile: ProfileStore) -> void:
	if profile.path != ProfileStore.PLAYER_PATH or FileAccess.file_exists(profile.path):
		return
	if (
		ProjectSettings.get_setting("application/config/custom_user_dir_name", "")
		not in [
			"Zero Depth 090 Boost",
			"Zero Depth Art Preview",
			"Zero Depth Studio Preview",
			"Zero Depth 4.8 Tuned",
			"Zero Depth Studio Preview 4.8 Tuned"
		]
	):
		return
	var windowed := (
		OS.get_cmdline_args().has("--windowed")
		or OS.get_cmdline_user_args().has("--start-windowed")
	)
	_first_look(profile, windowed)


static func _first_look(profile: ProfileStore, windowed: bool) -> void:
	var settings := profile.section("settings")
	if settings.is_empty():
		settings.merge(
			{
				"window_mode": "windowed" if windowed else "fullscreen",
				"vsync": "off",
				"show_fps": "on",
				"anti_aliasing": "taa",
				"texture_filtering": "2x",
				"ambient_occlusion": "off",
				"glow": "off"
			}
		)


static func get_value(profile: ProfileStore, key: String) -> Variant:
	return profile.section("settings").get(key, DEFAULTS.get(key))


static func set_value(profile: ProfileStore, key: String, value: Variant) -> void:
	profile.section("settings")[key] = value
	apply_one(profile, key)


static func apply_all(profile: ProfileStore) -> void:
	ensure_buses()
	# All four display options share one viewport reconfiguration at startup.
	apply_many(profile, DEFAULTS.keys())


static func apply_one(profile: ProfileStore, key: String) -> void:
	apply_many(profile, [key])


## Applies `keys` as one change: the window mode first, then the size and the 3D view once however many of them
## changed (a mode switch and a resize in the same frame is what upset the window), then everything else.
static func apply_many(profile: ProfileStore, keys: Array) -> void:
	var display := false
	for key: String in keys:
		if key == "window_mode":
			_apply_window_mode(String(get_value(profile, key)))
		if DISPLAY_KEYS.has(key):
			display = true
		else:
			_apply_key(profile, key)
	if display:
		GraphicsSettings.apply_display(profile)


static func _apply_window_mode(value: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := (
		DisplayServer.WINDOW_MODE_FULLSCREEN
		if value == "fullscreen"
		else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


static func _apply_key(profile: ProfileStore, key: String) -> void:
	var v: Variant = get_value(profile, key)
	match key:
		"audio/master", "audio/music", "audio/sfx", "audio/ambience":
			var bus := AudioServer.get_bus_index(VOLUME_BUSES[key])
			if bus >= 0:
				AudioServer.set_bus_volume_db(
					bus, linear_to_db(clampf(float(v) / 100.0, 0.0001, 1.0))
				)
		"shadows":
			GraphicsSettings.apply_shadows(String(v))
		"ambient_occlusion":
			GraphicsSettings.ambient_occlusion = String(v) != "off"
		"glow":
			GraphicsSettings.glow = String(v) != "off"
		"anti_aliasing":
			GraphicsSettings.set_anti_aliasing(String(v))
		"texture_filtering":
			GraphicsSettings.apply_texture_filtering(String(v))
		"language":
			TranslationServer.set_locale(String(v))
		"ui_scale":
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null:
				tree.root.content_scale_factor = clampf(float(v) / 100.0, 0.5, 2.0)
		"frame_cap":
			Engine.max_fps = 0 if String(v) == "off" else int(v)
		"vsync":
			if DisplayServer.get_name() != "headless":
				var mode := (
					DisplayServer.VSYNC_ENABLED
					if String(v) == "on"
					else DisplayServer.VSYNC_DISABLED
				)
				if DisplayServer.window_get_vsync_mode() != mode:
					DisplayServer.window_set_vsync_mode(mode)


## Every bus in BUSES exists, in that order, sending as BUS_SENDS says (a bus sends only to one before it).
static func ensure_buses() -> void:
	for name in BUSES:
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, name)
			AudioServer.set_bus_send(i, BUS_SENDS.get(name, "Master"))
			if name == "Effects":
				# Catch simultaneous hits and explosions without lifting the noise floor.
				var limiter := AudioEffectHardLimiter.new()
				limiter.ceiling_db = -1.5
				AudioServer.add_bus_effect(i, limiter)
			if name == "BossDoor":
				_build_door_mix(i)


## The grind and impact are mostly below 90 Hz. Leave headroom for the
## stone scrape and upper strike on small speakers, with the same ceiling
## where the opening sound overlaps the final impact.
static func _build_door_mix(bus: int) -> void:
	var eq := AudioEffectEQ6.new()
	var gains := [-11.0, 0.0, 9.0, 11.0, 9.0, 2.0]
	for band in gains.size():
		eq.set_band_gain_db(band, gains[band])
	AudioServer.add_bus_effect(bus, eq)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(bus, limiter)
