extends CharacterBody2D

# Movement tuned crisp & weighty (~0.82x tempo) for 480x270 Low-Res 16-bit Metroidvania
const MAX_SPEED: float = 121.0
const ACCEL: float = 980.0
const FRICTION: float = 1220.0
const AIR_ACCEL: float = 780.0
const AIR_FRICTION: float = 240.0
const JUMP_VELOCITY: float = -268.0
const DOUBLE_JUMP_VELOCITY: float = -248.0
const GRAVITY: float = 740.0
const FALL_GRAVITY: float = 940.0
const MAX_FALL_SPEED: float = 340.0
const COYOTE_TIME: float = 0.1
const INPUT_BUFFER: float = 0.12
const JUMP_BUFFER: float = INPUT_BUFFER
const MAX_JUMPS: int = 2

# Dash (through enemies/Boss via disabling Layer 3 mask during i-frame)
const DASH_SPEED: float = 285.0
const DASH_DURATION: float = 0.17
const DASH_COOLDOWN: float = 0.8
const AFTERIMAGE_COUNT: int = 4

# Parry
const PARRY_WINDOW: float = 0.22
const PARRY_WHIFF_CD: float = 0.65
const PARRY_ENERGY_BONUS: float = 20.0
const PARRY_STAGGER_TIME: float = 1.2
const HURT_IFRAME: float = 0.65

# Stats
const MAX_HP: int = 100
const MAX_ENERGY: float = 50.0
const ENERGY_REGEN: float = 2.6
const MAX_POTIONS: int = 99
const POTION_HEAL: int = 35
const POTION_COOLDOWN: float = 0.5

# Skills
const SKILL1_COST: float = 15.0
const SKILL1_CD: float = 5.5
const SKILL2_COST: float = 25.0
const SKILL2_CD: float = 8.5
const SKILL3_COST: float = 20.0
const SKILL3_CD: float = 7.0
const SHIELD_DURATION: float = 3.0
const SHIELD_REFLECT_DMG: int = 20

const TEX_MOVE: Texture2D = preload("res://assets/pixel16/sprites/hero_move.png")
const TEX_ACT: Texture2D = preload("res://assets/pixel16/sprites/hero_act.png")
const TEX_SLASH: Texture2D = preload("res://assets/pixel16/vfx/vfx_slash_4f.png")
const TEX_WHIRL: Texture2D = preload("res://assets/pixel16/vfx/vfx_whirlwind.png")
const TEX_SHIELD: Texture2D = preload("res://assets/pixel16/vfx/vfx_shield.png")
const TEX_FLAME: Texture2D = preload("res://assets/pixel16/vfx/vfx_flame.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")
const TEX_PARRY: Texture2D = preload("res://assets/pixel16/vfx/parry_burst_2f.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")

const SPAWN_POS: Vector2 = Vector2(120.0, 206.0)

const SAND_WAVE_SCENE: PackedScene = preload("res://scenes/player/SandWave.tscn")
const AFTERIMAGE_SCRIPT: Script = preload("res://scripts/player/afterimage.gd")

var hp: int = MAX_HP
var energy: float = MAX_ENERGY
var potions: int = 0
var facing: float = 1.0
var cut_hold_air: bool = false

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _buf_attack: float = 0.0
var _buf_parry: float = 0.0
var _buf_potion: float = 0.0
var _jumps_left: int = MAX_JUMPS
var _was_on_floor: bool = true
var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir: float = 1.0
var _afterimage_timer: float = 0.0
var _afterimages_spawned: int = 0

var _parry_timer: float = 0.0
var _parry_cd_timer: float = 0.0
var _parry_ring: Sprite2D = null

var _attack_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _attack_hit_ids: Dictionary = {}
var _attack_hitbox_active: bool = false

var _cast_timer: float = 0.0
var _s1_cd_timer: float = 0.0
var _s2_cd_timer: float = 0.0
var _s3_cd_timer: float = 0.0
var _potion_cd_timer: float = 0.0

var _whirlwind_timer: float = 0.0
var _whirlwind_tick_timer: float = 0.0
var _whirlwind_ring: Line2D = null
var _shield_timer: float = 0.0
var _shield_vfx_timer: float = 0.0

var _hurt_timer: float = 0.0
var _invuln_timer: float = 0.0
var _cine_kb_timer: float = 0.0
var _dead: bool = false
var _death_seq_started: bool = false
var _death_seq_timer: float = 0.0
var _death_defeat_fired: bool = false
var _death_dim_rect: ColorRect = null
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.001
var _dust_cd: float = 0.0
var _drop_exceptions: Array = [] # Array of [Node, float remaining_time]
var sword_damage_mul: float = 1.0
var sword_buff_timer: float = 0.0
var void_resist_timer: float = 0.0

var _shadow: Sprite2D = null
var _ground_ray: RayCast2D = null
var _scale_tween: Tween = null
var _rot_tween: Tween = null
var _zoom_punch_tween: Tween = null
var _white_flash_timer: float = 0.0
var _slash_trail: Line2D = null
var _slash_trail_tween: Tween = null
var _dash_trail: Line2D = null
var _dash_trail_tween: Tween = null
var _dash_start_pos: Vector2 = Vector2.ZERO
var _parry_vignette: ColorRect = null
var _parry_vignette_tween: Tween = null
var _seen_level: int = 1
var _zoom_base: Vector2 = Vector2.ONE
var _zoom_punch_active: bool = false
var _dust_pool: Array[CPUParticles2D] = []
var _dust_pool_idx: int = 0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var melee_area: Area2D = $MeleeArea
@onready var whirlwind_area: Area2D = $WhirlwindArea
@onready var camera: Camera2D = $Camera2D
@onready var shadow: Sprite2D = $Shadow


func _ready() -> void:
	Engine.time_scale = 1.0
	GameState.reset_time_scale()
	add_to_group("player")
	visible = true
	z_index = 20
	# Collide with World (1) and Enemy/Boss (3) normally
	set_collision_mask_value(1, true)
	set_collision_mask_value(3, true)
	if anim.sprite_frames == null:
		anim.sprite_frames = _build_sprite_frames()
	anim.visible = true
	anim.modulate = Color(1, 1, 1, 1)
	anim.play("idle")
	melee_area.monitoring = false
	melee_area.body_entered.connect(_on_melee_body_entered)
	whirlwind_area.monitoring = false
	GameState.register_shake(_trigger_camera_shake)

	# Lightweight additive parry guard ring sprite (hidden until parry pressed)
	_parry_ring = Sprite2D.new()
	_parry_ring.texture = TEX_GLOW
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_parry_ring.material = add_m
	_parry_ring.modulate = Color(1.0, 0.88, 0.35, 0.82)
	_parry_ring.scale = Vector2(0.55, 0.95)
	_parry_ring.visible = false
	_parry_ring.z_index = 2
	add_child(_parry_ring)

	# Lớp 5: bóng đổ mềm dùng RayCast2D dò sàn dưới (càng cao càng nhỏ & mờ)
	_shadow = shadow
	if _shadow != null:
		_shadow.visible = true
		_shadow.modulate = Color(1.0, 1.0, 1.0, 0.42)
	_ground_ray = RayCast2D.new()
	_ground_ray.name = "GroundProbe"
	_ground_ray.position = Vector2(0.0, -2.0)
	_ground_ray.target_position = Vector2(0.0, 190.0)
	_ground_ray.collision_mask = 1
	_ground_ray.enabled = true
	add_child(_ground_ray)
	_seen_level = GameState.player_level
	if not GameState.level_up_triggered.is_connected(_on_level_up):
		GameState.level_up_triggered.connect(_on_level_up)

	var mhp: int = _get_max_hp()
	if GameState.carry_hp > 0:
		hp = clampi(GameState.carry_hp, 1, mhp)
		GameState.carry_hp = -1
	else:
		hp = mhp
	if GameState.carry_energy >= 0.0:
		energy = clampf(GameState.carry_energy, 0.0, MAX_ENERGY)
		GameState.carry_energy = -1.0
	GameState.carry_potions = -1
	_sync_potions_from_inventory()
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_changed") and not inv.is_connected("inventory_changed", _sync_potions_from_inventory):
		inv.connect("inventory_changed", _sync_potions_from_inventory)
	_emit_hud_stats()


