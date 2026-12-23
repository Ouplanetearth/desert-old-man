extends "res://scripts/enemies/enemy_base.gd"

const ARROW_SCENE: PackedScene = preload("res://scenes/enemies/EnemyArrow.tscn")

# Natural 4-frame draw timings (zero red laser line!)
const AIM_RAISE_END: float = 0.09
const AIM_NOCK_END: float = 0.18
const AIM_HALF_END: float = 0.27
const AIM_FULL_HOLD: float = 0.45 # holds glowing red arrowhead ~0.45s so player reads shot clearly
const AIM_TOTAL_TIME: float = AIM_HALF_END + AIM_FULL_HOLD

enum SubAction { NONE, RUN_TO_EDGE, CROUCH_JUMP, AIRBORNE }

var _aim_dir: Vector2 = Vector2.LEFT
var _aim_elapsed: float = 0.0
var _shoot_timer: float = 0.0
var _shot_fired: bool = false
var _shots_fired_here: int = 0
var _shots_limit: int = 2
var _sub: SubAction = SubAction.NONE
var _jump_target: Vector2 = Vector2.ZERO
var _jump_timer: float = 0.0
var _drop_mask_timer: float = 0.0
var _run_timer: float = 0.0
var _reposition_cd: float = 0.0


func _ready() -> void:
	max_hp = 48
	move_speed = 76.0
	chase_speed = 86.0
	attack_damage = 10
	attack_range = 245.0
	detect_range = 250.0
	patrol_distance = 0.0
	telegraph_time = AIM_TOTAL_TIME
	attack_cooldown = 1.65
	moli_drop_min = 3
	moli_drop_max = 4
	_shots_limit = randi_range(1, 2)
	super._ready()


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_reposition_cd = maxf(0.0, _reposition_cd - delta)
	_hp_bar_timer = maxf(0.0, _hp_bar_timer - delta)
	if _hp_bar_timer <= 0.0 or is_dead:
		hp_bar_bg.visible = false

	# Re-enable world collision after dropping through a one-way platform
	if _drop_mask_timer > 0.0:
		_drop_mask_timer -= delta
		if _drop_mask_timer <= 0.0:
			set_collision_mask_value(1, true)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		anim.modulate = Color(3.0, 3.0, 3.0, 1.0)
	elif state == State.STAGGER:
		anim.modulate = Color(1.45, 1.35, 0.60, 1.0)
	else:
		# Natural glowing arrowhead frame provides clear telegraph without blinking red body
		anim.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y = minf(360.0, velocity.y + GRAVITY * delta)

	if is_dead:
		set_collision_mask_value(1, true)
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		move_and_slide()
		anim.modulate.a = maxf(0.0, anim.modulate.a - delta * 2.2)
		return

	if GameState.cutscene_active or GameState.enemy_grace_active:
		velocity.x = 0.0
		move_and_slide()
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var dist_x: float = 9999.0
	var dist_y: float = 9999.0
	if _player != null and is_instance_valid(_player):
		dist_x = _player.global_position.x - global_position.x
		dist_y = _player.global_position.y - global_position.y

	match state:
		State.PATROL, State.CHASE:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _player != null and is_instance_valid(_player) and absf(dist_x) <= detect_range and absf(dist_y) <= 150.0:
				_facing = 1.0 if dist_x >= 0.0 else -1.0
				# Relocate immediately if player closes in!
				if absf(dist_x) <= 92.0 and _reposition_cd <= 0.0 and is_on_floor():
					if _try_start_reposition():
						move_and_slide()
						anim.flip_h = _facing < 0.0
						return
				if _attack_cd <= 0.0 and is_on_floor():
					state = State.TELEGRAPH
					_state_timer = AIM_TOTAL_TIME
					_aim_elapsed = 0.0
					_shot_fired = false
					_aim_dir = _compute_aim_dir()
					_play("aim_raise")
			_play("idle" if is_on_floor() else ("jump" if velocity.y < 0.0 else "fall"))

		State.TELEGRAPH:
			velocity.x = 0.0
			_aim_elapsed += delta
			_state_timer -= delta
			# Track aim direction subtly while raising/nocking; lock during final glowing hold
			if _aim_elapsed < AIM_HALF_END and _player != null and is_instance_valid(_player):
				_facing = 1.0 if (_player.global_position.x - global_position.x) >= 0.0 else -1.0
				_aim_dir = _compute_aim_dir()
			if _aim_elapsed < AIM_RAISE_END:
				_play("aim_raise")
			elif _aim_elapsed < AIM_NOCK_END:
				_play("aim_nock")
			elif _aim_elapsed < AIM_HALF_END:
				_play("aim_half")
			else:
				_play("aim_full")
			if _state_timer <= 0.0:
				state = State.ATTACK
				_shoot_timer = 0.26
				_shot_fired = false

		State.ATTACK:
			velocity.x = 0.0
			_play("shoot")
			if not _shot_fired:
				_shot_fired = true
				var arrow := ARROW_SCENE.instantiate() as Area2D
				get_parent().add_child(arrow)
				arrow.setup(_aim_dir, global_position + Vector2(_facing * 14.0, -20.0), self)
				var sfx := get_node_or_null("/root/SfxManager")
				if sfx != null and sfx.has_method("play_sfx"):
					sfx.call("play_sfx", "slash_1", -4.0, 0.12)
				_shots_fired_here += 1
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				_attack_cd = attack_cooldown
				if _shots_fired_here >= _shots_limit and _reposition_cd <= 0.0 and _try_start_reposition():
					pass
				else:
					state = State.PATROL

		State.RETREAT:
			_process_reposition(delta)

		State.HURT, State.STAGGER:
			_sub = SubAction.NONE
			set_collision_mask_value(1, true)
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer -= delta
			_play("hurt")
			if _state_timer <= 0.0:
				state = State.PATROL
				# Quickly hop away after recovering from damage
				if _reposition_cd <= 0.0 and is_on_floor():
					_try_start_reposition()

	# Keep inside dungeon corridor zone so archer never clips past side walls
	global_position.x = clampf(global_position.x, 96.0, 628.0)
	move_and_slide()
	anim.flip_h = _facing < 0.0


