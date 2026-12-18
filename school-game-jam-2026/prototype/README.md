# OTU Closed House: RE1-style 3D prototype

A short playable slice of the game jam design in 3D. It uses fixed cameras with hard cuts and tank controls, as in the first Resident Evil. The look is PS1 and VHS, in the style of Puppet Combo and Chilla's Art. Only the general style is shared: all models, textures, sounds, text and the logo are original.

Run `res://prototype/proto_main.tscn` (F6 in the editor). The game's own main scene does not change.

## What is in it

| Part | Where | Notes |
|---|---|---|
| Studio logo sting | `proto_sequences.gd` `logo()`, `proto_rooms.gd` `logo_set()` | Code & Sorcery Lab, 7.5 s, 4:3 with VHS tracking. Sound: `logo_sting.wav` |
| Warning card | `warning()` | Flashing lights, loud noises, academic deadlines |
| Title screen | `title()` | The 3D atrium at night. A still figure comes closer at each tear in the tape; whispers on each item; EXIT reads STAY. New game, Continue, Filter, Display, Size, Exit |
| Intro | `intro()` | Camcorder view of the open house: the professors on their coffee break (`drink_coffee` clip, cups in hand). They start to drink in step, freeze, drop their cups, turn to the camera and go green; Cris speaks in his own voice, then in the thing's. Mariana lunges at the lens |
| Rooms | `proto_rooms.gd` | Atrium (hub), office hallway, chemistry lab SCI 3620, stairwell. After the team's night backgrounds and the design document's photos |
| Inventory | `inventory.gd` (autoload `ProtoInventory`), `item_data.gd`, `items/*.tres` | 10 slots. Keys 1 to 0 use a slot. A 3 to 5 s cooldown after each use |
| Items | `items/*.tres`, `item_models.gd` | The 10 items from the design document, each with an icon and a low-poly 3D model |
| Status screen | `proto_status.gd` | [Tab] or [I]: condition, stress, items, Use, Examine (the 3D model turns), Equip |
| HUD | `proto_hud.gd` | Prompt, place name, messages, hotbar, and a camcorder overlay inside the low-res view |
| Enemy | `proto_enemy.gd` | Possessed Cris in the office hallway: he shambles, grabs and bites, and growls from where he is (3D sound). A red pen stab stuns him |
| Cris's puzzle | `proto_puzzle.gd` | "The Red Pen Door" from `Cris_NPC.md`: stamp 6 draft lines KEEP, REPHRASE or REMOVE at the archive terminal. A wrong stamp: Cris appears behind you and a 10 s deadline starts (if it runs out, the real Cris wakes). 3 wrong: the draft resets. Solved: the Lab Key and +15 trust. [H] hint for 5 trust |
| Level 2 | `proto_rooms.gd` `lecture()`, `proto_sequences.gd` | Lecture hall SCI 1350 in the dark: night vision ([N], drains the battery), 14 seated figures whose heads follow you, the USB stick on the podium plays the slides, then the room stands and closes in under red strobes |
| Scares | `proto_game.gd` `_scare_triggers()` | The watcher outside the glass doors, knocks from Ken's office, the TV, the JP scare, the stairwell, the lecture hall chase, and on the title screen a frame of her face and an idle scare after 40 s |
| Scare | `lab_scare()` | Take the access card in the lab, the lights die, and JP is behind you |
| Save | sign-in sheet on the welcome desk | Needs a pen. Writes `user://proto_save.json` |
| Look | `shaders/` | `ps1_world` (vertex snap, affine textures, per-vertex light), `ps1_actor` (characters, green possession), `vhs_post` (dither, colour bleed, tape wobble, tracking, grain), `vhs_overlay` |

## Controls

