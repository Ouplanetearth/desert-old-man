#!/usr/bin/env python3
"""Render debug map overlay cho Chương 3 (panorama 8:1)."""
from __future__ import annotations
import re, sys
from pathlib import Path
try:
    from PIL import Image, ImageDraw, ImageFont
except Exception as exc:
    print("FAIL: thiếu Pillow:", exc); sys.exit(2)

ROOT = Path(__file__).resolve().parent.parent
GD = ROOT / "scripts/world/chapter3_spore_forest.gd"
TSCN = ROOT / "scenes/Chapter3SporeForest.tscn"

def _read(p): return p.read_text(encoding='utf-8', errors='replace')
def _float(name, text, default=0.0):
    m=re.search(rf"\bconst\s+{re.escape(name)}\s*:\s*float\s*=\s*([0-9.]+)", text)
    return float(m.group(1)) if m else default
def _rects(name, text):
    m=re.search(rf"\bconst\s+{re.escape(name)}\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    if not m: return []
    out=[]
    for rm in re.finditer(r"Rect2\(([-+0-9.,\s]+)\)", m.group(1)):
        nums=[float(x) for x in re.findall(r"[-+]?\d+(?:\.\d+)?", rm.group(1))]
        if len(nums)==4: out.append(tuple(nums))
    return out
def _vec2s_block(name, text):
    m=re.search(rf"\bconst\s+{re.escape(name)}\s*:[^\n=]*=\s*\[(.*?)\]", text, re.S)
    if not m: return []
    return [(float(a),float(b)) for a,b in re.findall(r"Vector2\(([-+0-9.]+)\s*,\s*([-+0-9.]+)\)", m.group(1))]

def _font(size=11):
    for name in ("DejaVuSans.ttf","Arial.ttf","LiberationSans-Regular.ttf"):
        try: return ImageFont.truetype(name,size)
        except Exception: pass
    return ImageFont.load_default()

def main():
    gd=_read(GD)
    tscn=_read(TSCN) if TSCN.exists() else ""
    W=int(_float('WORLD_W', gd, 2160))
    H=int(_float('WORLD_H', gd, 270))
    floor=_float('FLOOR_Y', gd, 200)
    bg_m=re.search(r'const\s+BG_PATH\s*:\s*String\s*=\s*"([^"]+)"', gd)
    bg_path = ROOT / bg_m.group(1).replace('res://','') if bg_m else None
    if bg_path and bg_path.exists():
        img = Image.open(bg_path).convert('RGBA').resize((W,H))
    else:
        img = Image.new('RGBA',(W,H),(30,30,30,255))
    draw = ImageDraw.Draw(img)
    f=_font(10); fs=_font(9)
    # grid
    for x in range(0,W+1,100):
        draw.line([(x,0),(x,H)], fill=(255,255,255,35), width=1)
        draw.text((x+2,2), str(x), fill=(255,255,200,180), font=fs)
    for y in range(0,H+1,50):
        draw.line([(0,y),(W,y)], fill=(255,255,255,25), width=1)
        draw.text((2,y+1), str(y), fill=(255,255,200,140), font=fs)
    # floor
    draw.line([(0,int(floor)),(W,int(floor))], fill=(255,80,80,220), width=2)
    draw.text((6,int(floor)-14), f"FLOOR y={floor:.0f}", fill=(255,100,100,230), font=f)
    # platforms
    for i,(x,y,w,h) in enumerate(_rects('PLATFORMS', gd)):
        y0=int(y); x0=int(x); x1=int(x+w)
        draw.rectangle([x0,y0,x1,y0+int(h)], outline=(80,255,120,230), width=1)
        draw.line([(x0,y0),(x1,y0)], fill=(80,255,120,255), width=2)
        draw.text((x0+2,y0-12), f"P{i+1} y={y0}", fill=(120,255,140,230), font=fs)
    # player spawn
    m=re.search(r'Player"[^"]*?position\s*=\s*Vector2\(([-0-9.]+),\s*([-0-9.]+)\)', tscn, re.S)
    if m:
        px,py=float(m.group(1)), float(m.group(2))
        draw.ellipse([px-5,py-5,px+5,py+5], outline=(255,255,0,255), width=2)
        draw.text((px+6,py-10), f"Player({int(px)},{int(py)})", fill=(255,255,0,230), font=fs)
    # chest spots
    for cx,cy in _vec2s_block('CHEST_SPOTS', gd):
        draw.rectangle([cx-6,cy-10,cx+6,cy], outline=(255,220,80,255), width=1)
        draw.text((cx+6,cy-12), "Chest", fill=(255,220,80,230), font=fs)
    # gate marker
    draw.rectangle([1920, int(floor)-90, 2020, int(floor)], outline=(80,220,255,220), width=2)
    draw.text((1922,int(floor)-102), "GATE", fill=(120,240,255,230), font=f)

    out = ROOT / 'tools' / 'out'
    out.mkdir(parents=True, exist_ok=True)
    p1 = out / 'debug_map_ch3.png'
    img.save(p1)
    # vertical strip version (4 slices)
    sw=W//4
    strips=[]
    for i in range(4):
        crop=img.crop((i*sw,0,(i+1)*sw,H))
        strips.append(crop)
    gap=6
    total_h = sum(s.size[1] for s in strips) + gap*3
    stacked = Image.new('RGBA',(sw,total_h),(20,20,20,255))
    y=0
    for i,s in enumerate(strips):
        stacked.paste(s,(0,y))
        y+=s.size[1]+gap
    p2 = out / 'debug_map_ch3_vertical.png'
    stacked.save(p2)
    print('OK:', p1)
    print('OK:', p2)

if __name__=='__main__':
    main()
