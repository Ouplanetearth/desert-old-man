extends "res://scripts/world/hub_controller.gd"

const HOUSE_DIR: String = "res://assets/pixel16/hub/house/"
const ITEMS_DIR: String = "res://assets/pixel16/hub/items/"

var _harvested_barrel: bool = false


func _init() -> void:
	scene_title = "Hầm Chứa Quán Thuốc"
	bg_night_path = "res://assets/dark_sheets/bg_shop_cellar_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_shop_cellar_21x9.png"
	floor_y = 224.0
	is_exterior = false
	default_spawn_x = 94.0


func _setup_scene_content() -> void:
	add_prop(HOUSE_DIR + "barrel.png", 174.0, 0.0, 3)
	add_prop(HOUSE_DIR + "crate_sack.png", 342.0, 0.0, 3)
	add_prop(HOUSE_DIR + "ancient_stone.png", 516.0, 0.0, 2)
	add_anim_prop(HOUSE_DIR, ["lantern_0", "lantern_1", "lantern_2", "lantern_3"], 264.0, 3.6, true, 0.0, 4, false, 118.0)

	add_zone("ladder", 72.0, 28.0, "Lên Quán Thuốc", "e_key", func() -> void:
		transition_to(GameState.SHOP_SCENE, 382.0, "Quán Thuốc — Hormaruin", false)
	, -58.0)

	add_zone("stash", 296.0, 34.0, "Kệ Thảo Dược Dự Trữ", "hand", _check_stash, -50.0)
	add_zone("lore", 516.0, 26.0, "Bia Đá Cổ Trong Hầm", "question", func() -> void:
		show_toast("Khắc dòng chữ mờ: '4 ải qua đi, giấc mơ hé mở...'", 3.0)
	, -58.0)


func _check_stash() -> void:
	if _harvested_barrel:
		show_toast("Kệ dự trữ đã kiểm tra hôm nay.", 2.2)
		return
	_harvested_barrel = true
	play_player_action("crouch", 0.55)
	_play_sfx("loot_pickup")
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.call("add_item", "desert_root", 1)
	show_toast("Tìm thấy Rễ Cổ Sa Mạc x1!", 2.4)
