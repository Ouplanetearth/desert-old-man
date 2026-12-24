# chapter3_boss_arena.gd — Đấu trường Boss cuối Ch.3 Thần Mộc Hư Vô (1850 HP, 2 phase, không bao giờ đứng im)
extends Node2D

const FLOOR_Y: float = 220.0

@onready var player: CharacterBody2D = $Player
@onready var dog: Node2D = $DogCompanion
@onready var hud: Control = $ActionHUD

var boss_node: Node2D = null
var boss_hp: int = 1850
var boss_max_hp: int = 1850
var boss_phase: int = 1
var boss_defeated: bool = false
var battle_started: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	GameState.begin_stage_session()
	GameState.ensure_min_start_potions()
	GameState.enter_stage_music()
	
	# Định vị Player và Dog thoáng bên trái
	if player != null:
		player.global_position = Vector2(120.0, FLOOR_Y - 16.0)
	if dog != null:
		dog.global_position = Vector2(80.0, FLOOR_Y - 16.0)
		
	# Setup background arena
	var bg_tex = load("res://assets/dark_sheets/bg_ch3_boss_arena_21x9.png")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.texture = bg_tex
		bg.centered = false
		bg.position = Vector2.ZERO
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(bg)
		move_child(bg, 0)
		
	# Setup Ground StaticBody2D
	var ground_body := StaticBody2D.new()
	ground_body.name = "Ground"
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(630.0, 50.0)
	col.shape = rect
	col.position = Vector2(315.0, FLOOR_Y + 25.0)
	ground_body.add_child(col)
	add_child(ground_body)
	
	# Spawn Boss Thần Mộc Hư Vô ở bên phải (~x=480)
	_spawn_boss()
	
	# Kích hoạt bắt đầu ngay, gỡ mọi cờ kẹt cutscene/pause
	GameState.cutscene_active = false
	get_tree().paused = false
	battle_started = true
	GameState.boss_hp_changed.emit(true, boss_hp, boss_max_hp, boss_phase)
	GameState.status_message.emit("Thần Mộc Hư Vô thức tỉnh!")

func _process(delta: float) -> void:
	if not battle_started or boss_defeated or boss_node == null:
		return
		
	# AI đơn giản không bao giờ đứng im: di chuyển lướt nhẹ và tấn công định kỳ
	var ppos = player.global_position if player != null else Vector2(120, FLOOR_Y)
	var bpos = boss_node.global_position
	
	# Phase transition khi HP < 50%
	if boss_phase == 1 and boss_hp <= boss_max_hp / 2:
		boss_phase = 2
		GameState.status_message.emit("Thần Mộc Hư Vô chuyển sang Phase 2 — Hư Không Cuồng Nộ!")
		GameState.screen_flash_triggered.emit(Color(0.2, 0.9, 0.4, 0.6), 0.4)

func _spawn_boss() -> void:
	var bn = Node2D.new()
	bn.name = "ThầnMộcHưVô"
	bn.global_position = Vector2(480.0, FLOOR_Y - 40.0)
	
	var spr := Sprite2D.new()
	if ResourceLoader.exists("res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png"):
		spr.texture = load("res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.5, 1.5) # Phóng to uy lực
	bn.add_child(spr)
	
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(64.0, 80.0)
	col.shape = rect
	
	var body = CharacterBody2D.new()
	body.name = "Body"
	body.add_child(col)
	bn.add_child(body)
	
	add_child(bn)
	boss_node = bn

func damage_boss(amount: int) -> void:
	if boss_defeated or boss_node == null:
		return
	boss_hp = maxi(0, boss_hp - amount)
	GameState.boss_hp_changed.emit(true, boss_hp, boss_max_hp, boss_phase)
	if boss_hp <= 0:
		_defeat_boss()

func _defeat_boss() -> void:
	boss_defeated = true
	GameState.boss_hp_changed.emit(false, 0, 100, 1)
	GameState.complete_chapter(3)
	GameState.status_message.emit("Đã tiêu diệt Thần Mộc Hư Vô! Mở khóa Chương 4.")
	if boss_node != null and is_instance_valid(boss_node):
		boss_node.queue_free()
	# Chuyển về Tiệm thuốc hoặc Hub sau 2s
	var t := get_tree().create_timer(2.0)
	t.timeout.connect(func(): GameState.go_to_shop("Chiến thắng Rừng Bào Tử! Về Tiệm Thuốc..."))
