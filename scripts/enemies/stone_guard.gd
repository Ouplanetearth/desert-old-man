extends "res://scripts/enemies/enemy_base.gd"

const TEX_PARRY_BURST: Texture2D = preload("res://assets/pixel16/vfx/parry_burst_2f.png")

var _shield_block_anim: float = 0.0
var _windup_elapsed: float = 0.0


func _ready() -> void:
	max_hp = 110
	move_speed = 24.0
	chase_speed = 34.0
	attack_damage = 16
	attack_range = 32.0
	detect_range = 150.0
	patrol_distance = 44.0
	telegraph_time = 0.64  # 0.14s raise + 0.50s overhead glowing mace hold!
	attack_cooldown = 2.15
	moli_drop_min = 4
	moli_drop_max = 6
	super._ready()


func _physics_process(delta: float) -> void:
	_shield_block_anim = maxf(0.0, _shield_block_anim - delta)
	var prev_state: State = state
	super._physics_process(delta)
	if is_dead:
		return
	if state == State.TELEGRAPH:
		if prev_state != State.TELEGRAPH:
			_windup_elapsed = 0.0
		_windup_elapsed += delta
		# Natural 2-frame mace telegraph (raise -> glowing blue-gold overhead hold ~0.50s)
		anim.modulate = Color.WHITE
		_play("windup_raise" if _windup_elapsed < 0.14 else "windup_charge")
	elif state == State.ATTACK:
		_play("attack")
	elif _shield_block_anim > 0.0 and state != State.STAGGER:
		_play("shield")


func _start_attack() -> void:
	state = State.ATTACK
	_state_timer = 0.34
	_attack_did_hit = false
	velocity.x = _facing * 48.0
	_play("attack")
	GameState.spawn_dust(get_parent(), global_position + Vector2(_facing * 16.0, 0.0), _facing < 0.0)


func _process_attack(_delta: float) -> void:
	if not _attack_did_hit and _player != null and is_instance_valid(_player):
		var d: Vector2 = _player.global_position - global_position
		if absf(d.x) <= 36.0 and absf(d.y) <= 34.0:
			_attack_did_hit = true
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage, Vector2(_facing * 135.0, -78.0), self)


func apply_stagger(_duration: float = 1.5) -> void:
	if is_dead:
		return
	state = State.STAGGER
	_state_timer = 1.5
	_attack_did_hit = true
	velocity = Vector2(-_facing * 75.0, -35.0)
	_play("stagger")
	GameState.spawn_vfx(get_parent(), TEX_PARRY_BURST, 2, 44, 44, global_position + Vector2(_facing * 10.0, -18.0), false, 12.0, Color(0.55, 1.85, 2.3, 1.0))
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -40), "VỠ KHIÊN!", Color(0.45, 0.95, 1.0), true)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "parry_keng", 0.0)


func take_damage(amount: int, knockback: Vector2) -> void:
	if is_dead:
		return
	var hit_from_front: bool = (knockback.x * _facing) < 0.0
	if _player != null and is_instance_valid(_player):
		var player_in_front: bool = (_player.global_position.x - global_position.x) * _facing > 2.0
		if player_in_front:
			hit_from_front = true
	if hit_from_front and state != State.STAGGER and state != State.HURT:
		_shield_block_anim = 0.25
		_play("shield")
		velocity.x = signf(knockback.x) * 28.0
		GameState.spawn_vfx(get_parent(), TEX_PARRY_BURST, 2, 44, 44, global_position + Vector2(_facing * 14.0, -18.0), false, 16.0, Color(0.55, 1.75, 2.2, 1.0))
		GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "KENG!", Color(0.55, 0.92, 1.0), false)
		var sfx := get_node_or_null("/root/SfxManager")
		if sfx != null and sfx.has_method("play_sfx"):
			sfx.call("play_sfx", "block_clang")
		return
	super.take_damage(amount, Vector2(knockback.x * 0.45, minf(knockback.y, 0.0) * 0.35))


func _get_loot_drops() -> Array:
	var extra: String = "whetstone" if randf() < 0.45 else "spirit_vial"
	return [
		{"id": "shield_shard", "count": 1, "chance": 1.0},
		{"id": extra, "count": 1, "chance": 0.40},
	]
