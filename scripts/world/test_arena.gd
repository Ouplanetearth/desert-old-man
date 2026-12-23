extends Node2D

# Low-Res 16-bit Dense Dungeon Metroidvania Arena + Boss "Ảnh Thân Kuisar" on 480x270
# Total map: 68 x 24 tiles = 1088 x 384 px
# Floor top at row 13 (y = 208 px), deep dark masonry continues solidly down to y = 384 px
const MAP_W: int = 68
const MAP_H: int = 24
const FLOOR_ROW: int = 13
const TILE_SIZE: int = 16

const TILESET_TEX: Texture2D = preload("res://assets/pixel16/tiles/tileset_ruins_16.png")
const GLOW_TEX: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const RAIN_TEX: Texture2D = preload("res://assets/pixel16/vfx/rain_1x4.png")
const DUST_SPECK_TEX: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const LANTERN_SCRIPT: Script = preload("res://scripts/world/lantern.gd")
const SPIKE_SCRIPT: Script = preload("res://scripts/world/spike_hazard.gd")
const SWAY_SCRIPT: Script = preload("res://scripts/world/sway_prop.gd")

const MUMMY_SCENE: PackedScene = preload("res://scenes/enemies/Mummy.tscn")
const SCORPION_SCENE: PackedScene = preload("res://scenes/enemies/Scorpion.tscn")
const ARCHER_SCENE: PackedScene = preload("res://scenes/enemies/SkeletonArcher.tscn")
const BAT_SCENE: PackedScene = preload("res://scenes/enemies/FireBat.tscn")
const GUARD_SCENE: PackedScene = preload("res://scenes/enemies/StoneGuard.tscn")
const CHEST_SCENE: PackedScene = preload("res://scenes/world/TreasureChest.tscn")

# Dense Dungeon Background & Animated FX
const TEX_WALL_TILE: Texture2D = preload("res://assets/pixel16/env/dungeon_wall_tile.png")
const TEX_WIN_1_OPEN: Texture2D = preload("res://assets/pixel16/env/bg_window_1_open.png")
const TEX_WIN_2_OPEN: Texture2D = preload("res://assets/pixel16/env/bg_window_2_open.png")
const TEX_WIN_1_GLOW: Texture2D = preload("res://assets/pixel16/env/bg_window_1_glow.png")
const TEX_WIN_2_GLOW: Texture2D = preload("res://assets/pixel16/env/bg_window_2_glow.png")
const TEX_PILLAR_1: Texture2D = preload("res://assets/pixel16/env/bg_pillar_1.png")
const TEX_PILLAR_2: Texture2D = preload("res://assets/pixel16/env/bg_pillar_2.png")
const TEX_RELIEF_1: Texture2D = preload("res://assets/pixel16/env/bg_relief_1.png")
const TEX_RELIEF_2: Texture2D = preload("res://assets/pixel16/env/bg_relief_2.png")
const TEX_CEIL: Texture2D = preload("res://assets/pixel16/env/bg_ceiling_1.png")
const TEX_STAL_1: Texture2D = preload("res://assets/pixel16/env/bg_stalactite_1.png")
const TEX_STAL_2: Texture2D = preload("res://assets/pixel16/env/bg_stalactite_2.png")
const TEX_STAL_3: Texture2D = preload("res://assets/pixel16/env/bg_stalactite_3.png")
const TEX_ARCH: Texture2D = preload("res://assets/pixel16/env/bg_arch_vault.png")
const TEX_CHAIN_V: Texture2D = preload("res://assets/pixel16/env/bg_chain_v.png")
const TEX_CHAIN_U: Texture2D = preload("res://assets/pixel16/env/bg_chain_u.png")
const TEX_COBWEB_L: Texture2D = preload("res://assets/pixel16/env/bg_cobweb_l.png")
const TEX_COBWEB_R: Texture2D = preload("res://assets/pixel16/env/bg_cobweb_r.png")
const TEX_CAGE_1: Texture2D = preload("res://assets/pixel16/env/bg_cage_1.png")
const TEX_CAGE_2: Texture2D = preload("res://assets/pixel16/env/bg_cage_2.png")
const TEX_GARGOYLE_L: Texture2D = preload("res://assets/pixel16/env/bg_gargoyle_l.png")
const TEX_GARGOYLE_R: Texture2D = preload("res://assets/pixel16/env/bg_gargoyle_r.png")
const TEX_SCAFF_1: Texture2D = preload("res://assets/pixel16/env/bg_scaffold_1.png")
const TEX_SCAFF_2: Texture2D = preload("res://assets/pixel16/env/bg_scaffold_2.png")

const TEX_TORCH_4F: Texture2D = preload("res://assets/pixel16/env/torch_4f.png")
const TEX_BANNER_4F: Texture2D = preload("res://assets/pixel16/env/banner_4f.png")
const TEX_RUNE_4F: Texture2D = preload("res://assets/pixel16/env/rune_4f.png")
const SUMMON_SHEET_PATH: String = "res://assets/dark_sheets/anim_kuisar_summon_8f.png"

# 7 Jumpable Gothic Architectural Platforms (sheet_dungeon_platforms.png)
const TEX_PLAT_ARCH_BRIDGE: Texture2D = preload("res://assets/pixel16/env/plat_arch_bridge.png")
const TEX_PLAT_CHAIN_WOOD: Texture2D = preload("res://assets/pixel16/env/plat_chain_wood.png")
const TEX_PLAT_BALCONY: Texture2D = preload("res://assets/pixel16/env/plat_gothic_balcony.png")
const TEX_PLAT_PILLAR: Texture2D = preload("res://assets/pixel16/env/plat_broken_pillar.png")
const TEX_PLAT_STEP: Texture2D = preload("res://assets/pixel16/env/plat_step_block.png")
const TEX_PLAT_STAIRS: Texture2D = preload("res://assets/pixel16/env/plat_stone_stairs.png")
const TEX_PLAT_SCAFFOLD: Texture2D = preload("res://assets/pixel16/env/plat_iron_scaffold.png")

@onready var bg_arch_layer: TileMapLayer = $BgArchLayer
@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var dungeon_decor: Node2D = $DungeonDecor
@onready var lights_root: Node2D = $Lights
@onready var hazards_root: Node2D = $Hazards
@onready var enemies_root: Node2D = $Enemies
@onready var player: CharacterBody2D = $Player
@onready var boss: CharacterBody2D = $KuisarBoss
@onready var cutscene: CanvasLayer = $BossIntroCutscene

