"""Measure clothing clipping on a rigged, animated NPC FBX.
Layer pairs: a vertex and its nearest vertex on another mesh island (another clothing part) within 3 cm at rest.
A pair clips when the first vertex moves to the other side of the second's surface by more than 5 mm.
Run: blender -b --factory-startup --python clip_check.py -- <SM_Name_animated.fbx> [step]
Arms: forearm and hand vertices more than 1 cm inside the torso or leg surface (BVH nearest point, normal sign).
Prints CLIP <clip> <layer pairs clipping> <share %> <arm verts inside> <share %> at the worst frame, and a SHARED line for the 7 shared clips."""
import bpy, bmesh, sys, json
from mathutils import kdtree
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index('--') + 1:]
FBX = argv[0]
STEP = int(argv[1]) if len(argv) > 1 else 4
RADIUS, DEPTH = 0.03, 0.005

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
mesh = next(o for o in bpy.data.objects if o.type == 'MESH' and o.name.endswith('LOD0'))
for o in bpy.data.objects:
    if o.type == 'MESH' and o != mesh:
        bpy.data.objects.remove(o)
me = mesh.data
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
island = [-1] * len(bm.verts)
k = 0
for v in bm.verts:   # connected components = clothing parts
    if island[v.index] >= 0: continue
    stack = [v]; island[v.index] = k
    while stack:
        x = stack.pop()
        for e in x.link_edges:
            y = e.other_vert(x)
            if island[y.index] < 0:
                island[y.index] = k; stack.append(y)
    k += 1
bm.free()

# dominant bone per vertex: arm (forearm, hand) and body (hips, spine, chest, legs)
names = {g.index: g.name for g in mesh.vertex_groups}
dom = []
for v in me.vertices:
    g = max(v.groups, key=lambda x: x.weight, default=None)
    dom.append(names.get(g.group, '') if g else '')
ARMS = {s + b for s in ('Left', 'Right') for b in ('LowerArm', 'Hand')}
BODY = {'Hips', 'Spine', 'Chest', 'UpperChest'} | {s + b for s in ('Left', 'Right') for b in ('UpperLeg', 'LowerLeg')}
arm_v = [i for i, d in enumerate(dom) if d in ARMS]
body_f = [list(p.vertices) for p in me.polygons if all(dom[i] in BODY for i in p.vertices)]
arm.animation_data.action = None
bpy.context.scene.frame_set(0)


def world_verts():
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg); m = ev.to_mesh()
    co = [mesh.matrix_world @ v.co for v in m.vertices]
    no = [(mesh.matrix_world.to_3x3() @ v.normal).normalized() for v in m.vertices]
    ev.to_mesh_clear()
    return co, no


rest_co, rest_no = world_verts()
tree = kdtree.KDTree(len(rest_co))
for i, c in enumerate(rest_co): tree.insert(c, i)
tree.balance()
pairs = []
for i, c in enumerate(rest_co):
    for (co, j, d) in tree.find_range(c, RADIUS):
        if island[j] != island[i]:
            side = (rest_co[i] - rest_co[j]).dot(rest_no[j])
            pairs.append((i, j, 1.0 if side >= 0 else -1.0))
            break
out = {"islands": k, "pairs": len(pairs), "clips": {}}
total = 0
for act in bpy.data.actions:
    arm.animation_data.action = act
    if act.slots and hasattr(arm.animation_data, 'action_slot'): arm.animation_data.action_slot = act.slots[0]
    f0, f1 = map(int, act.frame_range)
    worst = worst_arm = 0
    for f in range(f0, f1 + 1, STEP):
        bpy.context.scene.frame_set(f)
        co, no = world_verts()
        n = sum(1 for i, j, s in pairs if s * (co[i] - co[j]).dot(no[j]) < -DEPTH)
        worst = max(worst, n)
        bvh = BVHTree.FromPolygons(co, body_f)
        a = 0
        for i in arm_v:
            loc, nrm, idx, d = bvh.find_nearest(co[i], 0.08)
            if loc is not None and (co[i] - loc).dot(nrm) < -0.01:
                a += 1
        worst_arm = max(worst_arm, a)
    name = act.name.split('|')[-1]
    out["clips"][name] = [worst, worst_arm]
    print(f"CLIP {name:22s} {worst:5d} {100.0 * worst / max(len(pairs), 1):5.1f}%  arms {worst_arm:5d} {100.0 * worst_arm / max(len(arm_v), 1):5.1f}%")
SHARED = ['queue_idle', 'talk_gesture', 'look_tablet', 'use_terminal', 'sit_down', 'sit_idle', 'stand_up']
sh = [out["clips"][c] for c in SHARED if c in out["clips"]]
out["shared_layer_pct"] = round(100.0 * sum(x[0] for x in sh) / max(len(sh) * len(pairs), 1), 2)
out["shared_arm_pct"] = round(100.0 * sum(x[1] for x in sh) / max(len(sh) * len(arm_v), 1), 2)
print(f"SHARED layer {out['shared_layer_pct']}%  arms {out['shared_arm_pct']}%  (mean of the worst frame over {len(sh)} clips; {len(pairs)} pairs, {len(arm_v)} arm verts)")
print("JSON " + json.dumps(out))
