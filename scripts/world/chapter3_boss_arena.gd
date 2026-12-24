extends Node2D

# Đấu trường Thần Mộc Hư Vô — arena riêng, nền 21:9 630x270.
const WORLD_W: float = 630.0
const WORLD_H: float = 270.0
const FLOOR_Y: float = 247.0
const BG_PATH: String = "res://assets/dark_sheets/bg_ch3_boss_arena_21x9.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const FONT_PATH: String = "res://assets/fonts/VT323-Regular.ttf"

const BOSS_SCRIPT: GDScript = preload("res://scripts/boss/ch3_great_tree_boss.gd")

@onready var player: CharacterBody2D = $Player
@onready var dog: CharacterBody2D = $DogCompanion

var _add_mat: CanvasItemMaterial = null
var _boss: Node2D = null
var _boss_defeated: bool = false
var _time: float = 0.0
var _cine: Node = null
var _pixel_font: Font = null
var _ambient: Array[Dictionary] = []
var _retry_requested: bool = false

const STAGE_ASSET_PATHS: Array[String] = [
	"res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png",
	"res://assets/dark_sheets/vfx_ch3_boss_skills_8f.png",
	"res://assets/dark_sheets/bg_ch3_boss_arena_21x9.png",
]
var _stage_assets: Dictionary = {}

func _ready() -> void:
	GameState.begin_stage_session()
	GameState.current_scene_is_shop = false
	GameState.current_stage_idx = 3
	GameState.set_meta("current_chapter_id", 3)
	GameState.current_boss_title = "THẦN MỘC HƯ VÔ"
	GameState.current_boss_title_p2 = "THẦN MỘC HƯ VÔ — GIẬN DỮ"
	GameState.current_defeat_message = "Thần Mộc Hư Vô vẫn còn đứng vững... thử lại nhé!"
	GameState.record_last_location("res://scenes/Chapter3BossArena.tscn", -1.0)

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
	_build_background()
	_build_floor()
	_build_ambient()
	_setup_cinematic()

	if player != null:
		player.global_position = Vector2(90.0, FLOOR_Y - 2.0)
		player.floor_snap_length = 6.0
		player.floor_max_angle = 0.85
		# Giữ HP/bình/vàng/trang bị từ GameState (carry). Nếu vào thẳng thì hồi đầy.
		if int(GameState.carry_hp) <= 0:
			GameState.carry_hp = -1
			GameState.carry_energy = -1.0
			if player.has_method("full_heal"):
				player.call("full_heal")
		else:
			if player.has_method("full_heal") and player.hp <= 0:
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
		dog.global_position = Vector2(60.0, FLOOR_Y - 2.0)

	GameState.ensure_stage_entry_potion()
	if player != null and is_instance_valid(player) and player.has_method("_sync_potions_from_inventory"):
		player.call("_sync_potions_from_inventory")
		if player.has_method("_emit_hud_stats"):
			player.call("_emit_hud_stats")
	var hud := get_tree().get_first_node_in_group("action_hud")
	if hud != null and hud.has_method("refresh_state_snapshot"):
		hud.call("refresh_state_snapshot")
	GameState.hud_visible_changed.emit(true)
	GameState.status_message.emit("Đấu Trường — Thần Mộc Hư Vô")
	GameState.lock_saves()
	_ensure_fade_off()
	call_deferred("_start_boss_sequence")

func _exit_tree() -> void:
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	Engine.time_scale = 1.0
	GameState.reset_time_scale()
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	GameState.trim_pool()
	GameState.unlock_saves()
	_release_stage_assets()

func _preload_stage_assets() -> void:
	for p in STAGE_ASSET_PATHS:
		var tex: Texture2D = null
		if ResourceLoader.exists(p):
			tex = load(p) as Texture2D
		if tex == null:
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

func _build_background() -> void:
	var spr := Sprite2D.new()
	spr.centered = false
	spr.position = Vector2.ZERO
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = -10
	var tex := _load_tex_safe(BG_PATH)
	if tex != null:
		spr.texture = tex
	add_child(spr)

func _build_floor() -> void:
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
	# tường biên trái/phải
	for side in [-1, 1]:
		var w := StaticBody2D.new()
		w.collision_layer = 1
		w.collision_mask = 0
		add_child(w)
		var c := CollisionShape2D.new()
		var s := RectangleShape2D.new()
		s.size = Vector2(20.0, 400.0)
		c.shape = s
		var x := -10.0 if side < 0 else WORLD_W + 10.0
		c.position = Vector2(x, 100.0)
		w.add_child(c)

func _build_ambient() -> void:
	for i in range(6):
		var g := Sprite2D.new()
		g.texture = TEX_GLOW
		g.material = _add_mat
		g.position = Vector2(80.0 + i * 100.0, 90.0 + (i % 2) * 20.0)
		g.scale = Vector2(0.8, 0.8)
		g.modulate = Color(0.35, 0.95, 1.0, 0.18)
		g.z_index = -2
		add_child(g)
		_ambient.append({"node": g, "base": 0.18, "phase": randf() * TAU})

