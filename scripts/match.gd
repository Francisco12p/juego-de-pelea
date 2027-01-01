extends Node3D

const INTRO_FRAMES := 70
const ROUND_SECONDS := 99

var p1: StreetFighter
var p2: StreetFighter
var view1: FighterView
var view2: FighterView
var stage: StreetStage
var hud: FightHud
var fx: ImpactLayer
var camera: Camera3D
var bullet_root: Node3D
var patrol_root: Node3D

var bullets: Array = []
var patrols: Array = []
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
var capture_kind: String = ""
var capture_armed: bool = false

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
		start1 = Vector2(560, CombatData.GROUND_Y)
		start2 = Vector2(720, CombatData.GROUND_Y)
	p1.setup(StreetFighter.Kind.TATTOOED, 1, start1, 1)
	p2.setup(StreetFighter.Kind.SUIT, 2, start2, -1)

	view1 = FighterView.new()
	view2 = FighterView.new()
	view1.fighter = p1
	view2.fighter = p2
	add_child(view1)
	add_child(view2)
	view1.setup(int(p1.kind))
	view2.setup(int(p2.kind))

	bullet_root = Node3D.new()
	add_child(bullet_root)
	patrol_root = Node3D.new()
	add_child(patrol_root)

	camera = Camera3D.new()
	camera.fov = 42.0
	camera.current = true
	camera.position = Vector3(0, 1.55, -7.4)
	add_child(camera)
	camera.look_at(Vector3(0, 1.15, 0.6))

	hud = FightHud.new()
	add_child(hud)
	fx = ImpactLayer.new()
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 2
	fx_layer.add_child(fx)
	add_child(fx_layer)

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
		elif arg == "--capture" and i + 1 < args.size():
			capture_kind = str(args[i + 1])
			demo = true
			i += 1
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
		_spawn_patrols()
		_tick_bullets()
		_tick_patrols()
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
	_sync_bullets()
	_sync_patrols()
	_store_keys()
	_maybe_capture()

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
	if capture_kind == "pistols":
		if player == 1 and frame_i == 8:
			blank["special"] = true
		return blank
	if capture_kind == "patrulla":
		if player == 2 and frame_i == 8:
			blank["special"] = true
		return blank
	if player == 1:
		if frame_i < 18:
			blank["right"] = true
		elif frame_i == 28:
			blank["punch"] = true
		elif frame_i == 52:
			blank["kick"] = true
		elif capture_kind.is_empty() and frame_i == 82:
			blank["special"] = true
	else:
		if frame_i < 16:
			blank["left"] = true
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
			var origin: Vector2 = fighter.pos + Vector2(float(fighter.facing) * 52.0, -128.0)
			bullets.append({
				"pos": origin,
				"vel": Vector2(float(fighter.facing) * 11.5, 0),
				"owner": fighter.player_index,
				"life": 48,
				"facing": fighter.facing,
			})
			sfx_gun.play()
			fx.spawn(_screen(origin + Vector2(float(fighter.facing) * 16.0, 0)), true, "¡PISTOLAS!")
			capture_armed = capture_kind == "pistols"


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


func _sync_bullets() -> void:
	for child in bullet_root.get_children():
		child.queue_free()
	for bullet in bullets:
		var shot := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.16, 0.04, 0.04)
		shot.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1.0, 0.84, 0.25)
		material.emission_enabled = true
		material.emission = Color(1.0, 0.7, 0.15)
		shot.material_override = material
		var pos: Vector2 = bullet["pos"]
		shot.position = CombatData.to_world(pos)
		bullet_root.add_child(shot)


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
	var overlap := hitbox.intersection(defender.world_hurtbox())
	_apply_attack(attacker, defender, attacker.current_move(), overlap.get_center())
	if capture_kind == "hit" or capture_kind.is_empty():
		capture_armed = true


func _apply_attack(attacker: StreetFighter, defender: StreetFighter, move: Dictionary, point: Vector2) -> void:
	var low := bool(move.get("low", false))
	var blocked := _is_blocking(defender, low)
	var heavy := bool(move.get("heavy", false))
	defender.apply_hit(float(move["damage"]), int(move["blockstun"] if blocked else move["hitstun"]), float(move["knockback"]), attacker.facing, blocked, heavy)
	attacker.pos.x -= float(attacker.facing) * float(move["push"]) * 0.35
	hitstop = int(move["hitstop"])
	shake = 0.08 if heavy else 0.04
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
	fx.spawn(_screen(point), heavy and not blocked, label)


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
		fx.spawn(_screen(Vector2(fighter.pos.x, fighter.pos.y - 120)), true, "CLANG")
		shake = 0.1
		hitstop = maxi(hitstop, 6)
		sfx_heavy.play()
	elif fighter.pos.x >= CombatData.HAZARD_RIGHT and fighter.vel.x > 1.5:
		fighter.apply_hazard(false)
		stage.ping_hazard(1)
		fx.spawn(_screen(Vector2(fighter.pos.x, fighter.pos.y - 120)), true, "CRASH")
		shake = 0.1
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
	var start1 := Vector2(560, CombatData.GROUND_Y) if demo or smoke else Vector2(390, CombatData.GROUND_Y)
	var start2 := Vector2(720, CombatData.GROUND_Y) if demo or smoke else Vector2(890, CombatData.GROUND_Y)
	p1.reset_round(start1, 1)
	p2.reset_round(start2, -1)
	bullets.clear()
	patrols.clear()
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
	camera.position = Vector3(0, 1.55, -7.4)
	camera.look_at(Vector3(0, 1.15, 0.6))


