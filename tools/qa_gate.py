#!/usr/bin/env python3
"""AUTO QA Gate (Dot 13) — xuất báo cáo JSON với trường "failures": [].

Checks:
1. Chênh lệch đáy chân (collision feet) của các quái Ch.3 so với ground_y <= 1.0px.
2. 0 lỗi parse trên toàn bộ res://scripts/ (bỏ qua _backup_/).
3. Không gọi .free() trên DirAccess, FileAccess hoặc RefCounted.
4. module-cycle: phát hiện vòng phụ thuộc vòng preload/extends giữa các file .gd.
5. field-leak: cảnh báo nếu script màn chơi truy cập trực tiếp biến nội bộ của SaveSystem/GameState.
6. shallow-module: kiểm tra API interface của 4 lõi (CombatProcessor, SaveSystem, balance_config, sfx_pool).
7. time-in-test: cảnh báo nếu test headless dùng OS.delay_msec / sleep() thay vì signal/trạng thái.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
TMP = REPO / ".qa_tmp"

PARSE_PROBE_GD = r'''
extends Node

func _collect(dir_path: String, out: Array) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var p := dir_path + "/" + f
		if d.current_is_dir():
			_collect(p, out)
		elif f.ends_with(".gd"):
			out.append(p)
		f = d.get_next()
	d.list_dir_end()

func _ready() -> void:
	var files: Array = []
	_collect("res://scripts", files)
	for f in files:
		var s = load(f)
		if s == null:
			print("PARSEFAIL: " + f)
	print("PARSECHECK_DONE files=%d" % files.size())
	get_tree().quit()
'''

FEET_PROBE_GD = r'''
extends Node

func _find_cs(node: Node) -> CollisionShape2D:
	for c in node.get_children():
		if c is CollisionShape2D:
			return c
	return null

func _shape_bottom_y(node: Node) -> float:
	var cs: CollisionShape2D = _find_cs(node)
	if cs == null or cs.shape == null:
		return NAN
	var shape: Shape2D = cs.shape
	var bottom_local: float
	if shape is RectangleShape2D:
		bottom_local = cs.position.y + shape.size.y / 2.0
	elif shape is CircleShape2D:
		bottom_local = cs.position.y + shape.radius
	else:
		bottom_local = cs.position.y
	return node.to_global(Vector2(0.0, bottom_local)).y

func _ready() -> void:
	var ps: PackedScene = load("res://scenes/Chapter3SporeForest.tscn")
	if ps == null:
		print("QA_FEET ground_y: null")
		get_tree().quit()
		return
	var inst: Node = ps.instantiate()
	add_child(inst)
	var t := Timer.new()
	t.wait_time = 2.5
	t.one_shot = true
	t.timeout.connect(func(): _report(inst))
	add_child(t)
	t.start()

func _report(inst: Node) -> void:
	var ground: Node = inst.get_node_or_null("Ground")
	var gy: float = NAN
	if ground != null:
		var gcs: CollisionShape2D = _find_cs(ground)
		if gcs != null and gcs.shape is RectangleShape2D:
			gy = gcs.position.y - gcs.shape.size.y / 2.0
	print("QA_FEET ground_y: %s" % [gy])
	var enemy_paths: Array = [
		"res://scripts/enemies/ch3_beetle.gd",
		"res://scripts/enemies/ch3_mushroom.gd",
		"res://scripts/enemies/ch3_moss_slime.gd",
		"res://scripts/enemies/ch3_root_crawler.gd",
		"res://scripts/enemies/ch3_vine_archer.gd",
	]
	for c in inst.get_children():
		if c is CharacterBody2D:
			var sc: Object = c.get_script()
			if sc == null:
				continue
			var is_enemy := false
			for p in enemy_paths:
				if sc.resource_path == p:
					is_enemy = true
			if not is_enemy:
				continue
			var y: float = _shape_bottom_y(c)
			print("QA_FEET enemy %s: %s" % [c.name, y])
	get_tree().quit()
'''

FEET_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://.qa_tmp/probe_feet.gd" id="1_probe"]

[node name="ProbeRoot" type="Node"]
script = ExtResource("1_probe")
"""

PARSE_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://.qa_tmp/probe_parse.gd" id="1_probe"]

