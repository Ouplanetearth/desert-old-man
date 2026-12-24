extends Node2D

signal boss_defeated()
signal boss_phase_changed(phase: int)

# Thần Mộc Hư Vô — cố định 100% (Node2D). 8f 4x2 (48x48/frame), hướng trái.
const BOSS_SHEET: String = "res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png"
const VFX_SHEET: String = "res://assets/dark_sheets/vfx_ch3_boss_skills_8f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")

@export var max_hp: int = 520

var hp: int = 520
var is_dead: bool = false
var _battle_active: bool = false
var _phase: int = 1
var _skill_timer: float = 1.4
var _skill_idx: int = 0
var _flash_timer: float = 0.0
var _time: float = 0.0

var _anim: AnimatedSprite2D = null
var _core_glow: Sprite2D = null
var _add_mat: CanvasItemMaterial = null
var _sheet_tex: Texture2D = null
var _vfx_tex: Texture2D = null

func _ready() -> void:
	z_index = 19
	hp = max_hp
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sheet_tex = _load_tex(BOSS_SHEET)
	_vfx_tex = _load_tex(VFX_SHEET)
	_build_visuals()
	_build_hitboxes()

func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null: return t
	var im := Image.load_from_file(ProjectSettings.globalize_path(path))
	if im != null:
		return ImageTexture.create_from_image(im)
	return null

func _build_visuals() -> void:
	_core_glow = Sprite2D.new()
	_core_glow.texture = TEX_GLOW
	_core_glow.material = _add_mat
	_core_glow.position = Vector2(-6.0, -52.0)
	_core_glow.scale = Vector2(2.0, 2.0)
	_core_glow.modulate = Color(0.35, 0.95, 1.0, 0.28)
	_core_glow.z_index = 2
	add_child(_core_glow)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# căn đáy chân: frame 112x112, scale 1.0 => 112px, đáy tại 0
	_anim.position = Vector2(0.0, -56.0)
	_anim.scale = Vector2(1.0, 1.0)
	_anim.flip_h = false # hướng trái mặc định
	_anim.sprite_frames = _build_boss_frames()
	add_child(_anim)
	_anim.play("idle")

func _build_boss_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var frames: Array[AtlasTexture] = []
	if _sheet_tex != null:
		for i in range(8):
			var at := AtlasTexture.new()
			at.atlas = _sheet_tex
			at.region = Rect2((i % 4) * 112, int(i / 4) * 112, 112, 112)
			frames.append(at)
	_add_anim(sf, "idle", [0,1,2,3] if frames.size()>=4 else [], 5.0, true, frames)
	_add_anim(sf, "cast", [4,5,6] if frames.size()>=7 else [0,1], 7.0, false, frames)
	_add_anim(sf, "hurt", [6,5] if frames.size()>=7 else [0], 8.0, false, frames)
	_add_anim(sf, "dead", [7] if frames.size()>=8 else [0], 1.0, false, frames)
	return sf

func _add_anim(sf: SpriteFrames, nm: String, idxs: Array, fps: float, loop: bool, frames: Array[AtlasTexture]) -> void:
	sf.add_animation(nm)
	sf.set_animation_speed(nm, fps)
	sf.set_animation_loop(nm, loop)
	for i in idxs:
		if i >= 0 and i < frames.size():
			sf.add_frame(nm, frames[i])

func _build_hitboxes() -> void:
	# Root/body hitbox (1.0x)
	add_child(_make_hitbox("RootHitbox", Rect2(-54, -46, 108, 46), false))
	# Core hitbox (1.25x) - cao hơn
	add_child(_make_hitbox("CoreHitbox", Rect2(-24, -92, 48, 42), true))

