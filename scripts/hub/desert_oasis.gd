extends "res://scripts/world/hub_controller.gd"

const ITEMS_DIR: String = "res://assets/pixel16/hub/items/"
const DOCK_X: float = 218.0

var _fishing: bool = false
var _fish_timer: float = 0.0
var _bite_ready: bool = false
var _trophy_spr: Sprite2D = null


func _init() -> void:
	scene_title = "Ốc Đảo Sa Mạc"
	bg_night_path = "res://assets/dark_sheets/bg_desert_oasis_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_oasis_day_21x9.png"
	floor_y = 204.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 76.0
	left_edge_scene = "res://scenes/hub/VillageStreet.tscn"
	left_edge_label = "Phố Làng Hormaruin"
	left_edge_spawn_x = 392.0


func _setup_scene_content() -> void:
	add_prop(ITEMS_DIR + "basket.png", 124.0, 0.0, 3)
	add_prop(ITEMS_DIR + "rod.png", 150.0, 0.0, 3)
	add_zone("exit", 48.0, 28.0, "Về Phố Làng", "e_key", func() -> void:
		transition_to(GameState.HUB_VILLAGE_SCENE, 392.0, "Phố Làng Hormaruin", true)
	, -52.0)
	add_zone("fish_dock", DOCK_X, 34.0, "Thả Câu Ốc Đảo", "drop", _toggle_fishing, -50.0)

	_add_secondary_action_button(ITEMS_DIR + "rod.png", _toggle_fishing)


func _on_hub_tick(delta: float) -> void:
	# Giữ ông lão đứng rìa bờ cát không bước xuống lòng hồ
	if _player_body.position.x > 228.0:
		_player_body.position.x = 228.0

	if not _fishing:
		return
	_fish_timer -= delta
	if not _bite_ready and _fish_timer <= 0.0:
		_bite_ready = true
		_fish_timer = 2.4
		_play_sfx("ui_click", 1.5)
		show_toast("CÁ CẮN CÂU! Bấm nhanh để giật!", 2.2)
	elif _bite_ready and _fish_timer <= 0.0:
		_end_fishing("Cá tuột mất rồi... thử lại nhé!")


func _toggle_fishing() -> void:
	if absf(_player_body.position.x - DOCK_X) > 48.0:
		show_toast("Hãy ra cuối cầu gỗ để thả câu!", 2.0)
		return
	if not _fishing:
		_fishing = true
		_bite_ready = false
		_fish_timer = randf_range(1.6, 3.0)
		_player_locked = true
		_facing_left = false
		_player_spr.flip_h = false
		_player_spr.play("fish")
		show_toast("Đang thả câu... chờ phao rung!", 2.0)
		return

	if _bite_ready:
		var roll: float = randf()
		var item_id: String = "fish_silver"
		var item_name: String = "Cá Bạc Ốc Đảo"
		if roll > 0.88:
			item_id = "fish_gold"
			item_name = "Cá Chép Hoàng Kim"
		elif roll > 0.56:
			item_id = "fish_blue"
			item_name = "Cá Lam Nguyệt"
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null:
			inv.call("add_item", item_id, 1)
		_play_sfx("loot_pickup", 1.0)
		_show_trophy_pop(ITEMS_DIR + item_id + ".png")
		_end_fishing("Câu được %s x1!" % item_name)
	else:
		_end_fishing("Đã thu cần câu.")


func _show_trophy_pop(tex_path: String) -> void:
	if _trophy_spr != null and is_instance_valid(_trophy_spr):
		_trophy_spr.queue_free()
	_trophy_spr = Sprite2D.new()
	_trophy_spr.texture = _load_tex(tex_path)
	_trophy_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_trophy_spr.position = _player_body.position + Vector2(18.0, -34.0)
	_trophy_spr.z_index = 25
	_fx_root.add_child(_trophy_spr)
	var tw := _trophy_spr.create_tween().set_parallel(true)
	tw.tween_property(_trophy_spr, "position:y", _trophy_spr.position.y - 24.0, 0.85)
	tw.tween_property(_trophy_spr, "modulate:a", 0.0, 0.95)
	tw.chain().tween_callback(_trophy_spr.queue_free)


func _end_fishing(msg: String) -> void:
	_fishing = false
	_bite_ready = false
	_player_locked = false
	_player_spr.play("idle")
	show_toast(msg, 2.4)
