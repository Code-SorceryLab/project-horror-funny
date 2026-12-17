# Characters

Low-poly lab NPCs for Godot 4.8. Each `SM_<Name>.fbx` holds the rigged model **and its animation clips**; Godot imports it as one scene with a Skeleton3D, the mesh and an AnimationPlayer.

| Character | Rig | Height | Clips | Notes |
|---|---|---|---|---|
| Cris | Humanoid, 24 bones | 1.80 m | 7 | `Cris_NPC.md` (voice, stats, puzzle, reward), `Cris_showcase.mp4` |
| Ken | Humanoid, 24 bones | 1.80 m | 7 | Claude spark shirt print |
| Annie-Lee | Humanoid, 24 bones | 1.78 m | 7 | Coat weighted to hips and thighs |
| Ali | Humanoid, 24 bones | 1.80 m | 7 | |
| Usman | Humanoid, 24 bones | 1.79 m | 7 | Hat is its own mesh, `SM_Usman_Hat` |
| Mariana | Humanoid, 24 bones | 1.66 m | 7 | |
| Axolotl | Generic, 16 bones | 0.42 m | 4 | Gills, paws, feet, 2-bone tail |

## Use in Godot

Drag `SM_<Name>.fbx` into a scene (or instance it), then play a clip by its plain name:

```gdscript
@onready var anim: AnimationPlayer = $SM_Cris/AnimationPlayer

func _ready() -> void:
	anim.play("talk_gesture")
```

| People clips (30 fps) | Length | Loops |
|---|---|---|
| `talk_gesture` | 6 s | yes |
| `queue_idle` (standing idle) | 8 s | yes |
| `look_tablet` | 6 s | yes |
| `use_terminal` | 4 s | yes |
| `sit_down` | 1.6 s | no |
| `sit_idle` | 8 s | yes |
| `stand_up` | 1.6 s | no |

Axolotl clips: `idle` (4 s), `waddle` (1.3 s, in place), `wave` (2 s), `happy` (1.3 s, hops); all loop.

- The clips are fitted to each body (seat contact, feet planted, console reach). Props they expect: a seat 0.45 m high whose centre is 0.30 m behind the NPC's start point, and a console 0.98 m high whose front edge is about 0.30 m in front.
- Up is +Y, the feet stand on y = 0, real scale in metres. The model faces **+Z** (Godot's `Vector3.MODEL_FRONT`).
- Usman's hat: hide `SM_Usman_Hat` for no hat.

## What the import does

- `npc_post_import.gd` is the import script of every `SM_<Name>.fbx` (set in its `.import` file). It renames the clips from `SM_<Name>|talk_gesture` to `talk_gesture`, sets the loop modes, and removes the exported `LOD1`/`LOD2` meshes: Godot builds its own LODs from `LOD0` (`meshes/generate_lods`).
- Textures: `SM_<Name>.jpg` (and `SM_Usman_Hat.jpg`) must stay beside the FBX.
- The rigged Blender work files are in each `source/` folder, which has a `.gdignore`: Godot skips them (otherwise it tries to import `.blend` files through Blender).

## Test

```
godot --headless --path . -s res://assets/characters/test_npcs.gd
```

It loads every NPC, plays the clips and checks in world space: no black materials, no extra LOD meshes, 7 (or 4) clips, standing and sitting feet on the floor, sitting hips at seat height, the talking hand moves, the hands reach the console, the Axolotl hops and waddles. It prints `RESULT PASS` or the failures. Passed on Godot 4.8-stable.

## Notes

- Each person agreed to be in the game.
- The Claude spark on Ken's shirt is an Anthropic trademark: check Anthropic's brand guidelines before a commercial release.
