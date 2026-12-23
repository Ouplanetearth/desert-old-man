#!/usr/bin/env python3
"""Extract & sanitize the 10 Opening Cutscene pixel-art sheets for Godot 4 Android."""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = "/sdcard/dom-godot4"
DARK = os.path.join(ROOT, "assets", "dark_sheets")
OUT = os.path.join(ROOT, "assets", "pixel16", "intro")
os.makedirs(OUT, exist_ok=True)


def remove_import_if_exists(path: str) -> None:
    imp = path + ".import"
    if os.path.exists(imp):
        os.remove(imp)
        print("Removed stale .import:", imp)


def erase_gemini_watermark(im: Image.Image) -> None:
    """Erase the small neutral diamond watermark in the bottom-right corner (2688x1512)."""
    w, h = im.size
    if w < 2000:
        return  # 1344x756 sheets checked: no corner watermark overlapping art
    px = im.load()
    x0 = int(w * 0.944)
    x1 = int(w * 0.984)
    y0 = int(h * 0.886)
    y1 = int(h * 0.968)
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            # Erase neutral gray/white diamond & surrounding near-black pixels
            if (abs(r - g) < 28 and abs(r - b) < 28) or (r <= 32 and g <= 32 and b <= 32):
                px[x, y] = (0, 0, 0, 0)


