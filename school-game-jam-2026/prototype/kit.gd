class_name ProtoKit
extends RefCounted
## Building blocks for the prototype rooms. Everything is plain boxes with the PS1 surface shader,
## so a room is a short list of calls. Boxes are subdivided about once per metre: the affine texture
## warp and the per-vertex lighting need the extra vertices, as on the original hardware.

const TEX := "res://prototype/textures/"
const WORLD_SHADER := preload("res://prototype/shaders/ps1_world.gdshader")
const FONT := preload("res://assets/fonts/veteran typewriter.ttf")
const LIGHT_SCALE := 0.7                   # every room light, for a darker building

var root: Node3D
var zones: Array[Dictionary] = []          # {room, cam, box: AABB}
var interactables: Array[Dictionary] = []  # {kind, room, pos, radius, prompt, ...}
var flickers: Array[Light3D] = []
var room := ""                             # the room being built; tags zones and interactables
var _mats := {}


func _init(parent: Node3D) -> void:
	root = parent


## A PS1 surface. tex is a file name in prototype/textures, or "" for a flat colour.
func mat(tex: String, tint := Color.WHITE, tile := 1.0, emit := Color.BLACK, energy := 0.0, local_uv := false) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s|%s" % [tex, tint, tile, emit, energy, local_uv]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = WORLD_SHADER
	if tex != "":
		m.set_shader_parameter("tex", load(TEX + tex + ".png"))
	m.set_shader_parameter("has_tex", tex != "")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("meters_per_tile", tile)
	m.set_shader_parameter("local_uv", local_uv)
	m.set_shader_parameter("emission", emit)
	m.set_shader_parameter("emission_energy", energy)
	_mats[key] = m
	return m


