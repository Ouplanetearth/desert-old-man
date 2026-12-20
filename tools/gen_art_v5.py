#!/usr/bin/env python3
"""Procedural 16-bit Warm Desert Pixel Art generator matching Desert Old Man Art Bible."""
import math
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_DIR = os.path.join(ROOT, "assets", "sprites", "ui_v5")
PROPS_DIR = os.path.join(ROOT, "assets", "sprites", "props")
VFX_DIR = os.path.join(ROOT, "assets", "sprites", "vfx")
os.makedirs(UI_DIR, exist_ok=True)
os.makedirs(PROPS_DIR, exist_ok=True)
os.makedirs(VFX_DIR, exist_ok=True)

rng = random.Random(202605)

# Art Bible palette
INK = (32, 18, 10, 255)
WOOD_DARK = (74, 42, 23, 255)
WOOD_MID = (115, 71, 41, 255)
WOOD_HI = (155, 101, 56, 255)
WOOD_DEEP = (52, 29, 16, 255)
BRASS_DARK = (120, 82, 28, 255)
BRASS_MID = (204, 150, 52, 255)
BRASS_HI = (246, 212, 118, 255)
BRASS_SHADOW = (78, 50, 16, 255)
PARCH_EDGE = (169, 130, 78, 255)
PARCH_MID = (233, 208, 154, 255)
PARCH_HI = (246, 229, 188, 255)
TERRA_DARK = (132, 52, 32, 255)
TERRA_MID = (184, 83, 52, 255)
TERRA_HI = (219, 118, 76, 255)
TEAL_DARK = (26, 86, 98, 255)
TEAL_MID = (46, 138, 152, 255)
TEAL_HI = (110, 208, 222, 255)
OBS_DARK = (28, 17, 42, 255)
OBS_MID = (54, 34, 80, 255)
OBS_HI = (132, 82, 198, 255)
LEATHER_DARK = (58, 33, 18, 255)
LEATHER_MID = (102, 60, 34, 255)
LEATHER_HI = (142, 88, 50, 255)
DANGER_DARK = (118, 30, 24, 255)
DANGER_MID = (182, 56, 46, 255)
DANGER_HI = (236, 108, 92, 255)
CREAM = (250, 236, 200, 255)
CLEAR = (0, 0, 0, 0)


def px_rect(d, x0, y0, x1, y1, fill):
    d.rectangle([x0, y0, x1, y1], fill=fill)


def add_wood_grain(img, x0, y0, x1, y1, base, dark, hi, horizontal=True, density=0.35):
    px = img.load()
    if horizontal:
        for y in range(y0, y1 + 1):
            is_plank = (y - y0) % 12 == 0 and y != y0
            for x in range(x0, x1 + 1):
                if is_plank:
                    px[x, y] = dark
                elif (x + y * 3 + rng.randint(0, 2)) % 17 == 0 and rng.random() < density:
                    px[x, y] = dark
                elif (x * 2 + y) % 23 == 0 and rng.random() < density * 0.7:
                    px[x, y] = hi
                else:
                    px[x, y] = base
    else:
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                if (y + x * 2) % 19 == 0 and rng.random() < density:
                    px[x, y] = dark
                else:
                    px[x, y] = base


def draw_rivet(px, cx, cy):
    px[cx, cy] = BRASS_HI
    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        if 0 <= cx + dx < 2000 and 0 <= cy + dy < 2000:
            px[cx + dx, cy + dy] = BRASS_MID
    px[cx + 1, cy + 1] = BRASS_SHADOW


def make_nine_slice_panel(name, w, h, inner_base, inner_dark, inner_hi, border_outer=BRASS_MID, border_hi=BRASS_HI, border_dark=BRASS_DARK, grain=True):
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    # Rounded pixel corners (cut 2px corner)
    px_rect(d, 2, 0, w - 3, h - 1, INK)
    px_rect(d, 0, 2, w - 1, h - 3, INK)
    px_rect(d, 1, 1, w - 2, h - 2, INK)

    # Outer brass rim
    px_rect(d, 2, 2, w - 3, h - 3, border_outer)
    px_rect(d, 2, 2, w - 3, 3, border_hi)
    px_rect(d, 2, 2, 3, h - 3, border_hi)
    px_rect(d, 2, h - 4, w - 3, h - 3, border_dark)
    px_rect(d, w - 4, 2, w - 3, h - 3, border_dark)

    # Inner dark bevel
    px_rect(d, 5, 5, w - 6, h - 6, INK)
    px_rect(d, 6, 6, w - 7, h - 7, inner_dark)

    # Fill body
    if grain:
        add_wood_grain(img, 7, 7, w - 8, h - 8, inner_base, inner_dark, inner_hi, True, 0.30)
    else:
        px = img.load()
        for y in range(7, h - 7):
            for x in range(7, w - 7):
                edge_dist = min(x - 7, y - 7, w - 8 - x, h - 8 - y)
                if edge_dist < 3 and rng.random() < 0.35:
                    px[x, y] = inner_dark
                elif rng.random() < 0.06:
                    px[x, y] = inner_hi
                else:
                    px[x, y] = inner_base

    # Inner brass filigree line
    px_rect(d, 8, 8, w - 9, 8, border_dark)
    px_rect(d, 8, h - 9, w - 9, h - 9, border_dark)
    px_rect(d, 8, 8, 8, h - 9, border_dark)
    px_rect(d, w - 9, 8, w - 9, h - 9, border_dark)

    # Corner brass brackets + rivets
    px = img.load()
    for (cx, cy) in [(4, 4), (w - 5, 4), (4, h - 5), (w - 5, h - 5)]:
        draw_rivet(px, cx, cy)
    # Small decorative corner caps
    for (bx, by, sx, sy) in [(2, 2, 1, 1), (w - 3, 2, -1, 1), (2, h - 3, 1, -1), (w - 3, h - 3, -1, -1)]:
        for k in range(1, 10):
            if 0 <= bx + sx * k < w and 0 <= by + sy * 1 < h:
                px[bx + sx * k, by + sy * 1] = border_hi if sy > 0 else border_dark
            if 0 <= bx + sx * 1 < w and 0 <= by + sy * k < h:
                px[bx + sx * 1, by + sy * k] = border_hi if sx > 0 else border_dark

    # Top inner subtle highlight
    px_rect(d, 9, 9, w - 10, 9, inner_hi)
    img.save(os.path.join(UI_DIR, name))


