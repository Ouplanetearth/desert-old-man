extends "res://scripts/enemies/ch3_enemy_base.gd"

# Xạ Thủ Dây Leo: tuần tra bệ rộng, giữ khoảng cách 90..165px, bắn tên đúng frame 6.
# Có AI NHẢY BẬC như cung thủ Chương 2: bị áp sát < 85px hoặc đứng lâu -> nhảy sang bệ khác.
# Trúng đòn: ngắt đòn bắn + knockback + choáng (kế thừa lớp cha).
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_vine_archer_8f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")

const KEEP_MIN: float = 85.0
const KEEP_MAX: float = 165.0
const PATROL_RANGE: float = 34.0
const ROAM_RANGE: float = 58.0
const DRAW_WARN: float = 0.18
const DRAW_STRIKE_AT: float = 0.42
const SHOOT_STRIKE_TIME: float = 0.12
const STAND_LIMIT: float = 2.8
# Trần đạn đồng thời: tái dùng pool, tắt hitbox ngay khi trúng/hết tầm (0 node ma).
const MAX_ARROW_POOL: int = 12

const AI_PATROL: int = 0
const AI_RETREAT: int = 1
const AI_REPOSITION: int = 2
const AI_DRAW: int = 3
const AI_SHOOT: int = 4
const AI_JUMP: int = 5

const JUMP_RUN: int = 0
const JUMP_CROUCH: int = 1
const JUMP_AIR: int = 2

@export var arrow_damage: int = 8

var _move_dir: float = -1.0
var _draw_elapsed: float = 0.0
var _fired: bool = false
var _ai: int = AI_PATROL
var _ai_timer: float = 0.0
var _bow_glow: Sprite2D = null

var _stand_timer: float = 0.0
var _jump_cd: float = 0.0
var _jump_sub: int = JUMP_RUN
var _jump_target: Vector2 = Vector2.ZERO
var _jump_timer: float = 0.0
var _drop_mask_timer: float = 0.0

static var _arrow_pool: Array = []


class ArrowShot extends Area2D:
	var dir_x: float = -1.0
	var damage: int = 8
	var speed: float = 195.0
	var life: float = 1.6
	var shooter: Node = null
	var active: bool = false
	var _col: CollisionShape2D = null

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		z_index = 22
		_col = CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 4.0)
		_col.shape = sh
		add_child(_col)
		var line := Line2D.new()
		line.width = 2.0
		line.default_color = Color(0.32, 0.94, 1.0, 1.0)
		line.points = PackedVector2Array([Vector2(-8, 0), Vector2(8, 0)])
		add_child(line)
		visible = false
		monitoring = false
		monitorable = false
		set_physics_process(false)

	func launch(pos: Vector2, dx: float, dmg: int, src: Node) -> void:
		global_position = pos
		dir_x = dx
		damage = dmg
		life = 1.6
		shooter = src
		active = true
		visible = true
		collision_layer = 0
		collision_mask = 2
		if _col != null:
			_col.set_deferred("disabled", false)
		set_deferred("monitoring", true)
		set_deferred("monitorable", true)
		set_physics_process(true)

	func deactivate() -> void:
		# Tắt hitbox NGAY (deferred - an toàn trong physics callback) rồi mới ẩn.
		active = false
		visible = false
		collision_mask = 0
		global_position = Vector2(-100000.0, -100000.0)
		if _col != null:
			_col.set_deferred("disabled", true)
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		set_physics_process(false)

	func _off_screen() -> bool:
		var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
		if cam == null:
			return false
		var vp: Vector2 = get_viewport_rect().size / cam.zoom
		var view := Rect2(cam.get_screen_center_position() - vp * 0.5, vp)
		return not view.grow(64.0).has_point(global_position)

	func _physics_process(delta: float) -> void:
		if not active:
			return
		life -= delta
		global_position.x += dir_x * speed * delta
		if GameState.cutscene_active or GameState.enemy_grace_active or life <= 0.0 or _off_screen():
			deactivate()
			return
		for b in get_overlapping_bodies():
			if b == null or not is_instance_valid(b):
				continue
			if b.is_in_group("player"):
				if b.get("_parry_timer") != null and float(b.get("_parry_timer")) > 0.0:
					if b.has_method("trigger_parry_success"):
						b.trigger_parry_success(null)
					deactivate()
					return
				if b.has_method("take_damage"):
					b.take_damage(damage, Vector2(dir_x * 76.0, -48.0), shooter, "ch3_vine_archer")
					# Bảo đảm i-frame tối thiểu 0.6s sau khi trúng tên (không bị rút máu sốc).
					if b.has_method("grant_invuln"):
						b.grant_invuln(0.6)
				deactivate()
				return
			if b is StaticBody2D and not b.is_in_group("one_way_platform"):
				deactivate()
				return


