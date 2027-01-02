extends Node3D
## One spare model per kind per floor. Only the body and its rig survive
## retirement. Actor IDs, bars, attachments and shadows belong to the old root.
var _spares := {}
var _bars := {}
var _active := {}


func _init() -> void:
	name = "EliteReserve"
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func prepare(tint: Color, glow: float) -> void:
	for kind: int in EliteAvatar.Prototypes.HEIGHTS:
		prepare_kind(kind, tint, glow)
	for kind: int in EliteAvatar.HEIGHTS:
		prepare_kind(kind, tint, glow)


func prepare_kind(kind: int, tint: Color, glow: float) -> void:
	if not _spares.has(kind):
		var avatar := take(kind, tint, glow)
		RigMerge.merge(avatar, kind)
		if ViewPrefs.enemy_shadows == "proxy":
			EnemyShadows.proxy_mesh(kind, avatar)
		_store(avatar)


func take(kind: int, tint: Color, glow: float) -> EliteAvatar:
	var avatar: EliteAvatar = _spares.get(kind)
	if avatar != null:
		_spares.erase(kind)
		remove_child(avatar)
		if avatar.enemy_tint == tint and avatar.role_glow == glow:
			return avatar
		avatar.free()
	avatar = EliteAvatar.new()
	avatar.enemy_tint = tint
	avatar.role_glow = glow
	avatar.setup(kind)
	return avatar


func _store(avatar: EliteAvatar) -> void:
	avatar.set_process(false)
	add_child(avatar)
	_spares[avatar.kind] = avatar


func retire(root: Node3D, avatar: EliteAvatar) -> void:
	if not is_instance_valid(root):
		return
	if is_instance_valid(avatar):
		_active.erase(avatar)
		_bars.erase(avatar)
		if not _spares.has(avatar.kind) and root.is_ancestor_of(avatar):
			var proxy := avatar.get_node_or_null(NodePath(EnemyShadows.PROXY_NAME))
			if proxy != null:
				proxy.free()
			avatar.get_parent().remove_child(avatar)
			avatar.reset_pose()
			_store(avatar)
	root.queue_free()


func add_bar(root: Node3D, name_text: String) -> void:
	var eb := EliteBar.new()
	eb.name = "EliteBar"
	var bar: Node3D = root.get_meta(&"bar")
	eb.position = (bar.get_parent() as Node3D).position + Vector3(0, 0.25, 0)
	eb.setup(name_text)
	root.add_child(eb)
	root.set_meta(&"elite_bar", eb)
	var avatar := root.get_meta(&"enemy_avatar") as EliteAvatar
	if avatar != null:  # Regional VAT bodies use EliteBar's standalone update.
		track(avatar, eb)


func track(avatar: EliteAvatar, bar: EliteBar) -> void:
	avatar.set_process(false)
	bar.set_process(false)
	_bars[avatar] = bar


func animate(avatar: EliteAvatar, on: bool) -> void:
	if on:
		_active[avatar] = true
	else:
		_active.erase(avatar)


## ActorViews owns the single frame callback. The camera basis is common
## to every bar, even when a particular body's pose is culled.
func advance(delta: float) -> void:
	if _bars.is_empty():
		return
	for avatar: EliteAvatar in _active:
		avatar._process(delta)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var basis_now := cam.global_basis if cam != null else Basis.IDENTITY
	for avatar: EliteAvatar in _bars:
		var bar: EliteBar = _bars[avatar]
		bar.advance_bar(delta, cam != null, basis_now)
