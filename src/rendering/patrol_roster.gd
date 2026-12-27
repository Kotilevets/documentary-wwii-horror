extends RefCounted
## Portrait and movement direction for the recurring human patrols. The key
## lives in the level, so spawning order, patrol position and saves never
## choose a different face. An unassigned actor keeps the role defaults.
enum { PHYSIQUE, FEATURES, GROOMING, MANNER, SCAR }
# Physique: jaw width, chin drop, alar width and nose projection (mm).
# Features: eye spacing per side, brow tilt, mouth width and corner lift (mm).
# Grooming: apparent age, stubble, moustache, signed cut (parting side).
# Manner: extra lean in degrees, shoulder swing, breath rate, wandering gaze.
# Optional healed scar endpoints are XY millimetres on the resting skin.
const CAST := {
	&"soldier_road": [
		Vector4(6, 3, 2, 2), Vector4(-2, -3, 3, -1), Vector4(35, 0.81, 0, -2),
		Vector4(1.7, 1.26, 0.90, 0.82), Vector4(-68, 15, -45, -19)],
	&"feldgendarm": [
		Vector4(-4, 7, 1, 3), Vector4(2, 2, -3, -2), Vector4(51, 0.32, 2, 4),
		Vector4(-1.0, 0.67, 0.86, 0.73)],
	&"polizei": [
		Vector4(-7, -2, -2, -1), Vector4(-1, -2, 2, 1), Vector4(28, 0.55, 1, 3),
		Vector4(2.2, 1.36, 1.12, 1.20)],
	&"village_polizei": [
		Vector4(4, 1, 3, -2), Vector4(3, 3, 5, -1), Vector4(49, 0.94, 3, -4),
		Vector4(0.7, 0.83, 0.88, 0.91), Vector4(55, 13, 61, -22)],
	&"sentry_feldgendarm": [
		Vector4(2, -3, 2, -2), Vector4(1, -3, 1, 1), Vector4(32, 0.12, 0, -1),
		Vector4(-0.7, 1.04, 1.08, 0.94)],
	&"sentry_soldier": [
		Vector4(-8, 5, -1, 2), Vector4(-2, 3, -2, 0), Vector4(24, 0.39, 0, -3),
		Vector4(2.5, 0.77, 1.19, 1.33), Vector4(28, 64, 39, 37)],
	&"camp_guard": [
		Vector4(3, -5, -2, -3), Vector4(2, 1, -3, -1), Vector4(42, 0.69, 1, 1),
		Vector4(1.0, 1.17, 1.04, 1.03)],
	&"sentry_left": [
		Vector4(-6, -4, -3, -2), Vector4(2, 3, -4, 1), Vector4(21, 0.03, 0, 3),
		Vector4(-1.2, 0.64, 1.18, 1.37)],
	&"sentry_right": [
		Vector4(5, 4, 3, 1), Vector4(-3, -3, 4, -2), Vector4(46, 0.51, 2, -2),
		Vector4(1.5, 1.42, 0.84, 0.74)],
	&"street_patrol": [
		Vector4(-3, 4, 1, 2), Vector4(-1, 1, 2, 0), Vector4(31, 0.54, 0, 2),
		Vector4(-0.6, 0.81, 1.02, 1.08), Vector4(64, 13, 37, -23)],
	&"yard_guard": [
		Vector4(9, -3, 3, -1), Vector4(3, -4, 5, -2), Vector4(53, 0.92, 0, 4),
		Vector4(2.3, 1.49, 0.82, 0.68), Vector4(-25, 62, -37, 36)],
	&"gun_crew": [
		Vector4(4, -6, -1, -3), Vector4(1, 2, -1, 2), Vector4(26, 0.22, 0, -1),
		Vector4(0.4, 1.13, 1.14, 1.23)],
	&"exit_guard": [
		Vector4(-9, 6, -2, 3), Vector4(-3, -1, -2, -1), Vector4(39, 0.28, 1, -3),
		Vector4(-1.3, 0.57, 0.94, 0.88), Vector4(-54, 7, -32, -11)],
}


# An inherited costume can be fitted more than once. Read the final age
# from this man's grooming profile after replacing the previous one.
static func finish94(skin: ShaderMaterial, key: String) -> void:
	var groom: Vector4 = skin.get_shader_parameter(&"grooming")
	preload("res://src/rendering/portrait.gd").individualise94(skin, "patrol/"+key, clampf((groom.x-9.)/68.,.05,.95))


static func dress(head: MeshInstance3D, id: StringName) -> Vector4:
	var profile: Array = CAST[id]
	# Only the small material parameter block is private. All actors of
	# one role still share the entire mesh, shader, UVs and blink seam.
	var skin := head.material_override.duplicate() as ShaderMaterial
	skin.set_shader_parameter(&"physique", profile[PHYSIQUE])
	skin.set_shader_parameter(&"features", profile[FEATURES])
	skin.set_shader_parameter(&"grooming", profile[GROOMING])
	skin.set_shader_parameter(&"scar", profile[SCAR] if profile.size() > SCAR else Vector4.ZERO)
	finish94(skin, str(id))
	head.material_override = skin
	return profile[MANNER]
