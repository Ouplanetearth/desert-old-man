extends Node2D

signal boss_defeated()

# Boss Chính: THẦN MỘC HƯ VÔ — BẮT BUỘC CỐ ĐỊNH 100% (Node2D + StaticBody2D hitboxes, KHÔNG CharacterBody2D/velocity/patrol/flip_h)
const IDLE_SHEET: String = "res://assets/dark_sheets/boss_ch3_great_tree_idle_4f.png"
const CAST_SHEET: String = "res://assets/dark_sheets/boss_ch3_great_tree_cast_4f.png"
const FX_SPIKES: String = "res://assets/dark_sheets/fx_boss_skill1_root_spikes_4f.png"
const FX_SPEAR: String = "res://assets/dark_sheets/fx_boss_skill2_bark_spear_4f.png"
const FX_WAVE: String = "res://assets/dark_sheets/fx_boss_skill3_root_wave_4f.png"
const FX_ORB: String = "res://assets/dark_sheets/fx_boss_skill4_spore_orb_4f.png"

const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")
const BAT_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_spore_bat.gd")
const CRAWLER_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_root_crawler.gd")

@export var max_hp: int = 520

var hp: int = 520
var is_dead: bool = false
var _battle_active: bool = false
var _phase: int = 1
var _skill_timer: float = 1.6
var _skill_idx: int = 0
var _flash_timer: float = 0.0
var _time: float = 0.0
var _summoned_adds: Array[Node] = []

var _anim: AnimatedSprite2D = null
var _core_glow: Sprite2D = null
var _add_mat: CanvasItemMaterial = null
var _fx_cache: Dictionary = {}


func _ready() -> void:
	z_index = 19
	hp = max_hp
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_build_visuals()
	_build_hitboxes()


func _load_tex_safe(path: String) -> Texture2D:
	if _fx_cache.has(path):
		return _fx_cache[path]
	var tex := load(path) as Texture2D
	if tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im != null:
			tex = ImageTexture.create_from_image(im)
	_fx_cache[path] = tex
	return tex


func _make_2x2_frames(tex: Texture2D, anim_name: String, cell_size: int, fps: float, loop: bool, sf: SpriteFrames = null) -> SpriteFrames:
	var out := sf if sf != null else SpriteFrames.new()
	if out.has_animation("default"):
		out.remove_animation("default")
	if out.has_animation(anim_name):
		out.remove_animation(anim_name)
	out.add_animation(anim_name)
	out.set_animation_speed(anim_name, fps)
	out.set_animation_loop(anim_name, loop)
	if tex != null:
		for i in range(4):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 2) * cell_size, (i / 2) * cell_size, cell_size, cell_size)
			out.add_frame(anim_name, at)
	return out


func _build_visuals() -> void:
	_core_glow = Sprite2D.new()
	_core_glow.texture = TEX_GLOW
	_core_glow.material = _add_mat
	_core_glow.position = Vector2(-4.0, -56.0)
	_core_glow.scale = Vector2(2.0, 2.0)
	_core_glow.modulate = Color(0.30, 0.94, 1.0, 0.30)
	_core_glow.z_index = 2
	add_child(_core_glow)

	var sf := _make_2x2_frames(_load_tex_safe(IDLE_SHEET), "idle", 128, 5.0, true)
	_make_2x2_frames(_load_tex_safe(CAST_SHEET), "cast", 128, 6.0, false, sf)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(0.0, -76.0)
	_anim.scale = Vector2(1.25, 1.25)
	_anim.flip_h = false # Cố định quay trái, TUYỆT ĐỐI KHÔNG lật
	_anim.sprite_frames = sf
	add_child(_anim)
	_anim.play("idle")


func _build_hitboxes() -> void:
	# 1. Hitbox gốc rễ (đánh dưới sàn trúng, 1.0x damage)
	var root_hb := _make_hitbox("RootHitbox", Rect2(-64, -56, 128, 56), false)
	add_child(root_hb)
	# 2. Hitbox lõi xoáy cyan giữa thân (nhảy lên sàn xích phải chém trúng, 1.25x damage)
	var core_hb := _make_hitbox("CoreHitbox", Rect2(-28, -90, 56, 46), true)
	add_child(core_hb)


