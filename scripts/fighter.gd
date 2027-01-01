class_name StreetFighter
extends RefCounted

enum Kind { TATTOOED, SUIT }
enum State { INTRO, IDLE, WALK, CROUCH, JUMP, ATTACK, BLOCK, HITSTUN, BLOCKSTUN, KNOCKDOWN, KO }

var kind: Kind = Kind.TATTOOED
var player_index: int = 1
var pos := Vector2(380, CombatData.GROUND_Y)
var vel := Vector2.ZERO
var facing: int = 1
var health: float = CombatData.MAX_HEALTH
var state: State = State.INTRO
var state_frame: int = 0
var attack_name: String = ""
var attack_connected: bool = false
var flash: int = 0
var on_ground: bool = true
var crouching: bool = false
var blocking: bool = false
var special_cooldown: int = 0
var hazard_cooldown: int = 0
var invuln: int = 0
var walk_cycle: float = 0.0
var fired_shot: bool = false
var moves: Dictionary = {}
var stun_frames: int = 0
var guarding: bool = false


func setup(p_kind: Kind, p_index: int, start: Vector2, face: int) -> void:
	kind = p_kind
	player_index = p_index
	pos = start
	facing = face
	moves = CombatData.attacks_for(int(kind))
	reset_round(start, face)


func reset_round(start: Vector2, face: int) -> void:
	pos = start
	vel = Vector2.ZERO
	facing = face
	health = CombatData.MAX_HEALTH
	state = State.INTRO
	state_frame = 0
	attack_name = ""
	attack_connected = false
	flash = 0
	on_ground = true
	crouching = false
	blocking = false
	special_cooldown = 0
	hazard_cooldown = 0
	invuln = 0
	walk_cycle = 0.0
	fired_shot = false
	guarding = false
	stun_frames = 0


func begin_fight() -> void:
	if state == State.INTRO:
		state = State.IDLE
		state_frame = 0


func is_actionable() -> bool:
	return state in [State.IDLE, State.WALK, State.CROUCH, State.JUMP, State.BLOCK]


func is_knocked() -> bool:
	return state in [State.KNOCKDOWN, State.KO]


func current_move() -> Dictionary:
	if attack_name.is_empty() or not moves.has(attack_name):
		return {}
	return moves[attack_name]


func attack_total_frames() -> int:
	var move := current_move()
	if move.is_empty():
		return 0
	return int(move["startup"]) + int(move["active"]) + int(move["recovery"])


func hitbox_active() -> bool:
	if state != State.ATTACK:
		return false
	var move := current_move()
	if move.is_empty() or bool(move.get("projectile", false)):
		return false
	var startup := int(move["startup"])
	var active := int(move["active"])
	return state_frame >= startup and state_frame < startup + active


func wants_shot() -> bool:
	if state != State.ATTACK or attack_name != "special" or fired_shot:
		return false
	var move := current_move()
	if move.is_empty() or not bool(move.get("projectile", false)):
		return false
	return state_frame == int(move["startup"])


func wants_patrol() -> bool:
	if state != State.ATTACK or attack_name != "special" or fired_shot:
		return false
	var move := current_move()
	if move.is_empty() or not bool(move.get("patrol", false)):
		return false
	return state_frame == int(move["startup"])


func mark_shot() -> void:
	fired_shot = true


func local_hitbox() -> Rect2:
	var move := current_move()
	if move.is_empty():
		return Rect2()
	var box: Rect2 = move["box"]
	box.position *= CombatData.FIGHTER_SCALE
	box.size *= CombatData.FIGHTER_SCALE
	if facing < 0:
		box.position.x = -box.position.x - box.size.x
	return Rect2(pos + box.position, box.size)


func world_hurtbox() -> Rect2:
	var box := CombatData.hurtbox(crouching and on_ground, not on_ground, is_knocked())
	box.position *= CombatData.FIGHTER_SCALE
	box.size *= CombatData.FIGHTER_SCALE
	return Rect2(pos + box.position, box.size)


func tick(input: Dictionary, opponent: StreetFighter) -> void:
	state_frame += 1
	if flash > 0:
		flash -= 1
	if special_cooldown > 0:
		special_cooldown -= 1
	if hazard_cooldown > 0:
		hazard_cooldown -= 1
	if invuln > 0:
		invuln -= 1

	if state == State.INTRO or state == State.KO:
		vel.x = move_toward(vel.x, 0.0, 0.6)
		_integrate()
		return

	if state == State.HITSTUN or state == State.BLOCKSTUN:
		vel.x = move_toward(vel.x, 0.0, 0.45)
		_integrate()
		if state_frame >= stun_frames:
			_recover_from_stun()
		return

	if state == State.KNOCKDOWN:
		vel.x = move_toward(vel.x, 0.0, 0.35)
		_integrate()
		if state_frame >= 42 and on_ground:
			if health <= 0.0:
				state = State.KO
			else:
				state = State.IDLE
				invuln = 18
			state_frame = 0
			crouching = false
		return

	if state == State.ATTACK:
		_tick_attack()
		_integrate()
		return

	_face(opponent)
	_tick_neutral(input)
	_integrate()


