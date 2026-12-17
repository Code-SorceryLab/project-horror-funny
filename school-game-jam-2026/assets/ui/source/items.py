# Model and render each icon subject as simple low-poly geometry. Output: <out>/<name>.png, 512x512 RGBA.
# Run: Blender -b --factory-startup --python-exit-code 1 --python items.py -- <out_dir> <tex_dir> [name,name]
import bpy, bmesh, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
OUT, TEX = argv[0], argv[1]
ONLY = argv[2].split(',') if len(argv) > 2 else None
os.makedirs(OUT, exist_ok=True)
EL = math.radians(18)                      # camera elevation
R = math.radians


def lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


_mats = {}


def M(hexc, rough=0.55, metal=0.0, emit=0.0, tex=None):
    key = (hexc, rough, metal, emit, tex)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new('m%d' % len(_mats))
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    b = nt.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value = (*lin(hexc), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if tex:
        t = nt.nodes.new('ShaderNodeTexImage')
        t.image = bpy.data.images.load(os.path.join(TEX, tex), check_existing=True)
        nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
        if emit:
            nt.links.new(t.outputs['Color'], b.inputs['Emission Color'])
    elif emit:
        b.inputs['Emission Color'].default_value = (*lin(hexc), 1)
    if emit:
        b.inputs['Emission Strength'].default_value = emit
    _mats[key] = m
    return m


PARENT = [None]


def part(o, m, bevel=0.0, seg=2, smooth=False):
    o.data.materials.clear()
    o.data.materials.append(m)
    if bevel:
        mod = o.modifiers.new('bevel', 'BEVEL')
        mod.width, mod.segments, mod.limit_method = bevel, seg, 'ANGLE'
    if smooth:                                   # primitives only: the new object is active and selected
        bpy.ops.object.shade_smooth_by_angle(angle=R(35))
    o.parent = PARENT[0]
    return o


def _after(m, scale=None, **kw):
    o = bpy.context.active_object
    if scale:
        o.scale = scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return part(o, m, **kw)


def deg(rot):
    return tuple(R(a) for a in rot)


def cube(m, loc, size, rot=(0, 0, 0), **kw):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=deg(rot))
    return _after(m, size, **kw)


def cyl(m, loc, r, depth, rot=(0, 0, 0), verts=24, smooth=True, **kw):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=deg(rot))
    return _after(m, smooth=smooth, **kw)


def cone(m, loc, r1, r2, depth, rot=(0, 0, 0), verts=24, smooth=True, **kw):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=deg(rot))
    return _after(m, smooth=smooth, **kw)


def sphere(m, loc, r, scale=None, seg=16, rings=10, **kw):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=r, location=loc)
    return _after(m, scale, smooth=True, **kw)


def torus(m, loc, R_, r, rot=(0, 0, 0), seg=28, mseg=10, **kw):
    bpy.ops.mesh.primitive_torus_add(major_radius=R_, minor_radius=r, major_segments=seg, minor_segments=mseg,
                                     location=loc, rotation=deg(rot))
    return _after(m, smooth=True, **kw)


def plane(m, loc, size, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc, rotation=deg(rot))
    return _after(m, (size[0], size[1], 1))


def _obj(bm, m, loc, rot, **kw):
    me = bpy.data.meshes.new('p')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('p', me)
    bpy.context.collection.objects.link(o)
    o.location, o.rotation_euler = loc, deg(rot)
    return part(o, m, **kw)


def _extrude(bm, faces, depth):
    r = bmesh.ops.extrude_face_region(bm, geom=faces)
    bmesh.ops.translate(bm, vec=(0, 0, depth), verts=[e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def prism(m, pts, depth, loc=(0, 0, 0), rot=(0, 0, 0), **kw):
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((x, y, -depth / 2)) for x, y in pts])
    _extrude(bm, [f], depth)
    return _obj(bm, m, loc, rot, **kw)


def ring_prism(m, outer, inner_r, depth, loc=(0, 0, 0), rot=(0, 0, 0), **kw):
    """Flat ring (outer outline, round hole) extruded. Used for gears."""
    bm = bmesh.new()
    n = len(outer)
    ov = [bm.verts.new((x, y, -depth / 2)) for x, y in outer]
    iv = [bm.verts.new((inner_r * math.cos(math.atan2(y, x)), inner_r * math.sin(math.atan2(y, x)), -depth / 2))
          for x, y in outer]
    faces = [bm.faces.new([ov[i], ov[(i + 1) % n], iv[(i + 1) % n], iv[i]]) for i in range(n)]
    _extrude(bm, faces, depth)
    return _obj(bm, m, loc, rot, **kw)


