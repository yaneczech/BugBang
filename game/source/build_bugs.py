"""Builds every creature and prop of the 3D game.
Blender --background --python game/source/build_bugs.py -- [name ...]

X = forward, Y = side, Z = up. Creatures are split into nodes the game animates:
Body, Head, ElytronL/R, JawL/R, AntennaL/R, WingL/R ... plus one Femur/Tibia/Tarsus
set (pointing along +X from the joint) and Hip_n / Foot_n markers for the leg IK.
"""
import math, random, sys
from pathlib import Path
import bpy
from mathutils import Vector, Matrix, noise

OUT = Path(__file__).resolve().parent.parent / "assets" / "models"
COLORS = {
    "Paint": (0.9, 0.5, 0.05), "Pattern": (0.9, 0.85, 0.7), "Dark": (0.03, 0.03, 0.035),
    "Chitin": (0.16, 0.08, 0.035), "Joint": (0.35, 0.2, 0.1), "Eye": (0.01, 0.01, 0.015),
    "Wing": (0.8, 0.8, 0.7), "Horn": (0.9, 0.5, 0.05), "Belly": (0.4, 0.25, 0.12),
    "Silk": (0.9, 0.8, 0.6), "Metal": (0.3, 0.3, 0.32), "Rust": (0.35, 0.16, 0.07), "CapTop": (0.1, 0.25, 0.45),
    "Flesh": (0.85, 0.78, 0.62), "Gill": (0.55, 0.42, 0.3), "Stone": (0.4, 0.38, 0.35), "Leaf": (0.2, 0.45, 0.1),
    "Shell": (0.9, 0.5, 0.05), "Shield": (0.9, 0.5, 0.05), "Limb": (0.1, 0.1, 0.12),
    "Dung": (0.3, 0.2, 0.1),
    "Bark": (0.25, 0.16, 0.09), "Petal": (0.95, 0.95, 0.9), "DryLeaf": (0.4, 0.22, 0.1),
}

def catmull(points, steps):
    """Interpolates tuples of any size."""
    result = []
    for i in range(len(points) - 1):
        a, b = points[max(0, i - 1)], points[i]
        c, d = points[i + 1], points[min(len(points) - 1, i + 2)]
        for s in range(steps):
            t = s / steps
            result.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - u) * t * t
                          + (-p + 3 * q - 3 * r + u) * t ** 3) for p, q, r, u in zip(a, b, c, d)))
    result.append(tuple(points[-1]))
    return result

class Part:
    def __init__(self, name, pivot=(0, 0, 0), parent=None):
        self.name, self.pivot, self.parent = name, Vector(pivot), parent
        self.v, self.f, self.m, self.uv = [], [], [], {}

    def add(self, verts, faces, mat, uvs=None):
        base = len(self.v)
        self.v += [Vector(p) for p in verts]
        for i, face in enumerate(faces):
            self.f.append([base + k for k in face])
            self.m.append(mat)
            if uvs: self.uv[len(self.f) - 1] = [uvs[k] for k in face]
        return self

    def rings(self, rings, mat, closed=True, cap=True, uvs=None):
        n = len(rings[0]); verts = [p for r in rings for p in r]; faces = []
        for i in range(len(rings) - 1):
            for k in range(n if closed else n - 1):
                o = (k + 1) % n
                faces.append((i * n + k, i * n + o, (i + 1) * n + o, (i + 1) * n + k))
        if cap:
            faces += [tuple(reversed(range(n))), tuple(range(len(verts) - n, len(verts)))]
        return self.add(verts, faces, mat, uvs)

    def loft(self, sections, mat, sides=36, steps=6, power=2.0, ridge=None, uv=None):
        """sections: (x, z, half width, height above, height below)."""
        rings, uvs = [], []
        for x, z, w, up, down in catmull(sections, steps):
            ring = []
            for k in range(sides):
                a = k * math.tau / sides
                c, s = math.cos(a), math.sin(a)
                e = 2.0 / power
                y = math.copysign(abs(c) ** e, c) * max(w, 0.001)
                h = math.copysign(abs(s) ** e, s) * max(up if s > 0 else down, 0.001)
                p = Vector((x, y, z + h))
                if ridge: p = ridge(p, a, x)
                ring.append(p)
                if uv: uvs.append(uv(x, a))
            rings.append(ring)
        return self.rings(rings, mat, uvs=uvs or None)

    def tube(self, points, radii, mat, sides=14, steps=5, flat=1.0, side=None):
        data = catmull([(*p, r) for p, r in zip(points, radii)], steps)
        centers = [Vector(d[:3]) for d in data]
        up = Vector((0, 0, 1)) if side is None else Vector(side)
        rings = []
        for i, c in enumerate(centers):
            t = (centers[min(i + 1, len(centers) - 1)] - centers[max(0, i - 1)]).normalized()
            n = up - t * up.dot(t)
            if n.length < 1e-3: n = Vector((1, 0, 0)) - t * t.x
            n.normalize(); up = n; b = t.cross(n); r = max(data[i][3], 0.0015)
            rings.append([c + b * math.cos(k * math.tau / sides) * r + n * math.sin(k * math.tau / sides) * r * flat
                          for k in range(sides)])
        return self.rings(rings, mat)

    def ball(self, center, scale, mat, seg=20, rows=12, shape=None):
        rings = []
        for i in range(1, rows):
            t = math.pi * i / rows
            rings.append([Vector((math.sin(t) * math.cos(k * math.tau / seg), math.sin(t) * math.sin(k * math.tau / seg), -math.cos(t)))
                          for k in range(seg)])
        if shape: rings = [[shape(p) for p in r] for r in rings]
        s = Vector(scale)
        return self.rings([[Vector(center) + Vector((p.x * s.x, p.y * s.y, p.z * s.z)) for p in r] for r in rings], mat)

    def spike(self, at, tip, r, mat, sides=8):
        return self.tube([at, tuple((Vector(at) + Vector(tip)) / 2), tip], [r, r * 0.62, 0.002], mat, sides, 3)

    def build(self, mats, nodes):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([p - self.pivot for p in self.v], [], self.f)
        used = list(dict.fromkeys(self.m))
        for name in used: mesh.materials.append(mats(name))
        for poly, mat in zip(mesh.polygons, self.m):
            poly.material_index = used.index(mat); poly.use_smooth = True
        if self.uv:
            layer = mesh.uv_layers.new(name="UVMap")
            for poly in mesh.polygons:
                for k, loop in enumerate(poly.loop_indices):
                    layer.data[loop].uv = self.uv[poly.index][k] if poly.index in self.uv else (0, 0)
        mesh.update(); mesh.validate()
        import bmesh
        bm = bmesh.new(); bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(mesh); bm.free()
        mesh.set_sharp_from_angle(angle=math.radians(48))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        parent = nodes.get(self.parent)
        obj.location = self.pivot - (parent["pivot"] if parent else Vector())
        if parent: obj.parent = parent["obj"]
        nodes[self.name] = {"obj": obj, "pivot": self.pivot}

def marker(name, at):
    obj = bpy.data.objects.new(name, None); obj.location = at
    bpy.context.collection.objects.link(obj)

# --- shared anatomy ---------------------------------------------------------

def feet(rows):
    """rows: (hip x, hip y, hip z, foot x, foot y)."""
    index = 0
    for hx, hy, hz, fx, fy in rows:
        for s in (-1, 1):
            marker(f"Hip_{index}", (hx, s * hy, hz)); marker(f"Foot_{index}", (fx, s * fy, 0))
            index += 1

def antenna(parts, base, points, r, mat="Chitin", club=0, parent="Body", bands=None):
    for s, tag in ((-1, "R"), (1, "L")):
        side = lambda p: (p[0], p[1] * s, p[2])
        a = Part("Antenna" + tag, side(base), parent)
        a.tube([side(p) for p in [base] + points], [r * (1 - 0.35 * i / len(points)) for i in range(len(points) + 1)], mat, 8, 4)
        for p in ([base] + points)[1:-1]: a.ball(side(p), (r * 1.4,) * 3, bands or mat, 8, 6)
        tip = Vector(points[-1])
        for i in range(club):
            q = tip + Vector((-i * 0.05, 0, -i * 0.012))
            a.tube([side(q), side(q + Vector((0.03, 0.07, 0.01))), side(q + Vector((0.075, 0.13, 0.015)))], [0.014, 0.028, 0.012], bands or mat, 8, 3)
        parts.append(a)