def flood_fill_black(im: Image.Image, thr: int = 24) -> Image.Image:
    """Flood-fill remove contiguous near-black background from borders."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    visited = bytearray(w * h)
    q = deque()

    def try_push(x: int, y: int) -> None:
        if x < 0 or x >= w or y < 0 or y >= h:
            return
        idx = y * w + x
        if visited[idx]:
            return
        r, g, b, a = px[x, y]
        if a == 0 or (r <= thr and g <= thr and b <= thr):
            visited[idx] = 1
            q.append((x, y))

    for x in range(w):
        try_push(x, 0)
        try_push(x, h - 1)
    for y in range(1, h - 1):
        try_push(0, y)
        try_push(w - 1, y)

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        try_push(x + 1, y)
        try_push(x - 1, y)
        try_push(x, y + 1)
        try_push(x, y - 1)
    return im


def trim_alpha(im: Image.Image) -> Image.Image:
    bb = im.getbbox()
    if bb is None:
        return im
    return im.crop(bb)


def remove_interior_dark_holes_gentle(im: Image.Image, thr: int = 12) -> None:
    """Clear tiny fully-enclosed pure-black gaps only if needed (skipped for portraits)."""
    pass


def find_row_split(im: Image.Image) -> int:
    """Find best horizontal split line near h/2 with fewest opaque pixels."""
    w, h = im.size
    alpha = im.split()[3]
    best_y, best_cnt = h // 2, w + 1
    y0, y1 = int(h * 0.42), int(h * 0.58)
    px = alpha.load()
    for y in range(y0, y1):
        cnt = 0
        for x in range(0, w, 2):
            if px[x, y] > 10:
                cnt += 1
        if cnt < best_cnt:
            best_cnt = cnt
            best_y = y
    return best_y


def find_col_splits(row_im: Image.Image, cols: int = 4) -> list:
    """Find (cols-1) vertical split positions around uniform intervals minimizing alpha hits."""
    w, h = row_im.size
    alpha = row_im.split()[3]
    px = alpha.load()
    splits = [0]
    for k in range(1, cols):
        center = (w * k) // cols
        search = int(w * 0.065)
        best_x, best_cnt = center, h + 1
        for x in range(max(splits[-1] + 20, center - search), min(w - 20, center + search)):
            cnt = 0
            for y in range(0, h, 2):
                if px[x, y] > 10:
                    cnt += 1
            if cnt < best_cnt:
                best_cnt = cnt
                best_x = x
        splits.append(best_x)
    splits.append(w)
    return splits


def extract_backgrounds() -> None:
    print("=== Extracting 4 backgrounds (crop 90% to avoid watermark, resize 480x270 NEAREST) ===")
    bgs = [
        "bg_intro_kingdom_past.png",
        "bg_intro_dungeon_chamber.png",
        "bg_intro_town_ruins.png",
        "bg_intro_shop_interior.png",
    ]
    for name in bgs:
        src = os.path.join(DARK, name)
        remove_import_if_exists(src)
        im = Image.open(src).convert("RGBA")
        w, h = im.size
        # Only crop if it's still high-res (idempotent if rerun!)
        if w > 480 or h > 270:
            cw = int(round(w * 0.90))
            ch = int(round(h * 0.90))
            im = im.crop((0, 0, cw, ch))
            im = im.resize((480, 270), Image.NEAREST)
            im.save(src, "PNG")
        out_p = os.path.join(OUT, name)
        remove_import_if_exists(out_p)
        im.save(out_p, "PNG")
        print(f"  BG {name}: {w}x{h} -> {im.size} {im.mode}")


def process_character_sheet(filename: str, out_name: str, frame_w: int, frame_h: int, target_ref_h: int, thr: int = 24, downscale_work: int = 2):
    """Extract 8 frames (2 rows x 4 cols) into a clean horizontal strip with uniform scale & foot alignment."""
    src = os.path.join(DARK, filename)
    remove_import_if_exists(src)
    im = Image.open(src).convert("RGBA")
    erase_gemini_watermark(im)
    # Downscale 2x first for fast, crisp flood-fill (2688x1512 -> 1344x756)
    if downscale_work > 1:
        im = im.resize((im.width // downscale_work, im.height // downscale_work), Image.NEAREST)
    im = flood_fill_black(im, thr=thr)

    mid_y = find_row_split(im)
    rows = [im.crop((0, 0, im.width, mid_y)), im.crop((0, mid_y, im.width, im.height))]

    raw_cells = []
    for r_idx, rim in enumerate(rows):
        xs = find_col_splits(rim, 4)
        print(f"  {out_name} row {r_idx} mid_y={mid_y} splits={xs}")
        for c_idx in range(4):
            cell = rim.crop((xs[c_idx], 0, xs[c_idx + 1], rim.height))
            raw_cells.append(trim_alpha(cell))

    # Measure standing reference height from frames 0 and 1 (idle poses)
    ref_h = max(raw_cells[0].height, raw_cells[1].height)
    scale = float(target_ref_h) / float(max(1, ref_h))

    # Ensure every single frame fits inside frame_w x (frame_h - 4)
    max_fw = max(c.width * scale for c in raw_cells)
    max_fh = max(c.height * scale for c in raw_cells)
    if max_fw > frame_w - 2:
        scale *= (frame_w - 2) / max_fw
    if max_fh > frame_h - 4:
        scale *= (frame_h - 4) / max_fh

    strip = Image.new("RGBA", (frame_w * 8, frame_h), (0, 0, 0, 0))
    baseline_y = frame_h - 2
    for i, c in enumerate(raw_cells):
        nw = max(1, int(round(c.width * scale)))
        nh = max(1, int(round(c.height * scale)))
        cs = c.resize((nw, nh), Image.NEAREST)
        px_x = i * frame_w + (frame_w - nw) // 2
        px_y = baseline_y - nh
        strip.paste(cs, (px_x, px_y), cs)

    out_p = os.path.join(OUT, out_name)
    remove_import_if_exists(out_p)
    strip.save(out_p, "PNG")
    print(f"  Saved {out_name}: {strip.size} cell={frame_w}x{frame_h} scale={scale:.4f}")
    return strip


def process_vfx_sheet() -> list:
    print("=== Extracting anim_intro_vfx_8f.png ===")
    src = os.path.join(DARK, "anim_intro_vfx_8f.png")
    remove_import_if_exists(src)
    im = Image.open(src).convert("RGBA")
    im = flood_fill_black(im, thr=26)

    mid_y = find_row_split(im)
    rows = [im.crop((0, 0, im.width, mid_y)), im.crop((0, mid_y, im.width, im.height))]

    specs = [
        # (out_name, max_dim)
        ("vfx_pedestal_idle.png", 68),
        ("vfx_pedestal_blast.png", 92),
        ("vfx_circle_a.png", 96),
        ("vfx_circle_b.png", 104),
        ("vfx_lightning_a.png", 128),
        ("vfx_lightning_b.png", 128),
        ("vfx_twin_soul.png", 68),
        ("prop_shop_counter.png", 86),
    ]
    out_imgs = []
    idx = 0
    for r_idx, rim in enumerate(rows):
        xs = find_col_splits(rim, 4)
        print(f"  vfx row {r_idx} mid_y={mid_y} splits={xs}")
        for c_idx in range(4):
            cell = trim_alpha(rim.crop((xs[c_idx], 0, xs[c_idx + 1], rim.height)))
            name, max_d = specs[idx]
            idx += 1
            sc = float(max_d) / float(max(cell.width, cell.height))
            nw = max(1, int(round(cell.width * sc)))
            nh = max(1, int(round(cell.height * sc)))
            cell = cell.resize((nw, nh), Image.NEAREST)
            out_p = os.path.join(OUT, name)
            remove_import_if_exists(out_p)
            cell.save(out_p, "PNG")
            print(f"  Saved {name}: {cell.size}")
            out_imgs.append((name, cell))
    return out_imgs


def process_portraits_sheet() -> list:
    print("=== Extracting sheet_intro_portraits_4x2.png ===")
    src = os.path.join(DARK, "sheet_intro_portraits_4x2.png")
    remove_import_if_exists(src)
    im = Image.open(src).convert("RGBA")
    erase_gemini_watermark(im)
    im = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
    im = flood_fill_black(im, thr=22)

    mid_y = find_row_split(im)
    rows = [im.crop((0, 0, im.width, mid_y)), im.crop((0, mid_y, im.width, im.height))]

    names = [
        "portrait_young_smile.png",
        "portrait_young_shock.png",
        "portrait_oldman_calm.png",
        "portrait_oldman_fierce.png",
        "portrait_kuisar_smirk.png",
        "portrait_kuisar_mad.png",
        "portrait_paladin.png",
        "portrait_guardian.png",
    ]
    out_imgs = []
    idx = 0
    for r_idx, rim in enumerate(rows):
        xs = find_col_splits(rim, 4)
        print(f"  portraits row {r_idx} mid_y={mid_y} splits={xs}")
        for c_idx in range(4):
            cell = trim_alpha(rim.crop((xs[c_idx], 0, xs[c_idx + 1], rim.height)))
            # Fit cleanly into 96x96 square bottom-aligned
            target = 96
            sc = float(target - 4) / float(max(cell.width, cell.height))
            nw = max(1, int(round(cell.width * sc)))
            nh = max(1, int(round(cell.height * sc)))
            cs = cell.resize((nw, nh), Image.NEAREST)
            canvas = Image.new("RGBA", (target, target), (0, 0, 0, 0))
            canvas.paste(cs, ((target - nw) // 2, target - nh - 2), cs)
            name = names[idx]
            idx += 1
            out_p = os.path.join(OUT, name)
            remove_import_if_exists(out_p)
            canvas.save(out_p, "PNG")
            print(f"  Saved {name}: {canvas.size} (content {nw}x{nh})")
            out_imgs.append((name, canvas))
    return out_imgs


def build_preview(strips: dict, vfx_list: list, portraits: list) -> None:
    """Create a checkerboard preview PNG in $TMPDIR to visually inspect cuts & alpha."""
    out_p = os.path.join(os.environ.get("TMPDIR", "/sdcard/dom-godot4"), "intro_extracted_preview.png")
    W, H = 960, 860
    canvas = Image.new("RGBA", (W, H), (45, 50, 62, 255))
    draw = ImageDraw.Draw(canvas)
    # Checkerboard bg
    for y in range(0, H, 16):
        for x in range(0, W, 16):
            if ((x // 16) + (y // 16)) % 2 == 0:
                draw.rectangle([x, y, x + 15, y + 15], fill=(60, 66, 80, 255))

    cy = 10
    for name, st in strips.items():
        draw.text((10, cy), f"{name} ({st.width}x{st.height})", fill=(255, 235, 120, 255))
        cy += 16
        # draw at 1.0x or scaled to fit 940px
        sc = min(1.0, 940.0 / st.width)
        sw = int(st.width * sc)
        sh = int(st.height * sc)
        canvas.paste(st.resize((sw, sh), Image.NEAREST), (10, cy), st.resize((sw, sh), Image.NEAREST))
        cy += sh + 12

    draw.text((10, cy), "VFX & Props", fill=(255, 235, 120, 255))
    cy += 16
    cx = 10
    row_h = 0
    for name, im in vfx_list:
        canvas.paste(im, (cx, cy), im)
        draw.text((cx, cy + im.height + 2), name.replace(".png", ""), fill=(220, 220, 255, 255))
        cx += max(im.width, 96) + 14
        row_h = max(row_h, im.height + 16)
        if cx > W - 120:
            cx = 10
            cy += row_h + 6
            row_h = 0
    cy += row_h + 14

    draw.text((10, cy), "Portraits (96x96)", fill=(255, 235, 120, 255))
    cy += 16
    cx = 10
    for name, im in portraits:
        canvas.paste(im, (cx, cy), im)
        draw.text((cx, cy + im.height + 2), name.replace("portrait_", "").replace(".png", ""), fill=(200, 255, 200, 255))
        cx += im.width + 18

    canvas.convert("RGB").save(out_p, "PNG")
    print("Preview saved:", out_p)


if __name__ == "__main__":
    extract_backgrounds()
    print("=== Extracting 4 character strips ===")
    strips = {
        "kuisar_mage_8f.png": process_character_sheet("anim_kuisar_mage_8f.png", "kuisar_mage_8f.png", 96, 88, 52, thr=24),
        "young_hero_8f.png": process_character_sheet("anim_young_hero_8f.png", "young_hero_8f.png", 80, 68, 44, thr=24),
        "gold_paladin_8f.png": process_character_sheet("anim_gold_paladin_8f.png", "gold_paladin_8f.png", 88, 72, 50, thr=24),
        "bronze_guardian_8f.png": process_character_sheet("anim_bronze_guardian_8f.png", "bronze_guardian_8f.png", 88, 76, 52, thr=24),
    }
    vfx_list = process_vfx_sheet()
    portraits = process_portraits_sheet()
    build_preview(strips, vfx_list, portraits)
    print("DONE!")
