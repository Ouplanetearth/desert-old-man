extends Node

signal inventory_changed()
signal item_picked(item_id: String, amount: int)
signal new_item_marked()

const SAVE_PATH: String = "user://save.cfg"
const MAX_SLOTS: int = 12
const MAX_STACK: int = 99
const LOOT_SCENE_PATH: String = "res://scenes/world/LootDrop.tscn"

# Thứ tự 4 cột x 3 hàng khớp sheet_loot_items_4x3.png
const ITEM_ORDER: Array[String] = [
	"bone", "bat_wing", "shield_shard", "coin_pouch",
	"small_hp_potion", "spirit_vial", "desert_jerky", "whetstone",
	"void_crystal", "kuisar_core", "void_eye_relic", "ancient_key",
]

const ITEM_DEFS: Dictionary = {
	"bone": {
		"name": "Xương Cổ",
		"desc": "Mảnh xương khô của lính gác sa mạc, vẫn còn sót chút khí lạnh.",
		"type": "material",
		"rarity": "common",
		"price": 6,
	},
	"bat_wing": {
		"name": "Cánh Dơi Lửa",
		"desc": "Cánh dơi cháy sém, mỏng nhẹ nhưng còn tỏa hơi nóng.",
		"type": "material",
		"rarity": "common",
		"price": 10,
	},
	"shield_shard": {
		"name": "Mảnh Khiên Gỉ",
		"desc": "Mảnh kim loại rỉ sét vỡ từ khiên cổ, cứng hơn vẻ ngoài.",
		"type": "material",
		"rarity": "common",
		"price": 8,
	},
	"coin_pouch": {
		"name": "Túi Xu Moli",
		"desc": "Túi xu nhỏ cũ kỹ, mở ra là thấy Moli lấp lánh bên trong.",
		"type": "consumable",
		"rarity": "common",
		"price": 20,
	},
	"small_hp_potion": {
		"name": "Bình Máu Nhỏ",
		"desc": "Bình thuốc đỏ đậm, uống vào giúp vết thương khép lại nhanh hơn.",
		"type": "consumable",
		"rarity": "common",
		"price": 18,
		"heal_hp": 35,
	},
	"spirit_vial": {
		"name": "Bình Tinh Lực",
		"desc": "Tinh dịch xanh lấp lánh, tiếp thêm sức cho các chiêu thức.",
		"type": "consumable",
		"rarity": "common",
		"price": 18,
		"heal_energy": 40.0,
	},
	"desert_jerky": {
		"name": "Thịt Khô Sa Mạc",
		"desc": "Miếng thịt khô dai, đủ giúp ông lão cầm cự qua đoạn đường hiểm.",
		"type": "consumable",
		"rarity": "common",
		"price": 10,
		"heal_hp": 20,
	},
	"whetstone": {
		"name": "Đá Mài Kiếm",
		"desc": "Hòn đá mài sắc cạnh, khiến lưỡi kiếm bén hơn trong chốc lát.",
		"type": "consumable",
		"rarity": "rare",
		"price": 28,
		"buff": "sword_damage",
		"buff_mul": 1.25,
		"buff_duration": 20.0,
	},
	"void_crystal": {
		"name": "Tinh Thể Hư Vô",
		"desc": "Mảnh tinh thể tím đen, rung nhẹ như còn hơi thở của Hư Vô.",
		"type": "material",
		"rarity": "rare",
		"price": 45,
	},
	"kuisar_core": {
		"name": "Lõi Hỏa Diễn Kuisar",
		"desc": "Lõi lửa còn âm ỉ từ Ảnh Thân Kuisar, nóng rực trong lòng bàn tay.",
		"type": "relic",
		"rarity": "epic",
		"price": 120,
	},
	"void_eye_relic": {
		"name": "Di Vật Mắt Hư Vô",
		"desc": "Mảnh di vật mang ánh nhìn tím lạnh, như vẫn đang dõi theo.",
		"type": "relic",
		"rarity": "epic",
		"price": 150,
	},
	"ancient_key": {
		"name": "Chìa Khóa Cổ",
		"desc": "Chìa khóa vàng phủ bụi thời gian, chắc từng mở một cánh cửa quan trọng.",
		"type": "relic",
		"rarity": "rare",
		"price": 80,
	},
	# 5 bình thuốc bổ sung từ Bàn Bán Thuốc (small_hp_potion đã có sẵn)
	"large_hp_potion": {
		"name": "Bình Máu Lớn",
		"desc": "Huyết dược tinh luyện trong bình vàng, hồi phục mạnh sinh lực.",
		"type": "consumable",
		"rarity": "rare",
		"price": 42,
		"heal_hp": 80,
	},
	"energy_potion": {
		"name": "Thuốc Năng Lượng",
		"desc": "Ống tinh chất xanh lam giúp nạp lại nhanh nội lực chiến đấu.",
		"type": "consumable",
		"rarity": "common",
		"price": 24,
		"heal_energy": 50.0,
	},
	"atk_potion": {
		"name": "Thuốc Tăng Công",
		"desc": "Dược tửu hổ phách làm bùng lên uy lực mỗi nhát kiếm (+30%, 25s).",
		"type": "consumable",
		"rarity": "rare",
		"price": 36,
		"buff": "sword_damage",
		"buff_mul": 1.30,
		"buff_duration": 25.0,
	},
	"antidote_potion": {
		"name": "Thuốc Giải Độc",
		"desc": "Thuốc thảo mộc xanh thanh lọc độc tố và xoa dịu vết thương (+15 HP).",
		"type": "consumable",
		"rarity": "common",
		"price": 20,
		"buff": "antidote",
		"heal_hp": 15,
	},
	"void_resist_potion": {
		"name": "Thuốc Kháng Hư Vô",
		"desc": "Tinh dịch tím đậm tạo lớp hộ thể giảm 35% sát thương trong 30 giây.",
		"type": "consumable",
		"rarity": "epic",
		"price": 55,
		"buff": "void_resist",
		"buff_duration": 30.0,
	},
	# 6 Thảo dược & Quặng (sheet_herbs_ore_3x2.png)
	"sun_flower": {
		"name": "Hoa Nắng Sa Mạc",
		"desc": "Bó hoa vàng rực nở giữa cát nóng, rất được dân làng ưa chuộng.",
		"type": "material",
		"rarity": "common",
		"price": 14,
	},
	"frost_herb": {
		"name": "Thảo Mộc Băng Giá",
		"desc": "Cành lá xanh buốt giúp pha thuốc giải độc và tinh lực.",
		"type": "material",
		"rarity": "rare",
		"price": 26,
	},
	"scorpion_tail": {
		"name": "Đuôi Bọ Cạp Đỏ",
		"desc": "Nguyên liệu quý để chiết xuất dược tửu tăng sức mạnh.",
		"type": "material",
		"rarity": "common",
		"price": 16,
	},
	"amber_ore": {
		"name": "Quặng Hổ Phách",
		"desc": "Khối khoáng vàng óng ánh, dễ bán cho thương lái.",
		"type": "material",
		"rarity": "rare",
		"price": 34,
	},
	"void_cluster": {
		"name": "Cụm Tinh Thể Tím",
		"desc": "Chùm pha lê hư vô hiếm có, tỏa ánh sáng lạnh lẽo.",
		"type": "material",
		"rarity": "epic",
		"price": 58,
	},
	"desert_root": {
		"name": "Rễ Cổ Sa Mạc",
		"desc": "Rễ cây bám đá trăm năm, nền tảng của các thang thuốc bổ.",
		"type": "material",
		"rarity": "common",
		"price": 12,
	},
	# 6 Cổ Vật Hiếm (sheet_rare_relics_3x2.png)
	"crimson_gem": {
		"name": "Đá Quý Huyết Ấn",
		"desc": "Viên ngọc đỏ chạm khắc cổ ấn, thương lái trả giá rất cao.",
		"type": "relic",
		"rarity": "epic",
		"price": 135,
	},
	"royal_ring": {
		"name": "Nhẫn Hoàng Tộc",
		"desc": "Chiếc nhẫn vàng đính lam ngọc thất lạc từ kinh đô cũ.",
		"type": "relic",
		"rarity": "epic",
		"price": 165,
	},
	"void_horn": {
		"name": "Sừng Hư Vô",
		"desc": "Mảnh sừng đen khắc ấn đỏ, mang tàn dư sức mạnh vực thẳm.",
		"type": "relic",
		"rarity": "rare",
		"price": 95,
	},
	"phoenix_feather": {
		"name": "Lông Vũ Hỏa Phượng",
		"desc": "Chiếc lông đỏ rực ấm nóng quanh năm, báu vật hiếm thấy.",
		"type": "relic",
		"rarity": "epic",
		"price": 180,
	},
	"moon_shard": {
		"name": "Mảnh Trăng Bạc",
		"desc": "Mảnh nguyệt thạch trong suốt phản chiếu ánh đêm thanh khiết.",
		"type": "relic",
		"rarity": "rare",
		"price": 110,
	},
	"ancient_seal": {
		"name": "Ấn Ký Cổ Đại",
		"desc": "Huy hiệu tím khắc mật văn Hormaruin, quý tộc săn tìm.",
		"type": "relic",
		"rarity": "epic",
		"price": 210,
	},
	# Câu cá, săn bắn & món nấu (Hub Sa Mạc)
	"fish_silver": {
		"name": "Cá Bạc Ốc Đảo",
		"desc": "Cá tươi bắt được dưới cầu gỗ ốc đảo, bán hoặc nướng ăn.",
		"type": "material",
		"rarity": "common",
		"price": 16,
	},
	"fish_blue": {
		"name": "Cá Lam Nguyệt",
		"desc": "Loài cá vảy xanh quý hiếm chỉ nổi lúc đêm thanh.",
		"type": "material",
		"rarity": "rare",
		"price": 32,
	},
	"fish_gold": {
		"name": "Cá Chép Hoàng Kim",
		"desc": "Chiến lợi phẩm hiếm ở ốc đảo, thương lái trả giá cao.",
		"type": "relic",
		"rarity": "epic",
		"price": 75,
	},
	"raw_meat": {
		"name": "Thịt Lợn Rừng Tươi",
		"desc": "Thịt săn được ở Rừng Hoang, đem nướng lửa sẽ hồi HP.",
		"type": "material",
		"rarity": "common",
		"price": 18,
	},
	"boar_horn": {
		"name": "Nanh Lợn Rừng",
		"desc": "Chiếc nanh cứng nhọn dùng để bán hoặc rèn đồ.",
		"type": "material",
		"rarity": "rare",
		"price": 28,
	},
	"fossil_jaw": {
		"name": "Hàm Hóa Thạch Sa Mạc",
		"desc": "Mẫu xương cổ chôn vùi dưới bụi cát Hormaruin.",
		"type": "relic",
		"rarity": "rare",
		"price": 56,
	},
	"grilled_fish": {
		"name": "Cá Nướng Ốc Đảo",
		"desc": "Cá nướng thơm phức trên lửa trại (+40 HP).",
		"type": "consumable",
		"rarity": "common",
		"price": 26,
		"heal_hp": 40,
	},
	"roast_meat": {
		"name": "Đùi Thịt Nướng",
		"desc": "Thịt rừng quay vàng giòn giúp hồi phục mạnh (+60 HP).",
		"type": "consumable",
		"rarity": "rare",
		"price": 38,
		"heal_hp": 60,
	},
	"stew_bowl": {
		"name": "Súp Thảo Mộc Nóng",
		"desc": "Bát súp ấm áp xua tan cái lạnh đêm (+45 HP, +25 NL).",
		"type": "consumable",
		"rarity": "rare",
		"price": 34,
		"heal_hp": 45,
		"heal_energy": 25.0,
	},
	# Chiến lợi phẩm Chương 3: Rừng Bào Tử Tối
	"spore_green": {
		"name": "Bào Tử Lục",
		"desc": "Bụi bào tử phát sáng xanh ngọc thu được từ Rừng Bào Tử Tối.",
		"type": "material",
		"rarity": "rare",
		"price": 38,
	},
	"ancient_sap": {
		"name": "Nhựa Cổ Thụ",
		"desc": "Dòng nhựa đặc ấm ánh hổ phách từ lõi Cổ Thụ Mục.",
		"type": "relic",
		"rarity": "epic",
		"price": 125,
	},
	"moss_stone_shard": {
		"name": "Mảnh Đá Rêu",
		"desc": "Mảnh rune phát sáng từ ngực Hộ Vệ Đá Rêu ở Bia Cổ.",
		"type": "material",
		"rarity": "rare",
		"price": 52,
	},
	"great_tree_core": {
		"name": "Lõi Thần Mộc",
		"desc": "Trái tim xoáy xanh ngọc ngưng tụ từ Thần Mộc Hư Vô.",
		"type": "relic",
		"rarity": "epic",
		"price": 195,
	},
}

