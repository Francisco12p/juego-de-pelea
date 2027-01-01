class_name StreetStage
extends Node2D

var backdrop: Sprite2D
var hazard_flash: float = 0.0
var hazard_side: int = 0


func _ready() -> void:
	backdrop = Sprite2D.new()
	backdrop.texture = load("res://assets/stage_street.jpg")
	backdrop.centered = false
	backdrop.z_index = -20
	var tex_size := backdrop.texture.get_size()
	var scale_factor := maxf(1280.0 / tex_size.x, 720.0 / tex_size.y)
	backdrop.scale = Vector2(scale_factor, scale_factor)
	backdrop.position = Vector2((1280.0 - tex_size.x * scale_factor) * 0.5, (720.0 - tex_size.y * scale_factor) * 0.5)
	add_child(backdrop)

	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.18)
	shade.size = Vector2(1280, 720)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = -10
	add_child(shade)

	var ground := ColorRect.new()
	ground.color = Color(0.08, 0.07, 0.06, 0.28)
	ground.position = Vector2(0, 618)
	ground.size = Vector2(1280, 120)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.z_index = -9
	add_child(ground)


func ping_hazard(side: int) -> void:
	hazard_flash = 1.0
	hazard_side = side


func _process(delta: float) -> void:
	if hazard_flash > 0.0:
		hazard_flash = maxf(0.0, hazard_flash - delta * 2.4)
		queue_redraw()


func _draw() -> void:
	_draw_barricade(Vector2(62, 560), hazard_side < 0)
	_draw_hazard_mark(Vector2(1188, 620), hazard_side > 0)


func _draw_barricade(origin: Vector2, hot: bool) -> void:
	var metal := Color(0.72, 0.74, 0.76) if not hot or hazard_flash <= 0.0 else Color(1.0, 0.85, 0.35)
	draw_rect(Rect2(origin.x, origin.y, 70, 8), metal)
	draw_rect(Rect2(origin.x, origin.y + 28, 70, 8), metal)
	draw_rect(Rect2(origin.x + 4, origin.y, 6, 78), metal.darkened(0.15))
	draw_rect(Rect2(origin.x + 58, origin.y, 6, 78), metal.darkened(0.15))
	for i in range(4):
		draw_line(Vector2(origin.x + 8, origin.y + 10 + i * 14), Vector2(origin.x + 62, origin.y + 22 + i * 14), metal, 2.0)


func _draw_hazard_mark(origin: Vector2, hot: bool) -> void:
	var color := Color(1.0, 0.82, 0.25, 0.0 if not hot or hazard_flash <= 0.0 else hazard_flash)
	if color.a <= 0.0:
		return
	draw_arc(origin, 34.0, 0.0, TAU, 20, color, 4.0)
