"""Yaprak kümesi dokusu üretir (assets/textures/foliage/leaf_cluster.png).
Tamamen kodla çizilir; dışarıdan varlık kullanılmaz (CC0 / proje lisansı)."""
import math, random
import numpy as np
from PIL import Image, ImageDraw

random.seed(7)
S = 512
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
cx = cy = S / 2
# önce koyu iç yapraklar, sonra açık dış yapraklar
for layer, (n, light) in enumerate([(480, 0.55), (380, 0.8), (240, 1.0)]):
    for _ in range(n):
        r = S * 0.46 * math.sqrt(random.random())
        a = random.random() * math.tau
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.92
        ln = random.uniform(26, 44) * (1.0 - r / (S * 0.9))
        wd = ln * random.uniform(0.42, 0.6)
        ang = random.random() * math.tau
        g = random.uniform(0.75, 1.0) * light
        col = (int(150 * g), int(190 * g), int(95 * g), 255)
        # yaprak: döndürülmüş elips
        pts = []
        for i in range(14):
            t = i / 14 * math.tau
            px = math.cos(t) * ln * 0.5
            py = math.sin(t) * wd * 0.5 * (1.0 - 0.35 * math.cos(t))
            pts.append((x + px * math.cos(ang) - py * math.sin(ang), y + px * math.sin(ang) + py * math.cos(ang)))
        d.polygon(pts, fill=col)
        # orta damar
        d.line([(x - math.cos(ang) * ln * 0.45, y - math.sin(ang) * ln * 0.45),
                (x + math.cos(ang) * ln * 0.45, y + math.sin(ang) * ln * 0.45)],
               fill=(int(110 * g), int(140 * g), int(70 * g), 255), width=1)
# ince dallar
for _ in range(0):
    a = random.random() * math.tau
    r = S * random.uniform(0.25, 0.42)
    d.line([(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)], fill=(70, 55, 40, 255), width=3)
arr = np.array(img).astype(np.float32)
# dokunun rengi açık kalsın: renk tonu malzemede verilir
img = Image.fromarray(arr.clip(0, 255).astype(np.uint8))
img = img.resize((256, 256), Image.LANCZOS)
img.save("assets/textures/foliage/leaf_cluster.png")
print("ok")
