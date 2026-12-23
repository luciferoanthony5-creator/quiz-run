"""Procedural low-poly modelling helpers for the game's assets.

All coordinates are Roblox studs in Roblox axes (X right, Y up, Z toward the viewer).
Each asset is one mesh with vertex colours, built around its own origin (ground centre).
Run through:  blender --background --python assets/blender/<kit>.py
"""
import bpy, bmesh, math, json, os, random
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "export")
os.makedirs(OUT, exist_ok=True)

# Roblox (x, y, z) -> Blender (x, -z, y)
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


PAL = {
    "rust": rgb(178, 96, 52), "rust_d": rgb(128, 66, 40), "slate": rgb(58, 64, 74),
    "slate_d": rgb(38, 42, 50), "metal": rgb(128, 130, 134), "metal_l": rgb(170, 174, 180),
    "white": rgb(236, 238, 240), "yellow": rgb(245, 196, 40), "cyan": rgb(60, 210, 230),
    "concrete": rgb(150, 150, 146), "concrete_d": rgb(112, 112, 110), "asphalt": rgb(48, 50, 54),
    "black": rgb(24, 25, 28), "green": rgb(88, 200, 110), "red": rgb(220, 84, 72),
    "scrap": rgb(150, 98, 64), "glass": rgb(120, 190, 215), "orange": rgb(255, 140, 40),
    "sand": rgb(196, 140, 96), "rock": rgb(150, 92, 66), "rock_d": rgb(112, 66, 52),
    "wood": rgb(150, 104, 66), "copper": rgb(196, 122, 74), "tint": (1, 1, 1),
    "tint_d": (0.72, 0.72, 0.72), "gold": rgb(255, 200, 60),
}