const CUSTOM_ICON_PATHS: Dictionary = {
	"small_hp_potion": "res://assets/pixel16/shop/potions/small_hp_potion.png",
	"large_hp_potion": "res://assets/pixel16/shop/potions/large_hp_potion.png",
	"energy_potion": "res://assets/pixel16/shop/potions/energy_potion.png",
	"atk_potion": "res://assets/pixel16/shop/potions/atk_potion.png",
	"antidote_potion": "res://assets/pixel16/shop/potions/antidote_potion.png",
	"void_resist_potion": "res://assets/pixel16/shop/potions/void_resist_potion.png",
	"sun_flower": "res://assets/pixel16/shop/items/sun_flower.png",
	"frost_herb": "res://assets/pixel16/shop/items/frost_herb.png",
	"scorpion_tail": "res://assets/pixel16/shop/items/scorpion_tail.png",
	"amber_ore": "res://assets/pixel16/shop/items/amber_ore.png",
	"void_cluster": "res://assets/pixel16/shop/items/void_cluster.png",
	"desert_root": "res://assets/pixel16/shop/items/desert_root.png",
	"crimson_gem": "res://assets/pixel16/shop/items/crimson_gem.png",
	"royal_ring": "res://assets/pixel16/shop/items/royal_ring.png",
	"void_horn": "res://assets/pixel16/shop/items/void_horn.png",
	"phoenix_feather": "res://assets/pixel16/shop/items/phoenix_feather.png",
	"moon_shard": "res://assets/pixel16/shop/items/moon_shard.png",
	"ancient_seal": "res://assets/pixel16/shop/items/ancient_seal.png",
	"fish_silver": "res://assets/pixel16/hub/items/fish_silver.png",
	"fish_blue": "res://assets/pixel16/hub/items/fish_blue.png",
	"fish_gold": "res://assets/pixel16/hub/items/fish_gold.png",
	"raw_meat": "res://assets/pixel16/hub/items/raw_meat.png",
	"boar_horn": "res://assets/pixel16/hub/items/boar_horn.png",
	"fossil_jaw": "res://assets/pixel16/hub/items/fossil_jaw.png",
	"grilled_fish": "res://assets/pixel16/hub/items/grilled_fish.png",
	"roast_meat": "res://assets/pixel16/hub/items/roast_meat.png",
	"stew_bowl": "res://assets/pixel16/hub/items/stew_bowl.png",
	"spore_green": "res://assets/pixel16/shop/items/frost_herb.png",
	"ancient_sap": "res://assets/pixel16/shop/items/amber_ore.png",
	"moss_stone_shard": "res://assets/pixel16/shop/items/moon_shard.png",
	"great_tree_core": "res://assets/pixel16/shop/items/void_cluster.png",
}

