extends "res://scripts/enemies/enemy_base.gd"

var _home_pos: Vector2 = Vector2.ZERO
var _dive_dir: Vector2 = Vector2.DOWN
var _dive_timer: float = 0.0
var _telegraph_elapsed: float = 0.0
var _hover_phase: float = 0.0
var _returning: bool = false


func _ready() -> void:
	max_hp = 38
	move_speed = 46.0
	chase_speed = 192.0
	attack_damage = 11
	attack_range = 175.0
	detect_range = 175.0
	patrol_distance = 52.0
	telegraph_time = 0.59  # 0.14s wing tuck + 0.45s curled blazing fire charge!
	attack_cooldown = 2.1
	moli_drop_min = 2
	moli_drop_max = 3
	super._ready()
	_home_pos = global_position
	_hover_phase = randf_range(0.0, TAU)
	anim.play("fly")


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_hp_bar_timer = maxf(0.0, _hp_bar_timer - delta)
	if _hp_bar_timer <= 0.0 or is_dead:
		hp_bar_bg.visible = false

	if _flash_timer > 0.0:
		_flash_timer -= delta
		anim.modulate = Color(3.0, 3.0, 3.0, 1.0)
	elif state == State.STAGGER:
		anim.modulate = Color(1.45, 1.35, 0.60, 1.0)
	else:
		# Natural fire charge frame provides clear read without harsh blinking
		anim.modulate = Color.WHITE

	if is_dead:
		velocity.y = minf(260.0, velocity.y + 480.0 * delta)
		move_and_slide()
		anim.modulate.a = maxf(0.0, anim.modulate.a - delta * 2.4)
		return

	if GameState.cutscene_active or GameState.enemy_grace_active:
		velocity = Vector2.ZERO
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	match state:
		State.PATROL, State.CHASE:
			if _returning:
				var back_vec := Vector2(_home_pos.x + sin(_anim_time * 1.4 + _hover_phase) * 32.0 - global_position.x, _home_pos.y - global_position.y)
				if back_vec.length() < 10.0:
					_returning = false
				velocity = back_vec.normalized() * 88.0
				_facing = 1.0 if velocity.x >= 0.0 else -1.0
				_play("ascend")
			else:
				var target_x: float = _home_pos.x + sin(_anim_time * 1.5 + _hover_phase) * patrol_distance
				var target_y: float = _home_pos.y + sin(_anim_time * 3.4 + _hover_phase) * 9.0
				velocity = Vector2((target_x - global_position.x) * 2.2, (target_y - global_position.y) * 4.5)
				if _player != null and is_instance_valid(_player):
					var d := _player.global_position - global_position
					_facing = 1.0 if d.x >= 0.0 else -1.0
					if _attack_cd <= 0.0 and absf(d.x) <= detect_range and d.y > 10.0 and d.y <= 155.0:
						state = State.TELEGRAPH
						_state_timer = telegraph_time
						_telegraph_elapsed = 0.0
						velocity = Vector2.ZERO
						_dive_dir = ((_player.global_position + Vector2(0.0, -14.0)) - global_position).normalized()
				_play("fly")

		State.TELEGRAPH:
			_telegraph_elapsed += delta
			_state_timer -= delta
			velocity = Vector2(0.0, sin(_anim_time * 18.0) * 10.0)
			if _player != null and is_instance_valid(_player):
				_facing = 1.0 if _player.global_position.x >= global_position.x else -1.0
				_dive_dir = ((_player.global_position + Vector2(0.0, -14.0)) - global_position).normalized()
			# Natural 2-frame dive telegraph: tuck wings -> curled blazing fire ball (~0.45s)
			_play("tuck" if _telegraph_elapsed < 0.14 else "charge")
			if _state_timer <= 0.0:
				state = State.ATTACK
				_dive_timer = 0.72
				_attack_did_hit = false
				velocity = _dive_dir * chase_speed
				var sfx := get_node_or_null("/root/SfxManager")
				if sfx != null and sfx.has_method("play_sfx"):
					sfx.call("play_sfx", "mob_growl", -2.5, 0.16)

		State.ATTACK:
			_dive_timer -= delta
			velocity = _dive_dir * chase_speed
			_play("dive")
			if not _attack_did_hit and _player != null and is_instance_valid(_player):
				var dp := (_player.global_position + Vector2(0.0, -14.0)) - global_position
				if dp.length() <= 20.0:
					_attack_did_hit = true
					if _player.has_method("take_damage"):
						_player.take_damage(attack_damage, Vector2(_facing * 105.0, -65.0), self)
					_returning = true
					state = State.PATROL
					_attack_cd = attack_cooldown
			if _dive_timer <= 0.0 or is_on_floor() or is_on_wall() or global_position.y >= 198.0:
				_returning = true
				state = State.PATROL
				_attack_cd = attack_cooldown

		State.HURT, State.STAGGER:
			_state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			velocity.y = minf(180.0, velocity.y + 260.0 * delta) if state == State.STAGGER else move_toward(velocity.y, 0.0, 260.0 * delta)
			_play("hurt")
			if _state_timer <= 0.0:
				_returning = true
				state = State.PATROL

	move_and_slide()
	anim.flip_h = _facing < 0.0


func _is_dir_safe(_dir: float) -> bool:
	return true

func _get_loot_drops() -> Array:
	return [
		{"id": "bat_wing", "count": 1, "chance": 1.0},
		{"id": "spirit_vial", "count": 1, "chance": 0.35},
	]
