extends CharacterBody2D

signal miniboss_defeated()

# Hộ Vệ Đá Rêu — 8f 4x2 (48x48/frame), hướng trái, căn đáy chân.
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png"
const VFX_PATH: String = "res://assets/dark_sheets/vfx_ch3_miniboss_skills_8f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const GRAVITY: float = 740.0

@export var max_hp: int = 210
@export var move_speed: float = 44.0
@export var slam_damage: int = 14
@export var axe_damage: int = 13
@export var pillar_damage: int = 12
@export var arena_min_x: float = 1760.0
@export var arena_max_x: float = 2040.0

enum State { DORMANT, CHASE, WINDUP_SLAM, DO_SLAM, WINDUP_AXE, DO_AXE, WINDUP_PILLAR, WEAK, DEAD }

var state: State = State.DORMANT
var hp: int = 210
var is_dead: bool = false
var _facing: float = -1.0
var _timer: float = 0.0
var _cd: float = 0.8
var _flash_timer: float = 0.0
var _active: bool = false
var _player: Node2D = null
var _time: float = 0.0
var _attack_toggle: int = 0
var _did_hit: bool = false
var _pillar_x: float = 0.0

var _anim: AnimatedSprite2D = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _add_mat: CanvasItemMaterial = null

static var _sheet_cache: Dictionary = {}
static var _vfx_cache: Dictionary = {}

func _ready() -> void:
	add_to_group("enemy")
	z_index = 20
	collision_layer = 4
	collision_mask = 1
	hp = max_hp
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_build_nodes()

func set_arena_bounds(min_x: float, max_x: float) -> void:
	arena_min_x = min_x
	arena_max_x = max_x

func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(30.0, 44.0)
	col.shape = sh
	col.position = Vector2(0.0, -22.0)
	add_child(col)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# căn đáy chân: frame 96x96, scale 0.8 => 76.8px, đáy tại 0
	_anim.position = Vector2(0.0, -38.4)
	_anim.scale = Vector2(0.8, 0.8)
	_anim.sprite_frames = _build_frames()
	add_child(_anim)
	_anim.play("idle")

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.08, 0.06, 0.10, 0.90)
	_hp_bg.size = Vector2(46.0, 4.0)
	_hp_bg.position = Vector2(-23.0, -56.0)
	_hp_bg.visible = false
	_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.30, 0.92, 1.0, 1.0)
	_hp_fill.size = Vector2(46.0, 4.0)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bg.add_child(_hp_fill)

func _load_tex(path: String, cache: Dictionary) -> Texture2D:
	if cache.has(path) and cache[path] != null and is_instance_valid(cache[path]):
		return cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			tex = ImageTexture.create_from_image(im)
	cache[path] = tex
	return tex

func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var tex := _load_tex(SHEET_PATH, _sheet_cache)
	# 4x2, 8 frames, 48x48. row0: idle/move, row1: attack/hurt
	var frames: Array[AtlasTexture] = []
	if tex != null:
		for i in range(8):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 4) * 96, int(i / 4) * 96, 96, 96)
			frames.append(at)
	_add_anim(sf, "idle", [0,1,2,3] if frames.size()>=4 else [], 5.0, true, frames)
	_add_anim(sf, "move", [0,1,2,3] if frames.size()>=4 else [], 7.0, true, frames)
	_add_anim(sf, "windup", [4,5] if frames.size()>=6 else [0,1], 6.0, false, frames)
	_add_anim(sf, "strike", [5,6] if frames.size()>=7 else [1,2], 10.0, false, frames)
	_add_anim(sf, "hurt", [7,6] if frames.size()>=8 else [0], 8.0, false, frames)
	_add_anim(sf, "dead", [7] if frames.size()>=8 else [0], 1.0, false, frames)
	return sf

func _add_anim(sf: SpriteFrames, nm: String, idxs: Array, fps: float, loop: bool, frames: Array[AtlasTexture]) -> void:
	sf.add_animation(nm)
	sf.set_animation_speed(nm, fps)
	sf.set_animation_loop(nm, loop)
	for i in idxs:
		if i >= 0 and i < frames.size():
			sf.add_frame(nm, frames[i])

func activate() -> void:
	if _active or is_dead:
		return
	_active = true
	state = State.CHASE
	if _hp_bg:
		_hp_bg.visible = true
	SFXPool.play_sfx("miniboss_roar", min_pitch := 0.85, max_pitch := 1.05, cooldown := 0.5)
	GameState.status_message.emit("Hộ Vệ Đá Rêu thức tỉnh!")

