#!/usr/bin/env python3
"""
Extract clean modular Chibi HD-2D assets from ~/dom-hd2d-rust/assets/raw_sheets/
into /sdcard/dom-godot4/assets/hd2d/ for Godot 4.x (960x540, TileMapLayer 32x32).
"""
import math
import os
from collections import deque
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

RAW = os.path.expanduser("~/dom-hd2d-rust/assets/raw_sheets")
OUT = "/sdcard/dom-godot4/assets/hd2d"


def ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def save_png(img: Image.Image, rel: str) -> None:
    full = os.path.join(OUT, rel)
    ensure_dir(os.path.dirname(full))
    img.save(full, "PNG")


def is_magenta(r: int, g: int, b: int) -> bool:
    return r > 155 and b > 155 and g < 125 and (r + b) > g * 2.5


def remove_magenta(img: Image.Image, clear_corner_star: bool = False, edge_flood: bool = False) -> Image.Image:
    """Remove #FF00FF background + despill pink halo pixels cleanly."""
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()

    if clear_corner_star:
        # Remove Gemini corner diamond watermark at bottom-right
        for y in range(max(0, h - int(h * 0.09)), h):
            for x in range(max(0, w - int(w * 0.06)), w):
                px[x, y] = (0, 0, 0, 0)

    # Pass 1: exact & fuzzy magenta key
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if is_magenta(r, g, b):
                px[x, y] = (0, 0, 0, 0)

    # Optional Pass 1b: flood-fill near-magenta from image borders (for sky/clouds edges)
    if edge_flood:
        vis = bytearray(w * h)
        q = deque()
        for x in range(w):
            for y in (0, h - 1):
                r, g, b, a = px[x, y]
                if a == 0 or (r > 130 and b > 130 and g < 150 and r + b > g * 2.1):
                    idx = y * w + x
                    if not vis[idx]:
                        vis[idx] = 1
                        q.append((x, y))
        while q:
            cx, cy = q.popleft()
            px[cx, cy] = (0, 0, 0, 0)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < w and 0 <= ny < h:
                    idx = ny * w + nx
                    if not vis[idx]:
                        r, g, b, a = px[nx, ny]
                        if a == 0 or (r > 135 and b > 135 and g < 155 and r + b > g * 2.15):
                            vis[idx] = 1
                            q.append((nx, ny))

    # Pass 2: despill magenta fringe on opaque pixels adjacent to transparent
    to_clear = []
    to_tint = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            near_trans = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                    near_trans = True
                    break
            if near_trans and (r > 110 and b > 110 and g < 130 and (r + b) > g * 2.1):
                to_clear.append((x, y))
            elif (r > g + 35 and b > g + 35 and r > 120 and b > 120):
                # Pull pink/violet bleed gently toward warm dark outline
                lum = int(min(r, b) * 0.45 + g * 0.55)
                to_tint.append((x, y, (max(0, lum), max(0, int(g * 0.9)), max(0, int(lum * 0.85)), a)))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    for x, y, c in to_tint:
        px[x, y] = c
    return im


def remove_black_bg(img: Image.Image, soft: bool = True) -> Image.Image:
    """Convert black VFX background to alpha using luminance/max-channel."""
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            m = max(r, g, b)
            if m <= 12:
                px[x, y] = (0, 0, 0, 0)
            elif soft:
                na = min(255, int((m - 12) * 1.18))
                # Un-premultiply slightly so bright golden VFX pops cleanly
                scale = 255.0 / max(1, m)
                if m < 110:
                    nr = min(255, int(r * min(1.8, scale * 0.75)))
                    ng = min(255, int(g * min(1.8, scale * 0.75)))
                    nb = min(255, int(b * min(1.8, scale * 0.75)))
                    px[x, y] = (nr, ng, nb, na)
                else:
                    px[x, y] = (r, g, b, na)
    return im


def trim_alpha(im: Image.Image, thresh: int = 24):
    """Return tight bbox of pixels with alpha >= thresh, or None."""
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


def clean_alpha_cutout(im: Image.Image, thresh: int = 85) -> Image.Image:
    """Crisp anti-fringe cleanup after downscale (preserves HD-2D crispness)."""
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < thresh:
                px[x, y] = (0, 0, 0, 0)
            else:
                if is_magenta(r, g, b):
                    px[x, y] = (0, 0, 0, 0)
                else:
                    px[x, y] = (r, g, b, 255 if a > 200 else a)
    return im


