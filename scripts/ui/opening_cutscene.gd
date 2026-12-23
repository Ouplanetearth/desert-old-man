extends Control

const TUTORIAL_SCENE: String = "res://scenes/levels/TestArena.tscn"

# Chân dung cảm xúc có sẵn trong assets/pixel16/intro/
const P_YOUNG_SMILE: Texture2D = preload("res://assets/pixel16/intro/portrait_young_smile.png")
const P_YOUNG_SHOCK: Texture2D = preload("res://assets/pixel16/intro/portrait_young_shock.png")
const P_OLDMAN_CALM: Texture2D = preload("res://assets/pixel16/intro/portrait_oldman_calm.png")
const P_OLDMAN_FIERCE: Texture2D = preload("res://assets/pixel16/intro/portrait_oldman_fierce.png")
const P_KUISAR_SMIRK: Texture2D = preload("res://assets/pixel16/intro/portrait_kuisar_smirk.png")
const P_KUISAR_MAD: Texture2D = preload("res://assets/pixel16/intro/portrait_kuisar_mad.png")

# VFX sheets/textures
const TEX_RING_RED: Texture2D = preload("res://assets/pixel16/intro_cine/cine_ring_red.png")
const TEX_SLASH_BLUE: Texture2D = preload("res://assets/pixel16/intro_cine/cine_slash_blue.png")
const TEX_DIVIDER_BLUE: Texture2D = preload("res://assets/pixel16/intro_cine/cine_divider_blue.png")
const TEX_LIGHTNING_VFX: Texture2D = preload("res://assets/dark_sheets/anim_intro_vfx_8f.png")
const TEX_EMBLEMS: Texture2D = preload("res://assets/dark_sheets/ui_cine_title_emblems.png")

# 22 cú máy — mỗi shot map đúng 1 file duy nhất, KHÔNG fallback trùng.
const SHOTS: Array[Dictionary] = [
	{
		"img": "res://assets/dark_sheets/cine_01_kingdom_wide.png",
		"dur": 2.6, "speaker": "DẪN TRUYỆN", "portrait": null,
		"text": "Mười năm trước, khi gió còn mang mùi cỏ non... Hormaruin từng là trái tim rực sáng giữa đại ngàn xanh thẳm.",
		"fx": "cine01_warm", "cam_mode": "zoom_out_slow", "transition": "fade_in", "particles": "gold_sun",
	},
	{
		"img": "res://assets/dark_sheets/cine_02_four_knights_lowangle.png",
		"dur": 2.8, "speaker": "DẪN TRUYỆN", "portrait": "young_smile",
		"text": "Bốn người bạn từng thề sinh tử gìn giữ vùng đất ấy. Nhưng giữa những tràng pháo tay dành cho lưỡi đao xanh, một hạt mầm đố kỵ đã âm thầm nảy nở.",
		"fx": "cine02_gold_glint", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "gold_sun",
	},
	{
		"img": "res://assets/dark_sheets/cine_03_ring_closeup.png",
		"dur": 2.2, "speaker": "KUISAR", "portrait": "kuisar_smirk",
		"text": "Kuisar lẻn xuống lòng đất, đưa tay chạm vào chiếc Nhẫn Cấm — đánh đổi cả linh hồn để đoạt lấy quyền năng tối thượng.",
		"fx": "cine03_ring_sparks", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "red_sparks",
	},
	{
		"img": "res://assets/dark_sheets/cine_04_ring_explosion.png",
		"dur": 1.9, "speaker": "KUISAR", "portrait": "kuisar_smirk",
		"text": "Mạch cổ ấn vỡ tung. Bóng tối thức tỉnh...",
		"fx": "cine04_explosion", "cam_mode": "punch_in", "transition": "flash_white_red", "particles": "fire_burst",
	},
	{
		"img": "res://assets/dark_sheets/cine_05_kuisar_eye_closeup.png",
		"dur": 1.8, "speaker": "KUISAR", "portrait": "kuisar_mad",
		"text": "Và người bạn năm nào... không còn nữa.",
		"fx": "cine05_red_eye", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "purple_ash",
	},
	{
		"img": "res://assets/dark_sheets/cine_06_courtyard_storm.png",
		"dur": 2.0, "speaker": "DẪN TRUYỆN", "portrait": "kuisar_mad",
		"text": "Đêm định mệnh ấy, bầu trời Hormaruin nhuộm đặc một màu máu.",
		"fx": "cine06_lightning", "cam_mode": "punch_in", "transition": "flash_lightning", "particles": "embers_up",
	},
	{
		"img": "res://assets/dark_sheets/cine_07_kuisar_strike.png",
		"dur": 2.1, "speaker": "KUISAR", "portrait": "kuisar_mad",
		"text": "Hắn giáng xuống hai người từng coi hắn là tri kỷ...",
		"fx": "cine07_lightning_strike", "cam_mode": "punch_in", "transition": "flash_red", "particles": "embers_up",
	},
	{
		"img": "res://assets/dark_sheets/cine_08_soul_siphon.png",
		"dur": 2.4, "speaker": "DẪN TRUYỆN", "portrait": "kuisar_mad",
		"text": "Rút cạn cả sinh mệnh lẫn vinh quang của họ vào chiếc nhẫn trên tay.",
		"fx": "cine08_soul_drain", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "soul_spiral",
	},
	{
		"img": "res://assets/dark_sheets/cine_09_hero_shocked.png",
		"dur": 2.2, "speaker": "HIỆP SĨ TRẺ", "portrait": "young_shock",
		"text": "Giữa biển lửa, tiếng gào bất lực cũng chìm vào tiếng sấm...",
		"fx": "cine09_panic", "cam_mode": "punch_in", "transition": "flash_orange", "particles": "embers_heavy",
	},
	{
		"img": "res://assets/dark_sheets/cine_10_hero_fleeing.png",
		"dur": 1.9, "speaker": "HIỆP SĨ TRẺ", "portrait": "young_shock",
		"text": "Chỉ duy nhất một người sống sót thoát khỏi đêm tàn sát.",
		"fx": "cine10_escape", "cam_mode": "pan_left_fast", "transition": "flash_orange", "particles": "embers_heavy",
	},
	{
		"img": "res://assets/dark_sheets/cine_11_burning_skyline.png",
		"dur": 2.3, "speaker": "DẪN TRUYỆN", "portrait": null,
		"text": "Quê hương lụi tàn sau lưng, để lại lời thề không thể nguôi ngoai.",
		"fx": "none", "cam_mode": "zoom_out_slow", "transition": "crossfade", "particles": "embers_up",
	},
	{
		"img": "res://assets/dark_sheets/cine_12_ten_years_exile.png",
		"dur": 2.5, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Mười năm lưu lạc giữa bão cát... nỗi đau chỉ lắng xuống, chưa bao giờ tắt.",
		"fx": "none", "cam_mode": "pan_right", "transition": "crossfade", "particles": "dust",
	},
	{
		"img": "res://assets/dark_sheets/cine_13_blade_aged_hand.png",
		"dur": 2.4, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Mái tóc đã bạc màu tro, nhưng lời thề cũ vẫn sáng trên lưỡi thép.",
		"fx": "none", "cam_mode": "zoom_in", "transition": "blackout_10y", "particles": "dust",
	},
	{
		"img": "res://assets/dark_sheets/cine_14_hormaruin_decayed.png",
		"dur": 2.4, "speaker": "DẪN TRUYỆN", "portrait": null,
		"text": "Không còn ai che chở, Hormaruin héo úa từng ngày dưới lớp bụi cát.",
		"fx": "none", "cam_mode": "zoom_out_slow", "transition": "crossfade", "particles": "dust",
	},
	{
		"img": "res://assets/dark_sheets/cine_15_oldman_returns.png",
		"dur": 2.2, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Ông lão lặng lẽ quay về...",
		"fx": "none", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "dust",
	},
	{
		"img": "res://assets/dark_sheets/cine_16_shop_disguise.png",
		"dur": 2.4, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Ẩn mình sau quầy thuốc nhỏ giữa trung tâm, sống như một kẻ vô danh.",
		"fx": "none", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "gold_sun",
	},
	{
		"img": "res://assets/dark_sheets/cine_17_hidden_blade_reveal.png",
		"dur": 2.2, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Nhưng mỗi khi đêm xuống, thanh đao cổ dưới gầm quầy lại khẽ ngân lên.",
		"fx": "cine17_cyan_reveal", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "mist",
	},
	{
		"img": "res://assets/dark_sheets/cine_18_tracking_clues.png",
		"dur": 2.2, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Từng dấu vết mờ nhạt nhất... ông đều lần theo trong im lặng.",
		"fx": "none", "cam_mode": "zoom_out_slow", "transition": "crossfade", "particles": "dust",
	},
	{
		"img": "res://assets/dark_sheets/cine_19_dungeon_gate_approach.png",
		"dur": 2.3, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Cho tới đêm nay — ngay trước ngưỡng cửa Hầm Ngục Hormaruin.",
		"fx": "none", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "mist",
	},
	{
		"img": "res://assets/dark_sheets/cine_20_void_seal_clues.png",
		"dur": 1.9, "speaker": "ÔNG LÃO", "portrait": "oldman_calm",
		"text": "Tà khí của Kuisar vẫn còn rỉ ra từ từng kẽ đá...",
		"fx": "cine20_void_mist", "cam_mode": "punch_in", "transition": "crossfade", "particles": "red_mist",
	},
	{
		"img": "res://assets/dark_sheets/cine_21_oldman_draws_blade.png",
		"dur": 2.1, "speaker": "ÔNG LÃO", "portrait": "oldman_fierce",
		"text": "Mười năm ẩn nhẫn. Đã đến lúc đòi lại món nợ máu.",
		"fx": "cine21_slash", "cam_mode": "zoom_in", "transition": "slash_blue", "particles": "mist",
	},
	{
		"img": "res://assets/dark_sheets/cine_22_step_into_darkness.png",
		"dur": 2.2, "speaker": "", "portrait": null,
		"text": "",
		"fx": "cine22_fade_end", "cam_mode": "zoom_in", "transition": "crossfade", "particles": "mist",
	},
]