func _add_frames(sf: SpriteFrames, anim_name: String, tex: Texture2D, idxs: Array, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for i in idxs:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(int(i) * 56, 0, 56, 40)
		sf.add_frame(anim_name, a)


func _build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_frames(sf, "idle", TEX_MOVE, [0], 2.0, true)
	_add_frames(sf, "run", TEX_MOVE, [1, 2, 3, 4], 9.0, true)
	_add_frames(sf, "jump", TEX_MOVE, [5], 6.0, false)
	_add_frames(sf, "fall", TEX_MOVE, [2], 6.0, false)
	_add_frames(sf, "dash", TEX_MOVE, [6], 8.0, false)
	_add_frames(sf, "atk1", TEX_ACT, [0], 10.0, false)
	_add_frames(sf, "atk2", TEX_ACT, [1], 10.0, false)
	_add_frames(sf, "atk3", TEX_ACT, [2], 10.0, false)
	_add_frames(sf, "cast", TEX_ACT, [3, 4], 10.0, false)
	return sf


func _process(_delta: float) -> void:
	# Input buffer 0.12s: bắt nút ngay ở _process(), tiêu thụ ở _physics_process().
	if _dead or _death_seq_started or GameState.cutscene_active:
		_buf_attack = 0.0
		_buf_parry = 0.0
		_buf_potion = 0.0
		_jump_buffer_timer = 0.0
		return
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = INPUT_BUFFER
	if Input.is_action_just_pressed("attack"):
		_buf_attack = INPUT_BUFFER
	if Input.is_action_just_pressed("parry"):
		_buf_parry = INPUT_BUFFER
	if Input.is_action_just_pressed("potion"):
		_buf_potion = INPUT_BUFFER


func _physics_process(delta: float) -> void:
	if _death_seq_started:
		_update_death_sequence(delta)
		return
	if _dead:
		return

	_handle_camera_shake(delta)

	if GameState.cutscene_active:
		if _zoom_punch_active:
			_cancel_zoom_punch(true)
		if _scale_tween != null and _scale_tween.is_valid():
			_scale_tween.kill()
		if _rot_tween != null and _rot_tween.is_valid():
			_rot_tween.kill()
		anim.scale = Vector2.ONE
		anim.rotation = 0.0
		if _cine_kb_timer > 0.0:
			_cine_kb_timer = maxf(0.0, _cine_kb_timer - delta)
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
			move_and_slide()
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
			if cut_hold_air:
				velocity.y = 0.0
			elif not is_on_floor():
				velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
			if not cut_hold_air:
				move_and_slide()
		if _parry_ring != null:
			_parry_ring.visible = false
		if anim.animation != ("fall" if _cine_kb_timer > 0.0 and not is_on_floor() else "idle"):
			anim.play("fall" if _cine_kb_timer > 0.0 and not is_on_floor() else "idle")
		return

	if _cine_kb_timer > 0.0:
		_cine_kb_timer = maxf(0.0, _cine_kb_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
		move_and_slide()
		_update_timers(delta)
		if anim.animation != ("jump" if velocity.y < 0.0 else ("fall" if not is_on_floor() else "idle")):
			anim.play("jump" if velocity.y < 0.0 else ("fall" if not is_on_floor() else "idle"))
		_emit_hud_stats()
		return

	_update_timers(delta)

	if energy < MAX_ENERGY:
		energy = minf(MAX_ENERGY, energy + ENERGY_REGEN * GameState.get_energy_regen_mult() * delta)

	if _buf_potion > 0.0 and _try_use_potion():
		_buf_potion = 0.0
	if _buf_parry > 0.0 and _try_parry():
		_buf_parry = 0.0
	if Input.is_action_just_pressed("skill_1"):
		_try_skill_sand_wave()
	if Input.is_action_just_pressed("skill_2"):
		_try_skill_whirlwind()
	if Input.is_action_just_pressed("skill_3"):
		_try_skill_sand_shield()
	if Input.is_action_just_pressed("dash"):
		_try_dash()
	if _buf_attack > 0.0 and _try_attack():
		_buf_attack = 0.0

	var move_dir: float = Input.get_axis("move_left", "move_right")
	if _dash_timer <= 0.0 and _hurt_timer <= 0.0 and move_dir != 0.0 and _attack_timer <= 0.0 and _parry_timer <= 0.0:
		facing = 1.0 if move_dir > 0.0 else -1.0

	var on_flr: bool = is_on_floor()
	if on_flr:
		if not _was_on_floor and velocity.y >= 0.0:
			_play_land_squash()
			_spawn_dust_burst(global_position, facing, false)
			_spawn_jump_streak()
			GameState.spawn_dust(get_parent(), global_position, facing < 0.0)
			_sfx("land")
		_coyote_timer = COYOTE_TIME
		_jumps_left = MAX_JUMPS
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_on_floor = on_flr

	_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if _dash_timer > 0.0:
		var spd: float = DASH_SPEED * (1.20 if GameState.has_dream_skill("shadow_step") else 1.0)
		velocity.x = _dash_dir * spd
		velocity.y = 0.0
		_afterimage_timer -= delta
		_update_dash_trail()
		if _afterimage_timer <= 0.0 and _afterimages_spawned < AFTERIMAGE_COUNT:
			_spawn_afterimage()
			_afterimages_spawned += 1
			_afterimage_timer = DASH_DURATION / float(AFTERIMAGE_COUNT)
	else:
		if not on_flr:
			var g: float = FALL_GRAVITY if velocity.y > 0.0 else GRAVITY
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + g * delta)

		if Input.is_action_just_released("jump") and velocity.y < -60.0:
			velocity.y *= 0.48

		if _jump_buffer_timer > 0.0 and _hurt_timer <= 0.0:
			# Down + Jump drops cleanly through one-way stone platforms!
			if Input.is_action_pressed("move_down") and on_flr and _try_drop_through_platform():
				_jump_buffer_timer = 0.0
				_coyote_timer = 0.0
			elif _coyote_timer > 0.0:
				velocity.y = JUMP_VELOCITY
				_jump_buffer_timer = 0.0
				_coyote_timer = 0.0
				_jumps_left = MAX_JUMPS - 1
				_play_jump_squash()
				_spawn_jump_streak()
				_spawn_dust_burst(global_position, facing, false)
				_sfx("jump")
			elif _jumps_left > 0:
				# Double Jump with dust puff!
				velocity.y = DOUBLE_JUMP_VELOCITY
				_jump_buffer_timer = 0.0
				_jumps_left -= 1
				_sfx("jump", -1.0, 0.12)
				_play_jump_squash()
				_spawn_jump_streak()
				_spawn_dust_burst(global_position + Vector2(0, 2), facing, true)
				GameState.spawn_dust(get_parent(), global_position + Vector2(0, 2), facing < 0.0)

		if _hurt_timer <= 0.0:
			var target_speed: float = move_dir * MAX_SPEED
			if (_attack_timer > 0.0 or _parry_timer > 0.0) and on_flr:
				target_speed *= 0.22
			var a: float = ACCEL if on_flr else AIR_ACCEL
			var f: float = FRICTION if on_flr else AIR_FRICTION
			if move_dir != 0.0:
				# Sharp turn dust puff
				if on_flr and _dust_cd <= 0.0 and move_dir * velocity.x < -38.0:
					GameState.spawn_dust(get_parent(), global_position, velocity.x > 0.0)
					_dust_cd = 0.28
				velocity.x = move_toward(velocity.x, target_speed, a * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, f * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.45 * delta)

	move_and_slide()
	_update_ground_shadow()
	_update_parry_vignette_state()

	# Safety latch: if player ever drops below the arena floor, recover cleanly to spawn!
	if global_position.y > 320.0:
		global_position = SPAWN_POS
		velocity = Vector2.ZERO
		if camera != null:
			camera.reset_smoothing()

	if _whirlwind_timer > 0.0:
		_whirlwind_timer -= delta
		_whirlwind_tick_timer -= delta
		_apply_whirlwind_pull(delta)
		if _whirlwind_ring != null and is_instance_valid(_whirlwind_ring):
			_whirlwind_ring.global_position = Vector2(global_position.x, global_position.y - 2.0)
			var pulse_sc: float = 1.0 + sin(Time.get_ticks_msec() * 0.028) * 0.06
			_whirlwind_ring.scale = Vector2(pulse_sc, pulse_sc)
		if _whirlwind_tick_timer <= 0.0:
			_whirlwind_tick_timer = 0.24
			_deal_whirlwind_damage()
		if _whirlwind_timer <= 0.0:
			whirlwind_area.monitoring = false
			if _whirlwind_ring != null and is_instance_valid(_whirlwind_ring):
				var tw_wr := _whirlwind_ring.create_tween()
				tw_wr.tween_property(_whirlwind_ring, "modulate:a", 0.0, 0.14)
				tw_wr.tween_callback(_whirlwind_ring.queue_free)
				_whirlwind_ring = null

	if _shield_timer > 0.0:
		_shield_vfx_timer -= delta
		if _shield_vfx_timer <= 0.0:
			_shield_vfx_timer = 0.36
			GameState.spawn_vfx(get_parent(), TEX_SHIELD, 5, 48, 48, global_position + Vector2(0, -15), false, 14.0, Color(1.9, 1.45, 0.65, 1.0), self, Vector2(0, -15))

	anim.flip_h = facing < 0.0
	melee_area.position = Vector2(facing * 20.0, -15.0)
	if _parry_ring != null:
		_parry_ring.visible = _parry_timer > 0.0
		_parry_ring.position = Vector2(facing * 12.0, -15.0)

	if _white_flash_timer > 0.0:
		anim.modulate = Color(2.6, 2.7, 2.9, 1.0)
	elif _invuln_timer > 0.0 and _dash_timer <= 0.0:
		anim.modulate = Color(1.2, 0.6, 0.6, 0.78) if int(_invuln_timer * 20.0) % 2 == 0 else Color.WHITE
	elif _dash_timer > 0.0:
		anim.modulate = Color(0.9, 1.4, 1.7, 1.0)
	elif _parry_timer > 0.0:
		anim.modulate = Color(1.4, 1.32, 0.85, 1.0)
	else:
		anim.modulate = Color.WHITE

	_update_animation()
	_emit_hud_stats()


func _update_timers(delta: float) -> void:
	# Input buffer song song: giữ nút 0.12s chờ hành động sẵn sàng.
	_buf_attack = maxf(0.0, _buf_attack - delta)
	_buf_parry = maxf(0.0, _buf_parry - delta)
	_buf_potion = maxf(0.0, _buf_potion - delta)
	_dust_cd = maxf(0.0, _dust_cd - delta)
	_white_flash_timer = maxf(0.0, _white_flash_timer - delta)
	if sword_buff_timer > 0.0:
		sword_buff_timer = maxf(0.0, sword_buff_timer - delta)
		if sword_buff_timer <= 0.0:
			sword_damage_mul = 1.0
			GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -40), "Hết hiệu lực đá mài", Color(0.9, 0.82, 0.55))
	if void_resist_timer > 0.0:
		void_resist_timer = maxf(0.0, void_resist_timer - delta)
		if void_resist_timer <= 0.0:
			GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -40), "Hết Kháng Hư Vô", Color(0.75, 0.58, 0.92))
	_parry_cd_timer = maxf(0.0, _parry_cd_timer - delta)
	# Expire temporary one-way platform drop-through exceptions
	for i in range(_drop_exceptions.size() - 1, -1, -1):
		var entry: Array = _drop_exceptions[i]
		var rem: float = float(entry[1]) - delta
		if rem <= 0.0:
			var plat := entry[0] as Node
			if plat != null and is_instance_valid(plat):
				remove_collision_exception_with(plat)
			_drop_exceptions.remove_at(i)
		else:
			entry[1] = rem
	if _parry_timer > 0.0:
		_parry_timer = maxf(0.0, _parry_timer - delta)
		if _parry_timer == 0.0:
			# Whiffed parry enters cooldown
			_parry_cd_timer = maxf(_parry_cd_timer, PARRY_WHIFF_CD)

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		if _dash_timer == 0.0:
			# Re-enable real enemy/Boss collision & push gently out if overlapping
			set_collision_mask_value(3, true)
			_push_out_of_enemies()
			_finish_dash_squash()
			_fade_dash_trail()
			_spawn_dust_burst(global_position, -_dash_dir, true)

	_dash_cd_timer = maxf(0.0, _dash_cd_timer - delta)
	_s1_cd_timer = maxf(0.0, _s1_cd_timer - delta)
	_s2_cd_timer = maxf(0.0, _s2_cd_timer - delta)
	_s3_cd_timer = maxf(0.0, _s3_cd_timer - delta)
	_potion_cd_timer = maxf(0.0, _potion_cd_timer - delta)
	_cast_timer = maxf(0.0, _cast_timer - delta)
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)

	if _shield_timer > 0.0:
		_shield_timer = maxf(0.0, _shield_timer - delta)
		if _shield_timer == 0.0:
			GameState.shield_state_changed.emit(false)

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		if _attack_timer <= 0.16 and _attack_timer >= 0.04:
			if not _attack_hitbox_active:
				_attack_hitbox_active = true
				melee_area.monitoring = true
				_check_melee_overlaps()
		elif _attack_hitbox_active:
			_attack_hitbox_active = false
			melee_area.monitoring = false

	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer == 0.0:
			_combo_step = 0


