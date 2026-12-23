class_name HubController
extends Node2D

const WORLD_W: float = 630.0
const WORLD_H: float = 270.0
const MOVE_SPEED: float = 96.0
const DOG_FOLLOW_DIST: float = 34.0
const DOG_SPEED: float = 84.0
const PLAYER_MIN_X: float = 20.0
const PLAYER_MAX_X: float = 610.0

var player_min_x: float = PLAYER_MIN_X
var player_max_x: float = PLAYER_MAX_X
const CANONICAL_HUMAN_H: float = 45.0

const TEX_BTN_LEFT: String = "res://assets/pixel16/ui/btn_left.png"
const TEX_BTN_RIGHT: String = "res://assets/pixel16/ui/btn_right.png"
const TEX_BTN_TALK: String = "res://assets/pixel16/ui/btn_talk.png"
const TEX_BTN_PAUSE: String = "res://assets/pixel16/ui/btn_pause.png"
const TEX_BTN_BACKPACK: String = "res://assets/dark_sheets/ui_backpack_btn.png"
const TEX_FONT: String = "res://assets/fonts/VT323-Regular.ttf"
const BACKPACK_UI_SCENE: PackedScene = preload("res://scenes/ui/BackpackUI.tscn")
const NPC_LIFE_AI_SCRIPT: GDScript = preload("res://scripts/world/npc_life_ai.gd")
const PROMPT_DIR: String = "res://assets/pixel16/hub/prompts/"
const OLDMAN_IDLE_DIR: String = "res://assets/pixel16/hub/oldman_idle_8f/"
const OLDMAN_WALK_DIR: String = "res://assets/pixel16/hub/oldman_walk_8f/"
const OLDMAN_BREW_DIR: String = "res://assets/pixel16/hub/oldman_brew_8f/"
const DOG_WALK_DIR: String = "res://assets/pixel16/hub/dog_walk_8f/"
const FRAMES_8: Array[String] = [
	"frame_0", "frame_1", "frame_2", "frame_3",
	"frame_4", "frame_5", "frame_6", "frame_7",
]
const VFX_DIR: String = "res://assets/pixel16/hub/vfx/"

@export var scene_title: String = "Hormaruin"
@export var bg_day_path: String = ""
@export var bg_dusk_path: String = ""
@export var bg_night_path: String = ""
@export var floor_y: float = 220.0
@export var left_edge_scene: String = ""
@export var left_edge_label: String = ""
@export var left_edge_spawn_x: float = 576.0
@export var right_edge_scene: String = ""
@export var right_edge_label: String = ""
@export var right_edge_spawn_x: float = 54.0
@export var is_exterior: bool = true
@export var default_spawn_x: float = 120.0
@export var carry_lantern_at_night: bool = false

var _bg_day: Sprite2D = null
var _bg_dusk: Sprite2D = null
var _bg_night: Sprite2D = null
var _cam: Camera2D = null
var _player_body: CharacterBody2D = null
var _player_spr: AnimatedSprite2D = null
var _player_shadow: Sprite2D = null
var _dog_spr: AnimatedSprite2D = null
var _dog_shadow: Sprite2D = null
var _actor_sprites: Array[CanvasItem] = []
var _life_npcs: Array[Node] = []
var _prompt_wrap: Node2D = null
var _prompt_icon: Sprite2D = null
var _prompt_lbl: Label = null
var _props_root: Node2D = null
var _npc_root: Node2D = null
var _fx_root: Node2D = null

var _ui_layer: CanvasLayer = null
var _top_left: Control = null
var _top_right: Control = null
var _bottom_left: Control = null
var _bottom_right: Control = null
var _gold_lbl: Label = null
var _day_lbl: Label = null
var _hp_lbl: Label = null
var _loc_lbl: Label = null
var _toast_lbl: Label = null
var _btn_left: TouchScreenButton = null
var _btn_right: TouchScreenButton = null
var _btn_interact: TouchScreenButton = null
var _btn_action: TouchScreenButton = null
var _btn_backpack: TouchScreenButton = null
var _backpack_dot: ColorRect = null
var _btn_pause: TouchScreenButton = null
var _backpack_ui: Control = null
var _pause_overlay: Control = null

var _zones: Array[Dictionary] = []
var _active_zone: Dictionary = {}
var _left_held: bool = false
var _right_held: bool = false
var _facing_left: bool = false
var _player_locked: bool = false
var _cam_event_active: bool = false
var _transitioning: bool = false
var _toast_timer: float = 0.0
var _dust_timer: float = 0.0
var _wind_timer: float = 2.8
var _dog_idle_timer: float = 3.0
var _dog_state: String = "sit"
var _action_override_timer: float = 0.0
var _tex_cache: Dictionary = {}
var _wind_frames: SpriteFrames = null
var _dust_frames: SpriteFrames = null
var _pixel_font: Font = null
var _clock: Node = null


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	GameState.current_scene_is_shop = true
	if ResourceLoader.exists(TEX_FONT):
		_pixel_font = load(TEX_FONT) as Font

	_clock = get_node_or_null("/root/DayNightClock")
	if _clock != null and _clock.has_method("set_hub_active"):
		_clock.call("set_hub_active", true)

	# Giữ nguyên mix MusicManager: ost_main_theme.ogg tại -6.0 dB trong Shop/Village
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_main_theme"):
		mm.call("play_main_theme", 0.65, -6.0)
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", false, 0.25)

	_build_base_world()
	_build_player_and_dog()
	_build_prompt()
	_build_shared_fx_frames()
	_build_hud()

	GameState.moli_changed.connect(_on_moli_changed)
	get_viewport().size_changed.connect(_update_camera_layout)

	var sx: float = default_spawn_x
	if GameState.pending_hub_spawn_x >= 0.0:
		sx = GameState.pending_hub_spawn_x
		_facing_left = GameState.pending_hub_facing_left
		GameState.pending_hub_spawn_x = -1.0
		GameState.pending_hub_facing_left = false
	sx = clampf(sx, player_min_x + 6.0, player_max_x - 6.0)
	_player_body.position = Vector2(sx, floor_y_at(sx))
	_player_spr.flip_h = _facing_left
	var dog_off: float = DOG_FOLLOW_DIST if _facing_left else -DOG_FOLLOW_DIST
	var dx: float = clampf(sx + dog_off, player_min_x, player_max_x)
	_dog_spr.position = Vector2(dx, floor_y_at(dx))
	_dog_spr.flip_h = _facing_left

	_setup_scene_content()
	_update_day_dusk_night_visuals()
	_update_camera_layout()
	_update_camera_follow(true)
	_refresh_hud_stats()
	_save_hub_resume_point()
	_on_scene_entered()
	GameState.apply_decorative_mouse_ignore(self)

