extends RefCounted
## Add contrast to the actual posed fabric when several bodies close in. ActorViews counts
## them during its existing pass. ShotViews protects hostile shots during its own dispatch.
## Quiet frames carry no extra draw. Depth testing always leaves nearer bodies in front.

const SHADER := preload("combat_cloth.gdshader")
const CLEAR := Vector4(0, 0, 0, -1)
const SLOTS := [&"shot_a", &"shot_b", &"shot_c"]

var labels := preload("hood_clearance.gd").new()
var _hero: PlayerAvatar
var _shell: MeshInstance3D
var _hood: ShaderMaterial
var _mantle: ShaderMaterial
var _tick := -1
var _weight := 0.0
var _applied := 0.0
var _dye := Color.TRANSPARENT
var _at: Vector2
var _used := 0
var _guard: Array[Vector4] = [CLEAR, CLEAR, CLEAR]
var _sent: Array[Vector4] = [CLEAR, CLEAR, CLEAR]


static func sample() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 3  # Between the player's bursts and overhead bars.
	return mat


func bind_hero(avatar: PlayerAvatar) -> void:
	_hide()
	labels.strength = 0.0
	_hero = avatar
	_shell = avatar.hood.get_child(0) as MeshInstance3D
	_weight = 0.0
	_tick = -1


## Called after the actor pass and before hostile shots are routed. A slow release prevents
## flicker at the edge of a crowd. Pauses and repeated presentation syncs never advance it.
func begin(reader: WorldReader, nearby: int) -> bool:
	labels.strength = 0.0
	if nearby < 3 and _weight == 0.0:
		return false
	if not is_instance_valid(_shell) or reader.player_hp() <= 0 or reader.outcome() != 0:
		_hide()
		_weight = 0.0
		return false
	var now := reader.tick()
	var steps := 1 if _tick < 0 or _weight == 0.0 else maxi(0, now - _tick)
	_tick = now
	var target := smoothstep(2.0, 6.0, float(nearby))
	_weight = move_toward(_weight, target, steps * (0.25 if target > _weight else 0.10))
	if _weight <= 0.0:
		_hide()
		return false
	labels.track(_hero.hood, _weight)
	_at = reader.player_pos()
	_used = 0
	return true


## Protect the full streak as it crosses the projected costume, including the interpolated
## position left by the last tick. More simultaneous crossings yield the entire pass.
func protect(reader: WorldReader, i: int) -> bool:
	var p := reader.projectile_pos(i)
	var radius := reader.projectile_radius(i)
	var reach := 1.65 + radius
	if _at.distance_squared_to(p) > reach * reach:
		return true
	if _used == SLOTS.size():
		_hide()
		return false
	var step := reader.projectile_vel(i)
	var center := p - step * 0.5
	var cover := maxf(radius + 0.08, 0.33) + 0.5 * step.length()
	_guard[_used] = Vector4(center.x, SimPlane.CORE_HEIGHT, -center.y, cover)
	_used += 1
	return true


func finish() -> void:
	if _hood == null:
		_hood = sample()
		_mantle = sample()
		_mantle.set_shader_parameter(&"mantle", true)
	if _dye != _hero.cloak_color:
		_dye = _hero.cloak_color
		_both(&"dye", _dye)
	for i in SLOTS.size():
		var cut := _guard[i] if i < _used else CLEAR
		if _sent[i] != cut:
			_sent[i] = cut
			_both(SLOTS[i], cut)
	if _applied == _weight:
		return
	if _applied == 0.0:
		_shell.material_overlay = _hood
		_hero.cloak.material_overlay = _mantle
		_hero.refresh_cape_overlay()
	_applied = _weight
	_both(&"strength", _applied)


func _both(key: StringName, value: Variant) -> void:
	_hood.set_shader_parameter(key, value)
	_mantle.set_shader_parameter(key, value)


func _hide() -> void:
	if _applied == 0.0:
		return
	_applied = 0.0
	if is_instance_valid(_shell) and _shell.material_overlay == _hood:
		_shell.material_overlay = null
	if is_instance_valid(_hero) and _hero.cloak.material_overlay == _mantle:
		_hero.cloak.material_overlay = null
		_hero.refresh_cape_overlay()
