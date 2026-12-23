extends Node2D

# Chương 3: Rừng Bào Tử Tối — ghép ngang 4 mạch phẳng 630x270 = 2520x270.
# Toạ độ Y đo trực tiếp trên từng ảnh (mặt trên sàn đáy & từng bệ phẳng ngang).
const WORLD_W: float = 2520.0
const WORLD_H: float = 270.0
const SEG_W: float = 630.0

# Mặt trên sàn đáy từng mạch: seg1 217, seg2 214, seg3 224, seg4 207.
# Mặt trên sàn đáy: 4 mạch đã cân về CÙNG 1 đường y=207 bằng tools/stitch_ch3_background.py.
const FLOOR_Y: float = 207.0

# Bệ phẳng ngang đo trên 4 ảnh sau khi cân sàn về y=207: Rect2(x, top_y, width, 6).
const PLATFORMS: Array[Rect2] = [
	Rect2(192.0, 145.0, 176.0, 6.0),   # seg1 - bệ giữa
	Rect2(437.0, 102.0, 193.0, 6.0),   # seg1 - gờ phải
	Rect2(675.0, 139.0, 160.0, 6.0),   # seg2 - bệ trái
	Rect2(865.0, 82.0, 160.0, 6.0),    # seg2 - dầm vòm giữa
	Rect2(1055.0, 119.0, 140.0, 6.0),  # seg2 - bệ phải
	Rect2(1590.0, 145.0, 135.0, 6.0),  # seg3 - bệ giữa
	Rect2(1725.0, 86.0, 165.0, 6.0),   # seg3 - gờ phải
	Rect2(1890.0, 148.0, 200.0, 6.0),  # seg4 - bệ trái
	Rect2(2320.0, 140.0, 200.0, 6.0),  # seg4 - bệ phải
]

# 1 ảnh nền đã ghép liền mạch (feather 48px + color match) từ 4 mạch gốc.
const BG_PATH: String = "res://assets/dark_sheets/bg_ch3_seamless_21x9.png"
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_SPIKES: Texture2D = preload("res://assets/pixel16/hub/ruins/spike_wall.png")
const FONT_PATH: String = "res://assets/fonts/VT323-Regular.ttf"

const BEETLE_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_beetle.gd")
const MUSHROOM_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_mushroom.gd")
const BAT_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_spore_bat.gd")
const SLIME_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_moss_slime.gd")
const CRAWLER_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_root_crawler.gd")
const ARCHER_SCRIPT: GDScript = preload("res://scripts/enemies/ch3_vine_archer.gd")
const GOLEM_SCRIPT: GDScript = preload("res://scripts/boss/ch3_golem_miniboss.gd")
const GREAT_TREE_SCRIPT: GDScript = preload("res://scripts/boss/ch3_great_tree_boss.gd")
const CHEST_SCRIPT: GDScript = preload("res://scripts/world/ch3_potion_chest.gd")
const SPIKE_SCRIPT: GDScript = preload("res://scripts/world/spike_hazard.gd")

const CHEST_SPOTS: Array[Vector2] = [
	Vector2(520.0, 102.0),
	Vector2(945.0, 82.0),
	Vector2(1660.0, 145.0),
	Vector2(1090.0, 119.0),
]

const TORCH_GLOWS: Array[Vector3] = [
	Vector3(246, 85, 0.82), Vector3(560, 136, 0.84),
	Vector3(740, 85, 0.80), Vector3(1136, 85, 0.82),
	Vector3(1402, 113, 0.82), Vector3(1527, 113, 0.82),
	Vector3(1985, 92, 0.86), Vector3(2425, 92, 0.86),
]

const CYAN_GLOWS: Array[Vector3] = [
	Vector3(370, 85, 1.05), Vector3(425, 110, 0.88), Vector3(230, 120, 0.78),
	Vector3(1010, 88, 0.98), Vector3(1050, 123, 0.84),
	Vector3(1600, 93, 1.0), Vector3(1770, 58, 0.90),
	Vector3(1925, 100, 0.80), Vector3(2475, 100, 0.80),
]

@onready var player: CharacterBody2D = $Player
@onready var dog: CharacterBody2D = $DogCompanion

var _add_mat: CanvasItemMaterial = null
var _torch_nodes: Array[Dictionary] = []
var _cyan_nodes: Array[Dictionary] = []
var _mist_sprites: Array[Dictionary] = []

var _golem: CharacterBody2D = null
var _golem_barrier: StaticBody2D = null
var _golem_defeated: bool = false
var _miniboss_summon_started: bool = false

var _great_tree: Node2D = null
var _boss_summon_started: bool = false
var _boss_defeated: bool = false
var _cutscene_skip_requested: bool = false

var _time: float = 0.0
var _lightning_timer: float = 8.0
var _lightning_rect: ColorRect = null
var _lightning_tween: Tween = null
var _pixel_font: Font = null
var _last_objective_text: String = ""
var _puff_pool: Array[CPUParticles2D] = []

var _slow_timer: float = 0.0
var _slow_ring: Line2D = null

var _cine_layer: CanvasLayer = null
var _bar_top: ColorRect = null
var _bar_bot: ColorRect = null
var _dlg_panel: Control = null
var _dlg_speaker: Label = null
var _dlg_text: Label = null
var _skip_btn: Button = null

var _mobs: Array[Node] = []
var _intro_played: bool = false
var _stage_assets: Dictionary = {}

# Preload 100% texture của màn trong _ready() trước khi mở điều khiển (cấm load giữa combat).
# 6 sheet quái + rương tự nạp & cache static ngay trong _ready() lúc spawn; ở đây nạp trước
# các sheet/VFX của Boss (import sẵn -> dùng chung ResourceLoader cache, không nhân bản).
const STAGE_ASSET_PATHS: Array[String] = [
	"res://assets/dark_sheets/boss_ch3_great_tree_idle_4f.png",
	"res://assets/dark_sheets/boss_ch3_great_tree_cast_4f.png",
	"res://assets/dark_sheets/fx_boss_skill1_root_spikes_4f.png",
	"res://assets/dark_sheets/fx_boss_skill2_bark_spear_4f.png",
	"res://assets/dark_sheets/fx_boss_skill3_root_wave_4f.png",
	"res://assets/dark_sheets/fx_boss_skill4_spore_orb_4f.png",
]


