extends CanvasLayer

const MenuArtLoader = preload("res://scripts/ui/menu_art_loader.gd")
const SKILL1_COST: float = 15.0
const SKILL2_COST: float = 25.0
const SKILL3_COST: float = 20.0
const TEX_BACKPACK_BTN_PATH: String = "res://assets/dark_sheets/ui_backpack_btn.png"
const BACKPACK_UI_SCENE: PackedScene = preload("res://scenes/ui/BackpackUI.tscn")
const TEX_FIREFLY: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")

@onready var top_left: Control = $TopLeft
@onready var top_right: Control = $TopRight
@onready var bottom_left: Control = $BottomLeft
@onready var bottom_right: Control = $BottomRight
@onready var bar_frame: TextureRect = $TopLeft/BarFrame
@onready var hp_delay: ColorRect = $TopLeft/BarFrame/HPDelay
@onready var hp_fill: ColorRect = $TopLeft/BarFrame/HPFill
@onready var hp_label: Label = $TopLeft/BarFrame/HPValue
@onready var en_fill: ColorRect = $TopLeft/BarFrame/ENFill
@onready var en_label: Label = $TopLeft/BarFrame/ENValue
@onready var moli_label: Label = $TopLeft/MetaRow/MoliLabel
@onready var potion_label: Label = $TopLeft/MetaRow/PotionLabel
@onready var status_label: Label = $StatusLabel

@onready var boss_bar_wrap: Control = $BossBarWrap
@onready var boss_hp_delay: ColorRect = $BossBarWrap/BossFrame/BossHPDelay
@onready var boss_hp_fill: ColorRect = $BossBarWrap/BossFrame/BossHPFill
@onready var boss_name_label: Label = $BossBarWrap/BossName

@onready var vignette_rect: ColorRect = $DamageVignette
@onready var flash_rect: ColorRect = $ScreenFlash

@onready var victory_overlay: Control = $VictoryOverlay
@onready var victory_panel: Control = $VictoryOverlay/Center/Panel
@onready var victory_title: Label = $VictoryOverlay/Center/Panel/ContentBox/Title
@onready var victory_moli: Label = $VictoryOverlay/Center/Panel/ContentBox/MoliRow/MoliLabel
@onready var victory_status: Label = $VictoryOverlay/Center/Panel/ContentBox/StatusLabel
@onready var retry_btn: TextureButton = $VictoryOverlay/Center/Panel/ContentBox/ButtonRow/RetryButton
@onready var retry_label: Label = $VictoryOverlay/Center/Panel/ContentBox/ButtonRow/RetryButton/RetryLabel
@onready var end_menu_btn: TextureButton = $VictoryOverlay/Center/Panel/ContentBox/ButtonRow/MenuButton
@onready var victory_board: TextureRect = $VictoryOverlay/Center/Panel/Board
@onready var victory_divider: TextureRect = $VictoryOverlay/Center/Panel/ContentBox/Divider
@onready var victory_particles: CPUParticles2D = $VictoryOverlay/Center/Panel/Particles
@onready var pause_btn: TouchScreenButton = $TopRight/BtnPause
@onready var pause_overlay: Control = $PauseOverlay
@onready var pause_panel: Control = $PauseOverlay/Panel
@onready var pause_divider: TextureRect = $PauseOverlay/Panel/Box/Divider
@onready var pause_resume_btn: TextureButton = $PauseOverlay/Panel/Box/BtnResume
@onready var pause_restart_btn: TextureButton = $PauseOverlay/Panel/Box/BtnRestart
@onready var pause_menu_btn: TextureButton = $PauseOverlay/Panel/Box/BtnMenu

const VP_SHEET_PATH: String = "res://assets/dark_sheets/sheet_victory_panel.png"


@onready var btn_left: TouchScreenButton = $BottomLeft/BtnLeft
@onready var btn_right: TouchScreenButton = $BottomLeft/BtnRight
@onready var btn_attack: TouchScreenButton = $BottomRight/BtnAttack
@onready var btn_jump: TouchScreenButton = $BottomRight/BtnJump
@onready var btn_parry: TouchScreenButton = $BottomRight/BtnParry
@onready var btn_dash: TouchScreenButton = $BottomRight/BtnDash
@onready var btn_skill1: TouchScreenButton = $BottomRight/BtnSkill1
@onready var btn_skill2: TouchScreenButton = $BottomRight/BtnSkill2
@onready var btn_skill3: TouchScreenButton = $BottomRight/BtnSkill3
@onready var btn_potion: TouchScreenButton = $BottomRight/BtnPotion
@onready var potion_badge: Label = $BottomRight/BtnPotion/CountLabel

@onready var cd_dash: Control = $BottomRight/BtnDash/CooldownRing
@onready var cd_parry: Control = $BottomRight/BtnParry/CooldownRing
@onready var cd_s1: Control = $BottomRight/BtnSkill1/CooldownRing
@onready var cd_s2: Control = $BottomRight/BtnSkill2/CooldownRing
@onready var cd_s3: Control = $BottomRight/BtnSkill3/CooldownRing
@onready var boss_frame_tex: TextureRect = $BossBarWrap/BossFrame

var _cd_labels: Array[Label] = []
var _boss_bar_base_y: float = 6.0

var _dpad_touches: Dictionary = {}
var _left_held: bool = false
var _right_held: bool = false
var _hp_target_w: float = 61.0
var _boss_target_w: float = 143.0
var _low_hp: bool = false
var _pulse_time: float = 0.0
var _vignette_alpha: float = 0.0
var _en_flash: float = 0.0
var _en_deny_timer: float = 0.0
var _boss_name_timer: float = 0.0
var _prev_cds: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _last_hp: int = 100
var _bar_shake: float = 0.0
var _bar_orig_pos: Vector2 = Vector2.ZERO
var _status_timer: float = 0.0
var _btn_base_colors: Dictionary = {}
var _skill_deny_frames: Dictionary = {}
var _deny_sfx_player: AudioStreamPlayer = null
var _objective_label: Label = null
var _backpack_btn: TouchScreenButton = null
var _backpack_dot: ColorRect = null
var _backpack_ui: Control = null
var _backpack_hidden_for_tutorial: bool = false

