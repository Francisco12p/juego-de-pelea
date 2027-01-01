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
	_brighten_sign(street)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.shadow_enabled = true
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, -150, 0)
	fill.light_energy = 0.42
	fill.light_color = Color(0.62, 0.72, 0.92)
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, 160, 0)
	rim.light_energy = 0.28
	rim.light_color = Color(1.0, 0.82, 0.62)
	add_child(rim)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.62, 0.74, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.64, 0.56)
	environment.ambient_light_energy = 0.38
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = false
	env.environment = environment
	add_child(env)

	left_glow = _hazard_marker(Vector3(-6.3, 0.9, 1.7))
	right_glow = _hazard_marker(Vector3(6.3, 0.9, 1.7))


func _brighten_sign(root: Node) -> void:
	var sign := root.find_child("ShopSign", true, false)
	if sign is MeshInstance3D:
		var mesh := sign as MeshInstance3D
		var source := mesh.get_active_material(0)
		if source is BaseMaterial3D:
			var material := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.material_override = material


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
