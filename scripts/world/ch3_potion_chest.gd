extends Area2D

# Rương Bình Máu Parkour ngẫu nhiên (prop_ch3_chest_4f.png, 64x64, 2x2 = 4 frame)
const SHEET_PATH: String = "res://assets/dark_sheets/prop_ch3_chest_4f.png"
const POTION_PATH: String = "res://assets/pixel16/hub/potions/small_hp_potion.png"
const TEX_FIREFLY: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")

static var _cached_sheet_tex: Texture2D = null
static var _cached_potion_tex: Texture2D = null

var _opened: bool = false
var _time: float = 0.0
var _anim: AnimatedSprite2D = null
var _glow: Sprite2D = null
var _open_tween: Tween = null


func _ready() -> void:
	z_index = 18
	collision_layer = 16
	collision_mask = 2

	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(28.0, 24.0)
	col.shape = sh
	col.position = Vector2(0.0, -12.0)
	add_child(col)

	# Ánh sáng mảnh phía sau (không khối tròn đục)
	_glow = Sprite2D.new()
	_glow.texture = TEX_FIREFLY
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add_m
	_glow.position = Vector2(0.0, -16.0)
	_glow.scale = Vector2(4.0, 1.2)
	_glow.modulate = Color(1.0, 0.90, 0.45, 0.0)
	_glow.z_index = -1
	add_child(_glow)

	_anim = AnimatedSprite2D.new()
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(0.0, -14.0)
	_anim.sprite_frames = _build_frames()
	add_child(_anim)
	_anim.play("closed")
	# Nạp sẵn icon thưởng ngay từ _ready: mở rương giữa combat không gọi load() nữa.
	_get_potion_tex()

	body_entered.connect(_on_body_entered)


func _exit_tree() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null
	_cached_sheet_tex = null
	_cached_potion_tex = null


func _get_sheet_tex() -> Texture2D:
	if _cached_sheet_tex != null and is_instance_valid(_cached_sheet_tex):
		return _cached_sheet_tex
	if ResourceLoader.exists(SHEET_PATH):
		_cached_sheet_tex = load(SHEET_PATH) as Texture2D
	if _cached_sheet_tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(SHEET_PATH))
		if im != null:
			_cached_sheet_tex = ImageTexture.create_from_image(im)
	return _cached_sheet_tex


func _get_potion_tex() -> Texture2D:
	if _cached_potion_tex != null and is_instance_valid(_cached_potion_tex):
		return _cached_potion_tex
	if ResourceLoader.exists(POTION_PATH):
		_cached_potion_tex = load(POTION_PATH) as Texture2D
	if _cached_potion_tex == null:
		var im := Image.load_from_file(ProjectSettings.globalize_path(POTION_PATH))
		if im != null:
			_cached_potion_tex = ImageTexture.create_from_image(im)
	return _cached_potion_tex


func _build_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var tex := _get_sheet_tex()
	sf.add_animation("closed")
	sf.set_animation_loop("closed", false)
	sf.add_animation("open")
	sf.set_animation_speed("open", 8.0)
	sf.set_animation_loop("open", false)
	sf.add_animation("opened")
	sf.set_animation_loop("opened", false)
	if tex != null:
		var cells: Array[AtlasTexture] = []
		for i in range(4):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 2) * 32, (i / 2) * 32, 32, 32)
			cells.append(at)
		sf.add_frame("closed", cells[0])
		for c in cells:
			sf.add_frame("open", c)
		sf.add_frame("opened", cells[3])
	return sf


func _process(delta: float) -> void:
	_time += delta
	if _opened:
		return
	if _glow != null and is_instance_valid(_glow):
		_glow.modulate.a = 0.10 + sin(_time * 3.8) * 0.06


func _on_body_entered(body: Node) -> void:
	if _opened or body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player"):
		open_chest(body)


