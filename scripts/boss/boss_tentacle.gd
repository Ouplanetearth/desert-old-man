extends CharacterBody2D

signal tentacle_damaged(amount: int, hit_pos: Vector2)
signal tentacle_finished(tentacle: Node2D)

const TEX_FRAMES: SpriteFrames = preload("res://assets/pixel16/frames/boss_tentacle_frames.tres")
const TEX_DUST: Texture2D = preload("res://assets/pixel16/vfx/dust_puff_2f.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")

const DMG_SLAM: int = 15
const STUCK_DURATION: float = 4.0

enum TState { RISE, CHARGE, SLAM, IMPACT, STUCK, RETRACT, DONE }

var _state: TState = TState.RISE
var _timer: float = 0.0
var _hit_flash: float = 0.0
var _cracked: bool = false
var _slam_checked: bool = false
var _facing_left: bool = false
var _base_x: float = 0.0
var _bleed_particles: CPUParticles2D = null
var _warn_dust: CPUParticles2D = null
var _player: Node2D = null
var is_dead: bool = false

var _anim: AnimatedSprite2D = null
var _col: CollisionShape2D = null


func setup(floor_pos: Vector2, face_left: bool, player_ref: Node2D) -> void:
	global_position = floor_pos
	_base_x = floor_pos.x
	_facing_left = face_left
	_player = player_ref


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("void_tentacle")
	z_index = 19
	collision_layer = 4 # Layer 3 = Enemy (hits player melee/sand wave/whirlwind/dog natively!)
	collision_mask = 0

	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = TEX_FRAMES
	_anim.flip_h = _facing_left
	_anim.position = Vector2(0.0, -48.0) # 96px tall frame -> bottom pixel sits flush at y=0 (floor!)
	_anim.play("rise")
	add_child(_anim)

	_col = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(64.0, 42.0)
	_col.shape = rect
	_col.position = Vector2(0.0, -21.0)
	_col.disabled = true # Vulnerable only once slammed/stuck!
	add_child(_col)

	_spawn_warn_dust()
	_state = TState.RISE
	_timer = 0.28


func _spawn_warn_dust() -> void:
	_warn_dust = CPUParticles2D.new()
	_warn_dust.position = Vector2(0.0, -2.0)
	_warn_dust.texture = TEX_DUST
	_warn_dust.amount = 14
	_warn_dust.lifetime = 0.45
	_warn_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_warn_dust.emission_rect_extents = Vector2(28.0, 2.0)
	_warn_dust.direction = Vector2(0.0, -1.0)
	_warn_dust.spread = 45.0
	_warn_dust.gravity = Vector2(0.0, 90.0)
	_warn_dust.initial_velocity_min = 18.0
	_warn_dust.initial_velocity_max = 44.0
	_warn_dust.scale_amount_min = 0.65
	_warn_dust.scale_amount_max = 1.15
	_warn_dust.color = Color(0.82, 0.36, 0.32, 0.85)
	add_child(_warn_dust)


func _spawn_slam_burst() -> void:
	var rocks := CPUParticles2D.new()
	rocks.global_position = global_position + Vector2(0.0, -2.0)
	rocks.texture = TEX_DUST
	rocks.amount = 18
	rocks.lifetime = 0.55
	rocks.one_shot = true
	rocks.explosiveness = 0.95
	rocks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rocks.emission_rect_extents = Vector2(30.0, 3.0)
	rocks.direction = Vector2(0.0, -1.0)
	rocks.spread = 70.0
	rocks.gravity = Vector2(0.0, 260.0)
	rocks.initial_velocity_min = 55.0
	rocks.initial_velocity_max = 135.0
	rocks.scale_amount_min = 0.7
	rocks.scale_amount_max = 1.4
	rocks.color = Color(0.95, 0.65, 0.52, 0.95)
	rocks.z_index = 24
	get_parent().add_child(rocks)
	rocks.emitting = true
	var tw := rocks.create_tween()
	tw.tween_interval(0.75)
	tw.tween_callback(rocks.queue_free)


