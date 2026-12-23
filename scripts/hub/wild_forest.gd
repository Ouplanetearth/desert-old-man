extends "res://scripts/world/hub_controller.gd"

const BOAR_DIR: String = "res://assets/pixel16/hub/boar/"
const HOUSE_DIR: String = "res://assets/pixel16/hub/house/"
const ITEMS_DIR: String = "res://assets/pixel16/hub/items/"

var _boar: AnimatedSprite2D = null
var _boar_dir: float = -1.0
var _boar_hp: int = 3
var _boar_respawn: float = 0.0
var _hunt_cd: float = 0.0
var _critter: AnimatedSprite2D = null
var _critter_dir: float = 1.0


func _init() -> void:
	scene_title = "Rừng Hoang Săn Bắn"
	bg_night_path = "res://assets/dark_sheets/bg_wild_forest_hunt_21x9.png"
	bg_day_path = "res://assets/dark_sheets/bg_wild_forest_hunt_21x9.png"
	floor_y = 222.0
	is_exterior = true
	carry_lantern_at_night = true
	default_spawn_x = 68.0
	left_edge_scene = "res://scenes/hub/VillageStreet.tscn"
	left_edge_label = "Phố Làng Hormaruin"
	left_edge_spawn_x = 516.0


func _setup_scene_content() -> void:
	# Lửa trại nấu ăn (anim_house_fx_dark_4x2 fire + sheet_cooked_food_3x2)
	add_anim_prop(HOUSE_DIR, ["fire_0", "fire_1", "fire_2", "fire_3"], 128.0, 7.5, true, 0.0, 4)
	add_prop(ITEMS_DIR + "trap.png", 240.0, 0.0, 2)

	# Lợn rừng tuần tra / lao tới (anim_wild_boar_4x2.png)
	_boar = add_anim_prop(BOAR_DIR, ["walk_0", "walk_1", "walk_2", "walk_3"], 430.0, 6.2, true, 0.0, 8)
	var bsf := _boar.sprite_frames
	if bsf != null:
		_add_frames(bsf, "charge", BOAR_DIR, ["charge_0", "charge_1", "charge_2", "charge_3"], 10.0, true)

	# Bọ cạp sa mạc nhỏ (tái sử dụng assets/pixel16/sprites/scorpion_sheet.png làm critter)
	var sc_tex := _load_tex("res://assets/pixel16/sprites/scorpion_sheet.png")
	if sc_tex != null:
		_critter = AnimatedSprite2D.new()
		var ssf := SpriteFrames.new()
		if ssf.has_animation("default"):
			ssf.remove_animation("default")
		ssf.add_animation("crawl")
		ssf.set_animation_speed("crawl", 5.0)
		ssf.set_animation_loop("crawl", true)
		var cw: int = maxi(1, int(sc_tex.get_width() / 4))
		var ch: int = maxi(1, int(sc_tex.get_height() / 2))
		for i in range(4):
			var at := AtlasTexture.new()
			at.atlas = sc_tex
			at.region = Rect2(i * cw, 0, cw, ch)
			ssf.add_frame("crawl", at)
		_critter.sprite_frames = ssf
		_critter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_critter.scale = Vector2(0.55, 0.55)
		_critter.position = Vector2(310.0, floor_y - 8.0)
		_critter.z_index = 7
		_critter.play("crawl")
		_npc_root.add_child(_critter)

	add_zone("exit", 48.0, 26.0, "Về Phố Làng", "e_key", func() -> void:
		transition_to(GameState.HUB_VILLAGE_SCENE, 516.0, "Phố Làng Hormaruin", true)
	, -52.0)
	add_zone("cook", 128.0, 32.0, "Nướng Thịt / Cá (Lửa Trại)", "heart", _cook_food, -48.0)

	# Nút săn bắn (cung / giáo từ anim_oldman_fish_hunt_4x2.png)
	_add_secondary_action_button(ITEMS_DIR + "knife.png", _hunt_action)