func _exit_tree() -> void:
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "shop", false)
		_clock.call("set_paused_reason", "pause", false)
		_clock.call("set_paused_reason", "backpack", false)
	# Gỡ listener tới Autoload/Viewport.
	if GameState.moli_changed.is_connected(_on_moli_changed):
		GameState.moli_changed.disconnect(_on_moli_changed)
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_update_camera_layout):
		vp.size_changed.disconnect(_update_camera_layout)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		if inv.has_signal("inventory_changed") and inv.is_connected("inventory_changed", _refresh_backpack_dot):
			inv.disconnect("inventory_changed", _refresh_backpack_dot)
		if inv.has_signal("new_item_marked") and inv.is_connected("new_item_marked", _refresh_backpack_dot):
			inv.disconnect("new_item_marked", _refresh_backpack_dot)


func _on_moli_changed(_v: int) -> void:
	_refresh_hud_stats()


func _setup_scene_content() -> void:
	pass


func _on_scene_entered() -> void:
	if scene_title != "":
		show_toast(scene_title, 1.8)


func floor_y_at(_x: float) -> float:
	return floor_y


func _make_bg_layer(layer_name: String, path: String, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = layer_name
	sp.centered = false
	sp.position = Vector2.ZERO
	sp.z_index = z
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if path != "":
		sp.texture = _load_tex(path)
	add_child(sp)
	return sp


func _build_base_world() -> void:
	# 3 lớp nền 21:9 xếp chồng pixel-aligned (Day đáy, Dusk giữa, Night trên) — KHÔNG dùng CanvasModulate lên nền
	var d_path: String = bg_day_path if bg_day_path != "" else bg_night_path
	var s_path: String = bg_dusk_path if bg_dusk_path != "" else d_path
	var n_path: String = bg_night_path if bg_night_path != "" else d_path
	_bg_day = _make_bg_layer("BgDay", d_path, -12)
	_bg_dusk = _make_bg_layer("BgDusk", s_path, -11)
	_bg_night = _make_bg_layer("BgNight", n_path, -10)
	_bg_day.modulate.a = 1.0
	_bg_dusk.modulate.a = 0.0
	_bg_night.modulate.a = 0.0

	_props_root = Node2D.new()
	_props_root.name = "Props"
	_props_root.z_index = 2
	add_child(_props_root)

	_npc_root = Node2D.new()
	_npc_root.name = "NPCs"
	_npc_root.z_index = 8
	add_child(_npc_root)

	_fx_root = Node2D.new()
	_fx_root.name = "FX"
	_fx_root.z_index = 22
	add_child(_fx_root)

	var floor_body := StaticBody2D.new()
	floor_body.name = "FloorBounds"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var f_shape := RectangleShape2D.new()
	f_shape.size = Vector2(WORLD_W + 40.0, 48.0)
	var f_col := CollisionShape2D.new()
	f_col.shape = f_shape
	f_col.position = Vector2(WORLD_W * 0.5, floor_y + 24.0)
	floor_body.add_child(f_col)
	for wx in [-8.0, WORLD_W + 8.0]:
		var w_shape := RectangleShape2D.new()
		w_shape.size = Vector2(16.0, WORLD_H)
		var w_col := CollisionShape2D.new()
		w_col.shape = w_shape
		w_col.position = Vector2(wx, WORLD_H * 0.5)
		floor_body.add_child(w_col)
	add_child(floor_body)

	_cam = Camera2D.new()
	_cam.name = "Camera2D"
	_cam.enabled = true
	_cam.position_smoothing_enabled = false
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = int(WORLD_W)
	_cam.limit_bottom = int(WORLD_H)
	_cam.position = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	add_child(_cam)


func _build_player_and_dog() -> void:
	var sh_tex := _load_tex("res://assets/pixel16/vfx/shadow_blob.png")

	_dog_shadow = Sprite2D.new()
	_dog_shadow.texture = sh_tex
	_dog_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dog_shadow.scale = Vector2(1.08, 0.48)
	_dog_shadow.modulate = Color(0.05, 0.03, 0.05, 0.52)
	_dog_shadow.z_index = 9
	add_child(_dog_shadow)

	_dog_spr = AnimatedSprite2D.new()
	_dog_spr.name = "CompanionDog"
	_dog_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dog_spr.centered = true
	_dog_spr.offset = Vector2(0.0, -16.0)
	_dog_spr.z_index = 10
	var dsf := SpriteFrames.new()
	if dsf.has_animation("default"):
		dsf.remove_animation("default")
	_add_frames(dsf, "walk", DOG_WALK_DIR, FRAMES_8, 10.0, true)
	_dog_spr.sprite_frames = dsf
	_dog_spr.play("walk")
	_dog_spr.pause()
	_dog_spr.frame = 0
	add_child(_dog_spr)
	_actor_sprites.append(_dog_spr)

	_player_body = CharacterBody2D.new()
	_player_body.name = "OldMan"
	_player_body.collision_layer = 2
	_player_body.collision_mask = 1
	_player_body.z_index = 14
	var p_col := CollisionShape2D.new()
	var p_shape := RectangleShape2D.new()
	p_shape.size = Vector2(18.0, 44.0)
	p_col.shape = p_shape
	p_col.position = Vector2(0.0, -22.0)
	_player_body.add_child(p_col)

	_player_shadow = Sprite2D.new()
	_player_shadow.texture = sh_tex
	_player_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player_shadow.scale = Vector2(1.30, 0.52)
	_player_shadow.modulate = Color(0.04, 0.02, 0.04, 0.58)
	_player_shadow.position = Vector2(0.0, -1.0)
	_player_body.add_child(_player_shadow)

	_player_spr = AnimatedSprite2D.new()
	_player_spr.name = "Sprite"
	_player_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player_spr.centered = true
	_player_spr.offset = Vector2(0.0, -28.0)
	var osf := SpriteFrames.new()
	if osf.has_animation("default"):
		osf.remove_animation("default")
	_add_frames(osf, "idle", OLDMAN_IDLE_DIR, FRAMES_8, 6.0, true)
	_add_frames(osf, "walk", OLDMAN_WALK_DIR, FRAMES_8, 10.0, true)
	_add_frames(osf, "brew", OLDMAN_BREW_DIR, FRAMES_8, 8.0, false)
	_player_spr.sprite_frames = osf
	_player_spr.play("idle")
	_player_body.add_child(_player_spr)
	add_child(_player_body)
	_actor_sprites.append(_player_spr)


func _build_prompt() -> void:
	_prompt_wrap = Node2D.new()
	_prompt_wrap.name = "InteractPrompt"
	_prompt_wrap.z_index = 26
	_prompt_wrap.visible = false
	add_child(_prompt_wrap)

	_prompt_icon = Sprite2D.new()
	_prompt_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_prompt_icon.scale = Vector2(0.667, 0.667)  # ~12x12px (từ icon 18x18 gốc), không che mặt hay chai thuốc
	_prompt_wrap.add_child(_prompt_icon)

	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(-68.0, -18.0)
	_prompt_lbl.size = Vector2(136.0, 12.0)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_prompt_lbl, 8, Color(1.0, 0.94, 0.66))
	_prompt_wrap.add_child(_prompt_lbl)


