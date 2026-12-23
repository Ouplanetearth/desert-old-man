extends CharacterBody2D

@export var max_hp: int = 58
@export var move_speed: float = 34.0
@export var chase_speed: float = 48.0
@export var attack_damage: int = 12
@export var attack_range: float = 24.0
@export var detect_range: float = 135.0
@export var patrol_distance: float = 56.0
@export var telegraph_time: float = 0.43
@export var attack_cooldown: float = 1.52
@export var moli_drop_min: int = 2
@export var moli_drop_max: int = 4

const GRAVITY: float = 740.0
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const HEALTH_DROP_SCENE: PackedScene = preload("res://scenes/world/HealthDrop.tscn")
const SPIKE_SAFE_MIN_X: float = 376.0
const SPIKE_SAFE_MAX_X: float = 440.0

enum State { PATROL, CHASE, TELEGRAPH, ATTACK, RETREAT, HURT, STAGGER, DEAD }

var state: State = State.PATROL
var hp: int = 58
var is_dead: bool = false
var _spawn_x: float = 0.0
var _facing: float = -1.0
var _state_timer: float = 0.0
var _attack_cd: float = 0.0
var _flash_timer: float = 0.0
var _hp_bar_timer: float = 0.0
var _anim_time: float = 0.0
var _attack_did_hit: bool = false
var _player: Node2D = null
var _floor_ray_l: RayCast2D = null
var _floor_ray_r: RayCast2D = null

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hp_bar_bg: ColorRect = $HpBarBg
@onready var hp_bar_fill: ColorRect = $HpBarBg/HpBarFill


func _ready() -> void:
	add_to_group("enemy")
	visible = true
	z_index = 20
	# Collide with World (1) and Player (2)
	set_collision_layer_value(3, true)
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	hp = max_hp
	_spawn_x = global_position.x
	hp_bar_bg.visible = false
	if anim.sprite_frames == null:
		anim.sprite_frames = _build_sprite_frames()
	anim.visible = true
	anim.modulate = Color(1, 1, 1, 1)
	anim.play("walk")
	_setup_ledge_rays()
	_update_hp_bar()


func _setup_ledge_rays() -> void:
	# 2 downward RayCast2D sensors checking floor continuity & spike pits on both sides
	_floor_ray_l = RayCast2D.new()
	_floor_ray_l.name = "FloorRayL"
	_floor_ray_l.position = Vector2(-12.0, -4.0)
	_floor_ray_l.target_position = Vector2(0.0, 18.0)
	_floor_ray_l.collision_mask = 1
	_floor_ray_l.enabled = true
	add_child(_floor_ray_l)

	_floor_ray_r = RayCast2D.new()
	_floor_ray_r.name = "FloorRayR"
	_floor_ray_r.position = Vector2(12.0, -4.0)
	_floor_ray_r.target_position = Vector2(0.0, 18.0)
	_floor_ray_r.collision_mask = 1
	_floor_ray_r.enabled = true
	add_child(_floor_ray_r)


func _is_dir_safe(dir: float) -> bool:
	if not is_on_floor():
		return true
	var ray: RayCast2D = _floor_ray_r if dir >= 0.0 else _floor_ray_l
	if ray != null and not ray.is_colliding():
		return false
	# Avoid stepping into floor-level spike pit (y >= 188)
	var next_x: float = global_position.x + dir * 16.0
	if global_position.y >= 188.0 and next_x >= SPIKE_SAFE_MIN_X and next_x <= SPIKE_SAFE_MAX_X:
		return false
	return true


func _build_sprite_frames() -> SpriteFrames:
	return SpriteFrames.new()


func _add_strip(sf: SpriteFrames, nm: String, tex: Texture2D, fw: int, fh: int, idxs: Array, fps: float, loop: bool) -> void:
	sf.add_animation(nm)
	sf.set_animation_speed(nm, fps)
	sf.set_animation_loop(nm, loop)
	for i in idxs:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(int(i) * fw, 0, fw, fh)
		sf.add_frame(nm, a)


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_hp_bar_timer = maxf(0.0, _hp_bar_timer - delta)

	if _hp_bar_timer <= 0.0 or is_dead:
		hp_bar_bg.visible = false

	if _flash_timer > 0.0:
		_flash_timer -= delta
		anim.modulate = Color(3.0, 3.0, 3.0, 1.0)
	elif state == State.STAGGER:
		anim.modulate = Color(1.5, 1.38, 0.55, 1.0)
	elif state == State.TELEGRAPH:
		anim.modulate = Color(1.6, 1.2, 0.35, 1.0) if int(_anim_time * 22.0) % 2 == 0 else Color(1.6, 0.45, 0.35, 1.0)
	else:
		anim.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y = minf(340.0, velocity.y + GRAVITY * delta)

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		move_and_slide()
		anim.modulate.a = maxf(0.0, anim.modulate.a - delta * 2.2)
		return

	if GameState.cutscene_active or GameState.enemy_grace_active:
		velocity.x = 0.0
		move_and_slide()
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var dist_x: float = 9999.0
	var dist_y: float = 9999.0
	if _player != null and is_instance_valid(_player):
		dist_x = _player.global_position.x - global_position.x
		dist_y = _player.global_position.y - global_position.y

	match state:
		State.PATROL:
			if not _is_dir_safe(_facing):
				_facing *= -1.0
			elif global_position.x < _spawn_x - patrol_distance:
				_facing = 1.0
			elif global_position.x > _spawn_x + patrol_distance:
				_facing = -1.0
			elif is_on_wall():
				_facing *= -1.0
			velocity.x = _facing * move_speed if _is_dir_safe(_facing) else 0.0
			if _player != null and is_instance_valid(_player) and absf(dist_x) < detect_range and absf(dist_y) < 48.0:
				state = State.CHASE
			_play("walk")

		State.CHASE:
			if _player == null or not is_instance_valid(_player) or absf(dist_x) > detect_range * 1.45 or absf(dist_y) > 76.0:
				state = State.PATROL
			else:
				_facing = 1.0 if dist_x >= 0.0 else -1.0
				if absf(dist_x) <= attack_range and _attack_cd <= 0.0 and absf(dist_y) < 28.0:
					state = State.TELEGRAPH
					_state_timer = telegraph_time
					velocity.x = 0.0
				elif _is_dir_safe(_facing):
					velocity.x = _facing * chase_speed
				else:
					# Stop safely at cliff/spike edge instead of walking off!
					velocity.x = 0.0
			_play("walk")

		State.TELEGRAPH:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			_state_timer -= delta
			_play("attack")
			if _state_timer <= 0.0:
				_start_attack()

		State.ATTACK:
			_state_timer -= delta
			_process_attack(delta)
			_play("attack")
			if _state_timer <= 0.0:
				state = State.RETREAT
				_state_timer = 0.42
				_attack_cd = attack_cooldown

		State.RETREAT:
			_state_timer -= delta
			var back_dir: float = -_facing
			if _player != null and is_instance_valid(_player) and absf(dist_x) < 44.0 and _is_dir_safe(back_dir):
				velocity.x = back_dir * (move_speed * 0.72)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			_play("walk")
			if _state_timer <= 0.0:
				state = State.CHASE

		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			_state_timer -= delta
			_play("hurt")
			if _state_timer <= 0.0:
				state = State.CHASE

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			_play("hurt")
			if _state_timer <= 0.0:
				state = State.CHASE

	move_and_slide()
	anim.flip_h = _facing < 0.0


