@tool
extends EditorScenePostImport
## Post-import for the NPC FBX files (set as import_script in each SM_<Name>.fbx.import):
## - clip names lose the Blender "SM_<Name>|" prefix, so the same code plays any clip on any NPC: play("talk_gesture");
## - looping clips get LOOP_LINEAR (sit_down and stand_up play once);
## - the exported LOD1/LOD2 meshes are removed: Godot builds its own LODs from LOD0 (meshes/generate_lods).

const LOOPING := ["talk_gesture", "queue_idle", "look_tablet", "use_terminal", "sit_idle", "idle", "waddle", "wave", "happy",
	"red_pen_note", "careful_son", "big_laugh", "festive_wave", "think_chin", "arms_crossed", "possessed_idle", "possessed_shamble", "hands_behind_back",
	"carry_walk", "push_cart_walk", "lean_rail", "sit_eat", "work_crouch", "walk", "run", "walk_back", "walk_hurt", "turn_in_place", "drink_coffee"]

func _post_import(scene: Node) -> Object:
	for ap: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for lib_name in ap.get_animation_library_list():
			var lib: AnimationLibrary = ap.get_animation_library(lib_name)
			for full_name in lib.get_animation_list():
				var short := String(full_name).get_slice("|", String(full_name).get_slice_count("|") - 1)
				lib.get_animation(full_name).loop_mode = Animation.LOOP_LINEAR if short in LOOPING else Animation.LOOP_NONE
				if short != String(full_name):
					lib.rename_animation(full_name, short)
	for suffix in ["_LOD1", "_LOD2"]:
		for mi in scene.find_children("*" + suffix, "MeshInstance3D", true, false):
			mi.get_parent().remove_child(mi)
			mi.free()
	return scene
