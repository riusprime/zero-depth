class_name PowerState
extends RefCounted

## Per-floor timers pause in menus. Ownership, beetle coatings, rocket and die
## stocks and the saved roll sequence cross floors through RunCarry.
const FX_LIMIT := 160
const HIT_LOG_LIMIT := 384

var clock := 0
var spokes := 0
var mirror := 0
var light_ready := false
var light_ticks := 0
var next_uid := 1
var last_attack := 0
var bell_ready := false
var sequence := 0
var barrels_until := 0
var next_shot := 0
var barrel_key := 0
var barrel_start := 0
var valve := 0
var draw_id := -1
var draw_until := 0
var draw_history := PackedVector2Array()
var draw_at := -100
var draw_spent := -1
var blocked_at := PackedInt32Array()
var struck := PackedInt32Array()
var links := PackedInt32Array()
var link_until := 0
var needles: Array[Dictionary] = []
var tasks: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var cracks: Array[Dictionary] = []
var rockets := 0
var rocket_target := -1
var rocket_aim := Vector2.ZERO
var rocket_next := 0
var rocket_index := 0
var die_next := 0
var die_target := -1
var die_aim := Vector2.ZERO
var die_left := 0
var die_index := 0
var coatings := PackedStringArray()
var beetle: Dictionary = {}
var hands: Array[Dictionary] = []
var record_until := 0
var hand_next := 0
var hand_limit := 0
var hand_share := 0
var hand_radius := 0.0
var hand_origin := Vector2.ZERO


static func ensure(w: World) -> PowerState:
	if w.powers == null:
		w.powers = PowerState.new()
	return w.powers


func uid() -> int:
	next_uid += 1
	return next_uid - 1


## One stable contract for models, audio, HUD and particles. Positions are
## anchors in the gameplay plane. Angles are the simulation's 4096-step turns.
static func row(
	key: int,
	id: StringName,
	phase: StringName,
	start: Vector2,
	end: Vector2,
	pos: Vector2,
	age: int,
	duration: int,
	radius: float,
	angle: int,
	index: int,
	value: int,
	elements := PackedStringArray()
) -> Dictionary:
	return {
		"uid": key,
		"id": id,
		"phase": phase,
		"start": start,
		"end": end,
		"pos": pos,
		"age": age,
		"duration": duration,
		"radius": radius,
		"angle": angle & 4095,
		"index": index,
		"value": value,
		"elements": elements.duplicate()
	}


func emit(
	id: StringName,
	phase: StringName,
	start: Vector2,
	end: Vector2,
	duration: int,
	radius: float,
	value := 0,
	index := 0,
	angle := -1,
	elements := PackedStringArray()
) -> void:
	if fx.size() >= FX_LIMIT:
		# Preserve individual die results over repeated combat flashes.
		var drop := 0
		while drop < fx.size() and fx[drop].phase == &"die":
			drop += 1
		if drop == fx.size():
			return
		fx.remove_at(drop)
	if angle < 0:
		angle = Kin.angle_of(end - start) if end != start else 0
	var r := row(
		uid(),
		id,
		phase,
		start,
		end,
		end,
		0,
		maxi(6, duration),
		radius,
		angle,
		index,
		value,
		elements
	)
	r.born = clock
	fx.append(r)


func advance_fx() -> void:
	for i in range(fx.size() - 1, -1, -1):
		if clock >= int(fx[i].born) + int(fx[i].duration):
			fx.remove_at(i)


func effects(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in fx:
		var r := f.duplicate(true)
		r.age = maxi(0, clock - int(r.born))
		r.erase("born")
		if r.phase in [&"rocket", &"share", &"recall", &"fissure", &"dash"]:
			r.pos = (r.start as Vector2).lerp(
				r.end, clampf(float(r.age) / int(r.duration), 0.0, 1.0)
			)
		out.append(r)
	PowerCombat.read(w, out)
	PowerMagic.read(w, out)
	return out


## The task list contains only primitive values, vectors, packed columns and
## dictionaries with string keys. Hash them in insertion order, the same order
## in which the snapshot restores them. Include partial salvos and replay marks.
static func _value(h: StateHasher, v: Variant) -> void:
	h.add_int(typeof(v))
	match typeof(v):
		TYPE_INT, TYPE_BOOL:
			h.add_int(int(v))
		TYPE_FLOAT:
			h.add_f32(v)
		TYPE_VECTOR2:
			h.add_f32(v.x)
			h.add_f32(v.y)
		TYPE_STRING, TYPE_STRING_NAME:
			h.add_string(String(v))
		TYPE_PACKED_INT32_ARRAY:
			h.add_ints(v)
		TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_ARRAY:
			h.add_int(v.size())
			for part: Variant in v:
				_value(h, part)
		TYPE_DICTIONARY:
			h.add_int(v.size())
			for key: Variant in v:
				h.add_string(str(key))
				_value(h, v[key])


func hash_into(h: StateHasher) -> void:
	if spokes != 0 or mirror != 0 or light_ticks > 0 or light_ready:
		h.add_ints(PackedInt32Array([spokes, mirror, light_ticks, int(light_ready)]))
	h.add_ints(
		PackedInt32Array(
			[
				clock,
				next_uid,
				last_attack,
				int(bell_ready),
				sequence,
				barrels_until,
				next_shot,
				barrel_key,
				barrel_start,
				valve,
				draw_id,
				draw_until,
				draw_at,
				draw_spent,
				link_until,
				rockets,
				rocket_target,
				rocket_next,
				rocket_index,
				die_next,
				die_target,
				die_left,
				die_index,
				record_until,
				hand_next,
				hand_limit,
				hand_share
			]
		)
	)
	h.add_f32(hand_radius)
	for v in [
		draw_history,
		blocked_at,
		struck,
		links,
		needles,
		tasks,
		fx,
		cracks,
		rocket_aim,
		die_aim,
		coatings,
		beetle,
		hands,
		hand_origin
	]:
		_value(h, v)