var slots: Array = [] # Array of null or {"id": String, "count": int}
var has_new_item: bool = false

var _icon_cache: Dictionary = {} # item_id -> Texture2D
var _sheet_texture: Texture2D = null
var _ting_player: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_empty_slots()
	_load_inventory()
	_setup_ting_player()


func _init_empty_slots() -> void:
	slots.clear()
	for i in range(MAX_SLOTS):
		slots.append(null)


func get_item_def(item_id: String) -> Dictionary:
	return ITEM_DEFS.get(item_id, {})


func get_item_name(item_id: String) -> String:
	return str(get_item_def(item_id).get("name", item_id))


func get_rarity_color(item_id: String) -> Color:
	var r: String = str(get_item_def(item_id).get("rarity", "common"))
	match r:
		"epic":
			return Color(1.0, 0.45, 1.0, 1.0)
		"rare":
			return Color(0.45, 0.85, 1.0, 1.0)
		_:
			return Color(0.92, 0.92, 0.82, 1.0)


func get_rarity_label(item_id: String) -> String:
	var r: String = str(get_item_def(item_id).get("rarity", "common"))
	match r:
		"epic":
			return "Hiếm"
		"rare":
			return "Quý"
		_:
			return "Thường"


func get_icon(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id]
	if CUSTOM_ICON_PATHS.has(item_id):
		var cpath: String = str(CUSTOM_ICON_PATHS[item_id])
		var ctex: Texture2D = null
		if ResourceLoader.exists(cpath):
			ctex = load(cpath) as Texture2D
		if ctex == null:
			var abs_p: String = ProjectSettings.globalize_path(cpath)
			if FileAccess.file_exists(abs_p):
				var ci := Image.load_from_file(abs_p)
				if ci != null and ci.get_width() > 0:
					ctex = ImageTexture.create_from_image(ci)
		if ctex != null:
			_icon_cache[item_id] = ctex
			return ctex
	_ensure_sheet_texture()
	var idx: int = ITEM_ORDER.find(item_id)
	if idx < 0 or _sheet_texture == null:
		return null
	var cols: int = 4
	var rows: int = 3
	var tex_w: int = _sheet_texture.get_width()
	var tex_h: int = _sheet_texture.get_height()
	var cell_w: int = int(float(tex_w) / float(cols))
	var cell_h: int = int(float(tex_h) / float(rows))
	var cx: int = idx % cols
	var cy: int = int(float(idx) / float(cols))
	var at := AtlasTexture.new()
	at.atlas = _sheet_texture
	at.region = Rect2i(cx * cell_w, cy * cell_h, cell_w, cell_h)
	_icon_cache[item_id] = at
	return at


