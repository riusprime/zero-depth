extends "fold_review.gd"
## Inspect the live floor after warming, including the actual pose, material
## and geometry chosen for each crowd entry. Compare with the standalone rig.

const Foes := preload("res://src/presentation/world_view/biome_foes/avatar.gd")
const HAND := [
	ActorStore.Kind.VOID_STALKER,
	ActorStore.Kind.VOID_SENTRY,
	ActorStore.Kind.VOID_KNIGHT,
	ActorStore.Kind.VOID_RAY,
	ActorStore.Kind.VOID_BLOOM,
	ActorStore.Kind.VOID_WEAVER,
]


func _region() -> void:
	_step(_world.boss_flow.arrive_left + 2)
	var altar := _reader.fusion_shrine()
	if not altar.is_empty():
		_put(altar.pos + Vector2(1.0, -0.5))
		_step(2)
		_focus(altar.pos, 5.1)
		await _save("altar", 32)
		_focus(altar.pos, 16.8)
		await _save("altar-room", 8)
	var f := _world.floor_layout
	var hero := f.rooms[1].get_center()
	_put(hero)
	var north := Vector2(-1, 1).normalized()
	var sideways := Vector2(1, 1).normalized()
	for i in HAND.size():
		var row := 3.75 if i < 3 else 1.65
		var at := hero + north * row + sideways * ((i % 3) - 1) * 2.45
		if i >= 3 and i % 3 == 1:
			at -= north * 0.19
		if _world.add_enemy(HAND[i], at) <= 0:
			push_error("Missing native actor " + str(HAND[i]))
			_failed = true
	for tick in 139:
		_step(1)
		_focus(hero + north * 2.36, 10.1)
		if tick in [12, 31, 48, 63, 81, 117, 136]:
			await _save("details-%d" % tick, 6)
			if tick in [31, 63, 136]:
				_inspect(tick)
		elif tick % 3 == 0:
			await RenderingServer.frame_post_draw


func _inspect(tick: int) -> void:
	var actors := _main.view.actors
	var crowd := actors.vat_crowd
	for key in crowd._looks:
		var s: Dictionary = crowd._looks[key]
		var mesh: ArrayMesh = s.mm.mesh
		var mmi: MultiMeshInstance3D = s.mmi
		for e in s.entries:
			var avatar := e[2] as Foes
			if avatar == null or not avatar.kind in HAND:
				continue
			var shape := crowd.instance_of(avatar)
			var ref := VatBake.reference_of(avatar.kind, avatar.enemy_tint, avatar.role_glow)
			var control := VatBake.build_mesh(ref)
			ref.free()
			print(
				"RIG ",
				tick,
				" actor ",
				avatar.kind,
				" chosen ",
				avatar.name,
				" pose ",
				s.pose.key,
				" surface ",
				mesh.surface_get_array_len(0),
				" expected ",
				control.surface_get_array_len(0),
				" key ",
				key,
				" glow ",
				avatar.glow_energy(),
				" pos ",
				shape.get("xf", Transform3D()).origin,
				" rise ",
				avatar._rise,
				" alpha ",
				mmi.transparency,
				" on ",
				mmi.is_visible_in_tree(),
				" lifted ",
				avatar.vat_lift(),
				" color ",
				shape.get("color"),
				" mesh ",
				mesh.get_rid(),
				" parent ",
				mmi.get_parent().name
			)
			if mesh.surface_get_array_len(0) != control.surface_get_array_len(0):
				push_error("A different surface was selected by the warmed crowd")
				_failed = true