func _play(nm: String) -> void:
	if anim.sprite_frames != null and anim.sprite_frames.has_animation(nm) and anim.animation != nm:
		anim.play(nm)


func _start_attack() -> void:
	state = State.ATTACK
	_state_timer = 0.30
	_attack_did_hit = false
	velocity.x = _facing * 38.0
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "mob_growl", -2.0)


func _process_attack(_delta: float) -> void:
	if not _attack_did_hit and _player != null and is_instance_valid(_player):
		var d: Vector2 = _player.global_position - global_position
		if absf(d.x) <= attack_range + 9.0 and absf(d.y) <= 26.0:
			_attack_did_hit = true
			if _player.has_method("take_damage"):
				_player.take_damage(attack_damage, Vector2(_facing * 112.0, -68.0), self)


func apply_stagger(duration: float = 1.2) -> void:
	if is_dead:
		return
	state = State.STAGGER
	_state_timer = duration
	_attack_did_hit = true
	velocity = Vector2(-_facing * 95.0, -45.0)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -34), "CHOÁNG!", Color(1.0, 0.9, 0.35), true)


func take_damage(amount: int, knockback: Vector2) -> void:
	if is_dead:
		return
	var is_crit: bool = state == State.STAGGER
	var final_dmg: int = int(round(float(amount) * 1.5)) if is_crit else amount
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.1
	_hp_bar_timer = 4.0
	hp_bar_bg.visible = true
	_update_hp_bar()
	velocity = knockback
	GameState.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0, -32),
		str(final_dmg),
		Color(1.0, 0.9, 0.25) if is_crit else Color(0.98, 0.98, 0.98),
		is_crit
	)
	if hp <= 0:
		_die()
	elif state != State.STAGGER:
		state = State.HURT
		_state_timer = 0.18


func _die() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	collision_mask = 1
	hp_bar_bg.visible = false
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "mob_die", -1.0)
	_spawn_moli()
	_drop_loot()
	_spawn_health_drop()
	var t := get_tree().create_timer(0.45)
	await t.timeout
	if is_instance_valid(self):
		queue_free()


func _spawn_health_drop() -> void:
	# Ch.1-2: 25%, Ch.3+: 15%
	var chance := 0.25
	var sp := ""
	if get_tree() != null and get_tree().current_scene != null:
		sp = str(get_tree().current_scene.scene_file_path)
	if "chapter3" in sp.to_lower() or "void" in sp.to_lower() or "dream" in sp.to_lower():
		chance = 0.15
	elif "testarena" in sp.to_lower():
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


func _drop_loot() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("spawn_loot_burst"):
		return
	var drops: Array = _get_loot_drops()
	if drops.is_empty():
		return
	inv.call("spawn_loot_burst", get_parent(), global_position + Vector2(0.0, -10.0), drops)


func _get_loot_drops() -> Array:
	# Mặc định: quái xương thường
	return [
		{"id": "bone", "count": randi_range(1, 2), "chance": 1.0},
		{"id": _pick_common_extra(), "count": 1, "chance": 0.45},
	]


func _pick_common_extra() -> String:
	# Không rơi bình máu miễn phí ở hầm ngục — chỉ rơi nguyên liệu/thức ăn/xu để kinh doanh tại Quán Thuốc
	var pool: Array[String] = ["sun_flower", "desert_root", "scorpion_tail", "desert_jerky", "coin_pouch"]
	return pool[randi() % pool.size()]


func _spawn_moli() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	for i in range(randi_range(moli_drop_min, moli_drop_max)):
		var coin := MOLI_SCENE.instantiate() as Node2D
		coin.global_position = global_position + Vector2(randf_range(-6.0, 6.0), -12.0)
		p.add_child(coin)
		if coin.has_method("launch"):
			coin.launch(Vector2(randf_range(-68.0, 68.0), randf_range(-168.0, -108.0)))


func _update_hp_bar() -> void:
	if hp_bar_fill == null:
		return
	hp_bar_fill.size.x = 18.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)
