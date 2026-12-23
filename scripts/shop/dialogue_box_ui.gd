extends Control

signal line_finished()

const DLG_BG_PATH: String = "res://assets/pixel16/shop/ui_dialogue_box.png"
const PORTRAIT_DIR: String = "res://assets/pixel16/shop/portraits/"
const CUSTOMER_SCRIPT = preload("res://scripts/shop/shop_customer.gd")

# Tỷ lệ khung hộp thoại đo từ ui_dialogue_box.png (trái: ô chân dung, giữa: cột gỗ, phải: ô chữ tối)
const PORTRAIT_BOX_PCT: Rect2 = Rect2(0.0595, 0.2027, 0.1834, 0.5946)
const SPEAKER_RECT_PCT: Rect2 = Rect2(0.3048, 0.2162, 0.6095, 0.1892)
const TEXT_RECT_PCT: Rect2 = Rect2(0.3048, 0.4054, 0.5714, 0.3649)
const HINT_RECT_PCT: Rect2 = Rect2(0.6571, 0.6486, 0.2190, 0.1351)

var _wrap: Control = null
var _bg: TextureRect = null
var _portrait: TextureRect = null
var _speaker_lbl: Label = null
var _text_lbl: Label = null
var _hint_lbl: Label = null
var _tap_btn: Button = null
var _waiting: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	var bg_tex: Texture2D = _load_tex(DLG_BG_PATH)
	var box_w: float = 440.0
	var box_h: float = 74.0
	if bg_tex != null and bg_tex.get_width() > 0 and bg_tex.get_height() > 0:
		box_h = roundf(box_w * float(bg_tex.get_height()) / float(bg_tex.get_width()))

	_wrap = Control.new()
	_wrap.anchor_left = 0.5
	_wrap.anchor_top = 1.0
	_wrap.anchor_right = 0.5
	_wrap.anchor_bottom = 1.0
	_wrap.offset_left = -roundf(box_w * 0.5)
	_wrap.offset_top = -(box_h + 10.0)
	_wrap.offset_right = roundf(box_w * 0.5)
	_wrap.offset_bottom = -10.0
	_wrap.size = Vector2(box_w, box_h)
	_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_wrap)

	_bg = TextureRect.new()
	_bg.texture = bg_tex
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap.add_child(_bg)

	var p_area := _rect_from_pct(PORTRAIT_BOX_PCT, box_w, box_h)
	var p_side: float = roundf(minf(p_area.size.x, p_area.size.y) - 4.0)
	_portrait = TextureRect.new()
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.position = Vector2(roundf(p_area.position.x + (p_area.size.x - p_side) * 0.5), roundf(p_area.position.y + (p_area.size.y - p_side) * 0.5))
	_portrait.size = Vector2(p_side, p_side)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap.add_child(_portrait)

	var sp_rect := _rect_from_pct(SPEAKER_RECT_PCT, box_w, box_h)
	_speaker_lbl = Label.new()
	_speaker_lbl.position = sp_rect.position
	_speaker_lbl.size = sp_rect.size
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	_speaker_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.04, 1.0))
	_speaker_lbl.add_theme_constant_override("outline_size", 1)
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap.add_child(_speaker_lbl)

	var tx_rect := _rect_from_pct(TEXT_RECT_PCT, box_w, box_h)
	_text_lbl = Label.new()
	_text_lbl.position = tx_rect.position
	_text_lbl.size = tx_rect.size
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.clip_text = false
	_text_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text_lbl.add_theme_font_size_override("font_size", 9)
	_text_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	_text_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.04, 1.0))
	_text_lbl.add_theme_constant_override("outline_size", 1)
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap.add_child(_text_lbl)

	var ht_rect := _rect_from_pct(HINT_RECT_PCT, box_w, box_h)
	_hint_lbl = Label.new()
	_hint_lbl.text = "Chạm để tiếp..."
	_hint_lbl.position = ht_rect.position
	_hint_lbl.size = ht_rect.size
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_font_size_override("font_size", 7)
	_hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.58, 0.85))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap.add_child(_hint_lbl)

	_tap_btn = Button.new()
	_tap_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tap_btn.flat = true
	_tap_btn.modulate.a = 0.0
	_tap_btn.focus_mode = Control.FOCUS_NONE
	_tap_btn.pressed.connect(func() -> void:
		if _waiting:
			_waiting = false
			line_finished.emit()
	)
	_wrap.add_child(_tap_btn)


func _rect_from_pct(pct: Rect2, w: float, h: float) -> Rect2:
	return Rect2(
		roundf(pct.position.x * w),
		roundf(pct.position.y * h),
		roundf(pct.size.x * w),
		roundf(pct.size.y * h)
	)


func show_line(speaker: String, text: String, portrait_key: String = "oldman", auto_wait: bool = true, portrait_override: Texture2D = null) -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_lbl.text = speaker
	_text_lbl.text = text
	var ptex: Texture2D = portrait_override
	if ptex == null:
		ptex = _resolve_portrait(portrait_key)
	_portrait.texture = ptex
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hint_lbl.visible = auto_wait
	if auto_wait:
		_waiting = true
		await line_finished


func _resolve_portrait(portrait_key: String) -> Texture2D:
	if portrait_key == "guard" or portrait_key == "woman":
		var dyn: Texture2D = CUSTOMER_SCRIPT.get_portrait_for_type(portrait_key) as Texture2D
		if dyn != null:
			return dyn
	return _load_tex("%s%s.png" % [PORTRAIT_DIR, portrait_key])


func hide_dialogue() -> void:
	_waiting = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
