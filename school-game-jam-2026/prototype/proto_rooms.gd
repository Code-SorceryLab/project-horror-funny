class_name ProtoRooms
extends RefCounted
## The prototype's rooms, after the team's night backgrounds and the design document's photos of the
## science building: the atrium (hub), the office hallway and the chemistry lab (SCI 3620). Also the
## small sets for the logo sting, the door transition and the stairwell ending.
## Each room sits at its own spot in one world; doors move the player between them behind a transition.

const ATRIUM := Vector3(0, 0, 0)
const HALL := Vector3(40, 0, 0)
const LAB := Vector3(80, 0, 0)
const STAIRS := Vector3(110, 0, 0)
const LECTURE := Vector3(140, 0, 0)
const LOGO_SET := Vector3(0, 0, 300)
const DOOR_SET := Vector3(0, 0, -300)

const AMBER := Color(1.0, 0.72, 0.42)
const TEAL := Color(0.35, 0.75, 0.8)
const FLUORO := Color(0.92, 0.96, 1.0)


static func build_all(k: ProtoKit) -> Dictionary:
	var out := {}
	out.atrium = atrium(k)
	out.hall = hall(k)
	out.lab = lab(k)
	dread(k)
	out.stairs = stairs(k)
	out.lecture = lecture(k)
	out.logo = logo_set(k)
	out.door = door_set(k)
	return out


# ---------------- atrium ----------------