var _chest_spawned: bool = false
var _window_glow_sprites: Array[Sprite2D] = []
var _lightning_rect: ColorRect = null
var _lightning_timer: float = 9.5
var _lightning_busy: bool = false
var _spawned_enemies: Array[Node] = []
var _total_enemies: int = 0
var _last_killed_count: int = -1
var _boss_summon_started: bool = false


func _ready() -> void:
	# Reset sạch cờ trạng thái mỗi lần vào màn Hầm Ngục (CHƠI MỚI / CHƠI LẠI / về từ Tutorial)
	GameState.cutscene_active = false
	GameState.clear_scorch_pool()
	Engine.time_scale = 1.0
	get_tree().paused = false
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
	GameState.enter_stage_music()
	# Mở khóa input & bật lại ActionHUD nhận cảm ứng bình thường
	if has_node("ActionHUD"):
		var hud := get_node("ActionHUD")
		hud.process_mode = Node.PROCESS_MODE_ALWAYS
		if hud is CanvasLayer:
			(hud as CanvasLayer).visible = true
	GameState.hud_visible_changed.emit(true)
	print("[TestArena] ready: reset state flags (cutscene=false, paused=false, time_scale=1)")

	# Hide outdoor desert parallax layers so dungeon masonry fills 100% seamlessly
	for pn in ["FarParallax", "MidParallax", "SkyParallax"]:
		if has_node(pn):
			get_node(pn).visible = false

	_build_dense_dungeon_backdrop()
	_build_lightning_overlay()
	_build_tileset_and_map()
	_build_one_way_platforms()
	_spawn_animated_env_fx()
	_spawn_spike_hazard()
	_spawn_enemy_wave()
	_spawn_mid_stage_health_pickups()
	# Fallback: giữ AI quái chờ nhẹ 0.55s sau mở sáng (kể cả chạy scene trực tiếp)
	if not GameState.enemy_grace_active:
		GameState.begin_enemy_grace(1.2)
		GameState.ensure_stage_entry_potion()

	# Force exact visible spawn frame 0: Player at x=120, camera snapped centered on Hero
	if player != null:
		player.global_position = Vector2(120, 206)
		player.visible = true
		player.z_index = 20
		if player.has_node("Camera2D"):
			var cam := player.get_node("Camera2D") as Camera2D
			cam.enabled = true
			cam.limit_left = 0
			cam.limit_right = MAP_W * TILE_SIZE
			cam.limit_top = 0
			cam.limit_bottom = 270
			cam.zoom = Vector2(1.0, 1.0)
			cam.position = Vector2(0.0, -34.0)
			cam.reset_smoothing()

	if cutscene != null and cutscene.has_method("reset_cutscene_state"):
		cutscene.reset_cutscene_state()
	if boss != null:
		if boss.has_method("reset_for_new_run"):
			boss.reset_for_new_run()
		if boss.has_signal("boss_defeated") and not boss.boss_defeated.is_connected(_on_boss_defeated):
			boss.connect("boss_defeated", _on_boss_defeated)
		if boss.has_signal("boss_intro_requested") and not boss.boss_intro_requested.is_connected(_on_boss_intro_requested):
			boss.connect("boss_intro_requested", _on_boss_intro_requested)
		if boss.has_signal("boss_phase2_requested") and not boss.boss_phase2_requested.is_connected(_on_boss_phase2_requested):
			boss.connect("boss_phase2_requested", _on_boss_phase2_requested)
		if boss.has_signal("boss_outro_requested") and not boss.boss_outro_requested.is_connected(_on_boss_outro_requested):
			boss.connect("boss_outro_requested", _on_boss_outro_requested)

	if not GameState.void_portal_sequence_requested.is_connected(_on_void_portal_requested):
		GameState.void_portal_sequence_requested.connect(_on_void_portal_requested)

	GameState.current_boss_title = "ẢNH THÂN KUISAR"
	GameState.current_boss_title_p2 = "ẢNH THÂN KUISAR — HỎA DIỄM"
	GameState.current_defeat_message = "Kuisar vẫn còn đứng vững... thử lại nhé!"
	GameState.objective_text_changed.emit("Tiêu diệt toàn bộ quái vật: 0/%d" % _total_enemies)
	_last_killed_count = 0
	_boss_summon_started = false
	_lightning_timer = randf_range(8.0, 14.0)
	_setup_tutorial_flow()


func _exit_tree() -> void:
	GameState.objective_text_changed.emit("")
	# Gỡ listener tới Autoload để không còn callback ma khi CHƠI LẠI.
	if GameState.void_portal_sequence_requested.is_connected(_on_void_portal_requested):
		GameState.void_portal_sequence_requested.disconnect(_on_void_portal_requested)


func _process(delta: float) -> void:
	_update_enemy_clear_objective()
	if _lightning_busy or GameState.cutscene_active:
		return
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(8.0, 16.0)
		_trigger_lightning_flash()


func _update_enemy_clear_objective() -> void:
	if _boss_summon_started or _total_enemies <= 0:
		return
	var alive: int = 0
	for e in _spawned_enemies:
		if e != null and is_instance_valid(e) and e.get("is_dead") != true:
			alive += 1
	var killed: int = clampi(_total_enemies - alive, 0, _total_enemies)
	if killed != _last_killed_count:
		_last_killed_count = killed
		if alive > 0:
			GameState.objective_text_changed.emit("Tiêu diệt toàn bộ quái vật: %d/%d" % [killed, _total_enemies])
		else:
			GameState.objective_text_changed.emit("")
			_boss_summon_started = true
			_trigger_kuisar_summon_sequence()


func _clamped_cam_local(world_focus: Vector2, zoom_val: float) -> Vector2:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var half_w: float = (vp_size.x * 0.5) / maxf(1.0, zoom_val)
	var half_h: float = (vp_size.y * 0.5) / maxf(1.0, zoom_val)
	var max_w: float = float(MAP_W * TILE_SIZE)
	var cx: float = clampf(world_focus.x, half_w, max_w - half_w) if half_w * 2.0 <= max_w else max_w * 0.5
	var cy: float = clampf(world_focus.y, half_h, 270.0 - half_h) if half_h * 2.0 <= 270.0 else 135.0
	if player != null and is_instance_valid(player):
		return Vector2(cx, cy) - player.global_position
	return Vector2.ZERO