func _ready() -> void:
	# Phiên mới sạch: reset time/pause/cờ runtime, không đụng tiến độ bền vững.
	GameState.begin_stage_session()
	GameState.current_scene_is_shop = false
	GameState.current_stage_idx = 3
	GameState.set_meta("current_chapter_id", 3)
	GameState.current_boss_title = "THẦN MỘC HƯ VÔ"
	GameState.current_boss_title_p2 = "THẦN MỘC HƯ VÔ — MƯA BÀO TỬ"
	GameState.current_defeat_message = "Thần Mộc Hư Vô vẫn còn đứng vững... thử lại nhé!"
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
	_build_spike_pits()
	_build_ambient_fx()
	_build_golem_barrier()
	_spawn_random_chest()
	_spawn_enemies()
	_build_cutscene_ui()

	if player != null:
		player.global_position = Vector2(72.0, FLOOR_Y - 2.0)
		player.floor_snap_length = 6.0
		player.floor_max_angle = 0.85
		# Vào ải/CHƠI LẠI: HP sạch = max, tắt i-frame/hurt treo.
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
	# Từ đây tới mốc an toàn (hạ Boss/thoát ải) không ghi save giữa combat.
	GameState.lock_saves()
	call_deferred("_play_intro_cutscene")


func _exit_tree() -> void:
	_last_objective_text = ""
	_emit_objective_text("")
	GameState.boss_hp_changed.emit(false, 0, 1, 1)
	Engine.time_scale = 1.0
	GameState.reset_time_scale()
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	_lightning_tween = null
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	# Mốc an toàn khi rời ải: flush save đang chờ + nhả pool/asset.
	GameState.trim_pool()
	GameState.unlock_saves()
	for scr in [BEETLE_SCRIPT, MUSHROOM_SCRIPT, BAT_SCRIPT, SLIME_SCRIPT, CRAWLER_SCRIPT, ARCHER_SCRIPT]:
		scr.clear_sheet_shared_cache()
	ARCHER_SCRIPT.clear_arrow_pool()
	_release_stage_assets()

func _build_backgrounds() -> void:
	var spr := Sprite2D.new()
	spr.name = "BgSeamless"
	spr.centered = false
	spr.position = Vector2.ZERO
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = -10
	var tex := _load_tex_safe(BG_PATH)
	spr.texture = tex
	if tex == null:
		push_warning("[Ch3] Missing BG texture: " + BG_PATH)
		# Fallback màu tối để không đen kịt nếu mất texture
		var fb := ColorRect.new()
		fb.color = Color(0.10, 0.16, 0.14, 1.0)
		fb.position = Vector2.ZERO
		fb.size = Vector2(WORLD_W, WORLD_H)
		fb.z_index = -11
		fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fb)
	add_child(spr)


func _build_collisions_and_platforms() -> void:
	# Fallback nền/sàn hiển thị (đảm bảo không đen kịt nếu texture nền lỗi)
	var base_bg := ColorRect.new()
	base_bg.name = "FallbackSky"
	base_bg.color = Color(0.05, 0.07, 0.10, 1.0)
	base_bg.position = Vector2(0.0, 0.0)
	base_bg.size = Vector2(WORLD_W, WORLD_H)
	base_bg.z_index = -20
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base_bg)
	var base_ground := ColorRect.new()
	base_ground.name = "FallbackGround"
	base_ground.color = Color(0.10, 0.12, 0.11, 1.0)
	base_ground.position = Vector2(0.0, FLOOR_Y)
	base_ground.size = Vector2(WORLD_W, WORLD_H - FLOOR_Y)
	# Đặt sau hậu cảnh (-10) để không bao giờ phủ dải đáy bg thành dải nâu xám
	base_ground.z_index = -15
	base_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base_ground)

	var floor_body := StaticBody2D.new()
	floor_body.name = "WorldGeometry"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	add_child(floor_body)

	# Sàn khớp 1:1 mặt trên sàn đáy từng mạch (217 / 214 / 224 / 207).
	# Dốc nối ẩn 24px tại mốc 630 & 1260 chống kẹt; mốc 1890 chênh 17px giữ bậc đá rõ như hình.
	var poly := CollisionPolygon2D.new()
	poly.name = "FloorPolygon"
	poly.polygon = PackedVector2Array([
		Vector2(0, 270), Vector2(0, FLOOR_Y),
		Vector2(2520, FLOOR_Y), Vector2(2520, 270),
	])
	floor_body.add_child(poly)

	# Hàng rào vô hình gọn 2 đầu màn (không tạo collision lan can/trụ/bệ vô hình nào khác)
	_add_solid_rect(floor_body, Rect2(-16, 0, 16, 270))
	_add_solid_rect(floor_body, Rect2(2520, 0, 16, 270))

	# 9 bệ one-way đo đúng mặt phẳng ngang trên 4 ảnh, mỏng 6px, đủ rộng cho cung thủ nhảy bậc.
	for idx in range(PLATFORMS.size()):
		var r: Rect2 = PLATFORMS[idx]
		var plat_body := StaticBody2D.new()
		plat_body.name = "OneWayPlatform%d" % idx
		plat_body.collision_layer = 1
		plat_body.collision_mask = 0
		plat_body.add_to_group("one_way_platform")
		# Meta chuẩn để cung thủ các chương chọn bệ nhảy bậc chính xác
		plat_body.set_meta("top_y", r.position.y)
		plat_body.set_meta("left_x", r.position.x)
		plat_body.set_meta("right_x", r.position.x + r.size.x)
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(r.size.x, r.size.y)
		col.shape = sh
		col.position = Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5)
		col.one_way_collision = true
		col.one_way_collision_margin = 4.0
		plat_body.add_child(col)
		add_child(plat_body)


