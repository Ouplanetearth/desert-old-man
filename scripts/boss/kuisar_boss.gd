extends CharacterBody2D

signal boss_intro_requested()
signal boss_phase2_requested()
signal boss_outro_requested()
signal boss_defeated(world_pos: Vector2)

@export var max_hp: int = 867 # +70% HP (510 * 1.7)
@export var arena_trigger_x: float = 590.0
@export var arena_min_x: float = 650.0
@export var arena_max_x: float = 1030.0
@export var floor_y: float = 208.0

const TEX_SLASH: Texture2D = preload("res://assets/pixel16/vfx/vfx_slash_4f.png")
const TEX_FLAME: Texture2D = preload("res://assets/pixel16/vfx/vfx_flame.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const FIRE_WAVE_SCRIPT: GDScript = preload("res://scripts/boss/boss_fire_wave.gd")

const DMG_DASH_SLASH: int = 14
const DMG_FIRE_WAVE: int = 12
const DMG_FLAME_PILLAR: int = 13

# Natural animation telegraph timings (no laser / red bar!)
const P1_RAISE_TIME: float = 0.14
const P1_CHARGE_TIME: float = 0.55
const P1_DASH_STANCE_TIME: float = 0.52
const P2_GATHER_TIME: float = 0.20
const P2_FLARE_TIME: float = 0.58
const P2_PILLAR_TELEGRAPH_TIME: float = 0.55

enum State {
	DORMANT, CUTSCENE, IDLE,
	P1_TELEGRAPH_CLEAVE, P1_CLEAVE,
	P1_TELEGRAPH_DASH, DASH_SLASH,
	P2_TELEGRAPH_WAVE, P2_WAVE,
	TELEGRAPH_P2, PILLAR_ERUPT,
	STAGGER, DEAD
}

var state: State = State.DORMANT
var hp: int = 867
var phase: int = 1
var is_dead: bool = false
var summon_unlocked: bool = false
var _invulnerable: bool = false
var _intro_played: bool = false
var _phase2_played: bool = false
var _outro_played: bool = false
var _facing: float = -1.0
var _time: float = 0.0
var _state_timer: float = 0.0
var _sub_timer: float = 0.0
var _flash_timer: float = 0.0
var _did_hit: bool = false
var _attack_toggle: int = 0
var _pillar_positions: Array[float] = []
var _pillar_markers: Array[Node2D] = []
var _player: Node2D = null
var _phase2_embers: CPUParticles2D = null

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var aura: Sprite2D = $AuraGlow


func _ready() -> void:
	add_to_group("enemy")
	z_index = 20
	reset_for_new_run()


func reset_for_new_run() -> void:
	hp = max_hp
	phase = 1
	state = State.DORMANT
	is_dead = false
	summon_unlocked = false
	visible = false
	collision_layer = 0
	collision_mask = 0
	_invulnerable = false
	_intro_played = false
	_phase2_played = false
	_outro_played = false
	_facing = -1.0
	_state_timer = 0.0
	_sub_timer = 0.0
	_flash_timer = 0.0
	_did_hit = false
	_attack_toggle = 0
	velocity = Vector2.ZERO
	_clear_all_hazards()
	_cleanup_phase2_embers()
	if anim != null:
		anim.modulate = Color.WHITE
		anim.flip_h = true
		anim.play("p1_idle")
		anim.position.y = -42.0
	if aura != null:
		aura.modulate = Color(1.0, 0.35, 0.25, 0.30)
		aura.scale = Vector2(1.95, 1.95)
	print("[KuisarBoss] reset_for_new_run: hidden until all enemies cleared, hp=", hp)


func reveal_after_summon() -> void:
	summon_unlocked = true
	visible = true
	set_collision_layer_value(3, true)
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	_facing = -1.0
	if anim != null:
		anim.flip_h = true
		anim.modulate = Color.WHITE
		anim.play("p1_idle")
	start_cutscene_pose()


func start_cutscene_pose() -> void:
	state = State.CUTSCENE
	_intro_played = true
	_facing = -1.0
	anim.flip_h = true
	anim.play("p1_charge")
	aura.modulate = Color(1.0, 0.25, 0.22, 0.50)
	_clear_all_hazards()


func enter_phase2_cutscene_pose() -> void:
	state = State.CUTSCENE
	_invulnerable = true
	_clear_all_hazards()
	anim.flip_h = _facing < 0.0
	anim.play("p2_flare")
	aura.modulate = Color(1.0, 0.16, 0.28, 0.72)
	_cleanup_phase2_embers()
	_phase2_embers = CPUParticles2D.new()
	_phase2_embers.position = Vector2(0.0, -28.0)
	_phase2_embers.texture = TEX_FF
	_phase2_embers.amount = 24
	_phase2_embers.lifetime = 1.2
	_phase2_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_phase2_embers.emission_rect_extents = Vector2(28.0, 26.0)
	_phase2_embers.direction = Vector2(0.0, -1.0)
	_phase2_embers.spread = 35.0
	_phase2_embers.gravity = Vector2(0.0, -36.0)
	_phase2_embers.initial_velocity_min = 24.0
	_phase2_embers.initial_velocity_max = 58.0
	_phase2_embers.scale_amount_min = 0.85
	_phase2_embers.scale_amount_max = 1.65
	_phase2_embers.color = Color(1.0, 0.34, 0.18, 0.95)
	_phase2_embers.z_index = 22
	add_child(_phase2_embers)


func _cleanup_phase2_embers() -> void:
	if _phase2_embers != null and is_instance_valid(_phase2_embers):
		_phase2_embers.queue_free()
	_phase2_embers = null


func finish_phase2_cutscene() -> void:
	_invulnerable = false
	_cleanup_phase2_embers()
	phase = 2
	state = State.IDLE
	_state_timer = 1.55
	anim.play("p2_idle")
	aura.modulate = Color(1.0, 0.18, 0.36, 0.48)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "boss_roar", 2.0, 0.05)
	GameState.boss_bar_slide_in.emit(hp, max_hp, phase)
	GameState.spawn_cinematic_explosion(get_parent(), global_position + Vector2(0.0, -18.0), floor_y, 1.15, Color(1.0, 0.36, 0.24, 0.24), 4.6)
	GameState.status_message.emit("HỎA DIỄM THỨC TỈNH!")


