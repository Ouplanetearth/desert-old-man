extends Node2D

const PANEL_PATH: String = "res://assets/pixel16/shop/ui_shop_trade_panel.png"

@onready var cam: Camera2D = $Camera2D
@onready var oldman_spr: AnimatedSprite2D = $OldManSprite
@onready var boy_spr: AnimatedSprite2D = $DreamBoySprite
@onready var unlock_vfx: AnimatedSprite2D = $SkillUnlockVfx
@onready var dialogue_ui: Control = $UILayer/DialogueBoxUI
@onready var skill_overlay: Control = $UILayer/SkillPanelOverlay
@onready var btn_skip: Button = $UILayer/BtnSkipNight

var _milestone: int = 4
var _base_zoom: Vector2 = Vector2.ONE
var _busy: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	if GameState.has_meta("active_dream_milestone"):
		_milestone = int(GameState.get_meta("active_dream_milestone"))
		GameState.remove_meta("active_dream_milestone")
	else:
		_milestone = maxi(4, int(floor(float(GameState.stages_cleared) / 4.0)) * 4)

	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_main_theme"):
		mm.call("play_main_theme", 0.8, -5.0)

	_update_base_zoom()
	get_viewport().size_changed.connect(_update_base_zoom)
	_setup_animations()
	btn_skip.pressed.connect(_finish_and_return_morning)
	skill_overlay.visible = false
	skill_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	call_deferred("_run_dream_sequence")


func _update_base_zoom() -> void:
	if cam == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var min_z: float = maxf(1.0, maxf(vp.x / 480.0, vp.y / 270.0))
	_base_zoom = Vector2(min_z, min_z)
	if not _busy:
		cam.zoom = _base_zoom
		cam.position = Vector2(240.0, 135.0)


func _setup_animations() -> void:
	# Ông lão đứng yên hướng về Cậu Bé
	var om_sf := SpriteFrames.new()
	if om_sf.has_animation("default"):
		om_sf.remove_animation("default")
	om_sf.add_animation("idle")
	om_sf.set_animation_speed("idle", 2.0)
	om_sf.set_animation_loop("idle", true)
	var t_om := _load_tex("res://assets/pixel16/shop/oldman_brew/brew_0.png")
	if t_om != null:
		om_sf.add_frame("idle", t_om)
	oldman_spr.sprite_frames = om_sf
	oldman_spr.play("idle")

	# Cậu Bé xuất hiện + idle 4f
	var b_sf := SpriteFrames.new()
	if b_sf.has_animation("default"):
		b_sf.remove_animation("default")
	_add_seq(b_sf, "appear", "res://assets/pixel16/dream/boy_appear/appear_", 4, 6.0, false)
	_add_seq(b_sf, "idle", "res://assets/pixel16/dream/boy_idle/idle_", 4, 5.0, true)
	boy_spr.sprite_frames = b_sf
	boy_spr.visible = false

	# VFX mở khóa Skill 4f
	var u_sf := SpriteFrames.new()
	if u_sf.has_animation("default"):
		u_sf.remove_animation("default")
	_add_seq(u_sf, "unlock", "res://assets/pixel16/dream/skill_unlock/unlock_", 4, 7.5, false)
	unlock_vfx.sprite_frames = u_sf
	unlock_vfx.visible = false


func _run_dream_sequence() -> void:
	_busy = true
	await get_tree().create_timer(0.55, true, false, true).timeout
	if not is_inside_tree():
		return

	# Cậu Bé hiện hình & camera đẩy mượt từ toàn cảnh trăng sao (1.0x) -> 1.35x gần 2 nhân vật
	boy_spr.visible = true
	boy_spr.play("appear")
	GameState.focus_camera(cam, Vector2(242.0, 146.0), 1.35, 1.15, self)
	_play_sfx("heal_potion", -2.0)
	await boy_spr.animation_finished
	if not is_inside_tree():
		return
	boy_spr.play("idle")

	await dialogue_ui.call("show_line", "CẬU BÉ TRONG MƠ", "Ông đã vượt qua mốc %d ải... Bóng tối Hormaruin đang dần tỉnh giấc." % _milestone, "dream_boy", true)
	if not is_inside_tree():
		return
	await dialogue_ui.call("show_line", "ÔNG LÃO", "Cậu là ai? Nguồn sức mạnh quen thuộc này...", "oldman", true)
	if not is_inside_tree():
		return
	await dialogue_ui.call("show_line", "CẬU BÉ TRONG MƠ", "Hãy chọn một cổ kỹ để truyền lại... hoặc nghỉ ngơi trở về sáng mai.", "dream_boy", true)
	if not is_inside_tree():
		return
	dialogue_ui.call("hide_dialogue")
	_open_skill_panel()


