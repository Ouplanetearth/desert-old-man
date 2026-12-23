extends Control

const VIDEO_PATH: String = "res://assets/video/trex_studio_intro.ogv"
const NEXT_SCENE: String = "res://scenes/ui/LoadingScreen.tscn"

@onready var video_player: VideoStreamPlayer = $VideoPlayer
@onready var fade_rect: ColorRect = $FadeRect

var _elapsed: float = 0.0
var _leaving: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("load_settings"):
		gs.call("load_settings")
	var sound_on: bool = true if gs == null else bool(gs.get("sound_enabled"))
	video_player.volume_db = 0.0 if sound_on else -80.0
	video_player.expand = true
	video_player.finished.connect(_on_video_finished)

	if not ResourceLoader.exists(VIDEO_PATH):
		call_deferred("_go_next")
		return

	var stream := load(VIDEO_PATH) as VideoStream
	if stream == null:
		call_deferred("_go_next")
		return

	video_player.stream = stream
	video_player.play()


func _process(delta: float) -> void:
	_elapsed += delta
	if _leaving:
		return
	# Giữ tỷ lệ khung hình gọn nếu stream chưa tự căn
	if _elapsed > 0.25 and video_player.stream != null and not video_player.is_playing():
		_go_next()


func _input(event: InputEvent) -> void:
	if _leaving or _elapsed < 0.6:
		return
	var skip: bool = false
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		skip = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		skip = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		skip = true
	if skip:
		_go_next()


func _on_video_finished() -> void:
	_go_next()


func _go_next() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(fade_rect, "color:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(video_player):
		video_player.stop()
	if is_inside_tree():
		get_tree().change_scene_to_file(NEXT_SCENE)
