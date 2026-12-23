extends Node2D

const ARENA_W: float = 640.0
const FLOOR_Y: float = 216.0
const EYE_BASE_POS: Vector2 = Vector2(320.0, 108.0)
const BOSS_MAX_HP: int = 952 # +70% HP (560 * 1.7)

const TEX_SKY: Texture2D = preload("res://assets/pixel16/bg/night_sky.png")
const TEX_BRIDGE: Texture2D = preload("res://assets/pixel16/env/void_bridge.png")
const TEX_BRIDGE_GLOW: Texture2D = preload("res://assets/pixel16/env/void_bridge_glow.png")
const TEX_PILLAR: Texture2D = preload("res://assets/pixel16/env/void_pillar.png")
const TEX_PILLAR_GLOW: Texture2D = preload("res://assets/pixel16/env/void_pillar_glow.png")
const TEX_BRAZIER_BASE: Texture2D = preload("res://assets/pixel16/env/void_brazier_base.png")
const TEX_BRAZIER_FLAME: Texture2D = preload("res://assets/pixel16/env/void_brazier_flame.png")
const TEX_ISLAND: Texture2D = preload("res://assets/pixel16/env/void_island.png")
const TEX_STEPS: Texture2D = preload("res://assets/pixel16/env/void_steps.png")

const EYE_FRAMES: SpriteFrames = preload("res://assets/pixel16/frames/eye_boss_frames.tres")
const TEX_PUPIL: Texture2D = preload("res://assets/pixel16/sprites/eye_boss_pupil.png")
const TEX_OLDMAN_THROWN: Texture2D = preload("res://assets/pixel16/sprites/oldman_thrown_8f.png")
const TEX_PORTAL_8F: Texture2D = preload("res://assets/pixel16/vfx/void_portal_8f.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_DUST: Texture2D = preload("res://assets/pixel16/vfx/dust_puff_2f.png")

const EYE_OUTER_RADIUS: float = 220.0
const EYE_INNER_RADIUS: float = 9.0
const EYE_INNER_SCALE_Y: float = 0.56
const EYE_BASE_SCALE: Vector2 = Vector2(1.04, 1.04)

const TENTACLE_SCRIPT: GDScript = preload("res://scripts/boss/boss_tentacle.gd")
const SKY_ATTACK_SCRIPT: GDScript = preload("res://scripts/boss/void_sky_attack.gd")

@onready var player: CharacterBody2D = $Player
@onready var cutscene: CanvasLayer = $BossIntroCutscene
@onready var backdrop_root: Node2D = $Backdrop
@onready var fx_root: Node2D = $CombatFX

var _add_mat: CanvasItemMaterial = null
var _sky_flash_rect: Sprite2D = null
var _lightning_timer: float = 3.2
var _lightning_busy: bool = false
var _lightning_calmed: bool = false

var _eye_root: Node2D = null
var _eye_anim: AnimatedSprite2D = null
var _eye_pupil: Sprite2D = null
var _eye_aura: Sprite2D = null
var _heartbeat_glows: Array[Sprite2D] = []
var _brazier_flames: Array[Dictionary] = []
var _islands: Array[Dictionary] = []

var _boss_hp: int = BOSS_MAX_HP
var _boss_phase: int = 1
var _boss_dead: bool = false
var _combat_active: bool = false
var _phase2_busy: bool = false
var _eye_hurt_timer: float = 0.0
var _wave_busy: bool = false
var _wave_index: int = 0
var _active_tentacles: Array[Node2D] = []
var _time: float = 0.0
var _blink_timer: float = 3.2
var _is_blinking: bool = false


func _ready() -> void:
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	GameState.current_boss_title = "MẮT HƯ VÔ - THUỘC HẠ CỦA KUISAR"
	GameState.current_boss_title_p2 = "MẮT HƯ VÔ - CUỒNG NỘ"
	GameState.current_defeat_message = "Mắt Hư Vô vẫn đang dõi theo... đứng dậy và thử lại!"
	GameState.clear_scorch_pool()
	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, _boss_hp, BOSS_MAX_HP, _boss_phase)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_boss_music"):
		mm.call("play_boss_music", 0.6, 0.0)

	_build_void_backdrop()
	_build_giant_eye_boss()

	# Giữ nguyên HP/Energy/Thuốc thực tế mang từ Chương I & Quán Thuốc (KHÔNG cấp thuốc miễn phí!)
	if player != null:
		GameState.carry_potions = -1
		if player.has_method("_sync_potions_from_inventory"):
			player.call("_sync_potions_from_inventory")
		player.global_position = Vector2(210.0, FLOOR_Y - 140.0)
		player.set("cut_hold_air", true)
		player.z_index = 20
		if player.has_node("AnimatedSprite2D"):
			(player.get_node("AnimatedSprite2D") as CanvasItem).visible = false
		if player.has_node("Shadow"):
			(player.get_node("Shadow") as CanvasItem).visible = false
		if player.has_node("HeroGlow"):
			(player.get_node("HeroGlow") as CanvasItem).visible = false
		if player.has_node("Camera2D"):
			var cam := player.get_node("Camera2D") as Camera2D
			cam.enabled = true
			cam.limit_left = 0
			cam.limit_right = int(ARENA_W)
			cam.limit_top = 0
			cam.limit_bottom = 270
			cam.zoom = Vector2(1.0, 1.0)
			cam.position = Vector2(0.0, -34.0)
			cam.position_smoothing_enabled = false
			cam.reset_smoothing()

	# Keep Letterbox ON instantly across Void Portal transition
	if cutscene != null and cutscene.has_method("pull_letterbox_instant"):
		cutscene.pull_letterbox_instant()

	call_deferred("_play_arena_arrival_cinematic")


