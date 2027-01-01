class_name FightHud
extends CanvasLayer

var p1_fill: ColorRect
var p2_fill: ColorRect
var p1_chip: ColorRect
var p2_chip: ColorRect
var timer_label: Label
var banner: Label
var hint: Label
var p1_name: Label
var p2_name: Label
var debug_label: Label

const BAR_W := 430.0
const BAR_H := 22.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_portrait(root, "res://assets/portrait_tattooed.png", Vector2(16, 14), false)
	_portrait(root, "res://assets/portrait_suit.png", Vector2(1188, 14), true)

	p1_name = _label(root, "P1", Vector2(92, 16), 18, Color(0.95, 0.93, 0.86))
	p2_name = _label(root, "P2", Vector2(1088, 16), 18, Color(0.95, 0.93, 0.86))
	p2_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p2_name.size = Vector2(90, 24)
	p2_name.position = Vector2(1090, 16)

	_bar_back(root, Vector2(92, 42), false)
	_bar_back(root, Vector2(758, 42), true)
	p1_chip = _bar_fill(root, Vector2(92, 42), Color(0.75, 0.18, 0.12), false)
	p2_chip = _bar_fill(root, Vector2(758, 42), Color(0.75, 0.18, 0.12), true)
	p1_fill = _bar_fill(root, Vector2(92, 42), Color(0.25, 0.92, 0.38), false)
	p2_fill = _bar_fill(root, Vector2(758, 42), Color(0.25, 0.92, 0.38), true)

	timer_label = _label(root, "99", Vector2(600, 28), 36, Color(1, 0.92, 0.45))
	timer_label.size = Vector2(80, 44)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	banner = _label(root, "", Vector2(340, 250), 64, Color(1, 0.9, 0.4))
	banner.size = Vector2(600, 80)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	hint = _label(root, "P1  WASD mover   F golpe   G patada   V pistolas   B bloqueo\nP2  flechas   Num 4/5 patada/golpe   Num 1 patrulla   Enter revancha", Vector2(220, 668), 16, Color(1, 1, 1, 0.82))
	hint.size = Vector2(780, 48)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	debug_label = _label(root, "", Vector2(16, 690), 12, Color(0.7, 1, 0.7, 0.0))


func set_health(h1: float, h2: float, chip1: float, chip2: float) -> void:
	_set_bar(p1_fill, h1, false)
	_set_bar(p2_fill, h2, true)
	_set_bar(p1_chip, chip1, false)
	_set_bar(p2_chip, chip2, true)


func set_timer(seconds: int) -> void:
	timer_label.text = str(maxi(seconds, 0))


func set_banner(text: String) -> void:
	banner.text = text


func set_debug(text: String) -> void:
	debug_label.modulate.a = 0.85 if not text.is_empty() else 0.0
	debug_label.text = text


func _set_bar(rect: ColorRect, health: float, right_side: bool) -> void:
	var width := BAR_W * clampf(health / CombatData.MAX_HEALTH, 0.0, 1.0)
	rect.size.x = width
	if right_side:
		rect.position.x = 758.0 + (BAR_W - width)


func _portrait(root: Control, path: String, pos: Vector2, flip: bool) -> void:
	var frame := ColorRect.new()
	frame.color = Color(0.05, 0.04, 0.03, 0.85)
	frame.position = pos
	frame.size = Vector2(72, 72)
	root.add_child(frame)
	var tex := TextureRect.new()
	tex.texture = load(path)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.position = pos + Vector2(3, 3)
	tex.size = Vector2(66, 66)
	tex.flip_h = flip
	root.add_child(tex)


func _bar_back(root: Control, pos: Vector2, _right_side: bool) -> void:
	var back := ColorRect.new()
	back.color = Color(0.12, 0.04, 0.04, 0.9)
	back.position = pos
	back.size = Vector2(BAR_W, BAR_H)
	root.add_child(back)
	var border := ColorRect.new()
	border.color = Color(0.85, 0.78, 0.45, 0.9)
	border.position = pos - Vector2(2, 2)
	border.size = Vector2(BAR_W + 4, BAR_H + 4)
	border.z_index = -1
	root.add_child(border)


func _bar_fill(root: Control, pos: Vector2, color: Color, right_side: bool) -> ColorRect:
	var fill := ColorRect.new()
	fill.color = color
	fill.position = pos
	fill.size = Vector2(BAR_W, BAR_H)
	if right_side:
		fill.position.x = pos.x
	root.add_child(fill)
	return fill


func _label(root: Control, text: String, pos: Vector2, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	root.add_child(label)
	return label
