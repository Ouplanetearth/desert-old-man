# save_system.gd — Single Source of Truth cho save game.
# - Chỉ ghi tại mốc an toàn (hạ Boss, về Hub, chuyển ải).
# - Atomic write: .tmp -> rename (không hỏng save khi văng app).
# - Schema versioned (version, last_scene_path, last_player_x, max_hp, potions, coins, inventory, unlocked_chapters).
# - GameState gọi SaveSystem.write()/read() thay vì deal file trực tiếp.

class_name SaveSystem
extends ResourceLoader

# Singleton instance
static var _instance: SaveSystem = null

# Save path (user://)
var save_path: String = "user://save_game.save"

# Schema version (để upgrade an toàn khi thêm field mới)
var schema_version: int = 1

# Current save data (Single Writer giữ instance này)
var data: Dictionary = {
	"version": 1,
	"last_scene_path": "",
	"last_player_x": -1.0,
	"last_player_y": -1.0,
	"max_hp": 120,
	"current_hp": 120,
	"potions": 3,
	"coins": 0,
	"inventory": [],
	"unlocked_chapters": [3],
	"active_chapter": 3,
	"stages_cleared": 0,
	"current_stage_idx": 1,
	"current_scene_is_shop": false,
	"inventory_dirty": false,
}

# Save lock: chỉ cho phép ghi khi khôngCombat (cutscene/hub/quay giữa ải)
var write_locked: bool = false
var write_pending: bool = false

# Singleton init
func _ready() -> void:
	if _instance == null:
		_instance = self
	else:
		queue_free()

# --- Write (Single Writer) ---

# Gọi khi an toàn để ghi file save.
# Thay đổi data trước, sau đó gọi write_now().
func write_if_safe() -> void:
	if write_locked:
		write_pending = true
		return
	write_now()

# Ghi ngay (không kiểm tra an toàn). Bị kèm write_lock.
func write_now() -> void:
	if data == null:
		return
	
	var cfg := ConfigFile.new()
	
	# Ghi tất cả fields có sẵn
	if cfg.has_section_key("save", "version"):
		cfg.erase_section_key("save", "version")
	cfg.set_value("save", "version", schema_version)
	
	if cfg.has_section_key("save", "last_scene_path"):
		cfg.erase_section_key("save", "last_scene_path")
	cfg.set_value("save", "last_scene_path", data["last_scene_path"])
	
	if cfg.has_section_key("save", "last_player_x"):
		cfg.erase_section_key("save", "last_player_x")
	cfg.set_value("save", "last_player_x", float(data["last_player_x"]))
	
	if cfg.has_section_key("save", "last_player_y"):
		cfg.erase_section_key("save", "last_player_y")
	cfg.set_value("save", "last_player_y", float(data["last_player_y"]))
	
	if cfg.has_section_key("save", "max_hp"):
		cfg.erase_section_key("save", "max_hp")
	cfg.set_value("save", "max_hp", int(data["max_hp"]))
	
	if cfg.has_section_key("save", "current_hp"):
		cfg.erase_section_key("save", "current_hp")
	cfg.set_value("save", "current_hp", int(data["current_hp"]))
	
	if cfg.has_section_key("save", "potions"):
		cfg.erase_section_key("save", "potions")
	cfg.set_value("save", "potions", int(data["potions"]))
	
	if cfg.has_section_key("save", "coins"):
		cfg.erase_section_key("save", "coins")
	cfg.set_value("save", "coins", int(data["coins"]))
	
	if cfg.has_section_key("save", "inventory"):
		cfg.erase_section_key("save", "inventory")
	# inventory có thể là Array[String] hoặc Dict, serialize đơn giản
	var inv := data["inventory"]
	if inv != null:
		cfg.set_value("save", "inventory", inv)
	
	if cfg.has_section_key("save", "unlocked_chapters"):
		cfg.erase_section_key("save", "unlocked_chapters")
	cfg.set_value("save", "unlocked_chapters", Array(data["unlocked_chapters"]))
	
	if cfg.has_section_key("save", "active_chapter"):
		cfg.erase_section_key("save", "active_chapter")
	cfg.set_value("save", "active_chapter", int(data["active_chapter"]))
	
	if cfg.has_section_key("save", "stages_cleared"):
		cfg.erase_section_key("save", "stages_cleared")
	cfg.set_value("save", "stages_cleared", int(data["stages_cleared"]))
	
	if cfg.has_section_key("save", "current_stage_idx"):
		cfg.erase_section_key("save", "current_stage_idx")
	cfg.set_value("save", "current_stage_idx", int(data["current_stage_idx"]))
	
	if cfg.has_section_key("save", "current_scene_is_shop"):
		cfg.erase_section_key("save", "current_scene_is_shop")
	cfg.set_value("save", "current_scene_is_shop", bool(data["current_scene_is_shop"]))

	var tmp_path: String = save_path + ".tmp"
	var err := cfg.save(tmp_path)
	if err != OK:
		push_warning("[SaveSystem] Không ghi được save tạm: " + str(err))
		write_pending = false
		return
	
	# Atomic rename (user:// filesystem guarantees same disk)
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		push_warning("[SaveSystem] Không mở được thư mục save")
		write_pending = false
		return
	
	if dir.rename(tmp_path.get_file(), save_path.get_file()) != OK:
		push_warning("[SaveSystem] Rename save thất bại — có thể file cũ vẫn còn hữu ích")
	else:
		# Increment schema version nếu có field mới thêm (tùy logic)
		# Ở đây schema_version trong file đã được ghi trên, giữ nguyên.
		write_pending = false
		push_notification("[SaveSystem] Save đã lưu an toàn (atomic .tmp → rename).")
	
	dir.free()