def group(loc=(0, 0, 0), rot=(0, 0, 0)):
    e = bpy.data.objects.new('g', None)
    bpy.context.collection.objects.link(e)
    e.location, e.rotation_euler = loc, deg(rot)
    e.parent = PARENT[0]
    return e


def gear_outline(teeth, r_root, r_tip):
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        s = 2 * math.pi / teeth
        for da, r in ((0.0, r_root), (0.18, r_tip), (0.48, r_tip), (0.66, r_root)):
            pts.append((r * math.cos(a + da * s), r * math.sin(a + da * s)))
    return pts


# ---------------------------------------------------------------- items
STEEL = lambda: M('#a9b0b7', 0.42, 0.7)   # half metal: a dark world makes full metal read black
BRASS = lambda: M('#b5893a', 0.33, 1.0)
SILVER = lambda: M('#c2c7cc', 0.25, 1.0)
DARK = lambda: M('#121315', 0.6)


def cookie(loc, rot):
    g = group(loc, rot)
    PARENT[0], prev = g, PARENT[0]
    cyl(M('#b47a3a', 0.85), (0, 0, 0), 0.42, 0.12, verts=14, bevel=0.03)
    for x, y in ((0.12, 0.1), (-0.18, 0.05), (0.02, -0.2), (-0.05, 0.25), (0.25, -0.12), (-0.22, -0.18)):
        sphere(M('#3b2414', 0.7), (x, y, 0.065), 0.05, scale=(1, 1, 0.6), seg=8, rings=5)
    PARENT[0] = prev


def cookie_tin():
    blue, gold = M('#1d3f8a', 0.3, 0.35), M('#c9a34b', 0.3, 1.0)
    cyl(blue, (0, 0, 0.3), 1.0, 0.6, verts=28)
    cyl(blue, (0, 0, 0.68), 1.04, 0.16, verts=28, bevel=0.03)
    for z, r in ((0.05, 1.0), (0.56, 1.0), (0.69, 1.04)):
        torus(gold, (0, 0, z), r, 0.025, seg=40, mseg=6)
    cyl(M('#e8dcc0', 0.5), (0, 0, 0.765), 0.62, 0.012, verts=28)
    torus(gold, (0, 0, 0.77), 0.62, 0.018, seg=40, mseg=6)
    cookie((0.55, -1.02, 0.42), (68, 0, 18))
    cookie((-0.45, -1.15, 0.06), (0, 0, 0))
    return (0, 0, -20)


def red_pen():
    red, dred = M('#b3121b', 0.28, 0.1), M('#7a0c12', 0.3, 0.1)
    cyl(red, (0.1, 0, 0), 0.11, 1.8, rot=(0, 90, 0), verts=6, smooth=False)
    cyl(M('#1b1c1e', 0.8), (-1.0, 0, 0), 0.1, 0.4, rot=(0, 90, 0), verts=12)
    cone(SILVER(), (-1.325, 0, 0), 0.1, 0.022, 0.25, rot=(0, -90, 0), verts=12)
    cyl(dred, (1.12, 0, 0), 0.125, 0.25, rot=(0, 90, 0), verts=12)
    sphere(dred, (1.25, 0, 0), 0.11, scale=(0.5, 1, 1))
    cube(SILVER(), (0.72, 0, 0.135), (0.8, 0.06, 0.035), bevel=0.01)
    sphere(SILVER(), (0.36, 0, 0.14), 0.04)
    return (0, -32, 18)


def h200_access_card():
    cube(M('#e8ebee', 0.35), (0, 0, 0), (2.0, 1.25, 0.03), bevel=0.025)
    plane(M('#ffffff', 0.4, tex='card.png'), (0, 0, 0.0155), (1.95, 1.2))
    cube(M('#d6b153', 0.25, 1.0), (-0.66, -0.08, 0.02), (0.3, 0.24, 0.02), bevel=0.01)
    for dy in (-0.04, 0.04):
        cube(M('#7a5f22', 0.4, 1.0), (-0.66, -0.08 + dy, 0.03), (0.3, 0.012, 0.005))
    cube(M('#7a5f22', 0.4, 1.0), (-0.66, -0.08, 0.03), (0.012, 0.24, 0.005))
    return (72, 0, -14)


