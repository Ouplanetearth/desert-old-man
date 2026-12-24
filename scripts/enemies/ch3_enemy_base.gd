extends CharacterBody2D

# Lớp cha dùng chung cho 6 quái Chương 3.
# - Nạp sheet 4x2 (192x96 -> 48x48/frame) CÓ CACHE tĩnh: mỗi PNG chỉ load 1 lần.
# - Sheet gốc quay trái, mọi lớp con thống nhất flip_h = _facing > 0.0.
# - Thanh máu, nhận đòn (knockback + choáng), chết có EXP + hook loot.
# - AI mặt đất: trọng lực thật, RayCast2D dò mép vực, tuần tra/truy đuổi/telegraph/đánh.

const GRAVITY: float = 740.0
const MAX_FALL: float = 340.0
const FRAME_SIZE: int = 48
# Dòng chân (max_y) của sheet 48x48; dùng để căn sprite chân khít y node (ground_y).
const ANIM_FOOT_ROW: int = 45
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const HEALTH_DROP_SCENE: PackedScene = preload("res://scenes/world/HealthDrop.tscn")

enum St { PATROL, CHASE, WINDUP, STRIKE, HURT, DEAD, SPECIAL }

# Cache dùng chung: path -> Texture2D (chỉ load đĩa 1 lần cho mỗi loại quái)
static var _sheet_cache: Dictionary = {}

# Chỉ số gốc BẤT BIẾN, tách hẳn khỏi biến runtime (hp/velocity/timer...).
# Quy ước: chỉ gán trong _init(), KHÔNG BAO GIỜ sửa sau khi tạo.
# Lớp con tạo trong _configure(); base áp vào các biến runtime 1 lần ở _ready().
class Config:
	var max_hp: int
	var damage: int
	var speed: float
	var armor: float
	var jump_v: float

	func _init(p_hp: int, p_dmg: int, p_speed: float, p_armor: float = 0.0, p_jump_v: float = -268.0) -> void:
		max_hp = p_hp
		damage = p_dmg
		speed = p_speed
		armor = p_armor
		jump_v = p_jump_v

var config: Config = null

var max_hp: int = 40
var attack_damage: int = 8
var detect_range: float = 180.0

var hp: int = 40
var is_dead: bool = false
var state: int = St.PATROL
var sheet_name: String = ""
var sheet_path: String = ""
var is_flying: bool = false
var exp_reward: int = 12
var knockback_mul: float = 0.6

var _facing: float = -1.0
var _spawn_x: float = 0.0
var _timer: float = 0.0
var _stun_timer: float = 0.0
var _flash_timer: float = 0.0
var _cd: float = 0.5
var _did_hit: bool = false
var _player: Node2D = null

var _jump_cd: float = 0.0
var _sep_cd: float = 0.0
var _base_scale: Vector2 = Vector2(1.0, 1.0)
var _anim_offset: Vector2 = Vector2(0.0, -16.0)
var _col_size: Vector2 = Vector2(24.0, 16.0)
var _col_offset: Vector2 = Vector2(0.0, -8.0)
var _col_radius: float = 0.0
var _patrol_range: float = 52.0
var _patrol_speed: float = 30.0
var _chase_speed: float = 52.0
var _jump_v: float = -268.0
var _attack_range: float = 30.0
var _telegraph: float = 0.36
var _strike_time: float = 0.24
var _attack_cd: float = 1.2

var _anim: AnimatedSprite2D = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _squash_tween: Tween = null
var _ray_l: RayCast2D = null
var _ray_r: RayCast2D = null


# ---------- Hook cho lớp con ----------

func _configure() -> void:
	pass


func _apply_config() -> void:
	# Áp Config bất biến -> biến runtime đúng 1 lần khi spawn.
	if config == null:
		config = Config.new(max_hp, attack_damage, _chase_speed)
	max_hp = config.max_hp
	attack_damage = config.damage
	_chase_speed = config.speed
	_jump_v = config.jump_v


func get_armor_reduction() -> float:
	return clampf(config.armor, 0.0, 0.9) if config != null else 0.0


