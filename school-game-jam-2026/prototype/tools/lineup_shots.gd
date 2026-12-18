extends SceneTree
## A clean front render of each character (lit, plain backdrop, no tape filter), as reference art.
## Run windowed: godot --path . --resolution 1280x720 -s res://prototype/tools/lineup_shots.gd -- <out dir>

const CAST := [["Mariana", "SM_Mariana"], ["Ken", "SM_Ken"], ["Cris", "SM_Cris"], ["Annie-Lee", "SM_Annie"],
	["Ali", "SM_Ali"], ["Usman", "SM_Usman"], ["JP", "SM_JP"], ["Student", "SM_Student"]]


func _initialize() -> void:
	OS.set_environment("PROTO_TEST", "1")
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://lineup"
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = load("res://prototype/proto_main.tscn").instantiate()
	root.add_child(g)
	for k in 5: await process_frame
	g.apply_filter("clean")
	g.post.set_shader_parameter("darkness", 0.0)
	g.post.set_shader_parameter("vignette", 0.0)
	g.hud.osd("")
	g.env.fog_enabled = false
	g.env.ambient_light_energy = 0.7
	var c := Vector3(500, 0, 0)                      # an empty spot far from the rooms
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 4, 0.1)
	back.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.33, 0.35)
	back.material_override = mat
	g.world.add_child(back)
	back.global_position = c + Vector3(0, 2, -1.2)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	g.world.add_child(key)
	key.global_rotation_degrees = Vector3(-30, 25, 0)
	var cam := Camera3D.new()
	cam.fov = 30.0
	g.world.add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(0, -0.02, -1), Vector3.UP), c + Vector3(0, 1.0, 3.9))
	cam.make_current()
	for who in CAST:
		var m := ProtoLook.spawn("res://assets/characters/%s/%s.fbx" % who, g.world, c, 0.0, "queue_idle")
		ProtoLook.set_param(m, "possession", 0.0)
		for k in 12: await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, who[1]])
		m.queue_free()
		await process_frame
	quit()