static func atrium(k: ProtoKit) -> Dictionary:
	k.room = "atrium"
	var c := ATRIUM
	var tile := k.mat("tile_floor", Color(0.85, 0.88, 0.9), 2.0)
	var wall := k.mat("concrete", Color(0.72, 0.74, 0.76), 2.0)
	var ceil_m := k.mat("", Color(0.06, 0.07, 0.08))
	# the shell, with an opening in the south wall for the glass entrance (you can see out)
	k.box(c + Vector3(0, -0.05, 0), Vector3(18.0, 0.1, 14.0), tile)
	k.box(c + Vector3(0, 9.05, 0), Vector3(18.0, 0.1, 14.0), ceil_m, false)
	k.box(c + Vector3(-9.05, 4.5, 0), Vector3(0.1, 9.0, 14.2), wall)
	k.box(c + Vector3(9.05, 4.5, 0), Vector3(0.1, 9.0, 14.2), wall)
	k.box(c + Vector3(0, 4.5, -7.05), Vector3(18.0, 9.0, 0.1), wall)
	k.box(c + Vector3(-5.5, 4.5, 7.05), Vector3(7.0, 9.0, 0.1), wall)
	k.box(c + Vector3(5.5, 4.5, 7.05), Vector3(7.0, 9.0, 0.1), wall)
	k.box(c + Vector3(0, 5.9, 7.05), Vector3(4.0, 6.2, 0.1), wall)
	k.box(c + Vector3(0, -0.06, 9.0), Vector3(6.0, 0.1, 4.0), k.mat("concrete", Color(0.35, 0.36, 0.38), 1.5))   # the steps outside
	k.box(c + Vector3(0, 1.5, 11.0), Vector3(8.0, 3.0, 0.1), k.mat("", Color(0.0, 0.0, 0.0)), false)               # night beyond
	# the tall wood-slat wall at the back, as in the photos
	k.box(c + Vector3(0, 4.5, -6.88), Vector3(6.0, 9.0, 0.18), k.mat("wood_slat", Color.WHITE, 1.5), false)
	# balconies on 2 levels with glass rails, along the sides and the back
	var slab := k.mat("concrete", Color(0.55, 0.56, 0.58), 2.0)
	var glass := k.mat("glass", Color(0.6, 0.85, 0.9), 1.0, TEAL, 0.25)
	for y in [3.0, 6.0]:
		for s in [-1, 1]:
			k.box(c + Vector3(s * 8.1, y, 0), Vector3(1.8, 0.3, 14.0), slab, false)
			k.box(c + Vector3(s * 7.17, y + 0.6, 0.5), Vector3(0.05, 0.9, 13.0), glass, false)
			k.box(c + Vector3(s * 6.0, y, -6.1), Vector3(6.0, 0.3, 1.8), slab, false)
			k.box(c + Vector3(s * 6.0, y + 0.6, -5.17), Vector3(6.0, 0.9, 0.05), glass, false)
			k.box(c + Vector3(s * 7.17, y + 1.07, 0.5), Vector3(0.08, 0.05, 13.0), k.mat("", Color(0.55, 0.38, 0.2)), false)   # wood rail
			for z in [-4.0, -1.0, 2.0, 5.0]:
				k.spot(c + Vector3(s * 8.0, y - 0.2, z), c + Vector3(s * 8.0, 0, z), AMBER, 1.1, 4.0, 35.0)
			k.door(c + Vector3(s * 8.98, y + 0.15, -2.5), -s * PI / 2)                                   # upper-floor doors
	# round concrete columns
	for p in [Vector3(-6.2, 0, -3.2), Vector3(6.2, 0, -3.2), Vector3(-6.2, 0, 2.6), Vector3(6.2, 0, 2.6)]:
		k.cylinder(c + p + Vector3(0, 4.5, 0), 0.36, 9.0, k.mat("concrete", Color(0.8, 0.8, 0.8), 1.5), true, 12)
	# skylight strips and the moon through them
	for x in [-4.5, -1.5, 1.5, 4.5]:
		k.box(c + Vector3(x, 8.94, 0), Vector3(1.2, 0.05, 12.0), k.mat("", TEAL, 1.0, TEAL, 0.6), false)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.45, 0.75, 0.85)
	moon.light_energy = 0.16
	moon.rotation_degrees = Vector3(-62, 25, 0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.set_meta("base", 0.16)
	moon.set_meta("room", "atrium")
	k.root.add_child(moon)
	# doors: west to the office hallway, east to the chem lab, the stairwell (exit) at the back right
	k.door(c + Vector3(-8.97, 0, -1.0), PI / 2, "OFFICES")
	k.door_link(c + Vector3(-8.3, 0, -1.0), "hall", HALL + Vector3(52.2 - 40.0, 0, 0), -PI / 2)
	k.door(c + Vector3(8.97, 0, -1.0), -PI / 2, "SCI 3620")
	k.door_link(c + Vector3(8.3, 0, -1.0), "lab", LAB + Vector3(-5.2, 0, -1.0), PI / 2,
		{"needs": "lab_key", "locked_text": ["Locked. SCI 3620, CHEMISTRY LAB.", "A sticker on the door: KEY IS WITH C. POLITOWSKI (OFFICE 3030)."],
		 "unlock_text": "You use the Lab Key. The lock turns."})
	k.box(c + Vector3(6.0, 1.13, -6.97), Vector3(1.2, 2.3, 0.06), k.mat("", Color(0.55, 0.1, 0.08)), false)    # red stair door
	k.label("STAIRS", c + Vector3(6.0, 2.45, -6.9), 0.0, 44).shaded = false
	k.box(c + Vector3(6.85, 1.2, -6.93), Vector3(0.12, 0.18, 0.04), k.mat("", Color(0.1, 0.1, 0.12), 1.0, Color(1, 0.1, 0.05), 2.0), false)  # card reader
	k.label("EXIT", c + Vector3(6.0, 2.75, -6.9), 0.0, 60, Color(0.3, 1.0, 0.45)).shaded = false
	k.light(c + Vector3(6.0, 2.6, -6.4), Color(0.3, 1.0, 0.45), 0.4, 2.5)
	k.door_link(c + Vector3(6.0, 0, -6.3), "", Vector3.ZERO, 0.0,
		{"needs": "h200_access_card", "end": true, "prompt": "Use the card reader",
		 "locked_text": ["The stairwell door has a card reader.", "It blinks red. STAFF ACCESS ONLY."]})
	# main entrance: glass doors (you can see out), chained from outside
	var see := StandardMaterial3D.new()
	see.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	see.albedo_color = Color(0.45, 0.65, 0.7, 0.18)
	see.roughness = 0.1
	see.cull_mode = BaseMaterial3D.CULL_DISABLED
	k.box(c + Vector3(0, 1.4, 6.97), Vector3(4.0, 2.8, 0.06), see, true)        # the glass is solid: the doors are chained
	k.light(c + Vector3(1.15, 1.9, 7.25), Color(0.55, 0.7, 1.0), 2.6, 2.6)        # a cold light outside, in front of the figure out there
	k.box(c + Vector3(0, 1.4, 6.93), Vector3(0.08, 2.8, 0.06), k.mat("metal"), false)
	for y in [1.0, 1.15, 1.3]:
		k.box(c + Vector3(0, y, 6.9), Vector3(1.4, 0.05, 0.05), k.mat("metal", Color(0.5, 0.5, 0.5)), false, 0.0)
	k.note(c + Vector3(0, 0, 6.2), "Open the main doors", ["The main doors are chained.", "From the outside."])
	var watcher := ProtoLook.spawn("res://assets/characters/Usman/SM_Usman.fbx", k.root, c + Vector3(1.2, 0, 7.7), PI, "queue_idle")   # someone outside
	ProtoLook.set_param(watcher, "possession", 0.85)
	ProtoLook.anim(watcher).speed_scale = 0.0
	# welcome desk for the open house: banner, pamphlets, the red pen and the sign-in sheet (save)
	var d := c + Vector3(-3.5, 0, 4.2)
	k.box(d + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 0.7), k.mat("", Color(0.08, 0.16, 0.36)))
	k.decal(d + Vector3(0, 0.62, -0.36), Vector2(2.3, 0.58), "visitor", PI)
	for x in [-0.25, 0.1, 0.95]:
		k.box(d + Vector3(x, 1.02, 0.05), Vector3(0.22, 0.04, 0.3), k.mat("", Color(0.9, 0.5, 0.15)), false)
	k.box(d + Vector3(-0.7, 1.005, -0.05), Vector3(0.3, 0.01, 0.38), k.mat("paper", Color.WHITE, 1.0, Color.BLACK, 0.0, true), false)
	k.note(d + Vector3(-0.7, 0, -0.8), "Read the sign-in sheet", [], 0.9, {"save": true})
	k.item("red_pen", d + Vector3(0.55, 1.02, -0.1), 0.6)
	var closed := k.label("CLOSED", d + Vector3(0.0, 0.62, -0.38), PI, 150, Color(0.75, 0.05, 0.04))   # scrawled over OPEN HOUSE
	closed.rotation.z = 0.12
	closed.shaded = false
	for p in [Vector3(-1.2, 0, 2.1), Vector3(-0.4, 0, 2.6), Vector3(1.6, 0, 3.3), Vector3(-5.2, 0, -0.4)]:
		k.floor_decal(c + p, Vector2(0.3, 0.4), "paper", randf() * TAU)                                  # pamphlets dropped in a hurry
	var fallen := k.box(c + Vector3(-2.6, 0.22, 2.2), Vector3(0.44, 0.05, 0.42), k.mat("", Color(0.12, 0.3, 0.62)), false)
	fallen.rotation = Vector3(1.4, 0.6, 0.0)
	for z in [-0.4, -1.1, -1.8]:
		k.floor_decal(c + Vector3(-7.8 + z * 0.2, 0, z), Vector2(0.9, 0.9), "slime", z)
	# cafe tables and blue chairs (south-west), sofas (back)
	for p in [Vector3(-7.3, 0, 4.0), Vector3(-7.0, 0, 6.0), Vector3(-3.6, 0, 1.2)]:
		k.cylinder(c + p + Vector3(0, 0.37, 0), 0.05, 0.74, k.mat("metal"), true, 6)
		k.cylinder(c + p + Vector3(0, 0.75, 0), 0.45, 0.04, k.mat("", Color(0.85, 0.85, 0.82)), false, 12)
		k.chair(c + p + Vector3(0.65, 0, 0), -PI / 2)
		k.chair(c + p + Vector3(-0.65, 0, 0.1), PI / 2)
	k.item("coffee_cup", c + Vector3(-7.2, 0.77, 3.85), 0.0)
	for x in [-4.6, 4.6]:
		k.box(c + Vector3(x, 0.25, -5.4), Vector3(2.2, 0.5, 0.8), k.mat("sofa", Color.WHITE, 0.6))
		k.box(c + Vector3(x, 0.6, -5.75), Vector3(2.2, 0.5, 0.15), k.mat("sofa", Color.WHITE, 0.6), false)
	# a TV on the wall with static, and the tour's signs
	k.box(c + Vector3(-8.9, 2.4, 3.0), Vector3(0.08, 0.7, 1.2), k.mat("screen_static", Color(0.7, 0.85, 0.9), 1.0, Color(0.5, 0.8, 0.9), 1.4, true), false, PI / 2)
	k.light(c + Vector3(-8.4, 2.4, 3.0), Color(0.5, 0.8, 0.9), 0.5, 3.0, true)
	var tv_text := k.label("STAY WITH\nTHE GROUP", c + Vector3(-8.84, 2.4, 3.0), PI / 2, 70, Color(0.4, 1.0, 0.5))
	tv_text.shaded = false
	tv_text.visible = false
	k.note(c + Vector3(-8.2, 0, 3.0), "Look at the TV", ["The open-house schedule. 4:30 tour. 5:00 labs. 5:30 coffee with the faculty.", "Under it, one more line keeps typing itself: STAY WITH THE GROUP."])
	var slime := k.floor_decal(c + Vector3(-7.4, 0, -1.4), Vector2(1.6, 1.6), "slime", 0.4)
	k.note(c + Vector3(-7.2, 0, -1.6), "Look at the floor", ["Green slime, still wet. It is warm.", "It goes toward the offices, in two lines. Like heels, dragged."], 0.9)
	# moonlight through the skylights falls in pale patches on the floor (as in the team's backgrounds)
	for p in [Vector3(-4.5, 0, -2.5), Vector3(-1.5, 0, 0.5), Vector3(1.5, 0, -3.0), Vector3(4.5, 0, 1.0), Vector3(-1.5, 0, 4.2), Vector3(3.0, 0, 4.8)]:
		k.glow_patch(c + p, Vector2(1.3, 2.4), TEAL, 0.28)
	for p in [Vector3(-8.4, 2.5, -1.0), Vector3(8.4, 2.5, -1.0), Vector3(6.0, 2.5, -6.4)]:
		k.light(c + p, AMBER, 0.9, 3.2)                                                                   # warm light over each door
	# night lights: dim amber, one flickering
	k.light(c + Vector3(-3.5, 2.8, 3.8), AMBER, 0.7, 5.0)
	k.light(c + Vector3(3.0, 2.8, -2.0), AMBER, 0.5, 6.0, true)
	# fixed cameras: corners high, and a close one at the main doors
	k.cam(c + Vector3(2.6, 1.5, 4.0), c + Vector3(-0.6, 1.2, 6.9), c + Vector3(0, 1, 6.0), Vector3(4.0, 2, 2.0), 60.0)
	# high shots from inside the open void (the balconies would block the wall corners)
	k.cam(c + Vector3(6.6, 5.2, 6.3), c + Vector3(-0.5, 0.0, 0.5), c + Vector3(4.5, 1, 4.0), Vector3(9.0, 2, 6.0), 62.0)
	k.cam(c + Vector3(-6.6, 5.0, 6.3), c + Vector3(-1.5, 0.0, 0.8), c + Vector3(-4.5, 1, 4.0), Vector3(9.0, 2, 6.0), 62.0)
	k.cam(c + Vector3(-1.0, 2.4, 1.6), c + Vector3(-7.2, 0.6, -3.2), c + Vector3(-4.5, 1, -3.0), Vector3(9.0, 2, 8.0), 62.0)
	k.cam(c + Vector3(1.0, 2.4, 1.6), c + Vector3(7.2, 0.6, -3.2), c + Vector3(4.5, 1, -3.0), Vector3(9.0, 2, 8.0), 62.0)
	return {"watcher": watcher, "slime": slime, "desk": d, "tv_text": tv_text, "moon": moon}


