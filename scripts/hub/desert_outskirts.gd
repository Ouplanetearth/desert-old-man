extends "res://scripts/world/hub_controller.gd"

const RUINS_DIR: String = "res://assets/pixel16/hub/ruins/"


func _init() -> void:
	scene_title = "Ngoại Ô Sa Mạc"
	bg_night_path = "res://assets/dark_sheets/bg_wild_forest_hunt_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_village_street_day_21x9.png"
	floor_y = 224.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 64.0
	left_edge_scene = "res://scenes/hub/VillageMarket.tscn"
	left_edge_label = "Chợ Làng Sa Mạc"
	left_edge_spawn_x = 576.0
	right_edge_scene = "res://scenes/hub/DungeonApproach.tscn"
	right_edge_label = "Lối Vào Hầm Ngục"
	right_edge_spawn_x = 58.0


func _setup_scene_content() -> void:
	add_prop(RUINS_DIR + "arch.png", 170.0, 0.0, 2)
	add_prop(RUINS_DIR + "crate_rope.png", 224.0, 0.0, 3)
	add_prop(RUINS_DIR + "rune_wall.png", 412.0, 0.0, 2)
	add_prop(RUINS_DIR + "banner.png", 522.0, 0.0, 2)

	add_zone("caravan", 224.0, 32.0, "Xe Ngựa Bỏ Hoang", "question", func() -> void:
		transition_to(GameState.HUB_CARAVAN_SCENE, 92.0, "Đoàn Xe Bỏ Hoang", false)
	, -48.0)

	add_zone("altar", 412.0, 34.0, "Bệ Thờ Tàn Tích", "exclaim", func() -> void:
		transition_to(GameState.HUB_RUIN_ALTAR_SCENE, 108.0, "Bệ Thờ Tàn Tích Cổ", false)
	, -60.0)

	add_zone("dungeon_hint", 574.0, 26.0, "Cổng Hầm Ngục →", "swords", func() -> void:
		transition_to(GameState.HUB_DUNGEON_APPROACH_SCENE, 58.0, "Lối Vào Hầm Ngục", false)
	, -52.0)
