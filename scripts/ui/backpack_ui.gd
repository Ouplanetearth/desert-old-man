extends Control

signal closed()

const PANEL_TEX_PATH: String = "res://assets/dark_sheets/ui_backpack_panel.png"

var _slots: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_counts: Array[Label] = []
var _selected: int = 0

var _icon_big: TextureRect
var _name_label: Label
var _rarity_label: Label
var _desc_label: Label
var _count_label: Label
var _use_btn: Button
var _drop_btn: Button
var _close_btn: Button
var _panel: Control
var _dim: ColorRect
var _title_label: Label

var _inv: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inv = get_node_or_null("/root/InventoryManager")
	if _inv != null and _inv.has_signal("inventory_changed"):
		_inv.connect("inventory_changed", _refresh)
	_refresh()


func _exit_tree() -> void:
	# Gỡ listener tới Autoload/Viewport khi HUD bị huỷ (CHƠI LẠI/chuyển cảnh).
	if _inv != null and is_instance_valid(_inv) and _inv.has_signal("inventory_changed") and _inv.is_connected("inventory_changed", _refresh):
		_inv.disconnect("inventory_changed", _refresh)
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_center_backpack_panel):
		vp.size_changed.disconnect(_center_backpack_panel)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory_toggle") or event.is_action_pressed("ui_cancel"):
		close_backpack()
		get_viewport().set_input_as_handled()


func open_backpack() -> void:
	if visible:
		return
	var hud := get_tree().get_first_node_in_group("action_hud")
	if hud != null and hud.has_method("refresh_state_snapshot"):
		hud.call("refresh_state_snapshot")
	_center_backpack_panel()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "bag_toggle")
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", true)
	if _inv != null and _inv.has_method("mark_seen"):
		_inv.call("mark_seen")
	_selected = _find_first_filled()
	_refresh()
	_update_detail()


func close_backpack() -> void:
	if not visible:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "bag_toggle")
	# chỉ bỏ pause nếu pause menu không mở
	var hud := get_parent()
	var pause_menu_open: bool = false
	if hud != null and hud.has_node("PauseOverlay"):
		var po := hud.get_node("PauseOverlay")
		if po is CanvasItem:
			pause_menu_open = (po as CanvasItem).visible
	if not pause_menu_open:
		get_tree().paused = false
		var mm := get_node_or_null("/root/MusicManager")
		if mm != null and mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
	closed.emit()


func toggle_backpack() -> void:
	if visible:
		close_backpack()
	else:
		# không mở khi đang pause menu hoặc victory
		var hud := get_parent()
		if hud != null:
			if hud.has_node("PauseOverlay") and (hud.get_node("PauseOverlay") as CanvasItem).visible:
				return
			if hud.has_node("VictoryOverlay") and (hud.get_node("VictoryOverlay") as CanvasItem).visible:
				return
		open_backpack()


