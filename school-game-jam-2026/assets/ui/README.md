# UI icons

Item and menu icons for the inventory and menus, in a 2000s survival-horror style.
All designs here are original. They do not copy, trace or imitate any Resident Evil or Capcom icon, logo, item, font or layout.
Only the general genre look is shared: a 3D-rendered object on a dark framed tile.

See `source/icons_preview.png` for every file on one sheet.

## Files

| File | Size | Use |
|---|---|---|
| `item_<name>_256.png`, `item_<name>_64.png` | 256x256, 64x64 | Inventory items |
| `menu_<name>_256.png`, `menu_<name>_64.png` | 256x256, 64x64 | Menu buttons |
| `ui_slot_128.png` | 128x128 | Empty inventory slot (same frame as the icons) |
| `ui_cursor_128.png` | 128x128 | Selection cursor. Transparent centre: draw it over a slot or an icon |
| `ui_condition_fine_512x128.png` | 512x128 | Condition monitor, green |
| `ui_condition_caution_512x128.png` | 512x128 | Condition monitor, amber |
| `ui_condition_danger_512x128.png` | 512x128 | Condition monitor, red |
| `source/icons_preview.png` | sheet | Preview of all files. Not for use in game |
| `source/` | | Build scripts. Godot skips this folder (`.gdignore`) |

Items: `cookie_tin`, `red_pen`, `h200_access_card`, `laptop`, `coffee_cup`, `paper_draft`, `lab_key`, `first_aid_spray`, `energy_drink`, `usb_stick`.

Menu: `start`, `continue`, `settings`, `files`, `map`, `inventory`, `save`, `exit`.

## Style rules

- One low-poly object, centred, about 80% of the tile.
- Warm key light from the top left, cool rim light from the back right, soft drop shadow down and to the right.
- Dark charcoal tile with a soft light spot at the top left, film grain, and a thin worn steel frame with 4 corner rivets.
- Plain system fonts only (DIN Condensed Bold, Arial Bold). No brand names, no real logos.
- The 64 px files are composed at 64 px (not shrunk from 256) so the frame stays sharp.

## Rebuild

Needs Blender 4.2 or later and Python 3 with Pillow and NumPy.

```bash
sh source/build.sh assets/ui
```

Run it from `school-game-jam-2026/`. Give the Blender path as a second argument if Blender is not at `/Applications/Blender.app`.
To add an item, add a function and an entry in `SUBJECTS` in `source/items.py`, then rebuild.

## Notes for Godot

- The default 2D texture import settings are correct. Use the 64 px files at 64 px; do not scale them up.
- To pulse the cursor, animate its `modulate` alpha.
- The condition strips are static images. To make the trace move, scroll a copy of the monitor area with a shader or swap the 3 states by health.