func _compute_aim_dir() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		return Vector2(_facing, 0.0)
	var origin := global_position + Vector2(_facing * 12.0, -20.0)
	var target := _player.global_position + Vector2(0.0, -14.0)
	var diff := target - origin
	if diff.length_squared() < 1.0:
		return Vector2(_facing, 0.0)
	return diff.normalized()


func _pick_target_platform() -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -9999.0
	var px: float = _player.global_position.x if (_player != null and is_instance_valid(_player)) else global_position.x

	for node in get_tree().get_nodes_in_group("one_way_platform"):
		if not (node is Node2D) or not node.has_meta("top_y"):
			continue
		var top_y: float = float(node.get_meta("top_y"))
		var lx: float = float(node.get_meta("left_x")) + 12.0
		var rx: float = float(node.get_meta("right_x")) - 12.0
		if rx <= lx:
			continue
		var tx: float = clampf((lx + rx) * 0.5 + randf_range(-10.0, 10.0), lx, rx)
		# Stay in corridor combat zone (before Boss Arena trigger x=635)
		if tx < 96.0 or tx > 628.0:
			continue
		var dist_self: float = absf(tx - global_position.x)
		var dy_self: float = global_position.y - top_y
		# Must be a different ledge, comfortably jumpable in one arc
		if dist_self < 36.0 or dist_self > 180.0 or dy_self > 58.0 or dy_self < -68.0:
			continue
		var dist_player: float = absf(tx - px)
		# Prefer elevated ledges that keep comfortable shooting distance (110..210px) from player
		var score: float = minf(dist_player, 210.0) * 1.15 - absf(dist_player - 155.0) * 0.6 + (208.0 - top_y) * 0.35 + randf_range(0.0, 18.0)
		if score > best_score:
			best_score = score
			best = {"x": tx, "y": top_y}
	return best