func _physics_process(delta: float) -> void:
	_time += delta
	_cd = maxf(0.0, _cd - delta)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.6, 2.6, 2.6, 1.0)
	elif state == State.WEAK:
		_anim.modulate = Color(1.1, 1.4, 1.6, 1.0)
	else:
		_anim.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y = minf(340.0, velocity.y + GRAVITY * delta)
	if is_dead:
		velocity.x = 0.0
		move_and_slide()
		_anim.modulate.a = maxf(0.0, _anim.modulate.a - delta * 1.5)
		return
	if not _active or GameState.cutscene_active:
		velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		move_and_slide()
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var dx := 0.0
	if _player != null:
		dx = _player.global_position.x - global_position.x

	match state:
		State.CHASE:
			_facing = 1.0 if dx >= 0.0 else -1.0
			velocity.x = _facing * move_speed
			_anim.play("move")
			if absf(dx) < 110.0 and _cd <= 0.0:
				velocity.x = 0.0
				_attack_toggle = (_attack_toggle + 1) % 3
				if _attack_toggle == 0:
					_start_slam()
				elif _attack_toggle == 1:
					_start_axe()
				else:
					_start_pillar()
		State.WINDUP_SLAM:
			velocity.x = 0.0
			_timer -= delta
			_anim.play("windup")
			if _timer <= 0.0:
				state = State.DO_SLAM
				_timer = 0.35
				_did_hit = false
				_do_slam_quake()
				SFXPool.play_sfx("miniboss_slam", min_pitch := 0.8, max_pitch := 1.0, cooldown := 0.4)
		State.DO_SLAM:
			velocity.x = 0.0
			_timer -= delta
			_anim.play("strike")
			if _timer <= 0.0:
				state = State.WEAK
				_timer = 0.45
				_cd = 1.1
		State.WINDUP_AXE:
			velocity.x = 0.0
			_timer -= delta
			_anim.play("windup")
			if _timer <= 0.0:
				state = State.DO_AXE
				_timer = 0.32
				_did_hit = false
				_do_axe_slash()
		State.DO_AXE:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			_timer -= delta
			_anim.play("strike")
			if _timer <= 0.0:
				state = State.CHASE
				_cd = 1.0
		State.WINDUP_PILLAR:
			velocity.x = 0.0
			_timer -= delta
			_anim.play("windup")
			if _timer <= 0.0:
				_do_pillar_strike()
				state = State.WEAK
				_timer = 0.5
				_cd = 1.3
		State.WEAK:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_timer -= delta
			_anim.play("hurt")
			if _timer <= 0.0:
				state = State.CHASE
				_cd = 0.8

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	# hướng trái mặc định, flip_h=(dir>0)
	_anim.flip_h = _facing > 0.0

func _start_slam() -> void:
	state = State.WINDUP_SLAM
	_timer = 0.45
	_play_vfx_telegraph(global_position + Vector2(_facing * 28.0, -2.0))
	GameState.status_message.emit("Hộ Vệ Đá Rêu dậm đất!")

func _start_axe() -> void:
	state = State.WINDUP_AXE
	_timer = 0.35
	_facing = 1.0 if (_player.global_position.x - global_position.x) >= 0.0 else -1.0

func _start_pillar() -> void:
	state = State.WINDUP_PILLAR
	_timer = 0.55
	_pillar_x = global_position.x + _facing * 40.0
	if _player != null and is_instance_valid(_player):
		_pillar_x = _player.global_position.x
	_play_vfx_telegraph(Vector2(_pillar_x, global_position.y - 2.0))

func _play_vfx_telegraph(world_pos: Vector2) -> void:
	var p := get_parent()
	if p == null: return
	# ô 6->7 (index 6,7) vòng rune báo trước
	var vfx := _spawn_vfx_frames(p, world_pos + Vector2(0, -18), [6,7], 8.0, Vector2(1.0,1.0), false)
	if vfx != null:
		vfx.animation_finished.connect(vfx.queue_free)

func _do_slam_quake() -> void:
	var p := get_parent()
	if p == null: return
	# Skill 1: Bổ Nứt Địa Chấn (ô 0,1)
	var fx := _spawn_vfx_frames(p, global_position + Vector2(_facing * 34.0, -18.0), [0,1,0,1], 10.0, Vector2(1.2,1.0), false)
	if fx != null:
		fx.animation_finished.connect(fx.queue_free)
	GameState.shake_camera(3.5, 0.2)
	# hit box on ground in front
	var pl := _get_player()
	if pl != null and is_instance_valid(pl) and pl.has_method("take_damage"):
		var dx := absf(pl.global_position.x - (global_position.x + _facing * 34.0))
		var dy := absf(pl.global_position.y - global_position.y)
		if dx < 52.0 and dy < 30.0:
			pl.take_damage(slam_damage, Vector2(_facing * 110.0, -120.0), self)

