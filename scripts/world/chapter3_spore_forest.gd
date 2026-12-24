extends Node2D

# Chương 3: Rừng Bào Tử Tối — 1 dải panorama 8:1 (2160x270), 1 sàn phẳng liên tục.
const WORLD_W: float = 2160.0
const WORLD_H: float = 270.0
# Mặt trên gạch lát sàn đo từ panorama (băng đáy đặc liên tục từ ~y=200 trở xuống).
const FLOOR_Y: float = 200.0

# 4 bệ đá phẳng ngang (đo từ ảnh) — one_way 6px. Rect2(x, top_y, width, 6).
const PLATFORMS: Array[Rect2] = [
	Rect2(180.0, 150.0, 200.0, 6.0),
	Rect2(700.0, 116.0, 180.0, 6.0),
	Rect2(1180.0, 116.0, 180.0, 6.0),
	Rect2(1560.0, 150.0, 200.0, 6.0),
]

const BG_PATH: String = "res://assets/dark_sheets/bg_ch3_panorama_2160x270.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const FONT_PATH: String = "res://assets/fonts/VT323-Regular.ttf"

const BEETLE_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_beetle.gd")
const MUSHROOM_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_mushroom.gd")
const BAT_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_spore_bat.gd")
const SLIME_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_moss_slime.gd")
const CRAWLER_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_root_crawler.gd")
const ARCHER_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_vine_archer.gd")
const GOLEM_SCRIPT: GDScript = preload("res://scripts/boss/ch3_golem_miniboss.gd")
const CHEST_SCRIPT: GDScript = preload("res://scripts/world/ch3_potion_chest.gd")

# 1 rương thuốc ở giữa map.
const CHEST_SPOTS: Array[Vector2] = [
	Vector2(1080.0, FLOOR_Y),
]

const TORCH_GLOWS: Array[Vector3] = [
	Vector3(246, 90, 0.82), Vector3(560, 136, 0.84),
	Vector3(900, 88, 0.80), Vector3(1260, 92, 0.82),
	Vector3(1600, 100, 0.84), Vector3(1960, 96, 0.86),
]

const CYAN_GLOWS: Array[Vector3] = [
	Vector3(370, 90, 1.0), Vector3(760, 95, 0.90),
	Vector3(1080, 90, 1.0), Vector3(1460, 95, 0.92),
	Vector3(1880, 100, 0.86),
]

@onready var player: CharacterBody2D = $Player
@onready var dog: CharacterBody2D = $DogCompanion

var _add_mat: CanvasItemMaterial = null
var _torch_nodes: Array[Dictionary] = []
var _cyan_nodes: Array[Dictionary] = []
var _mist_sprites: Array[Dictionary] = []

var _golem: CharacterBody2D = null
var _golem_defeated: bool = false
var _miniboss_summon_started: bool = false

var _gate_active: bool = false
var _gate_entered: bool = false
var _gate_node: Node2D = null
var _gate_glow: Sprite2D = null
var _gate_label: Label = null

var _time: float = 0.0
var _pixel_font: Font = null
var _last_objective_text: String = ""

var _slow_timer: float = 0.0
var _slow_ring: Line2D = null
var _mobs: Array[Node] = []
var _intro_played: bool = false
var _stage_assets: Dictionary = {}
var _cine: Node = null
var _puff_pool: Array[CPUParticles2D] = []

const STAGE_ASSET_PATHS: Array[String] = [
	"res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png",
	"res://assets/dark_sheets/vfx_ch3_miniboss_skills_8f.png",
]

