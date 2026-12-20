extends Node3D
## A second sketch laid out when the boy can connect the order to the call.
## The original three pieces and their placements stay intact underneath.
const Table := preload("res://src/scenes/epilogue/report_table.gd")
const SITES := {
	"Bridge": Vector3(-0.122, 0.008, -0.084),
	"Sawmill": Vector3(0.079, 0.008, -0.169),
	"Station": Vector3(0.285, 0.008, -0.084),
}
const GATE := Vector3(0.078, 0.003, 0.232)
const ROAD := [
	Vector3(0.078, 0.004, 0.164), Vector3(0.078, 0.004, 0.111),
	Vector3(0.062, 0.004, 0.048), Vector3(0.066, 0.004, 0.006),
	Vector3(0.082, 0.004, -0.026), Vector3(0.089, 0.004, -0.036)
]
const PCM := preload("res://src/rendering/mess_sounds.gd")
static var _clips: Dictionary[StringName,AudioStreamWAV] = {}
var _player: AudioStreamPlayer
var _table: Table
var _truck := Node3D.new()
var _thread: Array[Node3D] = []


func build(table: Table) -> void:
	_table = table
	for item in table.sketch:
		item.hide()
	# Two sheets, the top one ruled with a fine ink border.
	for i in 2:
		var paper := table._block(self, Vector3(0.08, 0.001 + 0.001 * i, 0),
				Vector3(0.65, 0.001, 0.658), 1.15 if i else 0.89, "canvas")
		paper.rotation.y = -0.009 if i else 0.05
	for s in [-1, 1]:
		table._block(self, Vector3(0.08 + s*0.306, 0.0026, 0), Vector3(0.0014,0.0002,0.618),0.38)
		table._block(self, Vector3(0.08,0.0026,s*0.309), Vector3(0.613,0.0002,0.0014),0.38)
		var post := GATE + Vector3(s*0.043,0,0)
		table._block(self, post + Vector3.UP*0.021, Vector3(0.012,0.042,0.015),0.34)
		for y: float in [0.008,0.022]:
			table._block(self, post + Vector3(s*0.051,y,0), Vector3(0.102,0.005,0.005),0.43)
		# Two gate arms line the road and point into the junction.
		table._match(self,post + Vector3(-0.003*s,0.024,-0.032),0)
	_lane([GATE] + ROAD + [Vector3(0.084,0.004,-0.096)])
	_lane([ROAD[2], Vector3(-0.005,0.004,0.029), Vector3(-0.053,0.004,-0.013), SITES.Bridge])
	_lane([ROAD[2], Vector3(0.179,0.004,0.021), Vector3(0.213,0.004,-0.029), SITES.Station])
	_bridge(SITES.Bridge)
	_mill(SITES.Sawmill)
	_station(SITES.Station)
	for p: Vector2 in [Vector2(-0.161,0.079), Vector2(-0.063,0.145), Vector2(-0.01,-0.161),
			Vector2(0.185,-0.176), Vector2(0.3,0.113), Vector2(0.182,0.163), Vector2(0.013,-0.055)]:
		for i in 3:
			_pine(Vector3(p.x+0.022*i,0.003,p.y-0.017*(i%2)),0.9+0.18*sin(i+p.x*25))
	add_child(_truck)
	_lorry()
	for i in ROAD.size()-1:
		var segment := table._block(self, (ROAD[i]+ROAD[i+1])*0.5 + Vector3.UP*0.001,
				Vector3(0.0045,0.002,ROAD[i].distance_to(ROAD[i+1])), 0.085)
		segment.look_at(to_global(ROAD[i+1]+Vector3.UP*0.001))
		_thread.append(segment)
	_drive(0.0)
	sound(&"sheet")


