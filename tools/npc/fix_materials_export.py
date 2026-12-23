"""Move flat colours from emission to base colour in a rigged NPC and export its FBX again (rig and weights unchanged).
Why: the source blends colour their materials with an emission shader and a black base colour; FBX keeps only the base colour,
so Godot (and Unity) showed every untextured part black. Also points each texture at the JPG beside the FBX.
Run: Blender -b --factory-startup --python-exit-code 1 <NAME>_rigged.blend --python fix_materials_export.py -- --name NAME --out <rig dir>"""
import bpy, sys, os, json

argv = sys.argv[sys.argv.index('--') + 1:]
def arg(n): return argv[argv.index(n) + 1]
NAME, OUT = arg('--name'), arg('--out')
game = bpy.data.objects['SM_' + NAME]
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == game and o.name.startswith('SM_%s_' % NAME)]
hat = [o for o in meshes if o.name.endswith('_Hat')]
fixed = []
for o in meshes:
    for s in o.material_slots:
        m = s.material
        if not m or not m.use_nodes: continue
        p = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not p: continue
        base, em, st = p.inputs['Base Color'], p.inputs['Emission Color'], p.inputs['Emission Strength']
        if not base.is_linked and max(base.default_value[:3]) < 1e-4 and not em.is_linked and st.default_value > 0 and max(em.default_value[:3]) > 1e-4:
            base.default_value = em.default_value; em.default_value = (0, 0, 0, 1); st.default_value = 0.0
            p.inputs['Roughness'].default_value = 0.9; p.inputs['Metallic'].default_value = 0.0
            if m.name not in fixed: fixed.append(m.name)
# texture paths: the JPG beside the FBX (body) and SM_<NAME>_Hat.jpg (hat-only images)
def images(objs): return {n.image for o in objs for s in o.material_slots if s.material and s.material.use_nodes
                          for n in s.material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}
body_imgs = images([o for o in meshes if o not in hat]); hat_imgs = images(hat) - body_imgs
base_path = os.path.abspath(os.path.join(OUT, 'SM_' + NAME))
for img in body_imgs: img.filepath = base_path + '.jpg'
for img in hat_imgs: img.filepath = base_path + '_Hat.jpg'
missing = [i.filepath for i in body_imgs | hat_imgs if not os.path.exists(bpy.path.abspath(i.filepath))]
assert not missing, 'texture files missing: %s' % missing

bpy.ops.object.select_all(action='DESELECT')
for o in [game] + meshes: o.hide_set(False); o.select_set(True)
bpy.context.view_layer.objects.active = game
fbx = base_path + '.fbx'
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={'ARMATURE', 'MESH'},   # the same options as rig_common.export_fbx
                         use_armature_deform_only=True, add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X',
                         bake_anim=False, axis_forward='-Z', axis_up='Y', global_scale=1.0, apply_scale_options='FBX_SCALE_UNITS',
                         apply_unit_scale=True, mesh_smooth_type='FACE', path_mode='RELATIVE', embed_textures=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, '%s_rigged.blend' % NAME))
print('REPORT' + json.dumps(dict(name=NAME, meshes=[o.name for o in meshes], fixed_materials=fixed,
                                 textures=sorted(os.path.basename(i.filepath) for i in body_imgs | hat_imgs), fbx=fbx)))