func _ready() -> void:
	GameState.begin_stage_session()
	GameState.current_scene_is_shop = false
	GameState.current_stage_idx = 3
	GameState.set_meta("current_chapter_id", 3)
	GameState.current_boss_title = "HỘ VỆ ĐÁ RÊU"
	GameState.current_boss_title_p2 = "THẦN MỘC HƯ VÔ"
	GameState.current_defeat_message = "Hộ Vệ Đá Rêu vẫn canh giữ cổng rừng... thử lại nhé!"
	GameState.record_last_location("res://scenes/Chapter3SporeForest.tscn", -1.0)

	var clk := get_node_or_null("/root/DayNightClock")
	if clk != null and clk.has_method("set_hub_active"):
		clk.call("set_hub_active", false)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", false)
	GameState.enter_stage_music()

	if ResourceLoader.exists(FONT_PATH):
		_pixel_font = load(FONT_PATH) as Font
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_preload_stage_assets()
	_build_backgrounds()
	_build_collisions_and_platforms()
	_build_ambient_fx()
	_build_gate()
	_spawn_random_chest()
	_spawn_enemies()
	_setup_cinematic()

	if player != null:
		player.global_position = Vector2(72.0, FLOOR_Y - 2.0)
		player.floor_snap_length = 6.0
		player.floor_max_angle = 0.85
		GameState.carry_hp = -1
		GameState.carry_energy = -1.0
		if player.has_method("full_heal"):
			player.call("full_heal")
		player.set("_invuln_timer", 0.0)
		player.set("_hurt_timer", 0.0)
		if player.has_node("Camera2D"):
			var cam := player.get_node("Camera2D") as Camera2D
			cam.enabled = true
			cam.limit_left = 0
			cam.limit_right = int(WORLD_W)
			cam.limit_top = 0
			cam.limit_bottom = int(WORLD_H)
			cam.zoom = Vector2(1.0, 1.0)
			cam.position = Vector2(0.0, -34.0)
			cam.reset_smoothing()
	if dog != null:
		dog.global_position = Vector2(44.0, FLOOR_Y - 2.0)

	GameState.begin_enemy_grace(0.9)
	GameState.ensure_stage_entry_potion()
	if player != null and is_instance_valid(player) and player.has_method("_sync_potions_from_inventory"):
		player.call("_sync_potions_from_inventory")
		if player.has_method("_emit_hud_stats"):
			player.call("_emit_hud_stats")
	var hud := get_tree().get_first_node_in_group("action_hud")
	if hud != null and hud.has_method("refresh_state_snapshot"):
		hud.call("refresh_state_snapshot")
	GameState.hud_visible_changed.emit(true)
	_update_mob_counter()
	GameState.status_message.emit("Chương 3 — Rừng Bào Tử Tối")
	GameState.lock_saves()
	_ensure_fade_off()
	call_deferred("_play_intro_cutscene")


func _exit_tree() -> void:
	_last_objective_text = ""
	_emit_objective_text("")
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	Engine.time_scale = 1.0
	GameState.reset_time_scale()
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	GameState.trim_pool()
	GameState.unlock_saves()
	for scr in [BEETLE_SCRIPT, MUSHROOM_SCRIPT, BAT_SCRIPT, SLIME_SCRIPT, CRAWLER_SCRIPT, ARCHER_SCRIPT]:
		scr.clear_sheet_shared_cache()
	ARCHER_SCRIPT.clear_arrow_pool()
	_release_stage_assets()

func _build_backgrounds() -> void:
	var spr := Sprite2D.new()
	spr.name = "BgPanorama"
	spr.centered = false
	spr.position = Vector2.ZERO
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = -10
	var tex := _load_tex_safe(BG_PATH)
	if tex != null:
		spr.texture = tex
	add_child(spr)
	_ensure_puff_pool()
	_slow_ring = Line2D.new()
	_slow_ring.width = 2.0
	_slow_ring.default_color = Color(0.34, 0.92, 0.42, 0.0)
	_slow_ring.z_index = 19
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(21):
		var a := float(i) / 20.0 * TAU
		pts.append(Vector2(cos(a) * 18.0, sin(a) * 6.0))
	_slow_ring.points = pts
	add_child(_slow_ring)