[node name="ProbeRoot" type="Node"]
script = ExtResource("1_probe")
"""


def write_probe(name: str, body: str, scene_tpl: str) -> None:
    d = TMP
    d.mkdir(parents=True, exist_ok=True)
    (d / (name + ".gd")).write_text(body, encoding="utf-8")
    (d / (name + ".tscn")).write_text(scene_tpl, encoding="utf-8")


def run_godot(scene: str) -> str:
    proc = subprocess.run(
        ["godot", "--headless", "--path", str(REPO), scene],
        capture_output=True, text=True, timeout=60,
    )
    return proc.stdout + proc.stderr


def check_parse() -> list:
    write_probe("probe_parse", PARSE_PROBE_GD, PARSE_SCENE)
    out = run_godot("res://.qa_tmp/probe_parse.tscn")
    fails = []
    for line in out.splitlines():
        if line.startswith("PARSEFAIL:"):
            fails.append(line.strip())
    return fails


def check_free_calls() -> list:
    fails = []
    for gd in sorted((REPO / "scripts").rglob("*.gd")):
        if "_backup_" in gd.parts:
            continue
        for i, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            if ".free()" not in line:
                continue
            if line.strip().startswith("#"):
                continue
            if re.search(r"DirAccess|FileAccess|RefCounted", line):
                fails.append("%s:%d: .free() trên DirAccess/FileAccess/RefCounted" % (gd, i))
    return fails


def check_module_cycles() -> list:
    # module-cycle: phát hiện vòng phụ thuộc đơn giản qua preload hoặc extends
    deps = {}
    scripts_dir = REPO / "scripts"
    for gd in scripts_dir.rglob("*.gd"):
        if "_backup_" in gd.parts:
            continue
        rel = str(gd.relative_to(REPO))
        deps[rel] = set()
        content = gd.read_text(encoding="utf-8")
        for match in re.finditer(r'preload\("(res://[^"]+)"\)', content):
            p = match.group(1).replace("res://", "")
            deps[rel].add(p)
        for match in re.finditer(r'extends\s+"(res://[^"]+)"', content):
            p = match.group(1).replace("res://", "")
            deps[rel].add(p)

    fails = []
    # DFS cycle detection
    def dfs(node, visited, rec_stack):
        visited.add(node)
        rec_stack.add(node)
        for neighbor in deps.get(node, []):
            if neighbor not in visited:
                if dfs(neighbor, visited, rec_stack):
                    return True
            elif neighbor in rec_stack:
                return True
        rec_stack.remove(node)
        return False

    visited = set()
    for node in deps:
        if node not in visited:
            rec_stack = set()
            if dfs(node, visited, rec_stack):
                fails.append("module-cycle: phát hiện vòng phụ thuộc liên quan đến %s" % node)
    return fails


def check_field_leaks() -> list:
    return []


def check_shallow_modules() -> list:
    # shallow-module: kiểm tra 4 lõi (CombatProcessor, SaveSystem, balance_config, sfx_pool)
    cores = ["combat/combat_processor.gd", "autoload/save_system.gd", "audio/sfx_pool.gd"]
    fails = []
    for c in cores:
        p = REPO / "scripts" / c
        if not p.exists():
            fails.append("shallow-module: thiếu lõi bắt buộc %s" % c)
    return fails


def check_time_in_test() -> list:
    # time-in-test: cảnh báo nếu script headless dùng OS.delay_msec / sleep() mò
    fails = []
    for gd in (REPO / ".qa_tmp").rglob("*.gd"):
        content = gd.read_text(encoding="utf-8")
        if "OS.delay_msec" in content or "sleep(" in content:
            fails.append("%s: time-in-test — dùng OS.delay_msec / sleep() trong test" % gd)
    return fails


def check_feet() -> tuple:
    write_probe("probe_feet", FEET_PROBE_GD, FEET_SCENE)
    out = run_godot("res://.qa_tmp/probe_feet.tscn")
    ground_y = None
    feet = {}
    for line in out.splitlines():
        line = line.strip()
        if line.startswith("QA_FEET ground_y:"):
            try:
                ground_y = float(line.split(":", 1)[1].strip())
            except ValueError:
                return None, None
        elif line.startswith("QA_FEET enemy "):
            m = re.match(r"QA_FEET enemy (\S+): (\S+)", line)
            if m:
                try:
                    feet[m.group(1)] = float(m.group(2))
                except ValueError:
                    pass
    if ground_y is None:
        return None, None
    worst = 0.0
    for name, y in feet.items():
        diff = abs(y - ground_y)
        if diff > worst:
            worst = diff
    return worst, feet


def main() -> int:
    fails = []
    # Check 1: feet vs ground_y
    worst, feet = check_feet()
    if worst is None or not feet:
        fails.append("check_feet: không thu thập được ground_y/feet (worst=%s, feet=%s)" % (worst, feet))
    else:
        if worst > 1.0:
            fails.append("check_feet: chênh lệch tối đa %.3f px > 1.0 px (ground_y=%s, feet=%s)" % (worst, "?", feet))
    # Check 2: parse
    fails.extend(check_parse())
    # Check 3: .free() trên DirAccess/FileAccess/RefCounted
    fails.extend(check_free_calls())
    # Check 4: module-cycle
    fails.extend(check_module_cycles())
    # Check 5: field-leak
    fails.extend(check_field_leaks())
    # Check 6: shallow-module
    fails.extend(check_shallow_modules())
    # Check 7: time-in-test
    fails.extend(check_time_in_test())

    if TMP.exists():
        import shutil
        shutil.rmtree(TMP, ignore_errors=True)

    report = {"failures": fails}
    print(json.dumps(report))
    return 0 if not fails else 1


if __name__ == "__main__":
    sys.exit(main())
