extends RefCounted
## The same models are used on the portal stage, in a run and in the trial room.
const Keeper := preload("keeper.gd")
const Reed := preload("reed.gd")
const Summoner := preload("crescent.gd")
const Engineer := preload("pincer.gd")
const LINEUP := [Reed, Keeper, Summoner, Engineer]


## Collapse is the only exclusive presentation that raises and shrinks the hero.
## Restore the root on the first frame back after a life-saving relic.
static func apply_fall(node: Node3D, fall: float) -> void:
	if fall <= 0.0:
		if node.has_meta(&"heart_rest_scale"):
			node.scale = node.get_meta(&"heart_rest_scale")
			node.remove_meta(&"heart_rest_scale")
		return
	if not node.has_meta(&"heart_rest_scale"):
		node.set_meta(&"heart_rest_scale", node.scale)
	var rest: Vector3 = node.get_meta(&"heart_rest_scale")
	node.position.y += 4.12 * smoothstep(0.55, 1.0, fall)
	node.scale = rest * (1.0 - 0.998 * smoothstep(0.72, 1.0, fall))
