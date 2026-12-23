extends Control

const MenuArtLoader = preload("res://scripts/ui/menu_art_loader.gd")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FIREFLY: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_HERO: Texture2D = preload("res://assets/pixel16/sprites/hero_move.png")
const TEX_DOG: Texture2D = preload("res://assets/pixel16/sprites/dog_sheet.png")
const TEX_PANEL: Texture2D = preload("res://assets/pixel16/ui/panel_9slice.png")

# Exact normalized anchors measured on menu_bg_desert_ruins.png
const MOON_UV := Vector2(0.2372, 0.2143)
const OLDMAN_UV := Vector2(0.242, 0.580)
const DOG_UV := Vector2(0.308, 0.584)
const TORCH_UVS: Array[Vector2] = [
	Vector2(0.618, 0.768),
	Vector2(0.657, 0.832),
	Vector2(0.820, 0.794),
	Vector2(0.852, 0.895),
]

# UI references
@onready var world_root: Node2D = $WorldRoot
@onready var bg_sprite: Sprite2D = $WorldRoot/BgSprite
@onready var sky_fx_root: Node2D = $SkyFxRoot
@onready var lightning_flash: ColorRect = $UILayer/LightningFlash
@onready var fade_rect: ColorRect = $UILayer/FadeRect

@onready var logo_rect: TextureRect = $UILayer/MenuColumn/LogoWrap/LogoRect
@onready var logo_wrap: Control = $UILayer/MenuColumn/LogoWrap
@onready var logo_sheen: Sprite2D = $UILayer/MenuColumn/LogoWrap/LogoRect/Sheen
@onready var divider_rect: TextureRect = $UILayer/MenuColumn/DividerRect
@onready var subtitle_label: Label = $UILayer/MenuColumn/SubtitleLabel

@onready var btn_continue: TextureButton = $UILayer/MenuColumn/Buttons/BtnContinue
@onready var btn_continue_lbl: Label = $UILayer/MenuColumn/Buttons/BtnContinue/Label
@onready var btn_play: TextureButton = $UILayer/MenuColumn/Buttons/BtnPlay
@onready var btn_play_lbl: Label = $UILayer/MenuColumn/Buttons/BtnPlay/Label
@onready var btn_guide: TextureButton = $UILayer/MenuColumn/Buttons/BtnGuide
@onready var btn_settings: TextureButton = $UILayer/MenuColumn/Buttons/BtnSettings
@onready var btn_quit: TextureButton = $UILayer/MenuColumn/Buttons/BtnQuit
@onready var btn_mute: TextureButton = $UILayer/BtnMute
@onready var btn_mute_lbl: Label = $UILayer/BtnMute/Label

@onready var guide_popup: Control = $UILayer/GuidePopup
@onready var guide_close_btn: TextureButton = $UILayer/GuidePopup/Panel/Box/BtnClose
@onready var guide_divider: TextureRect = $UILayer/GuidePopup/Panel/Box/Divider
@onready var guide_panel_bg: NinePatchRect = $UILayer/GuidePopup/Panel/Bg

@onready var settings_popup: Control = $UILayer/SettingsPopup
@onready var settings_panel_bg: NinePatchRect = $UILayer/SettingsPopup/Panel/Bg
@onready var settings_divider: TextureRect = $UILayer/SettingsPopup/Panel/Box/Divider
@onready var btn_toggle_sound: TextureButton = $UILayer/SettingsPopup/Panel/Box/BtnSound
@onready var btn_toggle_sound_lbl: Label = $UILayer/SettingsPopup/Panel/Box/BtnSound/Label
@onready var btn_toggle_shake: TextureButton = $UILayer/SettingsPopup/Panel/Box/BtnShake
@onready var btn_toggle_shake_lbl: Label = $UILayer/SettingsPopup/Panel/Box/BtnShake/Label
@onready var btn_replay_intro: TextureButton = $UILayer/SettingsPopup/Panel/Box/BtnReplayIntro
@onready var settings_close_btn: TextureButton = $UILayer/SettingsPopup/Panel/Box/BtnClose

var _assets: Dictionary = {}
var _add_mat: CanvasItemMaterial = null
var _bg_size: Vector2 = Vector2(960.0, 540.0)
var _bg_base_scale: float = 0.52

var _moon_flare: Sprite2D = null
var _moon_halo: Sprite2D = null
var _moon_base_scale: Vector2 = Vector2.ONE
var _moon_flare_timer: float = 4.6
var _moon_flare_boost: float = 0.0

var _torch_nodes: Array[Dictionary] = []
var _lightning_sprites: Array[Sprite2D] = []
var _lightning_timer: float = 6.8
var _lightning_busy: bool = false

