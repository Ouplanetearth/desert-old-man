extends CharacterBody2D

signal hit_received(amount: int, knockback: Vector2, attacker: Node)

var is_dead: bool = false

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, attacker: Node = null) -> void:
	hit_received.emit(amount, knockback, attacker)

func take_damage_normal(amount: int, knockback: Vector2 = Vector2.ZERO, attacker: Node = null) -> void:
	hit_received.emit(amount, knockback, attacker)

func take_damage_skill(amount: int, knockback: Vector2 = Vector2.ZERO, attacker: Node = null) -> void:
	hit_received.emit(amount, knockback, attacker)

func apply_stagger(_time: float) -> void:
	pass