def make_button(name, w, h, top_c, mid_c, bot_c, rim_c, rim_hi, rim_dark, pressed=False):
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    shift = 2 if pressed else 0
    # Drop shadow when not pressed
    if not pressed:
        px_rect(d, 3, 4, w - 2, h - 1, (20, 10, 5, 160))
    y0 = shift
    y1 = h - 3 + shift if not pressed else h - 1
    px_rect(d, 2, y0, w - 3, y1, INK)
    px_rect(d, 0, y0 + 2, w - 1, y1 - 2, INK)
    px_rect(d, 1, y0 + 1, w - 2, y1 - 1, INK)
    # Brass rim
    px_rect(d, 2, y0 + 2, w - 3, y1 - 2, rim_c)
    px_rect(d, 2, y0 + 2, w - 3, y0 + 3, rim_dark if pressed else rim_hi)
    px_rect(d, 2, y1 - 3, w - 3, y1 - 2, rim_hi if pressed else rim_dark)
    # Face
    px_rect(d, 4, y0 + 4, w - 5, y1 - 4, mid_c)
    px_rect(d, 4, y0 + 4, w - 5, y0 + 6, bot_c if pressed else top_c)
    px_rect(d, 4, y1 - 6, w - 5, y1 - 4, mid_c if pressed else bot_c)
    # Texture specks
    px = img.load()
    for y in range(y0 + 7, y1 - 6):
        for x in range(5, w - 5):
            if (x + y * 3) % 29 == 0:
                px[x, y] = bot_c
            elif (x * 2 + y) % 31 == 0 and not pressed:
                px[x, y] = top_c
    # Side rivets
    if w >= 40 and h >= 28:
        cy = (y0 + y1) // 2
        px[6, cy] = BRASS_HI
        px[w - 7, cy] = BRASS_HI
        px[6, cy + 1] = BRASS_SHADOW
        px[w - 7, cy + 1] = BRASS_SHADOW
    img.save(os.path.join(UI_DIR, name))


def make_bar_frame():
    w, h = 96, 20
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    px_rect(d, 2, 0, w - 3, h - 1, INK)
    px_rect(d, 0, 2, w - 1, h - 3, INK)
    px_rect(d, 1, 1, w - 2, h - 2, INK)
    px_rect(d, 2, 2, w - 3, h - 3, BRASS_MID)
    px_rect(d, 2, 2, w - 3, 3, BRASS_HI)
    px_rect(d, 2, h - 4, w - 3, h - 3, BRASS_DARK)
    px_rect(d, 4, 4, w - 5, h - 5, (28, 16, 10, 255))
    px_rect(d, 5, 5, w - 6, h - 6, (44, 26, 16, 255))
    px = img.load()
    for cx in [3, w - 4]:
        px[cx, 3] = BRASS_HI
        px[cx, h - 4] = BRASS_HI
    img.save(os.path.join(UI_DIR, "bar_frame.png"))


def make_bar_fill(name, hi, mid, lo):
    w, h = 32, 12
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    px_rect(d, 0, 0, w - 1, 2, hi)
    px_rect(d, 0, 3, w - 1, h - 4, mid)
    px_rect(d, 0, h - 3, w - 1, h - 1, lo)
    px = img.load()
    for x in range(0, w, 6):
        px[x, 1] = (255, 250, 235, 255)
    img.save(os.path.join(UI_DIR, name))