func activate_combat() -> void:
	if is_dead:
		return
	_invulnerable = false
	state = State.IDLE
	_state_timer = 1.65
	anim.play("p1_idle" if phase == 1 else "p2_idle")
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_boss_music"):
		mm.call("play_boss_music", 0.6, 0.0)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "boss_roar", 1.0, 0.05)
	GameState.boss_bar_slide_in.emit(hp, max_hp, phase)
	GameState.shake_camera(3.2, 0.22)


func play_evaporate_effect() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	_clear_all_hazards()
	_cleanup_phase2_embers()
	# Show dedicated cracked-evaporating eye frame (last frame of sheet_boss_attacks_hd.png)!
	_play("p2_evaporate")

	# Black smoke + crimson embers dissolving Boss skyward
	var smoke := CPUParticles2D.new()
	smoke.position = Vector2(0.0, -36.0)
	smoke.texture = TEX_GLOW
	smoke.amount = 22
	smoke.lifetime = 1.5
	smoke.one_shot = true
	smoke.explosiveness = 0.22
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(24.0, 28.0)
	smoke.direction = Vector2(0.0, -1.0)
	smoke.spread = 32.0
	smoke.gravity = Vector2(0.0, -28.0)
	smoke.initial_velocity_min = 18.0
	smoke.initial_velocity_max = 48.0
	smoke.scale_amount_min = 0.24
	smoke.scale_amount_max = 0.50
	smoke.color = Color(0.07, 0.05, 0.09, 0.88)
	add_child(smoke)

	var embers := CPUParticles2D.new()
	embers.position = Vector2(0.0, -36.0)
	embers.texture = TEX_FF
	embers.amount = 32
	embers.lifetime = 1.6
	embers.one_shot = true
	embers.explosiveness = 0.30
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(26.0, 30.0)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 48.0
	embers.gravity = Vector2(0.0, -34.0)
	embers.initial_velocity_min = 24.0
	embers.initial_velocity_max = 68.0
	embers.scale_amount_min = 0.85
	embers.scale_amount_max = 1.75
	embers.color = Color(1.0, 0.30, 0.16, 0.96)
	add_child(embers)

	GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position + Vector2(0, -44.0), false, 12.0, Color(2.4, 0.85, 0.55, 1.0))

	# Hold cracked evaporate frame briefly during Boss line, then dissolve upward smoothly
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(anim, "modulate", Color(2.2, 1.0, 0.75, 0.0), 1.85).set_delay(0.55)
	tw.tween_property(anim, "position:y", anim.position.y - 42.0, 1.85).set_delay(0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(aura, "modulate:a", 0.0, 1.4)


func finish_outro_cleanup() -> void:
	_clear_all_hazards()
	_cleanup_phase2_embers()
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("stop_boss_boost"):
		mm.call("stop_boss_boost", 0.8, -6.0)
	boss_defeated.emit(global_position)
	queue_free()


func _clear_all_hazards() -> void:
	_clear_markers()
	velocity.x = 0.0
	for grp in ["enemy_arrow", "boss_fire_wave"]:
		for n in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n):
				n.queue_free()


