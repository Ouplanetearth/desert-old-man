extends Node2D

signal arrived_at_showcase(customer: Node2D)
signal exited_door(customer: Node2D)
signal tapped(customer: Node2D)

enum State { WALKING_IN, BROWSING, TRADING, WALKING_OUT }

const NPC_DEFS: Dictionary = {
	"villager": {
		"name": "Dân Làng Sa Mạc",
		"is_rare": false,
		"prefers_relic": false,
		"price_mul": 1.00,
		"bargain_chance": 0.62,
		"walk_speed": 42.0,
		"idle": "res://assets/pixel16/shop/npcs/villager_idle.png",
		"walk_prefix": "res://assets/pixel16/shop/npcs/villager_walk_",
		"portrait": "res://assets/pixel16/shop/portraits/villager.png",
	},
	"woman": {
		"name": "Khách Nữ Chợ Cũ",
		"is_rare": false,
		"prefers_relic": false,
		"price_mul": 1.05,
		"bargain_chance": 0.65,
		"walk_speed": 40.0,
		"idle": "res://assets/pixel16/shop/npcs/woman_idle.png",
		"walk_prefix": "res://assets/pixel16/shop/npcs/woman_walk_",
		"portrait": "res://assets/pixel16/shop/portraits/villager.png",
		"portrait_sheet": "res://assets/dark_sheets/anim_npc_woman_walk_4f.png",
		"portrait_frames": 4,
		"portrait_crop_pct": Rect2(0.36, 0.17, 0.54, 0.32),
	},
	"guard": {
		"name": "Lính Gác Phế Tích",
		"is_rare": false,
		"prefers_relic": false,
		"price_mul": 1.10,
		"bargain_chance": 0.52,
		"walk_speed": 46.0,
		"idle": "res://assets/pixel16/shop/npcs/guard_idle.png",
		"walk_prefix": "res://assets/pixel16/shop/npcs/guard_walk_",
		"portrait": "res://assets/pixel16/shop/portraits/noble.png",
		"portrait_sheet": "res://assets/dark_sheets/anim_npc_guard_walk_4f.png",
		"portrait_frames": 4,
		"portrait_crop_pct": Rect2(0.34, 0.16, 0.56, 0.34),
	},
	"merchant": {
		"name": "Thương Lái Sa Mạc",
		"is_rare": true,
		"prefers_relic": true,
		"price_mul": 1.28,
		"bargain_chance": 0.58,
		"walk_speed": 44.0,
		"idle": "res://assets/pixel16/shop/npcs/merchant_idle.png",
		"walk_prefix": "res://assets/pixel16/shop/npcs/merchant_walk_",
		"trade_prefix": "res://assets/pixel16/shop/npcs/merchant_trade_",
		"portrait": "res://assets/pixel16/shop/portraits/merchant.png",
	},
	"noble": {
		"name": "Thương Lái Quý Tộc",
		"is_rare": true,
		"prefers_relic": true,
		"price_mul": 1.42,
		"bargain_chance": 0.50,
		"walk_speed": 38.0,
		"idle": "res://assets/pixel16/shop/npcs/noble_idle.png",
		"walk_prefix": "res://assets/pixel16/shop/npcs/noble_walk_",
		"trade_prefix": "res://assets/pixel16/shop/npcs/merchant_trade_",
		"portrait": "res://assets/pixel16/shop/portraits/noble.png",
	},
}

const EMOTION_PATHS: Dictionary = {
	"gold": "res://assets/pixel16/shop/emotions/gold.png",
	"question": "res://assets/pixel16/shop/emotions/question.png",
	"heart": "res://assets/pixel16/shop/emotions/heart.png",
	"angry": "res://assets/pixel16/shop/emotions/angry.png",
	"trade": "res://assets/pixel16/shop/emotions/trade.png",
	"special": "res://assets/pixel16/shop/emotions/special.png",
}

var npc_type: String = "villager"
var state: int = State.WALKING_IN
var door_pos: Vector2 = Vector2(54.0, 214.0)
var target_pos: Vector2 = Vector2(184.0, 214.0)

var wanted_source: String = "showcase" # "showcase" hoặc "potion"
var wanted_showcase_idx: int = -1
var wanted_item_id: String = ""
var offer_price: int = 0
var bargain_bonus_pct: int = 20
var bargain_attempted: bool = false
var barter_item_id: String = ""
var barter_count: int = 1

var _anim_spr: AnimatedSprite2D = null
var _emo_spr: Sprite2D = null
var _shadow: Sprite2D = null
var _hit_btn: Button = null
var _bob_time: float = 0.0
var _walk_speed: float = 42.0