# ---------------- office hallway ----------------

static func hall(k: ProtoKit) -> Dictionary:
	k.room = "hall"
	var c := HALL
	var carpet := k.mat("carpet", Color.WHITE, 1.0)
	k.shell(c, 26.0, 2.6, 2.8, k.mat("wall_paint", Color(0.95, 0.93, 0.88), 1.2), carpet, k.mat("ceiling_tile", Color.WHITE, 1.2))
	k.box(c + Vector3(0, 1.4, -1.27), Vector3(26.0, 2.8, 0.06), k.mat("brick", Color.WHITE, 0.6), false)          # brick wall (north)
	k.box(c + Vector3(0, 0.45, 1.27), Vector3(26.0, 0.9, 0.06), k.mat("concrete", Color(0.7, 0.66, 0.56), 0.5), false)  # block wainscot (south)
	k.box(c + Vector3(0, 0.92, 1.22), Vector3(26.0, 0.05, 0.08), k.mat("", Color(0.75, 0.5, 0.25)), false)            # wood handrail
	# end window with the night outside, the professor stands at it
	k.box(c + Vector3(-12.96, 1.5, 0), Vector3(0.04, 1.6, 2.0), k.mat("", Color(0.02, 0.04, 0.08), 1.0, Color(0.06, 0.12, 0.25), 0.8), false)
	k.cylinder(c + Vector3(-12.92, 2.0, 0.5), 0.1, 0.02, k.mat("", Color(0.9, 0.95, 1.0), 1.0, Color(0.8, 0.9, 1.0), 2.0), false, 10).rotation.z = PI / 2
	# posters and a cork board on the brick
	for p in [[Vector3(-8.0, 1.55, -1.22), "poster_a"], [Vector3(-2.5, 1.55, -1.22), "poster_b"], [Vector3(4.0, 1.55, -1.22), "poster_c"]]:
		k.decal(c + p[0], Vector2(0.48, 0.64), p[1])
	k.box(c + Vector3(1.0, 1.5, -1.21), Vector3(1.6, 0.9, 0.03), k.mat("", Color(0.55, 0.4, 0.25)), false)
	k.label("PAPER SEASON\nNO TIME", c + Vector3(1.0, 1.55, -1.18), 0.0, 40, Color(0.95, 0.92, 0.82))
	# office doors (south side) with name plates
	var offices := [[8.0, "3020  K. PU", ["Locked. Someone in there is laughing.", "He has been laughing since you got here."]],
		[3.0, "3030  C. POLITOWSKI", ["Locked. A sticky note: 'Back in 5 min. Do not submit without me.'", "The note is dated three weeks ago."]],
		[-2.0, "3040  A. NESHATI", ["A sign: USABILITY STUDY IN PROGRESS. DO NOT KNOCK.", "Inside, a calm voice is counting down from 100. It is at 12."]],
		[-7.0, "3050  DATA MINING", ["Locked. The door is warm.", "The fans in there are at full speed. Nobody is logged in."]]]
	for o in offices:
		k.door(c + Vector3(o[0], 0, 1.27), PI, o[1])
		if o[0] == 3.0:
			continue                                   # Cris's door: the archive terminal beside it (the puzzle)
		k.note(c + Vector3(o[0], 0, 0.7), "Try the door", o[2], 0.8, {"sound": "puzzle_lock_click"})
	k.box(c + Vector3(3.9, 1.3, 1.22), Vector3(0.42, 0.34, 0.08), k.mat("", Color(0.15, 0.16, 0.17)), false, PI)
	k.box(c + Vector3(3.9, 1.32, 1.175), Vector3(0.34, 0.24, 0.02), k.mat("screen_static", Color(0.4, 1.0, 0.5), 1.0, Color(0.3, 1.0, 0.45), 1.6, true), false, PI)
	k.light(c + Vector3(3.9, 1.3, 0.9), Color(0.4, 1.0, 0.5), 0.4, 1.8)
	k.interactables.append({"kind": "puzzle", "room": "hall", "pos": c + Vector3(3.6, 0, 0.7), "radius": 0.9, "prompt": "Use the archive terminal"})
	k.door(c + Vector3(12.97, 0, 0), -PI / 2, "ATRIUM")
	k.door_link(c + Vector3(12.3, 0, 0), "atrium", ATRIUM + Vector3(-8.0, 0, -1.0), PI / 2)
	# recycling bins (the paper draft is in the paper bin), a bench with the cookie tin
	var bins := [["sign_paper", Color(0.15, 0.3, 0.6)], ["sign_cans", Color(0.15, 0.3, 0.6)], ["sign_waste", Color(0.15, 0.15, 0.17)]]
	for i in 3:
		var bp := c + Vector3(11.6 - i * 0.55, 0, -0.95)
		k.box(bp + Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.5), k.mat("", bins[i][1]))
		k.decal(bp + Vector3(0, 0.75, 0.26), Vector2(0.42, 0.16), bins[i][0])
	k.item("paper_draft", c + Vector3(11.6, 0.91, -0.95), 0.3, {"prompt": "Search the paper bin"})
	k.box(c + Vector3(-0.5, 0.42, -1.0), Vector3(1.6, 0.06, 0.42), k.mat("cabinet", Color(0.9, 0.8, 0.7), 0.8))      # bench
	for x in [-1.1, 0.1]:
		k.box(c + Vector3(x, 0.2, -1.0), Vector3(0.06, 0.4, 0.4), k.mat("metal"), false)
	k.item("cookie_tin", c + Vector3(-0.8, 0.45, -1.0), 0.3)
	k.floor_decal(c + Vector3(-6.0, 0, 0.1), Vector2(1.2, 1.2), "slime", 1.1)
	for x in [-3.0, 0.0, 6.5, 9.5]:
		k.floor_decal(c + Vector3(x, 0, -0.2 + 0.3 * sin(x)), Vector2(0.8, 0.8), "slime", x)                 # it was dragged this way
	for p in [Vector3(5.2, 0, 0.6), Vector3(5.6, 0, 0.3), Vector3(-1.5, 0, 0.7)]:
		k.floor_decal(c + p, Vector2(0.3, 0.4), "paper", randf() * TAU)
	# strip lights: one dead where he waits, two flicker
	for x in [11.0, 7.5, 4.0, 0.5, -3.0, -6.5, -10.0]:
		k.strip_light(c + Vector3(x, 2.77, 0), 0.0, FLUORO, 0.55, 4.0, x == 0.5 or x == -6.5, x == -10.0)
	# fixed cameras along the hallway (zones in x, full width)
	k.cam(c + Vector3(-9.5, 1.3, 0.9), c + Vector3(-12.5, 1.4, -0.2), c + Vector3(-11.0, 1, 0), Vector3(4.0, 2, 2.6), 62.0)
	k.cam(c + Vector3(12.6, 2.5, 1.0), c + Vector3(4.0, 0.9, -0.3), c + Vector3(10.0, 1, 0), Vector3(6.0, 2, 2.6))
	k.cam(c + Vector3(1.5, 2.5, -1.0), c + Vector3(8.0, 0.9, 0.3), c + Vector3(4.0, 1, 0), Vector3(6.0, 2, 2.6))
	k.cam(c + Vector3(1.5, 2.4, 1.0), c + Vector3(-5.5, 0.9, -0.3), c + Vector3(-2.0, 1, 0), Vector3(6.0, 2, 2.6))
	k.cam(c + Vector3(-12.2, 2.4, -1.0), c + Vector3(-5.0, 0.9, 0.4), c + Vector3(-7.0, 1, 0), Vector3(4.0, 2, 2.6))
	return {}