const PORTRAITS: Dictionary = {
	"young_smile": P_YOUNG_SMILE,
	"young_shock": P_YOUNG_SHOCK,
	"oldman_calm": P_OLDMAN_CALM,
	"oldman_fierce": P_OLDMAN_FIERCE,
	"kuisar_smirk": P_KUISAR_SMIRK,
	"kuisar_mad": P_KUISAR_MAD,
}

@onready var shot_stage: Control = $ShotLayer/ShotStage
@onready var shot_a: TextureRect = $ShotLayer/ShotStage/ShotA
@onready var shot_b: TextureRect = $ShotLayer/ShotStage/ShotB
@onready var fx_particles: CPUParticles2D = $ShotLayer/ShotStage/FxParticles

@onready var flash_rect: ColorRect = $FxLayer/FlashRect
@onready var cyan_glow: ColorRect = $FxLayer/CyanGlow
@onready var vfx_burst: Control = $FxLayer/VfxBurst
@onready var ring_red_tex: TextureRect = $FxLayer/VfxBurst/RingRedTex
@onready var slash_blue_tex: TextureRect = $FxLayer/VfxBurst/SlashBlueTex
@onready var lightning_tex: TextureRect = $FxLayer/VfxBurst/LightningTex
@onready var blackout_rect: ColorRect = $FxLayer/BlackoutRect
@onready var blackout_label: Label = $FxLayer/BlackoutRect/TimeCardLabel
@onready var blackout_divider: TextureRect = $FxLayer/BlackoutRect/DividerBlue

