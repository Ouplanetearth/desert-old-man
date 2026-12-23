#!/usr/bin/env python3
"""
Extract 5 new master sheets from assets/dark_sheets/ using Image.NEAREST ONLY,
outer-border BFS flood-fill #000000 removal, and exact alpha-reverse removal of
the Gemini 4-point star watermark at (1200..1247, 612..659).

Outputs:
- assets/pixel16/sprites/chest_anim_8f.png + frames/chest_frames.tres (8 frames)
- assets/pixel16/sprites/skeleton_archer_12f.png + frames/archer_frames.tres (12 frames)
- assets/pixel16/sprites/kuisar_attacks_12f.png + frames/kuisar_frames.tres (12 frames + idle from kuisar_anim_12f)
- assets/pixel16/sprites/stone_guard_6f.png + frames/stone_guard_frames.tres (6 frames)
- assets/pixel16/sprites/fire_bat_6f.png + frames/fire_bat_frames.tres (6 frames)
- assets/pixel16/env/plat_*.png (7 architectural one-way platforms)
"""
import os
from collections import deque
from PIL import Image

ROOT = "/sdcard/dom-godot4"
DARK = os.path.join(ROOT, "assets/dark_sheets")
OUT_SPR = os.path.join(ROOT, "assets/pixel16/sprites")
OUT_ENV = os.path.join(ROOT, "assets/pixel16/env")
OUT_FR = os.path.join(ROOT, "assets/pixel16/frames")

for d in (OUT_SPR, OUT_ENV, OUT_FR):
    os.makedirs(d, exist_ok=True)


def build_watermark_mask():
    """Extract exact white-alpha map of the Gemini 4-point star from sheet_dungeon_platforms.png."""
    im = Image.open(os.path.join(DARK, "sheet_dungeon_platforms.png")).convert("RGB")
    px = im.load()
    mask = {}
    for y in range(606, 665):
        for x in range(1194, 1254):
            r, g, b = px[x, y]
            v = max(r, g, b)
            if v >= 12:
                # Neutral gray star watermark over pure black
                if abs(r - g) <= 4 and abs(g - b) <= 4:
                    mask[(x, y)] = (r + g + b) / 3.0
    print(f"Watermark mask extracted: {len(mask)} px")
    return mask


def remove_watermark(im: Image.Image, wm_mask: dict) -> Image.Image:
    """Mathematically reverse white-alpha Gemini star overlay: orig = (obs - s) / (1 - s/255)."""
    out = im.copy().convert("RGB")
    px = out.load()
    for (x, y), s in wm_mask.items():
        if s <= 0.0:
            continue
        alpha = min(0.95, s / 255.0)
        inv = 1.0 - alpha
        r, g, b = px[x, y]
        nr = int(round(max(0.0, min(255.0, (r - s) / inv))))
        ng = int(round(max(0.0, min(255.0, (g - s) / inv))))
        nb = int(round(max(0.0, min(255.0, (b - s) / inv))))
        # Clamp tiny JPEG residual halo where star sat on pure black background
        if max(nr, ng, nb) <= 18:
            nr = ng = nb = 0
        px[x, y] = (nr, ng, nb)
    return out


def flood_remove_bg(im: Image.Image, thr: int = 20) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    q = deque()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, _ = px[x, y]
        return r <= thr and g <= thr and b <= thr

    for x in range(w):
        if is_bg(x, 0):
            vis[x] = 1
            q.append((x, 0))
        if is_bg(x, h - 1):
            idx = (h - 1) * w + x
            if not vis[idx]:
                vis[idx] = 1
                q.append((x, h - 1))
    for y in range(h):
        if is_bg(0, y):
            idx = y * w
            if not vis[idx]:
                vis[idx] = 1
                q.append((0, y))
        if is_bg(w - 1, y):
            idx = y * w + (w - 1)
            if not vis[idx]:
                vis[idx] = 1
                q.append((w - 1, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not vis[idx] and is_bg(nx, ny):
                    vis[idx] = 1
                    q.append((nx, ny))
    return rgba


def remove_enclosed_black_pockets(rgba: Image.Image, thr: int = 12, min_area: int = 50) -> Image.Image:
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if vis[idx]:
                continue
            r, g, b, a = px[x, y]
            if a == 0 or max(r, g, b) > thr:
                continue
            q = deque([(x, y)])
            vis[idx] = 1
            comp = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ii = ny * w + nx
                        if not vis[ii]:
                            nr, ng, nb, na = px[nx, ny]
                            if na > 0 and max(nr, ng, nb) <= thr:
                                vis[ii] = 1
                                q.append((nx, ny))
                                comp.append((nx, ny))
            if len(comp) >= min_area:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return rgba


def remove_specks(rgba: Image.Image, min_area: int = 8) -> Image.Image:
    """Remove tiny stray compression specks isolated in transparent space."""
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if vis[idx] or px[x, y][3] == 0:
                continue
            q = deque([(x, y)])
            vis[idx] = 1
            comp = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ii = ny * w + nx
                        if not vis[ii] and px[nx, ny][3] > 0:
                            vis[ii] = 1
                            q.append((nx, ny))
                            comp.append((nx, ny))
            if len(comp) < min_area:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return rgba


def trim_alpha(im: Image.Image) -> Image.Image:
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def write_sprite_frames(name: str, tex_paths: list, frame_defs: list, anims: list):
    """
    tex_paths: list of relative paths under res://assets/pixel16/sprites/
    frame_defs: list of (tex_idx, x, y, w, h)
    anims: list of (anim_name, [frame_indices], speed, loop)
    """
    out_p = os.path.join(OUT_FR, f"{name}.tres")
    load_steps = 1 + len(tex_paths) + len(frame_defs)
    lines = [f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]', '']
    for i, tp in enumerate(tex_paths):
        lines.append(f'[ext_resource type="Texture2D" path="res://assets/pixel16/sprites/{tp}" id="tex_{i}"]')
    lines.append('')
    for fi, (ti, x, y, w, h) in enumerate(frame_defs):
        lines += [
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{fi}"]',
            f'atlas = ExtResource("tex_{ti}")',
            f'region = Rect2({x}, {y}, {w}, {h})',
            '',
        ]
    lines.append('[resource]')
    anim_strs = []
    for aname, frames, speed, loop in anims:
        fr_list = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("AtlasTexture_{fi}")\n}}' for fi in frames
        )
        anim_strs.append(
            f'{{\n"frames": [{fr_list}],\n"loop": {"true" if loop else "false"},\n"name": &"{aname}",\n"speed": {speed}\n}}'
        )
    lines.append("animations = [" + ", ".join(anim_strs) + "]")
    with open(out_p, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"Saved frames/{name}.tres ({len(frame_defs)} frames, {len(anims)} anims)")


def make_strip_from_crops(crops: list, fw: int, fh: int, out_path: str, align_bottom: bool = True, pad: int = 2, scale_override: float = None):
    max_w = max(c.width for c in crops)
    max_h = max(c.height for c in crops)
    scale = scale_override if scale_override is not None else min((fw - pad) / max_w, (fh - pad) / max_h)

    strip = Image.new("RGBA", (fw * len(crops), fh), (0, 0, 0, 0))
    sizes = []
    for i, c in enumerate(crops):
        nw = max(1, min(fw, int(round(c.width * scale))))
        nh = max(1, min(fh, int(round(c.height * scale))))
        res = c.resize((nw, nh), Image.NEAREST)
        ox = i * fw + (fw - nw) // 2
        oy = (fh - nh) if align_bottom else (fh - nh) // 2
        strip.paste(res, (ox, oy), res)
        sizes.append((nw, nh))
    strip.save(out_path)
    print(f"Saved {os.path.basename(out_path)} {strip.size} fw={fw} fh={fh} scale={scale:.4f} sizes={sizes}")
    return scale


