#!/usr/bin/env python3
"""
Extract crisp 100% sheet-sourced UI icons, round bronze buttons, HP/EN bar frame,
Boss horned-skull HP bar, 9-slice panel, Moli coin, and Treasure Chest from
/sdcard/dom-godot4/assets/dark_sheets/sheet_ui_icons.png (Image.NEAREST + BFS flood-fill).
Also creates 4-frame crescent slash strip (cols 1..4) from sheet_boss_vfx.png.
"""
import os
from collections import deque
from PIL import Image

SRC = "/sdcard/dom-godot4/assets/dark_sheets"
OUT = "/sdcard/dom-godot4/assets/pixel16"


def save(im: Image.Image, rel: str) -> None:
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p, "PNG")


def flood_remove_black(im: Image.Image, thresh: int = 24) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = bytearray(w * h)
    q = deque()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        return a == 0 or (r <= thresh and g <= thresh and b <= thresh)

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


def trim_alpha(im: Image.Image, thresh: int = 24):
    w, h = im.size
    px = im.load()
    x0, y0, x1, y1 = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= thresh:
                if x < x0: x0 = x
                if x > x1: x1 = x
                if y < y0: y0 = y
                if y > y1: y1 = y
    return None if x1 < 0 else im.crop((x0, y0, x1 + 1, y1 + 1))


def clear_rect_rgba(im: Image.Image, x0: int, y0: int, x1: int, y1: int) -> None:
    p = im.load()
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            p[x, y] = (0, 0, 0, 0)


def extract_item(raw: Image.Image, box: tuple[int, int, int, int], target_h: int,
                 clear_br_star: bool = False, inset: int = 0) -> Image.Image:
    x0, y0, x1, y1 = box
    cell = raw.crop((x0 - 6 + inset, y0 - 6 + inset, x1 + 6 - inset, y1 + 6 - inset))
    if clear_br_star:
        # Remove Gemini corner diamond watermark at bottom-right of dialog panel
        cp = cell.load()
        cw, ch = cell.size
        for y in range(int(ch * 0.80), ch):
            for x in range(int(cw * 0.80), cw):
                cp[x, y] = (0, 0, 0)
    rgba = flood_remove_black(cell, thresh=22)
    # Trim first using half-res NEAREST for crisp edges
    tr = trim_alpha(rgba, thresh=28)
    if tr is None:
        return Image.new("RGBA", (target_h, target_h), (0, 0, 0, 0))
    ratio = target_h / float(tr.height)
    nw = max(1, int(round(tr.width * ratio)))
    return tr.resize((nw, target_h), Image.Resampling.NEAREST)