## A light tap, a page settling, or the wooden piece travelling on paper.
## The tabletop is a separate viewport. Its sounds follow the World slider
## without using the patrol's noise system or spawning an outdoor listener.
static func _foley(cue: StringName) -> AudioStreamWAV:
	if _clips.has(cue):
		return _clips[cue]
	var rng := RandomNumberGenerator.new()
	rng.seed = 271907
	var samples := PackedFloat32Array()
	var duration := 1.7 if cue == &"slide" else (0.74 if cue == &"sheet" else 0.19)
	samples.resize(roundi(PCM.RATE*duration))
	var low := 0.0
	var mid := 0.0
	for i in samples.size():
		var t := float(i)/PCM.RATE
		var n := rng.randf_range(-1,1)
		low += (n-low)*0.069
		mid += (n-mid)*0.41
		var rub := mid-low
		var wood := low*1.6 + 0.29*n
		if cue == &"sheet":
			var fold := smoothstep(0,0.12,t)*(1.0-smoothstep(0.16,0.39,t))
			var settle := smoothstep(0.18,0.39,t)*(1.0-smoothstep(0.42,0.73,t))
			samples[i] = rub*(fold+0.65*settle)*(0.66+0.22*sin(53*t)+0.12*sin(203*t)) + low*settle
		elif cue == &"slide":
			var speed := maxf(0.0,sin(PI*t/1.5))
			samples[i] = speed*(0.46*wood+rub*(0.53+0.24*cos(t*39)+0.11*cos(t*158)))
		var hit := t - (1.46 if cue == &"slide" else (0.41 if cue == &"sheet" else 0.0))
		if hit >= 0.0:
			var body := sin(TAU*242*hit)+0.45*sin(TAU*583*hit)+0.22*sin(TAU*1023*hit)
			samples[i] += smoothstep(0,0.0016,hit)*(wood*exp(-190*hit)+body*exp(-44*hit))
	_clips[cue] = PCM._wav(samples)
	return _clips[cue]


func sound(cue: StringName) -> void:
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.bus = Sfx.WORLD_BUS
		add_child(_player)
	_player.stream = _foley(cue)
	_player.volume_db = -12.0 if cue == &"sheet" else (-17.0 if cue == &"tap" else -11.0)
	_player.play()


func _lane(points: Array) -> void:
	for i in range(1,points.size()):
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var offset := (a-b).normalized().cross(Vector3.UP)*0.016
		for side in [-1,1]:
			_table._stick(self,a+side*offset,b+side*offset,0.0016,0.32)


func _pine(p: Vector3, factor: float) -> void:
	_table._cyl(self, p+Vector3.UP*0.009,0.003,0.018,0.29)
	for i in 2:
		var branch := _table._cyl(self,p+Vector3.UP*(0.022+0.014*i)*factor,
				(0.015-0.004*i)*factor,0.033*factor,0.25+0.1*i)
		branch.mesh.top_radius = 0.0
		branch.mesh.radial_segments = 7


func _bridge(p: Vector3) -> void:
	for channel in 3:
		var a := Vector3.ZERO
		for i in 11:
			var b := p+Vector3(-0.086+0.022*i+0.005*sin(i*1.52),-0.004,0.11-0.032*i+0.008*channel)
			if i:
				_table._stick(self,a,b,0.0024,0.43)
			a = b
	var span := Node3D.new()
	add_child(span)
	span.position = p
	span.rotation.y = PI*0.25
	for s in [-1,1]:
		for z in [-1,1]:
			_table._block(span,Vector3(s*0.024,0.014,z*0.036),Vector3(0.008,0.036,0.008),0.27)
		_table._block(span,Vector3(s*0.024,0.03,0),Vector3(0.005,0.005,0.094),0.29)
	for i in range(-4,5):
		_table._block(span,Vector3(0,0.012,i*0.0105),Vector3(0.046,0.009,0.009),0.50)