func _ensure_sheet_texture() -> void:
	if _sheet_texture != null:
		return
	var path: String = "res://assets/dark_sheets/sheet_loot_items_4x3.png"
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			img = tex.get_image()
	if img == null or img.get_width() <= 0:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# Resize về kích thước pixel art gọn (256x192, mỗi ô 64x64) TRƯỚC khi duyệt pixel để mượt 60fps Android
	if img.get_width() > 256 or img.get_height() > 192:
		img.resize(256, 192, Image.INTERPOLATE_NEAREST)
	_strip_watermark_corner(img)
	_make_black_transparent(img)
	_sheet_texture = ImageTexture.create_from_image(img)


func _strip_watermark_corner(img: Image) -> void:
	# Xóa vùng góc dưới-phải (watermark) bằng cách làm trong suốt
	var w: int = img.get_width()
	var h: int = img.get_height()
	# vùng watermark thường nhỏ ở góc; xóa hình chữ nhật an toàn góc dưới-phải
	var cut_w: int = int(float(w) * 0.10)
	var cut_h: int = int(float(h) * 0.12)
	if cut_w < 24:
		cut_w = 24
	if cut_h < 24:
		cut_h = 24
	for y in range(h - cut_h, h):
		for x in range(w - cut_w, w):
			var c: Color = img.get_pixel(x, y)
			# Xóa pixel không trong suốt ở góc này (watermark)
			if c.a > 0.01:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))


