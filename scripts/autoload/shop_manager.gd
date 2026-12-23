extends Node

signal showcase_changed()
signal stock_changed()
signal upgrades_changed()
signal day_phase_changed(phase: int)

const SAVE_PATH: String = "user://save.cfg"
const SHOWCASE_SIZE: int = 4

# 6 bình thuốc trên Bàn Bán Thuốc (cắt từ sheet_shop_npcs.png 3x2)
const SHOP_POTIONS: Array[Dictionary] = [
	{
		"id": "small_hp_potion",
		"name": "Bình Máu Nhỏ",
		"buy_price": 22,
		"restock_max": 6,
		"effect": "+35 HP (nút Thuốc nhanh)",
		"icon": "res://assets/pixel16/hub/potions/small_hp_potion.png",
	},
	{
		"id": "large_hp_potion",
		"name": "Bình Máu Lớn",
		"buy_price": 48,
		"restock_max": 4,
		"effect": "+80 HP (dùng trong Balo)",
		"icon": "res://assets/pixel16/hub/potions/large_hp_potion.png",
	},
	{
		"id": "energy_potion",
		"name": "Thuốc Năng Lượng",
		"buy_price": 28,
		"restock_max": 5,
		"effect": "+50 Năng lượng",
		"icon": "res://assets/pixel16/hub/potions/energy_potion.png",
	},
	{
		"id": "atk_potion",
		"name": "Thuốc Tăng Công",
		"buy_price": 42,
		"restock_max": 3,
		"effect": "+30% Sát thương kiếm (25s)",
		"icon": "res://assets/pixel16/hub/potions/atk_potion.png",
	},
	{
		"id": "antidote_potion",
		"name": "Thuốc Giải Độc",
		"buy_price": 24,
		"restock_max": 4,
		"effect": "Giải độc & +15 HP",
		"icon": "res://assets/pixel16/hub/potions/antidote_potion.png",
	},
	{
		"id": "void_resist_potion",
		"name": "Thuốc Kháng Hư Vô",
		"buy_price": 62,
		"restock_max": 3,
		"effect": "Giảm 35% sát thương (30s)",
		"icon": "res://assets/pixel16/hub/potions/void_resist_potion.png",
	},
]

# 6 món nâng cấp Quán Thuốc (cắt từ vfx_day_night_cycle_4f.png 3x2)
const SHOP_UPGRADES: Array[Dictionary] = [
	{
		"id": "chandelier",
		"name": "Đèn Chùm Nến Vàng",
		"price": 65,
		"sell_bonus": 0.05,
		"rare_bonus": 0.05,
		"desc": "Thắp sáng ấm áp: +5% giá bán, +5% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/chandelier_icon.png",
	},
	{
		"id": "herb_cabinet",
		"name": "Tủ Thuốc Gỗ Lớn",
		"price": 85,
		"sell_bonus": 0.06,
		"rare_bonus": 0.05,
		"desc": "Quán thêm uy tín: +6% giá bán, +5% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/herb_cabinet_icon.png",
	},
	{
		"id": "royal_rug",
		"name": "Thảm Quý Tộc Đỏ",
		"price": 100,
		"sell_bonus": 0.07,
		"rare_bonus": 0.08,
		"desc": "Hút khách giàu có: +7% giá bán, +8% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/royal_rug_icon.png",
	},
	{
		"id": "alchemy_set",
		"name": "Bộ Chưng Cất Giả Kim",
		"price": 120,
		"sell_bonus": 0.08,
		"rare_bonus": 0.06,
		"desc": "Dược phẩm tinh khiết: +8% giá bán, +6% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/alchemy_set_icon.png",
	},
	{
		"id": "luxury_bed",
		"name": "Giường Lụa Hoàng Gia",
		"price": 135,
		"sell_bonus": 0.06,
		"rare_bonus": 0.07,
		"desc": "Nghỉ ngơi sung sức: +6% giá bán, +7% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/luxury_bed_icon.png",
	},
	{
		"id": "golden_sign",
		"name": "Biển Hiệu Bình Vàng",
		"price": 160,
		"sell_bonus": 0.10,
		"rare_bonus": 0.10,
		"desc": "Danh tiếng vang xa: +10% giá bán, +10% khách hiếm.",
		"icon": "res://assets/pixel16/shop/upgrades/golden_sign_icon.png",
	},
]