def make_icon_20(name, kind):
    img = Image.new("RGBA", (20, 20), CLEAR)
    d = ImageDraw.Draw(img)
    if kind == "hp":
        # Heart pixel art
        pts = [
            "00111000011100",
            "01222100122210",
            "12332211222221",
            "12322222222221",
            "12222222222221",
            "12222222222441",
            "01222222224410",
            "00122222244100",
            "00012222441000",
            "00001224410000",
            "00000124100000",
            "00000011000000",
        ]
        cmap = {"1": INK, "2": (212, 48, 42, 255), "3": (255, 165, 150, 255), "4": (132, 22, 22, 255)}
    elif kind == "stamina":
        pts = [
            "00000011110000",
            "00000122210000",
            "00001232100000",
            "00012321000000",
            "00122221111000",
            "01233222221000",
            "00000122210000",
            "00001224100000",
            "00012410000000",
            "00124100000000",
            "00110000000000",
        ]
        cmap = {"1": INK, "2": (244, 198, 62, 255), "3": (255, 245, 178, 255), "4": (176, 118, 24, 255)}
    elif kind == "hunger":
        # Roasted skewer / drumstick
        pts = [
            "00000111110000",
            "00001233221000",
            "00012322224100",
            "00012222244100",
            "00012222441000",
            "00001224410000",
            "00001144100000",
            "00013311000000",
            "00133100000000",
            "01313100000000",
            "01101100000000",
        ]
        cmap = {"1": INK, "2": (205, 122, 52, 255), "3": (245, 224, 184, 255), "4": (132, 66, 26, 255)}
    elif kind == "thirst":
        pts = [
            "00000011000000",
            "00000122100000",
            "00001232210000",
            "00012322221000",
            "00123222224100",
            "01232222224410",
            "01222222244410",
            "01222222444100",
            "00122224441000",
            "00014444410000",
            "00001111100000",
        ]
        cmap = {"1": INK, "2": (64, 182, 212, 255), "3": (190, 244, 255, 255), "4": (26, 108, 148, 255)}
    elif kind == "cold":
        pts = [
            "00000011000000",
            "00010012001000",
            "00001123110000",
            "01000122100010",
            "12111233211121",
            "00001233210000",
            "01000122100010",
            "00001122110000",
            "00010012001000",
            "00000011000000",
        ]
        cmap = {"1": INK, "2": (130, 212, 250, 255), "3": (232, 250, 255, 255)}
    else:  # moli coin
        pts = [
            "00001111110000",
            "00112233221100",
            "01233222224210",
            "01232122214210",
            "12222123114421",
            "12222132114421",
            "12222122214421",
            "01222222244210",
            "01242222444210",
            "00114444441100",
            "00001111110000",
        ]
        cmap = {"1": INK, "2": BRASS_MID, "3": BRASS_HI, "4": BRASS_DARK}
    ox = (20 - len(pts[0])) // 2
    oy = (20 - len(pts)) // 2
    px = img.load()
    for r, row in enumerate(pts):
        for c, ch in enumerate(row):
            if ch in cmap:
                px[ox + c, oy + r] = cmap[ch]
    img.save(os.path.join(UI_DIR, name))


