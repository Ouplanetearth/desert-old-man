extends Control

signal closed()
signal potion_bought(potion_id: String)
signal customer_action_chosen(action: String)
signal upgrade_bought(upgrade_id: String)

const PANEL_PATH: String = "res://assets/pixel16/shop/ui_shop_trade_panel.png"
const PANEL_W: float = 300.0
const PANEL_H: float = 190.0
const FONT_PATH: String = "res://assets/fonts/VT323-Regular.ttf"

var _mode: String = "" # "showcase", "potions", "upgrades", "customer"
var _dim: ColorRect = null
var _panel: Panel = null
var _title_lbl: Label = null
var _gold_lbl: Label = null
var _left_box: Control = null
var _right_box: Control = null
var _status_lbl: Label = null
var _tab_row: HBoxContainer = null
var _tab_btns: Dictionary = {}
var _pixel_font: Font = null

var _selected_inv_idx: int = -1
var _selected_sc_idx: int = 0
var _selected_price: int = 10
var _active_customer: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if ResourceLoader.exists(FONT_PATH):
		_pixel_font = load(FONT_PATH) as Font
	_build_base()
	_center_panel()
	GameState.apply_decorative_mouse_ignore(self)
	get_viewport().size_changed.connect(_center_panel)
	if GameState.has_signal("moli_changed") and not GameState.moli_changed.is_connected(_on_moli_changed):
		GameState.moli_changed.connect(_on_moli_changed)


func _exit_tree() -> void:
	if GameState.moli_changed.is_connected(_on_moli_changed):
		GameState.moli_changed.disconnect(_on_moli_changed)
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_center_panel):
		vp.size_changed.disconnect(_center_panel)


func _center_panel() -> void:
	if _panel == null:
		return
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_panel.size = Vector2(PANEL_W, PANEL_H)
	_panel.position = (get_viewport().get_visible_rect().size - _panel.size) * 0.5


func _on_moli_changed(_val: int) -> void:
	if _gold_lbl != null:
		_gold_lbl.text = "Vàng: %d" % GameState.moli