var _clouds: Array[Dictionary] = []
var _raven_frames: SpriteFrames = null
var _raven_timer: float = 3.2
var _ravens_root: Node2D = null

var _oldman_sprite: Sprite2D = null
var _dog_sprite: AnimatedSprite2D = null
var _dog_bark_timer: float = 5.5

var _sand_particles: CPUParticles2D = null
var _ember_particles: CPUParticles2D = null
var _mist_node: Sprite2D = null

var _time: float = 0.0
var _sheen_timer: float = 2.6
var _logo_base_y: float = 0.0
var _transitioning: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	GameState.register_transition(Callable())
	GameState.load_settings()
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
		if mm.has_method("play_main_theme"):
			mm.call("play_main_theme", 0.8, 0.0)

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_assets = MenuArtLoader.get_menu_assets()
	_setup_background_and_anchors()
	_setup_mist_fx()
	_setup_sky_fx()
	_setup_ui_textures()
	_setup_particles()
	_connect_buttons()
	_refresh_settings_ui()

	get_viewport().size_changed.connect(_update_layout_cover)
	_update_layout_cover()
	_logo_base_y = logo_rect.position.y

	# Fade-in do SceneTransition autoload xử lý (tránh chồng fade / lóe xám)
	if fade_rect != null:
		fade_rect.visible = false
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _uv_to_bg_local(uv: Vector2) -> Vector2:
	return Vector2((uv.x - 0.5) * _bg_size.x, (uv.y - 0.5) * _bg_size.y)


