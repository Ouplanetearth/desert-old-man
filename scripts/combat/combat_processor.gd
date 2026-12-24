# combat_processor.gd — Pure damage/heal calculator (RefCounted, no Node/SceneTree)
# Ai: mọi hàm static hoặc instance ko phụ thuộc scene/node; game_state gọi qua GameState.call()

class_name CombatProcessor
extends RefCounted

# ---------- Armor & Damage Reduction ----------
# Giảm sát armor theo tỷ lệ (0..1), default 0 means no reduction.
func get_armor_reduction(armor: float) -> float:
	return clamp(armor, 0.0, 0.9)

# Tính sát thương cuối cùng sau khi trừ giáp.
# amount: sát thương gốc
# armor: giá trị giáp (0..1), ví dụ Horned Beetle armor=0.5 -> giảm 50%
# returns: sát thương thực tế >= 1
func calculate_damage(amount: float, armor: float = 0.0) -> int:
	final := int(round(amount * (1.0 - get_armor_reduction(armor))))
	return maxi(1, final)

# ---------- Critical Hit ----------
# Có cơ sở 5% cơ bản, có thể override qua config.
# damage_multiplier: hệ số cộng sát thương (ví dụ 1.5 cho crit 50% extra)
func maybe_critical(hit_chance: float = 0.05, damage_multiplier: float = 1.5) -> bool:
	if hit_chance <= 0.0:
		return false
	return randf() < hit_chance

# Tính sát thương kết hợp critical + armor.
# amount: gốc
# is_critical: có phải crit không
# armor: giá trị giáp
func calculate_final_damage(amount: float, is_critical: bool = false, armor: float = 0.0, crit_mult: float = 1.5) -> int:
	var damage := calculate_damage(amount, armor)
	if is_critical:
		damage = int(round(damage * crit_mult))
	return damage

# ---------- Parry ----------
# Trả về: (is_parried: bool, damage_applied: int, knockback_modified: Vector2)
# Nó trả về damage_applied là sát thương thực tế sau khi parry (thường 0 nếu parry thành công)
# knockback_modified: vector knockback sau khi parry (có thể giảm hoặc đảo hướng)
func attempt_parry(
	has_parry_timer: bool = false,
	parry_timer: float = 0.0,
	out_damage: float = -1.0,  # -1 means "not used"
	out_knockback: Vector2 = Vector2.ZERO
) -> bool:
	# Parry thành công khi có timer > 0
	if has_parry_timer and parry_timer > 0.0:
		return true
	return false

# ---------- Healing ----------
# Hồi máu thực: cap tại max_hp_before + heal, trả về hp_healed thực tế.
# hp_before: hp trước khi hồi
# max_hp: max_hp của nhân vật
# returns: (hp_healed: int, overflow_wasted: bool)
func calculate_heal(hp_before: int, heal_amount: int, max_hp: int) -> Tuple[int, bool]:
	hp_after := min(max_hp, hp_before + heal_amount)
	hp_healed := hp_after - hp_before
	overflow_wasted := (hp_before + heal_amount) > max_hp
	return Tuple(hp_healed, overflow_wasted)

# ---------- Full Damage Context ----------
# Trả về dict chứa toàn bộ kết quả tính toán để UI/Log hiển thị.
func compute_damage_context(
	amount: float,
	has_armor: bool = false,
	armor_value: float = 0.0,
	is_critical: bool = false,
	crit_multiplier: float = 1.5,
	has_parry: bool = false
) -> Dictionary:
	result: Dictionary = {}
	result["base_damage"] = calculate_damage(amount, armor_value if has_armor else 0.0)
	result["is_critical"] = is_critical
	result["critical_multiplier"] = crit_multiplier
	if is_critical:
		result["final_damage"] = calculate_final_damage(amount, true, armor_value, crit_multiplier)
	else:
		result["final_damage"] = result["base_damage"]
	result["armor_reduction_pct"] = (1.0 - get_armor_reduction(armor_value)) * 100.0
	result["parried"] = has_parry
	return result