func _load_summon_frames() -> Array[ImageTexture]:
	var frames: Array[ImageTexture] = []
	var img: Image = null
	var abs_path: String = ProjectSettings.globalize_path(SUMMON_SHEET_PATH)
	if FileAccess.file_exists(abs_path):
		img = Image.load_from_file(abs_path)
	if img == null or img.get_width() <= 0:
		var tex = load(SUMMON_SHEET_PATH)
		if tex is Texture2D:
			img = (tex as Texture2D).get_image()
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		push_warning("[TestArena] Không load được anim_kuisar_summon_8f.png")
		return frames

	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)

	# Downscale 1/3 bằng INTERPOLATE_NEAREST (1344x756 -> 448x252, mỗi frame 112x126 khớp đúng Kuisar!)
	var target_w: int = 448
	var target_h: int = 252
	img.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)

	var cw: int = int(target_w / 4)
	var ch: int = int(target_h / 2)
	for r in range(2):
		for c in range(4):
			var cell := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
			cell.blit_rect(img, Rect2i(c * cw, r * ch, cw, ch), Vector2i.ZERO)
			_strip_black_bg_and_corner(cell)
			frames.append(ImageTexture.create_from_image(cell))
	return frames


func _strip_black_bg_and_corner(cell: Image) -> void:
	var w: int = cell.get_width()
	var h: int = cell.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in range(w):
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in range(h):
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			continue
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var col: Color = cell.get_pixel(p.x, p.y)
		if col.r <= 0.05 and col.g <= 0.05 and col.b <= 0.05:
			cell.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
			stack.append(Vector2i(p.x + 1, p.y))
			stack.append(Vector2i(p.x - 1, p.y))
			stack.append(Vector2i(p.x, p.y + 1))
			stack.append(Vector2i(p.x, p.y - 1))
	# Dọn watermark nhỏ góc dưới-phải (nếu có đốm tách rời nhỏ < 28 pixel)
	var x0: int = maxi(0, w - 18)
	var y0: int = maxi(0, h - 18)
	var corner_pts: Array[Vector2i] = []
	for yy in range(y0, h):
		for xx in range(x0, w):
			if cell.get_pixel(xx, yy).a > 0.05:
				corner_pts.append(Vector2i(xx, yy))
	if corner_pts.size() > 0 and corner_pts.size() < 28:
		for pt in corner_pts:
			cell.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))


