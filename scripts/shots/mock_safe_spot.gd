extends SceneTree
## G2 mockups for the safe-spot signal (owner Q6: "the arrow, it's very small and it's difficult to see, so we need to
## find a way that the player can notice that this is happening, then be able to locate the circle"). A real World
## (TideLab's walled 24 m room, the Tidecaller on the Frozen Shore) stepped tick by tick into a High Tide's cast, the
## hero far from the dry circle, drawn by the real WorldViewRoot and HUD at the game's own camera size, centred on
## the hero. Three wordless looks, each added here over the real view:
## - A: the arrow on the inner ring drawn much bigger, with a dark halo and a stronger pulse, and the pack's light
##   pulse (bx_pulse_light) rippling out of the circle;
## - B: the pack's light pillar (bx_pillar_light) rising tall out of the circle, seen from anywhere on screen;
## - C: the floor darkening everywhere but round the circle as the water comes, the circle left bright.
## B and C keep today's arrow. A tool, not a test, and mockup only: nothing here is in the game until the owner picks.
## Needs a renderer (off screen):
##   godot --path . --position -10000,-10000 --audio-driver Dummy --resolution 1920x1080 \
##     -s scripts/shots/mock_safe_spot.gd -- variant=A
## `compose=1` instead lays the three shots side by side (each at a third). Writes build/shots/v0.12.5/g2_q6/.