# Dirty-check cache HUD (chỉ gán text khi giá trị thực sự đổi)
var _cached_hp_text: String = ""
var _cached_en_text: String = ""
var _cached_potions: int = -1
var _cached_moli: int = -1
var _cached_objective_text: String = ""
# Texture nút cắt từ sheet_victory_panel.png (dùng cho Retry/Menu & BtnGoShop)
var _victory_btn_normal_tex: Texture2D = null
var _victory_btn_hover_tex: Texture2D = null
var _flash_tween: Tween = null
# Thanh EXP + hiệu ứng lên cấp
var _exp_bar_bg: ColorRect = null
var _exp_bar_fill: ColorRect = null
var _exp_ratio: float = 0.0
var _exp_target_ratio: float = 0.0
var _exp_new_target: float = 0.0
var _exp_pending_wrap: bool = false
var _exp_pending_level: int = 1
var _exp_flash_timer: float = 0.0
var _exp_display_level: int = 1
var _levelup_fx_root: Control = null
var _perf_label: Label = null


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.hard_reset_time()
	add_to_group("action_hud")
	boss_bar_wrap.visible = false
	victory_overlay.visible = false
	victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_overlay.has_node("Dimmer"):
		(pause_overlay.get_node("Dimmer") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_rect.color = Color(0.85, 0.08, 0.08, 0.0)
	vignette_rect.visible = false
	vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.visible = false
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_orig_pos = bar_frame.position
	_boss_bar_base_y = boss_bar_wrap.position.y
	retry_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	end_menu_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	retry_btn.pressed.connect(_on_retry_pressed)
	end_menu_btn.pressed.connect(_on_menu_pressed)
	pause_btn.pressed.connect(_on_pause_pressed)
	pause_resume_btn.pressed.connect(_on_pause_resume_pressed)
	pause_restart_btn.pressed.connect(_on_retry_pressed)
	pause_menu_btn.pressed.connect(_on_menu_pressed)
	_setup_victory_art()
	_setup_shop_nav_buttons()
	_setup_menu_button_art()

	# Build crisp countdown labels centered on cooldown buttons (dash, s1, s2, s3, parry)
	var cd_btns: Array[TouchScreenButton] = [btn_dash, btn_skill1, btn_skill2, btn_skill3, btn_parry]
	for btn in cd_btns:
		var lbl := Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = Vector2(34.0, 26.0)
		lbl.position = Vector2(0.0, 2.0)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 1.0))
		lbl.add_theme_constant_override("outline_size", 2)
		btn.add_child(lbl)
		_cd_labels.append(lbl)

	# Button squash feedback on press/release
	for b in [btn_attack, btn_jump, btn_parry, btn_dash, btn_skill1, btn_skill2, btn_skill3, btn_potion]:
		_btn_base_colors[b] = b.modulate
		b.pressed.connect(_on_btn_press.bind(b))
		b.released.connect(_on_btn_release.bind(b))
	# ĐỠ (Parry): icon xanh lam/trắng viền sắc rõ ràng, phân biệt dứt khoát với Khiên Cát (20E) vàng
	btn_parry.modulate = Color(0.95, 1.0, 1.0, 0.94)
	_btn_base_colors[btn_parry] = btn_parry.modulate

	# Khung viền đỏ cảnh báo khi bấm kỹ năng thiếu Tinh Lực (0.2s) + tiếng click trầm nhẹ
	_setup_energy_deny_feedback()
	_setup_objective_label()
	_setup_exp_bar()
	_setup_levelup_fx()
	_setup_perf_overlay()
	_setup_backpack_ui()

	GameState.stats_changed.connect(_on_stats_changed)
	GameState.moli_changed.connect(_on_moli_changed)
	GameState.cooldowns_changed.connect(_on_cooldowns_changed)
	GameState.cooldown_seconds_changed.connect(_on_cooldown_seconds_changed)
	GameState.status_message.connect(_on_status_message)
	GameState.boss_hp_changed.connect(_on_boss_hp_changed)
	GameState.boss_bar_slide_in.connect(_on_boss_bar_slide_in)
	GameState.victory_triggered.connect(_on_victory_triggered)
	GameState.defeat_triggered.connect(_on_defeat_triggered)
	GameState.damage_vignette_triggered.connect(_on_damage_vignette)
	GameState.screen_flash_triggered.connect(_on_screen_flash)
	GameState.energy_gained.connect(_on_energy_gained)
	GameState.energy_insufficient.connect(_on_energy_insufficient)
	GameState.hud_visible_changed.connect(_on_hud_visible_changed)
	GameState.objective_text_changed.connect(_on_objective_text_changed)
	GameState.exp_changed.connect(_on_exp_changed)
	GameState.level_up_triggered.connect(_on_level_up)
	GameState.potions_changed.connect(_on_potions_changed)
	_on_moli_changed(GameState.moli)
	_on_exp_changed(GameState.player_level, GameState.player_exp, GameState.exp_to_next())
	refresh_state_snapshot()
	GameState.apply_decorative_mouse_ignore(self)

func refresh_state_snapshot() -> void:
	# Late-join: đọc trực tiếp state hiện tại, không chờ signal
	_cached_hp_text = ""
	_cached_en_text = ""
	_cached_potions = -1
	_cached_moli = -1
	_on_moli_changed(GameState.moli)

	var player := get_tree().get_first_node_in_group("player")
	var hp: int = 0
	var max_hp: int = 100 + GameState.get_bonus_max_hp()
	var energy: float = 100.0
	var max_energy: float = 100.0
	var potions: int = 0
	var max_potions: int = 5
	if player != null and is_instance_valid(player):
		hp = int(player.get("hp")) if player.get("hp") != null else 0
		if player.has_method("_get_max_hp"):
			max_hp = int(player.call("_get_max_hp"))
		energy = float(player.get("energy")) if player.get("energy") != null else energy
		max_energy = float(player.get("MAX_ENERGY")) if player.get("MAX_ENERGY") != null else max_energy
		if player.has_method("_sync_potions_from_inventory"):
			player.call("_sync_potions_from_inventory")
		potions = int(player.get("potions")) if player.get("potions") != null else 0
		max_potions = int(player.get("MAX_POTIONS")) if player.get("MAX_POTIONS") != null else max_potions
	else:
		var shop := get_node_or_null("/root/ShopManager")
		if shop != null and shop.has_method("get_player_hp_potion_count"):
			potions = int(shop.call("get_player_hp_potion_count"))
	_on_stats_changed(hp, max_hp, energy, max_energy, potions, max_potions)

	# Cập nhật số quái còn lại ngay (nếu scene có hàm đếm)
	var scene := get_tree().current_scene
	if scene != null and is_instance_valid(scene) and scene.has_method("_count_alive_mobs") and scene.has_method("_update_mob_counter"):
		scene.call("_update_mob_counter")
	elif scene != null and is_instance_valid(scene) and scene.has_method("_count_alive_mobs"):
		var left: int = int(scene.call("_count_alive_mobs"))
		_on_objective_text_changed("Quái: còn %d" % left)



func _process(delta: float) -> void:
	_pulse_time += delta
	# Delayed damage bar smooth drain (HP & Boss HP)
	if hp_delay.size.x > _hp_target_w:
		hp_delay.size.x = maxf(_hp_target_w, hp_delay.size.x - 42.0 * delta)
	else:
		hp_delay.size.x = _hp_target_w

	if boss_hp_delay.size.x > _boss_target_w:
		boss_hp_delay.size.x = maxf(_boss_target_w, boss_hp_delay.size.x - 68.0 * delta)
	else:
		boss_hp_delay.size.x = _boss_target_w

	# HP bar micro-shake on hurt
	if _bar_shake > 0.0:
		_bar_shake = maxf(0.0, _bar_shake - delta)
		bar_frame.position = _bar_orig_pos + Vector2(randf_range(-2.0, 2.0), randf_range(-1.5, 1.5))
	else:
		bar_frame.position = _bar_orig_pos

	# Energy cyan flash when gaining energy, red blink 0.2s when insufficient energy!
	if _en_deny_timer > 0.0:
		_en_deny_timer = maxf(0.0, _en_deny_timer - delta)
		var pulse_r: float = 0.55 + absf(sin(_en_deny_timer * 32.0)) * 0.45
		en_fill.color = Color(0.22, 0.78, 0.96, 1.0).lerp(Color(1.0, 0.20, 0.22, 1.0), pulse_r)
	elif _en_flash > 0.0:
		_en_flash = maxf(0.0, _en_flash - delta * 3.5)
		en_fill.color = Color(0.22, 0.78, 0.96, 1.0).lerp(Color(0.75, 1.0, 1.0, 1.0), _en_flash)
	else:
		en_fill.color = Color(0.22, 0.78, 0.96, 1.0)

	# Damage vignette + low HP heartbeat pulse (< 30%)
	if _vignette_alpha > 0.0:
		_vignette_alpha = maxf(0.0, _vignette_alpha - delta * 1.6)
	var base_low: float = 0.0
	if _low_hp:
		base_low = 0.05 + absf(sin(_pulse_time * 4.5)) * 0.07
	var vig_alpha: float = minf(maxf(_vignette_alpha, base_low), 0.18)
	vignette_rect.color.a = vig_alpha
	vignette_rect.visible = vig_alpha > 0.01

	# Thanh EXP: tăng tốc sát đầy, lóe sáng, tràn mượt khi lên cấp
	if _exp_bar_fill != null and is_instance_valid(_exp_bar_fill):
		if _exp_ratio < _exp_target_ratio:
			var exp_spd: float = 0.55 + _exp_ratio * 1.9
			_exp_ratio = minf(_exp_target_ratio, _exp_ratio + exp_spd * delta)
		elif _exp_ratio > _exp_target_ratio:
			_exp_ratio = maxf(_exp_target_ratio, _exp_ratio - 1.8 * delta)
		if _exp_pending_wrap and _exp_ratio >= 0.995:
			_exp_ratio = 0.0
			_exp_display_level = _exp_pending_level
			_exp_target_ratio = _exp_new_target
			_exp_pending_wrap = false
			_exp_flash_timer = 0.5
		if _exp_flash_timer > 0.0:
			_exp_flash_timer = maxf(0.0, _exp_flash_timer - delta)
		_exp_bar_fill.size.x = 74.0 * clampf(_exp_ratio, 0.0, 1.0)
		var exp_base_col := Color(1.0, 0.86, 0.36, 0.95)
		if _exp_flash_timer > 0.0:
			var exp_fl: float = clampf(_exp_flash_timer / 0.35, 0.0, 1.0)
			_exp_bar_fill.color = exp_base_col.lerp(Color(1.0, 1.0, 0.92, 1.0), exp_fl)
		else:
			_exp_bar_fill.color = exp_base_col

	# Auto-fade transient status banner (tối đa 1.2s rồi fade-out sạch!)
	if _status_timer > 0.0 and not get_tree().paused:
		_status_timer = maxf(0.0, _status_timer - delta)
		if _status_timer <= 0.35:
			status_label.modulate.a = clampf(_status_timer / 0.35, 0.0, 1.0)
		else:
			status_label.modulate.a = 1.0
		if _status_timer <= 0.0:
			status_label.visible = false
			status_label.text = ""

	_update_perf_overlay()