func _try_start_reposition() -> bool:
	var target: Dictionary = _pick_target_platform()
	if target.is_empty():
		return false
	_jump_target = Vector2(float(target["x"]), float(target["y"]))
	_shots_fired_here = 0
	_shots_limit = randi_range(1, 2)
	_reposition_cd = 2.6
	_facing = 1.0 if _jump_target.x >= global_position.x else -1.0
	state = State.RETREAT
	_sub = SubAction.RUN_TO_EDGE
	_run_timer = 0.24
	_play("run")
	return true


func _process_reposition(delta: float) -> void:
	match _sub:
		SubAction.RUN_TO_EDGE:
			_run_timer -= delta
			var dir: float = signf(_jump_target.x - global_position.x)
			if dir == 0.0:
				dir = _facing
			_facing = dir
			velocity.x = dir * move_speed
			_play("run")
			if _run_timer <= 0.0 or not _is_dir_safe(dir):
				velocity.x = 0.0
				_sub = SubAction.CROUCH_JUMP
				_state_timer = 0.16
				_play("crouch")

		SubAction.CROUCH_JUMP:
			velocity.x = 0.0
			_state_timer -= delta
			_play("crouch")
			if _state_timer <= 0.0:
				# Compute clean ballistic jump arc onto target platform!
				var apex_y: float = minf(global_position.y, _jump_target.y) - 24.0
				var rise: float = maxf(18.0, global_position.y - apex_y)
				var fall_h: float = maxf(10.0, _jump_target.y - apex_y)
				var vy: float = -sqrt(2.0 * GRAVITY * rise)
				var t_up: float = -vy / GRAVITY
				var t_dn: float = sqrt(2.0 * fall_h / GRAVITY)
				var vx: float = clampf((_jump_target.x - global_position.x) / maxf(0.26, t_up + t_dn), -165.0, 165.0)
				velocity = Vector2(vx, vy)
				_facing = 1.0 if vx >= 0.0 else -1.0
				# Drop through current one-way ledge if jumping downward
				if _jump_target.y > global_position.y + 10.0:
					set_collision_mask_value(1, false)
					_drop_mask_timer = 0.18
				_sub = SubAction.AIRBORNE
				_jump_timer = 0.0
				GameState.spawn_dust(get_parent(), global_position, _facing < 0.0)
				_play("jump")

		SubAction.AIRBORNE:
			_jump_timer += delta
			_play("jump" if velocity.y < 0.0 else "fall")
			# Slight mid-air nudge so archer lands neatly on its target platform
			if _jump_timer > 0.15 and velocity.y > 0.0:
				var dx_rem: float = _jump_target.x - global_position.x
				velocity.x = move_toward(velocity.x, clampf(dx_rem * 3.0, -140.0, 140.0), 220.0 * delta)
			if (_jump_timer > 0.12 and is_on_floor()) or _jump_timer > 1.35:
				set_collision_mask_value(1, true)
				velocity.x = 0.0
				_sub = SubAction.NONE
				state = State.PATROL
				_attack_cd = minf(_attack_cd, 0.55)
				if _player != null and is_instance_valid(_player):
					_facing = 1.0 if _player.global_position.x >= global_position.x else -1.0
				GameState.spawn_dust(get_parent(), global_position, _facing < 0.0)
				_play("idle")


func take_damage(amount: int, knockback: Vector2) -> void:
	set_collision_mask_value(1, true)
	super.take_damage(amount, Vector2(knockback.x * 0.35, minf(knockback.y, 0.0) * 0.2))

func _get_loot_drops() -> Array:
	return [
		{"id": "bone", "count": randi_range(1, 2), "chance": 1.0},
		{"id": _pick_common_extra(), "count": 1, "chance": 0.45},
	]