func _trigger_kuisar_summon_sequence() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	_set_lightning_strength(0.0, 0.0)
	GameState.objective_text_changed.emit("")
	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, 0, 1, 1)

	# Khóa/kéo camera về điểm triệu hồi Ảnh Thân Kuisar
	var cam: Camera2D = null
	if player != null and is_instance_valid(player) and player.has_node("Camera2D"):
		cam = player.get_node("Camera2D") as Camera2D
		cam.position_smoothing_enabled = false
		var target_loc: Vector2 = _clamped_cam_local(boss.global_position + Vector2(0.0, -44.0), 1.35)
		var tw_cam := create_tween().set_parallel(true)
		tw_cam.set_ignore_time_scale(true)
		tw_cam.tween_property(cam, "zoom", Vector2(1.35, 1.35), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_cam.tween_property(cam, "position", target_loc, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_cam.finished
	if not is_inside_tree():
		return

	var frames: Array[ImageTexture] = _load_summon_frames()
	if frames.size() == 8:
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		var s_glow := Sprite2D.new()
		s_glow.texture = GLOW_TEX
		s_glow.material = add_mat
		s_glow.global_position = boss.global_position + Vector2(0.0, -34.0)
		s_glow.scale = Vector2(0.8, 0.8)
		s_glow.modulate = Color(1.0, 0.22, 0.18, 0.0)
		s_glow.z_index = 21
		add_child(s_glow)

		var summon_spr := Sprite2D.new()
		summon_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		summon_spr.texture = frames[0]
		summon_spr.flip_h = true
		summon_spr.global_position = boss.global_position + Vector2(0.0, -51.0)
		summon_spr.z_index = 22
		add_child(summon_spr)

		var tw_g := create_tween()
		tw_g.set_ignore_time_scale(true)
		tw_g.tween_property(s_glow, "modulate:a", 0.62, 0.75)
		tw_g.parallel().tween_property(s_glow, "scale", Vector2(2.6, 2.6), 0.75)

		# Phát mượt frame 0 -> 7 (~1.1s, 0.1375s mỗi frame)
		var sfx := get_node_or_null("/root/SfxManager")
		if sfx != null and sfx.has_method("play_sfx"):
			sfx.call("play_sfx", "boss_roar")
		for fi in range(8):
			summon_spr.texture = frames[fi]
			if fi == 6:
				# Frame 6: Kuisar nện kiếm xuống đất -> rung camera + sóng xung kích đỏ!
				if sfx != null and sfx.has_method("play_sfx"):
					sfx.call("play_sfx", "boss_slam")
				GameState.spawn_cinematic_explosion(self, boss.global_position + Vector2(0.0, -6.0), float(FLOOR_ROW * TILE_SIZE), 1.12, Color(1.0, 0.24, 0.20, 0.22), 5.0)
				GameState.spawn_floor_range_ring(self, boss.global_position + Vector2(0.0, -2.0), 66.0, 14.0, Color(1.0, 0.30, 0.22, 0.95), 0.48)
				if player != null and is_instance_valid(player) and absf(player.global_position.x - boss.global_position.x) < 62.0:
					var push_dir: float = -1.0 if player.global_position.x <= boss.global_position.x else 1.0
					if player.has_method("apply_cinematic_knockback"):
						player.apply_cinematic_knockback(Vector2(push_dir * 165.0, -105.0), 0.38)
			await get_tree().create_timer(0.1375, true, false, true).timeout
			if not is_inside_tree():
				return

		summon_spr.queue_free()
		s_glow.queue_free()

	# Crossfade sang nhạc Boss khi triệu hồi Kuisar xong
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_boss_music"):
		mm.call("play_boss_music", 0.6, 0.0)

	# Bật sprite chính của Ảnh Thân Kuisar & chạy lời thoại Intro + vào trận
	if boss != null and is_instance_valid(boss) and boss.has_method("reveal_after_summon"):
		boss.reveal_after_summon()
	if cutscene != null and cutscene.has_method("play_intro"):
		cutscene.play_intro(player, boss)


func _build_lightning_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LightningLayer"
	layer.layer = 5 # Above world, below HUD (10) & Cutscene (60)
	add_child(layer)

	_lightning_rect = ColorRect.new()
	_lightning_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lightning_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightning_rect.color = Color(0.80, 0.90, 1.0, 0.0)
	layer.add_child(_lightning_rect)


func _set_lightning_strength(screen_alpha: float, win_alpha: float) -> void:
	if _lightning_rect != null and is_instance_valid(_lightning_rect):
		_lightning_rect.color.a = screen_alpha
	for wg in _window_glow_sprites:
		if is_instance_valid(wg):
			wg.modulate.a = win_alpha


func _trigger_lightning_flash() -> void:
	if GameState.cutscene_active:
		return
	_lightning_busy = true
	# Natural 2-beat flash: 0.06s sharp -> 0.05s pause -> 0.10s soft -> 0.20s smooth fade out
	# Max screen opacity strictly 0.20 (subtle, atmospheric, never hides Boss telegraphs)
	_set_lightning_strength(0.20, 0.88)
	await get_tree().create_timer(0.06).timeout
	if GameState.cutscene_active:
		_set_lightning_strength(0.0, 0.0)
		_lightning_busy = false
		return
	_set_lightning_strength(0.02, 0.14)
	await get_tree().create_timer(0.05).timeout
	if GameState.cutscene_active:
		_set_lightning_strength(0.0, 0.0)
		_lightning_busy = false
		return
	_set_lightning_strength(0.14, 0.62)
	await get_tree().create_timer(0.10).timeout
	var tw := create_tween().set_parallel(true)
	if _lightning_rect != null and is_instance_valid(_lightning_rect):
		tw.tween_property(_lightning_rect, "color:a", 0.0, 0.20)
	for wg in _window_glow_sprites:
		if is_instance_valid(wg):
			tw.tween_property(wg, "modulate:a", 0.0, 0.20)
	await tw.finished
	_lightning_busy = false


func _on_boss_intro_requested() -> void:
	_set_lightning_strength(0.0, 0.0)
	_despawn_regular_enemies()
	if cutscene != null and cutscene.has_method("play_intro"):
		cutscene.play_intro(player, boss)


func _despawn_regular_enemies() -> void:
	if enemies_root != null and is_instance_valid(enemies_root):
		for child in enemies_root.get_children():
			if child != null and is_instance_valid(child) and child != boss:
				if child is Node2D:
					GameState.spawn_dust(self, (child as Node2D).global_position, false)
				child.queue_free()
	for arrow in get_tree().get_nodes_in_group("enemy_arrow"):
		if is_instance_valid(arrow):
			arrow.queue_free()


func _on_boss_phase2_requested() -> void:
	_set_lightning_strength(0.0, 0.0)
	if cutscene != null and cutscene.has_method("play_phase2"):
		cutscene.play_phase2(player, boss)


func _on_boss_outro_requested() -> void:
	_set_lightning_strength(0.0, 0.0)
	if cutscene != null and cutscene.has_method("play_outro"):
		cutscene.play_outro(player, boss)


func _on_void_portal_requested(chest_pos: Vector2) -> void:
	_set_lightning_strength(0.0, 0.0)
	if cutscene != null and cutscene.has_method("play_void_portal_abduction"):
		cutscene.play_void_portal_abduction(player, chest_pos)


func _on_boss_defeated(_pos: Vector2) -> void:
	if _chest_spawned:
		return
	_chest_spawned = true
	GameState.mark_stage_cleared(maxi(1, GameState.current_stage_idx))
	var chest := CHEST_SCENE.instantiate() as Node2D
	var target_y: float = float(FLOOR_ROW * TILE_SIZE)
	# Drop chest 60px away from player (never on top of player!), clamped inside Boss Arena
	var spawn_x: float = 880.0
	if player != null and is_instance_valid(player):
		spawn_x = player.global_position.x + 60.0
		if spawn_x > 1015.0:
			spawn_x = player.global_position.x - 60.0
		spawn_x = clampf(spawn_x, 665.0, 1020.0)
	chest.position = Vector2(spawn_x, target_y - 46.0)
	add_child(chest)
	# Drop chest down onto the floor with sand dust!
	var tw := create_tween()
	tw.tween_property(chest, "position:y", target_y, 0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	GameState.spawn_dust(self, Vector2(spawn_x, target_y), false)
	GameState.shake_camera(2.8, 0.14)
	GameState.status_message.emit("Mở rương kho báu để hoàn tất!")


func _build_dense_dungeon_backdrop() -> void:
	# 1. Solid oversized masonry back wall extending far beyond all Camera2D limits (ZERO black gaps!)
	var wall_mod := Color(0.46, 0.42, 0.52, 1.0)
	for gx in range(-2, 20):
		for gy in range(-2, 7):
			var sp := Sprite2D.new()
			sp.texture = TEX_WALL_TILE
			sp.position = Vector2(float(gx * 64 + 32), float(gy * 64 + 32))
			sp.modulate = wall_mod
			sp.z_index = -18
			dungeon_decor.add_child(sp)

	# 2. Ceiling masonry blocks & hanging stalactites along top edge
	var stals: Array[Texture2D] = [TEX_STAL_1, TEX_STAL_2, TEX_STAL_3]
	for cx in range(-1, 36):
		var blk := Sprite2D.new()
		blk.texture = TEX_CEIL
		blk.position = Vector2(cx * 31 + 16, 12)
		blk.modulate = Color(0.58, 0.54, 0.64, 1.0)
		blk.z_index = -6
		dungeon_decor.add_child(blk)
		if cx % 3 == 1:
			var st := Sprite2D.new()
			st.texture = stals[absi(cx) % 3]
			st.position = Vector2(cx * 31 + 16, 36)
			st.modulate = Color(0.54, 0.50, 0.60, 1.0)
			st.z_index = -5
			dungeon_decor.add_child(st)

	# 3. Gothic vault arches, gargoyles & corner cobwebs
	for ax in [88, 224, 360, 504, 656, 800, 944]:
		var ar := Sprite2D.new()
		ar.texture = TEX_ARCH
		ar.position = Vector2(ax, 52)
		ar.modulate = Color(0.54, 0.49, 0.60, 1.0)
		ar.z_index = -10
		dungeon_decor.add_child(ar)

		var wl := Sprite2D.new()
		wl.texture = TEX_COBWEB_L
		wl.position = Vector2(ax - 26, 34)
		wl.modulate = Color(0.72, 0.72, 0.80, 0.48)
		wl.z_index = -8
		dungeon_decor.add_child(wl)

		var wr := Sprite2D.new()
		wr.texture = TEX_COBWEB_R
		wr.position = Vector2(ax + 26, 34)
		wr.modulate = Color(0.72, 0.72, 0.80, 0.48)
		wr.z_index = -8
		dungeon_decor.add_child(wr)

	for gx in [120, 444, 768]:
		var gl := Sprite2D.new()
		gl.texture = TEX_GARGOYLE_L
		gl.position = Vector2(gx - 22, 62)
		gl.modulate = Color(0.56, 0.52, 0.62, 1.0)
		gl.z_index = -7
		dungeon_decor.add_child(gl)
		var gr := Sprite2D.new()
		gr.texture = TEX_GARGOYLE_R
		gr.position = Vector2(gx + 22, 62)
		gr.modulate = Color(0.56, 0.52, 0.62, 1.0)
		gr.z_index = -7
		dungeon_decor.add_child(gr)

	# 4. Tall Gothic windows with stormy sky + slanted pixel rain + lightning STRICTLY clipped behind arch!
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in range(6):
		var wx: float = 150.0 + float(i * 165)
		var wy: float = 116.0
		var frame_tex: Texture2D = TEX_WIN_1_OPEN if i % 2 == 0 else TEX_WIN_2_OPEN
		var glow_tex: Texture2D = TEX_WIN_1_GLOW if i % 2 == 0 else TEX_WIN_2_GLOW

		# Clipped stormy night sky silhouette matching exact Gothic arch opening
		# MUST use self_modulate so rain & lightning children keep full brightness!
		var sky_clip := Sprite2D.new()
		sky_clip.texture = glow_tex
		sky_clip.position = Vector2(wx, wy)
		sky_clip.self_modulate = Color(0.035, 0.055, 0.115, 1.0)
		sky_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		sky_clip.z_index = -14
		dungeon_decor.add_child(sky_clip)

		# Slanted crisp 1x4px pixel rain strictly inside window opening (~15 deg slant)
		var rain := CPUParticles2D.new()
		rain.texture = RAIN_TEX
		rain.position = Vector2(6.0, -24.0)
		rain.amount = 12
		rain.lifetime = 0.48
		rain.preprocess = 0.48
		rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		rain.emission_rect_extents = Vector2(14.0, 2.0)
		rain.direction = Vector2(-0.26, 0.96)
		rain.spread = 2.0
		rain.gravity = Vector2.ZERO
		rain.initial_velocity_min = 108.0
		rain.initial_velocity_max = 142.0
		rain.angle_min = 14.0
		rain.angle_max = 16.0
		rain.color = Color(0.70, 0.82, 0.96, 0.72)
		sky_clip.add_child(rain)

		# Lightning cold blue-white window glow (ADD, hidden until thunder strikes)
		var w_glow := Sprite2D.new()
		w_glow.texture = glow_tex
		w_glow.material = add_mat
		w_glow.modulate = Color(0.78, 0.90, 1.0, 0.0)
		sky_clip.add_child(w_glow)
		_window_glow_sprites.append(w_glow)

		# Gothic stone arch frame drawn cleanly OVER sky/rain/lightning
		var win_frame := Sprite2D.new()
		win_frame.texture = frame_tex
		win_frame.position = Vector2(wx, wy)
		win_frame.modulate = Color(0.76, 0.74, 0.84, 1.0)
		win_frame.z_index = -13
		dungeon_decor.add_child(win_frame)

	# 5. Carved stone wall reliefs & towering columns
	for rx in [72, 232, 392, 560, 720, 892, 1004]:
		var rl := Sprite2D.new()
		rl.texture = TEX_RELIEF_1 if (rx % 2 == 0) else TEX_RELIEF_2
		rl.position = Vector2(rx, 152)
		rl.modulate = Color(0.50, 0.46, 0.56, 1.0)
		rl.z_index = -12
		dungeon_decor.add_child(rl)

	for px in [56, 112, 296, 444, 624, 768, 916, 1028]:
		var pl := Sprite2D.new()
		pl.texture = TEX_PILLAR_1 if (px % 4 == 0) else TEX_PILLAR_2
		pl.position = Vector2(px, 168)
		pl.modulate = Color(0.62, 0.58, 0.68, 1.0)
		pl.z_index = -9
		dungeon_decor.add_child(pl)

	# 6. Wooden scaffolds in ruins corridor
	for sx in [210, 560]:
		var sc := Sprite2D.new()
		sc.texture = TEX_SCAFF_1 if sx == 210 else TEX_SCAFF_2
		sc.position = Vector2(sx, 174)
		sc.modulate = Color(0.66, 0.60, 0.56, 1.0)
		sc.z_index = -7
		dungeon_decor.add_child(sc)

	# 7. Swaying iron cages & chains hung from ceiling
	var cage_xs: Array[int] = [184, 340, 520, 740, 920]
	for idx in range(cage_xs.size()):
		var holder := Node2D.new()
		holder.position = Vector2(cage_xs[idx], 22)
		holder.z_index = -4
		holder.set_script(SWAY_SCRIPT)
		var sp := Sprite2D.new()
		sp.texture = TEX_CAGE_1 if idx % 2 == 0 else TEX_CAGE_2
		sp.position = Vector2(0, 32 if idx % 2 == 0 else 26)
		sp.modulate = Color(0.68, 0.66, 0.74, 1.0)
		holder.add_child(sp)
		dungeon_decor.add_child(holder)

	for chx in [148, 256, 412, 598, 668, 860, 984]:
		var ch := Node2D.new()
		ch.position = Vector2(chx, 22)
		ch.z_index = -5
		ch.set_script(SWAY_SCRIPT)
		var csp := Sprite2D.new()
		csp.texture = TEX_CHAIN_V if (chx % 3 != 0) else TEX_CHAIN_U
		csp.position = Vector2(0, 20)
		csp.modulate = Color(0.64, 0.60, 0.68, 1.0)
		ch.add_child(csp)
		dungeon_decor.add_child(ch)

	# 8. Very subtle floating dungeon dust motes
	var dust := CPUParticles2D.new()
	dust.position = Vector2(544.0, 128.0)
	dust.z_index = 2
	dust.texture = DUST_SPECK_TEX
	dust.amount = 18
	dust.lifetime = 6.5
	dust.preprocess = 3.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(540.0, 76.0)
	dust.direction = Vector2(0.4, -0.3)
	dust.spread = 180.0
	dust.gravity = Vector2(0.0, 1.5)
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 8.0
	dust.scale_amount_min = 0.45
	dust.scale_amount_max = 0.72
	dust.color = Color(0.84, 0.80, 0.74, 0.30)
	dungeon_decor.add_child(dust)


func _build_tileset_and_map() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src := TileSetAtlasSource.new()
	src.texture = TILESET_TEX
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)

	var solid_poly := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	])

	for r in range(8):
		for c in range(14):
			var coord := Vector2i(c, r)
			src.create_tile(coord)
			var td := src.get_tile_data(coord, 0)
			if (r == 0 and (c <= 6 or c >= 12)) or (r == 1 and (c <= 6 or c >= 12)) or (r == 7 and c == 13):
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, solid_poly)
			elif r == 4 and c <= 2:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, solid_poly)

	ts.add_source(src, 0)
	ground_layer.tile_set = ts
	bg_arch_layer.tile_set = ts

	for x in range(MAP_W):
		if x >= 24 and x <= 26:
			ground_layer.set_cell(Vector2i(x, FLOOR_ROW), 0, Vector2i(0, 6))
			ground_layer.set_cell(Vector2i(x, FLOOR_ROW + 1), 0, Vector2i(1, 1))
		else:
			var top_c: int = 1 if (x % 3 == 0) else (2 if x % 3 == 1 else 4)
			ground_layer.set_cell(Vector2i(x, FLOOR_ROW), 0, Vector2i(top_c, 0))
			ground_layer.set_cell(Vector2i(x, FLOOR_ROW + 1), 0, Vector2i(1 if x % 2 == 0 else 4, 1))
		for y in range(FLOOR_ROW + 2, MAP_H):
			var deep := Vector2i(12, 0) if y == FLOOR_ROW + 2 else (Vector2i(13, 0) if y == FLOOR_ROW + 3 else Vector2i(13, 7))
			ground_layer.set_cell(Vector2i(x, y), 0, deep)

	# Side walls sealing left and right ends
	for y in range(0, FLOOR_ROW):
		ground_layer.set_cell(Vector2i(0, y), 0, Vector2i(12, 1))
		ground_layer.set_cell(Vector2i(MAP_W - 1, y), 0, Vector2i(13, 1))

	# Small ruin stair left side
	ground_layer.set_cell(Vector2i(3, FLOOR_ROW - 1), 0, Vector2i(0, 4))
	ground_layer.set_cell(Vector2i(4, FLOOR_ROW - 1), 0, Vector2i(1, 4))
	ground_layer.set_cell(Vector2i(4, FLOOR_ROW - 2), 0, Vector2i(2, 4))

	# Rich floor-edge rubble, cracked bricks, barrels, crates, ancient runes
	bg_arch_layer.set_cell(Vector2i(2, FLOOR_ROW - 1), 0, Vector2i(4, 7))
	bg_arch_layer.set_cell(Vector2i(9, FLOOR_ROW - 1), 0, Vector2i(5, 7))
	bg_arch_layer.set_cell(Vector2i(14, FLOOR_ROW - 1), 0, Vector2i(7, 7))
	bg_arch_layer.set_cell(Vector2i(18, FLOOR_ROW - 1), 0, Vector2i(4, 5))
	bg_arch_layer.set_cell(Vector2i(30, FLOOR_ROW - 1), 0, Vector2i(5, 7))
	bg_arch_layer.set_cell(Vector2i(33, FLOOR_ROW - 1), 0, Vector2i(8, 7))
	bg_arch_layer.set_cell(Vector2i(49, FLOOR_ROW - 1), 0, Vector2i(6, 7))
	bg_arch_layer.set_cell(Vector2i(58, FLOOR_ROW - 1), 0, Vector2i(8, 7))
	bg_arch_layer.set_cell(Vector2i(63, FLOOR_ROW - 1), 0, Vector2i(7, 7))


