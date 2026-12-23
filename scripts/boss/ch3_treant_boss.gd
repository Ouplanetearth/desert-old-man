extends CharacterBody2D

signal boss_defeated()

# Boss Cổ Thụ Mục — 4-frame 2x2 (192x192 -> 96x96/frame), quay trái mặc định
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_boss_treant_4f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const GRAVITY: float = 740.0

@export var max_hp: int = 340
@export var move_speed: float = 44.0
@export var slam_damage: int = 18
@export var min_arena_x: float = 1920.0
@export var max_arena_x: float = 2440.0

enum State { DORMANT, CHASE, WINDUP, SLAM, RECOVER, STAGGER, DEAD }

var state: State = State.DORMANT
var hp: int = 340
var is_dead: bool = false
var _facing: float = -1.0
var _timer: float = 0.0
var _attack_cd: float = 0.6
var _flash_timer: float = 0.0
var _did_hit: bool = false
var _player: Node2D = null
var _time: float = 0.0
var _battle_active: bool = false

var _anim: AnimatedSprite2D = null
var _core_glow: Sprite2D = null


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("boss")
	z_index = 21
	collision_layer = 4
	collision_mask = 1
	hp = max_hp
	_build_nodes()


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(44.0, 74.0)
	col.shape = sh
	col.position = Vector2(0.0, -37.0)
	add_child(col)

	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_core_glow = Sprite2D.new()
	_core_glow.texture = TEX_GLOW
	_core_glow.material = add_m
	_core_glow.position = Vector2(-2.0, -40.0)
	_core_glow.scale = Vector2(1.45, 1.45)
	_core_glow.modulate = Color(0.30, 0.92, 1.0, 0.24)
	_core_glow.z_index = 1
	add_child(_core_glow)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(0.0, -46.0)
	_anim.sprite_frames = _build_frames()
	add_child(_anim)
	_anim.play("idle")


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
			at.region = Rect2((i % 2) * 96, (i / 2) * 96, 96, 96)
			cells.append(at)
	for nm in ["idle", "walk", "windup", "slam"]:
		sf.add_animation(nm)
		sf.set_animation_speed(nm, 5.0)
		sf.set_animation_loop(nm, nm == "idle" or nm == "walk")
	if cells.size() == 4:
		sf.add_frame("idle", cells[0])
		sf.add_frame("walk", cells[0])
		sf.add_frame("walk", cells[1])
		sf.add_frame("windup", cells[2])
		sf.add_frame("slam", cells[3])
	return sf


func activate_battle() -> void:
	if is_dead or _battle_active:
		return
	_battle_active = true
	state = State.CHASE
	GameState.boss_hp_changed.emit(true, hp, max_hp, 1)


func get_mask_world_pos() -> Vector2:
	return global_position + Vector2(_facing * 6.0, -60.0)


func get_core_world_pos() -> Vector2:
	return global_position + Vector2(0.0, -40.0)


func flash_core(boost: float = 0.8) -> void:
	if _core_glow == null:
		return
	_core_glow.modulate.a = clampf(0.32 + boost, 0.2, 1.0)
	var tw := create_tween()
	tw.tween_property(_core_glow, "modulate:a", 0.26, 0.35)


