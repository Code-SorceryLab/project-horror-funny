"""Delete faces that cannot be seen from any direction at rest: the parts of inner clothing layers (a top under a
blazer, a shirt under a jacket, trousers under a coat, the inner shell of a solidified garment). Hidden faces are
what pokes through the outer layer when the body bends, so removing them removes that clipping.
A face is hidden when none of RAYS directions from its centre (over the whole sphere, so the face normal does not
matter) gets out of the model. All skinned meshes are treated (all LODs).
Run: blender -b --factory-startup <Name>_rigged.blend --python hide_inner.py -- [--save]"""
import bpy, bmesh, sys, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

RAYS = 320
SAVE = '--save' in sys.argv
GOLD = math.pi * (3 - math.sqrt(5))
DIRS = []
for i in range(RAYS):                               # an even spread over the sphere (Fibonacci)
    y = 1 - 2 * (i + 0.5) / RAYS; r = math.sqrt(1 - y * y)
    DIRS.append(Vector((math.cos(GOLD * i) * r, y, math.sin(GOLD * i) * r)))


def run(ob):
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    hidden = []
    for f in bm.faces:
        c = f.calc_center_median()
        pts = [c] + [c.lerp(v.co, 0.6) for v in f.verts]       # the centre and points toward each corner: a face seen in part stays
        seen = False
        for q in pts:
            for d in DIRS:
                if tree.ray_cast(q + d * 0.003, d, 5.0)[0] is None:
                    seen = True; break
            if seen: break
        if not seen: hidden.append(f)
    n = len(hidden)
    bmesh.ops.delete(bm, geom=hidden, context='FACES')
    bm.to_mesh(ob.data); ob.data.update(); bm.free()
    print(f"HIDDEN {ob.name}: {n} faces removed, {len(ob.data.polygons)} left")
    return n


arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE' and 'LeftUpperLeg' in o.data.bones)   # the game skeleton
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)]
total = sum(run(o) for o in meshes)
assert meshes, "no skinned mesh"
if SAVE:
    bpy.ops.wm.save_mainfile()
    print("SAVED", bpy.data.filepath)
