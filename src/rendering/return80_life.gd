extends "res://src/rendering/road78_life.gd"
## September. An empty box on the ruined street, then one, two or three
## yellow breasts by the water and the school. Finding the chapter's
## keepsake brings a second bird to the far edge of the roof.
const Perches := preload("res://src/rendering/return80_ground.gd").PERCHES
const Tit := preload("res://src/rendering/return80_life_birds.gd")
const Ambience := preload("res://src/rendering/return80_life_audio.gd")
const CHIMNEY := Vector3(42.,7.174,-71.7)
const SOUNDS := {
	"verge":[Vector3(85.,.8,66.),Vector3(-85.,.8,-7.)],
	"ash":[Vector3(34.,.21,-7.),Vector3(30.,2.21,55.8),Vector3(-33.,1.62,-7.)],
	"bridge":[Vector3(86.,1.37,-66.),Vector3(-32.,2.2,21.)],
	"class":[Vector3(32.,.91,-6.),Vector3(-35.,.93,-9.)]
}
# Walks to the bathhouse, the porch and the trestle have different timings.
const ARRIVALS := {"verge":[0,3],"bridge":[0,5,4],"class":[1,0,2]}
var _mix: Ambience
var _birds: Array[Tit] = []
var _zone := ""
var _quiet := false
var _step := 0
var _found := false


func install(zone: String, leg: int, seed_value: int, quality: int) -> void:
	for child in get_children():
		child.free()
	_birds.clear()
	_clocked.clear()
	_rings = null
	_step = 0
	_found = false
	_zone = zone
	_moving = not GameState.flag("reduce_motion")
	_rng.seed = seed_value+7043*leg
	if _moving:
		_fall(quality,false)
		if zone in ["bridge","class"]:
			_stream(quality)
	if zone=="class":
		# Pale smoke from the newly lit stove, not a smouldering ruin.
		_smoke(self,CHIMNEY,6.1,2.52,.173)
		_clocked.back().set_shader_parameter(&"ash",.38)
	_boxes(quality)
	_mix = Ambience.new()
	add_child(_mix)
	_mix.install(zone,_rng.randi())


func set_progress(step: int, found := false) -> void:
	_step = step
	_found = found


func set_quiet(quiet: bool) -> void:
	_quiet = quiet
	if _mix:
		_mix.quiet(quiet or GameState.world_volume()<=.001)


func tick(clock: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera==null or not is_visible_in_tree():
		_mix.quiet(true)
		return
	var eye := camera.global_position
	if _moving:
		for mat in _clocked:
			mat.set_shader_parameter(&"seconds",clock)
	var nearest := Vector3.INF
	for p: Vector3 in SOUNDS[_zone]:
		if p.distance_squared_to(eye)<nearest.distance_squared_to(eye):
			nearest = p
	var splash := _mix.tick(clock,eye,nearest,not _quiet)
	if _rings and splash.is_finite():
		_rings.set_shader_parameter(&"splash",splash)
		_rings.set_shader_parameter(&"impact",clock)
	for i in _birds.size():
		var seen := _found if i==_birds.size()-1 else _step>=int(ARRIVALS[_zone][i])
		var bird := _birds[i]
		var cue := bird.tick(clock,eye,seen,_moving)
		if cue:
			_mix.sing(cue,bird.position)


func _boxes(quality: int) -> void:
	var w := Tit.Joinery.new()
	w.prepare(quality)
	var away := .0
	var last := Vector3.ZERO
	for point: Vector3 in Perches[_zone]:
		# Face the road. The nearest open sightline follows the grid of paths.
		var road := Vector3(-78.+52.*roundf((point.x+78.)/52.),0.,60.*roundf(point.z/60.))
		away = atan2(road.x-point.x,road.z-point.z)
		last = Tit.house(self,w,point,away,_zone=="ash")
		if _zone!="ash":
			_bird(w,last,away)
	if _zone!="ash":
		_bird(w,last+Basis(Vector3.UP,away)*Vector3(-.119,.025,-.111),away-.87)


func _bird(w: Tit.Joinery, roof: Vector3, yaw: float) -> void:
	var bird := Tit.new()
	# The first bird startles as the boy passes the verge. Later birds
	# tolerate a closer look from the bridge and at the school.
	if _zone=="verge" and _birds.is_empty():
		bird.flight_distance = 8.21
	elif _zone=="bridge":
		bird.flight_distance = 5.18
	add_child(bird)
	bird.build(w,roof,yaw,_rng.randf_range(.0,TAU))
	_birds.append(bird)


func _stream(quality: int) -> void:
	_rings = _material(RIPPLE)
	_rings.set_shader_parameter(&"strength",.31)
	var count := 69+42*quality
	var rings := _patch(self,"Water",_rings,count,BOUNDS)
	for i in count:
		var x := _rng.randf_range(-103.,103.)
		# Keep the centres out from under the decking.
		var bank := -78.+52.*roundf((x+78.)/52.)
		if absf(x-bank)<5.25:
			x = bank+(5.25 if x>bank else -5.25)
		var point := Vector3(x,-.23,_rng.randf_range(23.23,30.77))
		rings.set_instance_transform(i,Transform3D(Basis.IDENTITY,point))