func _update_camera() -> void:
	var mid_x := (p1.pos.x + p2.pos.x) * 0.5
	var focus := CombatData.to_world(Vector2(mid_x, CombatData.GROUND_Y))
	var dist := 8.8
	var look_y := 1.22
	if cine_frames > 0:
		cine_frames -= 1
		focus = CombatData.to_world(Vector2(cine_point.x, CombatData.GROUND_Y))
		dist = 6.4
		look_y = 1.2
	var target := Vector3(focus.x, 1.48, -dist)
	if shake > 0.0:
		target += Vector3(randf_range(-shake, shake), randf_range(-shake, shake), 0)
		shake = move_toward(shake, 0.0, 0.006)
	camera.position = camera.position.lerp(target, 0.16)
	camera.look_at(Vector3(focus.x, look_y, 0.6))


func _refresh_hud() -> void:
	hud.set_health(p1.health, p2.health, chip1, chip2)
	hud.set_timer(int(ceil(float(round_frames) / 60.0)))
	if match_over:
		if not hud.banner.text.contains("ENTER"):
			hud.set_banner(hud.banner.text.strip_edges() + "   ENTER REVANCHA")
	if show_boxes:
		hud.set_debug("hurt P1 %s  hit %s" % [str(p1.world_hurtbox()), str(p1.local_hitbox())])
	else:
		hud.set_debug("")


func _screen(point: Vector2) -> Vector2:
	if camera == null:
		return point
	return camera.unproject_position(CombatData.to_world(point))


func _spawn_patrols() -> void:
	for fighter: StreetFighter in [p1, p2]:
		if fighter.wants_patrol():
			fighter.mark_shot()
			var start_x := fighter.pos.x - float(fighter.facing) * 220.0
			patrols.append({
				"pos": Vector2(start_x, CombatData.GROUND_Y),
				"vel": float(fighter.facing) * 13.5,
				"owner": fighter.player_index,
				"facing": fighter.facing,
				"hit": false,
				"life": 70,
			})
			fx.spawn(_screen(fighter.pos + Vector2(0, -150)), true, "¡PATRULLA!")


func _tick_patrols() -> void:
	var kept: Array = []
	for car in patrols:
		car["pos"] = Vector2(car["pos"]) + Vector2(float(car["vel"]), 0)
		car["life"] = int(car["life"]) - 1
		var owner: StreetFighter = p1 if int(car["owner"]) == 1 else p2
		var target: StreetFighter = p2 if owner == p1 else p1
		var car_pos: Vector2 = car["pos"]
		var box := Rect2(car_pos + Vector2(-46, -78), Vector2(92, 78))
		if not bool(car["hit"]) and target.world_hurtbox().intersects(box) and target.invuln <= 0 and not target.is_knocked():
			car["hit"] = true
			_apply_attack(owner, target, owner.moves["special"], box.get_center())
			if capture_kind == "patrulla":
				capture_armed = true
		var car_x: float = Vector2(car["pos"]).x
		if int(car["life"]) > 0 and car_x > -40.0 and car_x < 1320.0:
			kept.append(car)
	patrols = kept


func _sync_patrols() -> void:
	for child in patrol_root.get_children():
		child.queue_free()
	for car in patrols:
		var root := Node3D.new()
		var body := MeshInstance3D.new()
		var body_mesh := BoxMesh.new()
		body_mesh.size = Vector3(1.7, 0.55, 0.85)
		body.mesh = body_mesh
		body.position = Vector3(0, 0.42, 0)
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.92, 0.93, 0.95)
		body.material_override = white
		root.add_child(body)
		var cabin := MeshInstance3D.new()
		var cabin_mesh := BoxMesh.new()
		cabin_mesh.size = Vector3(0.8, 0.42, 0.78)
		cabin.mesh = cabin_mesh
		cabin.position = Vector3(-0.1, 0.86, 0)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.25, 0.4, 0.55)
		cabin.material_override = glass
		root.add_child(cabin)
		var stripe := MeshInstance3D.new()
		var stripe_mesh := BoxMesh.new()
		stripe_mesh.size = Vector3(1.72, 0.12, 0.88)
		stripe.mesh = stripe_mesh
		stripe.position = Vector3(0, 0.5, 0)
		var blue := StandardMaterial3D.new()
		blue.albedo_color = Color(0.08, 0.22, 0.62)
		stripe.material_override = blue
		root.add_child(stripe)
		var bar := MeshInstance3D.new()
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(0.42, 0.1, 0.28)
		bar.mesh = bar_mesh
		bar.position = Vector3(-0.05, 1.12, 0)
		var light := StandardMaterial3D.new()
		light.albedo_color = Color(0.9, 0.12, 0.12)
		light.emission_enabled = true
		light.emission = Color(1.0, 0.15, 0.1)
		bar.material_override = light
		root.add_child(bar)
		for wx in [-0.52, 0.52]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.18
			wheel_mesh.bottom_radius = 0.18
			wheel_mesh.height = 0.16
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees = Vector3(90, 0, 0)
			wheel.position = Vector3(wx, 0.18, 0.38)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.05, 0.05, 0.05)
			wheel.material_override = rubber
			root.add_child(wheel)
		var car_pos: Vector2 = car["pos"]
		root.position = CombatData.to_world(car_pos)
		root.position.z = 0.35
		root.rotation.y = PI if int(car["facing"]) > 0 else 0.0
		patrol_root.add_child(root)


func _maybe_capture() -> void:
	if capture_kind.is_empty() or screenshot_taken or screenshot_path.is_empty():
		return
	if capture_armed and hitstop > 0:
		_take_screenshot()
	elif capture_kind == "pistols" and capture_armed and not bullets.is_empty():
		_take_screenshot()
	elif frame_i > 160:
		_take_screenshot()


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