func _configure() -> void:
	sheet_path = SHEET_PATH
	config = Config.new(42, 10, 46.0)
	detect_range = 180.0
	exp_reward = 14
	_base_scale = Vector2(0.88, 0.88)
	_anim_offset = Vector2(0.0, -21.0)
	_col_size = Vector2(18.0, 32.0)
	_col_offset = Vector2(0.0, -16.0)
	_patrol_speed = 26.0
	_chase_speed = 46.0
	_attack_range = KEEP_MAX
	_telegraph = 0.42
	_strike_time = 0.30
	_attack_cd = 1.65
	knockback_mul = 0.75


func _ready() -> void:
	super()
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_bow_glow = Sprite2D.new()
	_bow_glow.texture = TEX_GLOW
	_bow_glow.material = add_m
	_bow_glow.position = Vector2(-14.0, -18.0)
	_bow_glow.scale = Vector2(0.55, 0.55)
	_bow_glow.modulate = Color(0.30, 0.92, 1.0, 0.0)
	add_child(_bow_glow)


func _idle_modulate() -> Color:
	if _ai == AI_DRAW and _draw_elapsed >= DRAW_WARN:
		return Color(0.85, 1.3, 1.5, 1.0)
	return Color.WHITE


func _can_step(dir: float) -> bool:
	if dir == 0.0:
		return false
	var nx: float = global_position.x + dir * 8.0
	if nx < _spawn_x - ROAM_RANGE or nx > _spawn_x + ROAM_RANGE:
		return false
	return _is_dir_safe(dir)


func _patrol_step() -> void:
	if global_position.x > _spawn_x + PATROL_RANGE:
		_move_dir = -1.0
	elif global_position.x < _spawn_x - PATROL_RANGE:
		_move_dir = 1.0
	if not _can_step(_move_dir):
		_move_dir = -_move_dir
	if _can_step(_move_dir):
		velocity.x = _move_dir * _patrol_speed
		_facing = _move_dir
	else:
		velocity.x = move_toward(velocity.x, 0.0, 300.0 * 0.016)
	_play("move")


func _start_draw() -> void:
	_ai = AI_DRAW
	_draw_elapsed = 0.0
	_fired = false
	_stand_timer = 0.0
	velocity.x = 0.0
	_play("warn")


func _fire_arrow() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var arrow: ArrowShot = _acquire_arrow(p)
	arrow.launch(global_position + Vector2(_facing * 14.0, -18.0), _facing, arrow_damage, self)
	GameState.spawn_muzzle_flash(p, global_position + Vector2(_facing * 16.0, -18.0), Color(0.40, 0.94, 1.0, 0.95), 0.55)