class Asset:
    def __init__(self, name, seed=1, grime=True):
        self.name = name
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")
        self.rng = random.Random(seed)
        self.grime = grime
        self.meta = {"lights": [], "colliders": [], "points": {}, "solid": False}

    # -- extras recorded in the manifest and built as Parts in Studio --
    def light(self, pos, size, color, shape="Block", glow=0):
        """Neon part. glow > 0 also adds a PointLight with that range."""
        c = PAL[color] if isinstance(color, str) else color
        self.meta["lights"].append({"p": list(pos), "s": list(size), "c": [round(x * 255) for x in c], "shape": shape, "glow": glow})

    def collide(self, pos, size, rot=(0, 0, 0)):
        self.meta["colliders"].append({"p": list(pos), "s": list(size), "r": list(rot)})

    def point(self, name, pos, rot=(0, 0, 0)):
        self.meta["points"][name] = {"p": list(pos), "r": list(rot)}

    def set(self, **kw):
        self.meta.update(kw)
        return self

    # -- internals --
    def _mat(self, pos, rot):
        rx, ry, rz = (math.radians(a) for a in rot)
        r = Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rz, 4, "Z")
        return C @ Matrix.Translation(Vector(pos)) @ r

    def _add(self, verts, faces, color, pos, rot, bevel=0.0, jitter=True):
        m = self._mat(pos, rot)
        bv = [self.bm.verts.new(m @ Vector(v)) for v in verts]
        new = []
        for f in faces:
            try:
                new.append(self.bm.faces.new([bv[i] for i in f]))
            except ValueError:
                pass
        bmesh.ops.recalc_face_normals(self.bm, faces=new)
        if bevel > 0:
            old = set(self.bm.faces) - set(new)
            edges = list({e for f in new for e in f.edges})
            bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
            new = [f for f in self.bm.faces if f not in old]
        if isinstance(color, str):
            color = PAL[color]
        k = self.rng.uniform(0.95, 1.05) if jitter else 1.0
        c = (min(color[0] * k, 1), min(color[1] * k, 1), min(color[2] * k, 1), 1)
        for f in new:
            f.smooth = True
            for l in f.loops:
                l[self.col] = c
        return new

    # -- primitives (pos = centre unless noted) --
    def box(self, pos, size, color, rot=(0, 0, 0), bevel=None):
        x, y, z = size[0] / 2, size[1] / 2, size[2] / 2
        v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
        f = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4)]
        if bevel is None:
            bevel = min(0.18, min(size) * 0.14)
        return self._add(v, f, color, pos, rot, bevel)

    def taper(self, pos, bottom, top, h, color, rot=(0, 0, 0), bevel=0.08, shift=(0, 0)):
        """Rectangular frustum; pos is the centre of the bottom face. bottom/top = (x, z)."""
        bx, bz, tx, tz = bottom[0] / 2, bottom[1] / 2, top[0] / 2, top[1] / 2
        sx, sz = shift
        v = [(-bx, 0, -bz), (bx, 0, -bz), (bx, 0, bz), (-bx, 0, bz),
             (-tx + sx, h, -tz + sz), (tx + sx, h, -tz + sz), (tx + sx, h, tz + sz), (-tx + sx, h, tz + sz)]
        f = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4)]
        return self._add(v, f, color, pos, rot, bevel)

    def lathe(self, pos, profile, color, segs=16, rot=(0, 0, 0), bevel=0.0, cap=True):
        """Revolve [(radius, y), ...] around Y. Open ends with radius > 0 are capped."""
        v, f, rings = [], [], []
        for r, y in profile:
            if r <= 1e-6:
                rings.append([len(v)])
                v.append((0, y, 0))
            else:
                rings.append(list(range(len(v), len(v) + segs)))
                for i in range(segs):
                    a = 2 * math.pi * i / segs
                    v.append((r * math.cos(a), y, r * math.sin(a)))
        for a, b in zip(rings, rings[1:]):
            for i in range(segs):
                j = (i + 1) % segs
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    f.append((a[0], b[i], b[j]))
                elif len(b) == 1:
                    f.append((a[i], a[j], b[0]))
                else:
                    f.append((a[i], a[j], b[j], b[i]))
        if cap and len(rings[0]) > 1:
            f.append(tuple(rings[0]))
        if cap and len(rings[-1]) > 1:
            f.append(tuple(rings[-1]))
        return self._add(v, f, color, pos, rot, bevel)

    def cyl(self, pos, r, h, color, rot=(0, 0, 0), segs=16, r2=None, bevel=None):
        """Cylinder along local Y, centred on pos. r2 = top radius for a frustum."""
        r2 = r if r2 is None else r2
        if bevel is None:
            bevel = min(0.15, min(r, r2, h) * 0.2)
        b = min(bevel, h / 3)
        if b > 0.01:
            prof = [(max(r - b, 0.01), -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (max(r2 - b, 0.01), h / 2)]
        else:
            prof = [(r, -h / 2), (r2, h / 2)]
        return self.lathe(pos, prof, color, segs, rot)

    def ball(self, pos, d, color, segs=12, squash=1.0):
        n = max(4, segs // 2)
        prof = [(0, -d / 2 * squash)] + [
            (d / 2 * math.sin(math.pi * i / n), -d / 2 * math.cos(math.pi * i / n) * squash) for i in range(1, n)
        ] + [(0, d / 2 * squash)]
        return self.lathe(pos, prof, color, segs)

    def beam(self, a, b, t, color, bevel=0.0, t2=None):
        """Square bar between two points."""
        a, b = Vector(a), Vector(b)
        d = b - a
        L = d.length
        z = d.normalized()
        up = Vector((1, 0, 0)) if abs(z.y) > 0.99 else Vector((0, 1, 0))
        x = up.cross(z).normalized()
        y = z.cross(x)
        mid = (a + b) / 2
        w, hh = t / 2, (t2 or t) / 2
        loc = [(-w, -hh, -L / 2), (w, -hh, -L / 2), (w, hh, -L / 2), (-w, hh, -L / 2),
               (-w, -hh, L / 2), (w, -hh, L / 2), (w, hh, L / 2), (-w, hh, L / 2)]
        v = [tuple(mid + x * p[0] + y * p[1] + z * p[2]) for p in loc]
        f = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4)]
        return self._add(v, f, color, (0, 0, 0), (0, 0, 0), bevel)

    def rod(self, a, b, r, color, segs=8):
        """Round bar between two points."""
        a, b = Vector(a), Vector(b)
        d = b - a
        z = d.normalized()
        up = Vector((1, 0, 0)) if abs(z.y) > 0.99 else Vector((0, 1, 0))
        x = up.cross(z).normalized()
        y = z.cross(x)
        v = []
        for end in (a, b):
            for i in range(segs):
                t = 2 * math.pi * i / segs
                v.append(tuple(end + x * (r * math.cos(t)) + y * (r * math.sin(t))))
        f = [(i, (i + 1) % segs, segs + (i + 1) % segs, segs + i) for i in range(segs)]
        f += [tuple(range(segs)), tuple(range(segs, 2 * segs))]
        return self._add(v, f, color, (0, 0, 0), (0, 0, 0))

    def prism(self, pos, poly, depth, color, rot=(0, 0, 0), bevel=0.0):
        """Extrude a 2D polygon [(x, y), ...] along Z, centred on pos in Z."""
        n = len(poly)
        v = [(x, y, -depth / 2) for x, y in poly] + [(x, y, depth / 2) for x, y in poly]
        f = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        return self._add(v, f, color, pos, rot, bevel)

    # -- output --
    def finish(self):
        bm = self.bm
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        if self.grime:  # darken toward the ground
            for f in bm.faces:
                for l in f.loops:
                    h = l.vert.co.z
                    k = 0.8 + 0.2 * min(max(h / 2.5, 0), 1)
                    c = l[self.col]
                    l[self.col] = (c[0] * k, c[1] * k, c[2] * k, 1)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        try:
            me.set_sharp_from_angle(angle=math.radians(38))
        except Exception:
            pass
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = 0
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        mat = bpy.data.materials.get("VC") or bpy.data.materials.new("VC")
        me.materials.append(mat)
        META[self.name] = self.meta
        return ob


META = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def bounds(ob):
    xs = [v.co for v in ob.data.vertices]
    mn = Vector((min(v.x for v in xs), min(v.y for v in xs), min(v.z for v in xs)))
    mx = Vector((max(v.x for v in xs), max(v.y for v in xs), max(v.z for v in xs)))
    return mn, mx


def export(kit, objs, preview=True, cols=6):
    """Write <kit>.fbx, <kit>.json (bounds in Roblox axes) and <kit>.png (contact sheet)."""
    man = {}
    tris = 0
    for ob in objs:
        mn, mx = bounds(ob)
        size = mx - mn
        cen = (mn + mx) / 2
        man[ob.name] = dict(META.get(ob.name, {}))
        man[ob.name].update({"size": [round(size.x, 4), round(size.z, 4), round(size.y, 4)],
                        "center": [round(cen.x, 4), round(cen.z, 4), round(-cen.y, 4)]})
        tris += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    with open(os.path.join(OUT, kit + ".json"), "w") as fh:
        json.dump(man, fh)
    for ob in bpy.data.objects:
        ob.select_set(ob in objs)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, kit + ".fbx"), use_selection=True,
                             global_scale=0.01, apply_unit_scale=True, colors_type="SRGB",
                             mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
                             object_types={"MESH"})
    print(f"KIT {kit}: {len(objs)} objects, {tris} tris")
    if preview:
        render(kit, objs, cols)


def render(kit, objs, cols=6):
    # Lay the assets out in a grid, grouped by base name, and render with vertex colours.
    groups = {}
    for ob in objs:
        groups.setdefault(ob.name.split("__")[0], []).append(ob)
    x = z = 0.0
    row_d = 0.0
    n = 0
    ext = [0, 0, 0, 0]
    for name, obs in groups.items():
        mn = Vector((min(bounds(o)[0].x for o in obs), min(bounds(o)[0].y for o in obs), 0))
        mx = Vector((max(bounds(o)[1].x for o in obs), max(bounds(o)[1].y for o in obs), 0))
        w, d = mx.x - mn.x, mx.y - mn.y
        for o in obs:
            o.location = (x - mn.x, z - mx.y, 0)
        ext[1] = max(ext[1], x + w)
        ext[2] = min(ext[2], z - d)
        x += w + 4
        row_d = max(row_d, d)
        n += 1
        if n % cols == 0:
            x = 0
            z -= row_d + 5
            row_d = 0
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=4000, location=(0, 0, -0.01))
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    sc.collection.objects.link(cam)
    cx, cy = ext[1] / 2, ext[2] / 2
    span = max(ext[1], -ext[2] * 0.9) + 14
    cam_d.ortho_scale = span * 1.05
    cam_d.clip_end = 5000
    direction = Vector((0.55, 1, 0.75)).normalized()
    cam.location = Vector((cx, cy, 3)) + direction * 600
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "VERTEX"
    sh.show_shadows = True
    sh.show_cavity = True
    sh.cavity_type = "BOTH"
    sh.shadow_intensity = 0.4
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 1000
    sc.render.filepath = os.path.join(OUT, kit + ".png")
    bpy.ops.render.render(write_still=True)
    for o in objs:
        o.location = (0, 0, 0)