func _make_hitbox(nm: String, r: Rect2, is_core: bool) -> StaticBody2D:
	var sb := StaticBody2D.new()
	sb.name = nm
	sb.collision_layer = 4
	sb.collision_mask = 0
	sb.add_to_group("enemy")
	sb.add_to_group("boss")
	var scr := GDScript.new()
	scr.source_code = """extends StaticBody2D
var boss_owner: Node = null
var is_core: bool = false
var is_dead: bool = false
func take_damage(amount: int, _knockback: Vector2) -> void:
	if boss_owner != null and is_instance_valid(boss_owner):
		boss_owner.call(\"receive_hit\", amount, is_core, global_position)
func apply_stagger(_d: float = 0.8) -> void:
	pass
"""
	scr.reload()
	sb.set_script(scr)
	sb.set("boss_owner", self)
	sb.set("is_core", is_core)
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	col.shape = sh
	col.position = r.position + r.size * 0.5
	sb.add_child(col)
	return sb

func get_face_and_core_pos() -> Vector2:
	return global_position + Vector2(-8.0, -72.0)

func flash_core(boost: float = 0.8) -> void:
	if _core_glow == null:
		return
	_core_glow.modulate.a = clampf(0.32 + boost, 0.2, 1.0)
	var tw := create_tween()
	tw.tween_property(_core_glow, "modulate:a", 0.30, 0.35)

func activate_battle() -> void:
	if is_dead or _battle_active:
		return
	_battle_active = true
	_skill_timer = 1.2
	SFXPool.play_sfx("boss_treant_roar", min_pitch := 0.9, max_pitch := 1.1, cooldown := 0.5)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_boss_music"):
		mm.call("play_boss_music", 0.6, 0.0)
	GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)

func _process(delta: float) -> void:
	_time += delta
	if _core_glow != null and not is_dead:
		var pulse: float = 0.22 + (sin(_time * 3.0) * 0.5 + 0.5) * 0.24
		if _phase == 2:
			pulse += 0.16
		_core_glow.modulate.a = pulse
	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.6, 2.8, 2.8, 1.0)
	elif _phase == 2 and not is_dead:
		_anim.modulate = Color(1.05, 1.12, 1.2, 1.0)
	elif not is_dead:
		_anim.modulate = Color.WHITE

	if not _battle_active or is_dead or GameState.cutscene_active:
		return
	_skill_timer -= delta
	if _skill_timer <= 0.0:
		_execute_next_skill()

func _execute_next_skill() -> void:
	var pool: Array[int] = [1, 2, 3] if _phase == 1 else [1, 2, 3, 4, 3]
	var choice: int = pool[_skill_idx % pool.size()]
	_skill_idx += 1
	_play_cast_anim()
	match choice:
		1:
			_cast_root_wave()
			_skill_timer = 2.4 if _phase == 1 else 1.9
		2:
			_cast_spore_orbs()
			_skill_timer = 2.2 if _phase == 1 else 1.7
		3:
			_cast_root_pillar()
			_skill_timer = 2.5 if _phase == 1 else 1.9
		4:
			_cast_spore_ring()
			_skill_timer = 3.0

func _play_cast_anim() -> void:
	if _anim == null: return
	flash_core(0.65)
	_anim.play("cast")
	var t := get_tree().create_timer(0.7)
	await t.timeout
	if is_instance_valid(_anim) and not is_dead:
		_anim.play("idle")

func _spawn_vfx_frames(parent: Node, world_pos: Vector2, frame_idxs: Array, fps: float, scale_v: Vector2, additive: bool = true, flip_h: bool = false) -> AnimatedSprite2D:
	if _vfx_tex == null:
		return null
	var sf := SpriteFrames.new()
	sf.add_animation("fx")
	sf.set_animation_speed("fx", fps)
	sf.set_animation_loop("fx", false)
	for idx in frame_idxs:
		var i := int(idx)
		var at := AtlasTexture.new()
		at.atlas = _vfx_tex
		at.region = Rect2((i % 4) * 64, int(i / 4) * 64, 64, 64)
		sf.add_frame("fx", at)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.sprite_frames = sf
	spr.global_position = world_pos
	spr.scale = scale_v
	spr.flip_h = flip_h
	spr.z_index = 22
	if additive:
		spr.material = _add_mat
	parent.add_child(spr)
	spr.play("fx")
	return spr

func _get_player() -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return p