func _push_out_of_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == null or not is_instance_valid(node):
			continue
		var e := node as Node2D
		if e == null or e.get("is_dead") == true:
			continue
		var dx: float = global_position.x - e.global_position.x
		var dy: float = global_position.y - e.global_position.y
		var min_dx: float = 24.0 if e.name.contains("Kuisar") else 18.0
		if absf(dx) < min_dx and absf(dy) < 34.0:
			var push_dir: float = _dash_dir if dx == 0.0 else signf(dx)
			global_position.x = e.global_position.x + push_dir * min_dx


func _try_parry() -> bool:
	if _parry_cd_timer > 0.0 or _parry_timer > 0.0 or _dash_timer > 0.0 or _hurt_timer > 0.0:
		return false
	_parry_timer = PARRY_WINDOW
	_attack_timer = 0.0
	_attack_hitbox_active = false
	melee_area.monitoring = false
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -36), "ĐỠ!", Color(1.0, 0.9, 0.5))
	return true


func _spawn_slash_trail(col: Color) -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	if _slash_trail != null and is_instance_valid(_slash_trail):
		_slash_trail.queue_free()
	if _slash_trail_tween != null and _slash_trail_tween.is_valid():
		_slash_trail_tween.kill()
	var line := Line2D.new()
	line.width = 3.0
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = add_m
	var pts := PackedVector2Array([
		Vector2(-8.0 * facing, 2.0), Vector2(2.0 * facing, -9.0), Vector2(14.0 * facing, -11.0),
		Vector2(25.0 * facing, -6.0), Vector2(31.0 * facing, 3.0),
	])
	line.points = pts
	line.default_color = Color.WHITE
	line.modulate = col
	line.z_index = 21
	p.add_child(line)
	line.global_position = global_position + Vector2(0.0, -14.0)
	_slash_trail = line
	_slash_trail_tween = line.create_tween()
	_slash_trail_tween.set_ignore_time_scale(true)
	_slash_trail_tween.tween_property(line, "modulate:a", 0.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slash_trail_tween.tween_callback(func() -> void:
		if is_instance_valid(line):
			line.queue_free()
		if _slash_trail == line:
			_slash_trail = null
	)


func _zoom_punch(zoom_mult: float, out_duration: float = 0.12) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	if GameState.cutscene_active or _dead or _death_seq_started:
		return
	if _zoom_punch_active:
		_cancel_zoom_punch(true)
	_zoom_base = camera.zoom
	_zoom_punch_active = true
	var target_zoom := Vector2(_zoom_base.x * zoom_mult, _zoom_base.y * zoom_mult)
	_zoom_punch_tween = camera.create_tween()
	_zoom_punch_tween.set_ignore_time_scale(true)
	_zoom_punch_tween.set_parallel(true)
	_zoom_punch_tween.tween_property(camera, "zoom", target_zoom, 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_zoom_punch_tween.tween_property(camera, "zoom", _zoom_base, maxf(0.06, out_duration)).from(target_zoom).set_delay(0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_zoom_punch_tween.chain().tween_callback(func() -> void:
		_zoom_punch_active = false
		_zoom_punch_tween = null
	)


func _cancel_zoom_punch(restore: bool) -> void:
	if _zoom_punch_tween != null and _zoom_punch_tween.is_valid():
		_zoom_punch_tween.kill()
	_zoom_punch_tween = null
	if restore and _zoom_punch_active and camera != null and is_instance_valid(camera):
		camera.zoom = _zoom_base
	_zoom_punch_active = false


func _spawn_shock_ring(world_pos: Vector2, color: Color, start_radius: float, end_radius: float, duration: float, width: float = 2.0, ellipse_y: float = 1.0) -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var ring := Line2D.new()
	ring.width = width
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = add_m
	var pts := PackedVector2Array()
	var segs: int = 20
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a), sin(a) * ellipse_y))
	ring.points = pts
	ring.default_color = Color.WHITE
	ring.modulate = color
	ring.scale = Vector2(start_radius, start_radius)
	ring.z_index = 22
	p.add_child(ring)
	ring.global_position = world_pos
	var tw_ring := ring.create_tween().set_parallel(true)
	tw_ring.set_ignore_time_scale(true)
	tw_ring.tween_property(ring, "scale", Vector2(end_radius, end_radius), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_ring.tween_property(ring, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_ring.chain().tween_callback(func() -> void:
		if is_instance_valid(ring):
			ring.queue_free()
	)


func _spawn_flash_dot(world_pos: Vector2, color: Color, start_scale: float, end_scale: float, duration: float) -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var spr := Sprite2D.new()
	spr.texture = TEX_GLOW
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spr.material = add_m
	spr.modulate = color
	spr.scale = Vector2(start_scale, start_scale)
	spr.z_index = 23
	p.add_child(spr)
	spr.global_position = world_pos
	var tw_dot := spr.create_tween().set_parallel(true)
	tw_dot.set_ignore_time_scale(true)
	tw_dot.tween_property(spr, "scale", Vector2(end_scale, end_scale), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_dot.tween_property(spr, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_dot.chain().tween_callback(func() -> void:
		if is_instance_valid(spr):
			spr.queue_free()
	)


func _spawn_dash_trail() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	if _dash_trail != null and is_instance_valid(_dash_trail):
		_dash_trail.queue_free()
	if _dash_trail_tween != null and _dash_trail_tween.is_valid():
		_dash_trail_tween.kill()
	var line := Line2D.new()
	line.width = 3.2
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.55, 0.62))
	curve.add_point(Vector2(1.0, 0.12))
	line.width_curve = curve
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = add_m
	line.points = PackedVector2Array([Vector2(0.0, -12.0), Vector2(-facing * 2.0, -12.0)])
	line.default_color = Color.WHITE
	line.modulate = Color(0.86, 0.97, 1.0, 0.78)
	line.z_index = 19
	p.add_child(line)
	line.global_position = _dash_start_pos
	_dash_trail = line


func _update_dash_trail() -> void:
	if _dash_trail == null or not is_instance_valid(_dash_trail):
		return
	var tip: Vector2 = global_position - _dash_start_pos + Vector2(0.0, -12.0)
	_dash_trail.points = PackedVector2Array([Vector2(0.0, -12.0), tip])


func _fade_dash_trail() -> void:
	if _dash_trail == null or not is_instance_valid(_dash_trail):
		_dash_trail = null
		return
	var line: Line2D = _dash_trail
	_dash_trail = null
	if _dash_trail_tween != null and _dash_trail_tween.is_valid():
		_dash_trail_tween.kill()
	_dash_trail_tween = line.create_tween()
	_dash_trail_tween.set_ignore_time_scale(true)
	_dash_trail_tween.tween_property(line, "modulate:a", 0.0, 0.10)
	_dash_trail_tween.tween_callback(func() -> void:
		if is_instance_valid(line):
			line.queue_free()
	)


func _try_dash() -> void:
	if _dash_cd_timer > 0.0 or _dash_timer > 0.0 or _hurt_timer > 0.0:
		return
	var dir_input: float = Input.get_axis("move_left", "move_right")
	if dir_input != 0.0:
		facing = 1.0 if dir_input > 0.0 else -1.0
	_dash_dir = facing
	_dash_timer = DASH_DURATION
	_dash_cd_timer = DASH_COOLDOWN * GameState.get_dash_cooldown_mult() * (0.70 if GameState.has_dream_skill("shadow_step") else 1.0)
	_invuln_timer = maxf(_invuln_timer, DASH_DURATION + 0.05)
	_parry_timer = 0.0
	# Pass through enemies/Boss during dash i-frame!
	set_collision_mask_value(3, false)
	_sfx("dash")
	_dash_start_pos = global_position
	_white_flash_timer = 0.05
	# Frame đầu: ép người + nghiêng nhẹ theo hướng lướt
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	anim.scale = Vector2(1.25, 0.80)
	anim.rotation = 0.16 * facing
	_rot_tween = create_tween().set_parallel(true)
	_rot_tween.set_ignore_time_scale(true)
	_rot_tween.tween_property(anim, "scale", Vector2(1.08, 0.94), 0.10)
	_rot_tween.tween_property(anim, "rotation", 0.05 * facing, 0.10)
	_spawn_shock_ring(global_position + Vector2(0.0, -2.0), Color(0.75, 0.95, 1.0, 0.9), 5.0, 22.0, 0.22, 2.0, 0.45)
	_spawn_dash_trail()
	_spawn_dust_burst(global_position, -facing, true)
	GameState.spawn_projectile_sparks(get_parent(), global_position + Vector2(0.0, -12.0), Vector2(-facing, -0.35), Color(1.0, 0.95, 0.85, 0.95), 8)
	GameState.spawn_dust(get_parent(), global_position, facing < 0.0)
	_afterimages_spawned = 0
	_afterimage_timer = 0.0
	_spawn_afterimage()
	_afterimages_spawned = 1


func _spawn_afterimage() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var ghost := Sprite2D.new()
	ghost.set_script(AFTERIMAGE_SCRIPT)
	ghost.z_index = z_index - 1
	ghost.setup(TEX_MOVE, 7, 6, facing < 0.0, anim.global_position, Color(0.45, 0.92, 1.3, 0.55))
	p.add_child(ghost)
	anim.flip_h = facing < 0.0


func _try_attack() -> bool:
	if _attack_timer > 0.04 or _dash_timer > 0.0 or _hurt_timer > 0.0 or _whirlwind_timer > 0.0 or _parry_timer > 0.0:
		return false
	_combo_step = (_combo_step % 3) + 1
	_attack_timer = 0.24 if _combo_step < 3 else 0.30
	_combo_reset_timer = 0.62
	_attack_hit_ids.clear()
	_attack_hitbox_active = false
	velocity.x += facing * (22.0 if _combo_step < 3 else 40.0)
	_sfx("slash_%d" % _combo_step)
	var col: Color = Color(1.2, 1.5, 1.8, 1.0) if _combo_step < 3 else Color(1.8, 1.35, 0.8, 1.0)
	if GameState.has_dream_skill("azure_slash"):
		col = Color(0.55, 1.55, 2.1, 1.0)
	if _combo_step == 3 and GameState.has_dream_skill("sunset_lightning"):
		col = Color(2.2, 1.5, 0.55, 1.0)
	GameState.spawn_vfx(get_parent(), TEX_SLASH, 4, 48, 48, global_position + Vector2(facing * 18.0, -15.0), facing < 0.0, 18.0, col)
	return true


func _try_drop_through_platform() -> bool:
	var dropped: bool = false
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider() as Node
		if collider != null and collider.is_in_group("one_way_platform"):
			add_collision_exception_with(collider)
			_drop_exceptions.append([collider, 0.26])
			dropped = true
	if dropped:
		position.y += 2.0
		velocity.y = maxf(velocity.y, 48.0)
	return dropped


func _check_melee_overlaps() -> void:
	for body in melee_area.get_overlapping_bodies():
		_on_melee_body_entered(body)
	for area in melee_area.get_overlapping_areas():
		if area != null and is_instance_valid(area) and area.is_in_group("chest") and area.has_method("open_chest"):
			area.open_chest()


func _on_melee_body_entered(body: Node) -> void:
	if not _attack_hitbox_active or body == null or not is_instance_valid(body) or not body.is_in_group("enemy"):
		return
	var id: int = body.get_instance_id()
	if _attack_hit_ids.has(id):
		return
	_attack_hit_ids[id] = true
	var dmg: int = 16
	var kb: float = 90.0
	if _combo_step == 2:
		dmg = 22
		kb = 110.0
	elif _combo_step == 3:
		dmg = 32
		kb = 155.0
	dmg = int(round(float(dmg) * sword_damage_mul * GameState.get_sword_damage_mult()))
	if GameState.has_dream_skill("azure_slash"):
		dmg = int(round(float(dmg) * 1.25))
	if _combo_step == 3 and GameState.has_dream_skill("sunset_lightning"):
		dmg += 18
		GameState.spawn_projectile_sparks(get_parent(), body.global_position + Vector2(0, -18), Vector2.DOWN, Color(1.0, 0.82, 0.28, 1.0), 10)
	if body.has_method("take_damage"):
		body.take_damage(dmg, Vector2(facing * kb, -52.0))
		_sfx("hit_enemy")
		GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, body.global_position + Vector2(0, -14), false, 20.0, Color(2.1, 1.7, 0.85, 1.0))
		if GameState.has_dream_skill("void_lifesteal") and hp < _get_max_hp():
			var leech: int = maxi(1, int(round(float(dmg) * 0.10)))
			hp = mini(_get_max_hp(), hp + leech)
			GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -42), "+%d HP" % leech, Color(0.84, 0.50, 1.0))
		gain_energy(8.0)
		GameState.hitstop(0.04)
		GameState.shake_camera(2.2 if _combo_step < 3 else 3.6, 0.1)
		# Lớp game feel chém: micro zoom punch + vệt kiếm Line2D + tia lửa CPUParticles2D
		_zoom_punch(1.04, 0.12)
		var trail_col: Color = Color(1.2, 1.5, 1.8, 0.92) if _combo_step < 3 else Color(1.95, 1.42, 0.8, 0.95)
		if GameState.has_dream_skill("azure_slash"):
			trail_col = Color(0.55, 1.55, 2.1, 0.95)
		_spawn_slash_trail(trail_col)
		GameState.spawn_projectile_sparks(get_parent(), body.global_position + Vector2(0.0, -14.0), Vector2(facing, -0.35), Color(1.0, 0.82, 0.34, 0.98), 10)


