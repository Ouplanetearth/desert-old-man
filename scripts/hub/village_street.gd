extends "res://scripts/world/hub_controller.gd"

const STAGE_MAP_SCRIPT: GDScript = preload("res://scripts/shop/stage_map_ui.gd")
const WEATHER_FX_SCRIPT: GDScript = preload("res://scripts/world/weather_fx.gd")
const VILLAGER_DIR: String = "res://assets/pixel16/hub/villager_8f/"
const WOMAN_DIR: String = "res://assets/pixel16/hub/villager_woman_8f/"

const SHOP_DOOR_X: float = 78.0
const MAN_X: float = 132.0
const WOMAN_X: float = 174.0
const ANCIENT_STONE_X: float = 242.0
const RIGHT_ARCH_X: float = 540.0

var _stage_map_ui: Control = null


func _init() -> void:
	scene_title = "Phố Làng Hormaruin"
	bg_day_path = "res://assets/dark_sheets/bg_village_dark_21x9.png"
	bg_dusk_path = "res://assets/dark_sheets/bg_village_dark_21x9.png"
	bg_night_path = "res://assets/dark_sheets/bg_village_dark_21x9.png"
	floor_y = 218.0
	is_exterior = true
	carry_lantern_at_night = false
	default_spawn_x = SHOP_DOOR_X
	right_edge_scene = "res://scenes/hub/VillageMarket.tscn"
	right_edge_label = ""
	right_edge_spawn_x = 74.0


func _setup_scene_content() -> void:
	# FX khí quyển nhẹ (sét xa, tro/bụi, sương mù, khói đuốc) - không GPUParticles2D/PointLight2D/Glow
	var weather := Node2D.new()
	weather.name = "WeatherFX"
	weather.set_script(WEATHER_FX_SCRIPT)
	weather.set("smoke_points", [
		Vector2(168.0, 146.0), # brazier gần tiệm
		Vector2(344.0, 126.0), # đuốc tường
		Vector2(456.0, 130.0), # đuốc tường
	])
	add_child(weather)

	# 2 dân làng đứng đối mặt trò chuyện nhẹ nhàng ngay trước quán thuốc / tường đá
	add_life_npc({
		"id": "villager_man",
		"dir": VILLAGER_DIR,
		"x": MAN_X,
		"min_x": MAN_X,
		"max_x": MAN_X,
		"speed": 0.0,
		"blink_frame": 6,
		"keep_at_night": false,
		"paired_chat": true,
		"partner_x": WOMAN_X,
		"speak_first": true,
		"chat_lines": ["...", "Hôm nay ấm.", "Nước giếng mát.", "Khỏe không?"],
		"greet_lines": ["Chào ông lão!"],
	})
	add_life_npc({
		"id": "villager_woman",
		"dir": WOMAN_DIR,
		"x": WOMAN_X,
		"min_x": WOMAN_X,
		"max_x": WOMAN_X,
		"speed": 0.0,
		"blink_frame": 5,
		"keep_at_night": false,
		"paired_chat": true,
		"partner_x": MAN_X,
		"speak_first": false,
		"chat_lines": ["...", "Thảo mộc tươi.", "Vẫn ổn lắm.", "Cẩn thận đêm."],
		"greet_lines": ["Chào ông!"],
	})

	# Dùng trực tiếp Phiến Đá Cổ xanh lam ĐÃ VẼ SẴN trong bg_village_dark_21x9.png (KHÔNG dán sprite xám cũ!)
	var map_layer := CanvasLayer.new()
	map_layer.name = "StageMapLayer"
	map_layer.layer = 20
	map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(map_layer)

	_stage_map_ui = Control.new()
	_stage_map_ui.name = "StageMapUI"
	_stage_map_ui.set_script(STAGE_MAP_SCRIPT)
	map_layer.add_child(_stage_map_ui)
	_stage_map_ui.connect("stage_selected", _on_stage_selected)
	_stage_map_ui.connect("closed", _on_stage_map_closed)

	# 3 vùng tương tác sạch
	add_zone("shop_door", SHOP_DOOR_X, 32.0, "Vào Tiệm Thuốc", "e_key", func() -> void:
		_play_sfx("door_wood")
		transition_to(GameState.SHOP_SCENE, 56.0, "", false)
	, -66.0)

	add_zone("ancient_stone", ANCIENT_STONE_X, 34.0, "Phiến Đá Cổ", "swords", _open_stage_map, -64.0)

	add_zone("market_arch", RIGHT_ARCH_X, 36.0, "Chợ", "coin", func() -> void:
		transition_to(GameState.HUB_MARKET_SCENE, 74.0, "", false)
	, -66.0)


func _open_stage_map() -> void:
	if _stage_map_ui == null:
		return
	if bool(_stage_map_ui.get("visible")):
		return
	_player_locked = true
	set_touch_controls_visible(false)
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", true)
	if _stage_map_ui.has_method("open_map"):
		_stage_map_ui.call("open_map")
	else:
		_on_stage_map_closed()
		return
	# Safety: nếu popup không mở được vì lỗi, trả điều khiển lại ngay
	if _stage_map_ui != null and not bool(_stage_map_ui.get("visible")):
		_on_stage_map_closed()


func _on_stage_map_closed() -> void:
	_player_locked = false
	set_touch_controls_visible(true)
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", false)


func _on_stage_selected(stage_num: int, label: String) -> void:
	if stage_num <= 0:
		if _stage_map_ui != null:
			_stage_map_ui.call("close_map")
		return
	# Luôn gỡ kẹt pause/cutscene trước khi chuyển cảnh
	get_tree().paused = false
	Engine.time_scale = 1.0
	GameState.cutscene_active = false
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", false)
	_play_sfx("door_wood")
	# Chương 3..20 dùng CHAPTER_DEFS (scene_path + current_chapter_id)
	var chapter_id: int = stage_num
	var def: Dictionary = GameState.get_chapter_def(chapter_id)
	if not def.is_empty():
		GameState.current_stage_idx = chapter_id
		GameState.set_meta("current_chapter_id", chapter_id)
		GameState.current_scene_is_shop = false
		var clk := get_node_or_null("/root/DayNightClock")
		if clk != null and clk.has_method("set_hub_active"):
			clk.call("set_hub_active", false)
		var target: String = str(def.get("scene_path", GameState.GAMEPLAY_SCENE))
		if target == "" or not ResourceLoader.exists(target):
			push_warning("[Village] Scene chapter thiếu: " + target + " -> SHOP fallback")
			GameState.go_to_shop("Quán Thuốc — Hormaruin", false)
			return
		GameState.last_scene_path = target
		GameState.last_player_x = -1.0
		GameState.save_game()
		GameState._reset_run_state(-6.0, false)
		var st := get_node_or_null("/root/SceneTransition")
		if st != null and st.has_method("is_transitioning") and bool(st.call("is_transitioning")) and st.has_method("force_reset_overlay"):
			st.call("force_reset_overlay")
		if st != null and st.has_method("change_scene"):
			st.call("change_scene", target, label)
		else:
			var err := get_tree().change_scene_to_file(target)
			if err != OK and ResourceLoader.exists(GameState.SHOP_SCENE):
				get_tree().paused = false
				GameState.cutscene_active = false
				get_tree().change_scene_to_file(GameState.SHOP_SCENE)
		return
	# Fallback cũ
	GameState.go_to_dungeon(label, stage_num)