func _make_black_transparent(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.r <= 0.035 and c.g <= 0.035 and c.b <= 0.035:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				# khử viền đen nhẹ
				if c.r < 0.08 and c.g < 0.08 and c.b < 0.08 and c.a > 0.0:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))


func add_item(item_id: String, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	if not ITEM_DEFS.has(item_id):
		return 0
	# Túi xu: tự cộng Moli ngay khi nhặt
	if item_id == "coin_pouch":
		var total_moli: int = 0
		for i in range(amount):
			total_moli += randi_range(15, 25)
		GameState.add_moli(total_moli)
		item_picked.emit(item_id, amount)
		inventory_changed.emit()
		play_pickup_sfx()
		return amount

	var remaining: int = amount
	# Cộng dồn vào ô đang có
	for i in range(slots.size()):
		var s = slots[i]
		if s != null and str(s.get("id", "")) == item_id:
			var cur: int = int(s.get("count", 0))
			var can_add: int = mini(MAX_STACK - cur, remaining)
			if can_add > 0:
				s["count"] = cur + can_add
				remaining -= can_add
				if remaining <= 0:
					break
	# Đặt vào ô trống
	if remaining > 0:
		for i in range(slots.size()):
			if slots[i] == null:
				var put: int = mini(MAX_STACK, remaining)
				slots[i] = {"id": item_id, "count": put}
				remaining -= put
				if remaining <= 0:
					break
	var added: int = amount - remaining
	if added > 0:
		has_new_item = true
		item_picked.emit(item_id, added)
		inventory_changed.emit()
		play_pickup_sfx()
		save_inventory()
	return added


func remove_item(item_id: String, amount: int = 1) -> int:
	var remaining: int = amount
	for i in range(slots.size()):
		var s = slots[i]
		if s != null and str(s.get("id", "")) == item_id:
			var cur: int = int(s.get("count", 0))
			var take: int = mini(cur, remaining)
			cur -= take
			remaining -= take
			if cur <= 0:
				slots[i] = null
			else:
				s["count"] = cur
			if remaining <= 0:
				break
	var removed: int = amount - remaining
	if removed > 0:
		inventory_changed.emit()
		save_inventory()
	return removed


func use_item_at(slot_index: int, player: Node) -> bool:
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var s = slots[slot_index]
	if s == null:
		return false
	var item_id: String = str(s.get("id", ""))
	var def: Dictionary = get_item_def(item_id)
	if def.is_empty():
		return false
	if str(def.get("type", "")) != "consumable":
		return false

	var used: bool = false
	if item_id == "coin_pouch":
		var moli_gain: int = randi_range(15, 25)
		GameState.add_moli(moli_gain)
		GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -40), "+%d Moli" % moli_gain, Color(1.0, 0.9, 0.35), true)
		used = true
	elif def.has("heal_hp"):
		var heal: int = int(def.get("heal_hp", 0))
		if player != null and is_instance_valid(player) and player.has_method("heal_hp_flat"):
			used = player.heal_hp_flat(heal)
		elif player != null and is_instance_valid(player):
			# fallback: heal manually
			var max_hp_v: int = int(player.get("MAX_HP")) if player.get("MAX_HP") != null else 100
			var cur_hp: int = int(player.get("hp"))
			if cur_hp >= max_hp_v:
				GameState.status_message.emit("Máu đã đầy rồi.")
				return false
			var new_hp: int = mini(max_hp_v, cur_hp + heal)
			player.set("hp", new_hp)
			if player.has_method("_emit_hud_stats"):
				player.call("_emit_hud_stats")
			GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -38), "+%d HP" % (new_hp - cur_hp), Color(0.45, 1.0, 0.55), true)
			used = true
	elif def.has("heal_energy"):
		var e: float = float(def.get("heal_energy", 0.0))
		if player != null and is_instance_valid(player):
			var max_e: float = float(player.get("MAX_ENERGY")) if player.get("MAX_ENERGY") != null else 50.0
			var cur_e: float = float(player.get("energy"))
			if cur_e >= max_e - 0.01:
				GameState.status_message.emit("Tinh lực đã đầy rồi.")
				return false
			var new_e: float = minf(max_e, cur_e + e)
			player.set("energy", new_e)
			if player.has_method("_emit_hud_stats"):
				player.call("_emit_hud_stats")
			GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -38), "+%d Năng lượng" % int(round(new_e - cur_e)), Color(0.45, 0.95, 1.0), true)
			used = true
	elif str(def.get("buff", "")) == "antidote":
		var heal_a: int = int(def.get("heal_hp", 15))
		if player != null and is_instance_valid(player):
			if player.has_method("clear_debuffs"):
				player.call("clear_debuffs")
			if player.has_method("heal_hp_flat"):
				player.call("heal_hp_flat", heal_a)
			GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -42), "Đã giải độc!", Color(0.55, 1.0, 0.65), true)
			used = true
	elif str(def.get("buff", "")) == "void_resist":
		var dur_v: float = float(def.get("buff_duration", 30.0))
		if player != null and is_instance_valid(player):
			if player.has_method("apply_void_resist"):
				player.call("apply_void_resist", dur_v)
			else:
				GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -42), "Kháng Hư Vô!", Color(0.82, 0.56, 1.0), true)
			used = true
	elif str(def.get("buff", "")) == "sword_damage":
		if player != null and is_instance_valid(player) and player.has_method("apply_sword_buff"):
			player.apply_sword_buff(float(def.get("buff_mul", 1.25)), float(def.get("buff_duration", 20.0)))
			used = true
		elif player != null and is_instance_valid(player):
			# fallback: set property
			player.set("sword_damage_mul", float(def.get("buff_mul", 1.25)))
			player.set("sword_buff_timer", float(def.get("buff_duration", 20.0)))
			GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -38), "Kiếm sắc hơn!", Color(1.0, 0.85, 0.35), true)
			used = true

	if used:
		var cur: int = int(s.get("count", 0)) - 1
		if cur <= 0:
			slots[slot_index] = null
		else:
			s["count"] = cur
		inventory_changed.emit()
		save_inventory()
	return used


