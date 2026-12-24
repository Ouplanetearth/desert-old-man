extends Node

# ---- EventBus (GameState) ----
# CHỈ dùng cho sự kiện LIÊN-MÀN: đổi chương, mở bản đồ, save, HUD, boss bar toàn cục.
# Tương tác NỘI BỘ ải (đánh trúng, nhặt rương, bật khiên, quái nhận đòn) gọi TRỰC TIẾP
# bằng hàm có kiểu trên node liên quan, KHÔNG phát signal toàn cục.

signal stats_changed(hp: int, max_hp: int, energy: float, max_energy: float, potions: int, max_potions: int)
signal moli_changed(amount: int)
signal cooldowns_changed(dash_ratio: float, s1_ratio: float, s2_ratio: float, s3_ratio: float, parry_ratio: float, energy: float)
signal cooldown_seconds_changed(dash_sec: float, s1_sec: float, s2_sec: float, s3_sec: float, parry_sec: float)
signal shield_state_changed(active: bool)
signal status_message(text: String)
signal boss_hp_changed(show_bar: bool, hp: int, max_hp: int, phase: int)
signal boss_bar_slide_in(hp: int, max_hp: int, phase: int)
signal void_portal_sequence_requested(chest_pos: Vector2)
signal victory_triggered(moli_total: int)
signal defeat_triggered(moli_total: int)
signal damage_vignette_triggered()
signal screen_flash_triggered(color: Color, duration: float)
signal energy_gained()
signal energy_insufficient(skill_index: int)
signal hud_visible_changed(is_visible: bool)
signal boss_intro_started()
signal boss_intro_ended()
signal objective_text_changed(text: String)
signal exp_changed(level: int, exp_cur: int, exp_next: int)
signal level_up_triggered(level: int, bonuses: Array[String])
signal potions_changed(potions: int, max_potions: int)
signal hud_quest_changed(chapter_name: String, status_text: String)
signal hud_objective_changed(text: String)

# Mirror mặc định của player.MAX_POTIONS khi chưa có player trong cây.
const MAX_POTIONS_DEFAULT: int = 99
const MIN_START_POTIONS: int = 3

var moli: int = 0
var player_hp: int = 0
var player_level: int = 1
var player_exp: int = 0
var player_level_bonus_hp: int = 0
var player_level_damage_mul: float = 1.0
var cutscene_active: bool = false
var current_boss_title: String = "ẢNH THÂN KUISAR"
var current_boss_title_p2: String = "ẢNH THÂN KUISAR — HỎA DIỄM"
var current_defeat_message: String = "Kuisar vẫn còn đứng vững... thử lại nhé!"
var carry_hp: int = -1
var skill_levels: Dictionary = {}

const SKILL_UPGRADES: Array[Dictionary] = [
	{"id": "sword_mastery", "name": "Kiếm Pháp",     "short": "+15% sát kiếm/cấp",   "base_price": 45, "price_step": 35, "max_lv": 5, "icon": "res://assets/pixel16/dream/skills/azure_slash.png"},
	{"id": "wind_dash",     "name": "Lướt Gió",      "short": "-10% hồi lướt/cấp",   "base_price": 40, "price_step": 30, "max_lv": 5, "icon": "res://assets/pixel16/dream/skills/shadow_step.png"},
	{"id": "iron_body",     "name": "Hộ Thân",       "short": "+20 HP tối đa/cấp",   "base_price": 50, "price_step": 40, "max_lv": 5, "icon": "res://assets/pixel16/dream/skills/ancient_shield.png"},
	{"id": "tornado_power", "name": "Xoáy Lốc",      "short": "+20% sát lốc/cấp",    "base_price": 55, "price_step": 45, "max_lv": 5, "icon": "res://assets/pixel16/dream/skills/void_tornado.png"},
	{"id": "spirit_surge",  "name": "Khí Thế",       "short": "+12% hồi NL/cấp",     "base_price": 40, "price_step": 30, "max_lv": 5, "icon": "res://assets/pixel16/dream/skills/sunset_lightning.png"},
	{"id": "alchemy_art",   "name": "Thuật Giả Kim", "short": "+15% hiệu thuốc/cấp", "base_price": 45, "price_step": 35, "max_lv": 5, "icon": "res://assets/pixel16/shop/potions/large_hp_potion.png"},
]
var carry_energy: float = -1.0
var carry_potions: int = -1
# Bản phản chiếu số bình máu hiện có (nguồn thật: InventoryManager) để HUD/popup đọc snapshot
var potions: int = 0
# Snapshot bình máu đầu ải để CHƠI LẠI không rơi về 0.
var stage_start_potions: int = MIN_START_POTIONS
var _retrying_stage: bool = false
var stages_cleared: int = 0
var current_stage_idx: int = 1
var current_scene_is_shop: bool = false
var last_scene_path: String = ""
var last_player_x: float = -1.0
var cleared_chapters: Array[int] = []
var unlocked_chapters: Array[int] = [3]
var unlocked_dream_skills: Array[String] = []
var dream_milestones_seen: Array[int] = []
var debug_force_dream_next_sleep: bool = false
# Cờ debug gọn nhẹ: bật để HUD hiện FPS + thời gian physics/render. Mặc định TẮT.
var debug_perf_overlay: bool = false
# Cờ debug truy vết sát thương: in [DMG] src/amt/hp/pos. Mặc định TẮT.
var debug_damage_log: bool = false
var _scorch_pool: Array[Node2D] = []
const MAX_SCORCH_DECALS: int = 12
var _sparks_pool: Array[CPUParticles2D] = []
const MAX_SPARKS_POOL: int = 12
var _text_pool: Array[Node2D] = []
const MAX_TEXT_POOL: int = 12
var _time_effect_remaining_usec: int = 0
var _time_effect_active: bool = false
var _last_usec: int = 0
var _shake_callback: Callable = Callable()
var _hitstop_cooldown_until_usec: int = 0
var _hitstop_gen: int = 0
# Snapshot save an toàn: khoá ghi file giữa combat, chỉ flush ở mốc an toàn.
var save_locked: bool = false
var _save_pending: bool = false
# Cache chuỗi hiển thị (HUD/damage popup) - chỉ format khi giá trị thật sự đổi.
var _fmt_cache: Dictionary = {}
var _transition_callback: Callable = Callable()
var enemy_grace_active: bool = false
var _enemy_grace_until_usec: int = 0

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://save.cfg"
const MAIN_MENU_SCENE: String = "res://scenes/ui/MainMenu.tscn"
const GAMEPLAY_SCENE: String = "res://scenes/levels/TestArena.tscn"
const VOID_BOSS_SCENE: String = "res://scenes/levels/VoidBossArena.tscn"
const CHAPTER3_SCENE: String = "res://scenes/Chapter3SporeForest.tscn"
const SHOP_SCENE: String = "res://scenes/shop/ApothecaryShop.tscn"
const DREAM_SCENE: String = "res://scenes/DreamRealm.tscn"
const HUB_CELLAR_SCENE: String = "res://scenes/hub/ShopCellar.tscn"
const HUB_VILLAGE_SCENE: String = "res://scenes/hub/VillageStreet.tscn"
const HUB_MARKET_SCENE: String = "res://scenes/hub/VillageMarket.tscn"
const HUB_BLACKSMITH_SCENE: String = "res://scenes/hub/BlacksmithCorner.tscn"
const HUB_GARDEN_SCENE: String = "res://scenes/hub/HerbalistGarden.tscn"
const HUB_OASIS_SCENE: String = "res://scenes/hub/DesertOasis.tscn"
const HUB_FOREST_SCENE: String = "res://scenes/hub/WildForest.tscn"
const HUB_OUTSKIRTS_SCENE: String = "res://scenes/hub/DesertOutskirts.tscn"
const HUB_RUIN_ALTAR_SCENE: String = "res://scenes/hub/AncientRuinAltar.tscn"
const HUB_CARAVAN_SCENE: String = "res://scenes/hub/AbandonedCaravan.tscn"
const HUB_DUNGEON_APPROACH_SCENE: String = "res://scenes/hub/DungeonApproach.tscn"
var pending_hub_spawn_x: float = -1.0
var pending_hub_facing_left: bool = false
var pending_ancient_stone_return: bool = false