func _try_skill_sand_wave() -> void:
	if _hurt_timer > 0.0 or _s1_cd_timer > 0.0:
		return
	if energy < SKILL1_COST:
		GameState.energy_insufficient.emit(1)
		return
	energy -= SKILL1_COST
	_s1_cd_timer = SKILL1_CD
	_cast_timer = 0.24
	var spawn_pt := Vector2(global_position.x + facing * 18.0, global_position.y - 20.0)
	var wave := SAND_WAVE_SCENE.instantiate() as Area2D
	get_parent().add_child(wave)
	if wave.has_method("setup"):
		# Slide Sand Wave flush along the floor!
		wave.setup(facing, spawn_pt)
	# Vòng chỉ thị phạm vi gọn sắc trên mặt sàn + chớp lóe đầu đòn 0.05s
	_sfx("shoot_wave")
	GameState.spawn_floor_range_ring(get_parent(), Vector2(global_position.x + facing * 24.0, global_position.y - 1.0), 30.0, 6.0, Color(1.0, 0.86, 0.40, 0.82), 0.36)
	GameState.spawn_muzzle_flash(get_parent(), spawn_pt + Vector2(0.0, 8.0), Color(1.0, 0.90, 0.48, 0.95), 0.80)
	GameState.shake_camera(2.2, 0.08)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "SÓNG CÁT!", Color(1.0, 0.86, 0.36))


