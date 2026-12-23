"""Remove the local user name from exported files before they go into a public repo.
- FBX: Blender writes the source .blend path into every FBX header (SrcDocumentUrl). The user name is replaced in place with a
  same-length word, so the binary FBX stays valid.
- .blend: run with Blender to make every external path relative (images, libraries), then save.
Usage:  python3 -I scrub_paths.py <folder> <user name>             (FBX files)
        Blender -b --factory-startup FILE.blend --python scrub_paths.py -- --blend     (one .blend)"""
import sys, os

if '--blend' in sys.argv:
    import bpy
    bpy.ops.file.make_paths_relative()
    for im in bpy.data.images:
        if im.filepath and not im.filepath.startswith('//'):
            im.filepath = '//' + os.path.basename(im.filepath)
    bpy.ops.wm.save_mainfile()
    left = [im.filepath for im in bpy.data.images if im.filepath and not im.filepath.startswith('//')]
    print('BLEND', os.path.basename(bpy.data.filepath), 'absolute paths left:', left)
else:
    folder, user = sys.argv[1], sys.argv[2]
    old = f'/Users/{user}/'.encode(); new = ('/Users/' + 'x' * len(user) + '/').encode()
    for dirpath, _, files in os.walk(folder):
        for f in files:
            if f.lower().endswith('.fbx'):
                p = os.path.join(dirpath, f); data = open(p, 'rb').read()
                if old in data:
                    open(p, 'wb').write(data.replace(old, new))
                left = open(p, 'rb').read().count(user.encode())
                print('FBX', os.path.relpath(p, folder), 'user name left:', left)
