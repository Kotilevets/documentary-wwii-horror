extends Node
## One reverse view for nearby corneas in each active story viewport.
## A probe never samples the buffer that it is currently drawing into.
const KEY := &"_cornea_director90"
const POINT := Vector3(0.,.026,-.101)
const LENS := 138.
const WORLD_LAYER := 1
const EDGE := [80,128,192]
const CADENCE := [.125,.083333,.05]

class Face:
	var head: Node3D
	var material: ShaderMaterial
	var mirror: SubViewport
	var point := Vector3.ZERO
	var gain := .0
	var fade := .0

	func position() -> Vector3:
		if head is Skeleton3D:
			return head.global_transform * ((head as Skeleton3D).get_bone_global_pose(1) * POINT)
		return head.global_position if mirror else head.global_transform*POINT

	func release() -> void:
		if gain>0. and is_instance_valid(material):
			material.set_shader_parameter(&"world_gain90",.0)
			material.set_shader_parameter(&"world_film90",null)
		gain=.0
		fade=.0

var _faces: Dictionary = {}
var _targets: Array[SubViewport] = []
var _lenses: Array[Camera3D] = []
var _pending := -1
var _front := -1
var _time := .0
var _tier := -1
var _last := 0
var _last_camera := 0
var _map_position := Vector3.ZERO
var _basis := Basis.IDENTITY
var _empty_time := .0
var captures := 0


static func track(anchor: Node3D, material: ShaderMaterial, mirror: SubViewport = null) -> void:
	if DisplayServer.get_name()=="headless" or anchor.has_meta(KEY):
		return
	anchor.set_meta(KEY,true)
	# Some heads are assembled before their scene is inserted or get
	# reparented into a private World3D during the epilogue.
	var join := _enter.bind(anchor.get_instance_id(),material,mirror.get_instance_id() if mirror else 0)
	anchor.tree_entered.connect(join,CONNECT_DEFERRED)
	if anchor.is_inside_tree():
		join.call_deferred()


static func _enter(id: int, mat: ShaderMaterial, mirror_id: int) -> void:
	# An entire remembered shot can be skipped within one frame. Defer
	# construction itself so no orphan is left when its viewport vanishes.
	var anchor := instance_from_id(id) as Node3D
	if not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return
	var mirror := instance_from_id(mirror_id) as SubViewport if mirror_id else null
	var viewport := anchor.get_viewport()
	var manager: Node = viewport.get_meta(KEY) if viewport.has_meta(KEY) else null
	if not is_instance_valid(manager):
		manager = new()
		manager.name = "CorneaCapture"
		manager.process_priority = 700
		viewport.set_meta(KEY,manager)
		viewport.add_child(manager,false,Node.INTERNAL_MODE_BACK)
	manager.register_face(anchor,mat,mirror)


func register_face(anchor: Node3D, material: ShaderMaterial, mirror: SubViewport) -> void:
	if _faces.has(anchor.get_instance_id()):
		return
	var f := Face.new()
	f.head=anchor
	f.material=material
	f.mirror=mirror
	var id := anchor.get_instance_id()
	_faces[id]=f
	anchor.tree_exiting.connect(_leave.bind(id),CONNECT_ONE_SHOT)
	set_process(true)


func _leave(id: int) -> void:
	if _faces.has(id):
		_faces[id].release()
		_faces.erase(id)


func _exit_tree() -> void:
	for f: Face in _faces.values():
		f.release()


func _create(camera: Camera3D, tier: int) -> void:
	for i in 2:
		var target := SubViewport.new()
		target.name = "CorneaMap%d"%i
		target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		target.size = Vector2i.ONE * int(EDGE[tier])
		target.canvas_cull_mask = 0
		target.gui_disable_input = true
		target.handle_input_locally = false
		target.disable_3d = false
		target.positional_shadow_atlas_size = 0
		add_child(target)
		var lens := Camera3D.new()
		lens.cull_mask = WORLD_LAYER
		lens.fov = LENS
		lens.near = .14
		lens.far = camera.far
		target.add_child(lens)
		_targets.append(target)
		_lenses.append(lens)
	_tier=tier


func _clear() -> void:
	for f: Face in _faces.values():
		f.release()
	for target in _targets:
		target.queue_free()
	_targets.clear()
	_lenses.clear()
	_pending=-1
	_front=-1
	_last=0
	_tier=-1