func _try_skill_whirlwind() -> void:
	if _hurt_timer > 0.0 or _s2_cd_timer > 0.0:
		return
	if energy < SKILL2_COST:
		GameState.energy_insufficient.emit(2)
		return
	energy -= SKILL2_COST
	_s2_cd_timer = SKILL2_CD
	_whirlwind_timer = 0.45
	_whirlwind_tick_timer = 0.02
	whirlwind_area.monitoring = true
	# Vòng chỉ thị phạm vi Lốc Xoáy trên mặt sàn (Line2D mỏng sắc nét)
	if _whirlwind_ring != null and is_instance_valid(_whirlwind_ring):
		_whirlwind_ring.queue_free()
	_whirlwind_ring = Line2D.new()
	_whirlwind_ring.width = 1.5
	_whirlwind_ring.default_color = Color(0.55, 0.96, 1.0, 0.90)
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_whirlwind_ring.material = add_m
	_whirlwind_ring.z_index = 18
	var pts := PackedVector2Array()
	var segs: int = 24
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a) * 40.0, sin(a) * 9.0))
	_whirlwind_ring.points = pts
	_whirlwind_ring.global_position = Vector2(global_position.x, global_position.y - 2.0)
	get_parent().add_child(_whirlwind_ring)
	GameState.spawn_vfx(get_parent(), TEX_WHIRL, 5, 48, 48, global_position + Vector2(0, -16), false, 14.0, Color(1.5, 2.1, 2.4, 1.0), self, Vector2(0, -16))
	_sfx("skill_tornado")
	GameState.shake_camera(3.0, 0.16)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "LỐC XOÁY!", Color(0.55, 0.95, 1.0))


func _apply_whirlwind_pull(delta: float) -> void:
	var has_vt: bool = GameState.has_dream_skill("void_tornado")
	var pull_radius_x: float = 104.0 if has_vt else 76.0
	var pull_radius_y: float = 58.0 if has_vt else 48.0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == null or not is_instance_valid(node) or node.get("is_dead") == true:
			continue
		if node.is_in_group("void_tentacle") or node.name.contains("Kuisar"):
			continue
		var enemy := node as CharacterBody2D
		if enemy == null:
			continue
		var dx: float = global_position.x - enemy.global_position.x
		var dy: float = global_position.y - enemy.global_position.y
		if absf(dx) <= pull_radius_x and absf(dy) <= pull_radius_y and absf(dx) > 12.0:
			var pull_dir: float = signf(dx)
			enemy.velocity.x = lerpf(enemy.velocity.x, pull_dir * (165.0 if has_vt else 135.0), minf(1.0, delta * 9.0))
			enemy.global_position.x += pull_dir * (76.0 if has_vt else 58.0) * delta


func _deal_whirlwind_damage() -> void:
	var w_dmg: int = int(round(24.0 * GameState.get_tornado_damage_mult() * (1.40 if GameState.has_dream_skill("void_tornado") else 1.0)))
	for area in whirlwind_area.get_overlapping_areas():
		if area != null and is_instance_valid(area) and area.is_in_group("chest") and area.has_method("open_chest"):
			area.open_chest()
	for body in whirlwind_area.get_overlapping_bodies():
		if body == null or not is_instance_valid(body):
			continue
		if body.is_in_group("enemy") and body.has_method("take_damage"):
			var is_boss_like: bool = body.is_in_group("void_tentacle") or body.name.contains("Kuisar")
			var dir: float = signf(body.global_position.x - global_position.x)
			if dir == 0.0:
				dir = facing
			# Kéo quái thường nhẹ về tâm lốc để dễ dồn combo chém lan
			var kb: Vector2 = Vector2(dir * 75.0, -35.0) if is_boss_like else Vector2(-dir * 58.0, -48.0)
			body.take_damage(w_dmg, kb)
			GameState.spawn_vfx(get_parent(), TEX_FLAME, 5, 48, 52, body.global_position + Vector2(0, -14), false, 18.0, Color(2.2, 1.1, 0.9, 1.0))
			GameState.hitstop(0.035)
			GameState.shake_camera(2.4, 0.08)


