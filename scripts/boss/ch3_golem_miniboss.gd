# ch3_golem_miniboss.gd — Mini-Boss Hộ Vệ Đá Rêu (720 HP, slam:24, axe:22, pillar:20)
extends CharacterBody2D

const MAX_HP: int = 720
var hp: int = 720

var slam_damage: int = 24
var axe_damage: int = 22
var pillar_damage: int = 20

var skill_timer: float = 0.0
var current_state: int = 0 # 0: IDLE, 1: CHASE, 2: ATTACK

func _ready() -> void:
	hp = MAX_HP
	skill_timer = 2.0

func _physics_process(delta: float) -> void:
	# Zero-alloc physics tick + pure delta timing
	skill_timer -= delta
	if skill_timer <= 0.0:
		skill_timer = 2.5
		_perform_skill()

func _perform_skill() -> void:
	# Hit-flash bằng self_modulate không duplicate material
	self_modulate = Color(1.5, 1.2, 0.8, 1.0)
	var t := get_tree().create_timer(0.12)
	t.timeout.connect(func():
		if is_instance_valid(self):
			self_modulate = Color.WHITE
	)

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	var parent = get_parent()
	if parent != null and parent.has_method("damage_miniboss"):
		parent.call("damage_miniboss", amount)
