extends RefCounted
## Shared rig library checks and in-place motion for both humanoid skins.
## Do not reference autoloads or gameplay classes here.
const BONES := ^"Armature/Skeleton3D"


# Contact times in seconds within the supplied two-foot cycles.
const CONTACT := {"walk": 0.33, "run": 0.23}


static func valid_clips(library: AnimationLibrary, sk: Skeleton3D) -> bool:
	for id in ["idle", "walk", "run"]:
		if not library.has_animation(id):
			return false
		var anim := library.get_animation(id)
		if anim == null or anim.length < 0.1 or anim.get_track_count() == 0 or anim.loop_mode != Animation.LOOP_LINEAR:
			return false
		for i in anim.get_track_count():
			if anim.track_get_type(i) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
				return false
			var path := anim.track_get_path(i)
			if path.get_concatenated_names() != String(BONES) or path.get_subname_count() != 1:
				return false
			if sk.find_bone(path.get_subname(0)) < 0 or anim.track_get_key_count(i) == 0:
				return false
	return true


static func drive(player: AnimationPlayer, phase: float, previous: float, speed: float,
		run_threshold: float, delta: float) -> void:
	var id := "idle"
	# The slow scripted approach can be below the audible step threshold.
	if not is_equal_approx(phase, previous):
		id = "run" if speed > run_threshold else "walk"
	var key := "motion/" + id
	if player.current_animation != key:
		player.play(key, 0.12)
	if id != "idle":
		var duration := player.get_animation(key).length
		player.seek(fposmod(phase * duration + CONTACT[id] - delta, duration))
	player.advance(delta)