def main():
    raw = Image.open(os.path.join(SRC, "sheet_ui_icons.png")).convert("RGB")

    # Row 0: 8 round bronze buttons
    r0_y = (164, 444)
    r0_btns = [
        ("ui/btn_left.png",   (80, 360),   44),
        ("ui/btn_right.png",  (400, 680),  44),
        ("ui/btn_attack.png", (724, 1004), 50),  # glowing cyan sword - LARGEST!
        ("ui/btn_jump.png",   (1044, 1324), 40), # winged gold jump arrow
        ("ui/btn_dash.png",   (1364, 1644), 38), # cyan dash runner
        ("ui/btn_potion.png", (1684, 1964), 32), # red HP potion round button
        ("ui/btn_pause.png",  (2004, 2284), 26), # pause button
        ("ui/btn_talk.png",   (2328, 2608), 26), # talk button
    ]
    for rel, (x0, x1), sz in r0_btns:
        im = extract_item(raw, (x0, r0_y[0], x1, r0_y[1]), sz)
        # Ensure exact square canvas centered cleanly
        can = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        if im.width > sz:
            im = im.resize((sz, max(1, int(round(im.height * sz / im.width)))), Image.Resampling.NEAREST)
        can.alpha_composite(im, ((sz - im.width) // 2, (sz - im.height) // 2))
        save(can, rel)

    # Row 1: 9 square framed icons
    r1_y = (620, 872)
    r1_items = [
        ("ui/btn_skill1.png",      (80, 332),   34),  # golden sand wave slash
        ("ui/btn_skill2.png",      (364, 616),  34),  # cyan whirlwind
        ("ui/btn_skill3.png",      (648, 900),  34),  # golden shield
        ("ui/icon_fire_slash.png", (932, 1188), 28),
        ("ui/icon_lightning.png",  (1216, 1468), 28),
        ("ui/hud_moli_icon.png",   (1500, 1752), 16), # Moli coin icon
        ("ui/hud_potion_icon.png", (1784, 2040), 16), # Potion icon
        ("ui/icon_chest_closed.png", (2068, 2324), 32),
        ("ui/icon_chest_open.png",   (2352, 2608), 32),
    ]
    for rel, (x0, x1), sz in r1_items:
        im = extract_item(raw, (x0, r1_y[0], x1, r1_y[1]), sz)
        can = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        if im.width > sz:
            im = im.resize((sz, max(1, int(round(im.height * sz / im.width)))), Image.Resampling.NEAREST)
        can.alpha_composite(im, ((sz - im.width) // 2, (sz - im.height) // 2))
        save(can, rel)

    # World pickups/props cut directly from inner area of Row 1 icons (no square frame border!)
    # Moli Coin world sprite (12x12)
    moli_inner = extract_item(raw, (1500, r1_y[0], 1752, r1_y[1]), 12, inset=44)
    save(moli_inner, "sprites/moli_coin.png")
    # Chest world sprites (26px tall, clean without square UI frame!)
    chest_c = extract_item(raw, (2068, r1_y[0], 2324, r1_y[1]), 24, inset=34)
    chest_o = extract_item(raw, (2352, r1_y[0], 2608, r1_y[1]), 26, inset=32)
    save(chest_c, "sprites/chest_closed.png")
    save(chest_o, "sprites/chest_open.png")

    # Row 2: Player HP/EN bar frame, Boss horned-skull HP bar, 9-slice dialog panel
    r2_y = (1008, 1380)
    # Player HP/EN frame (target height 38px -> ~66x38? No, keep aspect: 640x372 -> ~120x70 or 110x64? Let's make 100x58 or 86x50!)
    # Use 96x56 so it looks crisp & compact in top-left of 480x270!
    player_bar = extract_item(raw, (76, r2_y[0], 716, r2_y[1]), 42)
    # Darken/empty the baked red/cyan inner bar fills so real live ProgressBars fill accurately!
    pb_p = player_bar.load()
    pw, ph = player_bar.size
    for y in range(ph):
        for x in range(pw):
            r, g, b, a = pb_p[x, y]
            if a == 0: continue
            # Detect saturated red or cyan bar interior
            if (r > 120 and r > g * 1.8 and r > b * 1.8) or (b > 110 and g > 100 and b > r * 1.7):
                pb_p[x, y] = (18, 14, 18, 255)
    save(player_bar, "ui/player_bars_frame.png")

    # Boss horned-skull HP bar (from sheet row 2 col 1: 784..2112, height 372 -> scale to 240x67 -> crisp ~200x56!)
    boss_bar = extract_item(raw, (784, r2_y[0], 2112, r2_y[1]), 46)
    bb_p = boss_bar.load()
    bw, bh = boss_bar.size
    for y in range(bh):
        for x in range(int(bw * 0.14), int(bw * 0.86)):
            r, g, b, a = bb_p[x, y]
            if a == 0: continue
            # Empty inner crimson bar groove (keep skull horns & outer ornate border untouched!)
            if int(bh * 0.40) <= y <= int(bh * 0.64):
                if r > g * 1.45 and r > b * 1.3 and r > 70:
                    bb_p[x, y] = (22, 12, 14, 255)
    save(boss_bar, "ui/boss_bar_frame.png")

    # 9-slice dialog/victory panel (remove bottom-right Gemini star watermark cleanly!)
    dlg = raw.crop((2212 - 4, r2_y[0] - 4, 2588 + 4, r2_y[1] + 4))
    dp = dlg.load()
    dw, dh = dlg.size
    # Clear corner star (bottom-right ~70x70 region outside bronze corner bracket)
    # Inspecting original: bracket sits right inside, star overlaps corner slightly -> mirror top-right corner bracket over bottom-right!
    top_right = dlg.crop((dw - 92, 0, dw, 92))
    mirrored_br = top_right.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    dlg.paste(mirrored_br, (dw - 92, dh - 92))
    dlg_rgba = flood_remove_black(dlg, thresh=22)
    dlg_tr = trim_alpha(dlg_rgba, thresh=28)
    dlg_64 = dlg_tr.resize((64, 64), Image.Resampling.NEAREST)
    save(dlg_64, "ui/panel_9slice.png")

    # Measure exact inner bar groove rects in player_bars_frame & boss_bar_frame
    print("player_bars_frame size:", player_bar.size)
    print("boss_bar_frame size:", boss_bar.size)
    print("panel_9slice size:", dlg_64.size)

    # Also build exact 4-frame crescent slash strip (cols 1..4 of row 0 in sheet_boss_vfx.png, keeping pure black for ADD!)
    bvfx = Image.open(os.path.join(SRC, "sheet_boss_vfx.png")).convert("RGB")
    fw, fh = 44, 44
    slash4 = Image.new("RGB", (fw * 4, fh), (0, 0, 0))
    crescent_cols = [(1656, 1784), (1912, 2044), (2172, 2316), (2396, 2588)]
    for i, (cx0, cx1) in enumerate(crescent_cols):
        cell = bvfx.crop((cx0 - 6, 50, cx1 + 6, 258))
        cp = cell.load()
        for y in range(cell.height):
            for x in range(cell.width):
                r, g, b = cp[x, y]
                if r <= 16 and g <= 16 and b <= 16:
                    cp[x, y] = (0, 0, 0)
        sc = min((fw - 2) / float(cell.width), (fh - 2) / float(cell.height))
        nw, nh = max(1, int(round(cell.width * sc))), max(1, int(round(cell.height * sc)))
        scaled = cell.resize((nw, nh), Image.Resampling.NEAREST)
        slash4.paste(scaled, (i * fw + (fw - nw) // 2, (fh - nh) // 2))
    save(slash4, "vfx/vfx_slash_4f.png")
    print("Saved vfx_slash_4f.png:", slash4.size)

    # Audit sheet of all newly extracted UI icons & bars
    sheet = Image.new("RGBA", (620, 260), (24, 18, 28, 255))
    def put(rel, x, y):
        im = Image.open(os.path.join(OUT, rel)).convert("RGBA")
        sheet.alpha_composite(im, (x, y))
    x = 8
    for rel, _, _ in r0_btns:
        put(rel, x, 8); x += 56
    x = 8
    for rel, _, _ in r1_items:
        put(rel, x, 68); x += 42
    put("sprites/moli_coin.png", 420, 74)
    put("sprites/chest_closed.png", 448, 70)
    put("sprites/chest_open.png", 488, 68)
    put("ui/player_bars_frame.png", 8, 120)
    put("ui/boss_bar_frame.png", 120, 122)
    put("ui/panel_9slice.png", 380, 120)
    put("vfx/vfx_slash_4f.png", 8, 190)
    sheet.save(os.path.join(os.environ["TMPDIR"], "ui_extracted_audit.png"))
    print("Saved ui_extracted_audit.png")


if __name__ == "__main__":
    main()