func drop_one(slot_index: int, player: Node) -> bool:
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var s = slots[slot_index]
	if s == null:
		return false
	var item_id: String = str(s.get("id", ""))
	# Bỏ 1: chỉ giảm trong balo (không rơi lại ra đất để tránh spam)
	var cur: int = int(s.get("count", 0)) - 1
	if cur <= 0:
		slots[slot_index] = null
	else:
		s["count"] = cur
	if player != null and is_instance_valid(player):
		GameState.spawn_floating_text(player.get_parent(), player.global_position + Vector2(0, -40), "Đã bỏ 1 %s" % get_item_name(item_id), Color(0.8, 0.8, 0.8))
	inventory_changed.emit()
	save_inventory()
	return true


func count_item(item_id: String) -> int:
	var total: int = 0
	for s in slots:
		if s != null and str(s.get("id", "")) == item_id:
			total += int(s.get("count", 0))
	return total


func reset_inventory() -> void:
	_init_empty_slots()
	has_new_item = false
	_save_inventory_to_cfg(true)
	inventory_changed.emit()


func mark_seen() -> void:
	if has_new_item:
		has_new_item = false
		inventory_changed.emit()


func save_inventory() -> void:
	_save_inventory_to_cfg(false)


func _save_inventory_to_cfg(clear_only: bool) -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	# clear old
	if cfg.has_section("inventory"):
		cfg.erase_section("inventory")
	if clear_only:
		cfg.save(SAVE_PATH)
		return
	for i in range(slots.size()):
		var s = slots[i]
		if s != null:
			cfg.set_value("inventory", "slot_%d_id" % i, str(s.get("id", "")))
			cfg.set_value("inventory", "slot_%d_count" % i, int(s.get("count", 0)))
	cfg.save(SAVE_PATH)


