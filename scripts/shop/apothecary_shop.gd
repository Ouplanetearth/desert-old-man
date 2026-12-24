extends "res://scripts/world/hub_controller.gd"

const TRADE_UI_SCRIPT: GDScript = preload("res://scripts/shop/shop_trade_ui.gd")
const BED_SYNC_DIR: String = "res://assets/pixel16/hub/oldman_bed/"
const FIRE_DIR: String = "res://assets/pixel16/hub/fireplace_fire_8f/"

const DOOR_X: float = 56.0
const COUNTER_X: float = 185.0
const BED_X: float = 556.0
const BED_WAKE_X: float = 492.0
const FIRE_POS: Vector2 = Vector2(426.0, 198.0)

var _bed_anim: AnimatedSprite2D = null
var _fire_anim: AnimatedSprite2D = null
var _trade_ui: Control = null
var _resting: bool = false
var _brewing: bool = false


func _init() -> void:
	scene_title = "Tiệm Thuốc - Hormaruin"
	bg_day_path = "res://assets/dark_sheets/bg_house_dark_21x9.png"
	bg_dusk_path = "res://assets/dark_sheets/bg_house_dark_21x9.png"
	bg_night_path = "res://assets/dark_sheets/bg_house_dark_21x9.png"
	floor_y = 218.0
	is_exterior = false
	default_spawn_x = 104.0


func _setup_scene_content() -> void:
	# Lửa lò sưởi 8-frame pixel sắc nét nằm gọn TRONG hốc lò sưởi — alpha 0.35 Sáng / 0.70 Hoàng Hôn / 1.00 Đêm
	_fire_anim = add_ambient_anim(FIRE_DIR, FRAMES_8, FIRE_POS, 8.0, true, Vector2(0.0, -14.0), 4)
	_fire_anim.name = "FireplaceFire"
	_fire_anim.scale = Vector2(0.75, 0.75)
	_fire_anim.modulate = Color(1.0, 1.0, 1.0, 0.35)

	# Sprite ngủ 8-frame đồng bộ giường phải (5 fps one-shot), scale khớp đầu ông lão đứng 45px 1:1
	_bed_anim = AnimatedSprite2D.new()
	_bed_anim.name = "OldManBedSync"
	_bed_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bsf := SpriteFrames.new()
	if bsf.has_animation("default"):
		bsf.remove_animation("default")
	_add_frames(bsf, "sleep_seq", BED_SYNC_DIR, [
		"sleep_0", "sleep_1", "sleep_2", "sleep_3",
		"sleep_4", "sleep_5", "sleep_6", "sleep_7",
	], 5.0, false)
	_bed_anim.sprite_frames = bsf
	_bed_anim.centered = true
	_bed_anim.scale = Vector2(0.94, 0.94)
	_bed_anim.position = Vector2(556.0, 180.0)
	_bed_anim.z_index = 15
	_bed_anim.visible = false
	_props_root.add_child(_bed_anim)
	_actor_sprites.append(_bed_anim)

	# Giao diện quầy pha chế đặt trong CanvasLayer riêng (layer = 10), căn giữa 300x190
	var trade_layer := CanvasLayer.new()
	trade_layer.name = "ShopTradeLayer"
	trade_layer.layer = 10
	trade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(trade_layer)

	_trade_ui = Control.new()
	_trade_ui.name = "ShopTradeUI"
	_trade_ui.set_script(TRADE_UI_SCRIPT)
	trade_layer.add_child(_trade_ui)
	_trade_ui.connect("potion_bought", _on_potion_bought)
	_trade_ui.connect("upgrade_bought", _on_upgrade_bought)
	_trade_ui.connect("closed", _on_trade_closed)

	# CHỈ giữ 3 vùng tương tác sạch trong Quán Thuốc (Đá Cổ đã chuyển ra Phố Làng)
	add_zone("door", DOOR_X, 30.0, "Rời khỏi Tiệm Thuốc", "e_key", _exit_to_village, -66.0)
	add_zone("counter", COUNTER_X, 48.0, "Quầy Thuốc / Pha Chế", "coin", _open_shop_ui, -66.0)
	add_zone("bed", BED_X, 42.0, "Nghỉ Ngơi (Hồi HP)", "heart", _use_bed, -62.0)


func _on_phase_visuals_updated(w: Vector3) -> void:
	if _fire_anim != null and is_instance_valid(_fire_anim):
		_fire_anim.modulate.a = clampf(0.35 * w.x + 0.70 * w.y + 1.00 * w.z, 0.35, 1.0)


func _on_scene_entered() -> void:
	if GameState.pending_ancient_stone_return:
		GameState.pending_ancient_stone_return = false
		_play_ancient_stone_return_fx()
	else:
		# [E] prompt diegetic được hiển thị qua add_zone; bỏ floating text trắng lơ lửng giữa trần.
		pass