def elytra(parts, x0, x1, width, height, z, mat, striae=9, depth=0.007):
    """Two shells with their own hinges, so the bug can open them."""
    n_len, n_arc = 34, 40
    for s, tag in ((-1, "R"), (1, "L")):
        e = Part("Elytron" + tag, (x1 - 0.05, s * 0.12, z + height * 0.55), "Body")
        outer, inner = [], []
        for i in range(n_len + 1):
            t = i / n_len
            # t = 0 rear tip, 1 front; blunt shoulders, tapered tail.
            env = (math.sin(min(t / 0.62, 1.0) * math.pi / 2) ** 0.62) * (1.0 - 0.32 * max(0, (t - 0.72) / 0.28) ** 2.2)
            x = x0 + (x1 - x0) * t
            ring_o, ring_i = [], []
            for k in range(n_arc + 1):
                a = math.pi / 2 * (1 - k / n_arc) * 1.0 - 0.22 * (k / n_arc)
                groove = -depth * (0.5 + 0.5 * math.cos(k / n_arc * striae * math.tau)) if 1 < k < n_arc - 2 else 0
                seam = -0.018 * math.exp(-(k / 1.3) ** 2)
                w, h = width * env + groove, height * env + groove + seam
                c, sn = math.cos(a), math.sin(a)
                y = (abs(c) ** 0.92) * math.copysign(1, c) * w
                ring_o.append((x, s * max(y, 0.0) + s * 0.003, z + sn * h))
                ring_i.append((x, s * max(y * 0.93, 0.0) + s * 0.003, z + sn * h * 0.93 - 0.008))
            outer.append(ring_o); inner.append(ring_i)
        e.rings(outer, mat, closed=False, cap=False)
        e.rings(inner, "Dark", closed=False, cap=False)
        rim = [Vector(r[-1]) for r in outer[1::3]]
        e.tube([tuple(p) for p in rim], [0.018] * len(rim), "Dark", 8, 2)
        parts.append(e)
        w = Part("Wing" + tag, (x1 - 0.12, s * 0.12, z + height * 0.5), "Body")
        wing(w, (x1 - 0.12, s * 0.10, z + height * 0.52), (x0 + 0.1, s * 0.22, z + height * 0.5), width * 0.62, s)
        parts.append(w)

def wing(part, root, tip, width, s):
    root, tip = Vector(root), Vector(tip); axis = tip - root; side = Vector((0, s, 0))
    verts, faces, uvs = [], [], []
    n = 12
    for i in range(n + 1):
        t = i / n; w = width * math.sin(math.pi * min(1, 0.12 + t * 0.88) ** 0.72) if i < n else 0.01
        for j in range(5):
            u = j / 4
            verts.append(root + axis * t + side * (w * (u - 0.25)) + Vector((0, 0, 0.02 * math.sin(u * math.pi * 2))))
            uvs.append((t, u))
    for i in range(n):
        for j in range(4):
            faces.append((i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5))
    part.add(verts, faces, "Wing", uvs)

def eyes(part, x, y, z, size, mat="Eye"):
    for s in (-1, 1): part.ball((x, s * y, z), size, mat, 18, 12)

def jaw(parts, tag, s, base, curve, radii, mat, teeth=(), parent="Body", flat=0.75):
    j = Part("Jaw" + tag, (base[0], s * base[1], base[2]), parent)
    pts = [(base[0] + x, s * (base[1] + y), base[2] + z) for x, y, z in curve]
    j.tube(pts, radii, mat, 14, 6, flat)
    for at, length in teeth:
        p = Vector(pts[at]); j.spike(p, p + Vector((length * 0.45, -s * length, 0.01)), radii[at] * 0.62, mat, 8)
    j.ball(pts[0], (radii[0] * 1.25,) * 3, "Joint", 12, 8)
    parts.append(j)

# --- creatures --------------------------------------------------------------

def beetle_body(parts, width=0.5, height=0.44, length=1.2, head=0.27, pron=0.47, paint="Paint", pattern="Pattern"):
    b = Part("Body")
    b.loft([(-length - 0.08, 0.40, 0.03, 0.03, 0.03), (-length + 0.05, 0.40, width * 0.55, 0.12, 0.14), (-0.62, 0.42, width * 0.93, 0.2, 0.25),
            (-0.12, 0.44, width * 0.86, 0.2, 0.24), (0.1, 0.46, width * 0.6, 0.18, 0.2)], "Belly", 28, 5)
    b.ball((-0.02, 0, 0.62), (0.13, 0.10, 0.17), paint, 16, 10)  # scutellum
    def collar(p, a, x):
        edge = 1 + 0.03 * math.exp(-((x - 0.06) / 0.03) ** 2) + 0.03 * math.exp(-((x - 0.62) / 0.03) ** 2)
        return Vector((p.x, p.y * edge, 0.52 + (p.z - 0.52) * edge))
    b.loft([(0.02, 0.52, pron * 0.72, 0.2, 0.17), (0.06, 0.52, pron * 0.93, 0.27, 0.2), (0.2, 0.53, pron, 0.32, 0.22), (0.38, 0.53, pron * 0.95, 0.29, 0.21),
            (0.54, 0.52, pron * 0.76, 0.21, 0.18), (0.63, 0.51, pron * 0.62, 0.15, 0.14), (0.66, 0.51, pron * 0.4, 0.1, 0.1)], paint, 40, 6, 2.25, collar)
    for s in (-1, 1):
        b.ball((0.3, s * pron * 0.72, 0.60), (0.05, 0.028, 0.04), "Dark", 10, 8)
    parts.append(b)
    h = Part("Head", (0.62, 0, 0.5), "Body")
    h.loft([(0.56, 0.5, head * 0.75, 0.12, 0.1), (0.68, 0.5, head, 0.15, 0.12), (0.8, 0.48, head * 0.92, 0.13, 0.11), (0.92, 0.45, head * 0.66, 0.08, 0.08),
            (0.98, 0.44, head * 0.4, 0.04, 0.05)], "Dark", 28, 5, 2.3)
    for s in (-1, 1):
        h.tube([(0.86, s * 0.1, 0.4), (0.96, s * 0.13, 0.33), (1.02, s * 0.1, 0.28)], [0.022, 0.018, 0.008], "Joint", 8, 3)
    parts.append(h)
    elytra(parts, -length - 0.14, 0.05, width, height, 0.44, pattern)
    return b, h

# --- racers: glossy toy-like beetles with a painted livery --------------------
# Livery sheet: elytra unrolled on the left (seam in the middle row), pronotum on
# the right. Image x runs rear to front, image y from the left rim to the right rim.
SPLIT = 1216 / 2048

def shells(parts, x0, x1, width, height, z, dome=False):
    """Wing cases. `dome`: one even bowl that also comes down to the shield in front."""
    n_len, n_arc = 44, 36
    for s, tag in ((-1, "R"), (1, "L")):
        e = Part("Elytron" + tag, (x1 - 0.05, s * 0.12, z + height * 0.7), "Body")
        outer, inner, uvs = [], [], []
        for i in range(n_len + 1):
            t = 0.5 - 0.5 * math.cos(math.pi * i / n_len)
            if t < 0.56:
                q = (0.56 - t) / 0.56
                wide = tall = max(1 - q ** 2.35, 0) ** 0.54
            else:
                q = (t - 0.56) / 0.44
                wide = (1 - 0.10 * q ** 2) * (1 - 0.20 * max(0, (q - 0.9) / 0.1) ** 2)
                tall = (1 - 0.13 * q ** 2) * (1 - 0.16 * max(0, (q - 0.9) / 0.1) ** 2)
            if dome:
                q = (0.52 - t) / 0.52 if t < 0.52 else (t - 0.52) / 0.48
                wide = tall = math.sqrt(max(1 - q ** 2, 0))
                if t >= 0.52: wide, tall = math.sqrt(1 - 0.50 * q ** 2.2), math.sqrt(1 - 0.47 * q ** 2.2)
            x = x0 + (x1 - x0) * t
            ro, ri = [], []
            for k in range(n_arc + 1):
                f = k / n_arc
                a = math.pi / 2 - f * (math.pi / 2 + 0.34)
                c, sn = math.cos(a), math.sin(a)
                seam = 0.026 * math.exp(-(f / 0.022) ** 2)
                lip = 1 + 0.030 * math.exp(-((f - 0.93) / 0.03) ** 2)
                y = max(c, 0) ** (0.96 if dome else 0.86) * width * wide * lip
                h = math.copysign(abs(sn) ** 0.94, sn) * height * tall * (1 if sn > 0 else 0.8) - seam
                ro.append((x, s * (y + 0.004), z + h)); ri.append((x, s * (y * 0.94 + 0.004), z + h * 0.94 - 0.008))
                uvs.append((t * SPLIT, 0.5 + s * 0.5 * f))
            outer.append(ro); inner.append(ri)
        e.rings(outer, "Shell", closed=False, cap=False, uvs=uvs)
        e.rings(inner, "Dark", closed=False, cap=False)
        rim = [Vector(r[-1]) for r in outer[1::3]]
        e.tube([tuple(p) for p in rim], [0.017] * len(rim), "Dark", 8, 2)
        parts.append(e)
        w = Part("Wing" + tag, (x1 - 0.12, s * 0.12, z + height * 0.5), "Body")
        wing(w, (x1 - 0.12, s * 0.10, z + height * 0.52), (x0 + 0.1, s * 0.22, z + height * 0.5), width * 0.62, s)
        parts.append(w)