func _setup_perf_overlay() -> void:
	# Cờ debug gọn nhẹ (mặc định tắt): FPS + ms physics vs render.
	_perf_label = Label.new()
	_perf_label.name = "PerfDebug"
	_perf_label.position = Vector2(344.0, 2.0)
	_perf_label.size = Vector2(134.0, 12.0)
	_perf_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.add_theme_font_size_override("font_size", 9)
	_perf_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72, 0.95))
	_perf_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.02, 1.0))
	_perf_label.add_theme_constant_override("outline_size", 1)
	_perf_label.visible = false
	add_child(_perf_label)


func _update_perf_overlay() -> void:
	if _perf_label == null or not is_instance_valid(_perf_label):
		return
	if not GameState.debug_perf_overlay:
		if _perf_label.visible:
			_perf_label.visible = false
		return
	_perf_label.visible = true
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var p_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var r_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_perf_label.text = "FPS %d | P %.2fms | R %.2fms" % [int(round(fps)), p_ms, r_ms]


func _on_btn_press(b: TouchScreenButton) -> void:
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(0.88, 0.88), 0.05)


func _on_btn_release(b: TouchScreenButton) -> void:
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.0, 1.0), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash_btn_ready(b: TouchScreenButton) -> void:
	var base: Color = _btn_base_colors.get(b, Color(1.0, 1.0, 1.0, 0.88))
	var flash_col := Color(minf(base.r + 0.45, 1.8), minf(base.g + 0.40, 1.8), minf(base.b + 0.25, 1.6), 1.0)
	var tw := create_tween()
	tw.tween_property(b, "modulate", flash_col, 0.1)
	tw.tween_property(b, "modulate", base, 0.22)


func hide_backpack_button() -> void:
	_backpack_hidden_for_tutorial = true
	if _backpack_btn != null:
		_backpack_btn.visible = false
	if _backpack_dot != null:
		_backpack_dot.visible = false
	if _backpack_ui != null and _backpack_ui.visible and _backpack_ui.has_method("close_backpack"):
		_backpack_ui.call("close_backpack")


func _on_hud_visible_changed(vis: bool) -> void:
	top_left.visible = vis
	top_right.visible = vis
	bottom_left.visible = vis
	bottom_right.visible = vis
	if _backpack_btn != null:
		_backpack_btn.visible = vis and not _backpack_hidden_for_tutorial
	if not vis:
		boss_bar_wrap.visible = false
		status_label.visible = false
		_status_timer = 0.0
		if _objective_label != null:
			_objective_label.visible = false
		if _backpack_ui != null and _backpack_ui.visible:
			_backpack_ui.close_backpack()
	elif _objective_label != null and _objective_label.text != "" and not boss_bar_wrap.visible:
		_objective_label.visible = true


func _setup_objective_label() -> void:
	_objective_label = Label.new()
	_objective_label.name = "ObjectiveLabel"
	_objective_label.anchor_left = 0.5
	_objective_label.anchor_right = 0.5
	_objective_label.offset_left = -110.0
	_objective_label.offset_right = 110.0
	_objective_label.offset_top = 8.0
	_objective_label.offset_bottom = 24.0
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label.add_theme_font_size_override("font_size", 9)
	_objective_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
	_objective_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.06, 1.0))
	_objective_label.add_theme_constant_override("outline_size", 2)
	_objective_label.visible = false
	add_child(_objective_label)


func _on_objective_text_changed(text: String) -> void:
	if _objective_label == null:
		return
	var want_vis: bool = text != "" and top_left.visible and not boss_bar_wrap.visible
	if text == _cached_objective_text and want_vis == _objective_label.visible and _objective_label.text == text:
		return
	_cached_objective_text = text
	if _objective_label.text != text:
		_objective_label.text = text
	_objective_label.visible = want_vis


func _on_damage_vignette() -> void:
	_vignette_alpha = 0.18
	_bar_shake = 0.18


func _on_energy_gained() -> void:
	_en_flash = 1.0


