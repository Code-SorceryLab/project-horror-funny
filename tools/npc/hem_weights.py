"""Let the hems of upper garments (jackets, coats, sweaters, shirt tails) ride on the thighs when the hips bend,
instead of cutting into them (sitting, standing up, walking).
Parts are classified by their weights: an upper garment has most weight on Hips/Spine/Chest, a leg part on the legs.
From ABOVE over the hip joints down, front and side vertices of upper garments take the weights of the leg surface right
under them (interpolated over its face), from none to all over DROP (a bent thigh rises above the hip joints). The back is left alone, so it stays
behind on a seat. Rigid parts (one bone only) keep their shape; a rigid part hung on the hips below the hip joints
(a pouch) follows its thigh by BAG with the same weights on every vertex.
Run: blender -b --factory-startup <Name>_rigged.blend --python hem_weights.py -- [--save]"""
import bpy, bmesh, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

ABOVE, DROP, REACH, BAG = 0.12, 0.16, 0.08, 0.35   # the blend starts ABOVE the hip joints (a bent thigh rises there) and is full DROP lower
SAVE = '--save' in sys.argv
TORSO = {'Hips', 'Spine', 'Chest', 'UpperChest'}
LEGS = {s + b for s in ('Left', 'Right') for b in ('UpperLeg', 'LowerLeg', 'Foot', 'Toes')}


def smooth(t): t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)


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


def run(ob, arm):
    me = ob.data; mw = ob.matrix_world
    hl = arm.matrix_world @ arm.data.bones['LeftUpperLeg'].head_local     # world space: Z up, -Y ahead, +X the left
    hr = arm.matrix_world @ arm.data.bones['RightUpperLeg'].head_local
    hip_z, cx, hip_y = (hl.z + hr.z) / 2, (hl.x + hr.x) / 2, (hl.y + hr.y) / 2
    gname = {g.index: g.name for g in ob.vertex_groups}
    for n in ('LeftUpperLeg', 'RightUpperLeg', 'Hips'):
        if n not in ob.vertex_groups: ob.vertex_groups.new(name=n)
    co = [mw @ v.co for v in me.vertices]
    W = [{gname[g.group]: g.weight for g in v.groups if g.weight > 0} for v in me.vertices]
    isl, k = islands(me)
    share = {}
    for v, w in enumerate(W):
        t = share.setdefault(isl[v], [0.0, 0.0, set()])
        t[0] += sum(x for g, x in w.items() if g in TORSO); t[1] += sum(x for g, x in w.items() if g in LEGS)
        t[2].update(g for g, x in w.items() if x > 0.01)
    rigid = {i for i, t in share.items() if len(t[2]) <= 1}
    upper = {i for i, t in share.items() if i not in rigid and t[0] > t[1]}
    legs = [i for i, t in share.items() if i not in rigid and t[1] > t[0]]
    polys = [list(p.vertices) for p in me.polygons if isl[p.vertices[0]] in legs]
    changed = 0
    if polys:
        tree = BVHTree.FromPolygons(co, polys)
        new = {}
        for v, c in enumerate(co):
            if isl[v] not in upper or c.z > hip_z + ABOVE: continue
            f = smooth((hip_z + ABOVE - c.z) / DROP) * (1.0 - smooth((c.y - hip_y + 0.02) / 0.08))   # -Y is ahead: none at the back
            if f <= 0.01: continue
            loc, nrm, idx, d = tree.find_nearest(c, REACH)
            if loc is None: continue
            poly = polys[idx]
            src = {}
            for j, b in zip(poly, poly_3d_calc([co[j] for j in poly], loc)):
                for g, x in W[j].items(): src[g] = src.get(g, 0.0) + x * b
            mix = {g: (1 - f) * W[v].get(g, 0.0) + f * src.get(g, 0.0) for g in set(W[v]) | set(src)}
            top = sorted(mix.items(), key=lambda x: -x[1])[:4]
            s = sum(x for _, x in top)
            if s > 0: new[v] = {g: x / s for g, x in top if x > 1e-4}
        for v, w in new.items():
            for g in W[v]: ob.vertex_groups[g].remove([v])
            for g, x in w.items(): ob.vertex_groups[g].add([v], x, 'REPLACE')
        changed = len(new)
    for i in rigid:   # hip-hung rigid parts: one blend for the whole part, so it moves without bending
        if share[i][2] != {'Hips'}: continue
        vs = [v for v in range(len(co)) if isl[v] == i]
        cen = sum((co[v] for v in vs), Vector()) / len(vs)
        if cen.z > hip_z - 0.02: continue
        leg = 'LeftUpperLeg' if cen.x > cx else 'RightUpperLeg'
        ob.vertex_groups['Hips'].add(vs, 1 - BAG, 'REPLACE'); ob.vertex_groups[leg].add(vs, BAG, 'REPLACE')
        print(f"BAG {ob.name}: part of {len(vs)} vertices follows {leg} by {BAG}")
    print(f"HEM {ob.name}: {len(upper)} upper garments, {len(legs)} leg parts, {changed} hem vertices follow the thigh under them")
    return changed


arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE' and 'LeftUpperLeg' in o.data.bones)   # the game skeleton
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)]
total = sum(run(o, arm) for o in meshes)
assert meshes, "no skinned mesh"
if SAVE:
    bpy.ops.wm.save_mainfile()
    print("SAVED", bpy.data.filepath)