def laptop():
    grey = M('#8d9196', 0.38, 0.6)
    cube(grey, (0, 0, 0.04), (2.2, 1.5, 0.08), bevel=0.025)
    plane(M('#ffffff', 0.6, tex='keys.png'), (0, 0.22, 0.081), (1.95, 0.68))
    plane(M('#a6aaaf', 0.35, 0.5), (0, -0.45, 0.081), (0.62, 0.38))
    h = group((0, 0.75, 0.08), (-108, 0, 0))
    PARENT[0], prev = h, PARENT[0]
    cube(grey, (0, -0.725, -0.03), (2.2, 1.45, 0.05), bevel=0.02)
    cube(M('#0c0d0f', 0.3), (0, -0.725, -0.056), (2.08, 1.33, 0.004))
    plane(M('#ffffff', 0.25, emit=2.2, tex='screen.png'), (0, -0.73, -0.059), (1.94, 1.2), rot=(180, 0, 0))
    PARENT[0] = prev
    return (0, 0, -24)


def coffee_cup():
    white = M('#f1ede4', 0.55)
    cone(white, (0, 0, 0.75), 0.42, 0.58, 1.5, verts=28)
    cone(M('#a0703f', 0.9), (0, 0, 0.8), 0.49, 0.55, 0.55, verts=28)
    cyl(M('#e2ddd3', 0.45), (0, 0, 1.53), 0.61, 0.08, verts=28, bevel=0.02)
    cone(M('#e2ddd3', 0.45), (0, 0, 1.62), 0.55, 0.47, 0.1, verts=28)
    cube(DARK(), (0, -0.33, 1.672), (0.16, 0.06, 0.01))
    torus(M('#7a5230', 0.9), (0, 0, 1.07), 0.552, 0.012, seg=40, mseg=4)
    return (0, 0, -15)


def paper_draft():
    sheet = M('#ece7db', 0.8)
    for z, a in ((0.0, -7), (0.012, 4)):
        cube(sheet, (0, 0, z), (1.5, 2.0, 0.008), rot=(0, 0, a))
    cube(sheet, (0, 0, 0.024), (1.5, 2.0, 0.008))
    plane(M('#ffffff', 0.85, tex='paper.png'), (0, 0, 0.0285), (1.5, 2.0))
    cube(SILVER(), (-0.6, 0.86, 0.034), (0.24, 0.03, 0.012), rot=(0, 0, 40))
    return (58, 0, -12)


def lab_key():
    brass = BRASS()
    torus(brass, (-0.95, 0, 0), 0.38, 0.1, seg=24, mseg=8)
    torus(brass, (-0.95, 0, 0), 0.16, 0.05, seg=16, mseg=6)
    cyl(brass, (-0.47, 0, 0), 0.13, 0.16, rot=(0, 90, 0), verts=12)
    cyl(brass, (0.2, 0, 0), 0.07, 1.3, rot=(0, 90, 0), verts=10)
    sphere(brass, (0.85, 0, 0), 0.08)
    for x, l in ((0.5, 0.32), (0.62, 0.2), (0.74, 0.38)):
        cube(brass, (x, -l / 2, 0), (0.11, l, 0.07), bevel=0.01)
    return (70, 0, -18)


def first_aid_spray():
    green, white = M('#1f8a5a', 0.4), M('#f4f6f7', 0.35)
    cyl(M('#e8ebee', 0.32, 0.2), (0, 0, 0.75), 0.45, 1.5)
    cone(SILVER(), (0, 0, 1.6), 0.45, 0.3, 0.2)
    cyl(green, (0, 0, 1.82), 0.24, 0.26)
    cube(white, (0, 0, 2.0), (0.16, 0.2, 0.12), bevel=0.02)
    cyl(DARK(), (0, -0.11, 2.0), 0.025, 0.05, rot=(90, 0, 0), verts=8)
    cyl(green, (0, 0, 0.8), 0.457, 0.62)
    torus(SILVER(), (0, 0, 0.03), 0.44, 0.03, seg=32, mseg=6)
    cube(white, (0, -0.44, 0.8), (0.36, 0.08, 0.1))
    cube(white, (0, -0.44, 0.8), (0.1, 0.08, 0.36))
    return (0, 0, -12)


