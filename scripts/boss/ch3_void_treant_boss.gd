extends Node2D

signal boss_defeated()

# Boss chính Chương 3: THẦN MỘC HƯ VÔ (bám rễ cố định, KHÔNG CharacterBody2D).
# Sheet anim_ch3_boss_void_treant_8f.png = 448x224 (4x2, ô 112x112, 8 frame, hướng trái).
# VFX vfx_ch3_boss_skills_8f.png = 256x128 (4x2, ô 64x64):
#   ô 0,1 = Sóng Rễ Hư Vô · ô 2,3 = Cầu Bào Tử Hư Vô
#   ô 4,5 = Trụ Gai Rễ Cổ Thụ · ô 6,7 = Vòng Bào Tử Xoáy.
const SHEET_PATH: String = "res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png"
const VFX_SHEET_PATH: String = "res://assets/dark_sheets/vfx_ch3_boss_skills_8f.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")

const FRAME: int = 112
const VFX_FRAME: int = 64
const MAX_PROJECTILES: int = 10
const FLOOR_Y: float = 220.0

const CELL_WAVE: Array[int] = [0, 1]
const CELL_ORB: Array[int] = [2, 3]
const CELL_PILLAR: Array[int] = [4, 5]
const CELL_VORTEX: Array[int] = [6, 7]

@export var max_hp: int = 560

var hp: int = 560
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
var _projectiles: Array[Node] = []


func _ready() -> void:
	z_index = 19
	hp = max_hp
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sheet_tex = _load_tex(SHEET_PATH)
	_vfx_tex = _load_tex(VFX_SHEET_PATH)
	_build_visuals()
	_build_hitboxes()


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	var im := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(im) if im != null else null


func _build_visuals() -> void:
	_core_glow = Sprite2D.new()
	_core_glow.texture = TEX_GLOW
	_core_glow.material = _add_mat
	_core_glow.position = Vector2(-4.0, -64.0)
	_core_glow.scale = Vector2(2.2, 2.2)
	_core_glow.modulate = Color(0.30, 0.94, 1.0, 0.30)
	_core_glow.z_index = 2
	add_child(_core_glow)

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 5.0)
	sf.set_animation_loop("idle", true)
	sf.add_animation("cast")
	sf.set_animation_speed("cast", 8.0)
	sf.set_animation_loop("cast", false)
	sf.add_animation("death")
	sf.set_animation_speed("death", 6.0)
	sf.set_animation_loop("death", false)
	if _sheet_tex != null:
		for i in range(8):
			var at := AtlasTexture.new()
			at.atlas = _sheet_tex
			at.region = Rect2((i % 4) * FRAME, (i / 4) * FRAME, FRAME, FRAME)
			sf.add_frame("idle", at)
			if i >= 4:
				sf.add_frame("cast", at)
		var last := AtlasTexture.new()
		last.atlas = _sheet_tex
		last.region = Rect2(3 * FRAME, FRAME, FRAME, FRAME)
		sf.add_frame("death", last)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(0.0, -float(FRAME) * 0.5)
	_anim.scale = Vector2(1.0, 1.0)
	_anim.flip_h = false # hướng trái gốc, KHÔNG lật
	_anim.sprite_frames = sf
	add_child(_anim)
	_anim.play("idle")


func _build_hitboxes() -> void:
	add_child(_make_hitbox("RootHitbox", Rect2(-66, -58, 132, 58), false))
	add_child(_make_hitbox("CoreHitbox", Rect2(-30, -96, 60, 50), true))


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
func take_damage(amount: int, knockback: Vector2) -> void:
	if boss_owner != null and is_instance_valid(boss_owner):
		boss_owner.call("receive_hit", amount, is_core, global_position)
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
	return global_position + Vector2(-10.0, -64.0)


func flash_core(boost: float = 0.8) -> void:
	if _core_glow == null:
		return
	_core_glow.modulate.a = clampf(0.32 + boost, 0.2, 1.0)
	var tw := create_tween()
	tw.tween_property(_core_glow, "modulate:a", 0.30, 0.38)


func activate_battle() -> void:
	if is_dead or _battle_active:
		return
	_battle_active = true
	_skill_timer = 1.2
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_boss_music"):
		mm.call("play_boss_music", 0.6, 0.0)
	GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)


