extends "res://scripts/enemies/ch3_enemy_base.gd"

# Nấm Độc: đi chậm lù đù trên sàn (giữ mép bằng RayCast2D).
# Tầm trung: gồng phồng tán 0.45s rồi phun mây bào tử trước mặt. Tầm gần: húc đầu đẩy lùi.
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_mushroom_8f.png"

@export var spore_radius: float = 42.0

var _swelled: bool = false


func _update_ai(delta: float) -> void:
	# Phình thân 0.45s trước khi phun bào tử (telegraph rõ bằng hình khối).
	if state == St.WINDUP and not _swelled:
		_swelled = true
		_swell_body()
	elif state != St.WINDUP:
		_swelled = false
	super(delta)


func _swell_body() -> void:
	if _anim == null:
		return
	var tw := _anim.create_tween()
	tw.tween_property(_anim, "scale", Vector2(_base_scale.x * 1.22, _base_scale.y * 1.12), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_anim, "scale", _base_scale, 0.12)


func _configure() -> void:
	sheet_path = SHEET_PATH
	config = Config.new(48, 10, 12.0)
	detect_range = 180.0
	exp_reward = 16
	_base_scale = Vector2(0.84, 0.84)
	_anim_offset = Vector2(0.0, -20.0)
	_col_size = Vector2(22.0, 26.0)
	_col_offset = Vector2(0.0, -13.0)
	_patrol_speed = 16.0
	_chase_speed = 12.0
	_attack_range = 46.0
	_telegraph = 0.45
	_strike_time = 0.36
	_attack_cd = 2.6


func _idle_modulate() -> Color:
	return Color(0.85, 1.35, 1.55, 1.0) if state == St.WINDUP else Color.WHITE


func _on_strike(p: Node2D) -> void:
	var front := global_position + Vector2(_facing * 22.0, -8.0)
	var parent := get_parent()
	if parent != null and is_instance_valid(parent):
		GameState.spawn_floor_range_ring(parent, Vector2(front.x, 204.0), spore_radius, 16.0, Color(0.30, 0.92, 1.0, 0.72), 0.42)
		var sc := get_tree().current_scene
		if sc != null and is_instance_valid(sc) and sc.has_method("spawn_poison_puff"):
			# Chùm bào tử hình quạt thay vì 1 đốm.
			sc.call("spawn_poison_puff", front)
			sc.call("spawn_poison_puff", front + Vector2(_facing * 12.0, -9.0))
			sc.call("spawn_poison_puff", front + Vector2(-_facing * 8.0, -14.0))
	if p == null or not is_instance_valid(p) or not p.has_method("take_damage"):
		return
	if not _line_clear_to(p.global_position):
		return
	var d: float = p.global_position.distance_to(front)
	if d < 26.0:
		# Tầm gần: húc đầu đẩy lùi
		p.take_damage(attack_damage, Vector2(_facing * 120.0, -60.0), self)
		if p.has_method("grant_invuln"):
			p.grant_invuln(0.6)
		if p.has_method("grant_invuln"):
			p.call("grant_invuln", 0.6)
	elif d <= spore_radius:
		# Tầm trung: mây bào tử
		p.take_damage(attack_damage, Vector2(_facing * 90.0, -86.0), self)
		if p.has_method("grant_invuln"):
			p.grant_invuln(0.6)
		if p.has_method("grant_invuln"):
			p.call("grant_invuln", 0.6)
