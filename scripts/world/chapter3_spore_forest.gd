# chapter3_spore_forest.gd — Sạch, chuẩn, sàn phẳng y=220, cổng vòm đá thật ở x=2100, mini-boss 720 HP
extends Node2D

const FLOOR_Y: float = 220.0
const PORTAL_X: float = 2100.0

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	GameState.begin_stage_session()
	GameState.ensure_min_start_potions()
	GameState.enter_stage_music()
	
	if player != null:
		player.global_position = Vector2(80.0, FLOOR_Y - 16.0)
	if dog != null:
		dog.global_position = Vector2(50.0, FLOOR_Y - 16.0)
		
	# Setup background panorama
	var bg_tex = load("res://assets/dark_sheets/bg_ch3_panorama_2160x270.png")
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
	rect.size = Vector2(2160.0, 50.0)
	col.shape = rect
	col.position = Vector2(1080.0, FLOOR_Y + 25.0)
	ground_body.add_child(col)
	add_child(ground_body)
	
	# Setup Portal Area at PORTAL_X
	portal_area = Area2D.new()
	portal_area.name = "PortalArea"
	var pcol := CollisionShape2D.new()
	var prect := RectangleShape2D.new()
	prect.size = Vector2(60.0, 100.0)
	pcol.shape = prect
	portal_area.add_child(pcol)
	portal_area.global_position = Vector2(PORTAL_X, FLOOR_Y - 50.0)
	portal_area.body_entered.connect(_on_portal_entered)
	add_child(portal_area)
	portal_area.monitoring = false # Khóa đến khi hạ mini-boss
	
	# Setup Portal Glow / Visual
	portal_glow = Sprite2D.new()
	portal_glow.name = "PortalGlow"
	if ResourceLoader.exists("res://assets/pixel16/vfx/glow_radial.png"):
		portal_glow.texture = load("res://assets/pixel16/vfx/glow_radial.png")
	portal_glow.modulate = Color(0.2, 1.0, 0.6, 0.0) # Ẩn khi chưa mở
	portal_glow.scale = Vector2(2.5, 2.5)
	portal_glow.position = Vector2(PORTAL_X, FLOOR_Y - 50.0)
	add_child(portal_glow)
	
	# Spawn regular enemies
	_spawn_enemies()
	
	# Camera limits
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 0
		cam.limit_right = 2160
		cam.limit_top = 0
		cam.limit_bottom = 270

func _process(delta: float) -> void:
	if portal_glow != null and portal_unlocked:
		var t := Time.get_ticks_msec() * 0.005
		portal_glow.modulate.a = 0.6 + 0.3 * sin(t)

func _spawn_enemies() -> void:
	# Spawn 6 quái dọc theo map từ x=400 đến x=1800
	var xs = [450, 750, 1050, 1350, 1600, 1850]
	var types = ["beetle", "mushroom", "moss_slime", "root_crawler", "vine_archer", "beetle"]
	for i in range(xs.size()):
		_spawn_single_enemy(types[i], Vector2(xs[i], FLOOR_Y - 16.0))

func _spawn_single_enemy(etype: String, pos: Vector2) -> void:
	var eb = Node2D.new()
	eb.name = "Ch3Enemy_" + etype + "_" + str(randi())
	eb.global_position = pos
	eb.set_meta("enemy_type", etype)
	eb.set_meta("hp", 120)
	eb.set_meta("max_hp", 120)
	eb.set_meta("damage", 15)
	
	var spr := Sprite2D.new()
	var tex_path = "res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png"
	if ResourceLoader.exists("res://assets/dark_sheets/ch3_" + etype + ".png"):
		tex_path = "res://assets/dark_sheets/ch3_" + etype + ".png"
	spr.texture = load(tex_path)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	eb.add_child(spr)
	
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24.0, 32.0)
	col.shape = rect
	
	var body = CharacterBody2D.new()
	body.name = "Body"
	body.add_child(col)
	eb.add_child(body)
	
	# Connect death / hit via script or simple monitoring
	add_child(eb)
	eb.add_to_group("ch3_enemies")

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
	mb.global_position = Vector2(PORTAL_X - 120.0, FLOOR_Y - 24.0)
	
	var spr := Sprite2D.new()
	if ResourceLoader.exists("res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png"):
		spr.texture = load("res://assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png")
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mb.add_child(spr)
	
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40.0, 48.0)
	col.shape = rect
	
	var body = CharacterBody2D.new()
	body.name = "Body"
	body.add_child(col)
	mb.add_child(body)
	
	add_child(mb)
	miniboss_node = mb
	
	# Boss bar HUD trigger
	GameState.boss_hp_changed.emit(true, miniboss_hp, miniboss_max_hp, 1)
	GameState.status_message.emit("Hộ Vệ Đá Rêu xuất hiện trước cổng vòm!")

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
	GameState.status_message.emit("Cổng vòm đá cổ đã mở khóa! [E] hoặc chạm để vào Đấu Trường.")
	if miniboss_node != null and is_instance_valid(miniboss_node):
		miniboss_node.queue_free()

func _on_portal_entered(body: Node2D) -> void:
	if portal_unlocked and body != null and body.name == "Player":
		GameState.complete_chapter(3)
		GameState.go_to_dungeon("Đấu Trường Thần Mộc Hư Vô", 20) # Chuyển sang Chapter3BossArena