func _on_hub_tick(delta: float) -> void:
	if _hunt_cd > 0.0:
		_hunt_cd -= delta

	# Tuần tra Bọ cạp sa mạc nhỏ
	if _critter != null and is_instance_valid(_critter):
		_critter.position.x += _critter_dir * 22.0 * delta
		if _critter.position.x < 220.0:
			_critter_dir = 1.0
		elif _critter.position.x > 540.0:
			_critter_dir = -1.0
		_critter.flip_h = _critter_dir < 0.0

	# Tuần tra / hồi sinh Lợn Rừng
	if _boar == null:
		return
	if _boar_respawn > 0.0:
		_boar_respawn -= delta
		if _boar_respawn <= 0.0:
			_boar_hp = 3
			_boar.visible = true
			_boar.position.x = randf_range(380.0, 540.0)
			_boar.play("play")
			show_toast("Lợn rừng mới xuất hiện!", 1.8)
		return

	var dist: float = _player_body.position.x - _boar.position.x
	var spd: float = 54.0 if absf(dist) < 120.0 else 28.0
	if absf(dist) < 120.0:
		_boar_dir = signf(dist) if absf(dist) > 12.0 else _boar_dir
		if _boar.animation != "charge":
			_boar.play("charge")
	else:
		if _boar.position.x < 260.0:
			_boar_dir = 1.0
		elif _boar.position.x > 580.0:
			_boar_dir = -1.0
		if _boar.animation != "play":
			_boar.play("play")

	_boar.position.x = clampf(_boar.position.x + _boar_dir * spd * delta, 200.0, 595.0)
	_boar.flip_h = _boar_dir < 0.0


func _hunt_action() -> void:
	if _hunt_cd > 0.0 or _player_locked:
		return
	_hunt_cd = 0.42
	if _boar != null and _boar.visible and absf(_player_body.position.x - _boar.position.x) < 62.0:
		play_player_action("spear", 0.35)
		_facing_left = _boar.position.x < _player_body.position.x
		_player_spr.flip_h = _facing_left
		_hit_boar(1)
	else:
		play_player_action("bow", 0.38)
		_play_sfx("sword_slash", -3.0)
		if _boar != null and _boar.visible:
			var dx: float = _boar.position.x - _player_body.position.x
			var facing_right: bool = not _facing_left
			if absf(dx) < 185.0 and ((facing_right and dx > 0.0) or ((not facing_right) and dx < 0.0)):
				_hit_boar(1)


func _hit_boar(dmg: int) -> void:
	_boar_hp -= dmg
	_play_sfx("hit_enemy", -1.0)
	_boar.modulate = Color(1.6, 0.55, 0.55, 1.0)
	var tw := create_tween()
	tw.tween_property(_boar, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.14)
	if _boar_hp <= 0:
		_boar.visible = false
		_boar_respawn = 5.5
		var inv := get_node_or_null("/root/InventoryManager")
		if inv != null:
			inv.call("add_item", "raw_meat", 1)
			if randf() < 0.5:
				inv.call("add_item", "boar_horn", 1)
		_play_sfx("loot_pickup")
		show_toast("Hạ gục Lợn Rừng! Nhận Thịt Tươi (+Nanh hiếm).", 2.4)
	else:
		show_toast("Trúng Lợn Rừng! Còn %d máu." % _boar_hp, 1.2)


func _cook_food() -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	if int(inv.call("count_item", "raw_meat")) > 0:
		inv.call("remove_item", "raw_meat", 1)
		inv.call("add_item", "roast_meat", 1)
		play_player_action("stir", 0.55)
		_play_sfx("brew_bubble")
		show_toast("Đã nướng Đùi Thịt Nướng (+60 HP)!", 2.4)
	elif int(inv.call("count_item", "fish_silver")) > 0:
		inv.call("remove_item", "fish_silver", 1)
		inv.call("add_item", "grilled_fish", 1)
		play_player_action("stir", 0.55)
		_play_sfx("brew_bubble")
		show_toast("Đã nướng Cá Nướng Ốc Đảo (+40 HP)!", 2.4)
	elif int(inv.call("count_item", "sun_flower")) > 0:
		inv.call("remove_item", "sun_flower", 1)
		inv.call("add_item", "stew_bowl", 1)
		play_player_action("stir", 0.55)
		_play_sfx("brew_bubble")
		show_toast("Đã nấu Súp Thảo Mộc Nóng (+45 HP, +25 NL)!", 2.4)
	else:
		show_toast("Cần Thịt Lợn Rừng / Cá Bạc / Hoa Nắng để nấu!", 2.4)
