class_name FighterView
extends Node2D

var fighter: StreetFighter
var anim_time: float = 0.0


func _process(delta: float) -> void:
	anim_time += delta
	if fighter == null:
		return
	position = fighter.pos
	scale = Vector2(float(fighter.facing) * CombatData.FIGHTER_SCALE, CombatData.FIGHTER_SCALE)
	if fighter.state == StreetFighter.State.KO or fighter.state == StreetFighter.State.KNOCKDOWN:
		rotation = -0.18 * float(fighter.facing)
		position.y += 10.0
	else:
		rotation = 0.0
	if fighter.flash > 0:
		modulate = Color(1.8, 1.8, 1.8)
	else:
		modulate = Color.WHITE
	queue_redraw()


func _draw() -> void:
	if fighter == null:
		return
	_draw_shadow()
	if fighter.kind == StreetFighter.Kind.TATTOOED:
		_draw_tattooed()
	else:
		_draw_suit()


func _draw_shadow() -> void:
	var airborne := 1.0 - clampf((CombatData.GROUND_Y - fighter.pos.y) / 140.0, 0.0, 0.7)
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 28.0 * airborne, Color(0, 0, 0, 0.28 * airborne))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _pose() -> Dictionary:
	var bob := sin(anim_time * 6.0) * 1.6
	var pose := {
		"bob": bob,
		"crouch": 0.0,
		"lean": 0.0,
		"front_arm": Vector2(18, -108),
		"back_arm": Vector2(-16, -104),
		"front_hand": Vector2(28, -92),
		"back_hand": Vector2(-8, -86),
		"front_foot": Vector2(16, 0),
		"back_foot": Vector2(-14, 0),
		"front_knee": Vector2(12, -48),
		"back_knee": Vector2(-10, -48),
		"gun": false,
	}
	match fighter.state:
		StreetFighter.State.WALK:
			var swing := sin(fighter.walk_cycle * 2.2)
			pose["front_foot"] = Vector2(14 + swing * 12.0, 0)
			pose["back_foot"] = Vector2(-12 - swing * 12.0, 0)
			pose["front_knee"] = Vector2(10 + swing * 6.0, -46)
			pose["back_knee"] = Vector2(-8 - swing * 6.0, -46)
			pose["front_hand"] = Vector2(24, -90 + swing * 4.0)
			pose["back_hand"] = Vector2(-10, -88 - swing * 4.0)
		StreetFighter.State.CROUCH:
			pose["crouch"] = 42.0
			pose["front_foot"] = Vector2(20, 0)
			pose["back_foot"] = Vector2(-18, 0)
			pose["front_knee"] = Vector2(16, -28)
			pose["back_knee"] = Vector2(-14, -28)
			pose["front_hand"] = Vector2(26, -62)
			pose["back_hand"] = Vector2(-6, -58)
		StreetFighter.State.JUMP:
			pose["bob"] = -6.0
			pose["front_foot"] = Vector2(10, -18)
			pose["back_foot"] = Vector2(-12, -10)
			pose["front_knee"] = Vector2(8, -52)
			pose["back_knee"] = Vector2(-8, -46)
		StreetFighter.State.BLOCK, StreetFighter.State.BLOCKSTUN:
			pose["front_hand"] = Vector2(16, -128)
			pose["back_hand"] = Vector2(6, -118)
			pose["front_arm"] = Vector2(10, -120)
			pose["back_arm"] = Vector2(2, -112)
			pose["lean"] = -4.0
		StreetFighter.State.HITSTUN:
			pose["lean"] = -10.0
			pose["front_hand"] = Vector2(8, -100)
			pose["back_hand"] = Vector2(-22, -108)
		StreetFighter.State.KNOCKDOWN, StreetFighter.State.KO:
			pose["crouch"] = 70.0
			pose["lean"] = -28.0
			pose["front_foot"] = Vector2(28, 0)
			pose["back_foot"] = Vector2(-8, 0)
			pose["front_hand"] = Vector2(20, -40)
			pose["back_hand"] = Vector2(-16, -36)
		StreetFighter.State.ATTACK:
			_apply_attack_pose(pose)
	if fighter.crouching and fighter.state != StreetFighter.State.ATTACK:
		pose["crouch"] = 42.0
	return pose


