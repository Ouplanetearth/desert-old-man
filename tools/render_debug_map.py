#!/usr/bin/env python3
"""Render debug map overlay cho Chương 3 (Desert Old Man).

Đọc hình học/spawn từ:
  - scripts/world/chapter3_spore_forest.gd
  - scenes/Chapter3SporeForest.tscn
Ghép 4 nền 21:9 (630x270) thành 2520x270 và vẽ overlay:
  lưới 100px, nhãn X/Y, ranh giới đoạn, sàn + bệ one-way, spawn Player/quái/rương/mini-boss/boss.
Xuất thêm bản xếp dọc 4 đoạn (dễ soi trên điện thoại).
"""
from __future__ import annotations

import argparse
import glob
import math
import re
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFont
except Exception as exc:  # pragma: no cover
    print("FAIL: thiếu Pillow (PIL). Cài Pillow rồi chạy lại. Chi tiết:", exc)
    sys.exit(2)

ROOT = Path(__file__).resolve().parent.parent
GD_PATH = ROOT / "scripts/world/chapter3_spore_forest.gd"
TSCN_PATH = ROOT / "scenes/Chapter3SporeForest.tscn"


def _read(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def _parse_float_const(text: str, name: str, default: float) -> float:
    m = re.search(rf"\bconst\s+{re.escape(name)}\s*:\s*float\s*=\s*([0-9.]+)", text)
    return float(m.group(1)) if m else default


def _parse_float_array(text: str, name: str) -> list[float]:
    m = re.search(rf"\bconst\s+{re.escape(name)}\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    if not m:
        return []
    return [float(x) for x in re.findall(r"[-+]?\d+(?:\.\d+)?", m.group(1))]


def _parse_rect2_array(text: str, name: str) -> list[tuple[float, float, float, float]]:
    m = re.search(rf"\bconst\s+{re.escape(name)}\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    if not m:
        return []
    out = []
    for rm in re.finditer(r"Rect2\(([-+0-9.,\s]+)\)", m.group(1)):
        nums = [float(x) for x in re.findall(r"[-+]?\d+(?:\.\d+)?", rm.group(1))]
        if len(nums) == 4:
            out.append((nums[0], nums[1], nums[2], nums[3]))
    return out


def _parse_string_array(text: str, name: str) -> list[str]:
    m = re.search(rf"\bconst\s+{re.escape(name)}\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    if not m:
        return []
    return re.findall(r'"(res://[^"]+)"', m.group(1))


def _parse_vector2_array_block(block: str, floor_ys: list[float] | None = None) -> list[tuple[float, float]]:
    out: list[tuple[float, float]] = []
    for m in re.finditer(r"Vector2\(([-+]?\d+(?:\.\d+)?)\s*,\s*([^)]+?)\)", block):
        x = float(m.group(1))
        yraw = m.group(2).strip()
        ym = re.match(r"FLOOR_YS\[(\d+)\]", yraw)
        if ym and floor_ys is not None:
            idx = int(ym.group(1))
            y = float(floor_ys[idx]) if 0 <= idx < len(floor_ys) else 0.0
        else:
            try:
                y = float(yraw)
            except Exception:
                continue
        out.append((x, y))
    return out


def _parse_chest_spots(text: str) -> list[tuple[float, float]]:
    m = re.search(r"\bconst\s+CHEST_SPOTS\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    return _parse_vector2_array_block(m.group(1)) if m else []


def _parse_spawn_groups(text: str, floor_ys: list[float] | None = None) -> list[dict]:
    """Parse _spawn_enemies() để lấy (loại, script, ground/fly, vị trí)."""
    m = re.search(r"func\s+_spawn_enemies\s*\(\)\s*->\s*void\s*:(.*?)(?=\nfunc\s|\Z)", text, re.S)
    if not m:
        return []
    body = m.group(1)
    groups: list[dict] = []
    # Mỗi vòng for ... in [Vector2(...), ...]: _spawn_ground_actor/_spawn_actor(SCRIPT, pos)
    for fm in re.finditer(
        r"for\s+pos\s+in\s*\[(.*?)\]:\s*\n\s*(_spawn_ground_actor|_spawn_actor)\(([^,]+),\s*pos\)",
        body,
        re.S,
    ):
        pts = _parse_vector2_array_block(fm.group(1), floor_ys)
        fn = fm.group(2)
        script_token = fm.group(3).strip()
        is_fly = fn == "_spawn_actor" and "BAT" in script_token.upper()
        # nhãn ngắn theo token
        label_map = {
            "BEETLE_SCRIPT": "beetle",
            "MUSHROOM_SCRIPT": "mushroom",
            "BAT_SCRIPT": "bat",
            "SLIME_SCRIPT": "slime",
            "CRAWLER_SCRIPT": "crawler",
            "ARCHER_SCRIPT": "archer",
        }
        label = label_map.get(script_token, script_token.replace("_SCRIPT", "").lower())
        groups.append({"label": label, "fly": is_fly, "points": pts, "script": script_token})
    return groups


def _parse_tscn_spawns(tscn_text: str) -> dict:
    out: dict[str, tuple[float, float]] = {}
    # [node name="Player" ...] \n position = Vector2(x, y)
    cur = None
    for line in tscn_text.splitlines():
        nm = re.match(r'\[node\s+name="([^"]+)"', line)
        if nm:
            cur = nm.group(1)
            continue
        pm = re.match(r"position\s*=\s*Vector2\(([-+0-9.]+),\s*([-+0-9.]+)\)", line.strip())
        if pm and cur in ("Player", "DogCompanion"):
            out[cur] = (float(pm.group(1)), float(pm.group(2)))
    return out


def _parse_boss_positions(text: str) -> dict:
    out: dict[str, tuple[float, float]] = {}
    # _golem.position = Vector2(1460.0, FLOOR_YS[2]) hoặc bia_pos Vector2(1460.0, 140.0)
    m = re.search(r'_golem\.position\s*=\s*Vector2\(([-+0-9.]+),\s*([^)]+)\)', text)
    if m:
        out["miniboss"] = (float(m.group(1)), _resolve_y_expr(m.group(2).strip(), text))
    m2 = re.search(r'_great_tree\.position\s*=\s*Vector2\(([-+0-9.]+),\s*([^)]+)\)', text)
    if m2:
        out["boss"] = (float(m2.group(1)), _resolve_y_expr(m2.group(2).strip(), text))
    # trigger lines
    mt = re.search(r"player\.global_position\.x\s*>=\s*([0-9.]+)", text)
    out["boss_trigger_x"] = float(mt.group(1)) if mt else None
    mg = re.search(r"mobs_left\s*<=\s*0\s+and\s+not\s+_miniboss_summon_started", text)
    out["miniboss_trigger"] = "mobs_left<=0" if mg else None
    return out


def _resolve_y_expr(expr: str, text: str) -> float:
    # FLOOR_YS[n] or numeric
    m = re.match(r"FLOOR_YS\[(\d+)\]", expr)
    if m:
        ys = _parse_float_array(text, "FLOOR_YS")
        idx = int(m.group(1))
        if 0 <= idx < len(ys):
            return ys[idx]
    try:
        return float(expr)
    except Exception:
        return 0.0


def _resolve_seg_paths(gd_text: str, seg_glob: str) -> list[Path]:
    # Ưu tiên SEG_PATHS trong .gd (đúng nguồn thật của scene)
    segs = _parse_string_array(gd_text, "SEG_PATHS")
    paths: list[Path] = []
    if segs:
        for s in segs:
            p = ROOT / s[len("res://"):]
            paths.append(p)
        return paths
    # Fallback: glob rồi chọn seg1..seg4 theo số thứ tự
    cand = [Path(p) for p in glob.glob(str(ROOT / seg_glob), recursive=True)]
    def seg_num(p: Path) -> int:
        m = re.search(r"seg(\d+)", p.name)
        return int(m.group(1)) if m else 999
    # ưu tiên file không có 'dense' trùng seg? giữ theo thứ tự seg1..4
    by_num: dict[int, Path] = {}
    for p in sorted(cand):
        n = seg_num(p)
        if n == 999:
            continue
        # ưu tiên bản không 'dense' và đúng pattern _21x9
        if n not in by_num:
            by_num[n] = p
        else:
            cur = by_num[n]
            # prefer non-dense
            if "dense" in cur.name and "dense" not in p.name:
                by_num[n] = p
    return [by_num[k] for k in sorted(by_num.keys()) if k in (1, 2, 3, 4)]


def _load_font(size: int = 11) -> ImageFont.ImageFont:
    for name in ("DejaVuSans.ttf", "Arial.ttf", "LiberationSans-Regular.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            continue
    return ImageFont.load_default()


def _draw_dashed_vline(draw: ImageDraw.ImageDraw, x: int, y0: int, y1: int, color, dash: int = 6, gap: int = 4, width: int = 1):
    y = y0
    on = True
    while y < y1:
        y2 = min(y + dash, y1) if on else min(y + gap, y1)
        if on:
            draw.line([(x, y), (x, y2)], fill=color, width=width)
        y = y2
        on = not on


def _draw_dashed_hline(draw: ImageDraw.ImageDraw, y: int, x0: int, x1: int, color, dash: int = 6, gap: int = 4, width: int = 1):
    x = x0
    on = True
    while x < x1:
        x2 = min(x + dash, x1) if on else min(x + gap, x1)
        if on:
            draw.line([(x, y), (x2, y)], fill=color, width=width)
        x = x2
        on = not on


def _label(draw: ImageDraw.ImageDraw, xy: tuple[float, float], text: str, fill, font, anchor: str = "la", bg=(0, 0, 0, 140)):
    x, y = xy
    # textbbox for background
    try:
        bbox = draw.textbbox((x, y), text, font=font, anchor=anchor)
        pad = 1
        draw.rectangle((bbox[0] - pad, bbox[1] - pad, bbox[2] + pad, bbox[3] + pad), fill=bg)
    except Exception:
        pass
    draw.text((x, y), text, fill=fill, font=font, anchor=anchor)


def _draw_marker(draw: ImageDraw.ImageDraw, x: float, y: float, kind: str, label: str, color, font):
    x, y = int(round(x)), int(round(y))
    r = 4
    if kind == "circle":
        draw.ellipse((x - r, y - r, x + r, y + r), outline=color, width=2)
        draw.line((x - r - 2, y, x + r + 2, y), fill=color, width=1)
        draw.line((x, y - r - 2, x, y + r + 2), fill=color, width=1)
    elif kind == "diamond":
        pts = [(x, y - r - 1), (x + r + 1, y), (x, y + r + 1), (x - r - 1, y)]
        draw.polygon(pts, outline=color)
        draw.line((x - 2, y, x + 2, y), fill=color)
        draw.line((x, y - 2, x, y + 2), fill=color)
    elif kind == "box":
        draw.rectangle((x - r, y - r, x + r, y + r), outline=color, width=2)
    elif kind == "triangle":
        pts = [(x, y - r - 1), (x + r + 1, y + r), (x - r - 1, y + r)]
        draw.polygon(pts, outline=color)
    else:  # cross
        draw.line((x - r, y - r, x + r, y + r), fill=color, width=2)
        draw.line((x - r, y + r, x + r, y - r), fill=color, width=2)
    _label(draw, (x + r + 3, y - r - 4), label, fill=color, font=font, anchor="la")


def render(out_path: Path, seg_glob: str) -> tuple[Path, Path, dict]:
    gd_text = _read(GD_PATH)
    tscn_text = _read(TSCN_PATH) if TSCN_PATH.exists() else ""

    world_w = int(_parse_float_const(gd_text, "WORLD_W", 2520))
    world_h = int(_parse_float_const(gd_text, "WORLD_H", 270))
    seg_w = int(_parse_float_const(gd_text, "SEG_W", 630))
    floor_ys = _parse_float_array(gd_text, "FLOOR_YS")
    platforms = _parse_rect2_array(gd_text, "PLATFORMS")
    seg_paths = _resolve_seg_paths(gd_text, seg_glob)
    chest_spots = _parse_chest_spots(gd_text)
    spawn_groups = _parse_spawn_groups(gd_text, floor_ys)
    tscn_spawns = _parse_tscn_spawns(tscn_text)
    boss_pos = _parse_boss_positions(gd_text)

    # --- ghép nền ---
    canvas = Image.new("RGBA", (world_w, world_h), (20, 24, 28, 255))
    missing_segs = []
    used_segs = []
    for i in range(4):
        x0 = i * seg_w
        seg_path = seg_paths[i] if i < len(seg_paths) else None
        if seg_path and seg_path.exists():
            with Image.open(seg_path) as im:
                seg = im.convert("RGBA")
            if seg.size != (seg_w, world_h):
                # resize an toàn nhưng cảnh báo
                print(f"WARN: kích thước seg {seg_path.name} = {seg.size}, kỳ vọng {(seg_w, world_h)} -> resize")
                seg = seg.resize((seg_w, world_h), Image.NEAREST)
            canvas.paste(seg, (x0, 0))
            used_segs.append(seg_path.name)
        else:
            missing_segs.append(str(seg_path) if seg_path else f"seg{i+1}")
            # nền fallback để vẫn thấy overlay
            d = ImageDraw.Draw(canvas)
            d.rectangle((x0, 0, x0 + seg_w, world_h), fill=(35, 35, 45, 255), outline=(120, 80, 80, 255))
            d.line((x0, 0, x0 + seg_w, world_h), fill=(120, 80, 80, 255))
            d.line((x0 + seg_w, 0, x0, world_h), fill=(120, 80, 80, 255))

    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    font = _load_font(11)
    font_small = _load_font(10)

    # --- lưới 100px ---
    grid_color = (255, 255, 255, 35)
    for x in range(0, world_w + 1, 100):
        draw.line([(x, 0), (x, world_h)], fill=grid_color, width=1)
    for y in range(0, world_h + 1, 100):
        draw.line([(0, y), (world_w, y)], fill=grid_color, width=1)
    # lưới phụ 50px ngang mờ hơn
    grid2 = (255, 255, 255, 18)
    for y in range(50, world_h, 100):
        draw.line([(0, y), (world_w, y)], fill=grid2, width=1)

    # --- ranh giới đoạn ---
    boundary_color = (255, 230, 80, 210)
    for bx in (seg_w, seg_w * 2, seg_w * 3):
        _draw_dashed_vline(draw, bx, 0, world_h, boundary_color, dash=6, gap=4, width=1)
        _label(draw, (bx + 2, 2), f"x={bx}", fill=(255, 240, 120, 255), font=font, anchor="la")

    # --- nhãn trục ---
    for x in range(0, world_w + 1, 200):
        _label(draw, (x + 2, 1), str(x), fill=(255, 255, 255, 200), font=font_small, anchor="la")
    for y in range(0, world_h + 1, 50):
        _label(draw, (2, y + 1), str(y), fill=(255, 255, 255, 200), font=font_small, anchor="la")

    # --- sàn chính (theo FLOOR_YS từng mạch) ---
    floor_color = (80, 255, 120, 220)
    for i, fy in enumerate(floor_ys):
        x0 = i * seg_w
        x1 = (i + 1) * seg_w
        draw.line([(x0, int(round(fy))), (x1, int(round(fy)))], fill=floor_color, width=2)
        _label(draw, (x0 + 4, int(round(fy)) - 12), f"floor seg{i+1} y={int(fy)}", fill=floor_color, font=font_small, anchor="la")
    # dốc nối ẩn (đúng logic code): 618->642 giữa seg1-2, 1248->1272 seg2-3, bậc 1890 seg3-4
    if len(floor_ys) >= 4:
        ramps = [
            ((618, floor_ys[0]), (642, floor_ys[1])),
            ((1248, floor_ys[1]), (1272, floor_ys[2])),
            ((1890, floor_ys[2]), (1890, floor_ys[3])),
        ]
        for (xA, yA), (xB, yB) in ramps:
            draw.line([(int(xA), int(yA)), (int(xB), int(yB))], fill=(120, 255, 180, 220), width=2)

    # --- bệ one-way ---
    plat_color = (80, 230, 255, 230)
    plat_fill = (40, 160, 200, 60)
    for idx, (px, py, pw, ph) in enumerate(platforms):
        x0, y0, x1, y1 = int(round(px)), int(round(py)), int(round(px + pw)), int(round(py + ph))
        draw.rectangle((x0, y0, x1, y1), outline=plat_color, fill=plat_fill, width=2)
        # mép trên nổi bật
        draw.line([(x0, y0), (x1, y0)], fill=(120, 255, 255, 255), width=2)
        label = f"{int(px)}..{int(px + pw)}@{int(py)}"
        _label(draw, (x0 + 2, y0 - 12), f"#{idx+1} {label}", fill=(120, 255, 255, 255), font=font_small, anchor="la")

    # --- mép map/camera ---
    cam_color = (255, 120, 120, 180)
    draw.rectangle((0, 0, world_w - 1, world_h - 1), outline=cam_color, width=1)
    _label(draw, (world_w - 4, world_h - 12), f"map {world_w}x{world_h} cam 0..{world_w}", fill=cam_color, font=font_small, anchor="ra")

    # --- spawn player/dog ---
    spawn_counts: dict[str, int] = {}
    def bump(k: str, n: int = 1):
        spawn_counts[k] = spawn_counts.get(k, 0) + n

    if "Player" in tscn_spawns:
        x, y = tscn_spawns["Player"]
        _draw_marker(draw, x, y, "circle", "Player", (80, 255, 120, 255), font)
        bump("player")
    if "DogCompanion" in tscn_spawns:
        x, y = tscn_spawns["DogCompanion"]
        _draw_marker(draw, x, y, "circle", "Dog", (180, 255, 180, 255), font)
        bump("dog")

    # --- quái thường ---
    mob_colors_ground = {
        "beetle": (255, 170, 60, 255),
        "mushroom": (255, 120, 200, 255),
        "slime": (120, 255, 120, 255),
        "crawler": (200, 160, 255, 255),
        "archer": (255, 220, 90, 255),
    }
    for g in spawn_groups:
        label = g["label"]
        fly = g["fly"]
        for (x, y) in g["points"]:
            if fly:
                color = (120, 220, 255, 255)
                _draw_marker(draw, x, y, "diamond", f"{label}(fly)", color, font_small)
                bump("mob_fly")
            else:
                color = mob_colors_ground.get(label, (255, 200, 120, 255))
                _draw_marker(draw, x, y, "box", label, color, font_small)
                bump("mob_ground")
            bump("mobs_total")

    # --- rương thuốc ---
    for i, (x, y) in enumerate(chest_spots):
        _draw_marker(draw, x, y, "triangle", f"chest{i+1}", (255, 240, 90, 255), font_small)
        bump("chest")

    # --- mini-boss / boss ---
    if "miniboss" in boss_pos:
        x, y = boss_pos["miniboss"]
        _draw_marker(draw, x, y, "diamond", "MiniBoss Golem", (255, 90, 90, 255), font)
        # marker chân (y là floor top)
        draw.line([(int(x) - 10, int(y)), (int(x) + 10, int(y))], fill=(255, 90, 90, 255), width=2)
        bump("miniboss")
    if "boss" in boss_pos:
        x, y = boss_pos["boss"]
        _draw_marker(draw, x, y, "diamond", "Boss GreatTree", (255, 80, 255, 255), font)
        draw.line([(int(x) - 12, int(y)), (int(x) + 12, int(y))], fill=(255, 80, 255, 255), width=2)
        bump("boss")
    if boss_pos.get("boss_trigger_x"):
        tx = int(boss_pos["boss_trigger_x"])
        _draw_dashed_vline(draw, tx, 0, world_h, (255, 80, 255, 160), dash=4, gap=3, width=1)
        _label(draw, (tx + 2, world_h - 24), f"boss trigger x>={tx}", fill=(255, 120, 255, 255), font=font_small, anchor="la")

    # --- legend ---
    legend = [
        "LEGEND: xanh la=san/player  cyan=be one-way  vang=ranh seg/chest",
        "do=mini-boss  tim=boss/trigger  cam/be/vang/...=quai dat  xanh nhat=bat bay",
    ]
    for i, line in enumerate(legend):
        _label(draw, (4, world_h - 24 + i * 11), line, fill=(255, 255, 255, 220), font=font_small, anchor="la")

    merged = Image.alpha_composite(canvas, overlay).convert("RGB")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    merged.save(out_path)

    # --- bản xếp dọc 4 hàng (dễ xem trên điện thoại) ---
    grid_path = out_path.with_name(out_path.stem + "_grid" + out_path.suffix)
    stacked = Image.new("RGB", (seg_w, world_h * 4), (18, 20, 24))
    for i in range(4):
        crop = merged.crop((i * seg_w, 0, (i + 1) * seg_w, world_h))
        stacked.paste(crop, (0, i * world_h))
        # nhãn seg
        d2 = ImageDraw.Draw(stacked)
        _label(d2, (4, i * world_h + 2), f"SEG {i+1} (x={i*seg_w}..{(i+1)*seg_w})", fill=(255, 240, 120, 255), font=font, anchor="la")
    stacked.save(grid_path)

    info = {
        "segments_used": used_segs,
        "missing_segments": missing_segs,
        "platforms": len(platforms),
        "spawn_counts": spawn_counts,
        "world": (world_w, world_h),
        "out": str(out_path),
        "out_grid": str(grid_path),
    }
    return out_path, grid_path, info


def main() -> int:
    ap = argparse.ArgumentParser(description="Render debug map overlay cho Chapter 3.")
    ap.add_argument("--out", default="tools/out/ch3_debug_map.png", help="Đường dẫn PNG xuất ra (mặc định: tools/out/ch3_debug_map.png)")
    ap.add_argument("--seg-glob", default="assets/dark_sheets/bg_ch3_seg*_21x9.png", help="Glob tìm ảnh nền seg (mặc định: assets/dark_sheets/bg_ch3_seg*_21x9.png)")
    args = ap.parse_args()

    out_path = (ROOT / args.out) if not Path(args.out).is_absolute() else Path(args.out)
    try:
        out_path_resolved, grid_path, info = render(out_path, args.seg_glob)
    except Exception as exc:
        print("FAIL:", exc)
        return 1

    print("=== render_debug_map ===")
    print(f"OUT: {out_path_resolved}")
    print(f"OUT_GRID: {grid_path}")
    print(f"WORLD: {info['world'][0]}x{info['world'][1]}")
    print(f"SEGMENTS_USED: {', '.join(info['segments_used']) if info['segments_used'] else '(none)'}")
    if info["missing_segments"]:
        print(f"MISSING_SEGMENTS: {', '.join(info['missing_segments'])}")
    print(f"PLATFORMS_DRAWN: {info['platforms']}")
    sc = info["spawn_counts"]
    print(
        "SPAWNS_DRAWN: "
        + f"player={sc.get('player',0)} dog={sc.get('dog',0)} "
        + f"mobs_total={sc.get('mobs_total',0)} (ground={sc.get('mob_ground',0)} fly={sc.get('mob_fly',0)}) "
        + f"chest={sc.get('chest',0)} miniboss={sc.get('miniboss',0)} boss={sc.get('boss',0)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