func _acquire_arrow(parent: Node) -> ArrowShot:
	for i in range(_arrow_pool.size() - 1, -1, -1):
		var a := _arrow_pool[i] as ArrowShot
		if a == null or not is_instance_valid(a) or not a.is_inside_tree():
			_arrow_pool.remove_at(i)
			continue
		if not a.active and a.get_parent() == parent:
			return a
	var fresh := ArrowShot.new()
	parent.add_child(fresh)
	_arrow_pool.append(fresh)
	while _arrow_pool.size() > MAX_ARROW_POOL:
		var old := _arrow_pool[0] as ArrowShot
		_arrow_pool.remove_at(0)
		if old != null and is_instance_valid(old) and not old.active:
			old.queue_free()
	return fresh


# ---------- Nhảy bậc (quy tắc cung thủ Chương 3–20) ----------

func _pick_jump_target() -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -9999.0
	var px: float = global_position.x
	var pl := _get_player()
	if pl != null and is_instance_valid(pl):
		px = pl.global_position.x
	for node in get_tree().get_nodes_in_group("one_way_platform"):
		if not (node is Node2D):
			continue
		var n2: Node2D = node as Node2D
		var top_y: float = float(n2.get_meta("top_y", n2.global_position.y))
		var lx: float = float(n2.get_meta("left_x", n2.global_position.x)) + 14.0
		var rx: float = float(n2.get_meta("right_x", n2.global_position.x)) - 14.0
		if rx <= lx:
			continue
		var tx: float = clampf((lx + rx) * 0.5, lx, rx)
		# Ước lượng tầm bay thật của cú nhảy parabol tới bệ này rồi kéo điểm đáp vào tầm với
		var apex: float = minf(global_position.y, top_y) - 30.0
		var rise: float = maxf(18.0, global_position.y - apex)
		var fall: float = maxf(10.0, top_y - apex)
		var vy: float = -sqrt(2.0 * GRAVITY * rise)
		var air_t: float = (-vy / GRAVITY) + sqrt(2.0 * fall / GRAVITY)
		var reach: float = 240.0 * air_t * 0.9
		if absf(tx - global_position.x) > reach:
			tx = clampf(global_position.x + signf(tx - global_position.x) * reach * 0.9, lx, rx)
		if absf(tx - global_position.x) < 36.0 or absf(tx - global_position.x) > reach * 0.95:
			continue
		if tx < _spawn_x - 260.0 or tx > _spawn_x + 260.0:
			continue
		var dy_self: float = global_position.y - top_y
		if dy_self > 62.0 or dy_self < -80.0:
			continue
		var dist_player: float = absf(tx - px)
		if dist_player < 70.0:
			continue
		# Ưu tiên bệ cao + gần tầm bắn đẹp 140px
		var score: float = (208.0 - top_y) * 0.55 - absf(dist_player - 140.0) * 0.9 + randf_range(0.0, 12.0)
		if score > best_score:
			best_score = score
			best = {"x": tx, "y": top_y}
	return best


func _try_start_jump() -> bool:
	var target: Dictionary = _pick_jump_target()
	if target.is_empty():
		return false
	_jump_target = Vector2(float(target["x"]), float(target["y"]))
	_jump_timer = 0.0
	_jump_sub = JUMP_RUN
	_ai = AI_JUMP
	_ai_timer = 0.24
	_jump_cd = 4.0
	_stand_timer = 0.0
	_facing = 1.0 if _jump_target.x >= global_position.x else -1.0
	_play("move")
	return true