@onready var hud_layer: CanvasLayer = $HudLayer
@onready var dialog_box: NinePatchRect = $HudLayer/DialogBox
@onready var portrait_slot: Control = $HudLayer/DialogBox/PortraitSlot
@onready var portrait_tex: TextureRect = $HudLayer/DialogBox/PortraitSlot/PortraitTex
@onready var name_ribbon: NinePatchRect = $HudLayer/DialogBox/NameRibbon
@onready var speaker_label: Label = $HudLayer/DialogBox/NameRibbon/SpeakerLabel
@onready var text_label: Label = $HudLayer/DialogBox/TextLabel
@onready var next_arrow: TextureRect = $HudLayer/DialogBox/NextArrow
@onready var skip_button: Button = $HudLayer/SkipButton
@onready var tap_catcher: Button = $HudLayer/TapCatcher

var _tex_cache: Dictionary = {}
var _active_slot: TextureRect
var _standby_slot: TextureRect
var _current_idx: int = -1
var _shot_token: int = 0
var _finished: bool = false
var _typing: bool = false
var _in_blackout: bool = false
var _arrow_base_y: float = 0.0
var _stage_base_pos: Vector2 = Vector2.ZERO
var _shake_amp: float = 0.0
var _shake_time: float = 0.0
var _shake_total: float = 0.0
var _current_text_len: int = 0

var _cam_tween: Tween
var _fade_tween: Tween
var _fx_tween: Tween
var _ring_tween: Tween
var _slash_tween: Tween
var _glow_tween: Tween
var _type_tween: Tween
var _arrow_tween: Tween
var _blackout_tween: Tween
var _lightning_tween: Tween
var _extra_tween: Tween


func _ready() -> void:
	GameState.cutscene_active = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
		if mm.has_method("play_opening_story"):
			mm.call("play_opening_story", 0.8, 0.0)

	_active_slot = shot_a
	_standby_slot = shot_b
	_arrow_base_y = next_arrow.position.y
	_stage_base_pos = shot_stage.position
	shot_a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shot_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_preload_shot_textures()
	_validate_unique_shots()
	resized.connect(_sync_pivots)
	shot_stage.resized.connect(_sync_pivots)
	_sync_pivots()
	_reset_overlay_fx()
	_hide_arrow()

	skip_button.pressed.connect(_on_skip_pressed)
	tap_catcher.pressed.connect(_on_tap_advance)
	call_deferred("_play_shot", 0)


func _exit_tree() -> void:
	_kill_all_tweens()
	GameState.cutscene_active = false


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var falloff := _shake_time / maxf(0.01, _shake_total)
		var amp := _shake_amp * falloff
		shot_stage.position = _stage_base_pos + Vector2(
			randf_range(-amp, amp),
			randf_range(-amp, amp)
		)
	elif shot_stage.position != _stage_base_pos:
		shot_stage.position = _stage_base_pos


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_select"):
		_advance_input()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_advance_input()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_on_skip_pressed()
			get_viewport().set_input_as_handled()


func _on_tap_advance() -> void:
	if _finished:
		return
	_advance_input()


func _sync_pivots() -> void:
	var s := shot_stage.size
	if s.x <= 1.0 or s.y <= 1.0:
		s = get_viewport_rect().size
	if s.x <= 1.0 or s.y <= 1.0:
		s = Vector2(480.0, 270.0)
	for slot in [shot_a, shot_b]:
		slot.pivot_offset = s * 0.5
		slot.size = s
		slot.position = Vector2.ZERO
	fx_particles.position = s * 0.5
	fx_particles.emission_rect_extents = Vector2(s.x * 0.60, s.y * 0.58)
	# VFX centered
	ring_red_tex.pivot_offset = ring_red_tex.size * 0.5
	slash_blue_tex.pivot_offset = slash_blue_tex.size * 0.5
	lightning_tex.pivot_offset = lightning_tex.size * 0.5


func _preload_shot_textures() -> void:
	for shot in SHOTS:
		var path: String = shot.get("img", "")
		if path == "":
			continue
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				_tex_cache[path] = tex
		else:
			push_warning("[OpeningCutscene] THIẾU FILE ẢNH: %s (không fallback trùng)" % path)


func _validate_unique_shots() -> void:
	var seen: Dictionary = {}
	var names: Array[String] = []
	for i in range(SHOTS.size()):
		var path: String = SHOTS[i].get("img", "")
		var fname := path.get_file()
		names.append("%02d -> %s" % [i + 1, fname])
		if seen.has(path):
			push_warning("[OpeningCutscene] TRÙNG ẢNH: shot %d trùng shot %d (%s)" % [i + 1, int(seen[path]) + 1, fname])
		else:
			seen[path] = i
	print("[OpeningCutscene] === DANH SÁCH 22 SHOT (kiểm tra không trùng) ===")
	for line in names:
		print("[OpeningCutscene] %s" % line)
	print("[OpeningCutscene] Tổng shot: %d | Ảnh unique: %d | Trùng: %s" % [SHOTS.size(), seen.size(), str(SHOTS.size() != seen.size())])


func _get_shot_tex(shot: Dictionary) -> Texture2D:
	var path: String = shot.get("img", "")
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	# Không fallback sang ảnh khác để tránh trùng. Warn 1 lần khi preload đã báo.
	return null


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


func _kill_all_tweens() -> void:
	for tw in [_cam_tween, _fade_tween, _fx_tween, _ring_tween, _slash_tween, _glow_tween, _type_tween, _arrow_tween, _blackout_tween, _lightning_tween, _extra_tween]:
		_kill_tween(tw)
	_cam_tween = null
	_fade_tween = null
	_fx_tween = null
	_ring_tween = null
	_slash_tween = null
	_glow_tween = null
	_type_tween = null
	_arrow_tween = null
	_blackout_tween = null
	_lightning_tween = null
	_extra_tween = null


func _advance_input() -> void:
	if _finished or _in_blackout:
		return
	if _typing:
		_finish_typing_now()
		return
	var next_idx := _current_idx + 1
	if next_idx >= SHOTS.size():
		_finish_cutscene()
	else:
		_play_shot(next_idx)


