extends RefCounted

const BG_PATH: String = "res://assets/dark_sheets/menu_bg_desert_ruins.png"
const SKY_FX_PATH: String = "res://assets/dark_sheets/sheet_menu_sky_fx.png"
const LOGO_UI_PATH: String = "res://assets/dark_sheets/sheet_menu_logo_ui.png"

static var _cache: Dictionary = {}


static func get_menu_assets() -> Dictionary:
	if _cache.has("bg") and _cache.has("logo") and _cache.has("cloud_heavy"):
		return _cache

	var bg_tex := _load_bg_texture()
	_cache["bg"] = bg_tex

	_load_sky_fx_into_cache()
	_load_logo_ui_into_cache()

	_log_summary()
	return _cache


static func get_ui_buttons() -> Dictionary:
	if not _cache.has("btn_normal"):
		_load_logo_ui_into_cache()
	return {
		"btn_normal": _cache.get("btn_normal", null),
		"btn_hover": _cache.get("btn_hover", null),
		"btn_sq": _cache.get("btn_sq", null),
		"divider": _cache.get("divider", null),
	}


static func _log_summary() -> void:
	var parts: Array[String] = []
	for key in ["bg", "cloud_heavy", "cloud_wisp", "moon_flare", "lightning_1", "lightning_2", "wind_streaks", "logo", "btn_normal", "btn_hover", "btn_sq", "divider"]:
		var tex: Texture2D = _cache.get(key, null)
		if tex != null:
			parts.append("%s=%dx%d" % [key, tex.get_width(), tex.get_height()])
		else:
			parts.append("%s=MISSING" % key)
	var ravens: Array = _cache.get("raven_frames", [])
	var r_info: Array[String] = []
	for r in ravens:
		if r is Texture2D:
			r_info.append("%dx%d" % [r.get_width(), r.get_height()])
	print("[MenuArt] ", " | ".join(parts), " | ravens=[", ",".join(r_info), "]")


static func _load_image_android(res_path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and img.get_width() > 0 and img.get_height() > 0:
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			return img
	if FileAccess.file_exists(res_path):
		var img2 := Image.new()
		if img2.load(res_path) == OK and img2.get_width() > 0 and img2.get_height() > 0:
			if img2.get_format() != Image.FORMAT_RGBA8:
				img2.convert(Image.FORMAT_RGBA8)
			return img2
	var res = load(res_path)
	if res is Texture2D:
		var timg: Image = (res as Texture2D).get_image()
		if timg != null and timg.get_width() > 0 and timg.get_height() > 0:
			var dup := timg.duplicate() as Image
			if dup.get_format() != Image.FORMAT_RGBA8:
				dup.convert(Image.FORMAT_RGBA8)
			return dup
	push_warning("[MenuArt] Failed to load: " + res_path)
	return null


static func _load_bg_texture() -> ImageTexture:
	var img := _load_image_android(BG_PATH)
	if img == null:
		return null
	_patch_bg_corner_star(img)
	# Resize cleanly with NEAREST to 960x540 (2x of 480x270) for fast Android upload & crisp pixels
	if img.get_width() > 960 or img.get_height() > 540:
		img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


static func _patch_bg_corner_star(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var sx0: int = clampi(int(round(w * 0.935)), 0, w - 1)
	var sy0: int = clampi(int(round(h * 0.888)), 0, h - 1)
	var sx1: int = clampi(int(round(w * 0.982)), sx0 + 1, w)
	var sy1: int = clampi(int(round(h * 0.965)), sy0 + 1, h)
	var pw: int = sx1 - sx0
	var ph: int = sy1 - sy0
	var shift_x: int = clampi(int(round(w * 0.048)), 16, sx0)
	for y in range(sy0, sy1):
		var ty: float = float(y - sy0) / float(maxi(1, ph - 1))
		var wy: float = minf(minf(ty * 6.0, (1.0 - ty) * 6.0), 1.0)
		for x in range(sx0, sx1):
			var tx: float = float(x - sx0) / float(maxi(1, pw - 1))
			var wx: float = minf(minf(tx * 6.0, (1.0 - tx) * 6.0), 1.0)
			var dst_c: Color = img.get_pixel(x, y)
			var src_c: Color = img.get_pixel(maxi(0, x - shift_x), y)
			# Replace bright neutral Gemini star cleanly with matching dark cliff stone
			var is_star: bool = dst_c.r > 0.38 and dst_c.g > 0.38 and dst_c.b > 0.38 and absf(dst_c.r - dst_c.b) < 0.10
			var blend: float = 1.0 if is_star else clampf(wx * wy * 0.92, 0.0, 1.0)
			if is_star or (absf(dst_c.r - src_c.r) + absf(dst_c.g - src_c.g) > 0.08):
				img.set_pixel(x, y, dst_c.lerp(src_c, blend))


static func _load_sky_fx_into_cache() -> void:
	var img := _load_image_android(SKY_FX_PATH)
	if img == null:
		return
	# Clear the small neutral star watermark overlapping the wind_streaks lower-right area
	_strip_sky_fx_star(img)

	_cache["cloud_heavy"] = _slice_clean(img, 0.02, 0.08, 0.40, 0.44, 0.045, 260, true)
	_cache["cloud_wisp"] = _slice_clean(img, 0.41, 0.12, 0.73, 0.42, 0.045, 220, true)
	_cache["moon_flare"] = _slice_clean(img, 0.74, 0.04, 0.98, 0.48, 0.032, 220, true)
	_cache["lightning_1"] = _slice_clean(img, 0.04, 0.52, 0.20, 0.96, 0.032, 240, true)
	_cache["lightning_2"] = _slice_clean(img, 0.21, 0.52, 0.40, 0.96, 0.032, 240, true)
	_cache["wind_streaks"] = _slice_clean(img, 0.74, 0.55, 0.95, 0.92, 0.045, 200, true)

	# 4 raven frames cleanly isolated (exact safe windows inside x: 0.42..0.73, y: 0.62..0.82)
	var raven_boxes: Array = [
		[0.425, 0.650, 0.496, 0.805],
		[0.497, 0.650, 0.577, 0.805],
		[0.578, 0.650, 0.648, 0.805],
		[0.649, 0.650, 0.725, 0.805],
	]
	var ravens: Array[Texture2D] = []
	for rb in raven_boxes:
		var rt := _slice_clean(img, float(rb[0]), float(rb[1]), float(rb[2]), float(rb[3]), 0.05, 48, true)
		if rt != null:
			ravens.append(rt)
	_cache["raven_frames"] = ravens


static func _strip_sky_fx_star(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var x0: int = clampi(int(round(w * 0.888)), 0, w - 1)
	var y0: int = clampi(int(round(h * 0.808)), 0, h - 1)
	var x1: int = clampi(int(round(w * 0.932)), x0 + 1, w)
	var y1: int = clampi(int(round(h * 0.878)), y0 + 1, h)
	var cx: float = float(x0 + x1) * 0.5
	var cy: float = float(y0 + y1) * 0.5
	var rx: float = maxf(1.0, float(x1 - x0) * 0.52)
	var ry: float = maxf(1.0, float(y1 - y0) * 0.52)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c: Color = img.get_pixel(x, y)
			var neutral: bool = absf(c.r - c.g) < 0.11 and absf(c.r - c.b) < 0.11 and c.r > 0.10
			# Clear diamond/star center & neutral grey watermark pixels without erasing warm wind streaks
			var md: float = absf(float(x) - cx) / rx + absf(float(y) - cy) / ry
			if neutral or (md < 0.90 and c.r > 0.30 and absf(c.r - c.b) < 0.16):
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))


static func _load_logo_ui_into_cache() -> void:
	var img := _load_image_android(LOGO_UI_PATH)
	if img == null:
		return
	# Hard-erase bottom-right Gemini watermark corner right away
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(int(h * 0.86), h):
		for x in range(int(w * 0.935), w):
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))

	_cache["logo"] = _slice_clean(img, 0.20, 0.03, 0.80, 0.70, 0.045, 420, true)
	_cache["btn_normal"] = _slice_clean(img, 0.04, 0.72, 0.30, 0.96, 0.045, 220, true)
	_cache["btn_hover"] = _slice_clean(img, 0.31, 0.72, 0.57, 0.96, 0.045, 220, true)
	_cache["btn_sq"] = _slice_clean(img, 0.58, 0.72, 0.71, 0.96, 0.045, 96, true)
	var div_tex := _slice_clean(img, 0.72, 0.72, 0.938, 0.96, 0.045, 240, true)
	_cache["divider"] = div_tex


