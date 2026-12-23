extends "res://scripts/enemies/enemy_base.gd"

const TEX_SCORP: Texture2D = preload("res://assets/pixel16/sprites/scorpion_sheet.png")


func _ready() -> void:
	max_hp = 44
	move_speed = 46.0
	chase_speed = 70.0
	attack_damage = 11
	attack_range = 48.0
	detect_range = 148.0
	telegraph_time = 0.44
	attack_cooldown = 1.74
	moli_drop_min = 2
	moli_drop_max = 3
	super._ready()


func _build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_strip(sf, "walk", TEX_SCORP, 42, 34, [0, 1, 2], 8.0, true)
	_add_strip(sf, "attack", TEX_SCORP, 42, 34, [2, 3], 10.0, false)
	_add_strip(sf, "hurt", TEX_SCORP, 42, 34, [3], 8.0, false)
	return sf


func _start_attack() -> void:
	state = State.ATTACK
	_state_timer = 0.36
	_attack_did_hit = false
	velocity.x = _facing * 144.0
	velocity.y = -46.0


func _process_attack(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
	if not _attack_did_hit and _player != null and is_instance_valid(_player):
		var d: Vector2 = _player.global_position - global_position
		if absf(d.x) <= 22.0 and absf(d.y) <= 24.0:
			_attack_did_hit = true
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage, Vector2(_facing * 116.0, -68.0), self)

func _get_loot_drops() -> Array:
	return [
		{"id": "bone", "count": 1, "chance": 0.8},
		{"id": "desert_jerky", "count": 1, "chance": 0.30},
	]
