"""Add a hat as its own skinned mesh (100 % on the Head bone) to a character rigged by rig_humanoid.py, and export the FBX again.
Run: Blender -b --factory-startup --python-exit-code 1 <NAME>_rigged.blend --python add_hat.py --
       --scripts <pipeline scripts> --name NAME --hat-blend Hat.blend --hat-object "Newsboy Hat" --out <rig dir> --shots <dir>
In Unity the hat is a separate SkinnedMeshRenderer child: switch its GameObject on or off, or swap it for another hat made the same way.
Textures get their own files: <out>/SM_<NAME>.jpg (body, written by rig_humanoid) and <out>/SM_<NAME>_Hat.jpg (hat), so neither overwrites
the other (rig_common.export_fbx names every image <name>.jpg)."""
import bpy, sys, os, json, math

argv = sys.argv[sys.argv.index('--') + 1:]
def arg(n): return argv[argv.index(n) + 1]
sys.path.insert(0, arg('--scripts'))
import rig_common as C
import rig_check as K
NAME, OUT, SHOTS = arg('--name'), arg('--out'), arg('--shots')
game = bpy.data.objects['SM_' + NAME]
lods = sorted([o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('SM_%s_LOD' % NAME)], key=lambda o: o.name)

old = bpy.data.objects.get('SM_%s_Hat' % NAME)   # a rerun replaces the hat added before
if old: bpy.data.objects.remove(old)
with bpy.data.libraries.load(arg('--hat-blend'), link=False) as (src, dst):
    dst.objects = [arg('--hat-object')]
hat = dst.objects[0]; bpy.context.scene.collection.objects.link(hat)
# bake the world transform into the mesh (Hat.blend keeps the hat's 1.675 m height in its location; the apply operator
# did not take it in a background run, and the armature modifier then put the hat at the feet)
bpy.context.view_layer.update()   # a freshly appended object's matrix_world is identity until the scene updates
hat.data.transform(hat.matrix_world.copy()); hat.parent = None; hat.matrix_world.identity()
assert min(v.co.z for v in hat.data.vertices) > 1.0, 'the hat is not on the head: check its transform'
if '--fit' in argv:   # fit_hat.py's smallest fit: scale about the crown top, then move the band to the hairline
    F = json.load(open(arg('--fit'))); from mathutils import Vector
    pv = Vector(F['pivot']); k = Vector((F['sxy'], F['sxy'], F['sz'])); off = Vector((0, F['dy'], F['dz']))
    for v in hat.data.vertices: v.co = Vector(((v.co - pv)[i] * k[i] for i in range(3))) + pv + off
    hat.data.update()
hat.name = hat.data.name = 'SM_%s_Hat' % NAME

# the FBX exporter only links textures that feed a Principled BSDF
for slot in hat.material_slots:
    m = slot.material
    if not m or not m.use_nodes: continue
    nt = m.node_tree; tex = [n for n in nt.nodes if n.type == 'TEX_IMAGE' and n.image]
    if not tex or any(n.type == 'BSDF_PRINCIPLED' and n.outputs['BSDF'].is_linked for n in nt.nodes): continue
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.inputs['Roughness'].default_value = 1.0
    nt.links.new(tex[0].outputs['Color'], bsdf.inputs['Base Color']); nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])

g = hat.vertex_groups.new(name='Head'); g.add(list(range(len(hat.data.vertices))), 1.0, 'REPLACE')
am = hat.modifiers.new('Armature', 'ARMATURE'); am.object = game
hat.parent = game; hat.matrix_parent_inverse = game.matrix_world.inverted()

# textures: body images keep SM_<NAME>.jpg, hat-only images get SM_<NAME>_Hat.jpg
body_imgs = {n.image for l in lods for s in l.material_slots if s.material and s.material.use_nodes
             for n in s.material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}
hat_imgs = {n.image for s in hat.material_slots if s.material and s.material.use_nodes
            for n in s.material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image} - body_imgs
base = os.path.join(OUT, 'SM_' + NAME)
for img in body_imgs: img.filepath_raw = base + '.jpg'; img.file_format = 'JPEG'; img.save()
for img in hat_imgs: img.filepath_raw = base + '_Hat.jpg'; img.file_format = 'JPEG'; img.save()
assert len(hat_imgs) <= 1, 'more than one hat image: name them apart'

fbx = base + '.fbx'
bpy.ops.object.select_all(action='DESELECT')
for o in [game, hat] + lods: o.hide_set(False); o.select_set(True)
bpy.context.view_layer.objects.active = game
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={'ARMATURE', 'MESH'},   # the same options as rig_common.export_fbx
                         use_armature_deform_only=True, add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X',
                         bake_anim=False, axis_forward='-Z', axis_up='Y', global_scale=1.0, apply_scale_options='FBX_SCALE_UNITS',
                         apply_unit_scale=True, mesh_smooth_type='FACE', path_mode='RELATIVE', embed_textures=False)

# check shot: turn and tilt the head; the hat must stay on it
sc = bpy.context.scene
for o in bpy.data.objects:
    if o.type == 'MESH': o.hide_render = o not in (lods[0], hat)
head = game.pose.bones['Head']
cons = [c.type for pb in game.pose.bones for c in pb.constraints]
cam = sc.camera or bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
if cam.name not in sc.objects: sc.collection.objects.link(cam)
sc.camera = cam; cam.data.type = 'PERSP'; cam.data.lens = 60
sc.render.resolution_x, sc.render.resolution_y = 700, 700
shots = {}
VIEWS = {'hat_rest': ((1.1, -2.2, 1.75), (88, 0, 26)), 'hat_turned': ((1.1, -2.2, 1.75), (88, 0, 26)),
         'hat_front': ((0, -1.6, 1.68), (90, 0, 0)), 'hat_side': ((1.6, 0, 1.68), (90, 0, 90))}
for name, rot in (('hat_rest', (0, 0, 0)), ('hat_turned', (15, 0, 35)), ('hat_front', (0, 0, 0)), ('hat_side', (0, 0, 0))):
    if not cons:
        head.rotation_mode = 'XYZ'; head.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.view_layer.update()
    loc, crot = VIEWS[name]; cam.location = loc; cam.rotation_euler = [math.radians(a) for a in crot]
    sc.render.filepath = os.path.join(SHOTS, '%s_%s.png' % (NAME, name)); bpy.ops.render.render(write_still=True)
    shots[name] = sc.render.filepath
head.rotation_euler = (0, 0, 0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, '%s_rigged.blend' % NAME))
hat_name, hat_tris, n_cons = hat.name, C.tris(hat), len(cons)
tex_names = sorted(os.path.basename(i.filepath_raw) for i in body_imgs | hat_imgs)
chk = K.check_file(fbx, 'humanoid')   # last: it reads the FBX back into a cleared scene
R = dict(hat=hat_name, hat_tris=hat_tris, hat_weights='100 % Head', textures=tex_names,
         fbx=fbx, check_fails=chk['fails'], game_constraints=n_cons, shots=shots)
print('REPORT' + json.dumps(R))
if chk['fails']: print('REFUSED ' + '; '.join(chk['fails'])); sys.exit(1)
