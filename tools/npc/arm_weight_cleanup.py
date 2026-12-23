"""Move arm weights off vertices that are far from the arm (coat panels lifting like a cape when the arms rise).
A vertex weighted to an arm bone but more than MAX_DIST from that side's arm (shoulder > elbow > wrist > hand tip) gives those
weights to the spine bone at its height; sleeves and hands keep theirs. Works on the game LODs in <NAME>_rigged.blend, then the
script saves the blend (export the FBX after it, e.g. with fix_materials_export.py).
Run: Blender -b --factory-startup --python-exit-code 1 <NAME>_rigged.blend --python arm_weight_cleanup.py -- --name NAME [--max-dist 0.10]"""
import bpy, sys, json
from mathutils import Vector
from mathutils.geometry import intersect_point_line

argv = sys.argv[sys.argv.index('--') + 1:]
def arg(n, d=None): return argv[argv.index(n) + 1] if n in argv else d
NAME = arg('--name'); MAX_DIST = float(arg('--max-dist', 0.10))
game = bpy.data.objects['SM_' + NAME]; B = game.data.bones
def h(b): return game.matrix_world @ B[b].head_local
ARM = {s: [s + 'UpperArm', s + 'LowerArm', s + 'Hand'] for s in ('Left', 'Right')}
segs = {}
for s, (u, l, hd) in ARM.items():
    tip = h(hd) + (h(hd) - h(l)).normalized() * 0.12
    segs[s] = [(h(u), h(l)), (h(l), h(hd)), (h(hd), tip)]
spine = sorted([(h(b).z, b) for b in ('Hips', 'Spine', 'Chest', 'UpperChest')])
def body_bone(z): return [b for bz, b in spine if bz <= z][-1] if z >= spine[0][0] else 'Hips'
def dist_to_arm(p, s):
    best = 1e9
    for a, b in segs[s]:
        q, t = intersect_point_line(p, a, b); t = min(max(t, 0.0), 1.0)
        best = min(best, (p - (a + (b - a) * t)).length)
    return best

report = {}
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == game]:
    names = {g.index: g.name for g in o.vertex_groups}; moved = 0
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        for s, bones in ARM.items():
            arm_w = [(g.group, g.weight) for g in v.groups if names[g.group] in bones and g.weight > 1e-4]
            if not arm_w or dist_to_arm(p, s) <= MAX_DIST: continue
            total = sum(w for _, w in arm_w)
            for gi, w in arm_w: o.vertex_groups[gi].remove([v.index])
            # below the hips (coat skirts): part to the hips, part to the thigh on that side, so the coat folds onto the lap
            # when sitting instead of hanging under the seat; above: the spine bone at that height
            if p.z < h('Hips').z:
                parts = [('Hips', 0.4 * total), (('Left' if p.x > 0 else 'Right') + 'UpperLeg', 0.6 * total)]
            else:
                parts = [(body_bone(p.z), total)]
            for tgt, w in parts:
                vg = o.vertex_groups.get(tgt) or o.vertex_groups.new(name=tgt)
                cur = next((g.weight for g in v.groups if g.group == vg.index), 0.0)
                vg.add([v.index], cur + w, 'REPLACE')
            moved += 1
    report[o.name] = moved
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print('REPORT' + json.dumps(dict(name=NAME, max_dist=MAX_DIST, moved_vertices=report)))