func _spawn_bleed_particles() -> void:
	if _bleed_particles != null and is_instance_valid(_bleed_particles):
		return
	_bleed_particles = CPUParticles2D.new()
	_bleed_particles.position = Vector2(0.0, -18.0)
	_bleed_particles.texture = TEX_FF
	_bleed_particles.amount = 12
	_bleed_particles.lifetime = 0.65
	_bleed_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_bleed_particles.emission_rect_extents = Vector2(22.0, 8.0)
	_bleed_particles.direction = Vector2(0.0, -1.0)
	_bleed_particles.spread = 60.0
	_bleed_particles.gravity = Vector2(0.0, 65.0)
	_bleed_particles.initial_velocity_min = 18.0
	_bleed_particles.initial_velocity_max = 46.0
	_bleed_particles.scale_amount_min = 0.75
	_bleed_particles.scale_amount_max = 1.4
	_bleed_particles.color = Color(1.0, 0.24, 0.22, 0.92)
	_bleed_particles.z_index = 22
	add_child(_bleed_particles)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if _hit_flash > 0.0:
		_hit_flash -= delta
		_anim.modulate = Color(2.4, 2.2, 2.0, 1.0)
		if _hit_flash <= 0.0 and _state == TState.STUCK:
			_anim.play("cracked" if _cracked else "stuck")
	else:
		_anim.modulate = Color.WHITE

	_timer -= delta
	match _state:
		TState.RISE:
			if _timer <= 0.0:
				_state = TState.CHARGE
				_timer = 0.47 # Total telegraph 0.28 + 0.47 = 0.75s!
				_anim.play("charge")

		TState.CHARGE:
			# Subtle tremor warning before slam
			global_position.x = _base_x + randf_range(-1.2, 1.2)
			if _timer <= 0.0:
				global_position.x = _base_x
				if _warn_dust != null and is_instance_valid(_warn_dust):
					_warn_dust.emitting = false
				_state = TState.SLAM
				_timer = 0.12
				_anim.play("slam_arc")

		TState.SLAM:
			if _timer <= 0.0:
				_state = TState.IMPACT
				_timer = 0.16
				_anim.play("impact")
				_col.disabled = false
				_spawn_slam_burst()
				var sfx_t := get_node_or_null("/root/SfxManager")
				if sfx_t != null and sfx_t.has_method("play_sfx"):
					sfx_t.call("play_sfx", "boss_slam", 0.5)
				GameState.spawn_cinematic_explosion(get_parent(), global_position + Vector2(0.0, -4.0), global_position.y, 0.95, Color(1.0, 0.55, 0.42, 0.20), 4.6)
				if not _slam_checked:
					_slam_checked = true
					_check_slam_damage()

		TState.IMPACT:
			if _timer <= 0.0:
				_state = TState.STUCK
				_timer = STUCK_DURATION # EXACT 4.0s punish window!
				_anim.play("stuck")

		TState.STUCK:
			# Trembles helplessly while stuck in obsidian stone
			global_position.x = _base_x + sin(Time.get_ticks_msec() * 0.055) * 0.85
			if _timer <= 0.0:
				global_position.x = _base_x
				_start_retract()

		TState.RETRACT:
			if _timer <= 0.0:
				force_cleanup()


func _check_slam_damage() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null or not is_instance_valid(_player):
		return
	var dx: float = absf(_player.global_position.x - _base_x)
	var dy: float = absf(_player.global_position.y - global_position.y)
	if dx <= 40.0 and dy <= 42.0 and _player.has_method("take_damage"):
		var dir: float = signf(_player.global_position.x - _base_x)
		if dir == 0.0:
			dir = -1.0 if _facing_left else 1.0
		_player.take_damage(DMG_SLAM, Vector2(dir * 132.0, -96.0), self)


func take_damage(amount: int, _knockback: Vector2) -> void:
	if is_dead or _state not in [TState.IMPACT, TState.STUCK]:
		return
	_cracked = true
	_hit_flash = 0.10
	_anim.play("hit_spark")
	_spawn_bleed_particles()
	GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position + Vector2(0.0, -22.0), false, 20.0, Color(2.4, 0.72, 0.45, 1.0))
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(randf_range(-10.0, 10.0), -46.0), str(amount), Color(1.0, 0.88, 0.34), true)
	GameState.hitstop(0.04)
	tentacle_damaged.emit(amount, global_position + Vector2(0.0, -22.0))


func _start_retract() -> void:
	_state = TState.RETRACT
	_timer = 0.32
	_col.disabled = true
	if _bleed_particles != null and is_instance_valid(_bleed_particles):
		_bleed_particles.emitting = false
	_anim.play("retract")


func force_cleanup() -> void:
	if is_dead:
		return
	is_dead = true
	_state = TState.DONE
	if _warn_dust != null and is_instance_valid(_warn_dust):
		_warn_dust.queue_free()
	if _bleed_particles != null and is_instance_valid(_bleed_particles):
		_bleed_particles.queue_free()
	tentacle_finished.emit(self)
	queue_free()