func box(pos: Vector3, size: Vector3, m: Material, collide := true, rot_y := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.subdivide_width = clampi(int(size.x), 0, 24)
	mesh.subdivide_height = clampi(int(size.y), 0, 24)
	mesh.subdivide_depth = clampi(int(size.z), 0, 24)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


func cylinder(pos: Vector3, radius: float, height: float, m: Material, collide := true, sides := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = maxi(int(height), 1)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	root.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi


## A flat picture on a wall (sign, poster): a thin box with the texture on its face.
func decal(pos: Vector3, size: Vector2, tex: String, rot_y := 0.0, energy := 0.0) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(tex, Color.WHITE, 1.0, Color.WHITE if energy > 0.0 else Color.BLACK, energy, true)
	mi.position = pos
	mi.rotation.y = rot_y
	root.add_child(mi)
	return mi


## A flat picture lying on the floor (slime, papers).
func floor_decal(pos: Vector3, size: Vector2, tex: String, rot := 0.0) -> MeshInstance3D:
	var mi := decal(pos + Vector3(0, 0.012, 0), size, tex)
	mi.rotation = Vector3(-PI / 2, rot, 0)
	return mi


## A soft patch of light on the floor (added on top, no real light): moonlight through a skylight.
func glow_patch(pos: Vector3, size: Vector2, color: Color, strength := 0.5) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_SQUARE
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.set_color(1, Color.BLACK)
	grad.add_point(0.55, Color(0.85, 0.85, 0.85))
	g.gradient = grad
	g.width = 32
	g.height = 32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = g
	m.albedo_color = color * strength
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.015, 0)
	mi.rotation.x = -PI / 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func label(text: String, pos: Vector3, rot_y: float, size := 64, color := Color(0.9, 0.9, 0.88)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font = FONT
	l.font_size = size
	l.pixel_size = 0.0035
	l.modulate = color
	l.outline_size = 8                    # a dark edge, so a sign reads on any wall
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.shaded = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	root.add_child(l)
	return l


func light(pos: Vector3, color: Color, energy: float, rng: float, flicker := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy * LIGHT_SCALE
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.set_meta("base", energy * LIGHT_SCALE)
	l.set_meta("room", room)
	root.add_child(l)
	if flicker:
		flickers.append(l)
	return l


func spot(pos: Vector3, look: Vector3, color: Color, energy: float, rng: float, angle := 40.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = color
	l.light_energy = energy * LIGHT_SCALE
	l.spot_range = rng
	l.spot_angle = angle
	l.set_meta("base", energy * LIGHT_SCALE)
	l.set_meta("room", room)
	root.add_child(l)
	l.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP if absf((look - pos).normalized().y) < 0.99 else Vector3.FORWARD), pos)
	return l


## A fixed camera that is live while the player stands inside the zone box.
func cam(pos: Vector3, look: Vector3, zone_center: Vector3, zone_size: Vector3, fov := 55.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.1
	c.far = 60.0
	root.add_child(c)
	c.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
	zones.append({"room": room, "cam": c, "box": AABB(zone_center - zone_size / 2.0, zone_size)})
	return c


## Floor, ceiling and 4 walls around a centre point (inner size sx by sz, height h).
func shell(c: Vector3, sx: float, sz: float, h: float, wall: Material, floor_m: Material, ceil_m: Material) -> void:
	box(c + Vector3(0, -0.05, 0), Vector3(sx, 0.1, sz), floor_m)
	box(c + Vector3(0, h + 0.05, 0), Vector3(sx, 0.1, sz), ceil_m, false)
	box(c + Vector3(-sx / 2 - 0.05, h / 2, 0), Vector3(0.1, h, sz + 0.2), wall)
	box(c + Vector3(sx / 2 + 0.05, h / 2, 0), Vector3(0.1, h, sz + 0.2), wall)
	box(c + Vector3(0, h / 2, -sz / 2 - 0.05), Vector3(sx, h, 0.1), wall)
	box(c + Vector3(0, h / 2, sz / 2 + 0.05), Vector3(sx, h, 0.1), wall)


## An amber wood door in a dark frame, flat against a wall. rot_y turns its face (+Z) into the room.
func door(pos: Vector3, rot_y: float, plate := "", double := false) -> void:
	var b := Basis(Vector3.UP, rot_y)
	var w := 1.9 if double else 1.0
	box(pos + b * Vector3(0, 1.13, 0.0), Vector3(w + 0.16, 2.28, 0.06), mat("", Color(0.12, 0.12, 0.13)), false, rot_y)
	if double:
		for s in [-0.475, 0.475]:
			var d := box(pos + b * Vector3(s, 1.05, 0.03), Vector3(0.93, 2.1, 0.05), mat("door_wood", Color.WHITE, 1.0, Color.BLACK, 0.0, true), false, rot_y)
			d.mesh.size = Vector3(0.93, 2.1, 0.05)
	else:
		box(pos + b * Vector3(0, 1.05, 0.03), Vector3(1.0, 2.1, 0.05), mat("door_wood", Color.WHITE, 1.0, Color.BLACK, 0.0, true), false, rot_y)
	if plate != "":
		box(pos + b * Vector3(0.75 if not double else 1.25, 1.55, 0.04), Vector3(0.22, 0.14, 0.02), mat("", Color(0.08, 0.1, 0.16)), false, rot_y)
		label(plate, pos + b * Vector3(0.75 if not double else 1.25, 1.55, 0.06), rot_y, 18, Color(0.85, 0.85, 0.9))


func door_link(pos: Vector3, dest: String, to: Vector3, face: float, extra := {}) -> Dictionary:
	var d := {"kind": "door", "room": room, "pos": pos, "radius": 1.0, "prompt": "Open the door", "dest": dest, "to": to, "face": face}
	d.merge(extra, true)
	interactables.append(d)
	return d


## Something to look at: E shows the text (one line or several pages).
func note(pos: Vector3, prompt: String, lines: Array, radius := 1.1, extra := {}) -> Dictionary:
	var d := {"kind": "look", "room": room, "pos": pos, "radius": radius, "prompt": prompt, "lines": lines}
	d.merge(extra, true)
	interactables.append(d)
	return d


## A pickup: the low-poly item model lies at pos and glints, so it reads from a fixed camera.
const GLINT := preload("res://prototype/shaders/glint.gdshader")


func item(id: String, pos: Vector3, rot_y := 0.0, extra := {}) -> Dictionary:
	var model := ProtoItemModels.make(id)
	model.position = pos
	model.rotation.y = rot_y
	root.add_child(model)
	var glint := OmniLight3D.new()
	glint.light_color = Color(1.0, 0.9, 0.6)
	glint.light_energy = 0.5
	glint.omni_range = 0.9
	glint.position = Vector3(0, 0.25, 0)
	model.add_child(glint)
	# the shine: a star over the item, pulsing (research: pickups must read from every camera that frames them)
	var star := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	star.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = GLINT
	sm.set_shader_parameter("phase", float(interactables.size()) * 1.7)   # the items do not all pulse together
	star.material_override = sm
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.position = Vector3(0, 0.12, 0)
	star.name = "Glint"
	model.add_child(star)
	var d := {"kind": "item", "id": id, "room": room, "pos": Vector3(pos.x, 0, pos.z), "radius": 1.15, "prompt": "Pick up", "node": model}
	d.merge(extra, true)
	interactables.append(d)
	return d


## Office desk with a monitor (screen glows teal).
func desk(pos: Vector3, rot_y: float, screen := true) -> void:
	var b := Basis(Vector3.UP, rot_y)
	box(pos + Vector3(0, 0.72, 0), Vector3(1.4, 0.05, 0.7), mat("cabinet", Color(0.9, 0.85, 0.8), 0.7), true, rot_y)
	box(pos + b * Vector3(0, 0.36, -0.3), Vector3(1.35, 0.7, 0.04), mat("", Color(0.25, 0.26, 0.28)), true, rot_y)
	if screen:
		box(pos + b * Vector3(0, 1.0, -0.2), Vector3(0.56, 0.34, 0.04), mat("screen_static", Color(0.6, 0.9, 0.95), 1.0, Color(0.3, 0.8, 0.8), 1.2, true), false, rot_y)


## Light fitting in the ceiling: a glowing panel plus a light, unless dead.
func strip_light(pos: Vector3, rot_y: float, color: Color, energy: float, rng: float, flicker := false, dead := false) -> void:
	box(pos, Vector3(1.2, 0.05, 0.22), mat("", Color(0.9, 0.9, 0.86), 1.0, color, 0.0 if dead else 1.6), false, rot_y)
	if not dead:
		light(pos - Vector3(0, 0.25, 0), color, energy, rng, flicker)


func chair(pos: Vector3, rot_y: float, color := Color(0.12, 0.3, 0.62)) -> void:
	var b := Basis(Vector3.UP, rot_y)
	var m := mat("", color)
	box(pos + Vector3(0, 0.45, 0), Vector3(0.44, 0.05, 0.42), m, true, rot_y)
	box(pos + b * Vector3(0, 0.72, -0.2), Vector3(0.42, 0.5, 0.04), m, false, rot_y)
	box(pos + Vector3(0, 0.22, 0), Vector3(0.06, 0.44, 0.06), mat("metal"), false)
