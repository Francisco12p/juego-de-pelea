class_name CombatData
extends RefCounted

## Frame data for the 60 Hz combat simulation. All boxes are local to the fighter's feet, facing right.

const MAX_HEALTH := 100.0
const FIGHTER_SCALE := 1.92
const GROUND_Y := 648.0
const STAGE_LEFT := 118.0
const STAGE_RIGHT := 1162.0
const WALK_SPEED := 3.35
const BACK_SPEED := 2.55
const JUMP_SPEED := -12.2
const GRAVITY := 0.68
const BODY_PUSH := 96.0

const HAZARD_LEFT := 156.0
const HAZARD_RIGHT := 1124.0
const HAZARD_DAMAGE := 6.0
const WORLD := 0.0115


static func to_world(point: Vector2) -> Vector3:
	return Vector3(-(point.x - 640.0) * WORLD, (GROUND_Y - point.y) * WORLD, 0.0)

static func attacks_for(kind: int) -> Dictionary:
	var punch := {
		"startup": 4,
		"active": 3,
		"recovery": 8,
		"damage": 7.0,
		"hitstun": 13,
		"blockstun": 8,
		"hitstop": 5,
		"push": 5.4,
		"knockback": 3.6,
		"heavy": false,
		"low": false,
		"box": Rect2(16, -124, 50, 24),
	}
	var low_punch := punch.duplicate(true)
	low_punch["box"] = Rect2(14, -78, 48, 22)
	low_punch["low"] = true
	low_punch["damage"] = 6.0

	var kick := {
		"startup": 7,
		"active": 4,
		"recovery": 13,
		"damage": 11.0,
		"hitstun": 17,
		"blockstun": 10,
		"hitstop": 8,
		"push": 7.2,
		"knockback": 6.2,
		"heavy": true,
		"low": false,
		"box": Rect2(12, -86, 70, 30),
	}
	var low_kick := kick.duplicate(true)
	low_kick["box"] = Rect2(10, -42, 66, 24)
	low_kick["low"] = true
	low_kick["damage"] = 9.0
	low_kick["hitstun"] = 15

	var air_punch := punch.duplicate(true)
	air_punch["box"] = Rect2(14, -108, 48, 26)
	air_punch["damage"] = 8.0

	var moves := {
		"punch": punch,
		"low_punch": low_punch,
		"kick": kick,
		"low_kick": low_kick,
		"air_punch": air_punch,
	}

	if kind == 0:
		moves["special"] = {
			"startup": 9,
			"active": 2,
			"recovery": 16,
			"damage": 9.0,
			"hitstun": 16,
			"blockstun": 9,
			"hitstop": 7,
			"push": 4.0,
			"knockback": 5.0,
			"heavy": true,
			"low": false,
			"projectile": true,
			"cooldown": 78,
			"box": Rect2(20, -132, 28, 18),
		}
	else:
		moves["special"] = {
			"startup": 11,
			"active": 5,
			"recovery": 18,
			"damage": 15.0,
			"hitstun": 20,
			"blockstun": 12,
			"hitstop": 11,
			"push": 9.0,
			"knockback": 8.4,
			"heavy": true,
			"low": false,
			"lunge": 7.4,
			"cooldown": 70,
			"box": Rect2(10, -120, 64, 46),
		}
	return moves


static func hurtbox(crouching: bool, airborne: bool, knocked: bool) -> Rect2:
	if knocked:
		return Rect2(-46, -36, 92, 36)
	if crouching:
		return Rect2(-26, -112, 52, 112)
	if airborne:
		return Rect2(-22, -150, 44, 132)
	return Rect2(-24, -176, 48, 176)