func _build_one_way_platforms() -> void:
	# Multi-tier dungeon architecture using ALL 7 extracted pieces from sheet_dungeon_platforms.png.
	# Every top surface has one_way_collision = true (Down + Jump drops straight through cleanly!).
	# Format: [texture, center_x, top_y, solid_top_offset_y, col_width_override, col_x_offset, extend_chains]
	var specs: Array = [
		# 1. Ascending stone stairs near dungeon entrance (sits flush on floor y=208)
		[TEX_PLAT_STAIRS,      134.0, 172.0,  1.0, 56.0, 16.0, false],
		# 2. Grand arched stone bridge (sits flush on floor y=208)
		[TEX_PLAT_ARCH_BRIDGE, 250.0, 162.0,  0.0, 92.0,  0.0, false],
		# 3. Floating step block launch pad before spike pit
		[TEX_PLAT_STEP,        340.0, 168.0,  1.0, 36.0,  0.0, false],
		# 4. Chain-suspended wooden platform high above spike pit (chains extended to ceiling!)
		[TEX_PLAT_CHAIN_WOOD,  420.0, 148.0, 37.0, 64.0,  0.0, true],
		# 5. Gothic stone balcony overlook
		[TEX_PLAT_BALCONY,     524.0, 158.0,  5.0, 52.0,  0.0, false],
		# 6. Iron-trimmed wooden scaffold grounded at Boss Arena entry
		[TEX_PLAT_SCAFFOLD,    616.0, 172.0,  1.0, 62.0,  0.0, false],
		# 7. Broken stone pillar top inside Boss Arena (left dodge perch, grounded on floor)
		[TEX_PLAT_PILLAR,      736.0, 162.0,  0.0, 44.0,  0.0, false],
		# 8. Boss Arena mid stepping block
		[TEX_PLAT_STEP,        850.0, 178.0,  1.0, 36.0,  0.0, false],
		# 9. Boss Arena right gothic balcony dodge perch
		[TEX_PLAT_BALCONY,     960.0, 160.0,  5.0, 52.0,  0.0, false],
	]
	for sp in specs:
		_create_arch_platform(sp[0], float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]), float(sp[5]), bool(sp[6]))