func _open_skill_panel() -> void:
	for c in skill_overlay.get_children():
		c.queue_free()
	skill_overlay.visible = true
	skill_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	skill_overlay.add_child(dim)

	var panel := Control.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -208.0
	panel.offset_top = -112.0
	panel.offset_right = 208.0
	panel.offset_bottom = 112.0
	skill_overlay.add_child(panel)

	var bg := TextureRect.new()
	bg.texture = _load_tex(PANEL_PATH)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bg)

	var title := _make_label("KỸ NĂNG GIẤC MƠ  (Vàng: %d)" % GameState.moli, Vector2(28, 16), Vector2(310, 18), 9, Color(0.75, 0.94, 1.0))
	panel.add_child(title)

	var list: Array = GameState.DREAM_SKILLS
	for i in range(list.size()):
		var sk: Dictionary = list[i]
		var col_idx: int = 0 if i < 3 else 1
		var row_idx: int = i % 3
		var card := Panel.new()
		card.position = Vector2(24.0 + float(col_idx) * 190.0, 40.0 + float(row_idx) * 48.0)
		card.size = Vector2(178.0, 44.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.10, 0.18, 0.92)
		sb.border_color = Color(0.54, 0.78, 1.0, 0.85)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		card.add_theme_stylebox_override("panel", sb)
		panel.add_child(card)

		var icon := TextureRect.new()
		icon.texture = _load_tex(str(sk["icon"]))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.position = Vector2(4, 5)
		icon.size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(icon)

		var sid: String = str(sk["id"])
		var sname: String = str(sk["name"])
		var sdesc: String = str(sk["desc"])
		var price: int = int(sk["price"])
		var owned: bool = GameState.has_dream_skill(sid)

		card.add_child(_make_label(sname, Vector2(41, 3), Vector2(92, 13), 7, Color(1.0, 0.94, 0.72)))
		var dl := _make_label(sdesc, Vector2(41, 16), Vector2(94, 24), 5, Color(0.84, 0.92, 1.0))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(dl)

		if owned:
			card.add_child(_make_label("ĐÃ HỌC", Vector2(134, 15), Vector2(42, 14), 6, Color(0.46, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER))
		else:
			var can_buy: bool = GameState.moli >= price
			var b := _make_btn("%dg" % price, Vector2(134, 11), Vector2(40, 22), Color(0.20, 0.44, 0.68) if can_buy else Color(0.28, 0.28, 0.32), 7)
			b.disabled = not can_buy
			var cap_id := sid
			var cap_name := sname
			b.pressed.connect(func() -> void:
				_on_unlock_skill(cap_id, cap_name)
			)
			card.add_child(b)

	var skip_b := _make_btn("SKIP QUA ĐÊM (VỀ TIỆM SÁNG MAI)", Vector2(104, 186), Vector2(208, 22), Color(0.36, 0.26, 0.46), 7)
	skip_b.pressed.connect(_finish_and_return_morning)
	panel.add_child(skip_b)


func _on_unlock_skill(skill_id: String, skill_name: String) -> void:
	if not GameState.unlock_dream_skill(skill_id):
		return
	skill_overlay.visible = false
	skill_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_vfx.visible = true
	unlock_vfx.frame = 0
	unlock_vfx.play("unlock")
	_play_sfx("chest_open", 0.5)
	GameState.focus_camera(cam, Vector2(240.0, 144.0), 1.48, 0.42, self)
	await unlock_vfx.animation_finished
	unlock_vfx.visible = false
	if not is_inside_tree():
		return
	await dialogue_ui.call("show_line", "CẬU BÉ TRONG MƠ", "Đã truyền thụ [%s]! Hãy dùng nó để bảo vệ Hormaruin." % skill_name, "dream_boy", true)
	dialogue_ui.call("hide_dialogue")
	_finish_and_return_morning()


func _finish_and_return_morning() -> void:
	GameState.mark_dream_milestone_seen(_milestone)
	ShopManager.set_morning_after_dream()
	_play_sfx("heal_potion", -1.5)
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.go_to_shop("Sáng Hôm Sau — Tiệm Thuốc Hormaruin")


func _add_seq(sf: SpriteFrames, anim_name: String, prefix: String, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for i in range(count):
		var t := _load_tex("%s%d.png" % [prefix, i])
		if t != null:
			sf.add_frame(anim_name, t)


func _make_btn(txt: String, pos: Vector2, sz: Vector2, col: Color, fsz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fsz)
	b.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.75, 0.90, 1.0, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = col.lightened(0.14)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	return b


func _make_label(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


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


func _play_sfx(id: String, vol: float = 0.0) -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", id, vol)
