extends "res://scripts/enemies/ch3_enemy_base.gd"

# Slime Rêu Độc: nhịp bật nhảy nặng (nén 0.2s -> vòng cung -> đáp), chết để vũng độc 2s.
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_moss_slime_8f.png"
const PUDDLE_LIFE: float = 2.0

var _touch_cd: float = 0.0
var _charge: float = 0.0


class PoisonPuddle extends Area2D:
	var life: float = 2.0
	var _tick: float = 0.0
	var _spr: Sprite2D = null
	var _col: CollisionShape2D = null

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		z_index = 16
		_col = CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(34.0, 8.0)
		_col.shape = sh
		add_child(_col)
		_spr = Sprite2D.new()
		_spr.texture = preload("res://assets/pixel16/vfx/glow_radial.png")
		var am := CanvasItemMaterial.new()
		am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_spr.material = am
		_spr.scale = Vector2(1.3, 0.30)
		_spr.modulate = Color(0.36, 0.86, 0.30, 0.45)
		add_child(_spr)

	func _cleanup() -> void:
		# Tắt hitbox sạch trước khi giải phóng (không để vũng "ma" ăn đòn).
		monitoring = false
		monitorable = false
		if _col != null:
			_col.set_deferred("disabled", true)
		queue_free()

	func _physics_process(delta: float) -> void:
		life -= delta
		_tick = maxf(0.0, _tick - delta)
		if _spr != null:
			_spr.modulate.a = clampf(life / PUDDLE_LIFE, 0.0, 1.0) * 0.45
		if life <= 0.0:
			_cleanup()
			return
		if _tick > 0.0:
			return
		for b in get_overlapping_bodies():
			if b != null and b.is_in_group("player"):
				_tick = 0.4
				var sc := get_tree().current_scene
				if sc != null and sc.has_method("apply_player_slow"):
					sc.call("apply_player_slow", 0.35)
				break


func _configure() -> void:
	sheet_path = SHEET_PATH
	config = Config.new(44, 8, 30.0, 0.0, -152.0)
	detect_range = 180.0
	exp_reward = 14
	_base_scale = Vector2(0.76, 0.76)
	_anim_offset = Vector2(0.0, -14.0)
	_col_size = Vector2(24.0, 16.0)
	_col_offset = Vector2(0.0, -8.0)
	_patrol_speed = 22.0
	_chase_speed = 30.0
	_attack_range = 30.0
	_telegraph = 0.20
	_strike_time = 0.50
	_attack_cd = 1.1
	knockback_mul = 0.65


func _idle_modulate() -> Color:
	return Color(1.0, 1.12, 1.0, 1.0) if _charge > 0.0 else Color.WHITE


func _squash_charge() -> void:
	if _anim == null:
		return
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = _anim.create_tween()
	_squash_tween.tween_property(_anim, "scale", Vector2(_base_scale.x * 1.22, _base_scale.y * 0.72), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _update_ai(delta: float) -> void:
	var p := _get_player()
	_touch_cd = maxf(0.0, _touch_cd - delta)

	if is_on_floor():
		if _charge > 0.0:
			# Nén lực 0.2s
			_charge -= delta
			velocity.x = 0.0
			_play("windup")
			if _charge <= 0.0:
				if p != null and is_instance_valid(p):
					_facing = 1.0 if p.global_position.x >= global_position.x else -1.0
				velocity = Vector2(_facing * 82.0, _jump_v)
				_play("strike")
				_cd = 1.1
		else:
			_play("move")
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			if _cd <= 0.0:
				_charge = 0.20
				_squash_charge()
	else:
		_play("strike" if velocity.y < 0.0 else "recover")

	if p != null and _touch_cd <= 0.0 and global_position.distance_to(p.global_position) < 20.0 and _line_clear_to(p.global_position) and p.has_method("take_damage"):
		_touch_cd = 1.0
		p.take_damage(attack_damage, Vector2(_facing * 80.0, -70.0), self)
		if p.has_method("grant_invuln"):
			p.grant_invuln(0.6)
		if p.has_method("grant_invuln"):
			p.call("grant_invuln", 0.6)


func _on_died() -> void:
	var parent := get_parent()
	if parent != null and is_instance_valid(parent):
		var puddle := PoisonPuddle.new()
		puddle.life = PUDDLE_LIFE
		parent.add_child(puddle)
		puddle.global_position = global_position
	super()
