#!/usr/bin/env python3
"""Cắt sạch các sheet còn lại (Phiến Đá Cổ, Cột Sáng Dịch Chuyển, Giấc Mơ Cậu Bé,
6 Skill Giấc Mơ, VFX Mở Khóa Skill, Bản Đồ Chọn Ải & 6 Ghim Bản Đồ)
từ assets/dark_sheets/ ra assets/pixel16/.
Quy tắc:
- Flood-fill alpha xóa nền #000000 từ viền ảnh
- Bỏ qua watermark nhỏ góc dưới-phải (x > 88% width và y > 82% height)
- Downscale / crop dùng Image.NEAREST (không mixels)
"""
from collections import deque
import os
from PIL import Image

DARK_DIR = "/sdcard/dom-godot4/assets/dark_sheets"
PIXEL_DIR = "/sdcard/dom-godot4/assets/pixel16"


def ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def clear_watermark(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    wm_x = int(w * 0.88)
    wm_y = int(h * 0.82)
    pts = []
    for y in range(wm_y, h):
        for x in range(wm_x, w):
            if px[x, y][3] > 20 and (px[x, y][0] > 22 or px[x, y][1] > 22 or px[x, y][2] > 22):
                pts.append((x, y))
    # Xóa nếu là vùng watermark nhỏ ở góc dưới phải (< 3.5% diện tích ảnh)
    if 0 < len(pts) < int(w * h * 0.035):
        for x, y in pts:
            px[x, y] = (0, 0, 0, 0)
    return im


def flood_fill_black_alpha(im: Image.Image, thresh: int = 24) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()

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


def load_clean(filename: str, work_w: int = 672, work_h: int = 378, thresh: int = 24, do_flood: bool = True) -> Image.Image:
    im = Image.open(os.path.join(DARK_DIR, filename)).convert("RGBA")
    if do_flood:
        im = clear_watermark(im)
        if im.size != (work_w, work_h):
            im = im.resize((work_w, work_h), Image.NEAREST)
        im = flood_fill_black_alpha(im, thresh=thresh)
    else:
        if im.size != (work_w, work_h):
            im = im.resize((work_w, work_h), Image.NEAREST)
    return im


def slice_grid(sheet: Image.Image, cols: int, rows: int) -> list:
    w, h = sheet.size
    cw = w // cols
    ch = h // rows
    out = []
    for r in range(rows):
        for c in range(cols):
            cell = sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            # Xóa nốt rác siêu nhỏ ở viền nếu có
            out.append(cell)
    return out


def normalize_frames(cells: list, target_w: int, target_h: int, align: str = "bottom") -> list:
    bboxes = [c.getbbox() for c in cells]
    valid = [b for b in bboxes if b is not None]
    if not valid:
        return [Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0)) for _ in cells]
    max_cw = max(b[2] - b[0] for b in valid)
    max_ch = max(b[3] - b[1] for b in valid)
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
            oy = (target_h - nh) if align == "bottom" else ((target_h - nh) // 2)
            canvas.paste(resized, (ox, oy), resized)
        out.append(canvas)
    return out


def fit_canvas(im: Image.Image, target_w: int, target_h: int, align: str = "center") -> Image.Image:
    bb = im.getbbox()
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    if bb is None:
        return canvas
    crop = im.crop(bb)
    cw, ch = crop.size
    scale = min((target_w - 2) / max(1, cw), (target_h - 2) / max(1, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.NEAREST)
    ox = (target_w - nw) // 2
    oy = (target_h - nh) if align == "bottom" else ((target_h - nh) // 2)
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def save_img(im: Image.Image, rel_path: str) -> None:
    p = os.path.join(PIXEL_DIR, rel_path)
    ensure_dir(os.path.dirname(p))
    im.save(p)
    bb = im.getbbox()
    print(f"  saved {rel_path:48s} size={im.size} bbox={bb}")


def main() -> None:
    print("Đang cắt Dream Realm, Phiến Đá Cổ, Cột Sáng, Bản Đồ & Ghim...")

    # 1. Nền Không Gian Giấc Mơ (480x270)
    dream_bg = load_clean("bg_dream_realm.png", 480, 270, do_flood=False)
    save_img(dream_bg, "dream/bg_dream_realm.png")

    # 2. Cậu Bé xuất hiện 4f (anim_dream_boy_appear_4f.png)
    ba_sheet = load_clean("anim_dream_boy_appear_4f.png", 672, 378, thresh=24, do_flood=True)
    ba_frames = normalize_frames(slice_grid(ba_sheet, 4, 1), 64, 72, "bottom")
    for i, f in enumerate(ba_frames):
        save_img(f, f"dream/boy_appear/appear_{i}.png")

    # 3. Cậu Bé idle 4f (anim_dream_boy_4f.png)
    bi_sheet = load_clean("anim_dream_boy_4f.png", 672, 378, thresh=24, do_flood=True)
    bi_frames = normalize_frames(slice_grid(bi_sheet, 4, 1), 64, 72, "bottom")
    for i, f in enumerate(bi_frames):
        save_img(f, f"dream/boy_idle/idle_{i}.png")

    # 4. 6 Icon Skill Giấc Mơ 3x2 (sheet_dream_skills_3x2.png)
    sk_sheet = load_clean("sheet_dream_skills_3x2.png", 672, 378, thresh=22, do_flood=True)
    sk_cells = slice_grid(sk_sheet, 3, 2)
    sk_names = [
        "azure_slash",       # Kiếm Khí Xanh
        "void_tornado",      # Lốc Cát Hư Vô
        "ancient_shield",    # Hộ Thuẫn Cổ Đại
        "shadow_step",       # Ảnh Bước
        "void_lifesteal",    # Hút Huyết Hư Không
        "sunset_lightning",  # Chém Sét Hoàng Hôn
    ]
    for i, name in enumerate(sk_names):
        save_img(fit_canvas(sk_cells[i], 40, 40, "center"), f"dream/skills/{name}.png")

    # 5. VFX Mở khóa Skill 4f (vfx_skill_unlock_4f.png)
    su_sheet = load_clean("vfx_skill_unlock_4f.png", 672, 378, thresh=22, do_flood=True)
    su_frames = normalize_frames(slice_grid(su_sheet, 4, 1), 96, 84, "center")
    for i, f in enumerate(su_frames):
        save_img(f, f"dream/skill_unlock/unlock_{i}.png")

    # 6. Phiến Đá Cổ 4f (thực tế nằm ở bg_apothecary_shop.png 480x270)
    as_sheet = load_clean("bg_apothecary_shop.png", 480, 270, thresh=24, do_flood=True)
    as_frames = normalize_frames(slice_grid(as_sheet, 4, 1), 64, 80, "bottom")
    for i, f in enumerate(as_frames):
        save_img(f, f"world/ancient_stone/stone_{i}.png")

    # 7. Cột sáng dịch chuyển 4f (vfx_teleport_beam_4f.png)
    tb_sheet = load_clean("vfx_teleport_beam_4f.png", 672, 378, thresh=22, do_flood=True)
    tb_frames = normalize_frames(slice_grid(tb_sheet, 4, 1), 80, 160, "bottom")
    for i, f in enumerate(tb_frames):
        save_img(f, f"world/teleport_beam/beam_{i}.png")

    # 8. Bản đồ chọn ải (ui_stage_map_panel.png)
    mp_sheet = load_clean("ui_stage_map_panel.png", 480, 270, thresh=20, do_flood=True)
    mbb = mp_sheet.getbbox()
    if mbb:
        mp_sheet = mp_sheet.crop(mbb)
    save_img(mp_sheet.resize((416, 224), Image.NEAREST), "map/ui_stage_map_panel.png")

    # 9. 6 Ghim Bản Đồ 3x2 (ui_map_pins_3x2.png)
    pn_sheet = load_clean("ui_map_pins_3x2.png", 672, 378, thresh=22, do_flood=True)
    pn_cells = slice_grid(pn_sheet, 3, 2)
    pn_names = ["cleared", "current", "locked", "boss", "dream", "shop"]
    for i, name in enumerate(pn_names):
        save_img(fit_canvas(pn_cells[i], 32, 32, "center"), f"map/pins/{name}.png")

    print("Hoàn tất cắt asset!")


if __name__ == "__main__":
    main()
