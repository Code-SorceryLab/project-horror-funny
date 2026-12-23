#!/bin/bash
# Rebuild one NPC as a single closed surface: remesh and bake, rig, material export, clips, clip check.
# Usage: remesh_person.sh <Name> <NPC dir> <signature> [clip list] [--demo <demo signature>] [--skirt]
set -e
N=$1; D=$2; SIG=$3; CL=$4; T=$(cd "$(dirname "$0")" && pwd); P=$T/pipeline
R=$D/remesh; mkdir -p $R/rig $R/shots $R/anim $R/anim_demo
B="blender -b --factory-startup --python-exit-code 1"
cp $D/rig/${N}_rigged_before_hem.blend.bak $D/rig/${N}_remesh_src.blend   # beside its textures: relative image paths still work
cd $R
$B $D/rig/${N}_remesh_src.blend --python $T/remesh_bake.py -- --name $N --out $R --voxel 0.007 --tris 9000 --close 0.01 --cage 0.012 --ray 0.03 ${THICKEN:+--thicken $THICKEN} > bake_stdout.txt 2>&1
SK=""; for a in "$@"; do [ "$a" = "--skirt" ] && SK="--skirt"; done
rm -f rig/*
$B --python $T/rig_humanoid_safe.py -- --scripts $P --glb ${N}_one.glb --name $N --out rig --shots shots --blend rig/${N}_rigged.blend $SK > rig/rig_stdout.txt 2>&1
$B rig/${N}_rigged.blend --python $T/fix_materials_export.py -- --name $N --out rig > rig/fix_stdout.txt 2>&1
/opt/anaconda3/bin/python3 -I -c "from PIL import Image; p='rig/SM_$N.jpg'; Image.open(p).convert('RGB').save(p, 'JPEG', quality=92)"
if [ -n "$CL" ]; then
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim/${N}_ClipsOnly.fbx anim/shots $CL --signature $SIG --full rig/SM_${N}_animated.fbx > anim/stdout.txt 2>&1
else
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim/${N}_ClipsOnly.fbx anim/shots --signature $SIG --full rig/SM_${N}_animated.fbx > anim/stdout.txt 2>&1
fi
if [ "$5" = "--demo" ]; then
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim_demo/${N}_ClipsOnly.fbx anim_demo/shots ${CL:-queue_idle} --signature $6 --full rig/SM_${N}_demo.fbx > anim_demo/stdout.txt 2>&1
fi
blender -b --factory-startup --python $T/clip_check.py -- rig/SM_${N}_animated.fbx 3 > rig/clip_check.txt 2>&1
echo "$N | $(grep -E '^PARTS IN' bake_stdout.txt | cut -c1-80) | $(grep -E '^REMESH|^FLAT' bake_stdout.txt | tr '\n' ' ') | $(grep SHARED rig/clip_check.txt | cut -c1-34)"