def shield(b, wide, tall=0.38, long=0.66, power=2.25, hump=None):
    """Helmet-like pronotum with a raised rear lip."""
    def sheet(x, a):
        if a > 1.5 * math.pi: a -= math.tau
        return (SPLIT + (1 - SPLIT) * min(max(x / 0.68, 0), 1), min(max(0.5 - (a - math.pi / 2) / math.pi, 0), 1))
    def shape(p, a, x):
        lip = 1 + 0.035 * math.exp(-((x - 0.055) / 0.028) ** 2)
        q = Vector((p.x - 0.07 * abs(math.cos(a)) ** 3 * max(0, 1 - x / 0.3), p.y * lip, 0.52 + (p.z - 0.52) * lip))
        return hump(q, a, x) if hump else q
    k = long / 0.66
    b.loft([(0.0, 0.52, wide * 0.80, tall * 0.70, 0.17), (0.03, 0.52, wide * 0.95, tall * 0.88, 0.2), (0.14 * k, 0.53, wide, tall, 0.22),
            (0.30 * k, 0.53, wide * 0.95, tall * 0.97, 0.22), (0.45 * k, 0.525, wide * 0.80, tall * 0.80, 0.19), (0.57 * k, 0.515, wide * 0.60, tall * 0.56, 0.15),
            (0.64 * k, 0.51, wide * 0.44, tall * 0.38, 0.12), (0.66 * k, 0.51, wide * 0.30, tall * 0.24, 0.08)], "Shield", 56, 7, power, shape, sheet)

def chassis(parts, width, height, length, wide, tall=0.38, hump=None, neck=0.25, dome=False):
    b = Part("Body")
    b.loft([(-length - 0.04, 0.42, 0.03, 0.03, 0.03), (-length + 0.08, 0.41, width * 0.6, 0.1, 0.14), (-0.62, 0.42, width * 0.9, 0.16, 0.23),
            (-0.12, 0.44, width * 0.84, 0.16, 0.22), (0.1, 0.46, width * 0.6, 0.16, 0.2)], "Belly", 28, 5)
    top = 0.46 + height * (0.76 if dome else 0.86)
    b.loft([(-0.24, top - 0.005, 0.01, 0.012, 0.03), (-0.16, top, 0.055, 0.03, 0.04), (-0.05, top - 0.01, 0.12, 0.034, 0.05), (0.05, top - 0.05, 0.14, 0.03, 0.05)], "Limb", 20, 4)
    shield(b, wide, tall, hump=hump)
    parts.append(b)
    h = Part("Head", (0.62, 0, 0.5), "Body")
    h.loft([(0.54, 0.5, neck * 0.75, 0.13, 0.1), (0.66, 0.5, neck, 0.16, 0.12), (0.8, 0.48, neck * 0.95, 0.14, 0.11), (0.93, 0.45, neck * 0.72, 0.08, 0.08), (0.99, 0.44, neck * 0.42, 0.04, 0.05)], "Limb", 30, 6, 2.5)
    for s in (-1, 1):
        h.tube([(0.88, s * 0.1, 0.4), (0.98, s * 0.13, 0.33), (1.04, s * 0.1, 0.27)], [0.024, 0.02, 0.008], "Joint", 8, 3)
    parts.append(h)
    shells(parts, -length - 0.14, 0.06, width, height, 0.46, dome)
    return b, h

def racer_leg(parts, femur, tibia, tarsus, thick, limb="Limb", spines=3):
    f = Part("Femur")
    f.ball((0.0, 0, 0), (thick * 1.25,) * 3, limb, 16, 10)
    f.tube([(-0.02, 0, 0), (femur * 0.3, 0, thick * 0.3), (femur * 0.7, 0, thick * 0.22), (femur, 0, 0)], [thick * 0.8, thick * 1.5, thick * 1.25, thick * 0.8], limb, 16, 6, 0.78)
    f.ball((femur, 0, 0), (thick * 0.95,) * 3, limb, 14, 9)
    t = Part("Tibia")
    t.tube([(0, 0, 0), (tibia * 0.3, 0, thick * 0.12), (tibia * 0.72, 0, thick * 0.1), (tibia * 0.93, 0, 0), (tibia, 0, 0)],
           [thick * 0.7, thick * 0.72, thick * 1.0, thick * 1.12, thick * 0.6], limb, 16, 6, 0.7)
    for x, size in ((0.42, 1.25), (0.66, 1.7), (0.92, 2.1))[3 - spines:]:
        for s in (-1, 1):
            at = Vector((tibia * x, s * thick * 0.6, 0))
            t.tube([at, at + Vector((thick * 0.35, s * thick * size * 0.45, 0)), at + Vector((thick * 1.0, s * thick * size * 0.72, -thick * 0.1))], [thick * 0.42, thick * 0.26, 0.002], limb, 8, 4)
    r = Part("Tarsus")
    for i in range(5):
        x = tarsus * i * 0.185
        r.tube([(x, 0, 0), (x + tarsus * 0.10, 0, 0), (x + tarsus * 0.17, 0, 0), (x + tarsus * 0.20, 0, 0)], [thick * 0.22, thick * 0.36, thick * 0.46, thick * 0.2], "Dark", 10, 3)
    for s in (-1, 1):
        r.tube([(tarsus * 0.9, 0, 0), (tarsus * 1.04, s * thick * 0.55, thick * 0.2), (tarsus * 1.2, s * thick * 0.8, -thick * 0.1), (tarsus * 1.24, s * thick * 0.7, -thick * 0.5)],
               [thick * 0.26, thick * 0.2, thick * 0.12, 0.002], "Dark", 8, 4)
    parts += [f, t, r]
    marker("Lengths", (femur, tibia, tarsus))

def rhino():
    p = []
    def hump(q, a, x):
        up = max(0, math.sin(a)) ** 6 * math.exp(-((x - 0.30) / 0.17) ** 2)
        return q + Vector((0.05 * up, 0, 0.07 * up))
    b, h = chassis(p, 0.56, 0.47, 1.16, 0.55, 0.40, hump, 0.26)
    eyes(h, 0.77, 0.25, 0.53, (0.075, 0.06, 0.075))
    h.tube([(0.72, 0, 0.54), (0.90, 0, 0.62), (1.08, 0, 0.78), (1.20, 0, 1.02), (1.25, 0, 1.28), (1.25, 0, 1.44)], [0.19, 0.165, 0.125, 0.10, 0.088, 0.10], "Horn", 24, 8, 0.85)
    for s in (-1, 1):
        h.tube([(1.25, s * 0.01, 1.36), (1.25, s * 0.09, 1.50), (1.23, s * 0.21, 1.62), (1.19, s * 0.31, 1.70)], [0.095, 0.088, 0.072, 0.06], "Horn", 16, 6, 0.8)
        h.tube([(1.21, s * 0.27, 1.67), (1.15, s * 0.34, 1.79), (1.09, s * 0.34, 1.92)], [0.066, 0.044, 0.004], "Horn", 12, 5)
        h.tube([(1.21, s * 0.27, 1.67), (1.19, s * 0.42, 1.73), (1.19, s * 0.56, 1.73)], [0.066, 0.042, 0.004], "Horn", 12, 5)
    b.tube([(0.22, 0, 0.76), (0.36, 0, 0.93), (0.50, 0, 1.06), (0.64, 0, 1.13)], [0.21, 0.13, 0.082, 0.068], "Horn", 24, 7, 0.9)
    for s in (-1, 1):
        b.tube([(0.60, s * 0.01, 1.11), (0.69, s * 0.055, 1.16), (0.80, s * 0.125, 1.18)], [0.066, 0.05, 0.004], "Horn", 12, 5)
    antenna(p, (0.86, 0.2, 0.5), [(0.95, 0.33, 0.57), (1.04, 0.42, 0.58), (1.12, 0.46, 0.6)], 0.022, "Dark", 3, "Head", "Joint")
    racer_leg(p, 0.46, 0.5, 0.40, 0.082)
    feet([(0.34, 0.34, 0.4, 0.82, 0.92), (-0.12, 0.36, 0.38, -0.12, 1.10), (-0.5, 0.34, 0.38, -1.06, 0.98)])
    return p