func _create_arch_platform(tex: Texture2D, center_x: float, top_y: float, solid_top_y: float, col_w: float, col_ox: float, extend_chains: bool) -> void:
	var body := StaticBody2D.new()
	body.add_to_group("one_way_platform")
	body.collision_layer = 1
	body.collision_mask = 0
	var col_center_x: float = center_x + col_ox
	body.position = Vector2(col_center_x, top_y)
	body.z_index = -1

	# Metadata lets Skeleton Archer AI discover & hop accurately between all architectural ledges!
	body.set_meta("top_y", top_y)
	body.set_meta("left_x", col_center_x - col_w * 0.5)
	body.set_meta("right_x", col_center_x + col_w * 0.5)

	# Extend vertical iron chains up to ceiling (y=18) for suspended wooden platform
	if extend_chains:
		var chain_top_world_y: float = top_y - solid_top_y
		for sx in [-20.0, 20.0]:
			var cy: float = chain_top_world_y - 12.0
			while cy > 14.0:
				var ch := Sprite2D.new()
				ch.texture = TEX_CHAIN_V
				ch.position = Vector2(sx - col_ox, cy - top_y)
				ch.modulate = Color(0.68, 0.64, 0.72, 1.0)
				ch.z_index = -2
				body.add_child(ch)
				cy -= 28.0

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	var tex_sz: Vector2 = tex.get_size()
	spr.position = Vector2(-tex_sz.x * 0.5 - col_ox, -solid_top_y)
	spr.modulate = Color(0.88, 0.85, 0.92, 1.0)
	body.add_child(spr)

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(col_w, 8.0)
	cs.shape = rect
	cs.position = Vector2(0.0, 4.0)
	cs.one_way_collision = true
	cs.one_way_collision_margin = 6.0
	body.add_child(cs)

	add_child(body)


