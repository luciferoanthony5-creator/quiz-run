"""Scenery for the five worlds of the valley.

Run:  blender --background --python assets/blender/valley.py
Writes assets/export/valley.fbx, .json (bounds) and .png (contact sheet). Every model stands
on its origin and faces -Z, the side the track sees. Names end in the world's number.
"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import Asset, reset, export, rgb

reset()
WHITE = rgb(250, 251, 255)
GOLD = rgb(255, 204, 64)
GLOW = rgb(255, 226, 140)
objs = []


def asset(name, seed):
    return Asset(name, seed, grime=False)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


# name, trunk, leaf shades dark -> light, cliff, cap, accent
WORLDS = {
    1: (rgb(150, 92, 50), [rgb(34, 126, 60), rgb(52, 160, 66), rgb(96, 194, 70)], rgb(112, 158, 172), rgb(132, 212, 56), rgb(255, 120, 158)),
    2: (rgb(158, 100, 54), [rgb(92, 142, 58), rgb(126, 176, 64), rgb(162, 202, 82)], rgb(214, 138, 74), rgb(250, 194, 84), rgb(48, 178, 190)),
    3: (rgb(116, 66, 66), [rgb(236, 104, 160), rgb(255, 140, 186), rgb(255, 184, 212)], rgb(148, 138, 200), rgb(250, 164, 204), rgb(222, 52, 62)),
    4: (rgb(112, 80, 66), [rgb(28, 104, 98), rgb(40, 130, 118), rgb(64, 156, 138)], rgb(104, 138, 220), WHITE, rgb(222, 54, 60)),
    5: (rgb(80, 52, 98), [rgb(206, 58, 34), rgb(248, 92, 40), rgb(255, 140, 56)], rgb(112, 78, 168), rgb(255, 176, 56), rgb(255, 198, 64)),
}


def canopy(a, pos, r, h, shades):
    """A chunky eight-sided clump of leaves: dark skirt, mid body, lit top."""
    x, y, z = pos
    a.lathe((x, y, z), [(r * 0.55, 0), (r, h * 0.28), (r, h * 0.5)], shades[0], 8, bevel=0.15)
    a.lathe((x, y, z), [(r * 1.0, h * 0.45), (r * 0.94, h * 0.72), (r * 0.7, h * 0.86)], shades[1], 8, bevel=0.15)
    a.lathe((x, y, z), [(r * 0.74, h * 0.82), (r * 0.5, h)], shades[2], 8, bevel=0.15)


def leafy(world, seed):
    trunk, shades = WORLDS[world][:2]
    a = asset(f"Tree{world}", seed)
    a.taper((0, 0, 0), (3.4, 3.4), (1.9, 1.9), 3, trunk)
    a.taper((0, 2.8, 0), (1.9, 1.9), (1.5, 1.5), 7.5, trunk, rot=(0, 20, 3))
    for angle in (20, 140, 260):
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        a.beam((0, 0.3, 0), (c * 2.6, 0.2, s * 2.6), 0.9, mix(trunk, (0, 0, 0), 0.12))
        a.beam((0, 7.5, 0), (c * 4.2, 11, s * 4.2), 0.8, trunk)
        canopy(a, (c * 4.6, 9.4, s * 4.6), 4.1, 5.2, shades)
    canopy(a, (0, 11.5, 0), 5.4, 6.6, shades)
    return a.finish()


def pine(world):
    trunk, shades = WORLDS[world][:2]
    a = asset(f"Tree{world}", 4)
    a.cyl((0, 2, 0), 1.0, 4, trunk, segs=8, r2=0.8)
    for i in range(5):
        r, y = 5.6 - i * 1.0, 3.2 + i * 2.7
        a.lathe((0, y, 0), [(r * 0.5, 0), (r, 0.7), (r * 0.42, 3.4)], shades[i % 2], 8, rot=(0, i * 20, 0))
        a.lathe((0, y + 0.95, 0), [(r * 0.86, 0), (r * 0.9, 0.35), (r * 0.42, 2.8)], WHITE, 8, rot=(0, i * 20 + 9, 0))
    a.lathe((0, 17.2, 0), [(0.9, 0), (0, 2)], GOLD, 5)
    return a.finish()


def palm(world):
    trunk, shades = WORLDS[world][:2]
    a = asset(f"Tree{world}", 2)
    x = 0
    for i in range(7):
        a.cyl((x, 1.1 + i * 2.0, 0), 1.0 - i * 0.05, 2.1, mix(trunk, WHITE, 0.1 * (i % 2)), rot=(0, 0, -i * 2), segs=8)
        x += 0.12 * i
    top = (x, 14.8, 0)
    for i in range(8):
        g = math.radians(i * 45)
        c, s = math.cos(g), math.sin(g)
        pts = [top, (x + c * 3.4, 16.2, s * 3.4), (x + c * 6.4, 15, s * 6.4), (x + c * 8, 12.2, s * 8)]
        for k in range(3):
            a.beam(pts[k], pts[k + 1], 2.1 - k * 0.5, shades[(i + k) % 3], t2=0.45)
    for g in (0, 2.1, 4.2):
        a.ball((x + math.cos(g) * 1.1, 14, math.sin(g) * 1.1), 1.4, rgb(140, 84, 48), 8)
    return a.finish()


def cliff(world):
    rock, cap = WORLDS[world][2], WORLDS[world][3]
    leaves = WORLDS[world][1]
    a = asset(f"Cliff{world}", 10 + world)
    r = a.rng
    # Columns of stone 34 wide, taller toward the back, each with its own cap and ledge.
    for col in range(5):
        x = -13.6 + col * 6.8
        for row in range(3):
            h = 16 + row * 11 + r.uniform(-3, 4)
            z = -7 + row * 7 + r.uniform(-1.2, 1.2)
            shade = mix(rock, WHITE if row else (0, 0, 0), 0.08 * row + r.uniform(0, 0.08))
            a.box((x, h / 2 - 1, z), (7.4, h + 2, 8), shade, bevel=0.5)
            a.box((x, h * 0.45, z - 4), (r.uniform(3, 6), h * 0.35, 1.6), mix(shade, (0, 0, 0), 0.1), bevel=0.35)
            a.box((x, h + 0.7, z), (8.2, 1.8, 8.8), cap, bevel=0.45)
            if r.random() < 0.6:
                for v in range(3):
                    drop = r.uniform(2, 7)
                    a.box((x - 2.4 + v * 2.2, h - drop / 2, z - 4.3), (1.3, drop, 0.8), WHITE if world == 4 else leaves[v % 3], bevel=0.25)
    return a.finish()


def clump(world):
    leaves, accent = WORLDS[world][1], WORLDS[world][4]
    a = asset(f"Clump{world}", 30 + world)
    r = a.rng
    green = rgb(58, 158, 70) if world in (1, 3) else leaves[1]
    for i in range(7):
        g = i * 0.9
        a.beam((0, 0, 0), (math.cos(g) * 1.8, 1.5, math.sin(g) * 1.8), 0.6, green, t2=0.16)
    for i in range(5):
        x, z, h = r.uniform(-1.5, 1.5), r.uniform(-1.5, 1.5), r.uniform(1.7, 3)
        a.rod((x * 0.5, 0, z * 0.5), (x, h, z), 0.12, green, 5)
        if world == 5:
            a.lathe((x, h - 0.4, z), [(0.45, 0), (0.6, 0.6), (0, 2)], accent, 5)
        elif world == 4:
            a.ball((x, h, z), 0.8, accent, 6)
        else:
            a.lathe((x, h, z), [(0.2, 0), (0.75, 0.45), (0.62, 1.2)], accent, 6)
            a.ball((x, h + 1.05, z), 0.6, GOLD, 6)
    return a.finish()


def windmill():
    a = asset("Landmark1", 50)
    stone, wood, red = rgb(226, 214, 190), rgb(150, 96, 56), rgb(228, 74, 62)
    a.lathe((0, 0, 0), [(10.5, 0), (10.5, 3), (9.5, 4)], rgb(140, 150, 160), 8, bevel=0.3)
    a.lathe((0, 4, 0), [(8.8, 0), (6.2, 26)], stone, 8, bevel=0.2)
    for y, r in ((11, 8.35), (20, 7.45), (29, 6.55)):
        a.lathe((0, y, 0), [(r, 0), (r, 1.2)], wood, 8, bevel=0.1)
    a.lathe((0, 30, 0), [(8.4, 0), (8.4, 1.4), (0.8, 10)], red, 8, bevel=0.2)
    a.box((0, 8, -8.6), (5, 8, 1.6), wood)
    a.box((0, 8, -9.2), (3.6, 6.8, 1), mix(wood, (0, 0, 0), 0.35))
    for y in (17, 25):
        a.box((0, y, -7.4 + (y - 17) * 0.08), (3, 3.4, 1.2), GLOW)
        a.box((0, y - 2.1, -7.9), (4, 0.7, 1.4), wood)
    hub = (0, 31, -10)
    a.cyl((0, 31, -8.6), 1.2, 6, wood, rot=(90, 0, 0), segs=8)
    a.ball(hub, 3.4, GOLD, 8)
    for i in range(4):
        g = math.radians(38 + i * 90)
        c, s = math.cos(g), math.sin(g)
        a.beam(hub, (c * 19, 31 + s * 19, -10), 0.9, wood)
        for k in range(5):
            d = 5 + k * 3.1
            px, py = c * d - s * 2.3, 31 + s * d + c * 2.3
            a.box((px, py, -10.2), (2.7, 4.2, 0.4), WHITE if k % 2 else rgb(255, 236, 200), rot=(0, 0, math.degrees(g)), bevel=0.1)
    return a.finish()


def temple():
    a = asset("Landmark2", 51)
    stone, dark, teal = rgb(238, 178, 104), rgb(204, 128, 66), rgb(44, 176, 188)
    for i in range(3):
        a.box((0, 1 + i * 2, 0), (50 - i * 4, 2, 26 - i * 3), mix(stone, WHITE, 0.08 * i), bevel=0.3)
    a.box((0, 19, 6), (40, 26, 6), dark, bevel=0.4)
    a.box((0, 14, 2.6), (9, 16, 1.6), rgb(96, 54, 40))
    for i in range(6):
        x = -17.5 + i * 7
        a.cyl((x, 7.2, -5), 2.7, 2.4, stone, segs=8)
        a.cyl((x, 18, -5), 1.9, 20, mix(stone, WHITE, 0.12), segs=8)
        a.cyl((x, 11, -5), 2.1, 1, teal, segs=8, bevel=0.1)
        a.cyl((x, 29, -5), 2.8, 2.4, stone, segs=8)
    a.box((0, 32, 0), (46, 4, 20), stone, bevel=0.4)
    for i in range(12):
        a.box((-20.9 + i * 3.8, 32, -10.2), (2, 2, 0.8), teal if i % 2 else rgb(226, 82, 60))
    a.taper((0, 34, 0), (44, 18), (16, 7), 9, dark, bevel=0.3)
    a.cyl((0, 39, -7.4), 3.2, 1.6, GOLD, rot=(90, 0, 0), segs=12)
    for x in (-23, 23):
        a.taper((x, 6, -8), (4, 4), (2, 2), 18, stone)
        a.taper((x, 24, -8), (2.6, 2.6), (0.3, 0.3), 3, GOLD)
    return a.finish()


def pagoda():
    a = asset("Landmark3", 52)
    red, roof, stone = rgb(214, 50, 54), rgb(30, 128, 138), rgb(178, 168, 212)
    a.lathe((0, 0, 0), [(17, 0), (17, 2), (14.5, 4)], stone, 8, bevel=0.3)
    y = 4
    for i in range(5):
        w = 17 - i * 2.4
        a.box((0, y + 3.6, 0), (w, 7.2, w), red, bevel=0.2)
        for s in (-1, 1):
            for t in (-0.27, 0.27):
                a.box((w * t, y + 3.6, s * w / 2), (w * 0.3, 4, 0.7), GLOW, bevel=0.08)
                a.box((s * w / 2, y + 3.6, w * t), (0.7, 4, w * 0.3), GLOW, bevel=0.08)
        a.taper((0, y + 6.8, 0), (w + 9, w + 9), (w - 1.5, w - 1.5), 3, roof, bevel=0.15)
        a.box((0, y + 6.7, 0), (w + 9.4, 0.7, w + 9.4), GOLD, bevel=0.1)
        e = (w + 9) / 2
        for sx in (-1, 1):
            for sz in (-1, 1):
                a.beam((sx * (e - 2.4), y + 7, sz * (e - 2.4)), (sx * (e + 1.4), y + 9.2, sz * (e + 1.4)), 1.2, roof)
                a.ball((sx * (e + 0.2), y + 5.6, sz * (e + 0.2)), 1.6, rgb(255, 150, 70), 6)
        y += 9.4
    a.lathe((0, y, 0), [(1.5, 0), (0.8, 3), (1.4, 4), (0, 9)], GOLD, 8)
    return a.finish()


def station():
    a = asset("Landmark4", 53)
    brick, red, green = rgb(120, 146, 222), rgb(212, 56, 60), rgb(28, 112, 98)
    a.box((0, 2.5, 0), (52, 5, 20), brick, bevel=0.3)
    for i in range(12):
        a.box((-23.4 + i * 4.25, 3.2 - (i % 2) * 1.6, -10), (3.4, 1.2, 0.6), mix(brick, WHITE, 0.25), bevel=0.1)
    a.box((0, 12, 3), (42, 14, 12), red, bevel=0.3)
    for i in range(6):
        x = -17.5 + i * 7
        a.box((x, 12, -3.1), (4.4, 7, 0.8), green)
        a.box((x, 12, -3.5), (3.3, 5.9, 0.6), GLOW, bevel=0.08)
        a.rod((x, 5, -8.4), (x, 18.5, -8.4), 0.45, green)
    a.box((0, 19.4, 0), (48, 1.6, 21), green, bevel=0.2)
    a.box((0, 20.8, 0), (47, 1.6, 20), WHITE, bevel=0.5)
    for i in range(16):
        a.taper((-22.5 + i * 3, 19, -10.3), (0.3, 0.3), (1, 0.7), 1.6 + (i % 3) * 0.7, WHITE, rot=(180, 0, 0))
    a.box((0, 28, 3), (11, 16, 11), red, bevel=0.3)
    a.cyl((0, 30, -2.8), 4.2, 0.9, green, rot=(90, 0, 0), segs=16)
    a.cyl((0, 30, -3.3), 3.5, 0.9, WHITE, rot=(90, 0, 0), segs=16)
    a.beam((0, 30, -4), (0, 32.6, -4), 0.5, rgb(40, 40, 60))
    a.beam((0, 30, -4), (1.8, 29.2, -4), 0.5, rgb(40, 40, 60))
    a.taper((0, 36, 3), (14.5, 14.5), (3, 3), 7, green, bevel=0.2)
    a.taper((0, 38, 3), (11, 11), (2.6, 2.6), 5.6, WHITE, bevel=0.2)
    return a.finish()


def wheel():
    a = asset("Landmark5", 54)
    stone, iron = rgb(126, 88, 184), rgb(255, 178, 60)
    a.box((0, 3, 1), (40, 6, 20), stone, bevel=0.5)
    a.box((0, 7.5, 3), (32, 3, 14), mix(stone, WHITE, 0.12), bevel=0.4)
    for x in (-17, 17):
        a.taper((x, 6, 3), (7, 9), (4, 5), 24, stone, bevel=0.3)
        a.taper((x, 30, 3), (5.6, 6.6), (0.5, 0.5), 7, iron, bevel=0.1)
        a.box((x, 18, -0.6), (2, 5, 1.2), rgb(255, 140, 60))
    c = (0, 27, -3)
    n = 16
    for i in range(n):
        g, h = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        for r, t in ((16, 2.2), (11, 1.1)):
            a.beam((math.cos(g) * r, 27 + math.sin(g) * r, -3), (math.cos(h) * r, 27 + math.sin(h) * r, -3), t, iron if r > 12 else stone)
        if i % 2 == 0:
            a.beam(c, (math.cos(g) * 16, 27 + math.sin(g) * 16, -3), 0.9, mix(stone, WHITE, 0.2))
            a.box((math.cos(g) * 17.4, 27 + math.sin(g) * 17.4, -3), (3, 3, 3), rgb(255, 92, 40), rot=(0, 0, math.degrees(g)))
    a.cyl(c, 3, 5, iron, rot=(90, 0, 0), segs=10)
    a.beam((-17, 27, 1), (17, 27, 1), 1.6, iron)
    return a.finish()


def props():
    out = []
    a = asset("Prop1", 61)  # hay cart
    wood = rgb(158, 100, 58)
    a.box((0, 2.6, 0), (7, 0.8, 4.4), wood)
    for z in (-2.2, 2.2):
        a.box((0, 3.7, z), (7, 1.6, 0.4), mix(wood, WHITE, 0.1))
        a.cyl((-1.6, 1.7, z * 1.15), 1.7, 0.6, rgb(116, 72, 44), rot=(90, 0, 0), segs=12)
        a.cyl((-1.6, 1.7, z * 1.25), 0.6, 0.7, GOLD, rot=(90, 0, 0), segs=8)
    a.beam((3.4, 2.6, 0), (7.4, 1, 0), 0.5, wood)
    a.box((-1.4, 4.4, 0), (3.6, 2.6, 3.6), rgb(248, 204, 84), bevel=0.4)
    a.box((1.7, 4, 0.2), (2.6, 1.9, 3.2), rgb(236, 186, 66), bevel=0.4)
    out.append(a.finish())
    a = asset("Prop2", 62)  # market stall
    for x in (-3.6, 3.6):
        for z in (-2, 2):
            a.rod((x, 0, z), (x, 7.4 - z * 0.5, z), 0.28, rgb(140, 88, 50), 6)
    a.box((0, 1.7, -1.4), (8, 3.4, 2), rgb(190, 122, 66))
    for i in range(8):
        a.box((-3.85 + i * 1.1, 7.6, -0.3), (1.1, 0.4, 6), WHITE if i % 2 else rgb(48, 178, 190), rot=(12, 0, 0), bevel=0.06)
    for i in range(6):
        a.ball((-3 + i * 1.2, 3.8, -1.4), 1.1, (rgb(255, 120, 60), rgb(232, 60, 70), GOLD)[i % 3], 7)
    out.append(a.finish())
    a = asset("Prop3", 63)  # stone lantern
    s = rgb(206, 200, 228)
    a.box((0, 0.5, 0), (3.6, 1, 3.6), s)
    a.cyl((0, 2.6, 0), 0.8, 3.4, s, segs=8)
    a.box((0, 4.6, 0), (3, 0.7, 3), s)
    a.box((0, 5.9, 0), (2.1, 2, 2.1), GLOW)
    for x in (-1, 1):
        for z in (-1, 1):
            a.box((x, 5.9, z), (0.4, 2, 0.4), s)
    a.taper((0, 6.9, 0), (4.6, 4.6), (0.9, 0.9), 1.6, rgb(150, 142, 192))
    a.ball((0, 8.8, 0), 0.9, rgb(150, 142, 192), 6)
    out.append(a.finish())
    a = asset("Prop4", 64)  # snowman
    for y, d in ((1.6, 4), (4.4, 3), (6.6, 2.2)):
        a.ball((0, y, 0), d, WHITE, 10)
    a.lathe((0, 6.6, -1), [(0.28, 0), (0, 1.5)], rgb(255, 140, 40), 6, rot=(-90, 0, 0))
    for x in (-0.4, 0.4):
        a.ball((x, 7, -0.98), 0.3, rgb(34, 34, 46), 6)
    for y in (3.9, 4.8):
        a.ball((0, y, -1.45), 0.36, rgb(34, 34, 46), 6)
    a.cyl((0, 5.7, 0), 1.25, 0.7, rgb(222, 54, 60), segs=10)
    a.cyl((0, 7.7, 0), 1.6, 0.3, rgb(40, 40, 60), segs=10)
    a.cyl((0, 8.6, 0), 1.0, 1.7, rgb(40, 40, 60), segs=10)
    for x in (-1, 1):
        a.rod((x * 1.2, 4.7, 0), (x * 3.4, 6, 0), 0.16, rgb(112, 80, 66), 5)
    out.append(a.finish())
    a = asset("Prop5", 65)  # crystals
    for x, z, h, lean, c in ((0, 0, 9, 4, rgb(255, 140, 220)), (2, 1, 6, -16, rgb(196, 120, 255)), (-2, 0.6, 5.4, 20, rgb(255, 176, 90)), (0.6, -1.9, 4, -8, rgb(150, 220, 255))):
        a.lathe((x, -0.3, z), [(0.9, 0), (1.25, h * 0.7), (0, h)], c, 6, rot=(0, 0, lean))
    a.lathe((0, 0, 0), [(3.8, 0), (3, 1)], rgb(112, 78, 168), 7, bevel=0.2)
    out.append(a.finish())
    return out


for w in (1, 3, 5):
    objs.append(leafy(w, w))
objs += [palm(2), pine(4)]
objs += [cliff(w) for w in WORLDS] + [clump(w) for w in WORLDS]
objs += [windmill(), temple(), pagoda(), station(), wheel()] + props()
if __name__ == "__main__":
    export("valley", objs, cols=7)
