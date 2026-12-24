# chapter3_spore_forest.gd — Sạch, chuẩn, FLOOR_Y = 206.0, portal vòm đá cổ x = 1845.0, batch 14
extends Node2D

const FLOOR_Y: float = 206.0
const PORTAL_X: float = 1845.0

var enemies_defeated: int = 0
var total_enemies: int = 6
var miniboss_spawned: bool = false
var miniboss_defeated: bool = false
var portal_unlocked: bool = false

@onready var player: CharacterBody2D = $Player
@onready var dog: Node2D = $DogCompanion
@onready var hud: Control = $ActionHUD

var miniboss_node: Node2D = null
var miniboss_hp: int = 720
var miniboss_max_hp: int = 720

var portal_area: Area2D = null
var portal_glow: Sprite2D = null
var intro_overlay: CanvasLayer = null
var intro_timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	GameState.cutscene_active = false
	get_tree().paused = false
	GameState.begin_stage_session()
	GameState.ensure_min_start_potions()
	GameState.enter_stage_music()

	if player != null:
		player.global_position = Vector2(80.0, FLOOR_Y - 16.0)
	if dog != null:
		dog.global_position = Vector2(50.0, FLOOR_Y - 16.0)

	# 1. Nền panorama
	var bg_tex = load("res://assets/dark_sheets/bg_ch3_panorama_2160x270.png")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.texture = bg_tex
		bg.centered = false
		bg.position = Vector2.ZERO
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(bg)
		move_child(bg, 0)

	# 2. Sàn phẳng duy nhất tại FLOOR_Y (xóa bệ tàng hình)
	var ground_body := StaticBody2D.new()
	ground_body.name = "Ground"
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2160.0, 50.0)
	col.shape = rect
	col.position = Vector2(1080.0, FLOOR_Y + 25.0)
	ground_body.add_child(col)
	add_child(ground_body)

	# 3. Portal vòm đá cổ x = 1845.0 (không ColorRect thô)
	portal_area = Area2D.new()
	portal_area.name = "PortalArea"
	var pcol := CollisionShape2D.new()
	var prect := RectangleShape2D.new()
	prect.size = Vector2(50.0, 80.0)
	pcol.shape = prect
	portal_area.add_child(pcol)
	portal_area.global_position = Vector2(PORTAL_X, FLOOR_Y - 40.0)
	portal_area.body_entered.connect(_on_portal_entered)
	add_child(portal_area)
	portal_area.monitoring = false

	portal_glow = Sprite2D.new()
	portal_glow.name = "PortalGlow"
	if ResourceLoader.exists("res://assets/pixel16/vfx/glow_radial.png"):
		portal_glow.texture = load("res://assets/pixel16/vfx/glow_radial.png")
	portal_glow.modulate = Color(0.2, 0.9, 0.5, 0.0)
	portal_glow.scale = Vector2(2.0, 2.0)
	portal_glow.position = Vector2(PORTAL_X, FLOOR_Y - 40.0)
	add_child(portal_glow)

	# 4. Intro title overlay fallback timer
	_setup_intro_overlay()

	# 5. Spawn quái thường chạm sàn
	_spawn_enemies()

	# 6. Camera limits
	if player != null:
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			cam.limit_left = 0
			cam.limit_right = 2160
			cam.limit_top = 0
			cam.limit_bottom = 270

func _setup_intro_overlay() -> void:
	intro_overlay = CanvasLayer.new()
	intro_overlay.layer = 10
	var lbl := Label.new()
	lbl.text = "CHƯƠNG III: RỪNG BÀO TỬ TỐI"
	lbl.set("theme_override_colors/font_color", Color("#ffd700"))
	lbl.position = Vector2(140, 110)
	intro_overlay.add_child(lbl)
	add_child(intro_overlay)
	intro_timer = 1.8

func _process(delta: float) -> void:
	# Fallback timer cho intro overlay gỡ đứng hình màn đen
	if intro_timer > 0.0:
		intro_timer -= delta
		if intro_timer <= 0.0:
			if intro_overlay != null and is_instance_valid(intro_overlay):
				intro_overlay.queue_free()
				intro_overlay = null
			GameState.cutscene_active = false
			get_tree().paused = false

	if portal_glow != null and portal_unlocked:
		var t := Time.get_ticks_msec() * 0.004
		portal_glow.modulate.a = 0.5 + 0.4 * sin(t)

func _spawn_enemies() -> void:
	var xs = [400, 680, 950, 1200, 1450, 1650]
	var types = ["beetle", "mushroom", "moss_slime", "root_crawler", "vine_archer", "beetle"]
	for i in range(xs.size()):
		_spawn_single_enemy(types[i], Vector2(xs[i], FLOOR_Y - 16.0))

func _spawn_single_enemy(etype: String, pos: Vector2) -> void:
	var eb = Node2D.new()
	eb.name = "Ch3Enemy_" + etype
	eb.global_position = pos
	var spr := Sprite2D.new()
	var tex_path = "res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png"
	if ResourceLoader.exists("res://assets/dark_sheets/ch3_" + etype + ".png"):
		tex_path = "res://assets/dark_sheets/ch3_" + etype + ".png"
	spr.texture = load(tex_path)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	eb.add_child(spr)
	add_child(eb)

func notify_enemy_defeated(enemy_node: Node) -> void:
	if enemy_node != null and is_instance_valid(enemy_node):
		enemy_node.queue_free()
	enemies_defeated += 1
	if enemies_defeated >= total_enemies and not miniboss_spawned:
		_spawn_miniboss()

func _spawn_miniboss() -> void:
	miniboss_spawned = true
	var mb = Node2D.new()
	mb.name = "HộVệĐáRêu"
	mb.global_position = Vector2(PORTAL_X - 100.0, FLOOR_Y - 24.0)
	var spr := Sprite2D.new()
	if ResourceLoader.exists("res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png"):
		spr.texture = load("res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mb.add_child(spr)
	add_child(mb)
	miniboss_node = mb

	GameState.boss_hp_changed.emit(true, miniboss_hp, miniboss_max_hp, 1)
	GameState.status_message.emit("Hộ Vệ Đá Rêu giáng thế trước Cổng Vòm!")

func damage_miniboss(amount: int) -> void:
	if miniboss_defeated or miniboss_node == null:
		return
	miniboss_hp = maxi(0, miniboss_hp - amount)
	GameState.boss_hp_changed.emit(true, miniboss_hp, miniboss_max_hp, 1)
	if miniboss_hp <= 0:
		_defeat_miniboss()

func _defeat_miniboss() -> void:
	miniboss_defeated = true
	portal_unlocked = true
	if portal_area != null:
		portal_area.monitoring = true
	GameState.boss_hp_changed.emit(false, 0, 100, 1)
	GameState.status_message.emit("Đã hạ Hộ Vệ Đá Rêu! Cổng Vòm Đá Cổ mở ra. [E] để vào!")
	if miniboss_node != null and is_instance_valid(miniboss_node):
		miniboss_node.queue_free()

func _on_portal_entered(body: Node2D) -> void:
	if portal_unlocked and body != null and body.name == "Player":
		GameState.complete_chapter(3)
		# Load threaded request trước khi đổi scene (Batch 14 upgrade 5)
		ResourceLoader.load_threaded_request("res://scenes/Chapter3BossArena.tscn")
		GameState.go_to_dungeon("Đấu Trường Thần Mộc Hư Vô", 20)