def stag():
    p = []; b, h = chassis(p, 0.50, 0.41, 1.22, 0.50, 0.34, None, 0.30)
    h.loft([(0.58, 0.51, 0.26, 0.14, 0.1), (0.66, 0.52, 0.40, 0.20, 0.13), (0.82, 0.52, 0.45, 0.20, 0.14), (0.95, 0.50, 0.40, 0.14, 0.12), (1.03, 0.48, 0.27, 0.07, 0.08), (1.06, 0.47, 0.15, 0.04, 0.05)], "Paint", 40, 7, 2.9)
    for s in (-1, 1):
        h.tube([(0.68, s * 0.30, 0.68), (0.82, s * 0.36, 0.71), (0.95, s * 0.33, 0.65), (1.03, s * 0.26, 0.56)], [0.03, 0.055, 0.05, 0.02], "Paint", 12, 5)
    eyes(h, 0.86, 0.43, 0.5, (0.08, 0.05, 0.065))
    for s, tag in ((-1, "R"), (1, "L")):
        curve = [(0, 0, 0), (0.17, 0.15, 0.03), (0.42, 0.27, 0.08), (0.70, 0.26, 0.13), (0.94, 0.12, 0.17), (1.08, -0.07, 0.18)]
        radii = [0.13, 0.135, 0.112, 0.085, 0.058, 0.008]
        jaw(p, tag, s, (1.0, 0.20, 0.5), curve, radii, "Horn", [(2, 0.17)], "Head", 0.8)
        track = catmull([(*c, r) for c, r in zip(curve, radii)], 6)
        for i in (17, 19, 21, 23, 25, 27):
            x, y, z, r = track[i]; at = Vector((1.0 + x, s * (0.20 + y - r * 0.6), 0.5 + z))
            p[-1].tube([at, at + Vector((-0.005, -s * 0.05, 0)), at + Vector((0.02, -s * 0.10, 0.005))], [r * 0.55, r * 0.36, 0.002], "Horn", 8, 3)
    antenna(p, (0.98, 0.34, 0.47), [(1.06, 0.54, 0.54), (1.20, 0.68, 0.57), (1.30, 0.71, 0.58)], 0.026, "Limb", 4, "Head", "Limb")
    racer_leg(p, 0.46, 0.52, 0.40, 0.074)
    feet([(0.34, 0.32, 0.4, 0.84, 0.92), (-0.1, 0.34, 0.38, -0.1, 1.10), (-0.5, 0.32, 0.38, -1.10, 0.96)])
    return p

def bombardier():
    p = []; b, h = chassis(p, 0.54, 0.50, 1.02, 0.42, 0.32, None, 0.25)
    eyes(h, 0.79, 0.235, 0.54, (0.085, 0.065, 0.085))
    b.ball((-1.10, 0, 0.42), (0.2, 0.2, 0.13), "Belly")
    b.tube([(-1.16, 0, 0.42), (-1.32, 0, 0.47), (-1.46, 0, 0.55)], [0.14, 0.11, 0.085], "Joint", 18, 5)
    b.tube([(-1.42, 0, 0.525), (-1.48, 0, 0.56), (-1.51, 0, 0.58)], [0.105, 0.115, 0.095], "Dark", 18, 3)
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (0.94, 0.1, 0.45), [(0, 0, 0), (0.12, 0.05, 0), (0.24, -0.05, 0.0)], [0.05, 0.04, 0.004], "Dark", (), "Head")
    antenna(p, (0.88, 0.18, 0.53), [(1.02, 0.34, 0.66), (1.18, 0.47, 0.70), (1.33, 0.55, 0.66)], 0.024, "Joint", 3, "Head", "Dark")
    racer_leg(p, 0.44, 0.48, 0.38, 0.066)
    feet([(0.3, 0.24, 0.42, 0.76, 0.86), (-0.1, 0.32, 0.4, -0.1, 1.04), (-0.46, 0.32, 0.4, -0.98, 0.94)])
    return p

def scout():
    p = []; _, h = chassis(p, 0.43, 0.36, 1.12, 0.35, 0.29, None, 0.27)
    h.loft([(0.55, 0.52, 0.17, 0.13, 0.1), (0.68, 0.53, 0.27, 0.18, 0.12), (0.83, 0.51, 0.25, 0.14, 0.11), (0.98, 0.47, 0.14, 0.06, 0.07)], "Paint", 32, 6, 2.2)
    eyes(h, 0.77, 0.26, 0.57, (0.135, 0.10, 0.125))
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (0.94, 0.13, 0.45), [(0, 0, 0), (0.16, 0.13, 0), (0.36, 0.10, 0), (0.52, -0.1, -0.02)], [0.07, 0.066, 0.046, 0.004], "Horn", [(1, 0.13), (2, 0.13)], "Head")
    antenna(p, (0.88, 0.14, 0.58), [(1.02, 0.3, 0.76), (1.2, 0.46, 0.86), (1.42, 0.6, 0.84), (1.64, 0.7, 0.74)], 0.021, "Dark", 0, "Head", "Joint")
    racer_leg(p, 0.6, 0.70, 0.46, 0.056)
    feet([(0.3, 0.22, 0.46, 0.92, 0.98), (-0.1, 0.28, 0.44, -0.1, 1.18), (-0.48, 0.28, 0.44, -1.18, 1.04)])
    return p

def dung():
    """Broad and low-slung, with a toothed shovel for a face."""
    p = []; b, h = chassis(p, 0.66, 0.50, 0.90, 0.62, 0.42, None, 0.30)
    h.loft([(0.58, 0.50, 0.30, 0.13, 0.10), (0.72, 0.49, 0.44, 0.13, 0.10), (0.92, 0.45, 0.47, 0.085, 0.07), (1.08, 0.41, 0.38, 0.05, 0.045), (1.16, 0.39, 0.24, 0.025, 0.03)], "Paint", 40, 7, 2.6)
    for a in (-62, -37, -12, 12, 37, 62):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        h.tube([(0.80 + 0.30 * c, 0.42 * s, 0.415), (0.80 + 0.43 * c, 0.50 * s, 0.40), (0.80 + 0.53 * c, 0.56 * s, 0.40)], [0.085, 0.062, 0.012], "Horn", 12, 4, 0.5)
    eyes(h, 0.74, 0.40, 0.55, (0.07, 0.055, 0.06))
    antenna(p, (0.86, 0.34, 0.46), [(0.98, 0.50, 0.52), (1.08, 0.60, 0.55)], 0.024, "Dark", 3, "Head", "Joint")
    racer_leg(p, 0.42, 0.46, 0.32, 0.088)
    feet([(0.36, 0.36, 0.4, 0.86, 0.90), (-0.06, 0.40, 0.38, -0.08, 1.12), (-0.42, 0.38, 0.38, -0.94, 1.02)])
    return p

def diver():
    """A flat smooth hull; the feet are oars."""
    p = []; _, h = chassis(p, 0.62, 0.33, 1.20, 0.56, 0.27, None, 0.33)
    h.loft([(0.52, 0.51, 0.36, 0.15, 0.11), (0.68, 0.51, 0.38, 0.16, 0.12), (0.86, 0.48, 0.31, 0.11, 0.10), (0.98, 0.45, 0.17, 0.05, 0.06)], "Paint", 36, 6, 2.2)
    eyes(h, 0.74, 0.34, 0.54, (0.12, 0.085, 0.10))
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (0.95, 0.1, 0.44), [(0, 0, 0), (0.11, 0.06, 0), (0.22, -0.05, 0.0)], [0.055, 0.045, 0.004], "Dark", (), "Head")
    antenna(p, (0.90, 0.22, 0.54), [(1.06, 0.40, 0.66), (1.24, 0.56, 0.70), (1.42, 0.68, 0.66)], 0.019, "Joint", 0, "Head", "Joint")
    racer_leg(p, 0.44, 0.48, 0.44, 0.070, spines=1)
    p[-1].loft([(0.02, 0.0, 0.03, 0.012, 0.012), (0.12, 0.0, 0.10, 0.014, 0.014), (0.30, 0.0, 0.125, 0.012, 0.012), (0.46, 0.0, 0.07, 0.010, 0.010), (0.54, 0.0, 0.01, 0.006, 0.006)], "Limb", 20, 5)
    feet([(0.3, 0.30, 0.4, 0.78, 0.86), (-0.1, 0.34, 0.38, -0.12, 1.12), (-0.5, 0.34, 0.38, -1.06, 1.08)])
    return p