func _build_shared_fx_frames() -> void:
	_wind_frames = SpriteFrames.new()
	if _wind_frames.has_animation("default"):
		_wind_frames.remove_animation("default")
	_add_frames(_wind_frames, "wind", VFX_DIR, ["wind_0", "wind_1", "wind_2", "wind_3"], 8.0, false)

	_dust_frames = SpriteFrames.new()
	if _dust_frames.has_animation("default"):
		_dust_frames.remove_animation("default")
	_add_frames(_dust_frames, "dust", VFX_DIR, ["dust_0", "dust_1", "dust_2", "dust_3"], 10.0, false)


func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "HubHUD"
	_ui_layer.layer = 15
	_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_layer)

	# Khung HUD góc trên trái co khít vừa chữ (PanelContainer tự fit, không thừa khoảng đen)
	var hud_panel := PanelContainer.new()
	hud_panel.name = "TopLeftPanel"
	hud_panel.position = Vector2(6.0, 5.0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.04, 0.06, 0.78)
	hsb.border_color = Color(0.78, 0.62, 0.36, 0.68)
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(2)
	hsb.content_margin_left = 5.0
	hsb.content_margin_right = 6.0
	hsb.content_margin_top = 2.0
	hsb.content_margin_bottom = 2.0
	hud_panel.add_theme_stylebox_override("panel", hsb)
	_ui_layer.add_child(hud_panel)
	_top_left = hud_panel

	var hud_vbox := VBoxContainer.new()
	hud_vbox.add_theme_constant_override("separation", -1)
	hud_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(hud_vbox)

	_loc_lbl = Label.new()
	_loc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_loc_lbl, 9, Color(1.0, 0.90, 0.56))
	hud_vbox.add_child(_loc_lbl)

	var stat_row := HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 4)
	stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_vbox.add_child(stat_row)

	_gold_lbl = Label.new()
	_gold_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_gold_lbl, 8, Color(1.0, 0.86, 0.34))
	stat_row.add_child(_gold_lbl)

	_hp_lbl = Label.new()
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_hp_lbl, 8, Color(1.0, 0.50, 0.48))
	stat_row.add_child(_hp_lbl)

	_day_lbl = Label.new()
	_day_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_day_lbl, 8, Color(0.90, 0.92, 0.98))
	hud_vbox.add_child(_day_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -165.0
	_toast_lbl.offset_right = 165.0
	_toast_lbl.offset_top = 8.0
	_toast_lbl.offset_bottom = 26.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.visible = false
	_apply_font(_toast_lbl, 9, Color(1.0, 0.94, 0.72))
	_ui_layer.add_child(_toast_lbl)

	# TopRight: Balo (12 ô gốc) đặt trong vòng đá tròn đồng bộ y hệt nút Pause ||
	_top_right = Control.new()
	_top_right.anchor_left = 1.0
	_top_right.anchor_right = 1.0
	_top_right.offset_left = -64.0
	_top_right.offset_top = 6.0
	_top_right.offset_right = -6.0
	_top_right.offset_bottom = 34.0
	_top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_top_right)

	_btn_backpack = TouchScreenButton.new()
	_btn_backpack.name = "BtnBackpack"
	_btn_backpack.position = Vector2(0.0, 0.0)
	_btn_backpack.modulate = Color(1.0, 1.0, 1.0, 0.94)
	_btn_backpack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bp_raw := _load_tex_strip_black(TEX_BTN_BACKPACK)
	if bp_raw == null:
		bp_raw = _load_tex(PROMPT_DIR + "e_key.png")
	_btn_backpack.texture_normal = _build_stone_ring_icon(bp_raw)
	_btn_backpack.pressed.connect(_on_backpack_pressed)
	_top_right.add_child(_btn_backpack)

	_backpack_dot = ColorRect.new()
	_backpack_dot.size = Vector2(6.0, 6.0)
	_backpack_dot.color = Color(1.0, 0.28, 0.22, 1.0)
	_backpack_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_dot.visible = false
	_backpack_dot.position = Vector2(19.0, 1.0)
	_btn_backpack.add_child(_backpack_dot)

	_btn_pause = TouchScreenButton.new()
	_btn_pause.name = "BtnPause"
	_btn_pause.position = Vector2(32.0, 0.0)
	_btn_pause.modulate = Color(1.0, 1.0, 1.0, 0.94)
	_btn_pause.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_btn_pause.texture_normal = _load_tex(TEX_BTN_PAUSE)
	_btn_pause.pressed.connect(_open_pause_menu)
	_top_right.add_child(_btn_pause)

	# BottomLeft: Mũi tên Trái / Phải khớp TestArena.tscn
	_bottom_left = Control.new()
	_bottom_left.anchor_top = 1.0
	_bottom_left.anchor_bottom = 1.0
	_bottom_left.offset_top = -64.0
	_bottom_left.offset_right = 124.0
	_bottom_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_bottom_left)

	_btn_left = TouchScreenButton.new()
	_btn_left.name = "BtnLeft"
	_btn_left.position = Vector2(10.0, 10.0)
	_btn_left.modulate = Color(1.0, 1.0, 1.0, 0.86)
	_btn_left.passby_press = true
	_btn_left.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_btn_left.texture_normal = _load_tex(TEX_BTN_LEFT)
	_btn_left.pressed.connect(func() -> void: _left_held = true)
	_btn_left.released.connect(func() -> void: _left_held = false)
	_bottom_left.add_child(_btn_left)

	_btn_right = TouchScreenButton.new()
	_btn_right.name = "BtnRight"
	_btn_right.position = Vector2(62.0, 10.0)
	_btn_right.modulate = Color(1.0, 1.0, 1.0, 0.86)
	_btn_right.passby_press = true
	_btn_right.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_btn_right.texture_normal = _load_tex(TEX_BTN_RIGHT)
	_btn_right.pressed.connect(func() -> void: _right_held = true)
	_btn_right.released.connect(func() -> void: _right_held = false)
	_bottom_left.add_child(_btn_right)

	# BottomRight: Nút Tương tác
	_bottom_right = Control.new()
	_bottom_right.anchor_left = 1.0
	_bottom_right.anchor_right = 1.0
	_bottom_right.anchor_top = 1.0
	_bottom_right.anchor_bottom = 1.0
	_bottom_right.offset_left = -98.0
	_bottom_right.offset_top = -62.0
	_bottom_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_bottom_right)

	_btn_interact = TouchScreenButton.new()
	_btn_interact.name = "BtnInteract"
	_btn_interact.position = Vector2(48.0, 10.0)
	_btn_interact.scale = Vector2(1.45, 1.45)
	_btn_interact.modulate = Color(1.0, 1.0, 1.0, 0.92)
	_btn_interact.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_btn_interact.texture_normal = _load_tex(TEX_BTN_TALK)
	_btn_interact.pressed.connect(_trigger_active_zone)
	_bottom_right.add_child(_btn_interact)

	# Giữ nguyên BackpackUI 12 ô gốc + duck âm thanh & dừng đồng hồ khi mở
	_backpack_ui = BACKPACK_UI_SCENE.instantiate() as Control
	if _backpack_ui != null:
		_backpack_ui.visible = false
		_backpack_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backpack_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		if _backpack_ui.has_signal("closed"):
			_backpack_ui.connect("closed", func() -> void:
				if _clock != null and _clock.has_method("set_paused_reason"):
					_clock.call("set_paused_reason", "backpack", false)
			)
		_ui_layer.add_child(_backpack_ui)

	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		if inv.has_signal("inventory_changed") and not inv.inventory_changed.is_connected(_refresh_backpack_dot):
			inv.connect("inventory_changed", _refresh_backpack_dot)
		if inv.has_signal("new_item_marked") and not inv.new_item_marked.is_connected(_refresh_backpack_dot):
			inv.connect("new_item_marked", _refresh_backpack_dot)
	_refresh_backpack_dot()
	_build_pause_overlay()