func _setup_energy_deny_feedback() -> void:
	var skill_map := {1: btn_skill1, 2: btn_skill2, 3: btn_skill3}
	for idx in skill_map.keys():
		var btn: TouchScreenButton = skill_map[idx]
		if btn == null:
			continue
		var fr := ReferenceRect.new()
		fr.editor_only = false
		fr.border_color = Color(1.0, 0.22, 0.22, 0.96)
		fr.border_width = 2.0
		fr.position = Vector2(-1.0, -1.0)
		fr.size = Vector2(36.0, 36.0)
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fr.visible = false
		btn.add_child(fr)
		_skill_deny_frames[idx] = fr

	# Tổng hợp âm click trầm ngắn (0.06s 16-bit PCM WAV) nhẹ máy, không cần file ngoài
	_deny_sfx_player = AudioStreamPlayer.new()
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 11025
	wav.stereo = false
	var sample_count: int = 660
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t: float = float(i) / 11025.0
		var env: float = maxf(0.0, 1.0 - float(i) / float(sample_count))
		var freq: float = lerpf(195.0, 88.0, float(i) / float(sample_count))
		var s: float = sin(TAU * freq * t) * env * env * 0.42
		var pcm: int = clampi(int(s * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	wav.data = data
	_deny_sfx_player.stream = wav
	_deny_sfx_player.volume_db = -6.0
	add_child(_deny_sfx_player)


func _on_energy_insufficient(skill_index: int) -> void:
	_en_deny_timer = 0.20
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "energy_low")
	elif _deny_sfx_player != null and is_instance_valid(_deny_sfx_player):
		_deny_sfx_player.play()
	var fr := _skill_deny_frames.get(skill_index, null) as ReferenceRect
	if fr != null and is_instance_valid(fr):
		fr.visible = true
		fr.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_interval(0.14)
		tw.tween_property(fr, "modulate:a", 0.0, 0.06)
		tw.tween_callback(func() -> void:
			if is_instance_valid(fr):
				fr.visible = false
		)


func _on_screen_flash(col: Color, duration: float) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	var d: float = maxf(0.02, duration)
	if col.a <= 0.01:
		flash_rect.color = Color(col.r, col.g, col.b, 0.0)
		flash_rect.visible = false
		return
	var safe_a: float = minf(col.a, 0.18)
	flash_rect.color = Color(col.r, col.g, col.b, safe_a)
	flash_rect.visible = true
	_flash_tween = create_tween()
	_flash_tween.set_ignore_time_scale(true)
	_flash_tween.tween_property(flash_rect, "color:a", 0.0, d)
	_flash_tween.tween_callback(func() -> void:
		if flash_rect.color.a <= 0.01:
			flash_rect.visible = false
	)


func _on_retry_pressed() -> void:
	# Gỡ mọi trạng thái đứng hình trước khi làm bất cứ điều gì
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.hard_reset_time()
	if SceneTransition != null and SceneTransition.get("_busy") == true:
		return
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	if _backpack_ui != null and _backpack_ui.visible:
		_backpack_ui.call("close_backpack")
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory_overlay.visible = false
	victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().paused = false
	GameState.cutscene_active = false
	# Ensure minimum potions via SaveSystem (Single Writer, atomic)
	if is_inside_tree():
		get_node("/root/SaveSystem").call("set_potions", GameState.MIN_START_POTIONS)
	#else fallback direct if no node
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", false)
	GameState.restart_game()


func _on_menu_pressed() -> void:
	if SceneTransition != null and SceneTransition.get("_busy") == true:
		return
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	if _backpack_ui != null and _backpack_ui.visible:
		_backpack_ui.call("close_backpack")
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory_overlay.visible = false
	victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().paused = false
	GameState.cutscene_active = false
	# Ensure minimum potions via SaveSystem (Single Writer, atomic)
	if is_inside_tree():
		get_node("/root/SaveSystem").call("set_potions", GameState.MIN_START_POTIONS)
	#else fallback direct if no node
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", false)
	GameState.go_to_main_menu()


func _on_pause_resume_pressed() -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_overlay.has_node("Dimmer"):
		(pause_overlay.get_node("Dimmer") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.visible = false
	get_tree().paused = false
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", false)


func _on_pause_pressed() -> void:
	if victory_overlay.visible or GameState.cutscene_active:
		return
	if _backpack_ui != null and _backpack_ui.visible:
		_backpack_ui.call("close_backpack")
		return
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	var will_pause: bool = not get_tree().paused
	get_tree().paused = will_pause
	pause_overlay.visible = will_pause
	var mf: Control.MouseFilter = Control.MOUSE_FILTER_STOP if will_pause else Control.MOUSE_FILTER_IGNORE
	pause_overlay.mouse_filter = mf
	if pause_overlay.has_node("Dimmer"):
		(pause_overlay.get_node("Dimmer") as Control).mouse_filter = mf
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("set_paused_duck"):
		mm.call("set_paused_duck", will_pause)
	status_label.visible = false
	_status_timer = 0.0
	if will_pause:
		refresh_state_snapshot()
		_save_runtime_resume_point()
		var psize := pause_panel.size
		if psize.x <= 0.0 or psize.y <= 0.0:
			psize = pause_panel.custom_minimum_size
		pause_panel.pivot_offset = psize * 0.5
		pause_panel.scale = Vector2(0.88, 0.88)
		pause_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_ignore_time_scale(true)
		tw.tween_property(pause_panel, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pause_panel, "modulate:a", 1.0, 0.14)


func _setup_menu_button_art() -> void:
	var ui: Dictionary = MenuArtLoader.get_ui_buttons()
	var btn_n: Texture2D = ui.get("btn_normal", null)
	var btn_h: Texture2D = ui.get("btn_hover", null)
	var div_t: Texture2D = ui.get("divider", null)
	if div_t != null:
		pause_divider.texture = div_t
		pause_divider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Đồng bộ chữ nút
	if retry_label != null:
		retry_label.text = "CHƠI LẠI"
	var menu_lbl := end_menu_btn.get_node_or_null("MenuLabel") as Label
	if menu_lbl != null:
		menu_lbl.text = "VỀ MENU"
	var pause_resume_lbl := pause_resume_btn.get_node_or_null("Label") as Label
	if pause_resume_lbl != null:
		pause_resume_lbl.text = "TIẾP TỤC"
	var pause_restart_lbl := pause_restart_btn.get_node_or_null("Label") as Label
	if pause_restart_lbl != null:
		pause_restart_lbl.text = "CHƠI LẠI"
	var pause_menu_lbl := pause_menu_btn.get_node_or_null("Label") as Label
	if pause_menu_lbl != null:
		pause_menu_lbl.text = "VỀ MENU"
	for b in [retry_btn, end_menu_btn, pause_resume_btn, pause_restart_btn, pause_menu_btn]:
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		if btn_n != null:
			b.texture_normal = btn_n
		if btn_h != null:
			b.texture_hover = btn_h
			b.texture_pressed = btn_h
			b.texture_focused = btn_h
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.pivot_offset = b.custom_minimum_size * 0.5
		var cb_in: Callable = _animate_ui_btn_scale.bind(b, 1.04)
		var cb_out: Callable = _animate_ui_btn_scale.bind(b, 1.0)
		if not b.mouse_entered.is_connected(cb_in):
			b.mouse_entered.connect(cb_in)
		if not b.mouse_exited.is_connected(cb_out):
			b.mouse_exited.connect(cb_out)
		if not b.button_down.is_connected(cb_in):
			b.button_down.connect(cb_in)
		if not b.button_up.is_connected(cb_out):
			b.button_up.connect(cb_out)
	retry_btn.pivot_offset = retry_btn.custom_minimum_size * 0.5


func _animate_ui_btn_scale(b: TextureButton, target: float) -> void:
	b.pivot_offset = (b.size if b.size.x > 0.0 else b.custom_minimum_size) * 0.5
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(b, "scale", Vector2(target, target), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _backpack_ui != null and _backpack_ui.visible:
			_backpack_ui.call("close_backpack")
			get_viewport().set_input_as_handled()
			return
		_on_pause_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_toggle"):
		if _backpack_ui != null:
			if GameState.cutscene_active:
				return
			if victory_overlay != null and victory_overlay.visible:
				return
			if pause_overlay != null and pause_overlay.visible:
				return
			_backpack_ui.call("toggle_backpack")
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if GameState.cutscene_active:
		if _left_held:
			_left_held = false
			Input.action_release("move_left")
		if _right_held:
			_right_held = false
			Input.action_release("move_right")
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var act: String = _hit_dpad(t.position)
			if act != "":
				_dpad_touches[t.index] = act
				_sync_dpad_actions()
		elif _dpad_touches.has(t.index):
			_dpad_touches.erase(t.index)
			_sync_dpad_actions()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _dpad_touches.has(d.index):
			var act_drag: String = _hit_dpad(d.position)
			if act_drag != "":
				_dpad_touches[d.index] = act_drag
			else:
				_dpad_touches.erase(d.index)
			_sync_dpad_actions()


func _hit_dpad(pos: Vector2) -> String:
	var lc: Vector2 = btn_left.global_position + Vector2(22, 22)
	var rc: Vector2 = btn_right.global_position + Vector2(22, 22)
	var zl: float = lc.x - 36.0
	var zr: float = rc.x + 36.0
	var zt: float = minf(lc.y, rc.y) - 36.0
	var zb: float = maxf(lc.y, rc.y) + 36.0
	if pos.x >= zl and pos.x <= zr and pos.y >= zt and pos.y <= zb:
		var mid_x: float = (lc.x + rc.x) * 0.5
		return "move_left" if pos.x < mid_x else "move_right"
	return ""


func _sync_dpad_actions() -> void:
	var want_left: bool = false
	var want_right: bool = false
	for act in _dpad_touches.values():
		if act == "move_left":
			want_left = true
		elif act == "move_right":
			want_right = true

	if want_left != _left_held:
		_left_held = want_left
		if _left_held:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		btn_left.modulate = Color(1.22, 1.15, 0.95, 0.98) if _left_held else Color(1, 1, 1, 0.85)
		btn_left.scale = Vector2(0.9, 0.9) if _left_held else Vector2(1.0, 1.0)

	if want_right != _right_held:
		_right_held = want_right
		if _right_held:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right")
		btn_right.modulate = Color(1.22, 1.15, 0.95, 0.98) if _right_held else Color(1, 1, 1, 0.85)
		btn_right.scale = Vector2(0.9, 0.9) if _right_held else Vector2(1.0, 1.0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	# Gỡ mọi listener tới Autoload để không còn callback ma khi CHƠI LẠI.
	for link in [
		[GameState.stats_changed, _on_stats_changed],
		[GameState.moli_changed, _on_moli_changed],
		[GameState.cooldowns_changed, _on_cooldowns_changed],
		[GameState.cooldown_seconds_changed, _on_cooldown_seconds_changed],
		[GameState.status_message, _on_status_message],
		[GameState.boss_hp_changed, _on_boss_hp_changed],
		[GameState.boss_bar_slide_in, _on_boss_bar_slide_in],
		[GameState.victory_triggered, _on_victory_triggered],
		[GameState.defeat_triggered, _on_defeat_triggered],
		[GameState.damage_vignette_triggered, _on_damage_vignette],
		[GameState.screen_flash_triggered, _on_screen_flash],
		[GameState.energy_gained, _on_energy_gained],
		[GameState.energy_insufficient, _on_energy_insufficient],
		[GameState.hud_visible_changed, _on_hud_visible_changed],
		[GameState.objective_text_changed, _on_objective_text_changed],
		[GameState.exp_changed, _on_exp_changed],
		[GameState.level_up_triggered, _on_level_up],
		[GameState.potions_changed, _on_potions_changed],
	]:
		var sig: Signal = link[0]
		var cb: Callable = link[1]
		if sig.is_connected(cb):
			sig.disconnect(cb)
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		if inv.has_signal("inventory_changed") and inv.is_connected("inventory_changed", _on_inventory_changed):
			inv.disconnect("inventory_changed", _on_inventory_changed)
		if inv.has_signal("new_item_marked") and inv.is_connected("new_item_marked", _on_inventory_changed):
			inv.disconnect("new_item_marked", _on_inventory_changed)
	if _left_held:
		Input.action_release("move_left")
	if _right_held:
		Input.action_release("move_right")


func _update_potion_display(potions: int) -> void:
	if potions == _cached_potions:
		return
	_cached_potions = potions
	potion_label.text = "x%d" % potions
	potion_badge.text = str(potions)
	btn_potion.modulate = Color(1, 1, 1, 0.88) if potions > 0 else Color(0.55, 0.55, 0.55, 0.42)


func _on_potions_changed(potions: int, _max_potions: int) -> void:
	_update_potion_display(potions)


func _on_stats_changed(hp: int, max_hp: int, energy: float, max_energy: float, potions: int, _max_potions: int) -> void:
	if hp <= 0:
		# Ngay khoảnh khắc HP <= 0: HUD hiện 0/max trước frame ngã xuống.
		force_hp_zero(max_hp)
	var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	_hp_target_w = 61.0 * ratio
	if not is_equal_approx(hp_fill.size.x, _hp_target_w):
		hp_fill.size.x = _hp_target_w
	var hp_str: String = "%d/%d" % [hp, max_hp]
	if hp_str != _cached_hp_text:
		_cached_hp_text = hp_str
		hp_label.text = hp_str
	_low_hp = ratio > 0.0 and ratio < 0.3
	_last_hp = hp

	var en_w: float = 46.0 * clampf(energy / max_energy, 0.0, 1.0)
	if not is_equal_approx(en_fill.size.x, en_w):
		en_fill.size.x = en_w
	var en_str: String = "%d/%d" % [int(energy), int(max_energy)]
	if en_str != _cached_en_text:
		_cached_en_text = en_str
		en_label.text = en_str
	if potions != _cached_potions:
		_update_potion_display(potions)


func force_hp_zero(max_hp: int = -1) -> void:
	# Cập nhật tức thì khi chết: bỏ qua tween/dirty-check
	var max_v: int = max_hp
	if max_v <= 0:
		var parts := _cached_hp_text.split("/")
		if parts.size() == 2:
			max_v = maxi(1, int(parts[1]))
		else:
			max_v = maxi(1, _last_hp)
	_hp_target_w = 0.0
	hp_fill.size.x = 0.0
	hp_delay.size.x = 0.0
	var hp_str := "0/%d" % max_v
	_cached_hp_text = hp_str
	hp_label.text = hp_str
	_low_hp = false
	_last_hp = 0


func _on_moli_changed(amount: int) -> void:
	if amount == _cached_moli:
		return
	_cached_moli = amount
	moli_label.text = str(amount)


func _on_exp_changed(level: int, exp_cur: int, exp_next: int) -> void:
	var target: float = clampf(float(exp_cur) / float(maxi(1, exp_next)), 0.0, 1.0)
	if _exp_bar_fill == null:
		_exp_display_level = level
		_exp_ratio = target
		_exp_target_ratio = target
		return
	if level > _exp_display_level:
		# Tràn mượt: tăng tốc tới sát đầy -> lóe sáng -> tràn sang cấp mới
		_exp_target_ratio = 1.0
		_exp_new_target = target
		_exp_pending_level = level
		_exp_pending_wrap = true
		_exp_flash_timer = maxf(_exp_flash_timer, 0.3)
	elif level == _exp_display_level and not _exp_pending_wrap:
		if target > _exp_ratio + 0.001:
			_exp_flash_timer = maxf(_exp_flash_timer, 0.28)
		_exp_target_ratio = target
		_exp_new_target = target
	elif level < _exp_display_level:
		_exp_display_level = level
		_exp_ratio = target
		_exp_target_ratio = target
		_exp_new_target = target
		_exp_pending_wrap = false


func _setup_exp_bar() -> void:
	if _exp_bar_fill != null and is_instance_valid(_exp_bar_fill):
		return
	if top_left == null:
		return
	_exp_bar_bg = ColorRect.new()
	_exp_bar_bg.name = "ExpBarBg"
	_exp_bar_bg.position = Vector2(10.0, 58.0)
	_exp_bar_bg.size = Vector2(76.0, 4.0)
	_exp_bar_bg.color = Color(0.06, 0.05, 0.08, 0.82)
	_exp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(_exp_bar_bg)
	_exp_bar_fill = ColorRect.new()
	_exp_bar_fill.name = "ExpBarFill"
	_exp_bar_fill.position = Vector2(1.0, 1.0)
	_exp_bar_fill.size = Vector2(0.0, 2.0)
	_exp_bar_fill.color = Color(1.0, 0.86, 0.36, 0.95)
	_exp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_bar_bg.add_child(_exp_bar_fill)


func _setup_levelup_fx() -> void:
	if _levelup_fx_root != null and is_instance_valid(_levelup_fx_root):
		return
	_levelup_fx_root = Control.new()
	_levelup_fx_root.name = "LevelUpFxRoot"
	_levelup_fx_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_levelup_fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_levelup_fx_root)


func _on_level_up(level: int, bonuses: Array[String]) -> void:
	_exp_flash_timer = 0.55
	if _levelup_fx_root == null or not is_instance_valid(_levelup_fx_root):
		return
	var anchor := Vector2(240.0, 100.0)
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if pl != null and is_instance_valid(pl):
		anchor = get_viewport().get_canvas_transform() * (pl.global_position + Vector2(0.0, -4.0))
	anchor.x = clampf(anchor.x, 72.0, 408.0)
	anchor.y = clampf(anchor.y, 72.0, 208.0)
	var fx := Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_levelup_fx_root.add_child(fx)
	var feet: Vector2 = anchor

	# Vòng elip mỏng dưới chân: vàng alpha 0.7 -> 0, nở 10 -> 34px trong 0.45s
	var ring := Line2D.new()
	ring.width = 1.2
	ring.antialiased = false
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rpts := PackedVector2Array()
	var segs: int = 24
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		rpts.append(Vector2(cos(a) * 10.0, sin(a) * 4.0))
	ring.points = rpts
	ring.default_color = Color(1.0, 0.90, 0.42, 0.7)
	ring.position = feet
	ring.scale = Vector2.ONE
	fx.add_child(ring)
	var tw_ring := ring.create_tween().set_parallel(true)
	tw_ring.set_ignore_time_scale(true)
	tw_ring.tween_property(ring, "scale", Vector2(3.4, 3.4), 0.45).from(Vector2.ONE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_ring.tween_property(ring, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 8-10 đốm sáng pixel 2x2 bay lên
	var parts := CPUParticles2D.new()
	parts.position = feet + Vector2(0.0, -2.0)
	parts.texture = TEX_FIREFLY
	parts.amount = 10
	parts.lifetime = 0.55
	parts.one_shot = true
	parts.explosiveness = 0.9
	parts.direction = Vector2(0.0, -1.0)
	parts.spread = 28.0
	parts.gravity = Vector2(0.0, -18.0)
	parts.initial_velocity_min = 18.0
	parts.initial_velocity_max = 38.0
	parts.scale_amount_min = 1.0
	parts.scale_amount_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.60, 0.95))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 0.86, 0.35, 0.0))
	parts.color_ramp = grad
	fx.add_child(parts)
	parts.emitting = true

	# Chữ pixel "LÊN CẤP!" nhỏ gọn trên đầu
	var title := Label.new()
	title.text = "LÊN CẤP!"
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.45, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.06, 1.0))
	title.add_theme_constant_override("outline_size", 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = feet + Vector2(-28.0, -34.0)
	title.size = Vector2(56.0, 10.0)
	title.pivot_offset = Vector2(28.0, 5.0)
	title.scale = Vector2.ONE
	title.modulate.a = 0.95
	fx.add_child(title)
	var tw_title := title.create_tween().set_parallel(true)
	tw_title.set_ignore_time_scale(true)
	tw_title.tween_property(title, "position:y", title.position.y - 10.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_title.tween_property(title, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var tw_clean := fx.create_tween()
	tw_clean.set_ignore_time_scale(true)
	tw_clean.tween_interval(0.6)
	tw_clean.tween_callback(fx.queue_free)


func _on_cooldowns_changed(dash_ratio: float, s1_ratio: float, s2_ratio: float, s3_ratio: float, parry_ratio: float, energy: float) -> void:
	cd_dash.call("set_ratio", dash_ratio)
	cd_s1.call("set_ratio", s1_ratio)
	cd_s2.call("set_ratio", s2_ratio)
	cd_s3.call("set_ratio", s3_ratio)
	cd_parry.call("set_ratio", parry_ratio)

	var curr: Array[float] = [dash_ratio, s1_ratio, s2_ratio, s3_ratio, parry_ratio]
	var btns: Array[TouchScreenButton] = [btn_dash, btn_skill1, btn_skill2, btn_skill3, btn_parry]
	for i in range(5):
		if _prev_cds[i] > 0.0 and curr[i] == 0.0:
			_flash_btn_ready(btns[i])
		_prev_cds[i] = curr[i]

	btn_dash.modulate.a = 0.44 if dash_ratio > 0.0 else 0.86
	btn_parry.modulate.a = 0.44 if parry_ratio > 0.0 else 0.90
	btn_skill1.modulate.a = 0.38 if (energy < SKILL1_COST or s1_ratio > 0.0) else 0.88
	btn_skill2.modulate.a = 0.38 if (energy < SKILL2_COST or s2_ratio > 0.0) else 0.88
	btn_skill3.modulate.a = 0.38 if (energy < SKILL3_COST or s3_ratio > 0.0) else 0.88


func _on_cooldown_seconds_changed(dash_sec: float, s1_sec: float, s2_sec: float, s3_sec: float, parry_sec: float) -> void:
	var secs: Array[float] = [dash_sec, s1_sec, s2_sec, s3_sec, parry_sec]
	for i in range(mini(secs.size(), _cd_labels.size())):
		var s: float = secs[i]
		var lbl := _cd_labels[i]
		if s > 0.05:
			lbl.visible = true
			lbl.text = "%.1f" % s if s < 10.0 else str(int(ceilf(s)))
		else:
			lbl.visible = false


func _on_boss_bar_slide_in(hp: int, max_hp: int, phase: int) -> void:
	_on_boss_hp_changed(true, hp, max_hp, phase)
	boss_bar_wrap.position.y = -62.0
	boss_bar_wrap.visible = true
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(boss_bar_wrap, "position:y", _boss_bar_base_y, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_boss_hp_changed(show_bar: bool, hp: int, max_hp: int, phase: int) -> void:
	if GameState.cutscene_active and show_bar:
		return
	var was_vis: bool = boss_bar_wrap.visible
	boss_bar_wrap.visible = show_bar
	if show_bar:
		if _objective_label != null:
			_objective_label.visible = false
		_boss_target_w = 143.0 * clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		boss_hp_fill.size.x = _boss_target_w
		if not was_vis:
			boss_hp_delay.size.x = _boss_target_w
		# Glowing crimson Phase 2 frame tint
		if phase >= 2:
			boss_frame_tex.modulate = Color(1.38, 0.72, 0.72, 1.0)
			boss_hp_fill.color = Color(0.96, 0.22, 0.34, 1.0)
		else:
			boss_frame_tex.modulate = Color.WHITE
			boss_hp_fill.color = Color(0.76, 0.14, 0.18, 1.0)
		var new_name: String = GameState.current_boss_title if phase == 1 else GameState.current_boss_title_p2
		if not was_vis or boss_name_label.text != new_name:
			boss_name_label.text = new_name
			boss_name_label.visible = true
			boss_name_label.modulate.a = 1.0
			_boss_name_timer = 0.0


func _show_end_panel(title: String, title_col: Color, moli_total: int, status_text: String) -> void:
	refresh_state_snapshot()
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory_title.text = title
	victory_title.add_theme_color_override("font_color", title_col)
	victory_moli.text = "Moli thu thập: %d" % moli_total
	victory_status.text = status_text
	victory_overlay.visible = true
	victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	boss_bar_wrap.visible = false
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("stop_boss_boost"):
			mm.call("stop_boss_boost", 0.8, -6.0)
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", true)
	# Pivot đúng tâm bảng để scale không lệch góc
	var psize := victory_panel.size
	if psize.x <= 0.0 or psize.y <= 0.0:
		psize = victory_panel.custom_minimum_size
	victory_panel.pivot_offset = psize * 0.5
	victory_panel.scale = Vector2(0.85, 0.85)
	victory_panel.modulate.a = 0.0
	victory_particles.restart()
	victory_particles.emitting = true
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(victory_panel, "scale", Vector2(1.0, 1.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(victory_panel, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	get_tree().paused = true


func _on_victory_triggered(moli_total: int) -> void:
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("stop_boss_boost"):
		mm.call("stop_boss_boost", 0.6, -6.0)
	var title_txt: String = "TIÊU DIỆT TẤT CẢ"
	var sub_txt: String = "Kẻ địch đã hạ: Ảnh Thân Kuisar & Mắt Hư Vô đã bị tiêu diệt"
	if int(GameState.get_meta("current_chapter_id", 0)) == 3:
		title_txt = "VƯỢT ẢI THÀNH CÔNG"
		sub_txt = "Thần Mộc Hư Vô đã gục! Đã mở nhánh 4 & 5 trên Phiến Đá Cổ."
	_show_end_panel(
		title_txt,
		Color(1.0, 0.9, 0.32, 1.0),
		moli_total,
		sub_txt
	)


func _on_defeat_triggered(moli_total: int) -> void:
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("stop_boss_boost"):
		mm.call("stop_boss_boost", 0.6, -8.0)
	# Bảng THẤT BẠI chỉ được hiện sau khi HUD đã chốt 0/max_hp.
	force_hp_zero()
	_show_end_panel(
		"THẤT BẠI",
		Color(1.0, 0.42, 0.42, 1.0),
		moli_total,
		GameState.current_defeat_message
	)


func _make_victory_btn_style(tex: Texture2D, fallback_bg: Color, fallback_border: Color) -> StyleBox:
	if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex
		sbt.texture_margin_left = 0.0
		sbt.texture_margin_top = 0.0
		sbt.texture_margin_right = 0.0
		sbt.texture_margin_bottom = 0.0
		sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sbt.content_margin_left = 4.0
		sbt.content_margin_right = 4.0
		sbt.content_margin_top = 2.0
		sbt.content_margin_bottom = 2.0
		return sbt
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_bg
	sb.border_color = fallback_border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


func _setup_shop_nav_buttons() -> void:
	var targets: Array[Node] = [
		get_node_or_null("PauseOverlay/Panel/Box"),
		get_node_or_null("VictoryOverlay/Center/Panel/ContentBox/ButtonRow"),
	]
	for t in targets:
		if t == null:
			continue
		var is_pause_box: bool = str(t.name) == "Box"
		# Pause overlay: thêm Lưu & Thoát (lưu vị trí chơi hiện tại)
		if is_pause_box:
			var save_btn := Button.new()
			save_btn.name = "BtnSaveQuit"
			save_btn.text = "LƯU & THOÁT"
			save_btn.focus_mode = Control.FOCUS_NONE
			save_btn.process_mode = Node.PROCESS_MODE_ALWAYS
			save_btn.custom_minimum_size = Vector2(118, 25)
			save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			save_btn.add_theme_font_size_override("font_size", 11)
			save_btn.add_theme_color_override("font_color", Color(0.92, 1.0, 0.86, 1.0))
			save_btn.add_theme_color_override("font_hover_color", Color(0.98, 1.0, 0.92, 1.0))
			save_btn.add_theme_color_override("font_pressed_color", Color(0.86, 0.96, 0.8, 1.0))
			save_btn.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.04, 1.0))
			save_btn.add_theme_constant_override("outline_size", 2)
			var ssb := StyleBoxFlat.new()
			ssb.bg_color = Color(0.14, 0.24, 0.14, 0.95)
			ssb.border_color = Color(0.52, 0.86, 0.52, 0.95)
			ssb.set_border_width_all(1)
			ssb.set_corner_radius_all(2)
			save_btn.add_theme_stylebox_override("normal", ssb)
			var ssbh := ssb.duplicate()
			ssbh.bg_color = Color(0.20, 0.34, 0.20, 0.98)
			save_btn.add_theme_stylebox_override("hover", ssbh)
			save_btn.add_theme_stylebox_override("pressed", ssbh.duplicate())
			save_btn.add_theme_stylebox_override("focus", ssbh.duplicate())
			save_btn.pressed.connect(func() -> void:
				_save_runtime_resume_point()
				get_tree().paused = false
				GameState.cutscene_active = false
				GameState.save_game()
				SceneTransition.change_scene_fast(GameState.MAIN_MENU_SCENE, 0.25)
			)
			t.add_child(save_btn)

		var btn := Button.new()
		btn.name = "BtnGoShop"
		btn.text = "VỀ TIỆM THUỐC"
		btn.focus_mode = Control.FOCUS_NONE
		btn.process_mode = Node.PROCESS_MODE_ALWAYS
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.custom_minimum_size = Vector2(118, 25) if is_pause_box else Vector2(96, 26)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		# Cùng cỡ chữ pixel / outline / màu với "CHƠI LẠI" & "VỀ MENU"
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.9, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.62, 1.0))
		btn.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.04, 1.0))
		btn.add_theme_constant_override("outline_size", 2)
		# StyleBoxTexture cắt từ sheet_victory_panel.png (btn_normal / btn_hover)
		var sb_n := _make_victory_btn_style(_victory_btn_normal_tex, Color(0.22, 0.15, 0.10, 0.96), Color(0.86, 0.68, 0.34, 0.98))
		var sb_h := _make_victory_btn_style(_victory_btn_hover_tex if _victory_btn_hover_tex != null else _victory_btn_normal_tex, Color(0.32, 0.23, 0.14, 0.98), Color(1.0, 0.84, 0.45, 1.0))
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_h.duplicate())
		btn.add_theme_stylebox_override("focus", sb_h.duplicate())
		btn.pressed.connect(func() -> void:
			_save_runtime_resume_point()
			get_tree().paused = false
			GameState.cutscene_active = false
			GameState.go_to_shop("Quán Thuốc — Hormaruin")
		)
		t.add_child(btn)