func _setup_background_and_anchors() -> void:
	var bg_tex: Texture2D = _assets.get("bg", null)
	if bg_tex != null:
		bg_sprite.texture = bg_tex
		bg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_bg_size = bg_tex.get_size()

	# 1. Moon red flare + soft halo locked precisely to the crescent moon
	var mf_tex: Texture2D = _assets.get("moon_flare", null)
	if mf_tex != null:
		_moon_halo = Sprite2D.new()
		_moon_halo.texture = TEX_GLOW
		_moon_halo.material = _add_mat
		_moon_halo.position = _uv_to_bg_local(MOON_UV)
		_moon_halo.scale = Vector2(5.2, 5.2)
		_moon_halo.modulate = Color(0.95, 0.18, 0.16, 0.24)
		_moon_halo.z_index = 1
		bg_sprite.add_child(_moon_halo)

		_moon_flare = Sprite2D.new()
		_moon_flare.texture = mf_tex
		_moon_flare.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_moon_flare.material = _add_mat
		_moon_flare.position = _uv_to_bg_local(MOON_UV)
		# Match crescent diameter inside moon_flare (~45.2%) directly to BG moon (~9.9% x 19.8%)
		var target_w: float = (_bg_size.x * 0.0993) / 0.452
		var target_h: float = (_bg_size.y * 0.1984) / 0.452
		_moon_base_scale = Vector2(target_w / maxf(1.0, float(mf_tex.get_width())), target_h / maxf(1.0, float(mf_tex.get_height())))
		_moon_flare.scale = _moon_base_scale
		_moon_flare.modulate = Color(1.15, 0.42, 0.34, 0.46)
		_moon_flare.z_index = 2
		bg_sprite.add_child(_moon_flare)

	# 2. Distant crimson lightning bolts above Hormaruin sanctuary
	for i in range(2):
		var lt_tex: Texture2D = _assets.get("lightning_1" if i == 0 else "lightning_2", null)
		if lt_tex == null:
			continue
		var lt := Sprite2D.new()
		lt.texture = lt_tex
		lt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lt.material = _add_mat
		lt.visible = false
		lt.modulate = Color(1.35, 0.42, 0.48, 0.0)
		lt.position = _uv_to_bg_local(Vector2(0.73 if i == 0 else 0.85, 0.28))
		var sc: float = (_bg_size.y * 0.44) / maxf(1.0, float(lt_tex.get_height()))
		lt.scale = Vector2(sc, sc)
		lt.z_index = 1
		bg_sprite.add_child(lt)
		_lightning_sprites.append(lt)

	# 3. 4 Flickering orange ruin torches anchored onto exact fire pixels
	for i in range(TORCH_UVS.size()):
		var tglow := Sprite2D.new()
		tglow.texture = TEX_GLOW
		tglow.material = _add_mat
		tglow.position = _uv_to_bg_local(TORCH_UVS[i])
		tglow.modulate = Color(1.0, 0.52, 0.16, 0.48)
		tglow.scale = Vector2(0.95, 0.95)
		tglow.z_index = 3
		bg_sprite.add_child(tglow)
		_torch_nodes.append({"node": tglow, "phase": randf() * TAU, "base": 0.88 + float(i % 2) * 0.22})

	# 4. Old Man & Dog standing on the left cliff ledge overlooking Hormaruin
	var oldman_shadow := Sprite2D.new()
	oldman_shadow.texture = TEX_GLOW
	oldman_shadow.position = _uv_to_bg_local(OLDMAN_UV) + Vector2(0.0, 2.0)
	oldman_shadow.scale = Vector2(0.65, 0.16)
	oldman_shadow.modulate = Color(0.04, 0.02, 0.05, 0.58)
	oldman_shadow.z_index = 4
	bg_sprite.add_child(oldman_shadow)

	_oldman_sprite = Sprite2D.new()
	var om_at := AtlasTexture.new()
	om_at.atlas = TEX_HERO
	om_at.region = Rect2(0, 0, 56, 40)
	_oldman_sprite.texture = om_at
	_oldman_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_oldman_sprite.centered = true
	_oldman_sprite.offset = Vector2(0.0, -17.0)
	_oldman_sprite.position = _uv_to_bg_local(OLDMAN_UV)
	_oldman_sprite.scale = Vector2(2.05, 2.05)
	_oldman_sprite.modulate = Color(0.96, 0.84, 0.78, 1.0)
	_oldman_sprite.z_index = 5
	bg_sprite.add_child(_oldman_sprite)

	var dog_shadow := Sprite2D.new()
	dog_shadow.texture = TEX_GLOW
	dog_shadow.position = _uv_to_bg_local(DOG_UV) + Vector2(0.0, 1.5)
	dog_shadow.scale = Vector2(0.46, 0.12)
	dog_shadow.modulate = Color(0.04, 0.02, 0.05, 0.52)
	dog_shadow.z_index = 4
	bg_sprite.add_child(dog_shadow)

	var dog_sf := SpriteFrames.new()
	if dog_sf.has_animation("default"):
		dog_sf.remove_animation("default")
	dog_sf.add_animation("idle")
	dog_sf.set_animation_speed("idle", 2.0)
	dog_sf.set_animation_loop("idle", true)
	var d0 := AtlasTexture.new()
	d0.atlas = TEX_DOG
	d0.region = Rect2(0, 0, 34, 24)
	dog_sf.add_frame("idle", d0)
	dog_sf.add_animation("bark")
	dog_sf.set_animation_speed("bark", 4.0)
	dog_sf.set_animation_loop("bark", false)
	var d5 := AtlasTexture.new()
	d5.atlas = TEX_DOG
	d5.region = Rect2(5 * 34, 0, 34, 24)
	dog_sf.add_frame("bark", d5)

	_dog_sprite = AnimatedSprite2D.new()
	_dog_sprite.sprite_frames = dog_sf
	_dog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dog_sprite.centered = true
	_dog_sprite.offset = Vector2(0.0, -9.0)
	_dog_sprite.position = _uv_to_bg_local(DOG_UV)
	_dog_sprite.scale = Vector2(1.90, 1.90)
	_dog_sprite.modulate = Color(0.96, 0.85, 0.78, 1.0)
	_dog_sprite.z_index = 5
	_dog_sprite.play("idle")
	bg_sprite.add_child(_dog_sprite)


func _make_noise(tex_size: int, seed_v: int, freq: float, oct: int) -> NoiseTexture2D:
	var fn := FastNoiseLite.new()
	fn.seed = seed_v
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = freq
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = oct
	fn.fractal_lacunarity = 2.0
	fn.fractal_gain = 0.5
	var nt := NoiseTexture2D.new()
	nt.width = tex_size
	nt.height = tex_size
	nt.seamless = true
	nt.seamless_blend_skirt = 0.2
	nt.noise = fn
	return nt


