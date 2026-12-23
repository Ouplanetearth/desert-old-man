#!/usr/bin/env python3
"""Standardize Opening Cutscene 22 shots + 2 UI/VFX sheets for Godot 4.8 Android.

- Converts all images to standard RGBA PNG (safe for Android).
- Crops bottom-right watermark zone (91% on 2688x1512, 88% on 1344x756) keeping 16:9.
- Resizes cine_*.png to exactly 480x270 with Image.NEAREST.
- Extracts UI & VFX cuts from ui_cine_dialog_frame.png and ui_cine_title_emblems.png
  using flood-fill alpha (and smooth luminance-alpha for glowing VFX slash/ring).
- Skips the bottom-right sparkle watermark component on both UI sheets.
"""
import os
import shutil
import sys
from collections import deque
from PIL import Image

PROJECT = "/sdcard/dom-godot4"
PIC_DIR = "/sdcard/Pictures"
DARK_DIR = os.path.join(PROJECT, "assets", "dark_sheets")
OUT_UI = os.path.join(PROJECT, "assets", "pixel16", "intro_cine")

# Mapping from verified /sdcard/Pictures timestamps (2026-12-21 19:37-19:46)
PICTURE_MAP = {
    "cine_01_kingdom_wide.png": "1797856657396.png",
    "cine_02_four_knights_lowangle.png": "1797856663889.png",
    "cine_03_ring_closeup.png": "1797856667964.png",
    "cine_04_ring_explosion.png": "1797856745385.png",
    "cine_05_kuisar_eye_closeup.png": "1797856751670.png",
    "cine_06_courtyard_storm.png": "1797856775911.png",
    "cine_07_kuisar_strike.png": "1797856855806.png",
    "cine_08_soul_siphon.png": "1797856859707.png",
    "cine_09_hero_shocked.png": "1797856868706.png",
    "cine_10_hero_fleeing.png": "1797856904177.png",
    "cine_11_burning_skyline.png": "1797856908513.png",
    "cine_12_ten_years_exile.png": "1797856915240.png",
    "cine_13_blade_aged_hand.png": "1797856982055.png",
    "cine_14_hormaruin_decayed.png": "1797856994480.png",
    "cine_15_oldman_returns.png": "1797856997116.png",
    "cine_16_shop_disguise.png": "1797857069069.png",
    "cine_17_hidden_blade_reveal.png": "1797857074436.png",
    "cine_18_tracking_clues.png": "1797857078245.png",
    # Missing in /sdcard/Pictures on 2026-12-21 19:48:
    # "cine_19_dungeon_gate_approach.png": None,
    # "cine_20_void_seal_clues.png": None,
    # "cine_21_oldman_draws_blade.png": None,
    "cine_22_step_into_darkness.png": "1797857188310.png",
    "ui_cine_dialog_frame.png": "1797857170179.png",
    "ui_cine_title_emblems.png": "1797857182334.png",
}

ALL_CINE_NAMES = [
    "cine_01_kingdom_wide.png",
    "cine_02_four_knights_lowangle.png",
    "cine_03_ring_closeup.png",
    "cine_04_ring_explosion.png",
    "cine_05_kuisar_eye_closeup.png",
    "cine_06_courtyard_storm.png",
    "cine_07_kuisar_strike.png",
    "cine_08_soul_siphon.png",
    "cine_09_hero_shocked.png",
    "cine_10_hero_fleeing.png",
    "cine_11_burning_skyline.png",
    "cine_12_ten_years_exile.png",
    "cine_13_blade_aged_hand.png",
    "cine_14_hormaruin_decayed.png",
    "cine_15_oldman_returns.png",
    "cine_16_shop_disguise.png",
    "cine_17_hidden_blade_reveal.png",
    "cine_18_tracking_clues.png",
    "cine_19_dungeon_gate_approach.png",
    "cine_20_void_seal_clues.png",
    "cine_21_oldman_draws_blade.png",
    "cine_22_step_into_darkness.png",
]