func _line_clear_to(target_pos: Vector2) -> bool:
	# Chặn đòn xuyên sàn/bệ đá: tia từ thân quái tới người chơi phải không chạm world (layer 1).
	if not is_inside_tree():
		return true
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -8.0), target_pos + Vector2(0.0, -12.0), 1)
	return space.intersect_ray(q).is_empty()


func _on_strike(_p: Node2D) -> void:
	if _p != null and _p.has_method("take_damage") and global_position.distance_to(_p.global_position) <= _attack_range + 8.0 and _line_clear_to(_p.global_position):
		_p.take_damage(attack_damage, Vector2(_facing * 92.0, -68.0), self)
		# i-frame người chơi tối thiểu 0.6s sau mỗi đòn quái.
		if _p.has_method("grant_invuln"):
			_p.call("grant_invuln", 0.6)


func _on_died() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var coin := MOLI_SCENE.instantiate() as Node2D
	p.add_child(coin)
	coin.global_position = global_position + Vector2(0.0, -8.0)
	if coin.has_method("launch"):
		coin.launch(Vector2(randf_range(-40.0, 40.0), -110.0))
	_spawn_health_drop()


func _spawn_health_drop() -> void:
	# Ch.1-2: 25%, Ch.3+: 15%
	var chance := 0.25
	var sp := ""
	if get_tree() != null and get_tree().current_scene != null:
		sp = str(get_tree().current_scene.scene_file_path).to_lower()
	if "chapter3" in sp or "void" in sp or "dream" in sp:
		chance = 0.15
	elif "testarena" in sp:
		chance = 0.25
	if randf() > chance:
		return
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var d = HEALTH_DROP_SCENE.instantiate()
	if d == null:
		return
	d.global_position = global_position + Vector2(0.0, -10.0)
	p.add_child(d)
	if d.has_method("launch"):
		d.launch(Vector2(randf_range(-40.0, 40.0), randf_range(-160.0, -110.0)))


func _idle_modulate() -> Color:
	return Color.WHITE


# ---------- Vòng đời ----------

func _ready() -> void:
	_configure()
	_apply_config()
	if is_flying:
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		z_index = 21
		collision_mask = 0
	else:
		motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
		floor_snap_length = 6.0
		floor_max_angle = 0.85
		z_index = 20
		collision_mask = 1
	add_to_group("enemy")
	collision_layer = 4
	hp = max_hp
	_spawn_x = global_position.x
	_build_nodes()
	_update_hp_bar()


func _exit_tree() -> void:
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = null


static func clear_sheet_shared_cache() -> void:
	# Stage gọi khi rời màn: nhả texture cache tĩnh (không giữ qua chương mới).
	_sheet_cache.clear()


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	if _col_radius > 0.0:
		var cs := CircleShape2D.new()
		cs.radius = _col_radius
		col.shape = cs
	else:
		var sh := RectangleShape2D.new()
		sh.size = _col_size
		col.shape = sh
	col.position = _col_offset
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Quái mặt đất: căn CHUNG 1 đường đáy chân (đáy cell 48x48 trùng gốc 0).
	# Quái bay: giữ _anim_offset để căn giữa thân.
	var anim_pos := _anim_offset
	if not is_flying:
		anim_pos.y = -float(ANIM_FOOT_ROW) * _base_scale.y
	_anim.position = anim_pos
	_anim.scale = _base_scale
	_anim.sprite_frames = _build_frames(sheet_path)
	add_child(_anim)
	_anim.play("move")

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.08, 0.06, 0.08, 0.85)
	_hp_bg.size = Vector2(20.0, 3.0)
	_hp_bg.position = Vector2(-10.0, anim_pos.y - float(FRAME_SIZE) * 0.5 * _base_scale.y - 6.0)
	_hp_bg.visible = false
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.32, 0.90, 0.56, 1.0)
	_hp_fill.size = Vector2(20.0, 3.0)
	_hp_bg.add_child(_hp_fill)

	if not is_flying:
		_ray_l = RayCast2D.new()
		_ray_l.position = Vector2(-_col_size.x * 0.5, -4.0)
		_ray_l.target_position = Vector2(0.0, 16.0)
		_ray_l.collision_mask = 1
		add_child(_ray_l)
		_ray_r = RayCast2D.new()
		_ray_r.position = Vector2(_col_size.x * 0.5, -4.0)
		_ray_r.target_position = Vector2(0.0, 16.0)
		_ray_r.collision_mask = 1
		add_child(_ray_r)