func _play_ancient_stone_return_fx() -> void:
	_player_locked = true
	focus_camera_event(Vector2(_player_body.position.x, 168.0), 1.24, 0.30)
	_play_sfx("chest_open", 0.5)
	await get_tree().create_timer(0.45, true, false, true).timeout
	if is_instance_valid(self):
		release_camera_event(0.45)
	_player_locked = false
	show_toast("Đã trở về Quán Thuốc!", 2.0)


func _open_shop_ui() -> void:
	if _resting or _brewing:
		return
	_brewing = true
	_player_locked = true
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", true)
	# Phát anim_oldman_brew_8f (~8 fps one-shot) rồi mở giao diện quầy thuốc
	_play_sfx("brew_bubble")
	if _player_spr.sprite_frames != null and _player_spr.sprite_frames.has_animation("brew"):
		_player_spr.stop()
		_player_spr.frame = 0
		play_player_action("brew", 1.05)
		await _player_spr.animation_finished
	if not is_inside_tree():
		return
	_brewing = false
	set_touch_controls_visible(false)
	_trade_ui.call("open_potions")


func _on_trade_closed() -> void:
	_brewing = false
	_player_locked = false
	set_touch_controls_visible(true)
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", false)
	_refresh_hud_stats()


func _on_potion_bought(potion_id: String) -> void:
	_play_sfx("brew_bubble")
	_refresh_hud_stats()
	show_toast("Đã mua %s!" % InventoryManager.get_item_name(potion_id), 2.0)


func _on_upgrade_bought(upgrade_id: String) -> void:
	_play_sfx("chest_open")
	_refresh_hud_stats()
	var u: Dictionary = GameState.get_skill_upgrade_def(upgrade_id)
	var lv: int = GameState.get_skill_level(upgrade_id)
	show_toast("Đã nâng %s lên Cấp %d!" % [str(u.get("name", upgrade_id)), lv], 2.0)


func _exit_to_village() -> void:
	if _resting or _brewing:
		return
	_play_sfx("door_wood")
	transition_to(GameState.HUB_VILLAGE_SCENE, 97.0, "", false)


func _use_bed() -> void:
	if _resting or _brewing:
		return
	_resting = true
	_player_locked = true
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "sleep", true)

	# Ẩn nhân vật đứng đúng lúc phát chuỗi ngủ 8 frame trên giường (5 fps = 1.6s)
	_player_spr.visible = false
	_player_shadow.visible = false
	_bed_anim.visible = true
	_bed_anim.stop()
	_bed_anim.frame = 0
	_bed_anim.play("sleep_seq")

	focus_camera_event(Vector2(BED_X, 178.0), 1.22, 0.32)
	_play_sfx("heal_potion", -1.5)
	show_toast("Ông lão đang nghỉ ngơi...", 1.8)

	# Giữa anim (~0.8s): hồi đầy HP & NL (KHÔNG hồi miễn phí bình thuốc!) rồi blend bình minh 0.8s
	await get_tree().create_timer(0.80, true, false, true).timeout
	if not is_inside_tree():
		return

	GameState.carry_hp = 100 + GameState.get_bonus_max_hp()
	GameState.carry_energy = 50.0
	ShopManager.restock_daily()
	if _clock != null and _clock.has_method("skip_to_morning"):
		_clock.call("skip_to_morning", 0.8)

	# Chờ vươn vai thức dậy hết chuỗi 8 frame
	if _bed_anim.is_playing():
		await _bed_anim.animation_finished
	if not is_inside_tree():
		return

	var milestone: int = GameState.get_pending_dream_milestone()
	if milestone > 0:
		focus_camera_event(Vector2(BED_X, 172.0), 1.32, 0.45)
		show_toast("Giấc mơ kỳ lạ đang kéo đến...", 1.2)
		await get_tree().create_timer(0.85, true, false, true).timeout
		if _clock != null and _clock.has_method("set_paused_reason"):
			_clock.call("set_paused_reason", "sleep", false)
		if is_inside_tree():
			GameState.go_to_dream_realm(milestone)
		return

	_bed_anim.visible = false
	_player_body.position = Vector2(BED_WAKE_X, floor_y_at(BED_WAKE_X))
	_facing_left = true
	_player_spr.flip_h = true
	_player_spr.visible = true
	_player_shadow.visible = true
	_player_spr.play("idle")
	release_camera_event(0.35)

	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "sleep", false)
	_resting = false
	_player_locked = false
	_refresh_hud_stats()
	var d_num: int = int(_clock.get("day")) if _clock != null else ShopManager.shop_day
	show_toast("Sáng Ngày %d! Đã hồi đầy HP." % d_num, 2.2)