func _save_runtime_resume_point() -> void:
	var scene_path: String = ""
	if get_tree() != null and get_tree().current_scene != null:
		scene_path = str(get_tree().current_scene.scene_file_path)
	if scene_path == "":
		scene_path = GameState.last_scene_path
	# Dungeon/ải: lưu scene để tiếp tục đúng ải, spawn đầu ải an toàn
	GameState.record_last_location(scene_path, -1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_runtime_resume_point()


func _on_status_message(text: String) -> void:
	status_label.text = text
	if text == "":
		status_label.visible = false
		status_label.modulate.a = 0.0
		_status_timer = 0.0
	else:
		status_label.visible = true
		status_label.modulate.a = 1.0
		_status_timer = 1.2


func _setup_victory_art() -> void:
	# Hạt vàng-xanh nhẹ phía sau khung
	victory_particles.emitting = false
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.92, 0.45, 0.0))
	grad.add_point(0.25, Color(1.0, 0.9, 0.35, 0.85))
	grad.add_point(0.7, Color(0.45, 0.95, 0.7, 0.6))
	grad.set_color(grad.get_point_count() - 1, Color(0.3, 0.85, 0.55, 0.0))
	victory_particles.color_ramp = grad

	var img := _load_victory_image()
	if img == null:
		push_warning("[VictoryUI] Không load được sheet_victory_panel.png")
		return

	# Bảo đảm nền đen đã trong suốt (flood-fill) + bỏ đốm sao nhỏ lẻ
	_clean_victory_image(img)
	_strip_divider_corner_star(img)

	var frame_tex := _slice_victory_region(img, 0.18, 0.0, 0.82, 0.73)
	var btn_normal_tex := _slice_victory_region(img, 0.04, 0.74, 0.34, 0.98)
	var btn_hover_tex := _slice_victory_region(img, 0.35, 0.74, 0.65, 0.98)
	var divider_tex := _slice_victory_region(img, 0.66, 0.74, 0.94, 0.98)
	if btn_normal_tex != null and btn_normal_tex.get_width() > 0:
		_victory_btn_normal_tex = btn_normal_tex
	if btn_hover_tex != null and btn_hover_tex.get_width() > 0:
		_victory_btn_hover_tex = btn_hover_tex

	var ok_count := 0
	if frame_tex != null and frame_tex.get_width() > 0 and frame_tex.get_height() > 0:
		victory_board.texture = frame_tex
		victory_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ok_count += 1
	if divider_tex != null and divider_tex.get_width() > 0 and divider_tex.get_height() > 0:
		victory_divider.texture = divider_tex
		victory_divider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ok_count += 1
	if btn_normal_tex != null and btn_normal_tex.get_width() > 0 and btn_normal_tex.get_height() > 0:
		retry_btn.texture_normal = btn_normal_tex
		ok_count += 1
	if btn_hover_tex != null and btn_hover_tex.get_width() > 0 and btn_hover_tex.get_height() > 0:
		retry_btn.texture_hover = btn_hover_tex
		retry_btn.texture_pressed = btn_hover_tex
		ok_count += 1

	var fw := frame_tex.get_width() if frame_tex != null else 0
	var fh := frame_tex.get_height() if frame_tex != null else 0
	var bnw := btn_normal_tex.get_width() if btn_normal_tex != null else 0
	var bnh := btn_normal_tex.get_height() if btn_normal_tex != null else 0
	var bhw := btn_hover_tex.get_width() if btn_hover_tex != null else 0
	var bhh := btn_hover_tex.get_height() if btn_hover_tex != null else 0
	var dw := divider_tex.get_width() if divider_tex != null else 0
	var dh := divider_tex.get_height() if divider_tex != null else 0
	print("[VictoryUI] textures frame=%dx%d btn_normal=%dx%d btn_hover=%dx%d divider=%dx%d ok=%d/4" % [fw, fh, bnw, bnh, bhw, bhh, dw, dh, ok_count])

	# Neo lại hạt sáng theo tâm bảng
	var psize := victory_panel.size
	if psize.x <= 0.0 or psize.y <= 0.0:
		psize = victory_panel.custom_minimum_size
	victory_panel.pivot_offset = psize * 0.5
	victory_particles.position = psize * 0.5