func _process(delta: float) -> void:
	var source := get_viewport()
	var camera := source.get_camera_3d()
	var tier := GameState.graphics_quality()
	var visible_stage := camera!=null and (camera.cull_mask & WORLD_LAYER)!=0
	if source is SubViewport:
		var host := source.get_parent()
		visible_stage = visible_stage and source.render_target_update_mode!=SubViewport.UPDATE_DISABLED
		if host is CanvasItem:
			visible_stage = visible_stage and host.is_visible_in_tree()
	var best := INF
	var chosen := 0
	var candidates: Array[Face] = []
	if visible_stage and not _faces.is_empty():
		var matrix := camera.global_transform.affine_inverse()
		var focal := source.get_visible_rect().size.y*.5/tan(deg_to_rad(camera.fov)*.5)
		for f: Face in _faces.values():
			if not is_instance_valid(f.head) or not f.head.is_visible_in_tree() \
					or (f.mirror and f.mirror.render_target_update_mode==SubViewport.UPDATE_DISABLED):
				f.release()
				continue
			# A patrol can duplicate the shared material during casting.
			if f.head is MeshInstance3D and f.head.material_override is ShaderMaterial and f.material!=f.head.material_override:
				f.release()
				f.material=f.head.material_override
			f.point=f.position()
			var local := matrix*f.point
			var dist := local.length()
			var diameter := focal*.032/maxf(.05,dist)
			if local.z>=-.05 or dist>10. or diameter<3.3 or not camera.is_position_in_frustum(f.point):
				f.release()
				continue
			f.fade=minf(1.,f.fade+delta*13.)
			f.fade=minf(f.fade,smoothstep(3.3,7.9,diameter)*(1.-smoothstep(8.,10.,dist)))
			var id := f.head.get_instance_id()
			var score := dist*(1.+.92*Vector2(local.x,local.y).length()/dist)
			if _last==id:
				score*=.81
			if score<best:
				chosen=id
				best=score
			candidates.append(f)
	if not chosen:
		_empty_time+=delta
		if _empty_time>.36 or _faces.is_empty():
			_clear()
			if _faces.is_empty():
				set_process(false)
		return
	_empty_time=.0
	if tier!=_tier:
		_clear()
		_create(camera,tier)
	var centre: Vector3 = _faces[chosen].point
	var dir := (camera.global_position-centre).normalized()
	var cut := chosen!=_last or camera.get_instance_id()!=_last_camera
	# Present the finished image, together with the exact transform used
	# to expose it. A fast camera turn must not drag the image over the eye.
	if _pending>=0:
		_front=_pending
		_pending=-1
		var pose := _lenses[_front].global_transform
		_basis=pose.basis
		_map_position=pose.origin
		for f in candidates:
			var spread := f.point.distance_to(_map_position)
			var strength := f.fade*(1.-smoothstep(.64,1.92,spread))
			if cut or strength<.01:
				f.release()
				continue
			var material := f.material
			material.set_shader_parameter(&"world_film90",_targets[_front].get_texture())
			material.set_shader_parameter(&"world_gain90",strength)
			# The boy behind the glass has his own camera. His local room
			# axes are those of the mirror frame in the physical room.
			var frame := _basis.transposed()
			if f.mirror:
				frame=frame*f.head.global_basis.orthonormalized()
			material.set_shader_parameter(&"film_frame90",frame)
			f.gain=strength
	_time+=delta
	var shifted := centre.distance_squared_to(_map_position)>.08 or dir.dot(-_basis.z)<.959
	if cut or shifted or _front<0 or _time+.00001>=float(CADENCE[tier]):
		_pending=1 if _front==0 else 0
		# Bind every tracked face to the previous map, even ones that have
		# just fallen out of frame. No writer can read its own attachment.
		if cut:
			for f in candidates:
				f.release()
		var lens := _lenses[_pending]
		lens.environment = camera.environment
		lens.far = camera.far
		var up := camera.global_basis.y
		lens.global_transform=Transform3D(Basis.looking_at(dir,up),centre)
		lens.reset_physics_interpolation()
		_targets[_pending].render_target_update_mode=SubViewport.UPDATE_ONCE
		_time=.0
		_last=chosen
		_last_camera=camera.get_instance_id()
		captures+=1