func _setup_mist_fx() -> void:
	# Sương cát/khói tím ấm trôi ngang rất nhẹ, phủ dải thung lũng giữa & chân phế tích.
	# Đặt làm con trực tiếp của BgSprite: sau hậu cảnh đền, trước mỏm đá ông lão/đuốc.
	var mist := Sprite2D.new()
	mist.name = "MistHaze"
	mist.centered = false
	# Local coords BgSprite (centered): (-480,-270)..(480,270) với bg 960x540
	mist.position = Vector2(-_bg_size.x * 0.5, -_bg_size.y * 0.15)
	mist.texture = TEX_GLOW # placeholder 1x1-like white; scaled by shader carrier
	# dùng ImageTexture trắng 1x1 để UV chuẩn 0..1
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	mist.texture = ImageTexture.create_from_image(img)
	mist.scale = Vector2(_bg_size.x, _bg_size.y * 0.65)
	mist.z_index = 2

	var sh := Shader.new()
	sh.code = 'shader_type canvas_item;\nuniform sampler2D noise1 : repeat_enable;\nuniform sampler2D noise2 : repeat_enable;\nuniform vec2 scroll1 = vec2(0.012, 0.002);\nuniform vec2 scroll2 = vec2(-0.008, -0.0015);\nuniform vec4 smoke_color : source_color = vec4(0.64, 0.48, 0.52, 1.0);\nuniform float alpha_max : hint_range(0.0, 1.0) = 0.11;\nuniform float top_fade : hint_range(0.01, 0.5) = 0.30;\nuniform float bottom_fade : hint_range(0.01, 0.5) = 0.28;\n\nvoid fragment() {\n\tvec2 uv1 = UV * vec2(2.4, 0.85) + TIME * scroll1;\n\tvec2 uv2 = UV * vec2(1.6, 0.65) + vec2(0.37, 0.11) + TIME * scroll2;\n\tfloat n1 = texture(noise1, uv1).r;\n\tfloat n2 = texture(noise2, uv2).r;\n\tfloat n = smoothstep(0.22, 0.80, n1 * 0.62 + n2 * 0.38);\n\tfloat fade_top = smoothstep(0.0, top_fade, UV.y);\n\tfloat fade_bot = 1.0 - smoothstep(1.0 - bottom_fade, 1.0, UV.y);\n\tfloat mask = fade_top * fade_bot;\n\tCOLOR = vec4(smoke_color.rgb, n * mask * alpha_max);\n}'
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("noise1", _make_noise(256, 1317, 0.006, 4))
	mat.set_shader_parameter("noise2", _make_noise(256, 4821, 0.009, 3))
	mat.set_shader_parameter("smoke_color", Color(0.64, 0.48, 0.52, 1.0))
	mat.set_shader_parameter("alpha_max", 0.11)
	mat.set_shader_parameter("top_fade", 0.30)
	mat.set_shader_parameter("bottom_fade", 0.28)
	mist.material = mat
	_mist_node = mist
	bg_sprite.add_child(mist)


func _setup_sky_fx() -> void:
	var heavy: Texture2D = _assets.get("cloud_heavy", null)
	var wisp: Texture2D = _assets.get("cloud_wisp", null)
	var r_list: Array = _assets.get("raven_frames", [])

	# 2 parallax layers (5 drifting clouds across upper sky, grazing the moon smoothly)
	var cloud_specs: Array = [
		[wisp,  Vector2(90, 40),   0.62, 5.2,  0.46, 0],
		[heavy, Vector2(360, 32),  0.74, 4.4,  0.50, 0],
		[wisp,  Vector2(240, 72),  0.48, 6.8,  0.48, 0],
		[heavy, Vector2(120, 62),  0.60, 10.2, 0.62, 2],
		[wisp,  Vector2(420, 88),  0.56, 12.6, 0.56, 2],
	]
	for sp in cloud_specs:
		var tex: Texture2D = sp[0]
		if tex == null:
			continue
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.position = sp[1]
		var sc: float = float(sp[2])
		spr.scale = Vector2(sc, sc)
		spr.modulate = Color(0.95, 0.76, 0.82, float(sp[4]))
		spr.z_index = int(sp[5])
		sky_fx_root.add_child(spr)
		_clouds.append({"node": spr, "speed": float(sp[3]), "base_y": (sp[1] as Vector2).y, "phase": randf() * TAU, "half_w": float(tex.get_width()) * sc * 0.55})

	# Raven SpriteFrames (4 wing-flap frames)
	_ravens_root = Node2D.new()
	_ravens_root.z_index = 3
	sky_fx_root.add_child(_ravens_root)
	if r_list.size() > 0:
		_raven_frames = SpriteFrames.new()
		if _raven_frames.has_animation("default"):
			_raven_frames.remove_animation("default")
		_raven_frames.add_animation("fly")
		_raven_frames.set_animation_speed("fly", 8.5)
		_raven_frames.set_animation_loop("fly", true)
		for rf in r_list:
			if rf is Texture2D:
				_raven_frames.add_frame("fly", rf)


func _make_fade_gradient(base: Color, peak_alpha: float) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.72, 1.0])
	g.colors = PackedColorArray([
		Color(base.r, base.g, base.b, 0.0),
		Color(base.r, base.g, base.b, peak_alpha),
		Color(base.r, base.g, base.b, peak_alpha * 0.85),
		Color(base.r, base.g, base.b, 0.0),
	])
	return g