func _build_void_backdrop() -> void:
	# 1. Oversized crimson-black tiled sky (never exposes black edges!)
	for gx in range(-1, 3):
		var sky := Sprite2D.new()
		sky.texture = TEX_SKY
		sky.position = Vector2(gx * 480.0 + 240.0, 135.0)
		sky.scale = Vector2(1.05, 1.35)
		sky.modulate = Color(0.32, 0.06, 0.10, 1.0)
		sky.z_index = -30
		backdrop_root.add_child(sky)

	# 2. Sky lightning flash glow strictly behind the Giant Eye
	_sky_flash_rect = Sprite2D.new()
	_sky_flash_rect.texture = TEX_GLOW
	_sky_flash_rect.material = _add_mat
	_sky_flash_rect.position = Vector2(ARENA_W * 0.5, 96.0)
	_sky_flash_rect.scale = Vector2(14.0, 6.2)
	_sky_flash_rect.modulate = Color(0.95, 0.16, 0.22, 0.0)
	_sky_flash_rect.z_index = -24
	backdrop_root.add_child(_sky_flash_rect)

	# 3. Floating obsidian islands bobbing gently on sine waves
	var island_specs := [
		[Vector2(102.0, 92.0), 0.72, 0.9, 0.0],
		[Vector2(542.0, 86.0), 0.76, 0.85, 2.1],
		[Vector2(174.0, 146.0), 0.48, 1.15, 4.2],
		[Vector2(472.0, 150.0), 0.46, 1.10, 1.1],
	]
	for sp in island_specs:
		var isl := Sprite2D.new()
		isl.texture = TEX_ISLAND
		isl.position = sp[0]
		var sc: float = sp[1]
		isl.scale = Vector2(sc, sc)
		isl.modulate = Color(0.68, 0.52, 0.62, 1.0)
		isl.z_index = -18
		backdrop_root.add_child(isl)
		_islands.append({"node": isl, "base_y": (sp[0] as Vector2).y, "spd": float(sp[2]), "phase": float(sp[3])})

	# 4. Obsidian cracked stone bridge spanning seamlessly across full 640px floor!
	# (Exact bridge deck top edge sits at local y=-34.5; FLOOR_Y + 32.0 aligns Hero boots flush!)
	for bx in [160.0, 480.0]:
		var br := Sprite2D.new()
		br.texture = TEX_BRIDGE
		br.position = Vector2(bx, FLOOR_Y + 32.0)
		br.z_index = -4
		backdrop_root.add_child(br)

		var br_g := Sprite2D.new()
		br_g.texture = TEX_BRIDGE_GLOW
		br_g.material = _add_mat
		br_g.position = Vector2(bx, FLOOR_Y + 32.0)
		br_g.modulate = Color(1.4, 0.30, 0.24, 0.55)
		br_g.z_index = -3
		backdrop_root.add_child(br_g)
		_heartbeat_glows.append(br_g)

	# 5. Low altar stone steps centered cleanly over bridge join under the Giant Eye
	var steps := Sprite2D.new()
	steps.texture = TEX_STEPS
	steps.position = Vector2(ARENA_W * 0.5, FLOOR_Y + 12.0)
	steps.scale = Vector2(1.28, 1.0)
	steps.z_index = -2
	backdrop_root.add_child(steps)

	# 6. Flanking broken rune pillars with heartbeat-pulsing red runes
	for px in [86.0, 554.0]:
		var pl := Sprite2D.new()
		pl.texture = TEX_PILLAR
		pl.position = Vector2(px, FLOOR_Y - 56.0)
		pl.flip_h = px > ARENA_W * 0.5
		pl.z_index = -6
		backdrop_root.add_child(pl)

		var pl_g := Sprite2D.new()
		pl_g.texture = TEX_PILLAR_GLOW
		pl_g.material = _add_mat
		pl_g.position = Vector2(px, FLOOR_Y - 56.0)
		pl_g.flip_h = px > ARENA_W * 0.5
		pl_g.modulate = Color(1.5, 0.32, 0.24, 0.6)
		pl_g.z_index = -5
		backdrop_root.add_child(pl_g)
		_heartbeat_glows.append(pl_g)

	# 7. Flanking red fire braziers with animated flame scaling + ADD glow + embers
	for bz_x in [148.0, 492.0]:
		var base := Sprite2D.new()
		base.texture = TEX_BRAZIER_BASE
		base.position = Vector2(bz_x, FLOOR_Y - 28.0)
		base.z_index = -1
		backdrop_root.add_child(base)

		var flame := Sprite2D.new()
		flame.texture = TEX_BRAZIER_FLAME
		flame.material = _add_mat
		flame.position = Vector2(bz_x, FLOOR_Y - 28.0)
		flame.modulate = Color(1.45, 0.45, 0.30, 0.95)
		flame.z_index = 0
		backdrop_root.add_child(flame)

		var bglow := Sprite2D.new()
		bglow.texture = TEX_GLOW
		bglow.material = _add_mat
		bglow.position = Vector2(bz_x, FLOOR_Y - 42.0)
		bglow.scale = Vector2(1.45, 1.35)
		bglow.modulate = Color(1.0, 0.22, 0.16, 0.36)
		bglow.z_index = -1
		backdrop_root.add_child(bglow)

		var bembers := CPUParticles2D.new()
		bembers.position = Vector2(bz_x, FLOOR_Y - 46.0)
		bembers.texture = TEX_FF
		bembers.amount = 10
		bembers.lifetime = 1.4
		bembers.preprocess = 0.8
		bembers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		bembers.emission_rect_extents = Vector2(10.0, 3.0)
		bembers.direction = Vector2(0.0, -1.0)
		bembers.spread = 22.0
		bembers.gravity = Vector2(0.0, -18.0)
		bembers.initial_velocity_min = 14.0
		bembers.initial_velocity_max = 32.0
		bembers.scale_amount_min = 0.6
		bembers.scale_amount_max = 1.15
		bembers.color = Color(1.0, 0.36, 0.18, 0.88)
		bembers.z_index = 1
		backdrop_root.add_child(bembers)

		_brazier_flames.append({"flame": flame, "glow": bglow, "phase": randf() * TAU})

	# 8. Continuous rising red embers & void smoke across lower bridge abyss
	var void_embers := CPUParticles2D.new()
	void_embers.position = Vector2(ARENA_W * 0.5, 266.0)
	void_embers.texture = TEX_FF
	void_embers.amount = 28
	void_embers.lifetime = 4.2
	void_embers.preprocess = 2.0
	void_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	void_embers.emission_rect_extents = Vector2(320.0, 12.0)
	void_embers.direction = Vector2(0.15, -1.0)
	void_embers.spread = 32.0
	void_embers.gravity = Vector2(0.0, -14.0)
	void_embers.initial_velocity_min = 12.0
	void_embers.initial_velocity_max = 34.0
	void_embers.scale_amount_min = 0.55
	void_embers.scale_amount_max = 1.25
	void_embers.color = Color(1.0, 0.24, 0.20, 0.62)
	void_embers.z_index = -10
	backdrop_root.add_child(void_embers)

	var void_mist := CPUParticles2D.new()
	void_mist.position = Vector2(ARENA_W * 0.5, 264.0)
	void_mist.texture = TEX_GLOW
	void_mist.amount = 14
	void_mist.lifetime = 5.0
	void_mist.preprocess = 2.5
	void_mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	void_mist.emission_rect_extents = Vector2(310.0, 14.0)
	void_mist.direction = Vector2(0.0, -1.0)
	void_mist.spread = 28.0
	void_mist.gravity = Vector2(0.0, -8.0)
	void_mist.initial_velocity_min = 6.0
	void_mist.initial_velocity_max = 14.0
	void_mist.scale_amount_min = 0.55
	void_mist.scale_amount_max = 1.15
	void_mist.color = Color(0.45, 0.06, 0.12, 0.22)
	void_mist.z_index = -11
	backdrop_root.add_child(void_mist)


