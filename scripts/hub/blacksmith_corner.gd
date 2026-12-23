extends "res://scripts/world/hub_controller.gd"

const WORKERS_DIR: String = "res://assets/pixel16/hub/workers/"
const ITEMS_DIR: String = "res://assets/pixel16/hub/items/"


func _init() -> void:
	scene_title = "Góc Lò Rèn Hormaruin"
	bg_night_path = "res://assets/dark_sheets/bg_blacksmith_corner_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_blacksmith_corner_21x9.png"
	floor_y = 228.0
	is_exterior = false
	default_spawn_x = 92.0
	left_edge_scene = "res://scenes/hub/VillageStreet.tscn"
	left_edge_label = "Phố Làng Hormaruin"
	left_edge_spawn_x = 268.0


func _setup_scene_content() -> void:
	# Thợ rèn đang đập búa & học việc đang quét (anim_village_workers_4x2.png)
	add_anim_prop(WORKERS_DIR, ["smith_0", "smith_1", "smith_2", "smith_3"], 204.0, 5.2, true, 0.0, 6)
	add_anim_prop(WORKERS_DIR, ["sweep_0", "sweep_1", "sweep_2", "sweep_3"], 386.0, 4.4, true, 0.0, 6, true)

	# Dụng cụ rèn treo/đặt gọn (sheet_forging_tools_3x2.png)
	add_prop(ITEMS_DIR + "forge_hammer.png", 268.0, -28.0, 4)
	add_prop(ITEMS_DIR + "forge_tongs.png", 292.0, -28.0, 4)
	add_prop(ITEMS_DIR + "forge_blade.png", 316.0, -28.0, 4)
	add_prop(ITEMS_DIR + "forge_ingot.png", 486.0, -14.0, 4)
	add_prop(ITEMS_DIR + "forge_whetstone.png", 514.0, -14.0, 4)

	add_zone("exit", 48.0, 28.0, "Về Phố Làng", "e_key", func() -> void:
		transition_to(GameState.HUB_VILLAGE_SCENE, 268.0, "Phố Làng Hormaruin", true)
	, -54.0)

	add_zone("buy_whetstone", 204.0, 38.0, "Mua Đá Mài Kiếm (28V)", "swords", _buy_whetstone, -58.0)
	add_zone("apprentice", 386.0, 32.0, "Học Việc Quét Sân", "question", func() -> void:
		show_toast("Học việc: 'Bán quặng hổ phách & nanh ở đây được giá lắm!'", 2.8)
	, -52.0)
	add_zone("sell_ore", 498.0, 36.0, "Bán Quặng / Mảnh Khiên", "coin", _sell_smith_mats, -48.0)


func _buy_whetstone() -> void:
	if not GameState.spend_moli(28):
		show_toast("Cần 28 Vàng để mua Đá Mài Kiếm!", 2.0)
		return
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.call("add_item", "whetstone", 1)
	_play_sfx("coin_sale")
	show_toast("Đã mua Đá Mài Kiếm (+25% sát thương, 20s)!", 2.4)


func _sell_smith_mats() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var gained: int = 0
	for pair in [["amber_ore", 36], ["shield_shard", 10], ["boar_horn", 32]]:
		var iid: String = str(pair[0])
		var price: int = int(pair[1])
		var cnt: int = int(inv.call("count_item", iid))
		if cnt > 0:
			inv.call("remove_item", iid, cnt)
			gained += cnt * price
	if gained > 0:
		GameState.add_moli(gained)
		_play_sfx("coin_sale")
		show_toast("Thợ rèn thu mua nguyên liệu: +%d Vàng!" % gained, 2.4)
	else:
		show_toast("Chưa có quặng hổ phách / mảnh khiên / nanh.", 2.2)
