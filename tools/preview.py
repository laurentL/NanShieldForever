"""Aperçu du rendu nanShield (WeakAura 6HHBMDHTD) tel que l'addon le dessinera.

Reproduit le calcul WoW : 20 quads 50x25 en blend ADD, texcoords tournés comme
WeakAuras (GetRotatedPoints avec rotate=true), positions du customGrow.
usage: preview.py texture.tga font.ttf out.png [scale] [fraction ...]
"""
import math, sys
from PIL import Image, ImageDraw, ImageFont
import numpy as np

tex_path, font_path, out = sys.argv[1:4]
scale = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0
fractions = [float(f) for f in sys.argv[5:]] or [1.0, 0.65, 0.3]

TEX = np.asarray(Image.open(tex_path).convert("RGBA")).astype(np.float32) / 255.0
COLOR = (0.94901960784314, 0.89411764705882, 0.56078431372549)
N, CURVE, DIRECTION, ROT_OFFSET = 20, 15, 1, 0
W, H = 50, 25


def segments():
    out = []
    direction_sign = -(DIRECTION - 1.5) * 2
    base = ROT_OFFSET + DIRECTION * 180
    offset, distance = 9 / 64, 18 / 64
    for i in range(1, N + 1):
        rot = base + direction_sign * (CURVE / (N - 1)) * (i - (N + 1) / 2)
        angle = rot - DIRECTION * 180
        s, c = math.sin(math.radians(angle)), math.cos(math.radians(angle))
        b = base + (DIRECTION - 1) * 180
        sb, cb = math.sin(math.radians(b)), math.cos(math.radians(b))
        da = CURVE / (N - 1)
        radius = 0.5 * W * distance / math.sin(math.radians(da / 2))
        x = c * radius + s * W * offset * (DIRECTION - 1.5) * 2 + radius * cb
        y = s * radius * H / W - c * H * offset * (DIRECTION - 1.5) * 2 + radius * H / W * sb
        out.append((x, y, rot))
    return out


def texcoords(deg):
    a = math.radians(135 - deg)
    vx, vy = math.cos(a), math.sin(a)
    ul = (0.5 + vx, 0.5 - vy)
    ll = (0.5 - vy, 0.5 - vx)
    ur = (0.5 + vy, 0.5 + vx)
    lr = (0.5 - vx, 0.5 + vy)
    return ul, ll, ur, lr


def sample(u, v):
    th, tw = TEX.shape[:2]
    # CLAMP + filtrage bilinéaire
    x = np.clip(u * tw - 0.5, 0, tw - 1)
    y = np.clip(v * th - 0.5, 0, th - 1)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    x1, y1 = np.minimum(x0 + 1, tw - 1), np.minimum(y0 + 1, th - 1)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return (TEX[y0, x0] * (1 - fx) * (1 - fy) + TEX[y0, x1] * fx * (1 - fy)
            + TEX[y1, x0] * (1 - fx) * fy + TEX[y1, x1] * fx * fy)


def render(frac, value, cw=200, ch=260, bg=(18, 16, 14)):
    img = np.zeros((int(ch * scale), int(cw * scale), 3), np.float32)
    img[:] = np.array(bg) / 255.0
    cx, cy = cw * 0.62, ch * 0.42  # centre du groupe dans le canevas (unités UI)
    active = math.ceil(frac * N) if frac > 0 else 0
    for i, (x, y, rot) in enumerate(segments(), 1):
        if i > active:
            continue
        ul, ll, ur, lr = texcoords(rot)
        px0 = (cx + x - W / 2) * scale
        py0 = (cy - y - H / 2) * scale
        pw, ph = W * scale, H * scale
        xs = np.arange(int(px0), int(px0 + pw) + 1)
        ys = np.arange(int(py0), int(py0 + ph) + 1)
        gx, gy = np.meshgrid(xs, ys)
        s = (gx + 0.5 - px0) / pw
        t = (gy + 0.5 - py0) / ph
        inside = (s >= 0) & (s <= 1) & (t >= 0) & (t <= 1)
        s, t = np.clip(s, 0, 1), np.clip(t, 0, 1)
        u = (1 - s) * (1 - t) * ul[0] + (1 - s) * t * ll[0] + s * (1 - t) * ur[0] + s * t * lr[0]
        v = (1 - s) * (1 - t) * ul[1] + (1 - s) * t * ll[1] + s * (1 - t) * ur[1] + s * t * lr[1]
        texel = sample(u, v)
        add = texel[..., :3] * np.array(COLOR) * texel[..., 3:4] * inside[..., None]
        sl = (slice(ys[0], ys[-1] + 1), slice(xs[0], xs[-1] + 1))
        img[sl] = np.minimum(img[sl] + add, 1.0)
    im = Image.fromarray((img * 255).astype(np.uint8))
    if value > 0:
        d = ImageDraw.Draw(im)
        font = ImageFont.truetype(font_path, int(round(20 * scale)))
        tx, ty = (cx - 10) * scale, (cy + 80) * scale
        col = tuple(int(c * 255) for c in COLOR)
        text = str(value)
        sh = max(1, round(scale))
        d.text((tx + sh, ty + sh), text, font=font, fill=(0, 0, 0), anchor="mm")
        d.text((tx, ty), text, font=font, fill=col, anchor="mm",
               stroke_width=max(1, round(scale)), stroke_fill=(0, 0, 0))
    return im


panels = [render(f, int(round(f * 389))) for f in fractions]
gap = 6
total = Image.new("RGB", (sum(p.width for p in panels) + gap * (len(panels) - 1), panels[0].height), (60, 60, 60))
x = 0
for p in panels:
    total.paste(p, (x, 0))
    x += p.width + gap
total.save(out)
print(out, total.size)