func _play_shot(idx: int) -> void:
	if _finished or idx < 0 or idx >= SHOTS.size():
		return
	_shot_token += 1
	var token := _shot_token
	_current_idx = idx
	var shot: Dictionary = SHOTS[idx]

	_kill_all_tweens()
	_hide_arrow()
	_reset_overlay_fx()
	_shake_time = 0.0
	shot_stage.position = _stage_base_pos

	var transition: String = shot.get("transition", "crossfade")
	if transition == "blackout_10y":
		await _run_blackout_card(token)
		if _finished or token != _shot_token:
			return

	var tex := _get_shot_tex(shot)
	var cam_mode: String = shot.get("cam_mode", "zoom_in")
	var fx: String = shot.get("fx", "none")
	var p_mode: String = shot.get("particles", "none")

	_sync_pivots()
	_apply_particles(p_mode)
	_update_dialog_ui(shot)

	# Nhịp chậm, dễ đọc: 0.032s/ký tự + giữ >= 2.2s sau khi chữ chạy xong.
	var line: String = shot.get("text", "")
	var type_dur: float = 0.0
	if line != "":
		type_dur = float(line.length()) * 0.032
	var hold_after: float = 2.2
	var dur: float = maxf(4.0, type_dur + hold_after)
	# Shot cuối (không chữ) vẫn giữ nhịp chậm, đủ cho fade kết.
	if line == "":
		dur = maxf(dur, 4.2)

	# Chuẩn bị crossfade bằng 2 lớp ShotA / ShotB
	var incoming := _standby_slot
	var outgoing := _active_slot
	incoming.texture = tex
	incoming.visible = true
	incoming.modulate = Color(1, 1, 1, 0)
	incoming.scale = Vector2(1.00, 1.00)
	incoming.position = Vector2.ZERO
	incoming.z_index = 1
	outgoing.z_index = 0
	shot_stage.move_child(incoming, shot_stage.get_child_count() - 2) # trước FxParticles

	# Ken Burns: chỉ zoom nhẹ cảnh điểm nhấn, còn lại đứng yên
	_start_ken_burns(incoming, shot, dur + 0.55)

	# Chuyển cảnh (crossfade chậm 0.55s)
	match transition:
		"fade_in":
			outgoing.visible = false
			incoming.modulate = Color(1, 1, 1, 0)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"blackout_10y":
			outgoing.visible = false
			incoming.modulate = Color(1, 1, 1, 0)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"flash_red":
			_trigger_flash(Color(0.95, 0.12, 0.10, 0.85), 0.36)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"flash_white_red":
			_trigger_flash_burst([
				Color(1.0, 0.96, 0.92, 0.95),
				Color(0.95, 0.14, 0.10, 0.90),
			], 0.02, 0.18)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"flash_lightning":
			_trigger_flash(Color(0.95, 0.96, 1.0, 0.90), 0.18)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"flash_orange":
			_trigger_flash(Color(1.0, 0.55, 0.18, 0.55), 0.30)
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"slash_blue":
			# slash wipe được trigger trong fx để đồng bộ; vẫn crossfade chậm
			_fade_tween = create_tween()
			_fade_tween.tween_interval(0.06)
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_:
			_fade_tween = create_tween()
			_fade_tween.tween_property(incoming, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _fade_tween != null:
		var out_ref := outgoing
		var in_ref := incoming
		_fade_tween.finished.connect(func() -> void:
			if token == _shot_token and is_instance_valid(out_ref) and out_ref != in_ref:
				out_ref.visible = false
				out_ref.modulate.a = 0.0
		)

	_active_slot = incoming
	_standby_slot = outgoing

	# Hiệu ứng theo từng cú máy
	_apply_shot_fx(fx, token, dur)

	# Typewriter (0.032s/ký tự)
	if line != "":
		_start_typewriter(line, type_dur, token)
	else:
		_typing = false
		text_label.text = ""
		text_label.visible_characters = 0

	# Auto advance (đã gồm >=2.2s giữ sau khi chữ xong)
	await get_tree().create_timer(dur).timeout
	if _finished or token != _shot_token:
		return

	if fx == "cine22_fade_end":
		# end fade tween sẽ tự gọi _finish_cutscene() khi fade xong
		return
	elif idx + 1 < SHOTS.size():
		_play_shot(idx + 1)
	else:
		_finish_cutscene()


func _run_blackout_card(token: int) -> void:
	_in_blackout = true
	# Ẩn nội dung thoại trong lúc blackout card (không tween HudLayer alpha)
	dialog_box.visible = false
	_hide_arrow()
	blackout_rect.visible = true
	blackout_rect.modulate.a = 0.0
	blackout_label.modulate.a = 1.0
	blackout_divider.modulate.a = 1.0

	_kill_tween(_blackout_tween)
	_blackout_tween = create_tween()
	_blackout_tween.tween_property(blackout_rect, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_blackout_tween.tween_interval(1.20)
	_blackout_tween.tween_property(blackout_rect, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	while _blackout_tween != null and _blackout_tween.is_valid() and _blackout_tween.is_running():
		if _finished or token != _shot_token:
			break
		await get_tree().process_frame

	if token == _shot_token and not _finished:
		blackout_rect.visible = false
		blackout_rect.modulate.a = 0.0
		_in_blackout = false
	else:
		# bị skip/huỷ: dọn trạng thái
		blackout_rect.visible = false
		blackout_rect.modulate.a = 0.0
		_in_blackout = false


func _update_dialog_ui(shot: Dictionary) -> void:
	var speaker: String = shot.get("speaker", "")
	var text: String = shot.get("text", "")
	var p_key = shot.get("portrait", null)

	if text == "":
		dialog_box.visible = false
		text_label.text = ""
		text_label.visible_characters = 0
		name_ribbon.visible = false
		portrait_slot.visible = false
		return

	# KHÔNG fade HudLayer/dialog_box alpha theo shot; chỉ cập nhật nội dung.
	dialog_box.visible = true
	dialog_box.modulate.a = 0.96

	if speaker != "":
		name_ribbon.visible = true
		speaker_label.text = speaker
	else:
		name_ribbon.visible = false
		speaker_label.text = ""

	var p_tex: Texture2D = null
	if p_key is String and PORTRAITS.has(p_key):
		p_tex = PORTRAITS[p_key]

	if p_tex != null:
		portrait_slot.visible = true
		portrait_tex.texture = p_tex
		text_label.offset_left = 56.0
		name_ribbon.offset_left = 52.0
		name_ribbon.offset_right = 172.0
	else:
		portrait_slot.visible = false
		portrait_tex.texture = null
		text_label.offset_left = 18.0
		name_ribbon.offset_left = 14.0
		name_ribbon.offset_right = 134.0

	# Fade nhẹ nội dung chữ/chân dung khi đổi câu (không chạm HudLayer)
	text_label.modulate.a = 0.88
	portrait_tex.modulate.a = 0.88
	var content_tw := create_tween().set_parallel(true)
	content_tw.tween_property(text_label, "modulate:a", 1.0, 0.18)
	content_tw.tween_property(portrait_tex, "modulate:a", 1.0, 0.18)

	text_label.text = text
	text_label.visible_characters = 0
	_current_text_len = text.length()


func _start_typewriter(text: String, type_dur: float, token: int) -> void:
	_typing = true
	text_label.text = text
	text_label.visible_characters = 0
	_current_text_len = text.length()
	var dur := maxf(0.2, type_dur)
	_kill_tween(_type_tween)
	_type_tween = create_tween()
	_type_tween.tween_property(text_label, "visible_characters", _current_text_len, dur)
	_type_tween.finished.connect(func() -> void:
		if token == _shot_token and not _finished:
			_typing = false
			text_label.visible_characters = -1
			_show_arrow_bounce()
	)


func _finish_typing_now() -> void:
	_kill_tween(_type_tween)
	_type_tween = null
	_typing = false
	text_label.visible_characters = -1
	_show_arrow_bounce()


func _show_arrow_bounce() -> void:
	if not dialog_box.visible:
		return
	next_arrow.visible = true
	next_arrow.position.y = _arrow_base_y
	_kill_tween(_arrow_tween)
	_arrow_tween = create_tween().set_loops()
	_arrow_tween.tween_property(next_arrow, "position:y", _arrow_base_y - 2.5, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arrow_tween.tween_property(next_arrow, "position:y", _arrow_base_y, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _hide_arrow() -> void:
	_kill_tween(_arrow_tween)
	_arrow_tween = null
	next_arrow.visible = false
	next_arrow.position.y = _arrow_base_y


func _start_ken_burns(node: TextureRect, shot: Dictionary, dur: float) -> void:
	var s := shot_stage.size
	if s.x <= 1.0 or s.y <= 1.0:
		s = get_viewport_rect().size
	if s.x <= 1.0 or s.y <= 1.0:
		s = Vector2(480.0, 270.0)
	node.pivot_offset = s * 0.5
	node.position = Vector2.ZERO
	node.scale = Vector2.ONE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kill_tween(_cam_tween)
	_cam_tween = null

	var img_name := String(shot.get("img", "")).get_file().get_basename()
	var zoom_in := {
		"cine_03_ring_closeup": true,
		"cine_05_kuisar_eye_closeup": true,
		"cine_07_kuisar_strike": true,
		"cine_09_hero_shocked": true,
		"cine_13_blade_aged_hand": true,
		"cine_17_hidden_blade_reveal": true,
		"cine_21_oldman_draws_blade": true,
		"cine_22_step_into_darkness": true,
	}
	var zoom_out := {
		"cine_04_ring_explosion": true,
	}

	if zoom_out.has(img_name):
		node.scale = Vector2(1.035, 1.035)
		_cam_tween = create_tween()
		_cam_tween.tween_property(node, "scale", Vector2(1.0, 1.0), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	elif zoom_in.has(img_name):
		node.scale = Vector2(1.0, 1.0)
		_cam_tween = create_tween()
		_cam_tween.tween_property(node, "scale", Vector2(1.035, 1.035), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		# STATIC: đứng yên hoàn toàn (13 cảnh kể chuyện/toàn cảnh)
		node.scale = Vector2.ONE
		node.position = Vector2.ZERO


func _reset_overlay_fx() -> void:
	flash_rect.color = Color(1, 1, 1, 0)
	cyan_glow.visible = true
	cyan_glow.color = Color(0.22, 0.86, 1.0, 0.0)
	ring_red_tex.visible = false
	ring_red_tex.modulate = Color(1, 1, 1, 0)
	ring_red_tex.scale = Vector2(0.5, 0.5)
	ring_red_tex.rotation = 0.0
	slash_blue_tex.visible = false
	slash_blue_tex.modulate = Color(1, 1, 1, 0)
	slash_blue_tex.position = Vector2(-240, -134)
	slash_blue_tex.rotation = 0.0
	lightning_tex.visible = false
	lightning_tex.modulate = Color(1, 0.3, 0.4, 0.0)
	lightning_tex.scale = Vector2(1.0, 1.0)


func _ensure_additive_material(node: CanvasItem) -> void:
	if node.material is CanvasItemMaterial:
		var m := node.material as CanvasItemMaterial
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		return
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	node.material = mat


func _trigger_flash(col: Color, dur: float) -> void:
	flash_rect.color = col
	_kill_tween(_fx_tween)
	_fx_tween = create_tween()
	_fx_tween.tween_property(flash_rect, "color:a", 0.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _trigger_flash_chain(col: Color, dur: float, delay: float) -> void:
	# chuỗi flash nối tiếp (dùng tween riêng để không chồng phá flash chính ngoài ý muốn)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		flash_rect.color = col
	)
	tw.tween_property(flash_rect, "color:a", 0.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_extra_tween = tw


func _trigger_flash_burst(colors: Array[Color], hold: float, fade: float) -> void:
	_kill_tween(_fx_tween)
	_fx_tween = create_tween()
	for i in range(colors.size()):
		var c: Color = colors[i]
		_fx_tween.tween_callback(func() -> void:
			flash_rect.color = c
		)
		_fx_tween.tween_property(flash_rect, "color:a", 0.0, fade).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i < colors.size() - 1:
			_fx_tween.tween_interval(hold)


func _trigger_ring_red(token: int, from_scale: float = 0.45, to_scale: float = 2.35, dur: float = 0.52, col: Color = Color(1, 1, 1, 0.92)) -> void:
	_sync_pivots()
	ring_red_tex.visible = true
	ring_red_tex.modulate = col
	ring_red_tex.scale = Vector2(from_scale, from_scale)
	ring_red_tex.rotation = 0.0
	_kill_tween(_ring_tween)
	_ring_tween = create_tween().set_parallel(true)
	_ring_tween.tween_property(ring_red_tex, "scale", Vector2(to_scale, to_scale), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_ring_tween.tween_property(ring_red_tex, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_ring_tween.finished.connect(func() -> void:
		if token == _shot_token and not _finished:
			ring_red_tex.visible = false
	)


func _trigger_slash_wipe(token: int) -> void:
	var s := shot_stage.size
	if s.x <= 1.0:
		s = Vector2(480.0, 270.0)
	_sync_pivots()
	slash_blue_tex.visible = true
	slash_blue_tex.modulate = Color(1.0, 1.0, 1.0, 0.98)
	slash_blue_tex.scale = Vector2(1.45, 1.45)
	slash_blue_tex.rotation_degrees = -8.0
	slash_blue_tex.position = Vector2(-s.x * 0.65, (s.y - slash_blue_tex.size.y) * 0.5 - 10.0)
	cyan_glow.color = Color(0.28, 0.90, 1.0, 0.45)
	_kill_tween(_slash_tween)
	_slash_tween = create_tween().set_parallel(true)
	_slash_tween.tween_property(slash_blue_tex, "position:x", s.x * 0.95, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_slash_tween.tween_property(slash_blue_tex, "modulate:a", 0.0, 0.40).set_delay(0.08)
	_slash_tween.tween_property(cyan_glow, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slash_tween.finished.connect(func() -> void:
		if token == _shot_token and not _finished:
			slash_blue_tex.visible = false
	)


func _trigger_cyan_glow(strength: float = 0.24, pulse: bool = true) -> void:
	_ensure_additive_material(cyan_glow)
	cyan_glow.color = Color(0.22, 0.86, 1.0, strength)
	_kill_tween(_glow_tween)
	_glow_tween = create_tween()
	if pulse:
		_glow_tween.tween_property(cyan_glow, "color:a", strength * 0.35, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_glow_tween.tween_property(cyan_glow, "color:a", strength, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_glow_tween.tween_property(cyan_glow, "color:a", 0.0, 0.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_glow_tween.tween_property(cyan_glow, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _trigger_lightning_vfx(token: int, flashes: int = 2) -> void:
	_ensure_additive_material(lightning_tex)
	lightning_tex.visible = true
	lightning_tex.modulate = Color(1.0, 0.35, 0.45, 0.0)
	lightning_tex.scale = Vector2(1.02, 1.02)
	lightning_tex.position = Vector2.ZERO
	_kill_tween(_lightning_tween)
	_lightning_tween = create_tween()
	for i in range(flashes):
		_lightning_tween.tween_callback(func() -> void:
			if token != _shot_token or _finished:
				return
			lightning_tex.visible = true
			lightning_tex.modulate = Color(1.0, 0.35, 0.55, 0.85)
		)
		_lightning_tween.tween_property(lightning_tex, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_lightning_tween.tween_interval(0.08)
	_lightning_tween.tween_callback(func() -> void:
		if token == _shot_token:
			lightning_tex.visible = false
			lightning_tex.modulate.a = 0.0
	)


func _trigger_shake(amp: float, dur: float) -> void:
	if not GameState.camera_shake_enabled:
		return
	_shake_amp = amp
	_shake_time = dur
	_shake_total = dur


func _apply_shot_fx(fx: String, token: int, dur: float) -> void:
	match fx:
		"cine01_warm":
			# Fade mở màn ấm + hạt nắng vàng nhẹ (particles đã set)
			_trigger_flash(Color(1.0, 0.90, 0.62, 0.20), 0.55)
		"cine02_gold_glint":
			# Flash ánh kim nhẹ lúc liếc sang Kuisar
			_trigger_flash(Color(1.0, 0.92, 0.62, 0.22), 0.28)
		"cine03_ring_sparks":
			# Nháy tia lửa đỏ quanh nhẫn + rung nhẹ liên tục
			_trigger_flash(Color(1.0, 0.28, 0.12, 0.16), 0.18)
			_trigger_ring_red(token, 0.72, 1.35, 0.42, Color(1.0, 0.42, 0.25, 0.55))
			_trigger_shake_loop(token, 1.2, maxf(0.8, dur - 0.1))
		"cine04_explosion":
			# Lóe trắng->đỏ rực, bung vòng khói lửa đỏ scale 0.4->2.4, rung mạnh + tia lửa văng
			_trigger_ring_red(token, 0.40, 2.40, 0.55, Color(1.0, 0.95, 0.90, 0.95))
			_trigger_shake(6.5, 0.50)
			_spawn_burst_particles()
		"cine05_red_eye":
			# Flash đỏ tối nhanh + hạt tro tím
			_trigger_flash(Color(0.55, 0.02, 0.10, 0.45), 0.22)
			_trigger_shake(1.8, 0.20)
		"cine06_lightning":
			# 2 lần chớp sét trắng-đỏ giật theo nhịp + tia sét + rung mạnh + tàn lửa
			_trigger_lightning_burst(token, 2)
			_trigger_lightning_vfx(token, 2)
			_trigger_shake(5.0, 0.42)
		"cine07_lightning_strike":
			# 2 lần chớp sét trắng-đỏ + tia sét + rung mạnh + tàn lửa
			_trigger_lightning_burst(token, 2)
			_trigger_lightning_vfx(token, 2)
			_trigger_shake(6.0, 0.48)
		"cine08_soul_drain":
			# Glow xanh-vàng nhấp nháy BLEND_MODE_ADD + hạt linh hồn bay xoáy lên
			_trigger_soul_glow(token)
		"cine09_panic":
			# Tàn lửa cam dày hơn + rung camera chạy + flash cam
			_trigger_shake(4.2, 0.38)
			_spawn_burst_particles()
		"cine10_escape":
			# Rung camera chạy + flash cam (particles embers_heavy đã set)
			_trigger_shake(4.0, 0.42)
		"cine17_cyan_reveal":
			# Chớp sáng xanh ngọc (cyan bloom BLEND_MODE_ADD) lướt dọc khung
			_trigger_cyan_reveal(token)
		"cine20_void_mist":
			# Khói đỏ bốc lên + chớp đỏ nhẹ
			_trigger_flash(Color(0.75, 0.08, 0.12, 0.28), 0.26)
			_trigger_shake(2.8, 0.30)
			_spawn_red_mist_puff()
		"cine21_slash":
			# Slash Wipe xanh lam cực gắt + flash trắng 0.1s + rung dứt khoát
			_trigger_flash(Color(1.0, 1.0, 1.0, 0.92), 0.10)
			_trigger_slash_wipe(token)
			_trigger_shake(5.5, 0.22)
		"cine22_fade_end":
			# Sương xanh cửa hầm + fade đen thật êm
			_trigger_cyan_glow(0.18, true)
			_start_end_fade(dur)
		_:
			pass


func _trigger_lightning_burst(token: int, count: int) -> void:
	_kill_tween(_fx_tween)
	_fx_tween = create_tween()
	for i in range(count):
		var is_red := (i % 2 == 1)
		var c := Color(0.96, 0.95, 1.0, 0.92) if not is_red else Color(1.0, 0.22, 0.20, 0.82)
		_fx_tween.tween_callback(func() -> void:
			if token != _shot_token or _finished:
				return
			flash_rect.color = c
		)
		_fx_tween.tween_property(flash_rect, "color:a", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if i < count - 1:
			_fx_tween.tween_interval(0.10)


func _trigger_shake_loop(token: int, amp: float, dur: float) -> void:
	# Rung nhẹ liên tục (như nhẫn rỉ sét/lửa) - dùng timer nội bộ qua tween callback
	_shake_amp = amp
	_shake_total = maxf(0.05, dur)
	_shake_time = dur


func _spawn_burst_particles() -> void:
	# Bùng tia lửa nhanh bằng cách tăng tốc độ/amount tạm thời
	fx_particles.emitting = true
	fx_particles.amount = 34
	fx_particles.color = Color(1.0, 0.52, 0.16, 0.92)
	fx_particles.direction = Vector2(0.0, -1.0)
	fx_particles.spread = 80.0
	fx_particles.gravity = Vector2(0, 18)
	fx_particles.initial_velocity_min = 28.0
	fx_particles.initial_velocity_max = 72.0
	fx_particles.scale_amount_min = 1.2
	fx_particles.scale_amount_max = 2.8


func _spawn_red_mist_puff() -> void:
	fx_particles.emitting = true
	fx_particles.amount = 26
	fx_particles.color = Color(0.85, 0.16, 0.18, 0.46)
	fx_particles.direction = Vector2(0.0, -1.0)
	fx_particles.spread = 55.0
	fx_particles.gravity = Vector2(0, -10)
	fx_particles.initial_velocity_min = 10.0
	fx_particles.initial_velocity_max = 26.0
	fx_particles.scale_amount_min = 1.8
	fx_particles.scale_amount_max = 3.4




func _trigger_soul_glow(token: int) -> void:
	_ensure_additive_material(cyan_glow)
	_kill_tween(_glow_tween)
	_glow_tween = create_tween()
	# Nhấp nháy xanh-vàng (cyan <-> gold)
	_glow_tween.tween_callback(func() -> void:
		if token != _shot_token or _finished:
			return
		cyan_glow.color = Color(0.22, 0.90, 1.0, 0.30)
	)
	_glow_tween.tween_property(cyan_glow, "color:a", 0.08, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_callback(func() -> void:
		if token != _shot_token or _finished:
			return
		cyan_glow.color = Color(1.0, 0.86, 0.30, 0.24)
	)
	_glow_tween.tween_property(cyan_glow, "color:a", 0.06, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_callback(func() -> void:
		if token != _shot_token or _finished:
			return
		cyan_glow.color = Color(0.22, 0.90, 1.0, 0.28)
	)
	_glow_tween.tween_property(cyan_glow, "color:a", 0.0, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _trigger_cyan_reveal(token: int) -> void:
	# Chớp sáng xanh ngọc (cyan bloom ADD) lướt dọc khung
	_ensure_additive_material(cyan_glow)
	_kill_tween(_glow_tween)
	cyan_glow.color = Color(0.20, 0.95, 1.0, 0.0)
	cyan_glow.position = Vector2(-40.0, 0.0)
	_glow_tween = create_tween().set_parallel(true)
	_glow_tween.tween_property(cyan_glow, "color:a", 0.55, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_property(cyan_glow, "position:x", 40.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.chain().tween_property(cyan_glow, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_callback(func() -> void:
		if token == _shot_token:
			cyan_glow.position = Vector2.ZERO
	)


func _start_end_fade(dur: float) -> void:
	# Fade đen thật êm rồi change_scene (tween riêng, không bị kill bởi flow thường)
	_kill_tween(_fx_tween)
	flash_rect.color = Color(0.015, 0.01, 0.02, 0.0)
	_fx_tween = create_tween()
	_fx_tween.tween_interval(maxf(0.35, dur - 1.05))
	_fx_tween.tween_property(flash_rect, "color:a", 1.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fx_tween.finished.connect(func() -> void:
		if not _finished:
			_finish_cutscene()
	)


func _apply_particles(mode: String) -> void:
	match mode:
		"gold_sun":
			fx_particles.emitting = true
			fx_particles.amount = 16
			fx_particles.color = Color(1.0, 0.90, 0.45, 0.55)
			fx_particles.direction = Vector2(-0.6, 0.8)
			fx_particles.spread = 35.0
			fx_particles.gravity = Vector2(0, 5)
			fx_particles.initial_velocity_min = 6.0
			fx_particles.initial_velocity_max = 16.0
			fx_particles.scale_amount_min = 1.4
			fx_particles.scale_amount_max = 2.6
		"red_sparks":
			fx_particles.emitting = true
			fx_particles.amount = 18
			fx_particles.color = Color(1.0, 0.32, 0.12, 0.78)
			fx_particles.direction = Vector2(0.2, -1.0)
			fx_particles.spread = 55.0
			fx_particles.gravity = Vector2(0, -8)
			fx_particles.initial_velocity_min = 10.0
			fx_particles.initial_velocity_max = 28.0
			fx_particles.scale_amount_min = 1.0
			fx_particles.scale_amount_max = 2.2
		"fire_burst":
			fx_particles.emitting = true
			fx_particles.amount = 28
			fx_particles.color = Color(1.0, 0.42, 0.12, 0.88)
			fx_particles.direction = Vector2(0.0, -1.0)
			fx_particles.spread = 75.0
			fx_particles.gravity = Vector2(0, 16)
			fx_particles.initial_velocity_min = 20.0
			fx_particles.initial_velocity_max = 54.0
			fx_particles.scale_amount_min = 1.2
			fx_particles.scale_amount_max = 2.8
		"purple_ash":
			fx_particles.emitting = true
			fx_particles.amount = 20
			fx_particles.color = Color(0.62, 0.28, 0.58, 0.55)
			fx_particles.direction = Vector2(0.1, -1.0)
			fx_particles.spread = 45.0
			fx_particles.gravity = Vector2(0, -10)
			fx_particles.initial_velocity_min = 8.0
			fx_particles.initial_velocity_max = 22.0
			fx_particles.scale_amount_min = 1.2
			fx_particles.scale_amount_max = 2.4
		"embers_up":
			fx_particles.emitting = true
			fx_particles.amount = 22
			fx_particles.color = Color(1.0, 0.38, 0.14, 0.76)
			fx_particles.direction = Vector2(0.1, -1.0)
			fx_particles.spread = 40.0
			fx_particles.gravity = Vector2(0, -18)
			fx_particles.initial_velocity_min = 14.0
			fx_particles.initial_velocity_max = 34.0
			fx_particles.scale_amount_min = 1.1
			fx_particles.scale_amount_max = 2.4
		"embers_heavy":
			fx_particles.emitting = true
			fx_particles.amount = 34
			fx_particles.color = Color(1.0, 0.45, 0.12, 0.86)
			fx_particles.direction = Vector2(-0.2, -1.0)
			fx_particles.spread = 55.0
			fx_particles.gravity = Vector2(0, -12)
			fx_particles.initial_velocity_min = 20.0
			fx_particles.initial_velocity_max = 46.0
			fx_particles.scale_amount_min = 1.2
			fx_particles.scale_amount_max = 2.8
		"soul_spiral":
			fx_particles.emitting = true
			fx_particles.amount = 24
			fx_particles.color = Color(0.45, 0.95, 0.90, 0.72)
			fx_particles.direction = Vector2(0.0, -1.0)
			fx_particles.spread = 180.0
			fx_particles.gravity = Vector2(0, -14)
			fx_particles.initial_velocity_min = 10.0
			fx_particles.initial_velocity_max = 26.0
			fx_particles.scale_amount_min = 1.2
			fx_particles.scale_amount_max = 2.6
		"dust":
			fx_particles.emitting = true
			fx_particles.amount = 20
			fx_particles.color = Color(0.76, 0.72, 0.64, 0.42)
			fx_particles.direction = Vector2(-1.0, 0.12)
			fx_particles.spread = 30.0
			fx_particles.gravity = Vector2(0, 2)
			fx_particles.initial_velocity_min = 18.0
			fx_particles.initial_velocity_max = 42.0
			fx_particles.scale_amount_min = 1.0
			fx_particles.scale_amount_max = 2.2
		"mist":
			fx_particles.emitting = true
			fx_particles.amount = 16
			fx_particles.color = Color(0.32, 0.84, 0.95, 0.42)
			fx_particles.direction = Vector2(0.1, -0.8)
			fx_particles.spread = 40.0
			fx_particles.gravity = Vector2(0, -6)
			fx_particles.initial_velocity_min = 6.0
			fx_particles.initial_velocity_max = 14.0
			fx_particles.scale_amount_min = 1.6
			fx_particles.scale_amount_max = 3.0
		"red_mist":
			fx_particles.emitting = true
			fx_particles.amount = 24
			fx_particles.color = Color(0.85, 0.14, 0.18, 0.50)
			fx_particles.direction = Vector2(0.0, -1.0)
			fx_particles.spread = 55.0
			fx_particles.gravity = Vector2(0, -10)
			fx_particles.initial_velocity_min = 10.0
			fx_particles.initial_velocity_max = 24.0
			fx_particles.scale_amount_min = 1.8
			fx_particles.scale_amount_max = 3.4
		_:
			fx_particles.emitting = false


func _on_skip_pressed() -> void:
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "ui_click")
	_finish_cutscene()


func _finish_cutscene() -> void:
	if _finished:
		return
	_finished = true
	_shot_token += 1
	_in_blackout = false
	_kill_all_tweens()
	_shake_time = 0.0
	shot_stage.position = _stage_base_pos
	blackout_rect.visible = false
	blackout_rect.modulate.a = 0.0
	flash_rect.color = Color(0.015, 0.01, 0.02, 1.0)
	# Không tween HudLayer alpha; giữ HUD ổn định cho đến khi đổi scene.
	GameState.cutscene_active = false
	GameState.intro_seen = true
	GameState.save_game()

	SceneTransition.change_scene(GameState.GAMEPLAY_SCENE, "Chương I — Hầm Ngục Hormaruin")
