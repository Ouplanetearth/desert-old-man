extends CharacterBody2D

signal miniboss_defeated()

# Boss phụ: Hộ Vệ Đá Rêu — anim_ch3_miniboss_golem_4f.png (160x160 -> 80x80/frame)
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_miniboss_golem_4f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const GRAVITY: float = 740.0

@export var max_hp: int = 210
@export var move_speed: float = 42.0
@export var punch_damage: int = 14
@export var wave_damage: int = 12
@export var arena_min_x: float = 1388.0
@export var arena_max_x: float = 1574.0

enum State { DORMANT, CHASE, PUNCH_WINDUP, PUNCH, SLAM_WINDUP, WEAK, DEAD }

var state: State = State.DORMANT
var hp: int = 210
var is_dead: bool = false
var _facing: float = -1.0
var _timer: float = 0.0
var _cd: float = 0.8
var _flash_timer: float = 0.0
var _did_hit: bool = false
var _attack_toggle: bool = false
var _active: bool = false
var _player: Node2D = null
var _time: float = 0.0

var _anim: AnimatedSprite2D = null
var _rune_glow: Sprite2D = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null


func _ready() -> void:
	add_to_group("enemy")
	z_index = 20
	collision_layer = 4
	collision_mask = 1
	hp = max_hp
	_build_nodes()


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(36.0, 56.0)
	col.shape = sh
	col.position = Vector2(0.0, -28.0)
	add_child(col)

	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_rune_glow = Sprite2D.new()
	_rune_glow.texture = TEX_GLOW
	_rune_glow.material = am
	_rune_glow.position = Vector2(0.0, -34.0)
	_rune_glow.scale = Vector2(1.0, 0.88)
	_rune_glow.modulate = Color(0.30, 0.92, 1.0, 0.14)
	_rune_glow.z_index = 1
	add_child(_rune_glow)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(0.0, -38.0)
	_anim.sprite_frames = _build_frames()
	add_child(_anim)
	_anim.play("idle")

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0.08, 0.06, 0.10, 0.90)
	_hp_bg.size = Vector2(46.0, 4.0)
	_hp_bg.position = Vector2(-23.0, -68.0)
	_hp_bg.visible = false
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.30, 0.92, 1.0, 1.0)
	_hp_fill.size = Vector2(46.0, 4.0)
	_hp_bg.add_child(_hp_fill)


func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var tex := load(SHEET_PATH) as Texture2D
	if tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(SHEET_PATH))
		if im != null:
			tex = ImageTexture.create_from_image(im)
	var cells: Array[AtlasTexture] = []
	if tex != null:
		for i in range(4):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 2) * 80, (i / 2) * 80, 80, 80)
			cells.append(at)
	for nm in ["idle", "charge", "weak", "slam"]:
		sf.add_animation(nm)
		sf.set_animation_speed(nm, 5.0)
		sf.set_animation_loop(nm, nm == "idle")
	if cells.size() == 4:
		sf.add_frame("idle", cells[0])
		sf.add_frame("charge", cells[1])
		sf.add_frame("weak", cells[2])
		sf.add_frame("slam", cells[3])
	return sf


func activate() -> void:
	if _active or is_dead:
		return
	_active = true
	state = State.CHASE
	if _hp_bg != null:
		_hp_bg.visible = true
	GameState.status_message.emit("Hộ Vệ Đá Rêu thức tỉnh!")


