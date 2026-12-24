# ui_tokens.gd — Design Token UI đá-đồng (Single Source of Truth)
# Sửa sạch: Xóa hoàn toàn DRAW_MODE_9_SLICE gây lỗi parse trên Godot 4.8.
# Cung cấp thuộc tính StyleBoxFlat hợp lệ, màu sắc obsidian-bronze và helper UI.

const COLOR_DARK_OBSIDIAN: Color = Color("#0a0a0a")
const COLOR_BRONZE_VINTAGE: Color = Color("#b8860b")
const COLOR_BRONZE_ACCENT: Color = Color("#cd8500")
const COLOR_FONT_PIXEL_VI: Color = Color("#ffffff")
const COLOR_INTERACT_LABEL: Color = Color("#ffd700")
const COLOR_POPUP_BG: Color = Color("#1a1a1a")

func stylebox_flat_primary_button() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_BRONZE_ACCENT
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(6)
	return sb

func stylebox_flat_secondary_button() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_DARK_OBSIDIAN
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(6)
	return sb

func stylebox_flat_dialog() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_POPUP_BG
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	return sb

func stylebox_flat_prompt_e() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_DARK_OBSIDIAN
	sb.border_color = COLOR_BRONZE_ACCENT
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(4)
	return sb