func _process_jump(delta: float) -> void:
	match _jump_sub:
		JUMP_RUN:
			_ai_timer -= delta
			var dir: float = signf(_jump_target.x - global_position.x)
			if dir == 0.0:
				dir = _facing
			_facing = dir
			velocity.x = dir * 46.0
			_play("move")
			if _ai_timer <= 0.0 or not _is_dir_safe(dir):
				velocity.x = 0.0
				_jump_sub = JUMP_CROUCH
				_ai_timer = 0.16
				_play("windup")
		JUMP_CROUCH:
			velocity.x = 0.0
			_ai_timer -= delta
			_play("windup")
			if _ai_timer <= 0.0:
				_launch_jump()
		JUMP_AIR:
			_jump_timer += delta
			_play("strike" if velocity.y < 0.0 else "recover")
			if _jump_timer > 0.15 and velocity.y > 0.0:
				var dx_rem: float = _jump_target.x - global_position.x
				velocity.x = move_toward(velocity.x, clampf(dx_rem * 3.0, -140.0, 140.0), 220.0 * delta)
			if (_jump_timer > 0.12 and is_on_floor()) or _jump_timer > 1.5:
				set_collision_mask_value(1, true)
				_drop_mask_timer = 0.0
				velocity.x = 0.0
				_ai = AI_PATROL
				_jump_sub = JUMP_RUN
				_cd = minf(_cd, 0.25)
				var pl := _get_player()
				if pl != null and is_instance_valid(pl):
					_facing = 1.0 if pl.global_position.x >= global_position.x else -1.0
				# Tiếp đất: gồng sáng 0.4s rồi bắn ngay
				_start_draw()
				GameState.spawn_dust(get_parent(), global_position, _facing < 0.0)


func _launch_jump() -> void:
	var apex_y: float = minf(global_position.y, _jump_target.y) - 30.0
	var rise: float = maxf(18.0, global_position.y - apex_y)
	var fall_h: float = maxf(10.0, _jump_target.y - apex_y)
	var vy: float = -sqrt(2.0 * GRAVITY * rise)
	var t_up: float = -vy / GRAVITY
	var t_dn: float = sqrt(2.0 * fall_h / GRAVITY)
	var vx: float = clampf((_jump_target.x - global_position.x) / maxf(0.26, t_up + t_dn), -240.0, 240.0)
	velocity = Vector2(vx, vy)
	_facing = 1.0 if vx >= 0.0 else -1.0
	if _jump_target.y > global_position.y + 10.0:
		# Rơi xuống bệ thấp hơn: tạm xuyên qua bệ one-way hiện tại
		set_collision_mask_value(1, false)
		_drop_mask_timer = 0.20
	_jump_sub = JUMP_AIR
	_jump_timer = 0.0
	GameState.spawn_dust(get_parent(), global_position, _facing < 0.0)
	_play("strike")


# ---------- Vòng AI chính ----------