func _process(delta: float) -> void:
	_time += delta
	if _core_glow != null and not is_dead:
		var pulse: float = 0.22 + (sin(_time * 3.0) * 0.5 + 0.5) * 0.24
		if _phase == 2:
			pulse += 0.14
		_core_glow.modulate.a = pulse
	if _flash_timer > 0.0:
		_flash_timer -= delta
		_anim.modulate = Color(2.6, 2.8, 2.8, 1.0)
	elif _phase == 2 and not is_dead:
		_anim.modulate = Color(1.06, 1.12, 1.16, 1.0)
	elif not is_dead:
		_anim.modulate = Color.WHITE

	# Dọn projectile hết hiệu lực (không giữ node ma).
	for i in range(_projectiles.size() - 1, -1, -1):
		if _projectiles[i] == null or not is_instance_valid(_projectiles[i]):
			_projectiles.remove_at(i)

	if not _battle_active or is_dead or GameState.cutscene_active:
		return
	_skill_timer -= delta
	if _skill_timer <= 0.0:
		_execute_next_skill()


func _execute_next_skill() -> void:
	var pool: Array[int] = [1, 2, 3] if _phase == 1 else [1, 2, 3, 4]
	var choice: int = pool[_skill_idx % pool.size()]
	_skill_idx += 1
	_play_cast_anim()
	match choice:
		1:
			_cast_root_wave()
			_skill_timer = 2.5 if _phase == 1 else 1.95
		2:
			_cast_spore_orbs()
			_skill_timer = 2.3 if _phase == 1 else 1.8
		3:
			_cast_root_pillars()
			_skill_timer = 2.6 if _phase == 1 else 2.0
		4:
			_cast_vortex_ring()
			_skill_timer = 3.0


func _play_cast_anim() -> void:
	if _anim == null:
		return
	flash_core(0.65)
	_anim.play("cast")
	var t := get_tree().create_timer(0.62)
	await t.timeout
	if is_instance_valid(_anim) and not is_dead:
		_anim.play("idle")


func _spawn_vfx(cells: Array[int], world_pos: Vector2, scale_v: float = 1.0, flip_x: bool = false) -> AnimatedSprite2D:
	if _vfx_tex == null:
		return null
	var p := get_parent()
	if p == null:
		return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("fx")
	sf.set_animation_speed("fx", 9.0)
	sf.set_animation_loop("fx", false)
	for idx in cells:
		var at := AtlasTexture.new()
		at.atlas = _vfx_tex
		at.region = Rect2((int(idx) % 4) * VFX_FRAME, (int(idx) / 4) * VFX_FRAME, VFX_FRAME, VFX_FRAME)
		sf.add_frame("fx", at)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.sprite_frames = sf
	spr.animation = "fx"
	spr.scale = Vector2(scale_v, scale_v)
	spr.flip_h = flip_x
	spr.global_position = world_pos
	spr.z_index = 22
	p.add_child(spr)
	spr.play("fx")
	spr.animation_finished.connect(spr.queue_free)
	return spr


func _cap_projectiles() -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		if _projectiles[i] == null or not is_instance_valid(_projectiles[i]):
			_projectiles.remove_at(i)
	while _projectiles.size() >= MAX_PROJECTILES:
		var old: Node = _projectiles.pop_front()
		if old != null and is_instance_valid(old):
			old.queue_free()


# SKILL 1: Sóng Rễ Hư Vô (ô 0,1) chạy dọc sàn sang trái, nhảy né được.
func _cast_root_wave() -> void:
	var p := get_parent()
	if p == null:
		return
	GameState.shake_camera(4.0, 0.24)
	_cap_projectiles()
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector2(global_position.x - 40.0, FLOOR_Y - 12.0)
	area.z_index = 22
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(38.0, 22.0)
	col.shape = sh
	area.add_child(col)
	var spr := _spawn_vfx(CELL_WAVE, area.position, 1.0)
	if spr != null:
		spr.reparent(area)
		spr.position = Vector2.ZERO
	p.add_child(area)
	_projectiles.append(area)
	var life: float = 2.6
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		area.position.x -= 150.0 * dt
		if area.position.x < -24.0:
			break
		var hit: bool = false
		for b in area.get_overlapping_bodies():
			if b != null and b.is_in_group("player") and b.has_method("take_damage"):
				b.take_damage(14, Vector2(-125.0, -135.0), self)
				if b.has_method("grant_invuln"):
					b.call("grant_invuln", 0.62)
				hit = true
				break
		if hit:
			break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.queue_free()
	_projectiles.erase(area)