func _mill(p: Vector3) -> void:
	# Sawn ends, two stacked logs and a toothed circular blade.
	for i in 3:
		var axis := p + Vector3(0,0.007+0.017*(i%2),-0.003-0.011*i)
		_table._cyl(self,axis,0.011,0.104,0.42).rotation.z = PI/2
		for s in [-1,1]:
			_table._cyl(self,axis+Vector3.RIGHT*0.052*s,0.008,0.001,0.73).rotation.z = PI/2
	_table._block(self,p+Vector3(0,0.006,0.023),Vector3(0.103,0.018,0.03),0.32)
	var blade := Node3D.new()
	add_child(blade)
	blade.position = p+Vector3(0,0.031,0.03)
	blade.rotation.x = PI*0.29
	_table._cyl(blade,Vector3.ZERO,0.031,0.004,0.2)
	for i in 16:
		var angle := TAU*i/16
		var tooth := _table._block(blade,Vector3(sin(angle),0,cos(angle))*0.031,
				Vector3(0.008,0.003,0.011),0.20)
		tooth.rotation.y = angle+0.47
	_table._cyl(blade,Vector3.UP*0.003,0.012,0.003,0.79)
	_table._cyl(blade,Vector3.UP*0.005,0.006,0.004,0.29)


func _station(p: Vector3) -> void:
	for i in range(-10,11):
		_table._block(self,p+Vector3(0.052,-0.003,i*0.019),Vector3(0.052,0.004,0.007),0.47)
	for s in [-1,1]:
		_table._block(self,p+Vector3(0.052+0.014*s,0.001,0),Vector3(0.004,0.006,0.39),0.18)
	_table._block(self,p+Vector3(-0.024,0.016,0),Vector3(0.056,0.04,0.074),0.49)
	for s in [-1,1]:
		_table._block(self,p+Vector3(-0.024+s*0.017,0.042,0),Vector3(0.04,0.005,0.087),0.23).rotation.z = -s*0.46
		_table._block(self,p+Vector3(-0.024+s*0.012,0.019,0.037),Vector3(0.011,0.014,0.003),0.15)
	_table._block(self,p+Vector3(0.012,0.034,0.013),Vector3(0.006,0.073,0.006),0.26)
	_table._block(self,p+Vector3(0.026,0.074,0.012),Vector3(0.041,0.011,0.006),0.18).rotation.z = 0.47


func _lorry() -> void:
	_table._block(_truck,Vector3(0,0.012,0),Vector3(0.034,0.01,0.071),0.19)
	_table._block(_truck,Vector3(0,0.024,-0.022),Vector3(0.033,0.018,0.02),0.29)
	_table._block(_truck,Vector3(0,0.033,-0.022),Vector3(0.035,0.004,0.022),0.61)
	_table._block(_truck,Vector3(0,0.028,0.013),Vector3(0.039,0.027,0.043),0.32)
	for s in [-1,1]:
		for z: float in [-0.023,0.009,0.026]:
			_table._cyl(_truck,Vector3(0.018*s,0.007,z),0.008,0.007,0.09).rotation.z = PI/2
	var plate := TextMesh.new()
	plate.text = "7"
	plate.font_size = 48
	plate.pixel_size = 0.00092
	plate.depth = 0.0004
	_table._mesh(_truck,plate,Vector3(0,0.042,0.011),0.96).rotation.x = -PI/2


func depart(still: bool) -> void:
	sound(&"tap" if still else &"slide")
	if still:
		_drive(1.0)
	else:
		create_tween().tween_method(_drive,0.0,1.0,1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _drive(t: float) -> void:
	var step := t*(ROAD.size()-1)
	var i := mini(floori(step),ROAD.size()-2)
	_truck.position = ROAD[i].lerp(ROAD[i+1],step-i)
	for j in _thread.size():
		var extent := clampf(step-j,0.0,1.0)
		var line := _thread[j]
		line.visible = extent>0.0
		line.scale.z = maxf(0.001,extent)
		line.position = ROAD[j].lerp(ROAD[j+1],extent*0.5)+Vector3.UP*0.001
