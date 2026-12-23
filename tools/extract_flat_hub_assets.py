#!/usr/bin/env python3
"""Import & slice all flat 2D orthographic assets from /sdcard/Pictures/ into
res://assets/dark_sheets/ and res://assets/pixel16/hub/.

Strict rules:
- Image.NEAREST everywhere (no bilinear blur / mixels).
- #000000 flood-fill alpha removal from edges + ignore tiny bottom-right watermark.
- Output every PNG as true RGBA.
- Delete stale .import files when overwriting.
"""
from collections import deque
import os
from PIL import Image

PIC_DIR = "/sdcard/Pictures"
DARK_DIR = "/sdcard/dom-godot4/assets/dark_sheets"
HUB_DIR = "/sdcard/dom-godot4/assets/pixel16/hub"

os.makedirs(DARK_DIR, exist_ok=True)
os.makedirs(HUB_DIR, exist_ok=True)

# 13 exact 21:9 flat orthographic backgrounds
BACKGROUNDS = {
    "bg_house_interior_21x9.png": "1797877461326.png",
    "bg_house_interior_day_21x9.png": "1797877590674.png",
    "bg_shop_cellar_21x9.png": "1797877891253.png",
    "bg_village_street_night_21x9.png": "1797877464696.png",
    "bg_village_street_day_21x9.png": "1797877470731.png",
    "bg_blacksmith_corner_21x9.png": "1797878122462.png",
    "bg_herbalist_garden_21x9.png": "1797878212153.png",
    "bg_desert_oasis_21x9.png": "1797877673660.png",
    "bg_oasis_day_21x9.png": "1797877995826.png",
    "bg_wild_forest_hunt_21x9.png": "1797877878766.png",
    "bg_dungeon_approach_21x9.png": "1797877669917.png",
    "bg_ancient_ruin_altar_21x9.png": "1797878218976.png",
    "bg_abandoned_caravan_21x9.png": "1797878265264.png",
}

# 23 exact sprite sheets (dark-cloak canonical Old Man ONLY; skipping old brown-cloak 1797877516611 & 1797877626768)
SHEETS = {
    "anim_oldman_walk_dark_4x2.png": ("1797878123835.png", 672, 378, 26),
    "anim_oldman_idle_interact_dark_4x2.png": ("1797878051579.png", 672, 378, 26),
    "anim_oldman_bed_dark_4f.png": ("1797878048724.png", 672, 378, 26),
    "anim_oldman_carry_lantern_4x2.png": ("1797878248571.png", 672, 378, 26),
    "anim_oldman_fish_hunt_4x2.png": ("1797878062350.png", 672, 378, 26),
    "anim_dog_flat_dark_4x2.png": ("1797877613663.png", 672, 378, 22),
    "props_house_flat_dark.png": ("1797877474901.png", 672, 378, 22),
    "props_house_decor_dark_3x2.png": ("1797877484594.png", 672, 378, 22),
    "props_house_interactive_signs_3x2.png": ("1797877678061.png", 672, 378, 22),
    "anim_house_fx_dark_4x2.png": ("1797877479183.png", 672, 378, 22),
    "anim_lantern_smoke_dark_4x2.png": ("1797877510926.png", 672, 378, 22),
    "sheet_potions_dark_3x2.png": ("1797877488326.png", 672, 378, 22),
    "sheet_npcs_flat_dark_3x1.png": ("1797877617176.png", 672, 378, 22),
    "props_village_street_3x2.png": ("1797877681621.png", 672, 378, 22),
    "anim_village_workers_4x2.png": ("1797878142142.png", 672, 378, 22),
    "sheet_forging_tools_3x2.png": ("1797878132597.png", 672, 378, 22),
    "sheet_fishing_hunting_3x2.png": ("1797877892895.png", 672, 378, 22),
    "sheet_fish_trophies_3x2.png": ("1797878220021.png", 672, 378, 22),
    "anim_wild_boar_4x2.png": ("1797877895577.png", 672, 378, 22),
    "sheet_cooked_food_3x2.png": ("1797877993418.png", 672, 378, 22),
    "props_ruin_arches_3x2.png": ("1797878260887.png", 672, 378, 22),
    "anim_sandstorm_dust_vfx_4x2.png": ("1797878207179.png", 672, 378, 22),
    "ui_minimal_pixel_prompts_4x2.png": ("1797877990059.png", 672, 378, 22),
}