func open_chest(player: Node = null) -> void:
	if _opened:
		return
	_opened = true
	monitoring = false
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "chest_open")

	# Lớp 4: tia sáng mảnh additive phía sau rương
	if _glow != null and is_instance_valid(_glow):
		_glow.scale = Vector2(0.8, 0.2)
		_glow.modulate = Color(1.0, 0.92, 0.48, 0.7)
		var twg := create_tween()
		twg.set_parallel(true)
		twg.tween_property(_glow, "scale", Vector2(6.5, 1.4), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		twg.tween_property(_glow, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Lớp 1+2+3: rung -> phồng/nén -> bật nắp + nảy
	if _anim != null and is_instance_valid(_anim):
		_anim.scale = Vector2.ONE
		_anim.position = Vector2(0.0, -14.0)
		if _open_tween != null and _open_tween.is_valid():
			_open_tween.kill()
		_open_tween = create_tween()
		_open_tween.tween_property(_anim, "position:x", 1.5, 0.03)
		_open_tween.tween_property(_anim, "position:x", -1.5, 0.03)
		_open_tween.tween_property(_anim, "position:x", 1.5, 0.03)
		_open_tween.tween_property(_anim, "position:x", -1.5, 0.03)
		_open_tween.tween_property(_anim, "position:x", 0.0, 0.03)
		_open_tween.tween_property(_anim, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(_anim, "scale", Vector2(1.18, 0.84), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_open_tween.tween_callback(func() -> void:
			if _anim != null and is_instance_valid(_anim):
				_anim.play("open")
		)
		_open_tween.tween_property(_anim, "scale", Vector2(0.96, 1.08), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(_anim, "scale", Vector2(1.0, 1.0), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Lớp 6: chữ pixel gọn nổi lên trên đầu rương rồi mờ
	_spawn_reward_label()

	# Lớp 5: icon bình máu bay lên, lắc/xoay nhẹ, dừng 0.25s rồi thu vào Ông Lão và cộng +1
	await _reward_pop_and_collect(player)
	if not is_instance_valid(self) or not is_inside_tree():
		return

	# Khoá frame mở
	if _anim != null and is_instance_valid(_anim):
		_anim.play("opened")


func _spawn_reward_label() -> void:
	var lbl := Label.new()
	lbl.text = "+1 BÌNH MÁU"
	lbl.z_index = 40
	lbl.position = Vector2(-28.0, -42.0)
	lbl.size = Vector2(56.0, 10.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.52, 0.52, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.modulate.a = 0.0
	add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.08)
	tw.tween_property(lbl, "position:y", lbl.position.y - 12.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.2)
	tw.chain().tween_property(lbl, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _reward_pop_and_collect(player: Node) -> void:
	var icon := Sprite2D.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = _get_potion_tex()
	icon.position = Vector2(0.0, -18.0)
	icon.scale = Vector2(0.75, 0.75)
	icon.z_index = 41
	icon.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(icon)

	var tw := create_tween()
	tw.tween_property(icon, "modulate:a", 1.0, 0.05)
	tw.tween_property(icon, "position:y", -38.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(icon, "rotation_degrees", -10.0, 0.05)
	tw.tween_property(icon, "rotation_degrees", 10.0, 0.08)
	tw.tween_property(icon, "rotation_degrees", 0.0, 0.05)
	tw.tween_interval(0.25)
	if tw != null and is_instance_valid(self):
		await tw.finished
	if not is_instance_valid(self) or not is_inside_tree():
		if is_instance_valid(icon):
			icon.queue_free()
		return

	var target_pos := Vector2(0.0, -52.0)
	if player != null and is_instance_valid(player):
		target_pos = to_local(player.global_position + Vector2(0.0, -18.0))

	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(icon, "position", target_pos, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.tween_property(icon, "scale", Vector2(0.25, 0.25), 0.18)
	tw2.tween_property(icon, "modulate:a", 0.2, 0.18)
	await tw2.finished
	if not is_instance_valid(self) or not is_inside_tree():
		if is_instance_valid(icon):
			icon.queue_free()
		return

	_give_potion(player)
	if is_instance_valid(icon):
		icon.queue_free()


func _give_potion(player: Node) -> void:
	var has_player: bool = player != null and is_instance_valid(player)
	if has_player and player.has_method("_sync_potions_from_inventory"):
		player.call("_sync_potions_from_inventory")
	# Single Writer: cộng bình máu qua GameState (tự clamp MAX_POTIONS + emit signal HUD).
	var added: int = GameState.add_potion(1)
	if added <= 0:
		return
	if has_player:
		if player.has_method("_sync_potions_from_inventory"):
			player.call("_sync_potions_from_inventory")
		if player.has_method("_emit_hud_stats"):
			player.call("_emit_hud_stats")
	GameState.status_message.emit("Nhặt được +1 Bình Máu")
