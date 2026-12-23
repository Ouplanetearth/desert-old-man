extends "res://scripts/enemies/ch3_enemy_base.gd"

# Bọ Hung Vỏ Gai: giáp mặt trước (chém chính diện -50% + tia lửa kim loại).
# Hạ sừng lấy đà 0.5s rồi lao húc ngang tốc độ cao; đụng tường/mép bệ -> choáng 0.6s (ăn 100% sát thương).
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_beetle_8f.png"


func _configure() -> void:
	sheet_path = SHEET_PATH
	config = Config.new(62, 12, 48.0, 0.5, 0.0)
	detect_range = 180.0
	exp_reward = 16
	_base_scale = Vector2(0.82, 0.82)
	_anim_offset = Vector2(0.0, -18.0)
	_col_size = Vector2(26.0, 18.0)
	_col_offset = Vector2(0.0, -9.0)
	_patrol_speed = 34.0
	_chase_speed = 48.0
	_attack_range = 34.0
	_telegraph = 0.50
	_strike_time = 0.50
	_attack_cd = 1.5
	knockback_mul = 0.7


func _idle_modulate() -> Color:
	if state == St.WINDUP:
		return Color(1.0, 1.4, 1.6, 1.0)
	if _stun_timer > 0.0:
		return Color(1.5, 1.4, 0.55, 1.0)
	return Color.WHITE


func _on_strike(p: Node2D) -> void:
	if p != null and is_instance_valid(p):
		_facing = 1.0 if p.global_position.x >= global_position.x else -1.0
	if is_on_floor():
		velocity.x = _facing * 300.0


func _update_ai(delta: float) -> void:
	super(delta)
	if state != St.STRIKE:
		return
	var p := _get_player()
	if not _did_hit and p != null and global_position.distance_to(p.global_position) < 26.0 and p.has_method("take_damage"):
		_did_hit = true
		p.take_damage(attack_damage, Vector2(_facing * 120.0, -60.0), self)
		if p.has_method("grant_invuln"):
			p.grant_invuln(0.6)
		if p.has_method("grant_invuln"):
			p.call("grant_invuln", 0.6)
	# Đụng tường, mép bệ hoặc biên map -> dừng lại choáng 0.6s (ăn 100% sát thương).
	if is_on_wall() or global_position.x <= 10.0 or global_position.x >= 2150.0 or (is_on_floor() and absf(velocity.x) > 20.0 and not _is_dir_safe(signf(velocity.x))):
		velocity.x = 0.0
		_stun_timer = 0.6
		state = St.HURT
		_play("recover")
		GameState.spawn_projectile_sparks(get_parent(), global_position + Vector2(_facing * 10.0, -12.0), Vector2(-_facing, -0.5), Color(1.0, 0.92, 0.62, 1.0), 6)


func take_damage(amount: int, knockback: Vector2) -> void:
	# Giáp mặt trước: đòn từ phía trước bị giảm 50% + nảy tia lửa kim loại
	var frontal: bool = _stun_timer <= 0.0 and knockback.x != 0.0 and signf(knockback.x) == -signf(_facing)
	var final_amount: int = amount
	if frontal:
		final_amount = maxi(1, int(round(float(amount) * (1.0 - get_armor_reduction()))))
		var parent := get_parent()
		if parent != null and is_instance_valid(parent):
			GameState.spawn_projectile_sparks(parent, global_position + Vector2(_facing * 10.0, -12.0), Vector2(-_facing, -0.4), Color(1.0, 0.92, 0.62, 1.0), 8)
		var sfx := get_node_or_null("/root/SfxManager")
		if sfx != null and sfx.has_method("play_sfx"):
			sfx.call("play_sfx", "block_clang")
	super(final_amount, knockback)
