# ch3_golem_miniboss.gd — Mini-Boss Hộ Vệ Đá Rêu sạch, 720 HP, tấn công uy lực
extends CharacterBody2D

const MAX_HP: int = 720
var hp: int = 720
var attack_cooldown: float = 0.0

func _ready() -> void:
	hp = MAX_HP

func _physics_process(delta: float) -> void:
	attack_cooldown -= delta
	if attack_cooldown <= 0.0:
		attack_cooldown = 2.5
		# Tấn công hoặc tung skill VFX

func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)
	var parent = get_parent()
	if parent != null and parent.has_method("damage_miniboss"):
		parent.call("damage_miniboss", amount)
