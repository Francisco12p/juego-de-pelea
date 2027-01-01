extends Node2D

const INTRO_FRAMES := 70
const ROUND_SECONDS := 99

var p1: StreetFighter
var p2: StreetFighter
var view1: FighterView
var view2: FighterView
var stage: StreetStage
var hud: FightHud
var fx: ImpactLayer
var camera: Camera2D
var bullets_draw: Node2D
var boxes_draw: Node2D

var bullets: Array = []
var hitstop: int = 0
var intro_left: int = INTRO_FRAMES
var round_frames: int = ROUND_SECONDS * 60
var match_over: bool = false
var winner: int = 0
var chip1: float = CombatData.MAX_HEALTH
var chip2: float = CombatData.MAX_HEALTH
var show_boxes: bool = false
var frame_i: int = 0
var shake: float = 0.0
var cine_frames: int = 0
var cine_point := Vector2(640, 420)

var prev_keys: Dictionary = {}
var demo: bool = false
var smoke: bool = false
var screenshot_path: String = ""
var screenshot_taken: bool = false

var sfx_hit: AudioStreamPlayer
var sfx_heavy: AudioStreamPlayer
var sfx_block: AudioStreamPlayer
var sfx_gun: AudioStreamPlayer
var sfx_ko: AudioStreamPlayer


func _ready() -> void:
	_parse_args()
	stage = StreetStage.new()
	add_child(stage)

	p1 = StreetFighter.new()
	p2 = StreetFighter.new()
	var start1 := Vector2(390, CombatData.GROUND_Y)
	var start2 := Vector2(890, CombatData.GROUND_Y)
	if demo or smoke:
		start1 = Vector2(520, CombatData.GROUND_Y)
		start2 = Vector2(760, CombatData.GROUND_Y)
	p1.setup(StreetFighter.Kind.TATTOOED, 1, start1, 1)
	p2.setup(StreetFighter.Kind.SUIT, 2, start2, -1)

	view1 = FighterView.new()
	view2 = FighterView.new()
	view1.fighter = p1
	view2.fighter = p2
	view1.z_index = 4
	view2.z_index = 4
	add_child(view1)
	add_child(view2)

	fx = ImpactLayer.new()
	fx.z_index = 8
	add_child(fx)

	bullets_draw = Node2D.new()
	bullets_draw.z_index = 6
	bullets_draw.draw.connect(_draw_bullets)
	add_child(bullets_draw)

	boxes_draw = Node2D.new()
	boxes_draw.z_index = 12
	boxes_draw.draw.connect(_draw_boxes)
	add_child(boxes_draw)

	camera = Camera2D.new()
	camera.position = Vector2(640, 360)
	camera.enabled = true
	add_child(camera)

	hud = FightHud.new()
	add_child(hud)

	_setup_audio()
	if demo or smoke:
		intro_left = 0
		p1.begin_fight()
		p2.begin_fight()
	hud.set_banner("")


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := str(args[i])
		if arg == "--demo":
			demo = true
		elif arg == "--smoke":
			smoke = true
		elif arg == "--screenshot" and i + 1 < args.size():
			screenshot_path = str(args[i + 1])
			demo = true
			i += 1
		elif arg.begins_with("--screenshot="):
			screenshot_path = arg.get_slice("=", 1)
			demo = true
		i += 1


func _setup_audio() -> void:
	sfx_hit = _player("res://audio/hit.wav")
	sfx_heavy = _player("res://audio/heavy.wav")
	sfx_block = _player("res://audio/block.wav")
	sfx_gun = _player("res://audio/gun.wav")
	sfx_ko = _player("res://audio/ko.wav")