func _make_strip_frames(tex: Texture2D, fw: int, fh: int, count: int, fps: float) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("loop")
	sf.set_animation_speed("loop", fps)
	sf.set_animation_loop("loop", true)
	for i in range(count):
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(i * fw, 0, fw, fh)
		sf.add_frame("loop", a)
	return sf


func _spawn_animated_env_fx() -> void:
	var torch_sf := _make_strip_frames(TEX_TORCH_4F, 24, 34, 4, 7.5)
	var banner_sf := _make_strip_frames(TEX_BANNER_4F, 38, 38, 4, 5.5)
	var rune_sf := _make_strip_frames(TEX_RUNE_4F, 36, 36, 4, 4.5)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# More animated wall torches with warm orange ADD glow
	for tx in [4, 10, 16, 22, 29, 36, 42, 48, 55, 62]:
		var n := Node2D.new()
		n.position = Vector2(tx * 16 + 8, (FLOOR_ROW - 2) * 16 + 4)
		n.z_index = 4
		n.set_meta("is_torch", true)
		n.set_script(LANTERN_SCRIPT)

		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = torch_sf
		anim.play("loop")
		anim.frame = randi() % 4
		n.add_child(anim)

		var glow := Sprite2D.new()
		glow.name = "GlowSprite"
		glow.texture = GLOW_TEX
		glow.material = add_mat
		glow.position = Vector2(0, -6)
		glow.modulate = Color(1.0, 0.58, 0.20, 0.42)
		glow.scale = Vector2(1.48, 1.48)
		n.add_child(glow)
		lights_root.add_child(n)

	# Animated tattered red banners fluttering in dungeon draft
	for bx in [112, 296, 444, 624, 768, 916]:
		var bn := AnimatedSprite2D.new()
		bn.sprite_frames = banner_sf
		bn.position = Vector2(bx, 118)
		bn.z_index = -3
		bn.modulate = Color(0.86, 0.80, 0.82, 1.0)
		bn.play("loop")
		bn.frame = randi() % 4
		dungeon_decor.add_child(bn)

	# Animated glowing ancient runes along dungeon base
	for rx in [14, 19, 35, 41, 52, 60]:
		var rn := Node2D.new()
		rn.position = Vector2(rx * 16 + 8, (FLOOR_ROW - 1) * 16 - 2)
		rn.z_index = 3
		rn.set_meta("is_torch", false)
		rn.set_script(LANTERN_SCRIPT)

		var ranim := AnimatedSprite2D.new()
		ranim.sprite_frames = rune_sf
		ranim.play("loop")
		ranim.frame = randi() % 4
		rn.add_child(ranim)

		var rglow := Sprite2D.new()
		rglow.name = "GlowSprite"
		rglow.texture = GLOW_TEX
		rglow.material = add_mat
		rglow.position = Vector2(0, -2)
		rglow.modulate = Color(0.24, 0.9, 1.0, 0.34)
		rglow.scale = Vector2(1.12, 1.12)
		rn.add_child(rglow)
		lights_root.add_child(rn)


func _spawn_spike_hazard() -> void:
	var area := Area2D.new()
	area.position = Vector2(25 * 16 + 8, FLOOR_ROW * 16 + 8)
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(SPIKE_SCRIPT)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(46, 12)
	cs.shape = rect
	area.add_child(cs)
	hazards_root.add_child(area)


func _spawn_mid_stage_health_pickups() -> void:
	# Điểm hồi máu giữa ải (Ch.1): tối thiểu 1 rương thuốc/điểm hồi.
	var hp_scene: PackedScene = load("res://scenes/world/HealthDrop.tscn") as PackedScene
	if hp_scene == null:
		return
	var y := float(FLOOR_ROW * TILE_SIZE) - 8.0
	var mid_x := float(MAP_W * TILE_SIZE) * 0.46
	for i in range(2):
		var d := hp_scene.instantiate()
		if d == null:
			continue
		d.global_position = Vector2(mid_x + float(i) * 18.0, y)
		add_child(d)


func _spawn_enemy_wave() -> void:
	var fy: float = float(FLOOR_ROW * TILE_SIZE) - 2.0
	var spawns: Array = [
		[MUMMY_SCENE, Vector2(265, fy)],
		[SCORPION_SCENE, Vector2(352, fy)],
		[ARCHER_SCENE, Vector2(420, 146.0)], # High suspended wood bridge above spike pit!
		[GUARD_SCENE, Vector2(482, fy)],    # Heavy stone shield guard!
		[BAT_SCENE, Vector2(516, 76.0)],
		[ARCHER_SCENE, Vector2(560, 156.0)], # High gothic balcony overlook!
	]
	_spawned_enemies.clear()
	for entry in spawns:
		var sc: PackedScene = entry[0]
		var pos: Vector2 = entry[1]
		var e := sc.instantiate() as Node2D
		e.position = pos
		e.z_index = 20
		e.visible = true
		enemies_root.add_child(e)
		# Ch.1-2: dịu nhịp đánh để người mới có cửa phản ứng.
		if e.get("attack_cooldown") != null:
			e.set("attack_cooldown", float(e.get("attack_cooldown")) + 0.32)
		if e.get("detect_range") != null:
			e.set("detect_range", minf(float(e.get("detect_range")), 118.0))
		_spawned_enemies.append(e)
	_total_enemies = _spawned_enemies.size()


func _setup_tutorial_flow() -> void:
	if GameState.tutorial_return_pending:
		GameState.tutorial_return_pending = false
		# Đặt trắng + zoom 1.48 ngay lập tức để không lóe khung hình 1.0
		GameState.cutscene_active = true
		_set_mobs_frozen(true)
		var cam := _get_player_cam()
		if cam != null:
			cam.reset_smoothing()
			cam.position_smoothing_enabled = false
			cam.zoom = Vector2(1.48, 1.48)
			cam.position = Vector2(0.0, -22.0)
		var fx := _get_or_make_white_flash_layer()
		var rect: ColorRect = fx["rect"]
		rect.color = Color(1.0, 1.0, 1.0, 1.0)
		call_deferred("_run_tutorial_return_fade", fx)
		return
	if not GameState.tutorial_done:
		call_deferred("_run_tutorial_intro")
		return
	# Đã hoàn thành Tutorial: đảm bảo input, HUD & quái luôn mở khóa bình thường
	get_tree().paused = false
	Engine.time_scale = 1.0
	GameState.cutscene_active = false
	if player != null and is_instance_valid(player):
		player.set_physics_process(true)
		player.set_process(true)
		player.set_process_input(true)
		player.set_process_unhandled_input(true)
	_set_mobs_frozen(false)
	GameState.hud_visible_changed.emit(true)