# 6 Kỹ Năng Giấc Mơ (sheet_dream_skills_3x2.png)
const DREAM_SKILLS: Array[Dictionary] = [
	{
		"id": "azure_slash",
		"name": "Kiếm Khí Xanh",
		"price": 110,
		"desc": "+25% sát thương kiếm thường & chém ánh xanh.",
		"icon": "res://assets/pixel16/dream/skills/azure_slash.png",
	},
	{
		"id": "void_tornado",
		"name": "Lốc Cát Hư Vô",
		"price": 135,
		"desc": "Lốc Xoáy hút rộng hơn & +40% sát thương.",
		"icon": "res://assets/pixel16/dream/skills/void_tornado.png",
	},
	{
		"id": "ancient_shield",
		"name": "Hộ Thuẫn Cổ Đại",
		"price": 120,
		"desc": "Khiên Cát +1.5s & giảm 70% sát thương nhận.",
		"icon": "res://assets/pixel16/dream/skills/ancient_shield.png",
	},
	{
		"id": "shadow_step",
		"name": "Ảnh Bước",
		"price": 125,
		"desc": "Giảm 30% hồi chiêu Dash & tăng tốc độ lướt.",
		"icon": "res://assets/pixel16/dream/skills/shadow_step.png",
	},
	{
		"id": "void_lifesteal",
		"name": "Hút Huyết Hư Không",
		"price": 150,
		"desc": "Mỗi đòn kiếm trúng hồi lại 10% dmg thành HP.",
		"icon": "res://assets/pixel16/dream/skills/void_lifesteal.png",
	},
	{
		"id": "sunset_lightning",
		"name": "Chém Sét Hoàng Hôn",
		"price": 165,
		"desc": "Đòn thứ 3 combo giáng sét (+18 sát thương).",
		"icon": "res://assets/pixel16/dream/skills/sunset_lightning.png",
	},
]

var sound_enabled: bool = true
var camera_shake_enabled: bool = true
var intro_seen: bool = false
var tutorial_done: bool = false
var tutorial_return_pending: bool = false