func _ready() -> void:
	z_index = 12
	_build_visuals()


func setup(p_type: String, p_door_pos: Vector2, p_target_pos: Vector2) -> void:
	npc_type = p_type if NPC_DEFS.has(p_type) else "villager"
	door_pos = p_door_pos
	target_pos = p_target_pos
	global_position = p_door_pos
	var def: Dictionary = NPC_DEFS[npc_type]
	_walk_speed = float(def.get("walk_speed", 42.0))
	if _anim_spr == null:
		_build_visuals()
	_anim_spr.sprite_frames = _build_sprite_frames(def)
	_anim_spr.flip_h = false
	_anim_spr.play("walk")
	state = State.WALKING_IN
	set_emotion("special" if bool(def.get("is_rare", false)) else "question")
	_assign_offer()


func get_npc_name() -> String:
	return str(NPC_DEFS.get(npc_type, {}).get("name", "Khách Hàng"))


func is_rare_merchant() -> bool:
	return bool(NPC_DEFS.get(npc_type, {}).get("is_rare", false))


static var _portrait_cache: Dictionary = {}


func get_portrait_texture() -> Texture2D:
	return get_portrait_for_type(npc_type)


static func get_portrait_for_type(type_key: String) -> Texture2D:
	if _portrait_cache.has(type_key):
		return _portrait_cache[type_key] as Texture2D
	var def: Dictionary = NPC_DEFS.get(type_key, {})
	var tex: Texture2D = null
	if def.has("portrait_sheet") and def.has("portrait_crop_pct"):
		var sheet_path: String = str(def.get("portrait_sheet", ""))
		var frame_count: int = int(def.get("portrait_frames", 4))
		var crop_pct: Rect2 = def.get("portrait_crop_pct", Rect2(0.34, 0.16, 0.56, 0.34))
		tex = _crop_portrait_from_sheet(sheet_path, frame_count, crop_pct, 40)
	if tex == null:
		tex = _load_tex_static(str(def.get("portrait", "")))
	if tex != null:
		_portrait_cache[type_key] = tex
	return tex


static func _crop_portrait_from_sheet(sheet_path: String, frame_count: int, crop_pct: Rect2, target_px: int) -> Texture2D:
	var src: Image = _load_image_static(sheet_path)
	if src == null or src.get_width() <= 0 or src.get_height() <= 0:
		return null
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var fw: float = float(sw) / float(maxi(1, frame_count))
	var fh: float = float(sh)
	var cx: int = clampi(int(roundf(fw * crop_pct.position.x)), 0, sw - 1)
	var cy: int = clampi(int(roundf(fh * crop_pct.position.y)), 0, sh - 1)
	var cw: int = clampi(int(roundf(fw * crop_pct.size.x)), 1, sw - cx)
	var ch: int = clampi(int(roundf(fh * crop_pct.size.y)), 1, sh - cy)
	var sub: Image = Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	sub.blit_rect(src, Rect2i(cx, cy, cw, ch), Vector2i.ZERO)
	var down_scale: float = minf(1.0, float(target_px) / float(maxi(cw, ch)))
	var dw: int = maxi(1, int(roundf(float(cw) * down_scale)))
	var dh: int = maxi(1, int(roundf(float(ch) * down_scale)))
	if dw != cw or dh != ch:
		sub.resize(dw, dh, Image.INTERPOLATE_NEAREST)
	_flood_fill_black_alpha(sub, 0.085)
	var canvas: Image = Image.create_empty(target_px, target_px, false, Image.FORMAT_RGBA8)
	var ox: int = int(floorf(float(target_px - dw) * 0.5))
	var oy: int = int(floorf(float(target_px - dh) * 0.5))
	canvas.blit_rect(sub, Rect2i(0, 0, dw, dh), Vector2i(ox, oy))
	return ImageTexture.create_from_image(canvas)


static func _flood_fill_black_alpha(img: Image, thr: float) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in range(w):
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in range(1, h - 1):
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var pt: Vector2i = stack.pop_back()
		if pt.x < 0 or pt.x >= w or pt.y < 0 or pt.y >= h:
			continue
		var idx: int = pt.y * w + pt.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var c: Color = img.get_pixel(pt.x, pt.y)
		if c.a <= 0.01 or (c.r <= thr and c.g <= thr and c.b <= thr):
			img.set_pixel(pt.x, pt.y, Color(0.0, 0.0, 0.0, 0.0))
			if pt.x + 1 < w:
				stack.append(Vector2i(pt.x + 1, pt.y))
			if pt.x - 1 >= 0:
				stack.append(Vector2i(pt.x - 1, pt.y))
			if pt.y + 1 < h:
				stack.append(Vector2i(pt.x, pt.y + 1))
			if pt.y - 1 >= 0:
				stack.append(Vector2i(pt.x, pt.y - 1))