func _try_skill_sand_shield() -> void:
	if _hurt_timer > 0.0 or _s3_cd_timer > 0.0:
		return
	if energy < SKILL3_COST:
		GameState.energy_insufficient.emit(3)
		return
	energy -= SKILL3_COST
	_s3_cd_timer = SKILL3_CD
	_shield_timer = SHIELD_DURATION + (1.5 if GameState.has_dream_skill("ancient_shield") else 0.0)
	_shield_vfx_timer = 0.0
	_cast_timer = 0.24
	_sfx("block_clang")
	GameState.shield_state_changed.emit(true)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "KHIÊN CÁT!", Color(1.0, 0.88, 0.42))


func _get_max_hp() -> int:
	return MAX_HP + GameState.get_bonus_max_hp()


func full_heal() -> void:
	# Chỉ hồi HP & Energy — TUYỆT ĐỐI không cấp bình máu miễn phí (phải mua ở Quán Thuốc)
	hp = _get_max_hp()
	energy = MAX_ENERGY
	_sync_potions_from_inventory()
	_emit_hud_stats()


func _sync_potions_from_inventory() -> void:
	var shop := get_node_or_null("/root/ShopManager")
	if shop != null and shop.has_method("get_player_hp_potion_count"):
		potions = int(shop.call("get_player_hp_potion_count"))
	else:
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("count_item"):
			potions = int(inv.call("count_item", "small_hp_potion"))
		else:
			potions = 0
	# Single Writer: mirror trong GameState chỉ ghi qua set_potions_snapshot().
	potions = GameState.set_potions_snapshot(potions)


func apply_cinematic_knockback(kb_vel: Vector2, duration: float = 0.45) -> void:
	# Hất tung / đẩy lùi thuần vật lý, TUYỆT ĐỐI 0 sát thương & không chớp đỏ!
	if _dead:
		return
	_cine_kb_timer = maxf(_cine_kb_timer, duration)
	_attack_timer = 0.0
	_attack_hitbox_active = false
	_dash_timer = 0.0
	_parry_timer = 0.0
	velocity = kb_vel
	GameState.spawn_dust(get_parent(), global_position, kb_vel.x < 0.0)


func grant_invuln(duration: float = 0.8) -> void:
	if _dead:
		return
	_invuln_timer = maxf(_invuln_timer, duration)


func _try_use_potion() -> bool:
	_sync_potions_from_inventory()
	if potions <= 0:
		GameState.status_message.emit("Hết bình máu! Hãy mua thêm ở Quán Thuốc.")
		_sfx("energy_low")
		return true
	var mhp: int = _get_max_hp()
	if _potion_cd_timer > 0.0 or hp >= mhp:
		return false
	var consumed: bool = GameState.consume_potion(1)
	if not consumed:
		GameState.status_message.emit("Hết bình máu! Hãy mua thêm ở Quán Thuốc.")
		return true
	_sync_potions_from_inventory()
	_potion_cd_timer = POTION_COOLDOWN
	var mhp_after: int = _get_max_hp()
	var heal_amount: int = int(round(float(POTION_HEAL) * GameState.get_potion_effect_mult()))
	var healed: int = mini(heal_amount, mhp_after - hp)
	hp += healed
	_sfx("heal_potion")
	# Chữ bay đúng bằng lượng thực hồi (không lệch với thanh máu).
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), GameState.cached_fmt("+", healed) + " HP", Color(0.45, 1.0, 0.55))
	_emit_hud_stats()
	return true


func gain_energy(amount: float, show_text: bool = false) -> void:
	energy = minf(MAX_ENERGY, energy + amount)
	GameState.energy_gained.emit()
	if show_text:
		GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -40), "+%dE" % int(amount), Color(0.45, 0.95, 1.0))


func trigger_parry_success(attacker: Node = null) -> void:
	_parry_timer = 0.0
	_parry_cd_timer = 0.0
	_invuln_timer = 0.35
	gain_energy(PARRY_ENERGY_BONUS, false)
	_sfx("parry_keng", 2.0, 0.04)
	# Lớp game feel parry: hit-stop ngắn + nháy trắng cả 2 + tia lửa/đốm sáng/vòng sóng + zoom + vignette + chữ
	GameState.hitstop(0.06)
	_white_flash_timer = 0.06
	if attacker != null and is_instance_valid(attacker):
		if attacker.has_method("flash_white"):
			attacker.call("flash_white", 0.06)
	GameState.shake_camera(4.8, 0.15)
	GameState.screen_flash_triggered.emit(Color(1.0, 0.94, 0.65, 0.35), 0.14)
	var parry_pos: Vector2 = global_position + Vector2(facing * 12.0, -16.0)
	GameState.spawn_vfx(get_parent(), TEX_PARRY, 2, 44, 44, parry_pos, false, 10.0, Color(2.4, 2.0, 0.95, 1.0))
	GameState.spawn_projectile_sparks(get_parent(), parry_pos, Vector2(facing, -0.4), Color(1.0, 0.94, 0.58, 1.0), 14)
	_spawn_flash_dot(parry_pos, Color(1.0, 0.92, 0.48, 0.95), 0.22, 1.15, 0.22)
	_spawn_shock_ring(parry_pos, Color(1.0, 0.9, 0.5, 0.92), 6.0, 30.0, 0.24, 2.4, 1.0)
	_zoom_punch(1.08, 0.14)
	_trigger_parry_vignette()
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -42), "PHẢN ĐÒN!", Color(1.0, 0.92, 0.28), true)
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("apply_stagger"):
		attacker.apply_stagger(PARRY_STAGGER_TIME)


func _ensure_parry_vignette() -> void:
	# Tắt vignette chữ nhật world-space (gây dải vàng/nâu lệch đáy). Dùng screen flash HUD thay thế.
	if _parry_vignette != null and is_instance_valid(_parry_vignette):
		_parry_vignette.visible = false
	_parry_vignette = null


func _trigger_parry_vignette() -> void:
	# Không tạo ColorRect world-space nữa để tránh lộ dải màu dưới đáy màn.
	return


func _update_parry_vignette_state() -> void:
	if _parry_vignette != null and is_instance_valid(_parry_vignette):
		_parry_vignette.visible = false
		_parry_vignette.queue_free()
		_parry_vignette = null


func take_damage(amount: int, knockback: Vector2, attacker: Node = null, source_name: String = "") -> void:
	if _dead or _invuln_timer > 0.0 or GameState.cutscene_active:
		return

	# PERFECT PARRY check!
	if _parry_timer > 0.0:
		trigger_parry_success(attacker)
		return

	var src: String = source_name
	if src == "":
		if attacker != null and is_instance_valid(attacker):
			var scr := attacker.get_script() as Script
			src = scr.resource_path.get_file() if scr != null else str(attacker.name)
		else:
			src = "environment"
	var hp_before: int = hp
	var final_dmg: int = amount
	if _shield_timer > 0.0:
		var sh_mul: float = 0.30 if GameState.has_dream_skill("ancient_shield") else 0.40
		final_dmg = maxi(1, int(round(float(amount) * sh_mul)))
		_sfx("block_clang")
		GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -40), "PHẢN ĐÒN!", Color(1.0, 0.86, 0.35), true)
		GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position + Vector2(0, -14), false, 20.0, Color(2.2, 1.8, 0.8, 1.0))
		if attacker != null and is_instance_valid(attacker) and attacker.has_method("take_damage"):
			var rdir: float = signf(attacker.global_position.x - global_position.x)
			if rdir == 0.0:
				rdir = facing
			attacker.take_damage(SHIELD_REFLECT_DMG, Vector2(rdir * 130.0, -56.0))

	if void_resist_timer > 0.0:
		final_dmg = maxi(1, int(round(float(final_dmg) * 0.65)))
	hp = maxi(0, hp - final_dmg)
	_hurt_timer = 0.18
	# Không bao giờ ghi đè i-frame dài hơn đang có; tối thiểu 0.6s.
	_invuln_timer = maxf(_invuln_timer, HURT_IFRAME)
	velocity = knockback
	_sfx("player_hurt")
	if GameState.debug_damage_log:
		print("[DMG] src=%s amt=%d hp=%d->%d pos=(%.1f,%.1f)" % [src, final_dmg, hp_before, hp, global_position.x, global_position.y])
	GameState.damage_vignette_triggered.emit()
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -34), GameState.cached_fmt("-", final_dmg), Color(1.0, 0.32, 0.32))
	GameState.shake_camera(3.4, 0.12)
	GameState.hitstop(0.04)
	if hp <= 0:
		hp = 0
		_dead = true
		_emit_hud_stats()
		# Ép HUD hiện 0/xxx ngay lập tức trước khi chạy anim chết
		GameState.stats_changed.emit(0, _get_max_hp(), energy, MAX_ENERGY, potions, MAX_POTIONS)
		var hud := get_tree().get_first_node_in_group("action_hud")
		if hud != null and hud.has_method("force_hp_zero"):
			hud.call("force_hp_zero", _get_max_hp())
		_start_death_sequence()
		return
	_emit_hud_stats()


