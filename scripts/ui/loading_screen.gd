extends Control

const MAIN_MENU_PATH: String = "res://scenes/ui/MainMenu.tscn"
const OST_PATH: String = "res://assets/audio/ost_main_theme.ogg"
const MIN_DISPLAY_SEC: float = 2.2

@onready var loading_label: Label = $BottomRightBox/LoadingLabel
@onready var spinner: TextureRect = $BottomRightBox/Spinner
@onready var fade_rect: ColorRect = $FadeRect

var _elapsed: float = 0.0
var _dot_timer: float = 0.0
var _dot_count: int = 1
var _spin_timer: float = 0.0
var _spin_step: int = 0
var _leaving: bool = false
var _load_started: bool = false
var _loaded_scene: PackedScene = null


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)

	spinner.texture = _build_pixel_spinner_texture()
	spinner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spinner.pivot_offset = Vector2(6.0, 6.0)
	spinner.rotation = 0.0
	loading_label.text = "LOADING."

	# Bắt đầu phát nhạc nền OST với fade-in mượt -28 dB -> 0 dB trong 2.2s
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null and mm.has_method("play_ost"):
		mm.call("play_ost", OST_PATH, 2.2, 0.0, -28.0)

	if ResourceLoader.exists(MAIN_MENU_PATH):
		var err := ResourceLoader.load_threaded_request(MAIN_MENU_PATH)
		_load_started = (err == OK)


func _build_pixel_spinner_texture() -> ImageTexture:
	# Vòng quay nhỏ 12x12 pixel sắc nét gồm 8 chấm/khối xếp vòng tròn mờ dần đuôi
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var coords: Array[Vector2i] = [
		Vector2i(5, 1),  # 0 deg (đầu sáng nhất)
		Vector2i(8, 2),  # 45 deg
		Vector2i(9, 5),  # 90 deg
		Vector2i(8, 8),  # 135 deg
		Vector2i(5, 9),  # 180 deg
		Vector2i(2, 8),  # 225 deg
		Vector2i(1, 5),  # 270 deg
		Vector2i(2, 2),  # 315 deg
	]
	var alphas: Array[float] = [1.0, 0.84, 0.68, 0.52, 0.36, 0.24, 0.14, 0.08]
	for i in range(8):
		var p: Vector2i = coords[i]
		var col := Color(0.902, 0.918, 0.941, alphas[i])
		for dy in range(2):
			for dx in range(2):
				var px: int = clampi(p.x + dx, 0, 11)
				var py: int = clampi(p.y + dy, 0, 11)
				img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_elapsed += delta

	# Nháy nhẹ dấu chấm . -> .. -> ...
	_dot_timer += delta
	if _dot_timer >= 0.38:
		_dot_timer -= 0.38
		_dot_count = (_dot_count % 3) + 1
		loading_label.text = "LOADING" + ".".repeat(_dot_count)

	# Xoay giật nhịp 45° mỗi 0.08s cho đúng chất pixel cổ điển
	_spin_timer += delta
	if _spin_timer >= 0.08:
		_spin_timer -= 0.08
		_spin_step = (_spin_step + 1) % 8
		spinner.rotation_degrees = float(_spin_step * 45)

	if _leaving:
		return

	if _load_started and _loaded_scene == null:
		var st := ResourceLoader.load_threaded_get_status(MAIN_MENU_PATH)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded_scene = ResourceLoader.load_threaded_get(MAIN_MENU_PATH) as PackedScene
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_load_started = false

	var ready_to_open: bool = _loaded_scene != null or not _load_started
	if ready_to_open and _elapsed >= MIN_DISPLAY_SEC:
		_go_main_menu()


func _go_main_menu() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(fade_rect, "color:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree():
		return
	if _loaded_scene != null:
		get_tree().change_scene_to_packed(_loaded_scene)
	else:
		get_tree().change_scene_to_file(MAIN_MENU_PATH)
