class_name FighterView
extends Node3D

var fighter: StreetFighter
var model: Node3D
var parts: Dictionary = {}
var anim_time: float = 0.0


func setup(kind: int) -> void:
	var path := "res://models/fighter_tattooed.glb" if kind == StreetFighter.Kind.TATTOOED else "res://models/fighter_suit.glb"
	var packed: PackedScene = load(path)
	model = packed.instantiate()
	add_child(model)
	_cache(model)
	_prepare_materials(model)


func _prepare_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var mesh_name := String(mesh.name)
		if mesh_name.contains("FacePanel") or mesh_name.contains("TattooPanel"):
			var texture_path := "res://models/fighter_suit_suit_face.png"
			if fighter != null and fighter.kind == StreetFighter.Kind.TATTOOED:
				texture_path = "res://models/fighter_tattooed_tattoo_torso.png" if mesh_name.contains("TattooPanel") else "res://models/fighter_tattooed_tattoo_face.png"
			var material := StandardMaterial3D.new()
			material.albedo_texture = load(texture_path)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.35
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			mesh.material_override = material
	for child in node.get_children():
		_prepare_materials(child)


func _cache(node: Node) -> void:
	parts[node.name] = node
	for child in node.get_children():
		_cache(child)


func _process(delta: float) -> void:
	anim_time += delta
	if fighter == null or model == null:
		return
	position = CombatData.to_world(fighter.pos)
	# Models face +Z after glTF import. Keep them on the fight plane, turned a little toward the camera.
	# Keep each fighter turned toward the opponent, with a small turn toward the camera.
	var side := PI * 0.5 if fighter.facing > 0 else -PI * 0.5
	var toward_camera := -0.28 if fighter.facing > 0 else 0.28
	rotation.y = side + toward_camera
	if fighter.state == StreetFighter.State.KO or fighter.state == StreetFighter.State.KNOCKDOWN:
		rotation.z = -0.9 * float(fighter.facing)
		position.y = 0.18
	else:
		rotation.z = 0.0
	_pose()
	_set_flash(fighter.flash > 0)


func _pose() -> void:
	var bob := sin(anim_time * 6.0) * 0.015
	_reset_pose()
	_set_rot("Torso", Vector3(0.0, 0.0, 0.0))
	_set_pos_y("Hips", 0.96 + bob)

	var guns := fighter.kind == StreetFighter.Kind.TATTOOED and fighter.attack_name == "special"
	_set_visible("GunL", guns)
	_set_visible("GunR", guns)

	match fighter.state:
		StreetFighter.State.WALK:
			var swing := sin(fighter.walk_cycle * 2.2)
			_set_rot("ThighL", Vector3(swing * 0.45, 0, 0))
			_set_rot("ThighR", Vector3(-swing * 0.45, 0, 0))
			_set_rot("UpperArmL", Vector3(-swing * 0.35, 0, 0.15))
			_set_rot("UpperArmR", Vector3(swing * 0.35, 0, -0.15))
		StreetFighter.State.CROUCH:
			_set_pos_y("Hips", 0.62)
			_set_rot("ThighL", Vector3(-0.9, 0, 0.1))
			_set_rot("ThighR", Vector3(-0.9, 0, -0.1))
			_set_rot("ShinL", Vector3(1.2, 0, 0))
			_set_rot("ShinR", Vector3(1.2, 0, 0))
		StreetFighter.State.JUMP:
			_set_rot("ThighL", Vector3(-0.5, 0, 0))
			_set_rot("ThighR", Vector3(-0.35, 0, 0))
			_set_rot("ShinL", Vector3(0.7, 0, 0))
		StreetFighter.State.BLOCK, StreetFighter.State.BLOCKSTUN:
			_set_rot("UpperArmL", Vector3(-1.3, 0, 0.4))
			_set_rot("UpperArmR", Vector3(-1.3, 0, -0.4))
			_set_rot("LowerArmL", Vector3(-0.8, 0, 0))
			_set_rot("LowerArmR", Vector3(-0.8, 0, 0))
		StreetFighter.State.HITSTUN:
			_set_rot("Torso", Vector3(0.42, 0, 0))
			_set_rot("Head", Vector3(0.25, 0, 0))
			_set_rot("UpperArmL", Vector3(0.7, 0, 0.45))
			_set_rot("UpperArmR", Vector3(0.55, 0, -0.4))
			_set_pos_y("Hips", 0.9)
		StreetFighter.State.ATTACK:
			_pose_attack()
		_:
			_set_rot("UpperArmL", Vector3(0.25, 0, 0.18))
			_set_rot("UpperArmR", Vector3(0.25, 0, -0.18))
			_set_rot("LowerArmL", Vector3(-0.45, 0, 0))
			_set_rot("LowerArmR", Vector3(-0.45, 0, 0))