const OUT := "res://build/shots/v0.12.5/g2_q6/"
const SIZE := Vector2i(1920, 1080)
const BOSS_AT := Vector2(-6.0, 6.0)
const HERO_AT := Vector2(6.3, 4.0)
## The game's own camera size (IsoRig.view_size).
const VIEW := 17.0
const NEVER := 9
const SETTLE := 14
## Ticks into the cast at the shot (of its 150): the water half up, the player still has time to walk.
const INTO_CAST := 80
## A: the arrow's size against today's (ObjectiveHints draws ARROW_PX x 1.6).
const BIG_ARROW := 2.8
const PILLAR := "res://assets/BinbunVFX/magic_areas/effects/pillar_area/pillar_area_vfx_01.tscn"
const WARM := Color(1.0, 0.86, 0.5)
const GOLD := Color(1.0, 0.74, 0.25)
const DARK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec2 room_size = vec2(24.0);
uniform vec2 dry_at = vec2(0.0);
uniform float dry_r = 4.0;
uniform float amount = 0.6;
uniform vec3 shade = vec3(0.01, 0.03, 0.08);
void fragment() {
	vec2 p = (UV - vec2(0.5)) * room_size;
	float d = length(p - dry_at);
	float far = smoothstep(dry_r + 0.3, dry_r + 5.0, d);
	ALBEDO = shade;
	ALPHA = amount * (0.55 + 0.45 * far) * smoothstep(dry_r - 0.1, dry_r + 0.6, d);
}
"""


## A: today's ring arrow, much bigger, over a dark halo so it reads on water and ice alike.
class BigArrows:
	extends Control
	var hints: ObjectiveHints
	var t := 0.0

	func _init() -> void:
		name = "MockBigArrows"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		var k := size.y / ObjectiveHints.REF_H
		var c := GOLD  # the dry circle's own warm colour, so the arrow and the circle read as one thing
		var pulse := 0.6  # the frame is held near the pulse's top
		var px := ObjectiveHints.ARROW_PX * BIG_ARROW * k * (1.0 + 0.22 * pulse)
		for m: Dictionary in hints.shown():
			var at: Vector2 = m["at"]
			var dir: Vector2 = m["dir"]
			if m["mode"] == ObjectiveHints.PING:
				dir = Vector2.DOWN
				at += Vector2(0, -80.0 * k)
			var side := dir.orthogonal() * px * 0.62
			var back := at - dir * px
			var tri := PackedVector2Array([at, back + side, back + dir * px * 0.3, back - side])
			draw_circle(at - dir * px * 0.45, px * 1.5, Color(c, 0.08 + 0.06 * pulse))
			draw_circle(at - dir * px * 0.45, px * 1.0, Color(c, 0.10 + 0.06 * pulse))
			var rim := tri.duplicate()
			rim.append(tri[0])
			draw_polyline(rim, Color(0.01, 0.02, 0.06, 0.7), 6.0 * k, true)
			draw_colored_polygon(tri, Color(c, 0.97))
			draw_polyline(rim, c.lightened(0.6), 2.0 * k, true)
			# A second, smaller chevron behind the first: the arrow reads as moving toward the circle.
			var back2 := back - dir * px * 0.85
			var side2 := side * 0.75
			draw_polyline(
				PackedVector2Array([back2 + side2, back2 + dir * px * 0.45, back2 - side2]),
				Color(c, 0.75),
				5.0 * k,
				true
			)


var _vp: SubViewport
var _world: World
var _view: WorldViewRoot
var _hud: Hud
var _reader: WorldReader
var _boss := -1
var _variant := "A"
var _stage := 0
var _wait := 12
var _run := 0
var _hold := FormPackHold.new()
var _dark: MeshInstance3D
var _dark_mat: ShaderMaterial
var _pillar: Node3D


func _initialize() -> void:
	var args := ScriptArgs.parse()
	_variant = String(args.get("variant", _variant)).to_upper()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if String(args.get("compose", "0")) == "1":
		_compose()
		quit(0)
		return
	TranslationServer.set_locale("en")
	var repo := ContentRepository.load_all()
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var s := TideLab.fight(HERO_AT, BOSS_AT)
	_world = s[0]
	_boss = s[1]
	TideLab.hush(_world, _boss)
	var d := TideLab.dance(_world, _boss)
	d.rip_phase = NEVER
	d.mael_phase = NEVER
	d.ht_phase = 2
	TideLab.set_phase(_world, _boss, 2)
	_world.step(InputFrame.new())
	_reader = WorldReader.new(_world)
	_view = WorldViewRoot.new()
	_vp.add_child(_view)
	var biome: BiomeDefinition = repo.get_def(&"biomes", &"frozen_shore")  # floor 4, the Tidecaller's
	_view.stage.mood = biome.mood
	_view.stage.prop_style = biome.id
	_view.stage.look = biome.look
	_view.setup(_reader, biome.palette, 14.0)
	_view.rig.view_size = VIEW
	_view.rig.camera.size = VIEW
	_view.rig.snap_to(SimPlane.to_3d(HERO_AT))
	_view.rig.set_process(false)
	_view.rig.set_physics_process(false)
	_view.rig.camera.current = true
	_view.tide_dance.set_process(false)
	_view.maelstrom.set_process(false)
	_hold.pack = _view.pack_fx
	_hud = Hud.new()
	_vp.add_child(_hud)
	_hud.objective_hints.gate = _always
	if _variant == "A":
		var big := BigArrows.new()
		big.hints = _hud.objective_hints
		_hud.add_child(big)
		_hud.move_child(big, _hud.objective_hints.get_index() + 1)
	if _variant == "C":
		var sh := Shader.new()
		sh.code = DARK_SHADER
		_dark_mat = ShaderMaterial.new()
		_dark_mat.shader = sh
		_dark_mat.render_priority = -1
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		_dark = MeshInstance3D.new()
		_dark.mesh = plane
		_dark.material_override = _dark_mat
		_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dark.visible = false
		_view.add_child(_dark)


func _always(_reason: StringName) -> bool:
	return true


func _step(n: int) -> void:
	for k in n:
		_world.actors.set_pos(0, HERO_AT)
		_world.actors.max_hp[0] = 120  # shot setup: an ordinary bar, refilled each tick
		_world.actors.hp[0] = 120
		_world.step(InputFrame.new())
		_view.sync()
		_view.tide_dance.advance(1.0 / 60.0)
		_view.maelstrom.advance(1.0 / 60.0)
		_hud.sync(_reader)
		_mock()
	if _variant == "A":
		_hud.objective_hints.modulate.a = 0.0  # A draws its own, bigger arrow in its place


## The variant's look on the dry circle, each frame while the High Tide is on.
func _mock() -> void:
	var ht: Dictionary = _reader.boss_dance().get("high_tide", {})
	_hold.begin()
	if not ht.is_empty():
		var at := SimPlane.to_3d(ht["centre"], 0.06)
		var r := float(ht["radius"])
		match _variant:
			"A":
				_hold.put(
					&"pulse",
					&"bx_pulse_light",
					&"area",
					Transform3D(Basis.from_scale(Vector3.ONE * r * 1.4), at),
					{&"primary": GOLD, &"secondary": Color(1.0, 0.55, 0.15), &"emission": 3.0}
				)
			"B":
				# The pack's light pillar (the scene bx_pillar_light plays), placed directly and held at full
				# strength (its RESET pose): its own "main" fades it out within a second, and the real look would
				# hold it for the whole cast.
				if _pillar == null:
					_pillar = (load(PILLAR) as PackedScene).instantiate() as Node3D
					_pillar.set("primary_color", WARM)
					_pillar.set("secondary_color", GOLD)
					_pillar.set("light_color", GOLD)
					_view.add_child(_pillar)
					var ap := _pillar.get_node_or_null("AnimationPlayer") as AnimationPlayer
					if ap != null:
						ap.play(&"RESET")
						ap.advance(0.0)
						ap.pause()
				_pillar.transform = Transform3D(
					Basis.from_scale(Vector3(r * 0.85, r * 2.5, r * 0.85)), at
				)
			"C":
				var room: Rect2 = _reader.boss_dance().get("room", Rect2())
				_dark.visible = true
				_dark.position = SimPlane.to_3d(room.get_center(), 0.035)
				_dark.scale = Vector3(room.size.x, 1.0, room.size.y)
				var off := SimPlane.to_3d(ht["centre"]) - SimPlane.to_3d(room.get_center())
				_dark_mat.set_shader_parameter("room_size", room.size)
				_dark_mat.set_shader_parameter("dry_at", Vector2(off.x, off.z))
				_dark_mat.set_shader_parameter("dry_r", r)
				var cast := int(ht["cast"])
				var share := float(cast) / 1000.0 if cast >= 0 else 1.0
				_dark_mat.set_shader_parameter("amount", 0.35 + 0.6 * share)
	_hold.end()


func _until(effect: StringName, limit: int) -> void:
	var seq := (
		_world.events_since(0).back().seq as int if not _world.events_since(0).is_empty() else 0
	)
	for k in limit:
		if not JudgeLab.effects(_world, effect, seq).is_empty():
			return
		_step(1)


func _process(_delta: float) -> bool:
	if _world == null:  # compose=1: no world built
		return true
	if _run > 0:
		_step(1)
		_run -= 1
		return false
	if _wait > 0:
		_wait -= 1
		_hud.sync(_reader)
		return false
	match _stage:
		0:
			_until(BossDance.HT_CAST, 900)
			_run = INTO_CAST
			_wait = SETTLE
		1:
			_save()
			quit(0)
			return true
	_stage += 1
	return false


func _save() -> void:
	var ht: Dictionary = _reader.boss_dance()["high_tide"]
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT + "safe_spot_%s.png" % _variant)
	img.save_png(path)
	print(
		(
			"mock_safe_spot: %s  tick %d centre %s radius %.1f cast %d hero %s hints %s pack %s"
			% [
				path,
				_world.tick,
				ht["centre"],
				ht["radius"],
				ht["cast"],
				HERO_AT,
				_hud.objective_hints.shown().map(func(m: Dictionary) -> String: return m["mode"]),
				_hold.count()
			]
		)
	)


## The three shots side by side, each at a third of its size.
func _compose() -> void:
	var w := SIZE.x / 3
	var h := SIZE.y / 3
	var out := Image.create(w * 3 + 8, h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.05, 0.05, 0.08))
	for k in 3:
		var v: String = ["A", "B", "C"][k]
		var img := Image.load_from_file(
			ProjectSettings.globalize_path(OUT + "safe_spot_%s.png" % v)
		)
		if img == null:
			push_error("mock_safe_spot: no shot %s" % v)
			continue
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(k * (w + 4), 0))
	var path := ProjectSettings.globalize_path(OUT + "safe_spot_ABC.png")
	out.save_png(path)
	print("mock_safe_spot: ", path)