const TRADE_MATERIAL_POOL: Array[String] = [
	"sun_flower", "frost_herb", "scorpion_tail", "amber_ore", "desert_root", "void_cluster",
]

var shop_open: bool = true
var showcase_items: Array = [null, null, null, null]
var potion_stock: Dictionary = {}
var owned_upgrades: Array[String] = []
var total_sales: int = 0
var shop_day: int = 1
var day_phase: int = 0 # 0=Sáng, 1=Hoàng Hôn, 2=Đêm, 3=Bình Minh
var time_of_day: int = 0 # đồng bộ với day_phase
var _save_loaded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_defaults()
	load_shop()


func _init_defaults() -> void:
	showcase_items = [null, null, null, null]
	potion_stock.clear()
	for p in SHOP_POTIONS:
		potion_stock[str(p["id"])] = int(p["restock_max"])
	owned_upgrades.clear()
	total_sales = 0
	shop_day = 1
	day_phase = 0
	time_of_day = 0
	shop_open = true


func get_potion_def(potion_id: String) -> Dictionary:
	for p in SHOP_POTIONS:
		if str(p["id"]) == potion_id:
			return p
	return {}


func get_upgrade_def(upgrade_id: String) -> Dictionary:
	for u in SHOP_UPGRADES:
		if str(u["id"]) == upgrade_id:
			return u
	return {}


func get_potion_stock(potion_id: String) -> int:
	return maxi(0, int(potion_stock.get(potion_id, 0)))


func has_upgrade(upgrade_id: String) -> bool:
	return owned_upgrades.has(upgrade_id)


func get_sell_bonus_multiplier() -> float:
	var bonus: float = 0.0
	for uid in owned_upgrades:
		var u: Dictionary = get_upgrade_def(uid)
		bonus += float(u.get("sell_bonus", 0.0))
	return 1.0 + bonus


func get_rare_customer_chance() -> float:
	var chance: float = 0.24
	for uid in owned_upgrades:
		var u: Dictionary = get_upgrade_def(uid)
		chance += float(u.get("rare_bonus", 0.0))
	return clampf(chance, 0.15, 0.80)


func get_suggested_price(item_id: String) -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 10
	var def: Dictionary = inv.call("get_item_def", item_id)
	var base: int = maxi(5, int(def.get("price", 10)))
	var mul: float = get_sell_bonus_multiplier()
	return maxi(5, int(round(float(base) * mul)))


func get_filled_showcase_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(mini(SHOWCASE_SIZE, showcase_items.size())):
		if showcase_items[i] != null and typeof(showcase_items[i]) == TYPE_DICTIONARY:
			out.append(i)
	return out


func has_any_goods() -> bool:
	if not get_filled_showcase_indices().is_empty():
		return true
	for p in SHOP_POTIONS:
		if get_potion_stock(str(p["id"])) > 0:
			return true
	return false


func place_on_showcase(inv_slot_idx: int, showcase_idx: int, custom_price: int = -1) -> bool:
	if showcase_idx < 0 or showcase_idx >= SHOWCASE_SIZE:
		return false
	if showcase_items[showcase_idx] != null:
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	if inv_slot_idx < 0 or inv_slot_idx >= inv.slots.size():
		return false
	var slot_data = inv.slots[inv_slot_idx]
	if slot_data == null or typeof(slot_data) != TYPE_DICTIONARY:
		return false
	var item_id: String = str(slot_data.get("id", ""))
	if item_id == "" or item_id == "coin_pouch":
		return false
	var removed: int = int(inv.call("remove_item", item_id, 1))
	if removed <= 0:
		return false
	var price: int = custom_price if custom_price > 0 else get_suggested_price(item_id)
	showcase_items[showcase_idx] = {"item_id": item_id, "price": maxi(1, price)}
	showcase_changed.emit()
	save_shop()
	return true