def energy_drink():
    lime = M('#9ad61a', 0.35, 0.3)
    cone(SILVER(), (0, 0, 0.04), 0.34, 0.4, 0.08)
    cyl(M('#17181a', 0.3, 0.5), (0, 0, 0.79), 0.4, 1.42)
    cone(SILVER(), (0, 0, 1.55), 0.4, 0.33, 0.1)
    cyl(SILVER(), (0, 0, 1.605), 0.33, 0.02)
    torus(SILVER(), (0, 0, 1.61), 0.33, 0.02, seg=32, mseg=6)
    cube(SILVER(), (0, 0.06, 1.62), (0.14, 0.24, 0.012), bevel=0.02)
    cyl(lime, (0, 0, 0.42), 0.405, 0.3)
    cyl(lime, (0, 0, 1.3), 0.405, 0.06)
    bolt = [(0.04, 0.32), (-0.16, -0.02), (-0.01, -0.02), (-0.08, -0.34), (0.16, 0.06), (0.01, 0.06), (0.1, 0.32)]
    prism(M('#e6f03a', 0.3, emit=0.6), bolt, 0.12, loc=(0, -0.37, 0.92), rot=(90, 0, 0))
    return (0, 0, -10)


def usb_stick():
    cube(M('#1e2a3a', 0.45), (0, 0, 0), (1.4, 0.55, 0.22), bevel=0.07, seg=3)
    cube(M('#d9822b', 0.5), (-0.1, 0, 0.0), (0.5, 0.57, 0.23), bevel=0.02)
    sphere(M('#55ff88', 0.3, emit=4.0), (0.48, 0, 0.11), 0.035)
    cube(SILVER(), (0.95, 0, 0), (0.5, 0.42, 0.16), bevel=0.01)
    for y in (-0.1, 0.1):
        cube(DARK(), (1.02, y, 0.08), (0.1, 0.1, 0.012))
    torus(STEEL(), (-0.92, 0, 0), 0.2, 0.035, rot=(90, 0, 30), seg=24, mseg=6)
    return (48, 0, -22)


# ---------------------------------------------------------------- menu
def start():
    tri = [(-0.42, -0.58), (0.62, 0.0), (-0.42, 0.58)]
    prism(M('#a3161d', 0.32, 0.3), tri, 0.3, rot=(90, 0, 0), bevel=0.05)
    torus(STEEL(), (0, 0, 0), 1.0, 0.08, rot=(90, 0, 0), seg=48, mseg=8)
    return (0, 0, -16)


def cont():
    amber = M('#c98a2b', 0.32, 0.6)
    PARENT[0] = group(rot=(90, 0, 0))              # build flat in XY, stand it up
    o = torus(amber, (0, 0, 0), 0.8, 0.14, seg=40, mseg=10)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    a0, a1 = R(40), R(115)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if a0 < math.atan2(v.co.y, v.co.x) % (2 * math.pi) < a1],
                     context='VERTS')
    bm.to_mesh(o.data)
    bm.free()
    a = a1 - R(4)                                    # head at the 115 deg end, pointing clockwise into the gap
    p = Vector((0.8 * math.cos(a), 0.8 * math.sin(a)))
    n, t = Vector((math.cos(a), math.sin(a))), Vector((math.sin(a), -math.cos(a)))
    tip, b1, b2 = p + t * 0.42, p + n * 0.34, p - n * 0.34
    prism(amber, [tuple(b1), tuple(tip), tuple(b2)], 0.28, bevel=0.03)
    sphere(amber, (0.8 * math.cos(a0 + R(4)), 0.8 * math.sin(a0 + R(4)), 0), 0.14)
    return (0, 0, -16)


def settings():
    ring_prism(STEEL(), gear_outline(10, 0.78, 1.0), 0.32, 0.28, rot=(90, 0, 0))
    ring_prism(M('#b5893a', 0.4, 0.7), gear_outline(8, 0.42, 0.58), 0.16, 0.2, loc=(1.02, 0.25, -0.72), rot=(90, 12, 0))
    return (8, 0, -28)