static func _load_image_static(path: String) -> Image:
	if path == "":
		return null
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var im: Image = Image.load_from_file(abs_p)
		if im != null and im.get_width() > 0:
			return im
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null:
			var timg: Image = t.get_image()
			if timg != null and timg.get_width() > 0:
				return timg.duplicate() as Image
	return null


static func _load_tex_static(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null:
			return t
	var im: Image = _load_image_static(path)
	if im != null:
		return ImageTexture.create_from_image(im)
	return null


func _build_visuals() -> void:
	if _anim_spr != null:
		return
	var tex_sh := _load_tex("res://assets/pixel16/vfx/shadow_blob.png")
	_shadow = Sprite2D.new()
	_shadow.texture = tex_sh
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.position = Vector2(0.0, -1.0)
	_shadow.scale = Vector2(1.15, 0.72)
	_shadow.modulate = Color(0.05, 0.03, 0.04, 0.55)
	_shadow.z_index = -1
	add_child(_shadow)

	_anim_spr = AnimatedSprite2D.new()
	_anim_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim_spr.centered = true
	_anim_spr.offset = Vector2(0.0, -31.0)
	add_child(_anim_spr)

	_emo_spr = Sprite2D.new()
	_emo_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_emo_spr.position = Vector2(0.0, -74.0)
	_emo_spr.scale = Vector2(1.0, 1.0)
	_emo_spr.z_index = 4
	add_child(_emo_spr)

	# Nút chạm vô hình để bấm trực tiếp vào NPC trên màn hình cảm ứng Android
	_hit_btn = Button.new()
	_hit_btn.position = Vector2(-24.0, -64.0)
	_hit_btn.size = Vector2(48.0, 68.0)
	_hit_btn.flat = true
	_hit_btn.focus_mode = Control.FOCUS_NONE
	_hit_btn.modulate.a = 0.0
	_hit_btn.pressed.connect(func() -> void:
		if state == State.BROWSING or state == State.TRADING:
			tapped.emit(self)
	)
	add_child(_hit_btn)


func _build_sprite_frames(def: Dictionary) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	sf.add_animation("idle")
	sf.set_animation_speed("idle", 2.0)
	sf.set_animation_loop("idle", true)
	var idle_tex: Texture2D = _load_tex(str(def.get("idle", "")))
	if idle_tex != null:
		sf.add_frame("idle", idle_tex)

	sf.add_animation("walk")
	sf.set_animation_speed("walk", 7.0)
	sf.set_animation_loop("walk", true)
	var wp: String = str(def.get("walk_prefix", ""))
	for i in range(4):
		var wt := _load_tex("%s%d.png" % [wp, i])
		if wt != null:
			sf.add_frame("walk", wt)

	if def.has("trade_prefix"):
		sf.add_animation("trade")
		sf.set_animation_speed("trade", 5.5)
		sf.set_animation_loop("trade", true)
		var tp: String = str(def.get("trade_prefix", ""))
		for i in range(4):
			var tt := _load_tex("%s%d.png" % [tp, i])
			if tt != null:
				sf.add_frame("trade", tt)
	return sf


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var im := Image.load_from_file(abs_p)
		if im != null and im.get_width() > 0:
			return ImageTexture.create_from_image(im)
	return null


func set_emotion(emo_key: String) -> void:
	if _emo_spr == null:
		return
	var tex: Texture2D = _load_tex(str(EMOTION_PATHS.get(emo_key, "")))
	_emo_spr.texture = tex
	_emo_spr.visible = tex != null


func _assign_offer() -> void:
	var shop := get_node_or_null("/root/ShopManager")
	var inv := get_node_or_null("/root/InventoryManager")
	if shop == null or inv == null:
		return
	var def: Dictionary = NPC_DEFS.get(npc_type, {})
	var prefers_relic: bool = bool(def.get("prefers_relic", false))
	var price_mul: float = float(def.get("price_mul", 1.0))
	var upg_mul: float = float(shop.call("get_sell_bonus_multiplier"))

	var filled: Array = shop.call("get_filled_showcase_indices")
	var picked_idx: int = -1
	if not filled.is_empty():
		var relic_indices: Array[int] = []
		var common_indices: Array[int] = []
		for idx_v in filled:
			var idx: int = int(idx_v)
			var entry = shop.showcase_items[idx]
			if entry == null:
				continue
			var iid: String = str(entry.get("item_id", ""))
			var idef: Dictionary = inv.call("get_item_def", iid)
			var is_relic: bool = str(idef.get("type", "")) == "relic" or str(idef.get("rarity", "")) == "epic"
			if is_relic:
				relic_indices.append(idx)
			else:
				common_indices.append(idx)
		if prefers_relic and not relic_indices.is_empty():
			picked_idx = relic_indices[randi() % relic_indices.size()]
		elif not prefers_relic and not common_indices.is_empty():
			picked_idx = common_indices[randi() % common_indices.size()]
		else:
			picked_idx = int(filled[randi() % filled.size()])

	if picked_idx >= 0:
		wanted_source = "showcase"
		wanted_showcase_idx = picked_idx
		var entry = shop.showcase_items[picked_idx]
		wanted_item_id = str(entry.get("item_id", ""))
		var ask_price: int = maxi(5, int(entry.get("price", 10)))
		var idef2: Dictionary = inv.call("get_item_def", wanted_item_id)
		var relic_bonus: float = 1.18 if (prefers_relic and str(idef2.get("type", "")) == "relic") else 1.0
		offer_price = maxi(5, int(round(float(ask_price) * price_mul * relic_bonus * upg_mul)))
	else:
		# Không có đồ trên Tủ -> hỏi mua 1 bình thuốc đang còn trên Bàn Bán Thuốc
		var avail_pots: Array[String] = []
		for p in shop.SHOP_POTIONS:
			var pid: String = str(p["id"])
			if int(shop.call("get_potion_stock", pid)) > 0:
				avail_pots.append(pid)
		if not avail_pots.is_empty():
			wanted_source = "potion"
			wanted_showcase_idx = -1
			wanted_item_id = avail_pots[randi() % avail_pots.size()]
			var pdef: Dictionary = shop.call("get_potion_def", wanted_item_id)
			var base_p: int = int(pdef.get("buy_price", 20))
			offer_price = maxi(8, int(round(float(base_p) * 1.12 * price_mul * upg_mul)))
		else:
			wanted_source = ""
			wanted_item_id = ""
			offer_price = 0

	bargain_bonus_pct = randi_range(15, 30)
	bargain_attempted = false

	# Chuẩn bị vật phẩm đổi ngang (Nguyên Liệu hoặc Thuốc)
	if is_rare_merchant() and randf() < 0.55:
		barter_item_id = "large_hp_potion" if randf() < 0.5 else "void_resist_potion"
		barter_count = 1
	else:
		var mat_pool: Array = shop.TRADE_MATERIAL_POOL
		barter_item_id = str(mat_pool[randi() % mat_pool.size()])
		barter_count = 2 if is_rare_merchant() else 1


func start_trading_pose() -> void:
	state = State.TRADING
	if _anim_spr != null and _anim_spr.sprite_frames != null and _anim_spr.sprite_frames.has_animation("trade"):
		_anim_spr.play("trade")
	set_emotion("gold" if not is_rare_merchant() else "trade")


func try_bargain() -> bool:
	bargain_attempted = true
	var def: Dictionary = NPC_DEFS.get(npc_type, {})
	var chance: float = float(def.get("bargain_chance", 0.55))
	if randf() <= chance:
		offer_price = maxi(offer_price + 2, int(round(float(offer_price) * (1.0 + float(bargain_bonus_pct) / 100.0))))
		set_emotion("heart")
		return true
	set_emotion("angry")
	return false


func leave_shop(happy: bool) -> void:
	if state == State.WALKING_OUT:
		return
	state = State.WALKING_OUT
	set_emotion("heart" if happy else "angry")
	if _anim_spr != null:
		_anim_spr.flip_h = true
		_anim_spr.play("walk")


func _process(delta: float) -> void:
	_bob_time += delta
	if _emo_spr != null and _emo_spr.visible:
		_emo_spr.position.y = -74.0 + sin(_bob_time * 4.2) * 2.5

	match state:
		State.WALKING_IN:
			global_position.x = move_toward(global_position.x, target_pos.x, _walk_speed * delta)
			global_position.y = move_toward(global_position.y, target_pos.y, _walk_speed * 0.4 * delta)
			if global_position.distance_to(target_pos) <= 2.0:
				global_position = target_pos
				state = State.BROWSING
				if _anim_spr != null:
					_anim_spr.play("idle")
				set_emotion("special" if is_rare_merchant() else "gold")
				arrived_at_showcase.emit(self)
		State.WALKING_OUT:
			global_position.x = move_toward(global_position.x, door_pos.x, _walk_speed * 1.15 * delta)
			global_position.y = move_toward(global_position.y, door_pos.y, _walk_speed * 0.4 * delta)
			if global_position.distance_to(door_pos) <= 2.5:
				exited_door.emit(self)
				queue_free()
