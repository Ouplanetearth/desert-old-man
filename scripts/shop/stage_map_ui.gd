extends Control

signal closed()
signal stage_selected(stage_num: int, label: String)

const FRAME_TEX_PATH: String = "res://assets/ui/ui_stone_map_frame.png"
const TREE_TEX_PATH: String = "res://assets/ui/ui_stone_tree_bg.png"
const GLOW_TEX_PATH: String = "res://assets/pixel16/vfx/glow_radial.png"
const FONT_PATH: String = "res://assets/fonts/VT323-Regular.ttf"

const FRAME_SIZE: Vector2 = Vector2(432.0, 240.0)
const TREE_OFFSET: Vector2 = Vector2(32.0, 26.0)
const TREE_SIZE: Vector2 = Vector2(368.0, 188.0)
const SEAL_SIZE: float = 24.0

# Màu đường nối Line2D trên Cây Cổ Thụ
const COLOR_LINE_UNLOCKED: Color = Color(0.306, 0.910, 1.0, 0.70)   # #4ee8ff a=0.7
const COLOR_LINE_CLEARED: Color = Color(0.941, 0.753, 0.337, 0.75)  # #f0c056 a=0.75
const COLOR_LINE_LOCKED: Color = Color(0.243, 0.271, 0.322, 0.35)   # #3e4552 a=0.35

var _dim: TextureRect = null
var _root: Control = null
var _frame: TextureRect = null
var _tree_bg: TextureRect = null
var _edges_root: Node2D = null
var _nodes_root: Control = null
var _info_bar: Control = null
var _info_name: Label = null
var _info_status: Label = null
var _info_btn: Button = null
var _tooltip_lbl: Label = null
var _close_btn: Button = null

var _glow_tex: Texture2D = null
var _add_mat: CanvasItemMaterial = null
var _pixel_font: Font = null

