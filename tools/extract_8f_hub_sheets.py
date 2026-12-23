#!/usr/bin/env python3
"""Slice all 10 4x2 (8-frame) sprite sheets for the 3 core hub scenes at FINAL 45px hero/NPC scale.
Strict rules:
- Image.NEAREST everywhere (direct downsample from high-res source -> 1:1 crisp pixels!)
- #000000 flood-fill alpha removal
- Ignore/remove ONLY small disconnected bottom-right watermark specks
- True RGBA PNGs + delete stale .import files
- Locked baselines: characters/dog feet on bottom row; lantern hook pinned centered at top row
"""
from collections import deque
import os
from PIL import Image, ImageDraw

PIC_DIR = "/sdcard/Pictures"
DARK_DIR = "/sdcard/dom-godot4/assets/dark_sheets"
HUB_DIR = "/sdcard/dom-godot4/assets/pixel16/hub"

os.makedirs(DARK_DIR, exist_ok=True)
os.makedirs(HUB_DIR, exist_ok=True)

# (dark_sheet_name, source_png_in_pictures, out_subdir, canvas_w, canvas_h, anchor, scale_f)
# Uniform ~45px human height (raw ~115..121px in 672x378 -> 45px); Dog ~22px (raw ~98px -> 22px)
SHEETS = [
    ("anim_oldman_idle_8f",         "1797899134195.png", "oldman_idle_8f",    56, 56, "bottom", 45.0 / 115.0),
    ("anim_oldman_walk_8f",         "1797899125866.png", "oldman_walk_8f",    56, 56, "bottom", 45.0 / 115.0),
    ("anim_oldman_brew_8f",         "1797899192472.png", "oldman_brew_8f",    56, 56, "bottom", 45.0 / 115.0),
    ("anim_dog_walk_8f",            "1797899201983.png", "dog_walk_8f",       44, 32, "bottom", 22.0 / 98.0),
    ("anim_villager_8f",            "1797899294809.png", "villager_8f",       56, 56, "bottom", 45.0 / 118.0),
    ("anim_villager_woman_8f",      "1797900676589.png", "villager_woman_8f", 56, 56, "bottom", 45.0 / 119.0),
    ("anim_village_elder_8f",       "1797900683838.png", "village_elder_8f",  56, 56, "bottom", 45.0 / 115.0),
    ("anim_merchant_8f",            "1797899307185.png", "merchant_8f",       56, 56, "bottom", 45.0 / 121.0),
    ("anim_fireplace_fire_8f",      "1797899376137.png", "fireplace_fire_8f", 28, 28, "bottom", 25.0 / 145.0),
    ("anim_lantern_flame_smoke_8f", "1797899381743.png", "lantern_flame_8f",  16, 26, "top",    24.0 / 152.0),
]


