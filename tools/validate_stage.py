#!/usr/bin/env python3
"""Kiểm tra tĩnh (không cần Godot runtime) cho Desert Old Man Godot 4.8 Android.

Quét:
  1. Mọi tham chiếu res:// trong .gd/.tscn/.tres có tồn tại trên đĩa.
  2. Texture PNG đọc được bằng Pillow + kích thước các sheet bắt buộc.
  3. GDScript: biến thành viên/biến cục bộ trùng lặp, nghi gán biến chưa khai báo
     (đặc biệt tw / hit_from_front), node cấm (PointLight2D / GPUParticles2D / WorldEnvironment).
  4. Một số bất biến logic của Chương 3, player, HUD, afterimage, enemy 8-frame.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

try:
    from PIL import Image
except Exception as exc:  # pragma: no cover
    print("FAIL: thiếu Pillow:", exc)
    sys.exit(1)

ROOT = Path(__file__).resolve().parent.parent
ERRORS: list[str] = []
WARNINGS: list[str] = []
CHECKS = 0

FORBIDDEN_NODES = ("PointLight2D", "GPUParticles2D", "WorldEnvironment")
MODIFIED_FILES = {
    "scripts/world/chapter3_spore_forest.gd", "scripts/player/player.gd", "scripts/ui/action_hud.gd",
    "scripts/autoload/game_state.gd", "scripts/player/afterimage.gd", "scripts/world/floating_text.gd",
    "scripts/enemies/ch3_vine_archer.gd", "scripts/enemies/ch3_mushroom.gd", "scripts/enemies/ch3_beetle.gd",
    "scripts/enemies/ch3_spore_bat.gd", "scripts/enemies/ch3_moss_slime.gd", "scripts/enemies/ch3_root_crawler.gd",
    "scripts/boss/ch3_golem_miniboss.gd", "scripts/boss/ch3_great_tree_boss.gd", "scripts/boss/ch3_treant_boss.gd",
}
GD_KEYWORDS = {
    "if", "elif", "else", "while", "for", "return", "match", "and", "or", "not", "in", "is",
    "as", "func", "var", "const", "signal", "class", "class_name", "extends", "enum", "static",
    "break", "continue", "pass", "yield", "await", "self", "super", "true", "false", "null",
    "when", "set", "get", "export", "onready", "remote", "master", "puppet", "sync", "tool",
    "breakpoint", "preload", "assert", "void", "int", "float", "bool", "String", "Vector2",
    "Vector2i", "Vector3", "Rect2", "Rect2i", "Color", "Array", "Dictionary", "PackedVector2Array",
    "PackedStringArray", "PackedInt32Array", "PackedFloat32Array", "Callable", "Signal", "Node",
    "Node2D", "Tween", "Object", "Variant", "Resource", "Texture2D", "Image", "ImageTexture",
    "AtlasTexture", "SpriteFrames", "StyleBox", "StyleBoxFlat", "StyleBoxTexture", "Control",
    "Label", "ColorRect", "TextureRect", "Button", "TextureButton", "Panel", "Line2D", "Sprite2D",
    "CPUParticles2D", "RayCast2D", "Area2D", "StaticBody2D", "CharacterBody2D", "CollisionShape2D",
    "CollisionPolygon2D", "RectangleShape2D", "CircleShape2D", "Camera2D", "CanvasLayer",
    "CanvasItemMaterial", "Curve", "Gradient", "ProjectSettings", "Engine", "Input", "Time",
    "FileAccess", "DirAccess", "OS", "PI", "TAU", "INF", "NAN", "deg_to_rad", "rad_to_deg",
}
# Thuộc tính dựng sẵn của Node/CanvasItem/Control/CharacterBody2D... (gán không cần self.)
BUILTIN_PROPS = {
    "position", "global_position", "rotation", "global_rotation", "scale", "global_scale",
    "skew", "visible", "modulate", "self_modulate", "z_index", "z_as_relative", "show_behind_parent",
    "top_level", "y_sort_enabled", "velocity", "motion_mode", "up_direction", "floor_snap_length",
    "floor_max_angle", "collision_layer", "collision_mask", "collision_priority", "monitoring",
    "monitorable", "process_mode", "process_priority", "mouse_filter", "pivot_offset", "size",
    "custom_minimum_size", "text", "color", "offset", "enabled", "layer", "tooltip_text", "theme",
    "material", "texture", "frame", "speed_scale", "flip_h", "flip_v", "animation", "alignment",
    "horizontal_alignment", "vertical_alignment", "visible_characters", "outline_size", "flat",
    "button_pressed", "disabled", "focus_mode", "anchor_left", "anchor_top", "anchor_right",
    "anchor_bottom", "grow_horizontal", "grow_vertical", "modulate_color", "default_color",
    "width", "closed", "emitting", "one_shot", "amount", "lifetime", "explosiveness", "direction",
    "spread", "gravity", "initial_velocity_min", "initial_velocity_max", "scale_amount_min",
    "scale_amount_max", "color_ramp", "texture_filter", "polygon", "points", "shape", "limit_left",
    "limit_right", "limit_top", "limit_bottom", "zoom", "anchor", "text_overrun_behavior",
    "autowrap_mode", "clip_text", "expand_mode", "stretch_mode", "ignore_texture_size",
    "check_v_scroll_bar", "max_value", "min_value", "step", "value", "editable", "selecting_enabled",
    "shortcut", "icon", "expand_icon", "stream", "volume_db", "playing", "bus", "autoplay",
    "loop", "paused", "max_polyphony", "pitch_scale", "current", "playing", "fps", "frame_coords",
    "hframes", "vframes", "region_enabled", "region_rect", "centered", "texture_normal",
    "texture_hover", "texture_pressed", "texture_focused", "texture_disabled", "texture_click_mask",
}


def fail(where: str, msg: str) -> None:
    ERRORS.append(f"{where}: {msg}")


def warn(where: str, msg: str) -> None:
    WARNINGS.append(f"{where}: {msg}")


def check(cond: bool, where: str, msg: str) -> None:
    global CHECKS
    CHECKS += 1
    if not cond:
        fail(where, msg)


def read_text(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8", errors="replace")


def load_autoloads() -> set[str]:
    names: set[str] = set()
    p = ROOT / "project.godot"
    if not p.exists():
        fail("project.godot", "thiếu file project.godot")
        return names
    in_section = False
    for line in p.read_text(encoding="utf-8", errors="replace").splitlines():
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            in_section = s == "[autoload]"
            continue
        if in_section and "=" in s and not s.startswith(";"):
            nm = s.split("=", 1)[0].strip()
            if re.match(r"^[A-Za-z_]\w*$", nm):
                names.add(nm)
    return names


# ---------- GDScript token helpers ----------

def strip_gd_comment(line: str) -> str:
    quote = ""
    esc = False
    out = []
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if quote:
            out.append(ch)
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == quote:
                quote = ""
        else:
            if ch == "#":
                break
            if ch in ('"', "'"):
                quote = ch
            out.append(ch)
        i += 1
    return "".join(out).rstrip()


def blank_gd_strings(line: str) -> str:
    out = []
    quote = ""
    esc = False
    for ch in line:
        if quote:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == quote:
                quote = ""
                out.append(ch)
            else:
                out.append(" ")
        else:
            if ch in ('"', "'"):
                quote = ch
            out.append(ch)
    return "".join(out)


def indent_width(line: str) -> int:
    w = 0
    for ch in line:
        if ch == "\t":
            w += 4
        elif ch == " ":
            w += 1
        else:
            break
    return w


def split_params(params: str) -> list[str]:
    parts: list[str] = []
    depth = 0
    cur = []
    quote = ""
    for ch in params:
        if quote:
            cur.append(ch)
            if ch == quote:
                quote = ""
            continue
        if ch in ('"', "'"):
            quote = ch
            cur.append(ch)
        elif ch in "([{":
            depth += 1
            cur.append(ch)
        elif ch in ")]}":
            depth -= 1
            cur.append(ch)
        elif ch == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    if "".join(cur).strip():
        parts.append("".join(cur))
    return parts


def blank_triple_lines(lines: list[str]) -> list[str]:
    out = list(lines)
    in_triple = False
    for idx, l in enumerate(out):
        if l.count('\"\"\"') % 2 == 1:
            in_triple = not in_triple
            out[idx] = ""
            continue
        if in_triple:
            out[idx] = ""
    return out


def find_func_ranges(lines: list[str]) -> list[tuple[int, int, int]]:
    ranges: list[tuple[int, int, int]] = []
    i = 0
    n = len(lines)
    while i < n:
        m = re.match(r"^(\s*)(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", lines[i])
        if not m:
            i += 1
            continue
        ind = len(m.group(1).expandtabs(4))
        header = lines[i]
        j = i
        while header.count("(") > header.count(")") and j + 1 < n:
            j += 1
            header += " " + lines[j].strip()
        k = j + 1
        while k < n:
            if lines[k].strip() == "":
                k += 1
                continue
            if indent_width(lines[k]) <= ind:
                break
            k += 1
        ranges.append((i, k, j))
        i = k
    return ranges


def quick_symbols(text: str) -> tuple[set[str], str]:
    """Trả về (tập tên thành viên/const/signal/enum, chuỗi extends)."""
    lines = blank_triple_lines([strip_gd_comment(l) for l in text.splitlines()])
    ranges = find_func_ranges(lines)
    in_func: set[int] = set()
    for a, b, _ in ranges:
        in_func.update(range(a, b))
    syms: set[str] = set()
    ext = ""
    for li, line in enumerate(lines):
        if li in in_func:
            continue
        st = line.strip()
        if not st:
            continue
        if li == 0 or (not ext and st.startswith("extends ")):
            em = re.match(r'^extends\s+"([^"]+)"', st) or re.match(r"^extends\s+([A-Za-z_]\w*)", st)
            if em and st.startswith("extends "):
                ext = em.group(1)
        ind = indent_width(line)
        if ind % 4 != 0 or ind > 4:
            continue
        mv = re.match(r"^(?:@\w+\s+|static\s+)*(?:var|const)\s+([A-Za-z_]\w*)", st)
        if mv:
            syms.add(mv.group(1))
        mo = re.match(r"^(?:signal|enum|class|class_name)\s+([A-Za-z_]\w*)", st)
        if mo:
            syms.add(mo.group(1))
        em2 = re.match(r"^enum\s+\w*\s*\{([^}]*)\}", st)
        if em2:
            for part in em2.group(1).split(","):
                pn = re.match(r"^\s*([A-Za-z_]\w*)", part)
                if pn:
                    syms.add(pn.group(1))
    return syms, ext


def parse_gdscript(rel: str, text: str, autoloads: set[str], extra_declared: set[str] | None = None) -> None:
    raw_lines = text.splitlines()
    lines = blank_triple_lines([strip_gd_comment(l) for l in raw_lines])

    # ---- Tìm tất cả hàm (kể cả hàm trong inner class) ----
    funcs: list[dict] = []
    i = 0
    n = len(lines)
    while i < n:
        line = lines[i]
        m = re.match(r"^(\s*)(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", line)
        if not m:
            i += 1
            continue
        ind = len(m.group(1).expandtabs(4))
        fname = m.group(2)
        header = line
        j = i
        # gộp dòng nối tiếp nếu ngoặc chưa cân bằng
        while header.count("(") > header.count(")") and j + 1 < n:
            j += 1
            header += " " + lines[j].strip()
        pm = re.search(r"func\s+" + re.escape(fname) + r"\s*\((.*)\)", header)
        params_raw = pm.group(1) if pm else ""
        params: list[str] = []
        for part in split_params(params_raw):
            p = part.strip()
            if not p:
                continue
            pn = re.match(r"^([A-Za-z_]\w*)", p)
            if pn:
                params.append(pn.group(1))
        # body
        body_start = j + 1
        k = body_start
        while k < n:
            ln = lines[k]
            if ln.strip() == "":
                k += 1
                continue
            if indent_width(ln) <= ind:
                break
            k += 1
        body = lines[body_start:k]
        funcs.append({
            "name": fname, "indent": ind, "params": params, "body": body,
            "line": i + 1, "start": i, "end": k,
        })
        i = k

    in_func_line: set[int] = set()
    for f in funcs:
        for li in range(f["start"], f["end"]):
            in_func_line.add(li)

    # ---- Biến thành viên / const / signal / enum / class ----
    member_vars: set[str] = set()
    member_consts: set[str] = set()
    member_other: set[str] = set()
    member_decl: dict[tuple[str, str], int] = {}
    for li, line in enumerate(lines):
        if li in in_func_line or line.strip() == "":
            continue
        s = line.strip()
        ind = indent_width(line)
        # chỉ nhận khai báo cấp class (indent 0 hoặc 4 trong inner class)
        if ind % 4 != 0 or ind > 4:
            continue
        mv = re.match(r"^(?:@\w+\s+|static\s+)*(?:var|const)\s+([A-Za-z_]\w*)", s)
        if mv:
            name = mv.group(1)
            is_var = bool(re.match(r"^(?:@\w+\s+|static\s+)*var\b", s))
            if is_var:
                member_vars.add(name)
            else:
                member_consts.add(name)
            # xác định scope class gần nhất
            cls_id = "outer"
            for back in range(li - 1, -1, -1):
                bl = lines[back]
                if bl.strip() == "":
                    continue
                bi = indent_width(bl)
                cm = re.match(r"^\s*class\s+([A-Za-z_]\w*)", bl)
                if cm and bi < ind:
                    cls_id = f"{cm.group(1)}@{back}"
                    break
                if bi < ind and not cm:
                    # gặp block cấp ngoài khác (enum/const...) -> dừng
                    break
            key = (cls_id, name)
            if key in member_decl:
                fail(f"{rel}:{li + 1}", f"trùng khai báo thành viên '{name}' (đã khai ở dòng {member_decl[key]})")
            else:
                member_decl[key] = li + 1
            continue
        mo = re.match(r"^(?:signal|enum|class|class_name)\s+([A-Za-z_]\w*)", s)
        if mo:
            member_other.add(mo.group(1))
        # enum nhiều phần tử: enum State { A, B }
        em = re.match(r"^enum\s+\w*\s*\{([^}]*)\}", s)
        if em:
            for part in em.group(1).split(","):
                pn = re.match(r"^\s*([A-Za-z_]\w*)", part)
                if pn:
                    member_other.add(pn.group(1))
        # inner class static vars / consts
        inner_static = re.match(r"^static\s+var\s+([A-Za-z_]\w*)", s)
        if inner_static:
            member_vars.add(inner_static.group(1))

    base_declared = member_vars | member_consts | member_other | autoloads | (extra_declared or set())

    # ---- Phân tích từng hàm ----
    for f in funcs:
        fname = f["name"]
        where = f"{rel}:{f['line']} ({fname})"
        params = f["params"]
        if len(set(params)) != len(params):
            fail(where, "trùng tên tham số")
        locals_all: set[str] = set()
        var_in_scope: dict[tuple[int, str], int] = {}
        loop_vars: set[str] = set()
        lambda_params: set[str] = set()
        block_stack: list[tuple[int, int]] = []

        for bi, bl in enumerate(f["body"]):
            code = blank_gd_strings(bl)
            stripped = bl.strip()
            abs_line = f["line"] + 1 + bi
            ind = indent_width(bl)
            while block_stack and block_stack[-1][0] >= ind:
                block_stack.pop()
            scope_id = block_stack[-1][1] if block_stack else 0
            # mọi khai báo var (kể cả trong nhánh)
            for vm in re.finditer(r"\bvar\s+([A-Za-z_]\w*)", code):
                vname = vm.group(1)
                locals_all.add(vname)
                if re.match(r"^\s*(?:@\w+\s+)*var\s+" + re.escape(vname) + r"\b", bl):
                    key = (scope_id, vname)
                    if key in var_in_scope:
                        fail(f"{rel}:{abs_line}", f"trùng var '{vname}' cùng scope hàm {fname} (dòng {var_in_scope[key]})")
                    else:
                        var_in_scope[key] = abs_line
                    if vname in params:
                        fail(f"{rel}:{abs_line}", f"var '{vname}' trùng tham số hàm {fname}")
            # for var
            fm = re.match(r"^\s*for\s+([A-Za-z_]\w*)\b", code)
            if fm:
                loop_vars.add(fm.group(1))
            # lambda params: func(a, b) ...
            for lm in re.finditer(r"\bfunc\s*\(([^)]*)\)", code):
                for part in split_params(lm.group(1)):
                    pn = re.match(r"^\s*([A-Za-z_]\w*)", part)
                    if pn and pn.group(1) not in ("",):
                        lambda_params.add(pn.group(1))
            # block opener (if/for/while/match/else... kết thúc bằng ':') -> push scope
            if stripped.endswith(":") and not re.match(r"^(?:var|const|@)", stripped) and not stripped.startswith("match "):
                # dòng match: push riêng để các nhánh case nằm trong scope khác
                block_stack.append((ind, abs_line))
            elif stripped.startswith("match ") and stripped.endswith(":"):
                block_stack.append((ind, abs_line))
            elif stripped.startswith("match "):
                for bm in re.finditer(r"\bvar\s+([A-Za-z_]\w*)", code):
                    locals_all.add(bm.group(1))

        declared = base_declared | set(params) | locals_all | loop_vars | lambda_params | BUILTIN_PROPS

        # Gán biến chưa khai báo (heuristic)
        assign_re = re.compile(
            r"(?<![\w.])([A-Za-z_]\w*)\s*(?:\+=|-=|\*=|/=|%=|\*\*=|&=|\|=|\^=|<<=|>>=|=)(?!=|>)"
        )
        for bi, bl in enumerate(f["body"]):
            code = blank_gd_strings(bl)
            s = code.strip()
            if not s:
                continue
            abs_line = f["line"] + 1 + bi
            if re.match(r"^(?:static\s+)?var\b", s):
                continue
            if re.match(r"^for\b", s) or re.match(r"^const\b", s):
                continue
            # match binding cú pháp var x
            scan = re.sub(r"\bvar\s+[A-Za-z_]\w*", "", code)
            for am in assign_re.finditer(scan):
                target = am.group(1)
                if target in GD_KEYWORDS or target in declared:
                    continue
                # bỏ qua field của dictionary literal dạng identifier = ... trong ngoặc? hiếm
                fail(f"{rel}:{abs_line}", f"nghi gán biến chưa khai báo '{target}' trong {fname}")
            # blacklist đọc biến chưa khai báo
            for bad in ("tw", "hit_from_front"):
                if bad in declared:
                    continue
                if re.search(r"(?<![\w.])" + bad + r"\b", code):
                    fail(f"{rel}:{abs_line}", f"dùng '{bad}' chưa khai báo trong {fname}")

    # ---- Node cấm (bỏ comment, bỏ chuỗi) ----
    for li, line in enumerate(lines):
        code = blank_gd_strings(line)
        # giữ lại tên class trong chuỗi load? nhưng node cấm là identifier thật
        for bad in FORBIDDEN_NODES:
            if re.search(r"\b" + bad + r"\b", code):
                fail(f"{rel}:{li + 1}", f"dùng node bị cấm {bad}")


# ---------- 1. res:// references ----------

def scan_res_refs() -> None:
    exts = (".gd", ".tscn", ".tres")
    ref_re = re.compile(r"res://[A-Za-z0-9_./\-]+")
    count = 0
    for ext in exts:
        for p in sorted(ROOT.rglob("*" + ext)):
            if ".godot" in p.parts:
                continue
            rel = p.relative_to(ROOT).as_posix()
            try:
                txt = p.read_text(encoding="utf-8", errors="replace")
            except Exception as exc:
                fail(rel, f"không đọc được: {exc}")
                continue
            for m in ref_re.finditer(txt):
                ref = m.group(0).rstrip(".,;:)")
                count += 1
                target = ref[len("res://"):]
                if target.endswith("_") or target.endswith("/"):
                    # tiền tố ghép động (vd: "beam_" + str(i) + ".png")
                    continue
                if (ROOT / target).exists():
                    continue
                if ref.startswith("res://assets/dark_sheets/fx_ch3_") and "_spawn_summon_fx" in txt:
                    # cutscene triệu hồi có fallback VFX cyan an toàn khi thiếu sheet
                    warn(rel, f"tham chiếu res:// thiếu file (có fallback _spawn_summon_fx): {ref}")
                elif rel not in MODIFIED_FILES:
                    warn(rel, f"tham chiếu res:// thiếu file (file legacy ngoài phạm vi): {ref}")
                else:
                    fail(rel, f"tham chiếu res:// thiếu file: {ref}")
                if ext != ".gd" and re.search(r"(?<![A-Za-z0-9_])(" + "|".join(FORBIDDEN_NODES) + r")(?![A-Za-z0-9_])", txt):
                    # tscn/tres: chỉ báo nếu nằm trong type= hoặc ext_resource name
                    for fm in re.finditer(r'type="(' + "|".join(FORBIDDEN_NODES) + r')"', txt):
                        fail(rel, f"scene dùng node bị cấm {fm.group(1)}")
    global CHECKS
    CHECKS += 1
    print(f"[res://] đã kiểm tra {count} tham chiếu")


# ---------- 2. Textures ----------

REQUIRED_SHEETS = {
    "bg_ch3_panorama_2160x270.png": (2160, 270),
    "bg_ch3_boss_arena_21x9.png": (630, 270),
    "anim_ch3_miniboss_moss_guardian_8f.png": (384, 192),
    "anim_ch3_boss_void_treant_8f.png": (448, 224),
    "vfx_ch3_miniboss_skills_8f.png": (256, 128),
    "vfx_ch3_boss_skills_8f.png": (256, 128),
    "anim_ch3_vine_archer_8f.png": (192, 96),
    "anim_ch3_mushroom_8f.png": (192, 96),
    "anim_ch3_beetle_8f.png": (192, 96),
    "anim_ch3_spore_bat_8f.png": (192, 96),
    "anim_ch3_moss_slime_8f.png": (192, 96),
    "anim_ch3_root_crawler_8f.png": (192, 96),
    "sheet_victory_panel.png": (480, 270),
    "anim_oldman_death_4f.png": (128, 128),
}


def check_textures() -> None:
    pngs = sorted(ROOT.rglob("*.png"))
    bad = 0
    for p in pngs:
        if ".godot" in p.parts:
            continue
        rel = p.relative_to(ROOT).as_posix()
        try:
            if p.stat().st_size == 0:
                fail(rel, "PNG rỗng 0 byte")
                bad += 1
                continue
            with Image.open(p) as im:
                im.verify()
        except Exception as exc:
            fail(rel, f"PNG lỗi: {exc}")
            bad += 1
    global CHECKS
    CHECKS += 1
    print(f"[texture] đã kiểm tra {len(pngs)} PNG ({bad} lỗi)")
    for name, size in REQUIRED_SHEETS.items():
        path = ROOT / "assets" / "dark_sheets" / name
        if not path.exists():
            fail("assets/dark_sheets/" + name, "thiếu texture bắt buộc")
            continue
        try:
            with Image.open(path) as im:
                rgb = im.convert("RGBA")
                check(im.size == size, f"assets/dark_sheets/{name}", f"kích thước {im.size} != {size}")
                check(rgb.getbbox() is not None, f"assets/dark_sheets/{name}", "ảnh trống trong suốt")
        except Exception as exc:
            fail("assets/dark_sheets/" + name, f"không đọc được: {exc}")


# ---------- 3. Logic invariants ----------

def must_contain(rel: str, pattern: str, msg: str, flags: int = 0) -> None:
    txt = read_text(rel)
    check(re.search(pattern, txt, flags) is not None, rel, msg)


def check_invariants() -> None:
    c3 = "scripts/world/chapter3_spore_forest.gd"
    gs = "scripts/autoload/game_state.gd"
    must_contain(c3, r"cam\.limit_left\s*=\s*0\b", "Camera2D limit_left phải = 0")
    must_contain(c3, r"cam\.limit_right\s*=\s*(?:int\(WORLD_W\)|2160)(?=\s|$)", "Camera2D limit_right phải = 2160/WORLD_W")
    must_contain(c3, r"cam\.limit_top\s*=\s*0(?=\s|$)", "Camera2D limit_top phải = 0")
    must_contain(c3, r"cam\.limit_bottom\s*=\s*(?:int\(WORLD_H\)|270)(?=\s|$)", "Camera2D limit_bottom phải = 270/WORLD_H")
    must_contain(c3, r'add_to_group\("one_way_platform"\)', "bệ phải gắn group one_way_platform")
    must_contain(c3, r"one_way_collision\s*=\s*true", "bệ phải bật one_way_collision")
    must_contain(c3, r"_last_objective_text", "thiếu cache objective text")
    must_contain(c3, r"func _emit_objective_text\(", "thiếu helper _emit_objective_text")
    c3_txt = read_text(c3)
    for fn in ("_play_intro_cutscene", "_build_collisions_and_platforms", "_emit_objective_text"):
        check(re.search(r"func\s+" + fn + r"\s*\(", c3_txt) is not None, c3, f"thiếu hàm {fn}")
    check("bg_ch3_panorama_2160x270.png" in c3_txt, c3, "Ch3 phải dùng 1 dải panorama 8:1 bg_ch3_panorama_2160x270.png")
    check("const PLATFORMS: Array[Rect2]" in c3_txt, c3, "bệ phẳng phải khai báo PLATFORMS đo từ ảnh")
    check("const WORLD_W: float = 2160.0" in c3_txt, c3, "Ch3 panorama 8:1 phải rộng 2160")
    check("RectangleShape2D.new()" in c3_txt, c3, "sàn phải dùng RectangleShape2D")
    check(c3_txt.count("CollisionPolygon2D.new()") == 0, c3, "sàn không được dùng CollisionPolygon2D ghép từng mạch")
    check("Chapter3BossArena.tscn" in c3_txt, c3, "cổng phải chuyển sang scenes/Chapter3BossArena.tscn")
    check("cinematic_director" in c3_txt.lower() or "_cine" in c3_txt, c3, "Ch3 phải dùng cinematic_director")
    ba = "scripts/world/chapter3_boss_arena.gd"
    check((ROOT / ba).exists(), ba, "thiếu script đấu trường Boss Ch3")
    if (ROOT / ba).exists():
        bat = read_text(ba)
        must_contain(ba, r"bg_ch3_boss_arena_21x9\.png", "đấu trường Boss phải dùng bg_ch3_boss_arena_21x9.png")
        must_contain(ba, r"limit_right\s*=\s*int\(WORLD_W\)", "Camera2D đấu trường 0..630")
        must_contain(ba, r"anim_ch3_boss_void_treant_8f|BOSS_SCRIPT", "đấu trường phải dùng Boss Thần Mộc Hư Vô")
        must_contain(ba, r"Vector2\(90\.0,", "Player vào bên trái x~90")
        must_contain(ba, r"Vector2\(470\.0", "Boss bám rễ bên phải x~470")
        check("unlock_chapter(4)" in bat or "complete_chapter(3)" in bat, ba, "thắng Boss phải mở Chương 4")
    gs_txt = read_text(gs)
    check("const MIN_START_POTIONS: int = 3" in gs_txt, gs, "GameState phải có MIN_START_POTIONS = 3")
    check("func restore_stage_potions_for_retry(" in gs_txt, gs, "thiếu restore_stage_potions_for_retry (retry không mất bình)")

    pl = "scripts/player/player.gd"
    pl_txt = read_text(pl)
    must_contain(pl, r"const INPUT_BUFFER:\s*float\s*=\s*0\.12", "input buffer 0.12s")
    must_contain(pl, r"func _process\(_delta: float\)[\s\S]{0,900}?is_action_just_pressed\(\"jump\"\)", "phải bắt nút Nhảy ở _process")
    must_contain(pl, r"is_action_just_pressed\(\"attack\"\)", "phải bắt nút Chém ở _process")
    must_contain(pl, r"is_action_just_pressed\(\"parry\"\)", "phải bắt nút Parry ở _process")
    must_contain(pl, r"is_action_just_pressed\(\"potion\"\)", "phải bắt nút Uống thuốc ở _process")
    must_contain(pl, r"camera\.offset\s*=\s*_clamp_camera_offset\(", "camera shake phải clamp offset theo limit")
    must_contain(pl, r"func _clamp_camera_offset\(", "thiếu hàm _clamp_camera_offset")
    must_contain(pl, r"func _on_level_up\(", "thiếu hook lên cấp _on_level_up")
    must_contain(pl, r"level_up_triggered\.connect\(_on_level_up\)", "phải kết nối level_up_triggered")
    must_contain(pl, r"func _play_jump_squash\(", "thiếu _play_jump_squash")
    must_contain(pl, r"func _play_land_squash\(", "thiếu _play_land_squash")
    must_contain(pl, r"func _finish_dash_squash\(", "thiếu _finish_dash_squash")
    must_contain(pl, r"func _update_ground_shadow\(", "thiếu _update_ground_shadow")
    must_contain(pl, r"func _spawn_jump_streak\(", "thiếu _spawn_jump_streak")
    must_contain(pl, r"func _spawn_slash_trail\(", "thiếu _spawn_slash_trail")
    must_contain(pl, r"func _spawn_shock_ring\(", "thiếu _spawn_shock_ring")
    must_contain(pl, r"func _spawn_flash_dot\(", "thiếu _spawn_flash_dot")
    must_contain(pl, r"func _trigger_parry_vignette\(", "thiếu _trigger_parry_vignette")
    must_contain(pl, r"_parry_vignette\.visible\s*=\s*false", "parry vignette phải ẩn khi alpha <= 0.01")
    must_contain(pl, r"func _zoom_punch\(", "thiếu _zoom_punch")
    must_contain(pl, r"if GameState\.cutscene_active or _dead or _death_seq_started:\s*\n\s*return", "zoom punch phải tránh cutscene/death")
    must_contain(pl, r"Color\(0\.45,\s*0\.92,\s*1\.3,\s*0\.55\)", "afterimage xanh lam alpha 0.55")
    must_contain(pl, r"Vector2\(1\.25,\s*0\.80\)", "dash frame đầu scale (1.25, 0.80)")
    must_contain(pl, r"Vector2\(0\.84,\s*1\.22\)", "jump vươn (0.84, 1.22)")
    must_contain(pl, r"Vector2\(1\.22,\s*0\.78\)", "land bẹp (1.22, 0.78)")
    must_contain(pl, r"_white_flash_timer\s*=\s*0\.05", "dash chớp trắng 0.05s")
    must_contain(pl, r"_white_flash_timer\s*=\s*0\.06", "parry nháy trắng 0.06s")
    must_contain(pl, r"GameState\.hitstop\(0\.06\)", "parry hit-stop 0.06s")
    must_contain(pl, r"_zoom_punch\(1\.08,\s*0\.14\)", "parry zoom 1.08 trong 0.14s")
    must_contain(pl, r"_zoom_punch\(1\.04,\s*0\.12\)", "chém zoom punch 1.04 0.12s")
    must_contain(pl, r"\"PHẢN ĐÒN!\"", "text PHẢN ĐÒN! khi parry")
    must_contain(pl, r"flash_white", "parry phải nháy trắng attacker")
    must_contain(pl, r"GameState\.add_exp|func _on_level_up[\s\S]*?hp\s*=\s*mini", "hook level up phải hồi +HP")

    # take_damage: hp = 0 -> _emit_hud_stats() -> _start_death_sequence()
    m_td = re.search(r"func take_damage\([\s\S]*?(?=\nfunc )", pl_txt)
    check(m_td is not None, pl, "không tìm thấy take_damage")
    if m_td:
        td = m_td.group(0)
        m_die = re.search(r"if hp <= 0:[\s\S]*?_start_death_sequence\(\)", td)
        check(m_die is not None, pl, "take_damage phải gọi _start_death_sequence khi hp <= 0")
        if m_die:
            block = m_die.group(0)
            check(re.search(r"hp\s*=\s*0", block) is not None, pl, "take_damage phải ép hp = 0 trước khi chết")
            i_emit = block.find("_emit_hud_stats()")
            i_death = block.find("_start_death_sequence()")
            check(0 <= i_emit < i_death, pl, "take_damage phải gọi _emit_hud_stats() TRƯỚC _start_death_sequence()")
            check(re.search(r"hp\s*=\s*0[\s\S]*?_emit_hud_stats\(\)[\s\S]*?_start_death_sequence\(\)", block) is not None,
                  pl, "thứ tự hp=0 -> _emit_hud_stats -> _start_death_sequence sai")

    # parse_gdscript đã đảm bảo không trùng var / biến nghi chưa khai báo
    after = "scripts/player/afterimage.gd"
    must_contain(after, r"_max_life:\s*float\s*=\s*0\.16", "afterimage _max_life phải = 0.16")
    must_contain(after, r"_base_alpha:\s*float\s*=\s*0\.55", "afterimage alpha khởi đầu 0.55")

    hud = "scripts/ui/action_hud.gd"
    hud_txt = read_text(hud)
    must_contain(hud, r"\"VỀ TIỆM THUỐC\"", "thiếu nút VỀ TIỆM THUỐC")
    must_contain(hud, r"StyleBoxTexture\.new\(\)", "BtnGoShop phải dùng StyleBoxTexture")
    must_contain(hud, r"_victory_btn_normal_tex", "thiếu texture btn_normal từ sheet_victory_panel")
    must_contain(hud, r"_victory_btn_hover_tex", "thiếu texture btn_hover từ sheet_victory_panel")
    must_contain(hud, r"_slice_victory_region\(img,\s*0\.04,\s*0\.74,\s*0\.34,\s*0\.98\)", "slice btn_normal sai vùng")
    must_contain(hud, r"_slice_victory_region\(img,\s*0\.35,\s*0\.74,\s*0\.65,\s*0\.98\)", "slice btn_hover sai vùng")
    must_contain(hud, r"btn\.process_mode\s*=\s*Node\.PROCESS_MODE_ALWAYS", "BtnGoShop phải PROCESS_MODE_ALWAYS")
    check(hud_txt.count("PROCESS_MODE_ALWAYS") >= 4, hud, "cần PROCESS_MODE_ALWAYS cho 3 nút + overlay")
    must_contain(hud, r"retry_btn\.process_mode\s*=\s*Node\.PROCESS_MODE_ALWAYS", "retry_btn phải ALWAYS")
    must_contain(hud, r"end_menu_btn\.process_mode\s*=\s*Node\.PROCESS_MODE_ALWAYS", "end_menu_btn phải ALWAYS")
    must_contain(hud, r"add_theme_font_size_override\(\"font_size\",\s*11\)", "BtnGoShop font pixel 11")
    must_contain(hud, r"_cached_hp_text", "thiếu dirty-check HP text")
    must_contain(hud, r"_cached_en_text", "thiếu dirty-check EN text")
    must_contain(hud, r"_cached_potions", "thiếu dirty-check Bình máu")
    must_contain(hud, r"_cached_moli", "thiếu dirty-check Vàng/Moli")
    must_contain(hud, r"_cached_objective_text", "thiếu dirty-check objective text")
    must_contain(hud, r"vignette_rect\.visible\s*=\s*vig_alpha\s*>\s*0\.01", "vignette phải ẩn khi alpha <= 0.01")
    must_contain(hud, r"flash_rect\.visible\s*=\s*true", "screen flash phải bật visible khi flash")
    must_contain(hud, r"flash_rect\.visible\s*=\s*false", "screen flash phải ẩn khi xong")
    must_contain(hud, r"GameState\.exp_changed\.connect\(_on_exp_changed\)", "phải kết nối exp_changed")
    must_contain(hud, r"GameState\.level_up_triggered\.connect\(_on_level_up\)", "phải kết nối level_up_triggered")
    must_contain(hud, r"\"LÊN CẤP!\"", "thiếu chữ LÊN CẤP!")
    must_contain(hud, r"CPUParticles2D\.new\(\)", "hiệu ứng lên cấp cần đốm sáng CPUParticles2D")
    must_contain(hud, r"func _setup_exp_bar\(", "thiếu thanh EXP")

    gs = "scripts/autoload/game_state.gd"
    must_contain(gs, r"signal exp_changed\(", "game_state thiếu signal exp_changed")
    must_contain(gs, r"signal level_up_triggered\(", "game_state thiếu signal level_up_triggered")
    must_contain(gs, r"func add_exp\(", "game_state thiếu add_exp")
    must_contain(gs, r"func exp_to_next\(", "game_state thiếu exp_to_next")
    must_contain(gs, r"const MAX_SCORCH_DECALS:\s*int\s*=\s*12\b", "giới hạn tối đa 12 decal")
    must_contain(gs, r"_scorch_pool", "thiếu pool decal _scorch_pool")
    must_contain(gs, r"_sparks_pool", "thiếu pool tia lửa _sparks_pool")
    must_contain(gs, r"_text_pool", "thiếu pool chữ sát thương _text_pool")

    # 6 quái Chương 3
    enemies = {
        "scripts/enemies/ch3_vine_archer.gd": "anim_ch3_vine_archer_8f.png",
        "scripts/enemies/ch3_mushroom.gd": "anim_ch3_mushroom_8f.png",
        "scripts/enemies/ch3_beetle.gd": "anim_ch3_beetle_8f.png",
        "scripts/enemies/ch3_spore_bat.gd": "anim_ch3_spore_bat_8f.png",
        "scripts/enemies/ch3_moss_slime.gd": "anim_ch3_moss_slime_8f.png",
        "scripts/enemies/ch3_root_crawler.gd": "anim_ch3_root_crawler_8f.png",
    }
    base_enemy = "scripts/enemies/ch3_enemy_base.gd"
    base_txt = read_text(base_enemy)
    check("static var _sheet_cache" in base_txt, base_enemy, "thiếu cache static _sheet_cache")
    check("AtlasTexture.new()" in base_txt and "SpriteFrames.new()" in base_txt, base_enemy, "base phải dựng SpriteFrames từ AtlasTexture")
    check(re.search(r"for i in range\(8\)", base_txt) is not None, base_enemy, "base phải cắt đủ 8 frame (4x2)")
    check(re.search(r"Rect2\(\(i % 4\) \* 48,\s*\(i / 4\) \* 48,\s*48,\s*48\)", base_txt) is not None,
          base_enemy, "AtlasTexture phải cắt 48x48 (4x2)")
    for rel, sheet in enemies.items():
        own_txt = read_text(rel)
        check(sheet in own_txt, rel, f"phải dùng sheet {sheet}")
        check("ch3_enemy_base.gd" in own_txt, rel, "quái phải kế thừa ch3_enemy_base.gd")
        # Logic dùng chung nằm ở lớp cha: kiểm tra trên hợp của lớp con + lớp cha
        txt = own_txt + "\n" + base_txt
        check("SpriteFrames.new()" in txt and "AtlasTexture.new()" in txt, rel, "phải dựng SpriteFrames từ AtlasTexture")
        check(re.search(r"for i in range\(8\)", txt) is not None, rel, "phải cắt đủ 8 frame (4x2)")
        check(re.search(r"Rect2\(\(i % 4\) \* 48,\s*\(i / 4\) \* 48,\s*48,\s*48\)", txt) is not None,
              rel, "AtlasTexture phải cắt 48x48 (4x2)")
        check(re.search(r'add_frame\("move",\s*cells\[i\]\)|add_frame\("move",\s*cells\[0\]\)', txt) is not None,
              rel, "hàng trên cells 0..3 cho move")
        for nm, idx in (("warn", 4), ("windup", 5), ("strike", 6), ("recover", 7)):
            check(re.search(r'add_frame\("' + nm + r'",\s*cells\[' + str(idx) + r'\]\)', txt) is not None,
                  rel, f"frame {nm} phải là cells[{idx}]")
        check("GameState.add_exp(" in txt, rel, "quái phải cộng EXP khi chết")
        check(re.search(r"func flash_white\(", txt) is not None, rel, "thiếu flash_white cho parry")
        check("func take_damage(" in txt, rel, "thiếu take_damage")
        check(re.search(r"_flash_timer\s*=\s*0\.06", txt) is not None, rel, "nháy trắng 0.06s khi trúng đòn")
        check("scale.x" in txt and "1.18" in txt and "0.82" in txt, rel, "bẹp scale (1.18, 0.82) khi trúng đòn")
    ar = read_text("scripts/enemies/ch3_vine_archer.gd") + "\n" + base_txt
    for token, msg in (
        ("class ArrowShot", "thiếu inner class ArrowShot"),
        ("_arrow_pool", "thiếu pool mũi tên _arrow_pool"),
        ("RayCast2D", "Xạ Thủ phải dùng RayCast2D chống rơi mép"),
        ("_can_step", "thiếu kiểm tra mép _can_step"),
        ("RETREAT", "thiếu trạng thái lùi RETREAT"),
        ("REPOSITION", "thiếu trạng thái đổi vị trí REPOSITION"),
        ("_fire_arrow()", "thiếu _fire_arrow"),
        ("KEEP_MIN", "thiếu khoảng cách giữ KEEP_MIN"),
        ("KEEP_MAX", "thiếu khoảng cách giữ KEEP_MAX"),
        ("apply_stagger", "thiếu apply_stagger"),
    ):
        check(token in ar, "scripts/enemies/ch3_vine_archer.gd", msg)
    check(re.search(r'"strike"[\s\S]{0,160}_fire_arrow\(\)', ar) is not None or
          re.search(r'_play\("strike"\)[\s\S]{0,400}?_fire_arrow\(\)', ar) is not None,
          "scripts/enemies/ch3_vine_archer.gd", "tên phải bắn đúng lúc frame strike (6)")
    # scene chính chapter 3 không chứa node cấm
    for scene in ("scenes/player/Player.tscn", "scenes/ui/ActionHUD.tscn", "scenes/world/Chapter3SporeForest.tscn"):
        p = ROOT / scene
        if p.exists():
            t = p.read_text(encoding="utf-8", errors="replace")
            for bad in FORBIDDEN_NODES:
                check(bad not in t, scene, f"scene chứa node bị cấm {bad}")
    # HUD: BtnGoShop dùng cùng chiều cao với nút Victory (96x26)
    check(re.search(r"Vector2\(96,\s*26\)\s*if\s+not\s+is_pause_box\s+else\s+Vector2\(118,\s*25\)", hud_txt) is not None or
          re.search(r"Vector2\(118,\s*25\)\s+if\s+is_pause_box\s+else\s+Vector2\(96,\s*26\)", hud_txt) is not None,
          hud, "BtnGoShop phải cao 26 ở Victory (96x26) / 25 ở Pause (118x25)")


# ---------- 5. PNG asset audit (Chương 3) ----------

CH3_BG_MAIN = ["assets/dark_sheets/bg_ch3_panorama_2160x270.png"]
CH3_SHEETS_8F = [
    "assets/dark_sheets/anim_ch3_moss_slime_8f.png",
    "assets/dark_sheets/anim_ch3_mushroom_8f.png",
    "assets/dark_sheets/anim_ch3_beetle_8f.png",
    "assets/dark_sheets/anim_ch3_root_crawler_8f.png",
    "assets/dark_sheets/anim_ch3_vine_archer_8f.png",
    "assets/dark_sheets/anim_ch3_spore_bat_8f.png",
]
CH3_GROUND_SHEETS = set(CH3_SHEETS_8F) - {"assets/dark_sheets/anim_ch3_spore_bat_8f.png"}
CH3_FLY_SHEETS = {"assets/dark_sheets/anim_ch3_spore_bat_8f.png"}


def report(status: str, where: str, msg: str) -> None:
    global CHECKS
    CHECKS += 1
    tag = status.upper()
    print(f"{tag}: {where} — {msg}")
    if tag == "FAIL":
        ERRORS.append(f"{where}: {msg}")
    elif tag == "WARN":
        WARNINGS.append(f"{where}: {msg}")


def _luma(r: int, g: int, b: int) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _import_info_for_png(png_path: Path) -> tuple[Path | None, Path | None]:
    import_path = png_path.with_suffix(png_path.suffix + ".import")
    if not import_path.exists():
        return None, None
    txt = import_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(r'^path="(res://[^"]+\.ctex)"', txt, re.M)
    if not m:
        return import_path, None
    ctex = ROOT / m.group(1)[len("res://"):]
    return import_path, ctex


def _check_import_cache(png_path: Path, rel: str) -> None:
    import_path, ctex_path = _import_info_for_png(png_path)
    if import_path is None:
        report("WARN", rel, f"thiếu file .import ({png_path.name}.import) — Godot chưa import hoặc đã mất cache")
        return
    if ctex_path is None:
        report("WARN", rel, f".import tồn tại nhưng không đọc được path .ctex: {import_path.name}")
        return
    if not ctex_path.exists():
        report("WARN", rel, f"thiếu .ctex tương ứng ({ctex_path.relative_to(ROOT).as_posix()}) — cần reimport")
        return
    png_m = png_path.stat().st_mtime
    ctex_m = ctex_path.stat().st_mtime
    if png_m > ctex_m + 1e-3:
        report(
            "WARN",
            rel,
            f"PNG mới hơn .ctex ({png_path.name} mtime>{ctex_path.name}) — cần xóa .import và .ctex để Godot reimport",
        )
    else:
        report("PASS", rel, f"cache import đồng bộ (.import + {ctex_path.name})")


def _check_bg_png(rel: str, expect_size: tuple[int, int] = (630, 270)) -> Image.Image | None:
    path = ROOT / rel
    if not path.exists():
        report("FAIL", rel, "thiếu file PNG")
        return None
    try:
        im = Image.open(path)
        im.load()
    except Exception as exc:
        report("FAIL", rel, f"không đọc được PNG: {exc}")
        return None
    if im.size == expect_size:
        report("PASS", rel, f"kích thước {im.size[0]}x{im.size[1]} đúng")
    else:
        report("FAIL", rel, f"kích thước {im.size[0]}x{im.size[1]} != {expect_size[0]}x{expect_size[1]}")
    _check_import_cache(path, rel)
    return im


def _check_sparkle_corner(im: Image.Image, rel: str, corner: int = 36) -> None:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    cw = min(corner, w)
    ch = min(corner, h)
    # vùng góc dưới phải
    x0, y0 = w - cw, h - ch
    # tham chiếu: dải bên trái và phía trên vùng góc (cùng kích thước nếu có)
    ref_vals: list[float] = []
    # dải trái của góc
    rx0 = max(0, x0 - cw)
    for y in range(y0, h):
        for x in range(rx0, x0):
            r, g, b, _a = rgba.getpixel((x, y))
            ref_vals.append(_luma(r, g, b))
    # dải trên của góc
    ry0 = max(0, y0 - ch)
    for y in range(ry0, y0):
        for x in range(x0, w):
            r, g, b, _a = rgba.getpixel((x, y))
            ref_vals.append(_luma(r, g, b))
    ref_mean = (sum(ref_vals) / len(ref_vals)) if ref_vals else 0.0
    bright: list[tuple[int, int, float]] = []
    max_luma = 0.0
    max_pos = (x0, y0)
    for y in range(y0, h):
        for x in range(x0, w):
            r, g, b, _a = rgba.getpixel((x, y))
            lv = _luma(r, g, b)
            if lv > max_luma:
                max_luma = lv
                max_pos = (x, y)
            # bất thường: sáng hơn nền tham chiếu rõ rệt và đủ sáng
            if lv > ref_mean + 55 and lv > 170:
                bright.append((x, y, lv))
    # gom cụm: cảnh báo nếu có cụm >= 2 pixel sáng bất thường
    if len(bright) >= 2:
        # lấy mẫu vài điểm để báo
        bright_sorted = sorted(bright, key=lambda t: (-t[2], t[1], t[0]))
        sample = ", ".join([f"({x},{y})L={lv:.0f}" for x, y, lv in bright_sorted[:4]])
        report(
            "WARN",
            rel,
            f"nghi cặn sparkle góc dưới phải ({len(bright)}px sáng; ref_mean={ref_mean:.1f}, max={max_luma:.1f}@{max_pos}) mẫu: {sample}",
        )
    else:
        report("PASS", rel, f"góc dưới phải {cw}x{ch} sạch (ref_mean={ref_mean:.1f}, max={max_luma:.1f}@{max_pos}, bright={len(bright)})")


def _check_sprite_sheet(rel: str) -> Image.Image | None:
    path = ROOT / rel
    if not path.exists():
        report("FAIL", rel, "thiếu file PNG")
        return None
    try:
        im = Image.open(path)
        im.load()
    except Exception as exc:
        report("FAIL", rel, f"không đọc được PNG: {exc}")
        return None
    if im.size == (192, 96):
        report("PASS", rel, "kích thước 192x96 đúng (4x2, ô 48x48)")
    else:
        report("FAIL", rel, f"kích thước {im.size[0]}x{im.size[1]} != 192x96")
    if im.mode == "RGBA":
        report("PASS", rel, "mode RGBA đúng")
    else:
        # vẫn kiểm tra alpha sau khi convert, nhưng cảnh báo mode gốc
        report("WARN", rel, f"mode gốc {im.mode} (kỳ vọng RGBA) — kiểm tra alpha trên bản convert")

    rgba = im.convert("RGBA")
    w, h = rgba.size
    total = w * h
    alpha0 = 0
    opaque255 = 0
    near_black_opaque = 0
    # vùng rìa 1px
    edge_black = 0
    edge_total = 0
    px = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                alpha0 += 1
            if a == 255:
                opaque255 += 1
                if r <= 8 and g <= 8 and b <= 8:
                    near_black_opaque += 1
            is_edge = x == 0 or y == 0 or x == w - 1 or y == h - 1
            if is_edge:
                edge_total += 1
                if a == 255 and r <= 8 and g <= 8 and b <= 8:
                    edge_black += 1
    alpha0_pct = alpha0 * 100.0 / total
    opaque_pct = opaque255 * 100.0 / total
    if alpha0 > 0:
        report("PASS", rel, f"có nền trong suốt thực sự: alpha==0 {alpha0_pct:.2f}% ({alpha0}/{total})")
    else:
        report("FAIL", rel, f"không có pixel alpha==0 nào (alpha==255 {opaque_pct:.2f}%) — thiếu nền trong suốt")
    if opaque_pct > 99.5 and alpha0 == 0:
        report("FAIL", rel, f"alpha==255 phủ gần kín ảnh ({opaque_pct:.2f}%)")
    elif opaque_pct > 98.0:
        report("WARN", rel, f"alpha==255 phủ rất nhiều ({opaque_pct:.2f}%), kiểm tra lại nền trong suốt")

    if near_black_opaque > 0:
        # ngưỡng nhỏ ở vùng rìa: cảnh báo nếu có
        if edge_black > 0:
            report("WARN", rel, f"rò nền đen đặc alpha==255 ở vùng rìa: edge={edge_black}/{edge_total}, tổng đen đặc={near_black_opaque}")
        else:
            report("WARN", rel, f"có pixel đen đặc alpha==255 (RGB<=8) bên trong: {near_black_opaque}px (không nằm ở viền 1px)")
    else:
        report("PASS", rel, "không phát hiện rò nền đen đặc (RGB<=8 & alpha==255)")

    _check_import_cache(path, rel)
    return rgba


def _check_baseline_ground(rel: str, rgba: Image.Image) -> None:
    px = rgba.load()
    w, h = rgba.size
    cell_w, cell_h = 48, 48
    cols, rows = 4, 2
    bottoms: list[int] = []
    empties: list[int] = []
    details: list[str] = []
    for row in range(rows):
        for col in range(cols):
            idx = row * cols + col
            ox, oy = col * cell_w, row * cell_h
            found_bottom: int | None = None
            for y in range(oy + cell_h - 1, oy - 1, -1):
                row_has = False
                for x in range(ox, ox + cell_w):
                    if px[x, y][3] > 16:
                        row_has = True
                        break
                if row_has:
                    found_bottom = y - oy
                    break
            if found_bottom is None:
                empties.append(idx)
                details.append(f"f{idx}:empty")
            else:
                bottoms.append(found_bottom)
                details.append(f"f{idx}:{found_bottom}")
    if empties:
        report("WARN", rel, f"có frame trống khi đo baseline: {empties} ({', '.join(details)})")
    if not bottoms:
        report("FAIL", rel, "không đo được baseline (mọi frame trống)")
        return
    bmin, bmax = min(bottoms), max(bottoms)
    spread = bmax - bmin
    # đáy ô là 47. lơ lửng quá xa đáy ô => bottom quá nhỏ
    floor_gap = (cell_h - 1) - bmax  # khoảng cách từ chân thấp nhất tới đáy ô
    min_gap = (cell_h - 1) - bmin
    if spread <= 2:
        report("PASS", rel, f"baseline chân ổn định (max-min={spread}px, bottoms={bmin}..{bmax}, gap_to_bottom={floor_gap}..{min_gap}) [{', '.join(details)}]")
    else:
        report("FAIL", rel, f"baseline chân lệch >2px (max-min={spread}px, bottoms={bmin}..{bmax}) [{', '.join(details)}]")
    # lơ lửng quá xa đáy ô: nếu frame thấp nhất vẫn cách đáy ô > 6px
    if bmax < (cell_h - 1 - 6):
        report("WARN", rel, f"sprite có vẻ lơ lửng xa đáy ô (bottom thấp nhất={bmax}, cách đáy ô={floor_gap}px) [{', '.join(details)}]")


def _check_baseline_fly(rel: str, rgba: Image.Image) -> None:
    px = rgba.load()
    w, h = rgba.size
    cell_w, cell_h = 48, 48
    cols, rows = 4, 2
    centers: list[float] = []
    tops: list[int] = []
    bottoms: list[int] = []
    details: list[str] = []
    edge_hits: list[str] = []
    for row in range(rows):
        for col in range(cols):
            idx = row * cols + col
            ox, oy = col * cell_w, row * cell_h
            ys: list[int] = []
            for y in range(oy, oy + cell_h):
                row_has_alpha = False
                for x in range(ox, ox + cell_w):
                    if px[x, y][3] > 16:
                        row_has_alpha = True
                        break
                if row_has_alpha:
                    ys.append(y - oy)
            if not ys:
                details.append(f"f{idx}:empty")
                continue
            t, b = min(ys), max(ys)
            c = (t + b) / 2.0
            tops.append(t)
            bottoms.append(b)
            centers.append(c)
            details.append(f"f{idx}:t{t}b{b}c{c:.1f}")
            if t <= 0:
                edge_hits.append(f"f{idx}:chạm mép trên (top={t})")
            if b >= cell_h - 1:
                edge_hits.append(f"f{idx}:chạm mép dưới (bottom={b})")
    if not centers:
        report("FAIL", rel, "không đo được tâm dọc (mọi frame trống)")
        return
    cmin, cmax = min(centers), max(centers)
    spread = cmax - cmin
    if spread <= 4.0:
        report("PASS", rel, f"tâm dọc ổn định (spread={spread:.1f}px, centers={cmin:.1f}..{cmax:.1f}) [{', '.join(details)}]")
    else:
        report("WARN", rel, f"tâm dọc lệch nhiều (spread={spread:.1f}px, centers={cmin:.1f}..{cmax:.1f}) [{', '.join(details)}]")
    if edge_hits:
        report("WARN", rel, f"frame bay chạm/sát mép ô: {'; '.join(edge_hits)}")
    else:
        report("PASS", rel, f"không chạm sát mép trên/dưới ô (tops={min(tops)}..{max(tops)}, bottoms={min(bottoms)}..{max(bottoms)})")


def _check_grid_sheet(rel: str, expect: tuple[int, int], cols: int, rows: int) -> None:
    path = ROOT / rel
    if not path.exists():
        report("FAIL", rel, "thiếu file PNG")
        return
    try:
        with Image.open(path) as im:
            im.load()
            size = im.size
            rgba = im.convert("RGBA")
    except Exception as exc:
        report("FAIL", rel, f"không đọc được PNG: {exc}")
        return
    if size != expect:
        report("FAIL", rel, f"kích thước {size[0]}x{size[1]} != {expect[0]}x{expect[1]}")
        return
    report("PASS", rel, f"kích thước {size[0]}x{size[1]} đúng ({cols}x{rows} ô {size[0]//cols}x{size[1]//rows})")
    cw, ch = size[0] // cols, size[1] // rows
    empty: list[int] = []
    for r in range(rows):
        for c in range(cols):
            idx = r * cols + c
            cell = rgba.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            if cell.getbbox() is None:
                empty.append(idx)
    if empty:
        report("WARN", rel, f"ô trống: {empty}")
    else:
        report("PASS", rel, f"đủ {cols * rows} ô có nội dung")
    alpha = rgba.getchannel("A").histogram()
    if alpha[0] > 0:
        report("PASS", rel, f"có nền trong suốt (alpha==0: {alpha[0]}px)")
    else:
        report("FAIL", rel, "không có pixel alpha==0 nào")
    _check_import_cache(path, rel)


def check_ch3_png_assets() -> None:
    print("\n[PNG/Ch3] Kiểm tra tài nguyên PNG Chương 3")
    # --- BG chính 4 seg ---
    for rel in CH3_BG_MAIN:
        im = _check_bg_png(rel, expect_size=(2160, 270))
        if im is not None:
            _check_sparkle_corner(im, rel, corner=36)
    im_arena = _check_bg_png("assets/dark_sheets/bg_ch3_boss_arena_21x9.png", expect_size=(630, 270))
    if im_arena is not None:
        _check_sparkle_corner(im_arena, "assets/dark_sheets/bg_ch3_boss_arena_21x9.png", corner=36)
    # 4 sheet 4x2 mới của gói Ch3 (mini-boss, boss chính, 2 bảng VFX)
    _check_grid_sheet("assets/dark_sheets/anim_ch3_miniboss_moss_guardian_8f.png", (384, 192), 4, 2)
    _check_grid_sheet("assets/dark_sheets/anim_ch3_boss_void_treant_8f.png", (448, 224), 4, 2)
    _check_grid_sheet("assets/dark_sheets/vfx_ch3_miniboss_skills_8f.png", (256, 128), 4, 2)
    _check_grid_sheet("assets/dark_sheets/vfx_ch3_boss_skills_8f.png", (256, 128), 4, 2)
    # --- BG phụ (dense/khác) cũng soi sparkle nếu có ---
    extra_bgs = sorted(
        p.relative_to(ROOT).as_posix()
        for p in (ROOT / "assets/dark_sheets").glob("bg_ch3_seg*_21x9.png")
        if p.relative_to(ROOT).as_posix() not in set(CH3_BG_MAIN)
    )
    for rel in extra_bgs:
        im = _check_bg_png(rel, expect_size=(630, 270))
        if im is not None:
            _check_sparkle_corner(im, rel, corner=36)

    # --- Sprite sheets 4x2 ---
    for rel in CH3_SHEETS_8F:
        rgba = _check_sprite_sheet(rel)
        if rgba is None:
            continue
        if rel in CH3_FLY_SHEETS:
            _check_baseline_fly(rel, rgba)
        else:
            _check_baseline_ground(rel, rgba)


# ---------- main ----------

BG_SEAM_LUMA_WARN = 12.0


def _mean_luma(im: Image.Image, x0: int, x1: int, y0: int = 20, y1: int = 250) -> float:
    px = im.load()
    acc = 0.0
    n = 0
    for y in range(y0, min(y1, im.height)):
        for x in range(max(0, x0), min(x1, im.width)):
            r, g, b = px[x, y][:3]
            acc += _luma(r, g, b)
            n += 1
    return acc / n if n else 0.0


def check_bg_seam_luma() -> None:
    print("\n[seam] Kiểm tra lệch luma tại ranh giới nối segment nền")
    seamless_rel = "assets/dark_sheets/bg_ch3_seamless_21x9.png"
    sp = ROOT / seamless_rel
    if sp.exists():
        sim = Image.open(sp).convert("RGB")
        if sim.size != (2520, 270):
            report("FAIL", seamless_rel, f"kích thước {sim.size} != (2520, 270)")
        for sx in (630, 1260, 1890):
            l = _mean_luma(sim, sx - 16, sx)
            r = _mean_luma(sim, sx, sx + 16)
            d = abs(l - r)
            if d > BG_SEAM_LUMA_WARN:
                report("WARN", seamless_rel, f"chênh luma tại x={sx}: Δ={d:.2f} > {BG_SEAM_LUMA_WARN} (cần blend lại)")
            else:
                report("PASS", seamless_rel, f"luma liền mạch tại x={sx} (Δ={d:.2f})")
    # Chung cho mọi màn nhiều segment: bg_<prefix>_segN_21x9 vs segN+1
    groups: dict[str, dict[int, Path]] = {}
    for p in (ROOT / "assets" / "dark_sheets").glob("bg_*seg*_21x9.png"):
        m = re.match(r"^bg_(.+)_seg(\d+)_21x9$", p.stem)
        if not m:
            continue
        groups.setdefault(m.group(1), {})[int(m.group(2))] = p
    for prefix, segs in sorted(groups.items()):
        ks = sorted(segs)
        for i in range(len(ks) - 1):
            a, b = segs[ks[i]], segs[ks[i + 1]]
            ia = Image.open(a).convert("RGB")
            ib = Image.open(b).convert("RGB")
            d = abs(_mean_luma(ia, ia.width - 16, ia.width) - _mean_luma(ib, 0, 16))
            rels = f"{a.name} ↔ {b.name}"
            if d > BG_SEAM_LUMA_WARN:
                report("WARN", rels, f"chênh luma biên {d:.2f} > {BG_SEAM_LUMA_WARN} — cần seamless blend/color match")
            else:
                report("PASS", rels, f"luma biên khớp (Δ={d:.2f})")


def main() -> int:
    autoloads = load_autoloads()
    print(f"[autoload] {sorted(autoloads)}")

    scan_res_refs()
    check_textures()
    check_ch3_png_assets()
    check_bg_seam_luma()

    gd_files = [p for p in sorted(ROOT.rglob("*.gd")) if ".godot" not in p.parts]
    gd_texts: dict[str, str] = {}
    for p in gd_files:
        rel = p.relative_to(ROOT).as_posix()
        gd_texts[rel] = p.read_text(encoding="utf-8", errors="replace")
    # Thu thập ký hiệu + quan hệ kế thừa để tránh báo nhầm biến thành viên lớp cha
    qsyms: dict[str, set[str]] = {}
    qext: dict[str, str] = {}
    class_to_rel: dict[str, str] = {}
    for rel, txt in gd_texts.items():
        sy, ex = quick_symbols(txt)
        qsyms[rel] = sy
        qext[rel] = ex
        cm = re.search(r"^class_name\s+([A-Za-z_]\w*)", txt, re.M)
        if cm:
            class_to_rel[cm.group(1)] = rel

    def inherited_symbols(rel: str, seen: set[str] | None = None) -> set[str]:
        seen = seen or set()
        if rel in seen:
            return set()
        seen.add(rel)
        ex = qext.get(rel, "")
        base_rel = ""
        if ex.startswith("res://"):
            base_rel = ex[len("res://"):]
        elif ex in class_to_rel:
            base_rel = class_to_rel[ex]
        if base_rel and base_rel in qsyms:
            return set(qsyms[base_rel]) | inherited_symbols(base_rel, seen)
        return set()

    for rel, txt in gd_texts.items():
        parse_gdscript(rel, txt, autoloads, inherited_symbols(rel))
    print(f"[gdscript] đã phân tích {len(gd_files)} file")

    for ext in (".tscn", ".tres"):
        for p in sorted(ROOT.rglob("*" + ext)):
            if ".godot" in p.parts:
                continue
            rel = p.relative_to(ROOT).as_posix()
            for li, line in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
                s = line.strip()
                if s.startswith(";") or s.startswith("#"):
                    continue
                for bad in FORBIDDEN_NODES:
                    if re.search(r"\b" + bad + r"\b", s):
                        fail(f"{rel}:{li}", f"dùng node bị cấm {bad}")

    check_invariants()

    print(f"\nTổng kiểm tra: {CHECKS} | Lỗi: {len(ERRORS)} | Cảnh báo: {len(WARNINGS)}")
    if ERRORS:
        print("\n--- LỖI ---")
        for e in ERRORS:
            print("  FAIL", e)
    if WARNINGS:
        print("\n--- CẢNH BÁO ---")
        for w in WARNINGS:
            print("  WARN", w)
    if not ERRORS:
        print("PASS: toàn bộ kiểm tra tĩnh đạt.")
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