func _physics_process(delta: float) -> void:
	if not summon_unlocked:
		return
	_time += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if not is_dead:
		if _flash_timer > 0.0:
			_flash_timer -= delta
			anim.modulate = Color(2.6, 2.6, 2.6, 1.0)
		elif state == State.STAGGER:
			anim.modulate = Color(1.45, 1.32, 0.65, 1.0)
		else:
			anim.modulate = Color.WHITE

		var base_y: float = -42.0 if phase == 1 else -48.0
		anim.position.y = base_y + sin(_time * (2.0 if phase == 1 else 3.0)) * 3.0
		aura.position.y = anim.position.y
		var charging: bool = state in [State.P1_TELEGRAPH_CLEAVE, State.P1_TELEGRAPH_DASH, State.P2_TELEGRAPH_WAVE, State.TELEGRAPH_P2]
		var asc: float = (2.35 if charging else 1.95) + sin(_time * (8.0 if charging else 3.8)) * 0.16
		aura.scale = Vector2(asc, asc)
		aura.modulate.a = 0.56 if charging else (0.30 if phase == 1 else 0.44)
	else:
		return

	if state == State.CUTSCENE:
		return

	if state == State.DORMANT:
		if _player != null and is_instance_valid(_player) and _player.global_position.x >= arena_trigger_x:
			if not _intro_played:
				_intro_played = true
				print("[KuisarBoss] TRIGGER INTRO (player crossed arena_trigger_x)")
				boss_intro_requested.emit()
			else:
				activate_combat()
		return

	if GameState.cutscene_active:
		return

	match state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, 240.0 * delta)
			if _player != null and is_instance_valid(_player):
				_facing = 1.0 if _player.global_position.x >= global_position.x else -1.0
			anim.flip_h = _facing < 0.0
			_play("p1_idle" if phase == 1 else "p2_idle")
			_state_timer -= delta
			if _state_timer <= 0.0:
				_attack_toggle = (_attack_toggle + 1) % 2
				if phase == 1:
					if _attack_toggle == 0:
						state = State.P1_TELEGRAPH_CLEAVE
						_state_timer = P1_RAISE_TIME + P1_CHARGE_TIME
						_sub_timer = 0.0
						_play("p1_raise")
					else:
						state = State.P1_TELEGRAPH_DASH
						_state_timer = P1_DASH_STANCE_TIME
						_play("p1_dash_stance")
				else:
					if _attack_toggle == 0:
						state = State.P2_TELEGRAPH_WAVE
						_state_timer = P2_GATHER_TIME + P2_FLARE_TIME
						_sub_timer = 0.0
						_play("p2_gather")
					else:
						_start_pillar_telegraph()

		State.P1_TELEGRAPH_CLEAVE:
			velocity.x = 0.0
			_sub_timer += delta
			_state_timer -= delta
			if _sub_timer < P1_RAISE_TIME:
				_play("p1_raise")
			else:
				_play("p1_charge")
			if _state_timer <= 0.0:
				state = State.P1_CLEAVE
				_state_timer = 0.42
				_sub_timer = 0.0
				_did_hit = false
				velocity.x = _facing * 92.0
				_play("p1_cleave")
				var sfx_c := get_node_or_null("/root/SfxManager")
				if sfx_c != null and sfx_c.has_method("play_sfx"):
					sfx_c.call("play_sfx", "boss_roar", -1.0, 0.08)
				GameState.spawn_vfx(get_parent(), TEX_SLASH, 4, 48, 48, global_position + Vector2(_facing * 34.0, -30.0), _facing < 0.0, 16.0, Color(2.2, 0.55, 0.45, 1.0))

		State.P1_CLEAVE:
			_sub_timer += delta
			_state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
			if _sub_timer >= 0.16:
				_play("p1_slam")
				if _sub_timer < 0.19:
					var sfx_s := get_node_or_null("/root/SfxManager")
					if sfx_s != null and sfx_s.has_method("play_sfx"):
						sfx_s.call("play_sfx", "boss_slam")
					GameState.spawn_cinematic_explosion(get_parent(), global_position + Vector2(_facing * 26.0, -4.0), floor_y, 0.88, Color(1.0, 0.80, 0.62, 0.20), 4.0)
					GameState.spawn_dust(get_parent(), global_position + Vector2(_facing * 26.0, 0.0), _facing < 0.0)
			if not _did_hit and _player != null and is_instance_valid(_player):
				var d: Vector2 = _player.global_position - global_position
				if absf(d.x) <= 52.0 and absf(d.y) <= 54.0 and signf(d.x) == _facing:
					_did_hit = true
					if _player.has_method("take_damage"):
						_player.take_damage(DMG_DASH_SLASH, Vector2(_facing * 140.0, -86.0), self)
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.25

		State.P1_TELEGRAPH_DASH:
			velocity.x = 0.0
			_state_timer -= delta
			_play("p1_dash_stance")
			if _state_timer <= 0.0:
				state = State.DASH_SLASH
				_state_timer = 0.44
				_did_hit = false
				velocity.x = _facing * 218.0
				_play("p1_dash")
				var sfx_d := get_node_or_null("/root/SfxManager")
				if sfx_d != null and sfx_d.has_method("play_sfx"):
					sfx_d.call("play_sfx", "boss_roar", -1.5, 0.10)
				GameState.spawn_vfx(get_parent(), TEX_SLASH, 4, 48, 48, global_position + Vector2(_facing * 36.0, -32.0), _facing < 0.0, 16.0, Color(2.2, 0.55, 0.45, 1.0))

		State.DASH_SLASH:
			_state_timer -= delta
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
			if not _did_hit and _player != null and is_instance_valid(_player):
				var d: Vector2 = _player.global_position - global_position
				if absf(d.x) <= 44.0 and absf(d.y) <= 56.0:
					_did_hit = true
					if _player.has_method("take_damage"):
						_player.take_damage(DMG_DASH_SLASH, Vector2(_facing * 135.0, -84.0), self)
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.35

		State.P2_TELEGRAPH_WAVE:
			velocity.x = 0.0
			_sub_timer += delta
			_state_timer -= delta
			if _sub_timer < P2_GATHER_TIME:
				_play("p2_gather")
			else:
				_play("p2_flare")
			if _state_timer <= 0.0:
				state = State.P2_WAVE
				_state_timer = 0.48
				_play("p2_wave")
				_spawn_fire_wave()
				GameState.shake_camera(2.6, 0.14)

		State.P2_WAVE:
			_state_timer -= delta
			_play("p2_wave")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.35

		State.TELEGRAPH_P2:
			_sub_timer += delta
			_state_timer -= delta
			if _sub_timer < P2_GATHER_TIME:
				_play("p2_gather")
			else:
				_play("p2_flare")
			if _state_timer <= 0.0:
				_erupt_flame_pillars()

		State.PILLAR_ERUPT:
			_state_timer -= delta
			_play("p2_slam")
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 2.55

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			_play("p1_stagger" if phase == 1 else "p2_stagger")
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 1.35


