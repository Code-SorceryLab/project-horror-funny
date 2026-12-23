"""Rebuild an NPC as one closed surface, so no clothing layers can cross when it is skinned.
All parts of the rest mesh are voxel-remeshed together (the union: inner layers and garment shells disappear),
enclosed inner shells are dropped, the result is decimated to a low-poly count and smooth shaded (hard edges over 40 degrees), UV-unwrapped, and
the original colours and face texture are baked onto it (Cycles, selected to active). Writes a GLB for the rig step
and the baked texture as a PNG.
Run: blender -b --factory-startup <rigged .blend> --python remesh_bake.py -- --name NAME --out <dir> [--voxel 0.009] [--tris 6000] [--tex 2048]"""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index('--') + 1:]
def arg(n, d=None): return argv[argv.index(n) + 1] if n in argv else d
NAME, OUT = arg('--name'), arg('--out')
VOXEL, TRIS, TEX = float(arg('--voxel', 0.009)), int(arg('--tris', 6000)), int(arg('--tex', 2048))
CLOSE = float(arg('--close', 0.01))   # closing radius, m
os.makedirs(OUT, exist_ok=True)

lod0 = bpy.data.objects[f'SM_{NAME}_LOD0']
arm = next(m.object for m in lod0.modifiers if m.type == 'ARMATURE')
arm.data.pose_position = 'REST'
bpy.context.view_layer.update()
# every mesh on the game skeleton at full detail (LOD0 and extra parts such as a hat), joined into one plain copy
parts = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == arm for m in o.modifiers)
         and not o.name.endswith(('_LOD1', '_LOD2', '_src'))]
copies = []
for o in parts:
    c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c)
    for m in list(c.modifiers): c.modifiers.remove(m)
    c.parent = None; c.matrix_world = o.matrix_world.copy(); c.hide_set(False); c.hide_viewport = False
    copies.append(c)
bpy.ops.object.select_all(action='DESELECT')
for c in copies: c.select_set(True)
bpy.context.view_layer.objects.active = copies[0]
if len(copies) > 1: bpy.ops.object.join()
src = copies[0]; src.name = f'{NAME}_parts'
print('PARTS IN', [o.name for o in parts])
bpy.context.view_layer.update()

# 1. a plain copy in world space, then the voxel union
new = src.copy(); new.data = src.data.copy(); new.name = f'{NAME}_one'
bpy.context.scene.collection.objects.link(new)
for m in list(new.modifiers): new.modifiers.remove(m)
new.parent = None; new.matrix_world = src.matrix_world.copy()
new.vertex_groups.clear()
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = new; new.select_set(True)
THICKEN = float(arg('--thicken', 0.0))
if THICKEN > 0:   # thin cloth (coat flaps) below the voxel size would break apart: thicken it inwards first
    sm = new.modifiers.new('thicken', 'SOLIDIFY'); sm.thickness = THICKEN; sm.offset = float(arg('--thicken-offset', -1.0)); sm.use_even_offset = True
    bpy.ops.object.modifier_apply(modifier='thicken')
def remesh():
    rm = new.modifiers.new('remesh', 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = VOXEL; rm.adaptivity = 0.0
    bpy.ops.object.modifier_apply(modifier='remesh')
def push(d):   # move the surface along its normals (out: +, in: -)
    dm = new.modifiers.new('push', 'DISPLACE'); dm.direction = 'NORMAL'; dm.strength = d; dm.mid_level = 0.0
    bpy.ops.object.modifier_apply(modifier='push')
remesh()
# closing: inflate, fuse, deflate, so pockets between layers (narrower than 2 x CLOSE) fill in and cannot fold out
if CLOSE > 0:
    push(CLOSE); remesh(); push(-CLOSE); remesh()
print('REMESH', len(new.data.polygons), 'faces')

# 2. drop loose parts that cannot be seen from outside (the walls of closed gaps between layers)
bm = bmesh.new(); bm.from_mesh(new.data); bm.faces.ensure_lookup_table()
tree = BVHTree.FromBMesh(bm)
parts, seen_face = [], set()
for f in bm.faces:
    if f.index in seen_face: continue
    stack, part = [f], []
    seen_face.add(f.index)
    while stack:
        x = stack.pop(); part.append(x)
        for e in x.edges:
            for y in e.link_faces:
                if y.index not in seen_face: seen_face.add(y.index); stack.append(y)
    parts.append(part)
gold = math.pi * (3 - math.sqrt(5))
dirs = [Vector((math.cos(gold * i) * math.sqrt(1 - (1 - 2 * (i + .5) / 128) ** 2), 1 - 2 * (i + .5) / 128,
               math.sin(gold * i) * math.sqrt(1 - (1 - 2 * (i + .5) / 128) ** 2))) for i in range(128)]
drop = []
random.seed(1)
for part in parts:
    sample = part if len(part) <= 40 else random.sample(part, 40)
    visible = any(tree.ray_cast(f.calc_center_median() + d * 0.002, d, 5.0)[0] is None for f in sample for d in dirs)
    if not visible: drop.extend(part)
bmesh.ops.delete(bm, geom=drop, context='FACES')
bm.to_mesh(new.data); bm.free(); new.data.update()
print('PARTS', len(parts), 'dropped faces', len(drop))

# 3. low poly, flat shaded
tri = sum(len(p.vertices) - 2 for p in new.data.polygons)
dec = new.modifiers.new('decimate', 'DECIMATE'); dec.ratio = min(1.0, TRIS / tri); dec.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier='decimate')
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))   # smooth like the original, hard edges kept at folds
print('DECIMATE', sum(len(p.vertices) - 2 for p in new.data.polygons), 'tris')

