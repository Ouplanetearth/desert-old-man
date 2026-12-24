#!/usr/bin/env python3
"""AUTO QA Gate (Dot 12) — xuất báo cáo JSON với trường "failures": [].

Checks:
1. Chênh lệch đáy chân (collision feet) của các quái Ch.3
   (beetle, mushroom, slime, crawler, vine_archer) so với ground_y
   sau 2s rơi trọng lực — mục tiêu <= 1px.
2. 0 lỗi parse trên toàn bộ res://scripts/ (bỏ qua _backup_/).
3. Không còn gọi .free() trên DirAccess, FileAccess hoặc RefCounted.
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

var _inst: Node = null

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
    out = proc.stdout + proc.stderr
    return out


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
    pattern = re.compile(r"\.free\(\)")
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
    pf = check_parse()
    fails.extend(pf)
    # Check 3: .free() trên DirAccess/FileAccess/RefCounted
    ff = check_free_calls()
    fails.extend(ff)
    # dọn .qa_tmp
    if TMP.exists():
        import shutil
        shutil.rmtree(TMP, ignore_errors=True)
    report = {"failures": fails}
    print(json.dumps(report))
    return 0 if not fails else 1


if __name__ == "__main__":
    sys.exit(main())