func _physics_process(delta: float) -> void:
	_time += delta
	_cd = maxf(0.0, _cd - delta)
	if _rune_glow != null and not is_dead:
		if state == State.WEAK:
			_rune_glow.modulate.a = 0.55 + absf(sin(_time * 18.0)) * 0.35
		else:
			_rune_glow.modulate.a = 0.14 + (sin(_time * 2.5) * 0.5 + 0.5) * 0.12

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.8, 2.8, 2.8, 1.0)
	elif state == State.WEAK:
		_anim.modulate = Color(1.15, 1.45, 1.65, 1.0)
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
		velocity.x = 0.0
		move_and_slide()
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var dx: float = (_player.global_position.x - global_position.x) if _player != null else 0.0
	var dy: float = (_player.global_position.y - global_position.y) if _player != null else 0.0

	match state:
		State.CHASE:
			_facing = 1.0 if dx >= 0.0 else -1.0
			velocity.x = _facing * move_speed
			_anim.play("idle")
			if absf(dx) < 88.0 and _cd <= 0.0:
				_attack_toggle = not _attack_toggle
				velocity.x = 0.0
				if _attack_toggle:
					state = State.PUNCH_WINDUP
					_timer = 0.42
				else:
					state = State.SLAM_WINDUP
					_timer = 0.52
		State.PUNCH_WINDUP:
			_timer -= delta
			_anim.play("charge")
			if _timer <= 0.0:
				state = State.PUNCH
				_timer = 0.34
				_did_hit = false
				velocity.x = _facing * 145.0
		State.PUNCH:
			_timer -= delta
			_anim.play("slam")
			if not _did_hit and _player != null and absf(dx) < 34.0 and absf(dy) < 34.0:
				_did_hit = true
				if _player.has_method("take_damage"):
					_player.take_damage(punch_damage, Vector2(_facing * 135.0, -85.0), self)
			if _timer <= 0.0:
				state = State.CHASE
				_cd = 1.15
		State.SLAM_WINDUP:
			_timer -= delta
			_anim.play("charge")
			if _timer <= 0.0:
				_do_slam_waves()
				# Sau khi dậm đất, rune cyan ngực sáng rực 2.0s -> nhận 1.5x damage!
				state = State.WEAK
				_timer = 2.0
				GameState.shake_camera(3.5, 0.22)
				GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -64), "ĐIỂM YẾU LỘ DIỆN!", Color(0.35, 0.95, 1.0), true)
		State.WEAK:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_timer -= delta
			_anim.play("weak")
			if int(_timer * 10.0) % 3 == 0:
				GameState.spawn_projectile_sparks(get_parent(), global_position + Vector2(0, -34), Vector2.UP, Color(0.32, 0.94, 1.0, 0.95), 2)
			if _timer <= 0.0:
				state = State.CHASE
				_cd = 1.0

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	_anim.flip_h = _facing > 0.0


func _do_slam_waves() -> void:
	var p := get_parent()
	if p == null:
		return
	for dir_x in [-1.0, 1.0]:
		_spawn_wave(p, global_position + Vector2(dir_x * 20.0, -6.0), dir_x)


func _spawn_wave(parent: Node, pos: Vector2, dir_x: float) -> void:
	var w := Area2D.new()
	w.collision_layer = 0
	w.collision_mask = 2
	w.position = pos
	w.z_index = 21
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(20.0, 14.0)
	col.shape = sh
	w.add_child(col)
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(0.30, 0.92, 1.0, 0.95)
	line.points = PackedVector2Array([Vector2(-10, 4), Vector2(0, -8), Vector2(10, 4)])
	w.add_child(line)
	parent.add_child(w)
	var life: float = 1.25
	var hit: bool = false
	while life > 0.0 and is_instance_valid(w) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		w.position.x += dir_x * 135.0 * dt
		if not hit:
			for b in w.get_overlapping_bodies():
				if b != null and b.is_in_group("player") and b.has_method("take_damage"):
					b.take_damage(wave_damage, Vector2(dir_x * 105.0, -100.0), self)
					hit = true
					break
		if hit:
			break
		await get_tree().process_frame
	if is_instance_valid(w):
		w.queue_free()


func apply_stagger(_duration: float = 0.8) -> void:
	pass


func take_damage(amount: int, _knockback: Vector2) -> void:
	if is_dead or not _active:
		return
	var is_weak: bool = state == State.WEAK
	var final_dmg: int = int(round(float(amount) * (1.5 if is_weak else 1.0)))
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.09
	if _hp_fill != null:
		_hp_fill.size.x = 46.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)
	GameState.hitstop(0.035)
	GameState.shake_camera(2.0, 0.12)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -60), str(final_dmg), Color(0.35, 0.95, 1.0) if is_weak else Color.WHITE, is_weak)
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	if _hp_bg != null:
		_hp_bg.visible = false
	GameState.shake_camera(5.0, 0.30)
	var p := get_parent()
	if p != null:
		for i in range(6):
			var coin := MOLI_SCENE.instantiate() as Node2D
			coin.global_position = global_position + Vector2(randf_range(-10, 10), -18)
			p.add_child(coin)
			if coin.has_method("launch"):
				coin.launch(Vector2(randf_range(-75, 75), -160))
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("spawn_loot_burst"):
			inv.call("spawn_loot_burst", p, global_position + Vector2(0, -18), [
				{"id": "moss_stone_shard", "count": 1, "chance": 1.0},
			])
	miniboss_defeated.emit()
	var t := get_tree().create_timer(0.8)
	await t.timeout
	if is_instance_valid(self):
		queue_free()


func flash_white(duration: float = 0.06) -> void:
	_flash_timer = maxf(_flash_timer, duration)
