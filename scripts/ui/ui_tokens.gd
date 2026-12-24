# ui_tokens.gd — Design Token UI đá-đồng (single source of truth)
# - Mô tả: Hằng số màu, kích thước, spacing và helper tạo StyleBoxFlat pixel art.
# - Quy tắc: CÓM HARDCODE mã màu lẻ ở scene mới. Luôn lấy từ Token này hoặc Theme gốc.
# - Theme gốc dự án phải dùng chung cho các UI chính qua ResourceProfile / default_theme_colors.

# ============================================================
# MÀU ĐÔ (Obsidian-Bronze palette)
# ============================================================

# Nền đá obsidian tối (dùng cho panel, background)
const COLOR_DARK_OBSIDIAN: Color = Color("#0a0a0a")  # Nền tối, đục xám đen

# Viền đồng cổ / vàng xỉn (dùng cho border, frame)
const COLOR_BRONZE_VINTAGE: Color = Color("#b8860b")  # Viền đồng cũ, vàng ếch

# Viền đồng cổ khi nhấn (pressed state)
const COLOR_BRONZE_PRESSED: Color = Color("#a0730a")  # Viền đồng nhấn deeper

# Viền đồng hổ phách (accent, nút chính)
const COLOR_BRONZE_ACCENT: Color = Color("#cd8500")  # Viền đồng hổ phách, nút chính

# Viền đồng hổ phách khi hover
const COLOR_BRONZE_ACCENT_HOVER: Color = Color("#daa520")  # Viền đồng hổ phách hover

# Viền đồng hổ phách khi disabled
const COLOR_BRONZE_ACCENT_DISABLED: Color = Color("#b8860b")  # Viền đồng disabled

# Font pixel tiếng Việt (màu trắng tinh)
const COLOR_FONT_PIXEL_VI: Color = Color("#ffffff")  # Font pixel cho tiếng Việt

# Màu chữ nhắc [E] tương tác
const COLOR_INTERACT_LABEL: Color = Color("#ffd700")  # Vàng kim tương tác [E]

# Màu popup / dialog background
const COLOR_POPUP_BG: Color = Color("#1a1a1a")  # Nền popup/đialog mờ

# Màu thanh foreground (health bar, v.v.)
const COLOR_FG: Color = Color("#ff6b6b")  # Màu foreground chính (đỏ ócni)

# Màu thanh background (health bar)
const COLOR_BG: Color = Color("#333333")  # Màu background thanh máu

# ============================================================
# KÍCH THƯỚC / SPACING
# ============================================================

# Kích thước nút chuẩn (pixel art)
const BUTTON_SIZE: Vector2 = Vector2(80, 32)  # Kích thước nút chính/phụ (px)

# Padding trong nút (trái/phải, trên/dưới)
const BUTTON_PADDING: Vector2 = Vector2(8, 6)

# Padding trong hộp thoại
const DIALOG_PADDING: Vector2 = Vector2(12, 8)

# Khoảng cách giữa các nút trong hàng
const BUTTON_GAP: float = 10.0

# Khoảng cách giữa các dòng trong popup
const POPUP_LINE_GAP: float = 6.0

# Khoảng cách tối thiểu quanh UI
const UI_MARGIN: float = 12.0

# ============================================================
# HELPER: StyleBoxFlat pixel art
# ============================================================

# Tạo StyleBoxFlat cho nút chính (primary button)
func stylebox_flat_primary_button() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_mode = StyleBoxFlat.DRAW_MODE_9_SLICE
	# 9-slice regions: left, top, right, bottom, h_gap, v_gap
	sb.border_left = 4
	sb.border_top = 4
	sb.border_right = 4
	sb.border_bottom = 4
	sb.h_gap = 2
	sb.v_gap = 2
	# Siền màu (border/background colors sẽ điền qua CanvasItem modulate hoặc ColorRect)
	# Màu nền bên trong (cap là màu gradient hoặc solid)
	sb.bg_color = COLOR_BRONZE_ACCENT
	# Viền
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	return sb

# Tạo StyleBoxFlat cho nút phụ (secondary button)
func stylebox_flat_secondary_button() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_mode = StyleBoxFlat.DRAW_MODE_9_SLICE
	sb.border_left = 3
	sb.border_top = 3
	sb.border_right = 3
	sb.border_bottom = 3
	sb.h_gap = 2
	sb.v_gap = 2
	sb.bg_color = COLOR_DARK_OBSIDIAN
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	return sb

# Tạo StyleBoxFlat cho hộp thoại / popup
func stylebox_flat_dialog() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_mode = StyleBoxFlat.DRAW_MODE_9_SLICE
	sb.border_left = 6
	sb.border_top = 6
	sb.border_right = 6
	sb.border_bottom = 6
	sb.h_gap = 4
	sb.v_gap = 4
	sb.bg_color = COLOR_POPUP_BG
	sb.border_color = COLOR_BRONZE_VINTAGE
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	return sb

# Tạo StyleBoxFlat cho prompt [E]
func stylebox_flat_prompt_e() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_mode = StyleBoxFlat.DRAW_MODE_9_SLICE
	sb.border_left = 3
	sb.border_top = 3
	sb.border_right = 3
	sb.border_bottom = 3
	sb.h_gap = 2
	sb.v_gap = 2
	sb.bg_color = COLOR_DARK_OBSIDIAN
	sb.border_color = COLOR_BRONZE_ACCENT
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	return sb

# ============================================================
# HELPER: Theme setup - apply tokens to CanvasItem
# ============================================================

# Áp dụng palette màu đá-đồng cho Control node
func apply_ui_theme_to_control(root: Control) -> void:
	# Màu nền mặc định
	root.background_color = COLOR_DARK_OBSIDIAN
	root.default_color = COLOR_FONT_PIXEL_VI
	root.font_size = 12  # Pixel font size cơ bản

	# Đối chiên qua.children
	for child in root.get_children():
		if child is Control:
			apply_ui_theme_to_control(child as Control)

# Helper kiểm tra theme có đang dùng token không (audit)
func verify_theme_uses_tokens() -> Array[String]:
	var issues: Array[String] = []
	# Quét scripts UI để check hardcode color
	var ui_dir: Path = Path("res://scripts/ui")
	if ui_dir.dir_exists():
		for gd_file in ui_dir.rglob("*.gd"):
			content: String = gd_file.read_text(encoding="utf-8")
			# Check hardcode Color(# hex) trong file GDScript
			import re
			hardcode_pattern = re.findall(r"Color\\(\"[a-fA-F0-9]{6}\"\)", content)
			for match in hardcode_pattern:
				issues.append("%s: Hardcode màu %s - nên dùng ui_tokens.gd COLOR_*" % (gd_file, match))
	return issues