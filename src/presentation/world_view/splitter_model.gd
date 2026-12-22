extends RefCounted
## Splitter and Splitling share one animation. The legs use both halves of a cycle
## so a grounded foot can push back while its opposite clears the ground.


static func takes(kind: int) -> bool:
	return kind == WorldReader.KIND_SPLITTER or kind == WorldReader.KIND_SPLITLING


static func rig_nodes(a: HordeAvatar) -> void:
	# The bend belongs to the torso. It never tips a boot through the ground.
	var stance := Node3D.new()
	stance.name = "Waist"
	stance.position = a._rest["carrier"]
	a.model.add_child(stance)
	a.parts["waist"] = stance
	a._rest["waist"] = stance.position
	var stack := a.kind == WorldReader.KIND_SPLITTER
	if not stack:
		# The single imp has its own closed hood and tailored mantle.
		a._model_scale /= 0.704
	if stack:
		_attach(a, "high_blade", "rider")
		_attach(a, "rider", "carrier")
	for key: String in ["blade", "cloak", "scarf"]:
		_attach(a, key, "carrier")
	_attach(a, "carrier", "waist")


static func _attach(a: HordeAvatar, child: String, parent: String) -> void:
	var n := a.parts[child] as Node3D
	var p := a.parts[parent] as Node3D
	n.reparent(p, false)
	n.position -= p.position
	a._rest[child] = n.position


static func joints(a: HordeAvatar) -> Array:
	var stance := VatBake.GRID_STANCE
	var stride := VatBake.GRID_GAIT
	var p := a.parts
	var out := [[p.waist, stance], [p.carrier, stride], [p.blade, stance]]
	out.append_array([[p.cloak, stride], [p.scarf, stride]])
	if p.has("rider"):
		out.append_array([[p.rider, stride], [p.high_blade, stance]])
	for key: String in ["boot_l", "boot_r", "thigh_l", "thigh_r"]:
		out.append([p[key], stride])
	return out


static func step(a: HordeAvatar, speed: float, dt: float) -> void:
	var big := a.kind == WorldReader.KIND_SPLITTER
	var pace := clampf(speed / (2.4 if big else 3.4), 0.0, 1.0)
	a._walk = move_toward(a._walk, pace, dt * 8.0)
	a._walk_t += dt * TAU * (2.85 if big else 4.65) * minf(1.0, a._walk * 5.0)


static func place(a: HordeAvatar, energy: float) -> void:
	var dying := a._die_t >= 0.0
	var d := clampf(a._die_t / HordeAvatar.DEATH_SECONDS, 0.0, 1.0)
	var child := a.kind == WorldReader.KIND_SPLITLING
	var rise := smoothstep(0.16, 0.42, a._t) if child else a._rise
	var scale := (0.04 + 0.96 * rise if child else 1.0) * (1.0 - 0.98 * smoothstep(0.17, 0.94, d))
	var y := -(1.0 - rise) * a.height
	if child:
		y = 0.0 if ViewPrefs.reduced_motion else 0.46 * rise * (1.0 - rise)
	a._place_body(Vector3(0, y, 0), 0.0, 0.0, scale)
	var phase := fposmod(a._walk_t / TAU, 1.0)
	a._pose_parts(Vector4(a._wind, a._strike, -d if dying else a._walk, phase))
	a._set_glow((energy + 3.0 * sin(d * PI)) * lerpf(0.2, 1.0, rise) * (1.0 - d))


static func pose_parts(a: HordeAvatar, d: Vector4) -> void:
	var walk := maxf(0.0, d.z)
	var split := maxf(0.0, -d.z)
	var phase := d.w * TAU
	var p := a.parts
	var rest := a._rest
	var stack := p.has("rider")
	var rock := sin(phase) * walk
	var sway := cos(phase) * walk
	var dip := cos(phase * 2.0) * walk
	var peel := split * (1.0 if stack else 0.0)
	var up := split * (1.0 - split)
	# The carrier sets its weight, the two knives rise on different arcs.
	# During the thrust the carrier cuts across and the rider stabs down.
	var waist := p.waist as Node3D
	waist.position = rest.waist + Vector3(-0.065 * d.x + 0.107 * d.y, -0.057 * d.x, 0)
	waist.rotation.z = 0.135 * d.x - 0.22 * d.y
	var blade := p.blade as Node3D
	blade.position = rest.blade + Vector3(-0.025 * d.x + 0.068 * d.y, .04 * d.x, 0)
	blade.rotation = Vector3(0.38 * d.x, -0.53 * d.y, 0.93 * d.x - 0.22 * d.y)
	var carrier := p.carrier as Node3D
	carrier.position = Vector3(0, -0.021 * dip, 0.027 * rock - 0.41 * peel)
	carrier.rotation = Vector3(0.038 * rock + 0.44 * split, -0.23 - 0.078 * sway, -0.047 * dip)
	var cloak := p.cloak as Node3D
	cloak.rotation = Vector3(-0.032 * sway, 0.054 * rock, -0.045 * walk + 0.024 * dip - 0.3 * split)
	var scarf := p.scarf as Node3D
	scarf.rotation = Vector3(0.138 * sway, 0.0, -0.15 * walk + 0.08 * rock)
	if stack:
		var rider := p.rider as Node3D
		rider.position = rest.rider + Vector3(0.022 * sway, -0.013 * dip + 0.57 * up, 0.9 * peel)
		rider.rotation = Vector3(
			-0.08 * rock - 0.76 * split, 0.076 * sway, -0.044 * dip + 0.38 * split
		)
		var upper := p.high_blade as Node3D
		upper.position = rest.high_blade + Vector3(0.065 * d.y, 0.032 * d.x, 0)
		upper.rotation = Vector3(0.28 * d.x, 0.26 * d.x - 0.28 * d.y, 1.03 * d.x - 0.41 * d.y)
	for s: String in ["l", "r"]:
		var sign_x := 1.0 if s == "l" else -1.0
		var toe := p["boot_" + s] as Node3D
		var leg := p["thigh_" + s] as Node3D
		var lift := maxf(-sin(phase) * sign_x, 0.0)
		var forward := (0.188 * cos(phase) + 0.022 * cos(3.0 * phase)) * sign_x * walk
		var height := 0.108 * lift * lift * walk
		# Foot travels backward flat in stance, then rolls toe-first on the return.
		toe.position = rest["boot_" + s] + Vector3(forward, height, -0.41 * peel)
		toe.rotation.z = (0.16 * sign_x * cos(phase) - 0.05) * lift * lift * walk
		leg.position = rest["thigh_" + s] + Vector3(forward * .24, -0.009 * dip, -0.41 * peel)
		leg.rotation.z = forward * 3.14 - height * 1.35
