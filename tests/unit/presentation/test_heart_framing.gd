extends GutTest
## Project the real camera, including presentation's inverted world Z.
const CENTER := Vector2(-32.8, 118.75)
const ASPECTS := [Vector2i(1280, 720), Vector2i(1280, 960), Vector2i(2560, 1080)]


func _rig(size: Vector2i) -> IsoRig:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	add_child_autofree(vp)
	var rig := IsoRig.new()
	vp.add_child(rig)
	rig.camera.current = true
	return rig


func _court(state: StringName) -> Dictionary:
	var anchors := PackedVector2Array()
	for i in 4:
		anchors.append(CENTER + Kin.dir(i * 1024) * 12.5)
	return {
		"active": true,
		"room": 6,
		"arena_radius": 18.0,
		"center": CENTER,
		"anchors": anchors,
		"state": state,
	}


func _clear(rig: IsoRig, point: Vector2, height: float, tag: String) -> void:
	var p := SimPlane.to_3d(point) + Vector3.UP * height
	var pixel := rig.camera.unproject_position(p)
	var uv := pixel / rig.get_viewport().get_visible_rect().size
	if not Rect2(0.077, 0.18, 0.753, 0.72).has_point(uv):
		fail_test("%s projected at %s" % [tag, uv])


func test_shots_and_obelisks_fit_between_the_health_bar_hints_and_minimap() -> void:
	for size: Vector2i in ASPECTS:
		var rig := _rig(size)
		for state: StringName in [&"lock", &"consume"]:
			var court := _court(state)
			for radius: float in [2.85, 12.5, 17.55]:
				for i in 32:
					var tag := str([size, state, radius, i])
					var player := CENTER + Kin.dir(i * 128) * radius
					rig.follow(player, court)
					rig.settle_follow()
					_clear(rig, player, 0.0, tag + " feet")
					_clear(rig, player, 2.0, tag + " head")
					_clear(rig, CENTER, 0.0, tag + " melee edge")
					_clear(rig, CENTER, 7.8, tag + " disk")
					if state == &"consume":
						for at: Vector2 in court.anchors:
							_clear(rig, at, 0.0, tag + " base")
							_clear(rig, at, 2.7, tag + " crystal")
					assert_between(rig.camera.size, 20.79, 30.0, tag + " zoom")
					if is_failing():
						return


func test_follow_opens_gradually_and_restores_regular_rooms_and_legacy_saves() -> void:
	var rig := _rig(ASPECTS[0])
	var arrival := _court(&"approach")
	var outside := CENTER - Vector2(0, 29)
	rig.follow(outside, arrival)
	rig.settle_follow()
	assert_eq(rig.position, SimPlane.to_3d(outside))
	assert_eq(rig.camera.size, rig.view_size)
	var size := rig.camera.size
	for i in 121:
		var player := outside.lerp(CENTER - Vector2(0, 17), i / 120.0)
		rig.follow(player, arrival)
		rig._process(1.0 / 60.0)
		assert_lt(absf(size - rig.camera.size), 0.15)
		size = rig.camera.size
	assert_gt(size, 20.0)
	var past := _court(&"consume")
	past.arena_radius = 13.0
	var cleared := _court(&"cleared")
	cleared.active = false
	for scene: Dictionary in [past, cleared, {}]:
		rig.follow(CENTER + Vector2.UP, _court(&"charge"))
		rig.settle_follow()
		rig.follow(outside, scene)
		rig.settle_follow()
		assert_eq(rig.position, SimPlane.to_3d(outside))
		assert_eq(rig.camera.size, rig.view_size)