func _apply_attack_pose(pose: Dictionary) -> void:
	var move := fighter.current_move()
	if move.is_empty():
		return
	var startup := int(move["startup"])
	var active_end := startup + int(move["active"])
	var extending := fighter.state_frame >= startup and fighter.state_frame < active_end + 2
	var name := fighter.attack_name
	if name.begins_with("low"):
		pose["crouch"] = 40.0
	if name.contains("punch") or name == "air_punch":
		if extending:
			pose["front_hand"] = Vector2(62, -112 - float(pose["crouch"]) * 0.35)
			pose["front_arm"] = Vector2(36, -114 - float(pose["crouch"]) * 0.35)
			pose["lean"] = 8.0
		else:
			pose["front_hand"] = Vector2(22, -100)
			pose["lean"] = 3.0
	elif name.contains("kick"):
		if extending:
			pose["front_foot"] = Vector2(74, -70 - float(pose["crouch"]) * 0.2)
			pose["front_knee"] = Vector2(40, -62)
			pose["lean"] = -6.0
			pose["back_hand"] = Vector2(-20, -100)
		else:
			pose["front_knee"] = Vector2(22, -58)
			pose["front_foot"] = Vector2(28, -24)
	elif name == "special" and fighter.kind == StreetFighter.Kind.TATTOOED:
		pose["gun"] = true
		pose["front_hand"] = Vector2(54, -124)
		pose["front_arm"] = Vector2(30, -122)
		pose["back_hand"] = Vector2(46, -108)
		pose["lean"] = 4.0
	elif name == "special":
		if extending:
			pose["front_hand"] = Vector2(58, -108)
			pose["back_hand"] = Vector2(40, -96)
			pose["lean"] = 14.0
			pose["front_foot"] = Vector2(26, 0)
		else:
			pose["lean"] = 8.0
			pose["front_hand"] = Vector2(20, -100)


func _draw_tattooed() -> void:
	var pose := _pose()
	var crouch: float = pose["crouch"]
	var bob: float = pose["bob"]
	var lean: float = pose["lean"]
	var skin := Color(0.62, 0.40, 0.28)
	var skin_dark := Color(0.46, 0.28, 0.18)
	var jeans := Color(0.16, 0.16, 0.18)
	var jeans_rip := Color(0.55, 0.38, 0.28)
	var shoe := Color(0.08, 0.08, 0.09)
	var cap := Color(0.07, 0.07, 0.08)

	_leg(pose["back_knee"], pose["back_foot"], jeans, 11.0, crouch)
	_leg(pose["front_knee"], pose["front_foot"], jeans, 12.0, crouch)
	_shoe(pose["back_foot"], shoe)
	_shoe(pose["front_foot"], shoe)
	draw_circle(Vector2(-6, -18 - crouch * 0.15), 3.2, jeans_rip)
	draw_circle(Vector2(10, -16 - crouch * 0.15), 3.0, jeans_rip)

	var hip := Vector2(lean * 0.2, -78 + crouch * 0.55 + bob * 0.2)
	var chest := Vector2(lean, -128 + crouch + bob)
	_torso(hip, chest, skin, 18.0)
	_tattoos(chest, crouch)

	_arm(Vector2(-10 + lean * 0.4, -124 + crouch + bob), pose["back_arm"] + Vector2(lean, crouch + bob), pose["back_hand"] + Vector2(lean, crouch + bob), skin_dark, 7.0)
	_arm(Vector2(10 + lean * 0.4, -124 + crouch + bob), pose["front_arm"] + Vector2(lean, crouch + bob), pose["front_hand"] + Vector2(lean, crouch + bob), skin, 7.5)

	if pose["gun"]:
		_pistol(pose["front_hand"] + Vector2(lean, crouch + bob))
		_pistol(pose["back_hand"] + Vector2(lean, crouch + bob) + Vector2(-2, 8))

	var head := Vector2(lean + 2.0, -158 + crouch + bob)
	draw_circle(head, 15.5, skin)
	draw_circle(head + Vector2(-10, 1), 4.0, skin_dark)
	# cap
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-16, -6),
		head + Vector2(16, -8),
		head + Vector2(14, -18),
		head + Vector2(-12, -17),
	]), cap)
	draw_rect(Rect2(head.x - 17, head.y - 8, 30, 5), cap)
	draw_rect(Rect2(head.x + 8, head.y - 6, 16, 4), cap.darkened(0.1))
	# sunglasses
	draw_rect(Rect2(head.x - 12, head.y - 3, 11, 6), Color(0.05, 0.05, 0.06))
	draw_rect(Rect2(head.x + 1, head.y - 3, 11, 6), Color(0.05, 0.05, 0.06))
	draw_line(head + Vector2(-1, 0), head + Vector2(1, 0), Color(0.1, 0.1, 0.1), 1.5)
	# mustache
	draw_line(head + Vector2(-5, 8), head + Vector2(5, 8), Color(0.12, 0.08, 0.06), 2.0)
	# chain
	draw_arc(chest + Vector2(0, 8), 8.0, 0.2, PI - 0.2, 10, Color(0.75, 0.62, 0.28), 1.6)
	draw_circle(chest + Vector2(0, 18), 2.4, Color(0.82, 0.7, 0.32))


