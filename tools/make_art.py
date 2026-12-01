#!/usr/bin/env python3
"""Cheer Chase - all art drawn in code with PIL. No AI images, no
downloads. A festival street in a housing-block courtyard in
Bolivia: warm afternoon sky, colourful houses, bunting strings,
market stalls, cheering crowds along the street, balloons.
PIL y is down; the game uses GUI coords (y up), so a GUI point
(x, y) is drawn at PIL (x, 640 - y). Lanes at GUI y 430/320/210
-> PIL y 210/320/430.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(os.path.dirname(HERE), "art")
os.makedirs(ART, exist_ok=True)

rng = random.Random(20261201)

OUT = (40, 30, 40, 255)
SKY_T = (135, 200, 235, 255)
SKY_B = (255, 220, 150, 255)
ROAD = (74, 74, 82, 255)
ROAD_L = (88, 88, 96, 255)
CURB = (200, 190, 170, 255)
WHITE = (245, 242, 230, 255)
GOLD = (255, 205, 60, 255)
RED = (235, 64, 56, 255)
PINK = (240, 90, 160, 255)
YELLOW = (255, 204, 51, 255)
GREEN = (64, 191, 89, 255)
TEAL = (33, 160, 150, 255)
BLUE = (60, 120, 235, 255)
PURPLE = (150, 90, 210, 255)
ORANGE = (245, 140, 40, 255)
SKIN = (222, 178, 140, 255)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def save(img, name):
    p = os.path.join(ART, name)
    img.save(p, "PNG")
    print("wrote", p, img.size)


def circle(d, cx, cy, r, fill, outline=None, width=1):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill,
              outline=outline, width=width)


def rrect(d, box, rad, fill, outline=None, width=1):
    d.rounded_rectangle(box, radius=rad, fill=fill, outline=outline, width=width)


def gy(y):
    """GUI y (up) -> PIL y (down)."""
    return 640 - y


def background():
    W, H = 1136, 640
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Sky gradient (PIL y 0..140).
    for y in range(140):
        t = y / 140
        c = tuple(int(SKY_T[i] + (SKY_B[i] - SKY_T[i]) * t) for i in range(3))
        d.line([(0, y), (W, y)], fill=c + (255,))
    # Sun + clouds.
    circle(d, 1020, 55, 34, (255, 235, 140, 255), (255, 200, 80, 255), 3)
    for cx, cy, s in ((180, 45, 1.0), (520, 30, 0.8), (760, 60, 0.9)):
        for ox, oy, r in ((-28, 0, 18), (0, -8, 24), (28, 0, 18)):
            circle(d, int(cx + ox * s), int(cy + oy * s), int(r * s),
                   (255, 255, 255, 230))
    # Colourful houses along the top (PIL y 55..140).
    houses = [
        (20, 70, 150, (235, 120, 90, 255)),
        (170, 55, 130, (255, 205, 90, 255)),
        (320, 75, 150, (120, 200, 140, 255)),
        (700, 60, 140, (150, 140, 220, 255)),
        (860, 72, 150, (240, 150, 180, 255)),
    ]
    for x0, y0, w, col in houses:
        d.rectangle([x0, y0, x0 + w, 140], fill=col, outline=OUT, width=2)
        d.polygon([(x0 - 6, y0), (x0 + w / 2, y0 - 26), (x0 + w + 6, y0)],
                  fill=(170, 60, 50, 255), outline=OUT)
        for wx in (x0 + 22, x0 + w - 42):
            d.rectangle([wx, y0 + 22, wx + 20, y0 + 52],
                        fill=(200, 225, 240, 255), outline=OUT, width=2)
        d.rectangle([x0 + w / 2 - 12, y0 + 34, x0 + w / 2 + 12, 140],
                    fill=(120, 80, 50, 255), outline=OUT, width=2)
    # Bunting strings across the sky (two swags).
    for y0, y1, x0, x1 in ((18, 66, 0, 560), (10, 58, 560, 1136)):
        cols = [RED, YELLOW, GREEN, BLUE, PINK, ORANGE]
        n = 16
        for i in range(n):
            t = i / (n - 1)
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * 4 * t * (1 - t) * 1.6
            # quadratic sag
            y = y0 + (y1 - y0) * (1 - (2 * t - 1) ** 2) * 0.9
            c = cols[i % len(cols)]
            d.polygon([(x - 9, y), (x + 9, y), (x, y + 16)], fill=c, outline=OUT)
        d.arc([x0, y0 - 30, x1, y1 + 40], 20, 160, fill=OUT, width=2)
    # Top crowd band (PIL y 140..170 is the curb; crowd stands above
    # the road at GUI y ~500..560 -> PIL y 80..140) - drawn as heads
    # + shoulders behind a barrier line.
    d.rectangle([0, 132, W, 140], fill=(60, 50, 60, 255))
    # Road (PIL y 140..490, GUI 150..500).
    d.rectangle([0, 140, W, 490], fill=ROAD)
    # Lane texture: subtle horizontal shading bands per lane.
    for y0, y1 in ((140, 210), (210, 320), (320, 430), (430, 490)):
        if (y0 // 110) % 2 == 0:
            d.rectangle([0, y0, W, y1], fill=(0, 0, 0, 12))
    # Lane dividers (GUI y 375 and 265 -> PIL y 265 and 375).
    for py in (265, 375):
        for x in range(0, W, 64):
            d.rectangle([x, py - 3, x + 38, py + 3], fill=(240, 240, 220, 255))
    # Curbs.
    d.rectangle([0, 140, W, 150], fill=CURB)
    d.rectangle([0, 482, W, 490], fill=CURB)
    # Bottom band: sidewalk + market stalls + crowd (PIL y 490..640).
    d.rectangle([0, 490, W, 640], fill=(190, 170, 140, 255))
    d.rectangle([0, 490, W, 498], fill=(160, 140, 115, 255))
    # Market stalls: striped awnings + goods.
    stalls = [
        (60, (235, 90, 90, 255), (255, 255, 255, 255)),
        (330, (90, 180, 120, 255), (255, 240, 150, 255)),
        (620, (120, 140, 235, 255), (255, 255, 255, 255)),
        (900, (240, 160, 60, 255), (200, 60, 60, 255)),
    ]
    for x0, c1, c2 in stalls:
        # Awning.
        for i in range(6):
            d.rectangle([x0 + i * 26, 512, x0 + (i + 1) * 26, 532],
                        fill=c1 if i % 2 == 0 else c2)
        d.polygon([(x0 - 4, 512), (x0 + 160, 512), (x0 + 150, 500),
                   (x0 + 6, 500)], fill=c1, outline=OUT)
        # Stall counter + goods.
        d.rectangle([x0 + 6, 556, x0 + 150, 596], fill=(150, 105, 60, 255),
                    outline=OUT, width=2)
        for j, gc in enumerate((RED, YELLOW, GREEN, ORANGE, PINK)):
            circle(d, x0 + 24 + j * 26, 548, 10, gc, OUT, 2)
        # Stall poles.
        d.line([(x0 + 4, 512), (x0 + 4, 556)], fill=OUT, width=3)
        d.line([(x0 + 152, 512), (x0 + 152, 556)], fill=OUT, width=3)
    # Crowd heads along the bottom edge (behind the stalls' front).
    for x in range(10, W, 46):
        col = rng.choice([SKIN, (180, 130, 95, 255), (240, 200, 170, 255)])
        circle(d, x, 622, 12, col, OUT, 2)
        d.arc([x - 12, 608, x + 12, 622], 180, 360,
              fill=rng.choice([OUT, (60, 40, 30, 255), (20, 20, 20, 255)]),
              width=7)
    # (No sign on the top wall: the HUD strip covers PIL y 0..55,
    # so anything drawn there would sit behind the dark strip.)
    save(img, "background.png")


def car(body, roof, accent, name):
    """Side-view festival car, 120x76, facing right."""
    W, H = 120, 76
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 68, 114, 74], fill=(0, 0, 0, 90))
    # Wheels.
    for cx in (30, 90):
        circle(d, cx, 60, 13, (25, 25, 30, 255), OUT, 2)
        circle(d, cx, 60, 6, (200, 200, 210, 255), OUT, 2)
    # Body.
    rrect(d, [8, 34, 112, 60], 8, body, OUT, 3)
    # Cabin + windows.
    d.polygon([(34, 36), (44, 16), (76, 16), (88, 36)], fill=roof,
              outline=OUT)
    d.polygon([(40, 34), (47, 20), (58, 20), (58, 34)], fill=(190, 225, 245, 255), outline=OUT)
    d.polygon([(62, 20), (73, 20), (82, 34), (62, 34)], fill=(190, 225, 245, 255), outline=OUT)
    # Festival stripe + bunting flags on the roof.
    d.rectangle([8, 44, 112, 50], fill=accent)
    for i, fx in enumerate((40, 52, 64, 76)):
        d.line([(fx, 16), (fx, 8)], fill=OUT, width=1)
        d.polygon([(fx, 8), (fx + 8, 11), (fx, 14)],
                  fill=[RED, YELLOW, GREEN, BLUE][i % 4])
    # Balloon tied to the back.
    d.line([(12, 34), (4, 12)], fill=OUT, width=2)
    circle(d, 4, 8, 6, PINK, OUT, 2)
    # Headlight + bumper.
    circle(d, 106, 50, 4, (255, 240, 180, 255), OUT, 2)
    d.rectangle([104, 56, 112, 60], fill=(220, 220, 220, 255), outline=OUT)
    save(img, name)


def balloon(color, name):
    """Balloon with string, 56x76."""
    W, H = 56, 76
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # String.
    d.line([(28, 44), (28, 72)], fill=OUT, width=2)
    d.line([(28, 44), (24, 58), (30, 66)], fill=OUT, width=2)
    # Knot.
    d.polygon([(24, 42), (32, 42), (28, 48)], fill=color, outline=OUT)
    # Envelope.
    d.ellipse([6, 2, 50, 46], fill=color, outline=OUT, width=2)
    # Shine.
    d.ellipse([14, 8, 24, 26], fill=(255, 255, 255, 160))
    save(img, name)


def cone():
    """Traffic cone, 52x52."""
    W, H = 52, 52
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 46, 48, 50], fill=(0, 0, 0, 90))
    rrect(d, [6, 42, 46, 50], 3, (235, 90, 40, 255), OUT, 2)
    d.polygon([(20, 44), (32, 44), (28, 8), (24, 8)], fill=(240, 110, 40, 255),
              outline=OUT)
    d.polygon([(22, 32), (30, 32), (29, 22), (23, 22)], fill=WHITE)
    circle(d, 26, 6, 3, (240, 110, 40, 255), OUT, 2)
    save(img, "cone.png")


def crate():
    """Wooden crate, 62x62."""
    W, H = 62, 62
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 56, 58, 60], fill=(0, 0, 0, 90))
    rrect(d, [6, 6, 56, 56], 4, (190, 150, 90, 255), OUT, 3)
    d.line([(6, 6), (56, 56)], fill=(150, 110, 60, 255), width=3)
    d.line([(56, 6), (6, 56)], fill=(150, 110, 60, 255), width=3)
    d.rectangle([6, 28, 56, 34], fill=(150, 110, 60, 255))
    d.rectangle([28, 6, 34, 56], fill=(150, 110, 60, 255))
    save(img, "crate.png")


def cart():
    """Parked market cart, 96x62."""
    W, H = 96, 62
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 56, 92, 60], fill=(0, 0, 0, 90))
    # Wheels.
    for cx in (20, 76):
        circle(d, cx, 50, 9, (25, 25, 30, 255), OUT, 2)
        circle(d, cx, 50, 4, (200, 200, 210, 255), OUT, 2)
    # Bed + rails.
    rrect(d, [6, 26, 90, 46], 5, (150, 105, 60, 255), OUT, 3)
    d.rectangle([6, 26, 90, 32], fill=(190, 150, 90, 255), outline=OUT)
    # Goods: fruit pile.
    for j, gc in enumerate((RED, YELLOW, GREEN, ORANGE)):
        circle(d, 22 + j * 16, 22, 8, gc, OUT, 2)
    # Handles.
    d.line([(6, 36), (0, 28)], fill=OUT, width=3)
    d.line([(90, 36), (96, 28)], fill=OUT, width=3)
    save(img, "cart.png")


def puddle():
    """Rain puddle on the road, 116x42."""
    W, H = 116, 42
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 6, 112, 36], fill=(90, 150, 180, 200),
              outline=(140, 200, 230, 255), width=2)
    d.ellipse([16, 12, 100, 30], fill=(120, 180, 210, 160))
    d.ellipse([24, 16, 60, 26], fill=(200, 230, 245, 180))
    for _ in range(4):
        x = rng.randint(20, 95)
        y = rng.randint(14, 28)
        d.ellipse([x, y, x + 10, y + 3], outline=(220, 240, 250, 200), width=1)
    save(img, "puddle.png")


def fan():
    """Cheering spectator, arms up, 52x72."""
    W, H = 52, 72
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([6, 66, 46, 70], fill=(0, 0, 0, 80))
    # Arms up (waving).
    d.line([(18, 34), (8, 12)], fill=SKIN, width=5)
    d.line([(34, 34), (44, 12)], fill=SKIN, width=5)
    circle(d, 8, 10, 4, SKIN, OUT, 1)
    circle(d, 44, 10, 4, SKIN, OUT, 1)
    # Body: bright festival shirt.
    rrect(d, [14, 30, 38, 64], 6, rng.choice([RED, TEAL, ORANGE, PURPLE, GREEN]),
          OUT, 2)
    # Head + hair + smile.
    circle(d, 26, 22, 11, SKIN, OUT, 2)
    d.arc([15, 10, 37, 22], 180, 360, fill=(30, 22, 18, 255), width=6)
    circle(d, 22, 22, 1, (20, 20, 24, 255))
    circle(d, 30, 22, 1, (20, 20, 24, 255))
    d.arc([22, 24, 30, 30], 20, 160, fill=(20, 20, 24, 255), width=2)
    # Score card in one hand? No - both arms wave. Add a small flag.
    d.line([(44, 12), (44, 2)], fill=OUT, width=1)
    d.polygon([(44, 2), (52, 5), (44, 8)], fill=GOLD)
    save(img, "fan.png")


def star():
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 30 if i % 2 == 0 else 13
        pts.append((32 + r * math.cos(ang), 32 + r * math.sin(ang)))
    d.polygon(pts, fill=GOLD, outline=OUT, width=2)
    save(img, "star.png")


def lock():
    img = Image.new("RGBA", (40, 52), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([8, 4, 32, 28], 180, 360, fill=OUT, width=5)
    rrect(d, [6, 22, 34, 48], 5, (90, 95, 105, 255), OUT, 3)
    circle(d, 20, 32, 4, GOLD, OUT, 2)
    d.rectangle([18, 34, 22, 42], fill=GOLD, outline=OUT)
    save(img, "lock.png")


def particle():
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    circle(d, 12, 12, 9, WHITE, OUT, 2)
    circle(d, 12, 12, 4, GOLD)
    save(img, "particle.png")


if __name__ == "__main__":
    background()
    car((235, 64, 56, 255), (255, 205, 60, 255), TEAL, "car_player.png")
    car((120, 90, 200, 255), (255, 140, 60, 255), GOLD, "car_rival.png")
    balloon(PINK, "balloon.png")
    balloon(GOLD, "balloon_gold.png")
    cone()
    crate()
    cart()
    puddle()
    fan()
    star()
    lock()
    particle()
    print("art done")
