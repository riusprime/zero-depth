extends LatchedReader
## View of the frozen final volley. Only the Heart or a room that can summon it
## needs this reader. The authoritative projectile columns remain untouched.

var _scene := {}
var _stamp := -1
var _center := Vector2.ZERO
var _held := {}
var _owner := -1
var _fall := 0.0


static func for_floor(
	r: WorldReader, reserved: bool, encounters: PackedInt32Array
) -> LatchedReader:
	var kinds := r.floor_boss_kinds() if encounters.is_empty() else encounters
	if reserved or kinds.has(KIND_HEART_OF_THE_ABYSS) or not r.abyss().is_empty():
		return new(r)
	return LatchedReader.new(r)


func settle() -> void:
	super.settle()
	# The body and the arena read this same detached record later in the sync.
	_scene = super.abyss()
	_stamp = tick()
	match _scene.get("state", &""):
		&"victory", &"collapse":
			_center = _scene.center
			if _owner != int(_scene.actor_id):
				_capture(int(_scene.actor_id))
			_fall = HeroFxBudget.final_fade(int(_scene.age))
			if _fall >= 1.0:
				swallowed = _held
		&"cleared":
			# Continue can open after the entire collapse, even before a single step
			# of the old shots. The campaign altar takes the next shared ID after
			# the hold. It stays recorded after pickup. Free play has no such marker.
			if _owner < 0 and int(_scene.altar_id) > 0:
				_capture(0, int(_scene.altar_id))
			_fall = 0.0
			swallowed = _held
			if not _held.is_empty() and projectile_count() == 0 and fusion_effects().is_empty():
				_held.clear()
		_:
			_fall = 0.0
			if _owner >= 0:
				_owner = -1
				_held.clear()
				swallowed = {}


func _capture(id: int, before := -1) -> void:
	_owner = id
	_held = {}
	swallowed = {}
	var ids := projectile_ids_column()
	var teams := projectile_team_column()
	for i in ids.size():
		if teams[i] == 0 and (before < 0 or ids[i] < before):
			_held[ids[i]] = true
	# A broken wave can leave fins long after the projectile has gone. Capture only
	# the stable flight IDs so the old spray cannot reappear when gameplay resumes.
	for m in fusion_effects():
		if before > 0 and m.target >= before:
			continue
		if m.target > 0 and m.kind in [&"fin", &"ice_break", &"surge"]:
			_held[m.target] = true


func abyss() -> Dictionary:
	return _scene if _stamp == tick() else super.abyss()


func projectile_pos(i: int) -> Vector2:
	var p := super.projectile_pos(i)
	if _fall > 0.0 and _held.has(projectile_id(i)):
		return _drift(p)
	return p


func projectile_radius(i: int) -> float:
	var r := super.projectile_radius(i)
	if _fall > 0.0 and _held.has(projectile_id(i)):
		return r * maxf(0.06, 1.0 - _fall)
	return r


func projectile_pos_before(id: int) -> Variant:
	# Two simulation ticks may share a frame. Interpolate from the previous displayed
	# position, since the simulation cannot provide a position during the hold.
	if _fall > 0.0 and _held.has(id):
		return null
	return super.projectile_pos_before(id)


func _drift(p: Vector2) -> Vector2:
	if ViewPrefs.reduced_motion:
		return p
	var turn := (p - _center).orthogonal() * (0.32 * _fall * (1.0 - _fall))
	return p.lerp(_center, _fall) + turn


func wave_shots() -> Array[Dictionary]:
	var list := super.wave_shots()
	if not swallowed.is_empty():
		for i in range(list.size() - 1, -1, -1):
			if swallowed.has(list[i].id):
				list.remove_at(i)
	return list


func void_shots() -> Array[Dictionary]:
	# This weapon has its own detached rows, outside the ordinary shot routes.
	var list := super.void_shots()
	if _held.is_empty():
		return list
	for i in range(list.size() - 1, -1, -1):
		var shot := list[i]
		if swallowed.has(shot.id):
			list.remove_at(i)
		elif _fall > 0.0 and _held.has(shot.id):
			shot.pos = _drift(shot.pos)
			shot.fade = 1.0 - _fall
	return list


func modifier_marks() -> Dictionary:
	# The compact poison badge already shows the stacks on the Heart. A second
	# green dot at chest level would float in the shaft even after the boss vanished.
	var marks := super.modifier_marks()
	if _scene.get("active", false):
		var drops: PackedVector2Array = marks.poisoned
		var index := drops.find(_scene.center)
		if index >= 0:
			drops.remove_at(index)
			marks.poisoned = drops
	return marks