func _load_victory_image() -> Image:
	# Ưu tiên load file thật (Android: file có thể chưa kịp .import)
	var abs_path := ProjectSettings.globalize_path(VP_SHEET_PATH)
	if FileAccess.file_exists(abs_path) or FileAccess.file_exists(VP_SHEET_PATH):
		var img := Image.load_from_file(abs_path)
		if img != null and img.get_width() > 0 and img.get_height() > 0:
			print("[VictoryUI] loaded via Image.load_from_file: ", abs_path)
			_ensure_rgba8(img)
			return img
		# thử đường dẫn res:// trực tiếp (một số môi trường)
		var img2 := Image.new()
		var err2 := img2.load(VP_SHEET_PATH)
		if err2 == OK and img2.get_width() > 0 and img2.get_height() > 0:
			print("[VictoryUI] loaded via Image.load res://")
			_ensure_rgba8(img2)
			return img2
	# Fallback: ResourceLoader / load()
	var tex = load(VP_SHEET_PATH)
	if tex is Texture2D:
		var timg := (tex as Texture2D).get_image()
		if timg != null and timg.get_width() > 0 and timg.get_height() > 0:
			print("[VictoryUI] loaded via load() fallback")
			_ensure_rgba8(timg)
			return timg
	return null


func _ensure_rgba8(img: Image) -> void:
	if img == null:
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)