func _load_inventory() -> void:
	_init_empty_slots()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if not cfg.has_section("inventory"):
		return
	for i in range(MAX_SLOTS):
		var id_v: String = str(cfg.get_value("inventory", "slot_%d_id" % i, ""))
		var ct: int = int(cfg.get_value("inventory", "slot_%d_count" % i, 0))
		if id_v != "" and ct > 0 and ITEM_DEFS.has(id_v):
			slots[i] = {"id": id_v, "count": clampi(ct, 1, MAX_STACK)}
	inventory_changed.emit()


func play_pickup_sfx() -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "loot_pickup")
		return
	if _ting_player == null or not is_instance_valid(_ting_player):
		return
	if not GameState.sound_enabled:
		return
	_ting_player.play()


func _setup_ting_player() -> void:
	_ting_player = AudioStreamPlayer.new()
	_ting_player.name = "TingPlayer"
	_ting_player.volume_db = -8.0
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var dur: float = 0.12
	var count: int = int(22050.0 * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / 22050.0
		var env: float = exp(-t * 34.0)
		var s: float = sin(TAU * 1760.0 * t) * 0.55 + sin(TAU * 2637.0 * t) * 0.28
		var pcm: int = clampi(int(s * env * 12000.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	wav.data = data
	_ting_player.stream = wav
	add_child(_ting_player)


func spawn_loot_drop(parent: Node, world_pos: Vector2, item_id: String, amount: int = 1) -> Node:
	if parent == null or not is_instance_valid(parent):
		return null
	if not ITEM_DEFS.has(item_id):
		return null
	var scene := load(LOOT_SCENE_PATH) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	node.global_position = world_pos
	parent.add_child(node)
	if node.has_method("setup"):
		node.call("setup", item_id, amount)
	return node


func spawn_loot_burst(parent: Node, world_pos: Vector2, drops: Array) -> void:
	# drops: Array of {"id":String,"count":int,"chance":float}
	for d in drops:
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var chance: float = float(d.get("chance", 1.0))
		if randf() > chance:
			continue
		var item_id: String = str(d.get("id", ""))
		var count: int = int(d.get("count", 1))
		if item_id == "" or count <= 0:
			continue
		for i in range(count):
			var n := spawn_loot_drop(parent, world_pos + Vector2(randf_range(-8.0, 8.0), randf_range(-4.0, 2.0)), item_id, 1)
			if n != null and n.has_method("launch"):
				n.call("launch", Vector2(randf_range(-72.0, 72.0), randf_range(-175.0, -120.0)))
