class_name ImpactLayer
extends Control

var bursts: Array = []
var flash: float = 0.0
var callout: String = ""
var callout_life: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func spawn(at: Vector2, heavy: bool, label: String) -> void:
	bursts.append({
		"pos": at,
		"life": 16.0 if heavy else 11.0,
		"max": 16.0 if heavy else 11.0,
		"heavy": heavy,
		"label": label,
	})
	if heavy:
		flash = 0.55
		callout = label
		callout_life = 0.45
	queue_redraw()


func tick_visual(delta: float) -> void:
	var kept: Array = []
	for burst in bursts:
		var life_left: float = float(burst["life"]) - delta * 60.0
		burst["life"] = life_left
		if life_left > 0.0:
			kept.append(burst)
	bursts = kept
	flash = maxf(0.0, flash - delta * 2.2)
	callout_life = maxf(0.0, callout_life - delta)
	queue_redraw()


func _draw() -> void:
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(1, 0.95, 0.8, flash * 0.28))
	for burst in bursts:
		_draw_burst(burst)
	if callout_life > 0.0 and not callout.is_empty():
		var font := ThemeDB.fallback_font
		var alpha := clampf(callout_life / 0.2, 0.0, 1.0)
		draw_string(font, Vector2(540, 210), callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(1.0, 0.86, 0.2, alpha))


func _draw_burst(burst: Dictionary) -> void:
	var t := 1.0 - float(burst["life"]) / float(burst["max"])
	var pos: Vector2 = burst["pos"]
	var heavy: bool = burst["heavy"]
	var radius := (28.0 if heavy else 18.0) + t * (46.0 if heavy else 26.0)
	var alpha := 1.0 - t
	var points := PackedVector2Array()
	var spikes := 10 if heavy else 8
	for i in range(spikes * 2):
		var ang := float(i) * PI / float(spikes) - PI * 0.5
		var r := radius if i % 2 == 0 else radius * 0.45
		points.append(pos + Vector2(cos(ang), sin(ang)) * r)
	draw_colored_polygon(points, Color(1.0, 0.82, 0.15, 0.9 * alpha))
	draw_circle(pos, radius * 0.28, Color(1.0, 0.25, 0.12, 0.85 * alpha))
	draw_circle(pos, radius * 0.12, Color(1, 1, 1, alpha))
	if heavy:
		for i in range(7):
			var ang := float(i) * 0.9 + t
			var a := pos + Vector2(cos(ang), sin(ang)) * (radius + 8.0)
			var b := pos + Vector2(cos(ang), sin(ang)) * (radius + 34.0)
			draw_line(a, b, Color(0.05, 0.05, 0.05, 0.7 * alpha), 3.0)
		var font := ThemeDB.fallback_font
		draw_string(font, pos + Vector2(-28, -radius - 8), str(burst["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, alpha))
