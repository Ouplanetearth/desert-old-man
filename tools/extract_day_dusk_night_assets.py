#!/usr/bin/env python3
"""Import 9 Day/Dusk/Night 21:9 backgrounds + anim_oldman_bed_sync_4x2.png.
Strict rules:
- Image.NEAREST everywhere
- #000000 flood-fill alpha removal + clear bottom-right watermark
- True RGBA PNGs + delete stale .import files
"""
from collections import deque
import os
from PIL import Image, ImageDraw

PIC_DIR = "/sdcard/Pictures"
DARK_DIR = "/sdcard/dom-godot4/assets/dark_sheets"
BED_DIR = "/sdcard/dom-godot4/assets/pixel16/hub/oldman_bed"

os.makedirs(DARK_DIR, exist_ok=True)
os.makedirs(BED_DIR, exist_ok=True)

BGS = {
    "bg_house_day_21x9.png": "1797898321469.png",
    "bg_house_dusk_21x9.png": "1797898340999.png",
    "bg_house_night_21x9.png": "1797898344363.png",
    "bg_village_night_21x9.png": "1797898356287.png",
    "bg_market_day_21x9.png": "1797898469138.png",
    "bg_market_dusk_21x9.png": "1797898481693.png",
    "bg_market_night_21x9.png": "1797898485134.png",
}


