class_name StreetStage
extends Node3D

var hazard_flash: float = 0.0
var hazard_side: int = 0
var left_glow: MeshInstance3D
var right_glow: MeshInstance3D


func _ready() -> void:
	var packed: PackedScene = load("res://models/street_stage.glb")
	var street: Node3D = packed.instantiate()
	add_child(street)
	_hide_named(street, "LeftFacade")
	_hide_named(street, "RightFacade")
	_facade("res://assets/facade_left.jpg", Vector3(-5.2, 3.0, 1.7), Vector2(6.6, 4.5))
	_facade("res://assets/facade_right.jpg", Vector3(5.4, 2.8, 1.35), Vector2(6.4, 4.3))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.55, 0.68, 0.9)
	add_child(fill)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.68, 0.82)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.58, 0.52)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = false
	env.environment = environment
	add_child(env)

	left_glow = _hazard_marker(Vector3(-6.3, 0.9, 1.7))
	right_glow = _hazard_marker(Vector3(6.3, 0.9, 1.7))


func _hide_named(root: Node, node_name: String) -> void:
	var node := root.find_child(node_name, true, false)
	if node is Node3D:
		(node as Node3D).visible = false


func _facade(path: String, at: Vector3, size: Vector2) -> void:
	var sprite := Sprite3D.new()
	var texture: Texture2D = load(path)
	sprite.texture = texture
	sprite.pixel_size = size.x / float(texture.get_width())
	sprite.shaded = false
	sprite.double_sided = true
	sprite.no_depth_test = false
	sprite.render_priority = 1
	sprite.position = at
	sprite.rotation_degrees = Vector3(0, 180, 0)
	add_child(sprite)


func ping_hazard(side: int) -> void:
	hazard_flash = 1.0
	hazard_side = side


func _process(delta: float) -> void:
	hazard_flash = maxf(0.0, hazard_flash - delta * 2.2)
	if left_glow:
		left_glow.visible = hazard_side < 0 and hazard_flash > 0.0
	if right_glow:
		right_glow.visible = hazard_side > 0 and hazard_flash > 0.0


func _hazard_marker(at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	mesh.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.75, 0.2, 0.7)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = Color(1.0, 0.6, 0.1)
	mesh.material_override = material
	mesh.position = at
	mesh.visible = false
	add_child(mesh)
	return mesh