def premul_resize(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Premultiplied alpha resize so transparent pink/black never bleeds into edges."""
    src = im.convert("RGBA")
    w, h = src.size
    p = src.load()
    pm = Image.new("RGBA", (w, h))
    mp = pm.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = p[x, y]
            if a == 0:
                mp[x, y] = (0, 0, 0, 0)
            else:
                f = a / 255.0
                mp[x, y] = (int(r * f), int(g * f), int(b * f), a)
    out = pm.resize(size, Image.Resampling.LANCZOS)
    op = out.load()
    ow, oh = out.size
    for y in range(oh):
        for x in range(ow):
            r, g, b, a = op[x, y]
            if a == 0:
                continue
            f = 255.0 / a
            op[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(b * f)), a)
    return out


def extract_cell(sheet: Image.Image, cols: int, rows: int, col: int, row: int, inset: int = 2,
                 clear_star: bool = False, black_bg: bool = False, target_h: int = 72,
                 canvas: tuple[int, int] = (108, 92), foot_y: int = 88, scale_by: str = "body",
                 ref_height: int | None = None) -> Image.Image:
    sw, sh = sheet.size
    cw = sw / cols
    ch = sh / rows
    x0 = int(round(col * cw)) + inset
    y0 = int(round(row * ch)) + inset
    x1 = int(round((col + 1) * cw)) - inset
    y1 = int(round((row + 1) * ch)) - inset
    cell = sheet.crop((x0, y0, x1, y1))
    # Work at half-res first for speed + cleaner keying
    half = cell.resize((max(1, cell.width // 2), max(1, cell.height // 2)), Image.Resampling.NEAREST)
    if black_bg:
        keyed = remove_black_bg(half, soft=True)
    else:
        keyed = remove_magenta(half, clear_corner_star=(clear_star and col == cols - 1 and row == rows - 1))
    cropped = trim_alpha(keyed, thresh=28 if not black_bg else 18)
    if cropped is None:
        return Image.new("RGBA", canvas, (0, 0, 0, 0))

    if ref_height is not None:
        ratio = target_h / float(ref_height)
    else:
        ratio = target_h / float(max(1, cropped.height))
    nw = max(1, int(round(cropped.width * ratio)))
    nh = max(1, int(round(cropped.height * ratio)))
    # Cap width to fit canvas safely
    if nw > canvas[0] - 4:
        f = (canvas[0] - 4) / float(nw)
        nw = max(1, int(round(nw * f)))
        nh = max(1, int(round(nh * f)))
    if nh > canvas[1] - 4:
        f = (canvas[1] - 4) / float(nh)
        nw = max(1, int(round(nw * f)))
        nh = max(1, int(round(nh * f)))

    scaled = premul_resize(cropped, (nw, nh))
    if not black_bg:
        scaled = clean_alpha_cutout(scaled, thresh=92)

    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    px_x = (canvas[0] - nw) // 2
    px_y = max(0, min(canvas[1] - nh, foot_y - nh))
    out.alpha_composite(scaled, (px_x, px_y))
    return out


def make_seamless_horizontal(im: Image.Image, blend_w: int = 160) -> Image.Image:
    """Wrap image horizontally with cosine cross-fade seam removal."""
    im = im.convert("RGBA")
    w, h = im.size
    half = w // 2
    shifted = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shifted.paste(im.crop((half, 0, w, h)), (0, 0))
    shifted.paste(im.crop((0, 0, half, h)), (w - half, 0))

    # Blend the seam at x = half using source pixels near original edges (0..blend_w and w-blend_w..w)
    out = shifted.copy()
    sp = im.load()
    op = out.load()
    mid = w - half
    bw = min(blend_w, w // 4)
    for dx in range(-bw, bw):
        t = (dx + bw) / float(2 * bw)  # 0..1
        alpha_b = 0.5 - 0.5 * math.cos(t * math.pi)
        x_out = mid + dx
        if 0 <= x_out < w:
            x_center = (x_out + half) % w
            for y in range(h):
                r1, g1, b1, a1 = op[x_out, y]
                # Weight original middle vs shifted edge smoothly
                r2, g2, b2, a2 = sp[max(0, min(w - 1, x_center)), y]
                # Only crossfade between shifted left (orig right) and shifted right (orig left)
                if dx < 0:
                    w_new = (1.0 - abs(dx) / float(bw)) * 0.5
                    src_x = (w - abs(dx) - 1) % w
                    r3, g3, b3, a3 = sp[src_x, y]
                else:
                    w_new = (1.0 - abs(dx) / float(bw)) * 0.5
                    src_x = (dx) % w
                    r3, g3, b3, a3 = sp[src_x, y]
                wa = a1 * (1.0 - w_new)
                wb = a3 * w_new
                ta = wa + wb
                if ta > 1e-3:
                    op[x_out, y] = (
                        int((r1 * wa + r3 * wb) / ta),
                        int((g1 * wa + g3 * wb) / ta),
                        int((b1 * wa + b3 * wb) / ta),
                        int(a1 * (1.0 - w_new) + a3 * w_new),
                    )
    return out


def make_seamless_wrap(im: Image.Image, overlap: int = 128) -> Image.Image:
    """True seamless horizontal tile by overlapping left edge onto right edge."""
    im = im.convert("RGBA")
    w, h = im.size
    ov = min(overlap, w // 4)
    out_w = w - ov
    out = Image.new("RGBA", (out_w, h), (0, 0, 0, 0))
    # Copy body [ov..w-ov]
    out.paste(im.crop((ov, 0, w, h)), (0, 0))
    left = im.crop((0, 0, ov, h)).load()
    op = out.load()
    for x in range(ov):
        # Smoothly blend original right tail [w-ov..w] (now at out[out_w-ov..out_w]) into original left [0..ov]
        t = (x + 0.5) / float(ov)
        s = 0.5 - 0.5 * math.cos(t * math.pi)  # 0 at left edge of overlap, 1 at right edge
        ox = out_w - ov + x
        for y in range(h):
            r1, g1, b1, a1 = op[ox, y]      # right tail
            r2, g2, b2, a2 = left[x, y]     # left head
            if a1 == 0 and a2 == 0:
                op[ox, y] = (0, 0, 0, 0)
            else:
                wa = a1 * (1.0 - s)
                wb = a2 * s
                ta = max(1e-4, wa + wb)
                op[ox, y] = (
                    int((r1 * wa + r2 * wb) / ta),
                    int((g1 * wa + g2 * wb) / ta),
                    int((b1 * wa + b2 * wb) / ta),
                    int(round(a1 * (1.0 - s) + a2 * s)),
                )
    return out


# ---------------------------------------------------------------------------
# GROUP A: HERO, SKILL, DOG, MONSTERS, VFX
# ---------------------------------------------------------------------------
def extract_characters_and_vfx():
    print("Extracting Group A: Characters & VFX...")
    hero_sheet = Image.open(os.path.join(RAW, "16_hero_walk_slash_16f.png"))
    skill1_sheet = Image.open(os.path.join(RAW, "26_hero_skills_vfx_1.png"))
    skill2_sheet = Image.open(os.path.join(RAW, "34_hero_skills_vfx_2.png"))
    dog_sheet = Image.open(os.path.join(RAW, "21_dog_and_customers.png"))
    mob_sheet = Image.open(os.path.join(RAW, "18_monsters_mummy_scorpion.png"))
    vfx_sheet = Image.open(os.path.join(RAW, "09_weather_vfx_black.png"))

    # Hero canvas: 112x96, feet at y=92, body ~72px tall
    HCANVAS = (112, 96)
    HFOOT = 92
    # Walk 8 frames (row 0, cols 0..7)
    walk_strip = Image.new("RGBA", (HCANVAS[0] * 8, HCANVAS[1]), (0, 0, 0, 0))
    for c in range(8):
        f = extract_cell(hero_sheet, 8, 2, c, 0, inset=3, target_h=72, canvas=HCANVAS, foot_y=HFOOT)
        walk_strip.alpha_composite(f, (c * HCANVAS[0], 0))
    save_png(walk_strip, "sprites/hero_walk.png")

    # Slash 8 frames (row 1, cols 0..7) - slightly taller cap so overhead arc doesn't shrink body too much
    slash_strip = Image.new("RGBA", (HCANVAS[0] * 8, HCANVAS[1]), (0, 0, 0, 0))
    for c in range(8):
        th = 84 if c >= 4 else 72
        f = extract_cell(hero_sheet, 8, 2, c, 1, inset=3, clear_star=True, target_h=th, canvas=HCANVAS, foot_y=HFOOT)
        slash_strip.alpha_composite(f, (c * HCANVAS[0], 0))
    save_png(slash_strip, "sprites/hero_slash.png")

    # Skills from 26_hero_skills_vfx_1.png (4x4):
    # row 0 = shield, row 1 = sand wave cast, row 2 = whirlwind, row 3 = dash slash
    for name, row_idx, th, cw in [
        ("hero_shield", 0, 82, 128),
        ("hero_wave", 1, 76, 136),
        ("hero_whirlwind", 2, 82, 136),
        ("hero_dash", 3, 76, 128),
    ]:
        strip = Image.new("RGBA", (cw * 4, 96), (0, 0, 0, 0))
        for c in range(4):
            f = extract_cell(skill1_sheet, 4, 4, c, row_idx, inset=4, clear_star=True,
                             target_h=th, canvas=(cw, 96), foot_y=92)
            strip.alpha_composite(f, (c * cw, 0))
        save_png(strip, f"sprites/{name}.png")

    # Extra hero actions from 34_hero_skills_vfx_2.png:
    # row 0 = fire slash combo 3, row 1 = potion drink, row 2 col 2-3 = guard/hurt
    fire_strip = Image.new("RGBA", (128 * 4, 96), (0, 0, 0, 0))
    for c in range(4):
        f = extract_cell(skill2_sheet, 4, 4, c, 0, inset=4, target_h=80, canvas=(128, 96), foot_y=92)
        fire_strip.alpha_composite(f, (c * 128, 0))
    save_png(fire_strip, "sprites/hero_fire_slash.png")

    hurt_img = extract_cell(skill2_sheet, 4, 4, 3, 2, inset=4, target_h=72, canvas=HCANVAS, foot_y=HFOOT)
    save_png(hurt_img, "sprites/hero_hurt.png")

    # Dog companion from 21_dog_and_customers.png (4x4, rows 0 & 1): target ~36px tall!
    DCANVAS = (68, 56)
    DFOOT = 52
    dog_run = Image.new("RGBA", (DCANVAS[0] * 4, DCANVAS[1]), (0, 0, 0, 0))
    for c in range(4):
        f = extract_cell(dog_sheet, 4, 4, c, 0, inset=4, target_h=38, canvas=DCANVAS, foot_y=DFOOT)
        dog_run.alpha_composite(f, (c * DCANVAS[0], 0))
    save_png(dog_run, "sprites/dog_run.png")

    dog_act = Image.new("RGBA", (DCANVAS[0] * 4, DCANVAS[1]), (0, 0, 0, 0))
    for c in range(4):
        th = 44 if c == 0 else 36  # col 0 = bark jumping up with aura!
        f = extract_cell(dog_sheet, 4, 4, c, 1, inset=4, target_h=th, canvas=DCANVAS, foot_y=DFOOT)
        dog_act.alpha_composite(f, (c * DCANVAS[0], 0))
    save_png(dog_act, "sprites/dog_action.png")

    # Monsters from 18_monsters_mummy_scorpion.png (4x4): target ~70px tall!
    MCANVAS = (108, 92)
    MFOOT = 88
    mummy_walk = Image.new("RGBA", (MCANVAS[0] * 4, MCANVAS[1]), (0, 0, 0, 0))
    mummy_atk = Image.new("RGBA", (MCANVAS[0] * 4, MCANVAS[1]), (0, 0, 0, 0))
    scorp_walk = Image.new("RGBA", (MCANVAS[0] * 4, MCANVAS[1]), (0, 0, 0, 0))
    scorp_atk = Image.new("RGBA", (MCANVAS[0] * 4, MCANVAS[1]), (0, 0, 0, 0))
    for c in range(4):
        mummy_walk.alpha_composite(extract_cell(mob_sheet, 4, 4, c, 0, inset=4, target_h=70, canvas=MCANVAS, foot_y=MFOOT), (c * MCANVAS[0], 0))
        mummy_atk.alpha_composite(extract_cell(mob_sheet, 4, 4, c, 1, inset=4, target_h=72, canvas=MCANVAS, foot_y=MFOOT), (c * MCANVAS[0], 0))
        scorp_walk.alpha_composite(extract_cell(mob_sheet, 4, 4, c, 2, inset=4, target_h=68, canvas=MCANVAS, foot_y=MFOOT), (c * MCANVAS[0], 0))
        scorp_atk.alpha_composite(extract_cell(mob_sheet, 4, 4, c, 3, inset=4, clear_star=True, target_h=70, canvas=MCANVAS, foot_y=MFOOT), (c * MCANVAS[0], 0))
    save_png(mummy_walk, "sprites/mummy_walk.png")
    save_png(mummy_atk, "sprites/mummy_atk.png")
    save_png(scorp_walk, "sprites/scorpion_walk.png")
    save_png(scorp_atk, "sprites/scorpion_atk.png")

    # VFX from 09_weather_vfx_black.png (black bg -> alpha): sandstorm gust & golden sun shaft
    gust = extract_cell(vfx_sheet, 4, 3, 1, 1, inset=6, black_bg=True, target_h=56, canvas=(120, 64), foot_y=60)
    save_png(gust, "vfx/sand_gust.png")
    sun_ray = extract_cell(vfx_sheet, 4, 3, 2, 2, inset=4, black_bg=True, target_h=240, canvas=(260, 240), foot_y=240)
    save_png(sun_ray, "vfx/sun_shaft.png")

    # Extract pure glowing sand-wave energy projectile & soft radial light + dust particle
    wave_proj = extract_cell(skill1_sheet, 4, 4, 3, 1, inset=4, target_h=76, canvas=(140, 96), foot_y=92)
    # Crop just the right golden blast tip cleanly
    wp = wave_proj.crop((78, 22, 138, 76))
    save_png(wp, "vfx/sand_wave_proj.png")

    # Soft golden radial light for PointLight2D (128x128)
    light = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    lp = light.load()
    for y in range(128):
        for x in range(128):
            d = math.hypot(x - 63.5, y - 63.5) / 64.0
            if d < 1.0:
                val = (1.0 - d) ** 1.65
                lp[x, y] = (255, 212, 128, int(val * 255))
    save_png(light, "vfx/light_radial.png")

    # Dust mote particle (10x10)
    dust = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    dp = dust.load()
    for y in range(10):
        for x in range(10):
            d = math.hypot(x - 4.5, y - 4.5) / 4.8
            if d < 1.0:
                a = int(((1.0 - d) ** 1.4) * 235)
                dp[x, y] = (255, 226, 162, a)
    save_png(dust, "vfx/dust_particle.png")

    # Sparkle coin (Moli) from 24_items_equip_loot.png + clean 4-frame spin coin
    coin_strip = Image.new("RGBA", (96, 24), (0, 0, 0, 0))
    dr = ImageDraw.Draw(coin_strip)
    widths = (8, 6, 3, 6)
    for i, rw in enumerate(widths):
        cx = i * 24 + 12
        cy = 12
        dr.ellipse((cx - rw, cy - 8, cx + rw, cy + 8), fill=(255, 206, 68, 255), outline=(58, 30, 16, 255), width=2)
        if rw >= 5:
            dr.ellipse((cx - rw + 3, cy - 5, cx + rw - 3, cy + 5), fill=(214, 148, 30, 255))
            dr.rectangle((cx - 1, cy - 3, cx + 1, cy + 3), fill=(255, 248, 200, 255))
    save_png(coin_strip, "sprites/moli_coin.png")


# ---------------------------------------------------------------------------
# GROUP B: MODULAR SEAMLESS 32x32 TILESET sampled from 05_road_and_fg_props.png
# ---------------------------------------------------------------------------
def extract_modular_tileset():
    print("Extracting Group B: Seamless 32x32 Tileset from 05_road_and_fg_props.png...")
    road_sheet = Image.open(os.path.join(RAW, "05_road_and_fg_props.png")).convert("RGBA")
    # Inspect colors & texture directly from the stone-paving strip (y ~ 72..230)
    # Remove magenta first for the top road strip
    road_band = remove_magenta(road_sheet.crop((0, 0, road_sheet.width, 310)))
    # Save reference sample of the exact sandstone palette & thick dark outlines
    # Build an 8x4 = 256x128 tileset (32x32 tiles) directly textured from the real HD-2D road blocks!
    stone_patch = road_band.crop((120, 118, 820, 222)).resize((352, 52), Image.Resampling.LANCZOS)
    cliff_patch = road_band.crop((120, 210, 820, 300)).resize((352, 45), Image.Resampling.LANCZOS)

    # Compute warm sandstone palette tones straight from the actual road_sheet strip
    def avg_col(box):
        sub = road_band.crop(box).convert("RGB")
        rs = gs = bs = n = 0
        p = sub.load()
        for y in range(0, sub.height, 2):
            for x in range(0, sub.width, 2):
                r, g, b = p[x, y]
                if not is_magenta(r, g, b):
                    rs += r; gs += g; bs += b; n += 1
        return (rs // max(1, n), gs // max(1, n), bs // max(1, n), 255)

    outline_c = (48, 28, 20, 255)
    deep_dark = (68, 40, 26, 255)
    cliff_mid = (118, 72, 44, 255)
    sand_body = avg_col((200, 128, 520, 198))
    sand_lit = tuple(min(255, int(c * 1.18)) for c in sand_body[:3]) + (255,)
    sand_hi = (248, 214, 146, 255)
    sand_sh = tuple(max(0, int(c * 0.72)) for c in sand_body[:3]) + (255,)
    sand_edge = tuple(max(0, int(c * 0.56)) for c in sand_body[:3]) + (255,)

    def crop_tile_tex(patch: Image.Image, sx: int, sy: int, tw: int = 32, th: int = 32) -> Image.Image:
        sx = sx % max(1, patch.width - tw)
        sy = sy % max(1, patch.height - th)
        return patch.crop((sx, sy, sx + tw, sy + th)).convert("RGBA")

    atlas = Image.new("RGBA", (256, 128), (0, 0, 0, 0))

    # Row 0: Ground top variants (0..2), Deep earth/stone (3..5), Left wall (6), Right wall (7)
    for tx in range(3):
        t = Image.new("RGBA", (32, 32), sand_sh)
        # Base sandstone texture from real road strip
        tex = crop_tile_tex(stone_patch, tx * 48 + 16, 4, 32, 32)
        t.paste(tex, (0, 0))
        dr = ImageDraw.Draw(t)
        # Thick top crisp bevel (HD-2D dark ink outline + sunlit lip)
        dr.rectangle((0, 0, 31, 1), fill=outline_c)
        dr.rectangle((0, 2, 31, 4), fill=sand_hi)
        dr.rectangle((0, 5, 31, 6), fill=sand_lit)
        # Subtle stone block vertical grooves matching horizontal wrap
        gx = 15 if tx == 0 else (10 if tx == 1 else 21)
        dr.line((gx, 6, gx, 31), fill=outline_c, width=1)
        dr.line((gx + 1, 7, gx + 1, 30), fill=sand_lit, width=1)
        dr.line((0, 18, 31, 18), fill=outline_c, width=1)
        dr.line((0, 19, 31, 19), fill=sand_lit, width=1)
        if tx == 1:
            # Tiny desert grass tuft on edge
            dr.polygon([(7, 2), (9, 0), (11, 2)], fill=(122, 138, 66, 255))
            dr.polygon([(22, 2), (24, 0), (26, 2)], fill=(122, 138, 66, 255))
        atlas.paste(t, (tx * 32, 0))

    # Deep stone/earth tiles (3, 4, 5) - rich seamless texture extending to bottom of screen
    for tx in (3, 4, 5):
        t = Image.new("RGBA", (32, 32), cliff_mid if tx == 3 else deep_dark)
        if tx == 3:
            src = crop_tile_tex(cliff_patch, 24, 6, 32, 32)
            t.paste(ImageEnhance.Brightness(src).enhance(0.92), (0, 0))
            dr = ImageDraw.Draw(t)
            dr.line((0, 15, 31, 15), fill=outline_c, width=1)
            dr.line((16, 0, 16, 15), fill=outline_c, width=1)
            dr.line((8, 16, 8, 31), fill=outline_c, width=1)
            dr.line((24, 16, 24, 31), fill=outline_c, width=1)
        elif tx == 4:
            src = crop_tile_tex(cliff_patch, 96, 10, 32, 32)
            t.paste(ImageEnhance.Brightness(src).enhance(0.76), (0, 0))
            dr = ImageDraw.Draw(t)
            dr.line((0, 15, 31, 15), fill=outline_c, width=1)
            dr.line((12, 0, 12, 15), fill=outline_c, width=1)
            dr.line((22, 16, 22, 31), fill=outline_c, width=1)
        else:
            src = crop_tile_tex(cliff_patch, 180, 12, 32, 32)
            t.paste(ImageEnhance.Brightness(src).enhance(0.55), (0, 0))
            dr = ImageDraw.Draw(t)
            dr.line((0, 16, 31, 16), fill=(36, 20, 16, 255), width=1)
        atlas.paste(t, (tx * 32, 0))

    # Walls (6 left, 7 right)
    for tx, side in ((6, "left"), (7, "right")):
        t = crop_tile_tex(stone_patch, 64, 8, 32, 32)
        t = ImageEnhance.Brightness(t).enhance(0.84)
        dr = ImageDraw.Draw(t)
        dr.line((0, 15, 31, 15), fill=outline_c, width=2)
        if side == "left":
            dr.rectangle((27, 0, 29, 31), fill=sand_hi)
            dr.rectangle((30, 0, 31, 31), fill=outline_c)
            dr.rectangle((0, 0, 2, 31), fill=outline_c)
        else:
            dr.rectangle((2, 0, 4, 31), fill=sand_hi)
            dr.rectangle((0, 0, 1, 31), fill=outline_c)
            dr.rectangle((29, 0, 31, 31), fill=outline_c)
        atlas.paste(t, (tx * 32, 0))

    # Row 1: One-way platforms (0=left, 1=mid, 2=right, 3=single), Carved block (4), Brick (5), Dark arch (6), Pillar top (7)
    for tx, mode in ((0, "left"), (1, "mid"), (2, "right"), (3, "single")):
        t = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        dr = ImageDraw.Draw(t)
        x0 = 2 if mode in ("left", "single") else 0
        x1 = 29 if mode in ("right", "single") else 31
        # Crisp thick sandstone slab with real textured core
        slab_tex = crop_tile_tex(stone_patch, tx * 32 + 40, 8, x1 - x0 + 1, 12)
        t.paste(slab_tex, (x0, 2))
        dr.rectangle((x0, 0, x1, 2), fill=outline_c)
        dr.rectangle((x0 + (1 if mode in ("left", "single") else 0), 2, x1 - (1 if mode in ("right", "single") else 0), 4), fill=sand_hi)
        dr.rectangle((x0, 11, x1, 13), fill=sand_edge)
        dr.rectangle((x0, 14, x1, 16), fill=outline_c)
        if mode in ("left", "single"):
            dr.rectangle((x0, 0, x0 + 1, 16), fill=outline_c)
            # Timber/stone bracket underneath
            dr.rectangle((x0 + 3, 17, x0 + 8, 22), fill=deep_dark, outline=outline_c)
        if mode in ("right", "single"):
            dr.rectangle((x1 - 1, 0, x1, 16), fill=outline_c)
            dr.rectangle((x1 - 8, 17, x1 - 3, 22), fill=deep_dark, outline=outline_c)
        if mode in ("mid", "single"):
            dr.polygon([(16, 5), (19, 8), (16, 11), (13, 8)], fill=(255, 206, 86, 255), outline=outline_c)
        atlas.paste(t, (tx * 32, 32))

    # (4,1) Heavy carved sandstone block
    b = crop_tile_tex(stone_patch, 140, 6, 32, 32)
    dr = ImageDraw.Draw(b)
    dr.rectangle((0, 0, 31, 31), outline=outline_c, width=2)
    dr.rectangle((4, 4, 27, 27), fill=sand_edge, outline=outline_c, width=1)
    dr.rectangle((6, 6, 25, 25), fill=sand_body)
    dr.polygon([(16, 10), (22, 16), (16, 22), (10, 16)], fill=(246, 198, 86, 255), outline=outline_c)
    atlas.paste(b, (4 * 32, 32))

    # (5,1) Ruin brick block
    b2 = crop_tile_tex(cliff_patch, 40, 4, 32, 32)
    dr = ImageDraw.Draw(b2)
    dr.rectangle((0, 0, 31, 31), outline=outline_c, width=1)
    dr.line((0, 15, 31, 15), fill=outline_c, width=2)
    dr.line((15, 0, 15, 15), fill=outline_c, width=2)
    dr.line((7, 16, 7, 31), fill=outline_c, width=2)
    dr.line((23, 16, 23, 31), fill=outline_c, width=2)
    atlas.paste(b2, (5 * 32, 32))

    # (7,1) Pillar capital
    cap = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    dr = ImageDraw.Draw(cap)
    dr.rectangle((2, 6, 29, 13), fill=sand_lit, outline=outline_c, width=2)
    dr.rectangle((4, 8, 27, 10), fill=sand_hi)
    dr.rectangle((6, 14, 25, 31), fill=sand_body, outline=outline_c, width=2)
    dr.rectangle((9, 15, 12, 30), fill=sand_lit)
    atlas.paste(cap, (7 * 32, 32))

    # Row 2: Pillar shaft (0,2), Pillar base (1,2), Deep bedrock fill (2,2 & 3,2)
    sh = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    dr = ImageDraw.Draw(sh)
    dr.rectangle((6, 0, 25, 31), fill=sand_body)
    dr.rectangle((9, 0, 12, 31), fill=sand_lit)
    dr.rectangle((20, 0, 22, 31), fill=sand_edge)
    dr.rectangle((5, 0, 6, 31), fill=outline_c)
    dr.rectangle((25, 0, 26, 31), fill=outline_c)
    dr.line((6, 15, 25, 15), fill=sand_edge, width=2)
    atlas.paste(sh, (0, 64))

    base = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    dr = ImageDraw.Draw(base)
    dr.rectangle((6, 0, 25, 14), fill=sand_body, outline=outline_c, width=2)
    dr.rectangle((3, 14, 28, 22), fill=sand_lit, outline=outline_c, width=2)
    dr.rectangle((1, 22, 30, 31), fill=sand_sh, outline=outline_c, width=2)
    atlas.paste(base, (32, 64))

    # Extra seamless deep fill
    for tx in (2, 3):
        df = Image.new("RGBA", (32, 32), (48, 28, 20, 255) if tx == 2 else (36, 20, 16, 255))
        atlas.paste(df, (tx * 32, 64))

    save_png(atlas, "tiles/desert_tileset_32.png")


# ---------------------------------------------------------------------------
# GROUP C: SEAMLESS PARALLAX BACKGROUNDS (960x540)
# ---------------------------------------------------------------------------
def extract_parallax():
    print("Extracting Group C: Seamless Parallax2D layers...")
    sky_sheet = Image.open(os.path.join(RAW, "08_sky_states_3.png")).convert("RGBA")
    para_sheet = Image.open(os.path.join(RAW, "01_parallax_layers.png")).convert("RGBA")
    sw, sh = sky_sheet.size
    pw, ph = para_sheet.size

    # Sky: warm sunset strip (top 1/3 of 08_sky_states_3.png) -> wrap seamlessly to 960x540
    sky_band = sky_sheet.crop((0, 0, sw, int(sh * 0.33)))
    sky_seam = make_seamless_wrap(sky_band, overlap=180)
    sky_out = sky_seam.resize((960, 440), Image.Resampling.LANCZOS)
    # Extend warm bottom horizon color smoothly to 540px so sky never leaves black gap
    sky_full = Image.new("RGBA", (960, 540), (222, 134, 72, 255))
    sky_full.paste(sky_out, (0, 0))
    save_png(sky_full, "bg/sky_sunset.png")

    # Mid-far dunes/mountains (middle 1/3 of 01_parallax_layers.png)
    dunes_band = remove_magenta(para_sheet.crop((0, int(ph * 0.34), pw, int(ph * 0.66))), edge_flood=True)
    dunes_seam = make_seamless_wrap(dunes_band, overlap=180)
    dunes_out = premul_resize(dunes_seam, (960, 260))
    # Tint subtly warmer to blend with sunset sky
    r, g, b, a = dunes_out.split()
    r = ImageEnhance.Brightness(r).enhance(1.06)
    g = ImageEnhance.Brightness(g).enhance(0.92)
    b = ImageEnhance.Brightness(b).enhance(0.76)
    dunes_warm = Image.merge("RGBA", (r, g, b, a))
    # Extend bottom sand tone down cleanly so zero gap under dunes
    dunes_full = Image.new("RGBA", (960, 320), (0, 0, 0, 0))
    dunes_full.alpha_composite(dunes_warm, (0, 0))
    save_png(dunes_full, "bg/dunes_far.png")

    # Mid-near Hormaruin ruins/arches (bottom 1/3 of 01_parallax_layers.png)
    ruins_band = remove_magenta(para_sheet.crop((0, int(ph * 0.66), pw, ph)), clear_corner_star=True, edge_flood=True)
    ruins_seam = make_seamless_wrap(ruins_band, overlap=180)
    ruins_out = premul_resize(ruins_seam, (960, 270))
    save_png(ruins_out, "bg/ruins_mid.png")


# ---------------------------------------------------------------------------
# GROUP D: PROPS (65-85px tall!) & TOUCH UI ICONS
# ---------------------------------------------------------------------------
def crop_prop(sheet: Image.Image, box: tuple[int, int, int, int], target_h: int) -> Image.Image:
    sub = sheet.crop(box)
    half = sub.resize((max(1, sub.width // 2), max(1, sub.height // 2)), Image.Resampling.NEAREST)
    keyed = remove_magenta(half)
    trimmed = trim_alpha(keyed, thresh=32)
    if trimmed is None:
        return Image.new("RGBA", (target_h, target_h), (0, 0, 0, 0))
    ratio = target_h / float(max(1, trimmed.height))
    nw = max(1, int(round(trimmed.width * ratio)))
    scaled = premul_resize(trimmed, (nw, target_h))
    return clean_alpha_cutout(scaled, thresh=90)


def extract_props_and_ui():
    print("Extracting Group D: Props & UI Touch Icons...")
    road_sheet = Image.open(os.path.join(RAW, "05_road_and_fg_props.png"))
    prop_sheet = Image.open(os.path.join(RAW, "03_props_palms_cacti_lamps_smoke.png"))
    btn_sheet = Image.open(os.path.join(RAW, "42_ui_touch_buttons.png"))
    item_sheet = Image.open(os.path.join(RAW, "24_items_equip_loot.png"))

    rw, rh = road_sheet.size
    pw, ph = prop_sheet.size

    # Props scaled right to 65-85px (and rocks/crates appropriately smaller/grounded)
    # From 05_road_and_fg_props.png middle row: rock, tall rock, cactus, prickly pear, lamp post, dry grass
    save_png(crop_prop(road_sheet, (int(rw * 0.00), int(rh * 0.25), int(rw * 0.25), int(rh * 0.66)), 62), "props/rock_wide.png")
    save_png(crop_prop(road_sheet, (int(rw * 0.45), int(rh * 0.24), int(rw * 0.59), int(rh * 0.66)), 78), "props/cactus_tall.png")
    save_png(crop_prop(road_sheet, (int(rw * 0.72), int(rh * 0.22), int(rw * 0.87), int(rh * 0.66)), 84), "props/lamp_post.png")
    save_png(crop_prop(road_sheet, (int(rw * 0.00), int(rh * 0.66), int(rw * 0.17), int(rh * 0.99)), 54), "props/crates.png")
    save_png(crop_prop(road_sheet, (int(rw * 0.16), int(rh * 0.66), int(rw * 0.31), int(rh * 0.99)), 48), "props/barrels.png")
    save_png(crop_prop(road_sheet, (int(rw * 0.72), int(rh * 0.64), int(rw * 0.84), int(rh * 0.99)), 68), "props/signpost.png")

    # Animated street lantern from 03_props_palms_cacti_lamps_smoke.png (bottom-left torch/lantern row)
    save_png(crop_prop(prop_sheet, (int(pw * 0.00), int(ph * 0.52), int(pw * 0.11), int(ph * 0.96)), 84), "props/lantern_pole_1.png")
    save_png(crop_prop(prop_sheet, (int(pw * 0.10), int(ph * 0.52), int(pw * 0.20), int(ph * 0.96)), 84), "props/lantern_pole_2.png")
    save_png(crop_prop(prop_sheet, (int(pw * 0.00), int(ph * 0.04), int(pw * 0.13), int(ph * 0.48)), 108), "props/palm_tree.png")
    save_png(crop_prop(prop_sheet, (int(pw * 0.52), int(ph * 0.06), int(pw * 0.64), int(ph * 0.48)), 74), "props/cactus_clump.png")

    # Touch buttons from 42_ui_touch_buttons.png
    bw, bh = btn_sheet.size
    def cut_round_btn(box, out_sz):
        im = crop_prop(btn_sheet, box, out_sz)
        # Fit squarely on out_sz x out_sz canvas
        canvas = Image.new("RGBA", (out_sz, out_sz), (0, 0, 0, 0))
        if im.width > out_sz:
            im = premul_resize(im, (out_sz, int(round(im.height * out_sz / im.width))))
        canvas.alpha_composite(im, ((out_sz - im.width) // 2, (out_sz - im.height) // 2))
        return canvas

    # Row 0: Left normal, Left active glow, Right normal, Right active glow
    save_png(cut_round_btn((int(bw * 0.09), int(bh * 0.01), int(bw * 0.29), int(bh * 0.30)), 88), "ui/btn_left.png")
    save_png(cut_round_btn((int(bw * 0.29), int(bh * 0.01), int(bw * 0.50), int(bh * 0.30)), 88), "ui/btn_left_pressed.png")
    save_png(cut_round_btn((int(bw * 0.50), int(bh * 0.01), int(bw * 0.70), int(bh * 0.30)), 88), "ui/btn_right.png")
    save_png(cut_round_btn((int(bw * 0.70), int(bh * 0.01), int(bw * 0.91), int(bh * 0.30)), 88), "ui/btn_right_pressed.png")

    # Build clean circular wood+gold button bases matching 42_ui_touch_buttons palette for Action/Jump/Dash/Skills/Potion
    def make_wood_medallion(sz: int, rim_col=(224, 168, 72, 235), fill_col=(82, 50, 32, 185)) -> Image.Image:
        img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((1, 1, sz - 2, sz - 2), fill=(36, 20, 14, 210))
        d.ellipse((3, 3, sz - 4, sz - 4), fill=rim_col)
        d.ellipse((7, 7, sz - 8, sz - 8), fill=(52, 30, 18, 225))
        d.ellipse((9, 9, sz - 10, sz - 10), fill=fill_col)
        # subtle warm inner sheen
        d.arc((11, 11, sz - 12, sz - 12), start=200, end=330, fill=(255, 228, 168, 120), width=2)
        return img

    # Sword icon from 24_items_equip_loot.png (row 1, col 5 = glowing cyan-gold blade!)
    iw, ih = item_sheet.size
    sword_ico = crop_prop(item_sheet, (int(iw * 0.83), int(ih * 0.26), int(iw * 0.99), int(ih * 0.50)), 62)
    atk_btn = make_wood_medallion(104, rim_col=(255, 206, 86, 240), fill_col=(96, 46, 28, 195))
    atk_btn.alpha_composite(sword_ico, ((104 - sword_ico.width) // 2, (104 - sword_ico.height) // 2))
    save_png(atk_btn, "ui/btn_attack.png")

    # Jump button
    jmp_btn = make_wood_medallion(80, rim_col=(244, 214, 152, 220), fill_col=(72, 48, 34, 180))
    d = ImageDraw.Draw(jmp_btn)
    d.polygon([(40, 18), (60, 42), (48, 42), (48, 60), (32, 60), (32, 42), (20, 42)],
              fill=(255, 236, 190, 245), outline=(42, 24, 16, 255))
    save_png(jmp_btn, "ui/btn_jump.png")

    # Dash button
    dsh_btn = make_wood_medallion(76, rim_col=(110, 222, 240, 225), fill_col=(34, 58, 70, 190))
    d = ImageDraw.Draw(dsh_btn)
    d.line((16, 26, 46, 26), fill=(150, 242, 255, 240), width=4)
    d.line((22, 38, 56, 38), fill=(255, 250, 230, 255), width=5)
    d.line((16, 50, 42, 50), fill=(150, 242, 255, 240), width=4)
    d.polygon([(48, 22), (62, 38), (48, 54)], fill=(255, 250, 230, 255), outline=(24, 38, 48, 255))
    save_png(dsh_btn, "ui/btn_dash.png")

    # Skill 1: Sand Wave
    s1_btn = make_wood_medallion(68, rim_col=(255, 216, 98, 230), fill_col=(62, 50, 32, 190))
    d = ImageDraw.Draw(s1_btn)
    d.arc((12, 14, 50, 54), start=295, end=65, fill=(255, 246, 192, 255), width=7)
    d.arc((18, 18, 56, 50), start=300, end=60, fill=(255, 200, 68, 255), width=4)
    save_png(s1_btn, "ui/btn_skill1.png")

    # Skill 2: Whirlwind
    s2_btn = make_wood_medallion(68, rim_col=(244, 178, 74, 230), fill_col=(76, 46, 28, 190))
    d = ImageDraw.Draw(s2_btn)
    d.arc((14, 14, 54, 54), start=0, end=270, fill=(255, 218, 92, 255), width=5)
    d.arc((22, 22, 46, 46), start=90, end=360, fill=(130, 236, 252, 255), width=4)
    d.ellipse((30, 30, 38, 38), fill=(255, 250, 226, 255))
    save_png(s2_btn, "ui/btn_skill2.png")

    # Skill 3: Sand Shield
    s3_btn = make_wood_medallion(68, rim_col=(255, 204, 86, 230), fill_col=(48, 54, 62, 190))
    d = ImageDraw.Draw(s3_btn)
    d.polygon([(34, 14), (50, 22), (46, 44), (34, 54), (22, 44), (18, 22)],
              fill=(255, 206, 86, 235), outline=(48, 26, 16, 255))
    d.polygon([(34, 20), (43, 25), (41, 40), (34, 47), (27, 40), (25, 25)],
              fill=(110, 228, 245, 230))
    save_png(s3_btn, "ui/btn_skill3.png")

    # Potion button from 24_items_equip_loot.png (row 3, col 1 red potion)
    pot_ico = crop_prop(item_sheet, (int(iw * 0.16), int(ih * 0.74), int(iw * 0.32), int(ih * 0.99)), 42)
    pot_btn = make_wood_medallion(60, rim_col=(236, 98, 92, 230), fill_col=(68, 28, 26, 190))
    pot_btn.alpha_composite(pot_ico, ((60 - pot_ico.width) // 2, (60 - pot_ico.height) // 2))
    save_png(pot_btn, "ui/btn_potion.png")

    # Small HUD icons
    moli_ico = crop_prop(item_sheet, (int(iw * 0.84), int(ih * 0.74), int(iw * 0.99), int(ih * 0.99)), 24)
    save_png(moli_ico, "ui/hud_moli_icon.png")
    save_png(premul_resize(pot_ico, (22, 22)), "ui/hud_potion_icon.png")


def main():
    ensure_dir(OUT)
    extract_characters_and_vfx()
    extract_modular_tileset()
    extract_parallax()
    extract_props_and_ui()
    print("DONE extracting all HD-2D modular assets to", OUT)


if __name__ == "__main__":
    main()