def ladybird():
    p = []; b, h = chassis(p, 0.66, 0.56, 0.90, 0.48, 0.36, None, 0.27, True)
    b.ball((-0.42, 0, 0.44), (0.42, 0.50, 0.46), "Belly", 28, 16)   # no daylight under the high dome
    eyes(h, 0.80, 0.235, 0.55, (0.095, 0.075, 0.095))
    for s in (-1, 1): h.ball((0.90, s * 0.12, 0.53), (0.045, 0.05, 0.03), "Wing", 12, 8)
    antenna(p, (0.92, 0.14, 0.53), [(1.04, 0.26, 0.64), (1.14, 0.34, 0.66)], 0.024, "Dark", 2, "Head", "Joint")
    racer_leg(p, 0.36, 0.38, 0.30, 0.062)
    feet([(0.30, 0.28, 0.40, 0.72, 0.74), (-0.08, 0.38, 0.38, -0.08, 0.98), (-0.40, 0.36, 0.38, -0.82, 0.90)])
    return p

def click():
    """Long and narrow, with the sharp shoulder corners that make it snap."""
    p = []; b, h = chassis(p, 0.40, 0.33, 1.34, 0.41, 0.32, None, 0.24)
    for s in (-1, 1):
        b.tube([(0.16, s * 0.36, 0.50), (0.0, s * 0.41, 0.49), (-0.16, s * 0.47, 0.48), (-0.30, s * 0.52, 0.47)], [0.10, 0.085, 0.05, 0.004], "Horn", 14, 6, 0.8)
    eyes(h, 0.77, 0.225, 0.53, (0.085, 0.06, 0.08))
    antenna(p, (0.90, 0.16, 0.52), [(1.06, 0.32, 0.62), (1.24, 0.46, 0.66), (1.42, 0.56, 0.64), (1.58, 0.62, 0.58)], 0.026, "Dark", 7, "Head", "Dark")
    racer_leg(p, 0.42, 0.44, 0.34, 0.058)
    feet([(0.30, 0.24, 0.42, 0.76, 0.80), (-0.1, 0.26, 0.4, -0.12, 0.98), (-0.52, 0.26, 0.4, -1.04, 0.86)])
    return p

def dungball():
    b = Part("Body"); rng = random.Random(3)
    b.ball((0, 0, 0.5), (0.5, 0.5, 0.5), "Dung", 48, 30, lambda q: q * (1 + 0.07 * noise.noise(q * 2.6) + 0.035 * noise.noise(q * 8.0)))
    for i in range(34):
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized(); t = d.cross(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1)))).normalized()
        l = rng.uniform(0.08, 0.2); c = Vector((0, 0, 0.5)) + d * 0.495
        b.tube([c - t * l, c + d * 0.025, c + t * l * 0.8 + d * rng.uniform(0, 0.07)], [0.012, 0.014, 0.006], "Flesh", 6, 3)
    return [b]

def ant(big=1.0, mandible=1.0):
    p = []; b = Part("Body")
    b.loft([(-0.18, 0.5, 0.04, 0.03, 0.03), (-0.08, 0.53, 0.14, 0.12, 0.1), (0.1, 0.57, 0.17, 0.15, 0.13), (0.3, 0.6, 0.2, 0.19, 0.15), (0.46, 0.58, 0.14, 0.12, 0.11), (0.53, 0.56, 0.06, 0.05, 0.05)], "Paint", 28, 6)
    b.ball((-0.26, 0, 0.53), (0.085, 0.1, 0.14), "Paint", 16, 10)
    b.spike((-0.02, 0.09, 0.62), (-0.14, 0.13, 0.76), 0.03, "Dark"); b.spike((-0.02, -0.09, 0.62), (-0.14, -0.13, 0.76), 0.03, "Dark")
    p.append(b)
    g = Part("Tail", (-0.32, 0, 0.5), "Body")
    def bands(q, a, x):
        k = 1 + 0.035 * math.cos((x + 0.4) * 24)
        return Vector((q.x, q.y * k, 0.5 + (q.z - 0.5) * k))
    g.loft([(-1.26, 0.44, 0.02, 0.02, 0.02), (-1.16, 0.46, 0.14, 0.13, 0.12), (-0.9, 0.5, 0.31, 0.29, 0.25), (-0.62, 0.52, 0.33, 0.31, 0.26), (-0.42, 0.51, 0.2, 0.18, 0.17), (-0.32, 0.5, 0.06, 0.06, 0.06)], "Pattern", 32, 7, 2.0, bands)
    p.append(g)
    h = Part("Head", (0.52, 0, 0.58), "Body")
    k = big
    h.loft([(0.50, 0.6, 0.06, 0.05, 0.05), (0.56, 0.6, 0.23 * k, 0.17 * k, 0.12), (0.72, 0.59, 0.30 * k, 0.21 * k, 0.16), (0.9, 0.55, 0.26 * k, 0.17 * k, 0.15), (1.02, 0.5, 0.17 * k, 0.09, 0.1), (1.06, 0.49, 0.08, 0.04, 0.05)], "Paint", 32, 6, 2.3)
    eyes(h, 0.78, 0.275 * k, 0.65, (0.06, 0.04, 0.06))
    p.append(h)
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (1.0, 0.13 * k, 0.46), [(0, 0, 0), (0.13 * mandible, 0.11, -0.01), (0.27 * mandible, 0.08, -0.02), (0.37 * mandible, -0.1, -0.03)], [0.055 * k, 0.062 * k, 0.05 * k, 0.005], "Dark", [(1, 0.09), (2, 0.1)], "Head")
    antenna(p, (0.93, 0.13, 0.66), [(1.04, 0.3, 0.86), (1.12, 0.4, 0.96), (1.32, 0.45, 0.86), (1.5, 0.46, 0.74)], 0.024, "Chitin", 0, "Head", "Joint")
    racer_leg(p, 0.5, 0.52, 0.36, 0.05, "Chitin", 3)
    feet([(0.34, 0.12, 0.48, 0.72, 0.76), (0.14, 0.13, 0.46, 0.08, 0.96), (-0.06, 0.12, 0.45, -0.64, 0.86)])
    return p

def stinkbug():
    p = []; b = Part("Body")
    b.loft([(-0.95, 0.42, 0.03, 0.03, 0.03), (-0.85, 0.42, 0.26, 0.07, 0.1), (-0.5, 0.43, 0.5, 0.13, 0.18), (-0.05, 0.45, 0.56, 0.17, 0.2), (0.16, 0.47, 0.6, 0.2, 0.2), (0.28, 0.48, 0.7, 0.18, 0.15), (0.36, 0.48, 0.55, 0.17, 0.14), (0.55, 0.46, 0.3, 0.11, 0.11), (0.62, 0.46, 0.14, 0.06, 0.06)], "Pattern", 44, 6, 1.7)
    for s in (-1, 1): b.spike((0.26, s * 0.6, 0.5), (0.36, s * 0.86, 0.54), 0.075, "Paint", 10)
    # scutellum shield
    verts, faces = [], []
    n = 14
    for i in range(n + 1):
        t = i / n; w = 0.33 * (1 - t ** 1.5) + 0.02
        for j in range(9):
            u = j / 4 - 1
            verts.append((0.18 - t * 0.78, u * w, 0.655 - 0.10 * t ** 1.8 - 0.05 * u * u + (0.0 if abs(u) < 0.95 else -0.05)))
    for i in range(n):
        for j in range(8): faces.append((i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j))
    b.add(verts, faces, "Paint")
    p.append(b)
    h = Part("Head", (0.6, 0, 0.46), "Body")
    h.loft([(0.55, 0.46, 0.16, 0.08, 0.08), (0.68, 0.45, 0.19, 0.09, 0.09), (0.84, 0.43, 0.12, 0.05, 0.07), (0.92, 0.42, 0.05, 0.02, 0.03)], "Paint", 24, 5, 2.3)
    eyes(h, 0.66, 0.19, 0.48, (0.06, 0.055, 0.06))
    h.tube([(0.86, 0, 0.40), (0.98, 0, 0.36), (1.12, 0, 0.36)], [0.05, 0.04, 0.032], "Dark", 12, 4)
    p.append(h)
    antenna(p, (0.82, 0.1, 0.46), [(0.98, 0.26, 0.6), (1.14, 0.4, 0.68), (1.3, 0.52, 0.66), (1.46, 0.6, 0.58)], 0.022, "Dark", 0, "Head", "Paint")
    racer_leg(p, 0.42, 0.46, 0.32, 0.052, "Joint", 2)
    feet([(0.3, 0.26, 0.4, 0.66, 0.86), (0.02, 0.3, 0.38, -0.02, 1.0), (-0.28, 0.3, 0.38, -0.76, 0.88)])
    return p