func _draw_suit() -> void:
	var pose := _pose()
	var crouch: float = pose["crouch"]
	var bob: float = pose["bob"]
	var lean: float = pose["lean"]
	var skin := Color(0.36, 0.23, 0.16)
	var suit := Color(0.16, 0.24, 0.46)
	var suit_dark := Color(0.11, 0.16, 0.32)
	var shirt := Color(0.93, 0.93, 0.95)
	var shoe := Color(0.08, 0.08, 0.09)
	var plaid := Color(0.28, 0.40, 0.66)

	_leg(pose["back_knee"], pose["back_foot"], suit_dark, 11.0, crouch)
	_leg(pose["front_knee"], pose["front_foot"], suit, 12.0, crouch)
	_plaid_leg(pose["front_foot"], crouch, plaid)
	_shoe(pose["back_foot"], shoe)
	_shoe(pose["front_foot"], shoe)

	var hip := Vector2(lean * 0.2, -80 + crouch * 0.55 + bob * 0.2)
	var chest := Vector2(lean, -130 + crouch + bob)
	_torso(hip, chest, suit, 20.0)
	_plaid_torso(chest, crouch, plaid)
	# shirt and vest
	draw_colored_polygon(PackedVector2Array([
		chest + Vector2(-6, -8),
		chest + Vector2(6, -8),
		chest + Vector2(4, 16),
		chest + Vector2(-4, 16),
	]), shirt)
	draw_colored_polygon(PackedVector2Array([
		chest + Vector2(-8, 0),
		chest + Vector2(8, 0),
		chest + Vector2(7, 22),
		chest + Vector2(-7, 22),
	]), suit.lightened(0.08))
	draw_line(chest + Vector2(0, -6), chest + Vector2(0, 18), Color(0.18, 0.32, 0.62), 3.0)
	draw_circle(chest + Vector2(8, 6), 2.0, Color(0.92, 0.92, 0.94))

	_arm(Vector2(-12 + lean * 0.4, -124 + crouch + bob), pose["back_arm"] + Vector2(lean, crouch + bob), pose["back_hand"] + Vector2(lean, crouch + bob), suit_dark, 8.0)
	_arm(Vector2(12 + lean * 0.4, -124 + crouch + bob), pose["front_arm"] + Vector2(lean, crouch + bob), pose["front_hand"] + Vector2(lean, crouch + bob), suit, 8.5)
	draw_circle(pose["front_hand"] + Vector2(lean, crouch + bob), 4.2, skin)
	draw_circle(pose["back_hand"] + Vector2(lean, crouch + bob), 4.0, skin)

	var head := Vector2(lean + 2.0, -160 + crouch + bob)
	draw_circle(head, 15.2, skin)
	draw_circle(head + Vector2(0, -12), 12.0, Color(0.08, 0.07, 0.07))
	draw_rect(Rect2(head.x - 13, head.y - 4, 12, 7), Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(head.x + 1, head.y - 4, 12, 7), Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(head.x - 11, head.y - 3, 10, 5), Color(0.55, 0.7, 0.82, 0.35))
	draw_rect(Rect2(head.x + 3, head.y - 3, 10, 5), Color(0.55, 0.7, 0.82, 0.35))
	draw_line(head + Vector2(-1, -1), head + Vector2(1, -1), Color(0.15, 0.15, 0.16), 1.5)