# ---------------- chemistry lab ----------------

static func lab(k: ProtoKit) -> Dictionary:
	k.room = "lab"
	var c := LAB
	k.shell(c, 12.0, 9.0, 3.2, k.mat("wall_paint", Color(0.9, 0.88, 0.8), 1.2), k.mat("lab_floor", Color.WHITE, 1.0), k.mat("concrete", Color(0.5, 0.5, 0.52), 1.5))
	# fume hoods along the back wall; one still glows
	var hood_x := [-3.0, -0.8, 1.4, 3.6]
	for i in hood_x.size():
		var hp := c + Vector3(hood_x[i], 0, -4.05)
		k.box(hp + Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 0.8), k.mat("hood_panel", Color.WHITE, 1.0, Color.BLACK, 0.0, true))
		k.box(hp + Vector3(0, 0.93, 0), Vector3(2.0, 0.06, 0.82), k.mat("lab_bench"), false)
		k.box(hp + Vector3(0, 2.3, 0), Vector3(2.0, 0.6, 0.8), k.mat("hood_panel", Color.WHITE, 1.0, Color.BLACK, 0.0, true), false)
		var lit := i == 2
		k.box(hp + Vector3(0, 1.5, 0.38), Vector3(1.8, 1.0, 0.03), k.mat("glass", Color(0.7, 1.0, 1.0) if lit else Color(0.5, 0.6, 0.6), 1.0, TEAL, 1.6 if lit else 0.1), false)
		k.box(hp + Vector3(0, 1.5, -0.3), Vector3(1.9, 1.1, 0.1), k.mat("", Color(0.1, 0.12, 0.12)), false)
		if lit:
			k.light(hp + Vector3(0, 1.5, 0.8), TEAL, 1.0, 3.5)
	# two lab islands with black tops and gas taps
	for x in [-2.0, 2.0]:
		var ip := c + Vector3(x, 0, 0.4)
		k.box(ip + Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 1.3), k.mat("cabinet", Color.WHITE, 0.8))
		k.box(ip + Vector3(0, 0.93, 0), Vector3(3.3, 0.06, 1.4), k.mat("lab_bench"), false)
		for tx in [-1.0, 0.0, 1.0]:
			k.cylinder(ip + Vector3(tx, 1.06, 0), 0.02, 0.2, k.mat("metal"), false, 6)
	k.item("energy_drink", c + Vector3(-2.6, 0.96, 0.6), 0.0)
	for z in [-2.6, -1.8, -1.0]:
		k.floor_decal(c + Vector3(1.4 - (z + 2.6) * 1.2, 0, z), Vector2(0.8, 0.8), "slime", z)          # from the hood to the door
	k.item("h200_access_card", c + Vector3(2.5, 0.965, 0.0), 0.4, {"scare": true})
	# side counter (east) with the first aid kit, a desk (south-west) with the laptop and the USB stick
	k.box(c + Vector3(5.6, 0.45, 1.5), Vector3(0.7, 0.9, 3.0), k.mat("cabinet", Color.WHITE, 0.8))
	k.box(c + Vector3(5.6, 0.93, 1.5), Vector3(0.75, 0.06, 3.0), k.mat("lab_bench"), false)
	k.box(c + Vector3(5.94, 1.6, 2.2), Vector3(0.1, 0.5, 0.6), k.mat("", Color(0.92, 0.92, 0.9)), false)
	k.box(c + Vector3(5.88, 1.6, 2.2), Vector3(0.02, 0.3, 0.08), k.mat("", Color(0.85, 0.1, 0.1)), false)
	k.box(c + Vector3(5.88, 1.6, 2.2), Vector3(0.02, 0.08, 0.3), k.mat("", Color(0.85, 0.1, 0.1)), false)
	k.item("first_aid_spray", c + Vector3(5.6, 0.96, 2.2), 0.0)
	k.desk(c + Vector3(-4.6, 0, 3.4), PI, false)
	k.item("laptop", c + Vector3(-4.4, 0.75, 3.4), PI)
	k.item("usb_stick", c + Vector3(-5.0, 0.75, 3.3), 0.7)
	# wall details: periodic table, eyewash, extinguisher, exit sign, ducts
	k.decal(c + Vector3(0.5, 1.9, 4.44), Vector2(2.4, 1.2), "periodic", PI)
	k.cylinder(c + Vector3(-5.85, 0.35, -1.5), 0.09, 0.5, k.mat("", Color(0.8, 0.1, 0.08)), false, 8)
	k.box(c + Vector3(-5.92, 1.3, 0.2), Vector3(0.12, 0.4, 0.5), k.mat("", Color(0.9, 0.85, 0.15)), false)
	k.box(c + Vector3(-5.9, 1.64, 0.2), Vector3(0.04, 0.16, 0.5), k.mat("", Color(0.05, 0.5, 0.22)), false)
	k.label("EYEWASH", c + Vector3(-5.86, 1.64, 0.2), PI / 2, 30, Color(0.97, 0.97, 0.95))
	k.note(c + Vector3(-5.3, 0, 0.2), "Read the sign", ["EYEWASH STATION.", "The basin is full of green slime. The tap is still running."], 0.8)
	for z in [-2.0, 1.5]:
		var duct := k.cylinder(c + Vector3(0, 2.85, z), 0.22, 12.0, k.mat("metal", Color(0.8, 0.8, 0.82), 1.0), false, 8)
		duct.rotation.z = PI / 2
	k.door(c + Vector3(-5.97, 0, -1.0), PI / 2, "ATRIUM")
	k.door_link(c + Vector3(-5.3, 0, -1.0), "atrium", ATRIUM + Vector3(8.0, 0, -1.0), -PI / 2)
	k.label("EXIT", c + Vector3(-5.92, 2.5, -1.0), PI / 2, 50, Color(0.3, 1.0, 0.45)).shaded = false
	k.strip_light(c + Vector3(-2.0, 3.17, 0.4), 0.0, FLUORO, 0.5, 5.0, true)
	k.strip_light(c + Vector3(2.0, 3.17, 0.4), 0.0, FLUORO, 0.4, 5.0, false, true)
	k.light(c + Vector3(-5.3, 2.4, -1.0), Color(1.0, 0.2, 0.1), 0.35, 3.0)
	k.cam(c + Vector3(1.0, 1.75, -1.2), c + Vector3(1.4, 1.35, -4.2), c + Vector3(1.4, 1, -3.0), Vector3(3.0, 2, 1.8), 58.0)
	k.cam(c + Vector3(-5.6, 3.0, 4.1), c + Vector3(0.5, 0.5, -1.5), c + Vector3(-3.0, 1, 0), Vector3(6.0, 2, 9.0))
	k.cam(c + Vector3(5.6, 3.0, 4.1), c + Vector3(-0.5, 0.5, -1.5), c + Vector3(3.0, 1, 0), Vector3(6.0, 2, 9.0))
	return {"stalker_spot": c + Vector3(1.4, 0, -3.45)}