func _add_secondary_action_button(icon_path: String, cb: Callable) -> TouchScreenButton:
	_btn_action = TouchScreenButton.new()
	_btn_action.name = "BtnAction"
	_btn_action.position = Vector2(4.0, 12.0)
	_btn_action.modulate = Color(1.0, 1.0, 1.0, 0.92)
	_btn_action.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var t := _load_tex(icon_path)
	_btn_action.texture_normal = t
	if t != null and t.get_width() > 0:
		var s := minf(34.0 / float(t.get_width()), 34.0 / float(t.get_height()))
		_btn_action.scale = Vector2(s, s)
	_btn_action.pressed.connect(cb)
	_bottom_right.add_child(_btn_action)
	return _btn_action


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_layer.add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.015, 0.03, 0.68)
	_pause_overlay.add_child(dim)

	var panel := Panel.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -92.0
	panel.offset_right = 92.0
	panel.offset_top = -84.0
	panel.offset_bottom = 84.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.08, 0.07, 0.96)
	sb.border_color = Color(0.82, 0.64, 0.34, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	_pause_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 14.0
	vbox.offset_top = 12.0
	vbox.offset_right = -14.0
	vbox.offset_bottom = -12.0
	vbox.add_theme_constant_override("separation", 7)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "TẠM DỪNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 12, Color(1.0, 0.88, 0.46))
	vbox.add_child(title)

	vbox.add_child(_make_pause_btn("TIẾP TỤC", _close_pause_menu))
	vbox.add_child(_make_pause_btn("VỀ TIỆM THUỐC", func() -> void:
		_save_hub_resume_point()
		_close_pause_menu()
		GameState.go_to_shop("Quán Thuốc — Hormaruin", false)
	))
	vbox.add_child(_make_pause_btn("LƯU & THOÁT", func() -> void:
		_save_hub_resume_point()
		_close_pause_menu()
		GameState.save_game()
		var st := get_node_or_null("/root/SceneTransition")
		if st != null and st.has_method("change_scene_fast"):
			st.call("change_scene_fast", GameState.MAIN_MENU_SCENE, 0.25)
		else:
			get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
	))
	vbox.add_child(_make_pause_btn("MENU CHÍNH", func() -> void:
		_save_hub_resume_point()
		_close_pause_menu()
		var st := get_node_or_null("/root/SceneTransition")
		if st != null and st.has_method("change_scene_fast"):
			st.call("change_scene_fast", GameState.MAIN_MENU_SCENE, 0.25)
		else:
			get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
	))


func _make_pause_btn(label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0.0, 22.0)
	b.focus_mode = Control.FOCUS_NONE
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pixel_font != null:
		b.add_theme_font_override("font", _pixel_font)
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.16, 0.12, 0.95)
	sb.border_color = Color(0.76, 0.58, 0.30, 0.95)
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	return b


