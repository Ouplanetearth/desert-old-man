#!/usr/bin/env python3
"""Cắt sạch toàn bộ sprite/frame cho Quán Thuốc (Đợt 2) từ assets/dark_sheets/
ra assets/pixel16/shop/.
Quy tắc bắt buộc:
- Flood-fill alpha xóa nền #000000 từ viền ảnh
- Bỏ qua watermark nhỏ góc dưới-phải (x > 88% width và y > 82% height)
- Downscale / crop dùng Image.NEAREST (không mixels)
"""
from collections import deque
import os
from PIL import Image

DARK_DIR = "/sdcard/dom-godot4/assets/dark_sheets"
OUT_DIR = "/sdcard/dom-godot4/assets/pixel16/shop"


def ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def flood_fill_black_alpha(img: Image.Image, thresh: int = 22) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()

    # Bỏ qua / xóa watermark nhỏ góc dưới-phải (x > 88% w và y > 82% h)
    wm_x = int(w * 0.88)
    wm_y = int(h * 0.82)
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
            q.append((x, 0))
            visited[x] = 1
        if is_bg(x, h - 1):
            q.append((x, h - 1))
            visited[(h - 1) * w + x] = 1
    for y in range(h):
        if is_bg(0, y):
            q.append((0, y))
            visited[y * w] = 1
        if is_bg(w - 1, y):
            q.append((w - 1, y))
            visited[y * w + (w - 1)] = 1

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        if x > 0:
            i = y * w + (x - 1)
            if not visited[i] and is_bg(x - 1, y):
                visited[i] = 1
                q.append((x - 1, y))
        if x + 1 < w:
            i = y * w + (x + 1)
            if not visited[i] and is_bg(x + 1, y):
                visited[i] = 1
                q.append((x + 1, y))
        if y > 0:
            i = (y - 1) * w + x
            if not visited[i] and is_bg(x, y - 1):
                visited[i] = 1
                q.append((x, y - 1))
        if y + 1 < h:
            i = (y + 1) * w + x
            if not visited[i] and is_bg(x, y + 1):
                visited[i] = 1
                q.append((x, y + 1))

    return im


def clear_watermark_corner(img: Image.Image) -> Image.Image:
    """Chỉ xóa đốm watermark tách rời nhỏ ở góc dưới-phải mà không xóa nội dung chính."""
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    wm_x = int(w * 0.88)
    wm_y = int(h * 0.82)
    pts = []
    for y in range(wm_y, h):
        for x in range(wm_x, w):
            if px[x, y][3] > 20:
                pts.append((x, y))
    # Xóa nếu chỉ là watermark nhỏ (< 3% diện tích ảnh)
    if 0 < len(pts) < int(w * h * 0.03):
        for x, y in pts:
            px[x, y] = (0, 0, 0, 0)
    return im


def load_clean_sheet(filename: str, work_w: int = 672, work_h: int = 378, do_flood: bool = True, thresh: int = 22) -> Image.Image:
    path = os.path.join(DARK_DIR, filename)
    im = Image.open(path).convert("RGBA")
    if do_flood:
        # Xóa watermark góc dưới-phải trước khi flood fill & resize
        w, h = im.size
        px = im.load()
        wm_x = int(w * 0.88)
        wm_y = int(h * 0.82)
        for y in range(wm_y, h):
            for x in range(wm_x, w):
                px[x, y] = (0, 0, 0, 0)
        if im.size != (work_w, work_h):
            im = im.resize((work_w, work_h), Image.NEAREST)
        im = flood_fill_black_alpha(im, thresh=thresh)
    else:
        if im.size != (work_w, work_h):
            im = im.resize((work_w, work_h), Image.NEAREST)
    return im


def get_bbox(im: Image.Image):
    return im.getbbox()