# ---------------- dread: horror set dressing ----------------

## Each piece has its own light, so it reads from the fixed cameras in the dark rooms.
static func dread(k: ProtoKit) -> void:
	var red_paint := k.mat("", Color(0.55, 0.02, 0.02))
	# atrium: STAY WITH THE GROUP across the wood wall, in red paint that ran
	k.room = "atrium"
	var a := ATRIUM
	var w := k.label("STAY WITH\nTHE GROUP", a + Vector3(0.2, 2.7, -6.765), 0.0, 170, Color(0.62, 0.03, 0.02))
	w.rotation.z = -0.04
	w.shaded = false                     # wet paint catches what little light there is: it must read in the dark
	for r in [[-1.7, 0.7], [-0.5, 1.0], [0.6, 0.55], [1.5, 0.9], [2.1, 0.6]]:
		k.box(a + Vector3(r[0], 2.25 - r[1] * 0.5, -6.772), Vector3(0.035, r[1], 0.01), red_paint, false)
	k.spot(a + Vector3(0.2, 0.25, -5.2), a + Vector3(0.2, 2.6, -6.8), Color(1.0, 0.3, 0.22), 1.6, 7.0, 38.0)
	# a body under a sheet by the stairs, feet out, in a pool; one cold light that will not stay on
	var sheet := k.mat("", Color(0.8, 0.8, 0.76))
	var yaw := 0.35
	var along := Vector3(-cos(yaw), 0, sin(yaw))
	var bp := a + Vector3(4.0, 0.2, -5.3)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.7
	body.mesh = cap
	body.material_override = sheet
	body.position = bp
	body.rotation = Vector3(0, yaw, PI / 2)
	k.root.add_child(body)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.17
	sph.height = 0.3
	head.mesh = sph
	head.material_override = sheet
	head.position = bp + along * 0.92 + Vector3(0, 0.02, 0)
	k.root.add_child(head)
	for s in [-1, 1]:
		var side: Vector3 = Vector3(along.z, 0, -along.x) * 0.1 * s
		k.box(bp - along * 0.95 + side + Vector3(0, -0.06, 0), Vector3(0.12, 0.14, 0.26), k.mat("", Color(0.08, 0.08, 0.09)), false, yaw)
	k.floor_decal(a + Vector3(4.0, 0, -5.2), Vector2(1.9, 1.9), "blood", 0.4)
	k.light(a + Vector3(4.0, 2.3, -5.0), Color(0.75, 0.85, 1.0), 1.0, 3.5, true)
	# the faculty's cups, where they dropped them, and what spilled
	for i in 8:
		var cup := ProtoItemModels.make("coffee_cup")
		var cp := a + Vector3(-2.5 + i * 0.62, 0.045, -0.55 + float((i * 7) % 5) * 0.12)
		cup.position = cp
		cup.rotation = Vector3(PI / 2, i * 0.9, 0)
		k.root.add_child(cup)
		k.floor_decal(cp + Vector3(0.14, 0, 0.05), Vector2(0.42, 0.42), "blood", i * 1.3)
	k.light(a + Vector3(-0.3, 2.6, -0.6), Color(1.0, 0.85, 0.6), 0.7, 4.0, true)
	# hall: handprints along the wall toward Cris's office, and on his door
	k.room = "hall"
	var h := HALL
	for i in 7:
		k.decal(h + Vector3(10.0 - i * 1.1, 1.05 + float(i % 2) * 0.3, -1.212), Vector2(0.34, 0.34), "hand", 0.0)
	k.decal(h + Vector3(3.2, 1.35, 1.16), Vector2(0.3, 0.3), "hand", PI)
	k.decal(h + Vector3(2.8, 1.1, 1.16), Vector2(0.3, 0.3), "hand", PI)
	k.light(h + Vector3(3.0, 2.3, 0.8), Color(1.0, 0.22, 0.16), 0.8, 2.6, true)
	# lab: GOGGLES ON, over and over, on the wall behind the benches
	k.room = "lab"
	var l := LAB
	var g := k.label("GOGGLES ON\nGOGGLES ON\nGOGGLES ON\nGOGGLES ON", l + Vector3(-3.3, 1.95, -4.43), 0.0, 64, Color(0.62, 0.03, 0.02))
	g.rotation.z = 0.03
	g.shaded = false
	k.spot(l + Vector3(-3.3, 0.4, -3.3), l + Vector3(-3.3, 1.95, -4.5), Color(1.0, 0.3, 0.24), 1.2, 5.0, 38.0)
	k.floor_decal(l + Vector3(1.9, 0, -2.85), Vector2(1.1, 1.1), "blood", 1.2)


