"""Run the asset pipeline's anim_people.py on one rigged person, then export ONE FBX with the mesh, the rest pose and every clip.
Why: anim_people.py exports the armature alone (no mesh, so no bind pose) while posed on frame 0 of the first clip; importers then
read that pose as the rest pose (arms down), and the clips no longer match the model's A-pose rest. With the meshes in the file the
bind pose is the real A-pose, and Godot or Unity get the model and its clips in one scene.
Run: Blender -b --factory-startup --python-exit-code 1 --python anim_people_full.py -- --scripts <pipeline scripts>
       <SM_Name.fbx> <Name_ClipsOnly.fbx> <shots dir> [clip,clip,...] [--frames n] --full <SM_Name_animated.fbx>"""
import sys, os, runpy, json

argv = sys.argv[sys.argv.index('--') + 1:]
SCRIPTS = argv[argv.index('--scripts') + 1]
FULL = argv[argv.index('--full') + 1]
SIGNATURE = argv[argv.index('--signature') + 1] if '--signature' in argv else None
for flag in ('--scripts', '--full', '--signature'):
    if flag not in sys.argv: continue
    i = sys.argv.index(flag); del sys.argv[i:i + 2]
sys.path.insert(0, SCRIPTS)
runpy.run_path(os.path.join(SCRIPTS, 'anim_people.py'), run_name='__main__')

import bpy
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm]
signature = []
if SIGNATURE:   # the character's own clips (signature_anims.py, beside this file), keyed on the same skeleton
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import signature_anims
    signature = signature_anims.run(arm, SIGNATURE)
clips = [a.name for a in bpy.data.actions if a.use_fake_user]
# static scene = rest pose; every clip still goes in through bake_anim_use_all_actions
arm.animation_data.action = None
for pb in arm.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
bpy.context.scene.frame_set(0)
bpy.ops.object.select_all(action='DESELECT')
for o in [arm] + meshes:
    o.hide_viewport = False; o.hide_set(False); o.hide_render = False; o.select_set(True)
bpy.context.view_layer.objects.active = arm
# textures: never embedded, and only the file name in the FBX (no local paths); the JPG sits beside the FBX
for img in bpy.data.images:
    if img.packed_file: img.unpack(method='REMOVE')
bpy.ops.export_scene.fbx(filepath=FULL, use_selection=True, object_types={'ARMATURE', 'MESH'}, use_armature_deform_only=True,
                         add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X', bake_anim=True, bake_anim_use_all_actions=True,
                         bake_anim_use_nla_strips=False, bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0.0,
                         axis_forward='-Z', axis_up='Y', global_scale=1.0, apply_scale_options='FBX_SCALE_UNITS', apply_unit_scale=True,
                         mesh_smooth_type='FACE', path_mode='STRIP', embed_textures=False)
print('FULL ' + json.dumps(dict(fbx=FULL, meshes=[o.name for o in meshes], clips=clips, signature=signature)))