func _floor_y_at(_x: float) -> float:
	# Bản đồ Chương 3 đã ghép liền mạch nên sàn là 1 mặt phẳng duy nhất.
	return FLOOR_Y


func _add_solid_rect(parent: Node, r: Rect2) -> void:
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	col.shape = sh
	col.position = r.position + r.size * 0.5
	parent.add_child(col)


func _build_spike_pits() -> void:
	for r in [
		Rect2(380, FLOOR_Y - 7.0, 56, 14), Rect2(855, FLOOR_Y - 7.0, 56, 14),
		Rect2(1600, FLOOR_Y - 7.0, 68, 14), Rect2(2120, FLOOR_Y - 7.0, 54, 14),
	]:
		var area := Area2D.new()
		area.collision_layer = 0
		area.collision_mask = 2
		area.set_script(SPIKE_SCRIPT)
		area.set("damage", 10)
		area.position = r.position + r.size * 0.5
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		area.add_child(col)
		# Hình gai thật: không còn Area2D sát thương vô hình ("máu ma").
		var spr := Sprite2D.new()
		spr.name = "SpikeVisual"
		spr.texture = TEX_SPIKES
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(r.size.x / 62.0, 0.52)
		spr.position = Vector2(0.0, r.size.y * 0.5 - 34.0 * 0.52 * 0.5)
		spr.modulate = Color(0.82, 0.90, 0.82, 0.96)
		spr.z_index = 15
		area.add_child(spr)
		add_child(area)


func _build_golem_barrier() -> void:
	# Rào sáng cyan ở MÉP PHẢI cửa thoát dẫn vào Seg 4 (x ~ 1875). Bật sẵn, chỉ tắt khi hạ Hộ Vệ Đá Rêu.
	_golem_barrier = StaticBody2D.new()
	_golem_barrier.collision_layer = 1
	_golem_barrier.collision_mask = 0
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12.0, FLOOR_Y)
	col.shape = sh
	col.position = Vector2(1875.0, FLOOR_Y * 0.5)
	_golem_barrier.add_child(col)
	add_child(_golem_barrier)

func _build_ambient_fx() -> void:
	var fx_root := Node2D.new()
	fx_root.name = "AmbientFX"
	fx_root.z_index = 4
	add_child(fx_root)

	# 1. Quầng lửa cam additive + tia lửa nhỏ bay lên trên mọi đuốc/đèn lồng
	for i in range(TORCH_GLOWS.size()):
		var v: Vector3 = TORCH_GLOWS[i]
		var g := Sprite2D.new()
		g.texture = TEX_GLOW
		g.material = _add_mat
		g.position = Vector2(v.x, v.y)
		g.scale = Vector2(v.z, v.z)
		g.modulate = Color(1.0, 0.54, 0.18, 0.44)
		fx_root.add_child(g)
		_torch_nodes.append({"node": g, "base": v.z, "phase": float(i) * 1.13})
		if i % 2 == 0:
			var emb := CPUParticles2D.new()
			emb.texture = TEX_FF
			emb.material = _add_mat
			emb.position = Vector2(v.x, v.y - 2.0)
			emb.amount = 4
			emb.lifetime = 1.2
			emb.direction = Vector2(0.0, -1.0)
			emb.spread = 28.0
			emb.gravity = Vector2(0.0, -12.0)
			emb.initial_velocity_min = 10.0
			emb.initial_velocity_max = 22.0
			emb.scale_amount_min = 0.45
			emb.scale_amount_max = 0.85
			emb.color = Color(1.0, 0.68, 0.25, 0.72)
			fx_root.add_child(emb)

	# 2. Quầng cyan additive thở nhịp sin(time) trên nấm lớn, bẫy gai & Bia Cổ Seg 3
	for i2 in range(CYAN_GLOWS.size()):
		var cv: Vector3 = CYAN_GLOWS[i2]
		var c := Sprite2D.new()
		c.texture = TEX_GLOW
		c.material = _add_mat
		c.position = Vector2(cv.x, cv.y)
		c.scale = Vector2(cv.z, cv.z)
		c.modulate = Color(0.28, 0.92, 1.0, 0.28)
		fx_root.add_child(c)
		_cyan_nodes.append({"node": c, "base": cv.z, "phase": float(i2) * 0.87})

	# 3. CPUParticles2D bào tử xanh ngọc & đom đóm (amount = 64)
	var spores := CPUParticles2D.new()
	spores.name = "SporeFireflies"
	spores.texture = TEX_FF
	spores.material = _add_mat
	spores.amount = 64
	spores.lifetime = 5.2
	spores.preprocess = 3.0
	spores.position = Vector2(WORLD_W * 0.5, 118.0)
	spores.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spores.emission_rect_extents = Vector2(WORLD_W * 0.5, 96.0)
	spores.direction = Vector2(0.25, -0.5)
	spores.spread = 58.0
	spores.gravity = Vector2(-3.0, -5.0)
	spores.initial_velocity_min = 6.0
	spores.initial_velocity_max = 18.0
	spores.scale_amount_min = 0.55
	spores.scale_amount_max = 1.25
	spores.color = Color(0.36, 0.98, 0.86, 0.62)
	spores.z_index = 12
	add_child(spores)

	# 4. Lá / bụi rêu rơi từ trần (amount = 28)
	var leaves := CPUParticles2D.new()
	leaves.name = "CeilingMoss"
	leaves.texture = TEX_FF
	leaves.amount = 28
	leaves.lifetime = 4.6
	leaves.preprocess = 2.0
	leaves.position = Vector2(WORLD_W * 0.5, 16.0)
	leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	leaves.emission_rect_extents = Vector2(WORLD_W * 0.5, 8.0)
	leaves.direction = Vector2(-0.3, 1.0)
	leaves.spread = 24.0
	leaves.gravity = Vector2(-4.0, 26.0)
	leaves.initial_velocity_min = 8.0
	leaves.initial_velocity_max = 20.0
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.3
	leaves.color = Color(0.45, 0.72, 0.42, 0.55)
	leaves.z_index = 11
	add_child(leaves)

	# 5. 3 dải sương mù xanh rêu (alpha 0.08 -> 0.16) trôi ngược chiều hậu cảnh
	var mist_img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		var vy: float = 1.0 - absf((float(y) / 31.0) * 2.0 - 1.0)
		for x in range(128):
			var vx: float = sin(float(x) / 128.0 * TAU * 2.0) * 0.5 + 0.5
			mist_img.set_pixel(x, y, Color(0.28, 0.55, 0.46, vy * (0.45 + 0.55 * vx)))
	var mist_tex := ImageTexture.create_from_image(mist_img)
	var mist_speeds: Array[float] = [-9.0, 12.0, -15.0]
	for i in range(3):
		var m := Sprite2D.new()
		m.texture = mist_tex
		m.centered = false
		m.position = Vector2(float(i) * 840.0, 134.0 + float(i) * 16.0)
		m.scale = Vector2(10.5, 2.3)
		m.modulate = Color(0.32, 0.64, 0.52, 0.09 + float(i) * 0.03)
		m.z_index = -5
		add_child(m)
		_mist_sprites.append({"node": m, "spd": mist_speeds[i]})

	# 6. Flash chớp xanh ngọc nhạt ngoài cửa sổ rừng (6-11s)
	var l_layer := CanvasLayer.new()
	l_layer.layer = 5
	add_child(l_layer)
	_lightning_rect = ColorRect.new()
	_lightning_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lightning_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lightning_rect.color = Color(0.32, 0.94, 0.88, 0.0)
	_lightning_rect.visible = false
	l_layer.add_child(_lightning_rect)