# ---------------- lecture hall SCI 1350 (level 2: the dark) ----------------

## Height of the tiered floor at z (local): rows rise from the stage (z -5.7) to the back (z 8.6).
static func lecture_floor(z_local: float) -> float:
	return clampf((z_local + 5.7) * (3.15 / 14.3), 0.0, 3.15)


static func lecture(k: ProtoKit) -> Dictionary:
	k.room = "lecture"
	var c := LECTURE
	var wood := k.mat("wood_slat", Color(0.8, 0.7, 0.6), 1.5)
	k.shell(c, 16.0, 18.0, 7.5, k.mat("concrete", Color(0.5, 0.5, 0.52), 2.0), k.mat("carpet", Color(0.6, 0.65, 0.8), 1.0), k.mat("", Color(0.05, 0.05, 0.06)))
	for s in [-1, 1]:
		k.box(c + Vector3(s * 7.94, 2.0, 0), Vector3(0.1, 4.0, 18.0), wood, false)
	# the stage: chalkboards, the projector screen, a podium with a laptop, doors either side
	k.box(c + Vector3(-3.2, 1.6, -8.93), Vector3(4.0, 1.4, 0.06), k.mat("", Color(0.06, 0.12, 0.1)), false)
	k.box(c + Vector3(3.2, 1.6, -8.93), Vector3(4.0, 1.4, 0.06), k.mat("", Color(0.06, 0.12, 0.1)), false)
	var screen := k.box(c + Vector3(0, 4.1, -8.9), Vector3(6.0, 3.0, 0.04), k.mat("", Color(0.08, 0.1, 0.12), 1.0, Color(0.2, 0.3, 0.35), 0.4), false)
	var slide := k.label("", c + Vector3(0, 4.1, -8.85), 0.0, 120, Color(0.85, 0.95, 1.0))
	slide.shaded = false
	slide.pixel_size = 0.006
	slide.width = 900.0
	slide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var screen_light := k.light(c + Vector3(0, 3.5, -7.0), Color(0.6, 0.8, 1.0), 0.0, 9.0)
	k.box(c + Vector3(1.8, 0.55, -7.4), Vector3(0.9, 1.1, 0.6), k.mat("cabinet", Color(0.8, 0.7, 0.6), 0.8))
	var lap := ProtoItemModels.make("laptop")
	lap.position = c + Vector3(1.8, 1.1, -7.45)
	lap.rotation.y = PI
	k.root.add_child(lap)
	k.interactables.append({"kind": "podium", "room": "lecture", "pos": c + Vector3(1.8, 0, -6.7), "radius": 1.0, "prompt": "Use the podium laptop",
		"lines": ["The podium laptop is awake. The screen says: INSERT PRESENTATION.", "You need the USB stick."]})
	for s in [-1, 1]:
		k.door(c + Vector3(s * 7.0, 0, -8.97), 0.0)
		k.label("EXIT", c + Vector3(s * 7.0, 2.5, -8.9), 0.0, 40, Color(0.3, 1.0, 0.45)).shaded = false
	# the tiers: visual steps, an invisible ramp to walk on, long desks in 2 blocks with a centre aisle
	var seats: Array[Vector3] = []
	for r in 9:
		var z := -5.0 + r * 1.4
		var y := lecture_floor(z)
		k.box(c + Vector3(0, y / 2.0, z), Vector3(16.0, maxf(y, 0.02), 1.4), k.mat("carpet", Color(0.55, 0.6, 0.75), 1.0), false)
		k.box(c + Vector3(0, y + 0.01, z + 0.66), Vector3(16.0, 0.02, 0.06), k.mat("", Color(0.9, 0.8, 0.2), 1.0, Color(0.9, 0.8, 0.2), 0.4), false)   # step nosing
		if r < 8:
			for s in [-1, 1]:
				var dx: float = s * 3.75
				k.box(c + Vector3(dx, y + 0.75, z - 0.45), Vector3(5.3, 0.05, 0.45), k.mat("cabinet", Color(0.9, 0.75, 0.55), 0.8))
				k.box(c + Vector3(dx, y + 0.4, z - 0.66), Vector3(5.3, 0.7, 0.04), k.mat("cabinet", Color(0.7, 0.55, 0.4), 0.8))
				for kx in [-2.0, -0.7, 0.6, 1.9]:
					k.chair(c + Vector3(dx + kx, y, z + 0.15), PI, Color(0.1, 0.25, 0.55))
					if r >= 1 and r <= 6:
						seats.append(c + Vector3(dx + kx, y, z - 0.15))
	var ramp := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var length := sqrt(14.3 * 14.3 + 3.15 * 3.15)
	shape.size = Vector3(16.0, 0.2, length)
	col.shape = shape
	ramp.add_child(col)
	k.root.add_child(ramp)
	ramp.position = c + Vector3(0, 3.15 / 2.0 - 0.1, (-5.7 + 8.6) / 2.0)
	ramp.rotation.x = -atan2(3.15, 14.3)
	k.box(c + Vector3(0, 3.15 - 0.1, 8.8), Vector3(16.0, 0.2, 0.4), k.mat("carpet", Color(0.55, 0.6, 0.75), 1.0))
	# the way in and out: a door at the top of the hall
	k.box(c + Vector3(0, 3.15 + 1.13, 8.97), Vector3(1.2, 2.3, 0.06), k.mat("", Color(0.55, 0.1, 0.08)), false)
	var exit_l := k.label("EXIT", c + Vector3(0, 3.15 + 2.6, 8.9), PI, 50, Color(0.3, 1.0, 0.45))
	exit_l.shaded = false
	k.light(c + Vector3(0, 3.15 + 2.3, 8.3), Color(0.3, 1.0, 0.45), 0.25, 2.5)
	var out_door := k.door_link(c + Vector3(0, 3.15, 8.6), "", Vector3.ZERO, 0.0,
		{"radius": 1.1, "needs": "open_lecture", "prompt": "Open the door", "locked_text": ["The door you came in by is locked.", "From the other side, someone is breathing on the glass."], "final": true})
	# fixed cameras: from the stage up the rows, from the back down to the stage, the podium close
	k.cam(c + Vector3(-6.0, 2.6, -3.0), c + Vector3(2.0, 1.0, -7.5), c + Vector3(0, 1, -6.75), Vector3(16.0, 4, 4.5), 64.0)
	k.cam(c + Vector3(6.0, 2.4, -8.0), c + Vector3(-1.0, 2.0, 0.0), c + Vector3(0, 2, -1.75), Vector3(16.0, 6, 5.5), 64.0)
	k.cam(c + Vector3(-7.2, 4.6, -1.0), c + Vector3(1.0, 2.6, 4.0), c + Vector3(0, 2, 3.25), Vector3(16.0, 8, 4.5), 64.0)
	k.cam(c + Vector3(6.8, 6.0, 8.5), c + Vector3(-1.0, 1.0, -3.0), c + Vector3(0, 3, 7.25), Vector3(16.0, 8, 3.5), 64.0)
	return {"seats": seats, "slide": slide, "screen": screen, "screen_light": screen_light, "out_door": out_door,
		"start": c + Vector3(0.0, 3.15, 7.3), "podium": c + Vector3(1.8, 0, -6.7)}