# Skill 1: Sóng Rễ Hư Vô (ô 0,1) - chạy dọc sàn (nhảy né được)
func _cast_root_wave() -> void:
	var p := get_parent()
	if p == null: return
	var start_x := global_position.x - 60.0
	var end_x := 40.0
	var y := global_position.y - 10.0
	var fx := _spawn_vfx_frames(p, Vector2(start_x, y), [0,1,0,1,0,1], 12.0, Vector2(1.2,1.0), true, false)
	if fx == null:
		return
	# move wave manually
	var life := 1.6
	var hit := false
	while life > 0.0 and is_instance_valid(fx) and is_inside_tree():
		var dt := get_process_delta_time()
		life -= dt
		fx.global_position.x -= 170.0 * dt
		if fx.global_position.x < end_x:
			break
		if not hit:
			var pl := _get_player()
			if pl != null and is_instance_valid(pl) and pl.has_method("take_damage"):
				if absf(pl.global_position.x - fx.global_position.x) < 26.0 and absf(pl.global_position.y - global_position.y) < 34.0:
					pl.take_damage(14, Vector2(-120.0, -140.0), self)
					hit = true
		await get_tree().process_frame
	if is_instance_valid(fx):
		fx.queue_free()

# Skill 2: Cầu Bào Tử Hư Vô (ô 2,3) - bắn 1-3 quả (lướt né hoặc Parry)
func _cast_spore_orbs() -> void:
	var count := 1
	if _phase == 2:
		count = 3
	else:
		count = 2
	for i in range(count):
		if is_dead or not is_inside_tree(): return
		_spawn_spore_orb(i)
		await get_tree().create_timer(0.28).timeout

func _spawn_spore_orb(idx: int) -> void:
	var p := get_parent()
	if p == null: return
	var pl := _get_player()
	var target_y := global_position.y - 40.0
	if pl != null and is_instance_valid(pl):
		target_y = pl.global_position.y - 14.0
	# vary height a bit
	target_y += float(idx - 1) * 18.0
	target_y = clampf(target_y, global_position.y - 90.0, global_position.y - 10.0)
	var start := global_position + Vector2(-30.0, -50.0)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.global_position = start
	area.z_index = 23
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 10.0
	col.shape = sh
	area.add_child(col)
	p.add_child(area)
	var fx := _spawn_vfx_frames(area, Vector2.ZERO, [2,3], 8.0, Vector2(0.8,0.8), true, false)
	if fx != null:
		fx.position = Vector2.ZERO
	var life := 2.2
	var hit := false
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt := get_process_delta_time()
		life -= dt
		var dir := Vector2(-1.0, (target_y - area.global_position.y) * 0.01).normalized()
		area.global_position += dir * 150.0 * dt
		if area.global_position.x < 10.0:
			break
		if not hit:
			for b in area.get_overlapping_bodies():
				if b == null or not is_instance_valid(b): continue
				if b.is_in_group("player"):
					if b.get("_parry_timer") != null and float(b.get("_parry_timer")) > 0.0:
						if b.has_method("trigger_parry_success"):
							b.trigger_parry_success(self)
						hit = true
						break
					if b.has_method("take_damage"):
						b.take_damage(12, Vector2(-90.0, -60.0), self)
					hit = true
					break
		if hit: break
		await get_tree().process_frame
	if is_instance_valid(area):
		# tắt collision + free ngay
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)
		area.collision_mask = 0
		area.queue_free()