var _pulse_halos: Array[Sprite2D] = []
var _seal_buttons: Dictionary = {} # cid -> TextureButton
var _selected_chapter: int = -1
var _tooltip_timer: float = 0.0
var _time: float = 0.0
var _frame_base_x: float = 24.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_glow_tex = _load_tex(GLOW_TEX_PATH)
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if ResourceLoader.exists(FONT_PATH):
		_pixel_font = load(FONT_PATH) as Font
	_frame_base_x = (480.0 - FRAME_SIZE.x) * 0.5
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# Nhấp nháy hào quang tròn cyan additive cho các ải đang mở (chưa qua)
	for i in range(_pulse_halos.size()):
		var h: Sprite2D = _pulse_halos[i]
		if h != null and is_instance_valid(h):
			var wave: float = sin(_time * 3.8 + float(i) * 0.7) * 0.5 + 0.5
			h.modulate.a = lerpf(0.28, 0.78, wave)
			var sc: float = lerpf(0.88, 1.12, wave)
			h.scale = Vector2(sc, sc)
	if _tooltip_timer > 0.0:
		_tooltip_timer -= delta
		if _tooltip_timer <= 0.0 and _tooltip_lbl != null:
			_tooltip_lbl.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_map()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_dim = TextureRect.new()
	_dim.name = "Dim"
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dim.stretch_mode = TextureRect.STRETCH_SCALE
	_dim.texture = _make_solid_tex(Color(0.015, 0.012, 0.025, 0.76))
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_root)

	# Ảnh frame đá vàng thật 432x240 canh giữa 480x270 (KHÔNG tự vẽ viền)
	_frame = TextureRect.new()
	_frame.name = "StoneFrame"
	_frame.texture = _load_tex(FRAME_TEX_PATH)
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.stretch_mode = TextureRect.STRETCH_KEEP
	_frame.size = FRAME_SIZE
	_frame.position = Vector2(_frame_base_x, (270.0 - FRAME_SIZE.y) * 0.5)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frame)

	# Vùng cây cổ thụ đúng offset_left = 32, offset_top = 26, size = 368x188 (lọt lòng đen bên trong)
	var tree_wrap := Control.new()
	tree_wrap.name = "TreeClip"
	tree_wrap.offset_left = TREE_OFFSET.x
	tree_wrap.offset_top = 31.0
	tree_wrap.offset_right = TREE_OFFSET.x + TREE_SIZE.x
	tree_wrap.offset_bottom = 209.0
	tree_wrap.clip_contents = true
	tree_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(tree_wrap)

	_tree_bg = TextureRect.new()
	_tree_bg.name = "TreeBg"
	_tree_bg.texture = _load_tex(TREE_TEX_PATH)
	_tree_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tree_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tree_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_tree_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tree_bg.position = Vector2(0.0, -5.0)
	_tree_bg.size = TREE_SIZE
	tree_wrap.add_child(_tree_bg)

	# Container chính chứa Line2D nhánh cây + 18 nút ấn ký (KHÔNG dùng ScrollContainer)
	var map_host := Control.new()
	map_host.name = "MapHost"
	map_host.position = TREE_OFFSET
	map_host.size = TREE_SIZE
	map_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(map_host)

	_edges_root = Node2D.new()
	_edges_root.name = "BranchLines"
	_edges_root.z_index = 1
	map_host.add_child(_edges_root)

	_nodes_root = Control.new()
	_nodes_root.name = "ChapterSeals"
	_nodes_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nodes_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nodes_root.z_index = 2
	map_host.add_child(_nodes_root)

	# Tiêu đề góc trên-trái lọt lòng nền đen (không đè lên viền đá vàng)
	var title := Label.new()
	title.name = "Title"
	title.text = "PHIẾN ĐÁ CỔ"
	title.position = Vector2(38.0, 33.0)
	title.size = Vector2(126.0, 18.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_font(title, 12, Color(0.96, 0.86, 0.56, 1.0))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(title)

	# Nút X góc trên-phải lọt lòng nền đen
	_close_btn = Button.new()
	_close_btn.name = "CloseBtn"
	_close_btn.text = "X"
	_close_btn.position = Vector2(372.0, 32.0)
	_close_btn.size = Vector2(22.0, 18.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_close_btn.flat = true
	if _pixel_font != null:
		_close_btn.add_theme_font_override("font", _pixel_font)
	_close_btn.add_theme_font_size_override("font_size", 11)
	_close_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.78, 1.0))
	_close_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.48, 0.42, 1.0))
	_close_btn.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.04, 1.0))
	_close_btn.add_theme_constant_override("outline_size", 2)
	_close_btn.pressed.connect(close_map)
	_frame.add_child(_close_btn)

	# Tooltip thông báo ngắn khi bấm ải bị khoá
	_tooltip_lbl = Label.new()
	_tooltip_lbl.name = "Tooltip"
	_tooltip_lbl.position = Vector2(44.0, 166.0)
	_tooltip_lbl.size = Vector2(344.0, 14.0)
	_tooltip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_tooltip_lbl, 9, Color(1.0, 0.68, 0.56, 1.0))
	_tooltip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_lbl.visible = false
	_frame.add_child(_tooltip_lbl)

	# Thanh thông tin mỏng + nút VÀO ẢI sát đáy vùng đen (lọt lòng hoàn toàn y=181..208)
	_info_bar = Control.new()
	_info_bar.name = "InfoBar"
	_info_bar.position = Vector2(34.0, 181.0)
	_info_bar.size = Vector2(364.0, 27.0)
	_info_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_info_bar)

	var bar_bg := TextureRect.new()
	bar_bg.texture = _make_solid_tex(Color(0.04, 0.045, 0.065, 0.80))
	bar_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar_bg.stretch_mode = TextureRect.STRETCH_SCALE
	bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_bar.add_child(bar_bg)

	_info_name = Label.new()
	_info_name.position = Vector2(6.0, 1.0)
	_info_name.size = Vector2(284.0, 13.0)
	_info_name.clip_text = true
	_apply_font(_info_name, 10, Color(1.0, 0.92, 0.68, 1.0))
	_info_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_bar.add_child(_info_name)

	_info_status = Label.new()
	_info_status.position = Vector2(6.0, 13.0)
	_info_status.size = Vector2(284.0, 12.0)
	_info_status.clip_text = true
	_apply_font(_info_status, 8, Color(0.76, 0.88, 0.95, 0.95))
	_info_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_bar.add_child(_info_status)

	_info_btn = Button.new()
	_info_btn.name = "EnterBtn"
	_info_btn.text = "VÀO ẢI"
	_info_btn.position = Vector2(294.0, 3.0)
	_info_btn.size = Vector2(66.0, 21.0)
	_info_btn.focus_mode = Control.FOCUS_NONE
	_info_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_info_btn.flat = true
	if _pixel_font != null:
		_info_btn.add_theme_font_override("font", _pixel_font)
	_info_btn.add_theme_font_size_override("font_size", 10)
	_info_btn.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0, 1.0))
	_info_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.50, 1.0))
	_info_btn.add_theme_color_override("font_outline_color", Color(0.06, 0.14, 0.20, 1.0))
	_info_btn.add_theme_constant_override("outline_size", 2)
	var btn_bg := TextureRect.new()
	btn_bg.texture = _make_solid_tex(Color(0.10, 0.30, 0.38, 0.92))
	btn_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	btn_bg.stretch_mode = TextureRect.STRETCH_SCALE
	btn_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_bg.show_behind_parent = true
	_info_btn.add_child(btn_bg)
	var btn_line := Line2D.new()
	btn_line.width = 1.0
	btn_line.default_color = Color(0.306, 0.910, 1.0, 0.85)
	btn_line.points = PackedVector2Array([
		Vector2(0, 0), Vector2(66, 0), Vector2(66, 21), Vector2(0, 21), Vector2(0, 0)
	])
	_info_btn.add_child(btn_line)
	_info_btn.visible = false
	_info_btn.pressed.connect(_on_enter_pressed)
	_info_btn.pressed.connect(_on_info_btn_pressed_fx)
	_info_bar.add_child(_info_btn)


