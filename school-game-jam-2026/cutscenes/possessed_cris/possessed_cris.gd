extends Cutscene
## 3 a.m. in the lab. Cris is still at the terminal. Something else is using his voice.
## Shots (Camera3D), lights and the marker "CrisNear" are nodes in possessed_cris.tscn: move them in the editor to restage.
## Sounds: the horror-funny audio set (assets/sounds), all procedural and original.


func play() -> void:
	ambience("hz_office_hallway", -7.0, 3.0)
	cut("ShotDoor")
	anim("Cris", "use_terminal")
	sfx("door_creak", -6.0)
	await fade_in(2.5)
	await wait(1.2)
	await say("Cris", "Where is everyone")
	var first := await choose(["Cris? It's 3 a.m.", "Why is it so cold in here?"])

	cut("ShotDesk")
	if first == 0:
		await say("Cris", "Its paper season. No time.", "uneasy")
	else:
		await say("Cris", "Servers run hot. I turned off the heat.", "uneasy")
	await say("Cris", "Please, sit. I read your draft.", "uneasy")
	sfx("tension_sting", -5.0)
	flicker("Lamp", 2.2)
	await wait(1.4)

	# the head comes round. the body does not.
	cut("ShotLow")
	anim("Cris", "possessed_idle", 0.6)
	possess("Cris", 0.55, 2.0)
	twitch("Cris", 0.7)
	sfx("alien_possess", -3.0, 0.85)
	await head_turn("Cris", 170.0, 2.8, 16.0, 5, "neck_creak")
	shake(0.25, 0.4)
	await wait(0.8)
	await say("Cris", "Too much bullet pointy. Maybe... improve that.", "possessed")
	var second := await choose(["Cris... your neck.", "Who are you?"])
	if second == 0:
		await say("Cris", "Careful son.", "possessed")
		await say("Cris", "Cris is resting. I do his reviews now.", "possessed")
	else:
		await say("Cris", "Cris let me do his reviews. To save time.", "possessed")
		await say("Cris", "Now I do everything.", "possessed")

	# the lamp dies, the room goes red, and the rest of him turns around
	sfx("desk_slam", -3.0, 0.8)
	light("Lamp", 0.0)
	light("MonitorGlow", 0.0)
	light("RedLight", 2.2, Color(0, 0, 0, 0), 0.6)
	twitch("Cris", 1.2)
	head_turn("Cris", 0.0, 0.25)
	await turn("Cris", 180.0, 0.45)
	possess("Cris", 1.0, 1.2)
	sfx("tension_sting", -3.0, 0.7)
	cut("ShotFace")
	await say("Cris", "Your draft was due Friday.", "possessed")
	await say("Cris", "Its Sunday.", "possessed")

	cut("ShotPOV")
	anim("Cris", "possessed_shamble", 0.9)
	await move("Cris", "CrisNear", 4.0, true, "step_soft", 0.89, 0.75)
	anim("Cris", "possessed_idle", 1.4)
	light("RedLight", 0.0)
	await wait(1.4)
	await say("Cris", "I bring you some cookies.", "whisper")

	await say("Cris", "Only for people who finish on time.", "whisper")

	# scare
	light("RedLight", 5.0)
	anim("Cris", "lurch", 1.3, 0.05)
	sfx("jump_scare", 0.0)
	flash(Color(0.85, 0, 0), 0.25)
	shake(0.7, 0.6)
	await say("Cris", "WHAT HAPPENED AND WHY SO LATE", "possessed")
	stop_ambience(0.3)
	await fade_out(0.15)
	await wait(1.2)
	await caption("Draft returned. 47 comments.", 3.5)
