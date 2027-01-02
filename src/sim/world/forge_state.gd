class_name ForgeState
extends RefCounted
## The shrine and attacks belong to this floor. Only the owned recipes carry across floors.
## Mark lifetimes are measured in live ticks so looking at a card cannot consume a stored attack.

var entry := -1
var open := false
var used_tick := -1
var result := -1
var marks: Array[Dictionary] = []


## Shared world-space record for active terrain, moving interceptors and short impact cues.
## All marks use the same fields, including paths for curved rails and hit IDs for travelling waves.
func add(
	recipe: int, kind: StringName, a: Vector2, b: Vector2, span: int, dmg: int, radius: float
) -> Dictionary:
	var mark := {
		"recipe": recipe,
		"kind": kind,
		"a": a,
		"b": b,
		"span": span,
		"left": span,
		"dmg": dmg,
		"radius": radius,
		"target": -1,
		"n": 0,
		"points": PackedVector2Array(),
		"hits": PackedInt32Array(),
	}
	marks.append(mark)
	return mark


func clear_recipe(recipe: int) -> void:
	for k in range(marks.size() - 1, -1, -1):
		if marks[k].recipe == recipe:
			marks.remove_at(k)


func hash_into(h: StateHasher) -> void:
	if entry < 0 and marks.is_empty():
		return
	h.add_int(entry)
	h.add_int(int(open))
	h.add_int(used_tick)
	h.add_int(result)
	h.add_int(marks.size())
	for m in marks:
		h.add_int(m.recipe)
		h.add_string(m.kind)
		h.add_f32(m.a.x)
		h.add_f32(m.a.y)
		h.add_f32(m.b.x)
		h.add_f32(m.b.y)
		h.add_int(m.span)
		h.add_int(m.left)
		h.add_int(m.dmg)
		h.add_f32(m.radius)
		h.add_int(m.target)
		h.add_int(m.n)
		h.add_int(m.points.size())
		for p: Vector2 in m.points:
			h.add_f32(p.x)
			h.add_f32(p.y)
		h.add_ints(m.hits)
		if m.has("wand"):
			h.add_string(CanonicalValue.sha256_hex(m.wand))
