"""Renders the store thumbnail: thumbnails/render.png, before the words are added.

Run:  blender --background --python assets/blender/thumbnail.py [-- <width>]
Blender axes here: X right, Y down the course (away from the camera), Z up.
"""
import bpy, os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector, Euler
import valley
from lib import rgb

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WIDTH = int(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else 1920
FONT = os.environ.get("THUMB_FONT", "")
rng = random.Random(4)
scene = bpy.context.scene
col = scene.collection


def linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


mats = {}


def mat(color, glow=0.0, rough=0.45):
    key = (color, glow, rough)
    if key not in mats:
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        n = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        n.inputs["Base Color"].default_value = (*linear(color), 1)
        n.inputs["Roughness"].default_value = rough
        if glow:
            n.inputs["Emission Color"].default_value = (*linear(color), 1)
            n.inputs["Emission Strength"].default_value = glow
        mats[key] = m
    return mats[key]


def vertex_material():
    m = bpy.data.materials["VC"]
    m.use_nodes = True
    t = m.node_tree
    n = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
    a = t.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    g = t.nodes.new("ShaderNodeGamma")  # the kit stores display colours
    g.inputs[1].default_value = 2.2
    t.links.new(a.outputs[0], g.inputs[0])
    t.links.new(g.outputs[0], n.inputs["Base Color"])
    n.inputs["Roughness"].default_value = 0.6


def box(size, at, color, parent=None, rot=(0, 0, 0), bevel=0.12, glow=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.data.transform(Matrix.Diagonal((*size, 1)))
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = bevel, 4
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.materials.append(mat(color, glow))
    o.location, o.rotation_euler, o.parent = at, Euler([math.radians(r) for r in rot]), parent
    return o


def ball(size, at, color, parent=None, rot=(0, 0, 0), glow=0.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=0.5)
    o = bpy.context.object
    o.data.transform(Matrix.Diagonal((*size, 1)))
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.materials.append(mat(color, glow, 0.25))
    o.location, o.rotation_euler, o.parent = at, Euler([math.radians(r) for r in rot]), parent
    return o


def empty(at, parent=None, rot=(0, 0, 0), scale=1):
    o = bpy.data.objects.new("e", None)
    col.objects.link(o)
    o.location, o.parent, o.scale = at, parent, (scale,) * 3
    o.rotation_euler = Euler([math.radians(r) for r in rot])
    return o


def word(s, at, size, color, rot=(90, 0, 0), outline=None, parent=None):
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.align_x, c.align_y, c.extrude = s, size, "CENTER", "CENTER", 0.05
    if FONT:
        c.font = bpy.data.fonts.load(FONT, check_existing=True)
    o = bpy.data.objects.new("t", c)
    col.objects.link(o)
    o.location, o.rotation_euler, o.parent = at, Euler([math.radians(r) for r in rot]), parent
    c.materials.append(mat(color, 0.35))
    if outline:
        d = c.copy()
        d.materials.clear()
        d.materials.append(mat(outline))
        d.offset = size * 0.05
        e = bpy.data.objects.new("t", d)
        col.objects.link(e)
        e.location = Vector(at) + Vector((0, 0.06, 0))
        e.rotation_euler, e.parent = o.rotation_euler, parent
    return o


BLACK, WHITE = rgb(24, 22, 34), rgb(255, 255, 255)


def person(at, shirt, pants, skin, hair, scale=1, rot=(0, 0, 0), arms=((0, 0), (0, 0)), legs=(0, 0), look=(0, 0), head=(0, 0, 0)):
    """A blocky racer facing the camera (-Y). arms = (swing, out) for left and right."""
    root = empty(at, rot=rot, scale=scale)
    box((2.1, 1.1, 2.1), (0, 0, 3.05), shirt, root)
    box((2.14, 1.14, 0.3), (0, 0, 2.1), BLACK, root, bevel=0.06)
    for side, (swing, out) in zip((-1, 1), arms):
        j = empty((side * 1.45, 0, 3.85), root, (swing, side * -out, 0))
        box((0.95, 1, 1.15), (side * 0.1, 0, -0.3), shirt, j)
        box((0.9, 0.95, 1.2), (side * 0.1, 0, -1.3), skin, j)
    for side, swing in zip((-1, 1), legs):
        j = empty((side * 0.54, 0, 2), root, (swing, 0, 0))
        box((1, 1.02, 1.7), (0, 0, -0.8), pants, j)
        box((1.06, 1.3, 0.5), (0, -0.12, -1.75), WHITE, j)
    h = empty((0, 0, 4.15), root, head)
    box((2.3, 2.1, 2.2), (0, 0, 1.1), skin, h, bevel=0.42)
    # Hair: a cap and a messy fringe
    box((2.5, 2.3, 0.75), (0, 0.08, 2.15), hair, h, bevel=0.3)
    box((2.5, 0.7, 1.7), (0, 0.95, 1.5), hair, h, bevel=0.3)
    for i in range(6):
        box((0.62, 0.6, 0.72), (-1 + i * 0.4, -0.98, 2.1 - 0.12 * (i % 2)), hair, h, rot=(18, (i - 2.5) * 9, 0), bevel=0.16)
    # A scared face
    lx, lz = look
    for side in (-1, 1):
        ball((0.78, 0.34, 0.9), (side * 0.5, -1.0, 1.28), WHITE, h)
        ball((0.36, 0.2, 0.4), (side * 0.5 + lx, -1.14, 1.27 + lz), rgb(40, 110, 220), h)
        ball((0.21, 0.14, 0.24), (side * 0.5 + lx, -1.22, 1.27 + lz), BLACK, h)
        ball((0.1, 0.08, 0.1), (side * 0.5 + lx + 0.07, -1.29, 1.36 + lz), WHITE, h, glow=1)
        box((0.7, 0.2, 0.17), (side * 0.52, -1.12, 1.93), hair, h, rot=(0, side * 17, 0), bevel=0.06)
    ball((1.06, 0.3, 0.82), (0, -0.98, 0.42), rgb(92, 20, 34), h)
    box((0.78, 0.16, 0.2), (0, -1.1, 0.7), WHITE, h, bevel=0.06)
    box((0.62, 0.14, 0.14), (0, -1.09, 0.13), WHITE, h, bevel=0.05)
    ball((0.56, 0.2, 0.3), (0, -1.05, 0.27), rgb(240, 96, 110), h)
    # A drop of sweat
    ball((0.17, 0.14, 0.3), (1.0, -1.06, 1.75), rgb(150, 220, 255), h, rot=(0, -14, 0))
    return root


def kit(name, at, turn, scale=1.0):
    src = bpy.data.objects[name]
    o = src.copy()
    col.objects.link(o)
    o.location, o.rotation_euler, o.scale = at, Euler((0, 0, math.radians(turn))), (scale,) * 3
    return o


vertex_material()
GRASS, EDGE = rgb(104, 196, 40), rgb(150, 226, 60)

# The valley: Meadow close by, Blossom behind it
for side in (-1, 1):
    turn = 90 if side > 0 else -90
    box((70, 260, 10), (side * 72, 110, -4.6), GRASS, bevel=0)
    for i in range(16):
        d = rng.uniform(3, 9)
        box((d, 13, 1.6), (side * (37 + d / 2), 4 + i * 13, 0.9), EDGE, bevel=0.3)
    for i in range(6):
        w = 1 if i < 3 else 3
        kit(f"Cliff{w}", (side * (78 + rng.uniform(-3, 3)), 22 + i * 35, 0), turn, 1.05)
    for i in range(9):
        w = 1 if i < 4 else 3
        kit(f"Tree{w}", (side * rng.uniform(46, 62), 14 + i * 16, 0.4), rng.uniform(0, 360), rng.uniform(1.0, 1.5))
    for i in range(14):
        kit("Clump1", (side * rng.uniform(40, 46), 6 + i * 8, 1.2), rng.uniform(0, 360), 1.4)
kit("Landmark1", (-54, 62, 0), -62, 1.0)
kit("Landmark3", (56, 112, 0), 62, 1.25)
box((76, 300, 1), (0, 120, -13), rgb(48, 176, 240), bevel=0)

# Four answer lanes to four gates
LANES = [rgb(40, 126, 255), rgb(255, 132, 24), rgb(178, 70, 240), rgb(255, 204, 30)]
ANSWERS = ["3", "4", "5", "22"]
GATE = 66
for i, color in enumerate(LANES):
    x = (i - 1.5) * 15
    for k in range(4):
        if i == 2 and k < 2:
            continue  # this one is falling to pieces below
        box((10, 8, 2.4), (x, 16 + k * 11.5, -1.2), color, bevel=0.35)
        box((8.6, 6.8, 8), (x, 16 + k * 11.5, -6), rgb(96, 130, 150), bevel=0.3)
    box((13.6, 12, 2.4), (x, GATE - 5, -1.2), color, bevel=0.35)
    box((13.2, 0.8, 15), (x, GATE, 7), tuple(c * 0.72 for c in color), bevel=0.2)
    box((14.2, 2, 10), (x, GATE, 19.5), color, bevel=0.5)
    word(ANSWERS[i], (x, GATE - 1.2, 19.3), 11, WHITE, outline=BLACK)
box((66, 3, 21), (0, GATE + 1, 36), rgb(30, 24, 74), bevel=0.8)
box((70, 2, 25), (0, GATE + 2.4, 36), rgb(255, 208, 48), bevel=0.8)
word("2 + 2 = ?", (0, GATE - 0.8, 35.6), 19, WHITE, outline=BLACK)
for side in (-1, 1):
    box((5, 5, 50), (side * 34, GATE + 2, 23), rgb(96, 130, 150), bevel=0.5)

# The near ground
box((64, 13, 3), (0, -1.5, -1.5), GRASS, bevel=0.4)

# The wrong lane breaking up, red hot
RED = rgb(255, 44, 40)
for _ in range(15):
    s = rng.uniform(1.2, 3.6)
    at = (rng.uniform(1.5, 16), rng.uniform(9, 22), rng.uniform(-6, 1.6))
    box((s, s * rng.uniform(0.7, 1.2), rng.uniform(0.8, 1.7)), at, RED, rot=[rng.uniform(-50, 50) for _ in range(3)], bevel=0.14, glow=0.18)
light = bpy.data.lights.new("hot", "POINT")
light.energy, light.color, light.shadow_soft_size = 3500, (1, 0.16, 0.08), 3
o = bpy.data.objects.new("hot", light)
o.location = (8, 11, -4)
col.objects.link(o)

# Racers
skin1, skin2, skin3 = rgb(255, 205, 150), rgb(150, 92, 60), rgb(238, 178, 128)
person((-5.0, -2.6, -2.7), rgb(20, 110, 255), rgb(30, 36, 70), skin1, rgb(98, 52, 24), 1.35, rot=(0, 3, 9), arms=((-150, 40), (-158, 46)), legs=(30, -24), look=(0.07, 0), head=(4, -6, 0))
person((6.7, 7.5, -1.2), rgb(255, 214, 30), rgb(36, 90, 70), skin2, rgb(30, 22, 26), 1.5, rot=(14, 20, -12), arms=((-165, 34), (-172, 30)), legs=(-40, 34), look=(-0.06, -0.02), head=(-12, 8, 0))
for x, y, shirt, hair, sk in ((-22.5, 27.5, rgb(255, 80, 150), rgb(240, 190, 60), skin3), (-8, 39, rgb(50, 200, 120), rgb(40, 30, 30), skin2), (22, 28, rgb(255, 255, 255), rgb(170, 60, 30), skin1)):
    person((x, y, 0), shirt, rgb(40, 44, 80), sk, hair, 1.35, arms=((40, 14), (-50, 14)), legs=(-30, 30))

# Puffy clouds
for x, y, z, s in ((-95, 260, 92, 26), (70, 280, 104, 30), (-20, 300, 112, 24), (130, 260, 78, 22)):
    for _ in range(7):
        d = s * rng.uniform(0.6, 1.1)
        ball((d * 1.4, d, d * 0.72), (x + rng.uniform(-1, 1) * s, y, z + rng.uniform(-0.2, 0.25) * s), WHITE, glow=0.35)

for o in list(valley.objs):
    o.hide_render = True
    o.hide_viewport = True

world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
t = world.node_tree
bg = next(n for n in t.nodes if n.type == "BACKGROUND")
coord, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
t.links.new(coord.outputs["Generated"], sep.inputs[0])
t.links.new(sep.outputs["Z"], ramp.inputs[0])
t.links.new(ramp.outputs[0], bg.inputs[0])
ramp.color_ramp.elements[0].color = (*linear(rgb(186, 236, 255)), 1)
ramp.color_ramp.elements[1].color = (*linear(rgb(0, 112, 246)), 1)
ramp.color_ramp.elements[1].position = 0.42
bg.inputs[1].default_value = 0.95
sun = bpy.data.lights.new("sun", "SUN")
sun.energy, sun.angle, sun.color = 4.2, 0.03, (1, 0.95, 0.86)
o = bpy.data.objects.new("sun", sun)
o.rotation_euler = Euler([math.radians(a) for a in (48, 10, -34)])
col.objects.link(o)
fill = bpy.data.lights.new("fill", "AREA")
fill.energy, fill.size = 700, 9
o = bpy.data.objects.new("fill", fill)
o.location = (0, -17, 9)
o.rotation_euler = (Vector((0, 0, 3)) - o.location).to_track_quat("-Z", "Y").to_euler()
col.objects.link(o)

cam = bpy.data.cameras.new("cam")
cam.lens, cam.clip_end = 23, 2000
o = bpy.data.objects.new("cam", cam)
o.location = (0.2, -13.2, 5.6)
o.rotation_euler = (Vector((0.2, 10, 7.6)) - o.location).to_track_quat("-Z", "Y").to_euler()
col.objects.link(o)
scene.camera = o

scene.render.engine = "CYCLES"
scene.cycles.samples = 24 if WIDTH < 1200 else 64
scene.cycles.use_denoising = True
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == kind
        scene.cycles.device = "GPU"
        break
    except Exception:
        pass
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.render.resolution_x, scene.render.resolution_y = WIDTH, WIDTH * 9 // 16
scene.render.filepath = os.path.join(ROOT, "thumbnails", "render.png")
bpy.ops.render.render(write_still=True)
print("RENDERED", scene.cycles.device)
