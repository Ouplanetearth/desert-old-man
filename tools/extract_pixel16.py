#!/usr/bin/env python3
"""
Extract crisp Low-Res 16-bit Chunky Pixel Art assets from /sdcard/dom-godot4/assets/dark_sheets/
into /sdcard/dom-godot4/assets/pixel16/.

HARD RULES:
- Image.NEAREST ONLY (no BILINEAR/LANCZOS anywhere).
- Flood-fill black background removal from outer borders (preserves dark inner outlines).
- Never use concept_hormaruin.png as background or static paste.
- Keep VFX rows on pure #000000 black for CanvasItemMaterial(blend_mode = ADD) + HDR Bloom.
"""
import math
import os
from collections import deque
from PIL import Image, ImageDraw

SRC = "/sdcard/dom-godot4/assets/dark_sheets"
OUT = "/sdcard/dom-godot4/assets/pixel16"


def save(im: Image.Image, rel: str) -> None:
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p, "PNG")


def flood_remove_black(im: Image.Image, thresh: int = 22) -> Image.Image:
    """Remove outer connected black background via BFS flood-fill, keeping interior dark outlines."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    q = deque()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a == 0:
            return True
        return r <= thresh and g <= thresh and b <= thresh

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not vis[idx] and is_bg(x, y):
                vis[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not vis[idx] and is_bg(x, y):
                vis[idx] = 1
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not vis[idx] and is_bg(nx, ny):
                    vis[idx] = 1
                    q.append((nx, ny))
    return rgba


def trim_box(im: Image.Image, thresh: int = 20):
    w, h = im.size
    px = im.load()
    x0, y0, x1, y1 = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= thresh:
                if x < x0:
                    x0 = x
                if x > x1:
                    x1 = x
                if y < y0:
                    y0 = y
                if y > y1:
                    y1 = y
    if x1 < 0:
        return None
    return im.crop((x0, y0, x1 + 1, y1 + 1))


def clear_watermark(im: Image.Image, x_frac: float = 0.93, y_frac: float = 0.89) -> Image.Image:
    """Zero out bottom-right corner star watermark on source sheet."""
    c = im.copy()
    px = c.load()
    w, h = c.size
    x0 = int(w * x_frac)
    y0 = int(h * y_frac)
    bg = (0, 0, 0, 0) if c.mode == "RGBA" else (0, 0, 0)
    for y in range(y0, h):
        for x in range(x0, w):
            px[x, y] = bg
    return c


def fit_nearest_uniform(im: Image.Image, target_h: int, canvas: tuple[int, int], foot_y: int,
                        ref_h: int | None = None, max_w: int | None = None, center_y: bool = False) -> Image.Image:
    """Uniform Image.NEAREST scale preserving exact aspect ratio (NO stretching!)."""
    if im is None or im.width == 0 or im.height == 0:
        return Image.new("RGBA", canvas, (0, 0, 0, 0))
    scale = target_h / float(ref_h if ref_h else im.height)
    nw = max(1, int(round(im.width * scale)))
    nh = max(1, int(round(im.height * scale)))
    cap_w = max_w if max_w is not None else canvas[0]
    if nw > cap_w:
        f = cap_w / float(nw)
        nw = max(1, int(round(nw * f)))
        nh = max(1, int(round(nh * f)))
    if nh > canvas[1]:
        f = canvas[1] / float(nh)
        nw = max(1, int(round(nw * f)))
        nh = max(1, int(round(nh * f)))
    scaled = im.resize((nw, nh), Image.Resampling.NEAREST)
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    px = (canvas[0] - nw) // 2
    if center_y:
        py = (canvas[1] - nh) // 2
    else:
        py = max(0, min(canvas[1] - nh, foot_y - nh))
    out.alpha_composite(scaled, (px, py))
    return out


# ---------------------------------------------------------------------------
# 1. TILESET 16x16 (14 x 8 = 224 x 128)
# ---------------------------------------------------------------------------
def extract_tileset():
    print("1. Extracting tileset_ruins.png -> 16x16 atlas (NEAREST + flood-fill)...")
    sheet = clear_watermark(Image.open(os.path.join(SRC, "tileset_ruins.png")).convert("RGB"), 0.93, 0.89)
    # Exact detected cell bands from projection analysis
    row_ys = [
        (16, 174),
        (204, 364),
        (392, 552),
        (584, 742),
        (772, 930),
        (960, 1118),
        (1148, 1308),
        (1336, 1496),
    ]
    # 14 evenly spaced columns of 160px wide with stride 192px starting at x=16
    col_xs = [(16 + c * 192, 16 + c * 192 + 160) for c in range(14)]

    # Solid tiles that should stay opaque (no inner background punch-out)
    atlas = Image.new("RGBA", (14 * 16, 8 * 16), (0, 0, 0, 0))
    for r, (y0, y1) in enumerate(row_ys):
        for c, (x0, x1) in enumerate(col_xs):
            if r == 7 and c == 13:
                continue  # skip corner watermark slot
            cell = sheet.crop((x0, y0, min(sheet.width, x1), min(sheet.height, y1)))
            # Work at 48x48 nearest before flood-fill, then 16x16 nearest so outer black stays clean
            # Wait: flood-fill on 160x160 first? Doing on 64x64 NEAREST preserves 16-bit chunk sharpness cleanly & fast
            sm = cell.resize((64, 64), Image.Resampling.NEAREST)
            # Keep solid stone floor blocks (row 0 cols 0..7, 12..13 and row 1 cols 0..7, 12..13) opaque dark
            is_solid_bg = (r == 0 and (c <= 7 or c >= 12)) or (r == 1 and (c <= 7 or c >= 12))
            if not is_solid_bg:
                rgba = flood_remove_black(sm, thresh=22)
            else:
                rgba = sm.convert("RGBA")
            tile16 = rgba.resize((16, 16), Image.Resampling.NEAREST)
            # For gothic windows (row 2..3 cols 7..10) also punch dark interior black pane to transparent
            # so player sees the dithered night sky right through the gothic arches!
            if r in (2, 3) and 7 <= c <= 10:
                tp = tile16.load()
                for ty in range(16):
                    for tx in range(16):
                        rr, gg, bb, aa = tp[tx, ty]
                        if aa > 0 and rr <= 18 and gg <= 18 and bb <= 22:
                            tp[tx, ty] = (0, 0, 0, 0)
            atlas.paste(tile16, (c * 16, r * 16))

    # Also export a dark stone fill tile at (13, 7) strictly solid dark brick sampled from (12, 0)
    fill_src = atlas.crop((12 * 16, 0, 13 * 16, 16)).copy()
    fp = fill_src.load()
    for y in range(16):
        for x in range(16):
            rr, gg, bb, aa = fp[x, y]
            fp[x, y] = (max(10, int(rr * 0.55)), max(9, int(gg * 0.52)), max(12, int(bb * 0.58)), 255)
    atlas.paste(fill_src, (13 * 16, 7 * 16))

    # Check transparency of gothic arches row 2..3 cols 0..6 (punch pure black arch opening)
    for r in (2, 3):
        for c in range(7):
            sub = atlas.crop((c * 16, r * 16, (c + 1) * 16, (r + 1) * 16))
            sp = sub.load()
            for y in range(16):
                for x in range(16):
                    rr, gg, bb, aa = sp[x, y]
                    if aa > 0 and rr <= 12 and gg <= 12 and bb <= 14:
                        sp[x, y] = (0, 0, 0, 0)
            atlas.paste(sub, (c * 16, r * 16))

    save(atlas, "tiles/tileset_ruins_16.png")


# ---------------------------------------------------------------------------
# 2. CHARACTERS (Hero ~30px, Dog ~17px, Mummy ~28px, Scorpion ~25px)
# ---------------------------------------------------------------------------
def extract_characters():
    print("2. Extracting sheet_characters.png (NEAREST + flood-fill + bottom-center)...")
    raw = clear_watermark(Image.open(os.path.join(SRC, "sheet_characters.png")).convert("RGB"), 0.94, 0.89)

    def cut_char(box, thresh=20):
        x0, y0, x1, y1 = box
        cell = raw.crop((max(0, x0 - 8), max(0, y0 - 8), min(raw.width, x1 + 8), min(raw.height, y1 + 8)))
        # Work at half-res NEAREST for crisp flood-fill (keeps 1-2px chunky pixels untouched)
        sm = cell.resize((max(1, cell.width // 2), max(1, cell.height // 2)), Image.Resampling.NEAREST)
        rgba = flood_remove_black(sm, thresh=thresh)
        return trim_box(rgba, thresh=32)

    # Row 0: Hero idle (0), run (1..4), jump (5), dash (6)
    r0_boxes = [(116, 84, 344, 376), (400, 84, 620, 376), (724, 84, 944, 376),
                (1048, 84, 1292, 376), (1384, 84, 1608, 376), (1700, 84, 1952, 376), (2024, 84, 2404, 376)]
    # Row 1: Hero atk1 (0), atk2 (1), atk3 (2), cast1 (3), cast2 (4)
    r1_boxes = [(72, 428, 420, 736), (504, 428, 892, 736), (956, 428, 1292, 736),
                (1384, 428, 1648, 736), (1720, 428, 2120, 736)]
    # Row 2: Dog idle (0), run (1..3), jump (4), bark (5)
    r2_boxes = [(92, 840, 316, 1072), (400, 840, 660, 1072), (744, 840, 1008, 1072),
                (1080, 840, 1344, 1072), (1416, 840, 1668, 1072), (1764, 840, 2100, 1072)]
    # Row 3: Mummy (0..3), Scorpion (4..7) (ignore col 8 corner star!)
    mum_boxes = [(116, 1164, 324, 1436), (420, 1164, 620, 1436), (744, 1164, 988, 1436), (1072, 1164, 1272, 1436)]
    sco_boxes = [(1376, 1164, 1636, 1436), (1700, 1164, 1964, 1436), (2028, 1164, 2300, 1436), (2352, 1164, 2520, 1436)]

    # Hero strips on uniform canvas 56x40, foot_y=38, body height ~30px
    HCAN, HFOOT = (56, 40), 38
    hero_move = Image.new("RGBA", (HCAN[0] * 7, HCAN[1]), (0, 0, 0, 0))
    for i, b in enumerate(r0_boxes):
        sp = cut_char(b)
        hero_move.alpha_composite(fit_nearest_uniform(sp, 30, HCAN, HFOOT, ref_h=142), (i * HCAN[0], 0))
    save(hero_move, "sprites/hero_move.png")

    hero_act = Image.new("RGBA", (HCAN[0] * 5, HCAN[1]), (0, 0, 0, 0))
    for i, b in enumerate(r1_boxes):
        sp = cut_char(b)
        hero_act.alpha_composite(fit_nearest_uniform(sp, 31, HCAN, HFOOT, ref_h=146), (i * HCAN[0], 0))
    save(hero_act, "sprites/hero_act.png")

    # Dog strip on uniform canvas 34x24, foot_y=22, height ~17px
    DCAN, DFOOT = (34, 24), 22
    dog_strip = Image.new("RGBA", (DCAN[0] * 6, DCAN[1]), (0, 0, 0, 0))
    for i, b in enumerate(r2_boxes):
        sp = cut_char(b)
        dog_strip.alpha_composite(fit_nearest_uniform(sp, 17, DCAN, DFOOT, ref_h=112), (i * DCAN[0], 0))
    save(dog_strip, "sprites/dog_sheet.png")

    # Mummy strip on uniform canvas 40x36, foot_y=34, height ~28px
    MCAN, MFOOT = (40, 36), 34
    mum_strip = Image.new("RGBA", (MCAN[0] * 4, MCAN[1]), (0, 0, 0, 0))
    for i, b in enumerate(mum_boxes):
        sp = cut_char(b)
        mum_strip.alpha_composite(fit_nearest_uniform(sp, 28, MCAN, MFOOT, ref_h=132), (i * MCAN[0], 0))
    save(mum_strip, "sprites/mummy_sheet.png")

    # Scorpion strip on uniform canvas 42x34, foot_y=32, height ~25px
    SCAN, SFOOT = (42, 34), 32
    sco_strip = Image.new("RGBA", (SCAN[0] * 4, SCAN[1]), (0, 0, 0, 0))
    for i, b in enumerate(sco_boxes):
        sp = cut_char(b)
        sco_strip.alpha_composite(fit_nearest_uniform(sp, 25, SCAN, SFOOT, ref_h=126), (i * SCAN[0], 0))
    save(sco_strip, "sprites/scorpion_sheet.png")


# ---------------------------------------------------------------------------
# 3. BOSS KUISAR (Phase 1 & 2, ~88-96px) + 6 VFX ROWS (KEEP PURE BLACK BG!)
# ---------------------------------------------------------------------------
def extract_boss_and_vfx():
    print("3. Extracting sheet_boss_vfx.png (Boss NEAREST + 6 ADD VFX rows)...")
    raw = clear_watermark(Image.open(os.path.join(SRC, "sheet_boss_vfx.png")).convert("RGB"), 0.92, 0.89)

    # Boss Phase 1 (fire knight) ~92px tall
    p1 = raw.crop((160, 48, 940, 748))
    p1_sm = p1.resize((p1.width // 2, p1.height // 2), Image.Resampling.NEAREST)
    p1_rgba = trim_box(flood_remove_black(p1_sm, thresh=16), thresh=32)
    save(fit_nearest_uniform(p1_rgba, 92, (112, 100), 96), "sprites/boss_kuisar_p1.png")

    # Boss Phase 2 (crimson vortex eye) ~88px tall
    p2 = raw.crop((284, 780, 1052, 1468))
    p2_sm = p2.resize((p2.width // 2, p2.height // 2), Image.Resampling.NEAREST)
    p2_rgba = trim_box(flood_remove_black(p2_sm, thresh=14), thresh=32)
    save(fit_nearest_uniform(p2_rgba, 88, (108, 96), 92, center_y=True), "sprites/boss_kuisar_p2.png")

    # 6 VFX rows: KEEP pure #000000 black background for CanvasItemMaterial(blend_mode = ADD) + HDR Glow!
    vfx_defs = [
        ("vfx_slash",     (56, 252),   [(1384, 1532), (1656, 1784), (1912, 2044), (2172, 2316), (2396, 2588)], (44, 44)),
        ("vfx_sand_wave", (316, 496),  [(1348, 1568), (1604, 1824), (1860, 2084), (2116, 2340), (2372, 2596)], (48, 38)),
        ("vfx_whirlwind", (536, 740),  [(1392, 1528), (1640, 1792), (1888, 2056), (2124, 2328), (2376, 2592)], (48, 48)),
        ("vfx_shield",    (780, 984),  [(1396, 1520), (1636, 1788), (1888, 2060), (2132, 2324), (2380, 2588)], (46, 46)),
        ("vfx_flame",     (1012, 1220), [(1396, 1520), (1640, 1792), (1880, 2064), (2128, 2332), (2380, 2592)], (44, 46)),
        ("vfx_burst",     (1256, 1472), [(1392, 1524), (1628, 1800), (1872, 2072), (2116, 2340), (2372, 2600)], (44, 44)),
    ]
    for name, (ry0, ry1), cols, (fw, fh) in vfx_defs:
        strip = Image.new("RGB", (fw * 5, fh), (0, 0, 0))
        for i, (cx0, cx1) in enumerate(cols):
            cell = raw.crop((cx0 - 6, ry0 - 6, cx1 + 6, ry1 + 6))
            # Force near-black noise (<=14) to exact (0,0,0) so ADD blending adds zero muddy box!
            cp = cell.load()
            for y in range(cell.height):
                for x in range(cell.width):
                    r, g, b = cp[x, y]
                    if r <= 16 and g <= 16 and b <= 16:
                        cp[x, y] = (0, 0, 0)
            # Uniform NEAREST fit into fw x fh centered
            sc = min((fw - 2) / float(cell.width), (fh - 2) / float(cell.height))
            nw = max(1, int(round(cell.width * sc)))
            nh = max(1, int(round(cell.height * sc)))
            scaled = cell.resize((nw, nh), Image.Resampling.NEAREST)
            strip.paste(scaled, (i * fw + (fw - nw) // 2, (fh - nh) // 2))
        save(strip, f"vfx/{name}.png")


# ---------------------------------------------------------------------------
# 4. ORIGINAL DARK DITHERED PARALLAX SKY/MOUNTAINS (NOT concept_hormaruin.png!)
# ---------------------------------------------------------------------------
def make_dark_parallax():
    print("4. Generating original dark dithered Parallax2D layers (480x270)...")
    W, H = 480, 270
    bayer4 = [
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ]
    # Sky: deep indigo night with ordered 4x4 Bayer dithering + crisp pixel stars + dim crescent moon
    sky = Image.new("RGBA", (W, H), (14, 18, 34, 255))
    sp = sky.load()
    stops = [(14, 18, 34), (22, 28, 50), (31, 38, 64), (42, 46, 68)]
    for y in range(H):
        t = (y / float(H - 1)) * (len(stops) - 1)
        idx = min(len(stops) - 2, int(t))
        frac = t - idx
        c0, c1 = stops[idx], stops[idx + 1]
        for x in range(W):
            thr = (bayer4[y & 3][x & 3] + 0.5) / 16.0
            sp[x, y] = (c1 if frac > thr else c0) + (255,)
    # Crisp 1x1 / 2x2 pixel stars
    seed = 1337
    def rng():
        nonlocal seed
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        return seed / 2147483648.0
    for _ in range(44):
        sx, sy = int(rng() * W), int(rng() * 130)
        br = 185 if rng() > 0.3 else 240
        sp[sx, sy] = (br, br + 8 if br < 240 else 245, 255, 255)
    # Soft small crescent moon
    dr = ImageDraw.Draw(sky)
    dr.ellipse((356, 36, 384, 64), fill=(214, 222, 240, 255))
    dr.ellipse((364, 32, 392, 60), fill=(18, 23, 42, 255))
    save(sky, "bg/night_sky.png")

    # Far jagged desert cliffs & ruined battlements (seamless horizontally, dark muted silhouette)
    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fp = far.load()
    for x in range(W):
        t = x / float(W) * TAU if False else x / float(W) * 2.0 * math.pi
        ridge = int(154 + math.sin(t) * 18 + math.sin(t * 3 + 0.7) * 10 + math.cos(t * 5) * 4)
        for y in range(ridge, H):
            fp[x, y] = (23, 25, 40, 255)
        fp[x, ridge] = (34, 38, 58, 255)
    # Distant dark towers
    fd = ImageDraw.Draw(far)
    for tx, ty, tw, th in ((64, 128, 30, 80), (220, 140, 22, 66), (390, 122, 34, 84)):
        fd.rectangle((tx, ty, tx + tw, ty + th), fill=(20, 22, 36, 255))
        for bx in range(tx, tx + tw, 8):
            fd.rectangle((bx, ty - 5, bx + 4, ty), fill=(24, 26, 42, 255))
        fd.rectangle((tx + tw // 2 - 2, ty + 14, tx + tw // 2 + 2, ty + 22), fill=(12, 14, 26, 255))
    save(far, "bg/far_mountains.png")

    # Mid dunes & low silhouettes (seamless)
    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mp = mid.load()
    for x in range(W):
        t = x / float(W) * 2.0 * math.pi
        ridge = int(184 + math.sin(t * 2 + 1.2) * 12 + math.cos(t * 4) * 5)
        for y in range(ridge, H):
            mp[x, y] = (32, 29, 44, 255)
        mp[x, ridge] = (48, 44, 62, 255)
    save(mid, "bg/mid_dunes.png")


# ---------------------------------------------------------------------------
# 5. UNIFIED DARK-BRONZE PIXEL UI ICONS (alpha 0.78, crisp NEAREST, NO stretch)
# ---------------------------------------------------------------------------
def make_pixel_ui():
    print("5. Generating unified dark-bronze pixel UI icons & FX sprites...")
    def bronze_btn(sz: int, rim=(176, 132, 74, 225), fill=(36, 24, 22, 198)) -> Image.Image:
        im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.ellipse((0, 0, sz - 1, sz - 1), fill=(14, 10, 12, 210))
        d.ellipse((2, 2, sz - 3, sz - 3), fill=rim)
        d.ellipse((4, 4, sz - 5, sz - 5), fill=fill)
        return im

    # Left / Right (44x44)
    b = bronze_btn(44)
    d = ImageDraw.Draw(b)
    d.polygon([(14, 22), (27, 13), (27, 31)], fill=(236, 208, 160, 235))
    save(b, "ui/btn_left.png")

    b = bronze_btn(44)
    d = ImageDraw.Draw(b)
    d.polygon([(30, 22), (17, 13), (17, 31)], fill=(236, 208, 160, 235))
    save(b, "ui/btn_right.png")

    # Attack (50x50 - largest)
    b = bronze_btn(50, rim=(224, 174, 92, 235), fill=(52, 28, 24, 205))
    d = ImageDraw.Draw(b)
    d.line((15, 35, 35, 13), fill=(156, 240, 255, 255), width=4)
    d.line((17, 33, 33, 15), fill=(255, 255, 255, 255), width=2)
    d.line((14, 27, 23, 36), fill=(212, 164, 78, 255), width=3)
    save(b, "ui/btn_attack.png")

    # Jump (38x38)
    b = bronze_btn(38)
    d = ImageDraw.Draw(b)
    d.polygon([(19, 10), (28, 20), (22, 20), (22, 28), (16, 28), (16, 20), (10, 20)], fill=(236, 218, 180, 235))
    save(b, "ui/btn_jump.png")

    # Dash (36x36)
    b = bronze_btn(36, rim=(108, 198, 224, 225), fill=(26, 36, 46, 202))
    d = ImageDraw.Draw(b)
    d.line((9, 14, 22, 14), fill=(136, 232, 255, 240), width=2)
    d.line((11, 18, 27, 18), fill=(245, 252, 255, 255), width=2)
    d.line((9, 22, 20, 22), fill=(136, 232, 255, 240), width=2)
    d.polygon([(22, 12), (28, 18), (22, 24)], fill=(245, 252, 255, 255))
    save(b, "ui/btn_dash.png")

    # Skill 1: Sand Wave (34x34)
    b = bronze_btn(34, rim=(218, 174, 88, 225), fill=(42, 30, 22, 202))
    d = ImageDraw.Draw(b)
    d.arc((6, 7, 26, 27), start=295, end=65, fill=(255, 216, 108, 255), width=4)
    save(b, "ui/btn_skill1.png")

    # Skill 2: Whirlwind (34x34)
    b = bronze_btn(34, rim=(108, 208, 228, 225), fill=(26, 36, 44, 202))
    d = ImageDraw.Draw(b)
    d.arc((8, 8, 26, 26), start=0, end=270, fill=(136, 236, 255, 255), width=3)
    d.ellipse((15, 15, 19, 19), fill=(255, 250, 220, 255))
    save(b, "ui/btn_skill2.png")

    # Skill 3: Shield (34x34)
    b = bronze_btn(34, rim=(224, 172, 82, 225), fill=(36, 30, 34, 202))
    d = ImageDraw.Draw(b)
    d.polygon([(17, 7), (25, 11), (23, 22), (17, 27), (11, 22), (9, 11)], fill=(238, 186, 86, 240))
    d.polygon([(17, 11), (21, 13), (20, 20), (17, 23), (14, 20), (13, 13)], fill=(120, 224, 250, 235))
    save(b, "ui/btn_skill3.png")

    # Potion (30x30)
    b = bronze_btn(30, rim=(212, 92, 88, 225), fill=(44, 22, 24, 202))
    d = ImageDraw.Draw(b)
    d.rectangle((12, 7, 18, 11), fill=(214, 190, 150, 245))
    d.ellipse((8, 11, 22, 23), fill=(224, 58, 58, 245))
    d.rectangle((11, 13, 13, 15), fill=(255, 210, 210, 245))
    save(b, "ui/btn_potion.png")

    # HUD mini icons (12x12) + Moli coin strip (4 frames of 10x10)
    mo = Image.new("RGBA", (40, 10), (0, 0, 0, 0))
    md = ImageDraw.Draw(mo)
    for i, rw in enumerate((4, 3, 1, 3)):
        cx = i * 10 + 5
        md.ellipse((cx - rw, 1, cx + rw, 8), fill=(255, 206, 72, 255), outline=(42, 24, 14, 255))
        if rw >= 3:
            md.point((cx - 1, 3), fill=(255, 250, 210, 255))
    save(mo, "sprites/moli_coin.png")

    hi = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    ImageDraw.Draw(hi).ellipse((2, 2, 10, 10), fill=(255, 206, 72, 255), outline=(42, 24, 14, 255))
    save(hi, "ui/hud_moli_icon.png")

    pi = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pi)
    pd.rectangle((4, 1, 7, 3), fill=(210, 180, 140, 255))
    pd.ellipse((2, 3, 9, 10), fill=(224, 58, 58, 255), outline=(42, 16, 16, 255))
    save(pi, "ui/hud_potion_icon.png")

    # Soft ground contact shadow (24x8 pixel ellipse)
    sh = Image.new("RGBA", (24, 8), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((2, 1, 21, 6), fill=(8, 6, 12, 130))
    save(sh, "vfx/shadow_blob.png")

    # PointLight2D radial texture (128x128)
    light = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    lp = light.load()
    for y in range(128):
        for x in range(128):
            d = math.hypot(x - 63.5, y - 63.5) / 64.0
            if d < 1.0:
                val = (1.0 - d) ** 1.8
                lp[x, y] = (255, 224, 160, int(val * 255))
    save(light, "vfx/light_radial.png")

    # Pixel 2x2 firefly / ember particle
    ff = Image.new("RGBA", (2, 2), (255, 232, 150, 255))
    save(ff, "vfx/firefly_2x2.png")


def main():
    os.makedirs(OUT, exist_ok=True)
    extract_tileset()
    extract_characters()
    extract_boss_and_vfx()
    make_dark_parallax()
    make_pixel_ui()
    print("DONE! All Low-Res 16-bit Pixel Art assets saved to", OUT)


if __name__ == "__main__":
    main()
