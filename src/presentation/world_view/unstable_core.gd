extends RefCounted
## A suspended split heart in a copper gimbal. Both detail levels use the same silhouette.
const Forge := preload("device_forge.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const IRON := Color("#4c4055")
const COPPER := Color("#f29961")
const RED := Color("#b0193e")


static func mount(base: Node3D, glyph: Node3D, hot: StandardMaterial3D) -> void:
	var sparse := ViewPrefs.effects_density == "low"
	var cage := Forge.new()
	cage.lathe(Vector3.ZERO, [[0, 0.82], [0.12, 0.88], [0.33, 0.58], [0.48, 0.49]], IRON, Y, 8)
	cage.disc(Y * 0.19, 0.81, 0.068, COPPER, Y, 0.65)
	cage.disc(Y * 0.51, 0.55, 0.10, COPPER, Y, 0.55)
	cage.disc(Y * 0.57, 0.46, 0.04, RED, Y, 0.32, 0.7)
	var mid := Y * 1.45
	var east := (X - Z).normalized()
	var front := (X + Z).normalized()
	for sign_x: float in [-1, 1]:
		var arm := sign_x * east
		var knee := arm * 0.85 + Y * 0.62
		var hub := arm * 0.85 + mid
		cage.pole(arm * 0.54 + Y * 0.19, knee, 0.19, IRON)
		cage.pole(knee, hub, 0.135, IRON)
		cage.disc(hub, 0.18, 0.21, COPPER, arm, 0.6)
		cage.disc(hub + arm * 0.12, 0.09, 0.05, RED, arm, 0.2, 0.75)
		cage.pole(hub, hub - arm * 0.29, 0.062, COPPER)
		if not sparse:
			cage.pole(knee + front * 0.13, hub + front * 0.13, 0.024, COPPER)
			cage.pole(hub, hub + Y * 0.46 + arm * 0.22, 0.11, IRON, 0.008)
	_band(cage, mid, east, Y, 0.7, 0.055, 12 if sparse else 24)
	cage.put(base, "UnstableCore")
	var shell := Forge.new()
	_band(shell, Vector3.ZERO, X, (Z + Y * 0.38).normalized(), 0.54, 0.028, 12)
	for side: float in [-1, 1]:
		shell.lathe(
			Vector3.ZERO, [[0.08, 0.41], [0.22, 0.34], [0.55, 0.035]], RED, Y * side, 6, 0.32, 0.38
		)
		shell.disc(Y * side * 0.086, 0.42, 0.028, COPPER, Y, 0.52)
	shell.put(glyph, "SplitShell")
	var seed_gem := MeshInstance3D.new()
	seed_gem.mesh = RewardViews.bipyramid(6, 0.47, 0.29, 0.29)
	seed_gem.material_override = hot
	glyph.add_child(seed_gem)


static func _band(
	f: Forge, mid: Vector3, u: Vector3, v: Vector3, r: float, thickness: float, n: int
) -> void:
	var prev := mid + u * r
	for i in range(1, n + 1):
		var angle := TAU * i / n
		var point := mid + r * (u * cos(angle) + v * sin(angle))
		f.pole(prev, point, thickness, COPPER, -1.0, 0.62)
		prev = point