def files():
    manila, manila2 = M('#c9a96b', 0.8), M('#b8975a', 0.8)
    cube(manila, (0, 0, 0), (1.8, 1.3, 0.03))
    cube(manila, (-0.45, 0.72, 0), (0.6, 0.16, 0.03), bevel=0.02)
    cube(M('#f2efe6', 0.6), (-0.45, 0.73, 0.018), (0.4, 0.08, 0.004))
    for z, a, dy in ((0.03, 3, 0.12), (0.05, -4, 0.06)):
        cube(M('#ece7db', 0.8), (0.02, dy, z), (1.6, 1.2, 0.01), rot=(0, 0, a))
    plane(M('#ffffff', 0.85, tex='paper.png'), (0.02, 0.06, 0.0565), (1.5, 1.15), rot=(0, 0, -4))
    h = group((0, -0.65, 0.08), (14, 0, 0))
    PARENT[0], prev = h, PARENT[0]
    cube(manila2, (0, 0.56, 0), (1.8, 1.12, 0.03))
    PARENT[0] = prev
    return (68, 0, -14)


def map_():
    W, H, cols = 2.8, 2.0, 4
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    vs = [[bm.verts.new((-W / 2 + W * i / cols, 0.22 * (i % 2), z)) for z in (-H / 2, H / 2)] for i in range(cols + 1)]
    for i in range(cols):
        f = bm.faces.new([vs[i][0], vs[i + 1][0], vs[i + 1][1], vs[i][1]])
        for l, (u, v) in zip(f.loops, ((i / cols, 0), ((i + 1) / cols, 0), ((i + 1) / cols, 1), (i / cols, 1))):
            l[uv].uv = (u, v)
    o = _obj(bm, M('#ffffff', 0.85, tex='map.png'), (0, 0, 0), (0, 0, 0))
    sol = o.modifiers.new('s', 'SOLIDIFY')
    sol.thickness = 0.02
    sphere(M('#c4161c', 0.3, 0.2), (-1.12, -0.17, -0.8), 0.09)
    cyl(SILVER(), (-1.12, -0.02, -0.8), 0.012, 0.28, rot=(90, 0, 0), verts=6)
    return (0, 0, -8)


def inventory():
    olive, olive2, strap = M('#5d6b3a', 0.85), M('#4e5a30', 0.85), M('#2f3420', 0.8)
    cube(olive, (0, 0, 0.8), (1.3, 0.7, 1.6), bevel=0.2, seg=3)
    cube(olive2, (0, -0.02, 1.48), (1.34, 0.76, 0.48), bevel=0.15, seg=3)
    cube(olive, (0, -0.42, 0.5), (0.9, 0.26, 0.66), bevel=0.1, seg=3)
    for x in (-0.25, 0.25):
        cube(strap, (x, -0.41, 1.36), (0.1, 0.04, 0.6))
        cube(SILVER(), (x, -0.43, 1.08), (0.14, 0.03, 0.08), bevel=0.01)
        cube(strap, (x, -0.56, 0.62), (0.09, 0.03, 0.4))
    torus(strap, (0, 0, 1.75), 0.2, 0.045, rot=(90, 0, 0), seg=20, mseg=6)
    return (0, 0, -28)


def save():
    navy = M('#1c2433', 0.5)
    prism(navy, [(-0.9, -0.9), (0.9, -0.9), (0.9, 0.74), (0.74, 0.9), (-0.9, 0.9)], 0.06, bevel=0.015)
    cube(SILVER(), (0.05, 0.58, 0.0), (0.95, 0.64, 0.072), bevel=0.01)
    cube(DARK(), (0.22, 0.62, 0.0), (0.22, 0.42, 0.076))
    plane(M('#ffffff', 0.7, tex='floppy_label.png'), (0, -0.32, 0.031), (1.42, 1.0))
    cube(DARK(), (-0.76, -0.8, 0.0), (0.12, 0.12, 0.064))
    return (70, 0, -16)


