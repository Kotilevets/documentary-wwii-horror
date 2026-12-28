extends RefCounted
## A pinned waistband with two coupled free rows and a short kerchief.
## Integrate in world metres. Return displacement in the actor's rest frame.
## Velocities belong to this particular performance, never to a cached mesh.
var middle := Vector3.ZERO
var hem := Vector3.ZERO
var knot := Vector3.ZERO
var _mid_v := Vector3.ZERO
var _hem_v := Vector3.ZERO
var _knot_v := Vector3.ZERO
var _waist := Vector3.ZERO
var _neck := Vector3.ZERO
var _waist_v := Vector3.ZERO
var _neck_v := Vector3.ZERO
var _clock := -INF
var _primed := false


func _rest() -> void:
	middle = Vector3.ZERO
	hem = Vector3.ZERO
	knot = Vector3.ZERO
	_mid_v = Vector3.ZERO
	_hem_v = Vector3.ZERO
	_knot_v = Vector3.ZERO
	_primed = false


func advance(clock: float, waist: Vector3, neck: Vector3, quiet: bool, breeze := 1.) -> void:
	var dt := clock-_clock
	if dt==.0 and not quiet:
		return
	if quiet or dt<=.0 or dt>.18 or _waist.distance_squared_to(waist)>.36 or _neck.distance_squared_to(neck)>.64:
		_rest()
	else:
		var v := (waist-_waist)/dt
		var h := (neck-_neck)/dt
		var a := ((v-_waist_v)/dt).limit_length(11.) if _primed else Vector3.ZERO
		var b := ((h-_neck_v)/dt).limit_length(13.) if _primed else Vector3.ZERO
		_primed = true
		_waist_v = v
		_neck_v = h
		var gust := sin(clock*1.73+waist.x*.57+waist.z*.28)
		var wind := Vector3(.69+.72*gust,.0,.22*sin(clock*1.14))*breeze
		# Translational inertia plus drag relative to the moving air.
		# Vertical travel is shorter because the grain is near inextensible.
		var load := ((wind-v.limit_length(4.))*.81-a)*Vector3(1.,.26,1.)
		var pull := ((wind-h.limit_length(4.))*1.13-b)*Vector3(1.,.34,1.)
		var steps := ceili(dt*120.)
		var step := dt/steps
		for i in steps:
			var bond := 121.*(hem-middle)+6.4*(_hem_v-_mid_v)
			_mid_v += step*(load*.57-288.*middle-17.*_mid_v+bond)
			_hem_v += step*(load-73.*hem-9.2*_hem_v-bond)
			_knot_v += step*(pull-422.*knot-23.*_knot_v)
			middle = (middle+_mid_v*step).limit_length(.031)
			hem = middle+(hem+_hem_v*step-middle).limit_length(.043)
			knot = (knot+_knot_v*step).limit_length(.029)
	_clock = clock
	_waist = waist
	_neck = neck


func dress(rig: Skeleton3D, mat: ShaderMaterial, clock: float, quiet: bool) -> void:
	var xf := rig.global_transform if rig.is_inside_tree() else rig.transform
	var axes := xf.basis.orthonormalized().transposed()
	var pelvis := rig.get_bone_pose(0)
	var crown := rig.get_bone_pose(1)
	var waist := xf*(pelvis*Vector3(0.,.068,-.024))
	var neck := xf*(crown*Vector3(0.,-.13,-.111))
	advance(clock,waist,neck,quiet)
	var coat := pelvis.basis.orthonormalized()
	var local := coat.transposed()*axes
	mat.set_shader_parameter(&"weft85",local*middle)
	mat.set_shader_parameter(&"hem85",local*hem)
	mat.set_shader_parameter(&"tie85",crown.basis.transposed()*axes*knot)
	mat.set_shader_parameter(&"waist85",pelvis.origin)
	mat.set_shader_parameter(&"grain85",coat)
	# Relative rotation axis in posed skeleton space. Volume lost during
	# linear skin blending lies in the plane normal to this hinge.
	for j in 4:
		var bone: int = [3,5,7,10][j]
		var q := rig.get_bone_pose_rotation(bone+1)*rig.get_bone_pose_rotation(bone).inverse()
		var axis := Vector3(q.x,q.y,q.z)
		var amount := axis.length_squared()
		axis = axis.normalized()
		mat.set_shader_parameter(PIVOT[j],rig.get_bone_pose_position(bone+1))
		mat.set_shader_parameter(TURN[j],Vector4(axis.x,axis.y,axis.z,amount))
		if j<2:
			var shoulder := rig.get_bone_pose_rotation(bone)*rig.get_bone_pose_rotation(0).inverse()
			var spin := Vector3(shoulder.x,shoulder.y,shoulder.z)
			var unit := spin.normalized()
			mat.set_shader_parameter(&"cap_l104" if j==0 else &"cap_r104",
					Vector4(unit.x,unit.y,unit.z,spin.length_squared()))


const PIVOT := [&"left_elbow85",&"right_elbow85",&"left_knee85",&"right_knee85"]
const TURN := [&"left_arm85",&"right_arm85",&"left_leg85",&"right_leg85"]