def fit_canvas(im: Image.Image, target_w: int, target_h: int, align: str = "center") -> Image.Image:
    bb = get_bbox(im)
    if bb is None:
        return Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    crop = im.crop(bb)
    cw, ch = crop.size
    scale = min(target_w / max(1, cw), target_h / max(1, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.NEAREST)
    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    ox = (target_w - nw) // 2
    if align == "bottom":
        oy = target_h - nh
    else:
        oy = (target_h - nh) // 2
    out.paste(resized, (ox, oy), resized)
    return out


def slice_grid_cells(sheet: Image.Image, cols: int, rows: int) -> list:
    w, h = sheet.size
    cw = w // cols
    ch = h // rows
    cells = []
    for r in range(rows):
        for c in range(cols):
            cell = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            # Cắt lại flood-fill cục bộ cho các viền cell
            cells.append(cell)
    return cells


def normalize_frames_bottom(cells: list, target_w: int, target_h: int) -> list:
    """Căn chuẩn cùng một scale và đáy chung để nhân vật không giật giữa các frame."""
    bboxes = [c.getbbox() for c in cells]
    valid = [b for b in bboxes if b is not None]
    if not valid:
        return [Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0)) for _ in cells]
    max_cw = max(b[2] - b[0] for b in valid)
    max_ch = max(b[3] - b[1] for b in valid)
    scale = min((target_w - 2) / max(1, max_cw), (target_h - 2) / max(1, max_ch))
    out_frames = []
    for c, bb in zip(cells, bboxes):
        out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
        if bb is not None:
            crop = c.crop(bb)
            nw = max(1, int(round(crop.size[0] * scale)))
            nh = max(1, int(round(crop.size[1] * scale)))
            resized = crop.resize((nw, nh), Image.NEAREST)
            ox = (target_w - nw) // 2
            oy = target_h - nh
            out.paste(resized, (ox, oy), resized)
        out_frames.append(out)
    return out_frames


def normalize_frames_center(cells: list, target_w: int, target_h: int) -> list:
    bboxes = [c.getbbox() for c in cells]
    valid = [b for b in bboxes if b is not None]
    if not valid:
        return [Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0)) for _ in cells]
    max_cw = max(b[2] - b[0] for b in valid)
    max_ch = max(b[3] - b[1] for b in valid)
    scale = min((target_w - 2) / max(1, max_cw), (target_h - 2) / max(1, max_ch))
    out_frames = []
    for c, bb in zip(cells, bboxes):
        out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
        if bb is not None:
            crop = c.crop(bb)
            nw = max(1, int(round(crop.size[0] * scale)))
            nh = max(1, int(round(crop.size[1] * scale)))
            resized = crop.resize((nw, nh), Image.NEAREST)
            ox = (target_w - nw) // 2
            oy = (target_h - nh) // 2
            out.paste(resized, (ox, oy), resized)
        out_frames.append(out)
    return out_frames


def save(im: Image.Image, *parts: str) -> None:
    p = os.path.join(OUT_DIR, *parts)
    ensure_dir(os.path.dirname(p))
    im.save(p)