# ---------------- stairwell (the ending) ----------------

static func stairs(k: ProtoKit) -> Dictionary:
	k.room = "stairs"
	var c := STAIRS
	k.shell(c, 4.0, 8.0, 7.0, k.mat("wall_paint", Color(0.85, 0.82, 0.74), 1.5), k.mat("tile_floor", Color(0.5, 0.5, 0.52), 1.0), k.mat("", Color(0.1, 0.1, 0.1)))
	for i in 14:
		var y := 0.2 * i
		k.box(c + Vector3(0.6, y + 0.1, 2.5 - i * 0.3), Vector3(1.6, 0.2, 0.3), k.mat("", Color(0.08, 0.1, 0.18)))
		k.box(c + Vector3(0.6, y + 0.205, 2.36 - i * 0.3), Vector3(1.6, 0.01, 0.04), k.mat("", Color(0.85, 0.75, 0.2)), false)
	k.box(c + Vector3(0.6, 2.75, -2.75), Vector3(1.6, 0.1, 2.3), k.mat("tile_floor", Color(0.5, 0.5, 0.52), 1.0))
	var rail := k.box(c + Vector3(-0.22, 2.25, 0.55), Vector3(0.04, 0.9, 5.0), k.mat("glass", Color(0.6, 0.85, 0.9), 1.0, TEAL, 0.2), false)
	rail.rotation.x = atan2(2.8, 4.2)                                    # follows the slope of the flight
	k.box(c + Vector3(1.97, 1.8, 1.0), Vector3(0.05, 1.2, 0.08), k.mat("", Color.WHITE, 1.0, Color.WHITE, 2.0), false)
	k.light(c + Vector3(1.6, 1.8, 1.0), FLUORO, 0.5, 4.0, true)
	k.light(c + Vector3(0.6, 4.4, -2.8), Color(0.4, 1.0, 0.5), 0.6, 4.0)
	var cam := Camera3D.new()
	cam.fov = 52.0
	k.root.add_child(cam)
	var eye := c + Vector3(1.85, 0.95, 3.85)                       # right of the flight: the glass rail stays behind it
	cam.global_transform = Transform3D(Basis.looking_at(c + Vector3(0.5, 2.6, -2.6) - eye, Vector3.UP), eye)
	return {"cam": cam, "top": c + Vector3(0.7, 2.8, -2.9), "bottom": c + Vector3(0.35, 0, 3.4)}