# SKILL 2: Cầu Bào Tử Hư Vô (ô 2,3) bắn 1-3 quả bám nhẹ người chơi, lướt né hoặc Parry.
func _cast_spore_orbs() -> void:
	var count: int = 1 if _phase == 1 else randi_range(2, 3)
	for i in range(count):
		if is_dead or not is_inside_tree():
			return
		_spawn_spore_orb(float(i) * 0.18)
		await get_tree().create_timer(0.20).timeout


func _spawn_spore_orb(delay: float) -> void:
	var p := get_parent()
	if p == null:
		return
	_cap_projectiles()
	await get_tree().create_timer(delay).timeout
	if is_dead or not is_inside_tree() or p == null:
		return
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = global_position + Vector2(-26.0, -60.0)
	area.z_index = 22
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 9.0
	col.shape = sh
	area.add_child(col)
	var spr := _spawn_vfx(CELL_ORB, area.position, 0.8)
	if spr != null:
		spr.reparent(area)
		spr.position = Vector2.ZERO
	p.add_child(area)
	_projectiles.append(area)
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	var vel := Vector2(-132.0, 0.0)
	var life: float = 3.2
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		if pl != null and is_instance_valid(pl):
			vel.y = clampf((pl.global_position.y - 22.0 - area.position.y) * 2.2, -70.0, 70.0)
		area.position += vel * dt
		if area.position.x < -20.0:
			break
		var hit: bool = false
		for b in area.get_overlapping_bodies():
			if b == null or not b.is_in_group("player"):
				continue
			if b.get("_parry_timer") != null and float(b.get("_parry_timer")) > 0.0:
				if b.has_method("trigger_parry_success"):
					b.trigger_parry_success(null)
				hit = true
				break
			if b.has_method("take_damage"):
				b.take_damage(11, Vector2(-95.0, -80.0), self)
				if b.has_method("grant_invuln"):
					b.call("grant_invuln", 0.62)
				hit = true
				break
		if hit:
			break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.queue_free()
	_projectiles.erase(area)


# SKILL 3: Trụ Gai Rễ Cổ Thụ (ô 4,5) báo hiệu 0.55s dưới chân Player rồi phóng lên.
func _cast_root_pillars() -> void:
	var p := get_parent()
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or pl == null:
		return
	var tx: float = clampf(pl.global_position.x, 24.0, 606.0)
	var warn := Line2D.new()
	warn.width = 3.0
	warn.default_color = Color(0.30, 0.94, 1.0, 0.96)
	warn.points = PackedVector2Array([Vector2(tx - 14.0, FLOOR_Y), Vector2(tx + 14.0, FLOOR_Y)])
	warn.z_index = 18
	p.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "default_color:a", 0.22, 0.55)
	await get_tree().create_timer(0.55).timeout
	if is_instance_valid(warn):
		warn.queue_free()
	if is_dead or not is_inside_tree():
		return
	_spawn_vfx(CELL_PILLAR, Vector2(tx, FLOOR_Y - 34.0), 1.15)
	GameState.shake_camera(3.2, 0.2)
	var cur := get_tree().get_first_node_in_group("player") as Node2D
	if cur != null and absf(cur.global_position.x - tx) < 24.0 and cur.global_position.y > FLOOR_Y - 95.0:
		if cur.has_method("take_damage"):
			cur.take_damage(13, Vector2(signf(cur.global_position.x - tx) * 90.0, -160.0), self)
			if cur.has_method("grant_invuln"):
				cur.call("grant_invuln", 0.62)