def make_touch_medallion(name, size, ring_c, fill_c, fill_hi, fill_lo, icon_kind):
    img = Image.new("RGBA", (size, size), CLEAR)
    d = ImageDraw.Draw(img)
    cx = size / 2.0 - 0.5
    cy = size / 2.0 - 0.5
    r_outer = size / 2.0 - 2.0
    px = img.load()
    for y in range(size):
        for x in range(size):
            dist = math.hypot(x - cx, y - cy)
            if dist <= r_outer + 1.2 and dist > r_outer - 1.2:
                px[x, y] = INK
            elif dist <= r_outer - 1.2 and dist > r_outer - 5.2:
                # Brass ring with diagonal highlight
                ang = (x - cx) + (y - cy)
                if ang < -r_outer * 0.45:
                    px[x, y] = BRASS_HI
                elif ang > r_outer * 0.45:
                    px[x, y] = BRASS_DARK
                else:
                    px[x, y] = ring_c
            elif dist <= r_outer - 5.2 and dist > r_outer - 6.8:
                px[x, y] = INK
            elif dist <= r_outer - 6.8:
                dy = (y - cy) / r_outer
                if dy < -0.25:
                    c = fill_hi
                elif dy > 0.25:
                    c = fill_lo
                else:
                    c = fill_c
                # Subtle leather grain
                if (x * 7 + y * 13) % 41 == 0:
                    c = fill_lo
                elif (x * 11 + y * 5) % 53 == 0:
                    c = fill_hi
                px[x, y] = c
    # Small rivets around ring
    for i in range(4):
        ang = math.pi / 4 + i * math.pi / 2
        rx = int(round(cx + math.cos(ang) * (r_outer - 3.2)))
        ry = int(round(cy + math.sin(ang) * (r_outer - 3.2)))
        if 0 <= rx < size and 0 <= ry < size:
            px[rx, ry] = BRASS_HI

    # Inner pixel icon
    s = size
    c_mid = s // 2
    if icon_kind == "sword":
        # Diagonal desert blade + crossguard
        for i in range(-16, 17):
            x, y = c_mid + i, c_mid - i
            d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=INK)
        for i in range(-12, 16):
            x, y = c_mid + i, c_mid - i
            col = (232, 240, 246, 255) if i > 0 else (188, 200, 212, 255)
            d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=col)
        # Guard
        for i in range(-8, 9):
            x, y = c_mid - 7 + i, c_mid + 7 + i
            d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=BRASS_DARK)
            d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=BRASS_HI)
        # Pommel
        d.ellipse([c_mid - 19, c_mid + 12, c_mid - 12, c_mid + 19], fill=BRASS_MID, outline=INK)
    elif icon_kind == "parry":
        pts = [(c_mid, c_mid - 18), (c_mid + 15, c_mid - 12), (c_mid + 12, c_mid + 7), (c_mid, c_mid + 18), (c_mid - 12, c_mid + 7), (c_mid - 15, c_mid - 12)]
        d.polygon(pts, fill=TEAL_MID, outline=INK)
        inner = [(c_mid, c_mid - 13), (c_mid + 10, c_mid - 9), (c_mid + 8, c_mid + 5), (c_mid, c_mid + 13), (c_mid - 8, c_mid + 5), (c_mid - 10, c_mid - 9)]
        d.polygon(inner, fill=TEAL_HI, outline=BRASS_HI)
        d.line([(c_mid, c_mid - 11), (c_mid, c_mid + 11)], fill=BRASS_HI, width=3)
        d.line([(c_mid - 8, c_mid - 2), (c_mid + 8, c_mid - 2)], fill=BRASS_HI, width=3)
    elif icon_kind == "gun":
        # Flintlock pistol silhouette
        d.rectangle([c_mid - 10, c_mid - 6, c_mid + 18, c_mid + 2], fill=INK)
        d.rectangle([c_mid - 9, c_mid - 5, c_mid + 16, c_mid], fill=(198, 206, 214, 255))
        d.rectangle([c_mid - 15, c_mid - 1, c_mid - 4, c_mid + 13], fill=INK)
        d.rectangle([c_mid - 13, c_mid + 1, c_mid - 6, c_mid + 11], fill=WOOD_HI)
        d.rectangle([c_mid + 12, c_mid - 7, c_mid + 18, c_mid - 4], fill=BRASS_HI)
        # Flash spark
        d.ellipse([c_mid + 17, c_mid - 7, c_mid + 23, c_mid - 1], fill=(255, 224, 98, 255))
    elif icon_kind == "dodge":
        # Three wind dash chevrons
        for off, col in [(-11, CREAM), (-2, BRASS_HI), (7, (255, 245, 200, 255))]:
            pts = [(c_mid + off - 5, c_mid - 11), (c_mid + off + 5, c_mid), (c_mid + off - 5, c_mid + 11), (c_mid + off - 1, c_mid + 11), (c_mid + off + 9, c_mid), (c_mid + off - 1, c_mid - 11)]
            d.polygon(pts, fill=col, outline=INK)
    elif icon_kind == "interact":
        # Crisp open hand / brass key star
        d.ellipse([c_mid - 12, c_mid - 12, c_mid + 12, c_mid + 12], fill=BRASS_MID, outline=INK)
        d.ellipse([c_mid - 7, c_mid - 7, c_mid + 7, c_mid + 7], fill=CREAM, outline=BRASS_DARK)
        d.rectangle([c_mid - 2, c_mid - 16, c_mid + 2, c_mid + 16], fill=BRASS_HI)
        d.rectangle([c_mid - 16, c_mid - 2, c_mid + 16, c_mid + 2], fill=BRASS_HI)
    elif icon_kind == "skill":
        # Empty recessed slot star
        d.ellipse([c_mid - 14, c_mid - 14, c_mid + 14, c_mid + 14], outline=BRASS_DARK, width=2)
    elif icon_kind == "analog_base":
        # Subtle compass cross inside leather pad
        d.line([(c_mid, 18), (c_mid, size - 18)], fill=(180, 134, 62, 130), width=3)
        d.line([(18, c_mid), (size - 18, c_mid)], fill=(180, 134, 62, 130), width=3)
        for dx, dy in [(0, -r_outer + 18), (0, r_outer - 18), (-r_outer + 18, 0), (r_outer - 18, 0)]:
            px_x, px_y = int(cx + dx), int(cy + dy)
            d.polygon([(px_x, px_y - 5), (px_x + 5, px_y), (px_x, px_y + 5), (px_x - 5, px_y)], fill=BRASS_HI, outline=INK)
    elif icon_kind == "analog_knob":
        # Concentric brass dome cap
        d.ellipse([c_mid - 12, c_mid - 12, c_mid + 12, c_mid + 12], fill=BRASS_MID, outline=INK)
        d.ellipse([c_mid - 7, c_mid - 7, c_mid + 7, c_mid + 7], fill=BRASS_HI)
    img.save(os.path.join(UI_DIR, name))