# ---------------- logo sting set ----------------

static func logo_set(k: ProtoKit) -> Dictionary:
	k.room = "logo"
	var c := LOGO_SET
	var root := Node3D.new()
	root.position = c
	k.root.add_child(root)
	var neon := func(col: Color, energy := 2.5) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		return m
	# a floor grid that slides toward the camera
	var grid := Node3D.new()
	root.add_child(grid)
	for i in 21:
		var a := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.02, 0.02, 40.0); a.mesh = bm
		a.material_override = neon.call(Color(0.1, 0.9, 0.45), 1.2); a.position = Vector3(-10 + i, -1.2, -10); grid.add_child(a)
		var b := MeshInstance3D.new(); var bm2 := BoxMesh.new(); bm2.size = Vector3(20.0, 0.02, 0.02); b.mesh = bm2
		b.material_override = a.material_override; b.position = Vector3(0, -1.2, -30 + i * 2); grid.add_child(b)
	# stars
	for i in 80:
		var s := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3.ONE * 0.04; s.mesh = sm
		s.material_override = neon.call(Color(0.8, 0.9, 1.0), 1.0)
		s.position = Vector3(randf_range(-12, 12), randf_range(-1, 8), randf_range(-30, -12)); root.add_child(s)
	# the emblem: a faceted wizard hat over a pair of code braces
	var emblem := Node3D.new()
	emblem.position = Vector3(0, 1.15, -4.0)
	root.add_child(emblem)
	var hat := MeshInstance3D.new(); var cone := CylinderMesh.new()
	cone.top_radius = 0.0; cone.bottom_radius = 0.55; cone.height = 1.2; cone.radial_segments = 6; cone.rings = 1
	hat.mesh = cone; hat.position = Vector3(0, 0.55, 0); hat.rotation.z = deg_to_rad(-8)
	hat.material_override = neon.call(Color(0.35, 0.25, 0.85), 1.6); emblem.add_child(hat)
	var brim := MeshInstance3D.new(); var bc := CylinderMesh.new()
	bc.top_radius = 1.0; bc.bottom_radius = 1.0; bc.height = 0.06; bc.radial_segments = 6; bc.rings = 1
	brim.mesh = bc; brim.position = Vector3(0, -0.05, 0); brim.material_override = neon.call(Color(0.25, 0.18, 0.7), 1.4); emblem.add_child(brim)
	var band := MeshInstance3D.new(); var bb := CylinderMesh.new()
	bb.top_radius = 0.5; bb.bottom_radius = 0.56; bb.height = 0.16; bb.radial_segments = 6; bb.rings = 1
	band.mesh = bb; band.position = Vector3(0, 0.08, 0); band.material_override = neon.call(Color(0.95, 0.7, 0.2), 2.0); emblem.add_child(band)
	var braces := Label3D.new(); braces.text = "{  }"; braces.font = ProtoKit.FONT; braces.font_size = 160; braces.pixel_size = 0.004
	braces.position = Vector3(0, -0.45, 0.2); braces.modulate = Color(0.3, 1.0, 0.5); braces.shaded = false; braces.outline_size = 0
	braces.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; emblem.add_child(braces)
	var eyes := Label3D.new(); eyes.text = "•   •"; eyes.font_size = 64; eyes.pixel_size = 0.004; eyes.position = Vector3(0, -0.22, 0.6)
	eyes.modulate = Color(0.4, 1.0, 0.45, 0.0); eyes.shaded = false; eyes.outline_size = 0; emblem.add_child(eyes)
	var word := Label3D.new(); word.text = "CODE & SORCERY"; word.font = ProtoKit.FONT; word.font_size = 120; word.pixel_size = 0.004
	word.position = Vector3(0, -0.15, -3.0); word.shaded = false; word.outline_size = 10; word.outline_modulate = Color(0.05, 0.0, 0.15)
	word.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; root.add_child(word)
	var sub := Label3D.new(); sub.text = "L   A   B"; sub.font = ProtoKit.FONT; sub.font_size = 96; sub.pixel_size = 0.004
	sub.position = Vector3(0, -0.62, -1.8); sub.shaded = false; sub.modulate = Color(0.95, 0.7, 0.2, 0.0); sub.outline_size = 0
	sub.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; root.add_child(sub)
	var cam := Camera3D.new(); cam.fov = 50.0; root.add_child(cam); cam.position = Vector3(0, 0.6, 3.0)
	return {"root": root, "grid": grid, "emblem": emblem, "eyes": eyes, "word": word, "sub": sub, "cam": cam, "braces": braces}


# ---------------- door transition set ----------------

static func door_set(k: ProtoKit) -> Dictionary:
	k.room = "door"
	var c := DOOR_SET
	k.box(c + Vector3(0, 1.15, -0.05), Vector3(1.34, 2.42, 0.08), k.mat("", Color(0.1, 0.1, 0.11)), false)
	k.box(c + Vector3(0, 1.1, -0.06), Vector3(1.04, 2.14, 0.1), k.mat("", Color(0.0, 0.0, 0.0)), false)   # darkness behind
	var hinge := Node3D.new()
	hinge.position = c + Vector3(-0.5, 0, 0.0)
	k.root.add_child(hinge)
	var leaf := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.0, 2.1, 0.06); bm.subdivide_width = 2; bm.subdivide_height = 3
	leaf.mesh = bm
	leaf.material_override = k.mat("door_wood", Color.WHITE, 1.0, Color.BLACK, 0.0, true)
	leaf.position = Vector3(0.5, 1.05, 0.02)
	hinge.add_child(leaf)
	var handle := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(0.14, 0.03, 0.05); handle.mesh = hm
	handle.material_override = k.mat("metal"); handle.position = Vector3(0.88, 1.0, 0.07); hinge.add_child(handle)
	var l := SpotLight3D.new(); l.light_color = AMBER; l.light_energy = 2.2; l.spot_range = 6.0; l.spot_angle = 30.0
	k.root.add_child(l); l.global_transform = Transform3D(Basis.looking_at(Vector3(0, -0.3, -1)), c + Vector3(0, 2.6, 1.6))
	var cam := Camera3D.new(); cam.fov = 50.0; k.root.add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(0, -0.05, -1)), c + Vector3(0, 1.25, 2.6))
	return {"hinge": hinge, "cam": cam, "start": cam.global_transform}
