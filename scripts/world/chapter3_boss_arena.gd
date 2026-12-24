# chapter3_boss_arena.gd — Đấu trường Boss Thần Mộc Hư Vô (Player x=120, Boss x=360)
extends Node2D

const FLOOR_Y: float = 206.0

@onready var player: CharacterBody2D = $Player
@onready var dog: Node2D = $DogCompanion
@onready var hud: Control = $ActionHUD

var boss_node: Node2D = null
var boss_hp: int = 1850
var boss_max_hp: int = 1850
var boss_phase: int = 1
var boss_defeated: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	GameState.cutscene_active = false
	get_tree().paused = false
	GameState.begin_stage_session()
	GameState.ensure_min_start_potions()
	GameState.enter_stage_music()

	if player != null:
		player.global_position = Vector2(120.0, FLOOR_Y - 16.0)
	if dog != null:
		dog.global_position = Vector2(80.0, FLOOR_Y - 16.0)

	var bg_tex = load("res://assets/dark_sheets/bg_ch3_boss_arena_21x9.png")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.texture = bg_tex
		bg.centered = false
		bg.position = Vector2.ZERO
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(bg)
		move_child(bg, 0)

	var ground_body := StaticBody2D.new()
	ground_body.name = "Ground"
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(630.0, 50.0)
	col.shape = rect
	col.position = Vector2(315.0, FLOOR_Y + 25.0)
	ground_body.add_child(col)
	add_child(ground_body)

	_spawn_boss()

	GameState.boss_hp_changed.emit(true, boss_hp, boss_max_hp, boss_phase)
	GameState.status_message.emit("Thần Mộc Hư Vô thức tỉnh!")

func _spawn_boss() -> void:
	var bn = Node2D.new()
	bn.name = "ThầnMộcHưVô"
	bn.global_position = Vector2(360.0, FLOOR_Y - 32.0)

	var spr := Sprite2D.new()
	if ResourceLoader.exists("res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png"):
		spr.texture = load("res://assets/dark_sheets/anim_ch3_boss_void_treant_8f.png")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.4, 1.4)
	bn.add_child(spr)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(50.0, 70.0)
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

	if boss_phase == 1 and boss_hp <= boss_max_hp / 2:
		boss_phase = 2
		GameState.status_message.emit("Phase 2: Hư Không Cuồng Nộ!")

	GameState.boss_hp_changed.emit(true, boss_hp, boss_max_hp, boss_phase)
	if boss_hp <= 0:
		_defeat_boss()

func _defeat_boss() -> void:
	boss_defeated = true
	GameState.boss_hp_changed.emit(false, 0, 100, 1)
	GameState.complete_chapter(3)
	GameState.status_message.emit("Hạ gục Thần Mộc Hư Vô! Mở khóa Chương 4.")
	if boss_node != null and is_instance_valid(boss_node):
		boss_node.queue_free()

	var t := get_tree().create_timer(2.0)
	t.timeout.connect(func(): GameState.go_to_shop("Chiến thắng Rừng Bào Tử Tối!"))
