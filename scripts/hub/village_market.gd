extends "res://scripts/world/hub_controller.gd"

const TRADE_UI_SCRIPT: GDScript = preload("res://scripts/shop/shop_trade_ui.gd")
const WEATHER_FX_SCRIPT: GDScript = preload("res://scripts/world/weather_fx.gd")
const MERCHANT_DIR: String = "res://assets/pixel16/hub/merchant_8f/"
const ELDER_DIR: String = "res://assets/pixel16/hub/village_elder_8f/"
const LANTERN_DIR: String = "res://assets/pixel16/hub/lantern_flame_8f/"

const LEFT_ARCH_X: float = 74.0
const MERCHANT_X: float = 228.0

var _trade_ui: Control = null
var _lanterns: Array[AnimatedSprite2D] = []


func _init() -> void:
	scene_title = "Chợ Làng Sa Mạc"
	bg_day_path = "res://assets/dark_sheets/bg_market_dark_21x9.png"
	bg_dusk_path = "res://assets/dark_sheets/bg_market_dark_21x9.png"
	bg_night_path = "res://assets/dark_sheets/bg_market_dark_21x9.png"
	floor_y = 218.0
	is_exterior = true
	carry_lantern_at_night = false
	default_spawn_x = LEFT_ARCH_X
	left_edge_scene = "res://scenes/hub/VillageStreet.tscn"
	left_edge_label = ""
	left_edge_spawn_x = 540.0
	# Chặn rơi vực đá bazan bên phải mép strip 630px
	player_max_x = 560.0


func _setup_scene_content() -> void:
	# FX khí quyển nhẹ (sét xa, tro/bụi, sương mù, khói đuốc) - không GPUParticles2D/PointLight2D/Glow
	var weather := Node2D.new()
	weather.name = "WeatherFX"
	weather.set_script(WEATHER_FX_SCRIPT)
	weather.set("smoke_points", [
		Vector2(292.0, 140.0), # khói gần sạp/đèn trái
		Vector2(372.0, 140.0), # khói gần sạp/đèn phải
		Vector2(214.0, 148.0), # brazier nhỏ gần thương buôn
	])
	add_child(weather)

	# CHỈ giữ 2 NPC riêng của Chợ Làng (không trùng Phố Làng): Thương Buôn & Trưởng Làng (canh đêm)
	add_life_npc({
		"id": "merchant",
		"dir": MERCHANT_DIR,
		"x": MERCHANT_X,
		"min_x": 198.0,
		"max_x": 260.0,
		"speed": 18.0,
		"blink_frame": 6,
		"keep_at_night": false,
		"chat_lines": ["Hàng mới về!", "Mua gì nào?", "Giá hời lắm."],
		"greet_lines": ["Mời ông xem!", "Thuốc tốt đây!"],
	})
	add_life_npc({
		"id": "market_elder",
		"dir": ELDER_DIR,
		"x": 424.0,
		"min_x": 365.0,
		"max_x": 505.0,
		"speed": 16.0,
		"blink_frame": 6,
		"keep_at_night": true,
		"chat_lines": ["Đêm nay yên.", "Cẩn thận nhé.", "..."],
		"greet_lines": ["Đủ đồ chưa?", "Bình an nhé."],
	})

	# Đèn lồng treo đung đưa khớp 1:1 đèn vẽ dưới mái 2 sạp hàng trong bg_market_dark_21x9.png
	for lpos in [Vector2(285.0, 152.0), Vector2(360.0, 152.5)]:
		var lan := add_ambient_anim(LANTERN_DIR, FRAMES_8, lpos, 6.0, true, Vector2(0.0, 13.0), 6)
		lan.visible = true
		lan.modulate = Color(1.0, 1.0, 1.0, 0.55)
		_lanterns.append(lan)

	# Popup giao dịch Thương Buôn đặt trong CanvasLayer riêng (layer = 10), căn giữa 300x190
	var trade_layer := CanvasLayer.new()
	trade_layer.name = "MerchantTradeLayer"
	trade_layer.layer = 10
	trade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(trade_layer)

	_trade_ui = Control.new()
	_trade_ui.name = "MerchantTradeUI"
	_trade_ui.set_script(TRADE_UI_SCRIPT)
	trade_layer.add_child(_trade_ui)
	_trade_ui.connect("closed", func() -> void:
		_player_locked = false
		set_touch_controls_visible(true)
		if _clock != null and _clock.has_method("set_paused_reason"):
			_clock.call("set_paused_reason", "shop", false)
	)

	# CHỈ giữ 2 vùng tương tác: Vòm trái -> Tiệm Thuốc, Thương Lái -> popup Thương Buôn Sa Mạc (vách đá phải chỉ trang trí)
	add_zone("left_arch", LEFT_ARCH_X, 34.0, "Về Tiệm Thuốc", "e_key", func() -> void:
		transition_to(GameState.HUB_VILLAGE_SCENE, 540.0, "", true)
	, -66.0)

	add_zone("merchant", MERCHANT_X, 42.0, "Giao Dịch", "coin", func() -> void:
		_player_locked = true
		set_touch_controls_visible(false)
		if _clock != null and _clock.has_method("set_paused_reason"):
			_clock.call("set_paused_reason", "shop", true)
		_trade_ui.call("open_market_merchant")
	, -70.0)


func _on_phase_visuals_updated(w: Vector3) -> void:
	var a: float = clampf(0.45 * w.x + 0.80 * w.y + 1.00 * w.z, 0.35, 1.0)
	for lan in _lanterns:
		if lan != null and is_instance_valid(lan):
			lan.modulate.a = a
			lan.visible = true