func _save_hub_resume_point() -> void:
	var scene_path: String = ""
	if get_tree() != null and get_tree().current_scene != null:
		scene_path = str(get_tree().current_scene.scene_file_path)
	if scene_path == "":
		scene_path = GameState.last_scene_path
	var px: float = _player_body.global_position.x if _player_body != null else -1.0
	GameState.record_last_location(scene_path, px)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_hub_resume_point()


func _open_pause_menu() -> void:
	if _pause_overlay == null or _pause_overlay.visible:
		return
	if _backpack_ui != null and _backpack_ui.visible:
		return
	_play_sfx("ui_click")
	_save_hub_resume_point()
	_pause_overlay.visible = true
	get_tree().paused = true
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "pause", true)
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", true)


func _close_pause_menu() -> void:
	if _pause_overlay == null or not _pause_overlay.visible:
		return
	_play_sfx("ui_click")
	_pause_overlay.visible = false
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "pause", false)
	var bp_open: bool = _backpack_ui != null and _backpack_ui.visible
	if not bp_open:
		get_tree().paused = false
		var mm := get_node_or_null("/root/MusicManager")
		if mm != null and mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)


func _on_backpack_pressed() -> void:
	if _backpack_ui == null:
		return
	if _pause_overlay != null and _pause_overlay.visible:
		return
	var will_open: bool = not _backpack_ui.visible
	if _clock != null and _clock.has_method("set_paused_reason"):
		_clock.call("set_paused_reason", "backpack", will_open)
	_backpack_ui.call("toggle_backpack")


func _refresh_backpack_dot() -> void:
	if _backpack_dot == null:
		return
	var inv := get_node_or_null("/root/InventoryManager")
	_backpack_dot.visible = inv != null and bool(inv.get("has_new_item"))


func _refresh_hud_stats() -> void:
	if _loc_lbl != null:
		_loc_lbl.text = scene_title
	if _gold_lbl != null:
		_gold_lbl.text = "Vàng: %d" % GameState.moli
	if _hp_lbl != null:
		var max_hp_v: int = 100 + GameState.get_bonus_max_hp()
		var hp_val: int = max_hp_v if GameState.carry_hp < 0 else clampi(GameState.carry_hp, 1, max_hp_v)
		_hp_lbl.text = "• HP: %d" % hp_val
	if _day_lbl != null:
		var d_num: int = int(_clock.get("day")) if _clock != null else ShopManager.shop_day
		var p_lbl: String = str(_clock.call("get_phase_label")) if (_clock != null and _clock.has_method("get_phase_label")) else "Sáng"
		_day_lbl.text = "Ngày %d • %s" % [d_num, p_lbl]


func _update_day_dusk_night_visuals() -> void:
	if _clock == null:
		return
	var w: Vector3 = _clock.call("get_phase_weights")
	if _bg_day != null:
		_bg_day.modulate.a = 1.0
	if bg_day_path == bg_night_path:
		# Nền crimson cố định: chuyển sắc mood nhẹ nhàng theo DayNightClock (không đổi sang trời xanh nhạt)
		if _bg_dusk != null:
			_bg_dusk.visible = false
		if _bg_night != null:
			_bg_night.visible = false
		if _bg_day != null:
			_bg_day.modulate = Color(
				1.0 * w.x + 0.92 * w.y + 0.68 * w.z,
				1.0 * w.x + 0.78 * w.y + 0.60 * w.z,
				1.0 * w.x + 0.78 * w.y + 0.72 * w.z,
				1.0
			)
	else:
		if _bg_dusk != null:
			_bg_dusk.visible = true
			var sum_ds: float = w.x + w.y
			_bg_dusk.modulate.a = clampf(w.y / sum_ds, 0.0, 1.0) if sum_ds > 0.0001 else 0.0
		if _bg_night != null:
			_bg_night.visible = true
			_bg_night.modulate.a = clampf(w.z, 0.0, 1.0)

	# Chỉ tint nhân vật (Old Man, Dog, NPC) — giữ nền sắc nét để đèn/lò sưởi tự phát sáng ấm
	var tint: Color = _clock.call("get_actor_tint")
	for actor in _actor_sprites:
		if actor != null and is_instance_valid(actor):
			actor.modulate = tint
	for n in _life_npcs:
		if n != null and is_instance_valid(n) and n.has_method("apply_lighting"):
			n.call("apply_lighting", tint, w.z)
	_on_phase_visuals_updated(w)