def save_rgba(im: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.convert("RGBA").save(path, "PNG")
    imp = path + ".import"
    if os.path.exists(imp):
        os.remove(imp)


def heal_bg_watermark(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    # Sparkle sits around x in [92%..98.5%], y in [80%..96%]
    src_off = int(w * 0.088)
    for y in range(int(h * 0.78), int(h * 0.965)):
        for x in range(int(w * 0.91), int(w * 0.985)):
            r, g, b, a = px[x, y]
            sx = max(0, x - src_off)
            sr, sg, sb, sa = px[sx, y]
            lum = r * 0.299 + g * 0.587 + b * 0.114
            slum = sr * 0.299 + sg * 0.587 + sb * 0.114
            if lum - slum > 30:
                px[x, y] = (sr, sg, sb, 255)
    return im


def grade_village_from_night(night_im: Image.Image, mode: str) -> Image.Image:
    """Create pixel-aligned temporary Day/Dusk variant directly from bg_village_night_21x9.png
    so 3-layer cross-fade has 0px ghosting until real renders arrive."""
    im = night_im.convert("RGBA")
    w, h = im.size
    px = im.load()
    for y in range(h):
        ty = y / float(h)
        for x in range(w):
            r, g, b, a = px[x, y]
            # Detect warm lantern/window glow (keep glowing at dusk, natural at day)
            is_sky = (b > r + 14 and b > g + 4 and y < int(h * 0.62) and (r + g + b) < 280)
            is_moon = (y < int(h * 0.34) and (r + g + b) > 420 and abs(r - b) < 40)
            is_star = (y < int(h * 0.48) and r > 120 and g > 120 and b > 140 and is_sky)
            if mode == "day":
                if is_moon or is_star or (is_sky and y < int(h * 0.55)):
                    # Crisp desert daytime sky gradient matching bg_market_day_21x9
                    t = min(1.0, max(0.0, y / (h * 0.52)))
                    nr = int(208 + (236 - 208) * t)
                    ng = int(204 + (214 - 204) * t)
                    nb = int(186 + (176 - 186) * t)
                    px[x, y] = (nr, ng, nb, 255)
                elif is_sky:
                    nr = min(255, int(r * 1.65 + 78))
                    ng = min(255, int(g * 1.52 + 64))
                    nb = min(255, int(b * 1.15 + 32))
                    px[x, y] = (nr, ng, nb, 255)
                else:
                    # Warm sandy stone & dust day lift
                    nr = min(255, int(r * 1.38 + 38))
                    ng = min(255, int(g * 1.28 + 28))
                    nb = min(255, int(b * 1.05 + 10))
                    px[x, y] = (nr, ng, nb, 255)
            else:  # dusk
                if is_moon or is_star or (is_sky and y < int(h * 0.55)):
                    t = min(1.0, max(0.0, y / (h * 0.52)))
                    nr = int(132 + (236 - 132) * t)
                    ng = int(96 + (152 - 96) * t)
                    nb = int(128 + (104 - 128) * t)
                    px[x, y] = (nr, ng, nb, 255)
                elif is_sky:
                    nr = min(255, int(r * 1.48 + 56))
                    ng = min(255, int(g * 1.18 + 28))
                    nb = min(255, int(b * 0.96 + 18))
                    px[x, y] = (nr, ng, nb, 255)
                else:
                    # Warm golden-amber sunset lift (preserves warm lit windows!)
                    nr = min(255, int(r * 1.28 + 22))
                    ng = min(255, int(g * 1.10 + 10))
                    nb = min(255, int(b * 0.92 + 4))
                    px[x, y] = (nr, ng, nb, 255)
    return im


def flood_fill_black(im: Image.Image, thresh: int = 24) -> Image.Image:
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


def remove_small_specks(im: Image.Image, min_pixels: int = 40) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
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
            # Keep Zz letters in upper half, only clear tiny watermark specks in bottom-right!
            if len(comp) < min_pixels:
                min_x = min(p[0] for p in comp)
                min_y = min(p[1] for p in comp)
                if min_x > w * 0.78 and min_y > h * 0.72:
                    for cx, cy in comp:
                        px[cx, cy] = (0, 0, 0, 0)
    return im


def main() -> None:
    print("=== IMPORTING DAY/DUSK/NIGHT 21:9 BACKGROUNDS (630x270 RGBA) ===")
    saved = {}
    for dst_name, src_name in BGS.items():
        src = os.path.join(PIC_DIR, src_name)
        im = Image.open(src).convert("RGBA").resize((630, 270), Image.NEAREST)
        im = heal_bg_watermark(im)
        save_rgba(im, os.path.join(DARK_DIR, dst_name))
        saved[dst_name] = im
        print(f"  OK {dst_name} ({im.size}, {im.mode})")

    # Temporary pixel-aligned Village Day & Dusk from Night (0px ghosting)
    v_night = saved["bg_village_night_21x9.png"]
    for mode, dst_name in [("day", "bg_village_day_21x9.png"), ("dusk", "bg_village_dusk_21x9.png")]:
        im = grade_village_from_night(v_night, mode)
        save_rgba(im, os.path.join(DARK_DIR, dst_name))
        saved[dst_name] = im
        print(f"  OK {dst_name} [color-graded 0px-aligned] ({im.size}, {im.mode})")

    # 8-frame sleep animation matching right-side green-blanket bed
    print("=== IMPORTING anim_oldman_bed_sync_4x2.png ===")
    raw_bed = Image.open(os.path.join(PIC_DIR, "1797898364049.png")).convert("RGBA")
    bed_sheet = raw_bed.resize((672, 378), Image.NEAREST)
    # Clear tiny bottom-right watermark corner
    bpx = bed_sheet.load()
    for y in range(int(378 * 0.84), 378):
        for x in range(int(672 * 0.90), 672):
            bpx[x, y] = (0, 0, 0, 0)
    bed_sheet = flood_fill_black(bed_sheet, thresh=24)
    save_rgba(bed_sheet, os.path.join(DARK_DIR, "anim_oldman_bed_sync_4x2.png"))

    # Slice 4x2 frames cleanly with shared bed bottom-line alignment
    cw, ch = 672 // 4, 378 // 2
    cells = []
    for r in range(2):
        for c in range(4):
            cell = bed_sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            cell = flood_fill_black(cell, thresh=22)
            cell = remove_small_specks(cell, min_pixels=80)
            cells.append(cell)

    bbs = [c.getbbox() for c in cells]
    for idx, b in enumerate(bbs):
        print(f"  bed frame {idx} bbox={b}")
    # Align ALL 8 frames by their bed bottom edge and center bed width
    # First measure max content width/height across frames 1..7 (consistent bed size)
    max_cw = max(b[2] - b[0] for b in bbs if b)
    max_ch = max(b[3] - b[1] for b in bbs if b)
    # Target bed width ~78px inside 82x58 canvas to match painted right-side bed in bg_house_*_21x9!
    scale = min(78.0 / max_cw, 54.0 / max_ch)
    for idx, (c, bb) in enumerate(zip(cells, bbs)):
        canvas = Image.new("RGBA", (82, 58), (0, 0, 0, 0))
        if bb:
            crop = c.crop(bb)
            nw = max(1, int(round(crop.width * scale)))
            nh = max(1, int(round(crop.height * scale)))
            res = crop.resize((nw, nh), Image.NEAREST)
            # Align right edge consistently (bed headboard is always right-aligned across all 8 frames!)
            ox = 82 - nw - 2
            oy = 58 - nh
            canvas.paste(res, (ox, oy), res)
        save_rgba(canvas, os.path.join(BED_DIR, f"sleep_{idx}.png"))
        print(f"  OK oldman_bed/sleep_{idx}.png ({nw}x{nh})")

    # Build coordinate guide sheet for House / Village / Market
    guide = Image.new("RGB", (630, 3 * 288), (20, 20, 24))
    gd = ImageDraw.Draw(guide)
    for i, name in enumerate(["bg_house_day_21x9.png", "bg_village_night_21x9.png", "bg_market_dusk_21x9.png"]):
        im = saved[name].convert("RGB").copy()
        d = ImageDraw.Draw(im)
        for x in range(0, 631, 30):
            col = (255, 70, 70) if x % 60 == 0 else (255, 220, 60)
            d.line([(x, 0), (x, 270)], fill=col, width=1)
            d.text((x + 2, 2), str(x), fill=col)
        for y in (160, 180, 200, 210, 220, 225, 230, 240):
            col = (80, 255, 255) if y in (210, 225) else (120, 255, 140)
            d.line([(0, y), (630, y)], fill=col, width=1)
            d.text((2, y - 9), str(y), fill=col)
        gd.text((6, i * 288 + 3), name, fill=(255, 230, 120))
        guide.paste(im, (0, i * 288 + 18))
    out_g = "/data/user/0/ai.antigem/files/usr/tmp/ddn_grids.png"
    guide.save(out_g)
    print("Saved guide:", out_g)


if __name__ == "__main__":
    main()
