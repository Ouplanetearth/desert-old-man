#!/usr/bin/env python3
"""
Extract & clean ALL V3 VFX + 6 new Void Boss master sheets using Image.NEAREST ONLY.
- Reverses exact Gemini 4-point star watermark alpha mask at bottom-right corner
- Outer-border BFS flood-fill + alpha threshold removing #000000 background cleanly
- Separates additive glow layers (bridge cracks, pillar runes, brazier flame)
- Fixes old VFX clipping (vfx_sand_wave, vfx_flame, vfx_burst, vfx_shield, parry_burst_2f)
- Generates distinct blue-white pixel-bordered btn_parry.png
- Saves visual verification sheet to $TMPDIR/v3_void_preview.png
"""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = "/sdcard/dom-godot4"
DARK = os.path.join(ROOT, "assets/dark_sheets")
OUT_SPR = os.path.join(ROOT, "assets/pixel16/sprites")
OUT_VFX = os.path.join(ROOT, "assets/pixel16/vfx")
OUT_ENV = os.path.join(ROOT, "assets/pixel16/env")
OUT_UI = os.path.join(ROOT, "assets/pixel16/ui")
OUT_FR = os.path.join(ROOT, "assets/pixel16/frames")

for d in (OUT_SPR, OUT_VFX, OUT_ENV, OUT_UI, OUT_FR):
    os.makedirs(d, exist_ok=True)


def build_watermark_mask_2688():
    """Extract exact white-alpha map of Gemini 4-point star from pure-black corner of sheet_oldman_thrown_getup.png."""
    im = Image.open(os.path.join(DARK, "sheet_oldman_thrown_getup.png")).convert("RGB")
    px = im.load()
    mask = {}
    for y in range(1340, 1465):
        for x in range(2515, 2640):
            r, g, b = px[x, y]
            v = max(r, g, b)
            if v >= 10 and abs(r - g) <= 6 and abs(g - b) <= 6:
                mask[(x, y)] = (r + g + b) / 3.0
    print(f"WM mask 2688: {len(mask)} px")
    return mask