def exit_():
    wood, door = M('#3a2a1e', 0.7), M('#5a2e22', 0.6)
    cube(wood, (-0.66, 0, 1.1), (0.12, 0.22, 2.2))
    cube(wood, (0.66, 0, 1.1), (0.12, 0.22, 2.2))
    cube(wood, (0, 0, 2.26), (1.44, 0.22, 0.12))
    plane(M('#ffc27a', 1.0, emit=2.5), (0, 0.06, 1.1), (1.22, 2.22), rot=(90, 0, 0))
    h = group((-0.6, -0.06, 0), (0, 0, -58))
    PARENT[0], prev = h, PARENT[0]
    cube(door, (0.6, 0, 1.08), (1.2, 0.07, 2.15), bevel=0.01)
    for z in (1.5, 0.6):
        cube(M('#4a241a', 0.6), (0.6, -0.045, z), (0.82, 0.025, 0.72), bevel=0.02)
    sphere(BRASS(), (1.04, -0.1, 1.05), 0.06)
    PARENT[0] = prev
    L = bpy.data.lights.new('spill', 'POINT')
    L.energy, L.color = 120, (1.0, 0.8, 0.55)
    lo = bpy.data.objects.new('spill', L)
    bpy.context.collection.objects.link(lo)
    lo.location = (0.1, 0.6, 1.4)
    lo.parent = PARENT[0]
    return (0, 0, -16)


SUBJECTS = {
    'item_cookie_tin': cookie_tin, 'item_red_pen': red_pen, 'item_h200_access_card': h200_access_card,
    'item_laptop': laptop, 'item_coffee_cup': coffee_cup, 'item_paper_draft': paper_draft,
    'item_lab_key': lab_key, 'item_first_aid_spray': first_aid_spray, 'item_energy_drink': energy_drink,
    'item_usb_stick': usb_stick,
    'menu_start': start, 'menu_continue': cont, 'menu_settings': settings, 'menu_files': files,
    'menu_map': map_, 'menu_inventory': inventory, 'menu_save': save, 'menu_exit': exit_,
}


# ---------------------------------------------------------------- scene, framing, render
def setup_scene():
    sc = bpy.context.scene
    for eng in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
        try:
            sc.render.engine = eng
            break
        except Exception:
            pass
    sc.eevee.taa_render_samples = 48
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'AgX'
    for look in ('AgX - Medium High Contrast', 'Medium High Contrast'):
        try:
            sc.view_settings.look = look
            break
        except Exception:
            pass
    w = bpy.data.worlds.new('w')
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get('Background')
    bg.inputs['Color'].default_value = (0.02, 0.022, 0.026, 1)
    bg.inputs['Strength'].default_value = 1.0
    return sc


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def add_light(kind, energy, color, loc, target, size=None):
    L = bpy.data.lights.new(kind, kind)
    L.energy, L.color = energy, color
    if size:
        L.size = size
    o = bpy.data.objects.new(kind, L)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()


def frame_and_light(margin=1.1):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    fwd = Vector((0, math.cos(EL), -math.sin(EL)))
    up = Vector((0, math.sin(EL), math.cos(EL)))
    right = fwd.cross(up)
    pts = []
    for o in bpy.data.objects:
        if o.type != 'MESH':
            continue
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        pts += [e.matrix_world @ v.co for v in me.vertices]
        e.to_mesh_clear()
    xs, ys, zs = [p.dot(right) for p in pts], [p.dot(up) for p in pts], [p.dot(fwd) for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    center = right * cx + up * cy + fwd * ((min(zs) + max(zs)) / 2)
    size = max(max(xs) - min(xs), max(ys) - min(ys))
    cd = bpy.data.cameras.new('cam')
    cd.type, cd.ortho_scale, cd.clip_end = 'ORTHO', size * margin, 200
    cam = bpy.data.objects.new('cam', cd)
    bpy.context.collection.objects.link(cam)
    cam.location = right * cx + up * cy + fwd * (min(zs) - 20)
    cam.rotation_euler = fwd.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = cam
    s = size / 2.4                               # light rig scales with the subject
    c = tuple(center)
    add_light('AREA', 900 * s * s, (1.0, 0.93, 0.84), center + Vector((-4, -4.5, 5.5)) * s, c, size=5 * s)
    add_light('AREA', 1400 * s * s, (0.78, 0.86, 1.0), center + Vector((4.5, 5, 3)) * s, c, size=3 * s)
    add_light('POINT', 140 * s * s, (1.0, 0.85, 0.7), center + Vector((5, -4, -0.5)) * s, c)


sc = setup_scene()
for name, fn in SUBJECTS.items():
    if ONLY and name not in ONLY:
        continue
    clear()
    root = bpy.data.objects.new('root', None)
    bpy.context.collection.objects.link(root)
    PARENT[0] = root
    rot = fn()
    root.rotation_euler = deg(rot)
    frame_and_light()
    sc.render.filepath = os.path.join(OUT, name + '.png')
    bpy.ops.render.render(write_still=True)
    print('RENDERED', name)
