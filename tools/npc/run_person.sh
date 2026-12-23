#!/bin/bash
# Full NPC pipeline for one person: GLB export, rig, material fix, clips. Usage: run_person.sh <Name> <pipeline scripts dir>
set -e
N=$1; S=$2; T=$(cd "$(dirname "$0")" && pwd); D=$(cd "$T/.." && pwd)/$N-NPC
B="blender -b --factory-startup --python-exit-code 1"
cd "$D"
echo "$(date +%T) export"; $B src/$N.blend --python $T/export_glb.py -- none ${N}_matched.glb > rig/export_stdout.txt 2>&1
echo "$(date +%T) rig"; $B --python $T/rig_humanoid_safe.py -- --scripts $S --glb ${N}_matched.glb --name $N --out rig --shots shots --blend rig/${N}_rigged.blend > rig/rig_stdout.txt 2>&1
echo "$(date +%T) materials"; $B rig/${N}_rigged.blend --python $T/fix_materials_export.py -- --name $N --out rig > rig/fix_stdout.txt 2>&1
echo "$(date +%T) clips"; $B --python $T/anim_people_full.py -- --scripts $S rig/SM_$N.fbx anim/${N}_ClipsOnly.fbx anim/shots --full rig/SM_${N}_animated.fbx > anim/stdout.txt 2>&1
echo "$(date +%T) done"
