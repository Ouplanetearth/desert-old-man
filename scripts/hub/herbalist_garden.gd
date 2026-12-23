extends "res://scripts/world/hub_controller.gd"

var _harvested: Dictionary = {}


func _init() -> void:
	scene_title = "Vườn Thảo Dược"
	bg_night_path = "res://assets/dark_sheets/bg_herbalist_garden_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_herbalist_garden_21x9.png"
	floor_y = 226.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 560.0
	right_edge_scene = "res://scenes/hub/VillageStreet.tscn"
	right_edge_label = "Phố Làng Hormaruin"
	right_edge_spawn_x = 46.0


func _setup_scene_content() -> void:
	add_zone("herb_sun", 148.0, 32.0, "Hái Hoa Nắng", "hand", func() -> void:
		_harvest("sun_flower", "Hoa Nắng Sa Mạc")
	, -48.0)
	add_zone("herb_frost", 296.0, 32.0, "Hái Thảo Mộc Băng", "drop", func() -> void:
		_harvest("frost_herb", "Thảo Mộc Băng Giá")
	, -48.0)
	add_zone("herb_root", 442.0, 32.0, "Đào Rễ Sa Mạc", "e_key", func() -> void:
		_harvest("desert_root", "Rễ Cổ Sa Mạc")
	, -48.0)
	add_zone("exit", 584.0, 26.0, "Về Phố Làng →", "e_key", func() -> void:
		transition_to(GameState.HUB_VILLAGE_SCENE, 46.0, "Phố Làng Hormaruin", false)
	, -52.0)


func _harvest(item_id: String, label: String) -> void:
	if _harvested.has(item_id):
		show_toast("Luống này đã hái rồi, quay lại sau khi ngủ!", 2.2)
		return
	_harvested[item_id] = true
	play_player_action("crouch", 0.55)
	_play_sfx("loot_pickup")
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.call("add_item", item_id, 1)
	show_toast("Đã thu hoạch %s x1!" % label, 2.2)