# ---------- Sheet 4x2 + cache ----------

static func load_sheet_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _sheet_cache.has(path):
		var cached: Texture2D = _sheet_cache[path]
		if cached != null and is_instance_valid(cached):
			return cached
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			tex = ImageTexture.create_from_image(im)
	_sheet_cache[path] = tex
	return tex


func _build_frames(path: String = "") -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var tex: Texture2D = load_sheet_tex(path if path != "" else sheet_path)
	var cells: Array[AtlasTexture] = []
	if tex != null:
		for i in range(8):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 4) * 48, (i / 4) * 48, 48, 48)
			cells.append(at)
	for nm in ["move", "warn", "windup", "strike", "recover", "hurt"]:
		sf.add_animation(nm)
		sf.set_animation_speed(nm, 9.0 if nm == "move" else 6.0)
		sf.set_animation_loop(nm, nm == "move")
	if cells.size() == 8:
		for i in range(4):
			sf.add_frame("move", cells[i])
		sf.add_frame("warn", cells[4])
		sf.add_frame("windup", cells[5])
		sf.add_frame("strike", cells[6])
		sf.add_frame("recover", cells[7])
		sf.add_frame("hurt", cells[4])
	return sf


func _play(nm: String) -> void:
	if _anim != null and _anim.animation != nm:
		_anim.play(nm)


func _update_hp_bar() -> void:
	if _hp_bg != null:
		_hp_bg.visible = (not is_dead) and hp < max_hp and hp > 0
	if _hp_fill != null:
		_hp_fill.size.x = 20.0 * clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func _squash_on_hit() -> void:
	if _anim == null:
		return
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_anim.scale = Vector2(_base_scale.x * 1.18, _base_scale.y * 0.82)
	_squash_tween = _anim.create_tween()
	_squash_tween.tween_property(_anim, "scale", _base_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------- Vật lý ----------

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(MAX_FALL, velocity.y + GRAVITY * delta)
	elif velocity.y > 0.0:
		# Giữ nguyên vận tốc nhảy (âm) ở đúng frame bật nhảy
		velocity.y = 0.0


func _physics_process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	_stun_timer = maxf(0.0, _stun_timer - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_sep_cd = maxf(0.0, _sep_cd - delta)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.8, 2.8, 2.8, 1.0)
	elif _anim.modulate != _idle_modulate():
		_anim.modulate = _idle_modulate()

	if is_dead:
		if not is_flying:
			_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, 380.0 * delta)
		if not is_flying:
			move_and_slide()
		_anim.modulate.a = maxf(0.0, _anim.modulate.a - delta * 2.4)
		return

	if GameState.cutscene_active or GameState.enemy_grace_active:
		velocity.x = 0.0
		_play("move")
		if not is_flying:
			_apply_gravity(delta)
			move_and_slide()
		_anim.flip_h = _facing > 0.0
		return

	if _stun_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
		_play("hurt")
	else:
		if state == St.HURT:
			state = St.CHASE
		_update_ai(delta)

	if not is_flying:
		_apply_gravity(delta)
		move_and_slide()
	_separate_from_peers()
	_anim.flip_h = _facing > 0.0


func _separate_from_peers() -> void:
	# Separation steering nhẹ: chỉ đẩy ngang nhỏ khi 2 quái chồng nhau (không raycast mỗi frame).
	if _sep_cd > 0.0:
		return
	_sep_cd = 0.12
	for m in get_tree().get_nodes_in_group("enemy"):
		if m == self or m == null or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if m.get("is_dead") == true:
			continue
		if not (m is Node2D):
			continue
		var o := m as Node2D
		var d := global_position - o.global_position
		if absf(d.y) > 26.0 or absf(d.x) > 22.0:
			continue
		var dir: float = signf(d.x)
		if dir == 0.0:
			dir = 1.0 if get_instance_id() > o.get_instance_id() else -1.0
		global_position.x += dir * 0.7


