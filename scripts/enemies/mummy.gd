extends "res://scripts/enemies/enemy_base.gd"

const TEX_MUMMY: Texture2D = preload("res://assets/pixel16/sprites/mummy_sheet.png")


func _ready() -> void:
	max_hp = 60
	move_speed = 29.0
	chase_speed = 44.0
	attack_damage = 14
	attack_range = 24.0
	detect_range = 135.0
	telegraph_time = 0.44
	attack_cooldown = 1.62
	moli_drop_min = 2
	moli_drop_max = 4
	super._ready()


func _build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_strip(sf, "walk", TEX_MUMMY, 40, 36, [0, 1, 2], 6.0, true)
	_add_strip(sf, "attack", TEX_MUMMY, 40, 36, [2, 3], 9.0, false)
	_add_strip(sf, "hurt", TEX_MUMMY, 40, 36, [3], 8.0, false)
	return sf


func _start_attack() -> void:
	state = State.ATTACK
	_state_timer = 0.34
	_attack_did_hit = false
	velocity.x = _facing * 42.0