| Key | Action |
|---|---|
| W A S D or arrows | MODERN controls (default): move where you press, as the camera sees it. TANK (SETTINGS): W/S walk, A/D turn |
| Shift | Run. In TANK: back + Shift is a quick turn |
| E, Space or Enter | Interact |
| Tab or I | Status screen |
| 1 to 0 | Use the item in that slot |
| F or left click | Stab with the red pen (equip it first) |
| N | Camcorder night vision |
| H | Hint (in Cris's puzzle) |
| F11 or Alt+Enter | Full screen |
| Esc | Skip the intro. In the game: SETTINGS (pauses) |

## The slice

1. The welcome desk: the red pen, then sign the sheet to save.
2. The office hallway: knocks from Ken's office, the paper bin, Cris's archive terminal (the puzzle gives the Lab Key), the cookie tin. Taking the tin wakes Cris; the red pen stuns him.
3. The chemistry lab: the energy drink, the H200 access card (the scare), the first aid spray, the USB stick.
4. The card opens the stairwell. Then the dark lecture hall: night vision, the podium, the slides, the chase to the door at the top.

## Display

The 3D view always draws at a third of the window and the overlays are anchored, so it runs at any size and shape (checked at 1280x720, 1024x768, 1920x800 and full screen 3420x2146). The title menu has DISPLAY (window or full screen) and SIZE (1280x720 to 2560x1440); both are saved in `user://proto_settings.cfg`.

## Score and voices

- `assets/sounds/music/`: an original 1980s analog-synth horror score made by `tools/make_score.py` (no samples): `mus_title`, `mus_explore` (mains hum, low pad, far metal), `mus_dark` (lecture hall), `mus_chase` (150 bpm), and harsh stingers (`sting_scare_01..03`, `sting_tape_tear`, `sting_whoosh_hit`).
- Every jump scare goes through `scare()` in `proto_game.gd`: dead air first (`hush()`), then a stinger at full level, a red and white strobe, a hard shake and a torn, crushed picture.
- Cris speaks with his recorded lines (`cutscenes/possessed_cris/voice/`) through a "Possessed" bus (lower pitch, drive, a hall): while he hunts you (from his body, in 3D), when he grabs you, when the pen stuns him, and at the archive terminal. Each line has a subtitle.

## Sounds

New sounds for this slice are in `assets/sounds/sfx/`: knocks, a door rattle, the growl, an alien scream, breathing, a chase loop, night vision on and off, and puzzle stamps. All are original and procedural (no samples, no AI model).

## Settings, tutorial and items

- SETTINGS (title menu, or Esc in the game; `proto_options.gd`): master, music, sound-effect and voice volume (4 buses: Master, Score, SFX, Voice), brightness, MODERN or TANK controls, subtitles, the tape filter, full screen and window size. Saved to `user://proto_settings.cfg`.
- Tutorial: in the first, safe minutes a card at the top right asks for one thing at a time (move, pick up, Tab, N, Esc) and goes once you have done it.
- Every pickup has a warm glint that pulses every 0.8 s (`shaders/glint.gdshader`).
- Items: USE, EXAMINE and DROP on the status screen. A dropped item lies at your feet and keeps its charges. The coffee calms you, a cookie thrown at Cris in a chase stops him for 5 s, the laptop charges the camcorder (+50%), the paper draft gives Cris's review rules, and a key item used at its door opens it.
- Voices: `assets/sounds/voice/` holds stand-in lines for Mariana, JP and the chorus (macOS system voices). Replace them with real reads under the same names.

## Tools and checks

- `godot --headless --path . -s res://prototype/test_proto.gd` runs 105 checks: the items, the inventory (add, full, use, cooldown, remove, save and load), real key presses, Cris's puzzle (right stamps, the reset, the deadline, the hint), every scare, the grab, the lecture hall chase, the anchors, the cameras, the doors and the clips.
- `godot --path . --resolution 1024x768 -s res://prototype/tools/ui_shots.gd -- <dir> <tag>` screenshots the overlays at a window size.
- `godot --path . --resolution 1280x720 -s res://prototype/tools/display_test.gd -- --from=title` checks F11, Alt+Enter, DISPLAY and SIZE in a real window.
- `godot --path . --write-movie shots.avi --fixed-fps 30 res://prototype/tools/trailer_shots.tscn -- shots.json` records the trailer's shots.
- `godot --path . -s res://prototype/tools/cam_shots.gd -- <dir> [room]` renders every fixed camera to PNG.
- `godot --path . res://prototype/proto_main.tscn -- --auto` plays the whole slice hands-free (for videos). `--from=title`, `--from=intro` and `--from=play` start later.
- `tools/make_textures.py` and `tools/make_proto_sounds.py` remake the textures and the synth sounds.
- `tools/make_logo.py` makes the OTU CLOSED HOUSE logo (`assets/ui/otu_logo.png`); `tools/make_dread_textures.py` makes the blood and handprint decals.
- `godot --path . --resolution 1280x720 -s res://prototype/tools/scare_shots.gd -- <dir>` saves frames of the JP walk-up scare.

## Not done yet

- Only one walking enemy type. No block (right click) and no ranged attack.
- Trust exists only for Cris (the puzzle and its hints). Dialogue choices and the 3 endings from the design document are not in this slice.
- No map screen. The Map and Files icons are not used yet.
- The title is a working title from the design document's list.