func _torso(hip: Vector2, chest: Vector2, color: Color, width: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		chest + Vector2(-width, 0),
		chest + Vector2(width, 2),
		hip + Vector2(width - 3.0, 8),
		hip + Vector2(-width + 3.0, 8),
	]), color)


func _tattoos(chest: Vector2, crouch: float) -> void:
	var ink := Color(0.18, 0.12, 0.10, 0.85)
	draw_arc(chest + Vector2(0, 10), 7.0, PI, TAU, 8, ink, 1.4)
	draw_line(chest + Vector2(0, 4), chest + Vector2(0, 20), ink, 1.3)
	draw_line(chest + Vector2(-8, 22), chest + Vector2(8, 22), ink, 1.2)
	draw_circle(chest + Vector2(-7, 28), 2.2, ink)
	draw_circle(chest + Vector2(7, 28), 2.2, ink)
	draw_arc(chest + Vector2(-16, 8), 5.0, 0.4, 2.4, 6, ink, 1.2)


func _plaid_torso(chest: Vector2, crouch: float, color: Color) -> void:
	for i in range(-2, 3):
		draw_line(chest + Vector2(i * 6.0, -4), chest + Vector2(i * 6.0, 28), color, 1.0)
	for j in range(0, 5):
		draw_line(chest + Vector2(-16, j * 6.0), chest + Vector2(16, j * 6.0), color, 1.0)


func _plaid_leg(foot: Vector2, crouch: float, color: Color) -> void:
	draw_line(Vector2(8, -70 + crouch * 0.5), foot + Vector2(0, -8), color, 1.0)


func _leg(knee: Vector2, foot: Vector2, color: Color, width: float, crouch: float) -> void:
	var hip := Vector2(knee.x * 0.3, -78 + crouch * 0.55)
	draw_line(hip, knee + Vector2(0, crouch * 0.35), color, width)
	draw_line(knee + Vector2(0, crouch * 0.35), foot + Vector2(0, -6), color, width - 1.0)
	draw_circle(knee + Vector2(0, crouch * 0.35), width * 0.45, color)


func _arm(shoulder: Vector2, elbow: Vector2, hand: Vector2, color: Color, width: float) -> void:
	draw_line(shoulder, elbow, color, width)
	draw_line(elbow, hand, color, width - 0.5)
	draw_circle(elbow, width * 0.42, color)
	draw_circle(hand, width * 0.48, color.lightened(0.08))


func _shoe(foot: Vector2, color: Color) -> void:
	draw_rect(Rect2(foot.x - 8, foot.y - 8, 20, 8), color)
	draw_rect(Rect2(foot.x - 8, foot.y - 3, 20, 3), Color(0.85, 0.85, 0.88))


func _pistol(hand: Vector2) -> void:
	draw_rect(Rect2(hand.x + 1, hand.y - 6, 24, 7), Color(0.08, 0.08, 0.09))
	draw_rect(Rect2(hand.x + 4, hand.y, 7, 12), Color(0.16, 0.14, 0.1))
	draw_rect(Rect2(hand.x + 22, hand.y - 5, 8, 4), Color(0.28, 0.28, 0.3))
	draw_circle(hand + Vector2(30, -3), 2.2, Color(1.0, 0.85, 0.3))