func _setup_particles() -> void:
	# Bụi cát nhỏ bay chéo nhẹ ngang màn hình (25-40 hạt), fade-in/out mượt
	_sand_particles = CPUParticles2D.new()
	_sand_particles.texture = TEX_FIREFLY
	_sand_particles.amount = 32
	_sand_particles.lifetime = 5.6
	_sand_particles.preprocess = 4.0
	_sand_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sand_particles.emission_rect_extents = Vector2(20.0, 150.0)
	_sand_particles.direction = Vector2(-1.0, 0.12)
	_sand_particles.spread = 10.0
	_sand_particles.gravity = Vector2(-6.0, 2.0)
	_sand_particles.initial_velocity_min = 28.0
	_sand_particles.initial_velocity_max = 72.0
	_sand_particles.scale_amount_min = 0.5
	_sand_particles.scale_amount_max = 1.0
	_sand_particles.color = Color(0.96, 0.86, 0.66, 0.35)
	_sand_particles.color_ramp = _make_fade_gradient(Color(0.96, 0.86, 0.66, 1.0), 0.38)
	_sand_particles.z_index = 5
	sky_fx_root.add_child(_sand_particles)

	# Tàn lửa/cát lửa bay lơ lửng (10-15 hạt), fade-in/out mượt
	_ember_particles = CPUParticles2D.new()
	_ember_particles.texture = TEX_FIREFLY
	_ember_particles.material = _add_mat
	_ember_particles.amount = 12
	_ember_particles.lifetime = 4.2
	_ember_particles.preprocess = 2.5
	_ember_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ember_particles.emission_rect_extents = Vector2(150.0, 36.0)
	_ember_particles.direction = Vector2(-0.45, -0.90)
	_ember_particles.spread = 24.0
	_ember_particles.gravity = Vector2(-4.0, -10.0)
	_ember_particles.initial_velocity_min = 12.0
	_ember_particles.initial_velocity_max = 30.0
	_ember_particles.scale_amount_min = 0.5
	_ember_particles.scale_amount_max = 1.0
	_ember_particles.color = Color(1.0, 0.58, 0.24, 0.40)
	_ember_particles.color_ramp = _make_fade_gradient(Color(1.0, 0.58, 0.24, 1.0), 0.42)
	_ember_particles.z_index = 6
	sky_fx_root.add_child(_ember_particles)


func _setup_ui_textures() -> void:
	var logo_tex: Texture2D = _assets.get("logo", null)
	var btn_n: Texture2D = _assets.get("btn_normal", null)
	var btn_h: Texture2D = _assets.get("btn_hover", null)
	var btn_sq: Texture2D = _assets.get("btn_sq", null)
	var div_tex: Texture2D = _assets.get("divider", null)

	if logo_tex != null:
		logo_rect.texture = logo_tex
		logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if div_tex != null:
		for d in [divider_rect, guide_divider, settings_divider]:
			d.texture = div_tex
			d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	logo_sheen.texture = TEX_GLOW
	logo_sheen.material = _add_mat
	logo_sheen.modulate = Color(1.0, 0.94, 0.72, 0.0)
	logo_sheen.position = Vector2(-60.0, 44.0)

	btn_play_lbl.text = "BẮT ĐẦU"
	btn_continue_lbl.text = "TIẾP TỤC"
	var can_continue: bool = GameState.intro_seen or GameState.has_save_data()
	btn_continue.visible = can_continue
	btn_continue.disabled = not can_continue

	var wide_btns: Array[TextureButton] = [
		btn_continue, btn_play, btn_guide, btn_settings, btn_quit,
		guide_close_btn, btn_toggle_sound, btn_toggle_shake, btn_replay_intro, settings_close_btn
	]
	for b in wide_btns:
		if btn_n != null:
			b.texture_normal = btn_n
		if btn_h != null:
			b.texture_hover = btn_h
			b.texture_pressed = btn_h
			b.texture_focused = btn_h
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.pivot_offset = b.custom_minimum_size * 0.5
		b.mouse_entered.connect(_animate_btn_scale.bind(b, 1.04))
		b.mouse_exited.connect(_animate_btn_scale.bind(b, 1.0))
		b.button_down.connect(_animate_btn_scale.bind(b, 1.04))
		b.button_up.connect(_animate_btn_scale.bind(b, 1.0))

	if btn_sq != null:
		btn_mute.texture_normal = btn_sq
		btn_mute.texture_hover = btn_sq
		btn_mute.texture_pressed = btn_sq
		btn_mute.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn_mute.pivot_offset = btn_mute.custom_minimum_size * 0.5
	btn_mute.button_down.connect(_animate_btn_scale.bind(btn_mute, 1.06))
	btn_mute.button_up.connect(_animate_btn_scale.bind(btn_mute, 1.0))

	for pbg in [guide_panel_bg, settings_panel_bg]:
		pbg.texture = TEX_PANEL
		pbg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _animate_btn_scale(b: TextureButton, target: float) -> void:
	b.pivot_offset = (b.size if b.size.x > 0.0 else b.custom_minimum_size) * 0.5
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(b, "scale", Vector2(target, target), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _connect_buttons() -> void:
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_play.pressed.connect(_on_play_pressed)
	btn_guide.pressed.connect(func() -> void:
		_play_ui_click()
		settings_popup.visible = false
		guide_popup.visible = true
		_pop_open(guide_popup)
	)
	btn_settings.pressed.connect(func() -> void:
		_play_ui_click()
		guide_popup.visible = false
		settings_popup.visible = true
		_refresh_settings_ui()
		_pop_open(settings_popup)
	)
	btn_quit.pressed.connect(func() -> void:
		_play_ui_click()
		get_tree().quit()
	)
	btn_mute.pressed.connect(_on_toggle_sound)
	guide_close_btn.pressed.connect(func() -> void:
		_play_ui_click()
		guide_popup.visible = false
	)
	settings_close_btn.pressed.connect(func() -> void:
		_play_ui_click()
		settings_popup.visible = false
	)
	btn_toggle_sound.pressed.connect(_on_toggle_sound)
	btn_toggle_shake.pressed.connect(_on_toggle_shake)
	btn_replay_intro.pressed.connect(_on_replay_intro_pressed)


func _play_ui_click() -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")


func _pop_open(overlay: Control) -> void:
	var panel := overlay.get_node_or_null("Panel") as Control
	if panel == null:
		return
	panel.pivot_offset = (panel.size if panel.size.x > 0.0 else panel.custom_minimum_size) * 0.5
	panel.scale = Vector2(0.88, 0.88)
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.14)


