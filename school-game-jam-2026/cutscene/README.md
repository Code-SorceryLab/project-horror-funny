# Cutscenes

A cutscene is a 3D scene plus a short script. You write it top to bottom, like a screenplay.

## Make one

1. Make a new 3D scene. Add the actors (NPC `.fbx` files from `assets/characters`), a `Camera3D` for each camera shot, and the lights.
2. Give each node a clear name (`Cris`, `ShotDoor`, `Lamp`). The script finds every node by name.
3. Attach a script to the root:

```gdscript
extends Cutscene

func play() -> void:
	cut("ShotDoor")
	await fade_in()
	await say("Cris", "Hi. Drop by my office.")
	var pick := await choose(["On my way.", "Not now."])
	if pick == 1:
		await say("Cris", "Careful son.", "possessed")
	await fade_out()
```

4. Run the scene. Space, Enter or a click shows the next line. Esc skips the cutscene.

Put `await` in front of a line to wait for it to finish. Without `await`, the line runs while the next one starts.
Always `await` say, choose, caption and the fades.

## Commands

| Command | What it does |
|---|---|
| `say(who, text, style)` | A dialogue line. Styles: `""`, `"uneasy"`, `"possessed"`, `"whisper"` |
| `choose(["A", "B"])` | Player answers. Returns the index of the pick |
| `caption(text, seconds)` | Big centred text |
| `wait(seconds)` | Pause |
| `cut(shot)` / `pan(shot, seconds)` | Hard cut or smooth move to a shot |
| `shake(strength, seconds)` | Camera shake |
| `anim(actor, clip)` / `anim_wait(actor, clip)` | Play a clip (wait for it to end with `anim_wait`) |
| `move(actor, marker, seconds, face, steps)` | Walk to a marker. `steps = "step_soft"` adds footsteps |
| `turn(actor, toward, seconds)` | Turn to a node or by degrees |
| `head_turn(actor, degrees, seconds, tilt, clicks, sound)` | Turn only the head. `clicks = 5, sound = "neck_creak"` turns it in jerky steps |
| `twitch(actor, strength)` | Neck and head jerks on top of any clip |
| `possess(actor, amount, seconds)` | Pale skin, possessed face, glowing eyes |
| `light(name, energy, color, seconds)` / `flicker(name, seconds)` | Light changes |
| `fade_out()` / `fade_in()` / `flash(color)` | Screen fades and flashes |
| `sfx(name, volume_db, pitch)` | Play `assets/sounds/sfx/<name>.wav` |
| `ambience(name)` / `stop_ambience()` | Loop `assets/sounds/ambience/<name>.wav` |

## Voice lines

Put recorded lines in a `voice` folder next to the scene. The file name is the line text in lower case, with
other characters changed to `_` (max 48): `"Careful son."` plays `voice/careful_son.wav`. A line with a file types at
the speed of the voice and has no blips. A line without one uses the text blips.

## Record a video

```bash
godot --path . --write-movie out.avi --fixed-fps 30 res://cutscenes/possessed_cris/possessed_cris.tscn -- --auto --auto-choices=0,1
```

`--auto` plays the cutscene hands-free and quits at the end. `--auto-choices` picks the answers.

## Example

`cutscenes/possessed_cris/` is a full cutscene: Cris at 3 a.m., possessed.