# 4. UVs and a material with an empty image to bake into
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
if arg('--unwrap', 'smart') == 'lightmap':
    bpy.ops.uv.lightmap_pack(PREF_CONTEXT='ALL_FACES', PREF_MARGIN_DIV=0.3)   # one island per face: never overlaps
else:
    bpy.ops.uv.smart_project(angle_limit=math.radians(float(arg('--angle', 35))), island_margin=0.01)   # flat patches cannot fold over
bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, margin=0.004)   # smart_project can leave overlaps
bpy.ops.object.mode_set(mode='OBJECT')
img = bpy.data.images.new(f'SM_{NAME}', TEX, TEX)
mat = bpy.data.materials.new(f'{NAME}_baked'); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']; bsdf.inputs['Roughness'].default_value = 0.9
tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color']); nt.nodes.active = tex
new.data.materials.clear(); new.data.materials.append(mat)

# 5. bake the original colours from the faces of the original that can be seen at rest (hidden inner parts, such as
#    pocket insides and inner garment shells, are removed from the bake source so no ray can pick them up)
vis = src.copy(); vis.data = src.data.copy(); vis.name = f'{NAME}_visible'
bpy.context.scene.collection.objects.link(vis)
for m in list(vis.modifiers): vis.modifiers.remove(m)
vis.parent = None; vis.matrix_world = src.matrix_world.copy()
vbm = bmesh.new(); vbm.from_mesh(vis.data); vbm.transform(vis.matrix_world); vtree = BVHTree.FromBMesh(vbm)
dense = [Vector((math.cos(gold * i) * math.sqrt(1 - (1 - 2 * (i + .5) / 320) ** 2), 1 - 2 * (i + .5) / 320,
                 math.sin(gold * i) * math.sqrt(1 - (1 - 2 * (i + .5) / 320) ** 2))) for i in range(320)]
# body skin under the clothes (skin weighted to the pelvis, spine or thighs) shows only through slivers that the
# remesh closes, so it is left out of the source; hands, neck and ankles keep their skin
gname = {g.index: g.name for g in vis.vertex_groups}
under = {'Hips', 'Spine', 'LeftUpperLeg', 'RightUpperLeg'}
def dom(v):
    g = max(vis.data.vertices[v].groups, key=lambda x: x.weight, default=None)
    return gname.get(g.group, '') if g else ''
mats = [m.name.lower() if m else '' for m in vis.data.materials]
hidden = [f for f in vbm.faces if 'skin' in mats[f.material_index] and sum(dom(v.index) in under for v in f.verts) * 2 > len(f.verts)]
print('BAKE SOURCE', len(hidden), 'body-skin faces under clothes left out')
for f in vbm.faces:
    if f in hidden: continue
    c = f.calc_center_median()
    if not any(vtree.ray_cast(q + d * 0.003, d, 5.0)[0] is None for q in [c] + [c.lerp(v.co, 0.6) for v in f.verts] for d in dense):
        hidden.append(f)
vbm.transform(vis.matrix_world.inverted())
bmesh.ops.delete(vbm, geom=hidden, context='FACES'); vbm.to_mesh(vis.data); vbm.free(); vis.data.update()
print('BAKE SOURCE', len(vis.data.polygons), 'visible faces,', len(hidden), 'hidden removed')
for m in vis.data.materials:   # a texture wired elsewhere (an emission input): wire it to Base Color so the colour bake sees it
    if not m or not m.use_nodes: continue
    bs = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    tx = next((n for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and n.outputs['Color'].is_linked), None)
    if bs and tx and not bs.inputs['Base Color'].is_linked:
        m.node_tree.links.new(tx.outputs['Color'], bs.inputs['Base Color'])
        print('REWIRED', m.name, '->', tx.image.name)