func _spawn_random_chest() -> void:
	var chest := Area2D.new()
	chest.name = "ParkourHealthChest"
	chest.set_script(CHEST_SCRIPT)
	chest.position = CHEST_SPOTS[randi() % CHEST_SPOTS.size()]
	add_child(chest)


func _snap_spawn_y(pos: Vector2) -> Vector2:
	# Bắn tia thẳng xuống từ ngay trên điểm spawn để chân quái khít mặt sàn/bệ
	var space := get_world_2d().direct_space_state if is_inside_tree() else null
	if space == null:
		return pos
	var from := Vector2(pos.x, pos.y - 10.0)
	var to := Vector2(pos.x, pos.y + 48.0)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, 1))
	if hit.is_empty():
		return pos
	return Vector2(pos.x, float(hit["position"].y))


func _spawn_ground_actor(scr: GDScript, pos: Vector2) -> Node:
	# Snap thật được làm sau 1 nhịp physics (không gian va chạm đã đăng ký xong)
	return _spawn_actor(scr, pos)


func _deferred_snap_ground_mobs() -> void:
	# Chờ 1 nhịp physics để không gian va chạm cập nhật rồi snap lại chính xác 100%
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	for m in _mobs:
		if m == null or not is_instance_valid(m):
			continue
		if m.get_script() == BAT_SCRIPT:
			continue
		var mn: Node2D = m as Node2D
		if mn == null:
			continue
		var snapped: Vector2 = _snap_spawn_y(mn.global_position)
		mn.global_position = snapped


func _separate_ground_mobs() -> void:
	# Đẩy tách ngang nhẹ khi 2 quái đất đứng quá sát nhau (không raycast mỗi frame)
	var list: Array[CharacterBody2D] = []
	for m in get_tree().get_nodes_in_group("enemy"):
		if m == null or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if m.get("is_dead") == true:
			continue
		if not (m is CharacterBody2D):
			continue
		var cb: CharacterBody2D = m as CharacterBody2D
		if cb.collision_mask == 0:
			continue # dơi bay, không đẩy ngang
		list.append(cb)
	for i in range(list.size()):
		var a: CharacterBody2D = list[i]
		for j in range(i + 1, list.size()):
			var b: CharacterBody2D = list[j]
			var dx: float = b.global_position.x - a.global_position.x
			if absf(dx) >= 20.0 or absf(b.global_position.y - a.global_position.y) >= 24.0:
				continue
			var dir: float = signf(dx)
			if dir == 0.0:
				dir = 1.0 if (i % 2 == 0) else -1.0
			var push: float = 0.6
			a.global_position.x = clampf(a.global_position.x - dir * push, 12.0, WORLD_W - 12.0)
			b.global_position.x = clampf(b.global_position.x + dir * push, 12.0, WORLD_W - 12.0)


func _spawn_enemies() -> void:
	# Quái thường Seg 1-3 (KHÔNG spawn boss). Dọn hết mới triệu hồi.
	ARCHER_SCRIPT.clear_arrow_pool()
	# 1. Bọ Giáp Rêu (sàn chính từng mạch)
	for pos in [Vector2(290, FLOOR_Y), Vector2(760, FLOOR_Y), Vector2(1350, FLOOR_Y)]:
		_spawn_ground_actor(BEETLE_SCRIPT, pos)
	# 2. Nấm Bào Tử (trên bệ phẳng)
	for pos in [Vector2(240, 145), Vector2(780, 139), Vector2(1650, 145)]:
		_spawn_ground_actor(MUSHROOM_SCRIPT, pos)
	# 3. Dơi Bào Tử (bay tự do, không snap sàn)
	for pos in [Vector2(420, 96), Vector2(900, 92), Vector2(1500, 110), Vector2(2050, 100)]:
		_spawn_actor(BAT_SCRIPT, pos)
	# 4. Slime Rêu Độc (sàn chính)
	for pos in [Vector2(180, FLOOR_Y), Vector2(1100, FLOOR_Y)]:
		_spawn_ground_actor(SLIME_SCRIPT, pos)
	# 5. Rễ Gai Bò
	for pos in [Vector2(1400, FLOOR_Y), Vector2(2000, FLOOR_Y), Vector2(2100, FLOOR_Y)]:
		_spawn_ground_actor(CRAWLER_SCRIPT, pos)
	# 6. Xạ Thủ Dây Leo — cụm bệ gần nhau để AI nhảy bậc như Chương 2
	for pos in [Vector2(945, 82), Vector2(1120, 119), Vector2(1800, 86)]:
		_spawn_ground_actor(ARCHER_SCRIPT, pos)
	call_deferred("_deferred_snap_ground_mobs")


