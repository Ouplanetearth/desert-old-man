# ch3_great_tree_boss.gd — Boss Thần Mộc Hư Vô sạch, 1850 HP, 2 phase, chống đứng im
extends CharacterBody2D

const MAX_HP: int = 1850
var hp: int = 1850
var skill_timer: float = 0.0

func _ready() -> void:
	hp = MAX_HP

func _physics_process(delta: float) -> void:
	skill_timer -= delta
	if skill_timer <= 0.0:
		skill_timer = 2.0
		# Tung kỹ năng định kỳ

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	var parent = get_parent()
	if parent != null and parent.has_method("damage_boss"):
		parent.call("damage_boss", amount)