func _player(path: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	add_child(player)
	return player


func _physics_process(_delta: float) -> void:
	frame_i += 1
	if Input.is_physical_key_pressed(KEY_F3) and not bool(prev_keys.get("f3", false)):
		show_boxes = not show_boxes
	prev_keys["f3"] = Input.is_physical_key_pressed(KEY_F3)

	if match_over and _just(KEY_ENTER, "enter") or match_over and _just(KEY_KP_ENTER, "kpenter"):
		_rematch()
		_store_keys()
		return

	if hitstop > 0:
		hitstop -= 1
		_update_camera()
		fx.tick_visual(1.0 / 60.0)
		_refresh_hud()
		_store_keys()
		return

	if intro_left > 0:
		intro_left -= 1
		if intro_left == 40:
			hud.set_banner("¡PELEA!")
		if intro_left == 0:
			hud.set_banner("")
			p1.begin_fight()
			p2.begin_fight()
		_refresh_hud()
		_store_keys()
		return

	var in1 := _demo_input(1) if demo or smoke else _read_p1()
	var in2 := _demo_input(2) if demo or smoke else _read_p2()

	if not match_over:
		p1.tick(in1, p2)
		p2.tick(in2, p1)
		_separate()
		_spawn_shots()
		_tick_bullets()
		_resolve_strikes()
		_resolve_hazards()
		_check_end()
		round_frames = maxi(0, round_frames - 1)
		if round_frames == 0 and not match_over:
			_finish_by_health()

	_update_camera()
	fx.tick_visual(1.0 / 60.0)
	chip1 = move_toward(chip1, p1.health, 0.35)
	chip2 = move_toward(chip2, p2.health, 0.35)
	_refresh_hud()
	bullets_draw.queue_redraw()
	boxes_draw.queue_redraw()
	_store_keys()

	if smoke and frame_i == 90:
		_finish_smoke()
	if not screenshot_path.is_empty() and not screenshot_taken and frame_i >= 96:
		_take_screenshot()


func _read_p1() -> Dictionary:
	return {
		"left": Input.is_physical_key_pressed(KEY_A),
		"right": Input.is_physical_key_pressed(KEY_D),
		"up": _just(KEY_W, "p1u"),
		"down": Input.is_physical_key_pressed(KEY_S),
		"punch": _just(KEY_F, "p1p"),
		"kick": _just(KEY_G, "p1k"),
		"special": _just(KEY_V, "p1s"),
		"block": Input.is_physical_key_pressed(KEY_B),
	}


func _read_p2() -> Dictionary:
	return {
		"left": Input.is_physical_key_pressed(KEY_LEFT),
		"right": Input.is_physical_key_pressed(KEY_RIGHT),
		"up": _just(KEY_UP, "p2u"),
		"down": Input.is_physical_key_pressed(KEY_DOWN),
		"punch": _just(KEY_KP_4, "p2p") or _just(KEY_4, "p24"),
		"kick": _just(KEY_KP_5, "p2k") or _just(KEY_5, "p25"),
		"special": _just(KEY_KP_1, "p2s") or _just(KEY_1, "p21"),
		"block": Input.is_physical_key_pressed(KEY_KP_2) or Input.is_physical_key_pressed(KEY_2),
	}


func _just(key: Key, id: String) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var was := bool(prev_keys.get(id, false))
	prev_keys[id] = now
	return now and not was


func _store_keys() -> void:
	prev_keys["p1u"] = Input.is_physical_key_pressed(KEY_W)
	prev_keys["p1p"] = Input.is_physical_key_pressed(KEY_F)
	prev_keys["p1k"] = Input.is_physical_key_pressed(KEY_G)
	prev_keys["p1s"] = Input.is_physical_key_pressed(KEY_V)
	prev_keys["p2u"] = Input.is_physical_key_pressed(KEY_UP)
	prev_keys["p2p"] = Input.is_physical_key_pressed(KEY_KP_4) or Input.is_physical_key_pressed(KEY_4)
	prev_keys["p2k"] = Input.is_physical_key_pressed(KEY_KP_5) or Input.is_physical_key_pressed(KEY_5)
	prev_keys["p2s"] = Input.is_physical_key_pressed(KEY_KP_1) or Input.is_physical_key_pressed(KEY_1)
	prev_keys["enter"] = Input.is_physical_key_pressed(KEY_ENTER)
	prev_keys["kpenter"] = Input.is_physical_key_pressed(KEY_KP_ENTER)


func _demo_input(player: int) -> Dictionary:
	var blank := {
		"left": false, "right": false, "up": false, "down": false,
		"punch": false, "kick": false, "special": false, "block": false,
	}
	if match_over:
		return blank
	if player == 1:
		if frame_i < 28:
			blank["right"] = true
		elif frame_i == 36:
			blank["punch"] = true
		elif frame_i == 52:
			blank["kick"] = true
		elif frame_i == 82:
			blank["special"] = true
	else:
		if frame_i < 24:
			blank["left"] = true
		elif frame_i == 44:
			blank["punch"] = true
	return blank


func _separate() -> void:
	var gap := p2.pos.x - p1.pos.x
	var dist := absf(gap)
	if dist < CombatData.BODY_PUSH and p1.on_ground and p2.on_ground and not p1.is_knocked() and not p2.is_knocked():
		var push := (CombatData.BODY_PUSH - dist) * 0.5
		var dir := 1.0 if gap >= 0.0 else -1.0
		p1.pos.x -= push * dir
		p2.pos.x += push * dir
		p1.pos.x = clampf(p1.pos.x, CombatData.STAGE_LEFT, CombatData.STAGE_RIGHT)
		p2.pos.x = clampf(p2.pos.x, CombatData.STAGE_LEFT, CombatData.STAGE_RIGHT)


func _spawn_shots() -> void:
	for fighter: StreetFighter in [p1, p2]:
		if fighter.wants_shot():
			fighter.mark_shot()
			var origin: Vector2 = fighter.pos + Vector2(float(fighter.facing) * 46.0, -124.0) * CombatData.FIGHTER_SCALE
			bullets.append({
				"pos": origin,
				"vel": Vector2(float(fighter.facing) * 11.5, 0),
				"owner": fighter.player_index,
				"life": 48,
				"facing": fighter.facing,
			})
			sfx_gun.play()
			fx.spawn(origin + Vector2(float(fighter.facing) * 16.0, 0), false, "")


func _tick_bullets() -> void:
	var kept: Array = []
	for bullet in bullets:
		var bullet_pos_now: Vector2 = bullet["pos"]
		var bullet_vel: Vector2 = bullet["vel"]
		bullet["pos"] = bullet_pos_now + bullet_vel
		bullet["life"] = int(bullet["life"]) - 1
		var owner: StreetFighter = p1 if int(bullet["owner"]) == 1 else p2
		var target: StreetFighter = p2 if owner == p1 else p1
		var bullet_pos: Vector2 = bullet["pos"]
		var box := Rect2(bullet_pos - Vector2(8, 4), Vector2(16, 8))
		var hit := false
		if int(bullet["life"]) > 0 and target.world_hurtbox().intersects(box) and target.invuln <= 0 and not target.is_knocked():
			_apply_attack(owner, target, owner.moves["special"], box.get_center())
			hit = true
		var bullet_x: float = bullet["pos"].x
		if int(bullet["life"]) > 0 and not hit and bullet_x > 40.0 and bullet_x < 1240.0:
			kept.append(bullet)
	bullets = kept


func _resolve_strikes() -> void:
	_try_strike(p1, p2)
	_try_strike(p2, p1)


func _try_strike(attacker: StreetFighter, defender: StreetFighter) -> void:
	if not attacker.hitbox_active() or attacker.attack_connected:
		return
	if defender.invuln > 0 or defender.is_knocked():
		return
	var hitbox := attacker.local_hitbox()
	if hitbox.size == Vector2.ZERO:
		return
	if not hitbox.intersects(defender.world_hurtbox()):
		return
	attacker.attack_connected = true
	_apply_attack(attacker, defender, attacker.current_move(), hitbox.get_center())


func _apply_attack(attacker: StreetFighter, defender: StreetFighter, move: Dictionary, point: Vector2) -> void:
	var low := bool(move.get("low", false))
	var blocked := _is_blocking(defender, low)
	var heavy := bool(move.get("heavy", false))
	defender.apply_hit(float(move["damage"]), int(move["blockstun"] if blocked else move["hitstun"]), float(move["knockback"]), attacker.facing, blocked, heavy)
	attacker.pos.x -= float(attacker.facing) * float(move["push"]) * 0.35
	hitstop = int(move["hitstop"])
	shake = 7.0 if heavy else 3.5
	if heavy and not blocked:
		cine_frames = 26
		cine_point = point
	var label := "BAM" if heavy else "POW"
	if blocked:
		label = "BLK"
		sfx_block.play()
	elif heavy:
		sfx_heavy.play()
	else:
		sfx_hit.play()
	fx.spawn(point, heavy and not blocked, label)


func _is_blocking(defender: StreetFighter, low: bool) -> bool:
	if defender.state in [StreetFighter.State.HITSTUN, StreetFighter.State.KNOCKDOWN, StreetFighter.State.KO, StreetFighter.State.ATTACK]:
		return false
	if low:
		return defender.crouching and defender.guarding
	return (defender.guarding or defender.blocking) and not defender.crouching


func _resolve_hazards() -> void:
	_hazard_one(p1)
	_hazard_one(p2)


func _hazard_one(fighter: StreetFighter) -> void:
	if fighter.hazard_cooldown > 0:
		return
	if fighter.pos.x <= CombatData.HAZARD_LEFT and fighter.vel.x < -1.5:
		fighter.apply_hazard(true)
		stage.ping_hazard(-1)
		fx.spawn(Vector2(fighter.pos.x, fighter.pos.y - 120), true, "CLANG")
		shake = 8.0
		hitstop = maxi(hitstop, 6)
		sfx_heavy.play()
	elif fighter.pos.x >= CombatData.HAZARD_RIGHT and fighter.vel.x > 1.5:
		fighter.apply_hazard(false)
		stage.ping_hazard(1)
		fx.spawn(Vector2(fighter.pos.x, fighter.pos.y - 120), true, "CRASH")
		shake = 8.0
		hitstop = maxi(hitstop, 6)
		sfx_heavy.play()


func _check_end() -> void:
	if p1.health <= 0.0 or p2.health <= 0.0:
		match_over = true
		if p1.health <= 0.0 and p2.health <= 0.0:
			winner = 0
			hud.set_banner("DOBLE K.O.")
		elif p2.health <= 0.0:
			winner = 1
			hud.set_banner("P1 GANA")
		else:
			winner = 2
			hud.set_banner("P2 GANA")
		sfx_ko.play()
		cine_frames = 36
		cine_point = (p1.pos + p2.pos) * 0.5 + Vector2(0, -80)


func _finish_by_health() -> void:
	match_over = true
	if is_equal_approx(p1.health, p2.health):
		winner = 0
		hud.set_banner("TIEMPO")
	elif p1.health > p2.health:
		winner = 1
		hud.set_banner("P1 GANA")
	else:
		winner = 2
		hud.set_banner("P2 GANA")


func _rematch() -> void:
	var start1 := Vector2(540, CombatData.GROUND_Y) if demo or smoke else Vector2(390, CombatData.GROUND_Y)
	var start2 := Vector2(700, CombatData.GROUND_Y) if demo or smoke else Vector2(890, CombatData.GROUND_Y)
	p1.reset_round(start1, 1)
	p2.reset_round(start2, -1)
	bullets.clear()
	hitstop = 0
	intro_left = INTRO_FRAMES
	round_frames = ROUND_SECONDS * 60
	match_over = false
	winner = 0
	chip1 = CombatData.MAX_HEALTH
	chip2 = CombatData.MAX_HEALTH
	cine_frames = 0
	shake = 0.0
	frame_i = 0
	hud.set_banner("")
	camera.zoom = Vector2.ONE
	camera.position = Vector2(640, 360)


func _update_camera() -> void:
	var mid := (p1.pos.x + p2.pos.x) * 0.5
	var target := Vector2(clampf(mid, 520, 760), 360)
	var zoom := 1.0
	if cine_frames > 0:
		cine_frames -= 1
		target = cine_point.lerp(Vector2(640, 360), 0.35)
		zoom = 1.22
	if shake > 0.0:
		target += Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		shake = move_toward(shake, 0.0, 0.45)
	camera.position = camera.position.lerp(target, 0.18)
	camera.zoom = camera.zoom.lerp(Vector2(zoom, zoom), 0.2)


func _refresh_hud() -> void:
	hud.set_health(p1.health, p2.health, chip1, chip2)
	hud.set_timer(int(ceil(float(round_frames) / 60.0)))
	if match_over:
		hud.set_banner(hud.banner.text + "\n")
		# keep win text; rematch hint lives in banner via extra line
		if not hud.banner.text.contains("ENTER"):
			hud.set_banner(hud.banner.text.strip_edges() + "   ENTER REVANCHA")
	if show_boxes:
		hud.set_debug("hurt P1 %s  hit %s" % [str(p1.world_hurtbox()), str(p1.local_hitbox())])
	else:
		hud.set_debug("")


func _draw_bullets() -> void:
	for bullet in bullets:
		var pos: Vector2 = bullet["pos"]
		bullets_draw.draw_rect(Rect2(pos - Vector2(7, 2), Vector2(14, 4)), Color(1.0, 0.86, 0.25))
		bullets_draw.draw_circle(pos, 2.2, Color(1, 1, 0.8))


func _draw_boxes() -> void:
	if not show_boxes:
		return
	boxes_draw.draw_rect(p1.world_hurtbox(), Color(0.2, 0.9, 0.3, 0.25), false, 2.0)
	boxes_draw.draw_rect(p2.world_hurtbox(), Color(0.2, 0.9, 0.3, 0.25), false, 2.0)
	if p1.hitbox_active():
		boxes_draw.draw_rect(p1.local_hitbox(), Color(1, 0.2, 0.15, 0.4), false, 2.0)
	if p2.hitbox_active():
		boxes_draw.draw_rect(p2.local_hitbox(), Color(1, 0.2, 0.15, 0.4), false, 2.0)


func _take_screenshot() -> void:
	screenshot_taken = true
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(screenshot_path)
	print("screenshot ", screenshot_path, " err=", err)
	get_tree().quit()


func _finish_smoke() -> void:
	var ok := p2.health < CombatData.MAX_HEALTH or p1.health < CombatData.MAX_HEALTH
	print("SMOKE p1_hp=", p1.health, " p2_hp=", p2.health, " bullets=", bullets.size(), " frame=", frame_i)
	if not ok:
		push_error("SMOKE FAIL: no damage landed")
		get_tree().quit(1)
	else:
		print("SMOKE OK")
		get_tree().quit(0)
