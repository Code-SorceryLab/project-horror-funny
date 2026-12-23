"""Make layered clothing deform with the layer under it, so it cannot fold through it (linear blend skinning
bends two surfaces with different weights differently, and the outer one sinks into the inner one at the hips,
elbows and shoulders).
Layers are ordered by distance from the skeleton, not by normals: the garments are solidified shells whose inner
faces point inwards. Vertices are processed from the inside out; each takes the current weights of the nearest
surface of another part that lies closer to the bones, interpolated over that face, fully within NEAR and fading
out by FAR. Rigid parts (one bone only: hats, glasses, bags) are left alone.
Run: blender -b --factory-startup <Name>_rigged.blend --python layer_weights.py -- [--save]"""
import bpy, bmesh, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import intersect_point_line
from mathutils.interpolate import poly_3d_calc

NEAR, FAR = 0.02, 0.04
SAVE = '--save' in sys.argv


def islands(me):
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    isl = [-1] * len(bm.verts); k = 0
    for v in bm.verts:
        if isl[v.index] >= 0: continue
        st = [v]; isl[v.index] = k
        while st:
            x = st.pop()
            for e in x.link_edges:
                y = e.other_vert(x)
                if isl[y.index] < 0: isl[y.index] = k; st.append(y)
        k += 1
    bm.free()
    return isl, k


def bone_dist(p, segs):
    best = 1e9
    for a, b in segs:
        q, t = intersect_point_line(p, a, b)
        q = a if t < 0 else (b if t > 1 else q)
        best = min(best, (p - q).length)
    return best


def run(ob, arm):
    me = ob.data; mw = ob.matrix_world
    segs = [(arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones if b.use_deform]
    co = [mw @ v.co for v in me.vertices]
    isl, k = islands(me)
    W = [{g.group: g.weight for g in v.groups if g.weight > 0} for v in me.vertices]
    bones = {}
    for v, w in enumerate(W): bones.setdefault(isl[v], set()).update(g for g, x in w.items() if x > 0.01)
    rigid = {i for i, b in bones.items() if len(b) <= 1}
    rad = [bone_dist(c, segs) for c in co]
    polys = [list(p.vertices) for p in me.polygons]
    by_isl = {}
    for p in polys: by_isl.setdefault(isl[p[0]], []).append(p)
    trees = {i: (BVHTree.FromPolygons(co, ps), ps) for i, ps in by_isl.items()}
    changed = 0
    for v in sorted(range(len(co)), key=lambda i: rad[i]):          # inside out: inner layers settle first
        if isl[v] in rigid or not W[v]: continue
        best = None
        for i, (tree, ps) in trees.items():
            if i == isl[v]: continue
            loc, nrm, idx, d = tree.find_nearest(co[v], FAR)
            if loc is None or (best is not None and d >= best[2]): continue
            poly = ps[idx]
            if bone_dist(loc, segs) >= rad[v] - 0.002: continue      # that surface is not under this vertex
            best = (loc, poly, d)
        if best is None: continue
        loc, poly, d = best
        bary = poly_3d_calc([co[j] for j in poly], loc)
        src = {}
        for j, b in zip(poly, bary):
            for g, x in W[j].items(): src[g] = src.get(g, 0.0) + x * b
        t = 1.0 if d <= NEAR else max(0.0, (FAR - d) / (FAR - NEAR))
        mix = {g: (1 - t) * W[v].get(g, 0.0) + t * src.get(g, 0.0) for g in set(W[v]) | set(src)}
        top = sorted(mix.items(), key=lambda x: -x[1])[:4]
        s = sum(x for _, x in top)
        if s <= 0: continue
        W[v] = {g: x / s for g, x in top if x > 1e-4}                # later (outer) vertices read the updated weights
        changed += 1
    for v, w in enumerate(W):
        for g in [g.group for g in me.vertices[v].groups]: ob.vertex_groups[g].remove([v])
        for g, x in w.items(): ob.vertex_groups[g].add([v], x, 'REPLACE')
    print(f"LAYERS {ob.name}: {k} parts, {len(rigid)} rigid, {changed} of {len(co)} vertices follow the layer under them")
    return changed


arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE' and 'LeftUpperLeg' in o.data.bones)   # the game skeleton
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)]
total = sum(run(o, arm) for o in meshes)
assert meshes and total > 0, "no skinned mesh or nothing changed"
if SAVE:
    bpy.ops.wm.save_mainfile()
    print("SAVED", bpy.data.filepath)