# Skill 3: Trụ Gai Rễ Cổ Thụ (ô 4,5) - báo hiệu 0.55s dưới chân Player rồi phóng lên
func _cast_root_pillar() -> void:
	var p := get_parent()
	var pl := _get_player()
	if p == null or pl == null: return
	var sx: float = clampf(pl.global_position.x, 70.0, 560.0)
	var warn := Line2D.new()
	warn.width = 3.0
	warn.default_color = Color(0.35, 0.95, 1.0, 0.95)
	warn.points = PackedVector2Array([Vector2(sx - 12, global_position.y - 2), Vector2(sx + 12, global_position.y - 2)])
	warn.z_index = 18
	p.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "default_color:a", 0.2, 0.55)
	await get_tree().create_timer(0.55).timeout
	if is_instance_valid(warn):
		warn.queue_free()
	if is_dead or not is_inside_tree(): return
	var fx := _spawn_vfx_frames(p, Vector2(sx, global_position.y - 28.0), [4,5,4,5], 10.0, Vector2(1.0,1.2), true, false)
	if fx != null:
		fx.animation_finished.connect(fx.queue_free)
	GameState.shake_camera(2.5, 0.15)
	var pl2 := _get_player()
	if pl2 != null and is_instance_valid(pl2) and pl2.has_method("take_damage"):
		if absf(pl2.global_position.x - sx) < 22.0 and absf(pl2.global_position.y - global_position.y) < 50.0:
			pl2.take_damage(15, Vector2(signf(pl2.global_position.x - global_position.x) * 70.0, -170.0), self)

# Skill 4: Vòng Bào Tử Xoáy (ô 6,7) - phase 2, trôi chậm ép góc
func _cast_spore_ring() -> void:
	var p := get_parent()
	if p == null: return
	var pl := _get_player()
	var dir := -1.0
	if pl != null and is_instance_valid(pl):
		dir = -1.0 if pl.global_position.x < global_position.x else -1.0
	var start := global_position + Vector2(-20.0, -60.0)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.global_position = start
	area.z_index = 23
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 16.0
	col.shape = sh
	area.add_child(col)
	p.add_child(area)
	var fx := _spawn_vfx_frames(area, Vector2.ZERO, [6,7,6,7,6,7], 8.0, Vector2(1.1,1.1), true, false)
	if fx != null:
		fx.position = Vector2.ZERO
	var life := 3.2
	var hit_cd := 0.0
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt := get_process_delta_time()
		life -= dt
		hit_cd = maxf(0.0, hit_cd - dt)
		area.global_position.x += dir * 55.0 * dt
		area.global_position.y += sin(_time * 3.0) * 8.0 * dt
		if area.global_position.x < 20.0 or area.global_position.x > 610.0:
			break
		if hit_cd <= 0.0:
			for b in area.get_overlapping_bodies():
				if b != null and b.is_in_group("player") and b.has_method("take_damage"):
					b.take_damage(10, Vector2(dir * 70.0, -60.0), self)
					hit_cd = 0.8
					break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)
		area.collision_mask = 0
		area.queue_free()

func receive_hit(amount: int, is_core: bool, _hit_pos: Vector2) -> void:
	if is_dead or not _battle_active:
		return
	var mult := 1.25 if is_core else 1.0
	var final_dmg := int(round(float(amount) * mult))
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.08
	SFXPool.play_sfx("boss_treant_hurt", min_pitch := 0.9, max_pitch := 1.1, cooldown := 0.2)
	if is_core:
		flash_core(0.9)
	GameState.hitstop(0.035)
	GameState.shake_camera(2.0, 0.1)
	GameState.spawn_floating_text(get_parent(), get_face_and_core_pos() + Vector2(0, -10), str(final_dmg), Color(0.35, 0.95, 1.0) if is_core else Color.WHITE, is_core)
	GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)
	_check_phase()
	if hp <= 0:
		_die()

func _check_phase() -> void:
	if _phase == 1 and hp <= int(float(max_hp) * 0.5):
		_phase = 2
		SFXPool.play_sfx("boss_treant_roar_p2", min_pitch := 0.85, max_pitch := 1.05, cooldown := 0.5)
		GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)
		GameState.status_message.emit("Thần Mộc Hư Vô nổi giận!")
		boss_phase_changed.emit(2)

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_battle_active = false
	SFXPool.play_sfx("boss_treant_death", min_pitch := 0.8, max_pitch := 1.0, cooldown := 1.0)
	# frame 8 sụp đổ (index 7)
	if _anim != null and _anim.sprite_frames != null and _anim.sprite_frames.has_animation("dead"):
		_anim.play("dead")
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	GameState.shake_camera(6.0, 0.35)
	await get_tree().create_timer(0.9).timeout
	boss_defeated.emit()