func _build_giant_eye_boss() -> void:
	_eye_root = Node2D.new()
	_eye_root.position = EYE_BASE_POS
	_eye_root.z_index = -8
	backdrop_root.add_child(_eye_root)

	_eye_aura = Sprite2D.new()
	_eye_aura.texture = TEX_GLOW
	_eye_aura.material = _add_mat
	_eye_aura.scale = Vector2(3.6, 3.6)
	_eye_aura.modulate = Color(1.0, 0.18, 0.22, 0.42)
	_eye_root.add_child(_eye_aura)

	_eye_anim = AnimatedSprite2D.new()
	_eye_anim.sprite_frames = EYE_FRAMES
	_eye_anim.scale = Vector2(1.04, 1.04)
	_eye_anim.play("idle")
	_eye_root.add_child(_eye_anim)

	# Detached floating red eyeball tracks Old Man smoothly inside eye socket!
	_eye_pupil = Sprite2D.new()
	_eye_pupil.texture = TEX_PUPIL
	_eye_pupil.scale = Vector2(1.38, 1.38)
	_eye_pupil.position = Vector2.ZERO
	_eye_root.add_child(_eye_pupil)


func _process(delta: float) -> void:
	_time += delta

	# 1. Floating islands gentle sine bob
	for isl_d in _islands:
		var n := isl_d["node"] as Sprite2D
		if is_instance_valid(n):
			n.position.y = float(isl_d["base_y"]) + sin(_time * float(isl_d["spd"]) + float(isl_d["phase"])) * 5.0

	# 2. Heartbeat-synced rune pillars & bridge cracks pulsing glow
	var hb_speed: float = 2.8 if _boss_phase == 1 else 4.6
	var hb_wave: float = pow(maxf(0.0, sin(_time * hb_speed)), 4.0)
	var glow_a: float = (0.30 if _boss_phase == 1 else 0.44) + hb_wave * (0.48 if not _lightning_calmed else 0.10)
	for g in _heartbeat_glows:
		if is_instance_valid(g):
			g.modulate.a = glow_a

	# 3. Flickering void fire braziers
	for bd in _brazier_flames:
		var fl := bd["flame"] as Sprite2D
		var gl := bd["glow"] as Sprite2D
		var ph: float = float(bd["phase"])
		var flick: float = sin(_time * 13.0 + ph) * 0.06 + cos(_time * 21.0 + ph) * 0.04
		if is_instance_valid(fl):
			fl.scale = Vector2(1.0 + flick * 0.5, 1.0 + flick * 1.15)
			fl.modulate.a = 0.85 + flick * 1.4
		if is_instance_valid(gl):
			gl.modulate.a = 0.30 + flick * 0.9
			gl.scale = Vector2(1.42 + flick * 0.8, 1.32 + flick * 0.8)

	# 4. Giant Eye breathing, aura pulsing, hurt jolt, smooth pupil tracking
	if _eye_root != null and is_instance_valid(_eye_root) and not _boss_dead:
		var breathe: float = sin(_time * (1.8 if _boss_phase == 1 else 3.2)) * 4.0
		var jolt := Vector2.ZERO
		if _eye_hurt_timer > 0.0:
			_eye_hurt_timer -= delta
			jolt = Vector2(randf_range(-3.0, 3.0), randf_range(-2.2, 2.2))
			if _eye_hurt_timer <= 0.0:
				_eye_anim.play("idle" if _boss_phase == 1 else "phase2")
		_eye_root.position = EYE_BASE_POS + Vector2(0.0, breathe) + jolt

		var asc: float = (3.5 if _boss_phase == 1 else 4.1) + hb_wave * 0.45
		_eye_aura.scale = Vector2(asc, asc)
		_eye_aura.modulate.a = (0.36 if _boss_phase == 1 else 0.56) + hb_wave * 0.20

		# 2-concentric-circles pupil tracking strictly inside eye socket!
		var show_pupil: bool = _eye_anim.animation in ["idle", "phase2"]
		_eye_pupil.visible = show_pupil
		if show_pupil and player != null and is_instance_valid(player):
			var dir_vec: Vector2 = (player.global_position + Vector2(0.0, -16.0)) - _eye_root.global_position
			var dist: float = dir_vec.length()
			var t_rad: float = clampf(dist / EYE_OUTER_RADIUS, 0.0, 1.0)
			var norm_dir: Vector2 = dir_vec / dist if dist > 0.001 else Vector2.ZERO
			var target_off := Vector2(
				norm_dir.x * t_rad * EYE_INNER_RADIUS,
				norm_dir.y * t_rad * EYE_INNER_RADIUS * EYE_INNER_SCALE_Y
			)
			# Khóa cứng trong elip nội tâm (inner_radius)
			var ell_check := Vector2(
				target_off.x / EYE_INNER_RADIUS,
				target_off.y / (EYE_INNER_RADIUS * EYE_INNER_SCALE_Y)
			)
			if ell_check.length() > 1.0:
				target_off /= ell_check.length()
			_eye_pupil.position = _eye_pupil.position.lerp(target_off, minf(1.0, delta * 6.5))

		# Nhịp chớp mắt tự nhiên ở trạng thái thường (idle / phase2)
		if show_pupil and not _is_blinking and not GameState.cutscene_active and not _phase2_busy:
			_blink_timer -= delta
			if _blink_timer <= 0.0:
				_blink_timer = randf_range(2.8, 5.4) if _boss_phase == 1 else randf_range(2.1, 4.2)
				_play_natural_blink()

	# 5. Sky crimson lightning double-beat behind Boss Eye (3-6s P1, 1.5-3.2s P2)
	if not _lightning_busy and not _lightning_calmed and not _boss_dead:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(3.0, 6.0) if _boss_phase == 1 else randf_range(1.5, 3.2)
			_trigger_void_lightning()