func _update_animation() -> void:
	var target: String = "idle"
	if _dash_timer > 0.0:
		target = "dash"
	elif _cast_timer > 0.0 or _parry_timer > 0.0:
		target = "cast"
	elif _attack_timer > 0.0:
		target = "atk%d" % clampi(_combo_step, 1, 3)
	elif not is_on_floor():
		target = "jump" if velocity.y < 0.0 else "fall"
	elif absf(velocity.x) > 12.0:
		target = "run"
	if anim.animation != target:
		anim.play(target)


func _trigger_camera_shake(intensity: float, duration: float) -> void:
	var dur: float = maxf(0.01, duration)
	if intensity >= _shake_intensity or _shake_timer <= 0.0:
		_shake_intensity = maxf(_shake_intensity, intensity)
		_shake_timer = maxf(_shake_timer, dur)
		_shake_duration = maxf(_shake_timer, dur)


func _handle_camera_shake(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		# Giảm chấn mượt (damped shake)
		var damp: float = clampf(_shake_timer / maxf(0.001, _shake_duration), 0.0, 1.0)
		var cur_int: float = _shake_intensity * damp
		var raw_offset := Vector2(
			randf_range(-cur_int, cur_int),
			randf_range(-cur_int, cur_int)
		)
		camera.offset = _clamp_camera_offset(raw_offset)
		if _shake_timer == 0.0:
			_shake_intensity = 0.0
			camera.offset = Vector2.ZERO
	else:
		camera.offset = Vector2.ZERO


func _clamp_camera_offset(raw_offset: Vector2) -> Vector2:
	# Chặn offset rung để mép camera không vượt limit_left/right/top/bottom (không lộ nền nâu)
	if camera == null or not is_instance_valid(camera):
		return Vector2.ZERO
	if not camera.is_current():
		return raw_offset
	var vp: Viewport = camera.get_viewport()
	if vp == null:
		return raw_offset
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return raw_offset
	var z: Vector2 = camera.zoom
	if z.x <= 0.001:
		z.x = 1.0
	if z.y <= 0.001:
		z.y = 1.0
	var half_view := Vector2(vp_size.x * 0.5 / z.x, vp_size.y * 0.5 / z.y)
	var lo := Vector2(float(camera.limit_left) + half_view.x, float(camera.limit_top) + half_view.y)
	var hi := Vector2(float(camera.limit_right) - half_view.x, float(camera.limit_bottom) - half_view.y)
	var base_center: Vector2 = camera.get_screen_center_position() - camera.offset
	var out := Vector2.ZERO
	if lo.x <= hi.x:
		out.x = clampf(base_center.x + raw_offset.x, lo.x, hi.x) - base_center.x
	else:
		out.x = 0.0
	if lo.y <= hi.y:
		out.y = clampf(base_center.y + raw_offset.y, lo.y, hi.y) - base_center.y
	else:
		out.y = 0.0
	return out


func _play_jump_squash() -> void:
	if anim == null:
		return
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	anim.scale = Vector2.ONE
	_scale_tween = create_tween()
	_scale_tween.set_ignore_time_scale(true)
	_scale_tween.tween_property(anim, "scale", Vector2(1.10, 0.84), 0.04)
	_scale_tween.tween_property(anim, "scale", Vector2(0.84, 1.22), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _play_land_squash() -> void:
	if anim == null:
		return
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	anim.rotation = 0.0
	anim.scale = Vector2(1.22, 0.78)
	_scale_tween = create_tween()
	_scale_tween.set_ignore_time_scale(true)
	_scale_tween.tween_property(anim, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_dash_squash() -> void:
	if anim == null:
		return
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	anim.rotation = 0.0
	# Dừng gắt: ép người về trước rồi bật về
	anim.scale = Vector2(1.20, 0.82)
	_scale_tween = create_tween()
	_scale_tween.set_ignore_time_scale(true)
	_scale_tween.tween_property(anim, "scale", Vector2(0.94, 1.06), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(anim, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_jump_streak() -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var line := Line2D.new()
	line.width = 2.0
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = add_m
	line.points = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 7.0), Vector2(0.0, 14.0)])
	line.default_color = Color.WHITE
	line.modulate = Color(0.86, 0.94, 1.0, 0.5)
	line.z_index = 19
	p.add_child(line)
	line.global_position = global_position + Vector2(-facing * 2.0, -6.0)
	var tw_streak := line.create_tween()
	tw_streak.set_ignore_time_scale(true)
	tw_streak.tween_property(line, "modulate:a", 0.0, 0.18)
	tw_streak.parallel().tween_property(line, "position:y", line.position.y + 8.0, 0.18)
	tw_streak.tween_callback(func() -> void:
		if is_instance_valid(line):
			line.queue_free()
	)


func _spawn_dust_burst(world_pos: Vector2, dir_x: float, strong: bool = false) -> void:
	var p := get_parent()
	if p == null or not is_instance_valid(p):
		return
	var part: CPUParticles2D = null
	if _dust_pool.size() < 6:
		part = CPUParticles2D.new()
		part.texture = TEX_FF
		part.one_shot = true
		part.emitting = false
		part.z_index = 19
		p.add_child(part)
		_dust_pool.append(part)
	else:
		part = _dust_pool[_dust_pool_idx % _dust_pool.size()]
		_dust_pool_idx += 1
	if part == null or not is_instance_valid(part):
		return
	if part.get_parent() != p:
		var old_p := part.get_parent()
		if old_p != null:
			old_p.remove_child(part)
		p.add_child(part)
	part.global_position = world_pos + Vector2(0.0, -2.0)
	part.amount = 9 if strong else 6
	part.lifetime = 0.34
	part.explosiveness = 0.9
	part.direction = Vector2(signf(dir_x if dir_x != 0.0 else 1.0) * 0.35, -0.9).normalized()
	part.spread = 55.0
	part.gravity = Vector2(0.0, 46.0)
	part.initial_velocity_min = 10.0
	part.initial_velocity_max = 28.0
	part.scale_amount_min = 0.9
	part.scale_amount_max = 1.8
	part.color = Color(0.86, 0.78, 0.58, 0.55)
	part.restart()
	part.emitting = true


func _update_ground_shadow() -> void:
	if _shadow == null or not is_instance_valid(_shadow):
		return
	var ground_y: float = global_position.y
	if _ground_ray != null and is_instance_valid(_ground_ray):
		_ground_ray.force_raycast_update()
		if _ground_ray.is_colliding():
			ground_y = _ground_ray.get_collision_point().y
	var height: float = clampf(ground_y - global_position.y, 0.0, 190.0)
	_shadow.position = Vector2(0.0, height - 1.0)
	var sc: float = clampf(1.0 - height / 150.0, 0.30, 1.0)
	_shadow.scale = Vector2(sc, sc)
	var a: float = lerpf(0.55, 0.08, clampf(height / 96.0, 0.0, 1.0))
	_shadow.modulate = Color(1.0, 1.0, 1.0, a)


func _on_level_up(level: int, _bonuses: Array[String]) -> void:
	var gained: int = level - _seen_level
	if gained <= 0:
		_seen_level = level
		return
	_seen_level = level
	hp = mini(_get_max_hp(), hp + 5 * gained)
	_emit_hud_stats()


func heal_hp_flat(amount: int) -> bool:
	var mhp: int = _get_max_hp()
	if hp >= mhp:
		GameState.status_message.emit("Máu đã đầy rồi.")
		return false
	var prev: int = hp
	var boosted: int = int(round(float(amount) * GameState.get_potion_effect_mult()))
	hp = mini(mhp, hp + boosted)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "+%d HP" % (hp - prev), Color(0.45, 1.0, 0.55))
	_emit_hud_stats()
	return true


func heal_energy_flat(amount: float) -> bool:
	if energy >= MAX_ENERGY - 0.01:
		GameState.status_message.emit("Tinh lực đã đầy rồi.")
		return false
	var prev: float = energy
	energy = minf(MAX_ENERGY, energy + amount)
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -38), "+%d Năng lượng" % int(round(energy - prev)), Color(0.45, 0.95, 1.0))
	_emit_hud_stats()
	return true