const FLOATING_TEXT_SCENE: PackedScene = preload("res://scenes/world/FloatingText.tscn")
const GLOW_VFX_SCENE: PackedScene = preload("res://scenes/vfx/GlowVFX.tscn")
const TEX_DUST: Texture2D = preload("res://assets/pixel16/vfx/dust_puff_2f.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_SHOCK: Texture2D = preload("res://assets/pixel16/vfx/sky_shockwave.png")
const TEX_SHADOW_BLOB: Texture2D = preload("res://assets/pixel16/vfx/shadow_blob.png")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	Engine.time_scale = 1.0
	load_settings()
	load_save()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt_usec: int = maxi(0, now_usec - _last_usec)
	_last_usec = now_usec
	if _time_effect_active:
		_time_effect_remaining_usec -= real_dt_usec
		if _time_effect_remaining_usec <= 0:
			_time_effect_active = false
			_time_effect_remaining_usec = 0
			Engine.time_scale = 1.0
	if enemy_grace_active and now_usec >= _enemy_grace_until_usec:
		enemy_grace_active = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		var tree := get_tree()
		if tree != null and tree.current_scene != null:
			var sp: String = str(tree.current_scene.scene_file_path)
			if sp != "" and sp != MAIN_MENU_SCENE and sp != "res://scenes/ui/StudioSplash.tscn" and sp != "res://scenes/ui/OpeningCutscene.tscn":
				var px: float = -1.0
				if is_hub_scene_path(sp):
					var pnode := tree.get_first_node_in_group("player") as Node2D
					if pnode == null and tree.current_scene.has_node("Player"):
						pnode = tree.current_scene.get_node("Player") as Node2D
					if pnode != null:
						px = pnode.global_position.x
				record_last_location(sp, px)
				return
		save_game()


func add_moli(amount: int) -> void:
	moli = maxi(0, moli + amount)
	moli_changed.emit(moli)
	save_game()


func spend_moli(amount: int) -> bool:
	if amount <= 0:
		return true
	if moli < amount:
		return false
	moli -= amount
	moli_changed.emit(moli)
	save_game()
	return true


# ---- Single Writer: mọi thay đổi ví đi qua add_moli/spend_moli (alias có kiểu) ----
func add_coins(amount: int) -> void:
	add_moli(amount)


func spend_coins(amount: int) -> bool:
	return spend_moli(amount)


func go_to_shop(label: String = "Quán Thuốc — Hormaruin", from_ancient_stone: bool = false) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	var _st := get_node_or_null("/root/SceneTransition")
	if _st != null and _st.has_method("is_transitioning") and bool(_st.call("is_transitioning")) and _st.has_method("force_reset_overlay"):
		_st.call("force_reset_overlay")
	current_scene_is_shop = true
	pending_hub_spawn_x = 180.0 if from_ancient_stone else 112.0
	pending_hub_facing_left = false
	pending_ancient_stone_return = from_ancient_stone
	last_scene_path = SHOP_SCENE
	last_player_x = pending_hub_spawn_x
	save_game()
	_reset_run_state(-4.0, false)
	var target := SHOP_SCENE
	if not ResourceLoader.exists(target):
		push_warning("[GameState] Missing shop scene: " + target)
		return
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", target, label)
	else:
		var err := get_tree().change_scene_to_file(target)
		if err != OK:
			push_warning("[GameState] change_scene_to_file failed: " + str(err))


func go_to_hub_scene(scene_path: String, spawn_x: float = 96.0, _label: String = "", facing_left: bool = false) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	var target := scene_path
	if target == "" or not ResourceLoader.exists(target):
		push_warning("[GameState] Hub scene missing: " + target + " -> SHOP fallback")
		target = SHOP_SCENE
	current_scene_is_shop = true
	pending_hub_spawn_x = spawn_x
	pending_hub_facing_left = facing_left
	pending_ancient_stone_return = false
	last_scene_path = target
	last_player_x = spawn_x
	save_game()
	_reset_run_state(-4.0, false)
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene_fast"):
		st.call("change_scene_fast", target, 0.25)
	elif st != null and st.has_method("change_scene"):
		st.call("change_scene", target, "")
	else:
		var err := get_tree().change_scene_to_file(target)
		if err != OK and ResourceLoader.exists(SHOP_SCENE):
			get_tree().change_scene_to_file(SHOP_SCENE)


func go_to_dungeon(label: String = "Chương I — Hầm Ngục Hormaruin", stage_num: int = -1) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	var _st := get_node_or_null("/root/SceneTransition")
	if _st != null and _st.has_method("is_transitioning") and bool(_st.call("is_transitioning")) and _st.has_method("force_reset_overlay"):
		_st.call("force_reset_overlay")
	if stage_num > 0:
		current_stage_idx = stage_num
	current_scene_is_shop = false
	var clk := get_node_or_null("/root/DayNightClock")
	if clk != null and clk.has_method("set_hub_active"):
		clk.call("set_hub_active", false)
	var target: String = VOID_BOSS_SCENE if (stage_num > 0 and stage_num % 2 == 0) else GAMEPLAY_SCENE
	if not ResourceLoader.exists(target):
		push_warning("[GameState] Dungeon scene missing: " + target + " -> SHOP fallback")
		target = SHOP_SCENE
	last_scene_path = target
	last_player_x = -1.0
	save_game()
	_reset_run_state(-6.0, false)
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", target, label)
	else:
		var err := get_tree().change_scene_to_file(target)
		if err != OK and ResourceLoader.exists(SHOP_SCENE):
			get_tree().change_scene_to_file(SHOP_SCENE)


func go_to_dream_realm(milestone: int = 4) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	current_scene_is_shop = false
	set_meta("active_dream_milestone", milestone)
	save_game()
	_reset_run_state(-4.0, false)
	var target := DREAM_SCENE
	if not ResourceLoader.exists(target):
		target = SHOP_SCENE
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", target, "Không Gian Giấc Mơ...")
	else:
		var err := get_tree().change_scene_to_file(target)
		if err != OK and ResourceLoader.exists(SHOP_SCENE):
			get_tree().change_scene_to_file(SHOP_SCENE)


func is_hub_scene_path(scene_path: String) -> bool:
	return scene_path == SHOP_SCENE \
		or scene_path == HUB_VILLAGE_SCENE \
		or scene_path == HUB_MARKET_SCENE \
		or scene_path == HUB_CELLAR_SCENE \
		or scene_path == HUB_BLACKSMITH_SCENE \
		or scene_path == HUB_GARDEN_SCENE \
		or scene_path == HUB_OASIS_SCENE \
		or scene_path == HUB_FOREST_SCENE \
		or scene_path == HUB_OUTSKIRTS_SCENE \
		or scene_path == HUB_RUIN_ALTAR_SCENE \
		or scene_path == HUB_CARAVAN_SCENE \
		or scene_path == HUB_DUNGEON_APPROACH_SCENE


func continue_from_save() -> void:
	# Luôn gỡ kẹt pause/cutscene trước khi chuyển scene
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	var st0 := get_node_or_null("/root/SceneTransition")
	if st0 != null and st0.has_method("force_reset_overlay") and st0.has_method("is_transitioning") and bool(st0.call("is_transitioning")):
		st0.call("force_reset_overlay")
	load_save()
	var target: String = last_scene_path
	if target == "" or not ResourceLoader.exists(target):
		target = SHOP_SCENE
	if not ResourceLoader.exists(target):
		target = MAIN_MENU_SCENE

	# VoidBossArena: nếu boss Chương 2 đã hạ rồi thì đưa về Tiệm Thuốc (không vào đấu trường trống)
	if target == VOID_BOSS_SCENE and stages_cleared >= 2:
		target = SHOP_SCENE

	var safe_hubs := [SHOP_SCENE, HUB_VILLAGE_SCENE, HUB_MARKET_SCENE]
	# Chỉ 3 hub này mới dùng last_player_x (clamp an toàn). Hub khác spawn mặc định.
	if target in safe_hubs:
		current_scene_is_shop = true
		var sx: float = clampf(last_player_x, 48.0, 580.0) if last_player_x >= 0.0 else -1.0
		pending_hub_spawn_x = sx
		pending_hub_facing_left = false
		pending_ancient_stone_return = false
		last_scene_path = target
		save_game()
		_reset_run_state(-4.0, false)
		var st := get_node_or_null("/root/SceneTransition")
		if st != null and st.has_method("change_scene_fast"):
			st.call("change_scene_fast", target, 0.25)
		elif st != null and st.has_method("change_scene"):
			st.call("change_scene", target, "")
		else:
			var err := get_tree().change_scene_to_file(target)
			if err != OK and ResourceLoader.exists(SHOP_SCENE):
				get_tree().change_scene_to_file(SHOP_SCENE)
		return

	# Hub khác (ngoài 3 hub cho phép): không dùng last_player_x
	if is_hub_scene_path(target):
		current_scene_is_shop = true
		pending_hub_spawn_x = -1.0
		pending_hub_facing_left = false
		pending_ancient_stone_return = false
		last_scene_path = target
		save_game()
		_reset_run_state(-4.0, false)
		var st_h := get_node_or_null("/root/SceneTransition")
		if st_h != null and st_h.has_method("change_scene_fast"):
			st_h.call("change_scene_fast", target, 0.25)
		elif st_h != null and st_h.has_method("change_scene"):
			st_h.call("change_scene", target, "")
		else:
			var errh := get_tree().change_scene_to_file(target)
			if errh != OK and ResourceLoader.exists(SHOP_SCENE):
				get_tree().change_scene_to_file(SHOP_SCENE)
		return

	# Dungeon / scene chiến đấu (Chapter3SporeForest, TestArena, VoidBossArena...): KHÔNG dùng last_player_x
	current_scene_is_shop = false
	pending_hub_spawn_x = -1.0
	pending_hub_facing_left = false
	pending_ancient_stone_return = false
	last_scene_path = target
	save_game()
	_reset_run_state(-6.0, false)
	var st2 := get_node_or_null("/root/SceneTransition")
	if st2 != null and st2.has_method("change_scene"):
		st2.call("change_scene", target, "")
	else:
		var err2 := get_tree().change_scene_to_file(target)
		if err2 != OK and ResourceLoader.exists(SHOP_SCENE):
			get_tree().change_scene_to_file(SHOP_SCENE)


func mark_stage_cleared(stage_num: int) -> void:
	stages_cleared = maxi(stages_cleared, stage_num)
	current_stage_idx = maxi(current_stage_idx, stage_num)
	# Đồng bộ chương 3..20 (nếu stage_num là chapter id)
	if stage_num >= 3 and stage_num <= 20:
		ensure_chapter_defaults()
		if not cleared_chapters.has(stage_num):
			cleared_chapters.append(stage_num)
			cleared_chapters.sort()
		var def := get_chapter_def(stage_num)
		var to_unlock: Array = def.get("unlocks", [])
		for uid in to_unlock:
			unlock_chapter(int(uid))
	save_game()


func get_skill_upgrade_def(skill_id: String) -> Dictionary:
	for s in SKILL_UPGRADES:
		if str(s["id"]) == skill_id:
			return s
	return {}


func get_skill_level(skill_id: String) -> int:
	return clampi(int(skill_levels.get(skill_id, 0)), 0, 5)


func get_skill_upgrade_price(skill_id: String) -> int:
	var def := get_skill_upgrade_def(skill_id)
	if def.is_empty():
		return 9999
	return int(def["base_price"]) + get_skill_level(skill_id) * int(def["price_step"])


func buy_skill_upgrade(skill_id: String) -> bool:
	var def := get_skill_upgrade_def(skill_id)
	if def.is_empty():
		return false
	var lv: int = get_skill_level(skill_id)
	if lv >= int(def["max_lv"]):
		return false
	var price: int = get_skill_upgrade_price(skill_id)
	if moli < price:
		return false
	moli -= price
	skill_levels[skill_id] = lv + 1
	moli_changed.emit(moli)
	save_game()
	return true


func get_sword_damage_mult() -> float:
	return (1.0 + 0.15 * float(get_skill_level("sword_mastery"))) * player_level_damage_mul


func get_dash_cooldown_mult() -> float:
	return pow(0.90, float(get_skill_level("wind_dash")))


func get_bonus_max_hp() -> int:
	return 20 * get_skill_level("iron_body") + player_level_bonus_hp


func exp_to_next(level: int = -1) -> int:
	var lv: int = player_level if level < 0 else level
	return 40 + (lv - 1) * 26


func ensure_min_start_potions() -> int:
	# Mỗi lần vào ải / retry: đảm bảo >= MIN_START_POTIONS và giữ snapshot đầu ải.
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("count_item") or not inv.has_method("add_item"):
		stage_start_potions = maxi(stage_start_potions, MIN_START_POTIONS)
		set_potions_snapshot(maxi(potions, MIN_START_POTIONS))
		potions_changed.emit(potions, _max_potions())
		_emit_hud_stats_now()
		return potions
	var cur: int = int(inv.call("count_item", "small_hp_potion"))
	var target: int = maxi(stage_start_potions, MIN_START_POTIONS) if _retrying_stage else maxi(cur, MIN_START_POTIONS)
	if cur < target:
		inv.call("add_item", "small_hp_potion", target - cur)
	elif cur > target:
		if inv.has_method("remove_item"):
			inv.call("remove_item", "small_hp_potion", cur - target)
	_retrying_stage = false
	cur = int(inv.call("count_item", "small_hp_potion"))
	set_potions_snapshot(cur)
	stage_start_potions = maxi(potions, MIN_START_POTIONS)
	potions_changed.emit(potions, _max_potions())
	_emit_hud_stats_now()
	return potions


func ensure_stage_entry_potion() -> int:
	# Tương thích ngược: giữ tên cũ, dùng logic min-3 mới.
	return ensure_min_start_potions()


# ---------- Single Writer cho potions / hp ----------

func _max_potions() -> int:
	if is_inside_tree():
		var pl := get_tree().get_first_node_in_group("player")
		if pl != null and pl.get("MAX_POTIONS") != null:
			return int(pl.get("MAX_POTIONS"))
	return MAX_POTIONS_DEFAULT


func set_potions_snapshot(n: int) -> int:
	# Chỉ dùng khi ĐỌC lại từ InventoryManager; vẫn là cửa ghi duy nhất của mirror.
	potions = clampi(n, 0, _max_potions())
	return potions


func add_potion(count: int = 1) -> int:
	if count <= 0:
		return 0
	var max_p := _max_potions()
	if potions >= max_p:
		status_message.emit("Đã đầy bình máu (%d/%d)" % [potions, max_p])
		return 0
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("add_item"):
		return 0
	var added: int = int(inv.call("add_item", "small_hp_potion", mini(count, max_p - potions)))
	if added > 0:
		set_potions_snapshot(potions + added)
		potions_changed.emit(potions, max_p)
	return added


func consume_potion(count: int = 1) -> bool:
	if potions < count:
		return false
	var shop := get_node_or_null("/root/ShopManager")
	var ok: bool = false
	if shop != null and shop.has_method("consume_hp_potion"):
		ok = bool(shop.call("consume_hp_potion"))
	if ok:
		set_potions_snapshot(potions - count)
		potions_changed.emit(potions, _max_potions())
	return ok


func apply_decorative_mouse_ignore(root: Node) -> int:
	# Đợt 9: TextureRect/Label/viền trang trí không bắt touch; chỉ nút bấm thật giữ STOP.
	if root == null or not is_instance_valid(root):
		return 0
	var count: int = 0
	if root is Control:
		var c := root as Control
		if c is TextureRect or c is Label:
			if c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				count += 1
	for ch in root.get_children():
		count += apply_decorative_mouse_ignore(ch)
	return count


func apply_player_hp(value: int, max_hp: int) -> int:
	# Cửa ghi duy nhất cho mirror HP của GameState (player vẫn giữ HP runtime).
	player_hp = clampi(value, 0, maxi(1, max_hp))
	return player_hp


func _emit_hud_stats_now() -> void:
	if not is_inside_tree():
		return
	var pl := get_tree().get_first_node_in_group("player")
	if pl != null and pl.has_method("_emit_hud_stats"):
		pl.call("_emit_hud_stats")
		return
	var mhp: int = 120 + get_bonus_max_hp()
	var hp_now: int = player_hp if player_hp > 0 else mhp
	stats_changed.emit(hp_now, mhp, 100.0, 100.0, potions, _max_potions())


# ---------- Session / Save / Pool / Music ----------

func begin_stage_session() -> void:
	# Dữ liệu phiên sạch mỗi lần vào ải/CHƠI LẠI; không đụng tiến độ bền vững.
	hard_reset_time()
	cutscene_active = false
	enemy_grace_active = false
	_enemy_grace_until_usec = 0
	save_locked = false
	_save_pending = false
	# Dọn DOT/projectile/vfx còn sót từ màn trước.
	clear_scorch_pool()
	clear_fx_pools()


func lock_saves() -> void:
	save_locked = true


func unlock_saves(flush: bool = true) -> void:
	save_locked = false
	if flush and _save_pending:
		_save_pending = false
		save_game()


func mark_safe_point() -> void:
	# Mốc an toàn: hạ Boss, về Hub, chuyển ải.
	unlock_saves(false)
	save_game()


func trim_pool(keep: int = 6) -> void:
	# Nhả bớt pool đạn/tia lửa/decal sau khi hạ Boss hoặc đổi chương (RAM đỉnh Android).
	keep = maxi(0, keep)
	for arr in [_text_pool, _sparks_pool, _scorch_pool]:
		while arr.size() > keep:
			var n = arr.pop_back()
			if n != null and is_instance_valid(n):
				n.queue_free()


func roll_chest_index(_scene_id: String, count: int) -> int:
	# Chọn ngẫu nhiên chỉ số để spawn chest/rương (count <= 0 thì trả về 0).
	if count <= 0:
		return 0
	return randi() % count


func cached_fmt(prefix: String, value: int) -> String:
	var bucket: Dictionary = _fmt_cache.get(prefix, {})
	if bucket.has(value):
		return str(bucket[value])
	var s: String = prefix + str(value)
	if bucket.size() < 64:
		bucket[value] = s
		_fmt_cache[prefix] = bucket
	return s


func enter_stage_music() -> void:
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_stage_combat"):
		mm.call("play_stage_combat", 0.6, -6.0)


func reset_level_progress() -> void:
	player_level = 1
	player_exp = 0
	player_level_bonus_hp = 0
	player_level_damage_mul = 1.0
	exp_changed.emit(player_level, player_exp, exp_to_next())


func add_exp(amount: int) -> void:
	if amount <= 0:
		return
	player_exp += amount
	var leveled: bool = false
	while player_exp >= exp_to_next() and player_level < 30:
		player_exp -= exp_to_next()
		player_level += 1
		player_level_bonus_hp += 5
		player_level_damage_mul += 0.04
		leveled = true
	exp_changed.emit(player_level, player_exp, exp_to_next())
	if leveled:
		var gained_lines: Array[String] = ["↑ +5 HP TỐI ĐA", "↑ +4% SÁT THƯƠNG"]
		level_up_triggered.emit(player_level, gained_lines)


func get_tornado_damage_mult() -> float:
	return 1.0 + 0.20 * float(get_skill_level("tornado_power"))


func get_energy_regen_mult() -> float:
	return 1.0 + 0.12 * float(get_skill_level("spirit_surge"))


func get_potion_effect_mult() -> float:
	return 1.0 + 0.15 * float(get_skill_level("alchemy_art"))


func get_dream_skill_def(skill_id: String) -> Dictionary:
	for s in DREAM_SKILLS:
		if str(s["id"]) == skill_id:
			return s
	return {}


func has_dream_skill(skill_id: String) -> bool:
	return unlocked_dream_skills.has(skill_id)


func unlock_dream_skill(skill_id: String) -> bool:
	if unlocked_dream_skills.has(skill_id):
		return false
	var def: Dictionary = get_dream_skill_def(skill_id)
	if def.is_empty():
		return false
	var price: int = int(def.get("price", 120))
	if not spend_moli(price):
		return false
	unlocked_dream_skills.append(skill_id)
	save_game()
	return true


func get_pending_dream_milestone() -> int:
	if debug_force_dream_next_sleep:
		debug_force_dream_next_sleep = false
		var m_dbg: int = maxi(4, (int(floor(float(stages_cleared) / 4.0)) + 1) * 4)
		return m_dbg
	if stages_cleared < 4:
		return 0
	var max_milestone: int = int(floor(float(stages_cleared) / 4.0)) * 4
	for m in range(4, max_milestone + 1, 4):
		if not dream_milestones_seen.has(m):
			return m
	return 0


func mark_dream_milestone_seen(milestone: int) -> void:
	if milestone > 0 and not dream_milestones_seen.has(milestone):
		dream_milestones_seen.append(milestone)
		save_game()


# --- Chapter map (Phiến Đá Cổ — Cây Cổ Thụ) Ch.3..Ch.20 ---
# Toạ độ pos nằm trong vùng ui_stone_tree_bg.png (368x188), mọc từ GỐC (dưới) lên NGỌN (trên)
const CHAPTER_DEFS: Array[Dictionary] = [
	{"id": 3,  "name": "Rừng Bào Tử Tối",      "boss_name": "Thần Mộc Hư Vô",         "prereq": [],           "unlocks": [4, 5],       "pos": Vector2(184, 143), "scene_path": CHAPTER3_SCENE},
	{"id": 4,  "name": "Băng Động Pha Lê",     "boss_name": "Tinh Linh Băng Cổ",      "prereq": [3],          "unlocks": [6],          "pos": Vector2(122, 121), "scene_path": GAMEPLAY_SCENE, "dream_event": true},
	{"id": 5,  "name": "Lò Rèn Dung Nham",     "boss_name": "Khổng Lồ Tro Lửa",       "prereq": [3],          "unlocks": [6],          "pos": Vector2(246, 121), "scene_path": GAMEPLAY_SCENE},
	{"id": 6,  "name": "Hầm Mộ Xương",         "boss_name": "Tướng Hài Cốt",          "prereq": [4, 5],       "unlocks": [7, 8],       "pos": Vector2(184, 98),  "scene_path": GAMEPLAY_SCENE},
	{"id": 7,  "name": "Thành Cổ Đáy Biển",    "boss_name": "Vệ Binh San Hô",         "prereq": [6],          "unlocks": [9],          "pos": Vector2(82, 99),   "scene_path": GAMEPLAY_SCENE},
	{"id": 8,  "name": "Thung Lũng Mơ",        "boss_name": "Ảnh Mộng Cổ Đại",        "prereq": [6],          "unlocks": [10],         "pos": Vector2(286, 99),  "scene_path": GAMEPLAY_SCENE, "dream_event": true},
	{"id": 9,  "name": "Tháp Đồng Hồ",         "boss_name": "Kẻ Giữ Kim Giờ",         "prereq": [7],          "unlocks": [11, 13],     "pos": Vector2(130, 81),  "scene_path": GAMEPLAY_SCENE},
	{"id": 10, "name": "Đỉnh Bão Mây",         "boss_name": "Lôi Thần Gãy Cánh",      "prereq": [8],          "unlocks": [12, 13],     "pos": Vector2(238, 81),  "scene_path": GAMEPLAY_SCENE},
	{"id": 11, "name": "Vườn Gai Độc",         "boss_name": "Nữ Hoàng Gai Xanh",      "prereq": [9],          "unlocks": [13],         "pos": Vector2(68, 72),   "scene_path": GAMEPLAY_SCENE},
	{"id": 12, "name": "Cõi Gương",            "boss_name": "Phản Ảnh Hư Không",      "prereq": [10],         "unlocks": [13],         "pos": Vector2(300, 72),  "scene_path": GAMEPLAY_SCENE, "dream_event": true},
	{"id": 13, "name": "Thánh Đường Gãy Cánh", "boss_name": "Tổng Lãnh Sự Sa Ngã",    "prereq": [9, 10, 11, 12], "unlocks": [14, 15],  "pos": Vector2(184, 66),  "scene_path": GAMEPLAY_SCENE},
	{"id": 14, "name": "Huyết Điện",           "boss_name": "Chúa Tể Huyết Ấn",       "prereq": [13],         "unlocks": [16],         "pos": Vector2(124, 57),  "scene_path": GAMEPLAY_SCENE},
	{"id": 15, "name": "Pháo Đài Bóng Tối",    "boss_name": "Hắc Kỵ Sĩ Hormaruin",    "prereq": [13],         "unlocks": [16],         "pos": Vector2(244, 57),  "scene_path": GAMEPLAY_SCENE},
	{"id": 16, "name": "Bến Mơ",               "boss_name": "Người Chèo Đò Mộng",     "prereq": [14, 15],     "unlocks": [17, 18, 19], "pos": Vector2(184, 42),  "scene_path": GAMEPLAY_SCENE, "dream_event": true},
	{"id": 17, "name": "Thư Viện Thời Gian",   "boss_name": "Học Giả Vô Danh",        "prereq": [16],         "unlocks": [20],         "pos": Vector2(108, 34),  "scene_path": GAMEPLAY_SCENE},
	{"id": 18, "name": "Đền Xà Cổ",            "boss_name": "Mãng Xà Cổ Đại",         "prereq": [16],         "unlocks": [20],         "pos": Vector2(226, 36),  "scene_path": GAMEPLAY_SCENE},
	{"id": 19, "name": "Nhật Thực Đen",        "boss_name": "Thực Thể Nhật Thực",     "prereq": [16],         "unlocks": [20],         "pos": Vector2(278, 34),  "scene_path": GAMEPLAY_SCENE},
	{"id": 20, "name": "Đỉnh Cổ Thụ — Boss Cuối", "boss_name": "Kuisar — Hư Không Tối Thượng", "prereq": [17, 18, 19], "unlocks": [], "pos": Vector2(184, 17), "scene_path": VOID_BOSS_SCENE, "boss": true},
]


func get_chapter_def(chapter_id: int) -> Dictionary:
	for d in CHAPTER_DEFS:
		if int(d.get("id", -1)) == chapter_id:
			return d
	return {}


func is_chapter_unlocked(chapter_id: int) -> bool:
	return unlocked_chapters.has(chapter_id)


func is_chapter_cleared(chapter_id: int) -> bool:
	return cleared_chapters.has(chapter_id)


func ensure_chapter_defaults() -> void:
	if unlocked_chapters.is_empty():
		unlocked_chapters.append(3)
	if not unlocked_chapters.has(3):
		unlocked_chapters.append(3)


func unlock_chapter(chapter_id: int) -> bool:
	if chapter_id < 3 or chapter_id > 20:
		return false
	ensure_chapter_defaults()
	if unlocked_chapters.has(chapter_id):
		return false
	unlocked_chapters.append(chapter_id)
	unlocked_chapters.sort()
	return true


func complete_chapter(chapter_id: int) -> void:
	ensure_chapter_defaults()
	if chapter_id < 3 or chapter_id > 20:
		return
	if not cleared_chapters.has(chapter_id):
		cleared_chapters.append(chapter_id)
		cleared_chapters.sort()
	var def := get_chapter_def(chapter_id)
	var to_unlock: Array = def.get("unlocks", [])
	for uid in to_unlock:
		unlock_chapter(int(uid))
	# Đồng bộ tiến độ stage cũ để không phá hệ thống hiện có
	stages_cleared = maxi(stages_cleared, chapter_id)
	current_stage_idx = maxi(current_stage_idx, chapter_id)
	trim_pool()
	save_game()


func record_last_location(scene_path: String, player_x: float = -1.0) -> void:
	if scene_path == "":
		return
	last_scene_path = scene_path
	last_player_x = player_x
	save_game()


func focus_camera(cam: Camera2D, target_pos: Vector2, zoom_level: float, duration: float = 0.45, owner_node: Node = null) -> Tween:
	if cam == null or not is_instance_valid(cam):
		return null
	var z: float = clampf(zoom_level, 0.5, 3.0)
	var vp: Viewport = cam.get_viewport()
	if vp == null:
		return null
	var vp_size: Vector2 = vp.get_visible_rect().size
	var min_x_lim: float = float(cam.limit_left)
	var max_x_lim: float = float(cam.limit_right)
	var min_y_lim: float = float(cam.limit_top)
	var max_y_lim: float = float(cam.limit_bottom)
	var world_w: float = max_x_lim - min_x_lim
	var world_h: float = max_y_lim - min_y_lim
	# Bảo đảm zoom đủ lớn để không hở viền đen trên màn hình điện thoại rộng
	var safe_min_zoom: float = maxf(vp_size.x / maxf(1.0, world_w), vp_size.y / maxf(1.0, world_h))
	if safe_min_zoom > z:
		z = safe_min_zoom
	var half_w: float = (vp_size.x * 0.5) / maxf(0.1, z)
	var half_h: float = (vp_size.y * 0.5) / maxf(0.1, z)
	var cx: float = clampf(target_pos.x, min_x_lim + half_w, max_x_lim - half_w) if half_w * 2.0 <= world_w else (min_x_lim + max_x_lim) * 0.5
	var cy: float = clampf(target_pos.y, min_y_lim + half_h, max_y_lim - half_h) if half_h * 2.0 <= world_h else (min_y_lim + max_y_lim) * 0.5
	var final_pos := Vector2(cx, cy)
	var cam_parent := cam.get_parent() as Node2D
	if cam_parent != null and cam_parent.name == "Player":
		final_pos = Vector2(cx, cy) - cam_parent.global_position
	var host: Node = owner_node if (owner_node != null and is_instance_valid(owner_node)) else cam
	var tw: Tween = host.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(cam, "zoom", Vector2(z, z), maxf(0.05, duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cam, "position", final_pos, maxf(0.05, duration)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw


func reset_camera(cam: Camera2D, duration: float = 0.45, base_zoom: Vector2 = Vector2.ONE, base_pos: Vector2 = Vector2(240.0, 135.0), owner_node: Node = null) -> Tween:
	if cam == null or not is_instance_valid(cam):
		return null
	var cam_parent := cam.get_parent() as Node2D
	if cam_parent != null and cam_parent.name == "Player":
		return focus_camera(cam, cam_parent.global_position + base_pos, base_zoom.x, duration, owner_node)
	return focus_camera(cam, base_pos, base_zoom.x, duration, owner_node)


func register_transition(callback: Callable) -> void:
	# Tương thích ngược; SceneTransition autoload mới là luồng chính.
	_transition_callback = callback


func restore_stage_potions_for_retry() -> void:
	_retrying_stage = true
	stage_start_potions = maxi(stage_start_potions, MIN_START_POTIONS)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("count_item"):
		var cur: int = int(inv.call("count_item", "small_hp_potion"))
		var target: int = stage_start_potions
		if cur < target and inv.has_method("add_item"):
			inv.call("add_item", "small_hp_potion", target - cur)
		elif cur > target and inv.has_method("remove_item"):
			inv.call("remove_item", "small_hp_potion", cur - target)
		cur = int(inv.call("count_item", "small_hp_potion"))
		set_potions_snapshot(cur)
	else:
		set_potions_snapshot(stage_start_potions)
	player_hp = 120 + get_bonus_max_hp()
	carry_hp = -1
	carry_energy = -1.0
	potions_changed.emit(potions, _max_potions())
	stats_changed.emit(player_hp, player_hp, 100.0, 100.0, potions, _max_potions())


func restart_game() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	restore_stage_potions_for_retry()
	_reset_run_state(-6.0, false)
	reset_level_progress()
	var target := GAMEPLAY_SCENE
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		var cur := str(tree.current_scene.scene_file_path)
		if cur != "" and cur != MAIN_MENU_SCENE and cur != SHOP_SCENE and ResourceLoader.exists(cur):
			target = cur
	elif last_scene_path != "" and ResourceLoader.exists(last_scene_path):
		target = last_scene_path
	if not ResourceLoader.exists(target):
		target = SHOP_SCENE
	var label := ""
	if target == GAMEPLAY_SCENE:
		label = "Chương I — Hầm Ngục Hormaruin"
	elif target == CHAPTER3_SCENE:
		label = "Rừng Bào Tử Tối"
	elif target == VOID_BOSS_SCENE:
		label = "Hang Hư Vô"
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", target, label)
	elif _transition_callback.is_valid():
		_transition_callback.call(func() -> void:
			var err := get_tree().change_scene_to_file(target)
			if err != OK and ResourceLoader.exists(SHOP_SCENE):
				get_tree().change_scene_to_file(SHOP_SCENE)
		)
	else:
		var err2 := get_tree().change_scene_to_file(target)
		if err2 != OK and ResourceLoader.exists(SHOP_SCENE):
			get_tree().change_scene_to_file(SHOP_SCENE)


func go_to_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	cutscene_active = false
	_reset_run_state(0.0, false)
	var target := MAIN_MENU_SCENE
	if not ResourceLoader.exists(target):
		return
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("change_scene"):
		st.call("change_scene", target, "")
	elif _transition_callback.is_valid():
		_transition_callback.call(func() -> void:
			var err := get_tree().change_scene_to_file(target)
			if err != OK:
				push_warning("[GameState] Cannot open main menu: " + str(err))
		)
	else:
		var err2 := get_tree().change_scene_to_file(target)
		if err2 != OK:
			push_warning("[GameState] Cannot open main menu: " + str(err2))


func _reset_run_state(return_music_db: float = -6.0, reset_moli: bool = false) -> void:
	if reset_moli:
		moli = 0
		moli_changed.emit(moli)
		reset_level_progress()
	carry_hp = -1
	carry_energy = -1.0
	carry_potions = -1
	current_boss_title = "ẢNH THÂN KUISAR"
	current_boss_title_p2 = "ẢNH THÂN KUISAR — HỎA DIỄM"
	current_defeat_message = "Kuisar vẫn còn đứng vững... thử lại nhé!"
	clear_scorch_pool()
	clear_fx_pools()
	cutscene_active = false
	enemy_grace_active = false
	_enemy_grace_until_usec = 0
	Engine.time_scale = 1.0
	_time_effect_active = false
	_time_effect_remaining_usec = 0
	get_tree().paused = false
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
		if mm.has_method("stop_boss_boost"):
			mm.call("stop_boss_boost", 0.8, return_music_db)
	# CHƠI LẠI / chuyển cảnh là mốc an toàn: mở khoá save và flush phần đang chờ.
	save_locked = false
	if _save_pending:
		_save_pending = false
		save_game()


func begin_enemy_grace(duration: float = 0.55) -> void:
	enemy_grace_active = true
	_enemy_grace_until_usec = Time.get_ticks_usec() + int(duration * 1000000.0)


func has_save_data() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_save() -> void:
	intro_seen = false
	tutorial_done = false
	stages_cleared = 0
	current_stage_idx = 1
	current_scene_is_shop = false
	last_scene_path = ""
	last_player_x = -1.0
	cleared_chapters.clear()
	unlocked_chapters.clear()
	unlocked_chapters.append(3)
	unlocked_dream_skills.clear()
	dream_milestones_seen.clear()
	skill_levels.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		intro_seen = bool(cfg.get_value("story", "intro_v2_seen", false))
		tutorial_done = bool(cfg.get_value("story", "tutorial_done", cfg.get_value("tutorial", "tutorial_done", false)))
		moli = maxi(0, int(cfg.get_value("economy", "moli", 0)))
		stages_cleared = maxi(0, int(cfg.get_value("progress", "stages_cleared", 0)))
		current_stage_idx = maxi(1, int(cfg.get_value("progress", "current_stage_idx", 1)))
		current_scene_is_shop = bool(cfg.get_value("progress", "current_scene_is_shop", false))
		last_scene_path = str(cfg.get_value("progress", "last_scene_path", ""))
		last_player_x = float(cfg.get_value("progress", "last_player_x", -1.0))
		var raw_cleared = cfg.get_value("progress", "cleared_chapters", [])
		if raw_cleared is Array:
			for cv in raw_cleared:
				var ci: int = int(cv)
				if ci >= 3 and ci <= 20 and not cleared_chapters.has(ci):
					cleared_chapters.append(ci)
			cleared_chapters.sort()
		var raw_unlocked = cfg.get_value("progress", "unlocked_chapters", [3])
		if raw_unlocked is Array:
			for uv in raw_unlocked:
				var ui: int = int(uv)
				if ui >= 3 and ui <= 20 and not unlocked_chapters.has(ui):
					unlocked_chapters.append(ui)
		ensure_chapter_defaults()
		unlocked_chapters.sort()
		var raw_lv = cfg.get_value("skills", "skill_levels", {})
		if raw_lv is Dictionary:
			for k in raw_lv.keys():
				var ks: String = str(k)
				if not get_skill_upgrade_def(ks).is_empty():
					skill_levels[ks] = clampi(int(raw_lv[k]), 0, 5)
		var raw_skills = cfg.get_value("dream", "unlocked_dream_skills", [])
		if raw_skills is Array:
			for sid in raw_skills:
				var s_str: String = str(sid)
				if not get_dream_skill_def(s_str).is_empty() and not unlocked_dream_skills.has(s_str):
					unlocked_dream_skills.append(s_str)
		var raw_ms = cfg.get_value("dream", "dream_milestones_seen", [])
		if raw_ms is Array:
			for mv in raw_ms:
				var mi: int = int(mv)
				if mi > 0 and not dream_milestones_seen.has(mi):
					dream_milestones_seen.append(mi)


func save_game() -> void:
	# Single Writer: SaveSystem.write_if_safe() tự xử lý lock + atomic .tmp->rename.
	# Chỉ được gọi khi an toàn (không combat, ở Hub/chuyển cảnh/fade).
	if is_inside_tree():
		get_node("/root/SaveSystem").call("write_if_safe")
	else:
		# Fallback trực tiếp khi chưa có node (startup)
		var cfg := ConfigFile.new()
		if FileAccess.file_exists(SAVE_PATH):
			cfg.load(SAVE_PATH)
		cfg.set_value("save", "version", 1)
		cfg.set_value("save", "last_scene_path", last_scene_path)
		cfg.set_value("save", "last_player_x", last_player_x)
		cfg.set_value("save", "last_player_y", -1.0)
		cfg.set_value("save", "max_hp", (120 + get_bonus_max_hp()))
		cfg.set_value("save", "current_hp", player_hp)
		cfg.set_value("save", "potions", potions)
		cfg.set_value("save", "coins", moli)
		cfg.set_value("save", "unlocked_chapters", unlocked_chapters)
		cfg.set_value("save", "stages_cleared", stages_cleared)
		cfg.set_value("save", "current_stage_idx", current_stage_idx)
		cfg.set_value("save", "current_scene_is_shop", current_scene_is_shop)
		var tmp_path: String = SAVE_PATH + ".tmp"
		var err := cfg.save(tmp_path)
		if err != OK:
			push_warning("[GameState] Không ghi được save tạm: " + str(err))
			return
		var dir := DirAccess.open(SAVE_PATH.get_base_dir())
		if dir == null:
			push_warning("[GameState] Không mở được thư mục save")
			return
		if dir.rename(tmp_path.get_file(), SAVE_PATH.get_file()) != OK:
			push_warning("[GameState] Rename save thất bại")
		_save_pending = false

func reset_intro_flag() -> void:
	intro_seen = false
	tutorial_done = false
	stages_cleared = 0
	current_stage_idx = 1
	current_scene_is_shop = false
	last_scene_path = ""
	last_player_x = -1.0
	cleared_chapters.clear()
	unlocked_chapters.clear()
	unlocked_chapters.append(3)
	unlocked_dream_skills.clear()
	dream_milestones_seen.clear()
	skill_levels.clear()
	debug_force_dream_next_sleep = false
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	# Xóa sạch mọi khóa intro/tutorial (kể cả key cũ intro_seen)
	if cfg.has_section_key("story", "intro_v2_seen"):
		cfg.erase_section_key("story", "intro_v2_seen")
	if cfg.has_section_key("story", "intro_seen"):
		cfg.erase_section_key("story", "intro_seen")
	if cfg.has_section_key("story", "tutorial_done"):
		cfg.erase_section_key("story", "tutorial_done")
	if cfg.has_section_key("tutorial", "tutorial_done"):
		cfg.erase_section_key("tutorial", "tutorial_done")
	# Ghi lại trạng thái đã reset để lần sau vào menu thấy đúng
	moli = 0
	cfg.set_value("story", "intro_v2_seen", intro_seen)
	cfg.set_value("story", "tutorial_done", tutorial_done)
	cfg.set_value("economy", "moli", 0)
	cfg.set_value("progress", "stages_cleared", 0)
	cfg.set_value("progress", "current_stage_idx", 1)
	cfg.set_value("progress", "current_scene_is_shop", false)
	cfg.set_value("progress", "last_scene_path", "")
	cfg.set_value("progress", "last_player_x", -1.0)
	cfg.set_value("progress", "cleared_chapters", cleared_chapters)
	cfg.set_value("progress", "unlocked_chapters", unlocked_chapters)
	cfg.set_value("dream", "unlocked_dream_skills", unlocked_dream_skills)
	cfg.set_value("dream", "dream_milestones_seen", dream_milestones_seen)
	cfg.set_value("skills", "skill_levels", skill_levels)
	cfg.save(SAVE_PATH)

	# Chơi mới từ đầu: xóa sạch balo & Quán Thuốc
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("reset_inventory"):
		inv.call("reset_inventory")
	var shop := get_node_or_null("/root/ShopManager")
	if shop != null and shop.has_method("reset_shop"):
		shop.call("reset_shop")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		sound_enabled = bool(cfg.get_value("audio", "sound_enabled", sound_enabled))
		camera_shake_enabled = bool(cfg.get_value("gameplay", "camera_shake_enabled", camera_shake_enabled))
	if FileAccess.file_exists(SAVE_PATH):
		var scfg := ConfigFile.new()
		if scfg.load(SAVE_PATH) == OK:
			if scfg.has_section_key("audio", "sound_enabled"):
				sound_enabled = bool(scfg.get_value("audio", "sound_enabled", sound_enabled))
			if scfg.has_section_key("gameplay", "camera_shake_enabled"):
				camera_shake_enabled = bool(scfg.get_value("gameplay", "camera_shake_enabled", camera_shake_enabled))
	apply_audio_setting()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sound_enabled", sound_enabled)
	cfg.set_value("gameplay", "camera_shake_enabled", camera_shake_enabled)
	cfg.save(SETTINGS_PATH)
	# Đồng bộ sang user://save.cfg
	var scfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		scfg.load(SAVE_PATH)
	scfg.set_value("audio", "sound_enabled", sound_enabled)
	scfg.set_value("gameplay", "camera_shake_enabled", camera_shake_enabled)
	scfg.save(SAVE_PATH)
	apply_audio_setting()


func apply_audio_setting() -> void:
	if AudioServer.get_bus_count() > 0:
		AudioServer.set_bus_mute(0, not sound_enabled)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_sound_enabled"):
		mm.call("set_sound_enabled", sound_enabled)


func register_shake(callback: Callable) -> void:
	_shake_callback = callback


func shake_camera(intensity: float = 2.4, duration: float = 0.12) -> void:
	if not camera_shake_enabled:
		return
	if _shake_callback.is_valid():
		_shake_callback.call(intensity, duration)


func hitstop(duration: float = 0.03) -> void:
	# Hitstop an toàn: không bao giờ time_scale = 0.0, cooldown >= 0.25s giữa 2 lần,
	# và luôn khôi phục bằng timer ignore_time_scale (không dựa vào frame bị pause).
	var now_u: int = Time.get_ticks_usec()
	if now_u < _hitstop_cooldown_until_usec:
		return
	_hitstop_cooldown_until_usec = now_u + 250000
	var d: float = clampf(duration, 0.01, 0.03)
	_hitstop_gen += 1
	var gen: int = _hitstop_gen
	_time_effect_active = true
	_time_effect_remaining_usec = int(d * 1000000.0)
	Engine.time_scale = 0.2
	if not is_inside_tree():
		Engine.time_scale = 1.0
		_time_effect_active = false
		_time_effect_remaining_usec = 0
		return
	await get_tree().create_timer(d, true, false, true).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if gen != _hitstop_gen:
		return
	# Chỉ khôi phục khi không còn slow-mo mạnh hơn đang chạy
	if Engine.time_scale <= 0.2001:
		Engine.time_scale = 1.0
		_time_effect_active = false
		_time_effect_remaining_usec = 0


func hard_reset_time() -> void:
	# Dùng ở nút CHƠI LẠI / _ready / _exit_tree để gỡ mọi trạng thái đứng hình
	_time_effect_active = false
	_time_effect_remaining_usec = 0
	_hitstop_cooldown_until_usec = 0
	_hitstop_gen += 1
	Engine.time_scale = 1.0
	var tree := get_tree()
	if tree != null:
		tree.paused = false


func reset_time_scale() -> void:
	_time_effect_active = false
	_time_effect_remaining_usec = 0
	_hitstop_cooldown_until_usec = 0
	_hitstop_gen += 1
	Engine.time_scale = 1.0


func start_slowmo(scale_val: float, duration: float) -> void:
	# Wall-clock microsecond timer guarantees Engine.time_scale ALWAYS recovers to 1.0!
	var target_usec: int = int(clampf(duration, 0.01, 1.2) * 1000000.0)
	var s: float = clampf(scale_val, 0.15, 1.0)
	if _time_effect_active:
		_time_effect_remaining_usec = maxi(_time_effect_remaining_usec, target_usec)
		Engine.time_scale = minf(Engine.time_scale, s)
	else:
		_time_effect_active = true
		_time_effect_remaining_usec = target_usec
		Engine.time_scale = s


func clear_fx_pools() -> void:
	for t in _text_pool:
		if t != null and is_instance_valid(t):
			t.queue_free()
	_text_pool.clear()
	for s in _sparks_pool:
		if s != null and is_instance_valid(s):
			s.queue_free()
	_sparks_pool.clear()


func _acquire_floating_text(parent: Node) -> Node2D:
	for i in range(_text_pool.size() - 1, -1, -1):
		var c: Node2D = _text_pool[i]
		if c == null or not is_instance_valid(c) or not c.is_inside_tree():
			_text_pool.remove_at(i)
			continue
		if bool(c.call("is_active")):
			continue
		return c
	var fx: Node2D = null
	if _text_pool.size() >= MAX_TEXT_POOL:
		fx = _text_pool.pop_front()
		if fx == null or not is_instance_valid(fx):
			return null
		if fx.get_parent() != parent:
			var old_p := fx.get_parent()
			if old_p != null:
				old_p.remove_child(fx)
			parent.add_child(fx)
		_text_pool.append(fx)
		return fx
	fx = FLOATING_TEXT_SCENE.instantiate() as Node2D
	if fx == null:
		return null
	parent.add_child(fx)
	if fx.has_method("set_pooled"):
		fx.call("set_pooled", true)
	_text_pool.append(fx)
	return fx


func spawn_floating_text(parent: Node, world_pos: Vector2, text: String, color: Color = Color(1.0, 0.9, 0.45), is_crit: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx := _acquire_floating_text(parent)
	if fx == null:
		return
	if fx.get_parent() != parent:
		var old_p := fx.get_parent()
		if old_p != null:
			old_p.remove_child(fx)
		parent.add_child(fx)
	fx.global_position = world_pos
	if fx.has_method("setup"):
		fx.call("setup", text, color, is_crit)


func spawn_vfx(parent: Node, tex: Texture2D, cols: int, fw: int, fh: int, world_pos: Vector2, flip: bool = false, fps: float = 16.0, hdr_color: Color = Color(1.4, 1.6, 1.9, 1.0), follow_node: Node2D = null, offset: Vector2 = Vector2.ZERO) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var vfx := GLOW_VFX_SCENE.instantiate() as Node2D
	vfx.global_position = world_pos
	parent.add_child(vfx)
	if vfx.has_method("setup"):
		vfx.setup(tex, cols, fw, fh, flip, fps, hdr_color, follow_node, offset)


func spawn_dust(parent: Node, world_pos: Vector2, flip: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var spr := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("puff")
	sf.set_animation_speed("puff", 10.0)
	sf.set_animation_loop("puff", false)
	for i in range(2):
		var a := AtlasTexture.new()
		a.atlas = TEX_DUST
		a.region = Rect2(i * 30, 0, 30, 22)
		sf.add_frame("puff", a)
	spr.sprite_frames = sf
	spr.flip_h = flip
	spr.centered = true
	spr.offset = Vector2(0, -10)
	spr.global_position = world_pos
	spr.z_index = 22
	spr.modulate = Color(1.0, 0.96, 0.88, 0.88)
	parent.add_child(spr)
	spr.play("puff")
	spr.animation_finished.connect(spr.queue_free)


func clear_scorch_pool() -> void:
	for s in _scorch_pool:
		if s != null and is_instance_valid(s):
			s.queue_free()
	_scorch_pool.clear()


func spawn_scorch_decal(parent: Node, world_pos: Vector2, scale_vec: Vector2 = Vector2(1.4, 0.55), tint: Color = Color(0.08, 0.04, 0.05, 0.72), fade_delay: float = 12.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	# Clean freed entries first
	for i in range(_scorch_pool.size() - 1, -1, -1):
		if _scorch_pool[i] == null or not is_instance_valid(_scorch_pool[i]):
			_scorch_pool.remove_at(i)
	# Cap pool strictly at 12 decals (evict oldest)
	while _scorch_pool.size() >= MAX_SCORCH_DECALS:
		var oldest := _scorch_pool.pop_front() as Node2D
		if oldest != null and is_instance_valid(oldest):
			oldest.queue_free()
	var decal := Sprite2D.new()
	decal.texture = TEX_SHADOW_BLOB
	decal.global_position = world_pos
	decal.scale = scale_vec
	decal.modulate = tint
	decal.z_index = 2
	parent.add_child(decal)
	_scorch_pool.append(decal)
	if fade_delay > 0.0:
		var tw := decal.create_tween()
		tw.tween_interval(fade_delay)
		tw.tween_property(decal, "modulate:a", 0.0, 1.5)
		tw.tween_callback(func() -> void:
			_scorch_pool.erase(decal)
			if is_instance_valid(decal):
				decal.queue_free()
		)


func spawn_muzzle_flash(parent: Node, world_pos: Vector2, color: Color = Color(1.0, 0.88, 0.52, 0.95), scale_val: float = 0.75) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fl := Sprite2D.new()
	fl.texture = TEX_GLOW
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fl.material = add_m
	fl.global_position = world_pos
	fl.scale = Vector2(scale_val, scale_val)
	fl.modulate = color
	fl.z_index = 27
	parent.add_child(fl)
	var tw := fl.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(fl, "scale", Vector2(scale_val * 1.45, scale_val * 1.45), 0.05)
	tw.tween_property(fl, "modulate:a", 0.0, 0.05)
	tw.chain().tween_callback(fl.queue_free)


func _acquire_sparks(parent: Node) -> CPUParticles2D:
	var now_ms: int = Time.get_ticks_msec()
	for i in range(_sparks_pool.size() - 1, -1, -1):
		var c: CPUParticles2D = _sparks_pool[i]
		if c == null or not is_instance_valid(c) or not c.is_inside_tree():
			_sparks_pool.remove_at(i)
			continue
		if not c.emitting or now_ms >= int(c.get_meta("free_at_ms", 0)):
			return c
	var p: CPUParticles2D = null
	if _sparks_pool.size() >= MAX_SPARKS_POOL:
		p = _sparks_pool.pop_front()
		if p == null or not is_instance_valid(p):
			return null
		if p.get_parent() != parent:
			var old_p := p.get_parent()
			if old_p != null:
				old_p.remove_child(p)
			parent.add_child(p)
		_sparks_pool.append(p)
		return p
	p = CPUParticles2D.new()
	p.texture = TEX_FF
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.28
	p.z_index = 27
	p.emitting = false
	parent.add_child(p)
	_sparks_pool.append(p)
	return p


func spawn_projectile_sparks(parent: Node, world_pos: Vector2, normal_dir: Vector2 = Vector2.UP, color: Color = Color(1.0, 0.75, 0.30, 0.98), count: int = 8) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := _acquire_sparks(parent)
	if p == null:
		return
	if p.get_parent() != parent:
		var old_p := p.get_parent()
		if old_p != null:
			old_p.remove_child(p)
		parent.add_child(p)
	p.global_position = world_pos
	p.texture = TEX_FF
	p.amount = count
	p.lifetime = 0.28
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = normal_dir.normalized() if normal_dir.length_squared() > 0.001 else Vector2.UP
	p.spread = 65.0
	p.gravity = Vector2(0.0, 210.0)
	p.initial_velocity_min = 42.0
	p.initial_velocity_max = 115.0
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.25
	p.color = color
	p.z_index = 27
	p.set_meta("free_at_ms", Time.get_ticks_msec() + 450)
	p.restart()
	p.emitting = true


func spawn_cinematic_explosion(parent: Node, world_pos: Vector2, floor_y: float, radius_scale: float = 1.0, flash_color: Color = Color(1.0, 0.78, 0.62, 0.24), shake_intensity: float = 4.6) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	# 1) Screen flash trắng/đỏ nhạt ngắn 0.08s (alpha thấp vừa mắt)
	screen_flash_triggered.emit(flash_color, 0.08)

	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# 2) Vòng sóng xung kích (Shockwave) lan rộng từ tâm (Sprite2D ADD + Line2D sắc nét)
	var shock := Sprite2D.new()
	shock.texture = TEX_SHOCK
	shock.material = add_m
	shock.global_position = world_pos
	shock.scale = Vector2(0.32 * radius_scale, 0.24 * radius_scale)
	shock.modulate = Color(1.6, 0.72, 0.45, 0.92)
	shock.z_index = 24
	parent.add_child(shock)
	var tw_sh := shock.create_tween().set_parallel(true)
	tw_sh.tween_property(shock, "scale", Vector2(1.45 * radius_scale, 0.92 * radius_scale), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_sh.tween_property(shock, "modulate:a", 0.0, 0.30)
	tw_sh.chain().tween_callback(shock.queue_free)

	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = Color(1.0, 0.82, 0.56, 0.88)
	ring.material = add_m
	ring.global_position = world_pos
	ring.z_index = 25
	var pts := PackedVector2Array()
	var segs: int = 20
	for i in range(segs + 1):
		var ang: float = (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(ang) * 10.0, sin(ang) * 5.0))
	ring.points = pts
	parent.add_child(ring)
	var tw_r := ring.create_tween().set_parallel(true)
	tw_r.tween_property(ring, "scale", Vector2(3.8 * radius_scale, 2.6 * radius_scale), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_r.tween_property(ring, "modulate:a", 0.0, 0.28)
	tw_r.chain().tween_callback(ring.queue_free)

	# 3) 10-14 mảnh đá vụn nảy trên sàn (CPUParticles2D)
	var debris := CPUParticles2D.new()
	debris.global_position = Vector2(world_pos.x, floor_y - 2.0)
	debris.texture = TEX_FF
	debris.amount = 12
	debris.lifetime = 0.65
	debris.one_shot = true
	debris.explosiveness = 1.0
	debris.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	debris.emission_rect_extents = Vector2(14.0 * radius_scale, 2.0)
	debris.direction = Vector2(0.0, -1.0)
	debris.spread = 68.0
	debris.gravity = Vector2(0.0, 340.0)
	debris.initial_velocity_min = 68.0 * radius_scale
	debris.initial_velocity_max = 152.0 * radius_scale
	debris.scale_amount_min = 1.1
	debris.scale_amount_max = 2.0
	debris.color = Color(0.72, 0.56, 0.48, 0.98)
	debris.z_index = 26
	parent.add_child(debris)
	debris.emitting = true
	var tw_d := debris.create_tween()
	tw_d.tween_interval(0.85)
	tw_d.tween_callback(debris.queue_free)

	# 4) Khói bụi cuộn tan chậm tạo dư âm
	var smoke := CPUParticles2D.new()
	smoke.global_position = Vector2(world_pos.x, floor_y - 6.0)
	smoke.texture = TEX_DUST
	smoke.amount = 10
	smoke.lifetime = 0.95
	smoke.one_shot = true
	smoke.explosiveness = 0.72
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(18.0 * radius_scale, 5.0)
	smoke.direction = Vector2(0.0, -1.0)
	smoke.spread = 52.0
	smoke.gravity = Vector2(0.0, -26.0)
	smoke.initial_velocity_min = 18.0
	smoke.initial_velocity_max = 46.0
	smoke.scale_amount_min = 0.9
	smoke.scale_amount_max = 1.65
	smoke.color = Color(0.32, 0.24, 0.26, 0.62)
	smoke.z_index = 23
	parent.add_child(smoke)
	smoke.emitting = true
	var tw_sm := smoke.create_tween()
	tw_sm.tween_interval(1.2)
	tw_sm.tween_callback(smoke.queue_free)

	# 5) Camera shake mạnh giảm chấn 0.35s
	shake_camera(shake_intensity, 0.35)

	# 6) Lưu vết cháy sém (Scorch decal) trên sàn đá, giới hạn pool tối đa 12 vết
	spawn_scorch_decal(parent, Vector2(world_pos.x, floor_y - 1.0), Vector2(1.8 * radius_scale, 0.72 * radius_scale), Color(0.09, 0.04, 0.05, 0.76), 14.0)


func spawn_floor_range_ring(parent: Node, world_pos: Vector2, radius_x: float = 38.0, radius_y: float = 9.0, color: Color = Color(0.48, 0.94, 1.0, 0.85), duration: float = 0.45) -> Line2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var ring := Line2D.new()
	ring.width = 1.5
	ring.default_color = color
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = add_m
	ring.global_position = world_pos
	ring.z_index = 18
	var pts := PackedVector2Array()
	var segs: int = 24
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a) * radius_x, sin(a) * radius_y))
	ring.points = pts
	ring.scale = Vector2(0.7, 0.7)
	parent.add_child(ring)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(1.04, 1.04), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(ring, "modulate:a", 0.0, maxf(0.12, duration - 0.14))
	tw.chain().tween_callback(ring.queue_free)
	return ring