func _play_natural_blink() -> void:
	if _is_blinking or _boss_dead or not is_instance_valid(_eye_anim) or not is_instance_valid(_eye_pupil):
		return
	_is_blinking = true
	var tw_close := create_tween().set_parallel(true)
	tw_close.tween_property(_eye_anim, "scale:y", 0.14, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_close.tween_property(_eye_pupil, "scale:y", 0.12, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_close.finished
	if not is_inside_tree() or _boss_dead:
		_is_blinking = false
		return
	await get_tree().create_timer(0.05, true, false, true).timeout
	if not is_inside_tree() or _boss_dead:
		_is_blinking = false
		return
	var tw_open := create_tween().set_parallel(true)
	tw_open.tween_property(_eye_anim, "scale:y", EYE_BASE_SCALE.y, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(_eye_pupil, "scale:y", 1.38, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_open.finished
	_is_blinking = false


func _trigger_void_lightning() -> void:
	_lightning_busy = true
	var peak: float = 0.30 if _boss_phase == 1 else 0.42
	_sky_flash_rect.modulate.a = peak
	await get_tree().create_timer(0.06, true, false, true).timeout
	if not is_inside_tree() or _lightning_calmed:
		if is_instance_valid(_sky_flash_rect):
			_sky_flash_rect.modulate.a = 0.0
		_lightning_busy = false
		return
	_sky_flash_rect.modulate.a = 0.04
	await get_tree().create_timer(0.05, true, false, true).timeout
	if not is_inside_tree() or _lightning_calmed:
		if is_instance_valid(_sky_flash_rect):
			_sky_flash_rect.modulate.a = 0.0
		_lightning_busy = false
		return
	_sky_flash_rect.modulate.a = peak * 0.72
	await get_tree().create_timer(0.09, true, false, true).timeout
	if is_instance_valid(_sky_flash_rect):
		var tw := create_tween()
		tw.tween_property(_sky_flash_rect, "modulate:a", 0.0, 0.24)
		await tw.finished
	_lightning_busy = false


func _clamped_cam_local(world_focus: Vector2, zoom_val: float) -> Vector2:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var half_w: float = (vp_size.x * 0.5) / maxf(1.0, zoom_val)
	var half_h: float = (vp_size.y * 0.5) / maxf(1.0, zoom_val)
	var cx: float = clampf(world_focus.x, half_w, ARENA_W - half_w) if half_w * 2.0 <= ARENA_W else ARENA_W * 0.5
	var cy: float = clampf(world_focus.y, half_h, 270.0 - half_h) if half_h * 2.0 <= 270.0 else 135.0
	return Vector2(cx, cy) - player.global_position


func _play_arena_arrival_cinematic() -> void:
	# BẮT BUỘC đợi SceneTransition mở màn sáng hẳn + delay 0.25s rồi mới mở cổng trên không!
	if SceneTransition != null and SceneTransition.has_method("is_transitioning") and SceneTransition.is_transitioning():
		await SceneTransition.transition_opened
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.25, true, false, true).timeout
	if not is_inside_tree():
		return

	var cam := player.get_node("Camera2D") as Camera2D
	var spawn_floor_pos := Vector2(210.0, FLOOR_Y)
	var portal_pos := Vector2(spawn_floor_pos.x, FLOOR_Y - 140.0) # y=76, trên sàn 140px

	# 1. Mở cổng hư vô đỏ-tím trên không (scale 0 -> 1 trong 0.25s)
	var portal_spr := Sprite2D.new()
	var p_atlas := AtlasTexture.new()
	p_atlas.atlas = TEX_PORTAL_8F
	p_atlas.region = Rect2(2 * 128, 0, 128, 112)
	portal_spr.texture = p_atlas
	portal_spr.material = _add_mat
	portal_spr.global_position = portal_pos
	portal_spr.scale = Vector2.ZERO
	portal_spr.modulate = Color(1.45, 0.42, 0.92, 0.96)
	portal_spr.z_index = 23
	add_child(portal_spr)

	var portal_glow := Sprite2D.new()
	portal_glow.texture = TEX_GLOW
	portal_glow.material = _add_mat
	portal_glow.global_position = portal_pos
	portal_glow.scale = Vector2.ZERO
	portal_glow.modulate = Color(0.95, 0.16, 0.62, 0.62)
	portal_glow.z_index = 22
	add_child(portal_glow)

	var tw_p_open := create_tween().set_parallel(true)
	tw_p_open.set_ignore_time_scale(true)
	tw_p_open.tween_property(portal_spr, "scale", Vector2(0.76, 0.76), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_p_open.tween_property(portal_glow, "scale", Vector2(1.55, 1.35), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_p_open.finished
	if not is_inside_tree():
		return

	# 2. Quăng ông lão rơi nhanh đập xuống sàn (tư thế ngã/xoay nhẹ ~0.30s)
	var cine := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = TEX_OLDMAN_THROWN
	at.region = Rect2(1 * 56, 0, 56, 40) # Frame 1: falling headfirst
	cine.texture = at
	cine.global_position = portal_pos + Vector2(0.0, 6.0)
	cine.rotation = -0.35
	cine.z_index = 24
	add_child(cine)

	var tw_fall := create_tween().set_parallel(true)
	tw_fall.set_ignore_time_scale(true)
	tw_fall.tween_property(cine, "global_position", spawn_floor_pos + Vector2(0.0, -18.0), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_fall.tween_property(cine, "rotation", 0.18, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_fall.finished
	if not is_inside_tree():
		return

	# 3. Chạm sàn: camera shake, nổ bụi cát CPUParticles2D, nằm/quỳ gục 0.55s
	var sfx_fall := get_node_or_null("/root/SfxManager")
	if sfx_fall != null and sfx_fall.has_method("play_sfx"):
		sfx_fall.call("play_sfx", "boss_slam", 0.5)
	cine.rotation = 0.0
	at.region = Rect2(2 * 56, 0, 56, 40)
	GameState.hitstop(0.06)
	GameState.shake_camera(5.0, 0.28)
	var slide_dust := CPUParticles2D.new()
	slide_dust.global_position = spawn_floor_pos + Vector2(0.0, -2.0)
	slide_dust.texture = TEX_DUST
	slide_dust.amount = 18
	slide_dust.lifetime = 0.55
	slide_dust.one_shot = true
	slide_dust.explosiveness = 0.90
	slide_dust.direction = Vector2(0.0, -1.0)
	slide_dust.spread = 78.0
	slide_dust.gravity = Vector2(0.0, 140.0)
	slide_dust.initial_velocity_min = 34.0
	slide_dust.initial_velocity_max = 92.0
	slide_dust.color = Color(0.88, 0.72, 0.62, 0.92)
	slide_dust.z_index = 25
	add_child(slide_dust)
	slide_dust.emitting = true

	await get_tree().create_timer(0.18, true, false, true).timeout
	if not is_inside_tree():
		return
	at.region = Rect2(3 * 56, 0, 56, 40) # quỳ gục thở dốc
	await get_tree().create_timer(0.37, true, false, true).timeout # tổng nằm/quỳ 0.55s
	if not is_inside_tree():
		return

	# 4. Chống kiếm đứng dậy (0.35s) đồng thời khép cổng trên không
	var tw_p_close := create_tween().set_parallel(true)
	tw_p_close.set_ignore_time_scale(true)
	tw_p_close.tween_property(portal_spr, "scale", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw_p_close.tween_property(portal_glow, "scale", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for fi in [4, 5, 6, 7]:
		at.region = Rect2(fi * 56, 0, 56, 40)
		await get_tree().create_timer(0.0875, true, false, true).timeout # 4 * 0.0875 = 0.35s
		if not is_inside_tree():
			return

	# Dọn sprite cutscene & trả điều khiển cho ông lão ở đúng sàn spawn
	cine.queue_free()
	if is_instance_valid(portal_spr):
		portal_spr.queue_free()
	if is_instance_valid(portal_glow):
		portal_glow.queue_free()
	if is_instance_valid(slide_dust):
		slide_dust.queue_free()
	player.global_position = spawn_floor_pos
	player.velocity = Vector2.ZERO
	player.set("cut_hold_air", false)
	if player.has_node("AnimatedSprite2D"):
		(player.get_node("AnimatedSprite2D") as CanvasItem).visible = true
	if player.has_node("Shadow"):
		(player.get_node("Shadow") as CanvasItem).visible = true
	if player.has_node("HeroGlow"):
		(player.get_node("HeroGlow") as CanvasItem).visible = true
	cam.zoom = Vector2(1.0, 1.0)
	cam.position = Vector2(0.0, -34.0)
	cam.position_smoothing_enabled = true
	cam.reset_smoothing()

	if cutscene != null and cutscene.has_method("retract_letterbox_and_restore"):
		await cutscene.retract_letterbox_and_restore(null)

	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)
	GameState.boss_bar_slide_in.emit(_boss_hp, BOSS_MAX_HP, _boss_phase)
	GameState.shake_camera(2.8, 0.20)

	_combat_active = true
	_run_combat_loop()


func _run_combat_loop() -> void:
	while _combat_active and not _boss_dead and is_inside_tree():
		if _phase2_busy:
			await get_tree().create_timer(0.1, true, false, true).timeout
			continue
		_wave_busy = true
		if _wave_index % 2 == 0:
			await _wave_sky_magic()
		else:
			await _wave_tentacle_slam()
		_wave_index += 1
		_wave_busy = false
		if not _combat_active or _boss_dead:
			break
		# Fair breathing room between waves (0.6s)
		await get_tree().create_timer(0.60, false, false, false).timeout


func _wave_sky_magic() -> void:
	if _boss_dead:
		return
	# Eye charges rune ring 0.6s before rain
	var sfx_v := get_node_or_null("/root/SfxManager")
	if sfx_v != null and sfx_v.has_method("play_sfx"):
		sfx_v.call("play_sfx", "void_scream", -2.5, 0.08)
	_eye_anim.play("charge")
	await get_tree().create_timer(0.60, false, false, false).timeout
	if _boss_dead or _phase2_busy:
		return
	_eye_anim.play("idle" if _boss_phase == 1 else "phase2")

	var count: int = 3 if _boss_phase == 1 else 4
	var base_x: float = player.global_position.x if is_instance_valid(player) else 320.0
	for i in range(count):
		if _boss_dead or _phase2_busy:
			return
		var spread_x: float = base_x + float(i - 1) * 78.0 + randf_range(-28.0, 28.0)
		spread_x = clampf(spread_x, 92.0, ARENA_W - 92.0)
		_spawn_sky_attack(randi() % 3, spread_x)
		await get_tree().create_timer(0.35, false, false, false).timeout

	# Wait cleanly for falling waves to finish
	await get_tree().create_timer(1.15, false, false, false).timeout


func _spawn_sky_attack(kind_idx: int, tx: float) -> void:
	var atk := Node2D.new()
	atk.set_script(SKY_ATTACK_SCRIPT)
	fx_root.add_child(atk)
	atk.call("setup", kind_idx, tx, FLOOR_Y, player, 12 if _boss_phase == 1 else 14)


func _wave_tentacle_slam() -> void:
	if _boss_dead:
		return
	var px: float = player.global_position.x if is_instance_valid(player) else 320.0
	if _boss_phase == 1:
		var tx: float = clampf(px + randf_range(-40.0, 40.0), 120.0, ARENA_W - 120.0)
		_spawn_tentacle(tx, px > ARENA_W * 0.5)
	else:
		# Phase 2: 2 tentacles staggered 0.9s + 1-2 outer-edge sky magic attacks!
		var t1_x: float = clampf(px - 62.0, 118.0, ARENA_W - 118.0)
		var t2_x: float = clampf(px + 94.0, 118.0, ARENA_W - 118.0)
		_spawn_tentacle(t1_x, true)
		_spawn_sky_attack(2, 98.0) # edge lightning
		await get_tree().create_timer(0.90, false, false, false).timeout
		if _boss_dead or _phase2_busy:
			return
		_spawn_tentacle(t2_x, false)
		_spawn_sky_attack(0, ARENA_W - 102.0) # edge meteor

	# Wait cleanly until all active tentacles retract after their full 4.0s stuck window!
	while _active_tentacles.size() > 0 and not _boss_dead and is_inside_tree():
		await get_tree().create_timer(0.12, false, false, false).timeout


func _spawn_tentacle(tx: float, face_left: bool) -> void:
	var t := CharacterBody2D.new()
	t.set_script(TENTACLE_SCRIPT)
	fx_root.add_child(t)
	t.call("setup", Vector2(tx, FLOOR_Y), face_left, player)
	t.connect("tentacle_damaged", _on_tentacle_damaged)
	t.connect("tentacle_finished", _on_tentacle_finished)
	_active_tentacles.append(t)


func _on_tentacle_finished(t: Node2D) -> void:
	_active_tentacles.erase(t)


func _on_tentacle_damaged(amount: int, hit_pos: Vector2) -> void:
	if _boss_dead:
		return
	_boss_hp = maxi(0, _boss_hp - amount)
	GameState.boss_hp_changed.emit(true, _boss_hp, BOSS_MAX_HP, _boss_phase)

	# Giant Eye winces in pain with red energy sparks!
	_eye_hurt_timer = 0.22
	_eye_anim.play("hurt")
	var sparks := CPUParticles2D.new()
	sparks.global_position = _eye_root.global_position
	sparks.texture = TEX_FF
	sparks.amount = 14
	sparks.lifetime = 0.36
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector2(0.0, 1.0)
	sparks.spread = 180.0
	sparks.gravity = Vector2(0.0, 60.0)
	sparks.initial_velocity_min = 45.0
	sparks.initial_velocity_max = 120.0
	sparks.scale_amount_min = 0.8
	sparks.scale_amount_max = 1.5
	sparks.color = Color(1.0, 0.26, 0.22, 0.98)
	sparks.z_index = 18
	fx_root.add_child(sparks)
	sparks.emitting = true
	var tw := sparks.create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(sparks.queue_free)

	# Phase 2 Trigger (<= 50% HP)
	if _boss_phase == 1 and _boss_hp <= int(BOSS_MAX_HP * 0.5) and _boss_hp > 0:
		_trigger_phase2_enrage()
	elif _boss_hp <= 0:
		_play_boss_death_cinematic()


func _trigger_phase2_enrage() -> void:
	if _phase2_busy or _boss_dead:
		return
	_phase2_busy = true
	_boss_phase = 2
	_clear_all_attacks()
	_eye_anim.play("charge")
	var sfx_v2 := get_node_or_null("/root/SfxManager")
	if sfx_v2 != null and sfx_v2.has_method("play_sfx"):
		sfx_v2.call("play_sfx", "void_scream", 1.5, 0.05)
	# Hất tung ông lão ra xa an toàn (0 sát thương!) + sóng xung kích bùng Phase 2
	if player != null and is_instance_valid(player) and player.has_method("apply_cinematic_knockback"):
		var kb_dir: float = -1.0 if player.global_position.x <= EYE_BASE_POS.x else 1.0
		player.apply_cinematic_knockback(Vector2(kb_dir * 215.0, -142.0), 0.46)
	GameState.spawn_floor_range_ring(fx_root, Vector2(EYE_BASE_POS.x, FLOOR_Y - 2.0), 68.0, 14.0, Color(1.0, 0.36, 0.32, 0.92), 0.42)
	GameState.spawn_cinematic_explosion(fx_root, _eye_root.global_position, FLOOR_Y, 1.15, Color(1.0, 0.30, 0.28, 0.24), 4.6)
	GameState.status_message.emit("CUỒNG NỘ!")
	await get_tree().create_timer(0.80, false, false, false).timeout
	if _boss_dead:
		return
	_eye_anim.play("phase2")
	GameState.boss_hp_changed.emit(true, _boss_hp, BOSS_MAX_HP, _boss_phase)
	_phase2_busy = false


func _clear_all_attacks() -> void:
	for t in _active_tentacles.duplicate():
		if is_instance_valid(t) and t.has_method("force_cleanup"):
			t.call("force_cleanup")
	_active_tentacles.clear()
	for n in get_tree().get_nodes_in_group("void_sky_attack"):
		if is_instance_valid(n):
			n.queue_free()


func _play_boss_death_cinematic() -> void:
	if _boss_dead:
		return
	_boss_dead = true
	_combat_active = false
	_lightning_calmed = true
	_clear_all_attacks()
	var sfx_vd := get_node_or_null("/root/SfxManager")
	if sfx_vd != null and sfx_vd.has_method("play_sfx"):
		sfx_vd.call("play_sfx", "void_scream", 2.0, 0.04)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("stop_boss_boost"):
		mm.call("stop_boss_boost", 0.8, -6.0)

	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, 0, BOSS_MAX_HP, _boss_phase)

	if cutscene != null and cutscene.has_method("pull_letterbox"):
		cutscene.pull_letterbox(0.32)

	var cam := player.get_node("Camera2D") as Camera2D
	cam.position_smoothing_enabled = false
	_eye_pupil.visible = false

	# Step 1 — Smooth zoom into dying Giant Eye (1.35x) + gentle shake
	var tw_eye := GameState.focus_camera(cam, EYE_BASE_POS, 1.35, 0.55, self)
	if tw_eye != null:
		await tw_eye.finished

	# Crack & shatter golden-red light (frame 5, 0.7s)
	_eye_anim.material = _add_mat
	_eye_anim.play("die_shatter")
	var sfx_boom := get_node_or_null("/root/SfxManager")
	if sfx_boom != null and sfx_boom.has_method("play_sfx"):
		sfx_boom.call("play_sfx", "hit_enemy", -1.5, 0.04)
	GameState.shake_camera(5.0, 0.70)
	await get_tree().create_timer(0.28, true, false, true).timeout
	if sfx_boom != null and sfx_boom.has_method("play_sfx"):
		sfx_boom.call("play_sfx", "mob_die", -4.0, 0.05)
	await get_tree().create_timer(0.42, true, false, true).timeout

	# Swirling void collapse (frame 6, 0.8s + 6-layer explosion + ember burst)
	_eye_anim.play("die_swirl")
	if sfx_boom != null and sfx_boom.has_method("play_boss_eye_explode"):
		sfx_boom.call("play_boss_eye_explode")
	elif sfx_boom != null and sfx_boom.has_method("play_sfx"):
		sfx_boom.call("play_sfx", "boss_eye_explode", 1.5, 0.03)
	GameState.spawn_cinematic_explosion(fx_root, _eye_root.global_position, FLOOR_Y, 1.35, Color(1.0, 0.72, 0.45, 0.28), 5.2)
	var burst := CPUParticles2D.new()
	burst.global_position = _eye_root.global_position
	burst.texture = TEX_FF
	burst.amount = 42
	burst.lifetime = 1.15
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.direction = Vector2(0.0, 0.0)
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, -24.0)
	burst.initial_velocity_min = 42.0
	burst.initial_velocity_max = 148.0
	burst.scale_amount_min = 0.9
	burst.scale_amount_max = 1.8
	burst.color = Color(1.0, 0.42, 0.22, 1.0)
	burst.z_index = 26
	fx_root.add_child(burst)
	burst.emitting = true
	await get_tree().create_timer(0.80, true, false, true).timeout

	# Fade to red ash smoke (frame 7, 0.8s)
	_eye_anim.play("die_ash")
	var tw_die := create_tween().set_parallel(true)
	tw_die.set_ignore_time_scale(true)
	tw_die.tween_property(_eye_anim, "modulate:a", 0.0, 0.80)
	tw_die.tween_property(_eye_aura, "modulate:a", 0.0, 0.80)
	await tw_die.finished
	if is_instance_valid(burst):
		burst.queue_free()

	# Trả camera về bình thường & rơi 1-2 Cổ Vật Hiếm
	var tw_rst := GameState.reset_camera(cam, 0.45, Vector2(1.0, 1.0), Vector2(0.0, -34.0), self)
	if tw_rst != null:
		await tw_rst.finished
	_spawn_void_boss_loot()

	# BẮT BUỘC đợi đúng 1.2s sau vụ nổ rồi triệu hồi Phiến Đá Cổ giữa sàn!
	await get_tree().create_timer(1.20, true, false, true).timeout
	if not is_inside_tree():
		return

	if cutscene != null and cutscene.has_method("retract_letterbox_and_restore"):
		await cutscene.retract_letterbox_and_restore(null)

	await _summon_ancient_stone_and_wait_teleport(cam)


func _load_abs_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var im := Image.load_from_file(abs_p)
		if im != null and im.get_width() > 0:
			return ImageTexture.create_from_image(im)
	return null


func _summon_ancient_stone_and_wait_teleport(cam: Camera2D) -> void:
	var stone_pos := Vector2(ARENA_W * 0.5, FLOOR_Y)
	var stone_tex: Texture2D = _load_abs_tex("res://assets/dark_sheets/prop_ancient_stone_8f.png")
	var stone_sf := SpriteFrames.new()
	if stone_sf.has_animation("default"):
		stone_sf.remove_animation("default")
	stone_sf.add_animation("glow")
	stone_sf.set_animation_speed("glow", 8.0)
	stone_sf.set_animation_loop("glow", true)
	if stone_tex != null:
		var fw: int = int(stone_tex.get_width() / 4)
		var fh: int = int(stone_tex.get_height() / 2)
		for row in range(2):
			for col in range(4):
				var at := AtlasTexture.new()
				at.atlas = stone_tex
				at.region = Rect2i(col * fw, row * fh, fw, fh)
				stone_sf.add_frame("glow", at)

	var stone := AnimatedSprite2D.new()
	stone.name = "AncientStone"
	stone.sprite_frames = stone_sf
	stone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stone.centered = true
	# Đặt chân sát mặt sàn sân boss: neo đáy frame vào FLOOR_Y
	var fh_off: float = 0.0
	if stone_tex != null:
		fh_off = float(int(stone_tex.get_height() / 2)) * 0.5
	stone.offset = Vector2(0.0, -fh_off)
	stone.position = stone_pos
	stone.z_index = 18
	fx_root.add_child(stone)
	stone.play("glow")

	var sfx_st := get_node_or_null("/root/SfxManager")
	if sfx_st != null and sfx_st.has_method("play_sfx"):
		sfx_st.call("play_sfx", "boss_slam", -2.0, 0.04)
	GameState.shake_camera(3.2, 0.35)
	GameState.focus_camera(cam, stone_pos + Vector2(0.0, -34.0), 1.40, 0.60, self)
	await get_tree().create_timer(0.35, true, false, true).timeout
	if not is_inside_tree():
		return

	# Hiện nút tương tác bắt buộc ("Chạm Phiến Đá Cổ — Về Tiệm Thuốc")
	var btn_layer := CanvasLayer.new()
	btn_layer.name = "AncientStoneLayer"
	btn_layer.layer = 40
	btn_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(btn_layer)

	var btn := Button.new()
	btn.text = "Chạm Phiến Đá Cổ — Về Tiệm Thuốc"
	btn.anchor_left = 0.5
	btn.anchor_top = 1.0
	btn.anchor_right = 0.5
	btn.anchor_bottom = 1.0
	btn.offset_left = -126.0
	btn.offset_top = -52.0
	btn.offset_right = 126.0
	btn.offset_bottom = -20.0
	btn.focus_mode = Control.FOCUS_NONE
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.add_theme_font_size_override("font_size", 9)
	btn.add_theme_color_override("font_color", Color(0.84, 0.98, 1.0, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.16, 0.24, 0.95)
	sb.border_color = Color(0.52, 0.90, 1.0, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.16, 0.28, 0.40, 0.98)
	btn.add_theme_stylebox_override("hover", sbh)
	btn.add_theme_stylebox_override("pressed", sbh)
	btn_layer.add_child(btn)

	# Cho phép cả người chơi di chuyển tới gần hoặc bấm nút
	GameState.cutscene_active = false
	get_tree().paused = false
	var triggered := {"done": false}
	var trigger_fn := func() -> void:
		if bool(triggered["done"]):
			return
		triggered["done"] = true
		btn.disabled = true
		btn.visible = false
		get_tree().paused = false
		GameState.cutscene_active = false
		_play_teleport_to_shop(stone_pos, cam, btn_layer)
	btn.pressed.connect(trigger_fn)


func _play_teleport_to_shop(stone_pos: Vector2, cam: Camera2D, btn_layer: CanvasLayer) -> void:
	GameState.cutscene_active = true
	GameState.focus_camera(cam, stone_pos + Vector2(0.0, -40.0), 1.45, 0.35, self)
	var beam_sf := SpriteFrames.new()
	if beam_sf.has_animation("default"):
		beam_sf.remove_animation("default")
	beam_sf.add_animation("beam")
	beam_sf.set_animation_speed("beam", 6.5)
	beam_sf.set_animation_loop("beam", false)
	for i in range(4):
		var bt := _load_abs_tex("res://assets/pixel16/world/teleport_beam/beam_%d.png" % i)
		if bt != null:
			beam_sf.add_frame("beam", bt)

	var beam := AnimatedSprite2D.new()
	beam.sprite_frames = beam_sf
	beam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	beam.centered = true
	beam.offset = Vector2(0.0, -78.0)
	beam.position = stone_pos
	beam.scale = Vector2(1.15, 1.15)
	beam.z_index = 26
	fx_root.add_child(beam)
	beam.play("beam")

	var sfx_tp := get_node_or_null("/root/SfxManager")
	if sfx_tp != null and sfx_tp.has_method("play_sfx"):
		sfx_tp.call("play_sfx", "chest_open", 1.0, 0.03)
		sfx_tp.call("play_sfx", "void_scream", -4.0, 0.05)

	await beam.animation_finished
	if is_instance_valid(btn_layer):
		btn_layer.queue_free()

	# Tăng stages_cleared & chuyển cảnh mượt về Tiệm Thuốc (paused = false, time_scale = 1.0)
	GameState.mark_stage_cleared(maxi(2, GameState.current_stage_idx))
	GameState.reset_time_scale()
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	GameState.go_to_shop("Quán Thuốc — Hormaruin", true)


func _spawn_void_boss_loot() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("spawn_loot_burst"):
		return
	var parent := fx_root if fx_root != null else self
	var drop_pos := player.global_position + Vector2(24.0, -18.0) if player != null and is_instance_valid(player) else EYE_BASE_POS
	var drops: Array = [
		{"id": "void_eye_relic", "count": 1, "chance": 1.0},
		{"id": "void_crystal", "count": 1, "chance": 1.0},
		{"id": "ancient_seal", "count": 1, "chance": 1.0},
	]
	inv.call("spawn_loot_burst", parent, drop_pos, drops)
