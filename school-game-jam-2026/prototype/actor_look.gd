class_name ProtoLook
extends RefCounted
## Gives a character model the PS1 actor surface (keeps its own texture) and controls the possession glow.

const SHADER := preload("res://prototype/shaders/ps1_actor.gdshader")


static func apply(model: Node3D, possession := 0.0, jitter := 0.0, possessed_tex: Texture2D = null, glow_tex: Texture2D = null) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var m := ShaderMaterial.new()
			m.shader = SHADER
			if src is BaseMaterial3D:
				m.set_shader_parameter("albedo_color", src.albedo_color)
				if src.albedo_texture:
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
					m.set_shader_parameter("has_tex", true)
			if possessed_tex:
				m.set_shader_parameter("possessed_tex", possessed_tex)
				m.set_shader_parameter("has_possessed", true)
				m.set_shader_parameter("glow_tex", glow_tex)
			m.set_shader_parameter("possession", possession)
			m.set_shader_parameter("jitter", jitter)
			mi.set_surface_override_material(s, m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func set_param(model: Node3D, param: String, value: Variant) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter(param, value)


## A character model with its AnimationPlayer, ready to play clips by plain name.
static func spawn(path: String, parent: Node3D, pos: Vector3, rot_y: float, clip := "queue_idle") -> Node3D:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	parent.add_child(model)
	model.position = pos
	model.rotation.y = rot_y
	apply(model)
	var ap := anim(model)
	if ap and ap.has_animation(clip):
		ap.play(clip)
		ap.seek(randf() * 2.0, true)
	return model


static func anim(model: Node) -> AnimationPlayer:
	var all := model.find_children("*", "AnimationPlayer", true, false)
	return all[0] if not all.is_empty() else null


static func skeleton(model: Node) -> Skeleton3D:
	var all := model.find_children("*", "Skeleton3D", true, false)
	return all[0] if not all.is_empty() else null