func _slice_victory_region(img: Image, x0r: float, y0r: float, x1r: float, y1r: float) -> ImageTexture:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := clampi(int(round(float(w) * x0r)), 0, w - 1)
	var y0 := clampi(int(round(float(h) * y0r)), 0, h - 1)
	var x1 := clampi(int(round(float(w) * x1r)), x0 + 1, w)
	var y1 := clampi(int(round(float(h) * y1r)), y0 + 1, h)
	var rw := x1 - x0
	var rh := y1 - y0
	if rw <= 0 or rh <= 0:
		return null
	var region := Image.create(rw, rh, false, Image.FORMAT_RGBA8)
	region.blit_rect(img, Rect2i(x0, y0, rw, rh), Vector2i.ZERO)
	_trim_transparent(region)
	if region.get_width() <= 0 or region.get_height() <= 0:
		return null
	return ImageTexture.create_from_image(region)


func _trim_transparent(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var minx := w
	var miny := h
	var maxx := -1
	var maxy := -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.01:
				if x < minx: minx = x
				if x > maxx: maxx = x
				if y < miny: miny = y
				if y > maxy: maxy = y
	if maxx < minx or maxy < miny:
		return
	var nw := maxx - minx + 1
	var nh := maxy - miny + 1
	if nw == w and nh == h:
		return
	var trimmed := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	trimmed.blit_rect(img, Rect2i(minx, miny, nw, nh), Vector2i.ZERO)
	img.copy_from(trimmed)


func _strip_divider_corner_star(img: Image) -> void:
	# Che góc nhỏ 6% dưới-phải của thanh ngăn để sạch dấu ngôi sao
	var w := img.get_width()
	var h := img.get_height()
	var x0 := int(round(float(w) * 0.66))
	var y0 := int(round(float(h) * 0.74))
	var x1 := int(round(float(w) * 0.94))
	var y1 := int(round(float(h) * 0.98))
	var dw := maxi(1, x1 - x0)
	var dh := maxi(1, y1 - y0)
	# vùng 6% dưới-phải của chính thanh ngăn
	var corner_x0 := x0 + int(round(float(dw) * 0.94))
	var corner_y0 := y0 + int(round(float(dh) * 0.60))
	for y in range(maxi(0, corner_y0), mini(h, y1)):
		for x in range(maxi(0, corner_x0), mini(w, x1)):
			img.set_pixel(x, y, Color(0, 0, 0, 0))
	# Dọn thêm component nhỏ lẻ trong vùng divider (bắt cả sao nhỏ lơ lửng)
	_remove_small_components_in_rect(img, Rect2i(x0, y0, dw, dh), 120)


func _remove_small_components_in_rect(img: Image, rect: Rect2i, max_pixels: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rx0 := clampi(rect.position.x, 0, w)
	var ry0 := clampi(rect.position.y, 0, h)
	var rx1 := clampi(rect.position.x + rect.size.x, 0, w)
	var ry1 := clampi(rect.position.y + rect.size.y, 0, h)
	var rw := rx1 - rx0
	var rh := ry1 - ry0
	if rw <= 0 or rh <= 0:
		return
	var seen := PackedByteArray()
	seen.resize(rw * rh)
	for yy in range(rh):
		for xx in range(rw):
			var i := yy * rw + xx
			if seen[i] == 1:
				continue
			var gx := rx0 + xx
			var gy := ry0 + yy
			if img.get_pixel(gx, gy).a <= 0.01:
				seen[i] = 1
				continue
			var comp: Array[Vector2i] = []
			var q: Array[Vector2i] = [Vector2i(xx, yy)]
			seen[i] = 1
			var qi := 0
			while qi < q.size():
				var p: Vector2i = q[qi]
				qi += 1
				comp.append(p)
				for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx < 0 or nx >= rw or ny < 0 or ny >= rh:
						continue
					var ni := ny * rw + nx
					if seen[ni] == 1:
						continue
					var gnx := rx0 + nx
					var gny := ry0 + ny
					if img.get_pixel(gnx, gny).a <= 0.01:
						seen[ni] = 1
						continue
					seen[ni] = 1
					q.append(Vector2i(nx, ny))
			if comp.size() > 0 and comp.size() < max_pixels:
				for p in comp:
					img.set_pixel(rx0 + p.x, ry0 + p.y, Color(0, 0, 0, 0))


func _clean_victory_image(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	# flood-fill nền đen từ mép
	var visited := PackedByteArray()
	visited.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in range(w):
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in range(h):
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var c := img.get_pixel(p.x, p.y)
		# xóa nền đen/near-black
		if c.r <= 0.04 and c.g <= 0.04 and c.b <= 0.04:
			img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
			stack.append(Vector2i(p.x + 1, p.y))
			stack.append(Vector2i(p.x - 1, p.y))
			stack.append(Vector2i(p.x, p.y + 1))
			stack.append(Vector2i(p.x, p.y - 1))
	# bỏ đốm sao nhỏ lẻ (component alpha nhỏ)
	var seen := PackedByteArray()
	seen.resize(w * h)
	for y in range(h):
		for x in range(w):
			var i := y * w + x
			if seen[i] == 1:
				continue
			if img.get_pixel(x, y).a <= 0.01:
				seen[i] = 1
				continue
			var comp: Array[Vector2i] = []
			var q: Array[Vector2i] = [Vector2i(x, y)]
			seen[i] = 1
			var qi := 0
			while qi < q.size():
				var qp: Vector2i = q[qi]
				qi += 1
				comp.append(qp)
				for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
					var np: Vector2i = qp + d
					if np.x < 0 or np.x >= w or np.y < 0 or np.y >= h:
						continue
					var ni := np.y * w + np.x
					if seen[ni] == 1:
						continue
					if img.get_pixel(np.x, np.y).a <= 0.01:
						seen[ni] = 1
						continue
					seen[ni] = 1
					q.append(np)
			# xóa đốm rất nhỏ (ngôi sao nhỏ góc phải thanh ngăn)
			if comp.size() > 0 and comp.size() < 120:
				var max_a := 0.0
				for p2 in comp:
					max_a = maxf(max_a, img.get_pixel(p2.x, p2.y).a)
				if comp.size() < 80 or max_a < 0.9:
					for p2 in comp:
						img.set_pixel(p2.x, p2.y, Color(0, 0, 0, 0))


func _setup_backpack_ui() -> void:
	# Nút balo sát bên trái nút pause (góc trên phải, trong TopRight rộng 62px)
	_backpack_btn = TouchScreenButton.new()
	_backpack_btn.name = "BtnBackpack"
	var bp_tex := _load_tex_remove_black(TEX_BACKPACK_BTN_PATH)
	if bp_tex == null:
		bp_tex = _make_fallback_backpack_icon()
	_backpack_btn.texture_normal = bp_tex
	_backpack_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backpack_btn.modulate = Color(1.0, 1.0, 1.0, 0.94)
	_backpack_btn.position = Vector2(2, 0)
	_fit_touch_button_texture(_backpack_btn, Vector2(26, 26))
	_backpack_btn.pressed.connect(_on_backpack_pressed)
	top_right.add_child(_backpack_btn)

	_backpack_dot = ColorRect.new()
	_backpack_dot.name = "Dot"
	_backpack_dot.size = Vector2(10, 10)
	_backpack_dot.position = Vector2(bp_tex.get_width() - 12, 2)
	_backpack_dot.color = Color(1.0, 0.28, 0.22, 1.0)
	_backpack_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_dot.visible = false
	_backpack_btn.add_child(_backpack_dot)

	# Instance BackpackUI (luôn khởi tạo đóng + MOUSE_FILTER_IGNORE)
	var bp_scene := BACKPACK_UI_SCENE
	if bp_scene != null:
		_backpack_ui = bp_scene.instantiate() as Control
		if _backpack_ui != null:
			_backpack_ui.visible = false
			_backpack_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_backpack_ui.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(_backpack_ui)

	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null:
		if inv.has_signal("inventory_changed"):
			inv.connect("inventory_changed", _on_inventory_changed)
		if inv.has_signal("new_item_marked"):
			inv.connect("new_item_marked", _on_inventory_changed)
	_on_inventory_changed()


func _make_fallback_backpack_icon() -> ImageTexture:
	var img := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color(0.18, 0.13, 0.10, 0.95)
	var br := Color(0.86, 0.70, 0.34, 1.0)
	var bag := Color(0.55, 0.34, 0.18, 1.0)
	for y in range(1, 25):
		for x in range(1, 25):
			if x == 1 or x == 24 or y == 1 or y == 24:
				img.set_pixel(x, y, br)
			else:
				img.set_pixel(x, y, bg)
	for y in range(8, 21):
		for x in range(6, 20):
			img.set_pixel(x, y, bag)
	for x in range(9, 17):
		img.set_pixel(x, 6, br)
		img.set_pixel(x, 7, br)
	for x in range(11, 15):
		img.set_pixel(x, 13, br)
		img.set_pixel(x, 14, br)
	return ImageTexture.create_from_image(img)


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
	# Resize về 64x64 (INTERPOLATE_NEAREST) TRƯỚC khi tách nền đen #000000 (nhanh hơn ~1000x!)
	if img.get_width() > 64 or img.get_height() > 64:
		img.resize(64, 64, Image.INTERPOLATE_NEAREST)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.r <= 0.04 and c.g <= 0.04 and c.b <= 0.04:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _fit_touch_button_texture(btn: TouchScreenButton, target: Vector2) -> void:
	if btn == null or btn.texture_normal == null:
		return
	var tex_size: Vector2 = btn.texture_normal.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var sx: float = target.x / tex_size.x
	var sy: float = target.y / tex_size.y
	btn.scale = Vector2(sx, sy)


func _on_backpack_pressed() -> void:
	if _backpack_ui == null:
		return
	if GameState.cutscene_active:
		return
	if get_tree().paused and not _backpack_ui.visible:
		# đang pause bởi menu khác
		if pause_overlay != null and pause_overlay.visible:
			return
	_backpack_ui.call("toggle_backpack")


func _on_inventory_changed() -> void:
	if _backpack_dot == null:
		return
	var inv := get_node_or_null("/root/InventoryManager")
	_backpack_dot.visible = (not _backpack_hidden_for_tutorial) and inv != null and bool(inv.get("has_new_item"))
