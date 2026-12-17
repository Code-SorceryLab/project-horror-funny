extends Node3D
## NPC preview: all NPCs in a row with the props their clips expect, cycling the clips. Open preview_npcs.tscn and press F6.
## Each person gets a console (0.98 m, front edge 0.30 m ahead) and a seat (0.45 m, 0.30 m behind), shown only when a clip needs it.

const PEOPLE := ["Cris/SM_Cris", "Ken/SM_Ken", "Annie-Lee/SM_Annie", "Ali/SM_Ali", "Usman/SM_Usman", "Mariana/SM_Mariana", "Wilson/SM_Wilson", "JP/SM_JP"]
const STEPS := [["queue_idle", 3.0], ["talk_gesture", 3.0], ["look_tablet", 3.0], ["use_terminal", 3.0], ["sit_down", 1.6], ["sit_idle", 2.0], ["stand_up", 1.6],
	["signature 1", 3.2], ["signature 2", 3.2]]
const AXOLOTL_STEPS := ["idle", "waddle", "wave", "happy"]
## Each person's own clips (from their character sheets), shown after the shared ones.
const SIGNATURE := {"Cris": ["red_pen_note", "careful_son"], "Ken": ["big_laugh", "thumbs_up"], "Annie-Lee": ["festive_wave", "adjust_glasses"],
	"Ali": ["push_glasses", "think_chin"], "Usman": ["tip_hat", "arms_crossed"], "Mariana": ["present", "adjust_blazer"],
	"Wilson": ["hands_behind_back", "check_watch"], "JP": ["hair_tuck", "shrug"]}
const SPACING := 1.3

var npcs: Array[Dictionary] = []
var label: Label

func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.32, 0.33, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.shadow_enabled = true; add_child(sun)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 8); floor.mesh = pm; add_child(floor)
	var x0 := -SPACING * PEOPLE.size() / 2.0   # the row (people + axolotl) is centred on x = 0
	var x := x0
	for path in PEOPLE + ["Axolotl/SM_Axolotl"]:
		var npc: Node3D = (load("res://assets/characters/%s.fbx" % path) as PackedScene).instantiate()
		npc.position = Vector3(x, 0, 0); add_child(npc)
		var d := {"node": npc, "player": npc.find_children("*", "AnimationPlayer", true, false)[0], "axolotl": path.begins_with("Axolotl"), "who": path.get_slice("/", 0)}
		if not d.axolotl:
			d.console = _box(Vector3(x, 0.49, 0.30 + 0.25), Vector3(0.9, 0.98, 0.5), Color(0.25, 0.27, 0.3))
			d.seat = _box(Vector3(x, 0.425, -0.30), Vector3(0.4, 0.05, 0.4), Color(0.5, 0.28, 0.16))
		npcs.append(d); x += SPACING
	var cam := Camera3D.new(); cam.fov = 55; add_child(cam)
	# close-up of one NPC from the 3/4 front: run with  -- --focus=N  (index in PEOPLE, PEOPLE.size() = Axolotl)
	var focus := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--focus="): focus = int(arg.get_slice("=", 1))
	if focus >= 0:
		var fx := x0 + focus * SPACING
		var small: bool = npcs[focus].axolotl
		cam.position = Vector3(fx + (0.7 if small else 1.4), 0.6 if small else 1.3, 1.5 if small else 3.0)
		cam.look_at(Vector3(fx, 0.25 if small else 0.85, 0))
		for k in npcs.size():   # only the focused NPC and its props
			if k != focus:
				npcs[k].node.visible = false
				if npcs[k].has("console"): npcs[k].console.set_meta("hidden", true); npcs[k].seat.set_meta("hidden", true)
	else:
		cam.position = Vector3(0, 1.25, 7.2); cam.look_at(Vector3(0, 0.85, 0))
	var ui := CanvasLayer.new(); label = Label.new(); label.position = Vector2(30, 20); label.add_theme_font_size_override("font_size", 40); ui.add_child(label); add_child(ui)
	_cycle()

func _box(pos: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; m.mesh = b; m.position = pos
	var mat := StandardMaterial3D.new(); mat.albedo_color = colour; m.material_override = mat; m.visible = false; add_child(m)
	return m

func _cycle() -> void:
	var i := 0
	while true:
		var step: Array = STEPS[i % STEPS.size()]
		label.text = step[0]
		for d in npcs:
			if d.axolotl:
				d.player.play(AXOLOTL_STEPS[i % AXOLOTL_STEPS.size()])
			elif String(step[0]).begins_with("signature"):
				d.player.play(SIGNATURE[d.who][int(String(step[0]).get_slice(" ", 1)) - 1])
				d.console.visible = false
				d.seat.visible = false
			else:
				d.player.play(step[0])
				d.console.visible = step[0] == "use_terminal" and not d.console.has_meta("hidden")
				d.seat.visible = step[0] in ["sit_down", "sit_idle", "stand_up"] and not d.seat.has_meta("hidden")
		await get_tree().create_timer(step[1]).timeout
		i += 1