func _physics_process(delta: float) -> void:
	_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _core_glow != null and not is_dead:
		var pulse: float = 0.20 + (sin(_time * 3.2) * 0.5 + 0.5) * 0.22
		if state == State.WINDUP or state == State.SLAM:
			pulse += 0.32
		_core_glow.modulate.a = pulse
		_core_glow.position = Vector2(_facing * 2.0, -40.0)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.6, 2.8, 2.8, 1.0)
	elif state == State.WINDUP:
		_anim.modulate = Color(0.90, 1.32, 1.48, 1.0)
	elif state == State.STAGGER:
		_anim.modulate = Color(1.45, 1.35, 0.55, 1.0)
	else:
		_anim.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y = minf(340.0, velocity.y + GRAVITY * delta)

	if is_dead:
		velocity.x = 0.0
		move_and_slide()
		_anim.modulate.a = maxf(0.0, _anim.modulate.a - delta * 1.1)
		if _core_glow != null:
			_core_glow.modulate.a = maxf(0.0, _core_glow.modulate.a - delta * 1.5)
		return

	if not _battle_active or GameState.cutscene_active:
		velocity.x = 0.0
		move_and_slide()
		_play("idle")
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var dx: float = 0.0
	var dy: float = 0.0
	if _player != null:
		dx = _player.global_position.x - global_position.x
		dy = _player.global_position.y - global_position.y

	match state:
		State.DORMANT:
			velocity.x = 0.0
			_play("idle")
		State.CHASE:
			_facing = 1.0 if dx >= 0.0 else -1.0
			var spd: float = move_speed * (1.22 if hp <= max_hp / 2 else 1.0)
			if absf(dx) <= 68.0 and _attack_cd <= 0.0:
				state = State.WINDUP
				_timer = 0.56 if hp > max_hp / 2 else 0.44
				velocity.x = 0.0
				flash_core(0.6)
			else:
				velocity.x = _facing * spd
			_play("walk")
		State.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_timer -= delta
			_play("windup")
			if _timer <= 0.0:
				state = State.SLAM
				_timer = 0.36
				_did_hit = false
				velocity.x = _facing * 92.0
				GameState.shake_camera(3.6, 0.22)
				GameState.spawn_floor_range_ring(get_parent(), global_position + Vector2(_facing * 32.0, -4.0), 58.0, 12.0, Color(0.30, 0.92, 1.0, 0.85), 0.42)
		State.SLAM:
			_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			_play("slam")
			if not _did_hit and _player != null:
				if absf(dx - _facing * 24.0) <= 58.0 and absf(dy) <= 50.0:
					_did_hit = true
					if _player.has_method("take_damage"):
						_player.take_damage(slam_damage, Vector2(_facing * 150.0, -110.0), self)
			if _timer <= 0.0:
				state = State.RECOVER
				_timer = 0.52
		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_timer -= delta
			_play("idle")
			if _timer <= 0.0:
				state = State.CHASE
				_attack_cd = 0.95 if hp > max_hp / 2 else 0.70
		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_timer -= delta
			_play("idle")
			if _timer <= 0.0:
				state = State.CHASE

	move_and_slide()
	global_position.x = clampf(global_position.x, min_arena_x, max_arena_x)
	_anim.flip_h = _facing > 0.0


func _play(nm: String) -> void:
	if _anim != null and _anim.animation != nm:
		_anim.play(nm)


func apply_stagger(duration: float = 1.0) -> void:
	if is_dead:
		return
	state = State.STAGGER
	_timer = duration
	_did_hit = true
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -78), "CHOÁNG!", Color(1.0, 0.92, 0.35), true)


func take_damage(amount: int, knockback: Vector2) -> void:
	if is_dead or not _battle_active:
		return
	var is_crit: bool = state == State.STAGGER
	var final_dmg: int = int(round(float(amount) * 1.45)) if is_crit else amount
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.09
	velocity.x = knockback.x * 0.16
	var phase: int = 2 if hp <= max_hp / 2 else 1
	GameState.boss_hp_changed.emit(true, hp, max_hp, phase)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -74), str(final_dmg), Color(1.0, 0.92, 0.25) if is_crit else Color(0.88, 1.0, 1.0), is_crit)
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	GameState.boss_hp_changed.emit(false, 0, max_hp, 1)
	GameState.shake_camera(5.0, 0.40)
	GameState.screen_flash_triggered.emit(Color(0.30, 0.92, 1.0, 0.26), 0.28)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "mob_die", 1.5)
	var p := get_parent()
	if p != null:
		for i in range(10):
			var coin := MOLI_SCENE.instantiate() as Node2D
			coin.global_position = global_position + Vector2(randf_range(-16.0, 16.0), -26.0)
			p.add_child(coin)
			if coin.has_method("launch"):
				coin.launch(Vector2(randf_range(-95.0, 95.0), randf_range(-190.0, -120.0)))
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("spawn_loot_burst"):
			inv.call("spawn_loot_burst", p, global_position + Vector2(0.0, -24.0), [
				{"id": "spore_green", "count": 2, "chance": 1.0},
				{"id": "ancient_sap", "count": 1, "chance": 1.0},
			])
	boss_defeated.emit()
	var t := get_tree().create_timer(1.1)
	await t.timeout
	if is_instance_valid(self):
		queue_free()


func flash_white(duration: float = 0.06) -> void:
	_flash_timer = maxf(_flash_timer, duration)