def remove_stale_import(path: str) -> None:
    imp = path + ".import"
    if os.path.exists(imp):
        os.remove(imp)


def save_rgba(img: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im = img.convert("RGBA")
    im.save(path, "PNG")
    remove_stale_import(path)


def remove_bg_watermark(img: Image.Image) -> Image.Image:
    """Seamlessly heal the tiny bottom-right Gemini sparkle watermark in 630x270 BGs."""
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    # Sparkle sits around x in [91%..98%], y in [80%..96%]
    x0, x1 = int(w * 0.90), int(w * 0.985)
    y0, y1 = int(h * 0.78), int(h * 0.96)
    # Sample a clean horizontal strip just left of watermark with similar floor rows
    src_offset = int(w * 0.095)
    # Detect bright sparkle pixels relative to reference strip
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            sx = max(0, x - src_offset)
            sr, sg, sb, sa = px[sx, y]
            lum = r * 0.299 + g * 0.587 + b * 0.114
            slum = sr * 0.299 + sg * 0.587 + sb * 0.114
            if lum - slum > 38:
                px[x, y] = (sr, sg, sb, 255)
    # Also soft-clean exact bright star center inside [0.925..0.975, 0.81..0.935]
    cx0, cx1 = int(w * 0.925), int(w * 0.978)
    cy0, cy1 = int(h * 0.81), int(h * 0.945)
    for y in range(cy0, cy1):
        for x in range(cx0, cx1):
            r, g, b, a = px[x, y]
            sx = max(0, x - src_offset)
            sr, sg, sb, sa = px[sx, y]
            if (r + g + b) - (sr + sg + sb) > 65:
                px[x, y] = (sr, sg, sb, 255)
    return im


def flood_fill_black_alpha(img: Image.Image, thresh: int = 24) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()

    # Clear tiny bottom-right watermark corner (only outside sprite cells)
    wm_x = int(w * 0.915)
    wm_y = int(h * 0.84)
    for y in range(wm_y, h):
        for x in range(wm_x, w):
            px[x, y] = (0, 0, 0, 0)

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        return a == 0 or (r <= thresh and g <= thresh and b <= thresh)

    visited = bytearray(w * h)
    q = deque()
    for x in range(w):
        if is_bg(x, 0):
            q.append((x, 0)); visited[x] = 1
        if is_bg(x, h - 1):
            q.append((x, h - 1)); visited[(h - 1) * w + x] = 1
    for y in range(h):
        if is_bg(0, y):
            q.append((0, y)); visited[y * w] = 1
        if is_bg(w - 1, y):
            q.append((w - 1, y)); visited[y * w + (w - 1)] = 1

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        if x > 0:
            i = y * w + (x - 1)
            if not visited[i] and is_bg(x - 1, y):
                visited[i] = 1; q.append((x - 1, y))
        if x + 1 < w:
            i = y * w + (x + 1)
            if not visited[i] and is_bg(x + 1, y):
                visited[i] = 1; q.append((x + 1, y))
        if y > 0:
            i = (y - 1) * w + x
            if not visited[i] and is_bg(x, y - 1):
                visited[i] = 1; q.append((x, y - 1))
        if y + 1 < h:
            i = (y + 1) * w + x
            if not visited[i] and is_bg(x, y + 1):
                visited[i] = 1; q.append((x, y + 1))

    return im


def remove_tiny_corner_speck(cell: Image.Image) -> Image.Image:
    """Remove any leftover isolated watermark speck in bottom-right of a sliced cell."""
    im = cell.convert("RGBA")
    w, h = im.size
    px = im.load()
    # Find small connected opaque components in bottom-right quadrant only
    visited = bytearray(w * h)
    total_area = w * h
    for sy in range(int(h * 0.72), h):
        for sx in range(int(w * 0.72), w):
            idx = sy * w + sx
            if visited[idx] or px[sx, sy][3] == 0:
                continue
            comp = []
            q = deque([(sx, sy)])
            visited[idx] = 1
            while q:
                x, y = q.popleft()
                comp.append((x, y))
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not visited[ni] and px[nx, ny][3] > 0:
                            visited[ni] = 1
                            q.append((nx, ny))
            # If tiny isolated speck right near bottom-right corner, clear it
            if len(comp) < max(35, int(total_area * 0.018)):
                min_x = min(p[0] for p in comp)
                min_y = min(p[1] for p in comp)
                if min_x > w * 0.72 and min_y > h * 0.72:
                    for x, y in comp:
                        px[x, y] = (0, 0, 0, 0)
    return im


def slice_cells(sheet: Image.Image, cols: int, rows: int, strip_wm: bool = True) -> list:
    w, h = sheet.size
    cw = w // cols
    ch = h // rows
    out = []
    for r in range(rows):
        for c in range(cols):
            cell = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            # Local flood fill ensures borders inside cells are transparent too
            cell = flood_fill_black_alpha_raw(cell, thresh=20)
            if strip_wm and r == rows - 1 and c == cols - 1:
                cell = remove_tiny_corner_speck(cell)
            out.append(cell)
    return out


def flood_fill_black_alpha_raw(img: Image.Image, thresh: int = 20) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        return a == 0 or (r <= thresh and g <= thresh and b <= thresh)

    visited = bytearray(w * h)
    q = deque()
    for x in range(w):
        if is_bg(x, 0):
            q.append((x, 0)); visited[x] = 1
        if is_bg(x, h - 1):
            q.append((x, h - 1)); visited[(h - 1) * w + x] = 1
    for y in range(h):
        if is_bg(0, y):
            q.append((0, y)); visited[y * w] = 1
        if is_bg(w - 1, y):
            q.append((w - 1, y)); visited[y * w + (w - 1)] = 1
    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        if x > 0:
            i = y * w + (x - 1)
            if not visited[i] and is_bg(x - 1, y):
                visited[i] = 1; q.append((x - 1, y))
        if x + 1 < w:
            i = y * w + (x + 1)
            if not visited[i] and is_bg(x + 1, y):
                visited[i] = 1; q.append((x + 1, y))
        if y > 0:
            i = (y - 1) * w + x
            if not visited[i] and is_bg(x, y - 1):
                visited[i] = 1; q.append((x, y - 1))
        if y + 1 < h:
            i = (y + 1) * w + x
            if not visited[i] and is_bg(x, y + 1):
                visited[i] = 1; q.append((x, y + 1))
    return im


def normalize_bottom(cells: list, target_w: int, target_h: int, target_char_h: int = 0) -> list:
    bboxes = [c.getbbox() for c in cells]
    valid = [b for b in bboxes if b is not None]
    if not valid:
        return [Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0)) for _ in cells]
    max_cw = max(b[2] - b[0] for b in valid)
    max_ch = max(b[3] - b[1] for b in valid)
    if target_char_h > 0:
        scale = min(target_char_h / max(1, max_ch), (target_w - 2) / max(1, max_cw))
    else:
        scale = min((target_w - 2) / max(1, max_cw), (target_h - 2) / max(1, max_ch))
    out = []
    for c, bb in zip(cells, bboxes):
        canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
        if bb is not None:
            crop = c.crop(bb)
            nw = max(1, int(round(crop.size[0] * scale)))
            nh = max(1, int(round(crop.size[1] * scale)))
            resized = crop.resize((nw, nh), Image.NEAREST)
            ox = (target_w - nw) // 2
            oy = target_h - nh
            canvas.paste(resized, (ox, oy), resized)
        out.append(canvas)
    return out


