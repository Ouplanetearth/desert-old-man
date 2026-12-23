#!/usr/bin/env python3
"""Ghép liền mạch 4 mạch nền Chương 3 -> 1 ảnh 2520x270.

Quy trình:
  1. Cân sàn: dịch dọc từng mạch để MẶT TRÊN SÀN ĐÁY trùng 1 đường (TARGET_FLOOR_Y).
     Phần hở đáy được lấp bằng gương dọc của dải đá cuối ảnh (không có dải phẳng giả).
  2. Color match: tính gain RGB (clamp) để mép phải mạch trước khớp mép trái mạch sau.
  3. Feather 48px tại mỗi ranh giới: crossfade đối xứng (gương tại chỗ) với trọng số smoothstep.
  4. In độ lệch luma biên trước/sau; lưu bg_ch3_seamless_21x9.png.

Chạy: python3 tools/stitch_ch3_background.py
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DS = ROOT / "assets" / "dark_sheets"
SRC = [DS / f"bg_ch3_seg{i}_21x9.png" for i in range(1, 5)]
OUT = DS / "bg_ch3_seamless_21x9.png"

SEG_W = 630
SEG_H = 270
# Mặt trên sàn đáy đo trực tiếp trên từng ảnh nguồn.
FLOOR_YS = [217, 214, 224, 207]
TARGET_FLOOR_Y = 207
BAND_HALF = 24          # tổng vùng nối = 48px
EDGE_STRIP = 24         # dải lấy mẫu để color match
GAIN_MIN, GAIN_MAX = 0.85, 1.18


def shift_vertical(im: Image.Image, dy: int) -> Image.Image:
    """dy < 0: dịch lên |dy| px, lấp đáy bằng gương dọc. dy > 0: dịch xuống, lấp đỉnh."""
    w, h = im.size
    out = Image.new("RGBA", (w, h))
    if dy >= 0:
        out.paste(im, (0, dy))
        if dy > 0:
            top = im.crop((0, 0, w, dy)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            out.paste(top, (0, 0))
    else:
        s = -dy
        out.paste(im.crop((0, s, w, h)), (0, 0))
        if s > 0:
            bot = im.crop((0, h - s, w, h)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            out.paste(bot, (0, h - s))
    return out


def band_mean(im: Image.Image, x0: int, x1: int, y0: int = 40, y1: int = 250) -> tuple[float, float, float]:
    px = im.load()
    acc = [0.0, 0.0, 0.0]
    n = 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            if a <= 0:
                continue
            acc[0] += r
            acc[1] += g
            acc[2] += b
            n += 1
    if n == 0:
        return (1.0, 1.0, 1.0)
    return (acc[0] / n, acc[1] / n, acc[2] / n)


def apply_gain(im: Image.Image, gain: tuple[float, float, float]) -> Image.Image:
    r_g, g_g, b_g = gain
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a <= 0:
                continue
            px[x, y] = (
                max(0, min(255, int(r * r_g))),
                max(0, min(255, int(g * g_g))),
                max(0, min(255, int(b * b_g))),
                a,
            )
    return im


def luma_edge_delta(canvas: Image.Image, sx: int, half: int = BAND_HALF) -> float:
    left = band_mean(canvas, sx - half, sx, 20, 250)
    right = band_mean(canvas, sx, sx + half, 20, 250)
    lm = sum(left) / 3.0
    rm = sum(right) / 3.0
    return abs(lm - rm)


def blend_seam(canvas: Image.Image, sx: int, half: int = BAND_HALF) -> None:
    base = canvas.copy()
    out = canvas.load()
    src = base.load()
    w, h = canvas.size
    lo = sx - half
    span = float(2 * half)
    for x in range(lo, sx + half):
        t = (x - lo + 0.5) / span
        t = t * t * (3.0 - 2.0 * t)  # smoothstep
        # mép trái: hợp lệ tới sx-1, ngoài thì gương; mép phải: hợp lệ từ sx, ngoài thì gương
        lx = x if x <= sx - 1 else (2 * (sx - 1) - x)
        rx = x if x >= sx else (2 * sx - x)
        lx = max(0, min(w - 1, lx))
        rx = max(0, min(w - 1, rx))
        for y in range(h):
            lc = src[lx, y]
            rc = src[rx, y]
            out[x, y] = (
                int(lc[0] * (1 - t) + rc[0] * t),
                int(lc[1] * (1 - t) + rc[1] * t),
                int(lc[2] * (1 - t) + rc[2] * t),
                int(lc[3] * (1 - t) + rc[3] * t),
            )


def main() -> int:
    imgs = [Image.open(p).convert("RGBA") for p in SRC]
    for im in imgs:
        if im.size != (SEG_W, SEG_H):
            print(f"FAIL: kích thước nền sai {im.size} != {(SEG_W, SEG_H)}")
            return 1

    canvas = Image.new("RGBA", (SEG_W * len(imgs), SEG_H))
    prev_seg: Image.Image | None = None
    for i, im in enumerate(imgs):
        dy = TARGET_FLOOR_Y - FLOOR_YS[i]
        adj = shift_vertical(im, dy)
        if prev_seg is not None:
            left_mean = band_mean(prev_seg, SEG_W - EDGE_STRIP, SEG_W)
            right_mean = band_mean(adj, 0, EDGE_STRIP)
            gain = []
            for c in range(3):
                g = left_mean[c] / max(1.0, right_mean[c])
                gain.append(max(GAIN_MIN, min(GAIN_MAX, g)))
            adj = apply_gain(adj, (gain[0], gain[1], gain[2]))
        canvas.paste(adj, (i * SEG_W, 0))
        prev_seg = canvas.crop((i * SEG_W, 0, (i + 1) * SEG_W, SEG_H))

    seams = [SEG_W * i for i in range(1, len(imgs))]
    before = [luma_edge_delta(canvas, sx) for sx in seams]
    for sx in seams:
        blend_seam(canvas, sx)
    after = [luma_edge_delta(canvas, sx) for sx in seams]

    canvas.convert("RGB").save(OUT, optimize=True)
    for sx, b, a in zip(seams, before, after):
        print(f"SEAM x={sx}: luma delta {b:.2f} -> {a:.2f}")
    print(f"OK: {OUT} ({canvas.width}x{canvas.height})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