func apply_hit(damage: float, stun: int, knock: float, from_facing: int, blocked: bool, heavy: bool) -> void:
	if invuln > 0 and not blocked:
		return
	flash = 6
	facing = -from_facing
	if blocked:
		state = State.BLOCKSTUN
		state_frame = 0
		stun_frames = stun
		vel.x = float(from_facing) * knock * 0.55
		attack_name = ""
		return
	health = max(0.0, health - damage)
	vel.x = float(from_facing) * knock
	attack_name = ""
	attack_connected = false
	crouching = false
	blocking = false
	state_frame = 0
	stun_frames = stun
	if health <= 0.0 or (heavy and knock >= 6.0):
		state = State.KNOCKDOWN
		vel.y = -4.2 if on_ground else vel.y
		on_ground = false
	else:
		state = State.HITSTUN


func apply_hazard(from_left: bool) -> void:
	if hazard_cooldown > 0 or state == State.KO:
		return
	hazard_cooldown = 28
	health = max(0.0, health - CombatData.HAZARD_DAMAGE)
	flash = 8
	vel.x = 7.5 if from_left else -7.5
	vel.y = -3.4
	on_ground = false
	state = State.KNOCKDOWN if health <= 0.0 else State.HITSTUN
	state_frame = 0
	stun_frames = 18
	attack_name = ""
	if health <= 0.0:
		state = State.KNOCKDOWN


func _recover_from_stun() -> void:
	if health <= 0.0:
		state = State.KNOCKDOWN
		state_frame = 0
		return
	state = State.IDLE
	state_frame = 0
	crouching = false
	blocking = false


func _face(opponent: StreetFighter) -> void:
	if opponent == null:
		return
	if state in [State.ATTACK, State.HITSTUN, State.BLOCKSTUN, State.KNOCKDOWN, State.KO]:
		return
	facing = 1 if opponent.pos.x >= pos.x else -1


func _tick_neutral(input: Dictionary) -> void:
	var left := bool(input.get("left", false))
	var right := bool(input.get("right", false))
	var up := bool(input.get("up", false))
	var down := bool(input.get("down", false))
	var punch := bool(input.get("punch", false))
	var kick := bool(input.get("kick", false))
	var special := bool(input.get("special", false))
	var block_btn := bool(input.get("block", false))
	var holding_back := (facing > 0 and left) or (facing < 0 and right)

	guarding = on_ground and (block_btn or holding_back)
	blocking = guarding and not down

	if guarding and down:
		state = State.CROUCH
		crouching = true
		vel.x = 0.0
		return

	if blocking:
		state = State.BLOCK
		crouching = false
		vel.x = move_toward(vel.x, 0.0, 0.8)
		return

	if punch or kick or special:
		_start_attack(punch, kick, special, down)
		return

	if not on_ground:
		state = State.JUMP
		crouching = false
		var air := 0.0
		if left:
			air -= 2.2
		if right:
			air += 2.2
		vel.x = air
		return

	if down:
		state = State.CROUCH
		crouching = true
		vel.x = 0.0
		return

	crouching = false
	if up:
		state = State.JUMP
		on_ground = false
		vel.y = CombatData.JUMP_SPEED
		vel.x = 0.0
		if left:
			vel.x = -2.4
		elif right:
			vel.x = 2.4
		return

	if left or right:
		state = State.WALK
		var dir := -1.0 if left else 1.0
		var speed := CombatData.WALK_SPEED
		if (facing > 0 and left) or (facing < 0 and right):
			speed = CombatData.BACK_SPEED
		vel.x = dir * speed
		walk_cycle += 0.28
	else:
		state = State.IDLE
		vel.x = move_toward(vel.x, 0.0, 0.9)


func _start_attack(punch: bool, kick: bool, special: bool, down: bool) -> void:
	var chosen := ""
	if special:
		if special_cooldown <= 0:
			chosen = "special"
		else:
			return
	elif kick:
		chosen = "low_kick" if down and on_ground else "kick"
	elif punch:
		if not on_ground:
			chosen = "air_punch"
		elif down:
			chosen = "low_punch"
		else:
			chosen = "punch"
	if chosen.is_empty() or not moves.has(chosen):
		return
	attack_name = chosen
	attack_connected = false
	fired_shot = false
	state = State.ATTACK
	state_frame = 0
	crouching = down and on_ground and chosen.begins_with("low")
	blocking = false
	var move: Dictionary = moves[chosen]
	if chosen == "special":
		special_cooldown = int(move.get("cooldown", 60))
	if move.has("lunge"):
		vel.x = float(facing) * float(move["lunge"])
	elif on_ground:
		vel.x = 0.0


func _tick_attack() -> void:
	var move := current_move()
	if move.is_empty():
		state = State.IDLE
		return
	if move.has("lunge") and state_frame < int(move["startup"]) + int(move["active"]):
		vel.x = float(facing) * float(move["lunge"]) * 0.72
	elif on_ground:
		vel.x = move_toward(vel.x, 0.0, 0.8)
	if state_frame >= attack_total_frames():
		attack_name = ""
		crouching = false
		state = State.IDLE if on_ground else State.JUMP
		state_frame = 0


func _integrate() -> void:
	if not on_ground:
		vel.y += CombatData.GRAVITY
	pos += vel
	if pos.y >= CombatData.GROUND_Y:
		pos.y = CombatData.GROUND_Y
		vel.y = 0.0
		on_ground = true
		if state == State.JUMP:
			state = State.IDLE
	else:
		on_ground = false
	pos.x = clampf(pos.x, CombatData.STAGE_LEFT, CombatData.STAGE_RIGHT)
	if pos.x <= CombatData.STAGE_LEFT or pos.x >= CombatData.STAGE_RIGHT:
		vel.x = 0.0