func _setup_cinematic() -> void:
	var scr := load("res://scripts/ui/cinematic_director.gd")
	if scr == null:
		return
	_cine = CanvasLayer.new()
	_cine.set_script(scr)
	_cine.name = "CinematicDirector"
	add_child(_cine)

func _start_boss_sequence() -> void:
	# Event 5: vào đấu trường & triệu hồi boss
	if _cine != null and _cine.has_method("play_event"):
		await _cine.play_event([
			{"type":"pan", "target": Vector2(470, 150), "zoom": Vector2(1.1,1.1), "duration":0.8, "hold":0.2},
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Thần Mộc Hư Vô... cái rễ của nó đã nuốt cả khu rừng này.", "hold":2.2},
			{"type":"shake", "magnitude": 4.0, "duration":0.2},
			{"type":"dialogue", "speaker":"Thần Mộc Hư Vô", "text":"...rễ... sẽ... siết...", "hold":1.8},
			{"type":"pan", "target": player if player else Vector2(90,150), "zoom": Vector2(1.0,1.0), "duration":0.5}
		])
	_spawn_boss()

func _spawn_boss() -> void:
	if _boss != null:
		return
	_boss = BOSS_SCRIPT.new() as Node2D
	_boss.global_position = Vector2(470.0, FLOOR_Y)
	_boss.z_index = 19
	add_child(_boss)
	if _boss.has_signal("boss_defeated"):
		_boss.boss_defeated.connect(_on_boss_defeated)
	if _boss.has_signal("boss_phase_changed"):
		_boss.boss_phase_changed.connect(_on_boss_phase_changed)
	if _boss.has_method("activate_battle"):
		_boss.call("activate_battle")
	GameState.status_message.emit("Thần Mộc Hư Vô thức tỉnh!")

func _on_boss_phase_changed(phase: int) -> void:
	if phase == 2 and _cine != null and _cine.has_method("play_event"):
		# Event 6: chuyển phase 2
		_cine.play_event([
			{"type":"shake", "magnitude": 5.0, "duration":0.3},
			{"type":"pan", "target": _boss if _boss else Vector2(470,150), "zoom": Vector2(1.15,1.15), "duration":0.5, "hold":0.1},
			{"type":"dialogue", "speaker":"Thần Mộc Hư Vô", "text":"HƯ... VÔ... NUỐT... HẾT...", "hold":1.8},
			{"type":"pan", "target": player if player else Vector2(90,150), "zoom": Vector2(1.0,1.0), "duration":0.4}
		])

func _on_boss_defeated() -> void:
	if _boss_defeated:
		return
	_boss_defeated = true
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	# Event 7: hạ boss chính
	if _cine != null and _cine.has_method("play_event"):
		await _cine.play_event([
			{"type":"hitstop", "duration":0.08},
			{"type":"shake", "magnitude": 6.0, "duration":0.35},
			{"type":"dialogue", "speaker":"Lão Già Râu Bạc", "text":"Xong rồi... Thần Mộc đã ngã. Cổng rừng mở ra phía trước.", "hold":2.2}
		])
	# mở khóa Chương 4 + snapshot save an toàn
	GameState.unlock_chapter(4)
	if GameState.has_method("mark_stage_cleared"):
		GameState.mark_stage_cleared(3)
	elif GameState.has_method("stage_cleared"):
		GameState.stage_cleared(3)
	if GameState.has_method("request_save"):
		GameState.request_save()
	elif GameState.has_method("save_game"):
		GameState.save_game()
	await get_tree().create_timer(0.6).timeout
	_show_victory()

func _show_victory() -> void:
	GameState.unlock_saves()
	if GameState.has_signal("victory_triggered"):
		GameState.victory_triggered.emit(int(GameState.get("moli")) if GameState.get("moli") != null else 0)
	else:
		GameState.status_message.emit("CHIẾN THẮNG! Chương 4 đã mở khóa.")

func _process(delta: float) -> void:
	_time += delta
	for d in _ambient:
		var g: Sprite2D = d["node"]
		if not is_instance_valid(g): continue
		var b: float = float(d["base"])
		var ph: float = float(d["phase"])
		g.modulate.a = clampf(b * (0.75 + 0.25 * sin(_time * 2.0 + ph)), 0.03, 0.5)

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

# Gọi khi thua ở boss arena: hồi đầy HP và >= 3 bình
func retry_boss_arena() -> void:
	GameState.ensure_stage_entry_potion()
	GameState.carry_hp = -1
	GameState.carry_energy = -1.0
	get_tree().reload_current_scene()

func apply_player_slow(_duration: float = 1.0) -> void:
	if player != null and is_instance_valid(player):
		var cur_raw = player.get("_ch3_slow_timer")
		var cur: float = 0.0
		if cur_raw != null:
			cur = float(cur_raw)
		player.set("_ch3_slow_timer", maxf(cur, _duration))

func get_current_ground_y(_x: float) -> float:
	return FLOOR_Y