def save_rgba(im: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.convert("RGBA").save(path, "PNG")
    imp = path + ".import"
    if os.path.exists(imp):
        os.remove(imp)


def flood_fill_black(im: Image.Image, thresh: int = 26) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        return a == 0 or (r <= thresh and g <= thresh and b <= thresh)

    vis = bytearray(w * h)
    q = deque()
    for x in range(w):
        if is_bg(x, 0):
            q.append((x, 0)); vis[x] = 1
        if is_bg(x, h - 1):
            q.append((x, h - 1)); vis[(h - 1) * w + x] = 1
    for y in range(h):
        if is_bg(0, y):
            q.append((0, y)); vis[y * w] = 1
        if is_bg(w - 1, y):
            q.append((w - 1, y)); vis[y * w + (w - 1)] = 1

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                i = ny * w + nx
                if not vis[i] and is_bg(nx, ny):
                    vis[i] = 1
                    q.append((nx, ny))
    return im


def remove_corner_watermark(cell: Image.Image, max_pixels: int = 480) -> Image.Image:
    w, h = cell.size
    px = cell.load()
    vis = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if vis[i] or px[x, y][3] == 0:
                continue
            comp = []
            q = deque([(x, y)])
            vis[i] = 1
            min_x = x
            min_y = y
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cx < min_x: min_x = cx
                if cy < min_y: min_y = cy
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not vis[ni] and px[nx, ny][3] > 0:
                            vis[ni] = 1
                            q.append((nx, ny))
            if len(comp) <= max_pixels and min_x > w * 0.72 and min_y > h * 0.72:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return cell


def remove_tiny_noise(cell: Image.Image, min_pixels: int = 6) -> Image.Image:
    w, h = cell.size
    px = cell.load()
    vis = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if vis[i] or px[x, y][3] == 0:
                continue
            comp = []
            q = deque([(x, y)])
            vis[i] = 1
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not vis[ni] and px[nx, ny][3] > 0:
                            vis[ni] = 1
                            q.append((nx, ny))
            if len(comp) < min_pixels:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return cell


def clean_grey_speck(im: Image.Image, x_min: int, y_min: int) -> None:
    px = im.load()
    for y in range(y_min, im.height):
        for x in range(x_min, im.width):
            r, g, b, a = px[x, y]
            if a > 0 and max(r, g, b) - min(r, g, b) <= 32 and r >= 90:
                px[x, y] = (0, 0, 0, 0)


def pin_lantern_hook(im: Image.Image) -> Image.Image:
    px = im.load()
    xs = [x for y in range(3) for x in range(im.width) if px[x, y][3] > 128]
    if not xs:
        return im
    hook_x = round(sum(xs) / len(xs))
    dx = (im.width // 2) - hook_x
    if dx == 0:
        return im
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (dx, 0))
    return out


def main() -> None:
    tmp = os.environ.get("TMPDIR", "/data/user/0/ai.antigem/files/usr/tmp")
    preview_rows = []

    for sheet_name, src_fn, subdir, cw_out, ch_out, anchor, scale_f in SHEETS:
        raw = Image.open(os.path.join(PIC_DIR, src_fn)).convert("RGBA")
        # 672x378 crisp NEAREST master grid (1/4 of 2688x1512, 1/2 of 1344x756)
        sheet = flood_fill_black(raw.resize((672, 378), Image.NEAREST), thresh=26)

        cw, ch = 672 // 4, 378 // 2
        cells = []
        clean_sheet = Image.new("RGBA", (672, 378), (0, 0, 0, 0))
        for r in range(2):
            for c in range(4):
                idx = r * 4 + c
                cell = flood_fill_black(sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)), thresh=26)
                if idx == 7:
                    cell = remove_corner_watermark(cell, max_pixels=480)
                cell = remove_tiny_noise(cell, min_pixels=6)
                clean_sheet.paste(cell, (c * cw, r * ch))
                cells.append(cell)

        save_rgba(clean_sheet, os.path.join(DARK_DIR, f"{sheet_name}.png"))

        out_dir = os.path.join(HUB_DIR, subdir)
        os.makedirs(out_dir, exist_ok=True)
        for fn in os.listdir(out_dir):
            fp = os.path.join(out_dir, fn)
            if os.path.isfile(fp):
                os.remove(fp)

        frame_imgs = []
        dims = []
        for idx, cell in enumerate(cells):
            bb = cell.getbbox()
            canvas = Image.new("RGBA", (cw_out, ch_out), (0, 0, 0, 0))
            if bb:
                crop = cell.crop(bb)
                nw = max(1, int(round(crop.width * scale_f)))
                nh = max(1, int(round(crop.height * scale_f)))
                if nw > cw_out:
                    fit = cw_out / float(nw)
                    nw, nh = cw_out, max(1, int(round(nh * fit)))
                if nh > ch_out:
                    fit = ch_out / float(nh)
                    nh, nw = ch_out, max(1, int(round(nw * fit)))
                res = crop.resize((nw, nh), Image.NEAREST)
                ox = (cw_out - nw) // 2
                oy = 0 if anchor == "top" else (ch_out - nh)
                canvas.paste(res, (ox, oy), res)
                dims.append((nw, nh))
            else:
                dims.append((0, 0))
            if sheet_name == "anim_fireplace_fire_8f" and idx == 7:
                clean_grey_speck(canvas, 20, 20)
            if sheet_name == "anim_lantern_flame_smoke_8f":
                canvas = pin_lantern_hook(canvas)
            save_rgba(canvas, os.path.join(out_dir, f"frame_{idx}.png"))
            frame_imgs.append(canvas)

        preview_rows.append((sheet_name, frame_imgs, cw_out, ch_out))
        print(f"OK {sheet_name:28s} -> {subdir:18s} {cw_out}x{ch_out} frames={dims}")

    # Compact QA strip of the 2 NEW NPCs + OldMan@45px + Dog@22px side-by-side
    qa_names = ["anim_oldman_idle_8f", "anim_villager_8f", "anim_villager_woman_8f", "anim_village_elder_8f", "anim_merchant_8f", "anim_dog_walk_8f"]
    rows = [r for r in preview_rows if r[0] in qa_names]
    row_h = 80
    qa = Image.new("RGBA", (180 + 8 * 70, len(rows) * row_h), (42, 42, 50, 255))
    d = ImageDraw.Draw(qa)
    for ri, (name, imgs, cw_out, ch_out) in enumerate(rows):
        y0 = ri * row_h
        d.text((6, y0 + 4), name, fill=(255, 232, 130))
        d.line([(0, y0 + row_h - 1), (qa.width, y0 + row_h - 1)], fill=(70, 70, 82))
        for fi, im in enumerate(imgs):
            px = 180 + fi * 70
            py = y0 + row_h - 8 - ch_out
            d.rectangle([px - 1, py - 1, px + cw_out, py + ch_out], outline=(90, 90, 110))
            qa.alpha_composite(im, (px, py))
    qp = os.path.join(tmp, "qa_45px_npcs.png")
    qa.convert("RGB").save(qp)
    print("SAVED QA:", qp)


if __name__ == "__main__":
    main()