func _on_phase_visuals_updated(_weights: Vector3) -> void:
	pass


func _update_camera_layout() -> void:
	if _cam == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var min_z: float = maxf(1.0, vp.x / WORLD_W)
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = int(WORLD_W)
	_cam.limit_bottom = int(WORLD_H)
	if not _cam_event_active:
		_cam.zoom = Vector2(min_z, min_z)


func _update_camera_follow(snap: bool = false) -> void:
	if _cam == null or _cam_event_active:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var half_w: float = (vp.x * 0.5) / maxf(0.1, _cam.zoom.x)
	var half_h: float = (vp.y * 0.5) / maxf(0.1, _cam.zoom.y)
	var target_x: float = clampf(_player_body.position.x, half_w, WORLD_W - half_w)
	var target_y: float = clampf(WORLD_H * 0.5, half_h, WORLD_H - half_h)
	if half_w >= WORLD_W * 0.5:
		target_x = WORLD_W * 0.5
	if snap:
		_cam.position = Vector2(target_x, target_y)
	else:
		_cam.position = _cam.position.lerp(Vector2(target_x, target_y), 0.14)


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("inventory_toggle"):
		_on_backpack_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E):
		if not _player_locked:
			_trigger_active_zone()


func _process(delta: float) -> void:
	_update_day_dusk_night_visuals()
	_refresh_hud_stats()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl != null:
			_toast_lbl.visible = false

	if _transitioning or get_tree().paused:
		return

	if _action_override_timer > 0.0:
		_action_override_timer -= delta

	var move_dir: float = 0.0
	if not _player_locked and _action_override_timer <= 0.0:
		if _left_held or Input.is_action_pressed("move_left"):
			move_dir -= 1.0
		if _right_held or Input.is_action_pressed("move_right"):
			move_dir += 1.0

	if absf(move_dir) > 0.01:
		_facing_left = move_dir < 0.0
		_player_spr.flip_h = _facing_left
		var nx: float = clampf(_player_body.position.x + move_dir * MOVE_SPEED * delta, 0.0, WORLD_W)
		if left_edge_scene == "" and nx < player_min_x:
			nx = player_min_x
		if right_edge_scene == "" and nx > player_max_x:
			nx = player_max_x
		_player_body.position = Vector2(nx, floor_y_at(nx))
		if _player_spr.animation != "walk":
			_player_spr.play("walk")
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.30
			_spawn_foot_dust(Vector2(nx, floor_y_at(nx)), _facing_left)
	elif _action_override_timer <= 0.0 and not _player_locked:
		if _player_spr.animation != "idle":
			_player_spr.play("idle")

	# Chó đồng hành (~16px) chạy theo ông lão với độ trễ ngang mượt
	var desired_dog_x: float = _player_body.position.x + (DOG_FOLLOW_DIST if _facing_left else -DOG_FOLLOW_DIST)
	desired_dog_x = clampf(desired_dog_x, player_min_x, player_max_x)
	var ddx: float = desired_dog_x - _dog_spr.position.x
	if absf(ddx) > 3.0:
		var lag_step: float = clampf(ddx * minf(1.0, delta * 3.8), -DOG_SPEED * delta, DOG_SPEED * delta)
		if absf(lag_step) < 18.0 * delta:
			lag_step = signf(ddx) * minf(absf(ddx), 18.0 * delta)
		var nx_d: float = clampf(_dog_spr.position.x + lag_step, player_min_x, player_max_x)
		_dog_spr.position = Vector2(nx_d, floor_y_at(nx_d))
		_dog_spr.flip_h = ddx < 0.0
		if _dog_spr.animation != "walk" or not _dog_spr.is_playing():
			_dog_spr.play("walk")
	else:
		if _dog_spr.animation != "walk":
			_dog_spr.play("walk")
		_dog_spr.pause()
		_dog_spr.frame = 0
	_dog_shadow.position = _dog_spr.position + Vector2(0.0, -1.0)

	if not _player_locked:
		if left_edge_scene != "" and _player_body.position.x <= 10.0:
			transition_to(left_edge_scene, left_edge_spawn_x, left_edge_label, true)
			return
		if right_edge_scene != "" and _player_body.position.x >= WORLD_W - 10.0:
			transition_to(right_edge_scene, right_edge_spawn_x, right_edge_label, false)
			return

	_update_active_zone()
	_update_camera_follow(false)
	_on_hub_tick(delta)


func _on_hub_tick(_delta: float) -> void:
	pass


func add_zone(id: String, x: float, radius: float, label: String, icon_name: String, callback: Callable, prompt_y_offset: float = -48.0) -> void:
	_zones.append({
		"id": id,
		"x": x,
		"radius": radius,
		"label": label,
		"icon": icon_name,
		"callback": callback,
		"py": prompt_y_offset,
	})


func clear_zone(id: String) -> void:
	for i in range(_zones.size() - 1, -1, -1):
		if str(_zones[i].get("id", "")) == id:
			_zones.remove_at(i)


func _update_active_zone() -> void:
	if _player_locked:
		_active_zone = {}
		_prompt_wrap.visible = false
		return
	var best: Dictionary = {}
	var best_dist: float = 9999.0
	var px: float = _player_body.position.x
	for z in _zones:
		var d: float = absf(px - float(z["x"]))
		if d <= float(z["radius"]) and d < best_dist:
			best_dist = d
			best = z
	_active_zone = best
	if best.is_empty():
		_prompt_wrap.visible = false
		if _btn_interact != null:
			_btn_interact.modulate.a = 0.42
	else:
		_prompt_wrap.visible = true
		var zx: float = float(best["x"])
		var bob: float = sin(Time.get_ticks_msec() * 0.006) * 1.8
		_prompt_wrap.position = Vector2(zx, floor_y_at(zx) + float(best["py"]) + bob)
		_prompt_icon.texture = _load_tex(PROMPT_DIR + str(best["icon"]) + ".png")
		_prompt_lbl.text = str(best["label"])
		if _btn_interact != null:
			_btn_interact.modulate.a = 0.98