func _build_ui() -> void:
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.02, 0.03, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	_panel = Control.new()
	_panel.name = "Panel"
	_panel.size = Vector2(392, 220)
	_center_backpack_panel()
	get_viewport().size_changed.connect(_center_backpack_panel)
	add_child(_panel)

	var panel_tex := _load_tex_remove_black(PANEL_TEX_PATH)
	if panel_tex != null:
		var panel_bg := TextureRect.new()
		panel_bg.texture = panel_tex
		panel_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panel_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(panel_bg)
	else:
		var fallback_bg := Panel.new()
		fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0.11, 0.09, 0.12, 0.96)
		fsb.border_color = Color(0.76, 0.62, 0.32, 0.95)
		fsb.set_border_width_all(2)
		fallback_bg.add_theme_stylebox_override("panel", fsb)
		_panel.add_child(fallback_bg)

	# Tọa độ chuẩn BÊN TRONG viền khung tối ui_backpack_panel.png (trái x=66..231, phải x=241..325, y=40..180)
	var left_x: float = 72.0
	var left_w: float = 154.0

	# Tiêu đề BALO nằm gọn BÊN TRONG góc trên trái khung tối (dịch vào +4px phải, +4px xuống tránh sát viền vàng)
	_title_label = Label.new()
	_title_label.text = "BALO"
	_title_label.position = Vector2(left_x + 7.0, 48.0)
	_title_label.size = Vector2(left_w - 10.0, 14)
	_title_label.add_theme_font_size_override("font_size", 11)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
	_title_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 1.0))
	_title_label.add_theme_constant_override("outline_size", 2)
	_panel.add_child(_title_label)

	# Lưới 4x3 (12 ô) gọn tuyệt đối trong khung xanh tối bên trái (34x34, gap 4 => 148x110)
	var cell: float = 34.0
	var gap: float = 4.0
	var grid_w: float = cell * 4.0 + gap * 3.0
	var grid_origin := Vector2(left_x + (left_w - grid_w) * 0.5, 62.0)

	for row in range(3):
		for col in range(4):
			var idx: int = row * 4 + col
			var btn := Button.new()
			btn.position = grid_origin + Vector2(col * (cell + gap), row * (cell + gap))
			btn.size = Vector2(cell, cell)
			btn.focus_mode = Control.FOCUS_NONE
			btn.flat = false
			btn.text = ""
			btn.clip_contents = true
			btn.add_theme_font_size_override("font_size", 8)
			_style_slot_button(btn, false)
			var captured := idx
			btn.pressed.connect(func() -> void: _on_slot_pressed(captured))
			_panel.add_child(btn)
			_slots.append(btn)

			var icon := TextureRect.new()
			icon.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon.offset_left = 3
			icon.offset_top = 3
			icon.offset_right = -3
			icon.offset_bottom = -3
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(icon)
			_slot_icons.append(icon)

			var cnt := Label.new()
			cnt.set_anchors_preset(Control.PRESET_FULL_RECT)
			cnt.offset_left = 2
			cnt.offset_top = 2
			cnt.offset_right = -3
			cnt.offset_bottom = -2
			cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cnt.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			cnt.add_theme_font_size_override("font_size", 7)
			cnt.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
			cnt.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
			cnt.add_theme_constant_override("outline_size", 1)
			cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cnt.z_index = 1
			btn.add_child(cnt)
			_slot_counts.append(cnt)

	# Ngăn phải nằm gọn BÊN TRONG khung phải nền đen, dịch sang phải tránh đè cột ngăn giữa
	var right_x: float = 273.0
	var right_w: float = 62.0
	var right_cx: float = right_x + right_w * 0.5

	_icon_big = TextureRect.new()
	_icon_big.position = Vector2(right_cx - 18.0, 50.0)
	_icon_big.size = Vector2(36, 36)
	_icon_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_icon_big)

	_name_label = Label.new()
	_name_label.position = Vector2(right_x, 88)
	_name_label.size = Vector2(right_w, 14)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8, 1.0))
	_name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 1.0))
	_name_label.add_theme_constant_override("outline_size", 1)
	_panel.add_child(_name_label)

	_rarity_label = Label.new()
	_rarity_label.position = Vector2(right_x, 102)
	_rarity_label.size = Vector2(right_w, 12)
	_rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rarity_label.clip_text = true
	_rarity_label.add_theme_font_size_override("font_size", 7)
	_rarity_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 1.0))
	_rarity_label.add_theme_constant_override("outline_size", 1)
	_panel.add_child(_rarity_label)

	_desc_label = Label.new()
	_desc_label.position = Vector2(right_x, 114)
	_desc_label.size = Vector2(right_w, 30)
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.clip_text = true
	_desc_label.add_theme_font_size_override("font_size", 6)
	_desc_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86, 1.0))
	_desc_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 1.0))
	_desc_label.add_theme_constant_override("outline_size", 1)
	_panel.add_child(_desc_label)

	_count_label = Label.new()
	_count_label.position = Vector2(right_x, 144)
	_count_label.size = Vector2(right_w, 12)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 7)
	_count_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.72, 1.0))
	_count_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 1.0))
	_count_label.add_theme_constant_override("outline_size", 1)
	_panel.add_child(_count_label)

	var btn_w: float = 28.0
	var btn_h: float = 18.0
	var btn_gap: float = 3.0
	var btn_y: float = 158.0
	var btn_start_x: float = right_cx - (btn_w * 2.0 + btn_gap) * 0.5

	_use_btn = Button.new()
	_use_btn.text = "DÙNG"
	_use_btn.position = Vector2(btn_start_x, btn_y)
	_use_btn.size = Vector2(btn_w, btn_h)
	_use_btn.focus_mode = Control.FOCUS_NONE
	_use_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_use_btn.add_theme_font_size_override("font_size", 7)
	_style_action_button(_use_btn, Color(0.20, 0.52, 0.28, 1.0))
	_use_btn.pressed.connect(_on_use_pressed)
	_panel.add_child(_use_btn)

	_drop_btn = Button.new()
	_drop_btn.text = "BỎ 1"
	_drop_btn.position = Vector2(btn_start_x + btn_w + btn_gap, btn_y)
	_drop_btn.size = Vector2(btn_w, btn_h)
	_drop_btn.focus_mode = Control.FOCUS_NONE
	_drop_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_drop_btn.add_theme_font_size_override("font_size", 7)
	_style_action_button(_drop_btn, Color(0.45, 0.24, 0.20, 1.0))
	_drop_btn.pressed.connect(_on_drop_pressed)
	_panel.add_child(_drop_btn)

	# Nút đóng "X" đỏ nằm gọn BÊN TRONG góc trên phải khung tối, sát cạnh trong bên trái viên ngọc cyan
	_close_btn = Button.new()
	_close_btn.text = "X"
	_close_btn.size = Vector2(16, 14)
	_close_btn.position = Vector2(336.0, 46.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_close_btn.add_theme_font_size_override("font_size", 7)
	_close_btn.z_index = 2
	_style_action_button(_close_btn, Color(0.72, 0.18, 0.18, 1.0))
	_close_btn.pressed.connect(close_backpack)
	_panel.add_child(_close_btn)

	# Chặn scrollbar trắng lòi mép phải: panel cắt nội dung tràn và ẩn mọi scrollbar con
	_panel.clip_contents = true
	_hide_stray_scrollbars(self)
	GameState.apply_decorative_mouse_ignore(self)

func _center_backpack_panel() -> void:
	if _panel == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_panel.position = (vp - _panel.size) * 0.5


func _load_tex_remove_black(path: String) -> Texture2D:
	var img: Image = null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			img = t.get_image()
	if img == null or img.get_width() <= 0:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# Resize về cỡ pixel art gọn trước khi tách nền đen #000000 (nhanh hơn ~36x trên Android)
	if img.get_width() > 448 or img.get_height() > 252:
		img.resize(448, 252, Image.INTERPOLATE_NEAREST)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if (c.r <= 0.04 and c.g <= 0.04 and c.b <= 0.04) or (x > int(w * 0.90) and y > int(h * 0.85)):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _style_slot_button(btn: Button, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.12, 0.10, 0.88) if not selected else Color(0.20, 0.24, 0.12, 0.96)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.72, 0.62, 0.32, 0.85) if not selected else Color(0.95, 0.92, 0.35, 1.0)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)