func _on_toggle_sound() -> void:
	GameState.sound_enabled = not GameState.sound_enabled
	GameState.save_settings()
	if GameState.sound_enabled:
		_play_ui_click()
	_refresh_settings_ui()


func _on_toggle_shake() -> void:
	_play_ui_click()
	GameState.camera_shake_enabled = not GameState.camera_shake_enabled
	GameState.save_settings()
	_refresh_settings_ui()


func _refresh_settings_ui() -> void:
	var s_on: bool = GameState.sound_enabled
	var k_on: bool = GameState.camera_shake_enabled
	btn_toggle_sound_lbl.text = "ÂM THANH: BẬT" if s_on else "ÂM THANH: TẮT"
	btn_toggle_sound_lbl.add_theme_color_override("font_color", Color(0.76, 1.0, 0.72, 1.0) if s_on else Color(1.0, 0.56, 0.52, 1.0))
	btn_toggle_shake_lbl.text = "RUNG CAM: BẬT" if k_on else "RUNG CAM: TẮT"
	btn_toggle_shake_lbl.add_theme_color_override("font_color", Color(0.76, 1.0, 0.72, 1.0) if k_on else Color(1.0, 0.56, 0.52, 1.0))
	btn_mute_lbl.text = "ÂM" if s_on else "TẮT"
	btn_mute_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0) if s_on else Color(1.0, 0.45, 0.42, 1.0))
	btn_mute.modulate = Color(1.0, 1.0, 1.0, 1.0) if s_on else Color(0.78, 0.68, 0.68, 0.88)


func _all_menu_buttons() -> Array[TextureButton]:
	return [btn_continue, btn_play, btn_guide, btn_settings, btn_quit, btn_mute, guide_close_btn, settings_close_btn, btn_toggle_sound, btn_toggle_shake, btn_replay_intro]


