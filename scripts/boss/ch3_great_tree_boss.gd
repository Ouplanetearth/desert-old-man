# ch3_great_tree_boss.gd — Boss cuối Thần Mộc Hư Vô (1850 HP, 2 phase, 4 VFX skill)
extends CharacterBody2D

const MAX_HP: int = 1850
var hp: int = 1850
var phase: int = 1

var skill_cooldown: float = 0.0
var current_skill_idx: int = 0
var super_armor: bool = false

func _ready() -> void:
	hp = MAX_HP
	skill_cooldown = 2.0

func _physics_process(delta: float) -> void:
	# Pure delta timing & zero-alloc tick
	skill_cooldown -= delta
	if skill_cooldown <= 0.0:
		skill_cooldown = 2.2 if phase == 1 else 1.5
		_cast_skill()

func _cast_skill() -> void:
	super_armor = true
	current_skill_idx = (current_skill_idx + 1) % 4
	# Hit-flash / Skill flash bằng self_modulate
	self_modulate = Color(0.5, 1.8, 0.7, 1.0)
	var t := get_tree().create_timer(0.2)
	t.timeout.connect(func():
		if is_instance_valid(self):
			self_modulate = Color.WHITE
			super_armor = false
	)

func take_damage(amount: int) -> void:
	var final_dmg = amount if not super_armor else int(amount * 0.5)
	hp = maxi(0, hp - final_dmg)
	if phase == 1 and hp <= MAX_HP / 2:
		phase = 2
	var parent = get_parent()
	if parent != null and parent.has_method("damage_boss"):
		parent.call("damage_boss", final_dmg)
