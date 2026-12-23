extends Node2D

const TEX_CIRCLE: Texture2D = preload("res://assets/pixel16/vfx/sky_magic_circle.png")
const TEX_METEOR: Texture2D = preload("res://assets/pixel16/vfx/sky_meteor.png")
const TEX_SPEAR: Texture2D = preload("res://assets/pixel16/vfx/sky_spear.png")
const TEX_LIGHTNING: Texture2D = preload("res://assets/pixel16/vfx/sky_lightning.png")
const TEX_IMP_1: Texture2D = preload("res://assets/pixel16/vfx/sky_impact_1.png")
const TEX_IMP_2: Texture2D = preload("res://assets/pixel16/vfx/sky_impact_2.png")
const TEX_IMP_3: Texture2D = preload("res://assets/pixel16/vfx/sky_impact_3.png")
const TEX_SHOCK: Texture2D = preload("res://assets/pixel16/vfx/sky_shockwave.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")

enum Kind { METEOR, SPEAR, LIGHTNING }
enum Phase { TELEGRAPH, FALLING, IMPACT }

var _kind: Kind = Kind.METEOR
var _phase: Phase = Phase.TELEGRAPH
var _target_x: float = 320.0
var _floor_y: float = 216.0
var _spawn_y: float = 28.0
var _timer: float = 0.0
var _hit_done: bool = false
var _dmg: int = 12
var _player: Node2D = null
var _vel: Vector2 = Vector2.ZERO

var _add_mat: CanvasItemMaterial = null
var _circle: Sprite2D = null
var _proj: Sprite2D = null
var _trail: CPUParticles2D = null
var _floor_hint: CPUParticles2D = null
var _impact_spr: Sprite2D = null
var _shock_spr: Sprite2D = null
var _imp_step: int = 0


func setup(kind_idx: int, target_x: float, floor_y: float, player_ref: Node2D, dmg: int = 12) -> void:
	_kind = kind_idx as Kind
	_target_x = target_x
	_floor_y = floor_y
	_player = player_ref
	_dmg = dmg
	global_position = Vector2(target_x, floor_y)