# SKILL 4 (phase 2 <50% HP): Vòng Bào Tử Xoáy (ô 6,7) trôi chậm ép góc.
func _cast_vortex_ring() -> void:
	var p := get_parent()
	if p == null:
		return
	_cap_projectiles()
	GameState.shake_camera(5.0, 0.3)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = global_position + Vector2(-30.0, -52.0)
	area.z_index = 21
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 20.0
	col.shape = sh
	area.add_child(col)
	var spr := _spawn_vfx(CELL_VORTEX, area.position, 1.15)
	if spr != null:
		spr.reparent(area)
		spr.position = Vector2.ZERO
		spr.sprite_frames.set_animation_loop("fx", true)
		spr.play("fx")
	p.add_child(area)
	_projectiles.append(area)
	var life: float = 4.2
	var tick: float = 0.0
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		tick = maxf(0.0, tick - dt)
		var pl := get_tree().get_first_node_in_group("player") as Node2D
		if pl != null and is_instance_valid(pl):
			area.position.x = move_toward(area.position.x, pl.global_position.x - 8.0, 38.0 * dt)
			area.position.y = move_toward(area.position.y, pl.global_position.y - 22.0, 26.0 * dt)
		if tick <= 0.0:
			for b in area.get_overlapping_bodies():
				if b != null and b.is_in_group("player") and b.has_method("take_damage"):
					b.take_damage(9, Vector2(-70.0, -60.0), self)
					if b.has_method("grant_invuln"):
						b.call("grant_invuln", 0.62)
					tick = 0.9
					break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.queue_free()
	_projectiles.erase(area)


func receive_hit(amount: int, is_core: bool, hit_pos: Vector2) -> void:
	if is_dead or not _battle_active:
		return
	var final_dmg: int = int(round(float(amount) * (1.25 if is_core else 1.0)))
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.08
	if _phase == 1 and hp <= max_hp / 2:
		_phase = 2
		GameState.screen_flash_triggered.emit(Color(0.30, 0.94, 1.0, 0.22), 0.24)
		GameState.status_message.emit("THẦN MỘC HƯ VÔ NỔI GIẬN — VÒNG BÀO TỬ XOÁY!")
	GameState.hitstop(0.035)
	GameState.shake_camera(2.0 if not is_core else 3.0, 0.12)
	GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)
	GameState.spawn_floating_text(get_parent(), hit_pos + Vector2(0, -14), str(final_dmg), Color(0.35, 0.96, 1.0) if is_core else Color.WHITE, is_core)
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	_battle_active = false
	for child in get_children():
		if child is StaticBody2D:
			(child as StaticBody2D).collision_layer = 0
	GameState.boss_hp_changed.emit(false, 0, max_hp, _phase)
	# Frame 8 sụp đổ + slow-mo + flash.
	_anim.play("death")
	GameState.start_slowmo(0.28, 0.40)
	GameState.shake_camera(5.0, 0.45)
	var p := get_parent()
	if p != null:
		var shards := CPUParticles2D.new()
		shards.global_position = global_position + Vector2(-8.0, -64.0)
		shards.amount = 26
		shards.lifetime = 1.1
		shards.one_shot = true
		shards.explosiveness = 0.9
		shards.direction = Vector2(-0.4, -1.0)
		shards.spread = 80.0
		shards.gravity = Vector2(0.0, 260.0)
		shards.initial_velocity_min = 60.0
		shards.initial_velocity_max = 150.0
		shards.color = Color(0.55, 0.44, 0.32, 1.0)
		shards.z_index = 26
		p.add_child(shards)
		shards.emitting = true
		for i in range(12):
			var coin := MOLI_SCENE.instantiate() as Node2D
			coin.global_position = global_position + Vector2(randf_range(-24, 16), -36)
			p.add_child(coin)
			if coin.has_method("launch"):
				coin.launch(Vector2(randf_range(-130, -35), randf_range(-195, -120)))
	for f_col in [Color(0.30, 0.94, 1.0, 0.28), Color(1.0, 1.0, 1.0, 0.30), Color(0.30, 0.94, 1.0, 0.24)]:
		GameState.screen_flash_triggered.emit(f_col, 0.14)
		await get_tree().create_timer(0.18, true, false, true).timeout
	boss_defeated.emit()
	var tw := create_tween()
	tw.tween_property(_anim, "modulate:a", 0.0, 0.9)
	if _core_glow != null:
		tw.parallel().tween_property(_core_glow, "modulate:a", 0.0, 0.9)


func flash_white(duration: float = 0.06) -> void:
	_flash_timer = maxf(_flash_timer, duration)