def wasp():
    p = []; b = Part("Body")
    b.loft([(-0.16, 0.62, 0.03, 0.03, 0.03), (-0.08, 0.64, 0.17, 0.16, 0.16), (0.12, 0.66, 0.24, 0.23, 0.22), (0.32, 0.65, 0.22, 0.2, 0.2), (0.45, 0.62, 0.1, 0.09, 0.1), (0.5, 0.61, 0.05, 0.05, 0.05)], "Dark", 28, 6)
    for s in (-1, 1): b.ball((0.18, s * 0.19, 0.76), (0.1, 0.05, 0.05), "Paint", 12, 8)
    b.ball((-0.04, 0, 0.8), (0.07, 0.11, 0.04), "Paint", 12, 8)
    p.append(b)
    t = Part("Tail", (-0.2, 0, 0.6), "Body")
    def seg(q, a, x):
        k = 1 + 0.03 * math.cos((x + 0.3) * 30)
        return Vector((q.x, q.y * k, q.z))
    t.loft([(-1.28, 0.32, 0.015, 0.015, 0.015), (-1.18, 0.36, 0.09, 0.08, 0.08), (-0.92, 0.46, 0.22, 0.2, 0.2), (-0.6, 0.57, 0.28, 0.25, 0.26), (-0.36, 0.62, 0.2, 0.16, 0.18), (-0.24, 0.62, 0.05, 0.05, 0.05), (-0.12, 0.62, 0.035, 0.035, 0.035)], "Pattern", 32, 7, 2.0, seg)
    t.tube([(-1.24, 0, 0.33), (-1.38, 0, 0.26), (-1.5, 0, 0.16)], [0.03, 0.02, 0.002], "Dark", 8, 4)
    p.append(t)
    h = Part("Head", (0.48, 0, 0.62), "Body")
    h.loft([(0.46, 0.62, 0.08, 0.07, 0.07), (0.54, 0.62, 0.24, 0.17, 0.17), (0.66, 0.6, 0.24, 0.16, 0.2), (0.77, 0.57, 0.13, 0.08, 0.16), (0.8, 0.55, 0.05, 0.04, 0.1)], "Paint", 28, 5)
    eyes(h, 0.62, 0.2, 0.63, (0.085, 0.07, 0.14))
    p.append(h)
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (0.74, 0.09, 0.44), [(0, 0, 0), (0.08, 0.03, -0.05), (0.14, -0.06, -0.09)], [0.04, 0.035, 0.005], "Dark", (), "Head")
        w = Part("Wing" + tag, (0.12, s * 0.16, 0.84), "Body")
        wing(w, (0.12, s * 0.16, 0.84), (-1.0, s * 1.0, 0.98), 0.36, s)
        wing(w, (0.0, s * 0.16, 0.82), (-0.78, s * 0.62, 0.88), 0.26, s)
        p.append(w)
    antenna(p, (0.74, 0.08, 0.72), [(0.86, 0.2, 0.88), (1.02, 0.3, 0.92), (1.2, 0.36, 0.84)], 0.024, "Dark", 0, "Head", "Paint")
    racer_leg(p, 0.36, 0.4, 0.3, 0.038, "Paint", 2)
    feet([(0.28, 0.12, 0.5, 0.5, 0.5), (0.12, 0.14, 0.48, 0.0, 0.62), (-0.02, 0.12, 0.48, -0.55, 0.52)])
    return p

def tick():
    p = []; b = Part("Body")
    def lumps(q):
        n = noise.noise(q * 2.4) * 0.07
        return q * (1 + n) * Vector((1, 1, 1)).x
    b.ball((-0.2, 0, 0.6), (0.62, 0.55, 0.46), "Pattern", 36, 22, lumps)
    b.loft([(0.05, 0.6, 0.12, 0.1, 0.05), (0.14, 0.56, 0.3, 0.17, 0.12), (0.3, 0.5, 0.26, 0.12, 0.12), (0.42, 0.46, 0.12, 0.06, 0.07)], "Paint", 24, 5)
    p.append(b)
    h = Part("Head", (0.42, 0, 0.45), "Body")
    h.ball((0.46, 0, 0.45), (0.12, 0.13, 0.08), "Dark", 16, 10)
    for s in (-1, 1): h.tube([(0.5, s * 0.06, 0.45), (0.62, s * 0.08, 0.44), (0.74, s * 0.05, 0.4)], [0.04, 0.045, 0.025], "Dark", 10, 4)
    h.tube([(0.5, 0, 0.44), (0.66, 0, 0.41), (0.8, 0, 0.36)], [0.035, 0.03, 0.01], "Joint", 10, 4)
    p.append(h)
    racer_leg(p, 0.36, 0.38, 0.24, 0.05, "Chitin", 2)
    feet([(0.28, 0.2, 0.42, 0.72, 0.56), (0.12, 0.24, 0.4, 0.3, 0.84), (-0.06, 0.26, 0.4, -0.24, 0.9), (-0.24, 0.24, 0.4, -0.76, 0.76)])
    return p

def pillbug():
    p = []; b = Part("Body")
    n = 10
    for i in range(n):
        t = i / (n - 1); x = 0.62 - t * 1.3
        env = math.sin(math.pi * (0.16 + t * 0.70)) ** 0.7
        w, h = 0.5 * env, 0.46 * env
        rings = []
        for dx, k in ((0.075, 0.90), (0.06, 0.96), (0.0, 1.0), (-0.08, 1.02), (-0.105, 0.985), (-0.10, 0.92)):
            rings.append([(x + dx - 0.045 * (1 - math.sin(a)), math.cos(a) * w * k, 0.26 + math.sin(a) * h * k)
                          for a in [math.pi * j / 26 * 1.16 - 0.25 for j in range(27)]])
        b.rings(rings, "Pattern" if i % 1 == 0 else "Paint", closed=False, cap=False)
    b.loft([(-0.7, 0.24, 0.1, 0.1, 0.05), (-0.4, 0.26, 0.36, 0.25, 0.08), (0.3, 0.26, 0.36, 0.25, 0.08), (0.62, 0.26, 0.14, 0.12, 0.06)], "Belly", 24, 4)
    p.append(b)
    h = Part("Head", (0.62, 0, 0.32), "Body")
    h.loft([(0.6, 0.34, 0.22, 0.13, 0.12), (0.7, 0.32, 0.24, 0.13, 0.12), (0.8, 0.29, 0.14, 0.06, 0.08)], "Paint", 24, 5)
    eyes(h, 0.7, 0.21, 0.38, (0.05, 0.04, 0.05)); p.append(h)
    antenna(p, (0.78, 0.12, 0.34), [(0.92, 0.24, 0.44), (1.06, 0.34, 0.36), (1.18, 0.38, 0.22)], 0.026, "Chitin", 0, "Head", "Joint")
    ball = Part("Ball", (0, 0, 0.5))
    for i in range(12):
        a0 = i * math.tau / 12; rings = []
        for da, k in ((0.0, 0.95), (0.05, 1.0), (0.42, 1.03), (0.56, 1.02), (0.57, 0.94)):
            a = a0 + da
            rings.append([(math.cos(a) * math.sin(u) * 0.5 * k, math.cos(u) * 0.44 * k, 0.5 + math.sin(a) * math.sin(u) * 0.5 * k) for u in [math.pi * j / 18 for j in range(1, 18)]])
        ball.rings(rings, "Pattern", closed=False, cap=False)
    ball.ball((0, 0, 0.5), (0.46, 0.42, 0.46), "Belly"); p.append(ball)
    racer_leg(p, 0.2, 0.22, 0.12, 0.034, "Joint", 1)
    feet([(0.42 - i * 0.22, 0.26, 0.22, 0.5 - i * 0.25, 0.56) for i in range(5)])
    return p