func remove_from_showcase(showcase_idx: int) -> bool:
	if showcase_idx < 0 or showcase_idx >= SHOWCASE_SIZE:
		return false
	var entry = showcase_items[showcase_idx]
	if entry == null or typeof(entry) != TYPE_DICTIONARY:
		return false
	var item_id: String = str(entry.get("item_id", ""))
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	var added: int = int(inv.call("add_item", item_id, 1))
	if added <= 0:
		return false
	showcase_items[showcase_idx] = null
	showcase_changed.emit()
	save_shop()
	return true


func set_showcase_price(showcase_idx: int, new_price: int) -> bool:
	if showcase_idx < 0 or showcase_idx >= SHOWCASE_SIZE:
		return false
	var entry = showcase_items[showcase_idx]
	if entry == null or typeof(entry) != TYPE_DICTIONARY:
		return false
	entry["price"] = maxi(1, new_price)
	showcase_items[showcase_idx] = entry
	showcase_changed.emit()
	save_shop()
	return true


func sell_showcase_item(showcase_idx: int, sale_price: int) -> bool:
	if showcase_idx < 0 or showcase_idx >= SHOWCASE_SIZE:
		return false
	var entry = showcase_items[showcase_idx]
	if entry == null or typeof(entry) != TYPE_DICTIONARY:
		return false
	showcase_items[showcase_idx] = null
	total_sales += 1
	GameState.add_moli(maxi(1, sale_price))
	advance_day_phase_if_needed()
	showcase_changed.emit()
	save_shop()
	return true


func trade_showcase_item(showcase_idx: int, reward_item_id: String, reward_count: int = 1) -> bool:
	if showcase_idx < 0 or showcase_idx >= SHOWCASE_SIZE:
		return false
	var entry = showcase_items[showcase_idx]
	if entry == null or typeof(entry) != TYPE_DICTIONARY:
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	var added: int = int(inv.call("add_item", reward_item_id, reward_count))
	if added <= 0:
		return false
	showcase_items[showcase_idx] = null
	total_sales += 1
	advance_day_phase_if_needed()
	showcase_changed.emit()
	save_shop()
	return true


func buy_potion(potion_id: String) -> bool:
	var def: Dictionary = get_potion_def(potion_id)
	if def.is_empty():
		return false
	var cur_stock: int = get_potion_stock(potion_id)
	if cur_stock <= 0:
		return false
	var price: int = int(def.get("buy_price", 20))
	if GameState.moli < price:
		return false
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	var added: int = int(inv.call("add_item", potion_id, 1))
	if added <= 0:
		return false
	if not GameState.spend_moli(price):
		inv.call("remove_item", potion_id, 1)
		return false
	potion_stock[potion_id] = cur_stock - 1
	stock_changed.emit()
	save_shop()
	return true


func sell_potion_direct_to_customer(potion_id: String, sale_price: int) -> bool:
	var cur_stock: int = get_potion_stock(potion_id)
	if cur_stock <= 0:
		return false
	potion_stock[potion_id] = cur_stock - 1
	total_sales += 1
	GameState.add_moli(maxi(1, sale_price))
	advance_day_phase_if_needed()
	stock_changed.emit()
	save_shop()
	return true


func get_player_hp_potion_count() -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	return int(inv.call("count_item", "small_hp_potion"))


func consume_hp_potion() -> bool:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return false
	return int(inv.call("remove_item", "small_hp_potion", 1)) > 0


func buy_upgrade(upgrade_id: String) -> bool:
	if owned_upgrades.has(upgrade_id):
		return false
	var def: Dictionary = get_upgrade_def(upgrade_id)
	if def.is_empty():
		return false
	var price: int = int(def.get("price", 100))
	if not GameState.spend_moli(price):
		return false
	owned_upgrades.append(upgrade_id)
	upgrades_changed.emit()
	save_shop()
	return true