def main() -> None:
    ensure_dir(OUT_DIR)
    print("Đang cắt sprite Quán Thuốc (Đợt 2)...")

    # 1. Nền Quán Thuốc ấm cúng 480x270 (nội dung thực tế nằm ở prop_ancient_stone_4f.png)
    bg = Image.open(os.path.join(DARK_DIR, "prop_ancient_stone_4f.png")).convert("RGBA")
    bg = bg.resize((480, 270), Image.NEAREST)
    save(bg, "bg_shop_interior.png")

    # 2. Khung giao dịch (ui_shop_trade_panel.png) & khung thoại (ui_dialogue_box.png)
    panel = load_clean_sheet("ui_shop_trade_panel.png", 480, 270, do_flood=True, thresh=20)
    bb = panel.getbbox()
    if bb:
        panel = panel.crop(bb)
    save(panel.resize((416, 224), Image.NEAREST), "ui_shop_trade_panel.png")

    dlg = load_clean_sheet("ui_dialogue_box.png", 480, 270, do_flood=True, thresh=20)
    dbb = dlg.getbbox()
    if dbb:
        dlg = dlg.crop(dbb)
    save(dlg.resize((420, 74), Image.NEAREST), "ui_dialogue_box.png")

    # 3. 6 Bình Thuốc (3x2) — nội dung thực tế nằm ở sheet_shop_npcs.png
    pot_sheet = load_clean_sheet("sheet_shop_npcs.png", 672, 378, do_flood=True, thresh=22)
    pot_cells = slice_grid_cells(pot_sheet, 3, 2)
    pot_names = [
        "small_hp_potion",
        "large_hp_potion",
        "energy_potion",
        "atk_potion",
        "antidote_potion",
        "void_resist_potion",
    ]
    for idx, name in enumerate(pot_names):
        save(fit_canvas(pot_cells[idx], 28, 28, "center"), "potions", f"{name}.png")

    # 4. 6 Thảo dược & Quặng (sheet_herbs_ore_3x2.png) & 6 Cổ vật hiếm (sheet_rare_relics_3x2.png)
    herb_sheet = load_clean_sheet("sheet_herbs_ore_3x2.png", 672, 378, do_flood=True, thresh=22)
    herb_cells = slice_grid_cells(herb_sheet, 3, 2)
    herb_names = ["sun_flower", "frost_herb", "scorpion_tail", "amber_ore", "void_cluster", "desert_root"]
    for idx, name in enumerate(herb_names):
        save(fit_canvas(herb_cells[idx], 28, 28, "center"), "items", f"{name}.png")

    relic_sheet = load_clean_sheet("sheet_rare_relics_3x2.png", 672, 378, do_flood=True, thresh=22)
    relic_cells = slice_grid_cells(relic_sheet, 3, 2)
    relic_names = ["crimson_gem", "royal_ring", "void_horn", "phoenix_feather", "moon_shard", "ancient_seal"]
    for idx, name in enumerate(relic_names):
        save(fit_canvas(relic_cells[idx], 28, 28, "center"), "items", f"{name}.png")

    # 5. Nội thất (props_shop_furniture.png: 0=Tủ trưng bày kính nhung đỏ, 1=Giường, 2=Bàn bán thuốc)
    furn_sheet = load_clean_sheet("props_shop_furniture.png", 672, 378, do_flood=True, thresh=22)
    furn_cells = slice_grid_cells(furn_sheet, 3, 1)
    save(fit_canvas(furn_cells[0], 112, 56, "bottom"), "furniture", "showcase.png")
    save(fit_canvas(furn_cells[1], 92, 56, "bottom"), "furniture", "bed.png")
    save(fit_canvas(furn_cells[2], 112, 52, "bottom"), "furniture", "counter.png")

    # 6. Cửa gỗ 4 frame (anim_shop_door_4f.png)
    door_sheet = load_clean_sheet("anim_shop_door_4f.png", 672, 378, do_flood=True, thresh=20)
    door_frames = normalize_frames_bottom(slice_grid_cells(door_sheet, 4, 1), 62, 86)
    for i, f in enumerate(door_frames):
        save(f, "door", f"door_{i}.png")

    # 7. Ông lão pha chế 4 frame (anim_oldman_brew_4f.png)
    brew_sheet = load_clean_sheet("anim_oldman_brew_4f.png", 672, 378, do_flood=True, thresh=22)
    brew_frames = normalize_frames_bottom(slice_grid_cells(brew_sheet, 4, 1), 54, 62)
    for i, f in enumerate(brew_frames):
        save(f, "oldman_brew", f"brew_{i}.png")

    # 8. Ông lão ngủ 4 frame (anim_oldman_sleep_4f.png)
    sleep_sheet = load_clean_sheet("anim_oldman_sleep_4f.png", 672, 378, do_flood=True, thresh=22)
    sleep_frames = normalize_frames_bottom(slice_grid_cells(sleep_sheet, 4, 1), 92, 58)
    for i, f in enumerate(sleep_frames):
        save(f, "oldman_sleep", f"sleep_{i}.png")

    # 9. VFX tiền vàng tung 4 frame (vfx_gold_coins_4f.png)
    coin_sheet = load_clean_sheet("vfx_gold_coins_4f.png", 672, 378, do_flood=True, thresh=20)
    coin_frames = normalize_frames_center(slice_grid_cells(coin_sheet, 4, 1), 64, 52)
    for i, f in enumerate(coin_frames):
        save(f, "vfx_gold_coins", f"coin_{i}.png")

    # 10. 6 Bong bóng cảm xúc (ui_shop_emotions_icons.png: 3x2)
    emo_sheet = load_clean_sheet("ui_shop_emotions_icons.png", 672, 378, do_flood=True, thresh=22)
    emo_cells = slice_grid_cells(emo_sheet, 3, 2)
    emo_names = ["gold", "question", "heart", "angry", "trade", "special"]
    for idx, name in enumerate(emo_names):
        save(fit_canvas(emo_cells[idx], 24, 24, "center"), "emotions", f"{name}.png")

    # 11. 6 Món nâng cấp Quán Thuốc (3x2) — nội dung thực tế nằm ở vfx_day_night_cycle_4f.png
    upg_sheet = load_clean_sheet("vfx_day_night_cycle_4f.png", 672, 378, do_flood=True, thresh=22)
    upg_cells = slice_grid_cells(upg_sheet, 3, 2)
    upg_specs = [
        ("chandelier", 58, 52),
        ("herb_cabinet", 64, 62),
        ("royal_rug", 92, 32),
        ("alchemy_set", 48, 48),
        ("luxury_bed", 92, 58),
        ("golden_sign", 48, 46),
    ]
    for idx, (name, tw, th) in enumerate(upg_specs):
        save(fit_canvas(upg_cells[idx], tw, th, "bottom"), "upgrades", f"{name}.png")
        save(fit_canvas(upg_cells[idx], 32, 32, "center"), "upgrades", f"{name}_icon.png")

    # 12. 5 Khách hàng & Thương lái (sprite đứng)
    # sheet_shop_potions.png (thực tế: 0=villager, 1=merchant, 2=dream_boy)
    npc1_sheet = load_clean_sheet("sheet_shop_potions.png", 672, 378, do_flood=True, thresh=22)
    npc1_cells = slice_grid_cells(npc1_sheet, 3, 1)
    save(fit_canvas(npc1_cells[0], 46, 62, "bottom"), "npcs", "villager_idle.png")
    save(fit_canvas(npc1_cells[1], 52, 66, "bottom"), "npcs", "merchant_idle.png")

    # sheet_shop_npcs_extra.png (0=woman, 1=guard, 2=noble)
    npc2_sheet = load_clean_sheet("sheet_shop_npcs_extra.png", 672, 378, do_flood=True, thresh=22)
    npc2_cells = slice_grid_cells(npc2_sheet, 3, 1)
    save(fit_canvas(npc2_cells[0], 44, 60, "bottom"), "npcs", "woman_idle.png")
    save(fit_canvas(npc2_cells[1], 52, 66, "bottom"), "npcs", "guard_idle.png")
    save(fit_canvas(npc2_cells[2], 48, 62, "bottom"), "npcs", "noble_idle.png")

    # 13. Walk cycle 4 frame cho 5 NPC
    walk_map = [
        ("villager", "anim_npc_villager_walk_4f.png", 48, 62),
        # Thương lái walk 4f thực tế nằm ở anim_shop_cauldron_lantern_4x2.png
        ("merchant", "anim_shop_cauldron_lantern_4x2.png", 54, 66),
        ("woman", "anim_npc_woman_walk_4f.png", 46, 60),
        ("guard", "anim_npc_guard_walk_4f.png", 54, 66),
        ("noble", "anim_npc_noble_walk_4f.png", 50, 62),
    ]
    for npc_id, fname, tw, th in walk_map:
        ws = load_clean_sheet(fname, 672, 378, do_flood=True, thresh=22)
        wf = normalize_frames_bottom(slice_grid_cells(ws, 4, 1), tw, th)
        for i, f in enumerate(wf):
            save(f, "npcs", f"{npc_id}_walk_{i}.png")

    # 14. Thương lái giao dịch / giơ túi vàng 4 frame (anim_merchant_trade_4f.png)
    mt_sheet = load_clean_sheet("anim_merchant_trade_4f.png", 672, 378, do_flood=True, thresh=22)
    mt_frames = normalize_frames_bottom(slice_grid_cells(mt_sheet, 4, 1), 58, 66)
    for i, f in enumerate(mt_frames):
        save(f, "npcs", f"merchant_trade_{i}.png")

    # 15. Chân dung NPC (sheet_portraits_3x2.png: 0=oldman, 1=dog, 2=villager, 3=merchant, 4=noble, 5=dream_boy)
    port_sheet = load_clean_sheet("sheet_portraits_3x2.png", 672, 378, do_flood=True, thresh=20)
    port_cells = slice_grid_cells(port_sheet, 3, 2)
    port_names = ["oldman", "dog", "villager", "merchant", "noble", "dream_boy"]
    for idx, name in enumerate(port_names):
        save(fit_canvas(port_cells[idx], 40, 40, "center"), "portraits", f"{name}.png")

    # 16. Chú chó trong quán (anim_dog_shop_4x2.png + anim_dog_shop_actions_4x2.png)
    dog1 = load_clean_sheet("anim_dog_shop_4x2.png", 672, 378, do_flood=True, thresh=22)
    d1_cells = slice_grid_cells(dog1, 4, 2)
    for i, f in enumerate(normalize_frames_bottom(d1_cells[0:4], 42, 34)):
        save(f, "dog", f"sleep_{i}.png")
    for i, f in enumerate(normalize_frames_bottom(d1_cells[4:8], 42, 34)):
        save(f, "dog", f"sit_{i}.png")

    dog2 = load_clean_sheet("anim_dog_shop_actions_4x2.png", 672, 378, do_flood=True, thresh=22)
    d2_cells = slice_grid_cells(dog2, 4, 2)
    for i, f in enumerate(normalize_frames_bottom(d2_cells[0:4], 46, 36)):
        save(f, "dog", f"bark_{i}.png")
    for i, f in enumerate(normalize_frames_bottom(d2_cells[4:8], 46, 36)):
        save(f, "dog", f"chew_{i}.png")

    # 17. Vạc thuốc 4f & Đèn lồng 4f (thực tế nằm ở anim_npc_merchant_walk_4f.png)
    cl_sheet = load_clean_sheet("anim_npc_merchant_walk_4f.png", 672, 378, do_flood=True, thresh=20)
    cl_cells = slice_grid_cells(cl_sheet, 4, 2)
    for i, f in enumerate(normalize_frames_bottom(cl_cells[0:4], 44, 42)):
        save(f, "cauldron", f"cauldron_{i}.png")
    for i, f in enumerate(normalize_frames_center(cl_cells[4:8], 22, 34)):
        save(f, "lantern", f"lantern_{i}.png")

    # 18. Đồ trang trí quán (props_shop_cozy_decor.png: 3x2)
    dec_sheet = load_clean_sheet("props_shop_cozy_decor.png", 672, 378, do_flood=True, thresh=22)
    dec_cells = slice_grid_cells(dec_sheet, 3, 2)
    dec_names = ["small_rug", "stool_books", "glow_plant", "scale_mortar", "small_sign", "crate_sack"]
    for idx, name in enumerate(dec_names):
        save(fit_canvas(dec_cells[idx], 48, 38, "bottom"), "decor", f"{name}.png")

    # 19. Cửa sổ 3 thời điểm (prop_shop_window_3states.png)
    win_sheet = load_clean_sheet("prop_shop_window_3states.png", 672, 378, do_flood=True, thresh=20)
    win_cells = slice_grid_cells(win_sheet, 3, 1)
    for idx, name in enumerate(["day", "sunset", "night"]):
        save(fit_canvas(win_cells[idx], 48, 62, "bottom"), "window", f"{name}.png")

    # 20. Huy hiệu ngày/đêm 4f (thực tế nằm ở props_shop_upgrades_3x2.png)
    dn_sheet = load_clean_sheet("props_shop_upgrades_3x2.png", 672, 378, do_flood=True, thresh=20)
    dn_cells = slice_grid_cells(dn_sheet, 4, 1)
    for idx, name in enumerate(["morning", "sunset", "night", "dawn"]):
        save(fit_canvas(dn_cells[idx], 26, 26, "center"), "daynight", f"{name}.png")

    # Đếm file xuất ra
    total = 0
    for root, _dirs, files in os.walk(OUT_DIR):
        total += sum(1 for fn in files if fn.endswith(".png"))
    print(f"Hoàn tất! Đã xuất {total} ảnh PNG sạch vào {OUT_DIR}")


if __name__ == "__main__":
    main()
