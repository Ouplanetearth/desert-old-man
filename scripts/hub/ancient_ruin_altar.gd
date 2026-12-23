extends "res://scripts/world/hub_controller.gd"

const RUINS_DIR: String = "res://assets/pixel16/hub/ruins/"
var _prayed: bool = false


func _init() -> void:
	scene_title = "Bệ Thờ Tàn Tích Cổ"
	bg_night_path = "res://assets/dark_sheets/bg_ancient_ruin_altar_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_ancient_ruin_altar_21x9.png"
	floor_y = 226.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 108.0
	left_edge_scene = "res://scenes/hub/DesertOutskirts.tscn"
	left_edge_label = "Ngoại Ô Sa Mạc"
	left_edge_spawn_x = 412.0


func _setup_scene_content() -> void:
	add_prop(RUINS_DIR + "banner.png", 174.0, 0.0, 2)
	add_zone("exit", 48.0, 26.0, "Về Ngoại Ô", "e_key", func() -> void:
		transition_to(GameState.HUB_OUTSKIRTS_SCENE, 412.0, "Ngoại Ô Sa Mạc", true)
	, -52.0)
	add_zone("altar", 316.0, 40.0, "Chạm Bệ Thờ Cổ", "heart", _pray_altar, -54.0)


func _pray_altar() -> void:
	play_player_action("nod", 0.65)
	_play_sfx("heal_potion", -1.5)
	GameState.carry_hp = 100
	GameState.carry_energy = 50.0
	_refresh_hud_stats()
	if not _prayed:
		_prayed = true
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null:
			inv.call("add_item", "fossil_jaw", 1)
		show_toast("Hồi phục tinh lực & tìm thấy Hàm Hóa Thạch x1!", 2.8)
	else:
		show_toast("Bệ thờ ấm áp giúp ông lão hồi đầy HP.", 2.4)
