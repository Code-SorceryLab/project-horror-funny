"""Open a small gap between clothing layers that lie almost on top of each other (a top under a blazer, a waistband
under a shirt), so small skinning differences in motion cannot push the inner layer through the outer one.
Where a vertex has another part's surface within REACH that lies further from the skeleton (an outer layer), the
vertex moves towards the nearest bone until the gap is GAP, by at most MAXMOVE. Weights are not touched.
Layers are ordered by distance from the bones, not by normals (solidified garments have inward-facing inner faces).
Rigid parts (one bone only: hats, glasses, bags) are left alone.
Run: blender -b --factory-startup <Name>_rigged.blend --python layer_gap.py -- [--save]"""
import bpy, bmesh, sys
from mathutils.bvhtree import BVHTree
from mathutils.geometry import intersect_point_line

REACH, GAP, MAXMOVE = 0.015, 0.012, 0.008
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


def nearest_bone(p, segs):
    best = None
    for a, b in segs:
        q, t = intersect_point_line(p, a, b)
        q = a if t < 0 else (b if t > 1 else q)
        d = (p - q).length
        if best is None or d < best[0]: best = (d, q)
    return best


def run(ob, arm):
    me = ob.data; mw = ob.matrix_world; inv = mw.inverted()
    segs = [(arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones if b.use_deform]
    co = [mw @ v.co for v in me.vertices]
    isl, k = islands(me)
    bones = {}
    for v in me.vertices:
        bones.setdefault(isl[v.index], set()).update(g.group for g in v.groups if g.weight > 0.01)
    rigid = {i for i, b in bones.items() if len(b) <= 1}
    by_isl = {}
    for p in me.polygons: by_isl.setdefault(isl[p.vertices[0]], []).append(list(p.vertices))
    trees = {i: BVHTree.FromPolygons(co, ps) for i, ps in by_isl.items()}
    moves = {}
    for v, c in enumerate(co):
        if isl[v] in rigid: continue
        rv, qv = nearest_bone(c, segs)
        need = 0.0
        for i, tree in trees.items():
            if i == isl[v] or i in rigid: continue
            loc, nrm, idx, d = tree.find_nearest(c, REACH)
            if loc is None: continue
            if nearest_bone(loc, segs)[0] <= rv + 0.001: continue   # that surface is not outside this vertex
            need = max(need, GAP - d)
        if need > 0:
            inward = (qv - c)
            if inward.length > 1e-6:
                moves[v] = inward.normalized() * min(need, MAXMOVE, 0.5 * rv)
    for v, m in moves.items():
        me.vertices[v].co = inv @ (co[v] + m)
    me.update()
    print(f"GAP {ob.name}: {len(moves)} of {len(co)} vertices moved in (mean {1000 * sum(m.length for m in moves.values()) / max(len(moves), 1):.1f} mm)")
    return len(moves)


arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE' and 'LeftUpperLeg' in o.data.bones)   # the game skeleton
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)]
total = sum(run(o, arm) for o in meshes)
assert meshes, "no skinned mesh"
if SAVE:
    bpy.ops.wm.save_mainfile()
    print("SAVED", bpy.data.filepath)
