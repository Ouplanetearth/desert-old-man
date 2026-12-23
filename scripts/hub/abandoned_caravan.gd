extends "res://scripts/world/hub_controller.gd"

const RUINS_DIR: String = "res://assets/pixel16/hub/ruins/"
var _looted: bool = false


func _init() -> void:
	scene_title = "Đoàn Xe Bỏ Hoang"
	bg_night_path = "res://assets/dark_sheets/bg_abandoned_caravan_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_abandoned_caravan_21x9.png"
	floor_y = 212.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 92.0
	left_edge_scene = "res://scenes/hub/DesertOutskirts.tscn"
	left_edge_label = "Ngoại Ô Sa Mạc"
	left_edge_spawn_x = 224.0


func _setup_scene_content() -> void:
	add_prop(RUINS_DIR + "crate_rope.png", 442.0, 0.0, 3)
	add_zone("exit", 48.0, 26.0, "Về Ngoại Ô", "e_key", func() -> void:
		transition_to(GameState.HUB_OUTSKIRTS_SCENE, 224.0, "Ngoại Ô Sa Mạc", true)
	, -52.0)
	add_zone("wagon", 318.0, 42.0, "Lục Soát Xe Ngựa", "hand", _salvage_wagon, -52.0)


func _salvage_wagon() -> void:
	if _looted:
		show_toast("Chiếc xe đã trống rỗng.", 2.0)
		return
	_looted = true
	play_player_action("crouch", 0.55)
	_play_sfx("loot_pickup")
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.call("add_item", "amber_ore", 1)
	GameState.add_moli(15)
	show_toast("Nhặt được 15 Vàng & Quặng Hổ Phách x1!", 2.6)