func _do_axe_slash() -> void:
	var p := get_parent()
	if p == null: return
	# Skill 2: Chém Lưỡi Rìu Cổ (ô 2,3) đúng hướng nhìn, Parry được
	var fx := _spawn_vfx_frames(p, global_position + Vector2(_facing * 26.0, -22.0), [2,3,2], 12.0, Vector2(1.1,1.1), _facing > 0.0)
	if fx != null:
		fx.animation_finished.connect(fx.queue_free)
	# melee hit
	var pl := _get_player()
	if pl == null or not is_instance_valid(pl): return
	var in_front := signf(pl.global_position.x - global_position.x) == signf(_facing) or absf(pl.global_position.x - global_position.x) < 10.0
	var dx := absf(pl.global_position.x - global_position.x)
	var dy := absf(pl.global_position.y - global_position.y)
	if in_front and dx < 46.0 and dy < 40.0:
		if pl.get("_parry_timer") != null and float(pl.get("_parry_timer")) > 0.0:
			if pl.has_method("trigger_parry_success"):
				pl.trigger_parry_success(self)
			GameState.hitstop(0.06)
			return
		if pl.has_method("take_damage"):
			pl.take_damage(axe_damage, Vector2(_facing * 120.0, -70.0), self)

func _do_pillar_strike() -> void:
	var p := get_parent()
	if p == null: return
	# Skill 3: Cột Đá Rêu Rune (ô 4,5)
	var fx := _spawn_vfx_frames(p, Vector2(_pillar_x, global_position.y - 22.0), [4,5,4,5], 10.0, Vector2(1.0,1.2), false)
	if fx != null:
		fx.animation_finished.connect(fx.queue_free)
	GameState.shake_camera(2.5, 0.15)
	var pl := _get_player()
	if pl != null and is_instance_valid(pl) and pl.has_method("take_damage"):
		if absf(pl.global_position.x - _pillar_x) < 24.0 and absf(pl.global_position.y - global_position.y) < 46.0:
			pl.take_damage(pillar_damage, Vector2(signf(pl.global_position.x - _pillar_x) * 80.0, -150.0), self)

func _spawn_vfx_frames(parent: Node, world_pos: Vector2, frame_idxs: Array, fps: float, scale_v: Vector2, flip_h: bool) -> AnimatedSprite2D:
	var tex := _load_tex(VFX_PATH, _vfx_cache)
	if tex == null:
		return null
	var sf := SpriteFrames.new()
	sf.add_animation("fx")
	sf.set_animation_speed("fx", fps)
	sf.set_animation_loop("fx", false)
	for idx in frame_idxs:
		var i := int(idx)
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((i % 4) * 64, int(i / 4) * 64, 64, 64)
		sf.add_frame("fx", at)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.sprite_frames = sf
	spr.position = world_pos
	spr.scale = scale_v
	spr.flip_h = flip_h
	spr.z_index = 25
	spr.material = _add_mat
	parent.add_child(spr)
	spr.play("fx")
	return spr

func _get_player() -> Node2D:
	if _player != null and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player

func take_damage(amount: int, knockback: Vector2) -> void:
	if is_dead or not _active:
		return
	var final_dmg := int(round(float(amount) * (1.5 if state == State.WEAK else 1.0)))
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.08
	SFXPool.play_sfx("miniboss_hurt", min_pitch := 0.9, max_pitch := 1.1, cooldown := 0.2)
	if _hp_fill != null:
		_hp_fill.size.x = 46.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)
	GameState.boss_hp_changed.emit(true, hp, max_hp, 1)
	GameState.hitstop(0.035)
	GameState.shake_camera(2.0, 0.1)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -52), str(final_dmg), Color(0.35, 0.95, 1.0) if state == State.WEAK else Color.WHITE, state == State.WEAK)
	if hp <= 0:
		_die()

func _die() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	if _hp_bg: _hp_bg.visible = false
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	GameState.shake_camera(5.0, 0.3)
	var p := get_parent()
	if p != null:
		for i in range(5):
			var coin := MOLI_SCENE.instantiate() as Node2D
			coin.global_position = global_position + Vector2(randf_range(-10, 10), -18)
			p.add_child(coin)
			if coin.has_method("launch"):
				coin.launch(Vector2(randf_range(-70, 70), -150))
	miniboss_defeated.emit()
	var t := get_tree().create_timer(0.8)
	await t.timeout
	if is_instance_valid(self):
		queue_free()

func flash_white(duration: float = 0.06) -> void:
	_flash_timer = maxf(_flash_timer, duration)

func apply_stagger(_duration: float = 0.8) -> void:
	pass