func _get_player_cam() -> Camera2D:
	if player != null and is_instance_valid(player) and player.has_node("Camera2D"):
		return player.get_node("Camera2D") as Camera2D
	return null


func _set_mobs_frozen(frozen: bool) -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n):
			n.set_physics_process(not frozen)
			n.set_process(not frozen)
	# Quái trong root này (kể cả chưa vào group)
	if enemies_root != null:
		for n in enemies_root.get_children():
			if is_instance_valid(n):
				n.set_physics_process(not frozen)
				n.set_process(not frozen)
	# Chú chó
	var dog := get_node_or_null("DogCompanion")
	if dog != null and is_instance_valid(dog):
		dog.set_physics_process(not frozen)
		dog.set_process(not frozen)


func _get_or_make_white_flash_layer() -> Dictionary:
	# Tái dùng flash trắng đã giữ qua scene change (nếu có) để không lóe
	if GameState.has_meta("tutorial_white_flash"):
		var old_layer = GameState.get_meta("tutorial_white_flash")
		if is_instance_valid(old_layer) and old_layer is CanvasLayer:
			GameState.remove_meta("tutorial_white_flash")
			var rect_old := (old_layer as CanvasLayer).get_node_or_null("WhiteFlash") as ColorRect
			if rect_old == null:
				rect_old = (old_layer as CanvasLayer).get_node_or_null("ColorRect") as ColorRect
			if rect_old != null:
				(old_layer as CanvasLayer).layer = 120
				if old_layer.get_parent() != get_tree().root:
					if old_layer.get_parent() != null:
						old_layer.get_parent().remove_child(old_layer)
					get_tree().root.add_child(old_layer)
				return {"layer": old_layer, "rect": rect_old}
		GameState.remove_meta("tutorial_white_flash")
	return _make_white_flash_layer()


func _make_white_flash_layer() -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.name = "WhiteFlash"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.offset_right = 0.0
	rect.offset_bottom = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1.0, 1.0, 1.0, 0.0)
	rect.visible = true
	layer.add_child(rect)
	add_child(layer)
	return {"layer": layer, "rect": rect}


func _run_tutorial_intro() -> void:
	# Chờ SceneTransition mở sáng màn Ải 1 xong
	if SceneTransition != null and SceneTransition.has_signal("transition_opened"):
		if SceneTransition.is_transitioning():
			await SceneTransition.transition_opened
		else:
			# Đang chạy trực tiếp scene: vẫn chờ 1 frame cho ổn định
			await get_tree().process_frame
	else:
		await get_tree().process_frame

	if not is_inside_tree() or GameState.tutorial_done:
		return

	GameState.cutscene_active = true
	_set_mobs_frozen(true)

	var cam := _get_player_cam()
	var cam_start_pos := Vector2.ZERO
	if cam != null:
		cam.reset_smoothing()
		cam.position_smoothing_enabled = false
		cam.zoom = Vector2(1.0, 1.0)
		cam_start_pos = cam.position

	# Zoom mượt vào ông lão (1.0 -> 1.48 trong 0.85s), tâm về nhân vật chính
	if cam != null and is_instance_valid(cam):
		var tw_cam := create_tween().set_parallel(true)
		tw_cam.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_cam.tween_property(cam, "zoom", Vector2(1.48, 1.48), 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw_cam.tween_property(cam, "position", Vector2(0.0, -22.0), 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await tw_cam.finished
	if not is_inside_tree():
		return

	# Lóe tia sáng trắng-xanh nhẹ quanh ông lão
	_spawn_intro_white_cyan_glow()
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_inside_tree():
		return

	# Loé sáng trắng toàn màn hình -> chuyển Tutorial
	var fx := _make_white_flash_layer()
	var rect: ColorRect = fx["rect"]
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(rect, "color:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.15, true, false, true).timeout
	if not is_inside_tree():
		return
	# Chuyển thẳng sang Tutorial White Realm (giữ flash trắng để không lóe)
	GameState.cutscene_active = false
	var layer: CanvasLayer = fx.get("layer", null)
	if layer != null and is_instance_valid(layer):
		if layer.get_parent() != null:
			layer.get_parent().remove_child(layer)
		get_tree().root.add_child(layer)
		GameState.set_meta("tutorial_white_flash", layer)
	get_tree().change_scene_to_file("res://scenes/ui/TutorialWhiteRealm.tscn")


func _spawn_intro_white_cyan_glow() -> void:
	# Vệt sáng trắng-xanh nhẹ quanh ông lão (không dùng PointLight2D/WorldEnvironment)
	if player == null or not is_instance_valid(player):
		return
	var glow := Sprite2D.new()
	glow.texture = GLOW_TEX
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.modulate = Color(0.75, 1.0, 1.0, 0.0)
	glow.scale = Vector2(0.4, 0.4)
	glow.global_position = player.global_position + Vector2(0.0, -18.0)
	glow.z_index = 30
	add_child(glow)
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(glow, "modulate:a", 0.75, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow, "scale", Vector2(2.2, 2.2), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(glow, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void:
		if is_instance_valid(glow):
			glow.queue_free()
	)


func _run_tutorial_return_fade(fx: Dictionary) -> void:
	# Vừa trở về từ Tutorial: màn đang trắng, zoom đang ở mức gần (đã đặt sẵn)
	if player != null and is_instance_valid(player):
		player.velocity = Vector2.ZERO
	var cam := _get_player_cam()
	var rect: ColorRect = fx["rect"]

	# Chờ 1 frame để scene ổn định
	await get_tree().process_frame
	if not is_inside_tree():
		return

	# Fade trắng 1 -> 0 trong 0.45s + zoom 1.48 -> 1.0 trong 0.55s
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if cam != null and is_instance_valid(cam):
		tw.tween_property(cam, "zoom", Vector2(1.0, 1.0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "position", Vector2(0.0, -34.0), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return

	# Mở khóa điều khiển + quái + chó, bắt đầu Ải 1 chính thức
	if cam != null and is_instance_valid(cam):
		cam.position_smoothing_enabled = true
		cam.reset_smoothing()
	get_tree().paused = false
	Engine.time_scale = 1.0
	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)
	if player != null and is_instance_valid(player):
		player.set_physics_process(true)
		player.set_process(true)
		player.set_process_input(true)
		player.set_process_unhandled_input(true)
	_set_mobs_frozen(false)
	GameState.begin_enemy_grace(0.8)
	GameState.ensure_stage_entry_potion()

	var layer: CanvasLayer = fx["layer"]
	if is_instance_valid(layer):
		layer.queue_free()