func _spawn_actor(scr: GDScript, pos: Vector2) -> Node:
	var n := CharacterBody2D.new()
	n.set_script(scr)
	n.position = pos
	n.floor_snap_length = 6.0
	n.floor_max_angle = 0.85
	add_child(n)
	_mobs.append(n)
	return n


func _count_alive_mobs() -> int:
	var alive: int = 0
	for i in range(_mobs.size() - 1, -1, -1):
		var m: Node = _mobs[i]
		if m == null or not is_instance_valid(m):
			_mobs.remove_at(i)
			continue
		if m.is_queued_for_deletion():
			_mobs.remove_at(i)
			continue
		# Chỉ đếm quái thường (không tính boss/add đã chết)
		if bool(m.get("is_dead")):
			continue
		alive += 1
	return alive


func _emit_objective_text(text: String) -> void:
	if text == _last_objective_text:
		return
	_last_objective_text = text
	GameState.objective_text_changed.emit(text)


func _update_mob_counter() -> void:
	var left: int = _count_alive_mobs()
	if _golem_defeated and not _boss_defeated:
		_emit_objective_text("Quái: còn 0 — Tiến vào Hang Thần Mộc")
	elif not _golem_defeated:
		_emit_objective_text("Quái: còn %d" % left)

func apply_player_slow(duration: float = 1.0) -> void:
	_slow_timer = maxf(_slow_timer, duration)
	if player != null and is_instance_valid(player):
		player.velocity.x *= 0.45
		if _slow_ring == null or not is_instance_valid(_slow_ring):
			_slow_ring = Line2D.new()
			_slow_ring.width = 2.0
			_slow_ring.default_color = Color(0.32, 0.90, 0.48, 0.85)
			var pts := PackedVector2Array()
			for i in range(17):
				var a: float = (float(i) / 16.0) * TAU
				pts.append(Vector2(cos(a) * 14.0, sin(a) * 4.5))
			_slow_ring.points = pts
			_slow_ring.position = Vector2(0.0, -2.0)
			player.add_child(_slow_ring)
		_slow_ring.visible = true


func spawn_poison_puff(world_pos: Vector2) -> void:
	var p: CPUParticles2D = null
	for i in range(_puff_pool.size() - 1, -1, -1):
		var c: CPUParticles2D = _puff_pool[i]
		if c == null or not is_instance_valid(c) or not c.is_inside_tree():
			_puff_pool.remove_at(i)
			continue
		if not c.emitting:
			p = c
			break
	if p == null:
		if _puff_pool.size() >= 8:
			p = _puff_pool.pop_front()
			if p != null and is_instance_valid(p):
				if p.emitting:
					p.emitting = false
		else:
			p = CPUParticles2D.new()
			p.texture = TEX_FF
			p.amount = 8
			p.lifetime = 0.65
			p.one_shot = true
			p.explosiveness = 0.8
			p.direction = Vector2(0.0, -1.0)
			p.spread = 55.0
			p.gravity = Vector2(0.0, -18.0)
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 28.0
			p.color = Color(0.32, 0.92, 0.62, 0.72)
			p.z_index = 24
			add_child(p)
		_puff_pool.append(p)
	p.global_position = world_pos + Vector2(0.0, -14.0)
	p.restart()
	p.emitting = true


func _build_cutscene_ui() -> void:
	_cine_layer = CanvasLayer.new()
	_cine_layer.name = "CutsceneLayer"
	_cine_layer.layer = 18
	_cine_layer.visible = false
	add_child(_cine_layer)

	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.position = Vector2(0.0, -24.0)
	_bar_top.size = Vector2(480.0, 22.0)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_layer.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.color = Color.BLACK
	_bar_bot.position = Vector2(0.0, 272.0)
	_bar_bot.size = Vector2(480.0, 22.0)
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_layer.add_child(_bar_bot)

	_dlg_panel = PanelContainer.new()
	_dlg_panel.name = "DialogPanel"
	_dlg_panel.position = Vector2(32.0, 186.0)
	_dlg_panel.size = Vector2(416.0, 60.0)
	_dlg_panel.visible = false
	_dlg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_panel.clip_contents = false
	# Khung thoại đá-đồng tối: StyleBoxFlat viền đồng 2px, nền obsidian đậm (không texture rách).
	var dlg_style := StyleBoxFlat.new()
	dlg_style.bg_color = Color(0.071, 0.063, 0.078, 0.96) # #121014 đá đậm
	dlg_style.border_color = Color(0.541, 0.416, 0.243, 1.0) # #8a6a3e viền đồng cổ
	dlg_style.set_border_width_all(2)
	dlg_style.set_corner_radius_all(3)
	dlg_style.content_margin_left = 10
	dlg_style.content_margin_right = 10
	dlg_style.content_margin_top = 6
	dlg_style.content_margin_bottom = 6
	_dlg_panel.add_theme_stylebox_override("panel", dlg_style)
	_cine_layer.add_child(_dlg_panel)

	var dlg_box := VBoxContainer.new()
	dlg_box.name = "VBox"
	dlg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_theme_constant_override("separation", 2)
	_dlg_panel.add_child(dlg_box)

	_dlg_speaker = Label.new()
	_dlg_speaker.name = "Speaker"
	_dlg_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_font(_dlg_speaker, 11, Color(1.0, 0.86, 0.52, 1.0))
	_dlg_speaker.add_theme_color_override("font_outline_color", Color(0.07, 0.05, 0.04, 1.0))
	_dlg_speaker.add_theme_constant_override("outline_size", 2)
	_dlg_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_child(_dlg_speaker)

	_dlg_text = Label.new()
	_dlg_text.name = "Text"
	_dlg_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.clip_text = false
	_dlg_text.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_dlg_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_apply_font(_dlg_text, 10, Color(0.96, 0.93, 0.84, 1.0))
	_dlg_text.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 1.0))
	_dlg_text.add_theme_constant_override("outline_size", 1)
	_dlg_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_box.add_child(_dlg_text)

	_skip_btn = Button.new()
	_skip_btn.text = "BỎ QUA"
	_skip_btn.position = Vector2(414.0, 2.0)
	_skip_btn.size = Vector2(58.0, 18.0)
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.flat = true
	_skip_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pixel_font != null:
		_skip_btn.add_theme_font_override("font", _pixel_font)
	_skip_btn.add_theme_font_size_override("font_size", 10)
	_skip_btn.add_theme_color_override("font_color", Color(0.95, 0.90, 0.72, 0.95))
	_skip_btn.pressed.connect(func() -> void: _cutscene_skip_requested = true)
	_cine_layer.add_child(_skip_btn)