func _make_hitbox(nm: String, r: Rect2, is_core: bool) -> StaticBody2D:
	var sb := StaticBody2D.new()
	sb.name = nm
	sb.collision_layer = 4 # bit 3 -> MeleeArea mask 20 hits automatically!
	sb.collision_mask = 0
	sb.add_to_group("enemy")
	sb.add_to_group("boss")
	var scr := GDScript.new()
	scr.source_code = """extends StaticBody2D
var boss_owner: Node = null
var is_core: bool = false
var is_dead: bool = false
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
	return global_position + Vector2(-8.0, -76.0)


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
	_skill_timer = 1.25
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
			_cast_root_spikes()
			_skill_timer = 2.6 if _phase == 1 else 2.0
		2:
			_cast_bark_spears()
			_skill_timer = 2.4 if _phase == 1 else 1.85
		3:
			_cast_root_wave()
			_skill_timer = 2.5 if _phase == 1 else 1.9
		4:
			_cast_spore_rain()
			_skill_timer = 3.0


func _play_cast_anim() -> void:
	if _anim == null:
		return
	flash_core(0.65)
	_anim.play("cast")
	var t := get_tree().create_timer(0.68)
	await t.timeout
	if is_instance_valid(_anim) and not is_dead:
		_anim.play("idle")


func _spawn_fx_anim(tex_path: String, world_pos: Vector2, fps: float, scale_v: Vector2, flip_x: bool = false, additive: bool = true) -> AnimatedSprite2D:
	var p := get_parent()
	if p == null:
		return null
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.global_position = world_pos
	spr.scale = scale_v
	spr.flip_h = flip_x
	spr.z_index = 22
	if additive:
		spr.material = _add_mat
	spr.sprite_frames = _make_2x2_frames(_load_tex_safe(tex_path), "fx", 64, fps, false)
	p.add_child(spr)
	spr.play("fx")
	return spr


# SKILL 1: Rễ Gai Trồi Đất (3 vệt nứt cyan báo trước 0.6s -> 3 cột gai trồi lên)
func _cast_root_spikes() -> void:
	var p := get_parent()
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or pl == null:
		return
	var base_x: float = clampf(pl.global_position.x, 1940.0, 2290.0)
	var xs: Array[float] = [base_x - 42.0, base_x, base_x + 42.0]
	var warns: Array[Line2D] = []
	for x in xs:
		var ln := Line2D.new()
		ln.width = 2.0
		ln.default_color = Color(0.30, 0.94, 1.0, 0.92)
		ln.points = PackedVector2Array([Vector2(x - 16, 206), Vector2(x + 16, 206)])
		ln.z_index = 18
		p.add_child(ln)
		warns.append(ln)
	await get_tree().create_timer(0.60).timeout
	for ln in warns:
		if is_instance_valid(ln):
			ln.queue_free()
	if is_dead or not is_inside_tree():
		return
	GameState.shake_camera(3.6, 0.22)
	for x in xs:
		var fx := _spawn_fx_anim(FX_SPIKES, Vector2(x, 180.0), 8.0, Vector2(1.05, 1.05), false, false)
		if fx != null:
			fx.animation_finished.connect(fx.queue_free)
		GameState.spawn_scorch_decal(p, Vector2(x, 207.0), Vector2(1.0, 0.35), Color(0.14, 0.10, 0.08, 0.72), 8.0)
		var cur_pl := get_tree().get_first_node_in_group("player") as Node2D
		if cur_pl != null and absf(cur_pl.global_position.x - x) <= 22.0 and cur_pl.global_position.y >= 145.0:
			if cur_pl.has_method("take_damage"):
				cur_pl.take_damage(14, Vector2(-95.0, -165.0), self)


# SKILL 2: Thương Gỗ Rune (3 mũi thương quạt thấp/trung bay ngang từ phải sang trái, chặn được bằng Đỡ)
func _cast_bark_spears() -> void:
	var ys: Array[float] = [194.0, 168.0, 140.0]
	for idx in range(ys.size()):
		if is_dead or not is_inside_tree():
			return
		_spawn_bark_spear(Vector2(2305.0, ys[idx]), -215.0 - float(idx) * 18.0)
		await get_tree().create_timer(0.22).timeout


func _spawn_bark_spear(start_pos: Vector2, vx: float) -> void:
	var p := get_parent()
	if p == null:
		return
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = start_pos
	area.z_index = 22
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(36.0, 10.0)
	col.shape = sh
	area.add_child(col)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(0.85, 0.85)
	spr.sprite_frames = _make_2x2_frames(_load_tex_safe(FX_SPEAR), "spear", 64, 10.0, true)
	spr.play("spear")
	area.add_child(spr)
	p.add_child(area)
	var life: float = 2.4
	var hit: bool = false
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		area.position.x += vx * dt
		if area.position.x < 1880.0:
			break
		if not hit:
			for b in area.get_overlapping_bodies():
				if b != null and b.is_in_group("player") and b.has_method("take_damage"):
					b.take_damage(13, Vector2(-110.0, -70.0), self)
					hit = true
					break
		if hit:
			break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.queue_free()


# SKILL 3: Sóng Chấn Động Gốc Cây (1 sóng thấp chạy dọc sàn sang trái, nhảy né)
func _cast_root_wave() -> void:
	var p := get_parent()
	if p == null:
		return
	GameState.shake_camera(5.0, 0.28)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector2(2295.0, 188.0)
	area.z_index = 22
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(40.0, 26.0)
	col.shape = sh
	area.add_child(col)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.05, 1.05)
	spr.sprite_frames = _make_2x2_frames(_load_tex_safe(FX_WAVE), "wave", 64, 8.0, true)
	spr.play("wave")
	area.add_child(spr)
	p.add_child(area)
	var life: float = 2.8
	var hit: bool = false
	while life > 0.0 and is_instance_valid(area) and is_inside_tree():
		var dt: float = get_process_delta_time()
		life -= dt
		area.position.x -= 158.0 * dt
		if area.position.x < 1885.0:
			break
		if not hit:
			for b in area.get_overlapping_bodies():
				if b != null and b.is_in_group("player") and b.has_method("take_damage"):
					b.take_damage(15, Vector2(-135.0, -140.0), self)
					hit = true
					break
		if hit:
			break
		await get_tree().process_frame
	if is_instance_valid(area):
		area.queue_free()


# SKILL 4 (Phase 2 <50% HP): Mưa Bào Tử Cổ Thụ + gọi tối đa 2 quái phụ
func _cast_spore_rain() -> void:
	var p := get_parent()
	if p == null:
		return
	var targets: Array[float] = [1990.0, 2110.0, 2230.0]
	for tx in targets:
		_spawn_falling_orb(tx)
	# Clean freed adds then summon up to 2 alive
	for i in range(_summoned_adds.size() - 1, -1, -1):
		if _summoned_adds[i] == null or not is_instance_valid(_summoned_adds[i]):
			_summoned_adds.remove_at(i)
	if _summoned_adds.size() < 2:
		var use_bat: bool = randf() < 0.5
		var add_node: Node2D
		if use_bat:
			add_node = CharacterBody2D.new()
			add_node.set_script(BAT_SCRIPT)
			add_node.position = Vector2(randf_range(2030.0, 2250.0), 110.0)
		else:
			add_node = CharacterBody2D.new()
			add_node.set_script(CRAWLER_SCRIPT)
			add_node.position = Vector2(randf_range(2050.0, 2240.0), 206.0)
		p.add_child(add_node)
		_summoned_adds.append(add_node)


func _spawn_falling_orb(target_x: float) -> void:
	var p := get_parent()
	if p == null:
		return
	var ring := GameState.spawn_floor_range_ring(p, Vector2(target_x, 206.0), 26.0, 7.0, Color(0.30, 0.94, 1.0, 0.9), 0.55)
	if ring != null:
		var tw_r := ring.create_tween()
		tw_r.tween_property(ring, "scale", Vector2(0.35, 0.35), 0.50)
	await get_tree().create_timer(0.50).timeout
	if is_dead or not is_inside_tree():
		return
	var fx := _spawn_fx_anim(FX_ORB, Vector2(target_x, 184.0), 9.0, Vector2(1.0, 1.0), false, true)
	if fx != null:
		fx.animation_finished.connect(fx.queue_free)
	GameState.shake_camera(2.5, 0.16)
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if pl != null and absf(pl.global_position.x - target_x) <= 28.0 and pl.global_position.y >= 152.0:
		if pl.has_method("take_damage"):
			pl.take_damage(12, Vector2(-80.0, -110.0), self)


func receive_hit(amount: int, is_core: bool, hit_pos: Vector2) -> void:
	if is_dead or not _battle_active:
		return
	var final_dmg: int = int(round(float(amount) * (1.25 if is_core else 1.0)))
	hp = maxi(0, hp - final_dmg)
	_flash_timer = 0.08
	if _phase == 1 and hp <= max_hp / 2:
		_phase = 2
		GameState.screen_flash_triggered.emit(Color(0.30, 0.94, 1.0, 0.22), 0.24)
		GameState.status_message.emit("THẦN MỘC HƯ VÔ NỔI GIẬN — MƯA BÀO TỬ!")
	GameState.hitstop(0.035)
	GameState.shake_camera(2.0 if not is_core else 3.0, 0.12)
	GameState.boss_hp_changed.emit(true, hp, max_hp, _phase)
	GameState.spawn_floating_text(get_parent(), hit_pos + Vector2(0, -14), str(final_dmg), Color(0.35, 0.96, 1.0) if is_core else Color.WHITE, is_core)
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	for child in get_children():
		if child is StaticBody2D:
			(child as StaticBody2D).collision_layer = 0
	GameState.boss_hp_changed.emit(false, 0, max_hp, _phase)
	# Slow-mo 0.4s + 3 đợt flash cyan/trắng + mưa mảnh gỗ
	GameState.start_slowmo(0.28, 0.40)
	GameState.shake_camera(5.0, 0.45)
	var p := get_parent()
	if p != null:
		var shards := CPUParticles2D.new()
		shards.global_position = global_position + Vector2(-8.0, -64.0)
		shards.texture = TEX_FF
		shards.amount = 28
		shards.lifetime = 1.1
		shards.one_shot = true
		shards.explosiveness = 0.9
		shards.direction = Vector2(-0.4, -1.0)
		shards.spread = 80.0
		shards.gravity = Vector2(0.0, 260.0)
		shards.initial_velocity_min = 60.0
		shards.initial_velocity_max = 155.0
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
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null and inv.has_method("spawn_loot_burst"):
			inv.call("spawn_loot_burst", p, global_position + Vector2(-18.0, -28.0), [
				{"id": "great_tree_core", "count": 1, "chance": 1.0},
				{"id": "spore_green", "count": 2, "chance": 1.0},
			])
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