func apply_sword_buff(multiplier: float, duration: float) -> void:
	sword_damage_mul = maxf(sword_damage_mul, multiplier)
	sword_buff_timer = maxf(sword_buff_timer, duration)
	GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position + Vector2(0, -14), false, 18.0, Color(1.8, 1.4, 0.6, 1.0))
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -42), "Kiếm sắc hơn! (+%d%%)" % int(round((multiplier - 1.0) * 100.0)), Color(1.0, 0.88, 0.42), true)


func apply_void_resist(duration: float) -> void:
	void_resist_timer = maxf(void_resist_timer, duration)
	GameState.spawn_vfx(get_parent(), TEX_SHIELD, 5, 48, 48, global_position + Vector2(0, -15), false, 14.0, Color(1.6, 0.85, 2.1, 1.0), self, Vector2(0, -15))
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -42), "Kháng Hư Vô! (-35%% DM)", Color(0.84, 0.56, 1.0), true)


func clear_debuffs() -> void:
	_hurt_timer = 0.0
	_emit_hud_stats()


func _emit_hud_stats() -> void:
	GameState.apply_player_hp(hp, _get_max_hp())
	GameState.stats_changed.emit(hp, _get_max_hp(), energy, MAX_ENERGY, potions, MAX_POTIONS)
	GameState.cooldowns_changed.emit(
		clampf(_dash_cd_timer / DASH_COOLDOWN, 0.0, 1.0),
		clampf(_s1_cd_timer / SKILL1_CD, 0.0, 1.0),
		clampf(_s2_cd_timer / SKILL2_CD, 0.0, 1.0),
		clampf(_s3_cd_timer / SKILL3_CD, 0.0, 1.0),
		clampf(_parry_cd_timer / PARRY_WHIFF_CD, 0.0, 1.0),
		energy
	)
	GameState.cooldown_seconds_changed.emit(
		_dash_cd_timer,
		_s1_cd_timer,
		_s2_cd_timer,
		_s3_cd_timer,
		_parry_cd_timer
	)


func _sfx(id: String, volume_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", id, volume_db, pitch_jitter)


func _start_death_sequence() -> void:
	if _death_seq_started:
		return
	_death_seq_started = true
	_death_seq_timer = 0.0
	_death_defeat_fired = false
	_cancel_zoom_punch(true)
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	anim.scale = Vector2.ONE
	anim.rotation = 0.0
	if _parry_vignette != null and is_instance_valid(_parry_vignette):
		_parry_vignette.visible = false
	if _dash_trail != null and is_instance_valid(_dash_trail):
		_fade_dash_trail()
	# Khoá input/chuyển động, giữ trên màn (không pause tree)
	velocity = Vector2.ZERO
	_hurt_timer = 0.0
	_attack_timer = 0.0
	_cast_timer = 0.0
	_dash_timer = 0.0
	_parry_timer = 0.0
	_whirlwind_timer = 0.0
	_shield_timer = 0.0
	_invuln_timer = 999.0
	melee_area.monitoring = false
	whirlwind_area.monitoring = false
	if _parry_ring != null:
		_parry_ring.visible = false
	anim.modulate = Color.WHITE

	# Phát anim chết 4 frame (2x2), 5fps, không loop, giữ flip_h
	var sf := anim.sprite_frames
	if sf == null:
		sf = SpriteFrames.new()
		anim.sprite_frames = sf
	if sf.has_animation("death"):
		sf.remove_animation("death")
	sf.add_animation("death")
	sf.set_animation_speed("death", 5.0)
	sf.set_animation_loop("death", false)
	var tex: Texture2D = load("res://assets/dark_sheets/anim_oldman_death_4f.png") as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path("res://assets/dark_sheets/anim_oldman_death_4f.png")
		if FileAccess.file_exists(abs_p):
			var im := Image.load_from_file(abs_p)
			if im != null and im.get_width() > 0:
				tex = ImageTexture.create_from_image(im)
	if tex != null:
		# 4 frame 2x2, mỗi frame 64x64 (sheet 128x128)
		for row in range(2):
			for col in range(2):
				var a := AtlasTexture.new()
				a.atlas = tex
				a.region = Rect2(col * 64, row * 64, 64, 64)
				sf.add_frame("death", a)
	anim.play("death")
	# Đảm bảo giữ nguyên hướng hiện tại
	anim.flip_h = facing < 0.0

	# Zoom camera mượt vào Ông Lão gục xuống + phủ tối dần
	var cam: Camera2D = camera
	if cam != null and is_instance_valid(cam):
		# Tính vị trí world focus đúng tâm người chơi
		var focus_pos := global_position + Vector2(0.0, -10.0)
		GameState.focus_camera(cam, focus_pos, 1.75, 0.75, self)

	# Lớp phủ tối dần nhẹ
	var layer := CanvasLayer.new()
	layer.name = "DeathDimLayer"
	layer.layer = 0
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene.add_child(layer)
	_death_dim_rect = ColorRect.new()
	_death_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_dim_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_death_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_death_dim_rect)
	var tw := _death_dim_rect.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_death_dim_rect, "color:a", 0.45, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _update_death_sequence(delta: float) -> void:
	# Cho rơi nhẹ về sàn rồi đứng yên ở frame cuối
	if not is_on_floor():
		velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
		velocity.x = 0.0
		move_and_slide()
	else:
		velocity = Vector2.ZERO
	# Giữ anim chết ở frame cuối khi đã phát xong
	if anim != null:
		anim.flip_h = facing < 0.0
		if anim.sprite_frames != null and anim.sprite_frames.has_animation("death"):
			if anim.animation != "death":
				anim.play("death")
			# Khi chạy hết 4 frame, giữ frame cuối
			if not anim.is_playing():
				anim.frame = maxi(0, anim.sprite_frames.get_frame_count("death") - 1)
	_death_seq_timer += delta
	if (not _death_defeat_fired) and _death_seq_timer >= 1.0:
		_death_defeat_fired = true
		GameState.defeat_triggered.emit(GameState.moli)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	GameState.reset_time_scale()
	# Gỡ listener tới Autoload để không còn callback ma khi CHƠI LẠI.
	if GameState.level_up_triggered.is_connected(_on_level_up):
		GameState.level_up_triggered.disconnect(_on_level_up)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_changed") and inv.is_connected("inventory_changed", _sync_potions_from_inventory):
		inv.disconnect("inventory_changed", _sync_potions_from_inventory)
	for tw in [_scale_tween, _rot_tween, _zoom_punch_tween, _slash_trail_tween, _dash_trail_tween, _parry_vignette_tween]:
		if tw != null and is_instance_valid(tw):
			tw.kill()
	_scale_tween = null
	_rot_tween = null
	_zoom_punch_tween = null
	_slash_trail_tween = null
	_dash_trail_tween = null
	_parry_vignette_tween = null
