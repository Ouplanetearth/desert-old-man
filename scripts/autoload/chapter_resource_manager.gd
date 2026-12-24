# chapter_resource_manager.gd — Lazy load/unload resources theo chapter scope.
# Single Writer: chỉ GameState gọi methods này khi chuyển cảnh/fade.
# Cấm load() heavy giữa combat; nạp trước ở bước đổi scene/fade đen.

extends Node

# Singleton instance
static var _instance: ChapterResourceManager = null

# Cache chapter-specific textures (đã load, chưa unload)
# key: "chapter_3" => dict of {texture_path: Resource}
var _chapter_textures: Dictionary = {}

# Cache chapter-specific scene instances (instanced, chưa freed)
var _chapter_scenes: Dictionary = {}

# Texture paths đã nạp cho từng chapter (để biết unload gì)
var _loaded_texture_paths: Dictionary = {}

# Audio global (không chapter-scoped): bgm_stage_combat.ogg
var _bgm_stage_ogg: AudioStream = null

# --- Init / Singleton ---
func _ready() -> void:
	if _instance == null:
		_instance = self
	else:
		queue_free()

# --- Texture Management ---

# Nạp texture cho chapter hiện tại. Ghi đè key cũ nếu có.
func load_chapter_textures(chapter_id: String, paths: Array[String]) -> void:
	# Release textures chapter trước (nếu có)
	if _chapter_textures.has(chapter_id):
		var old_paths: Array[String] = _chapter_textures[chapter_id]
		for p in old_paths:
			# Resource unloading trong G4 được tự động refcount; chỉ xóa khóa cache.
			if _loaded_texture_paths.has(p):
				_loaded_texture_paths.erase(p)
	_chapter_textures.erase(chapter_id)
	_loaded_texture_paths.clear()

	# Load textures mới
	_chapter_textures[chapter_id] = []
	for path in paths:
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_loaded_texture_paths[path] = tex
			_chapter_textures[chapter_id].append(tex)

func get_chapter_textures(chapter_id: String) -> Dictionary:
	return _chapter_textures.get(chapter_id, {})

# --- Scene Management ---

func load_chapter_scene(chapter_id: String, scene_path: String) -> Node:
	# Free scene chapter trước nếu tồn tại
	if _chapter_scenes.has(chapter_id):
		var old_scene: Node = _chapter_scenes[chapter_id]
		old_scene.queue_free()
		_chapter_scenes.erase(chapter_id)

	var ps: PackedScene = load(scene_path) as PackedScene
	var scene: Node = ps.instantiate() if ps != null else null
	if scene != null:
		_chapter_scenes[chapter_id] = scene
	return scene

func get_chapter_scene(chapter_id: String) -> Node:
	return _chapter_scenes.get(chapter_id, null)

# --- Audio (global, không chapter) ---

func load_stage_bgm(stream: AudioStream) -> void:
	_bgm_stage_ogg = stream

func get_stage_bgm() -> AudioStream:
	return _bgm_stage_ogg

# --- Cleanup ---

func unload_current_chapter(chapter_id: String) -> void:
	if _chapter_textures.has(chapter_id):
		for tex in _chapter_textures[chapter_id]:
			tex.free()
	_chapter_textures.erase(chapter_id)
	_loaded_texture_paths.clear()

	if _chapter_scenes.has(chapter_id):
		_chapter_scenes[chapter_id].queue_free()
		_chapter_scenes.erase(chapter_id)

	# Giữ BGM global (không free)
	print("Chapter resources unloaded: $chapter_id")