func _build_base() -> void:
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.015, 0.03, 0.64)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	# Khung chính 300x190 căn chính giữa pixel trực tiếp trong CanvasLayer
	_panel = Panel.new()
	_panel.name = "TradeModalPanel"
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_panel.size = Vector2(PANEL_W, PANEL_H)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.11, 0.08, 0.08, 0.97)
	psb.border_color = Color(0.84, 0.66, 0.34, 1.0)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(3)
	_panel.add_theme_stylebox_override("panel", psb)
	add_child(_panel)

	var ptex := _load_tex(PANEL_PATH)
	if ptex != null:
		var bg := TextureRect.new()
		bg.texture = ptex
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.modulate = Color(1.0, 1.0, 1.0, 0.24)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(bg)

	# Thanh tiêu đề gọn trong 300x190
	_title_lbl = _make_label("", Vector2(10, 5), Vector2(158, 16), 10, Color(1.0, 0.92, 0.56))
	_panel.add_child(_title_lbl)

	_gold_lbl = _make_label("Vàng: 0", Vector2(168, 6), Vector2(96, 15), 9, Color(1.0, 0.86, 0.34), HORIZONTAL_ALIGNMENT_RIGHT)
	_panel.add_child(_gold_lbl)

	# Nút đóng "X" rõ ràng góc trên phải BÊN TRONG panel
	var close_btn := _make_btn("X", Vector2(PANEL_W - 25, 4), Vector2(20, 17), Color(0.62, 0.18, 0.16), 9)
	close_btn.name = "CloseButton"
	close_btn.pressed.connect(close_panel)
	_panel.add_child(close_btn)

	# Thanh tab rõ ràng ngay dưới tiêu đề (THUỐC / NÂNG CẤP / TỦ)
	_tab_row = HBoxContainer.new()
	_tab_row.position = Vector2(8, 23)
	_tab_row.size = Vector2(PANEL_W - 16, 17)
	_tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_row.add_theme_constant_override("separation", 5)
	_panel.add_child(_tab_row)

	var b_pt := _make_btn("THUỐC", Vector2.ZERO, Vector2(84, 16), Color(0.20, 0.38, 0.22), 8)
	b_pt.custom_minimum_size = Vector2(84, 16)
	b_pt.pressed.connect(open_potions)
	_tab_row.add_child(b_pt)
	_tab_btns["potions"] = b_pt

	var b_up := _make_btn("NÂNG CẤP", Vector2.ZERO, Vector2(84, 16), Color(0.32, 0.22, 0.38), 8)
	b_up.custom_minimum_size = Vector2(84, 16)
	b_up.pressed.connect(open_upgrades)
	_tab_row.add_child(b_up)
	_tab_btns["upgrades"] = b_up

	var b_sc := _make_btn("TỦ BÀY", Vector2.ZERO, Vector2(84, 16), Color(0.36, 0.26, 0.16), 8)
	b_sc.custom_minimum_size = Vector2(84, 16)
	b_sc.pressed.connect(open_showcase)
	_tab_row.add_child(b_sc)
	_tab_btns["showcase"] = b_sc

	# Hai cột nội dung cân đối bên trong 300x190 (138 + 6 + 138 = 282px)
	_left_box = Control.new()
	_left_box.position = Vector2(9, 43)
	_left_box.size = Vector2(138, 128)
	_panel.add_child(_left_box)

	_right_box = Control.new()
	_right_box.position = Vector2(153, 43)
	_right_box.size = Vector2(138, 128)
	_panel.add_child(_right_box)

	_status_lbl = _make_label("", Vector2(10, 172), Vector2(PANEL_W - 20, 14), 8, Color(0.96, 0.88, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
	_panel.add_child(_status_lbl)


func open_showcase() -> void:
	_mode = "showcase"
	_selected_inv_idx = _find_first_displayable_inv_slot()
	_selected_price = _compute_inv_suggested(_selected_inv_idx)
	_show_panel("TỦ TRƯNG BÀY")
	_rebuild_showcase()


func open_potions() -> void:
	_mode = "potions"
	_show_panel("QUẦY THUỐC")
	_rebuild_potions()


func open_upgrades() -> void:
	_mode = "upgrades"
	_show_panel("NÂNG CẤP")
	_rebuild_upgrades()


func open_customer_trade(customer: Node) -> void:
	_active_customer = customer
	_mode = "customer"
	_show_panel("KHÁCH HÀNG")
	_rebuild_customer()


func open_market_merchant() -> void:
	_mode = "merchant"
	_show_panel("THƯƠNG BUÔN SA MẠC")
	_rebuild_market_merchant()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_customer = null
	_play_sfx("ui_click")
	closed.emit()


func refresh_current() -> void:
	if not visible:
		return
	_gold_lbl.text = "Vàng: %d" % GameState.moli
	match _mode:
		"showcase":
			_rebuild_showcase()
		"potions":
			_rebuild_potions()
		"upgrades":
			_rebuild_upgrades()
		"customer":
			_rebuild_customer()
		"merchant":
			_rebuild_market_merchant()


func _show_panel(title: String) -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_center_panel()
	_title_lbl.text = title
	_gold_lbl.text = "Vàng: %d" % GameState.moli
	_status_lbl.text = ""
	var is_merchant: bool = (_mode == "merchant")
	if _tab_row != null:
		_tab_row.visible = not is_merchant
	if _left_box != null and _right_box != null:
		var box_y: float = 28.0 if is_merchant else 43.0
		var box_h: float = 142.0 if is_merchant else 128.0
		_left_box.position = Vector2(9, box_y)
		_left_box.size = Vector2(138, box_h)
		_right_box.position = Vector2(153, box_y)
		_right_box.size = Vector2(138, box_h)
	for k in _tab_btns.keys():
		var b: Button = _tab_btns[k]
		if b != null:
			b.modulate = Color(1.0, 1.0, 1.0, 1.0) if k == _mode else Color(0.75, 0.72, 0.68, 0.85)
	_play_sfx("ui_click")


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _find_first_displayable_inv_slot() -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return -1
	for i in range(inv.slots.size()):
		var s = inv.slots[i]
		if s != null and str(s.get("id", "")) != "coin_pouch":
			return i
	return -1


func _compute_inv_suggested(inv_idx: int) -> int:
	var inv := get_node_or_null("/root/InventoryManager")
	var shop := get_node_or_null("/root/ShopManager")
	if inv == null or shop == null or inv_idx < 0 or inv_idx >= inv.slots.size():
		return 10
	var s = inv.slots[inv_idx]
	if s == null:
		return 10
	return int(shop.call("get_suggested_price", str(s.get("id", ""))))


func _rebuild_showcase() -> void:
	_clear_children(_left_box)
	_clear_children(_right_box)
	var inv := get_node_or_null("/root/InventoryManager")
	var shop := get_node_or_null("/root/ShopManager")
	if inv == null or shop == null:
		return

	_left_box.add_child(_make_label("Balo (12 ô)", Vector2(0, 0), Vector2(136, 12), 8, Color(0.95, 0.88, 0.65)))
	var cell: float = 31.0
	var gap: float = 4.0
	for r in range(3):
		for c in range(4):
			var idx: int = r * 4 + c
			var s = inv.slots[idx]
			var btn := _make_slot_btn(Vector2(c * (cell + gap), 16.0 + r * (cell + gap)), Vector2(cell, cell), idx == _selected_inv_idx)
			var cap_idx := idx
			btn.pressed.connect(func() -> void:
				_selected_inv_idx = cap_idx
				_selected_price = _compute_inv_suggested(cap_idx)
				_play_sfx("ui_click")
				_rebuild_showcase()
			)
			_left_box.add_child(btn)
			if s != null:
				var iid: String = str(s.get("id", ""))
				var icon := TextureRect.new()
				icon.texture = inv.call("get_icon", iid)
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.position = Vector2(3, 3)
				icon.size = Vector2(cell - 6, cell - 6)
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				btn.add_child(icon)
				var cnt: int = int(s.get("count", 0))
				if cnt > 1:
					var cl := _make_label("x%d" % cnt, Vector2(1, cell - 12), Vector2(cell - 4, 11), 7, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
					cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
					btn.add_child(cl)

	_right_box.add_child(_make_label("Tủ Bày (4 ô)", Vector2(0, 0), Vector2(136, 12), 8, Color(1.0, 0.85, 0.55)))
	for i in range(4):
		var sc_btn := _make_slot_btn(Vector2(i * 35.0, 15.0), Vector2(32, 32), i == _selected_sc_idx)
		var cap_sc := i
		sc_btn.pressed.connect(func() -> void:
			_selected_sc_idx = cap_sc
			_play_sfx("ui_click")
			_rebuild_showcase()
		)
		_right_box.add_child(sc_btn)
		var entry = shop.showcase_items[i]
		if entry != null and typeof(entry) == TYPE_DICTIONARY:
			var sid: String = str(entry.get("item_id", ""))
			var icon2 := TextureRect.new()
			icon2.texture = inv.call("get_icon", sid)
			icon2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon2.position = Vector2(4, 2)
			icon2.size = Vector2(26, 22)
			icon2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sc_btn.add_child(icon2)
			var pl := _make_label("%dg" % int(entry.get("price", 0)), Vector2(0, 22), Vector2(34, 10), 6, Color(1.0, 0.90, 0.35), HORIZONTAL_ALIGNMENT_CENTER)
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sc_btn.add_child(pl)

	var sel_entry = shop.showcase_items[_selected_sc_idx]
	if sel_entry != null and typeof(sel_entry) == TYPE_DICTIONARY:
		var sid2: String = str(sel_entry.get("item_id", ""))
		_right_box.add_child(_make_label("Ô %d: %s" % [_selected_sc_idx + 1, str(inv.call("get_item_name", sid2))], Vector2(0, 52), Vector2(136, 14), 8, Color(1.0, 0.95, 0.80)))
		_right_box.add_child(_make_label("Giá: %d Vàng" % int(sel_entry.get("price", 0)), Vector2(0, 67), Vector2(136, 13), 8, Color(1.0, 0.86, 0.34)))
		var rm_btn := _make_btn("GỠ VỀ BALO", Vector2(8, 94), Vector2(122, 22), Color(0.55, 0.25, 0.18), 8)
		rm_btn.pressed.connect(func() -> void:
			if bool(shop.call("remove_from_showcase", _selected_sc_idx)):
				_status_lbl.text = "Đã gỡ vật phẩm về Balo."
				_play_sfx("ui_click")
				_rebuild_showcase()
			else:
				_status_lbl.text = "Balo đang đầy!"
		)
		_right_box.add_child(rm_btn)
	else:
		var s_inv = inv.slots[_selected_inv_idx] if (_selected_inv_idx >= 0 and _selected_inv_idx < inv.slots.size()) else null
		if s_inv != null:
			var iid2: String = str(s_inv.get("id", ""))
			var iname: String = str(inv.call("get_item_name", iid2))
			_right_box.add_child(_make_label(iname, Vector2(0, 51), Vector2(136, 14), 8, Color(1.0, 0.95, 0.80)))
			_right_box.add_child(_make_label("Giá: %d Vàng" % _selected_price, Vector2(0, 65), Vector2(136, 13), 8, Color(1.0, 0.86, 0.34)))

			var minus_b := _make_btn("-10%", Vector2(0, 80), Vector2(42, 18), Color(0.32, 0.26, 0.22), 7)
			minus_b.pressed.connect(func() -> void:
				_selected_price = maxi(3, int(round(float(_selected_price) * 0.9)))
				_rebuild_showcase()
			)
			_right_box.add_child(minus_b)

			var rst_b := _make_btn("Gợi ý", Vector2(47, 80), Vector2(44, 18), Color(0.28, 0.34, 0.42), 7)
			rst_b.pressed.connect(func() -> void:
				_selected_price = _compute_inv_suggested(_selected_inv_idx)
				_rebuild_showcase()
			)
			_right_box.add_child(rst_b)

			var plus_b := _make_btn("+15%", Vector2(96, 80), Vector2(42, 18), Color(0.32, 0.26, 0.22), 7)
			plus_b.pressed.connect(func() -> void:
				_selected_price = int(round(float(_selected_price) * 1.15))
				_rebuild_showcase()
			)
			_right_box.add_child(plus_b)

			var put_btn := _make_btn("BÀY LÊN Ô %d" % (_selected_sc_idx + 1), Vector2(4, 102), Vector2(130, 22), Color(0.20, 0.50, 0.26), 8)
			put_btn.pressed.connect(func() -> void:
				if bool(shop.call("place_on_showcase", _selected_inv_idx, _selected_sc_idx, _selected_price)):
					_status_lbl.text = "Đã bày %s!" % iname
					_play_sfx("loot_pickup")
					_selected_inv_idx = _find_first_displayable_inv_slot()
					_selected_price = _compute_inv_suggested(_selected_inv_idx)
					_rebuild_showcase()
				else:
					_status_lbl.text = "Không thể đặt vật phẩm này!"
			)
			_right_box.add_child(put_btn)
		else:
			_right_box.add_child(_make_label("Chọn 1 món bên Balo\nđể bày lên tủ.", Vector2(0, 68), Vector2(145, 32), 8, Color(0.86, 0.82, 0.72), HORIZONTAL_ALIGNMENT_CENTER))


func _rebuild_potions() -> void:
	_clear_children(_left_box)
	_clear_children(_right_box)
	var shop := get_node_or_null("/root/ShopManager")
	if shop == null:
		return
	var list: Array = shop.SHOP_POTIONS
	for i in range(list.size()):
		var p: Dictionary = list[i]
		var target_box: Control = _left_box if i < 3 else _right_box
		var row_y: float = float(i % 3) * 42.0 + 1.0
		var card := _make_card_panel(Vector2(0, row_y), Vector2(138, 39))
		target_box.add_child(card)

		var icon := TextureRect.new()
		icon.texture = _load_tex(str(p["icon"]))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(3, 8)
		icon.size = Vector2(22, 22)
		card.add_child(icon)

		var pid: String = str(p["id"])
		var stock: int = int(shop.call("get_potion_stock", pid))
		var price: int = int(p["buy_price"])
		card.add_child(_make_label(str(p["name"]), Vector2(27, 2), Vector2(74, 12), 7, Color(1.0, 0.94, 0.74)))
		card.add_child(_make_label(str(p["effect"]), Vector2(27, 13), Vector2(74, 11), 6, Color(0.84, 0.90, 0.84)))
		card.add_child(_make_label("Còn: %d" % stock, Vector2(27, 25), Vector2(60, 11), 6, Color(0.92, 0.84, 0.56)))

		var can_buy: bool = stock > 0 and GameState.moli >= price
		var b_col := Color(0.20, 0.48, 0.28) if can_buy else Color(0.32, 0.30, 0.30)
		var buy_btn := _make_btn("%dg" % price, Vector2(101, 9), Vector2(33, 20), b_col, 7)
		buy_btn.disabled = not can_buy
		var cap_pid := pid
		var cap_name := str(p["name"])
		buy_btn.pressed.connect(func() -> void:
			if bool(shop.call("buy_potion", cap_pid)):
				_status_lbl.text = "Đã mua 1 %s!" % cap_name
				potion_bought.emit(cap_pid)
				_rebuild_potions()
			else:
				_status_lbl.text = "Không đủ Vàng hoặc hết hàng!"
				_play_sfx("ui_click")
		)
		card.add_child(buy_btn)


func _rebuild_upgrades() -> void:
	_clear_children(_left_box)
	_clear_children(_right_box)
	var list: Array = GameState.SKILL_UPGRADES
	for i in range(list.size()):
		var u: Dictionary = list[i]
		var target_box: Control = _left_box if i < 3 else _right_box
		var row_y: float = float(i % 3) * 42.0 + 1.0
		var card := _make_card_panel(Vector2(0, row_y), Vector2(138, 39))
		target_box.add_child(card)

		var icon := TextureRect.new()
		icon.texture = _load_tex(str(u["icon"]))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(3, 8)
		icon.size = Vector2(22, 22)
		card.add_child(icon)

		var uid: String = str(u["id"])
		var lv: int = GameState.get_skill_level(uid)
		var max_lv: int = int(u["max_lv"])
		var price: int = GameState.get_skill_upgrade_price(uid)
		card.add_child(_make_label(str(u["name"]), Vector2(27, 2), Vector2(72, 12), 7, Color(1.0, 0.92, 0.65)))
		card.add_child(_make_label(str(u["short"]), Vector2(27, 14), Vector2(72, 11), 6, Color(0.68, 0.96, 0.72)))
		card.add_child(_make_label("Cấp %d/%d" % [lv, max_lv], Vector2(27, 26), Vector2(68, 10), 6, Color(0.92, 0.84, 0.56)))

		if lv >= max_lv:
			card.add_child(_make_label("MAX", Vector2(99, 13), Vector2(36, 13), 7, Color(0.48, 1.0, 0.62), HORIZONTAL_ALIGNMENT_CENTER))
		else:
			var ok: bool = GameState.moli >= price
			var btn := _make_btn("%dg" % price, Vector2(101, 9), Vector2(33, 20), Color(0.22, 0.44, 0.62) if ok else Color(0.32, 0.30, 0.30), 7)
			btn.disabled = not ok
			var cap_uid := uid
			var cap_un := str(u["name"])
			btn.pressed.connect(func() -> void:
				if GameState.buy_skill_upgrade(cap_uid):
					var nlv: int = GameState.get_skill_level(cap_uid)
					_status_lbl.text = "%s đạt Cấp %d!" % [cap_un, nlv]
					upgrade_bought.emit(cap_uid)
					_rebuild_upgrades()
				else:
					_status_lbl.text = "Chưa đủ Vàng!"
			)
			card.add_child(btn)


func _rebuild_customer() -> void:
	_clear_children(_left_box)
	_clear_children(_right_box)
	if _active_customer == null or not is_instance_valid(_active_customer):
		close_panel()
		return
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return

	var ptex: Texture2D = _active_customer.call("get_portrait_texture")
	var port := TextureRect.new()
	port.texture = ptex
	port.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.position = Vector2(46, 4)
	port.size = Vector2(52, 52)
	_left_box.add_child(port)

	var cname: String = str(_active_customer.call("get_npc_name"))
	_left_box.add_child(_make_label(cname, Vector2(0, 58), Vector2(145, 14), 8, Color(1.0, 0.92, 0.56), HORIZONTAL_ALIGNMENT_CENTER))
	var tag: String = "★ Thương lái hiếm" if bool(_active_customer.call("is_rare_merchant")) else "Khách ghé quán"
	_left_box.add_child(_make_label(tag, Vector2(0, 72), Vector2(145, 12), 7, Color(0.84, 0.78, 0.62), HORIZONTAL_ALIGNMENT_CENTER))

	var wanted_id: String = str(_active_customer.get("wanted_item_id"))
	var wanted_name: String = str(inv.call("get_item_name", wanted_id))
	var offer_v: int = int(_active_customer.get("offer_price"))
	var w_icon := TextureRect.new()
	w_icon.texture = inv.call("get_icon", wanted_id)
	w_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	w_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	w_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	w_icon.position = Vector2(8, 92)
	w_icon.size = Vector2(26, 26)
	_left_box.add_child(w_icon)

	_left_box.add_child(_make_label("Mua: %s" % wanted_name, Vector2(38, 91), Vector2(106, 18), 7, Color(1.0, 0.95, 0.85)))
	_left_box.add_child(_make_label("Giá: %d Vàng" % offer_v, Vector2(38, 108), Vector2(106, 13), 8, Color(1.0, 0.86, 0.32)))

	var sell_b := _make_btn("BÁN (%dg)" % offer_v, Vector2(4, 6), Vector2(130, 24), Color(0.20, 0.52, 0.28), 8)
	sell_b.pressed.connect(func() -> void: customer_action_chosen.emit("sell"))
	_right_box.add_child(sell_b)

	var bpct: int = int(_active_customer.get("bargain_bonus_pct"))
	var tried: bool = bool(_active_customer.get("bargain_attempted"))
	var bar_b := _make_btn("MẶC CẢ (+%d%%)" % bpct if not tried else "ĐÃ MẶC CẢ", Vector2(4, 35), Vector2(130, 24), Color(0.56, 0.42, 0.16) if not tried else Color(0.32, 0.30, 0.30), 8)
	bar_b.disabled = tried
	bar_b.pressed.connect(func() -> void: customer_action_chosen.emit("bargain"))
	_right_box.add_child(bar_b)

	var b_id: String = str(_active_customer.get("barter_item_id"))
	var b_cnt: int = int(_active_customer.get("barter_count"))
	var b_name: String = str(inv.call("get_item_name", b_id))
	var trd_b := _make_btn("ĐỔI: %s x%d" % [b_name, b_cnt], Vector2(4, 64), Vector2(130, 24), Color(0.24, 0.38, 0.58), 7)
	trd_b.visible = str(_active_customer.get("wanted_source")) == "showcase"
	trd_b.pressed.connect(func() -> void: customer_action_chosen.emit("barter"))
	_right_box.add_child(trd_b)

	var rej_b := _make_btn("TỪ CHỐI", Vector2(4, 93), Vector2(130, 23), Color(0.50, 0.20, 0.18), 8)
	rej_b.pressed.connect(func() -> void: customer_action_chosen.emit("reject"))
	_right_box.add_child(rej_b)


func _rebuild_market_merchant() -> void:
	_clear_children(_left_box)
	_clear_children(_right_box)
	var shop := get_node_or_null("/root/ShopManager")
	var inv := get_node_or_null("/root/InventoryManager")
	if shop == null or inv == null:
		return

	# Cột trái: mua vật tư / thuốc cơ bản bằng Vàng (không có tab Nâng Cấp / Tủ Bày)
	_left_box.add_child(_make_label("MUA VẬT TƯ", Vector2(0, 0), Vector2(138, 12), 8, Color(0.76, 0.96, 0.76), HORIZONTAL_ALIGNMENT_CENTER))
	var shown: int = 0
	for p in shop.SHOP_POTIONS:
		if shown >= 3:
			break
		var pid: String = str(p["id"])
		var stock: int = int(shop.call("get_potion_stock", pid))
		var price: int = int(p["buy_price"])
		var card := _make_card_panel(Vector2(0, 15.0 + shown * 42.0), Vector2(138, 38))
		_left_box.add_child(card)
		var icon := TextureRect.new()
		icon.texture = _load_tex(str(p["icon"]))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(3, 8)
		icon.size = Vector2(22, 22)
		card.add_child(icon)
		card.add_child(_make_label(str(p["name"]), Vector2(27, 3), Vector2(72, 12), 7, Color(1.0, 0.94, 0.74)))
		card.add_child(_make_label("Còn: %d" % stock, Vector2(27, 19), Vector2(68, 11), 6, Color(0.90, 0.84, 0.56)))
		var can_buy: bool = stock > 0 and GameState.moli >= price
		var bb := _make_btn("-%dg" % price, Vector2(99, 9), Vector2(35, 20), Color(0.20, 0.48, 0.28) if can_buy else Color(0.32, 0.30, 0.30), 7)
		bb.disabled = not can_buy
		var cap_pid := pid
		var cap_nm := str(p["name"])
		bb.pressed.connect(func() -> void:
			if bool(shop.call("buy_potion", cap_pid)):
				_status_lbl.text = "Đã mua 1 %s!" % cap_nm
				potion_bought.emit(cap_pid)
				_rebuild_market_merchant()
			else:
				_status_lbl.text = "Không đủ Vàng hoặc hết hàng!"
				_play_sfx("ui_click")
		)
		card.add_child(bb)
		shown += 1

	# Cột phải: bán đồ thừa trong Balo lấy Vàng
	_right_box.add_child(_make_label("BÁN ĐỒ BALO", Vector2(0, 0), Vector2(138, 12), 8, Color(1.0, 0.88, 0.48), HORIZONTAL_ALIGNMENT_CENTER))
	var sold_rows: int = 0
	for i in range(inv.slots.size()):
		if sold_rows >= 3:
			break
		var s = inv.slots[i]
		if s == null:
			continue
		var iid: String = str(s.get("id", ""))
		if iid == "coin_pouch":
			continue
		var cnt: int = int(s.get("count", 0))
		if cnt <= 0:
			continue
		var sell_p: int = maxi(2, int(round(float(shop.call("get_suggested_price", iid)) * 0.85)))
		var card2 := _make_card_panel(Vector2(0, 15.0 + sold_rows * 42.0), Vector2(138, 38))
		_right_box.add_child(card2)
		var icon2 := TextureRect.new()
		icon2.texture = inv.call("get_icon", iid)
		icon2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon2.position = Vector2(3, 8)
		icon2.size = Vector2(22, 22)
		card2.add_child(icon2)
		var nm: String = str(inv.call("get_item_name", iid))
		card2.add_child(_make_label(nm, Vector2(27, 3), Vector2(70, 12), 7, Color(1.0, 0.94, 0.80)))
		card2.add_child(_make_label("Có: x%d" % cnt, Vector2(27, 19), Vector2(68, 11), 6, Color(0.84, 0.88, 0.92)))
		var sb := _make_btn("+%dg" % sell_p, Vector2(99, 9), Vector2(35, 20), Color(0.56, 0.38, 0.14), 7)
		var cap_id := iid
		var cap_price := sell_p
		var cap_nm2 := nm
		sb.pressed.connect(func() -> void:
			var removed: int = int(inv.call("remove_item", cap_id, 1))
			if removed > 0:
				GameState.add_moli(cap_price)
				_status_lbl.text = "Đã bán %s (+%d Vàng)!" % [cap_nm2, cap_price]
				_play_sfx("loot_pickup")
				_rebuild_market_merchant()
		)
		card2.add_child(sb)
		sold_rows += 1
	if sold_rows == 0:
		_right_box.add_child(_make_label("Không có đồ\nđể bán.", Vector2(0, 54), Vector2(138, 32), 8, Color(0.82, 0.78, 0.70), HORIZONTAL_ALIGNMENT_CENTER))


func _make_card_panel(pos: Vector2, sz: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.10, 0.10, 0.94)
	sb.border_color = Color(0.68, 0.54, 0.30, 0.88)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_slot_btn(pos: Vector2, sz: Vector2, selected: bool) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.11, 0.10, 0.92) if not selected else Color(0.24, 0.26, 0.12, 0.96)
	sb.border_color = Color(0.68, 0.54, 0.30, 0.88) if not selected else Color(1.0, 0.90, 0.34, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", sb)
	return b


func _make_btn(txt: String, pos: Vector2, sz: Vector2, col: Color, fsz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	if _pixel_font != null:
		b.add_theme_font_override("font", _pixel_font)
	b.add_theme_font_size_override("font_size", fsz)
	b.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(1.0, 0.94, 0.72, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = col.lightened(0.16)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", sb)
	return b


func _make_label(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.clip_text = true
	if _pixel_font != null:
		l.add_theme_font_override("font", _pixel_font)
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.04, 1.0))
	l.add_theme_constant_override("outline_size", 1)
	return l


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


func _play_sfx(id: String) -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", id)
