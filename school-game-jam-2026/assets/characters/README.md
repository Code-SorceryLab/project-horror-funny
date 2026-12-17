# Characters

Low-poly lab NPCs, rigged in Blender with the asset pipeline's `rig_humanoid.py` (Rigify, heat or voxel-proxy weights, at most 4 weights a vertex, checked by `rig_check.py`).

| Character | Rig | Height | Tris (LOD0 / LOD1 / LOD2) | Files |
|---|---|---|---|---|
| Cris | Humanoid, 24 bones | 1.80 m | 3,392 / 3,392 / 1,800 | `SM_Cris.fbx`, `Cris_Anims.fbx` (7 clips), `Cris_NPC.md` (voice, stats, puzzle, reward), `Cris_showcase.mp4` |
| Ken | Humanoid, 24 bones | 1.80 m | 3,336 / 3,336 / 1,800 | `SM_Ken.fbx` (Claude spark shirt print) |
| Annie-Lee | Humanoid, 24 bones | 1.78 m | 4,696 / 4,696 / 1,800 | `SM_Annie.fbx` (coat weighted to hips and thighs) |
| Ali | Humanoid, 24 bones | 1.80 m | 4,760 / 4,760 / 1,800 | `SM_Ali.fbx` |
| Usman | Humanoid, 24 bones | 1.79 m | 3,968 / 3,968 / 1,800 | `SM_Usman.fbx` (hat as its own mesh `SM_Usman_Hat`), `SM_Usman_nohat.fbx` |
| Mariana | Humanoid, 24 bones | 1.66 m | 4,782 / 4,782 / 1,800 | `SM_Mariana.fbx` |
| Axolotl | Generic, 17 bones | 0.42 m | 3,736 / 1,600 / 800 | `SM_Axolotl.fbx` (body, 6 gills, paws, feet, 2-bone tail) |

Each folder also has the texture (`SM_<Name>.jpg`, keep it beside the FBX), the bone map JSON, the rigged `.blend` work file, and `preview.png`.

## Import in Godot 4

- Godot 4.3+ imports FBX directly. Keep the `.jpg` next to its `.fbx`.
- The rest pose is an A-pose (the arm angle is in `SM_<Name>_humanoid.json`). Check the facing after the first import and turn the root node if needed.
- The Humanoid bone names (Hips, Spine, Chest, UpperChest, Neck, Head, LeftUpperArm, LeftLowerArm, LeftHand, LeftUpperLeg, LeftLowerLeg, LeftFoot, LeftToes, ...) match Godot's `SkeletonProfileHumanoid`. In the Advanced Import Settings, set Skeleton > Retarget > Bone Map to a new BoneMap with `SkeletonProfileHumanoid`; the bones map by name. Then `Cris_Anims.fbx` clips retarget onto every humanoid here.
- Usman's hat is a separate MeshInstance under the skeleton: hide it for no hat.
- LOD0-LOD2 are separate meshes (`SM_<Name>_LOD0` ...): use LOD0, or set up visibility ranges for the others.

## Clips (Cris_Anims.fbx, 30 fps)

talk_gesture (180 f, loop), queue_idle (240, loop), look_tablet (180, loop), use_terminal (120, loop), sit_down (48), sit_idle (240, loop), stand_up (48). The console the hands rest on is 0.98 m high, its front edge 0.30 m ahead; the seat is 0.45 m high, 0.30 m behind.

## Notes

- Each person agreed to be in the game.
- The Claude spark on Ken's shirt is an Anthropic trademark: check Anthropic's brand guidelines before a commercial release.
