#!/usr/bin/env python3
"""
Extract modular 16-bit pixel-art assets from the 4 new sheets in assets/dark_sheets/
and clean dark halos from existing ADD-blended VFX.
STRICT RULES:
- Image.NEAREST ONLY (no bilinear/lanczos).
- Outer-border BFS flood-fill black background removal (#000000), keeping dark outlines.
- Remove bottom-right Gemini diamond watermarks.
- No hand-drawing of sprites/icons/characters/UI.
"""
import os
from collections import deque
from PIL import Image

ROOT = "/sdcard/dom-godot4"
DARK = os.path.join(ROOT, "assets/dark_sheets")
OUT_SPR = os.path.join(ROOT, "assets/pixel16/sprites")
OUT_VFX = os.path.join(ROOT, "assets/pixel16/vfx")
OUT_ENV = os.path.join(ROOT, "assets/pixel16/env")
OUT_UI = os.path.join(ROOT, "assets/pixel16/ui")

for d in (OUT_SPR, OUT_VFX, OUT_ENV, OUT_UI):
    os.makedirs(d, exist_ok=True)


def flood_remove_bg(im: Image.Image, thr: int = 18) -> Image.Image:
    """BFS flood-fill from image border removing near-black background."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    q = deque()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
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


def clamp_vfx_black(path: str, thr: int = 28) -> int:
    """Clamp dark halo pixels (max(r,g,b) < thr) to pure black (0,0,0) for clean ADD blending."""
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    px = im.load()
    changed = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                px[x, y] = (0, 0, 0, 255)
            elif max(r, g, b) < thr:
                px[x, y] = (0, 0, 0, 255)
                changed += 1
    im.save(path)
    return changed


def erase_rect(im: Image.Image, box):
    px = im.load()
    x0, y0, x1, y1 = box
    w, h = im.size
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            px[x, y] = (0, 0, 0)


def fit_nearest(im: Image.Image, max_w: int, max_h: int) -> Image.Image:
    w, h = im.size
    s = min(max_w / w, max_h / h)
    nw = max(1, int(round(w * s)))
    nh = max(1, int(round(h * s)))
    return im.resize((nw, nh), Image.NEAREST)


def non_transparent_count(im: Image.Image) -> int:
    px = im.getdata()
    return sum(1 for p in px if len(p) == 4 and p[3] > 0)


def step1_clean_existing_vfx():
    print("[1] Cleaning dark halos on existing ADD VFX (max(r,g,b) < 28 -> 0,0,0)...")
    for fn in [
        "vfx_slash_4f.png",
        "vfx_slash.png",
        "vfx_sand_wave.png",
        "vfx_whirlwind.png",
        "vfx_shield.png",
        "vfx_flame.png",
        "vfx_burst.png",
    ]:
        p = os.path.join(OUT_VFX, fn)
        if os.path.exists(p):
            c = clamp_vfx_black(p, 28)
            print(f"  cleaned {fn}: clamped={c}")


def step2_extract_kuisar_12f():
    print("[2] Extracting sheet_boss_kuisar_anim.png (12 frames, bottom-center)...")
    src = Image.open(os.path.join(DARK, "sheet_boss_kuisar_anim.png")).convert("RGB")
    # Erase Gemini diamond watermark below row 1 col 5 (bottom-right)
    erase_rect(src, (1190, 628, 1266, 700))

    boxes = [
        # Row 0: Phase 1 (idle0, idle1, telegraph, cleave, dash, stagger)
        (42, 114, 210, 346),
        (242, 114, 418, 346),
        (428, 86, 608, 350),
        (624, 112, 872, 350),
        (878, 170, 1140, 348),
        (1142, 146, 1312, 350),
        # Row 1: Phase 2 (idle0, idle1, charge0, charge1, slam, stagger)
        (40, 456, 212, 648),
        (248, 452, 428, 652),
        (466, 464, 652, 626),
        (670, 436, 880, 654),
        (886, 452, 1128, 672),
        (1150, 466, 1304, 636),
    ]
    fw, fh = 104, 96
    # Use a single uniform scale based on tallest/widest frame so Boss size stays consistent
    max_src_h = max(b[3] - b[1] for b in boxes)
    scale = (fh - 4) / max_src_h  # ~0.348

    strip = Image.new("RGBA", (fw * 12, fh), (0, 0, 0, 0))
    counts = []
    for i, box in enumerate(boxes):
        crop = src.crop(box)
        rgba = flood_remove_bg(crop, thr=16)
        nw = max(1, min(fw, int(round(rgba.width * scale))))
        nh = max(1, min(fh, int(round(rgba.height * scale))))
        resized = rgba.resize((nw, nh), Image.NEAREST)
        ox = i * fw + (fw - nw) // 2
        oy = fh - nh
        strip.paste(resized, (ox, oy), resized)
        counts.append(non_transparent_count(resized))

    out = os.path.join(OUT_SPR, "kuisar_anim_12f.png")
    strip.save(out)
    print(f"  saved kuisar_anim_12f.png {strip.size} fw={fw} fh={fh} px={counts}")


def step3_extract_env_fx_anim():
    print("[3] Extracting sheet_env_fx_anim.png (torch, banner, rune, dust, parry)...")
    src = Image.open(os.path.join(DARK, "sheet_env_fx_anim.png")).convert("RGB")
    # Remove Gemini diamond watermark overlapping right side of parry burst frame 2 (row 3 col 3)
    # Only erase gray neutral pixels inside that bottom-right region while keeping golden starburst pixels!
    px = src.load()
    for y in range(658, 706):
        for x in range(1196, 1244):
            r, g, b = px[x, y]
            # Gemini watermark is low-saturation gray/white (r-b small), starburst is gold/warm (r > b + 35)
            if abs(r - g) < 16 and abs(g - b) < 18 and max(r, g, b) > 55 and r - b < 28:
                px[x, y] = (0, 0, 0)

    def make_strip(boxes, fw, fh, out_path, add_mode=False, align_bottom=True):
        if add_mode:
            strip = Image.new("RGBA", (fw * len(boxes), fh), (0, 0, 0, 255))
        else:
            strip = Image.new("RGBA", (fw * len(boxes), fh), (0, 0, 0, 0))
        counts = []
        max_h = max(b[3] - b[1] for b in boxes)
        max_w = max(b[2] - b[0] for b in boxes)
        scale = min((fw - 2) / max_w, (fh - 2) / max_h)
        for i, box in enumerate(boxes):
            crop = src.crop(box)
            if add_mode:
                rgba = crop.convert("RGBA")
                p = rgba.load()
                for yy in range(rgba.height):
                    for xx in range(rgba.width):
                        r, g, b, _ = p[xx, yy]
                        if max(r, g, b) < 28:
                            p[xx, yy] = (0, 0, 0, 255)
            else:
                rgba = flood_remove_bg(crop, thr=16)
            nw = max(1, int(round(rgba.width * scale)))
            nh = max(1, int(round(rgba.height * scale)))
            res = rgba.resize((nw, nh), Image.NEAREST)
            ox = i * fw + (fw - nw) // 2
            oy = (fh - nh) if align_bottom else (fh - nh) // 2
            if add_mode:
                strip.paste(res, (ox, oy))
            else:
                strip.paste(res, (ox, oy), res)
            counts.append(non_transparent_count(res) if not add_mode else nw * nh)
        strip.save(out_path)
        print(f"  saved {os.path.basename(out_path)} {strip.size} fw={fw} fh={fh} px={counts}")

    # Torch 4f (~28px tall)
    make_strip(
        [(120, 34, 204, 180), (456, 22, 542, 180), (792, 20, 892, 180), (1128, 20, 1214, 180)],
        24, 34, os.path.join(OUT_ENV, "torch_4f.png"), add_mode=False, align_bottom=True
    )
    # Red banner 4f (~38px tall)
    make_strip(
        [(104, 210, 228, 364), (440, 210, 578, 362), (770, 210, 924, 362), (1106, 210, 1266, 356)],
        38, 38, os.path.join(OUT_ENV, "banner_4f.png"), add_mode=False, align_bottom=False
    )
    # Ancient rune stone 4f (~34px tall)
    make_strip(
        [(114, 432, 220, 552), (450, 432, 558, 552), (758, 386, 924, 552), (1116, 386, 1240, 552)],
        36, 36, os.path.join(OUT_ENV, "rune_4f.png"), add_mode=False, align_bottom=True
    )
    # Dust puff 2f (~20px tall)
    make_strip(
        [(104, 674, 226, 734), (412, 616, 578, 738)],
        30, 22, os.path.join(OUT_VFX, "dust_puff_2f.png"), add_mode=False, align_bottom=True
    )
    # Parry starburst 2f (ADD mode, pure black bg)
    make_strip(
        [(770, 588, 908, 738), (1102, 588, 1252, 738)],
        44, 44, os.path.join(OUT_VFX, "parry_burst_2f.png"), add_mode=True, align_bottom=False
    )


def step4_extract_portraits():
    print("[4] Extracting sheet_boss_intro_portraits.png (Kuisar & Old Man)...")
    src = Image.open(os.path.join(DARK, "sheet_boss_intro_portraits.png")).convert("RGB")
    w, h = src.size
    # Split cleanly around center black divider (x ~ 1344)
    left = src.crop((0, 0, w // 2 - 20, h))
    right = src.crop((w // 2 + 20, 0, w, h))

    # Remove Gemini diamond watermark at bottom-right of Old Man portrait
    # Mirror clean dark cloak/background patch from just left of the watermark
    rx, ry = right.size
    patch = right.crop((rx - 260, ry - 190, rx - 110, ry - 40))
    # Place smoothly over bottom-right corner where the star sits
    right.paste(patch, (rx - 195, ry - 190))

    # Resize proportionally to height=154px with Image.NEAREST
    target_h = 154
    for name, im in (("portrait_kuisar.png", left), ("portrait_oldman.png", right)):
        nw = int(round(im.width * (target_h / im.height)))
        out_im = im.resize((nw, target_h), Image.NEAREST)
        out_p = os.path.join(OUT_UI, name)
        out_im.save(out_p)
        print(f"  saved {name} {out_im.size}")


def step5_extract_dungeon_bg():
    print("[5] Extracting sheet_dungeon_bg.png modular architectural pieces...")
    src = Image.open(os.path.join(DARK, "sheet_dungeon_bg.png")).convert("RGB")
    # Remove Gemini diamond watermark near bottom-right between sconces
    erase_rect(src, (1216, 606, 1272, 668))

    # Save exact modular pieces scaled with NEAREST to fit 16x16 grid aesthetic on 480x270
    items = {
        # Row 0: walls, windows, pillars, reliefs
        "bg_brick_dark": ((42, 42, 124, 228), 32, 72, False),
        "bg_brick_warm": ((252, 42, 334, 228), 32, 72, False),
        "bg_brick_broken": ((358, 42, 440, 228), 32, 72, True),
        "bg_window_1": ((572, 42, 662, 228), 36, 72, True),
        "bg_window_2": ((684, 42, 774, 228), 36, 72, True),
        "bg_pillar_1": ((810, 42, 864, 228), 22, 80, True),
        "bg_pillar_2": ((916, 42, 970, 228), 22, 80, True),
        "bg_relief_1": ((1114, 42, 1196, 228), 32, 72, True),
        "bg_relief_2": ((1220, 42, 1302, 228), 32, 72, True),
        # Row 1: ceiling, stalactites, arches, chains, cobwebs
        "bg_ceiling_1": ((42, 296, 124, 380), 32, 32, True),
        "bg_stalactite_1": ((348, 296, 438, 380), 34, 32, True),
        "bg_stalactite_2": ((460, 296, 550, 404), 34, 40, True),
        "bg_stalactite_3": ((570, 296, 662, 416), 34, 44, True),
        "bg_arch_vault": ((682, 296, 778, 432), 40, 56, True),
        "bg_chain_v": ((1032, 296, 1060, 404), 10, 44, True),
        "bg_chain_u": ((1060, 296, 1120, 404), 24, 40, True),
        "bg_cobweb_l": ((1130, 296, 1200, 368), 30, 30, True),
        "bg_cobweb_r": ((1230, 296, 1302, 368), 30, 30, True),
        # Row 2: cages, gargoyles, wooden scaffolds
        "bg_cage_1": ((358, 534, 410, 706), 20, 66, True),
        "bg_cage_2": ((430, 536, 482, 672), 20, 52, True),
        "bg_gargoyle_l": ((506, 536, 572, 620), 26, 32, True),
        "bg_gargoyle_r": ((598, 536, 654, 620), 24, 32, True),
        "bg_scaffold_1": ((856, 536, 934, 714), 32, 68, True),
        "bg_scaffold_2": ((1054, 534, 1146, 714), 36, 68, True),
    }
    for name, (box, tw, th, remove_bg) in items.items():
        crop = src.crop(box)
        if remove_bg:
            im = flood_remove_bg(crop, thr=16)
        else:
            im = crop.convert("RGBA")
        out_im = fit_nearest(im, tw, th)
        out_p = os.path.join(OUT_ENV, name + ".png")
        out_im.save(out_p)
        print(f"  saved {name}.png {out_im.size}")

    # Also build a seamless dark tiled brick wall texture (64x64) for dense dungeon backdrop
    brick = src.crop((42, 42, 124, 228))
    b_sq = brick.crop((0, 0, 82, 82)).resize((32, 32), Image.NEAREST)
    wall = Image.new("RGBA", (64, 64), (0, 0, 0, 255))
    for gy in range(2):
        for gx in range(2):
            wall.paste(b_sq, (gx * 32, gy * 32))
    wall.save(os.path.join(OUT_ENV, "dungeon_wall_tile.png"))
    print("  saved dungeon_wall_tile.png (64, 64)")


if __name__ == "__main__":
    step1_clean_existing_vfx()
    step2_extract_kuisar_12f()
    step3_extract_env_fx_anim()
    step4_extract_portraits()
    step5_extract_dungeon_bg()
    print("DONE.")
