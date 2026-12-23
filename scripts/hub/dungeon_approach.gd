extends "res://scripts/world/hub_controller.gd"

const STAGE_MAP_SCRIPT: GDScript = preload("res://scripts/shop/stage_map_ui.gd")
const RUINS_DIR: String = "res://assets/pixel16/hub/ruins/"

var _map_ui: Control = null


func _init() -> void:
	scene_title = "Lối Vào Hầm Ngục Hormaruin"
	bg_night_path = "res://assets/dark_sheets/bg_dungeon_approach_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_dungeon_approach_21x9.png"
	floor_y = 206.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 68.0
	left_edge_scene = "res://scenes/hub/DesertOutskirts.tscn"
	left_edge_label = "Ngoại Ô Sa Mạc"
	left_edge_spawn_x = 572.0


func floor_y_at(x: float) -> float:
	if x <= 424.0:
		return 206.0
	if x >= 492.0:
		return 232.0
	return lerpf(206.0, 232.0, (x - 424.0) / 68.0)


func _setup_scene_content() -> void:
	add_prop(RUINS_DIR + "banner.png", 174.0, 0.0, 2)
	add_prop(RUINS_DIR + "chain.png", 542.0, 0.0, 3, false, 168.0)

	_map_ui = Control.new()
	_map_ui.name = "StageMapUI"
	_map_ui.set_script(STAGE_MAP_SCRIPT)
	_ui_layer.add_child(_map_ui)
	_map_ui.connect("closed", func() -> void: _player_locked = false)

	add_zone("exit", 48.0, 26.0, "Về Ngoại Ô", "e_key", func() -> void:
		transition_to(GameState.HUB_OUTSKIRTS_SCENE, 572.0, "Ngoại Ô Sa Mạc", true)
	, -52.0)

	add_zone("altar_map", 312.0, 32.0, "Bản Đồ Ải Hầm Ngục", "question", func() -> void:
		_player_locked = true
		_map_ui.call("open_map")
	, -54.0)

	add_zone("gate", 564.0, 42.0, "Bước Vào Hầm Ngục!", "swords", func() -> void:
		_play_sfx("door_wood")
		GameState.go_to_dungeon("Chương I — Hầm Ngục Hormaruin", maxi(1, GameState.current_stage_idx))
	, -58.0)
