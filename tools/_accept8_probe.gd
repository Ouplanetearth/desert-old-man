extends Node

# TẠM THỜI: probe nghiệm thu phần 5 (sẽ xoá sau khi chạy).
var _stage: Node = null
var _player: Node = null
var _hud: Node = null
var _t: float = 0.0
var _phase: int = 0
var _hp0: int = -1
var _archer: Node = null

func _ready() -> void:
	GameState.debug_damage_log = true
	_stage = load("res://scenes/Chapter3SporeForest.tscn").instantiate()
	add_child(_stage)

func _process(delta: float) -> void:
	_t += delta
	if _t > 0.6 and _hp0 < 0:
		_player = get_tree().get_first_node_in_group("player")
		_hud = get_tree().get_first_node_in_group("action_hud")
		_hp0 = int(_player.get("hp"))
		for e in get_tree().get_nodes_in_group("enemy"):
			if e.get_script() != null and str(e.get_script().resource_path).ends_with("ch3_vine_archer.gd"):
				_archer = e
				break
		print("PROBE hp_start=", _hp0, " max=", _player.call("_get_max_hp"), " pos=", _player.global_position)
	if _t > 5.6 and _phase == 0:
		print("PROBE hp_after_5s=", int(_player.get("hp")), " no_ghost=", int(_player.get("hp")) == _hp0, " pos=", _player.global_position)
		if _archer != null and is_instance_valid(_archer):
			_player.global_position = _archer.global_position + Vector2(-60.0, -2.0)
			_player.set("velocity", Vector2.ZERO)
		_phase = 1
	elif _phase == 1 and _t > 7.6:
		if _archer != null and is_instance_valid(_archer):
			_archer.set_physics_process(false)
		_phase = 2
	elif _phase == 2 and _t > 9.6:
		var ar: GDScript = load("res://scripts/enemies/ch3_vine_archer.gd")
		var act: int = 0
		var total: int = 0
		var detail: String = ""
		for a in ar._arrow_pool:
			if a != null and is_instance_valid(a):
				total += 1
				if a.active:
					act += 1
					detail += " life=%.2f pos=%s" % [float(a.get("life")), str(a.global_position)]
		print("PROBE arrows_total=", total, " still_active=", act, detail)
		_player.set("_invuln_timer", 0.0)
		_player.call("take_damage", 9999, Vector2.ZERO, null, "probe")
		var label: String = _hud.get("hp_label").text if _hud != null else "?"
		var panel: bool = _hud.get("victory_overlay").visible if _hud != null else false
		print("PROBE death_hud_label=", label, " zero_first=", label.begins_with("0/"), " defeat_panel_yet=", panel)
		_phase = 3
	elif _phase == 3 and _t > 10.8:
		print("PROBE defeat_panel_after=", _hud.get("victory_overlay").visible if _hud != null else "?")
		get_tree().quit()