func _trigger_active_zone() -> void:
	if _player_locked or _active_zone.is_empty():
		return
	var cb: Callable = _active_zone["callback"]
	if cb.is_valid():
		_play_sfx("ui_click")
		cb.call()


func play_player_action(anim_name: String, duration: float = 0.55) -> void:
	if _player_spr == null or _player_spr.sprite_frames == null:
		return
	if _player_spr.sprite_frames.has_animation(anim_name):
		_action_override_timer = maxf(0.15, duration)
		_player_spr.play(anim_name)


func focus_camera_event(target_pos: Vector2, zoom_val: float = 1.25, duration: float = 0.42) -> void:
	_cam_event_active = true
	var z: float = clampf(zoom_val, 1.15, 1.40)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_cam, "zoom", Vector2(z, z), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cam, "position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func release_camera_event(duration: float = 0.45) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var min_z: float = maxf(1.0, vp.x / WORLD_W)
	var half_w: float = (vp.x * 0.5) / min_z
	var half_h: float = (vp.y * 0.5) / min_z
	var tx: float = WORLD_W * 0.5 if half_w >= WORLD_W * 0.5 else clampf(_player_body.position.x, half_w, WORLD_W - half_w)
	var ty: float = clampf(WORLD_H * 0.5, half_h, WORLD_H - half_h)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_cam, "zoom", Vector2(min_z, min_z), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_cam, "position", Vector2(tx, ty), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func() -> void: _cam_event_active = false)


func transition_to(scene_path: String, spawn_x: float, _label: String = "", facing_left: bool = false) -> void:
	if _transitioning or scene_path == "":
		return
	_transitioning = true
	_player_locked = true
	GameState.go_to_hub_scene(scene_path, spawn_x, "", facing_left)


func add_prop(tex_path: String, x: float, y_offset: float = 0.0, z: int = 2, flip: bool = false, custom_y: float = -1.0) -> Sprite2D:
	var sp := Sprite2D.new()
	var tex := _load_tex(tex_path)
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.flip_h = flip
	sp.z_index = z
	var base_y: float = custom_y if custom_y >= 0.0 else floor_y_at(x)
	var hh: float = float(tex.get_height()) * 0.5 if tex != null else 0.0
	sp.position = Vector2(x, base_y - hh + y_offset)
	_props_root.add_child(sp)
	return sp


func add_anim_prop(dir_path: String, frame_names: Array, x: float, fps: float = 6.0, loop: bool = true, y_offset: float = 0.0, z: int = 3, flip: bool = false, custom_y: float = -1.0) -> AnimatedSprite2D:
	var asp := AnimatedSprite2D.new()
	asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	asp.flip_h = flip
	asp.z_index = z
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_frames(sf, "play", dir_path, frame_names, fps, loop)
	asp.sprite_frames = sf
	var base_y: float = custom_y if custom_y >= 0.0 else floor_y_at(x)
	var ft := sf.get_frame_texture("play", 0) if sf.get_frame_count("play") > 0 else null
	var hh: float = float(ft.get_height()) * 0.5 if ft != null else 0.0
	asp.position = Vector2(x, base_y - hh + y_offset)
	asp.play("play")
	_props_root.add_child(asp)
	return asp


func get_player_x() -> float:
	return _player_body.position.x if _player_body != null else 0.0


func set_touch_controls_visible(vis: bool) -> void:
	if _bottom_left != null:
		_bottom_left.visible = vis
	if _bottom_right != null:
		_bottom_right.visible = vis


func add_life_npc(cfg: Dictionary) -> Node:
	var n := Node2D.new()
	n.name = "NPC_" + str(cfg.get("id", "villager"))
	n.set_script(NPC_LIFE_AI_SCRIPT)
	_npc_root.add_child(n)
	n.call("setup", cfg, self, _pixel_font)
	_life_npcs.append(n)
	return n


func add_anim_npc(dir_path: String, frame_names: Array, x: float, fps: float = 6.0, loop: bool = true, flip: bool = false, z: int = 8) -> AnimatedSprite2D:
	var asp := AnimatedSprite2D.new()
	asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	asp.flip_h = flip
	asp.centered = true
	asp.z_index = z
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_frames(sf, "idle", dir_path, frame_names, fps, loop)
	asp.sprite_frames = sf
	var ft := sf.get_frame_texture("idle", 0) if sf.get_frame_count("idle") > 0 else null
	var hh: float = float(ft.get_height()) * 0.5 if ft != null else 20.0
	asp.offset = Vector2(0.0, -hh)
	asp.position = Vector2(x, floor_y_at(x))
	asp.play("idle")
	_npc_root.add_child(asp)
	_actor_sprites.append(asp)
	return asp


func add_ambient_anim(dir_path: String, frame_names: Array, pos: Vector2, fps: float = 6.0, loop: bool = true, offset: Vector2 = Vector2.ZERO, z: int = 4) -> AnimatedSprite2D:
	var asp := AnimatedSprite2D.new()
	asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	asp.centered = true
	asp.offset = offset
	asp.position = pos
	asp.z_index = z
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_frames(sf, "loop", dir_path, frame_names, fps, loop)
	asp.sprite_frames = sf
	asp.play("loop")
	_props_root.add_child(asp)
	return asp