def make_slot_frame(name, border_c, glow_c, inner_c):
    s = 64
    img = Image.new("RGBA", (s, s), CLEAR)
    d = ImageDraw.Draw(img)
    if glow_c:
        px_rect(d, 0, 0, s - 1, s - 1, (glow_c[0], glow_c[1], glow_c[2], 95))
        px_rect(d, 2, 2, s - 3, s - 3, (glow_c[0], glow_c[1], glow_c[2], 180))
    px_rect(d, 3, 3, s - 4, s - 4, INK)
    px_rect(d, 4, 4, s - 5, s - 5, border_c)
    px_rect(d, 7, 7, s - 8, s - 8, INK)
    px_rect(d, 8, 8, s - 9, s - 9, inner_c)
    # Recessed top shadow
    px_rect(d, 8, 8, s - 9, 10, (0, 0, 0, 60))
    px = img.load()
    for (cx, cy) in [(5, 5), (s - 6, 5), (5, s - 6), (s - 6, s - 6)]:
        px[cx, cy] = BRASS_HI
    img.save(os.path.join(UI_DIR, name))


def make_price_tag(name, bg, hi, dark):
    w, h = 44, 22
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    pts = [(6, 1), (w - 2, 1), (w - 2, h - 2), (6, h - 2), (1, h // 2)]
    d.polygon(pts, fill=bg, outline=INK)
    d.line([(7, 2), (w - 3, 2)], fill=hi)
    d.line([(7, h - 3), (w - 3, h - 3)], fill=dark)
    d.ellipse([6, h // 2 - 2, 9, h // 2 + 1], fill=INK)
    img.save(os.path.join(UI_DIR, name))


def make_shop_table_12slots():
    """Single big top-down carved acacia wood display table with 6x2 bays & woven terracotta runners."""
    w, h = 512, 240
    img = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    # Ground contact shadow
    px_rect(d, 10, h - 18, w - 10, h - 2, (20, 10, 5, 130))
    # Table legs visible at bottom front apron
    px_rect(d, 20, h - 42, 46, h - 8, INK)
    px_rect(d, 22, h - 40, 44, h - 10, WOOD_DEEP)
    px_rect(d, w - 46, h - 42, w - 20, h - 8, INK)
    px_rect(d, w - 44, h - 40, w - 22, h - 10, WOOD_DEEP)
    # Table front apron
    px_rect(d, 12, h - 44, w - 12, h - 18, INK)
    add_wood_grain(img, 14, h - 42, w - 14, h - 20, WOOD_DARK, WOOD_DEEP, WOOD_MID, True, 0.35)
    # Brass studs on apron
    px = img.load()
    for sx in range(36, w - 30, 62):
        draw_rivet(px, sx, h - 31)

    # Main top slab
    px_rect(d, 6, 8, w - 7, h - 36, INK)
    px_rect(d, 10, 12, w - 11, h - 40, BRASS_MID)
    px_rect(d, 10, 12, w - 11, 14, BRASS_HI)
    px_rect(d, 10, h - 42, w - 11, h - 40, BRASS_DARK)
    px_rect(d, 14, 16, w - 15, h - 44, INK)
    add_wood_grain(img, 16, 18, w - 17, h - 46, WOOD_MID, WOOD_DARK, WOOD_HI, True, 0.32)

    # Two horizontal woven terracotta cloth runners under the 6x2 bays
    for row_y in [36, 118]:
        px_rect(d, 24, row_y, w - 25, row_y + 62, TERRA_DARK)
        px_rect(d, 26, row_y + 2, w - 27, row_y + 60, TERRA_MID)
        # Gold trim diamonds
        for rx in range(28, w - 32, 16):
            d.polygon([(rx + 6, row_y + 2), (rx + 10, row_y + 5), (rx + 6, row_y + 8), (rx + 2, row_y + 5)], fill=BRASS_HI)
            d.polygon([(rx + 6, row_y + 54), (rx + 10, row_y + 57), (rx + 6, row_y + 60), (rx + 2, row_y + 57)], fill=BRASS_HI)

    # 12 recessed display bays (6 columns x 2 rows)
    cell_w, cell_h = 68, 62
    gap_x = 9
    start_x = 29
    row_ys = [36, 118]
    for ry in row_ys:
        for col in range(6):
            x0 = start_x + col * (cell_w + gap_x)
            y0 = ry
            x1 = x0 + cell_w
            y1 = y0 + cell_h
            px_rect(d, x0, y0, x1, y1, INK)
            px_rect(d, x0 + 2, y0 + 2, x1 - 2, y1 - 2, (214, 182, 128, 255))
            px_rect(d, x0 + 4, y0 + 4, x1 - 4, y1 - 4, (192, 158, 106, 255))
            px_rect(d, x0 + 4, y0 + 4, x1 - 4, y0 + 7, (132, 98, 62, 255))
            # Corner brass brackets
            for (cx, cy) in [(x0 + 2, y0 + 2), (x1 - 3, y0 + 2), (x0 + 2, y1 - 3), (x1 - 3, y1 - 3)]:
                px[cx, cy] = BRASS_HI
            # Bottom brass nameplate strip
            px_rect(d, x0 + 18, y1 - 7, x1 - 18, y1 - 2, BRASS_DARK)
            px_rect(d, x0 + 19, y1 - 6, x1 - 19, y1 - 3, BRASS_MID)

    # Heavy corner brass plates on table slab
    for (cx, cy) in [(18, 20), (w - 19, 20), (18, h - 48), (w - 19, h - 48)]:
        draw_rivet(px, cx, cy)
    img.save(os.path.join(PROPS_DIR, "shop_table_12slots.png"))


def make_vignette():
    w, h = 512, 288
    img = Image.new("RGBA", (w, h), CLEAR)
    px = img.load()
    for y in range(h):
        ny = (y / (h - 1)) * 2.0 - 1.0
        for x in range(w):
            nx = (x / (w - 1)) * 2.0 - 1.0
            d = math.sqrt(nx * nx * 0.92 + ny * ny * 1.15)
            alpha = max(0.0, min(1.0, (d - 0.52) / 0.85))
            alpha = alpha * alpha * 0.82
            px[x, y] = (14, 8, 12, int(alpha * 255))
    img.save(os.path.join(UI_DIR, "vignette_radial.png"))


def make_vfx():
    # 3 slash combo arcs
    for i, (col_core, col_edge, sweep) in enumerate([
        ((255, 245, 210, 245), (235, 168, 56, 210), (-1.1, 0.9)),
        ((255, 232, 198, 245), (218, 118, 48, 220), (1.1, -0.9)),
        ((255, 250, 232, 255), (238, 86, 52, 240), (-1.45, 1.35)),
    ]):
        s = 96
        img = Image.new("RGBA", (s, s), CLEAR)
        px = img.load()
        cx, cy = 44, 48
        r_max = 36 + i * 4
        r_min = 20 - i * 2
        for y in range(s):
            for x in range(s):
                dx, dy = x - cx, y - cy
                dist = math.hypot(dx, dy)
                ang = math.atan2(dy, dx)
                a0, a1 = min(sweep), max(sweep)
                if a0 <= ang <= a1 and r_min <= dist <= r_max:
                    t = (ang - a0) / (a1 - a0)
                    thick = math.sin(t * math.pi)
                    mid = (r_min + r_max) / 2.0
                    dnorm = abs(dist - mid) / ((r_max - r_min) / 2.0)
                    if dnorm < thick * 0.95:
                        if dnorm < thick * 0.42:
                            px[x, y] = col_core
                        else:
                            alpha = int(col_edge[3] * (1.0 - dnorm * 0.45) * thick)
                            px[x, y] = (col_edge[0], col_edge[1], col_edge[2], max(40, alpha))
        img.save(os.path.join(VFX_DIR, f"slash_arc_{i}.png"))

    # 3 parry spark frames
    for i in range(3):
        s = 96
        img = Image.new("RGBA", (s, s), CLEAR)
        d = ImageDraw.Draw(img)
        cx = cy = s // 2
        r = 14 + i * 13
        w = max(2, 6 - i * 2)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(248, 224, 128, 255 - i * 65), width=w)
        ray = 26 + i * 10
        d.line([(cx - ray, cy), (cx + ray, cy)], fill=(255, 250, 225, 255 - i * 70), width=max(1, 5 - i))
        d.line([(cx, cy - ray), (cx, cy + ray)], fill=(255, 250, 225, 255 - i * 70), width=max(1, 5 - i))
        dr = int(ray * 0.65)
        d.line([(cx - dr, cy - dr), (cx + dr, cy + dr)], fill=(120, 226, 240, 230 - i * 70), width=max(1, 3 - i))
        d.line([(cx + dr, cy - dr), (cx - dr, cy + dr)], fill=(120, 226, 240, 230 - i * 70), width=max(1, 3 - i))
        img.save(os.path.join(VFX_DIR, f"parry_spark_{i}.png"))

    # Bullet trail
    img = Image.new("RGBA", (48, 12), CLEAR)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 4, 34, 7], fill=(235, 198, 120, 140))
    d.ellipse([28, 2, 46, 9], fill=(255, 236, 150, 255))
    d.ellipse([34, 3, 44, 8], fill=(255, 255, 240, 255))
    img.save(os.path.join(VFX_DIR, "bullet_trail.png"))

    # Boss red telegraph rune ring
    s = 128
    img = Image.new("RGBA", (s, s), CLEAR)
    d = ImageDraw.Draw(img)
    d.ellipse([4, 4, s - 5, s - 5], fill=(220, 32, 32, 58), outline=(255, 72, 56, 235), width=4)
    d.ellipse([18, 18, s - 19, s - 19], outline=(255, 152, 88, 190), width=2)
    d.line([(s // 2, 8), (s // 2, s - 8)], fill=(255, 72, 56, 150), width=2)
    d.line([(8, s // 2), (s - 8, s // 2)], fill=(255, 72, 56, 150), width=2)
    img.save(os.path.join(VFX_DIR, "boss_telegraph.png"))

    # Weather / dust particles
    def save_particle(name, size, draw_fn):
        im = Image.new("RGBA", (size, size), CLEAR)
        draw_fn(ImageDraw.Draw(im), size)
        im.save(os.path.join(VFX_DIR, name))

    save_particle("particle_sand.png", 12, lambda dr, s: dr.rectangle([2, 4, 9, 6], fill=(242, 206, 134, 210)))
    save_particle("particle_ember.png", 12, lambda dr, s: (dr.ellipse([2, 2, 9, 9], fill=(245, 118, 36, 180)), dr.ellipse([4, 4, 7, 7], fill=(255, 236, 128, 255))))
    save_particle("particle_snow.png", 12, lambda dr, s: (dr.ellipse([3, 3, 8, 8], fill=(220, 240, 255, 235)), dr.rectangle([5, 1, 6, 10], fill=(245, 252, 255, 220))))
    save_particle("particle_rain.png", 16, lambda dr, s: dr.line([(12, 1), (3, 14)], fill=(176, 218, 244, 185), width=2))
    save_particle("particle_dust.png", 16, lambda dr, s: dr.ellipse([2, 2, 13, 13], fill=(238, 204, 146, 120)))

    # World Map soft cloud shadow
    img = Image.new("RGBA", (220, 120), CLEAR)
    px = img.load()
    for y in range(120):
        for x in range(220):
            dx = (x - 110) / 96.0
            dy = (y - 60) / 48.0
            n = math.sin(x * 0.07) * 0.14 + math.cos(y * 0.11) * 0.12
            v = 1.0 - (dx * dx + dy * dy + n)
            if v > 0:
                px[x, y] = (38, 22, 14, int(min(1.0, v) * 92))
    img.save(os.path.join(VFX_DIR, "cloud_shadow.png"))

    # World Map sand fog patch
    img = Image.new("RGBA", (240, 160), CLEAR)
    px = img.load()
    for y in range(160):
        for x in range(240):
            dx = (x - 120) / 108.0
            dy = (y - 80) / 72.0
            wob = math.sin(x * 0.06 + y * 0.04) * 0.18 + math.cos(y * 0.09) * 0.12
            v = 1.0 - (dx * dx + dy * dy + wob)
            if v > 0:
                a = int(min(1.0, v * 1.4) * 218)
                px[x, y] = (204, 168, 112, a)
    img.save(os.path.join(VFX_DIR, "fog_sand_patch.png"))

    # Beacon glow ring
    img = Image.new("RGBA", (64, 64), CLEAR)
    px = img.load()
    for y in range(64):
        for x in range(64):
            dist = math.hypot(x - 31.5, y - 31.5)
            if dist < 29:
                t = max(0.0, 1.0 - dist / 29.0)
                px[x, y] = (255, 222, 122, int(t * t * 235))
    img.save(os.path.join(VFX_DIR, "beacon_glow.png"))

    # Intro Scene 2 Kuisar Obsidian Shadow Silhouette with glowing violet eyes
    img = Image.new("RGBA", (280, 320), CLEAR)
    d = ImageDraw.Draw(img)
    # Hooded robe towering silhouette
    d.polygon([(140, 26), (92, 68), (74, 136), (34, 290), (88, 310), (140, 298), (196, 310), (246, 290), (206, 136), (188, 68)], fill=(18, 9, 28, 225))
    # Crown/horns of fractured rune seal
    d.polygon([(112, 42), (96, 8), (126, 34)], fill=(48, 22, 74, 235))
    d.polygon([(168, 42), (184, 8), (154, 34)], fill=(48, 22, 74, 235))
    d.polygon([(140, 34), (132, 0), (148, 34)], fill=(116, 56, 186, 215))
    # Violet outer aura wisps
    d.ellipse([54, 60, 226, 250], outline=(146, 68, 238, 120), width=5)
    # Staff silhouette
    d.rectangle([208, 42, 220, 304], fill=(28, 14, 42, 240))
    d.ellipse([196, 18, 232, 54], fill=(168, 86, 255, 220), outline=(238, 198, 255, 255), width=3)
    # Glowing eyes
    d.ellipse([110, 82, 130, 94], fill=(214, 142, 255, 255))
    d.ellipse([116, 85, 124, 91], fill=(255, 246, 255, 255))
    d.ellipse([150, 82, 170, 94], fill=(214, 142, 255, 255))
    d.ellipse([156, 85, 164, 91], fill=(255, 246, 255, 255))
    img.save(os.path.join(VFX_DIR, "intro_kuisar_shadow.png"))


def main():
    make_nine_slice_panel("panel_wood_brass.png", 96, 96, WOOD_MID, WOOD_DARK, WOOD_HI, BRASS_MID, BRASS_HI, BRASS_DARK, True)
    make_nine_slice_panel("panel_parchment.png", 96, 96, PARCH_MID, PARCH_EDGE, PARCH_HI, BRASS_MID, BRASS_HI, BRASS_DARK, False)
    make_nine_slice_panel("panel_dialogue.png", 128, 96, WOOD_DARK, WOOD_DEEP, WOOD_MID, BRASS_MID, BRASS_HI, BRASS_DARK, True)
    make_nine_slice_panel("panel_obsidian.png", 96, 96, OBS_MID, OBS_DARK, OBS_HI, BRASS_MID, BRASS_HI, BRASS_DARK, False)
    make_nine_slice_panel("portrait_frame.png", 80, 80, WOOD_DEEP, INK, WOOD_MID, BRASS_MID, BRASS_HI, BRASS_DARK, False)

    make_button("btn_wood_normal.png", 64, 48, WOOD_HI, WOOD_MID, WOOD_DARK, BRASS_MID, BRASS_HI, BRASS_DARK, False)
    make_button("btn_wood_pressed.png", 64, 48, WOOD_MID, WOOD_DARK, WOOD_DEEP, BRASS_DARK, BRASS_MID, BRASS_SHADOW, True)
    make_button("btn_brass_normal.png", 64, 48, BRASS_HI, BRASS_MID, BRASS_DARK, BRASS_HI, CREAM, BRASS_SHADOW, False)
    make_button("btn_brass_pressed.png", 64, 48, BRASS_MID, BRASS_DARK, BRASS_SHADOW, BRASS_MID, BRASS_HI, INK, True)
    make_button("btn_teal_normal.png", 64, 48, TEAL_HI, TEAL_MID, TEAL_DARK, BRASS_MID, BRASS_HI, BRASS_DARK, False)
    make_button("btn_teal_pressed.png", 64, 48, TEAL_MID, TEAL_DARK, (18, 56, 66, 255), BRASS_DARK, BRASS_MID, BRASS_SHADOW, True)
    make_button("btn_danger_normal.png", 64, 48, DANGER_HI, DANGER_MID, DANGER_DARK, BRASS_MID, BRASS_HI, BRASS_DARK, False)
    make_button("btn_danger_pressed.png", 64, 48, DANGER_MID, DANGER_DARK, (76, 18, 14, 255), BRASS_DARK, BRASS_MID, BRASS_SHADOW, True)

    make_bar_frame()
    make_bar_fill("bar_fill_hp.png", (245, 118, 102, 255), (196, 52, 42, 255), (126, 26, 22, 255))
    make_bar_fill("bar_fill_stamina.png", (252, 232, 134, 255), (218, 166, 46, 255), (146, 102, 22, 255))
    make_bar_fill("bar_fill_hunger.png", (242, 174, 92, 255), (196, 114, 44, 255), (128, 66, 24, 255))
    make_bar_fill("bar_fill_thirst.png", (142, 224, 245, 255), (56, 158, 192, 255), (26, 98, 132, 255))
    make_bar_fill("bar_fill_cold.png", (196, 236, 255, 255), (102, 176, 228, 255), (52, 102, 162, 255))

    for kind in ["hp", "stamina", "hunger", "thirst", "cold", "moli"]:
        make_icon_20(f"icon_{kind}.png", kind)

    make_touch_medallion("touch_analog_base.png", 128, BRASS_MID, (66, 38, 22, 180), (96, 58, 34, 190), (42, 24, 14, 190), "analog_base")
    make_touch_medallion("touch_analog_knob.png", 64, BRASS_HI, LEATHER_MID, LEATHER_HI, LEATHER_DARK, "analog_knob")
    make_touch_medallion("touch_sword.png", 80, BRASS_HI, (132, 46, 34, 235), (178, 72, 50, 235), (84, 26, 18, 235), "sword")
    make_touch_medallion("touch_parry.png", 76, BRASS_MID, TEAL_DARK, TEAL_MID, (16, 54, 64, 235), "parry")
    make_touch_medallion("touch_gun.png", 72, BRASS_MID, LEATHER_MID, LEATHER_HI, LEATHER_DARK, "gun")
    make_touch_medallion("touch_dodge.png", 72, BRASS_MID, (92, 62, 28, 235), (132, 92, 42, 235), (58, 38, 16, 235), "dodge")
    make_touch_medallion("touch_interact.png", 76, BRASS_HI, (124, 86, 28, 235), (176, 126, 44, 235), (76, 50, 14, 235), "interact")
    make_touch_medallion("touch_skill_slot.png", 64, BRASS_MID, (44, 28, 42, 225), (72, 46, 68, 225), (26, 16, 26, 225), "skill")

    make_slot_frame("slot_frame_empty.png", BRASS_DARK, None, (194, 162, 114, 220))
    make_slot_frame("slot_frame_selected.png", BRASS_HI, (255, 224, 108), (222, 192, 138, 235))
    make_slot_frame("slot_frame_combo.png", (76, 212, 224, 255), (76, 222, 236), (198, 188, 148, 235))
    make_slot_frame("slot_frame_hot.png", (245, 168, 52, 255), (255, 142, 42), (226, 192, 132, 235))

    make_price_tag("tag_price_cheap.png", (78, 168, 92, 255), (132, 224, 142, 255), (42, 108, 54, 255))
    make_price_tag("tag_price_fair.png", BRASS_MID, BRASS_HI, BRASS_DARK)
    make_price_tag("tag_price_high.png", DANGER_MID, DANGER_HI, DANGER_DARK)

    make_shop_table_12slots()
    make_vignette()
    make_vfx()
    print(f"Generated UI/VFX/Prop assets: UI={len(os.listdir(UI_DIR))}, VFX={len(os.listdir(VFX_DIR))}")


if __name__ == "__main__":
    main()