func _lock_menu_input() -> void:
	_transitioning = true
	guide_popup.visible = false
	settings_popup.visible = false
	for b in _all_menu_buttons():
		if b != null:
			b.disabled = true
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _play_menu_exit_fx() -> void:
	# Menu + logo trượt mờ êm (0.45s), đồng thời zoom hậu cảnh chậm 0.75s rồi mới đóng màn tối
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var menu_col := $UILayer/MenuColumn as Control
	if menu_col != null:
		tw.tween_property(menu_col, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(menu_col, "position:x", menu_col.position.x - 22.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if btn_mute != null:
		tw.tween_property(btn_mute, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	# Phóng chậm hậu cảnh 1.03 -> 1.12 hướng Thánh Điện Hormaruin
	var vp := get_viewport_rect().size
	var target_scale := _bg_base_scale * 1.12
	tw.tween_property(bg_sprite, "scale", Vector2(target_scale, target_scale), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(world_root, "position", Vector2(vp.x * 0.5 - 34.0, vp.y * 0.5 - 12.0), 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished



func _on_replay_intro_pressed() -> void:
	if _transitioning:
		return
	_play_ui_click()
	_lock_menu_input()
	GameState.reset_intro_flag()
	GameState._reset_run_state(0.0)
	SceneTransition.change_scene("res://scenes/ui/OpeningCutscene.tscn", "")


func _on_continue_pressed() -> void:
	if _transitioning:
		return
	_play_ui_click()
	_lock_menu_input()
	# TIẾP TỤC: đọc save và về đúng nơi chơi trước khi thoát
	await _play_menu_exit_fx()
	var st := get_node_or_null("/root/SceneTransition")
	if st != null and st.has_method("is_transitioning") and bool(st.call("is_transitioning")) and st.has_method("force_reset_overlay"):
		st.call("force_reset_overlay")
	GameState.continue_from_save()


func _on_play_pressed() -> void:
	if _transitioning:
		return
	_play_ui_click()
	_lock_menu_input()
	# BẮT ĐẦU = chơi mới: reset intro/tutorial + lưu save, rồi luôn vào intro
	GameState.reset_intro_flag()
	GameState._reset_run_state(0.0)
	await _play_menu_exit_fx()
	var st2 := get_node_or_null("/root/SceneTransition")
	if st2 != null and st2.has_method("is_transitioning") and bool(st2.call("is_transitioning")) and st2.has_method("force_reset_overlay"):
		st2.call("force_reset_overlay")
	SceneTransition.change_scene("res://scenes/ui/OpeningCutscene.tscn", "")


func _update_layout_cover() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	world_root.position = vp * 0.5
	# STRETCH_KEEP_ASPECT_COVERED with ~1.035 margin so breathing never reveals black edges
	_bg_base_scale = maxf(vp.x / maxf(1.0, _bg_size.x), vp.y / maxf(1.0, _bg_size.y)) * 1.035
	bg_sprite.scale = Vector2(_bg_base_scale, _bg_base_scale)
	if _sand_particles != null:
		_sand_particles.position = Vector2(vp.x + 18.0, vp.y * 0.5)
	if _ember_particles != null:
		_ember_particles.position = Vector2(vp.x * 0.74, vp.y - 24.0)


func _process(delta: float) -> void:
	_time += delta
	var vp: Vector2 = get_viewport_rect().size

	# 1. Gentle sinusoidal background breathing (~1.03..1.055 covered scale)
	if not _transitioning:
		var breath: float = 1.0 + (sin(_time * 0.48) * 0.5 + 0.5) * 0.018
		bg_sprite.scale = Vector2(_bg_base_scale * breath, _bg_base_scale * breath)
		bg_sprite.position = Vector2(sin(_time * 0.31) * 1.6, cos(_time * 0.42) * 1.1)

	# 2. Moon flare breathing + dramatic crimson pulse every 4-7s
	if _moon_flare != null:
		_moon_flare_timer -= delta
		if _moon_flare_timer <= 0.0:
			_moon_flare_timer = randf_range(4.0, 7.0)
			_moon_flare_boost = 1.0
		_moon_flare_boost = maxf(0.0, _moon_flare_boost - delta * 1.35)
		var pulse: float = sin(_time * 1.6) * 0.03 + _moon_flare_boost * 0.14
		_moon_flare.scale = _moon_base_scale * (1.0 + pulse)
		_moon_flare.modulate.a = clampf(0.38 + sin(_time * 1.4) * 0.08 + _moon_flare_boost * 0.60, 0.0, 1.0)
		if _moon_halo != null:
			var hs: float = 4.9 + _moon_flare_boost * 2.2 + sin(_time * 1.2) * 0.25
			_moon_halo.scale = Vector2(hs, hs)
			_moon_halo.modulate.a = 0.20 + _moon_flare_boost * 0.34

	# 3. Flickering ruin torches
	for td in _torch_nodes:
		var tn := td["node"] as Sprite2D
		var ph: float = float(td["phase"])
		var base_sc: float = float(td["base"])
		var fl: float = sin(_time * 11.5 + ph) * 0.10 + cos(_time * 19.3 + ph * 1.3) * 0.06
		tn.modulate.a = clampf(0.46 + fl * 1.5, 0.24, 0.85)
		tn.scale = Vector2(base_sc + fl, base_sc + fl)

	# 4. Old Man & Dog subtle idle life on cliff ledge
	if _oldman_sprite != null:
		var om_br: float = sin(_time * 2.1) * 0.03
		_oldman_sprite.scale = Vector2(2.05, 2.05 + om_br)
	if _dog_sprite != null:
		var dg_br: float = sin(_time * 3.1 + 0.8) * 0.03
		_dog_sprite.scale = Vector2(1.90, 1.90 + dg_br)
		_dog_bark_timer -= delta
		if _dog_bark_timer <= 0.0:
			_dog_bark_timer = randf_range(6.5, 11.0)
			_play_dog_bark()

	# 5. Parallax clouds wrapping smoothly across full viewport
	for cd in _clouds:
		var spr := cd["node"] as Sprite2D
		var hw: float = float(cd["half_w"])
		spr.position.x -= float(cd["speed"]) * delta
		spr.position.y = float(cd["base_y"]) + sin(_time * 0.35 + float(cd["phase"])) * 2.2
		if spr.position.x < -hw:
			spr.position.x = vp.x + hw


	# 7. Distant crimson double-beat lightning every 6-12s
	if not _lightning_busy and _lightning_sprites.size() > 0:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(6.0, 12.0)
			_trigger_lightning()

	# 8. Desert raven flock every 5-9s
	if _raven_frames != null:
		_raven_timer -= delta
		if _raven_timer <= 0.0:
			_raven_timer = randf_range(5.0, 9.0)
			_spawn_raven_flock(vp)

	# 9. Floating logo ±2px + periodic gleaming light sweep
	logo_rect.position.y = _logo_base_y + sin(_time * 1.45) * 2.0
	_sheen_timer -= delta
	if _sheen_timer <= 0.0:
		_sheen_timer = 4.6
		_play_logo_sheen()


func _play_dog_bark() -> void:
	if _dog_sprite == null or not is_instance_valid(_dog_sprite):
		return
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "dog_bark", -4.0)
	_dog_sprite.play("bark")
	var base_pos := _dog_sprite.position
	var tw := create_tween()
	tw.tween_property(_dog_sprite, "position:y", base_pos.y - 3.0, 0.10)
	tw.tween_property(_dog_sprite, "position:y", base_pos.y, 0.12)
	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(_dog_sprite):
		_dog_sprite.play("idle")


func _play_logo_sheen() -> void:
	if not is_instance_valid(logo_sheen):
		return
	logo_sheen.position = Vector2(-40.0, 48.0)
	logo_sheen.modulate.a = 0.42
	var lw: float = maxf(140.0, logo_rect.size.x)
	var tw := create_tween()
	tw.tween_property(logo_sheen, "position:x", lw + 40.0, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(logo_sheen, "modulate:a", 0.0, 0.12)


func _trigger_lightning() -> void:
	_lightning_busy = true
	var lt: Sprite2D = _lightning_sprites[randi() % _lightning_sprites.size()]
	lt.visible = true
	lt.modulate.a = 0.95
	lightning_flash.color.a = 0.14
	await get_tree().create_timer(0.07).timeout
	if not is_inside_tree():
		return
	lt.modulate.a = 0.10
	lightning_flash.color.a = 0.02
	await get_tree().create_timer(0.06).timeout
	if not is_inside_tree():
		return
	lt.modulate.a = 0.85
	lightning_flash.color.a = 0.11
	await get_tree().create_timer(0.09).timeout
	if not is_inside_tree():
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lt, "modulate:a", 0.0, 0.22)
	tw.tween_property(lightning_flash, "color:a", 0.0, 0.24)
	await tw.finished
	if is_instance_valid(lt):
		lt.visible = false
	_lightning_busy = false


func _spawn_raven_flock(vp: Vector2) -> void:
	var count: int = randi_range(2, 3)
	var go_right: bool = randf() < 0.65
	var base_y: float = randf_range(24.0, 74.0)
	for i in range(count):
		var bird := AnimatedSprite2D.new()
		bird.sprite_frames = _raven_frames
		bird.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bird.play("fly")
		bird.frame = randi() % maxi(1, _raven_frames.get_frame_count("fly"))
		var sc: float = randf_range(0.26, 0.36)
		bird.scale = Vector2(sc, sc)
		bird.flip_h = not go_right
		bird.modulate = Color(0.18, 0.10, 0.14, 0.86)
		var start_x: float = (-24.0 - float(i * 18)) if go_right else (vp.x + 24.0 + float(i * 18))
		var start_y: float = base_y + float(i) * randf_range(-10.0, 12.0)
		bird.position = Vector2(start_x, start_y)
		_ravens_root.add_child(bird)

		var end_x: float = (vp.x + 40.0) if go_right else -40.0
		var end_y: float = start_y + randf_range(-28.0, 22.0)
		var dur: float = randf_range(6.8, 10.2)
		var tw := bird.create_tween()
		tw.tween_property(bird, "position", Vector2(end_x, end_y), dur)
		tw.tween_callback(bird.queue_free)
