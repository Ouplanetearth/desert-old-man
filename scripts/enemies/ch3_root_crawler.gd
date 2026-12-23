extends "res://scripts/enemies/ch3_enemy_base.gd"

# Quái Rễ Cây: bám sàn bằng RayCast2D, vung móng liềm tầm rộng (telegraph 0.35s).
# Khi Ông Lão đứng xa tầm chém: triệu hồi gai rễ trồi lên dưới chân (báo trước 0.45s).
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_root_crawler_8f.png"

var _spike_cd: float = 1.8


func _configure() -> void:
	sheet_path = SHEET_PATH
	config = Config.new(52, 10, 62.0)
	detect_range = 180.0
	exp_reward = 16
	_base_scale = Vector2(0.84, 0.84)
	_anim_offset = Vector2(0.0, -16.0)
	_col_size = Vector2(26.0, 18.0)
	_col_offset = Vector2(0.0, -9.0)
	_patrol_speed = 46.0
	_chase_speed = 62.0
	_attack_range = 40.0
	_telegraph = 0.35
	_strike_time = 0.34
	_attack_cd = 1.25
	knockback_mul = 0.72


func _idle_modulate() -> Color:
	return Color(0.95, 1.35, 1.15, 1.0) if state == St.WINDUP else Color.WHITE


func _on_strike(p: Node2D) -> void:
	super(p)
	if p != null and is_instance_valid(p) and absf(p.global_position.x - global_position.x) < _attack_range + 6.0 and absf(p.global_position.y - global_position.y) < 30.0:
		var sc := get_tree().current_scene
		if sc != null and sc.has_method("apply_player_slow"):
			sc.call("apply_player_slow", 1.0)


func _update_ai(delta: float) -> void:
	super(delta)
	_spike_cd = maxf(0.0, _spike_cd - delta)
	var p := _get_player()
	if p == null or _spike_cd > 0.0 or not is_on_floor():
		return
	var dx: float = absf(p.global_position.x - global_position.x)
	# Chỉ trừng phạt tầm xa HỢP LÝ (không đánh xuyên màn từ quái ngoài màn hình) + có LOS.
	if dx > 90.0 and dx <= detect_range and absf(p.global_position.y - global_position.y) <= 96.0 and _line_clear_to(p.global_position):
		_spike_cd = 3.2
		_summon_root_spike(p)


func _summon_root_spike(p: Node2D) -> void:
	if p == null or not is_instance_valid(p):
		return
	var parent := get_parent()
	if parent == null or not is_instance_valid(parent):
		return
	var sx: float = clampf(p.global_position.x, 8.0, 2512.0)
	# Dấu báo trước trên mặt đất 0.45s
	var warn := Line2D.new()
	warn.width = 3.0
	warn.default_color = Color(1.0, 0.62, 0.22, 0.98)
	warn.points = PackedVector2Array([Vector2(sx - 11.0, 206.0), Vector2(sx + 11.0, 206.0)])
	warn.z_index = 17
	parent.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "default_color:a", 0.25, 0.45)
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		if is_instance_valid(warn):
			warn.queue_free()
		return
	if is_instance_valid(warn):
		warn.queue_free()
	# Gai rễ trồi lên
	var spike := Line2D.new()
	spike.width = 3.0
	spike.default_color = Color(0.62, 0.34, 0.16, 1.0)
	spike.points = PackedVector2Array([Vector2(sx - 8.0, 208.0), Vector2(sx, 182.0), Vector2(sx + 8.0, 208.0)])
	spike.z_index = 18
	parent.add_child(spike)
	var tw2 := spike.create_tween()
	tw2.tween_property(spike, "default_color:a", 0.0, 0.30)
	tw2.tween_callback(spike.queue_free)
	var pl := _get_player()
	if pl != null and pl.has_method("take_damage") and absf(pl.global_position.x - sx) < 20.0 and pl.global_position.y > 160.0:
		pl.take_damage(attack_damage, Vector2(signf(pl.global_position.x - global_position.x) * 60.0, -150.0), self)