def trim_fit(cell: Image.Image, target_w: int, target_h: int, align: str = "bottom") -> Image.Image:
    bb = cell.getbbox()
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    if bb is None:
        return canvas
    crop = cell.crop(bb)
    cw, ch = crop.size
    scale = min(target_w / max(1, cw), target_h / max(1, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.NEAREST)
    ox = (target_w - nw) // 2
    oy = (target_h - nh) if align == "bottom" else (target_h - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def main() -> None:
    # 1. Import & watermark-clean all 13 flat 21:9 backgrounds (630x270 RGBA)
    print("=== BACKGROUNDS (630x270 RGBA) ===")
    for dst_name, src_name in BACKGROUNDS.items():
        src_p = os.path.join(PIC_DIR, src_name)
        im = Image.open(src_p).convert("RGBA")
        # Resize with NEAREST straight to 630x270 canonical horizontal strip
        im = im.resize((630, 270), Image.NEAREST)
        im = remove_bg_watermark(im)
        dst_p = os.path.join(DARK_DIR, dst_name)
        save_rgba(im, dst_p)
        print(f"  OK {dst_name} ({im.size}, {im.mode})")

    # 2. Import & flood-fill clean all 23 sprite sheets into dark_sheets/
    print("=== SPRITE SHEETS (RGBA, flood-fill #000000) ===")
    cleaned = {}
    for dst_name, (src_name, tw, th, thresh) in SHEETS.items():
        src_p = os.path.join(PIC_DIR, src_name)
        im = Image.open(src_p).convert("RGBA")
        im = im.resize((tw, th), Image.NEAREST)
        im = flood_fill_black_alpha(im, thresh=thresh)
        # Note: clear tiny remaining bottom-right corner speck for non-grid edges
        cleaned[dst_name] = im
        dst_p = os.path.join(DARK_DIR, dst_name)
        save_rgba(im, dst_p)
        print(f"  OK {dst_name} ({im.size}, {im.mode})")

    # 3. Slice canonical dark-cloak Old Man (~32px tall on 480x270 canvas!)
    print("=== SLICING HUB FRAMES -> assets/pixel16/hub/ ===")
    om_walk = slice_cells(cleaned["anim_oldman_walk_dark_4x2.png"], 4, 2)
    om_walk_n = normalize_bottom(om_walk, 40, 38, target_char_h=32)
    for i, name in enumerate(["walk_0", "walk_1", "walk_2", "walk_3", "look_back", "crouch", "wipe_sweat", "nod"]):
        save_rgba(om_walk_n[i], os.path.join(HUB_DIR, "oldman", f"{name}.png"))

    om_idle = slice_cells(cleaned["anim_oldman_idle_interact_dark_4x2.png"], 4, 2)
    om_idle_n = normalize_bottom(om_idle, 40, 38, target_char_h=32)
    for i, name in enumerate(["idle_0", "idle_1", "idle_2", "idle_3", "reach", "hold_vial", "stir", "offer"]):
        save_rgba(om_idle_n[i], os.path.join(HUB_DIR, "oldman", f"{name}.png"))

    om_carry = slice_cells(cleaned["anim_oldman_carry_lantern_4x2.png"], 4, 2)
    om_carry_n = normalize_bottom(om_carry, 46, 38, target_char_h=32)
    for i in range(4):
        save_rgba(om_carry_n[i], os.path.join(HUB_DIR, "oldman", f"carry_{i}.png"))
        save_rgba(om_carry_n[i + 4], os.path.join(HUB_DIR, "oldman", f"lantern_{i}.png"))

    om_fh = slice_cells(cleaned["anim_oldman_fish_hunt_4x2.png"], 4, 2)
    # Slightly wider frame for fishing rod / bow / spear extending right
    om_fish_n = normalize_bottom(om_fh[:4], 64, 40, target_char_h=32)
    om_hunt_n = normalize_bottom(om_fh[4:], 54, 40, target_char_h=32)
    for i in range(4):
        save_rgba(om_fish_n[i], os.path.join(HUB_DIR, "oldman", f"fish_{i}.png"))
    for i, name in enumerate(["bow_0", "bow_1", "bow_2", "spear_0"]):
        save_rgba(om_hunt_n[i], os.path.join(HUB_DIR, "oldman", f"{name}.png"))

    om_bed = slice_cells(cleaned["anim_oldman_bed_dark_4f.png"], 4, 1)
    # Use a slightly larger proportional canvas so bed matches shop bed (~60px wide, oldman ~32px sitting)
    om_bed_n = normalize_bottom(om_bed, 64, 44, target_char_h=34)
    for i, name in enumerate(["bed_sit", "bed_sleep", "bed_rub", "bed_stand"]):
        save_rgba(om_bed_n[i], os.path.join(HUB_DIR, "oldman", f"{name}.png"))

    # Dog companion (flat dark)
    dog = slice_cells(cleaned["anim_dog_flat_dark_4x2.png"], 4, 2)
    dog_sleep = normalize_bottom(dog[:4], 32, 22, target_char_h=14)
    dog_sit = normalize_bottom(dog[4:], 32, 24, target_char_h=20)
    for i in range(4):
        save_rgba(dog_sleep[i], os.path.join(HUB_DIR, "dog", f"sleep_{i}.png"))
        save_rgba(dog_sit[i], os.path.join(HUB_DIR, "dog", f"sit_{i}.png"))

    # House flat furniture (3x1: cabinet, dresser/sales table, bed)
    hf = slice_cells(cleaned["props_house_flat_dark.png"], 3, 1)
    save_rgba(trim_fit(hf[0], 54, 72, "bottom"), os.path.join(HUB_DIR, "house", "cabinet.png"))
    save_rgba(trim_fit(hf[1], 68, 36, "bottom"), os.path.join(HUB_DIR, "house", "sales_table.png"))
    save_rgba(trim_fit(hf[2], 62, 36, "bottom"), os.path.join(HUB_DIR, "house", "bed.png"))

    # House decor (3x2)
    hd = slice_cells(cleaned["props_house_decor_dark_3x2.png"], 3, 2)
    for i, (name, tw, th, al) in enumerate([
        ("shelf", 64, 30, "center"),
        ("herbs", 26, 40, "center"),
        ("stool", 22, 22, "bottom"),
        ("rug", 78, 12, "bottom"),
        ("scale_mortar", 42, 30, "bottom"),
        ("crate_sack", 44, 34, "bottom"),
    ]):
        save_rgba(trim_fit(hd[i], tw, th, al), os.path.join(HUB_DIR, "house", f"{name}.png"))

    # House interactive signs (3x2)
    hs = slice_cells(cleaned["props_house_interactive_signs_3x2.png"], 3, 2)
    for i, (name, tw, th, al) in enumerate([
        ("lectern", 28, 38, "bottom"),
        ("keys_rack", 40, 24, "center"),
        ("barrel", 26, 32, "bottom"),
        ("bone_charm", 28, 30, "center"),
        ("ancient_stone", 34, 46, "bottom"),
        ("brazier", 28, 42, "bottom"),
    ]):
        save_rgba(trim_fit(hs[i], tw, th, al), os.path.join(HUB_DIR, "house", f"{name}.png"))

    # House FX (4x2: door 0..3, fireplace fire 0..3)
    hfx = slice_cells(cleaned["anim_house_fx_dark_4x2.png"], 4, 2)
    door_n = normalize_bottom(hfx[:4], 42, 66)
    fire_n = normalize_bottom(hfx[4:], 34, 28)
    for i in range(4):
        save_rgba(door_n[i], os.path.join(HUB_DIR, "house", f"door_{i}.png"))
        save_rgba(fire_n[i], os.path.join(HUB_DIR, "house", f"fire_{i}.png"))

    # Lantern & kettle smoke (4x2)
    ls = slice_cells(cleaned["anim_lantern_smoke_dark_4x2.png"], 4, 2)
    lan_n = normalize_bottom(ls[:4], 24, 36)
    ket_n = normalize_bottom(ls[4:], 28, 34)
    for i in range(4):
        save_rgba(lan_n[i], os.path.join(HUB_DIR, "house", f"lantern_{i}.png"))
        save_rgba(ket_n[i], os.path.join(HUB_DIR, "house", f"kettle_{i}.png"))

    # Dark potions (3x2)
    pots = slice_cells(cleaned["sheet_potions_dark_3x2.png"], 3, 2)
    for i, pid in enumerate(["small_hp_potion", "large_hp_potion", "energy_potion", "atk_potion", "antidote_potion", "void_resist_potion"]):
        save_rgba(trim_fit(pots[i], 18, 18, "center"), os.path.join(HUB_DIR, "potions", f"{pid}.png"))

    # NPCs flat dark (3x1: beggar, merchant, guard)
    npcs = slice_cells(cleaned["sheet_npcs_flat_dark_3x1.png"], 3, 1)
    npcs_n = normalize_bottom(npcs, 36, 40, target_char_h=34)
    for i, name in enumerate(["beggar", "merchant", "guard"]):
        save_rgba(npcs_n[i], os.path.join(HUB_DIR, "npcs", f"{name}.png"))

    # Village street props (3x2)
    vp = slice_cells(cleaned["props_village_street_3x2.png"], 3, 2)
    for i, (name, tw, th) in enumerate([
        ("signpost", 32, 46),
        ("stall", 74, 58),
        ("trough", 50, 26),
        ("lamp", 24, 62),
        ("well", 48, 52),
        ("banner", 28, 58),
    ]):
        save_rgba(trim_fit(vp[i], tw, th, "bottom"), os.path.join(HUB_DIR, "village", f"{name}.png"))

    # Village workers (4x2: blacksmith hammering, apprentice sweeping)
    vw = slice_cells(cleaned["anim_village_workers_4x2.png"], 4, 2)
    smith_n = normalize_bottom(vw[:4], 44, 42, target_char_h=36)
    sweep_n = normalize_bottom(vw[4:], 40, 38, target_char_h=32)
    for i in range(4):
        save_rgba(smith_n[i], os.path.join(HUB_DIR, "workers", f"smith_{i}.png"))
        save_rgba(sweep_n[i], os.path.join(HUB_DIR, "workers", f"sweep_{i}.png"))

    # Forging tools (3x2)
    ft = slice_cells(cleaned["sheet_forging_tools_3x2.png"], 3, 2)
    for i, name in enumerate(["hammer", "tongs", "bellows", "blade", "ingot", "whetstone"]):
        save_rgba(trim_fit(ft[i], 22, 22, "center"), os.path.join(HUB_DIR, "items", f"forge_{name}.png"))

    # Fishing & hunting (3x2)
    fh = slice_cells(cleaned["sheet_fishing_hunting_3x2.png"], 3, 2)
    for i, name in enumerate(["rod", "basket", "fish_silver", "trap", "knife", "raw_meat"]):
        save_rgba(trim_fit(fh[i], 22, 22, "center"), os.path.join(HUB_DIR, "items", f"{name}.png"))

    # Fish & trophies (3x2)
    tr = slice_cells(cleaned["sheet_fish_trophies_3x2.png"], 3, 2)
    for i, name in enumerate(["fish_blue", "fish_gold", "boar_horn", "amber_tail", "herb_bundle", "fossil_jaw"]):
        save_rgba(trim_fit(tr[i], 22, 22, "center"), os.path.join(HUB_DIR, "items", f"{name}.png"))

    # Wild boar (4x2: walk, charge)
    boar = slice_cells(cleaned["anim_wild_boar_4x2.png"], 4, 2)
    boar_n = normalize_bottom(boar, 44, 30, target_char_h=24)
    for i in range(4):
        save_rgba(boar_n[i], os.path.join(HUB_DIR, "boar", f"walk_{i}.png"))
        save_rgba(boar_n[i + 4], os.path.join(HUB_DIR, "boar", f"charge_{i}.png"))

    # Cooked food (3x2)
    cf = slice_cells(cleaned["sheet_cooked_food_3x2.png"], 3, 2)
    for i, name in enumerate(["grilled_fish", "roast_meat", "water_jug", "flatbread", "stew_bowl", "garlic"]):
        save_rgba(trim_fit(cf[i], 22, 22, "center"), os.path.join(HUB_DIR, "items", f"{name}.png"))

    # Ruin arches (3x2)
    ra = slice_cells(cleaned["props_ruin_arches_3x2.png"], 3, 2)
    for i, (name, tw, th, al) in enumerate([
        ("arch", 42, 68, "bottom"),
        ("rune_wall", 60, 56, "bottom"),
        ("banner", 28, 48, "center"),
        ("chain", 18, 52, "center"),
        ("spike_wall", 62, 34, "bottom"),
        ("crate_rope", 38, 30, "bottom"),
    ]):
        save_rgba(trim_fit(ra[i], tw, th, al), os.path.join(HUB_DIR, "ruins", f"{name}.png"))

    # Sandstorm & dust VFX (4x2: wind streaks, dust puffs)
    sv = slice_cells(cleaned["anim_sandstorm_dust_vfx_4x2.png"], 4, 2)
    wind_n = normalize_bottom(sv[:4], 68, 26)
    dust_n = normalize_bottom(sv[4:], 34, 24)
    for i in range(4):
        save_rgba(wind_n[i], os.path.join(HUB_DIR, "vfx", f"wind_{i}.png"))
        save_rgba(dust_n[i], os.path.join(HUB_DIR, "vfx", f"dust_{i}.png"))

    # Minimal pixel prompts (4x2)
    pr = slice_cells(cleaned["ui_minimal_pixel_prompts_4x2.png"], 4, 2)
    for i, name in enumerate(["e_key", "hand", "heart", "drop", "coin", "exclaim", "question", "swords"]):
        save_rgba(trim_fit(pr[i], 18, 18, "center"), os.path.join(HUB_DIR, "prompts", f"{name}.png"))

    # Verify all outputs are true RGBA
    bad = 0
    total = 0
    for root in (DARK_DIR, HUB_DIR):
        for dp, _dn, fns in os.walk(root):
            for fn in fns:
                if fn.endswith(".png"):
                    p = os.path.join(dp, fn)
                    im = Image.open(p)
                    total += 1
                    if im.mode != "RGBA":
                        print("NON-RGBA:", p, im.mode)
                        bad += 1
    print(f"DONE! Verified {total} PNGs, non-RGBA={bad}")


if __name__ == "__main__":
    main()