def save_rgba_png(im: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.convert("RGBA").save(path, format="PNG")


def normalize_cine_shot(src_path: str, dst_path: str) -> None:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    if (w, h) != (480, 270):
        # 1344x756 watermark sits slightly further inward (~0.893x, 0.810y) than 2688x1512 (~0.940x, 0.894y)
        keep_ratio = 0.88 if w <= 1600 else 0.91
        cw = int(w * keep_ratio)
        ch = int(round(cw * 9.0 / 16.0))
        if ch > h:
            ch = h
            cw = int(round(ch * 16.0 / 9.0))
        im = im.crop((0, 0, cw, ch))
        im = im.resize((480, 270), Image.NEAREST)
    save_rgba_png(im, dst_path)


def flood_fill_black(im: Image.Image, thr: int = 18, seed_center: bool = False) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    vis = bytearray(w * h)
    q = deque()

    def is_bg(r: int, g: int, b: int) -> bool:
        return r <= thr and g <= thr and b <= thr

    def push(x: int, y: int) -> None:
        if x < 0 or y < 0 or x >= w or y >= h:
            return
        i = y * w + x
        if vis[i]:
            return
        r, g, b, a = px[x, y]
        if a == 0 or is_bg(r, g, b):
            vis[i] = 1
            q.append((x, y))

    for x in range(w):
        push(x, 0)
        push(x, h - 1)
    for y in range(1, h - 1):
        push(0, y)
        push(w - 1, y)
    if seed_center:
        push(w // 2, h // 2)

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        push(x + 1, y)
        push(x - 1, y)
        push(x, y + 1)
        push(x, y - 1)
    return im


def black_to_alpha_glow(im: Image.Image, floor: int = 10, ceil: int = 120) -> Image.Image:
    """Convert pure-black VFX background to smooth alpha while keeping bright glow vivid."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    span = float(max(1, ceil - floor))
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            mx = max(r, g, b)
            if mx <= floor:
                px[x, y] = (0, 0, 0, 0)
            elif mx < ceil:
                t = (mx - floor) / span
                a = int(min(255, round(t * 255.0)))
                # Un-premultiply mildly to keep color bright
                scale = 1.0 / max(0.28, t)
                nr = int(min(255, round(r * scale)))
                ng = int(min(255, round(g * scale)))
                nb = int(min(255, round(b * scale)))
                px[x, y] = (nr, ng, nb, a)
            else:
                px[x, y] = (r, g, b, 255)
    return im


def trim_alpha(im: Image.Image, pad: int = 2) -> Image.Image:
    bb = im.getbbox()
    if bb is None:
        return im
    x0, y0, x1, y1 = bb
    w, h = im.size
    return im.crop((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)))


def extract_ui_dialog(src_path: str) -> None:
    im = Image.open(src_path).convert("RGBA")
    # Verified bounding boxes on 1344x756 (skipping watermark comp at 1200,612-1248,660)
    crops = [
        ("cine_dialog_box.png", (212, 64, 1130, 360), 18, False, (230, 74)),
        ("cine_portrait_frame.png", (66, 414, 344, 690), 18, True, (46, 46)),
        ("cine_name_ribbon.png", (428, 504, 916, 618), 18, False, (120, 28)),
        ("cine_next_arrow.png", (1060, 494, 1182, 614), 18, False, (18, 18)),
    ]
    for out_name, box, thr, hollow, target in crops:
        sub = im.crop(box)
        sub = flood_fill_black(sub, thr=thr, seed_center=hollow)
        sub = trim_alpha(sub, pad=1)
        # Keep crisp aspect ratio fitting inside target
        sub = sub.resize(target, Image.NEAREST)
        save_rgba_png(sub, os.path.join(OUT_UI, out_name))
        print(f"  UI {out_name}: {sub.size} RGBA")


def extract_ui_emblems(src_path: str) -> None:
    im = Image.open(src_path).convert("RGBA")
    # Verified bounding boxes on 2688x1512 (skipping watermark comp at 2528,1352-2624,1448)
    solid_crops = [
        ("cine_divider_blue.png", (84, 126, 1258, 530), 20, (288, 96)),
        ("cine_divider_red.png", (1428, 128, 2602, 528), 20, (288, 96)),
    ]
    for out_name, box, thr, target in solid_crops:
        sub = im.crop(box)
        sub = flood_fill_black(sub, thr=thr, seed_center=False)
        sub = trim_alpha(sub, pad=2)
        sub = sub.resize(target, Image.NEAREST)
        save_rgba_png(sub, os.path.join(OUT_UI, out_name))
        print(f"  UI {out_name}: {sub.size} RGBA")

    vfx_crops = [
        ("cine_slash_blue.png", (240, 610, 1106, 1440), 10, 115, (240, 230)),
        ("cine_ring_red.png", (1600, 632, 2432, 1424), 10, 110, (240, 228)),
    ]
    for out_name, box, fl, cl, target in vfx_crops:
        sub = im.crop(box)
        sub = black_to_alpha_glow(sub, floor=fl, ceil=cl)
        sub = trim_alpha(sub, pad=2)
        sub = sub.resize(target, Image.NEAREST)
        save_rgba_png(sub, os.path.join(OUT_UI, out_name))
        print(f"  VFX {out_name}: {sub.size} RGBA")


def main() -> None:
    os.makedirs(DARK_DIR, exist_ok=True)
    os.makedirs(OUT_UI, exist_ok=True)
    from_pictures = "--from-pictures" in sys.argv

    # Step 1: Copy missing files from /sdcard/Pictures if requested
    if from_pictures:
        for dst_name, pic_name in PICTURE_MAP.items():
            src = os.path.join(PIC_DIR, pic_name)
            dst = os.path.join(DARK_DIR, dst_name)
            if os.path.exists(src):
                if dst_name.startswith("ui_"):
                    save_rgba_png(Image.open(src), dst)
                    print(f"Copied RGBA {dst_name} <- {pic_name}")
                else:
                    normalize_cine_shot(src, dst)
                    print(f"Normalized 480x270 RGBA {dst_name} <- {pic_name}")
            else:
                print(f"WARN: source not found: {src}")
    else:
        # Re-normalize any cine_*.png already placed inside assets/dark_sheets/
        for name in ALL_CINE_NAMES:
            path = os.path.join(DARK_DIR, name)
            if os.path.exists(path):
                normalize_cine_shot(path, path)
                print(f"Normalized {name}")
            else:
                print(f"MISSING {name}")

    # Step 2: Normalize & extract UI sheets
    ui_dlg = os.path.join(DARK_DIR, "ui_cine_dialog_frame.png")
    if os.path.exists(ui_dlg):
        save_rgba_png(Image.open(ui_dlg), ui_dlg)
        extract_ui_dialog(ui_dlg)
    else:
        print("MISSING ui_cine_dialog_frame.png")

    ui_emb = os.path.join(DARK_DIR, "ui_cine_title_emblems.png")
    if os.path.exists(ui_emb):
        save_rgba_png(Image.open(ui_emb), ui_emb)
        extract_ui_emblems(ui_emb)
    else:
        print("MISSING ui_cine_title_emblems.png")

    # Step 3: Report missing cine shots
    missing = [n for n in ALL_CINE_NAMES if not os.path.exists(os.path.join(DARK_DIR, n))]
    print(f"\nDONE: {22 - len(missing)}/22 cine shots present. Missing: {missing}")


if __name__ == "__main__":
    main()
