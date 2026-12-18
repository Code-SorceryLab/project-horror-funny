class_name ProtoItemModels
extends RefCounted
## Low-poly 3D models for the 10 items, built from primitives. Used for pickups in the rooms and
## in the examine view. Sizes are real (metres); the model sits on y = 0.

const SHADER := preload("res://prototype/shaders/ps1_world.gdshader")


static func make(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Item_" + id
	match id:
		"coffee_cup":
			_cyl(n, Vector3(0, 0.06, 0), 0.04, 0.12, _m(Color(0.95, 0.93, 0.88)), 0.032)
			_cyl(n, Vector3(0, 0.07, 0), 0.043, 0.05, _m(Color(0.45, 0.3, 0.18)))        # sleeve
			_cyl(n, Vector3(0, 0.125, 0), 0.044, 0.012, _m(Color(0.15, 0.15, 0.16)))     # lid
		"cookie_tin":
			_cyl(n, Vector3(0, 0.035, 0), 0.11, 0.07, _m(Color(0.75, 0.1, 0.1)), -1.0, 14)
			_cyl(n, Vector3(0, 0.075, 0), 0.115, 0.012, _m(Color(0.85, 0.75, 0.3)), -1.0, 14)
			_box(n, Vector3(0, 0.082, 0), Vector3(0.12, 0.004, 0.05), _m(Color(0.95, 0.95, 0.9)))
		"energy_drink":
			_cyl(n, Vector3(0, 0.065, 0), 0.033, 0.13, _m(Color(0.1, 0.65, 0.25)))
			_cyl(n, Vector3(0, 0.07, 0), 0.034, 0.03, _m(Color(0.1, 0.1, 0.1)))
			_cyl(n, Vector3(0, 0.133, 0), 0.028, 0.006, _m(Color(0.75, 0.75, 0.78)))
		"first_aid_spray":
			_cyl(n, Vector3(0, 0.09, 0), 0.035, 0.18, _m(Color(0.92, 0.92, 0.94)))
			_box(n, Vector3(0, 0.09, 0.034), Vector3(0.04, 0.012, 0.004), _m(Color(0.85, 0.1, 0.1)))
			_box(n, Vector3(0, 0.09, 0.034), Vector3(0.012, 0.04, 0.004), _m(Color(0.85, 0.1, 0.1)))
			_cyl(n, Vector3(0, 0.195, 0), 0.02, 0.03, _m(Color(0.2, 0.7, 0.35)))
		"h200_access_card":
			_box(n, Vector3(0, 0.003, 0), Vector3(0.086, 0.004, 0.054), _m(Color.WHITE, "card"), true)
			_box(n, Vector3(0, 0.0, -0.032), Vector3(0.012, 0.002, 0.02), _m(Color(0.9, 0.45, 0.1)))   # lanyard clip
		"lab_key":
			_cyl(n, Vector3(-0.03, 0.004, 0), 0.016, 0.006, _m(Color(0.8, 0.65, 0.25)))
			_box(n, Vector3(0.015, 0.004, 0), Vector3(0.06, 0.006, 0.01), _m(Color(0.8, 0.65, 0.25)))
			_box(n, Vector3(0.04, 0.004, 0.006), Vector3(0.008, 0.006, 0.01), _m(Color(0.8, 0.65, 0.25)))
			_box(n, Vector3(-0.07, 0.003, 0.01), Vector3(0.05, 0.004, 0.028), _m(Color(0.9, 0.35, 0.1)))   # tag
		"laptop":
			_box(n, Vector3(0, 0.01, 0), Vector3(0.32, 0.02, 0.22), _m(Color(0.25, 0.26, 0.28)))
			var lid := _box(n, Vector3(0, 0.115, -0.108), Vector3(0.32, 0.21, 0.012), _m(Color(0.25, 0.26, 0.28)))
			lid.rotation.x = deg_to_rad(-12.0)
			var scr := _box(n, Vector3(0, 0.115, -0.1), Vector3(0.29, 0.18, 0.004), _m(Color(0.55, 0.85, 0.9), "screen_static", Color(0.3, 0.8, 0.85), 1.4), true)
			scr.rotation.x = deg_to_rad(-12.0)
		"paper_draft":
			for k in 3:
				var p := _box(n, Vector3(0.004 * k, 0.002 + 0.002 * k, 0.003 * k), Vector3(0.21, 0.002, 0.297), _m(Color.WHITE, "paper"), true)
				p.rotation.y = deg_to_rad(4.0 * k)
		"red_pen":
			var body := _cyl(n, Vector3.ZERO, 0.006, 0.14, _m(Color(0.8, 0.08, 0.08)))
			body.rotation.z = PI / 2
			body.position.y = 0.006
			var tip := _cyl(n, Vector3(0.075, 0.006, 0), 0.004, 0.012, _m(Color(0.75, 0.75, 0.78)))
			tip.rotation.z = PI / 2
		"usb_stick":
			_box(n, Vector3(0, 0.005, 0), Vector3(0.05, 0.01, 0.018), _m(Color(0.15, 0.3, 0.65)))
			_box(n, Vector3(0.032, 0.005, 0), Vector3(0.014, 0.006, 0.013), _m(Color(0.8, 0.8, 0.82)))
		_:
			_box(n, Vector3(0, 0.05, 0), Vector3(0.1, 0.1, 0.1), _m(Color.MAGENTA))
	return n


static func _m(c: Color, tex := "", emit := Color.BLACK, energy := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("has_tex", tex != "")
	if tex != "":
		m.set_shader_parameter("tex", load("res://prototype/textures/%s.png" % tex))
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("local_uv", true)
	m.set_shader_parameter("emission", emit)
	m.set_shader_parameter("emission_energy", energy)
	m.set_shader_parameter("affine", 0.2)
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, top_uv := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if top_uv:
		# a flat card or sheet: a plane on top carries the texture, a box under it gives the thickness
		var plane := PlaneMesh.new()
		plane.size = Vector2(size.x, size.z)
		mi.mesh = plane
		mi.position = pos + Vector3(0, size.y / 2.0 + 0.0005, 0)
		mi.material_override = m
		parent.add_child(mi)
		var under := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		under.mesh = bm
		under.position = pos
		under.material_override = _m(Color(0.85, 0.85, 0.85))
		parent.add_child(under)
		return mi
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, bottom := -1.0, sides := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = bottom if bottom > 0.0 else r
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi
