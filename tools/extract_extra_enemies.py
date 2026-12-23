#!/usr/bin/env python3
"""
Extract 3 new enemies + red arrow from assets/dark_sheets/sheet_extra_enemies.png
and punch open Gothic window panes in bg_window_1.png / bg_window_2.png.
STRICT RULES:
- Image.NEAREST ONLY.
- Outer-border BFS flood-fill removing #000000 background.
- Skip Gemini star watermark at bottom-right of Row 2 Col 3.
"""
import os
from collections import deque
from PIL import Image

ROOT = "/sdcard/dom-godot4"
DARK = os.path.join(ROOT, "assets/dark_sheets")
OUT_SPR = os.path.join(ROOT, "assets/pixel16/sprites")
OUT_VFX = os.path.join(ROOT, "assets/pixel16/vfx")
OUT_ENV = os.path.join(ROOT, "assets/pixel16/env")
OUT_FR = os.path.join(ROOT, "assets/pixel16/frames")

for d in (OUT_SPR, OUT_VFX, OUT_ENV, OUT_FR):
    os.makedirs(d, exist_ok=True)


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


def trim_alpha(im: Image.Image) -> Image.Image:
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def remove_enclosed_black_pockets(rgba: Image.Image, thr: int = 12, min_area: int = 60) -> Image.Image:
    """Remove large enclosed pure-black pockets (e.g., space between bowstring and bow wood)."""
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


def make_strip(src: Image.Image, boxes, fw: int, fh: int, out_path: str, align_bottom: bool = True, pad: int = 2, clear_pockets: bool = False):
    crops = []
    for box in boxes:
        rgba = flood_remove_bg(src.crop(box), thr=20)
        if clear_pockets:
            rgba = remove_enclosed_black_pockets(rgba, thr=12, min_area=60)
        rgba = trim_alpha(rgba)
        crops.append(rgba)

    max_w = max(c.width for c in crops)
    max_h = max(c.height for c in crops)
    scale = min((fw - pad) / max_w, (fh - pad) / max_h)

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
    print(f"Saved {os.path.basename(out_path)} {strip.size} fw={fw} fh={fh} frame_sizes={sizes}")


def extract_extra_enemies():
    src = Image.open(os.path.join(DARK, "sheet_extra_enemies.png")).convert("RGB")
    # Erase Gemini diamond watermark at bottom-right of Row 2 Col 3
    px = src.load()
    for y in range(606, 668):
        for x in range(1196, 1258):
            r, g, b = px[x, y]
            # Watermark is low-saturation gray diamond sitting strictly outside the knight's shield/sparks
            if x >= 1199 or (abs(r - g) < 12 and abs(g - b) < 12 and r < 150):
                px[x, y] = (0, 0, 0)

    # Row 0: Skeleton Archer (idle, aim red warning, shoot, hurt)
    make_strip(
        src,
        [(164, 52, 366, 258), (420, 38, 660, 258), (690, 38, 956, 258), (976, 54, 1186, 258)],
        44, 36, os.path.join(OUT_SPR, "skeleton_archer_sheet.png"), align_bottom=True, pad=2, clear_pockets=True
    )
    # Row 1: Fire Bat (flap up, flap down, red dive, hurt)
    make_strip(
        src,
        [(144, 290, 366, 456), (428, 294, 634, 462), (710, 292, 902, 454), (974, 312, 1200, 454)],
        42, 30, os.path.join(OUT_SPR, "fire_bat_sheet.png"), align_bottom=False, pad=2
    )
    # Row 2: Stone Shield Guard (advance, shield block, hammer slam telegraph, shield break stagger)
    make_strip(
        src,
        [(140, 508, 364, 728), (410, 532, 646, 728), (668, 490, 932, 728), (954, 500, 1198, 728)],
        52, 42, os.path.join(OUT_SPR, "stone_guard_sheet.png"), align_bottom=True, pad=2
    )

    # Extract crisp glowing red arrow from Row 0 Col 1/2 (tip strictly from right of bow wood!)
    tip = flood_remove_bg(src.crop((896, 108, 952, 132)), thr=24)
    # Clean stray non-shaft pixels at far left (bow edge)
    tp = tip.load()
    for y in range(tip.height):
        for x in range(10):
            if y < 8 or y > 14:
                tp[x, y] = (0, 0, 0, 0)
    shaft = flood_remove_bg(src.crop((808, 115, 868, 123)), thr=24)
    sp = shaft.load()
    for y in range(shaft.height):
        for x in range(shaft.width):
            if y < 2 or y > 6:
                sp[x, y] = (0, 0, 0, 0)
    arrow_hi = Image.new("RGBA", (110, 24), (0, 0, 0, 0))
    arrow_hi.paste(shaft, (0, 8), shaft)
    arrow_hi.paste(tip, (54, 0), tip)
    # Brighten black outline inside the tip flame so it reads crisply on dark walls
    arrow_hi = trim_alpha(arrow_hi)
    s = 20.0 / max(1, arrow_hi.width)
    arrow = arrow_hi.resize((max(1, int(round(arrow_hi.width * s))), max(1, int(round(arrow_hi.height * s)))), Image.NEAREST)
    # Also remove any enclosed pure-black pixel sitting directly inside the flame tip
    ap = arrow.load()
    for y in range(arrow.height):
        for x in range(arrow.width):
            r, g, b, a = ap[x, y]
            if a > 0 and max(r, g, b) < 28:
                ap[x, y] = (0, 0, 0, 0)
    arrow.save(os.path.join(OUT_VFX, "arrow_red.png"))
    print(f"Saved arrow_red.png {arrow.size}")


def write_frames_tres(name: str, tex_file: str, fw: int, fh: int, anims: list):
    out_p = os.path.join(OUT_FR, f"{name}.tres")
    lines = [
        f'[gd_resource type="SpriteFrames" load_steps=6 format=3]',
        '',
        f'[ext_resource type="Texture2D" path="res://assets/pixel16/sprites/{tex_file}" id="1_tex"]',
        '',
    ]
    for i in range(4):
        lines += [
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{i}"]',
            'atlas = ExtResource("1_tex")',
            f'region = Rect2({i * fw}, 0, {fw}, {fh})',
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
    print(f"Saved {name}.tres")


def extract_gothic_window_openings():
    """Punch transparent glass pane inside bg_window_1/2 so storm sky & rain show strictly behind stone frame."""
    for idx in (1, 2):
        p = os.path.join(OUT_ENV, f"bg_window_{idx}.png")
        im = Image.open(p).convert("RGBA")
        w, h = im.size
        px = im.load()

        # Clean stray transparent/white gaps on rightmost border by copying neighbor brick pixel
        for y in range(h):
            r, g, b, a = px[w - 1, y]
            if a == 0 or (r > 180 and g > 180 and b > 180):
                px[w - 1, y] = px[w - 2, y]

        # Build opening mask strictly inside Gothic arch (x: 8..26, y: 14..52)
        # Glass pixels are cool/dark navy (low R, B >= R - 2, max <= 95) — stone frame is warm brown/gray (R > B + 8)
        mask = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        mpx = mask.load()
        vis = bytearray(w * h)
        q = deque()
        seed = (w // 2, h // 2)
        q.append(seed)
        vis[seed[1] * w + seed[0]] = 1

        def is_glass(x: int, y: int) -> bool:
            if not (7 <= x <= w - 8 and 13 <= y <= 53):
                return False
            r, g, b, a = px[x, y]
            if a == 0:
                return False
            # Dark navy/blue-slate glass (distinct from warm taupe stone arch R > B + 7)
            return (b >= r - 2) and (max(r, g, b) <= 95)

        while q:
            cx, cy = q.popleft()
            px[cx, cy] = (0, 0, 0, 0)
            mpx[cx, cy] = (205, 228, 255, 255)
            for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    ii = ny * w + nx
                    if not vis[ii] and is_glass(nx, ny):
                        vis[ii] = 1
                        q.append((nx, ny))

        # Punch any isolated tiny star specks trapped fully inside punched glass
        for y in range(15, 51):
            for x in range(10, w - 10):
                if px[x, y][3] > 0:
                    adj_open = sum(1 for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1), (x - 2, y), (x + 2, y)) if px[nx, ny][3] == 0)
                    if adj_open >= 5:
                        px[x, y] = (0, 0, 0, 0)
                        mpx[x, y] = (205, 228, 255, 255)

        out_frame = os.path.join(OUT_ENV, f"bg_window_{idx}_open.png")
        out_glow = os.path.join(OUT_ENV, f"bg_window_{idx}_glow.png")
        im.save(out_frame)
        mask.save(out_glow)
        # Count punched pixels
        punched = sum(1 for y in range(h) for x in range(w) if mpx[x, y][3] > 0)
        print(f"Saved bg_window_{idx}_open.png & glow mask (punched glass px={punched})")


def make_rain_pixel():
    # Crisp 1x4px pure light-blue-gray pixel rain streak for CPUParticles2D
    im = Image.new("RGBA", (1, 4), (0, 0, 0, 0))
    px = im.load()
    px[0, 0] = (155, 185, 215, 120)
    px[0, 1] = (182, 208, 232, 195)
    px[0, 2] = (205, 225, 245, 235)
    px[0, 3] = (225, 238, 252, 255)
    out_p = os.path.join(OUT_VFX, "rain_1x4.png")
    im.save(out_p)
    print("Saved rain_1x4.png (1x4)")


if __name__ == "__main__":
    extract_extra_enemies()
    write_frames_tres(
        "archer_frames", "skeleton_archer_sheet.png", 44, 36,
        [("idle", [0], 2.0, True), ("walk", [0], 2.0, True), ("aim", [1], 6.0, False), ("shoot", [2], 8.0, False), ("hurt", [3], 8.0, False)]
    )
    write_frames_tres(
        "fire_bat_frames", "fire_bat_sheet.png", 42, 30,
        [("fly", [0, 1], 8.0, True), ("walk", [0, 1], 8.0, True), ("dive", [2], 10.0, False), ("attack", [2], 10.0, False), ("hurt", [3], 8.0, False)]
    )
    write_frames_tres(
        "stone_guard_frames", "stone_guard_sheet.png", 52, 42,
        [("walk", [0], 4.0, True), ("shield", [1], 6.0, False), ("windup", [2], 6.0, False), ("attack", [2], 8.0, False), ("hurt", [3], 6.0, False), ("stagger", [3], 6.0, False)]
    )
    extract_gothic_window_openings()
    make_rain_pixel()
    print("ALL DONE.")