func _ready() -> void:
	add_to_group("void_sky_attack")
	z_index = 23

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Overhead rotating red magic circle telegraph (0.65s!)
	_circle = Sprite2D.new()
	_circle.texture = TEX_CIRCLE
	_circle.material = _add_mat
	_circle.position = Vector2(0.0, _spawn_y - _floor_y)
	_circle.scale = Vector2(0.25, 0.25)
	_circle.modulate = Color(1.6, 0.45, 0.45, 0.92)
	add_child(_circle)

	# Subtle ground ember warning hint (NO red boxes/lasers!)
	_floor_hint = CPUParticles2D.new()
	_floor_hint.position = Vector2(0.0, -2.0)
	_floor_hint.texture = TEX_FF
	_floor_hint.amount = 10
	_floor_hint.lifetime = 0.42
	_floor_hint.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_floor_hint.emission_rect_extents = Vector2(18.0, 2.0)
	_floor_hint.direction = Vector2(0.0, -1.0)
	_floor_hint.spread = 20.0
	_floor_hint.gravity = Vector2(0.0, -32.0)
	_floor_hint.initial_velocity_min = 18.0
	_floor_hint.initial_velocity_max = 42.0
	_floor_hint.scale_amount_min = 0.6
	_floor_hint.scale_amount_max = 1.15
	_floor_hint.color = Color(1.0, 0.28, 0.24, 0.85)
	add_child(_floor_hint)

	var tw := create_tween()
	tw.tween_property(_circle, "scale", Vector2(0.85, 0.85), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_phase = Phase.TELEGRAPH
	_timer = 0.65


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _circle != null and is_instance_valid(_circle):
		_circle.rotation += delta * 2.8

	match _phase:
		Phase.TELEGRAPH:
			if _circle != null and is_instance_valid(_circle):
				var p: float = 0.85 + sin(Time.get_ticks_msec() * 0.025) * 0.12
				_circle.scale = Vector2(p, p)
			if _timer <= 0.0:
				_launch_projectile()

		Phase.FALLING:
			if _kind == Kind.LIGHTNING:
				if _timer <= 0.0:
					_trigger_impact()
			else:
				_proj.position += _vel * delta
				if _proj.position.y >= -10.0:
					_proj.position = Vector2(0.0, -10.0)
					_trigger_impact()

		Phase.IMPACT:
			if _timer <= 0.0:
				_imp_step += 1
				if _imp_step == 1:
					_impact_spr.texture = TEX_IMP_2
					_impact_spr.position = Vector2(0.0, -28.0)
					_timer = 0.10
				elif _imp_step == 2:
					_impact_spr.texture = TEX_IMP_3
					_impact_spr.position = Vector2(0.0, -30.0)
					_timer = 0.10
				else:
					queue_free()


func _launch_projectile() -> void:
	_phase = Phase.FALLING
	if _floor_hint != null and is_instance_valid(_floor_hint):
		_floor_hint.emitting = false

	_proj = Sprite2D.new()
	_proj.material = _add_mat
	_proj.z_index = 24

	if _kind == Kind.LIGHTNING:
		_proj.texture = TEX_LIGHTNING
		_proj.position = Vector2(0.0, -92.0)
		_proj.scale = Vector2(0.88, 1.05)
		_proj.modulate = Color(1.9, 0.55, 0.55, 1.0)
		add_child(_proj)
		GameState.shake_camera(3.4, 0.14)
		_check_player_hit(24.0)
		_timer = 0.12
	else:
		var start_local := Vector2(36.0 if _kind == Kind.METEOR else 0.0, _spawn_y - _floor_y)
		var target_local := Vector2(0.0, -8.0)
		var spd: float = 340.0 if _kind == Kind.METEOR else 420.0
		_vel = (target_local - start_local).normalized() * spd
		_proj.position = start_local
		_proj.texture = TEX_METEOR if _kind == Kind.METEOR else TEX_SPEAR
		# Sprite arts point roughly down-left (~125 deg), adjust cleanly toward velocity!
		_proj.rotation = _vel.angle() - (2.18 if _kind == Kind.METEOR else 1.98)
		_proj.modulate = Color(1.65, 0.92, 0.72, 1.0) if _kind == Kind.METEOR else Color(1.8, 0.62, 0.62, 1.0)
		add_child(_proj)

		_trail = CPUParticles2D.new()
		_trail.texture = TEX_FF
		_trail.amount = 14
		_trail.lifetime = 0.28
		_trail.local_coords = false
		_trail.direction = -_vel.normalized()
		_trail.spread = 24.0
		_trail.gravity = Vector2(0.0, -15.0)
		_trail.initial_velocity_min = 20.0
		_trail.initial_velocity_max = 52.0
		_trail.scale_amount_min = 0.7
		_trail.scale_amount_max = 1.4
		_trail.color = Color(1.0, 0.42, 0.18, 0.95)
		_proj.add_child(_trail)

	# Fade overhead magic circle cleanly
	if _circle != null and is_instance_valid(_circle):
		var tw := create_tween()
		tw.tween_property(_circle, "modulate:a", 0.0, 0.28)
		tw.tween_callback(_circle.queue_free)


func _trigger_impact() -> void:
	_phase = Phase.IMPACT
	_imp_step = 0
	_timer = 0.09
	if _proj != null and is_instance_valid(_proj):
		if _trail != null and is_instance_valid(_trail):
			_trail.emitting = false
			var t := _trail
			_trail = null
			_proj.remove_child(t)
			get_parent().add_child(t)
			t.global_position = global_position + Vector2(0.0, -10.0)
			var twt := t.create_tween()
			twt.tween_interval(0.35)
			twt.tween_callback(t.queue_free)
		_proj.queue_free()

	_impact_spr = Sprite2D.new()
	_impact_spr.texture = TEX_IMP_1
	_impact_spr.material = _add_mat
	_impact_spr.position = Vector2(0.0, -24.0)
	_impact_spr.modulate = Color(1.85, 0.85, 0.72, 1.0)
	_impact_spr.z_index = 25
	add_child(_impact_spr)

	# Impact sparks & 6-layer cinematic explosion (flash 0.08s, shockwave, đá vụn, khói, shake 0.35s, scorch pool 12)
	var sfx_sk := get_node_or_null("/root/SfxManager")
	if sfx_sk != null and sfx_sk.has_method("play_sfx"):
		sfx_sk.call("play_sfx", "boss_slam", -1.5, 0.12)
	GameState.spawn_cinematic_explosion(get_parent(), global_position + Vector2(0.0, -4.0), _floor_y, 0.78, Color(1.0, 0.42, 0.32, 0.18), 3.8)
	if not _hit_done:
		_check_player_hit(26.0)


func _check_player_hit(radius_x: float) -> void:
	if _hit_done:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null or not is_instance_valid(_player):
		return
	var dx: float = absf(_player.global_position.x - _target_x)
	var dy: float = absf(_player.global_position.y - _floor_y)
	if dx <= radius_x and dy <= 42.0 and _player.has_method("take_damage"):
		_hit_done = true
		var dir: float = signf(_player.global_position.x - _target_x)
		if dir == 0.0:
			dir = -1.0
		_player.take_damage(_dmg, Vector2(dir * 105.0, -82.0), null)