func _process(delta: float) -> void:
	_time += delta
	for td in _torch_nodes:
		var g: Sprite2D = td["node"]
		var base: float = float(td["base"])
		var ph: float = float(td["phase"])
		var f: float = sin(_time * 10.2 + ph) * 0.10 + cos(_time * 16.7 + ph) * 0.05
		g.modulate.a = clampf(0.42 + f * 1.4, 0.24, 0.72)
		g.scale = Vector2(base + f * 0.4, base + f * 0.4)

	for cd in _cyan_nodes:
		var c: Sprite2D = cd["node"]
		var cph: float = float(cd["phase"])
		c.modulate.a = lerpf(0.18, 0.44, sin(_time * 2.1 + cph) * 0.5 + 0.5)

	for md in _mist_sprites:
		var m: Sprite2D = md["node"]
		var spd: float = float(md["spd"])
		m.position.x += spd * delta
		if spd < 0.0 and m.position.x < -1344.0:
			m.position.x = WORLD_W
		elif spd > 0.0 and m.position.x > WORLD_W:
			m.position.x = -1344.0

	# Lightning window flash mỗi 6-11s
	_lightning_timer -= delta
	if _lightning_timer <= 0.0 and _lightning_rect != null:
		_lightning_timer = randf_range(6.0, 11.0)
		if _lightning_tween != null and _lightning_tween.is_valid():
			_lightning_tween.kill()
		_lightning_rect.visible = true
		_lightning_rect.color.a = 0.12
		_lightning_tween = create_tween()
		_lightning_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_lightning_tween.tween_property(_lightning_rect, "color:a", 0.0, 0.28)
		_lightning_tween.tween_callback(func() -> void:
			if _lightning_rect != null:
				_lightning_rect.visible = false
		)

	# Slow effect quanh chân người chơi
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if player != null and is_instance_valid(player):
			player.velocity.x *= 0.88
		if _slow_timer <= 0.0 and _slow_ring != null and is_instance_valid(_slow_ring):
			_slow_ring.visible = false

	# Cập nhật bộ đếm quái & điều kiện triệu hồi
	if not _miniboss_summon_started and not _golem_defeated:
		var left: int = _count_alive_mobs()
		_emit_objective_text("Quái: còn %d" % left)
		if left <= 0 and _intro_played:
			_miniboss_summon_started = true
			_start_miniboss_summon()

	# Triệu hồi Boss Chính khi vào Sân Boss Seg 4 (sau khi hạ mini-boss)
	if _golem_defeated and not _boss_summon_started and not _boss_defeated and player != null and is_instance_valid(player) and player.global_position.x >= 1950.0:
		_boss_summon_started = true
		_play_boss_cutscene()

	_separate_ground_mobs()

func _play_intro_cutscene() -> void:
	if _intro_played:
		return
	_intro_played = true
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if player == null or not is_instance_valid(player):
		player = get_node_or_null("Player") as CharacterBody2D
	if player == null or not is_instance_valid(player):
		GameState.cutscene_active = false
		GameState.hud_visible_changed.emit(true)
		_update_mob_counter()
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		GameState.cutscene_active = false
		GameState.hud_visible_changed.emit(true)
		_update_mob_counter()
		return
	await get_tree().create_timer(0.2, true, false, true).timeout
	if not is_inside_tree() or player == null or not is_instance_valid(player):
		return
	_cutscene_skip_requested = false
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	_emit_objective_text("")
	_cine_layer.visible = true
	player.velocity = Vector2.ZERO

	var tw_bars := create_tween()
	tw_bars.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_bars.set_parallel(true)
	tw_bars.tween_property(_bar_top, "position:y", 0.0, 0.24)
	tw_bars.tween_property(_bar_bot, "position:y", 248.0, 0.24)
	await tw_bars.finished
	if not is_instance_valid(self) or not is_inside_tree(): return

	var old_pos: Vector2 = player.global_position + Vector2(0.0, -24.0)
	if not _cutscene_skip_requested:
		GameState.focus_camera(cam, old_pos, 1.7, 0.42, self)
		await _show_line("ÔNG LÃO", Color(1.0, 0.90, 0.56, 1.0), "Không khí lạnh và ẩm quá... đây không phải sa mạc Hormaruin.", 2.4)
		if not is_instance_valid(self) or not is_inside_tree(): return

	_dlg_panel.visible = false
	var tw_out := create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.set_parallel(true)
	tw_out.tween_property(_bar_top, "position:y", -24.0, 0.22)
	tw_out.tween_property(_bar_bot, "position:y", 272.0, 0.22)
	GameState.reset_camera(cam, 0.38, Vector2.ONE, Vector2(0.0, -34.0), self)
	await tw_out.finished
	if not is_instance_valid(self) or not is_inside_tree(): return

	_cine_layer.visible = false
	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)
	_update_mob_counter()