static func _slice_clean(src: Image, x0r: float, y0r: float, x1r: float, y1r: float, black_thr: float, max_dim: int, do_trim: bool) -> ImageTexture:
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var x0: int = clampi(int(round(sw * x0r)), 0, sw - 1)
	var y0: int = clampi(int(round(sh * y0r)), 0, sh - 1)
	var x1: int = clampi(int(round(sw * x1r)), x0 + 1, sw)
	var y1: int = clampi(int(round(sh * y1r)), y0 + 1, sh)
	var rw: int = x1 - x0
	var rh: int = y1 - y0
	if rw <= 0 or rh <= 0:
		return null

	var reg := Image.create(rw, rh, false, Image.FORMAT_RGBA8)
	reg.blit_rect(src, Rect2i(x0, y0, rw, rh), Vector2i.ZERO)

	# Downscale BEFORE flood-fill for blazing-fast Android startup while staying 100% NEAREST pixel-crisp
	if max_dim > 0 and (rw > max_dim or rh > max_dim):
		var sc: float = float(max_dim) / float(maxi(rw, rh))
		var nw: int = maxi(1, int(round(rw * sc)))
		var nh: int = maxi(1, int(round(rh * sc)))
		reg.resize(nw, nh, Image.INTERPOLATE_NEAREST)

	_flood_fill_black(reg, black_thr)
	if do_trim:
		_trim_transparent(reg)
	if reg.get_width() <= 0 or reg.get_height() <= 0:
		return null
	return ImageTexture.create_from_image(reg)


static func _flood_fill_black(img: Image, thr: float) -> void:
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
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			continue
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var c: Color = img.get_pixel(p.x, p.y)
		if c.a <= 0.01 or (c.r <= thr and c.g <= thr and c.b <= thr):
			img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))
			if p.x + 1 < w: stack.append(Vector2i(p.x + 1, p.y))
			if p.x - 1 >= 0: stack.append(Vector2i(p.x - 1, p.y))
			if p.y + 1 < h: stack.append(Vector2i(p.x, p.y + 1))
			if p.y - 1 >= 0: stack.append(Vector2i(p.x, p.y - 1))


static func _trim_transparent(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var minx: int = w
	var miny: int = h
	var maxx: int = -1
	var maxy: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.01:
				if x < minx: minx = x
				if x > maxx: maxx = x
				if y < miny: miny = y
				if y > maxy: maxy = y
	if maxx < minx or maxy < miny:
		return
	var nw: int = maxx - minx + 1
	var nh: int = maxy - miny + 1
	if nw == w and nh == h:
		return
	var trimmed := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	trimmed.blit_rect(img, Rect2i(minx, miny, nw, nh), Vector2i.ZERO)
	img.copy_from(trimmed)