def extract_chest(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_chest_anim.png")), wm_mask)
    boxes = [
        # Row 0 (closed, shake, crack glow, lift sparks)
        (25, 100, 310, 355),
        (355, 100, 660, 355),
        (690, 100, 980, 355),
        (1025, 100, 1320, 355),
        # Row 1 (light rays, burst coins, spilling coins, overflowing gold)
        (25, 390, 320, 705),
        (360, 390, 655, 705),
        (680, 390, 1015, 705),
        (1030, 390, 1320, 705),
    ]
    crops = []
    for i, b in enumerate(boxes):
        rgba = flood_remove_bg(src.crop(b), thr=34 if i in (4, 5, 6, 7) else 20)
        # Convert soft dark-gold fade pixels strictly above the chest lid into clean semi-transparent glow
        if i in (3, 4, 5, 6, 7):
            px = rgba.load()
            w, h = rgba.size
            lid_top = int(h * 0.50)
            for y in range(lid_top):
                for x in range(w):
                    r, g, b_, a = px[x, y]
                    if a == 0:
                        continue
                    mx = max(r, g, b_)
                    # Dark glow halo (very warm/brown, low brightness) outside solid wood edges
                    if mx < 68 and r >= g and g >= b_ and (r - b_) > 6:
                        alpha = int(max(0, min(255, (mx - 22) * 5.2)))
                        px[x, y] = (r, g, b_, alpha)
        rgba = remove_specks(rgba, min_area=4 if i in (3, 5, 6, 7) else 10)
        crops.append(trim_alpha(rgba))
    # Keep chest base anchored consistently on bottom center (fw=56, fh=46 -> crisp pixel detail!)
    fw, fh = 56, 46
    # Normalize scale by frame 0 width so chest body does NOT shrink when coins burst upward!
    base_scale = 34.0 / crops[0].width  # closed chest is ~34px wide (matches hero scale ~28-32px tall nicely!)
    # Make sure tallest frame fits in fh
    max_h = max(c.height for c in crops)
    scale = min(base_scale, (fh - 2) / max_h)
    max_w = max(c.width for c in crops)
    scale = min(scale, (fw - 2) / max_w)
    make_strip_from_crops(crops, fw, fh, os.path.join(OUT_SPR, "chest_anim_8f.png"), align_bottom=True, scale_override=scale)
    frame_defs = [(0, i * fw, 0, fw, fh) for i in range(8)]
    write_sprite_frames(
        "chest_frames", ["chest_anim_8f.png"], frame_defs,
        [
            ("closed", [0], 2.0, True),
            ("open_anim", [0, 1, 2, 3, 4, 5, 6, 7], 6.5, False),
            ("opened", [7], 2.0, True),
        ]
    )


def extract_archer(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_archer_extended.png")), wm_mask)
    boxes = [
        # Row 0: idle, run1, run2, crouch, jump, fall
        (25, 100, 218, 370),
        (220, 100, 452, 370),
        (454, 100, 676, 370),
        (676, 100, 892, 370),
        (894, 100, 1114, 370),
        (1115, 100, 1335, 370),
        # Row 1: raise, nock, half draw, full draw glow, shoot recoil, hurt
        (20, 405, 215, 680),
        (230, 405, 450, 680),
        (455, 405, 674, 680),
        (676, 405, 900, 680),
        (900, 405, 1124, 680),
        (1124, 405, 1320, 680),
    ]
    crops = []
    for b in boxes:
        rgba = flood_remove_bg(src.crop(b), thr=18)
        rgba = remove_enclosed_black_pockets(rgba, thr=12, min_area=55)
        rgba = remove_specks(rgba, min_area=6)
        crops.append(trim_alpha(rgba))
    fw, fh = 48, 38
    make_strip_from_crops(crops, fw, fh, os.path.join(OUT_SPR, "skeleton_archer_12f.png"), align_bottom=True, pad=2)
    frame_defs = [(0, i * fw, 0, fw, fh) for i in range(12)]
    write_sprite_frames(
        "archer_frames", ["skeleton_archer_12f.png"], frame_defs,
        [
            ("idle", [0], 2.0, True),
            ("run", [1, 2], 8.0, True),
            ("walk", [1, 2], 6.0, True),
            ("crouch", [3], 6.0, False),
            ("jump", [4], 6.0, False),
            ("fall", [5], 6.0, False),
            ("aim_raise", [6], 6.0, False),
            ("aim_nock", [7], 6.0, False),
            ("aim_half", [8], 6.0, False),
            ("aim_full", [9], 6.0, False),
            ("aim", [6, 7, 8, 9], 8.0, False),
            ("shoot", [10], 8.0, False),
            ("hurt", [11], 8.0, False),
        ]
    )


def extract_boss_attacks(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_boss_attacks_hd.png")), wm_mask)
    boxes = [
        # Row 0 (Phase 1): raise, charge_red, cleave_down, slam_floor, dash_stance, dash_slash
        (20, 95, 215, 378),
        (220, 95, 430, 378),
        (450, 95, 675, 378),
        (680, 95, 903, 378),
        (903, 95, 1095, 378),
        (1098, 95, 1340, 378),
        # Row 1 (Phase 2): tentacle_gather, eye_flare, fire_wave, summon_pillar, stagger, crack_evaporate
        (35, 392, 225, 668),
        (232, 392, 438, 668),
        (440, 392, 695, 668),
        (705, 392, 875, 668),
        (898, 392, 1105, 668),
        (1125, 392, 1300, 668),
    ]
    crops = []
    for b in boxes:
        rgba = flood_remove_bg(src.crop(b), thr=18)
        rgba = remove_specks(rgba, min_area=6)
        crops.append(trim_alpha(rgba))
    fw, fh = 104, 96
    # Align P1 feet to bottom of frame (like kuisar_anim_12f), P2 centered nicely
    max_w = max(c.width for c in crops)
    max_h = max(c.height for c in crops)
    scale = min((fw - 4) / max_w, (fh - 4) / max_h)
    strip = Image.new("RGBA", (fw * 12, fh), (0, 0, 0, 0))
    sizes = []
    for i, c in enumerate(crops):
        nw = max(1, min(fw, int(round(c.width * scale))))
        nh = max(1, min(fh, int(round(c.height * scale))))
        res = c.resize((nw, nh), Image.NEAREST)
        ox = i * fw + (fw - nw) // 2
        oy = (fh - nh - 2) if i < 6 else (fh - nh) // 2
        strip.paste(res, (ox, oy), res)
        sizes.append((nw, nh))
    out_path = os.path.join(OUT_SPR, "kuisar_attacks_12f.png")
    strip.save(out_path)
    print(f"Saved kuisar_attacks_12f.png {strip.size} scale={scale:.4f} sizes={sizes}")

    # Combine idle/hurt frames from existing kuisar_anim_12f.png (tex_0) + all 12 new HD attack frames (tex_1)
    frame_defs = [
        # Old sheet (tex_0): P1 idle [0,1], P1 stagger [5], P2 idle [6,7]
        (0, 0, 0, 104, 96),       # 0: p1_idle_0
        (0, 104, 0, 104, 96),     # 1: p1_idle_1
        (0, 520, 0, 104, 96),     # 2: p1_stagger
        (0, 624, 0, 104, 96),     # 3: p2_idle_0
        (0, 728, 0, 104, 96),     # 4: p2_idle_1
    ]
    for i in range(12):
        frame_defs.append((1, i * fw, 0, fw, fh))  # 5..16 = new HD frames!

    write_sprite_frames(
        "kuisar_frames", ["kuisar_anim_12f.png", "kuisar_attacks_12f.png"], frame_defs,
        [
            ("p1_idle", [0, 1], 3.0, True),
            ("p1_raise", [5], 6.0, False),
            ("p1_charge", [6], 6.0, False),
            ("p1_telegraph", [5, 6], 4.5, False),
            ("p1_cleave", [7], 8.0, False),
            ("p1_slam", [8], 8.0, False),
            ("p1_dash_stance", [9], 6.0, False),
            ("p1_dash", [10], 8.0, False),
            ("p1_stagger", [2], 4.0, False),
            ("p2_idle", [3, 4], 3.5, True),
            ("p2_gather", [11], 6.0, False),
            ("p2_flare", [12], 6.0, False),
            ("p2_charge", [11, 12], 4.0, False),
            ("p2_wave", [13], 8.0, False),
            ("p2_slam", [14], 8.0, False),
            ("p2_stagger", [15], 5.0, False),
            ("p2_evaporate", [16], 4.0, False),
        ]
    )


def extract_melee_enemies(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_melee_enemies_anim.png")), wm_mask)

    # Stone Guard (Row 0: walk1, walk2, shield, raise_mace, charge_mace, slam_mace)
    guard_boxes = [
        (25, 75, 240, 370),
        (242, 75, 455, 370),
        (456, 75, 665, 370),
        (666, 75, 892, 370),   # col 3: erase col 4's upper mace spark corner (x>=880, y<180)
        (878, 75, 1085, 370),  # col 4: erase col 3's lower shield edge (x<888, y>=180)
        (1088, 75, 1332, 370),
    ]
    g_crops = []
    for i, b in enumerate(guard_boxes):
        sub = src.crop(b).copy()
        sp = sub.load()
        if i == 3:
            for y in range(sub.height):
                if b[1] + y < 180:
                    for x in range(sub.width):
                        if b[0] + x >= 880:
                            sp[x, y] = (0, 0, 0)
        elif i == 4:
            for y in range(sub.height):
                if b[1] + y >= 180:
                    for x in range(sub.width):
                        if b[0] + x < 888:
                            sp[x, y] = (0, 0, 0)
        rgba = flood_remove_bg(sub, thr=18)
        rgba = remove_specks(rgba, min_area=6)
        g_crops.append(trim_alpha(rgba))
    gfw, gfh = 56, 44
    make_strip_from_crops(g_crops, gfw, gfh, os.path.join(OUT_SPR, "stone_guard_6f.png"), align_bottom=True, pad=2)
    write_sprite_frames(
        "stone_guard_frames", ["stone_guard_6f.png"],
        [(0, i * gfw, 0, gfw, gfh) for i in range(6)],
        [
            ("walk", [0, 1], 5.0, True),
            ("shield", [2], 6.0, False),
            ("windup_raise", [3], 6.0, False),
            ("windup_charge", [4], 6.0, False),
            ("windup", [3, 4], 4.5, False),
            ("attack", [5], 8.0, False),
            ("hurt", [2], 6.0, False),
            ("stagger", [2], 6.0, False),
        ]
    )

    # Fire Bat (Row 1: flap1, flap2, tuck, fire_charge, dive_bite, ascend)
    bat_boxes = [
        (20, 415, 240, 660),
        (240, 415, 455, 660),
        (460, 415, 678, 660),
        (680, 415, 871, 660),
        (871, 415, 1105, 660),
        (1105, 415, 1308, 660),
    ]
    b_crops = []
    for b in bat_boxes:
        rgba = flood_remove_bg(src.crop(b), thr=18)
        rgba = remove_specks(rgba, min_area=5)
        b_crops.append(trim_alpha(rgba))
    bfw, bfh = 46, 34
    make_strip_from_crops(b_crops, bfw, bfh, os.path.join(OUT_SPR, "fire_bat_6f.png"), align_bottom=False, pad=2)
    write_sprite_frames(
        "fire_bat_frames", ["fire_bat_6f.png"],
        [(0, i * bfw, 0, bfw, bfh) for i in range(6)],
        [
            ("fly", [0, 1], 8.0, True),
            ("walk", [0, 1], 8.0, True),
            ("tuck", [2], 6.0, False),
            ("charge", [3], 8.0, False),
            ("dive", [4], 10.0, False),
            ("attack", [4], 10.0, False),
            ("ascend", [5], 7.0, False),
            ("hurt", [5], 8.0, False),
        ]
    )


def extract_platforms(wm_mask: dict):
    """Extract all 7 architectural platforms cleanly at crisp 16-bit dungeon scale."""
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_dungeon_platforms.png")), wm_mask)
    defs = [
        # (filename, crop_box, target_width_px)
        ("plat_arch_bridge.png",    (58, 114, 468, 392), 96),
        ("plat_chain_wood.png",     (488, 114, 778, 372), 68),
        ("plat_gothic_balcony.png", (804, 114, 1044, 390), 56),
        ("plat_broken_pillar.png",  (1072, 114, 1286, 392), 48),
        ("plat_step_block.png",     (180, 465, 345, 658), 38),
        ("plat_stone_stairs.png",   (430, 465, 804, 658), 88),
        ("plat_iron_scaffold.png",  (868, 465, 1162, 658), 66),
    ]
    for fn, box, tw in defs:
        rgba = flood_remove_bg(src.crop(box), thr=18)
        rgba = remove_enclosed_black_pockets(rgba, thr=12, min_area=90)
        rgba = remove_specks(rgba, min_area=8)
        rgba = trim_alpha(rgba)
        scale = tw / float(rgba.width)
        th = max(1, int(round(rgba.height * scale)))
        res = rgba.resize((tw, th), Image.NEAREST)
        out_p = os.path.join(OUT_ENV, fn)
        res.save(out_p)
        print(f"Saved env/{fn} {res.size} (scale={scale:.4f})")


def make_debug_preview():
    """Save clean contact sheet preview to TMPDIR for visual inspection."""
    tmp = os.environ.get("TMPDIR", "/data/user/0/ai.antigem/files/usr/tmp")
    sheet = Image.new("RGBA", (720, 420), (34, 30, 44, 255))
    y = 8
    for fn in ["chest_anim_8f.png", "skeleton_archer_12f.png", "stone_guard_6f.png", "fire_bat_6f.png"]:
        im = Image.open(os.path.join(OUT_SPR, fn)).convert("RGBA")
        # crop/scale down horizontally if wider than 700
        if im.width > 700:
            s = 700.0 / im.width
            im = im.resize((700, max(1, int(im.height * s))), Image.NEAREST)
        sheet.paste(im, (10, y), im)
        y += im.height + 10
    # Add platforms row
    x = 10
    for fn in ["plat_arch_bridge.png", "plat_chain_wood.png", "plat_gothic_balcony.png", "plat_broken_pillar.png", "plat_step_block.png", "plat_stone_stairs.png", "plat_iron_scaffold.png"]:
        im = Image.open(os.path.join(OUT_ENV, fn)).convert("RGBA")
        sheet.paste(im, (x, y), im)
        x += im.width + 8
    y += 80
    # Boss attacks row
    bm = Image.open(os.path.join(OUT_SPR, "kuisar_attacks_12f.png")).convert("RGBA")
    s = 700.0 / bm.width
    bm = bm.resize((700, max(1, int(bm.height * s))), Image.NEAREST)
    sheet.paste(bm, (10, y), bm)

    out_p = os.path.join(tmp, "v2_sheets_preview.png")
    sheet.save(out_p)
    print(f"Saved preview -> {out_p}")


if __name__ == "__main__":
    wm = build_watermark_mask()
    extract_chest(wm)
    extract_archer(wm)
    extract_boss_attacks(wm)
    extract_melee_enemies(wm)
    extract_platforms(wm)
    make_debug_preview()
    print("ALL V2 SHEETS EXTRACTED!")
