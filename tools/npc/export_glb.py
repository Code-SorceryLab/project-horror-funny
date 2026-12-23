"""Open a matched NPC .blend (no auto-run scripts), keep the meshes, make sure the portrait texture is present, export a GLB for rig_humanoid.py."""
import bpy, os, sys
argv = sys.argv[sys.argv.index('--') + 1:]
SHEET, OUT = argv[0], argv[1]
DROP = set(argv[2].split(',')) if len(argv) > 2 else set()   # object names to leave out (a hat kept as its own part)
for im in bpy.data.images:
    path = bpy.path.abspath(im.filepath)
    print('IMAGE', im.name, 'packed' if im.packed_file else 'not packed', 'exists' if os.path.exists(path) else 'missing', list(im.size))
    if not im.packed_file and not os.path.exists(path) and os.path.exists(SHEET):
        im.filepath = SHEET; im.reload()
        print('RELINKED', im.name, '->', SHEET, list(im.size))
    im.pack()
# the FBX exporter only links a texture that feeds a Principled BSDF: the portrait material wires the image straight to the output
for m in bpy.data.materials:
    if not m.use_nodes: continue
    nt = m.node_tree; tex = [n for n in nt.nodes if n.type == 'TEX_IMAGE' and n.image]
    if not tex or any(n.type == 'BSDF_PRINCIPLED' and n.outputs['BSDF'].is_linked for n in nt.nodes): continue
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled'); bsdf.inputs['Roughness'].default_value = 1.0
    nt.links.new(tex[0].outputs['Color'], bsdf.inputs['Base Color']); nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    print('REWIRED', m.name, '->', tex[0].image.name, 'as Base Color')
# keep each mesh's world placement before the parent empties go (the rig script deletes every non-mesh object)
for o in bpy.data.objects:
    if o.type == 'MESH' and o.parent:
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
for o in list(bpy.data.objects):
    if o.type != 'MESH' or o.name in DROP: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True)
print('EXPORTED', OUT, len(bpy.context.selected_objects), 'meshes')
