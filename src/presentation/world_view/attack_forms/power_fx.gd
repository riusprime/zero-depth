extends RefCounted
## Share a slice of the existing mesh budget. All three groups get a chance to
## place their primary silhouettes before a large stack can suppress the rest.

const HANDLED := {
	&"flywheel": 1,
	&"blood_mirror": 1,
	&"last_light": 1,
	&"pressure_valve": 0,
	&"draw_cut": 0,
	&"field_hospital": 0,
	&"bellringer": 1,
	&"wall_of_needles": 1,
	&"passing_sentence": 1,
	&"spell_fault_line": 1,
	&"spell_rune_beetle": 2,
	&"spell_second_hand": 2,
	&"crossfire": 2,
	&"treasure_fleet": 2,
	&"bad_luck_charm": 2,
}
var guard := preload("guard_powers.gd").new()
var impacts := preload("impact_powers.gd").new()
var figures := preload("reliquary_fx.gd").new()
var marks: Array[Dictionary] = []
var _mask := 0
var _present := Vector3i.ZERO


func sync(host: AttackFormCanvas, reader: WorldReader) -> void:
	var mask := reader.power_mask()
	if _mask != mask:
		_mask = mask
		guard.prepare(host, reader)
		impacts.prepare(host, reader)
		figures.prepare(host, reader)
	if mask == 0 and marks.is_empty():
		return
	marks = reader.power_effects()
	figures.player = SimPlane.to_3d(reader.player_pos())
	_present = Vector3i.ZERO
	for m in marks:
		var k: int = HANDLED.get(m.id, -1)
		if k >= 0:
			_present[k] = 1
	if _present.z == 0:
		figures.hide_models()


func draw(host: AttackFormCanvas, fraction: float) -> void:
	var groups := _present.x + _present.y + _present.z
	if marks.is_empty() or groups == 0:
		return
	# Keep room for player projectiles in even the largest staged bursts.
	var left := maxi(0, host._mesh_left - host.mesh_cap() / 4)
	var before := host._mesh_left
	if _present.x > 0:
		guard.fraction = fraction
		guard.draw(host, marks, left / groups)
		groups -= 1
		left = maxi(0, left - (before - host._mesh_left))
		before = host._mesh_left
	if _present.y > 0:
		impacts.fraction = fraction
		impacts.draw(host, marks, left / groups)
		left = maxi(0, left - (before - host._mesh_left))
	if _present.z > 0:
		figures.fraction = fraction
		figures.draw(host, marks, left)


func clear() -> void:
	_mask = 0
	marks = []
	_present = Vector3i.ZERO
	figures.hide_models()