def mantis():
    p = []; b = Part("Body")
    b.loft([(-1.55, 0.62, 0.03, 0.03, 0.03), (-1.4, 0.64, 0.14, 0.1, 0.12), (-1.0, 0.68, 0.26, 0.2, 0.22), (-0.6, 0.72, 0.28, 0.22, 0.24), (-0.25, 0.76, 0.2, 0.17, 0.18), (-0.05, 0.8, 0.14, 0.13, 0.14)], "Belly", 28, 6)
    b.tube([(-0.12, 0, 0.8), (0.12, 0, 0.96), (0.38, 0, 1.28), (0.55, 0, 1.6), (0.62, 0, 1.78)], [0.15, 0.12, 0.1, 0.13, 0.07], "Paint", 20, 7)
    for i in range(6):
        t = i / 5; b.spike((0.06 + 0.42 * t, 0.08, 1.0 + 0.5 * t), (0.0 + 0.42 * t, 0.17, 1.07 + 0.5 * t), 0.02, "Dark"); b.spike((0.06 + 0.42 * t, -0.08, 1.0 + 0.5 * t), (0.0 + 0.42 * t, -0.17, 1.07 + 0.5 * t), 0.02, "Dark")
    p.append(b)
    elytra(p, -1.72, -0.1, 0.27, 0.24, 0.72, "Pattern", 5, 0.006)
    h = Part("Head", (0.62, 0, 1.78), "Body")
    h.loft([(0.55, 1.86, 0.1, 0.09, 0.08), (0.64, 1.86, 0.27, 0.12, 0.11), (0.74, 1.83, 0.24, 0.12, 0.17), (0.82, 1.76, 0.1, 0.07, 0.15), (0.86, 1.71, 0.04, 0.03, 0.08)], "Paint", 28, 5)
    eyes(h, 0.66, 0.27, 1.92, (0.105, 0.09, 0.13)); p.append(h)
    for s, tag in ((-1, "R"), (1, "L")):
        jaw(p, tag, s, (0.82, 0.05, 1.63), [(0, 0, 0), (0.06, 0.03, -0.06), (0.09, -0.04, -0.12)], [0.035, 0.03, 0.004], "Dark", (), "Head")
    antenna(p, (0.74, 0.07, 1.95), [(0.86, 0.15, 2.18), (1.05, 0.25, 2.34), (1.32, 0.34, 2.4)], 0.018, "Dark", 0, "Head")
    for s, tag in ((-1, "R"), (1, "L")):
        a = Part("Arm" + tag, (0.52, s * 0.13, 1.5), "Body")
        a.tube([(0.52, s * 0.13, 1.5), (0.66, s * 0.24, 1.3), (0.8, s * 0.27, 1.08)], [0.08, 0.075, 0.07], "Paint", 14, 5)
        a.tube([(0.8, s * 0.27, 1.08), (0.98, s * 0.28, 1.3), (1.16, s * 0.27, 1.6), (1.22, s * 0.26, 1.74)], [0.08, 0.125, 0.09, 0.06], "Pattern", 16, 6, 0.6, (0, 1, 0))
        for i in range(6):
            t = i / 5; a.spike((1.0 + 0.2 * t, s * 0.24, 1.22 + 0.42 * t), (1.14 + 0.2 * t, s * 0.23, 1.16 + 0.42 * t), 0.03, "Dark")
        p.append(a)
        k = Part("Scythe" + tag, (1.22, s * 0.26, 1.74), "Arm" + tag)
        k.tube([(1.22, s * 0.26, 1.74), (1.36, s * 0.26, 1.6), (1.42, s * 0.25, 1.36), (1.40, s * 0.24, 1.12), (1.28, s * 0.24, 0.94)], [0.055, 0.06, 0.05, 0.036, 0.004], "Horn", 12, 6, 0.55, (0, 1, 0))
        for i in range(5):
            t = i / 4; k.spike((1.38 + 0.02 * t, s * 0.25, 1.52 - 0.4 * t), (1.25 + 0.02 * t, s * 0.245, 1.46 - 0.4 * t), 0.022, "Dark")
        p.append(k)
    racer_leg(p, 0.78, 0.86, 0.36, 0.05, "Paint", 3)
    feet([(0.0, 0.12, 0.8, 0.62, 0.95), (-0.24, 0.14, 0.74, -0.9, 1.05)])
    return p

# --- props ------------------------------------------------------------------

def cocoon():
    b = Part("Body")
    def spun(q, a, x):
        k = 1 + 0.035 * math.sin(x * 34 + math.sin(a * 3) * 1.4) + 0.05 * noise.noise(q * 5)
        return Vector((q.x, q.y * k, q.z * k))
    rings = []
    for z, r in catmull([(0.0, 0.2), (0.12, 0.34), (0.45, 0.42), (0.85, 0.37), (1.12, 0.22), (1.25, 0.08), (1.28, 0.01)], 7):
        rings.append([Vector((math.cos(a) * r * (1 + 0.03 * math.sin(z * 42 + 2 * math.sin(a * 3)) + 0.02 * math.sin(a * 9)),
                              math.sin(a) * r * (1 + 0.03 * math.sin(z * 42 + 2 * math.sin(a * 3)) + 0.02 * math.sin(a * 9)), z))
                      for a in [k * math.tau / 40 for k in range(40)]])
    b.rings(rings, "Silk")
    rng = random.Random(3)
    for i in range(9):
        a = i * math.tau / 9 + rng.random() * 0.3; z = rng.uniform(0.5, 1.05); d = Vector((math.cos(a), math.sin(a), 0))
        b.tube([d * 0.3 + Vector((0, 0, z)), d * 0.52 + Vector((0, 0, z * 0.45)), d * rng.uniform(0.7, 0.85) + Vector((0, 0, 0.0))], [0.016, 0.011, 0.02], "Silk", 6, 5)
    return [b]

def puffball():
    b = Part("Body")
    def lump(q): return q * (1 + 0.05 * noise.noise(q * 3 + Vector((3, 1, 2))))
    b.ball((0, 0, 0.62), (0.5, 0.5, 0.44), "Flesh", 40, 24, lump)
    b.tube([(0, 0, 0), (0, 0, 0.12), (0, 0, 0.32)], [0.26, 0.2, 0.3], "Gill", 24, 5)
    rng = random.Random(7)
    for i in range(70):
        z = rng.uniform(-0.15, 0.97); a = rng.random() * math.tau; r = math.sqrt(1 - z * z)
        q = Vector((math.cos(a) * r, math.sin(a) * r, z)); at = Vector((q.x * 0.5, q.y * 0.5, 0.62 + q.z * 0.44))
        b.spike(at, at + q * rng.uniform(0.03, 0.06), 0.032, "Gill", 6)
    b.tube([(0, 0, 1.03), (0, 0, 1.07), (0, 0, 1.09)], [0.07, 0.075, 0.05], "Gill", 14, 3)
    return [b]

def cap():
    b = Part("Body"); n = 21 * 6; profile = [(0.0, 0.265), (0.3, 0.262), (0.5, 0.25), (0.585, 0.215), (0.63, 0.13), (0.70, 0.0)]
    rings, uvs = [], []
    for i, (r, z) in enumerate(profile):
        for k in range(n):
            a = k * math.tau / n; wave = 0.5 + 0.5 * math.cos(a * 21)
            q = r * (1 + (0.075 * wave if i >= 4 else 0.02 * wave if i == 3 else 0))
            rings.append((math.cos(a) * max(q, 0.002), math.sin(a) * max(q, 0.002), z))
            uvs.append((0.5 + math.cos(a) * r / 0.70 * 0.46, 0.5 + math.sin(a) * r / 0.70 * 0.46))
    faces = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(profile) - 1) for k in range(n)]
    b.add(rings, faces, "CapTop", uvs)
    b.add([(x * 0.965, y * 0.965, z - 0.02) for x, y, z in rings], faces, "Metal", uvs)
    return [b]

def nail():
    b = Part("Body")
    b.tube([(0, 0, -0.1), (0.02, 0, 0.5), (0.07, 0.01, 1.1), (0.16, 0.02, 1.62)], [0.10, 0.105, 0.105, 0.115], "Rust", 16, 6)
    axis = Vector((0.17, 0.02, 1.0)).normalized(); top = Vector((0.16, 0.02, 1.60))
    b.tube([top, top + axis * 0.03, top + axis * 0.10, top + axis * 0.13], [0.16, 0.29, 0.29, 0.24], "Rust", 24, 2)
    for i in range(5): b.tube([(0.035 + 0.01 * i, 0, 1.06 + i * 0.07), (0.04 + 0.01 * i, 0, 1.075 + i * 0.07), (0.045 + 0.01 * i, 0, 1.09 + i * 0.07)], [0.10, 0.128, 0.10], "Rust", 16, 2)
    return [b]

