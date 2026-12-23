#!/bin/bash
# Rebuild one NPC from its pre-fix rig backup: layer gap, hem and pouch weights, material export, clips, clip check.
# Usage: rebuild_clothes.sh <Name> <NPC dir> <signature name> [clip list] [--demo <demo signature>]
set -e
N=$1; D=$2; SIG=$3; CL=$4; T=$(cd "$(dirname "$0")" && pwd); P=$T/pipeline
cd "$D"
B="blender -b --factory-startup --python-exit-code 1"
cp -p rig/${N}_rigged_before_hem.blend.bak rig/${N}_rigged.blend
$B rig/${N}_rigged.blend --python $T/layer_gap.py -- --save > rig/gap_stdout.txt 2>&1
$B rig/${N}_rigged.blend --python $T/hem_weights.py -- --save > rig/hem_stdout.txt 2>&1
$B rig/${N}_rigged.blend --python $T/fix_materials_export.py -- --name $N --out rig > rig/fix_stdout.txt 2>&1
if [ -n "$CL" ]; then
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim/${N}_ClipsOnly.fbx anim/shots $CL --signature $SIG --full rig/SM_${N}_animated.fbx > anim/stdout.txt 2>&1
else
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim/${N}_ClipsOnly.fbx anim/shots --signature $SIG --full rig/SM_${N}_animated.fbx > anim/stdout.txt 2>&1
fi
if [ "$5" = "--demo" ]; then
  mkdir -p anim_demo
  $B --python $T/anim_people_full.py -- --scripts $P rig/SM_$N.fbx anim_demo/${N}_ClipsOnly.fbx anim_demo/shots ${CL:-queue_idle} --signature $6 --full rig/SM_${N}_demo.fbx > anim_demo/stdout.txt 2>&1
fi
blender -b --factory-startup --python $T/clip_check.py -- rig/SM_${N}_animated.fbx 3 > rig/clip_check.txt 2>&1
echo "$N $(grep -h -E '^GAP .*LOD0' rig/gap_stdout.txt | cut -c5-) | $(grep -c '^BAG' rig/hem_stdout.txt) bags | $(grep SHARED rig/clip_check.txt | cut -c1-40)"