func restock_daily() -> void:
	for p in SHOP_POTIONS:
		potion_stock[str(p["id"])] = int(p["restock_max"])
	shop_day += 1
	day_phase = (day_phase + 1) % 4
	time_of_day = day_phase
	day_phase_changed.emit(day_phase)
	stock_changed.emit()
	save_shop()


func set_morning_after_dream() -> void:
	for p in SHOP_POTIONS:
		potion_stock[str(p["id"])] = int(p["restock_max"])
	day_phase = 0
	time_of_day = 0
	day_phase_changed.emit(day_phase)
	stock_changed.emit()
	save_shop()


func advance_day_phase_if_needed() -> void:
	if total_sales % 2 == 0:
		day_phase = (day_phase + 1) % 4
		time_of_day = day_phase
		day_phase_changed.emit(day_phase)


func reset_shop() -> void:
	_init_defaults()
	save_shop()
	showcase_changed.emit()
	stock_changed.emit()
	upgrades_changed.emit()
	day_phase_changed.emit(day_phase)


func save_shop() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	if cfg.has_section("shop"):
		cfg.erase_section("shop")
	cfg.set_value("shop", "shop_open", shop_open)
	cfg.set_value("shop", "total_sales", total_sales)
	cfg.set_value("shop", "shop_day", shop_day)
	cfg.set_value("shop", "day_phase", day_phase)
	cfg.set_value("shop", "time_of_day", time_of_day)
	cfg.set_value("shop", "owned_upgrades", owned_upgrades)
	for i in range(SHOWCASE_SIZE):
		var entry = showcase_items[i] if i < showcase_items.size() else null
		if entry != null and typeof(entry) == TYPE_DICTIONARY:
			cfg.set_value("shop", "sc_%d_id" % i, str(entry.get("item_id", "")))
			cfg.set_value("shop", "sc_%d_price" % i, int(entry.get("price", 10)))
	for p in SHOP_POTIONS:
		var pid: String = str(p["id"])
		cfg.set_value("shop", "stock_%s" % pid, get_potion_stock(pid))
	cfg.save(SAVE_PATH)


func load_shop() -> void:
	if _save_loaded:
		return
	_save_loaded = true
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not cfg.has_section("shop"):
		return
	shop_open = bool(cfg.get_value("shop", "shop_open", true))
	total_sales = maxi(0, int(cfg.get_value("shop", "total_sales", 0)))
	shop_day = maxi(1, int(cfg.get_value("shop", "shop_day", 1)))
	day_phase = posmod(int(cfg.get_value("shop", "day_phase", cfg.get_value("shop", "time_of_day", 0))), 4)
	time_of_day = day_phase
	var raw_upgs = cfg.get_value("shop", "owned_upgrades", [])
	owned_upgrades.clear()
	if raw_upgs is Array:
		for u in raw_upgs:
			var uid: String = str(u)
			if not get_upgrade_def(uid).is_empty() and not owned_upgrades.has(uid):
				owned_upgrades.append(uid)
	showcase_items = [null, null, null, null]
	for i in range(SHOWCASE_SIZE):
		var sid: String = str(cfg.get_value("shop", "sc_%d_id" % i, ""))
		var spr: int = int(cfg.get_value("shop", "sc_%d_price" % i, 0))
		if sid != "" and spr > 0:
			showcase_items[i] = {"item_id": sid, "price": spr}
	for p in SHOP_POTIONS:
		var pid: String = str(p["id"])
		var def_max: int = int(p["restock_max"])
		potion_stock[pid] = clampi(int(cfg.get_value("shop", "stock_%s" % pid, def_max)), 0, def_max)
	showcase_changed.emit()
	stock_changed.emit()
	upgrades_changed.emit()
	day_phase_changed.emit(day_phase)