func _start_miniboss_summon() -> void:
	if _golem_defeated:
		return
	call_deferred("_play_miniboss_summon_cutscene")


func _play_miniboss_summon_cutscene() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	_cutscene_skip_requested = false
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	_emit_objective_text("")
	_cine_layer.visible = true
	player.velocity = Vector2.ZERO

	var tw_bars := create_tween()
	tw_bars.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_bars.set_parallel(true)
	tw_bars.tween_property(_bar_top, "position:y", 0.0, 0.22)
	tw_bars.tween_property(_bar_bot, "position:y", 248.0, 0.22)
	await tw_bars.finished

	var bia_pos := Vector2(1460.0, 123.0)
	if cam != null and not _cutscene_skip_requested:
		GameState.focus_camera(cam, bia_pos, 1.75, 0.45, self)
		await get_tree().create_timer(0.25, true, false, true).timeout
		if not is_instance_valid(self) or not is_inside_tree(): return
	# VFX triệu hồi tại Bia Cổ
	var fx := _spawn_summon_fx("res://assets/dark_sheets/fx_ch3_miniboss_summon_4f.png", bia_pos + Vector2(0, 28), 1.0, 6.0)
	GameState.shake_camera(3.5, 0.40)
	GameState.screen_flash_triggered.emit(Color(0.30, 0.94, 1.0, 0.26), 0.18)
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_instance_valid(self) or not is_inside_tree(): return
	# Spawn golem
	if _golem == null or not is_instance_valid(_golem):
		_golem = CharacterBody2D.new()
		_golem.name = "MiniBossGolem"
		_golem.set_script(GOLEM_SCRIPT)
		_golem.position = Vector2(1460.0, FLOOR_Y)
		add_child(_golem)
		_golem.connect("miniboss_defeated", _on_golem_defeated)
		# fade in
		_golem.modulate.a = 0.0
		var twg := create_tween()
		twg.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		twg.tween_property(_golem, "modulate:a", 1.0, 0.35)
	if not _cutscene_skip_requested:
		await _show_line("ÔNG LÃO", Color(1.0, 0.90, 0.56, 1.0), "Bia cổ rung chuyển... kẻ gác đá đang thức tỉnh!", 2.0)
		if not is_instance_valid(self) or not is_inside_tree(): return

	_dlg_panel.visible = false
	var tw_out := create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.set_parallel(true)
	tw_out.tween_property(_bar_top, "position:y", -24.0, 0.22)
	tw_out.tween_property(_bar_bot, "position:y", 272.0, 0.22)
	if cam != null:
		GameState.reset_camera(cam, 0.38, Vector2.ONE, Vector2(0.0, -34.0), self)
	await tw_out.finished
	if not is_instance_valid(self) or not is_inside_tree(): return

	_cine_layer.visible = false
	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)
	_emit_objective_text("Hạ Hộ Vệ Đá Rêu!")
	if _golem != null and is_instance_valid(_golem):
		_golem.call("activate")
	if fx != null and is_instance_valid(fx):
		var tfx := get_tree().create_timer(1.2)
		await tfx.timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if is_instance_valid(fx):
			fx.queue_free()

func _play_boss_cutscene() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D

	_cutscene_skip_requested = false
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	_emit_objective_text("")
	_cine_layer.visible = true
	player.velocity = Vector2.ZERO

	var tw_bars := create_tween()
	tw_bars.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_bars.set_parallel(true)
	tw_bars.tween_property(_bar_top, "position:y", 0.0, 0.24)
	tw_bars.tween_property(_bar_bot, "position:y", 248.0, 0.24)
	await tw_bars.finished
	if not is_instance_valid(self) or not is_inside_tree(): return

	var old_pos: Vector2 = player.global_position + Vector2(0.0, -24.0)
	var tree_pos := Vector2(2220.0, 120.0)

	if not _cutscene_skip_requested:
		if cam != null:
			GameState.focus_camera(cam, old_pos, 1.65, 0.42, self)
		await _show_line("ÔNG LÃO", Color(1.0, 0.90, 0.56, 1.0), "Mùi nhựa cổ thụ... rễ cây đang siết chặt cả hang.", 2.2)
		if not is_instance_valid(self) or not is_inside_tree(): return

	if not _cutscene_skip_requested:
		if cam != null:
			GameState.focus_camera(cam, tree_pos, 1.85, 0.50, self)
		await get_tree().create_timer(0.25, true, false, true).timeout
		if not is_instance_valid(self) or not is_inside_tree(): return
		var fx := _spawn_summon_fx("res://assets/dark_sheets/fx_ch3_finalboss_summon_4f.png", Vector2(2220.0, 120.0), 1.35, 6.0)
		GameState.shake_camera(5.0, 0.55)
		# flash cyan/trắng ở frame 2 (xấp xỉ bằng timer)
		await get_tree().create_timer(0.28, true, false, true).timeout
		if not is_instance_valid(self) or not is_inside_tree(): return
		GameState.screen_flash_triggered.emit(Color(0.75, 1.0, 1.0, 0.30), 0.16)
		await get_tree().create_timer(0.20, true, false, true).timeout
		if not is_instance_valid(self) or not is_inside_tree(): return
		# Spawn boss (cố định 100%)
		if _great_tree == null or not is_instance_valid(_great_tree):
			_great_tree = Node2D.new()
			_great_tree.name = "GreatTreeBoss"
			_great_tree.set_script(GREAT_TREE_SCRIPT)
			_great_tree.position = Vector2(2220.0, FLOOR_Y)
			add_child(_great_tree)
			_great_tree.connect("boss_defeated", _on_boss_defeated)
			_great_tree.modulate.a = 0.0
			var twb := create_tween()
			twb.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			twb.tween_property(_great_tree, "modulate:a", 1.0, 0.35)
		if not _cutscene_skip_requested:
			await _show_line("THẦN MỘC HƯ VÔ", Color(0.32, 0.94, 1.0, 1.0), "Kẻ mang tro sa mạc... bước thêm nữa, rễ ta sẽ nuốt chửng ngươi.", 2.8)
			if not is_instance_valid(self) or not is_inside_tree(): return
		if fx != null and is_instance_valid(fx):
			fx.queue_free()

	_dlg_panel.visible = false
	var tw_out := create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.set_parallel(true)
	tw_out.tween_property(_bar_top, "position:y", -24.0, 0.22)
	tw_out.tween_property(_bar_bot, "position:y", 272.0, 0.22)
	if cam != null:
		GameState.reset_camera(cam, 0.40, Vector2.ONE, Vector2(0.0, -34.0), self)
	await tw_out.finished
	if not is_instance_valid(self) or not is_inside_tree(): return

	_cine_layer.visible = false
	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)
	if _great_tree != null and is_instance_valid(_great_tree):
		_great_tree.call("activate_battle")