def remove_watermark(im: Image.Image, wm_mask: dict, zero_residual_thr: int = 24) -> Image.Image:
    out = im.copy().convert("RGB")
    if out.size != (2688, 1512):
        return out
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
        if max(nr, ng, nb) <= zero_residual_thr:
            nr = ng = nb = 0
        px[x, y] = (nr, ng, nb)
    # Also wipe faint neutral residual halo strictly around the watermark star if not saturated art
    for y in range(1346, 1456):
        for x in range(2522, 2630):
            r, g, b = px[x, y]
            mx = max(r, g, b)
            sat = mx - min(r, g, b)
            if mx > 0 and mx <= 32 and sat <= 8 and (x, y) in wm_mask:
                px[x, y] = (0, 0, 0)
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
        idx_b = (h - 1) * w + x
        if is_bg(x, h - 1) and not vis[idx_b]:
            vis[idx_b] = 1
            q.append((x, h - 1))
    for y in range(h):
        idx_l = y * w
        if is_bg(0, y) and not vis[idx_l]:
            vis[idx_l] = 1
            q.append((0, y))
        idx_r = y * w + (w - 1)
        if is_bg(w - 1, y) and not vis[idx_r]:
            vis[idx_r] = 1
            q.append((w - 1, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                ii = ny * w + nx
                if not vis[ii] and is_bg(nx, ny):
                    vis[ii] = 1
                    q.append((nx, ny))
    return rgba


def remove_enclosed_black(rgba: Image.Image, thr: int = 16, min_area: int = 24) -> Image.Image:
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


def clean_add_vfx(im: Image.Image, hard_thr: int = 18, ramp_hi: int = 62) -> Image.Image:
    """For BLEND_MODE_ADD fire/magic/light: eliminate dark square halo completely."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            mx = max(r, g, b)
            if mx <= hard_thr:
                px[x, y] = (0, 0, 0, 0)
            elif mx < ramp_hi:
                t = (mx - hard_thr) / float(ramp_hi - hard_thr)
                px[x, y] = (r, g, b, int(round(255.0 * t * (a / 255.0))))
            else:
                px[x, y] = (r, g, b, a)
    return rgba


def remove_specks(rgba: Image.Image, min_area: int = 6) -> Image.Image:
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


def trim_alpha(im: Image.Image, pad: int = 0) -> Image.Image:
    bb = im.getbbox()
    if not bb:
        return im
    x0 = max(0, bb[0] - pad)
    y0 = max(0, bb[1] - pad)
    x1 = min(im.width, bb[2] + pad)
    y1 = min(im.height, bb[3] + pad)
    return im.crop((x0, y0, x1, y1))


def make_strip(crops: list, fw: int, fh: int, out_path: str, align_bottom: bool = False, bottom_pad: int = 0, pad: int = 4, scale_override: float = None):
    max_w = max(c.width for c in crops)
    max_h = max(c.height for c in crops)
    scale = scale_override if scale_override is not None else min((fw - pad) / float(max_w), (fh - pad) / float(max_h))
    strip = Image.new("RGBA", (fw * len(crops), fh), (0, 0, 0, 0))
    sizes = []
    for i, c in enumerate(crops):
        nw = max(1, min(fw, int(round(c.width * scale))))
        nh = max(1, min(fh, int(round(c.height * scale))))
        res = c.resize((nw, nh), Image.NEAREST)
        ox = i * fw + (fw - nw) // 2
        oy = (fh - bottom_pad - nh) if align_bottom else (fh - nh) // 2
        strip.paste(res, (ox, oy), res)
        sizes.append((nw, nh))
    strip.save(out_path)
    print(f"Saved {os.path.relpath(out_path, ROOT)} {strip.size} fw={fw} fh={fh} scale={scale:.4f} sizes={sizes}")
    return scale


def write_sprite_frames(name: str, tex_path: str, frame_defs: list, anims: list):
    out_p = os.path.join(OUT_FR, f"{name}.tres")
    load_steps = 2 + len(frame_defs)
    lines = [f'[gd_resource type="SpriteFrames" load_steps={load_steps} format=3]', '']
    lines.append(f'[ext_resource type="Texture2D" path="{tex_path}" id="tex_0"]')
    lines.append('')
    for fi, (x, y, w, h) in enumerate(frame_defs):
        lines += [
            f'[sub_resource type="AtlasTexture" id="AtlasTexture_{fi}"]',
            'atlas = ExtResource("tex_0")',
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
    print(f"Saved frames/{name}.tres")


# ============================================================
# 1. FIX OLD VFX (sheet_boss_vfx.png + parry_burst_2f + btn_parry)
# ============================================================
def fix_old_vfx(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_boss_vfx.png")), wm_mask, zero_residual_thr=28)

    # Row 0: Slash 4 frames (cols 1..4) -> 48x48
    slash_cols = [(1636, 1804), (1896, 2064), (2156, 2336), (2384, 2608)]
    slash_crops = [trim_alpha(clean_add_vfx(flood_remove_bg(src.crop((x0, 40, x1, 272)), thr=22), hard_thr=18, ramp_hi=52)) for x0, x1 in slash_cols]
    make_strip(slash_crops, 48, 48, os.path.join(OUT_VFX, "vfx_slash_4f.png"), align_bottom=False, pad=4)

    # Row 1: Sand Wave 5 frames -> generous horizontal & vertical padding (ZERO edge clipping!)
    wave_cols = [(1330, 1584), (1588, 1840), (1844, 2100), (2102, 2356), (2358, 2616)]
    wave_crops = []
    for x0, x1 in wave_cols:
        sub = flood_remove_bg(src.crop((x0, 290, x1, 512)), thr=26)
        sub = remove_enclosed_black(sub, thr=20, min_area=10)
        sub = remove_specks(sub, min_area=3)
        wave_crops.append(trim_alpha(sub))
    # Preserve exact left/right side margins so crest & droplets NEVER clip!
    make_strip(wave_crops, 56, 40, os.path.join(OUT_VFX, "vfx_sand_wave.png"), align_bottom=True, bottom_pad=0, pad=4)

    # Row 2: Whirlwind 5 frames -> 48x48, remove dark interior pockets
    whirl_cols = [(1376, 1544), (1624, 1808), (1868, 2072), (2108, 2344), (2360, 2608)]
    whirl_crops = []
    for x0, x1 in whirl_cols:
        sub = flood_remove_bg(src.crop((x0, 520, x1, 756)), thr=22)
        sub = remove_enclosed_black(sub, thr=22, min_area=6)
        sub = remove_specks(sub, min_area=4)
        whirl_crops.append(trim_alpha(sub))
    make_strip(whirl_crops, 48, 48, os.path.join(OUT_VFX, "vfx_whirlwind.png"), align_bottom=True, bottom_pad=2, pad=4)

    # Row 3: Shield 5 frames -> 48x48, clean enclosed black pockets cleanly!
    shield_cols = [(1376, 1538), (1620, 1808), (1868, 2076), (2112, 2344), (2364, 2608)]
    shield_crops = []
    for x0, x1 in shield_cols:
        sub = flood_remove_bg(src.crop((x0, 760, x1, 1004)), thr=26)
        sub = remove_enclosed_black(sub, thr=28, min_area=4)
        sub = remove_specks(sub, min_area=4)
        shield_crops.append(trim_alpha(sub))
    make_strip(shield_crops, 48, 48, os.path.join(OUT_VFX, "vfx_shield.png"), align_bottom=False, pad=4)

    # Row 4: Flame pillar 5 frames -> 48x52 with generous TOP margin (ZERO flat cropped tops!)
    flame_cols = [(1380, 1536), (1624, 1808), (1864, 2080), (2112, 2348), (2364, 2608)]
    flame_crops = []
    for x0, x1 in flame_cols:
        sub = src.crop((x0, 992, x1, 1236))
        sub = clean_add_vfx(sub, hard_thr=22, ramp_hi=68)
        sub = remove_specks(sub, min_area=4)
        flame_crops.append(trim_alpha(sub))
    make_strip(flame_crops, 48, 52, os.path.join(OUT_VFX, "vfx_flame.png"), align_bottom=True, bottom_pad=1, pad=4)

    # Row 5: Burst 5 frames -> watermark reversed FIRST so frame 4 keeps ALL rays!
    burst_cols = [(1376, 1540), (1612, 1816), (1852, 2088), (2100, 2356), (2358, 2616)]
    burst_crops = []
    for i, (x0, x1) in enumerate(burst_cols):
        sub = src.crop((x0, 1240, x1, 1488))
        # Use luminance alpha ramp cleanly to strip ALL dark brown/black boxes
        sub = clean_add_vfx(sub, hard_thr=26, ramp_hi=80)
        sub = remove_specks(sub, min_area=3)
        burst_crops.append(trim_alpha(sub))
    make_strip(burst_crops, 48, 48, os.path.join(OUT_VFX, "vfx_burst.png"), align_bottom=False, pad=4)

    # Clean parry_burst_2f.png (strip dark brown halo completely!)
    pb = Image.open(os.path.join(OUT_VFX, "parry_burst_2f.png")).convert("RGBA")
    px = pb.load()
    for y in range(pb.height):
        for x in range(pb.width):
            r, g, b, a = px[x, y]
            # Dark brown halo around white-gold parry star has low brightness & low blue
            mx = max(r, g, b)
            if mx < 72 or (mx < 115 and b < 32):
                px[x, y] = (0, 0, 0, 0)
            elif mx < 145:
                t = (mx - 72) / 73.0
                px[x, y] = (r, g, b, int(round(255.0 * t * (a / 255.0))))
    pb.save(os.path.join(OUT_VFX, "parry_burst_2f.png"))
    print("Cleaned vfx/parry_burst_2f.png")

    # Build distinct blue-white pixel-bordered btn_parry.png from btn_skill3.png
    s3 = Image.open(os.path.join(OUT_UI, "btn_skill3.png")).convert("RGBA")
    w, h = s3.size
    bp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sp = s3.load()
    pp = bp.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = sp[x, y]
            if a == 0:
                continue
            lum = (0.299 * r + 0.587 * g + 0.114 * b)
            # Recolor gold shield into crisp cool silver-cyan-white parry shield
            nr = int(min(255, lum * 0.72 + 18))
            ng = int(min(255, lum * 1.02 + 34))
            nb = int(min(255, lum * 1.24 + 54))
            pp[x, y] = (nr, ng, nb, a)
    # Crisp 2px blue-white outer highlight frame (pixel-sharp, zero anti-aliasing)
    draw = ImageDraw.Draw(bp)
    draw.rectangle((0, 0, w - 1, h - 1), outline=(215, 245, 255, 255))
    draw.rectangle((1, 1, w - 2, h - 2), outline=(105, 195, 255, 245))
    # Tiny bright white corner rivets
    for cx, cy in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        pp[cx, cy] = (245, 252, 255, 255)
    bp.save(os.path.join(OUT_UI, "btn_parry.png"))
    print(f"Saved ui/btn_parry.png {bp.size}")


# ============================================================
# 2. sheet_void_portal_hand.png (2x4 = 8 frames)
# ============================================================
def extract_void_portal(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_void_portal_hand.png")), wm_mask)
    boxes = [
        # Row 0: rift, swirl, full portal, hand emerge 1
        (20, 90, 650, 730),
        (690, 90, 1320, 730),
        (1340, 90, 1990, 730),
        (2005, 90, 2660, 730),
        # Row 1: hand reach 2, hand grab/clench, yank back, red-white flash burst
        (20, 790, 660, 1450),
        (675, 790, 1330, 1450),
        (1355, 790, 2005, 1450),
        (2020, 790, 2665, 1450),
    ]
    crops = []
    for i, b in enumerate(boxes):
        sub = src.crop(b)
        if i in (0, 1, 2, 7):
            # Pure glowing portal / flash frames -> clean additive luminance alpha
            rgba = clean_add_vfx(sub, hard_thr=18, ramp_hi=52)
        else:
            # Hand + glowing red portal frames -> preserve solid dark demonic hand with crisp flood-fill!
            rgba = flood_remove_bg(sub, thr=16)
            rgba = remove_enclosed_black(rgba, thr=14, min_area=40)
        rgba = remove_specks(rgba, min_area=6)
        crops.append(trim_alpha(rgba))
    fw, fh = 128, 112
    # Normalize portal frames consistently (scale from max frame)
    make_strip(crops, fw, fh, os.path.join(OUT_VFX, "void_portal_8f.png"), align_bottom=False, pad=4)


# ============================================================
# 3. sheet_oldman_thrown_getup.png (2x4 = 8 frames, EXACT hero height ~28px!)
# ============================================================
def extract_oldman_thrown(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_oldman_thrown_getup.png")), wm_mask)
    boxes = [
        # Row 0: yanked, tumbling, sliding dust, kneeling panting
        (60, 120, 660, 700),
        (700, 120, 1320, 700),
        (1335, 120, 2020, 700),
        (2040, 120, 2640, 700),
        # Row 1: sword planted, pushing up, standing low, sword glint ready
        (60, 840, 660, 1420),
        (700, 840, 1320, 1420),
        (1360, 840, 2000, 1420),
        (2030, 840, 2645, 1420),
    ]
    crops = []
    for b in boxes:
        rgba = flood_remove_bg(src.crop(b), thr=16)
        rgba = remove_enclosed_black(rgba, thr=12, min_area=24)
        rgba = remove_specks(rgba, min_area=8)
        crops.append(trim_alpha(rgba))
    # Match EXACT height of hero_move.png standing frame (28px tall!)
    # Frame 6 is standing straight old man; frame 7 is low ready stance with glint!
    stand_h = crops[6].height
    scale = 28.0 / float(stand_h)
    fw, fh = 56, 40
    # Ensure widest frame fits cleanly inside fw
    max_w = max(c.width for c in crops)
    if max_w * scale > fw - 2:
        scale = (fw - 2) / float(max_w)
    make_strip(crops, fw, fh, os.path.join(OUT_SPR, "oldman_thrown_8f.png"), align_bottom=True, bottom_pad=2, pad=2, scale_override=scale)
    write_sprite_frames(
        "oldman_thrown_frames",
        "res://assets/pixel16/sprites/oldman_thrown_8f.png",
        [(i * fw, 0, fw, fh) for i in range(8)],
        [
            ("grabbed", [0], 2.0, True),
            ("falling", [1], 2.0, True),
            ("sliding", [2], 2.0, True),
            ("kneeling", [3], 2.0, True),
            ("plant_sword", [4], 2.0, True),
            ("push_up", [5], 2.0, True),
            ("stand", [6], 2.0, True),
            ("ready_glint", [7], 2.0, True),
        ]
    )


# ============================================================
# 4. sheet_true_boss_eye_bg.png (2x4 = 8 frames + separate tracking pupil)
# ============================================================
def extract_true_boss_eye(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_true_boss_eye_bg.png")), wm_mask)
    boxes = [
        # Row 0: 0 idle, 1 charge rune ring, 2 hurt cracking, 3 phase2 enraged flame
        (20, 40, 660, 756),
        (680, 40, 1330, 756),
        (1345, 40, 2005, 756),
        (2020, 40, 2678, 756),
        # Row 1: 4 detached eyeball/pupil, 5 shatter explode, 6 void collapse swirl, 7 ash smoke fade
        (60, 780, 620, 1480),
        (660, 780, 1340, 1480),
        (1355, 780, 2005, 1480),
        (2040, 780, 2650, 1480),
    ]
    crops = []
    for i, b in enumerate(boxes):
        sub = src.crop(b)
        if i in (5, 6, 7):
            # Death VFX frames: smooth alpha removal so embers & void swirls never show black squares
            rgba = clean_add_vfx(sub, hard_thr=16, ramp_hi=46)
        else:
            rgba = flood_remove_bg(sub, thr=16)
            rgba = remove_enclosed_black(rgba, thr=14, min_area=40)
        rgba = remove_specks(rgba, min_area=4 if i == 7 else 8)
        crops.append(trim_alpha(rgba))

    fw, fh = 152, 152
    make_strip(crops, fw, fh, os.path.join(OUT_SPR, "eye_boss_8f.png"), align_bottom=False, pad=4)

    # Save crisp standalone detached tracking eyeball (frame 4) scaled nicely to sit inside the eye socket!
    # In frame 0 (idle eye), socket height is roughly ~35% of total frame height -> ~42px tall eyeball
    pupil = crops[4]
    ps = 40.0 / float(max(pupil.width, pupil.height))
    pupil_out = pupil.resize((max(1, int(round(pupil.width * ps))), max(1, int(round(pupil.height * ps)))), Image.NEAREST)
    pupil_out.save(os.path.join(OUT_SPR, "eye_boss_pupil.png"))
    print(f"Saved sprites/eye_boss_pupil.png {pupil_out.size}")

    write_sprite_frames(
        "eye_boss_frames",
        "res://assets/pixel16/sprites/eye_boss_8f.png",
        [(i * fw, 0, fw, fh) for i in range(8)],
        [
            ("idle", [0], 2.0, True),
            ("charge", [1], 4.0, True),
            ("hurt", [2], 6.0, False),
            ("phase2", [3], 4.0, True),
            ("pupil", [4], 2.0, True),
            ("die_shatter", [5], 4.0, False),
            ("die_swirl", [6], 4.0, False),
            ("die_ash", [7], 4.0, False),
        ]
    )


# ============================================================
# 5. sheet_boss_tentacle_slam.png (2x4 = 8 frames, bottom-aligned!)
# ============================================================
def extract_tentacle(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_boss_tentacle_slam.png")), wm_mask)
    boxes = [
        # Row 0: 0 rising, 1 tip charge red, 2 slamming arc, 3 impact ground smash
        (30, 30, 650, 760),
        (680, 30, 1310, 760),
        (1340, 30, 2005, 760),
        (2015, 30, 2680, 760),
        # Row 1: 4 stuck trembling, 5 slashed spark hit, 6 cracked bleeding smoke, 7 retracting up
        (0, 810, 670, 1500),
        (675, 810, 1340, 1500),
        (1345, 810, 2010, 1500),
        (2015, 810, 2660, 1500),
    ]
    crops = []
    for b in boxes:
        sub = src.crop(b)
        rgba = flood_remove_bg(sub, thr=16)
        rgba = remove_enclosed_black(rgba, thr=12, min_area=36)
        rgba = remove_specks(rgba, min_area=6)
        crops.append(trim_alpha(rgba))
    # Shared scale so rock base stays consistent size from rising -> stuck -> retracting!
    fw, fh = 104, 96
    make_strip(crops, fw, fh, os.path.join(OUT_SPR, "boss_tentacle_8f.png"), align_bottom=True, bottom_pad=0, pad=2)
    write_sprite_frames(
        "boss_tentacle_frames",
        "res://assets/pixel16/sprites/boss_tentacle_8f.png",
        [(i * fw, 0, fw, fh) for i in range(8)],
        [
            ("rise", [0], 2.0, True),
            ("charge", [1], 4.0, True),
            ("slam_arc", [2], 8.0, False),
            ("impact", [3], 8.0, False),
            ("stuck", [4], 2.0, True),
            ("hit_spark", [5], 8.0, False),
            ("cracked", [6], 4.0, True),
            ("retract", [7], 4.0, False),
        ]
    )


# ============================================================
# 6. sheet_boss_sky_magic_vfx.png (8 clean trimmed individual VFX PNGs)
# ============================================================
def extract_sky_magic(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_boss_sky_magic_vfx.png")), wm_mask)
    defs = [
        # (filename, box, target_max_dim, hard_thr, ramp_hi)
        ("sky_magic_circle.png", (20, 60, 650, 740), 76, 16, 48),
        ("sky_meteor.png",       (740, 60, 1340, 740), 54, 18, 56),
        ("sky_spear.png",        (1420, 60, 1980, 740), 58, 16, 48),
        ("sky_lightning.png",    (2060, 40, 2650, 760), 184, 16, 46),
        ("sky_impact_1.png",     (40, 860, 640, 1440), 68, 16, 48),
        ("sky_impact_2.png",     (680, 860, 1320, 1440), 78, 16, 52),
        ("sky_impact_3.png",     (1360, 860, 1980, 1440), 72, 16, 48),
        ("sky_shockwave.png",    (2005, 860, 2685, 1460), 86, 16, 48),
    ]
    for fn, box, target, hthr, rhi in defs:
        sub = src.crop(box)
        rgba = clean_add_vfx(sub, hard_thr=hthr, ramp_hi=rhi)
        rgba = remove_specks(rgba, min_area=4)
        rgba = trim_alpha(rgba, pad=2)
        s = target / float(max(rgba.width, rgba.height))
        nw = max(1, int(round(rgba.width * s)))
        nh = max(1, int(round(rgba.height * s)))
        out = rgba.resize((nw, nh), Image.NEAREST)
        out.save(os.path.join(OUT_VFX, fn))
        print(f"Saved vfx/{fn} {out.size}")


# ============================================================
# 7. sheet_boss_arena_bg.png (obsidian bridge, pillar, brazier, island, steps + glow masks!)
# ============================================================
def extract_red_glow_mask(rgba: Image.Image) -> Image.Image:
    """Isolate glowing red/orange cracks or runes into a crisp pure-additive glow PNG."""
    out = Image.new("RGBA", rgba.size, (0, 0, 0, 0))
    ip = rgba.load()
    op = out.load()
    for y in range(rgba.height):
        for x in range(rgba.width):
            r, g, b, a = ip[x, y]
            if a < 10:
                continue
            redness = r - max(g, b)
            if r >= 115 and redness >= 38:
                # boost warm glow intensity cleanly
                alpha = int(min(255, max(0, (r - 95) * 2.0)))
                op[x, y] = (min(255, int(r * 1.15)), int(g * 0.85), int(b * 0.6), alpha)
    return out


def extract_arena_bg(wm_mask: dict):
    src = remove_watermark(Image.open(os.path.join(DARK, "sheet_boss_arena_bg.png")), wm_mask)

    # 1. Obsidian cracked bridge (top full width)
    br = flood_remove_bg(src.crop((100, 50, 2590, 490)), thr=16)
    br = remove_enclosed_black(br, thr=12, min_area=40)
    br = remove_specks(br, min_area=8)
    br = trim_alpha(br)
    # Resize to 480px wide so bridge spans nicely with crisp thick slabs (walkable deck tiles seamlessly!)
    bs = 480.0 / float(br.width)
    br_out = br.resize((480, max(1, int(round(br.height * bs)))), Image.NEAREST)
    br_out.save(os.path.join(OUT_ENV, "void_bridge.png"))
    br_glow = extract_red_glow_mask(br_out)
    br_glow.save(os.path.join(OUT_ENV, "void_bridge_glow.png"))
    print(f"Saved env/void_bridge.png {br_out.size} + glow")

    # 2. Broken rune stone pillar (bottom-left)
    pl = flood_remove_bg(src.crop((120, 480, 610, 1485)), thr=16)
    pl = remove_enclosed_black(pl, thr=12, min_area=30)
    pl = remove_specks(pl, min_area=8)
    pl = trim_alpha(pl)
    ps = 136.0 / float(pl.height)
    pl_out = pl.resize((max(1, int(round(pl.width * ps))), 136), Image.NEAREST)
    pl_out.save(os.path.join(OUT_ENV, "void_pillar.png"))
    pl_glow = extract_red_glow_mask(pl_out)
    pl_glow.save(os.path.join(OUT_ENV, "void_pillar_glow.png"))
    print(f"Saved env/void_pillar.png {pl_out.size} + glow")

    # 3. Red fire brazier (bottom-mid) -> split base stone bowl vs flickering flame!
    bz = flood_remove_bg(src.crop((710, 820, 1140, 1485)), thr=16)
    bz = remove_enclosed_black(bz, thr=12, min_area=20)
    bz = remove_specks(bz, min_area=6)
    bz = trim_alpha(bz)
    bzs = 68.0 / float(bz.height)
    bz_out = bz.resize((max(1, int(round(bz.width * bzs))), 68), Image.NEAREST)
    bz_out.save(os.path.join(OUT_ENV, "void_brazier.png"))
    # Separate pure flame (upper ~48% bright red pixels) vs stone base
    bz_base = Image.new("RGBA", bz_out.size, (0, 0, 0, 0))
    bz_flame = Image.new("RGBA", bz_out.size, (0, 0, 0, 0))
    ip = bz_out.load()
    bp = bz_base.load()
    fp = bz_flame.load()
    split_y = int(bz_out.height * 0.48)
    for y in range(bz_out.height):
        for x in range(bz_out.width):
            r, g, b, a = ip[x, y]
            if a == 0:
                continue
            if y < split_y and r >= 80 and (r - b) >= 28:
                fp[x, y] = (r, g, b, a)
            else:
                bp[x, y] = (r, g, b, a)
    bz_base.save(os.path.join(OUT_ENV, "void_brazier_base.png"))
    bz_flame.save(os.path.join(OUT_ENV, "void_brazier_flame.png"))
    print(f"Saved env/void_brazier*.png {bz_out.size}")

    # 4. Floating obsidian rock island (bottom-right upper)
    isl = flood_remove_bg(src.crop((1230, 560, 2550, 1140)), thr=16)
    isl = remove_enclosed_black(isl, thr=12, min_area=25)
    isl = remove_specks(isl, min_area=6)
    isl = trim_alpha(isl)
    iss = 132.0 / float(isl.width)
    isl_out = isl.resize((132, max(1, int(round(isl.height * iss)))), Image.NEAREST)
    isl_out.save(os.path.join(OUT_ENV, "void_island.png"))
    print(f"Saved env/void_island.png {isl_out.size}")

    # 5. Low stone steps (bottom-right lower)
    st = flood_remove_bg(src.crop((1230, 1180, 2580, 1485)), thr=16)
    st = remove_enclosed_black(st, thr=12, min_area=25)
    st = remove_specks(st, min_area=8)
    st = trim_alpha(st)
    sts = 148.0 / float(st.width)
    st_out = st.resize((148, max(1, int(round(st.height * sts)))), Image.NEAREST)
    st_out.save(os.path.join(OUT_ENV, "void_steps.png"))
    print(f"Saved env/void_steps.png {st_out.size}")


# ============================================================
# 8. Visual verification contact sheet in $TMPDIR
# ============================================================
def make_preview():
    tmp = os.environ.get("TMPDIR", "/data/user/0/ai.antigem/files/usr/tmp")
    canvas = Image.new("RGBA", (960, 760), (28, 16, 24, 255))
    y = 8

    def paste_fit(path, x, y_pos, max_w, max_h):
        im = Image.open(path).convert("RGBA")
        s = min(1.0, max_w / float(im.width), max_h / float(im.height))
        if s < 1.0:
            im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.NEAREST)
        canvas.paste(im, (x, y_pos), im)
        return im.height

    # Row 1: fixed old VFX + btn_parry
    x = 8
    for fn in ("vfx_sand_wave.png", "vfx_flame.png", "vfx_burst.png", "vfx_shield.png", "parry_burst_2f.png"):
        paste_fit(os.path.join(OUT_VFX, fn), x, y, 175, 48)
        x += 180
    paste_fit(os.path.join(OUT_UI, "btn_parry.png"), 912, y, 36, 36)
    y += 58

    # Row 2: void portal 8f
    y += paste_fit(os.path.join(OUT_VFX, "void_portal_8f.png"), 8, y, 944, 100) + 10

    # Row 3: oldman thrown 8f (x2 zoomed so easy to see!)
    om = Image.open(os.path.join(OUT_SPR, "oldman_thrown_8f.png")).convert("RGBA")
    om2 = om.resize((om.width * 2, om.height * 2), Image.NEAREST)
    canvas.paste(om2, (8, y), om2)
    y += om2.height + 10

    # Row 4: eye boss 8f
    y += paste_fit(os.path.join(OUT_SPR, "eye_boss_8f.png"), 8, y, 944, 120) + 10

    # Row 5: tentacle 8f
    y += paste_fit(os.path.join(OUT_SPR, "boss_tentacle_8f.png"), 8, y, 944, 100) + 10

    # Row 6: sky magic individual
    x = 8
    max_h = 0
    for fn in ("sky_magic_circle.png", "sky_meteor.png", "sky_spear.png", "sky_lightning.png", "sky_impact_1.png", "sky_impact_2.png", "sky_impact_3.png", "sky_shockwave.png"):
        h = paste_fit(os.path.join(OUT_VFX, fn), x, y, 110, 110)
        max_h = max(max_h, h)
        x += 116
    y += max_h + 10

    # Row 7: arena bg pieces
    x = 8
    for fn, mw in (("void_bridge.png", 360), ("void_pillar.png", 70), ("void_brazier.png", 60), ("void_island.png", 140), ("void_steps.png", 140)):
        paste_fit(os.path.join(OUT_ENV, fn), x, y, mw, 110)
        x += mw + 14

    out_p = os.path.join(tmp, "v3_void_preview.png")
    canvas.save(out_p)
    print(f"PREVIEW -> {out_p}")


if __name__ == "__main__":
    wm = build_watermark_mask_2688()
    fix_old_vfx(wm)
    extract_void_portal(wm)
    extract_oldman_thrown(wm)
    extract_true_boss_eye(wm)
    extract_tentacle(wm)
    extract_sky_magic(wm)
    extract_arena_bg(wm)
    make_preview()
    print("DONE V3 EXTRACTION!")