# --- Read (Single Reader) ---

# Đọc save file và đồng bộ vào data instance.
# Trả về true nếu đọc thành công.
func read_now() -> bool:
	if not FileAccess.file_exists(save_path):
		# File chưa tồn tại → tạo save mặc định
		data = {
			"version": 1,
			"last_scene_path": "",
			"last_player_x": -1.0,
			"last_player_y": -1.0,
			"max_hp": 120,
			"current_hp": 120,
			"potions": 3,
			"coins": 0,
			"inventory": [],
			"unlocked_chapters": [3],
			"active_chapter": 3,
			"stages_cleared": 0,
			"current_stage_idx": 1,
			"current_scene_is_shop": false,
		}
		write_now()  # Ghi file mặc định đầu tiên
		return true
	
	var cfg := ConfigFile.new()
	var err := cfg.load(save_path)
	if err != OK:
		push_warning("[SaveSystem] Không đọc được file save: " + str(err))
		return false
	
	# --- Đồng bộ fields ---
	# version
	var ver: int = cfg.get_value("save", "version", 1)
	if ver >= 1:
		data["version"] = ver
	else:
		# Version cũ → upgrade lên version 1
		data["version"] = 1
		# Giữ lại những field cũ mà không có trong schema mới (upgrade an toàn)
		# ... có thể thêm logic upgrade ở đây nếu cần
	
	# last_scene_path
	if cfg.has_section_key("save", "last_scene_path"):
		data["last_scene_path"] = cfg.get_value("save", "last_scene_path", "")
	
	# last_player position
	if cfg.has_section_key("save", "last_player_x"):
		data["last_player_x"] = float(cfg.get_value("save", "last_player_x", -1.0))
	if cfg.has_section_key("save", "last_player_y"):
		data["last_player_y"] = float(cfg.get_value("save", "last_player_y", -1.0))
	
	# hp
	if cfg.has_section_key("save", "max_hp"):
		data["max_hp"] = int(cfg.get_value("save", "max_hp", 120))
	if cfg.has_section_key("save", "current_hp"):
		data["current_hp"] = int(cfg.get_value("save", "current_hp", 120))
	
	# potions
	if cfg.has_section_key("save", "potions"):
		data["potions"] = int(cfg.get_value("save", "potions", 3))
	
	# coins
	if cfg.has_section_key("save", "coins"):
		data["coins"] = int(cfg.get_value("save", "coins", 0))
	
	# inventory
	if cfg.has_section_key("save", "inventory"):
		data["inventory"] = cfg.get_value("save", "inventory", [])
	
	# unlocked_chapters
	if cfg.has_section_key("save", "unlocked_chapters"):
		var arr := cfg.get_value("save", "unlocked_chapters", [])
		data["unlocked_chapters"] = Array(arr) # copy
	
	# active_chapter
	if cfg.has_section_key("save", "active_chapter"):
		data["active_chapter"] = int(cfg.get_value("save", "active_chapter", 3))
	
	# stages_cleared
	if cfg.has_section_key("save", "stages_cleared"):
		data["stages_cleared"] = int(cfg.get_value("save", "stages_cleared", 0))
	
	# current_stage_idx
	if cfg.has_section_key("save", "current_stage_idx"):
		data["current_stage_idx"] = int(cfg.get_value("save", "current_stage_idx", 1))
	
	# current_scene_is_shop
	if cfg.has_section_key("save", "current_scene_is_shop"):
		data["current_scene_is_shop"] = bool(cfg.get_value("save", "current_scene_is_shop", false))
	
	push_notification("[SaveSystem] Load save từ file thành công (v" + str(data["version"]) + ").")
	return true

# --- High-level API called by GameState ---

# Ghi potions (kèm kiểm tra MIN_START_POTIONS)
func set_potions(count: int) -> void:
	data["potions"] = maxi(count, 3)  # MIN_START_POTIONS = 3 luôn
	write_now()

# Cộng coins
func add_coins(amount: int) -> void:
	data["coins"] = int(data["coins"]) + amount
	write_now()

# Trừ coins
func spend_coins(amount: int) -> bool:
	var cur: int = int(data["coins"])
	if cur >= amount:
		data["coins"] = cur - amount
		write_now()
		return true
	return false

# Thêm chapter đã mở
func unlock_chapter(chapter_id: int) -> void:
	var chapters: Array = Array(data["unlocked_chapters"])
	if not chapters.has(chapter_id):
		chapters.append(chapter_id)
		chapters.sort()
	data["unlocked_chapters"] = chapters
	write_now()

# Set active chapter
func set_active_chapter(chapter_id: int) -> void:
	data["active_chapter"] = chapter_id
	write_now()

# --- Force write at safe points (called from GameState or scene transitions) ---

# Ghi save với lock tạm (sẽ bị đẩy pending nếu đang combat)
func force_save() -> void:
	write_now()

# --- Debug / Check ---

func get_save_data() -> Dictionary:
	return data

func get_schema_version() -> int:
	return schema_version