def rock(seed=0, squash=0.8, size=0.62):
    b = Part("Body")
    off = Vector((seed * 3.1, seed * 1.7, seed * 0.9))
    def shape(q):
        d = 1 + 0.32 * noise.noise(q * 1.1 + off) + 0.12 * noise.noise(q * 3.1 + off) + 0.04 * noise.noise(q * 8 + off)
        return q * d
    b.ball((0, 0, size * squash * 0.62), (size, size * 0.86, size * squash), "Stone", 40, 26, shape)
    return [b]

def blade(part, at, height, lean, width, mat, yaw, bend=1.0):
    n = 9; d = Vector((math.cos(yaw), math.sin(yaw), 0)); s = Vector((-d.y, d.x, 0)); verts, faces, uvs = [], [], []
    for i in range(n + 1):
        t = i / n; c = Vector(at) + d * lean * t ** (1 + bend) + Vector((0, 0, height * (t - 0.22 * bend * t ** 3)))
        w = width * (1 - t ** 2.2) * (0.55 + 0.45 * min(1, t * 4))
        for u in (-1, 0, 1): verts.append(c + s * w * u - d * (0.25 * w if u == 0 else 0)); uvs.append((u * 0.5 + 0.5, t))
    for i in range(n):
        for j in range(2): faces.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    part.add(verts, faces, mat, uvs)

def grass(seed=1, count=16, height=1.2):
    b = Part("Body"); rng = random.Random(seed)
    for _ in range(count):
        a = rng.random() * math.tau; r = rng.random() ** 0.5 * 0.3
        blade(b, (math.cos(a) * r, math.sin(a) * r, -0.05), height * rng.uniform(0.45, 1.1), rng.uniform(0.15, 0.7) * height * 0.6, 0.035 + 0.016 * height * rng.random(), "Leaf", a + rng.uniform(-0.8, 0.8), rng.uniform(0.4, 1.4))
    return [b]

def clover(seed=1, stems=6):
    b = Part("Body"); rng = random.Random(seed)
    for _ in range(stems):
        a = rng.random() * math.tau; r = rng.uniform(0.05, 0.35); h = rng.uniform(0.35, 0.9)
        root = Vector((math.cos(a) * r * 0.4, math.sin(a) * r * 0.4, 0)); top = Vector((math.cos(a) * r * 1.6, math.sin(a) * r * 1.6, h))
        b.tube([root, (root + top) / 2 + Vector((0, 0, h * 0.12)), top], [0.018, 0.015, 0.012], "Leaf", 6, 4)
        size = rng.uniform(0.17, 0.27); spin = rng.random() * 2
        for k in range(3):
            y = spin + k * math.tau / 3; d = Vector((math.cos(y), math.sin(y), 0)); s = Vector((-d.y, d.x, 0)); verts = []; uvs = []; faces = []
            for i in range(7):
                t = i / 6; w = size * 0.62 * math.sin(math.pi * (0.06 + 0.80 * t)) ** 0.8; notch = -0.10 * size if i == 6 else 0
                for u in (-1, -0.5, 0, 0.5, 1):
                    verts.append(top + d * (size * t + (notch if u == 0 else 0)) + s * w * u + Vector((0, 0, 0.05 * abs(u) * size * 4 - 0.12 * size * t * t))); uvs.append((u * 0.5 + 0.5, t))
            for i in range(6):
                for j in range(4): faces.append((i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5))
            b.add(verts, faces, "Leaf", uvs)
    return [b]

def dryleaf():
    b = Part("Body"); n = 20; verts, uvs, faces = [], [], []
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n, j / n; x, y = (u - 0.5) * 2.6, (v - 0.5) * 2.6
            z = 0.10 + 0.13 * (x * x) * 0.5 + 0.17 * abs(y) ** 1.5 + 0.06 * math.sin(x * 3 + y * 2)
            verts.append((x, y, z)); uvs.append((u, v))
    for i in range(n):
        for j in range(n): faces.append((i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1))
    b.add(verts, faces, "DryLeaf", uvs); return [b]

def mushroom(seed=0):
    b = Part("Body"); rng = random.Random(seed)
    for i in range(3):
        a = i * 2.2 + seed; r = 0.0 if i == 0 else 0.3; h = (0.95, 0.6, 0.42)[i]; q = Vector((math.cos(a) * r, math.sin(a) * r, 0)); top = q + Vector((math.cos(a) * 0.1, math.sin(a) * 0.1, h))
        b.tube([q, (q + top) / 2 + Vector((0.03, 0, 0)), top], [0.075, 0.055, 0.05], "Flesh", 12, 5); w = h * 0.38
        rings = []
        for rr, z in catmull([(0.10, -0.05), (0.98, -0.06), (1.0, 0.02), (0.82, 0.28), (0.45, 0.5), (0.02, 0.56)], 5):
            rings.append([top + Vector((math.cos(k * math.tau / 24) * rr * w, math.sin(k * math.tau / 24) * rr * w, z * w)) for k in range(24)])
        b.rings(rings, "Rust")
    return [b]

def twig():
    b = Part("Body")
    b.tube([(-1.9, 0.1, 0.12), (-0.9, -0.05, 0.16), (0.1, 0.08, 0.15), (1.0, -0.02, 0.2), (1.9, 0.16, 0.18)], [0.13, 0.14, 0.12, 0.105, 0.08], "Bark", 12, 6)
    b.tube([(0.1, 0.08, 0.16), (0.5, 0.42, 0.3), (0.72, 0.9, 0.38)], [0.07, 0.055, 0.035], "Bark", 10, 5)
    return [b]

def daisy():
    b = Part("Body"); top = Vector((0.18, 0.05, 2.3))
    b.tube([(0, 0, 0), (0.1, 0, 1.2), top], [0.05, 0.042, 0.04], "Leaf", 10, 6)
    for ring, (count, size, tilt) in enumerate([(17, 0.72, 0.02), (15, 0.62, 0.12)]):
        for k in range(count):
            y = k * math.tau / count + ring * 0.2; d = Vector((math.cos(y), math.sin(y), 0)); s = Vector((-d.y, d.x, 0)); verts, uvs, faces = [], [], []
            for i in range(7):
                t = i / 6; w = 0.075 * math.sin(math.pi * (0.12 + 0.78 * t)) ** 0.7
                for u in (-1, 0, 1): verts.append(top + d * (0.14 + size * t) + s * w * u + Vector((0, 0, tilt + 0.05 - 0.16 * t * t - (0.015 if u == 0 else 0)))); uvs.append((u * 0.5 + 0.5, t))
            for i in range(6):
                for j in range(2): faces.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
            b.add(verts, faces, "Petal", uvs)
    b.ball(top + Vector((0, 0, 0.06)), (0.23, 0.23, 0.12), "Paint", 24, 12); return [b]

MODELS = {
    "rhino": rhino, "stag": stag, "bombardier": bombardier, "scout": scout,
    "dung": dung, "diver": diver, "ladybird": ladybird, "click": click, "ball": dungball,
    "ant": ant, "soldier": lambda: ant(1.32, 1.7), "stinkbug": stinkbug, "wasp": wasp, "tick": tick, "pillbug": pillbug, "mantis": mantis,
    "cocoon": cocoon, "puffball": puffball, "cap": cap, "nail": nail, "rock": lambda: rock(1), "rock_b": lambda: rock(4, 0.6), "pebble": lambda: rock(9, 0.7, 0.3),
    "grass": lambda: grass(1), "grass_tall": lambda: grass(5, 20, 3.4), "clover": lambda: clover(2), "clover_b": lambda: clover(8, 9),
    "dryleaf": dryleaf, "mushroom": mushroom, "twig": twig, "daisy": daisy,
}

wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, make in MODELS.items():
    if wanted and name not in wanted: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cache = {}
    def mats(key):
        if key not in cache:
            m = bpy.data.materials.new(key); m.use_nodes = True
            node = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            node.inputs["Base Color"].default_value = (*COLORS[key], 1)
            cache[key] = m
        return cache[key]
    nodes = {}
    for part in make(): part.build(mats, nodes)
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True)
    print("BUILT", name, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"))