func _update_ai(delta: float) -> void:
	_jump_cd = maxf(0.0, _jump_cd - delta)
	if _drop_mask_timer > 0.0:
		_drop_mask_timer -= delta
		if _drop_mask_timer <= 0.0:
			set_collision_mask_value(1, true)
	var p := _get_player()
	var has_player: bool = p != null and is_instance_valid(p)
	var dx: float = (p.global_position.x - global_position.x) if has_player else 9999.0
	var dy: float = (p.global_position.y - global_position.y) if has_player else 9999.0
	var sees: bool = has_player and absf(dx) <= detect_range and absf(dy) <= 96.0
	if has_player and (sees or _ai == AI_DRAW or _ai == AI_SHOOT):
		_facing = 1.0 if dx >= 0.0 else -1.0
	if _bow_glow != null and is_instance_valid(_bow_glow):
		_bow_glow.position = Vector2(_facing * 14.0, -18.0)

	if _ai == AI_JUMP:
		_process_jump(delta)
		return

	if is_on_floor() and _ai != AI_DRAW and _ai != AI_SHOOT:
		_stand_timer += delta
	else:
		_stand_timer = 0.0

	# Bị áp sát HOẶC đứng cùng bệ quá lâu -> nhảy sang bệ khác
	if sees and _jump_cd <= 0.0 and (absf(dx) < KEEP_MIN or _stand_timer > STAND_LIMIT):
		if _try_start_jump():
			return

	match _ai:
		AI_PATROL:
			if _bow_glow != null:
				_bow_glow.modulate.a = 0.0
			if sees and absf(dx) < KEEP_MIN:
				var away: float = -signf(dx) if dx != 0.0 else -_facing
				if _can_step(away):
					_move_dir = away
					_ai = AI_RETREAT
					_ai_timer = 0.55
					_play("move")
				elif _cd <= 0.0:
					_start_draw()
				else:
					_patrol_step()
			elif sees and _cd <= 0.0 and absf(dx) <= KEEP_MAX + 10.0:
				_start_draw()
			elif sees:
				_enter_reposition(dx)
			else:
				_patrol_step()
		AI_RETREAT:
			if _bow_glow != null:
				_bow_glow.modulate.a = 0.0
			_play("move")
			_ai_timer -= delta
			if not sees or absf(dx) >= KEEP_MIN + 6.0 or _ai_timer <= 0.0:
				_ai = AI_PATROL
				velocity.x = 0.0
			elif _can_step(_move_dir):
				velocity.x = _move_dir * 60.0
			else:
				velocity.x = 0.0
		AI_REPOSITION:
			if _bow_glow != null:
				_bow_glow.modulate.a = 0.0
			_play("move")
			_ai_timer -= delta
			if _ai_timer <= 0.0 or not _can_step(_move_dir):
				velocity.x = 0.0
				_ai = AI_PATROL
			else:
				velocity.x = _move_dir * 46.0
		AI_DRAW:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_draw_elapsed += delta
			if _draw_elapsed < DRAW_WARN:
				_play("warn")
				if _bow_glow != null:
					_bow_glow.modulate.a = 0.18
			elif _draw_elapsed < DRAW_STRIKE_AT:
				_play("windup")
				if _bow_glow != null:
					_bow_glow.modulate.a = lerpf(0.35, 0.92, clampf((_draw_elapsed - DRAW_WARN) / (DRAW_STRIKE_AT - DRAW_WARN), 0.0, 1.0))
			else:
				# Vào frame 6 (tung đòn) -> tên bay ra đúng lúc này
				_play("strike")
				if _bow_glow != null:
					_bow_glow.modulate.a = 0.0
				if not _fired:
					_fired = true
					_fire_arrow()
				_cd = 1.65
				_ai = AI_SHOOT
				_ai_timer = 0.30
		AI_SHOOT:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if _bow_glow != null:
				_bow_glow.modulate.a = 0.0
			_ai_timer -= delta
			if _ai_timer > 0.30 - SHOOT_STRIKE_TIME:
				_play("strike")
			else:
				_play("recover")
			if _ai_timer <= 0.0:
				_enter_reposition(dx if has_player else 0.0)


func _enter_reposition(dx: float) -> void:
	var p := _get_player()
	if p == null:
		_ai = AI_PATROL
		return
	var away: float = -signf(dx) if dx != 0.0 else -_facing
	if away == 0.0:
		away = 1.0
	var want: float = away
	if absf(dx) >= 110.0 and absf(_spawn_x - global_position.x) > 12.0:
		want = signf(_spawn_x - global_position.x)
	if not _can_step(want):
		want = -want
	if _can_step(want):
		_move_dir = want
		_ai = AI_REPOSITION
		_ai_timer = 0.30
	else:
		_ai = AI_PATROL
		velocity.x = 0.0


func take_damage(amount: int, knockback: Vector2) -> void:
	super(amount, knockback)
	_fired = true
	_draw_elapsed = 0.0
	_ai = AI_PATROL
	_jump_sub = JUMP_RUN
	# Đang nhảy xuống mà trúng đòn: bật lại va chạm sàn ngay để không rơi xuyên
	set_collision_mask_value(1, true)
	_drop_mask_timer = 0.0
	if _bow_glow != null:
		_bow_glow.modulate.a = 0.0


func _exit_tree() -> void:
	super()
	# Pool tên được nhả bởi clear_arrow_pool() do stage gọi khi rời màn.


static func clear_arrow_pool() -> void:
	for a in _arrow_pool:
		if a != null and is_instance_valid(a) and not a.active:
			a.queue_free()
	_arrow_pool.clear()
