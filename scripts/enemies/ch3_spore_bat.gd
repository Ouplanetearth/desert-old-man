extends "res://scripts/enemies/ch3_enemy_base.gd"

# Dơi Bào Tử: chỉ bay trong dải y = 60..145, không bao giờ rơi chạm sàn (208).
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_spore_bat_8f.png"
const MIN_Y: float = 60.0
const MAX_Y: float = 145.0

var _home: Vector2 = Vector2.ZERO
var _dive_target: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _strike_anim: float = 0.0


func _configure() -> void:
	sheet_path = SHEET_PATH
	is_flying = true
	config = Config.new(36, 9, 172.0, 0.0, 0.0)
	detect_range = 180.0
	exp_reward = 12
	_base_scale = Vector2(0.76, 0.76)
	_anim_offset = Vector2.ZERO
	_col_radius = 12.0
	_col_offset = Vector2.ZERO


func _ready() -> void:
	super()
	# Luôn lấy độ cao bay "cao" làm tổ để sau mỗi cú bổ nhào vút lên giữ khoảng cách
	_home = Vector2(global_position.x, clampf(global_position.y, MIN_Y, 100.0))
	global_position.y = clampf(global_position.y, MIN_Y, MAX_Y)


func _idle_modulate() -> Color:
	if state == St.WINDUP:
		return Color(1.0, 1.35, 1.55, 1.0)
	if state == St.STRIKE:
		return Color(1.25, 1.5, 1.65, 1.0)
	return Color.WHITE


func _update_ai(delta: float) -> void:
	_time += delta
	_strike_anim = maxf(0.0, _strike_anim - delta)
	var p := _get_player()
	var diff := Vector2(9999.0, 9999.0)
	if p != null and is_instance_valid(p):
		diff = p.global_position - global_position

	match state:
		St.PATROL, St.CHASE:
			_play("move")
			global_position.x = _home.x + sin(_time * 1.4) * 26.0
			global_position.y = _home.y + sin(_time * 3.1) * 8.0
			if p != null:
				_facing = 1.0 if diff.x >= 0.0 else -1.0
			if p != null and absf(diff.x) < detect_range and diff.y > 8.0 and diff.y < 120.0 and _cd <= 0.0:
				state = St.WINDUP
				_timer = 0.30
		St.WINDUP:
			_timer -= delta
			if p != null:
				_facing = 1.0 if diff.x >= 0.0 else -1.0
			_play("warn" if _timer > 0.14 else "windup")
			# Rung cánh báo trước
			global_position.x += sin(_time * 90.0) * 0.6
			if _timer <= 0.0:
				state = St.STRIKE
				_timer = 0.70
				_strike_anim = 0.20
				# Bổ CHÉO: vượt qua người chơi một chút theo trục ngang rồi mới rút lên.
				_dive_target = global_position + diff + Vector2(signf(diff.x) * 24.0, 0.0)
				_dive_target.y = clampf(_dive_target.y - 12.0, MIN_Y, MAX_Y)
				_play("strike")
		St.STRIKE:
			_timer -= delta
			_play("strike" if _strike_anim > 0.0 else "recover")
			var dir: Vector2 = _dive_target - global_position
			if dir.length() > 6.0:
				global_position += dir.normalized() * config.speed * delta
				_facing = 1.0 if dir.x >= 0.0 else -1.0
			if not _did_hit and p != null and global_position.distance_to(p.global_position + Vector2(0, -12)) <= 26.0 and _line_clear_to(p.global_position):
				_did_hit = true
				if p.has_method("take_damage"):
					p.take_damage(attack_damage, Vector2(signf(diff.x) * 90.0, -70.0), self)
					if p.has_method("grant_invuln"):
						p.grant_invuln(0.6)
					if p.has_method("grant_invuln"):
						p.call("grant_invuln", 0.6)
				state = St.SPECIAL
			elif _timer <= 0.0 or dir.length() <= 8.0:
				state = St.SPECIAL
		St.SPECIAL:
			# RÚT LÊN: ưu tiên trục dọc để thoát tầm kiếm rồi mới về tổ.
			var back: Vector2 = (_home - global_position)
			back.y -= 18.0
			_play("strike" if _strike_anim > 0.0 else ("recover" if back.length() > 30.0 else "move"))
			if back.length() > 6.0:
				var dir_up := back.normalized()
				dir_up.y = minf(dir_up.y, -0.55)
				global_position += dir_up.normalized() * 150.0 * delta
				_facing = 1.0 if back.x >= 0.0 else -1.0
			else:
				state = St.CHASE
				_cd = 1.8
		_:
			_play("move")

	global_position.y = clampf(global_position.y, MIN_Y, MAX_Y)
	global_position.x = clampf(global_position.x, 12.0, 2148.0)