func _play(nm: String) -> void:
	if anim.sprite_frames != null and anim.sprite_frames.has_animation(nm) and anim.animation != nm:
		anim.play(nm)


func _spawn_fire_wave() -> void:
	# Bắn từ tâm mắt Boss, bay theo hướng nhìn
	var start := global_position + Vector2(_facing * 20.0, -30.0)
	var dir := Vector2(_facing, 0.0)
	var wave := Area2D.new()
	wave.set_script(FIRE_WAVE_SCRIPT)
	wave.z_index = 22
	get_parent().add_child(wave)
	if wave.has_method("setup"):
		wave.setup(start, dir, DMG_FIRE_WAVE)


func _start_pillar_telegraph() -> void:
	state = State.TELEGRAPH_P2
	_state_timer = P2_GATHER_TIME + P2_PILLAR_TELEGRAPH_TIME
	_sub_timer = 0.0
	_play("p2_gather")
	_clear_markers()
	_pillar_positions.clear()
	var px: float = 820.0
	if _player != null and is_instance_valid(_player):
		px = clampf(_player.global_position.x, arena_min_x + 20.0, arena_max_x - 20.0)
	for off in [-68.0, 0.0, 68.0]:
		var tx: float = clampf(px + off, arena_min_x + 12.0, arena_max_x - 12.0)
		_pillar_positions.append(tx)

		# Natural rising ash/ember wisps on the floor (ZERO artificial red rectangles!)
		var marker := Node2D.new()
		marker.global_position = Vector2(tx, floor_y - 2.0)
		marker.z_index = 18

		var embers := CPUParticles2D.new()
		embers.texture = TEX_FF
		embers.amount = 14
		embers.lifetime = 0.55
		embers.preprocess = 0.1
		embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		embers.emission_rect_extents = Vector2(14.0, 2.0)
		embers.direction = Vector2(0.0, -1.0)
		embers.spread = 14.0
		embers.gravity = Vector2(0.0, -28.0)
		embers.initial_velocity_min = 24.0
		embers.initial_velocity_max = 52.0
		embers.scale_amount_min = 0.75
		embers.scale_amount_max = 1.35
		embers.color = Color(1.0, 0.45, 0.18, 0.90)
		marker.add_child(embers)

		get_parent().add_child(marker)
		_pillar_markers.append(marker)