func _style_action_button(btn: Button, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(1.0, 1.0, 1.0, 0.18)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = col.lightened(0.12)
	btn.add_theme_stylebox_override("hover", sbh)
	btn.add_theme_stylebox_override("pressed", sbh)
	btn.add_theme_stylebox_override("focus", sb)


func _hide_stray_scrollbars(node: Node) -> void:
	if node is ScrollBar:
		var sb := node as ScrollBar
		sb.visible = false
		sb.modulate.a = 0.0
		sb.custom_minimum_size = Vector2.ZERO
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif node is ScrollContainer:
		var sc := node as ScrollContainer
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.clip_contents = true
	for child in node.get_children():
		_hide_stray_scrollbars(child)


func _on_slot_pressed(idx: int) -> void:
	_selected = clampi(idx, 0, 11)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	_refresh()
	_update_detail()


func _find_first_filled() -> int:
	if _inv == null:
		return 0
	for i in range(12):
		var s = _inv.slots[i]
		if s != null:
			return i
	return 0


func _refresh() -> void:
	if _inv == null:
		_inv = get_node_or_null("/root/InventoryManager")
	for i in range(mini(12, _slots.size())):
		var s = _inv.slots[i] if _inv != null and i < _inv.slots.size() else null
		_style_slot_button(_slots[i], i == _selected)
		if s == null:
			_slot_icons[i].texture = null
			_slot_counts[i].text = ""
		else:
			var item_id: String = str(s.get("id", ""))
			var count: int = int(s.get("count", 0))
			_slot_icons[i].texture = _inv.call("get_icon", item_id) if _inv != null and _inv.has_method("get_icon") else null
			_slot_counts[i].text = "x%d" % count if count > 1 else ""
	_update_detail()


func _update_detail() -> void:
	if _inv == null:
		_inv = get_node_or_null("/root/InventoryManager")
	var s = null
	if _inv != null and _selected >= 0 and _selected < _inv.slots.size():
		s = _inv.slots[_selected]
	if s == null:
		_icon_big.texture = null
		_name_label.text = "Ô trống"
		_rarity_label.text = ""
		_desc_label.text = "Chọn một vật phẩm để xem chi tiết."
		_count_label.text = ""
		_use_btn.visible = false
		_drop_btn.visible = false
		return
	var item_id: String = str(s.get("id", ""))
	var count: int = int(s.get("count", 0))
	var def: Dictionary = _inv.call("get_item_def", item_id) if _inv != null else {}
	_icon_big.texture = _inv.call("get_icon", item_id) if _inv != null and _inv.has_method("get_icon") else null
	_name_label.text = str(def.get("name", item_id))
	var rarity: String = str(def.get("rarity", "common"))
	_rarity_label.text = "Độ hiếm: %s" % (_inv.call("get_rarity_label", item_id) if _inv != null else rarity)
	_rarity_label.add_theme_color_override("font_color", _inv.call("get_rarity_color", item_id) if _inv != null else Color.WHITE)
	_desc_label.text = str(def.get("desc", ""))
	_count_label.text = "Đang có: x%d" % count
	var is_consumable: bool = str(def.get("type", "")) == "consumable"
	_use_btn.visible = is_consumable
	_drop_btn.visible = true


func _on_use_pressed() -> void:
	if _inv == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var used: bool = bool(_inv.call("use_item_at", _selected, player))
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "heal_potion" if used else "ui_click")
	_refresh()


func _on_drop_pressed() -> void:
	if _inv == null:
		return
	var player := get_tree().get_first_node_in_group("player")
	_inv.call("drop_one", _selected, player)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	_refresh()