src = vis
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = 4; sc.cycles.device = 'CPU'
sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = float(arg('--cage', 0.012)); sc.render.bake.max_ray_distance = float(arg('--ray', 0.03))
sc.render.bake.margin = 3
for o in (src, new): o.hide_set(False); o.hide_render = False; o.hide_viewport = False
bpy.ops.object.select_all(action='DESELECT'); src.select_set(True); new.select_set(True)
bpy.context.view_layer.objects.active = new
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})

# 5b. flat colours: the original materials are flat colours except the face atlas, so each face takes the flat colour of
#     the nearest original surface, painted straight into the texture (no bake noise, no bleed); faces next to a
#     textured material keep the baked pixels
import numpy as np
def to_srgb(c): return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
def flat(m):
    if m is None or not m.use_nodes: return None
    if any(n.type == 'TEX_IMAGE' and n.image and any(o.is_linked for o in n.outputs) for n in m.node_tree.nodes): return None   # textured: keep the bake
    bs = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if bs is None or bs.inputs['Base Color'].is_linked: return None
    return [to_srgb(x) for x in bs.inputs['Base Color'].default_value[:3]]
sbm = bmesh.new(); sbm.from_mesh(src.data); sbm.transform(src.matrix_world); stree = BVHTree.FromBMesh(sbm); sbm.faces.ensure_lookup_table()
smat = [flat(m) for m in src.data.materials]
skin = next((flat(m) for m in src.data.materials if m and 'skin' in m.name.lower() and flat(m)), None)
neck_z = (arm.matrix_world @ arm.data.bones['Neck'].head_local).z if 'Neck' in arm.data.bones else 1e9
px = np.array(img.pixels[:], dtype=np.float32).reshape(TEX, TEX, 4)
nbm = bmesh.new(); nbm.from_mesh(new.data); nbm.transform(new.matrix_world); uvl = nbm.loops.layers.uv.active
painted = 0
for f in nbm.faces:
    loc, nrm, idx, d = stree.find_nearest(f.calc_center_median())
    if idx is None: continue
    mi = sbm.faces[idx].material_index
    col = smat[mi]
    if col is None: continue                                   # a textured source (the face): keep the bake
    # a face across a colour border keeps the bake (a sharp border inside the face); only faces inside one colour are painted
    if any(sbm.faces[stree.find_nearest(v.co)[2]].material_index != mi for v in f.verts): continue
    uv = np.array([[l[uvl].uv.x * TEX, l[uvl].uv.y * TEX] for l in f.loops])
    cen = uv.mean(axis=0); uv = cen + (uv - cen) * (1 + 1.5 / max(np.linalg.norm(uv - cen, axis=1).max(), 1e-6))   # 1.5 px wider: no seams
    x0, y0 = np.floor(uv.min(axis=0)).astype(int); x1, y1 = np.ceil(uv.max(axis=0)).astype(int)
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, TEX - 1), min(y1, TEX - 1)
    if x1 < x0 or y1 < y0: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    inside = np.zeros(gx.shape, bool)
    for k in range(1, len(uv) - 1):                            # fan triangles of the (triangulated) face
        a2, b2, c2 = uv[0], uv[k], uv[k + 1]
        det = (b2[1] - c2[1]) * (a2[0] - c2[0]) + (c2[0] - b2[0]) * (a2[1] - c2[1])
        if abs(det) < 1e-9: continue
        l1 = ((b2[1] - c2[1]) * (gx - c2[0]) + (c2[0] - b2[0]) * (gy - c2[1])) / det
        l2 = ((c2[1] - a2[1]) * (gx - c2[0]) + (a2[0] - c2[0]) * (gy - c2[1])) / det
        inside |= (l1 >= 0) & (l2 >= 0) & (l1 + l2 <= 1)
    ys, xs = np.nonzero(inside)
    px[y0 + ys, x0 + xs, :3] = col; px[y0 + ys, x0 + xs, 3] = 1.0
    painted += 1
img.pixels[:] = px.ravel()
print('FLAT', painted, 'of', len(nbm.faces), 'faces painted with their flat colour')
img.filepath_raw = os.path.join(OUT, f'SM_{NAME}.png'); img.file_format = 'PNG'; img.save()
img.pack()

# 6. GLB of the new mesh only
bpy.ops.object.select_all(action='DESELECT'); new.select_set(True); bpy.context.view_layer.objects.active = new
glb = os.path.join(OUT, f'{NAME}_one.glb')
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True)
print('WROTE', glb, img.filepath_raw)
