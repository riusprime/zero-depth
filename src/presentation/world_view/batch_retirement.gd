extends RefCounted
## Boss summons remove all threats in one tick. Hide the corresponding rows now,
## then free the detached hierarchies nearest first, within a frame budget.
var queued := {}
var _order := PackedInt32Array()
var _next := 0


func hide(batch: EnemyBatch, id: int) -> void:
	var k: int = batch._slot_of.get(id, -1)
	if k < 0 or queued.has(id):
		return
	queued[id] = true
	_order.append(id)
	batch._roots[k].visible = false
	batch._shown[k] = 0
	batch._bar_on[k] = 0
	batch._blob_on[k] = 0
	batch._dazed_on[k] = 0
	batch._ring[k] = -1
	batch._disc[k] = -1
	batch._bo_fresh = false
	batch.set_processing(id, false)
	if batch._held.has(id):
		BatchHeld.follow(batch._held[id])
	if batch._anchors.has(id):
		batch._anchors[id].visible = false


func drain(batch: EnemyBatch) -> void:
	var until := Time.get_ticks_usec() + 850
	var stop := mini(_next + 12, _order.size())
	while _next < stop:
		var id := _order[_next]
		_next += 1
		queued.erase(id)
		# Removing one row can swap the last one into its place.
		var k: int = batch._slot_of.get(id, -1)
		if k >= 0:
			var root: Node3D = batch._roots[k]
			batch.release(id, false)
			EnemyBatch.let_go(root)
		if Time.get_ticks_usec() >= until:
			break
	if _next == _order.size():
		_order.clear()
		_next = 0