func open_map() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _frame != null:
		_frame.position.x = _frame_base_x
	_selected_chapter = -1
	_time = 0.0
	if _edges_root == null or _nodes_root == null or _info_name == null or _info_status == null or _info_btn == null:
		close_map()
		return
	_refresh_map()
	_refresh_state_snapshot()
	_play_sfx("ui_click")
	# Popup xuất hiện mượt (scale/alpha) — pause-safe
	if _frame != null:
		_frame.pivot_offset = _frame.size * 0.5
		_frame.scale = Vector2(0.94, 0.94)
		_frame.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_parallel(true)
		tw.tween_property(_frame, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_frame, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _refresh_state_snapshot() -> void:
	# Late-join: đọc snapshot state hiện tại khi mở popup
	var hud := get_tree().get_first_node_in_group("action_hud")
	if hud != null and hud.has_method("refresh_state_snapshot"):
		hud.call("refresh_state_snapshot")


func close_map() -> void:
	var was_visible := visible
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dim != null:
		_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_timer = 0.0
	if _tooltip_lbl != null:
		_tooltip_lbl.visible = false
	if was_visible:
		_play_sfx("ui_click")
	closed.emit()


func _refresh_map() -> void:
	for c in _edges_root.get_children():
		c.queue_free()
	for c in _nodes_root.get_children():
		c.queue_free()
	_pulse_halos.clear()
	_seal_buttons.clear()
	GameState.ensure_chapter_defaults()

	var defs: Array[Dictionary] = GameState.CHAPTER_DEFS
	var by_id: Dictionary = {}
	for d in defs:
		by_id[int(d["id"])] = d

	# 1. Nối nhánh bằng Line2D mảnh (dưới nút ấn ký, không chặn cảm ứng)
	for d in defs:
		var from_id: int = int(d["id"])
		var from_pos: Vector2 = d.get("pos", Vector2.ZERO)
		var unlocks: Array = d.get("unlocks", [])
		for uid in unlocks:
			var to_id: int = int(uid)
			if not by_id.has(to_id):
				continue
			var to_pos: Vector2 = by_id[to_id].get("pos", Vector2.ZERO)
			var line := Line2D.new()
			line.width = 1.5
			line.antialiased = false
			line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			line.default_color = _line_color(from_id, to_id)
			line.points = PackedVector2Array([from_pos, to_pos])
			_edges_root.add_child(line)

	# 2. Xếp 18 ấn ký tròn thật (24x24, KHÔNG ghi chữ "Ch. X" trên nút)
	for d in defs:
		var cid: int = int(d["id"])
		var unlocked: bool = GameState.is_chapter_unlocked(cid)
		var cleared: bool = GameState.is_chapter_cleared(cid)
		var pos: Vector2 = d.get("pos", Vector2.ZERO)
		var seal_path: String = "res://assets/ui/chapters/ch_%02d.png" % cid
		var seal_tex: Texture2D = _load_tex(seal_path)

		# ĐÚNG 3 trạng thái:
		# (a) Mở & chưa qua -> sáng nguyên màu + hào quang tròn cyan additive nhấp nháy
		if unlocked and not cleared and _glow_tex != null:
			var halo := Sprite2D.new()
			halo.texture = _glow_tex
			halo.material = _add_mat
			halo.position = pos
			halo.modulate = Color(0.306, 0.910, 1.0, 0.56)
			halo.z_index = 2
			_edges_root.add_child(halo)
			_pulse_halos.append(halo)

		# (b) Đã hoàn thành -> viền vàng đồng ổn định
		if cleared:
			var ring := Line2D.new()
			ring.width = 1.5
			ring.default_color = Color(0.941, 0.753, 0.337, 0.92)
			var pts := PackedVector2Array()
			for k in range(17):
				var ang: float = (float(k) / 16.0) * TAU
				pts.append(pos + Vector2(cos(ang) * 13.0, sin(ang) * 13.0))
			ring.points = pts
			ring.z_index = 3
			_edges_root.add_child(ring)

		var btn := TextureButton.new()
		btn.name = "Seal_%d" % cid
		btn.texture_normal = seal_tex
		btn.texture_hover = seal_tex
		btn.texture_pressed = seal_tex
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.size = Vector2(SEAL_SIZE, SEAL_SIZE)
		btn.position = pos - Vector2(SEAL_SIZE * 0.5, SEAL_SIZE * 0.5)
		btn.pivot_offset = Vector2(SEAL_SIZE * 0.5, SEAL_SIZE * 0.5)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.process_mode = Node.PROCESS_MODE_ALWAYS
		if cleared:
			btn.modulate = Color(1.12, 1.04, 0.88, 1.0)
		elif unlocked:
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			btn.modulate = Color(0.28, 0.30, 0.36, 0.90)
		var cap_id := cid
		btn.pressed.connect(func() -> void: _on_chapter_pressed(cap_id))
		_nodes_root.add_child(btn)
		_seal_buttons[cid] = btn

		# Đánh dấu mốc Cậu Bé Trong Mơ ở các ải 4, 8, 12, 16
		if _is_dream_event(cid, d):
			var mark := Label.new()
			mark.text = "✦"
			mark.position = pos + Vector2(7.0, -15.0)
			mark.size = Vector2(10.0, 10.0)
			_apply_font(mark, 8, Color(0.45, 0.95, 1.0, 0.95 if unlocked else 0.45))
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_nodes_root.add_child(mark)

	_update_info_panel()


func _line_color(from_id: int, to_id: int) -> Color:
	var from_cleared: bool = GameState.is_chapter_cleared(from_id)
	var to_unlocked: bool = GameState.is_chapter_unlocked(to_id)
	var to_cleared: bool = GameState.is_chapter_cleared(to_id)
	if from_cleared and to_cleared:
		return COLOR_LINE_CLEARED
	if from_cleared and to_unlocked:
		return COLOR_LINE_UNLOCKED
	if GameState.is_chapter_unlocked(from_id) and to_unlocked:
		return COLOR_LINE_UNLOCKED
	return COLOR_LINE_LOCKED


func _is_dream_event(cid: int, def: Dictionary) -> bool:
	if bool(def.get("dream_event", false)):
		return true
	return cid == 4 or cid == 8 or cid == 12 or cid == 16


func _on_chapter_pressed(chapter_id: int) -> void:
	var def := GameState.get_chapter_def(chapter_id)
	if def.is_empty():
		return
	if not GameState.is_chapter_unlocked(chapter_id):
		_show_locked_feedback()
		return
	_selected_chapter = chapter_id
	_play_sfx("ui_click")
	_update_info_panel()
	_refresh_selection_visuals()


func _refresh_selection_visuals() -> void:
	for cid in _seal_buttons.keys():
		var b := _seal_buttons[cid] as TextureButton
		if b == null:
			continue
		var icid: int = int(cid)
		var is_sel: bool = (icid == _selected_chapter)
		b.scale = Vector2(1.16, 1.16) if is_sel else Vector2(1.0, 1.0)
		if GameState.is_chapter_cleared(icid):
			b.modulate = Color(1.25, 1.14, 0.92, 1.0) if is_sel else Color(1.12, 1.04, 0.88, 1.0)
		elif GameState.is_chapter_unlocked(icid):
			b.modulate = Color(1.18, 1.24, 1.28, 1.0) if is_sel else Color(1.0, 1.0, 1.0, 1.0)


func _update_info_panel() -> void:
	if _selected_chapter < 0:
		_info_name.text = "Chạm một ấn ký đang phát sáng để xem thông tin."
		_info_status.text = "Ch.3 mở sẵn · ✦ Mốc Cậu Bé Trong Mơ (4, 8, 12, 16)"
		_info_btn.visible = false
		return
	var def := GameState.get_chapter_def(_selected_chapter)
	if def.is_empty():
		return
	var unlocked: bool = GameState.is_chapter_unlocked(_selected_chapter)
	var cleared: bool = GameState.is_chapter_cleared(_selected_chapter)
	var status := "ĐÃ MỞ"
	if cleared:
		status = "ĐÃ HOÀN THÀNH"
	elif not unlocked:
		status = "ĐANG KHOÁ"
	var boss_name: String = str(def.get("boss_name", ""))
	var extra_boss := (" · Boss: " + boss_name) if boss_name != "" else ""
	_info_name.text = "%s%s" % [str(def.get("name", "")), extra_boss]
	var dream_txt := " · ✦ Cậu Bé Trong Mơ" if _is_dream_event(_selected_chapter, def) else ""
	_info_status.text = "Trạng thái: %s%s" % [status, dream_txt]
	_info_btn.visible = unlocked


func _show_locked_feedback() -> void:
	_play_sfx("ui_click")
	_tooltip_lbl.text = "Hoàn thành ải đang phát sáng để mở"
	_tooltip_lbl.visible = true
	_tooltip_timer = 1.6
	if _frame != null:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_frame, "position:x", _frame_base_x - 3.5, 0.03)
		tw.tween_property(_frame, "position:x", _frame_base_x + 3.5, 0.03)
		tw.tween_property(_frame, "position:x", _frame_base_x - 2.0, 0.03)
		tw.tween_property(_frame, "position:x", _frame_base_x, 0.03)


func _on_info_btn_pressed_fx() -> void:
	# Squash/overshoot nhẹ khi nhấn VÀO ẢI (pause-safe)
	if _info_btn == null:
		return
	_info_btn.pivot_offset = _info_btn.size * 0.5
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_info_btn, "scale", Vector2(0.94, 0.94), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_info_btn, "scale", Vector2(1.06, 1.06), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_info_btn, "scale", Vector2(1.0, 1.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_enter_pressed() -> void:
	if _selected_chapter < 0:
		return
	if not GameState.is_chapter_unlocked(_selected_chapter):
		_show_locked_feedback()
		return
	var def := GameState.get_chapter_def(_selected_chapter)
	var label: String = str(def.get("name", "Chương %d" % _selected_chapter))
	GameState.set_meta("current_chapter_id", _selected_chapter)
	_play_sfx("ui_click")
	stage_selected.emit(_selected_chapter, label)
	close_map()


func _apply_font(lbl: Label, size_px: int, col: Color) -> void:
	if _pixel_font != null:
		lbl.add_theme_font_override("font", _pixel_font)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)


func _make_solid_tex(col: Color) -> Texture2D:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _load_tex(path: String) -> Texture2D:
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
