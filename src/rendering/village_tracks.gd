extends Node3D
## Tikhonenkov recalls tanks on the streets. Neither the type nor the
## route is documented. This passing silhouette and its timing are fiction.
## Decorations only. No bodies, real lights, damage or AI signals.
const Metal := preload("res://src/rendering/camp_photographer.gd").Joinery
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const LANE := -23.0
const START := 12.0
const GAUGE := 1.23
const TYRE := Color(.028, .028, .028)
const HULL := Color(.146, .146, .146)
const DARK := Color(.083, .083, .083)
const CUT := Color(.215, .215, .215)
const RIM := Color(.316, .316, .316)
const PAINT := Color(.67, .67, .67)
# The bottom of the continuous belt runs backwards at road speed.
# One half, starting at the middle of the contact patch: straight, ramp,
# wrap around an end wheel, return along the rollers. Mirror at the top.
const FLAT := 1.475
const HUB_Z := 2.175
const HUB_Y := .695
const RADIUS := .365
const BOTTOM := .067
const WRAP := acos(RADIUS / sqrt((HUB_Y-BOTTOM)**2 + (HUB_Z-FLAT)**2)) - atan2(HUB_Z-FLAT, HUB_Y-BOTTOM)
const RAMP := (HUB_Z + RADIUS*sin(WRAP) - FLAT) / cos(WRAP)
const HALF := FLAT + RAMP + RADIUS*(PI-WRAP) + HUB_Z
const LINKS := 94
const PITCH := 2.0 * HALF / LINKS
const PLATE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 world_n;
void vertex(){
	local = VERTEX;
	world_n = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment(){
	vec2 uv = vec2(local.x+.64*local.z,local.y+.35*local.z-.041*local.x);
	float dirt = texture(field,uv*.024).r;
	float grit = texture(field,uv*.137).g;
	float chip = smoothstep(.72,.93,grit)*.24;
	float value = COLOR.r*(.79+.29*dirt+.15*grit)+chip*.45;
	ALBEDO = vec3(value);
	ROUGHNESS = .65-.15*grit;
	METALLIC = .29;
	// Edges pick up a very low reflection of the burning roofs to the west.
	float rim = pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float catch_light = max(0.,dot(normalize(world_n),vec3(-.84,.5,.18)));
	EMISSION = vec3(value*(.012+.06*catch_light+.055*rim));
}
"""
const RUTS := """
shader_type spatial;
render_mode cull_disabled;
uniform float reached;
uniform float pitch;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 lane;
void vertex(){lane=VERTEX;}
void fragment(){
	if(lane.z < reached){discard;}
	float d = abs(abs(lane.x)-1.23);
	vec3 grain = texture(field,lane.xz*.052).rgb;
	if(d>.196+.024*(grain.r-.5)){discard;}
	// Filter the transverse impressions into one strip at a distance.
	float s = lane.z/pitch+.13*grain.r+.024*sin(lane.z*3.1);
	float bar = (1.-smoothstep(.13,.25,abs(fract(s)-.5)))*(1.-smoothstep(.18,.73,fwidth(s)));
	float lip = smoothstep(.157,.176,d);
	ALBEDO = vec3(mix(.078-.048*bar,.127,lip)*(.66+.68*grain.g));
	ROUGHNESS = .63+.25*lip-.24*bar;
}
"""

static var _forms := {}
var _rig: Node3D
var _body: MeshInstance3D
var _turret: MeshInstance3D
var _wheels: MultiMesh
var _sprockets: MultiMesh
var _treads: MultiMesh
var _print: ShaderMaterial
var _smoke: Vapour
var _clods: Array[Vapour] = []
var _extra := true
var _travel := -1.0


func attach(level: LevelBase) -> void:
	name = "VillageTracks"
	level.add_child(self)
	position = Vector3(LANE, 0, 0)
	if _forms.is_empty():
		_castings()
	# A solid hull, independent of the static navigation bake. The barrel
	# is above the boy. Never push him into a wall if he enters the lane.
	var hull := AnimatableBody3D.new()
	hull.sync_to_physics = false
	hull.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.94,1.67,5.38)
	shape.shape = box
	shape.position.y = .865
	hull.add_child(shape)
	_rig = hull
	_rig.name = "PassingTank"
	add_child(_rig)
	_body = _fitting("Hull")
	_turret = _fitting("Turret")
	_wheels = _copies("RoadWheels", 12)
	_sprockets = _copies("Sprockets", 4)
	_treads = _copies("Belt", 2*LINKS)
	_smoke = Vapour.new(Vapour.Kind.EXHAUST, .23)
	_smoke.name = "Exhaust"
	_smoke.position = Vector3(.61, .83, 2.58)
	_smoke.visibility_range_end = 48.0
	_rig.add_child(_smoke)
	for side in [-1, 1]:
		var plume := Vapour.new(Vapour.Kind.EXHAUST, .53*side)
		plume.name = "LooseSoilL" if side < 0 else "LooseSoilR"
		plume.position = Vector3(side*GAUGE, .093, FLAT)
		plume.scale = Vector3(.69, .48, .85)
		plume.visibility_range_end = 43.0
		_rig.add_child(plume)
		_clods.append(plume)
	_make_imprints()
	GameState.settings_changed.connect(_refresh)
	_refresh()
	pose_at(0.0)


func _refresh() -> void:
	_extra = GameState.flag("scenery") and not GameState.flag("reduce_motion") and GameState.graphics_quality() > 0
	_travel = -1.0


func clear_to_move(player: Vector3) -> bool:
	var gap := player - _rig.global_position
	return absf(gap.x) > 1.86 or gap.z >= 0. or gap.z < -3.48


func motor_position() -> Vector3:
	return _rig.to_global(Vector3(0, 1.27, 1.72))


func pose_at(seconds: float) -> void:
	var t := clampf(seconds, 0.0, 31.0)
	# Roll from a standstill. Pick up speed past the burned house.
	var ramp := clampf(t-14.0, 0.0, 4.0)
	var speed := 2.04*minf(1.0, t) + .125*ramp
	var travel := 2.04*(.5*t*t if t < 1.0 else t-.5) + .0625*ramp*ramp + .5*maxf(0.0, t-18.0)
	if _travel == travel:
		return
	_travel = travel
	_rig.position.z = START - travel
	_print.set_shader_parameter("reached", _rig.position.z-FLAT)
	_rig.visible = t < 31.0
	if not _rig.visible:
		return
	var sway := .004*sin(3.2*travel)+.003*sin(5.3*travel) if _extra else .0
	_body.rotation.x = sway
	_turret.position = _body.basis * Vector3(0, 1.625, -.165)
	_turret.basis = _body.basis * Basis(Vector3.UP, .07-.32*smoothstep(3.,10.,t)+.19*smoothstep(12.,17.,t))
	_rolling_gear(travel)
	_smoke.visible = _extra and t > .01
	if _smoke.visible:
		_smoke.pose(t, speed)
	for plume in _clods:
		plume.visible = _extra and speed > .42
		if plume.visible:
			plume.pose(t, speed)


func _rolling_gear(travel: float) -> void:
	for i in 12:
		var s := -1.0 if i < 6 else 1.0
		var point := Vector3(s*GAUGE,.388,(i%6-2.5)*.59)
		var rot := Basis(Vector3.RIGHT, -travel/.284) * Basis(Vector3.UP, PI if s < 0. else 0.)
		_wheels.set_instance_transform(i, Transform3D(rot, point))
	for i in 4:
		var s := -1.0 if i < 2 else 1.0
		var point := Vector3(s*GAUGE,HUB_Y, HUB_Z if i%2 else -HUB_Z)
		var rot := Basis(Vector3.RIGHT, -travel/RADIUS) * Basis(Vector3.UP, PI if s < 0. else 0.)
		_sprockets.set_instance_transform(i, Transform3D(rot,point))
	var advance := fposmod(travel, PITCH)
	for i in LINKS:
		var along := fposmod(i*PITCH+advance+HALF, 2.*HALF)-HALF
		var side := signf(along)
		var d := absf(along)
		var h := BOTTOM
		var z := d
		var slope := .0
		if d >= HALF - HUB_Z:
			z = HALF-d
			h = HUB_Y + RADIUS
			slope = PI
		elif d > FLAT+RAMP:
			slope = WRAP + (d-FLAT-RAMP)/RADIUS
			z = HUB_Z + RADIUS*sin(slope)
			h = HUB_Y - RADIUS*cos(slope)
		elif d > FLAT:
			slope = WRAP
			z = FLAT + (d-FLAT)*cos(slope)
			h = BOTTOM + (d-FLAT)*sin(slope)
		var xform := Transform3D(Basis(Vector3.RIGHT,-side*slope),Vector3(GAUGE,h,side*z))
		_treads.set_instance_transform(i,xform)
		xform.origin.x = -GAUGE
		_treads.set_instance_transform(i+LINKS,xform)


func _make_imprints() -> void:
	_print = ShaderMaterial.new()
	_print.shader = Shader.new()
	_print.shader.code = RUTS
	_print.set_shader_parameter("pitch", PITCH)
	_print.set_shader_parameter("field", Wear.noise_tile())
	var strips := Metal.new()
	strips.finish = _print
	strips.begin()
	for side in [-1,1]:
		var p := Vector3(side*GAUGE,.024,-18.)
		var u := Vector3.RIGHT*.225
		var v := Vector3.FORWARD*41.
		strips.face(p-u-v,p+u-v,p+u+v,p-u+v,HULL)
	strips.end(self,"TracksInMud")
	$TracksInMud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _fitting(label: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = _forms[label]
	_rig.add_child(piece)
	return piece


func _copies(label: String, n: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _forms[label]
	batch.instance_count = n
	batch.custom_aabb = AABB(Vector3(-1.6,0,-2.67),Vector3(3.2,1.3,5.34))
	var piece := MultiMeshInstance3D.new()
	piece.name = label
	piece.multimesh = batch
	_rig.add_child(piece)
	return batch


## Indexed batches shared by all runs. The large plates, rollers and shoes
## receive the same light; the motion of the shoes closes at a whole pitch.
static func _castings() -> void:
	var j := Metal.new()
	j.finish.shader = Shader.new()
	j.finish.shader.code = PLATE
	j.finish.set_shader_parameter("field",Wear.noise_tile())
	j.begin()
	_hull(j)
	_forms.Hull = j.surface.commit()
	j.begin()
	_turret_shell(j)
	_forms.Turret = j.surface.commit()
	j.begin()
	_wheel(j, .284, false)
	_forms.RoadWheels = j.surface.commit()
	j.begin()
	_wheel(j, .321, true)
	_forms.Sprockets = j.surface.commit()
	j.begin()
	j.box(Vector3.ZERO,Vector3(.4,.055,PITCH*.965),DARK)
	j.box(Vector3(0,-.035,0),Vector3(.401,.017,PITCH*.31),CUT)
	j.box(Vector3(0,.053,0),Vector3(.031,.07,.04),TYRE)
	_forms.Belt = j.surface.commit()


static func _wheel(j: Metal, radius: float, driven: bool) -> void:
	j.tube(Vector3(-.14,0,0),Vector3(.138,0,0),radius,TYRE,-1.,20)
	j.tube(Vector3(.136,0,0),Vector3(.151,0,0),radius*.87,CUT,-1.,20)
	j.tube(Vector3(.15,0,0),Vector3(.155,0,0),radius*.768,DARK,-1.,20)
	j.tube(Vector3(.15,0,0),Vector3(.183,0,0),.132,HULL,.086)
	j.tube(Vector3(.181,0,0),Vector3(.197,0,0),.063,CUT)
	for i in 8:
		var rot := Basis(Vector3.RIGHT, i*TAU/8.)
		if driven:
			j.box(rot*Vector3(.16,.18,0),Vector3(.027,.14,.048),CUT,rot)
		else:
			j.tube(rot*Vector3(.154,.163,0),rot*Vector3(.16,.163,0),.026,TYRE,-1.,7)
		j.box(rot*Vector3(.18,.086,0),Vector3(.021,.017,.021),RIM,rot)
	if driven:
		for i in 16:
			var rot := Basis(Vector3.RIGHT,i*TAU/16.)
			j.box(rot*Vector3(0,.319,0),Vector3(.283,.044,.058),CUT,rot)


static func _hull(j: Metal) -> void:
	j.box(Vector3(0,.831,.02),Vector3(2.045,.814,4.52),DARK)
	j.box(Vector3(0,.927,-2.253),Vector3(2.02,.52,.33),HULL,Basis(Vector3.RIGHT,-.31))
	j.box(Vector3(0,1.165,-1.944),Vector3(2.034,.137,.963),CUT,Basis(Vector3.RIGHT,-.197))
	j.box(Vector3(0,1.365,-.142),Vector3(1.982,.473,2.95),HULL)
	j.box(Vector3(0,1.583,-.142),Vector3(2.035,.056,3.),CUT)
	j.box(Vector3(0,1.312,1.87),Vector3(2.04,.278,1.21),HULL,Basis(Vector3.RIGHT,.106))
	j.box(Vector3(0,1.055,2.38),Vector3(1.98,.49,.21),DARK)
	# Ribbed engine deck and a transverse muffler at the back.
	for i in 9:
		j.box(Vector3(0,1.475-i*.009,1.54+.088*i),Vector3(1.49,.045,.053),DARK)
	j.tube(Vector3(-.74,.84,2.54),Vector3(.74,.84,2.54),.136,HULL)
	j.tube(Vector3(.61,.83,2.58),Vector3(.61,.82,2.8),.05,TYRE)
	j.box(Vector3(0,1.365,-1.607),Vector3(1.958,.464,.067),CUT,Basis(Vector3.RIGHT,.103))
	j.box(Vector3(-.563,1.428,-1.681),Vector3(.424,.13,.076),HULL)
	j.box(Vector3(-.563,1.422,-1.721),Vector3(.356,.037,.014),TYRE)
	j.tube(Vector3(.602,1.375,-1.605),Vector3(.602,1.375,-1.747),.137,DARK,.094)
	j.tube(Vector3(.602,1.375,-1.744),Vector3(.602,1.375,-2.127),.024,TYRE)
	for s: float in [-1,1]:
		var x := GAUGE*s
		j.box(Vector3(x,1.151,0),Vector3(.517,.066,4.85),HULL)
		j.box(Vector3(1.477*s,1.169,0),Vector3(.028,.052,4.84),CUT)
		j.box(Vector3(x,1.058,-2.53),Vector3(.512,.046,.362),HULL,Basis(Vector3.RIGHT,-.53))
		j.box(Vector3(x,1.031,2.544),Vector3(.51,.037,.407),DARK,Basis(Vector3.RIGHT,.647))
		for z in [-1.23,.0,1.23]:
			var p := Vector3(x,.887,z)
			j.tube(p-Vector3.RIGHT*.145,p+Vector3.RIGHT*.145,.135,TYRE)
			j.tube(p+Vector3.RIGHT*.143*s,p+Vector3.RIGHT*.155*s,.075,CUT)
		for i in 6:
			var p := Vector3(.989*s,.603,.59*(i-2.5))
			j.rail(p,p+Vector3(.173*s,-.221,.0),.123,.133,TYRE)
			j.box(Vector3(1.188*s,1.206,p.z),Vector3(.445,.05,.055),DARK)
		# Fender boxes, buckles, folded towing cable and a hooded lamp.
		j.box(Vector3(x,1.31,1.61),Vector3(.39,.267,1.214),HULL)
		j.box(Vector3(x,1.455,1.61),Vector3(.413,.037,1.238),CUT)
		for z in [1.18,2.035]:
			j.box(Vector3(x,1.326,z),Vector3(.433,.303,.054),DARK)
			j.box(Vector3(s*1.448,1.372,z),Vector3(.032,.077,.068),RIM)
		j.tube(Vector3(x,1.271,-2.05),Vector3(x,1.271,-2.256),.098,DARK)
		j.box(Vector3(x,1.262,-2.258),Vector3(.151,.022,.014),RIM)
		j.rail(Vector3(x,1.23,-1.72), Vector3(x,1.225,-.52),.067,.07,DARK)
		j.tube(Vector3(x,1.252,-.48),Vector3(x,1.252,.84),.038,CUT)
		j.box(Vector3(s*.705,.84,2.536),Vector3(.07,.279,.296),DARK)
		# A plain outlined field cross only; no invented unit or hull number.
		for w in [.31,.112]:
			j.box(Vector3(s*.999,1.403,.093),Vector3(.017,w,.422-w),PAINT)
		for w in [.297,.064]:
			j.box(Vector3(s*1.011,1.403,.093),Vector3(.011,w,.361-w),TYRE)
	j.tube(Vector3(-1.11,1.38,.895),Vector3(-1.11,1.64,.895),.037,DARK)
	j.tube(Vector3(-1.11,1.625,.895),Vector3(-1.11,3.54,1.215),.013,CUT,.006)


static func _turret_shell(j: Metal) -> void:
	# Two bevelled rings, tapering to a low polygonal roof.
	j.tube(Vector3(0,-.064,0),Vector3(0,.09,0),.895,DARK,-1.,24)
	var base := [Vector2(-.661,-1.035),Vector2(.661,-1.035),Vector2(1.015,-.573),
			Vector2(1.015,.423),Vector2(.585,.999),Vector2(-.585,.999),
			Vector2(-1.015,.423),Vector2(-1.015,-.573)]
	for i in base.size():
		var a: Vector2 = base[i]
		var b: Vector2 = base[(i+1)%base.size()]
		var p := Vector3(a.x,.057,a.y)
		var q := Vector3(b.x,.057,b.y)
		var r := Vector3(.855*b.x,.724,.881*b.y)
		var t := Vector3(.855*a.x,.724,.881*a.y)
		j.face(p,t,r,q,HULL)
		j.face(r,t,Vector3(0,.724,0),Vector3(0,.724,0),CUT)
		j.face(p,q,Vector3(0,.057,0),Vector3(0,.057,0),DARK)
		j.rail(r,t,.036,.034,RIM)
	# Cupola with vision blocks, rear bin and lifting rings.
	j.tube(Vector3(0,.71,.452),Vector3(0,.986,.452),.368,HULL,.344,24)
	j.tube(Vector3(0,.978,.452),Vector3(0,1.033,.452),.373,CUT,-1.,24)
	j.tube(Vector3(0,1.021,.452),Vector3(0,1.067,.452),.322,DARK,-1.,24)
	for i in 7:
		var angle := Basis(Vector3.UP,TAU*i/7.)
		j.box(Vector3(0,.886,.452)+angle.z*.35,Vector3(.175,.07,.035),TYRE,angle)
	j.box(Vector3(0,.386,1.156),Vector3(1.47,.43,.525),DARK)
	j.box(Vector3(0,.61,1.156),Vector3(1.536,.043,.544),CUT)
	for s: float in [-1,1]:
		j.box(Vector3(s*.56,.394,1.158),Vector3(.06,.497,.559),HULL)
		var axes := Basis(Vector3.BACK,.211*s)
		for z in [-.279,.11]:
			j.box(Vector3(s*.967,.374,z),Vector3(.045,.537,.36),CUT,axes)
			j.box(Vector3(s*.991,.368,z),Vector3(.022,.476,.306),HULL,axes)
			j.box(Vector3(s*.994,.362,z),Vector3(.045,.051,.157),DARK,axes)
		j.tube(Vector3(s*.591,.716,-.35),Vector3(s*.591,.833,-.35),.029,CUT)
	# Mantlet and long dark barrel break the skyline as the turret turns.
	j.box(Vector3(0,.38,-1.026),Vector3(1.19,.542,.328),DARK)
	j.tube(Vector3(-.531,.392,-1.166),Vector3(.531,.392,-1.166),.232,HULL,-1.,18)
	var axis := Vector3(0,.386,-1.237)
	j.tube(axis,axis+Vector3.FORWARD*.452,.148,DARK,.104)
	j.tube(axis+Vector3.FORWARD*.441,axis+Vector3.FORWARD*2.613,.083,CUT,.064)
	j.tube(axis+Vector3.FORWARD*2.52,axis+Vector3.FORWARD*2.661,.074,HULL)
	j.tube(axis+Vector3.FORWARD*2.654,axis+Vector3.FORWARD*2.665,.046,TYRE)
