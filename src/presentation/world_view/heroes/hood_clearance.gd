extends RefCounted
## One camera-space measurement per active crowd frame. Badges can move
## within their billboard plane without writing to HP anchors, hit regions,
## projectiles, or any of the player's animation transforms.

var strength := 0.0
var center := Vector3.ZERO
var axes := Basis.IDENTITY


func track(hood: Node3D, weight: float) -> void:
	strength = 0.0
	if not hood.is_inside_tree() or weight <= 0.0:
		return
	var camera := hood.get_viewport().get_camera_3d()
	if camera == null:
		return
	center = hood.global_position + Vector3.UP * .065
	axes = camera.global_basis
	strength = weight


## Push a label outward only while its ink intersects the face. Keep its
## depth. A close approach to a corner needs less travel than a direct hit.
func shift(at: Vector3, half: Vector2) -> Vector3:
	if strength <= 0.0:
		return Vector3.ZERO
	var delta := at - center
	var x := axes.x.dot(delta)
	var y := axes.y.dot(delta)
	if absf(x) >= .36 + half.x or absf(y) >= .39 + half.y:
		return Vector3.ZERO
	var extent := Vector2(.36 + half.x, .39 + half.y)
	var p := Vector2(x, y) / extent
	var length := p.length()
	if length >= 1.0:
		return Vector3.ZERO
	var direction := p / length if length > .01 else Vector2.UP * -1
	var offset := direction * extent * (1.0 - length) * strength
	return axes.x * offset.x + axes.y * offset.y


## A thrown number is already drifting. Fade its ink over the face rather
## than steering an existing arc as the player changes direction.
func number_opacity(at: Vector3, half: Vector2) -> float:
	var delta := at - center
	var y := absf(axes.y.dot(delta)) - half.y
	if y >= .42:
		return 1.0
	var x := maxf(0.0, absf(axes.x.dot(delta)) - half.x)
	y = maxf(0.0, y)
	return 1.0 - strength * (1.0 - smoothstep(.16 * .16, .42 * .42, x * x + y * y))