func _pose_attack() -> void:
	var name := fighter.attack_name
	var move := fighter.current_move()
	if move.is_empty():
		return
	var startup := int(move["startup"])
	var active_end := startup + int(move["active"])
	var extending := fighter.state_frame >= startup and fighter.state_frame < active_end + 2
	if name.begins_with("low"):
		_set_pos_y("Hips", 0.64)
		_set_rot("ThighL", Vector3(-0.8, 0, 0))
		_set_rot("ThighR", Vector3(-0.8, 0, 0))
	if name.contains("punch") or name == "air_punch":
		if extending:
			_set_rot("UpperArmR", Vector3(1.45, 0, -0.1))
			_set_rot("LowerArmR", Vector3(0.1, 0, 0))
			_set_rot("Torso", Vector3(0.0, 0.2, 0))
		else:
			_set_rot("UpperArmR", Vector3(0.6, 0, -0.2))
			_set_rot("LowerArmR", Vector3(0.9, 0, 0))
	elif name.contains("kick"):
		if extending:
			_set_rot("ThighR", Vector3(1.35, 0, 0))
			_set_rot("ShinR", Vector3(-0.15, 0, 0))
			_set_rot("Torso", Vector3(0.15, -0.15, 0))
		else:
			_set_rot("ThighR", Vector3(0.7, 0, 0))
			_set_rot("ShinR", Vector3(-0.8, 0, 0))
	elif name == "special" and fighter.kind == StreetFighter.Kind.TATTOOED:
		_set_rot("UpperArmL", Vector3(1.45, 0, 0.18))
		_set_rot("UpperArmR", Vector3(1.45, 0, -0.18))
		_set_rot("LowerArmL", Vector3(0.05, 0, 0))
		_set_rot("LowerArmR", Vector3(0.05, 0, 0))
		_set_rot("Torso", Vector3(-0.08, 0, 0))
	elif name == "special":
		_set_rot("UpperArmR", Vector3(1.55, 0, -0.15))
		_set_rot("LowerArmR", Vector3(0.1, 0, 0))
		_set_rot("UpperArmL", Vector3(0.2, 0, 0.3))
		_set_rot("Torso", Vector3(-0.05, 0.1, 0))


func _reset_pose() -> void:
	for key in ["Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR", "ThighL", "ThighR", "ShinL", "ShinR", "Head"]:
		_set_rot(key, Vector3.ZERO)


func _set_rot(part: String, rot: Vector3) -> void:
	var node: Node3D = parts.get(part)
	if node:
		node.rotation = rot


func _set_pos_y(part: String, y: float) -> void:
	var node: Node3D = parts.get(part)
	if node:
		node.position.y = y


func _set_visible(part: String, on: bool) -> void:
	var node: Node3D = parts.get(part)
	if node:
		node.visible = on


func _set_flash(on: bool) -> void:
	if model == null:
		return
	_flash_node(model, on)


func _flash_node(node: Node, on: bool) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if on:
			var flash_mat := StandardMaterial3D.new()
			flash_mat.albedo_color = Color(1.25, 0.82, 0.72)
			flash_mat.emission_enabled = true
			flash_mat.emission = Color(0.55, 0.18, 0.12)
			mesh.material_override = flash_mat
		else:
			var mesh_name := String(mesh.name)
			if mesh_name.contains("FacePanel") or mesh_name.contains("TattooPanel"):
				_prepare_materials(mesh)
			else:
				mesh.material_override = null
	for child in node.get_children():
		_flash_node(child, on)