func _on_golem_defeated() -> void:
	_golem_defeated = true
	if _golem_barrier != null:
		_golem_barrier.collision_layer = 0
	if player != null and is_instance_valid(player) and player.has_method("grant_invuln"):
		player.call("grant_invuln", 0.8)
	GameState.status_message.emit("Rào chắn mở! Tiến vào Hang Thần Mộc!")
	_emit_objective_text("Quái: còn 0 — Tiến vào Hang Thần Mộc")


func _on_boss_defeated() -> void:
	if _boss_defeated:
		return
	_boss_defeated = true
	if player != null and is_instance_valid(player) and player.has_method("grant_invuln"):
		player.call("grant_invuln", 0.8)
	GameState.complete_chapter(3)
	# Trả nhạc về track ải + mốc an toàn để flush save và nhả pool.
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("stop_boss_boost"):
		mm.call("stop_boss_boost", 0.6, -6.0)
	GameState.mark_safe_point()
	_emit_objective_text("")
	GameState.status_message.emit("Thần Mộc Hư Vô đã gục! Đã mở nhánh 4 & 5 trên Phiến Đá Cổ!")
	var t := get_tree().create_timer(2.0, true, false, true)
	await t.timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	GameState.victory_triggered.emit(GameState.moli)


func _spawn_summon_fx(tex_path: String, world_pos: Vector2, scale_v: float, fps: float) -> AnimatedSprite2D:
	var tex: Texture2D = _stage_assets.get(tex_path, null) as Texture2D
	if tex == null:
		tex = _load_tex_safe(tex_path)
	if tex == null:
		# Fallback VFX nếu chưa có sheet: burst cyan additive + hạt
		var fallback := Node2D.new()
		fallback.global_position = world_pos
		fallback.z_index = 24
		add_child(fallback)
		var g := Sprite2D.new()
		g.texture = TEX_GLOW
		g.material = _add_mat
		g.scale = Vector2(2.2 * scale_v, 2.2 * scale_v)
		g.modulate = Color(0.30, 0.96, 1.0, 0.85)
		fallback.add_child(g)
		var p := CPUParticles2D.new()
		p.texture = TEX_FF
		p.material = _add_mat
		p.amount = 18
		p.lifetime = 0.6
		p.one_shot = true
		p.explosiveness = 0.9
		p.direction = Vector2(0, -1)
		p.spread = 180.0
		p.gravity = Vector2(0, -10)
		p.initial_velocity_min = 30.0
		p.initial_velocity_max = 90.0
		p.scale_amount_min = 0.8
		p.scale_amount_max = 1.8
		p.color = Color(0.35, 0.96, 1.0, 0.9)
		fallback.add_child(p)
		p.emitting = true
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(g, "modulate:a", 0.0, 0.6)
		tw.tween_callback(fallback.queue_free)
		return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("fx")
	sf.set_animation_speed("fx", fps)
	sf.set_animation_loop("fx", true)
	for i in range(4):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((i % 2) * 128, (i / 2) * 128, 128, 128)
		sf.add_frame("fx", at)
	var spr := AnimatedSprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.sprite_frames = sf
	spr.animation = "fx"
	spr.scale = Vector2(scale_v, scale_v)
	spr.global_position = world_pos
	spr.z_index = 24
	spr.material = _add_mat
	add_child(spr)
	spr.play("fx")
	return spr


func _show_line(speaker: String, col: Color, line: String, hold_sec: float) -> void:
	_dlg_speaker.text = speaker
	_dlg_speaker.add_theme_color_override("font_color", col)
	_dlg_text.text = line
	_dlg_panel.visible = true
	var elapsed: float = 0.0
	while elapsed < hold_sec and not _cutscene_skip_requested:
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
		elapsed += get_process_delta_time()


func _apply_font(lbl: Label, size_px: int, col: Color) -> void:
	if _pixel_font != null:
		lbl.add_theme_font_override("font", _pixel_font)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)


func _preload_stage_assets() -> void:
	_stage_assets.clear()
	for p in STAGE_ASSET_PATHS:
		var tex := _load_tex_safe(p)
		if tex != null:
			_stage_assets[p] = tex


func _release_stage_assets() -> void:
	# Nhả tham chiếu nền/asset chương cũ để mở rộng mượt tới 20 chương.
	var bg_spr := get_node_or_null("BgSeamless") as Sprite2D
	if bg_spr != null and is_instance_valid(bg_spr):
		bg_spr.texture = null
	_stage_assets.clear()


func _load_tex_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
		var tex2 := ResourceLoader.load(path) as Texture2D
		if tex2 != null:
			return tex2
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var im := Image.load_from_file(abs_p)
		if im != null and im.get_width() > 0:
			return ImageTexture.create_from_image(im)
	# Fallback: thử tìm theo tên file trong assets/dark_sheets
	var fname := path.get_file()
	var alt := "res://assets/dark_sheets/" + fname
	if alt != path and FileAccess.file_exists(ProjectSettings.globalize_path(alt)):
		var im2 := Image.load_from_file(ProjectSettings.globalize_path(alt))
		if im2 != null and im2.get_width() > 0:
			return ImageTexture.create_from_image(im2)
	return null