func add_npc(tex_path: String, x: float, flip: bool = false, z: int = 8) -> Sprite2D:
	var sp := Sprite2D.new()
	var tex := _load_tex(tex_path)
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.flip_h = flip
	sp.z_index = z
	# Căn chuẩn chiều cao NPC người ~31px khớp ông lão, bàn chân nằm phẳng đúng floor_y
	var scale_f: float = 1.0
	var vis_h: float = 31.0
	var bottom_pad: float = 0.0
	if tex != null:
		var im := tex.get_image()
		if im != null and im.get_width() > 0:
			var used := im.get_used_rect()
			if used.size.y > 0:
				scale_f = CANONICAL_HUMAN_H / float(used.size.y)
				vis_h = float(used.size.y) * scale_f
				bottom_pad = float(tex.get_height() - (used.position.y + used.size.y)) * scale_f
		var hh: float = float(tex.get_height()) * 0.5 * scale_f
		sp.scale = Vector2(scale_f, scale_f)
		sp.position = Vector2(x, floor_y_at(x) - hh + bottom_pad)
	else:
		sp.position = Vector2(x, floor_y_at(x) - vis_h * 0.5)
	_npc_root.add_child(sp)
	_actor_sprites.append(sp)
	return sp


func _spawn_foot_dust(pos: Vector2, flip: bool) -> void:
	if _dust_frames == null:
		return
	var d := AnimatedSprite2D.new()
	d.sprite_frames = _dust_frames
	d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	d.flip_h = flip
	d.scale = Vector2(0.55, 0.55)
	d.modulate = Color(1.0, 0.94, 0.84, 0.60)
	d.position = pos + Vector2(6.0 if flip else -6.0, -5.0)
	d.z_index = 12
	_fx_root.add_child(d)
	d.play("dust")
	d.animation_finished.connect(d.queue_free)


func _spawn_wind_streak() -> void:
	if _wind_frames == null:
		return
	var w := AnimatedSprite2D.new()
	w.sprite_frames = _wind_frames
	w.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	w.modulate = Color(1.0, 0.92, 0.78, 0.30)
	w.position = Vector2(randf_range(40.0, WORLD_W - 60.0), randf_range(80.0, floor_y - 18.0))
	w.z_index = 20
	_fx_root.add_child(w)
	w.play("wind")
	var tw := w.create_tween()
	tw.tween_property(w, "position:x", w.position.x - 42.0, 0.52)
	w.animation_finished.connect(w.queue_free)


func show_toast(msg: String, duration: float = 2.4) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = duration


func _add_frames(sf: SpriteFrames, anim_name: String, dir_path: String, names: Array, fps: float, loop: bool) -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for n in names:
		var t := _load_tex(dir_path + str(n) + ".png")
		if t != null:
			sf.add_frame(anim_name, t)


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var im := Image.load_from_file(abs_p)
			if im != null and im.get_width() > 0:
				t = ImageTexture.create_from_image(im)
	if t != null:
		_tex_cache[path] = t
	return t


func _build_stone_ring_icon(icon_tex: Texture2D) -> Texture2D:
	# Tạo nút đá tròn 26x26 đồng bộ kiểu dáng vòng viền nút Pause || để nổi bật cả Ngày & Đêm
	var pause_tex := _load_tex(TEX_BTN_PAUSE)
	var ring: Image = null
	if pause_tex != null:
		var pim := pause_tex.get_image()
		if pim != null and pim.get_width() >= 20:
			ring = pim.duplicate()
			if ring.get_format() != Image.FORMAT_RGBA8:
				ring.convert(Image.FORMAT_RGBA8)
			if ring.get_width() != 26 or ring.get_height() != 26:
				ring.resize(26, 26, Image.INTERPOLATE_NEAREST)
			# Làm tối tâm vòng tròn (r < 8.5px) để xóa hai vạch || cũ, giữ nguyên viền đá tròn bên ngoài
			var c := Vector2(12.5, 12.5)
			for y in range(26):
				for x in range(26):
					if Vector2(x, y).distance_to(c) <= 8.2:
						ring.set_pixel(x, y, Color(0.11, 0.085, 0.075, 0.96))
	if ring == null:
		ring = Image.create(26, 26, false, Image.FORMAT_RGBA8)
		var c2 := Vector2(12.5, 12.5)
		for y in range(26):
			for x in range(26):
				var d := Vector2(x, y).distance_to(c2)
				if d <= 12.5:
					if d >= 10.5:
						ring.set_pixel(x, y, Color(0.62, 0.50, 0.34, 1.0))
					elif d >= 8.5:
						ring.set_pixel(x, y, Color(0.28, 0.22, 0.16, 1.0))
					else:
						ring.set_pixel(x, y, Color(0.11, 0.085, 0.075, 0.96))
	if icon_tex != null:
		var ic := icon_tex.get_image()
		if ic != null and ic.get_width() > 0:
			var ic_copy := ic.duplicate()
			if ic_copy.get_format() != Image.FORMAT_RGBA8:
				ic_copy.convert(Image.FORMAT_RGBA8)
			ic_copy.resize(14, 14, Image.INTERPOLATE_NEAREST)
			ring.blend_rect(ic_copy, Rect2i(0, 0, 14, 14), Vector2i(6, 6))
	return ImageTexture.create_from_image(ring)


func _load_tex_strip_black(path: String) -> Texture2D:
	var abs_p: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_p):
		return _load_tex(path)
	var im := Image.load_from_file(abs_p)
	if im == null or im.get_width() <= 0:
		return null
	if im.get_format() != Image.FORMAT_RGBA8:
		im.convert(Image.FORMAT_RGBA8)
	var w: int = im.get_width()
	var h: int = im.get_height()
	if w > 64 or h > 64:
		im.resize(32, 32, Image.INTERPOLATE_NEAREST)
		w = 32
		h = 32
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			if c.r <= 0.06 and c.g <= 0.06 and c.b <= 0.06:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(im)


func _apply_font(lbl: Label, size: int, color: Color) -> void:
	if _pixel_font != null:
		lbl.add_theme_font_override("font", _pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.03, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)


func _play_sfx(id: String, volume_db: float = 0.0, pitch_jitter: float = 0.05) -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", id, volume_db, pitch_jitter)