func _react_to_player_height(dy: float, dx: float) -> void:
	# Phản ứng theo độ cao: Player ở trên & gần -> nhảy lên thay vì húc đầu vào cạnh bệ đứng đơ.
	if is_flying or not is_on_floor() or _jump_cd > 0.0:
		return
	if dy < -26.0 and absf(dx) < 96.0 and absf(dx) > 10.0:
		velocity.y = _jump_v
		_jump_cd = 1.1


# ---------- AI mặt đất dùng chung ----------

func _get_player() -> Node2D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player


func _is_dir_safe(dir: float) -> bool:
	if is_flying:
		return true
	if not is_on_floor():
		return true
	var r: RayCast2D = _ray_r if dir >= 0.0 else _ray_l
	if r == null:
		return false
	r.force_raycast_update()
	return r.is_colliding()


func _patrol_step() -> void:
	if is_on_wall() or (_is_dir_safe(_facing) == false and is_on_floor()):
		_facing = -_facing
	if global_position.x < _spawn_x - _patrol_range:
		_facing = 1.0
	elif global_position.x > _spawn_x + _patrol_range:
		_facing = -1.0
	velocity.x = _facing * _patrol_speed if _is_dir_safe(_facing) else 0.0


func _update_ai(delta: float) -> void:
	var p := _get_player()
	var dx: float = (p.global_position.x - global_position.x) if p != null else 9999.0
	var dy: float = (p.global_position.y - global_position.y) if p != null else 9999.0
	var sees: bool = p != null and absf(dx) <= detect_range and absf(dy) <= 64.0

	match state:
		St.PATROL:
			_play("move")
			if sees:
				state = St.CHASE
				_facing = 1.0 if dx >= 0.0 else -1.0
				return
			_patrol_step()
		St.CHASE:
			_play("move")
			if not sees:
				state = St.PATROL
				return
			_facing = 1.0 if dx >= 0.0 else -1.0
			_react_to_player_height(dy, dx)
			if absf(dx) <= _attack_range and absf(dy) < 30.0 and _cd <= 0.0:
				state = St.WINDUP
				_timer = _telegraph
				velocity.x = 0.0
			elif absf(dx) > _attack_range * 0.8:
				velocity.x = _facing * _chase_speed if _is_dir_safe(_facing) else 0.0
			else:
				velocity.x = 0.0
		St.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_timer -= delta
			_play("warn" if _timer > _telegraph * 0.4 else "windup")
			if _timer <= 0.0:
				state = St.STRIKE
				_timer = _strike_time
				_did_hit = false
				_play("strike")
				_on_strike(p)
		St.STRIKE:
			_timer -= delta
			if _timer > _strike_time * 0.5:
				_play("strike")
			else:
				_play("recover")
			velocity.x = move_toward(velocity.x, 0.0, 160.0 * delta)
			if _timer <= 0.0:
				state = St.CHASE
				_cd = _attack_cd
		_:
			velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)


# ---------- Nhận đòn / chết ----------

func flash_white(duration: float = 0.06) -> void:
	_flash_timer = maxf(_flash_timer, duration)


func take_damage(amount: int, knockback: Vector2) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_flash_timer = 0.06
	_update_hp_bar()
	_squash_on_hit()
	SFXPool.play_sfx("mob_growl_low", 0.85, 1.1, 0.0, 0.15)
	if not is_flying:
		velocity = knockback * knockback_mul
	_stun_timer = maxf(_stun_timer, 0.24 if is_flying else 0.28)
	state = St.HURT
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -34.0), GameState.cached_fmt("", amount), Color(0.86, 0.98, 1.0), false)
	if hp <= 0:
		_die()
	else:
		_play("hurt")


func apply_stagger(duration: float = 0.9) -> void:
	if is_dead:
		return
	_stun_timer = maxf(_stun_timer, duration)
	state = St.HURT
	_play("hurt")


func _die() -> void:
	is_dead = true
	state = St.DEAD
	_hp_bg.visible = false
	collision_layer = 0
	SFXPool.play_sfx("mob_death_pop", 0.9, 1.1, 0.0, 0.2)
	GameState.add_exp(exp_reward)
	_on_died()
	var t := get_tree().create_timer(0.45)
	await t.timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	queue_free()