func _erupt_flame_pillars() -> void:
	_clear_markers()
	state = State.PILLAR_ERUPT
	_state_timer = 0.56
	_play("p2_slam")
	if _pillar_positions.size() > 0:
		var sfx_p := get_node_or_null("/root/SfxManager")
		if sfx_p != null and sfx_p.has_method("play_sfx"):
			sfx_p.call("play_sfx", "boss_slam", 1.0)
		var mid_tx: float = _pillar_positions[int(_pillar_positions.size() / 2)]
		GameState.spawn_cinematic_explosion(get_parent(), Vector2(mid_tx, floor_y - 6.0), floor_y, 0.96, Color(1.0, 0.45, 0.28, 0.20), 4.2)
	for tx in _pillar_positions:
		GameState.spawn_vfx(get_parent(), TEX_FLAME, 5, 48, 52, Vector2(tx, floor_y - 25.0), false, 14.0, Color(2.0, 0.65, 0.95, 1.0))
		GameState.spawn_scorch_decal(get_parent(), Vector2(tx, floor_y - 1.0), Vector2(1.2, 0.50), Color(0.09, 0.04, 0.05, 0.72), 12.0)
		if _player != null and is_instance_valid(_player):
			if absf(_player.global_position.x - tx) <= 22.0 and _player.global_position.y >= floor_y - 60.0:
				if _player.has_method("take_damage"):
					var dir: float = signf(_player.global_position.x - tx)
					if dir == 0.0:
						dir = -1.0
					_player.take_damage(DMG_FLAME_PILLAR, Vector2(dir * 108.0, -98.0), self)


func _clear_markers() -> void:
	for m in _pillar_markers:
		if is_instance_valid(m):
			m.queue_free()
	_pillar_markers.clear()


func apply_stagger(duration: float = 1.2) -> void:
	if is_dead or _invulnerable:
		return
	state = State.STAGGER
	_state_timer = duration
	_did_hit = true
	_clear_all_hazards()
	velocity.x = -_facing * 85.0
	_play("p1_stagger" if phase == 1 else "p2_stagger")
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -88), "CHOÁNG!", Color(1.0, 0.9, 0.35), true)


func take_damage(amount: int, _knockback: Vector2) -> void:
	if not summon_unlocked or is_dead or _invulnerable or GameState.cutscene_active:
		return
	if state == State.DORMANT:
		if not _intro_played:
			_intro_played = true
			print("[KuisarBoss] TRIGGER INTRO (hit while dormant)")
			boss_intro_requested.emit()
			return
		activate_combat()
	var is_crit: bool = state == State.STAGGER
	var final_dmg: int = int(round(float(amount) * 1.5)) if is_crit else amount
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.09
	GameState.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0, -86),
		str(final_dmg),
		Color(1.0, 0.9, 0.25) if is_crit else Color(0.98, 0.98, 0.98),
		is_crit
	)
	GameState.boss_hp_changed.emit(true, hp, max_hp, phase)

	if phase == 1 and not _phase2_played and hp <= int(max_hp * 0.5) and hp > 0:
		_phase2_played = true
		_invulnerable = true
		_clear_all_hazards()
		print("[KuisarBoss] TRIGGER PHASE 2 (hp=", hp, "/", max_hp, ")")
		GameState.boss_hp_changed.emit(false, hp, max_hp, phase)
		boss_phase2_requested.emit()
	elif hp <= 0 and not _outro_played:
		_outro_played = true
		_invulnerable = true
		_clear_all_hazards()
		GameState.boss_hp_changed.emit(false, 0, max_hp, phase)
		boss_outro_requested.emit()