func _build_collisions_and_platforms() -> void:
	# 1 sàn phẳng duy nhất
	var floor_body := StaticBody2D.new()
	floor_body.name = "Ground"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	add_child(floor_body)
	var floor_col := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(WORLD_W + 60.0, 40.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector2(WORLD_W * 0.5, FLOOR_Y + 20.0)
	floor_body.add_child(floor_col)

	# Bệ đá phẳng ngang one-way 6px
	for i in range(PLATFORMS.size()):
		var r: Rect2 = PLATFORMS[i]
		var pb := StaticBody2D.new()
		pb.name = "Platform%d" % i
		pb.collision_layer = 1
		pb.collision_mask = 0
		pb.add_to_group("one_way_platform")
		pb.set_meta("top_y", r.position.y)
		pb.set_meta("left_x", r.position.x)
		pb.set_meta("right_x", r.position.x + r.size.x)
		add_child(pb)
		var pc := CollisionShape2D.new()
		var ps := RectangleShape2D.new()
		ps.size = Vector2(r.size.x, 6.0)
		pc.shape = ps
		pc.position = Vector2(r.position.x + r.size.x * 0.5, r.position.y + 3.0)
		pc.one_way_collision = true
		pb.add_child(pc)

func _build_gate() -> void:
	_gate_node = Node2D.new()
	_gate_node.name = "StoneGate"
	_gate_node.position = Vector2(1960.0, FLOOR_Y)
	_gate_node.z_index = 5
	add_child(_gate_node)

	# khung cổng đá
	var pillar_l := ColorRect.new()
	pillar_l.color = Color(0.18, 0.16, 0.14, 1.0)
	pillar_l.size = Vector2(10, 86)
	pillar_l.position = Vector2(-28, -86)
	pillar_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate_node.add_child(pillar_l)
	var pillar_r := ColorRect.new()
	pillar_r.color = Color(0.18, 0.16, 0.14, 1.0)
	pillar_r.size = Vector2(10, 86)
	pillar_r.position = Vector2(18, -86)
	pillar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate_node.add_child(pillar_r)
	var top := ColorRect.new()
	top.color = Color(0.22, 0.2, 0.18, 1.0)
	top.size = Vector2(56, 10)
	top.position = Vector2(-28, -92)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gate_node.add_child(top)

	_gate_glow = Sprite2D.new()
	_gate_glow.texture = TEX_GLOW
	_gate_glow.material = _add_mat
	_gate_glow.position = Vector2(0, -46)
	_gate_glow.scale = Vector2(1.4, 1.8)
	_gate_glow.modulate = Color(0.3, 0.95, 1.0, 0.0)
	_gate_node.add_child(_gate_glow)

	_gate_label = Label.new()
	_gate_label.text = "VÀO CỔNG"
	_gate_label.position = Vector2(-34, -118)
	_gate_label.modulate = Color(0.85, 0.95, 1.0, 0.0)
	_gate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _pixel_font:
		_gate_label.add_theme_font_override("font", _pixel_font)
	_gate_label.add_theme_font_size_override("font_size", 10)
	_gate_node.add_child(_gate_label)

func _activate_gate() -> void:
	if _gate_active:
		return
	_gate_active = true
	if _gate_glow:
		_gate_glow.modulate = Color(0.35, 0.98, 1.0, 0.65)
	if _gate_label:
		_gate_label.modulate = Color(0.85, 0.98, 1.0, 1.0)
	GameState.status_message.emit("Cổng đá đã mở! Tiến vào Đấu Trường.")

func _spawn_random_chest() -> void:
	if CHEST_SPOTS.is_empty():
		return
	var idx := int(GameState.roll_chest_index("ch3_spore_forest", CHEST_SPOTS.size())) % CHEST_SPOTS.size()
	# ch3_potion_chest.gd extends Area2D → tạo đúng native type trước khi set_script
	var chest := Area2D.new()
	chest.set_script(CHEST_SCRIPT)
	chest.global_position = CHEST_SPOTS[idx]
	add_child(chest)

func _preload_stage_assets() -> void:
	for p in STAGE_ASSET_PATHS:
		var tex: Texture2D = null
		if ResourceLoader.exists(p):
			tex = load(p) as Texture2D
		if tex == null:
			# try filesystem
			var abs_path := ProjectSettings.globalize_path(p)
			if FileAccess.file_exists(abs_path):
				var im := Image.load_from_file(abs_path)
				if im != null:
					tex = ImageTexture.create_from_image(im)
		if tex != null:
			_stage_assets[p] = tex

func _release_stage_assets() -> void:
	_stage_assets.clear()

func _load_tex_safe(path: String) -> Texture2D:
	if _stage_assets.has(path):
		return _stage_assets[path]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_stage_assets[path] = tex
			return tex
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var im := Image.load_from_file(abs_path)
		if im != null:
			var t := ImageTexture.create_from_image(im)
			_stage_assets[path] = t
			return t
	return null

func _build_ambient_fx() -> void:
	for t in TORCH_GLOWS:
		var g := Sprite2D.new()
		g.texture = TEX_GLOW
		g.material = _add_mat
		g.position = Vector2(t.x, t.y)
		g.scale = Vector2(0.7, 0.7)
		g.modulate = Color(1.0, 0.72, 0.32, 0.28)
		g.z_index = -2
		add_child(g)
		_torch_nodes.append({"node": g, "base": t.z, "phase": randf() * TAU})

	for t in CYAN_GLOWS:
		var g := Sprite2D.new()
		g.texture = TEX_GLOW
		g.material = _add_mat
		g.position = Vector2(t.x, t.y)
		g.scale = Vector2(0.9, 0.9)
		g.modulate = Color(0.28, 0.95, 1.0, 0.25)
		g.z_index = -2
		add_child(g)
		_cyan_nodes.append({"node": g, "base": t.z, "phase": randf() * TAU})

	for i in range(10):
		var m := Sprite2D.new()
		m.texture = TEX_GLOW
		m.material = _add_mat
		m.position = Vector2(120.0 + i * 200.0, 120.0 + fmod(float(i) * 37.0, 50.0))
		m.scale = Vector2(1.8, 0.5)
		m.modulate = Color(0.35, 0.72, 0.65, 0.07)
		m.z_index = -1
		add_child(m)
		_mist_sprites.append({"node": m, "base_x": m.position.x, "phase": randf() * TAU})

	for i in range(20):
		var f := Sprite2D.new()
		f.texture = TEX_FF
		f.material = _add_mat
		f.position = Vector2(80.0 + float(i) * 100.0, 90.0 + fmod(float(i) * 29.0, 90.0))
		f.scale = Vector2(1.0, 1.0)
		f.modulate = Color(0.35, 1.0, 0.85, 0.55)
		f.z_index = 8
		add_child(f)
		_mist_sprites.append({"node": f, "base_x": f.position.x, "phase": randf() * TAU, "is_firefly": true})

func _setup_cinematic() -> void:
	var scr := load("res://scripts/ui/cinematic_director.gd")
	if scr == null:
		return
	_cine = CanvasLayer.new()
	_cine.set_script(scr)
	_cine.name = "CinematicDirector"
	add_child(_cine)

func _play_intro_cutscene() -> void:
	if _intro_played:
		return
	_intro_played = true
	if _cine != null and _cine.has_method("play_event"):
		var steps: Array = [
			{"type":"pan", "target": Vector2(360, 140), "zoom": Vector2(1.15,1.15), "duration":0.8, "hold":0.2},
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Rừng Bào Tử Tối... khí độc dày đặc. Đi chậm, đừng để bào tử nuốt mất ý chí.", "hold":2.4},
			{"type":"pan", "target": player if player else Vector2(80,140), "zoom": Vector2(1.0,1.0), "duration":0.6}
		]
		await _cine.play_event(steps)
	else:
		await get_tree().create_timer(0.2).timeout
	# Unlock after intro
	GameState.begin_enemy_grace(0.6)

func _physics_process(delta: float) -> void:
	_time += delta
	_animate_ambient()
	_update_slow(delta)
	_check_gate_entry()

	if not _miniboss_summon_started and _mobs_alive() <= 0:
		_start_miniboss_summon()

func _animate_ambient() -> void:
	for i in range(_torch_nodes.size()):
		var d = _torch_nodes[i]
		var g: Sprite2D = d["node"]
		if not is_instance_valid(g): continue
		var b: float = float(d["base"])
		var ph: float = float(d["phase"])
		g.modulate.a = clampf(b * (0.78 + 0.22 * sin(_time * 5.0 + ph)), 0.05, 1.0)
	for i in range(_cyan_nodes.size()):
		var d = _cyan_nodes[i]
		var g: Sprite2D = d["node"]
		if not is_instance_valid(g): continue
		var b: float = float(d["base"])
		var ph: float = float(d["phase"])
		g.modulate.a = clampf(b * (0.75 + 0.25 * sin(_time * 2.2 + ph)), 0.05, 1.0)
		var s := 0.9 + 0.06 * sin(_time * 1.8 + ph)
		g.scale = Vector2(s, s)
	for i in range(_mist_sprites.size()):
		var d = _mist_sprites[i]
		var g: Sprite2D = d["node"]
		if not is_instance_valid(g): continue
		var ph: float = float(d["phase"])
		var base_x: float = float(d["base_x"])
		if d.has("is_firefly"):
			g.position.x = base_x + sin(_time * 0.5 + ph) * 18.0
			g.position.y += cos(_time * 0.8 + ph) * 0.08
			g.modulate.a = 0.35 + 0.35 * (0.5 + 0.5 * sin(_time * 2.0 + ph))
		else:
			g.position.x = base_x + sin(_time * 0.18 + ph) * 30.0

func _spawn_enemies() -> void:
	_mobs.clear()
	# Đợt quái trải dọc map (tránh dồn 1 chỗ)
	var beetle_spots := [Vector2(420,FLOOR_Y), Vector2(980,FLOOR_Y), Vector2(1500,FLOOR_Y)]
	for pos in beetle_spots:
		_spawn_ground_actor(BEETLE_SCRIPT, pos)

	var mushroom_spots := [Vector2(620,FLOOR_Y), Vector2(1320,FLOOR_Y)]
	for pos in mushroom_spots:
		_spawn_ground_actor(MUSHROOM_SCRIPT, pos)

	var bat_spots := [Vector2(520,120), Vector2(1100,110), Vector2(1680,120)]
	for pos in bat_spots:
		_spawn_actor(BAT_SCRIPT, pos)

	var slime_spots := [Vector2(760,FLOOR_Y), Vector2(1420,FLOOR_Y)]
	for pos in slime_spots:
		_spawn_ground_actor(SLIME_SCRIPT, pos)

	var crawler_spots := [Vector2(860,FLOOR_Y), Vector2(1240,FLOOR_Y)]
	for pos in crawler_spots:
		_spawn_ground_actor(CRAWLER_SCRIPT, pos)

	var archer_spots := [Vector2(300,150), Vector2(820,116), Vector2(1280,116), Vector2(1680,150)]
	for pos in archer_spots:
		_spawn_ground_actor(ARCHER_SCRIPT, pos)

func _spawn_ground_actor(script: GDScript, pos: Vector2) -> Node:
	var n := _spawn_actor(script, pos)
	if n == null:
		return null
	_snap_ground_actor(n)
	return n

func _spawn_actor(script: GDScript, pos: Vector2) -> Node:
	if script == null:
		return null
	var n = script.new()
	n.global_position = pos
	add_child(n)
	_mobs.append(n)
	return n

func _snap_ground_actor(n: Node) -> void:
	if n == null or not is_instance_valid(n) or not (n is Node2D):
		return
	var n2 := n as Node2D
	var space := get_world_2d().direct_space_state
	var from := Vector2(n2.global_position.x, -40.0)
	var to := Vector2(n2.global_position.x, FLOOR_Y + 80.0)
	var q := PhysicsRayQueryParameters2D.create(from, to, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		n2.global_position.y = float(hit.position.y) - 1.0
	else:
		n2.global_position.y = FLOOR_Y - 1.0

func _mobs_alive() -> int:
	var alive := 0
	for i in range(_mobs.size()):
		var m = _mobs[i]
		if m != null and is_instance_valid(m) and not bool(m.get("is_dead")):
			alive += 1
	return alive

func _update_mob_counter() -> void:
	var left := _mobs_alive()
	GameState.hud_quest_changed.emit("Chương 3: Rừng Bào Tử Tối", "Quái: còn %d" % left)
	if left <= 0 and not _miniboss_summon_started:
		GameState.status_message.emit("Quái rừng đã dọn sạch. Hộ Vệ Đá Rêu sắp xuất hiện...")

func _start_miniboss_summon() -> void:
	if _miniboss_summon_started:
		return
	_miniboss_summon_started = true
	_update_mob_counter()
	# Event 2: dọn sạch quái
	if _cine != null and _cine.has_method("play_event"):
		await _cine.play_event([
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Khu rừng tạm yên... nhưng ta nghe tiếng đá nứt ở phía cổng.", "hold":2.0}
		])
	await get_tree().create_timer(0.4).timeout
	_summon_golem()

func _summon_golem() -> void:
	if _golem_defeated or _golem != null:
		return
	_golem = GOLEM_SCRIPT.new() as CharacterBody2D
	_golem.global_position = Vector2(1880.0, FLOOR_Y - 1.0)
	_golem.z_index = 20
	add_child(_golem)
	_golem.call("set_arena_bounds", 1760.0, 2040.0)
	_golem.call("activate")
	if _golem.has_signal("miniboss_defeated"):
		_golem.miniboss_defeated.connect(_on_golem_defeated)
	GameState.status_message.emit("Hộ Vệ Đá Rêu trỗi dậy!")
	GameState.boss_hp_changed.emit(true, _golem.hp, _golem.max_hp, 1)
	# Event 3: triệu hồi Mini-Boss
	if _cine != null and _cine.has_method("play_event"):
		_cine.play_event([
			{"type":"pan", "target": _golem, "zoom": Vector2(1.2,1.2), "duration":0.6, "hold":0.1},
			{"type":"shake", "magnitude": 5.0, "duration":0.25},
			{"type":"dialogue", "speaker":"Hộ Vệ Đá Rêu", "text":"...kẻ xâm nhập... sẽ bị nghiền nát...", "hold":2.0},
			{"type":"pan", "target": player if player else _golem, "zoom": Vector2(1.0,1.0), "duration":0.5}
		])

func _on_golem_defeated() -> void:
	_golem_defeated = true
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	_update_mob_counter()
	# Event 4: Hạ Mini-Boss & mở Cổng
	if _cine != null and _cine.has_method("play_event"):
		await _cine.play_event([
			{"type":"shake", "magnitude": 4.0, "duration":0.25},
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Hộ Vệ đã ngã! Cổng đá phía trước đang mở...", "hold":2.0}
		])
	_activate_gate()

func _check_gate_entry() -> void:
	if not _gate_active or _gate_entered or player == null or not is_instance_valid(player):
		return
	if absf(player.global_position.x - 1960.0) < 26.0 and absf(player.global_position.y - FLOOR_Y) < 40.0:
		_enter_boss_arena()

func _enter_boss_arena() -> void:
	if _gate_entered:
		return
	_gate_entered = true
	GameState.cutscene_active = true
	# giữ nguyên HP, bình máu, vàng, trang bị từ GameState
	GameState.carry_hp = player.hp if player != null else -1
	GameState.carry_energy = player.energy if player != null and player.get("energy") != null else -1.0
	GameState.lock_saves()
	# Event 5: vào đấu trường
	if _cine != null and _cine.has_method("play_event"):
		await _cine.play_event([
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Bước qua cổng đi. Kết thúc chuyện này trong Đấu Trường Cổ Thụ.", "hold":1.8}
		])
	# fade đen mượt
	var fade := ColorRect.new()
	fade.color = Color(0,0,0,0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl := CanvasLayer.new()
	cl.layer = 120
	cl.add_child(fade)
	add_child(cl)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.6)
	await tw.finished
	get_tree().change_scene_to_file("res://scenes/Chapter3BossArena.tscn")

func apply_player_slow(_duration: float = 1.0) -> void:
	_slow_timer = maxf(_slow_timer, _duration)
	if player != null and is_instance_valid(player):
		var cur_raw = player.get("_ch3_slow_timer")
		var cur: float = 0.0
		if cur_raw != null:
			cur = float(cur_raw)
		player.set("_ch3_slow_timer", maxf(cur, _duration))

func get_current_ground_y(_x: float) -> float:
	return FLOOR_Y

func spawn_poison_puff(world_pos: Vector2) -> void:
	_ensure_puff_pool()
	for p in _puff_pool:
		if p == null or not is_instance_valid(p):
			continue
		if p.emitting:
			continue
		p.global_position = world_pos
		p.emitting = true
		return
	# no free puff, skip (cap)

func _ensure_puff_pool() -> void:
	if not _puff_pool.is_empty():
		return
	for i in range(6):
		var p := CPUParticles2D.new()
		p.emitting = false
		p.one_shot = true
		p.amount = 10
		p.lifetime = 0.35
		p.explosiveness = 0.9
		p.direction = Vector2(0, -1)
		p.spread = 60.0
		p.gravity = Vector2(0, -20)
		p.initial_velocity_min = 18.0
		p.initial_velocity_max = 36.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.0
		p.color = Color(0.45, 0.9, 0.45, 0.7)
		p.z_index = 18
		add_child(p)
		_puff_pool.append(p)

func _update_slow(delta: float) -> void:
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_ring != null and player != null and is_instance_valid(player):
			_slow_ring.visible = true
			_slow_ring.global_position = player.global_position + Vector2(0, -6)
			_slow_ring.default_color.a = 0.35
	else:
		if _slow_ring != null:
			_slow_ring.visible = false

func _emit_objective_text(text: String) -> void:
	if text == _last_objective_text:
		return
	_last_objective_text = text
	GameState.hud_objective_changed.emit(text)

# Đảm bảo không còn lớp fade đen che kín màn hình khi vào scene (hoặc sau BỎ QUA).
func _ensure_fade_off() -> void:
	for n in get_tree().get_nodes_in_group("fade_overlay"):
		if n is CanvasItem:
			n.modulate.a = 0.0
			n.visible = false
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for name in ["FadeOverlay", "Fade", "FadeRect"]:
		var n: Node = get_node_or_null("%" + name)
		if n == null:
			n = find_child(name, true, false)
		if n != null and n is CanvasItem:
			n.modulate.a = 0.0
			n.visible = false
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
